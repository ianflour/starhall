local _, ns = ...
local L = ns.L

-- Guild sync over AceComm-3.0 (chunking + ChatThrottleLib) and AceSerializer-3.0.
--
-- Goal: every online member with the addon ends up with ALL data, at no noticeable cost.
--   * Live edits are broadcast to the guild immediately.
--   * Anti-entropy: each client announces a digest of its data ("H", 16 bucket hashes)
--     on login, every 15 minutes and on /starhall sync. Crafting requests and trade
--     posts (Q, X) have their own scope ("trd", the hello's 5th field), so clients from
--     before 2.4 (which don't know them) never see a difference and never ask for them. Online clients compare it with
--     their own; for each differing bucket the full bucket ("B") is broadcast once.
--     Anyone who then holds a newer or missing record broadcasts just that record.
--
-- Performance rules:
--   * Digests are cached and only recomputed after data changed (O(16) per hello).
--   * Only the top-ranked responders answer (deterministic rank, max 3), the best one
--     first; the others stay silent if they see the answer on the wire.
--   * Before sending, records someone else already sent are dropped.
--   * Nothing is processed or built in combat: incoming messages are queued (capped)
--     and all sync work runs after combat. Sends use ChatThrottleLib's BULK priority,
--     so other addons' messages always go first.
--
-- Wire format: one serialized array of records; each record is an array whose first
-- element is its type:
--   H pubDigest offDigest|false version     hello / digest (GUILD)
--   B scope bucket                           header: the records that follow are the full bucket
--   M name role main note u by
--   O name text u by                         officer note (OFFICER only)
--   C name level ilvl profs att u by prog gs ... rep pvp   self-reported character snapshot (pvp: honor rank 0-14, last)
--   P id owner q opts multi raid ends closed del created u by     poll
--   V id|voter choices note u by             a member's vote
--   L game|n host mode from to gold paid t u by                   gambling debt
--   Q id from to spell qty note state reply created u by          crafting request
--   X id owner kind item text qty note closed created u by        trade board post
--   G ...                                    live gambling game traffic (not stored, see Gamble.lua)

-- Missing libraries: the file still loads (no error), the setup check (Prereq.lua)
-- keeps the addon off and says how to fix it.
local AceComm = LibStub and LibStub("AceComm-3.0", true)
local AceSerializer = LibStub and LibStub("AceSerializer-3.0", true)

local Comm = {}
if AceComm then AceComm:Embed(Comm) end
ns.Comm = Comm

local PREFIX = "Starhall"
local BUCKETS = 16
local HELLO_INTERVAL = 900
local MAX_RESPONDERS = 3
local RESPONDER_GAP = 3   -- seconds between ranked responders
local PEER_TTL = 1800     -- a peer counts as online with the addon for 30 min after its last message
local MAX_QUEUED = 200    -- incoming messages kept while in combat

local function S(v, max) return type(v) == "string" and v:sub(1, max or 255) or "" end
local function N(v) return type(v) == "number" and v or 0 end
local function T(v) return type(v) == "table" and v or {} end

---------------------------------------------------------------------------
-- Encoders
---------------------------------------------------------------------------
-- role2 (second role) is last, so clients before 1.3.0 (which read fields 1-7) are unaffected.
function Comm.EncMember(name, r) return { "M", name, r.role, r.main, r.note, r.u, r.by, r.role2 or "" } end
function Comm.EncONote(name, r) return { "O", name, r.text, r.u, r.by } end
function Comm.EncChar(name, r) return { "C", name, r.level, r.ilvl, r.profs, r.att, r.u, r.by, r.prog, r.gs, r.spec or false, r.rcp or false, r.own or false, r.lock or false, r.rq or false, r.rep or false, r.pvp or 0 } end

function Comm.EncPoll(id, r) return { "P", id, r.owner, r.q, r.opts, r.multi, r.raid, r.ends, r.closed, r.del, r.created, r.u, r.by } end
function Comm.EncVote(key, r) return { "V", key, r.c, r.note, r.u, r.by } end
function Comm.EncDebt(key, r) return { "L", key, r.host, r.mode, r.from, r.to, r.gold, r.paid, r.t, r.u, r.by } end
function Comm.EncRequest(id, r) return { "Q", id, r.from, r.to, r.spell, r.qty, r.note, r.state, r.reply, r.created, r.u, r.by } end
function Comm.EncTrade(id, r) return { "X", id, r.owner, r.kind, r.item, r.text, r.qty, r.note, r.closed, r.created, r.u, r.by } end

local ENCODE = { M = Comm.EncMember, O = Comm.EncONote, C = Comm.EncChar, P = Comm.EncPoll, V = Comm.EncVote, L = Comm.EncDebt,
	Q = Comm.EncRequest, X = Comm.EncTrade }
local STORE = { M = "members", O = "onotes", C = "chars", P = "polls", V = "votes", L = "debts", Q = "requests", X = "trades" }
local SCOPE_KINDS = { pub = { "M", "C", "P", "V", "L" }, off = { "O" }, trd = { "Q", "X" } }
-- Where each record type keeps its timestamp and author on the wire.
local STAMP = { M = { 6, 7 }, C = { 7, 8 }, O = { 4, 5 }, P = { 12, 13 }, V = { 5, 6 }, L = { 10, 11 }, Q = { 11, 12 }, X = { 11, 12 } }

---------------------------------------------------------------------------
-- Combat-safe scheduling: sync work never runs during combat.
---------------------------------------------------------------------------
local deferred, incoming = {}, {}

local function Busy()
	return InCombatLockdown() or (C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown()) or false
end

local function Defer(fn)
	if Busy() then deferred[#deferred + 1] = fn else fn() end
end

---------------------------------------------------------------------------
-- Sending (live updates are coalesced for a moment, then sent as one message)
---------------------------------------------------------------------------
local buffers = {}

local function Transmit(dist, target, list, prio)
	if #list == 0 or not ns.g then return end -- left the guild while it was buffered
	if (ns.Demo and ns.Demo.active) then return end -- demo mode: invented data never leaves the client
	Comm:SendCommMessage(PREFIX, AceSerializer:Serialize(list), dist, target, prio or "NORMAL")
end

function Comm.Send(dist, rec, target)
	local key = dist .. "\001" .. (target or "")
	local buf = buffers[key]
	if not buf then
		buf = {}
		buffers[key] = buf
		C_Timer.After(0.3, function()
			buffers[key] = nil
			Defer(function() Transmit(dist, target, buf) end)
		end)
	end
	buf[#buf + 1] = rec
end

---------------------------------------------------------------------------
-- Buckets and cached digests
---------------------------------------------------------------------------
local function Hash(str, h)
	h = h or 5381
	for i = 1, #str do h = (h * 33 + str:byte(i)) % 4294967291 end
	return h
end

local bucketOf = {} -- memo: key -> bucket
local function BucketOf(key)
	local b = bucketOf[key]
	if not b then b = Hash(key) % BUCKETS + 1; bucketOf[key] = b end
	return b
end

-- [scope] = { digest = {...}, keys = { [bucket] = { {kind, name}, ... } }, has = { [key] = true }, dirty = { [bucket] = true } }
-- Built once; after that a received record only rehashes its own bucket.
local cache = {}
local SCOPE_OF = { M = "pub", C = "pub", O = "off", P = "pub", V = "pub", L = "pub", Q = "trd", X = "trd" }

function Comm.Invalidate() cache.pub, cache.off, cache.trd = nil, nil, nil end

local function HashBucket(c, b)
	local per = {}
	for _, k in ipairs(c.keys[b]) do
		local r = ns.g[STORE[k[1]]][k[2]]
		if r then per[#per + 1] = k[1] .. ":" .. k[2] .. ":" .. r.u .. ":" .. (r.by or "") end
	end
	table.sort(per)
	local h = 5381
	for _, s in ipairs(per) do h = Hash(s, h) end
	c.digest[b] = h
end

-- One record changed: mark only its bucket for rehashing.
local function Touch(kind, name)
	local c = cache[SCOPE_OF[kind]]
	if not c then return end
	local key = kind .. ":" .. name
	local b = BucketOf(key)
	if not c.has[key] then
		c.has[key] = true
		c.keys[b][#c.keys[b] + 1] = { kind, name }
	end
	c.dirty[b] = true
end

local function Index(scope)
	local c = cache[scope]
	if not c then
		c = { digest = {}, keys = {}, has = {}, dirty = {} }
		for b = 1, BUCKETS do c.keys[b], c.dirty[b] = {}, true end
		if ns.g then
			for _, kind in ipairs(SCOPE_KINDS[scope]) do
				for name in pairs(ns.g[STORE[kind]]) do
					local key = kind .. ":" .. name
					local b = BucketOf(key)
					c.has[key] = true
					c.keys[b][#c.keys[b] + 1] = { kind, name }
				end
			end
		end
		cache[scope] = c
	end
	if next(c.dirty) then
		if ns.g then for b in pairs(c.dirty) do HashBucket(c, b) end end
		wipe(c.dirty)
	end
	return c
end

function Comm.Digest(scope) return Index(scope).digest end

local function ScopeChannel(scope) return scope == "off" and "OFFICER" or "GUILD" end

---------------------------------------------------------------------------
-- Peers and responder ranking
---------------------------------------------------------------------------
local peers = {}       -- [name] = time last heard from (addon users)
local wire = {}        -- [kind:name] = { u, by } newest version seen on the wire

local seq = 0          -- counts records seen; tells "before" from "after" a dump

local function SeenOnWire(key, u, by)
	seq = seq + 1
	local w = wire[key]
	if not w or u > w.u or (u == w.u and by > w.by) then wire[key] = { u = u, by = by, t = seq }
	elseif u == w.u and by == w.by then w.t = seq end
end

-- Online guild members (other than me) heard from recently, i.e. running the addon.
function Comm.OnlinePeers()
	if (ns.Demo and ns.Demo.active) then return ns.Demo.PEERS end
	local me, now, n = ns.Me(), GetTime(), 0
	for name, seen in pairs(peers) do
		local info = ns.roster[name]
		if now - seen < PEER_TTL and info and info.online and name ~= me then n = n + 1 end
	end
	return n
end

-- Their names (tic-tac-toe opponents).
function Comm.OnlinePeerNames()
	local me, now, out = ns.Me(), GetTime(), {}
	if ns.Demo and ns.Demo.active then
		for _, info in ipairs(ns.rosterList) do if info.online and info.name ~= me then out[#out + 1] = info.name end end
		return out
	end
	for name, seen in pairs(peers) do
		local info = ns.roster[name]
		if now - seen < PEER_TTL and info and info.online and name ~= me then out[#out + 1] = name end
	end
	return out
end

-- My place among online addon users for answering `topic` (0 = first).
-- Every client computes the same order from the same names, so normally exactly
-- one answers; a later one only steps in if the earlier ones stay silent.
local function Rank(topic)
	local me = ns.Me()
	local now, myScore, rank = GetTime(), Hash(me .. topic), 0
	for name, seen in pairs(peers) do
		local info = ns.roster[name]
		if now - seen < PEER_TTL and info and info.online and name ~= me then
			if Hash(name .. topic) < myScore then rank = rank + 1 end
		end
	end
	return rank
end

---------------------------------------------------------------------------
-- Anti-entropy
---------------------------------------------------------------------------
local pending = {} -- [scope..bucket] = timer for a full-bucket broadcast

---------------------------------------------------------------------------
-- Update notice. Addons can't reach the internet, so "is there a newer release on
-- CurseForge" is answered by the guild: every hello carries the sender's version.
-- The newest one seen is remembered across sessions, announced when first seen,
-- at login/reload and every two hours while this client is still older.
---------------------------------------------------------------------------
local UPDATE_REMINDER = 2 * 60 * 60

local function VersionParts(v)
	local t = {}
	for n in tostring(v or ""):gmatch("%d+") do t[#t + 1] = tonumber(n) end
	return t
end

local function VersionNewer(a, b)
	local pa, pb = VersionParts(a), VersionParts(b)
	if #pa == 0 or #pb == 0 then return false end -- unpackaged dev copies never nag or get nagged
	for i = 1, math.max(#pa, #pb) do
		local x, y = pa[i] or 0, pb[i] or 0
		if x ~= y then return x > y end
	end
	return false
end
Comm.VersionNewer = VersionNewer

function Comm.CheckForUpdate()
	local newest = ns.db and ns.db.newestVersion
	if not newest then return false end
	if not VersionNewer(newest.v, ns.VERSION) then
		ns.db.newestVersion = nil -- updated in the meantime
		return false
	end
	ns.Print((L["A newer version |cffffffff%s|r is available (you have %s). Update it from CurseForge or the CurseForge app."])
		:format(newest.v, tostring(ns.VERSION)))
	return true
end

local function NoteVersion(version, sender)
	if not ns.db or not VersionNewer(version, ns.VERSION) then return end
	local known = ns.db.newestVersion
	if known and not VersionNewer(version, known.v) then return end
	ns.db.newestVersion = { v = version, by = ns.Short(sender) }
	Comm.CheckForUpdate()
end

function Comm.Hello()
	if not ns.g then return end
	Defer(function()
		Comm.Send("GUILD", { "H", Comm.Digest("pub"), ns.IAmOfficer() and Comm.Digest("off") or false, ns.VERSION, Comm.Digest("trd") })
	end)
end
Comm.RequestSync = Comm.Hello -- /starhall sync

-- Encoded records of one bucket. With `since`, skip any whose current version was
-- already seen on the wire after that time (someone else sent it in the meantime).
local function BucketRecords(scope, b, since)
	local out = {}
	for _, k in ipairs(Index(scope).keys[b]) do
		local kind, name = k[1], k[2]
		local r = ns.g[STORE[kind]][name]
		if r then
			local w = since and wire[kind .. ":" .. name]
			if w and w.t <= since then w = nil end
			if not w or r.u > w.u or (r.u == w.u and (r.by or "") > w.by) then
				out[#out + 1] = ENCODE[kind](name, r)
			end
		end
	end
	return out
end

local function ScheduleBucket(scope, b, requester)
	local key = scope .. b
	if pending[key] then return end
	local rank = Rank(requester .. key)
	if rank >= MAX_RESPONDERS then return end
	pending[key] = C_Timer.NewTimer(0.5 + rank * RESPONDER_GAP + math.random(), function()
		pending[key] = nil
		Defer(function()
			if not ns.g then return end
			local list = BucketRecords(scope, b)
			table.insert(list, 1, { "B", scope, b })
			Transmit(ScopeChannel(scope), nil, list, "BULK")
		end)
	end)
end

local function OnHello(sender, pub, off, version, trd)
	NoteVersion(version, sender)
	local mine = Comm.Digest("pub")
	for b = 1, BUCKETS do
		if pub[b] ~= mine[b] then ScheduleBucket("pub", b, sender) end
	end
	if type(trd) == "table" then -- only clients that know requests and trade posts send this
		local mineTrd = Comm.Digest("trd")
		for b = 1, BUCKETS do
			if trd[b] ~= mineTrd[b] then ScheduleBucket("trd", b, sender) end
		end
	end
	if type(off) == "table" and ns.IAmOfficer() and ns.IsOfficer(sender) then
		local mineOff = Comm.Digest("off")
		for b = 1, BUCKETS do
			if off[b] ~= mineOff[b] then ScheduleBucket("off", b, sender) end
		end
	end
end

-- After a full bucket dump: if we hold newer/missing records, the top-ranked holder
-- sends them; at send time anything someone else already sent is dropped.
local function AfterBucket(scope, b, theirs, sender)
	local newer = false
	for _, k in ipairs(Index(scope).keys[b]) do
		local key = k[1] .. ":" .. k[2]
		local r, t = ns.g[STORE[k[1]]][k[2]], theirs[key]
		if r and (not t or r.u > t.u or (r.u == t.u and (r.by or "") > t.by)) then newer = true break end
	end
	if not newer then return end
	local rank = Rank(sender .. "push" .. scope .. b)
	if rank >= MAX_RESPONDERS then return end
	local since = seq
	C_Timer.After(0.5 + rank * RESPONDER_GAP + math.random(), function()
		Defer(function()
			if ns.g then Transmit(ScopeChannel(scope), nil, BucketRecords(scope, b, since), "BULK") end
		end)
	end)
end

---------------------------------------------------------------------------
-- Receiving
---------------------------------------------------------------------------
local function Handle(r, dist)
	local kind = r[1]
	if kind == "M" then
		return ns.ApplyMember(S(r[2]), { role = S(r[3]), main = S(r[4]), note = S(r[5]), u = N(r[6]), by = S(r[7]), role2 = S(r[8]) })
	elseif kind == "O" then
		if dist == "OFFICER" then
			return ns.ApplyONote(S(r[2]), { text = S(r[3]), u = N(r[4]), by = S(r[5]) })
		end
	elseif kind == "C" then
		return ns.ApplyChar(S(r[2]), { level = N(r[3]), ilvl = N(r[4]), profs = T(r[5]), att = T(r[6]), u = N(r[7]), by = S(r[8]), prog = T(r[9]), gs = N(r[10]), spec = r[11], rcp = r[12], own = r[13], lock = r[14], rq = r[15], rep = r[16], pvp = r[17] })
	elseif kind == "P" then
		return ns.ApplyPoll(S(r[2]), { owner = r[3], q = r[4], opts = r[5], multi = r[6], raid = r[7], ends = r[8],
			closed = r[9], del = r[10], created = r[11], u = N(r[12]), by = S(r[13]) })
	elseif kind == "V" then
		return ns.ApplyVote(S(r[2]), { c = r[3], note = r[4], u = N(r[5]), by = S(r[6]) })
	elseif kind == "L" then
		return ns.ApplyDebt(S(r[2]), { host = r[3], mode = r[4], from = r[5], to = r[6], gold = r[7], paid = r[8],
			t = r[9], u = N(r[10]), by = S(r[11]) })
	elseif kind == "Q" then
		return ns.ApplyRequest(S(r[2]), { from = r[3], to = r[4], spell = r[5], qty = r[6], note = r[7], state = r[8], reply = r[9],
			created = r[10], u = N(r[11]), by = S(r[12]) })
	elseif kind == "X" then
		return ns.ApplyTrade(S(r[2]), { owner = r[3], kind = r[4], item = r[5], text = r[6], qty = r[7], note = r[8], closed = r[9],
			created = r[10], u = N(r[11]), by = S(r[12]) })
	end
end

-- Sends one of my own new/changed records (poll, vote, debt...) to the guild.
function Comm.Publish(kind, name)
	local r = ns.g and ns.g[STORE[kind]][name]
	if not r then return end
	Comm.Send("GUILD", ENCODE[kind](name, r))
	Touch(kind, name)
end

local quietData

local function ProcessUnsafe(text, dist, sender)
	if not ns.g then return end
	local ok, list = AceSerializer:Deserialize(text)
	if not ok or type(list) ~= "table" then return end
	peers[sender] = GetTime()

	local changed, bucket, theirs = false, nil, nil
	for _, r in ipairs(list) do
		if type(r) == "table" then
			local kind = r[1]
			if kind == "H" then
				if dist == "GUILD" then
					OnHello(sender, T(r[2]), r[3], S(r[4], 16), r[5])
					ns.Fire("HELLO", sender)
				end
			elseif kind == "G" then
				if dist == "GUILD" and ns.Gamble then ns.Gamble.OnMessage(sender, r) end
			elseif kind == "T" then
				if dist == "GUILD" and ns.TTT then ns.TTT.OnMessage(sender, r) end
			elseif kind == "S" then
				if dist == "GUILD" and ns.Ships then ns.Ships.OnMessage(sender, r) end
			elseif kind == "R" then
				if dist == "GUILD" and ns.RPS then ns.RPS.OnMessage(sender, r) end
			elseif kind == "B" then
				local scope, b = S(r[2], 3), N(r[3])
				if ((scope == "pub" or scope == "trd") and dist == "GUILD") or (scope == "off" and dist == "OFFICER" and ns.IAmOfficer()) then
					bucket, theirs = { scope, b }, {}
					local t = pending[scope .. b]
					if t then t:Cancel(); pending[scope .. b] = nil end -- someone else covered it
				end
			elseif STAMP[kind] then
				if Handle(r, dist) then changed = true; Touch(kind, S(r[2])) end
				-- Only a version every client accepts counts as "on the wire": a record that
				-- was rejected (no permission, wrong channel) must not suppress the real one.
				local st = STAMP[kind]
				local name = S(r[2])
				local key, u, by = kind .. ":" .. name, N(r[st[1]]), S(r[st[2]])
				local cur = ns.g[STORE[kind]][name]
				if cur and cur.u == u and (cur.by or "") == by then
					SeenOnWire(key, u, by)
					if theirs then theirs[key] = { u = u, by = by } end
				end
			end
		end
	end
	if changed then
		quietData = true -- buckets already marked; skip the full rebuild
		ns.Fire("DATA")
		quietData = false
	end
	if bucket then AfterBucket(bucket[1], bucket[2], theirs, sender) end
end

-- Data from other clients (maybe a newer or broken version) must never raise a Lua
-- error on this one: a failing message is dropped and counted (/starhall sync shows it).
Comm.badMessages = 0
local function Process(text, dist, sender)
	local ok, err = pcall(ProcessUnsafe, text, dist, sender)
	if not ok then
		Comm.badMessages = Comm.badMessages + 1
		Comm.lastBad = { sender = sender, err = tostring(err) }
	end
end

function Comm:OnCommReceived(_, text, dist, sender)
	if not ns.g or (ns.Demo and ns.Demo.active) then return end
	sender = ns.FullName(sender)
	if sender == ns.Me() or not ns.roster[sender] then return end -- guild members only
	if Busy() then
		if #incoming >= MAX_QUEUED then table.remove(incoming, 1) end
		incoming[#incoming + 1] = { text, dist, sender }
		return
	end
	Process(text, dist, sender)
end

-- After combat: work through the queue a few messages per frame.
local function Drain()
	if Busy() then return end
	local jobs = deferred
	deferred = {}
	for _, fn in ipairs(jobs) do fn() end
	local n = 0
	while #incoming > 0 and n < 5 do
		local m = table.remove(incoming, 1)
		Process(m[1], m[2], m[3])
		n = n + 1
	end
	if #incoming > 0 then C_Timer.After(0, Drain) end
end

function Comm.Init()
	Comm:RegisterComm(PREFIX, "OnCommReceived")
	ns.On("DATA", function() if not quietData then Comm.Invalidate() end end) -- local edits and roster changes
	local f = CreateFrame("Frame")
	f:RegisterEvent("PLAYER_REGEN_ENABLED")
	f:RegisterEvent("ZONE_CHANGED_NEW_AREA") -- leaving an instance ends the messaging lockdown
	f:SetScript("OnEvent", Drain)
	C_Timer.NewTicker(HELLO_INTERVAL, function() Comm.Hello() end)
	-- Login/reload reminder (after the loading screen chat spam) and every two hours.
	C_Timer.After(20, Comm.CheckForUpdate)
	C_Timer.NewTicker(UPDATE_REMINDER, Comm.CheckForUpdate)
end
