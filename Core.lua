local ADDON, ns = ...
local L = ns.L

ns.NAME = "Starhall"
ns.VERSION = C_AddOns.GetAddOnMetadata(ADDON, "Version") or "dev"

BINDING_HEADER_STARHALL = ns.NAME
BINDING_NAME_STARHALL_TOGGLE = L["Toggle Starhall"]

-- Layout version of StarhallDB. When the saved layout changes, bump it and add a step
-- to MIGRATIONS that converts the previous version, so old saved data keeps working.
local DB_VERSION = 1
local MIGRATIONS = {
	-- [2] = function(db) ... end,
}
ns.DB_VERSION = DB_VERSION

local DEFAULTS = { officerRank = 1, showOffline = false, pollNotify = true, gambleNotify = true, keybindAsk = true, tttFlightHint = true,
	remindEvents = true, remindLead = 15 }

-- Any guild can use the addon; each guild's data is kept apart (StarhallDB.guilds["Name-Realm"]).

---------------------------------------------------------------------------
-- Shared constants (stock Blizzard strings/atlases wherever they exist)
---------------------------------------------------------------------------
ns.ROLES = { "TANK", "HEALER", "DAMAGER" }
ns.ROLE_LABEL = { TANK = TANK or "Tank", HEALER = HEALER or "Healer", DAMAGER = DAMAGER or "Damage" }
local ROLE_ATLAS = { TANK = "roleicon-tiny-tank", HEALER = "roleicon-tiny-healer", DAMAGER = "roleicon-tiny-dps" }
ns.ROLE_ATLAS = ROLE_ATLAS

-- Bank characters: a role of their own, never a raid role (not in ns.ROLES, no atlas,
-- no second role), listed on the Bank tab and left out of raid composition and sign-ups.
ns.BANK = "BANK"
ns.ROLE_LABEL.BANK = L["Bank"]
local ROLE_TEXTURE = { BANK = "Interface\\MoneyFrame\\UI-GoldIcon" }

function ns.RoleIcon(role, size)
	local atlas = ROLE_ATLAS[role]
	if atlas then return CreateAtlasMarkup(atlas, size or 14, size or 14) end
	local file = ROLE_TEXTURE[role]
	return file and ("|T%s:%d:%d|t"):format(file, size or 14, size or 14) or ""
end

-- Shows a role's icon on a texture (raid roles and bank). Returns whether it has one.
function ns.SetRoleIcon(tex, role)
	local atlas, file = ROLE_ATLAS[role or ""], ROLE_TEXTURE[role or ""]
	if atlas then tex:SetAtlas(atlas) elseif file then tex:SetTexture(file) end
	tex:SetShown(atlas ~= nil or file ~= nil)
	return atlas ~= nil or file ~= nil
end

---------------------------------------------------------------------------
-- Utilities
---------------------------------------------------------------------------
-- Names by ID, in the client's language, straight from the game. When the game doesn't
-- have one cached yet, it is asked to load it and nil is returned (callers show a
-- placeholder). As soon as the game has loaded it, "NAMES" fires (batched) so the open
-- window redraws with the real name.
local pendingItems, pendingQuests = {}, {}
ns.pendingItems, ns.pendingQuests = pendingItems, pendingQuests -- tests

-- Shift-click (the game's chat-link click) on anything showing an item or a spell: puts its link
-- in the chat box, like the bags do. Ctrl-click on an item tries it on (dressing room). Returns
-- true when the click was a link click, so the caller skips its normal click.
local function InsertLink(link)
	if ChatEdit_InsertLink and ChatEdit_InsertLink(link) then return end
	if ChatFrame_OpenChat then ChatFrame_OpenChat(link) end
end
function ns.LinkClick(item, spell)
	if not (IsModifiedClick and (IsModifiedClick("CHATLINK") or IsModifiedClick("DRESSUP"))) then return false end
	if item and item > 0 then
		local link = C_Item and C_Item.GetItemInfo and select(2, C_Item.GetItemInfo(item))
		if link then
			if not (HandleModifiedItemClick and HandleModifiedItemClick(link)) and IsModifiedClick("CHATLINK") then InsertLink(link) end
		elseif Item and Item.CreateFromItemID then
			-- Not in the client's cache yet: link it as soon as the game has loaded it.
			local chat = IsModifiedClick("CHATLINK")
			local it = Item:CreateFromItemID(item)
			it:ContinueOnItemLoad(function()
				local loaded = it:GetItemLink()
				if loaded and chat then InsertLink(loaded) end
			end)
		end
		return true
	end
	if spell and IsModifiedClick("CHATLINK") then
		local link = C_Spell and C_Spell.GetSpellLink and C_Spell.GetSpellLink(spell)
		---@diagnostic disable-next-line: deprecated
		if not link and GetSpellLink then link = GetSpellLink(spell) end -- older clients
		if link then InsertLink(link) end
		return true
	end
	return false
end

function ns.ItemName(id)
	if not (id and C_Item) then return nil end
	local n = C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)
	if type(n) == "string" and n ~= "" then return n end
	if not pendingItems[id] and C_Item.RequestLoadItemDataByID then
		pendingItems[id] = true
		pcall(C_Item.RequestLoadItemDataByID, id)
	end
	return nil
end

function ns.QuestName(id)
	if not (id and C_QuestLog) then return nil end
	local n = C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(id)
	if type(n) == "string" and n ~= "" and not (issecretvalue and issecretvalue(n)) then return n end
	if not pendingQuests[id] and C_QuestLog.RequestLoadQuestByID then
		pendingQuests[id] = true
		pcall(C_QuestLog.RequestLoadQuestByID, id)
	end
	return nil
end

do
	local names = CreateFrame("Frame")
	for _, e in ipairs({ "ITEM_DATA_LOAD_RESULT", "GET_ITEM_INFO_RECEIVED", "QUEST_DATA_LOAD_RESULT" }) do
		pcall(names.RegisterEvent, names, e)
	end
	local queued = false
	names:SetScript("OnEvent", function(_, event, id)
		local pending = event == "QUEST_DATA_LOAD_RESULT" and pendingQuests or pendingItems
		if pending[id] ~= true then return end
		-- "done", not nil: an ID is requested at most once per session, so an item the game
		-- can't load never turns into a request/redraw loop.
		pending[id] = "done"
		if queued then return end -- many names arrive together: one redraw
		queued = true
		C_Timer.After(0.1, function() queued = false; ns.Fire("NAMES") end)
	end)
end

function ns.Print(msg)
	DEFAULT_CHAT_FRAME:AddMessage(NORMAL_FONT_COLOR:WrapTextInColorCode(ns.NAME .. ":") .. " " .. msg)
end

-- WoW Forever uses region-wide unique names ("Firstname Surname") and no realms.
local function RegionalNames()
	return RegionalUniqueNamesEnabled ~= nil and RegionalUniqueNamesEnabled() == true
end

-- Canonical key for a character: "Firstname Surname" on Forever, "Name-Realm" elsewhere.
function ns.FullName(name)
	if type(name) ~= "string" or name == "" then return nil end
	if RegionalNames() then
		return (name:match("^[^-]+")) -- names never contain "-"; drop any realm suffix
	end
	name = name:gsub("%-$", "")
	if not name:find("-", 1, true) then
		local realm = GetNormalizedRealmName()
		if realm and realm ~= "" then name = name .. "-" .. realm end
	end
	return name
end

-- The game's interface language ("deDE"...), "" if the client won't say.
function ns.GameLocale()
	local l = GetLocale and GetLocale()
	return type(l) == "string" and l or ""
end

function ns.Me()
	if not ns.me then
		if RegionalNames() then
			local first, surname = (UnitNameUnmodified or UnitName)("player")
			if first then ns.me = (surname and surname ~= "") and (first .. " " .. surname) or first end
		else
			local n, r = UnitFullName("player")
			r = r or GetNormalizedRealmName()
			if n then ns.me = ns.FullName((r and r ~= "") and (n .. "-" .. r) or n) end
		end
	end
	return ns.me
end

function ns.Short(name) return name and Ambiguate(name, "guild") or "" end

function ns.ColoredName(name, dimIfOffline)
	local info = ns.roster[name]
	local short = ns.Short(name)
	if dimIfOffline and info and not info.online then
		return GRAY_FONT_COLOR:WrapTextInColorCode(short)
	end
	local color = info and info.class and C_ClassColor.GetClassColor(info.class)
	return color and color:WrapTextInColorCode(short) or short
end

function ns.Now() return GetServerTime() end

-- Whether the player knows a spell or recipe. C_SpellBook.IsSpellKnown replaces
-- IsPlayerSpell (same check, player spell bank); older clients only have the latter.
function ns.KnowsSpell(id)
	if C_SpellBook and C_SpellBook.IsSpellKnown then
		local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
		return C_SpellBook.IsSpellKnown(id, bank) == true
	end
	---@diagnostic disable-next-line: deprecated
	return IsPlayerSpell ~= nil and IsPlayerSpell(id) == true
end

-- Tiny callback hub so the UI can refresh when data changes.
local listeners = {}
function ns.On(evt, fn)
	listeners[evt] = listeners[evt] or {}
	table.insert(listeners[evt], fn)
end
function ns.Fire(evt, ...)
	for _, fn in ipairs(listeners[evt] or {}) do securecallfunction(fn, ...) end
end

---------------------------------------------------------------------------
-- Windows: Escape closes them, a loading screen doesn't
---------------------------------------------------------------------------
-- UISpecialFrames lets Escape close a window, but the game also closes every window on that
-- list around a loading screen (zoning, entering an instance). While the world loads, the
-- addon's windows are taken off the list, and any that got closed anyway open again after.
local keepNames, reopen, loading = {}, {}, false

local function SetSpecial(on)
	for _, name in ipairs(keepNames) do
		local at
		for i = #UISpecialFrames, 1, -1 do if UISpecialFrames[i] == name then at = i end end
		if on and not at then tinsert(UISpecialFrames, name)
		elseif not on and at then tremove(UISpecialFrames, at) end
	end
end

---@param name string global name of a window that Escape should close
function ns.SpecialFrame(name)
	keepNames[#keepNames + 1] = name
	if not loading then tinsert(UISpecialFrames, name) end
	-- The template's close button calls HideUIPanel, which the game blocks in combat.
	-- These windows aren't protected, so a plain Hide works there too (like Escape).
	local f = _G[name]
	local close = f and (f.CloseButton or _G[name .. "CloseButton"])
	if type(close) == "table" and close.SetScript then
		close:SetScript("OnClick", function() f:Hide() end)
	end
end

local function LoadingStarts()
	if loading then return end
	loading = true
	wipe(reopen)
	for _, name in ipairs(keepNames) do
		local f = _G[name]
		if f and f:IsShown() then reopen[#reopen + 1] = f end
	end
	SetSpecial(false)
end

local function LoadingEnds()
	if not loading then return end
	loading = false
	SetSpecial(true)
	for _, f in ipairs(reopen) do
		if not f:IsShown() then f:Show() end
	end
	wipe(reopen)
end
ns.LoadingStarts, ns.LoadingEnds = LoadingStarts, LoadingEnds

local loadEv = CreateFrame("Frame")
loadEv:RegisterEvent("PLAYER_LEAVING_WORLD")
loadEv:RegisterEvent("PLAYER_ENTERING_WORLD")
pcall(loadEv.RegisterEvent, loadEv, "LOADING_SCREEN_ENABLED")
pcall(loadEv.RegisterEvent, loadEv, "LOADING_SCREEN_DISABLED")
loadEv:SetScript("OnEvent", function(_, event)
	if event == "PLAYER_LEAVING_WORLD" or event == "LOADING_SCREEN_ENABLED" then
		LoadingStarts()
	elseif event == "LOADING_SCREEN_DISABLED" then
		C_Timer.After(0, LoadingEnds)
	elseif loading then
		-- Entering the world without a loading screen (or the client never said it ended).
		C_Timer.After(3, LoadingEnds)
	end
end)

---------------------------------------------------------------------------
-- Guild roster cache
---------------------------------------------------------------------------
ns.roster, ns.rosterList = {}, {}

function ns.RefreshRoster()
	if (ns.Demo and ns.Demo.active) then return end -- the invented roster stays
	wipe(ns.roster); wipe(ns.rosterList)
	for i = 1, GetNumGuildMembers() do
		local rawName, rankName, rankIndex, level, _, zone, note, _, online, _, classFile, _, _, isMobile = GetGuildRosterInfo(i)
		local name = ns.FullName(rawName)
		if name then
			local y, mo, d, h = GetGuildRosterLastOnline(i)
			local info = {
				name = name, rankName = rankName, rankIndex = rankIndex, level = level, class = classFile,
				zone = zone, note = note, online = online and not isMobile,
				lastY = y or 0, lastM = mo or 0, lastD = d or 0, lastH = h or 0,
			}
			ns.roster[name] = info
			ns.rosterList[#ns.rosterList + 1] = info
		end
	end
end

-- Officer ranks are a setting per guild (ranks differ between guilds); 1 = guild master and rank 1.
function ns.OfficerRank()
	return (ns.g and tonumber(ns.g.officerRank)) or ns.db.officerRank or 1
end
function ns.SetOfficerRank(rank)
	if ns.g then ns.g.officerRank = rank else ns.db.officerRank = rank end
end

function ns.IsOfficer(name)
	local info = name and ns.roster[name]
	return info ~= nil and info.rankIndex <= ns.OfficerRank()
end

function ns.IAmOfficer()
	local info = ns.roster[ns.Me()]
	local rank = info and info.rankIndex or select(3, GetGuildInfo("player"))
	return rank ~= nil and rank <= ns.OfficerRank()
end

function ns.CanEditMember(name)
	return name == ns.Me() or ns.IAmOfficer()
end

---------------------------------------------------------------------------
-- Per-guild data store (last-write-wins records)
--   members[name]  = { role, main, note, u, by }
--   onotes[name]   = { text, u, by }                (officers only)
--   chars[name]    = { level, ilvl, profs, att, prog, lock, u, by }  (self-reported; lock = raid IDs)
--   polls, votes, debts: see the Polls and Gambling sections below
--   requests, trades: see the Trade section below
-- Events come from the Blizzard calendar and are not stored here.
---------------------------------------------------------------------------
local function Newer(a, b)
	if not b then return true end
	if a.u ~= b.u then return a.u > b.u end
	return (a.by or "") > (b.by or "")
end

-- ns.access: "pending" (guild info not loaded yet), "noguild" or "ok".
ns.access = "pending"

-- "Guild Name-Realm" of the player's guild, or nil (not in one, or not loaded yet).
function ns.GuildKey()
	local gname, _, _, realm = GetGuildInfo("player")
	if not gname then return nil end
	return gname .. "-" .. (realm or GetNormalizedRealmName() or "")
end

function ns.LoadGuild()
	local key = ns.GuildKey()
	if not key then return false end
	ns.access = "ok"
	local store = ns.db.guilds[key] or {}
	store.members = store.members or {}
	store.onotes = store.onotes or {}
	store.chars = store.chars or {}
	store.polls = store.polls or {}
	store.votes = store.votes or {}
	store.debts = store.debts or {}
	store.requests = store.requests or {}
	store.trades = store.trades or {}
	store.seenPvp = store.seenPvp or {} -- honor ranks of members without the addon, as last seen up close (not synced)
	ns.db.guilds[key] = store
	ns.g, ns.gKey = store, key
	ns.PurgeOld()
	return true
end

local VALID_ROLE = { [""] = true, TANK = true, HEALER = true, DAMAGER = true, BANK = true }
local VALID_ROLE2 = { [""] = true, TANK = true, HEALER = true, DAMAGER = true } -- a bank character has no second role

-- Members ------------------------------------------------------------------
function ns.GetMember(name) return ns.g and ns.g.members[name] end

-- role2: an optional second role (off-spec), never the same as role.
function ns.SetMember(name, role, main, note, role2)
	role, role2 = role or "", role2 or ""
	if role2 == role or role == ns.BANK or not VALID_ROLE2[role2] then role2 = "" end
	local rec = { role = role, role2 = role2, main = main or "", note = note or "", u = ns.Now(), by = ns.Me() }
	ns.g.members[name] = rec
	ns.Comm.Send("GUILD", ns.Comm.EncMember(name, rec))
	ns.Fire("DATA")
end

function ns.ApplyMember(name, rec)
	if not (name and rec.by) or not VALID_ROLE[rec.role] then return end
	if not VALID_ROLE2[rec.role2 or ""] or rec.role2 == rec.role or rec.role == ns.BANK then rec.role2 = "" end
	if not (rec.by == name or ns.IsOfficer(rec.by)) then return end
	rec.main, rec.note = rec.main:sub(1, 48), rec.note:sub(1, 120)
	if Newer(rec, ns.g.members[name]) then ns.g.members[name] = rec; return true end
end

-- Officer notes --------------------------------------------------------------
function ns.GetONote(name)
	local r = ns.g and ns.g.onotes[name]
	return r and r.text
end

function ns.SetONote(name, text)
	local rec = { text = text, u = ns.Now(), by = ns.Me() }
	ns.g.onotes[name] = rec
	ns.Comm.Send("OFFICER", ns.Comm.EncONote(name, rec))
	ns.Fire("DATA")
end

function ns.ApplyONote(name, rec)
	if not (name and ns.IsOfficer(rec.by) and ns.IAmOfficer()) then return end
	rec.text = rec.text:sub(1, 200)
	if Newer(rec, ns.g.onotes[name]) then ns.g.onotes[name] = rec; return true end
end

-- Character snapshots (self-reported only) ------------------------------------
function ns.GetChar(name) return ns.g and ns.g.chars[name] end

local function Num(v) return type(v) == "number" and v or 0 end
local function Str(v, max) return type(v) == "string" and v:sub(1, max) or "" end

-- Specs: { a = active group, n = { tree names }, g = { { pts..., role } or false, ... } }
local function CleanSpec(sp)
	if type(sp) ~= "table" or type(sp.n) ~= "table" or type(sp.g) ~= "table" then return nil end
	local names = {}
	for i = 1, math.min(#sp.n, 4) do names[i] = Str(sp.n[i], 32) end
	if #names == 0 then return nil end
	local groups = {}
	for i = 1, 2 do
		local b = sp.g[i]
		if type(b) == "table" then
			local clean = {}
			for t = 1, #names do clean[t] = math.max(0, math.min(Num(b[t]), 255)) end
			local role = b[#names + 1]
			clean[#names + 1] = VALID_ROLE2[role] and role or ""
			groups[i] = clean
		elseif i == 1 or sp.g[2] ~= nil then
			groups[i] = false
		end
	end
	return { a = sp.a == 2 and groups[2] and 2 or 1, n = names, g = groups }
end
ns.CleanSpec = CleanSpec

-- Raid recipes known: { { skill line, fully scanned, recipe spell ID, ... }, ... }
local function CleanRecipes(list)
	if type(list) ~= "table" then return nil end
	local out = {}
	for _, r in ipairs(list) do
		if type(r) == "table" and type(r[1]) == "number" then
			-- 2.16+ sends every learned recipe (a 0 first: the full list), older clients raid ones.
			local clean, seen = { r[1], r[2] == true }, {}
			for i = 3, math.min(#r, 503) do
				local id = r[i]
				if type(id) == "number" and id >= 0 and id < 2147483648 and id % 1 == 0 and not seen[id] then
					seen[id] = true
					clean[#clean + 1] = id
				end
			end
			out[#out + 1] = clean
		end
		if #out >= 8 then break end
	end
	return out
end

-- Raid prep items owned: flat { itemID, count, ... }
local function CleanOwn(list)
	if type(list) ~= "table" then return nil end
	local out = {}
	for i = 1, math.min(#list, 400) - 1, 2 do
		local id, n = list[i], list[i + 1]
		if type(id) == "number" and type(n) == "number" and n > 0 then out[#out + 1] = id; out[#out + 1] = math.min(n, 9999) end
	end
	return out
end

-- Raid Prep quests done: { questID, ... }, only the quests Raid Prep tracks.
local function CleanQuests(list)
	if type(list) ~= "table" then return nil end
	local tracked, out = {}, {}
	for _, q in ipairs(ns.Prep and ns.Prep.TRACK_QUESTS or {}) do tracked[q] = true end
	for _, q in ipairs(list) do
		if type(q) == "number" and tracked[q] then out[#out + 1] = q end
		if #out >= 64 then break end
	end
	return out
end

-- Standings with Raid Prep's factions: flat { factionID, reaction 1-8, earned, size, ... }
local function CleanReps(list)
	if type(list) ~= "table" then return nil end
	local tracked, out = ns.Prep and ns.Prep.TRACKED_FACTION or {}, {}
	for i = 1, math.min(#list, 64) - 3, 4 do
		local id, reaction, earned, size = list[i], list[i + 1], list[i + 2], list[i + 3]
		if tracked[id] and type(reaction) == "number" and reaction >= 1 and reaction <= 8 then
			out[#out + 1] = id; out[#out + 1] = math.floor(reaction)
			out[#out + 1] = math.max(0, math.min(Num(earned), 999999)); out[#out + 1] = math.max(0, math.min(Num(size), 999999))
		end
	end
	return out
end

-- Keep only well-formed fields from another client's snapshot.
local function CleanLocks(list)
	local out = {}
	if type(list) ~= "table" then return out end
	for _, l in ipairs(list) do
		if type(l) == "table" and type(l[1]) == "string" and type(l[2]) == "number" then
			local dead = {}
			for _, b in ipairs(type(l[8]) == "table" and l[8] or {}) do
				if type(b) == "string" then dead[#dead + 1] = Str(b, 40) end
				if #dead >= 20 then break end
			end
			local deadAt = {}
			for _, j in ipairs(type(l[11]) == "table" and l[11] or {}) do
				if type(j) == "number" and j >= 1 and j <= 40 then deadAt[#deadAt + 1] = j end
				if #deadAt >= 20 then break end
			end
			out[#out + 1] = { Str(l[1], 60), l[2], Num(l[3]), Num(l[4]), Num(l[5]), Str(l[6], 30), Num(l[7]), dead,
				Num(l[9]), Str(l[10], 8), deadAt }
		end
		if #out >= 12 then break end
	end
	return out
end

local function CleanChar(rec)
	local profs = {}
	for _, p in ipairs(rec.profs) do
		if type(p) == "table" and type(p[1]) == "string" then
			profs[#profs + 1] = { Str(p[1], 40), Num(p[2]), Num(p[3]), Num(p[4]), p[5] == true, Num(p[6]) }
		end
		if #profs >= 8 then break end
	end
	local att = {}
	for _, k in ipairs(rec.att) do if type(k) == "string" then att[#att + 1] = Str(k, 16) end end
	local prog = {}
	for k, p in pairs(rec.prog or {}) do
		if type(k) == "string" and type(p) == "table" then
			local cur = type(p[3]) == "table" and { Num(p[3][1]), Str(p[3][2], 80), Str(p[3][3], 120), p[3][4] == true } or nil
			prog[Str(k, 16)] = { Num(p[1]), Num(p[2]), cur }
		end
	end
	rec.level, rec.ilvl, rec.gs, rec.profs, rec.att, rec.prog = Num(rec.level), Num(rec.ilvl), Num(rec.gs), profs, att, prog
	rec.spec = CleanSpec(rec.spec)
	rec.rcp = CleanRecipes(rec.rcp)
	rec.own = CleanOwn(rec.own)
	rec.lock = CleanLocks(rec.lock)
	rec.rq = CleanQuests(rec.rq)
	rec.rep = CleanReps(rec.rep)
	local pvp = math.floor(Num(rec.pvp))
	rec.pvp = (pvp >= 0 and pvp <= 14) and pvp or 0 -- clients before 2.15 send none
	return rec
end

function ns.ApplyChar(name, rec)
	if not name or rec.by ~= name then return end
	rec = CleanChar(rec)
	if Newer(rec, ns.g.chars[name]) then ns.g.chars[name] = rec; return true end
end

-- Polls ---------------------------------------------------------------------------
--   polls[id]          = { owner, q, opts, multi, raid, ends, closed, del, created, u, by }
--   votes[id.."|"..voter] = { c = { option indices }, note, u, by = voter }
-- Anyone can start a poll; its owner and officers can close, reopen or delete it.
local DAY = 86400
ns.POLL_KEEP = 30 * DAY   -- ended polls (and their votes) are dropped after this
ns.DEBT_KEEP = 120 * DAY  -- settled gambling debts are dropped after this
ns.MAX_POLL_OPTIONS = 8

function ns.VoteKey(id, voter) return id .. "|" .. voter end
function ns.VoteOwner(key) return key:match("|(.+)$") end
local function VotePoll(key) return key:match("^(.-)|") end

function ns.PollEnded(p, at)
	return p.closed or p.del or (p.ends > 0 and (at or ns.Now()) >= p.ends)
end

local function CleanPoll(rec)
	local opts = {}
	for i = 1, math.min(type(rec.opts) == "table" and #rec.opts or 0, ns.MAX_POLL_OPTIONS) do
		local o = Str(rec.opts[i], 40)
		if o ~= "" then opts[#opts + 1] = o end
	end
	rec.owner, rec.q, rec.opts = Str(rec.owner, 64), Str(rec.q, 120), opts
	rec.multi, rec.raid, rec.closed, rec.del = rec.multi == true, rec.raid == true, rec.closed == true, rec.del == true
	rec.ends, rec.created = Num(rec.ends), Num(rec.created)
	if rec.del then rec.q, rec.opts = "", {} end -- tombstone
	return rec
end

function ns.ApplyPoll(id, rec)
	if not id or id == "" or #id > 48 or not rec.by then return end
	rec = CleanPoll(rec)
	local cur = ns.g.polls[id]
	if cur and cur.owner ~= rec.owner then return end
	if not (rec.by == rec.owner or ns.IsOfficer(rec.by)) then return end
	if not rec.del and (#rec.opts < 2 or rec.q == "") then return end
	if ns.PollEnded(rec) and math.max(rec.ends, rec.u) < ns.Now() - ns.POLL_KEEP then return end -- long over
	if Newer(rec, cur) then
		ns.g.polls[id] = rec
		if not cur and not rec.del and rec.owner ~= ns.Me() and rec.created > ns.Now() - 6 * 3600 then
			ns.Fire("NEWPOLL", id)
		end
		return true
	end
end

function ns.ApplyVote(key, rec)
	local voter = key and ns.VoteOwner(key)
	if not voter or #key > 120 or rec.by ~= voter then return end
	local poll = ns.g.polls[VotePoll(key)]
	if poll and ns.PollEnded(poll, rec.u) then return end
	local seen, c = {}, {}
	for _, i in ipairs(type(rec.c) == "table" and rec.c or {}) do
		if type(i) == "number" and i >= 1 and i <= ns.MAX_POLL_OPTIONS and i == math.floor(i) and not seen[i] then
			seen[i] = true; c[#c + 1] = i
		end
	end
	if poll and not poll.multi and #c > 1 then return end
	rec.c, rec.note = c, Str(rec.note, 60)
	if Newer(rec, ns.g.votes[key]) then ns.g.votes[key] = rec; return true end
end

-- Gambling debts (from finished games) --------------------------------------------
--   debts[gameID.."|"..n] = { host, mode, from, to, gold, paid, t, u, by }
-- The host records them; the winner (who is owed) or an officer marks them paid.
function ns.ApplyDebt(key, rec)
	if not key or #key > 64 or not rec.by then return end
	rec.host, rec.mode, rec.from, rec.to = Str(rec.host, 64), Str(rec.mode, 1), Str(rec.from, 64), Str(rec.to, 64)
	rec.gold, rec.t, rec.paid = math.max(0, math.min(Num(rec.gold), 1000000)), Num(rec.t), rec.paid == true
	if rec.from == "" or rec.to == "" or rec.from == rec.to or rec.gold <= 0 then return end
	local cur = ns.g.debts[key]
	if cur and (cur.host ~= rec.host or cur.from ~= rec.from or cur.to ~= rec.to or cur.gold ~= rec.gold) then return end
	if not (rec.by == rec.host or rec.by == rec.to or ns.IsOfficer(rec.by)) then return end
	if rec.paid and rec.t < ns.Now() - ns.DEBT_KEEP then return end
	if Newer(rec, cur) then ns.g.debts[key] = rec; return true end
end

-- Trade --------------------------------------------------------------------------
--   requests[id] = { from, to, spell, qty, note, state, reply, created, u, by }   crafting request
--   trades[id]   = { owner, kind, item, text, qty, note, closed, created, u, by }  trade board post
-- A request is created by its requester ("from") and answered by the crafter ("to"):
-- open -> accepted / declined, accepted -> done / declined. The requester can cancel it
-- while it isn't finished. A post belongs to its owner; the owner or an officer closes it.
ns.REQUEST_STATES = { open = true, accepted = true, declined = true, done = true, cancelled = true }
ns.REQUEST_FINISHED = { declined = true, done = true, cancelled = true }
ns.TRADE_KINDS = { offer = true, want = true }
ns.TRADE_DONE_KEEP = 7 * DAY   -- finished requests and closed posts are dropped after this
ns.TRADE_KEEP = 30 * DAY       -- anything older than this (unanswered requests, forgotten posts)
ns.MAX_QTY = 1000

local function TradeExpired(rec, now)
	now = now or ns.Now()
	local done = rec.closed or ns.REQUEST_FINISHED[rec.state or ""]
	return (done and rec.u < now - ns.TRADE_DONE_KEEP) or rec.created < now - ns.TRADE_KEEP
end
ns.TradeExpired = TradeExpired

-- Who may move a request from one state to the next.
local function RequestStepOK(cur, rec)
	local by, from, to = rec.by, rec.from, rec.to
	if not cur then return rec.state == "open" and by == from end
	if cur.state == rec.state then return by == from or by == to or ns.IsOfficer(by) end -- edits, same state
	if ns.REQUEST_FINISHED[cur.state] then return false end
	if rec.state == "cancelled" then return by == from or ns.IsOfficer(by) end
	if rec.state == "accepted" then return by == to and cur.state == "open" end
	if rec.state == "declined" or rec.state == "done" then return by == to end
	return false
end

function ns.ApplyRequest(id, rec)
	if not id or id == "" or #id > 48 or not rec.by then return end
	rec.from, rec.to, rec.note, rec.reply = Str(rec.from, 64), Str(rec.to, 64), Str(rec.note, 80), Str(rec.reply, 80)
	rec.spell, rec.created = Num(rec.spell), Num(rec.created)
	rec.qty = math.max(1, math.min(math.floor(Num(rec.qty)), ns.MAX_QTY))
	rec.state = ns.REQUEST_STATES[rec.state] and rec.state or nil
	if not rec.state or rec.from == "" or rec.to == "" or rec.from == rec.to or rec.spell <= 0 then return end
	local cur = ns.g.requests[id]
	if cur and (cur.from ~= rec.from or cur.to ~= rec.to or cur.spell ~= rec.spell or cur.created ~= rec.created) then return end
	if TradeExpired(rec) then return end
	if not Newer(rec, cur) or not RequestStepOK(cur, rec) then return end
	ns.g.requests[id] = rec
	local me = ns.Me()
	if not cur and rec.to == me then ns.Fire("REQUEST", id, "new")
	elseif cur and cur.state ~= rec.state and rec.from == me and rec.by ~= me then ns.Fire("REQUEST", id, "answered") end
	return true
end

function ns.ApplyTrade(id, rec)
	if not id or id == "" or #id > 48 or not rec.by then return end
	rec.owner, rec.text, rec.note = Str(rec.owner, 64), Str(rec.text, 60), Str(rec.note, 80)
	rec.kind = ns.TRADE_KINDS[rec.kind] and rec.kind or nil
	rec.item, rec.created, rec.closed = math.max(0, math.floor(Num(rec.item))), Num(rec.created), rec.closed == true
	rec.qty = math.max(1, math.min(math.floor(Num(rec.qty)), ns.MAX_QTY))
	if not rec.kind or rec.owner == "" or (rec.item == 0 and rec.text == "") then return end
	local cur = ns.g.trades[id]
	if cur and (cur.owner ~= rec.owner or cur.created ~= rec.created) then return end
	if not (rec.by == rec.owner or ns.IsOfficer(rec.by)) then return end
	if TradeExpired(rec) then return end
	if Newer(rec, cur) then ns.g.trades[id] = rec; return true end
end

-- Old polls, votes and settled debts are dropped by every client by the same rule,
-- so they disappear everywhere (and Apply* refuses them if an old client resends).
function ns.PurgeOld()
	local g, now = ns.g, ns.Now()
	if not g then return end
	for id, p in pairs(g.polls) do
		if ns.PollEnded(p) and math.max(p.ends, p.u) < now - ns.POLL_KEEP then g.polls[id] = nil end
	end
	for key, v in pairs(g.votes) do
		if not g.polls[VotePoll(key)] and v.u < now - ns.POLL_KEEP then g.votes[key] = nil end
	end
	for key, d in pairs(g.debts) do
		if d.paid and d.t < now - ns.DEBT_KEEP then g.debts[key] = nil end
	end
	for id, r in pairs(g.requests) do if TradeExpired(r, now) then g.requests[id] = nil end end
	for id, t in pairs(g.trades) do if TradeExpired(t, now) then g.trades[id] = nil end end
end

---------------------------------------------------------------------------
-- Events / lifecycle
---------------------------------------------------------------------------
local rosterPending
local function OnRosterUpdate()
	if rosterPending then return end
	rosterPending = true
	C_Timer.After(0.5, function()
		rosterPending = false
		if not IsInGuild() then return end
		if ns.g and ns.GuildKey() and ns.GuildKey() ~= ns.gKey and not (ns.Demo and ns.Demo.active) then
			ns.g, ns.synced = nil, nil -- moved to another guild: switch to its data
		end
		if not ns.g and not ns.LoadGuild() then
			ns.Fire("DATA")
			return -- guild info not loaded yet; the next roster update tries again
		end
		ns.RefreshRoster()
		if ns.g and not ns.synced then
			ns.synced = true
			C_Timer.After(15, function() ns.Comm.Hello() end) -- after the loading screen settles
			C_Timer.After(10, function() if ns.Chars then ns.Chars.Broadcast(true) end end)
		end
		ns.Fire("DATA")
	end)
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("GUILD_ROSTER_UPDATE")
ev:RegisterEvent("PLAYER_GUILD_UPDATE")
ev:SetScript("OnEvent", function(_, event, ...)
	if event == "ADDON_LOADED" then
		if ... ~= ADDON then return end
		StarhallDB = StarhallDB or {}
		local db = StarhallDB
		db.guilds = db.guilds or {}
		for k, v in pairs(DEFAULTS) do if db[k] == nil then db[k] = v end end
		for v = (db.dbVersion or 0) + 1, DB_VERSION do
			if MIGRATIONS[v] then MIGRATIONS[v](db) end
		end
		db.dbVersion = math.max(db.dbVersion or 0, DB_VERSION) -- a newer version's data is left alone
		ns.db = db
		ev:UnregisterEvent("ADDON_LOADED")
	elseif event == "PLAYER_LOGIN" then
		-- Missing libraries / wrong client: stay off and explain (no errors, no sync).
		local splash = ns.Prereq.CheckAtLogin()
		if ns.Prereq.Blocked() then return end
		ns.Comm.Init()
		if ns.MinimapButton then ns.MinimapButton.Init() end
		ns.InitOptions()
		if ns.Chars then ns.Chars.Init() end
		if ns.Polls then ns.Polls.Init() end
		if ns.Trade then ns.Trade.Init() end
		if ns.AH then ns.AH.Init() end
		if ns.Gamble then ns.Gamble.Init() end
		if ns.TTT then ns.TTT.Init() end
		if ns.Ships then ns.Ships.Init() end
		if ns.RPS then ns.RPS.Init() end
		if ns.GameKit then ns.GameKit.Init() end -- after the games: brings back unfinished ones
		if ns.Pages.Events then ns.Pages.Events.InitReminders() end
		if ns.Keybind and not splash then ns.Keybind.CheckAtLogin() end -- one dialog per login
		if IsInGuild() then C_GuildInfo.GuildRoster() else ns.access = "noguild" end
	elseif event == "GUILD_ROSTER_UPDATE" then
		if ns.Prereq.Blocked() then return end
		OnRosterUpdate()
	elseif event == "PLAYER_GUILD_UPDATE" then
		if not IsInGuild() then
			ns.g, ns.gKey, ns.synced, ns.access = nil, nil, nil, "noguild"
			wipe(ns.roster); wipe(ns.rosterList)
			ns.Fire("DATA")
		else
			C_GuildInfo.GuildRoster()
		end
	end
end)

---------------------------------------------------------------------------
-- Slash commands + addon compartment
---------------------------------------------------------------------------
SLASH_STARHALL1, SLASH_STARHALL2 = "/starhall", "/sh"
SlashCmdList.STARHALL = function(msg)
	msg = strtrim((msg or ""):lower())
	if ns.Prereq.Blocked() then
		ns.Prereq.Show() -- every command: the addon is off until fixed
	elseif msg == "check" or msg == "setup" then
		if not ns.Prereq.Show() then ns.Print(L["Setup check: everything Starhall needs is there."]) end
	elseif msg == "" then
		ns.UI:Toggle()
	elseif msg == "sync" then
		if ns.g then ns.Comm.RequestSync(true); ns.Print(L["Comparing data with online guild members."]) end
		local bad = ns.Comm.lastBad
		if bad then
			ns.Print((L["%d messages from other clients couldn't be read (last from %s). Ask them to update the addon."]):format(ns.Comm.badMessages, ns.Short(bad.sender)))
		end
	elseif msg == "options" or msg == "config" then
		ns.OpenOptions()
	elseif msg == "minimap" then
		local show = not ns.MinimapButton.IsShown()
		ns.MinimapButton.SetShown(show)
		ns.Print(show and L["Minimap button shown."] or L["Minimap button hidden. /starhall minimap brings it back."])
	elseif msg == "key" or msg == "keybind" then
		ns.Keybind:Show(false)
	elseif ns.GameKit and ns.GameKit.Open(msg) then
		-- ttt / tictactoe, ships / battleships, rps: a mini-game window
	elseif msg == "demo" then
		ns.Demo.Toggle() -- invented guild for screenshots; again: reload
	elseif msg == "tabard" then
		ns.UI:TabardSnapshot()
	elseif msg == "roll" then
		if ns.g then ns.Gamble.Roll() end
	elseif msg == "reset" then
		ns.UI:ResetPosition()
		ns.Print(L["Window position reset."])
	else
		ns.Print(L["/starhall: open the window. /starhall sync: full resync. /starhall roll: roll in your gambling game. /starhall minimap: show/hide the minimap button. /starhall key: set the key that opens the window. /starhall options: settings. /starhall check: setup check. /starhall ttt, /starhall ships, /starhall rps: mini-games. /starhall reset: move the window back."])
	end
end

function Starhall_Toggle() ns.UI:Toggle() end

function Starhall_OnAddonCompartmentClick(_, button)
	if button == "RightButton" then ns.OpenOptions() else ns.UI:Toggle() end
end

function Starhall_OnAddonCompartmentEnter(_, frame)
	GameTooltip:SetOwner(frame, "ANCHOR_LEFT")
	GameTooltip:SetText(ns.NAME, 1, 1, 1)
	GameTooltip:AddLine(L["Left-click to open"], 1, 1, 1)
	GameTooltip:AddLine(L["Right-click for settings"], 1, 1, 1)
	GameTooltip:Show()
end

function Starhall_OnAddonCompartmentLeave() GameTooltip:Hide() end
