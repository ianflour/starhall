local _, ns = ...
local L = ns.L

-- Lazy bridge to the ForeverDB data addon (https://github.com/foreverfraddons/forever-db).
-- ForeverDB is LoadOnDemand and several MB in size, so it is deliberately NOT a TOC
-- dependency: it is loaded the first time a lookup is actually needed (e.g. hovering an
-- attunement), never in combat, and never at login. CurseForge still installs it for
-- players because it is a required dependency in .pkgmeta.
local FDB = {}
ns.FDB = FDB

local ADDON = "ForeverDB"

-- Returns the ForeverDB global, loading the addon on first use. nil if unavailable.
function FDB.Get()
	if FDB.db then return FDB.db end
	if type(ForeverDB) == "table" and ForeverDB.quest then -- already loaded by another addon
		FDB.db = ForeverDB
		return FDB.db
	end
	if FDB.failed or InCombatLockdown() then return nil end
	local loaded, reason = C_AddOns.LoadAddOn(ADDON)
	if loaded and type(ForeverDB) == "table" then
		FDB.db = ForeverDB
	else
		FDB.failed = reason or "UNKNOWN"
	end
	return FDB.db
end

---------------------------------------------------------------------------
-- Saved lookups. Loading ForeverDB stops the game for a moment and keeps several MB of
-- tables alive for the garbage collector, so what Starhall reads from it (quest and item
-- names, quest givers, quest chains) is kept in StarhallDB. Later sessions answer from
-- there and load ForeverDB only for something not looked up before. The saved answers
-- belong to one ForeverDB version and race (chains depend on race), so a ForeverDB update
-- starts them over.
---------------------------------------------------------------------------
local cacheKey, filledBy
local function Cache()
	if not ns.db then return nil end
	if not cacheKey then
		local ver = C_AddOns.GetAddOnMetadata(ADDON, "Version") -- readable without loading
		if type(ver) ~= "string" then return nil end
		local _, _, race = UnitRace("player")
		cacheKey = ver .. "/" .. tostring(race)
	end
	local c = ns.db.fdbCache
	-- Answers from another database (only in tests: the real one is loaded once) start over.
	if FDB.db and filledBy and filledBy ~= FDB.db then c = nil end
	if not (c and c.key == cacheKey) then c = { key = cacheKey }; ns.db.fdbCache = c end
	return c
end

-- A saved answer, or `compute(db)` with ForeverDB loaded (and then saved; nothing found is
-- saved as false, so it isn't looked up again). nil when it isn't saved and can't load.
local function Lookup(kind, id, compute)
	local c = Cache()
	local t = c and c[kind]
	local v = t and t[id]
	if v ~= nil then return v or nil end
	local db = FDB.Get()
	if not db then return nil end
	filledBy = db
	v = compute(db)
	if c then
		c[kind] = c[kind] or {}
		if v == nil then c[kind][id] = false else c[kind][id] = v end
	end
	return v
end
FDB.Lookup = Lookup -- tests

-- Whether lookups can give answers (saved ones or by loading ForeverDB).
function FDB.Available()
	if FDB.db then return true end
	return not FDB.failed and C_AddOns.GetAddOnMetadata(ADDON, "Version") ~= nil
end

-- Why there is no data, in words, for tooltips.
function FDB.Status()
	if FDB.db then return nil end
	if FDB.failed == "MISSING" then return L["Install ForeverDB for quest and item details."] end
	if FDB.failed == "DISABLED" then return L["Enable ForeverDB for quest and item details."] end
	if FDB.failed then return L["ForeverDB could not be loaded ("] .. tostring(FDB.failed) .. ")." end
	if InCombatLockdown() then return L["Details are available out of combat."] end
	return nil
end

-- The game's (localized) title first; ForeverDB's English name when the game has none.
function FDB.QuestName(id)
	local name = Lookup("qn", id, function(db)
		local q = db.quest and db.quest[id]
		return q and (q[1] or "") or nil
	end)
	if not name then return nil end -- not a known quest
	return ns.QuestName(id) or name
end

-- name, quality, icon
function FDB.Item(id)
	local it = Lookup("it", id, function(db)
		local e = db.item and db.item[id]
		return e and { e[1], e[2], e[8] } or nil
	end)
	if not it then return nil end
	return ns.ItemName(id) or it[1], it[2], it[3]
end

-- Item a recipe (spell) makes, for recipes outside Starhall's catalogue. nil for enchants.
function FDB.CraftedItem(spell)
	return Lookup("sm", spell, function(db)
		local v = db.smake and db.smake[spell]
		return type(v) == "number" and v or nil
	end)
end

-- Whether a quest is available to the player's race (qx field 1 = races mask, 0/nil = all).
function FDB.QuestForMe(id)
	local db = FDB.Get()
	local qx = db and db.qx and db.qx[id]
	local mask = qx and qx[1]
	if type(mask) ~= "number" or mask == 0 then return true end
	local _, _, raceID = UnitRace("player")
	return raceID ~= nil and bit.band(mask, bit.lshift(1, raceID - 1)) ~= 0
end

-- Ordered prerequisite chain ending in `finalId` (qx field 3 = any-of, 4 = all-of).
function FDB.QuestChain(finalId)
	local db = FDB.Get()
	if not (db and db.qx) then return nil end
	local out, seen = {}, {}
	local function Walk(id, depth)
		if seen[id] or depth > 25 then return end
		seen[id] = true
		local qx = db.qx[id]
		if qx then
			local any = type(qx[3]) == "table" and qx[3] or (type(qx[3]) == "number" and { qx[3] }) or nil
			if any then
				local pick
				for _, p in ipairs(any) do if FDB.QuestForMe(p) then pick = p break end end
				if pick then Walk(pick, depth + 1) end
			end
			if type(qx[4]) == "table" then
				for _, p in ipairs(qx[4]) do Walk(p, depth + 1) end
			end
		end
		out[#out + 1] = id
	end
	Walk(finalId, 0)
	return out
end

-- Who gives a quest (creature or object name), or nil.
function FDB.QuestGiver(id)
	return Lookup("qg", id, function(db)
		local g = db.qg and db.qg[id] and db.qg[id][1]
		if type(g) ~= "string" then return nil end
		local kind, gid = g:sub(1, 1), tonumber(g:sub(2))
		if kind == "c" then return db.npc and db.npc[gid] and db.npc[gid][1] end
		if kind == "o" then return db.obj and db.obj[gid] and db.obj[gid][1] end
		return nil
	end)
end

-- The player's chain leading to a quest (only when there is more than the quest itself):
-- { chain = quest IDs in order, done = steps done, next = index of the first open step,
--   step = the open step in the quest log (see ns.QuestStep) or nil }.
function FDB.ChainInfo(id)
	local chain = Lookup("ch", id, function() return FDB.QuestChain(id) or {} end)
	if not chain or #chain < 2 then return nil end
	local done, nextStep = 0, nil
	for i, q in ipairs(chain) do
		if ns.QuestDone and ns.QuestDone(q) then done = done + 1 elseif not nextStep then nextStep = i end
	end
	return { chain = chain, done = done, next = nextStep, step = ns.QuestStep and ns.QuestStep(chain) or nil }
end
