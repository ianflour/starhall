local _, ns = ...
local W = ns.W
local L = ns.L

-- Characters tab: level, item level, GearScore, talent specs and attunements.
-- (Professions and raid recipes have their own tab: Professions.lua.)
-- Every member's client reports only its own character; others receive it via sync.
local Chars = { sort = { key = "name", asc = true }, filter = nil }
ns.Chars = Chars
ns.Pages = ns.Pages or {}
ns.Pages.Chars = Chars

---------------------------------------------------------------------------
-- Attunements. Source: Blizzard's "WoW Forever Raid Overview" (Oct 20, 2026):
-- Barrow Deeps (10) and Hyjal Summit (20) have no attunement; Onyxia's Lair (40)
-- needs the Drakefire Amulet in your bags, earned via a faction-specific chain.
-- The Brooch of the Wardens opens Vord'anaar Prison, the last Barrow Deeps bosses (Dec 2026
-- guides, bald.gg and tkgaming.gg; item and quest IDs from the client's tables and QuestieDB).
-- Only raid and end-game attunements are listed, not dungeon keys. Molten Core isn't open
-- on Forever yet, so its attunement isn't listed.
--
-- A character counts as attuned if ANY item is owned (bags/bank) or ANY final quest
-- is completed. `quests` are the final quests of each faction's chain; ForeverDB
-- (loaded on demand) expands them into the full chain to show step progress.
-- Add future raids/keys here when Blizzard announces them.
---------------------------------------------------------------------------
-- Tier 0.5 (Dungeon Set 2 upgrade): Deliana/Mokvar -> Anthion -> Bodley -> Lord Valthalak
-- -> "Saving the Best for Last". 29 steps in order; each step lists every quest ID of that
-- step (per class/faction, and the later re-releases ForeverDB also lists), because which
-- IDs the Forever server uses isn't known: a step is done when any of them is. Taken from
-- ForeverDB's quest data (prerequisite chain of "Saving the Best for Last").
local T05_STEPS = {
	{ 8905, 8906, 8907, 8908, 8909, 8910, 8911, 8912, 8913, 8914, 8915, 8916, 8917, 8918, 8919, 8920, 84147, 84148, 84149, 84150, 84151, 84152, 84153, 84154, 84155, 84156, 84157, 84158, 84159, 84160, 84161, 84162, 97411, 97447 }, -- An Earnest Proposition
	{ 8922, 8923 }, -- A Supernatural Device
	{ 8921 }, -- The Ectoplasmic Distiller
	{ 8924 }, -- Hunting for Ectoplasm
	{ 8925 }, -- A Portable Power Source
	{ 8928 }, -- A Shifty Merchant
	{ 8977 }, -- Return to Deliana
	{ 8926, 8927, 8931, 8932, 8933, 8934, 8935, 8936, 8937, 8938, 8939, 8940, 8941, 8942, 8943, 8944, 84163, 84164, 84165, 84166, 84167, 84168, 84169, 84170, 84171, 84172, 84173, 84174, 84175, 84176, 84177, 84178, 97412, 97448 }, -- Just Compensation
	{ 8929, 8930 }, -- In Search of Anthion
	{ 8945 }, -- Dead Man's Plea
	{ 8946 }, -- Proof of Life
	{ 8947 }, -- Anthion's Strange Request
	{ 8948 }, -- Anthion's Old Friend
	{ 8949 }, -- Falrin's Vendetta
	{ 8950 }, -- The Instigator's Enchantment
	{ 9015 }, -- The Challenge
	{ 8951, 8952, 8953, 8954, 8955, 8956, 8957, 8958, 8959, 9016, 9017, 9018, 9019, 9020, 9021, 9022, 9030, 84179, 84180, 84181, 84182, 84183, 84184, 84185, 84186, 84187, 84188, 84189, 84190, 84191, 84192, 84193, 84194, 97413, 97449 }, -- Anthion's Parting Words
	{ 8960, 9032 }, -- Bodley's Unfortunate Fate
	{ 8961 }, -- Three Kings of Flame
	{ 8962, 8963, 8964, 8965 }, -- Components of Importance
	{ 8966, 8967, 8968, 8969 }, -- The Left Piece of Lord Valthalak's Amulet
	{ 8970 }, -- I See Alcaz Island In Your Future...
	{ 8985, 8986, 8987, 8988 }, -- More Components of Importance
	{ 8989, 8990, 8991, 8992 }, -- The Right Piece of Lord Valthalak's Amulet
	{ 8994 }, -- Final Preparations
	{ 8995 }, -- Mea Culpa, Lord Valthalak
	{ 8996 }, -- Return to Bodley
	{ 8997, 8998 }, -- Back to the Beginning
	{ 8999, 9000, 9001, 9002, 9003, 9004, 9005, 9006, 9007, 9008, 9009, 9010, 9011, 9012, 9013, 9014, 84195, 84196, 84197, 84198, 84199, 84200, 84201, 84202, 84203, 84204, 84205, 84206, 84207, 84208, 84209, 84210, 97414, 97450 }, -- Saving the Best for Last
}

ns.ATTUNEMENTS = {
	{
		key = "ONY", short = "Ony", name = L["Onyxia's Lair"], raid = true,
		items = { 16309 },          -- Drakefire Amulet
		quests = { 6502, 6602 },    -- Alliance "Drakefire Amulet" / Horde "Blood of the Black Dragon Champion"
		mapID = 249,                -- instance map: its name comes from the game
		-- %s: the first item's name, from the game by item ID.
		note = "Every raid member needs %s in their bags (it does not need to be equipped).",
		noteFallback = "Drakefire Amulet",
	},
	{
		key = "BWD", short = "Brooch", name = L["Vord'anaar Prison (Barrow Deeps)"], raid = true,
		items = { 277136 },         -- Brooch of the Wardens
		quests = { 96265, 96266 },  -- "Secret of the Barrow Deeps" (started by the Corrupted Gemstone)
		note = "%s opens Vord'anaar Prison with the last Barrow Deeps bosses. Bosses 1-5 drop shards for a Corrupted Gemstone: bring it to Thera Duskwhisper (Winterspring) with the Intricate Filigree, sold at Honored with The Watchers.",
		noteFallback = "Brooch of the Wardens",
	},
	{
		key = "T05", short = "T0.5", name = L["Tier 0.5 (Dungeon Set 2)"],
		steps = T05_STEPS,          -- explicit chain (see above), no ForeverDB needed
		note = "The quest chain that upgrades Dungeon Set 1 to Dungeon Set 2, from Deliana (Ironforge) or Mokvar (Orgrimmar).",
		labels = { "Finished", "In progress", "Not started" },
	},
}

-- Attunement texts with the game's own names: the instance by map ID, items by item ID.
function ns.AttNote(a)
	if not a.items then return L[a.note] end
	return L[a.note]:format(ns.ItemName(a.items[1]) or a.noteFallback)
end
local function AttNames()
	for _, a in ipairs(ns.ATTUNEMENTS) do
		local zone = a.mapID and GetRealZoneText and GetRealZoneText(a.mapID)
		if type(zone) == "string" and zone ~= "" then a.name = zone end
	end
end
AttNames()

---------------------------------------------------------------------------
-- Collecting the player's own data
---------------------------------------------------------------------------
local function QuestDone(id)
	return C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted and C_QuestLog.IsQuestFlaggedCompleted(id) or false
end
ns.QuestDone = QuestDone

local function ItemCount(id)
	if C_Item and C_Item.GetItemCount then return C_Item.GetItemCount(id, true) or 0 end
	---@diagnostic disable-next-line: deprecated
	return GetItemCount and GetItemCount(id, true) or 0 -- older clients
end

local function AnyDone(ids)
	for _, q in ipairs(ids) do if QuestDone(q) then return true end end
	return false
end

local function IsAttuned(a)
	for _, i in ipairs(a.items or {}) do if ItemCount(i) > 0 then return true end end
	if a.quests and AnyDone(a.quests) then return true end
	if a.steps and AnyDone(a.steps[#a.steps]) then return true end -- the last step is the end
	return false
end

-- The player's quest chain for an attunement. Cached in SavedVariables per ForeverDB
-- version, so ForeverDB is only loaded when the cache is missing AND allowLoad is set.
---@return number[]?
local function ChainFor(a, allowLoad)
	if not a.quests then return nil end
	local ver = C_AddOns.GetAddOnMetadata("ForeverDB", "Version") -- readable without loading
	if not ver then return nil end
	local _, _, raceID = UnitRace("player")
	local key = a.key .. "-" .. tostring(raceID)
	---@type table<string, any>?
	local cache = ns.db.chains
	if cache and cache.ver == ver and cache[key] then return cache[key] end
	if not allowLoad or not ns.FDB.Get() then return nil end
	if not (cache and cache.ver == ver) then cache = { ver = ver }; ns.db.chains = cache end
	local final
	for _, q in ipairs(a.quests) do if ns.FDB.QuestName(q) and ns.FDB.QuestForMe(q) then final = q break end end
	cache[key] = final and ns.FDB.QuestChain(final) or {}
	return cache[key]
end

local function Readable(v) return not (issecretvalue and issecretvalue(v)) end

local function InQuestLog(id)
	if C_QuestLog.GetLogIndexForQuestID then return C_QuestLog.GetLogIndexForQuestID(id) ~= nil end
	if C_QuestLog.IsOnQuest then return C_QuestLog.IsOnQuest(id) end
	return false
end

-- The step a character is on: first chain quest that is in the quest log.
-- Returns { questID, title, objectives text, readyToTurnIn } or nil.
local function CurrentStep(chain)
	for _, q in ipairs(chain) do
		if not QuestDone(q) and InQuestLog(q) then
			local title = C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(q)
			local parts, ready = {}, true
			for _, o in ipairs(C_QuestLog.GetQuestObjectives and C_QuestLog.GetQuestObjectives(q) or {}) do
				if Readable(o.text) and o.text and o.text ~= "" then parts[#parts + 1] = o.text end
				if not o.finished then ready = false end
			end
			if C_QuestLog.IsComplete and C_QuestLog.IsComplete(q) then ready = true end
			return { q, Readable(title) and title or "", table.concat(parts, ", "):sub(1, 120), ready }
		end
	end
end
ns.QuestStep = CurrentStep

-- Explicit step list: steps done (any ID of a step) and the step in the quest log.
local function StepProgress(a, done)
	local n, cur = 0, nil
	for _, step in ipairs(a.steps) do
		if done or AnyDone(step) then n = n + 1
		elseif not cur then cur = CurrentStep(step) end
	end
	return n, cur
end

local function CollectAttunements()
	local att, prog = {}, {}
	for _, a in ipairs(ns.ATTUNEMENTS) do
		local done = IsAttuned(a)
		if done then att[#att + 1] = a.key end
		if a.steps then
			local n, cur = StepProgress(a, done)
			if n > 0 or cur then prog[a.key] = { n, #a.steps, cur } end
		else
		-- Without a cached ForeverDB chain, still look for the final quests in the log.
		local chain = ChainFor(a, false)
		local steps = (chain and #chain > 0) and chain or a.quests
		local n = 0
		if chain and #chain > 0 then
			if done then n = #chain else for _, q in ipairs(chain) do if QuestDone(q) then n = n + 1 end end end
		end
		local cur = not done and steps and CurrentStep(steps) or nil
		if (chain and #chain > 0) or cur then
			prog[a.key] = { n, chain and #chain or 0, cur }
		end
		end
	end
	return att, prog
end

-- Each profession: { name, rank, maxRank, icon or 0, primary, skill line ID or 0 }
local function CollectProfessions()
	local out = {}
	if GetProfessions and GetProfessionInfo then
		local p1, p2, arch, fish, cook = GetProfessions()
		local slots = { { index = p1, primary = true }, { index = p2, primary = true }, { index = cook }, { index = fish }, { index = arch } }
		for _, s in ipairs(slots) do
			if s.index then
				local name, icon, rank, max, _, _, line = GetProfessionInfo(s.index)
				if name then out[#out + 1] = { name, rank or 0, max or 0, icon or 0, s.primary or false, line or 0 } end
			end
		end
	elseif GetNumSkillLines and GetSkillLineInfo then -- classic-style fallback
		local section
		for i = 1, GetNumSkillLines() do
			local name, isHeader, _, rank, _, _, max = GetSkillLineInfo(i)
			if isHeader then
				section = name
			elseif section == TRADE_SKILLS or section == SECONDARY_SKILLS then
				out[#out + 1] = { name, rank or 0, max or 0, 0, section == TRADE_SKILLS, 0 }
			end
		end
	end
	return out
end

local function ItemLevel()
	if GetAverageItemLevel then
		local _, equipped = GetAverageItemLevel()
		return math.floor((equipped or 0) + 0.5)
	end
	return 0
end

---------------------------------------------------------------------------
-- Specializations. On Forever a class has one talent tree whose three trait
-- groups are the classic trees; the "spec" is the tree with the most points.
-- With Dual Specialization learned there are two spec groups, each with its
-- own build. Same reading as LibSpecialization (Forever) and Forever's own UI.
-- Result: { a = active group, n = { tree names }, g = { { pts1, pts2, pts3, role }, ... } }
---------------------------------------------------------------------------
-- Role of each Forever tree, by trait group ID (from LibSpecialization).
local TREE_ROLE = {
	[11582] = "DAMAGER", [11594] = "DAMAGER", [11601] = "DAMAGER",  -- Mage
	[11328] = "DAMAGER", [11347] = "TANK", [11340] = "HEALER",      -- Druid (Feral: see below)
	[11372] = "DAMAGER", [11371] = "DAMAGER", [11370] = "DAMAGER",  -- Hunter
	[11486] = "HEALER", [11541] = "TANK", [11559] = "DAMAGER",      -- Paladin
	[11608] = "HEALER", [11615] = "HEALER", [11622] = "DAMAGER",    -- Priest
	[11580] = "DAMAGER", [11573] = "DAMAGER", [11572] = "DAMAGER",  -- Rogue
	[11326] = "DAMAGER", [11363] = "DAMAGER", [11362] = "HEALER",   -- Shaman
	[11629] = "DAMAGER", [11636] = "DAMAGER", [11637] = "DAMAGER",  -- Warlock
	[11650] = "DAMAGER", [11657] = "DAMAGER", [11670] = "TANK",     -- Warrior
}
local FERAL_GROUP, SHREDDING_ATTACKS_NODE = 11347, 104945 -- 3/3 Shredding Attacks = cat (DPS), else bear

local function ReadBuild(configID)
	local info = C_Traits.GetConfigInfo(configID)
	local treeID = info and info.treeIDs and info.treeIDs[1]
	if not treeID then return nil end
	local groups = C_Traits.GetGroupDisplayInfoByTreeID(treeID)
	if type(groups) ~= "table" or #groups == 0 then return nil end
	table.sort(groups, function(a, b) return (a.orderIndex or 0) < (b.orderIndex or 0) end)
	local ids, names = {}, {}
	for i, g in ipairs(groups) do ids[i], names[i] = g.groupID, g.displayName or "" end
	local spent = {}
	for _, gi in ipairs(C_Traits.GetGroupCurrencyInfo(configID, ids) or {}) do
		local c = gi.currencyInfos and gi.currencyInfos[1]
		if c and type(c.spent) == "number" then spent[gi.traitNodeGroupID] = c.spent end
	end
	local build, best, bestID = {}, 0, nil
	for i, id in ipairs(ids) do
		build[i] = spent[id] or 0
		if build[i] > best then best, bestID = build[i], id end
	end
	local role = bestID and TREE_ROLE[bestID] or ""
	if bestID == FERAL_GROUP then
		local node = C_Traits.GetNodeInfo(configID, SHREDDING_ATTACKS_NODE)
		if node and node.maxRanks == 3 and node.ranksPurchased == 3 then role = "DAMAGER" end
	end
	build[#ids + 1] = role
	return build, names
end

local function ReadSpecs()
	if not (C_ClassTalents and C_ClassTalents.GetActiveConfigID and C_Traits and C_Traits.GetGroupDisplayInfoByTreeID) then return nil end
	local SI = C_SpecializationInfo
	local active = SI and SI.GetActiveSpecGroup and SI.GetActiveSpecGroup() or 1
	local count = GetNumSpecGroups and GetNumSpecGroups(false) or 1
	local out = { a = active, g = {} }
	for group = 1, math.max(1, math.min(count, 2)) do
		local configID = SI and SI.GetCombatConfigIDForSpecGroup and SI.GetCombatConfigIDForSpecGroup(group)
		if not configID and group == active then configID = C_ClassTalents.GetActiveConfigID() end
		local build, names = nil, nil
		if configID then build, names = ReadBuild(configID) end
		out.g[group] = build or false
		if names then out.n = names end
	end
	if not out.n then return nil end -- talent data not loaded yet
	return out
end

local function CollectSpecs()
	local ok, specs = pcall(ReadSpecs)
	return ok and specs or nil
end

-- GearScore, using the GearScoreLite formula players know from the GearScore addon.
local GS_SLOT_MOD = {
	INVTYPE_RELIC = 0.3164, INVTYPE_TRINKET = 0.5625, INVTYPE_2HWEAPON = 2.0, INVTYPE_WEAPONMAINHAND = 1.0,
	INVTYPE_WEAPONOFFHAND = 1.0, INVTYPE_RANGED = 0.3164, INVTYPE_THROWN = 0.3164, INVTYPE_RANGEDRIGHT = 0.3164,
	INVTYPE_SHIELD = 1.0, INVTYPE_WEAPON = 1.0, INVTYPE_HOLDABLE = 1.0, INVTYPE_HEAD = 1.0, INVTYPE_NECK = 0.5625,
	INVTYPE_SHOULDER = 0.75, INVTYPE_CHEST = 1.0, INVTYPE_ROBE = 1.0, INVTYPE_WAIST = 0.75, INVTYPE_LEGS = 1.0,
	INVTYPE_FEET = 0.75, INVTYPE_WRIST = 0.5625, INVTYPE_HAND = 0.75, INVTYPE_FINGER = 0.5625, INVTYPE_CLOAK = 0.5625,
}
local GS_FORMULA = {
	A = { [4] = { 91.45, 0.65 }, [3] = { 81.375, 0.8125 }, [2] = { 73.0, 1.0 } },        -- item level > 120
	B = { [4] = { 26.0, 1.2 }, [3] = { 0.75, 1.8 }, [2] = { 8.0, 2.0 }, [1] = { 0.0, 2.25 } }, -- item level <= 120
}
local GS_SLOTS = { 1, 2, 3, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18 }

local function ItemScore(link)
	---@diagnostic disable-next-line: deprecated
	local GetInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo -- older clients
	local _, _, rarity, ilvl, _, _, _, _, equipLoc = GetInfo(link)
	if not rarity then return nil end -- not cached yet
	local scale = 1
	if rarity == 5 then scale, rarity = 1.3, 4
	elseif rarity == 0 or rarity == 1 then scale, rarity = 0.005, 2
	elseif rarity == 7 then rarity, ilvl = 3, 187.05 end
	local mod = GS_SLOT_MOD[equipLoc]
	if not mod or rarity < 2 or rarity > 4 then return 0, equipLoc end
	local f = (ilvl > 120 and GS_FORMULA.A or GS_FORMULA.B)[rarity]
	return math.max(0, math.floor((ilvl - f[1]) / f[2] * mod * 1.8618 * scale)), equipLoc
end

-- Returns the score and whether every equipped item's info was available.
local function GearScore()
	local total, complete, scores, locs = 0, true, {}, {}
	for _, slot in ipairs(GS_SLOTS) do
		local link = GetInventoryItemLink("player", slot)
		if link then
			local s, loc = ItemScore(link)
			if s then scores[slot], locs[slot] = s, loc else complete = false end
		end
	end
	local _, class = UnitClass("player")
	if class == "HUNTER" then
		if scores[16] then scores[16] = math.floor(scores[16] * 0.3164) end
		if scores[17] then scores[17] = math.floor(scores[17] * 0.3164) end
		if scores[18] then scores[18] = math.floor(scores[18] * 5.3224) end
	end
	if locs[16] == "INVTYPE_2HWEAPON" and locs[17] == "INVTYPE_2HWEAPON" then -- Titan's Grip
		scores[16], scores[17] = math.floor(scores[16] * 0.5), math.floor(scores[17] * 0.5)
	end
	for _, s in pairs(scores) do total = total + s end
	return total, complete
end

-- Raid IDs I'm saved to (raids only), for the guild's raid ID overview in the Raids &
-- Events tab: { raid, lockout ID, bosses killed, bosses, expires (server epoch),
-- difficulty, size, { killed boss names }, instance ID, game language, { killed boss positions } }.
-- The ID is the same for everyone saved together. Names are in the sender's language; the instance
-- ID and boss positions let every client show the raid and bosses in its own language.
local readable = canaccessvalue or function(v) return not (issecretvalue and issecretvalue(v)) end
function Chars.CollectLockouts()
	local out = {}
	if not (GetNumSavedInstances and GetSavedInstanceInfo) then return out end
	local now = ns.Now()
	for i = 1, GetNumSavedInstances() do
		local name, id, reset, _, locked, extended, _, isRaid, size, diff, total, killed, _, instanceID = GetSavedInstanceInfo(i)
		if readable(name) and readable(id) and readable(reset) and type(name) == "string" and type(id) == "number"
			and isRaid and (locked or extended) and type(reset) == "number" and reset > 0 then
			local dead, deadAt = {}, {}
			if GetSavedInstanceEncounterInfo then
				for j = 1, tonumber(total) or 0 do
					local boss, _, isKilled = GetSavedInstanceEncounterInfo(i, j)
					if isKilled and readable(isKilled) then
						deadAt[#deadAt + 1] = j
						if type(boss) == "string" and readable(boss) then dead[#dead + 1] = boss end
					end
				end
			end
			local inst = readable(instanceID) and tonumber(instanceID) or 0
			out[#out + 1] = { name, id, tonumber(killed) or 0, tonumber(total) or 0, now + reset, diff or "", tonumber(size) or 0, dead,
				inst, ns.GameLocale(), deadAt }
		end
	end
	table.sort(out, function(a, b) return a[1] < b[1] end)
	return out
end

-- My own client's boss names for a raid instance I'm saved to: { [position] = name }, or nil.
function Chars.MyBossNames(instanceID)
	if not (instanceID and instanceID > 0 and GetNumSavedInstances and GetSavedInstanceInfo and GetSavedInstanceEncounterInfo) then return nil end
	for i = 1, GetNumSavedInstances() do
		local inst, total = select(14, GetSavedInstanceInfo(i)), select(11, GetSavedInstanceInfo(i))
		if readable(inst) and inst == instanceID then
			local names = {}
			for j = 1, tonumber(total) or 0 do
				local boss = GetSavedInstanceEncounterInfo(i, j)
				if type(boss) == "string" and readable(boss) then names[j] = boss end
			end
			return names
		end
	end
end

-- Honor rank ---------------------------------------------------------------
-- The game shows an addon the rank of the players it can see (you, your target, the one under the
-- mouse, your group). Members with Starhall share their own; for the others the rank seen last is kept.
local function RankOf(unit)
	if not (UnitPVPRank and GetPVPRankInfo and UnitExists(unit)) then return nil end
	local ok, id = pcall(UnitPVPRank, unit)
	if not ok or type(id) ~= "number" or not readable(id) then return nil end
	local _, number = GetPVPRankInfo(id, unit)
	if number ~= nil and not readable(number) then return nil end
	number = tonumber(number) or 0
	return (number >= 0 and number <= 14) and math.floor(number) or 0
end
Chars.RankOf = RankOf -- tests

function Chars.RankName(number)
	if not (number and number > 0) then return nil end
	if GetPVPRankInfo then
		local ok, name = pcall(GetPVPRankInfo, number + 4, "player") -- rank ids 5-18 are ranks 1-14
		if ok and type(name) == "string" and name ~= "" then return name end
	end
	return (L["Rank %d"]):format(number)
end

function Chars.RankIcon(number, size)
	if not (number and number > 0) then return "" end
	return ("|TInterface\\PvPRankBadges\\PvPRank%02d:%d:%d|t"):format(number, size or 14, size or 14)
end

-- A member's rank and where it comes from: their own addon (exact, any age) or last seen up close.
function Chars.Rank(name, c)
	if c and c.pvp ~= nil and c.by == name then return c.pvp, c.u, false end
	local seen = ns.g and ns.g.seenPvp and ns.g.seenPvp[name]
	if seen then return seen[1], seen[2], true end
	return nil
end

local function SeeRank(unit)
	if not (ns.g and UnitIsPlayer(unit) and UnitIsInMyGuild and UnitIsInMyGuild(unit)) then return end
	if UnitIsUnit(unit, "player") then return end
	local name, realm = UnitName(unit)
	-- Mouseover and group units can give secret names in instances: skip those.
	if not (name and readable(name)) then return end
	if realm ~= nil and not readable(realm) then realm = nil end
	local full = ns.FullName((realm and realm ~= "") and (name .. "-" .. realm) or name)
	if not full then return end
	local c = ns.g.chars[full]
	if c and c.pvp ~= nil then return end -- they share it themselves
	local rank = RankOf(unit)
	if rank == nil then return end
	local seen = ns.g.seenPvp[full]
	if seen and seen[1] == rank and ns.Now() - seen[2] < 300 then return end
	ns.g.seenPvp[full] = { rank, ns.Now() }
	ns.Fire("DATA")
end
Chars.SeeRank = SeeRank -- tests

local function Fingerprint(c)
	---@type (string|number)[]
	local parts = { c.level, c.ilvl, c.gs or 0, "p" .. (c.pvp or 0) }
	for _, p in ipairs(c.profs) do parts[#parts + 1] = p[1] .. p[2] .. "/" .. p[3] end
	for _, k in ipairs(c.att) do parts[#parts + 1] = k end
	for k, p in pairs(c.prog or {}) do
		local cur = p[3]
		parts[#parts + 1] = k .. p[1] .. "/" .. p[2] .. (cur and (":" .. tostring(cur[1]) .. tostring(cur[3]) .. tostring(cur[4])) or "")
	end
	local sp = c.spec
	if sp then
		parts[#parts + 1] = "s" .. sp.a .. table.concat(sp.n, "/")
		for _, b in ipairs(sp.g) do parts[#parts + 1] = b and table.concat(b, "/") or "-" end
	end
	for _, r in ipairs(c.rcp or {}) do
		parts[#parts + 1] = "r" .. r[1] .. (r[2] and "+" or "-") .. table.concat(r, "/", 3)
	end
	parts[#parts + 1] = "o" .. table.concat(c.own or {}, "/")
	for _, l in ipairs(c.lock or {}) do parts[#parts + 1] = "l" .. l[1] .. l[2] .. "/" .. l[3] end
	parts[#parts + 1] = "q" .. table.concat(c.rq or {}, "/")
	parts[#parts + 1] = "f" .. table.concat(c.rep or {}, "/")
	return table.concat(parts, ",")
end

-- What changed since the last check. Only those parts are read again: a bag update reads
-- the bags, not talents, gear and recipes too (all of it in one frame showed as a hitch).
local dirty = { all = true }
local SECTION_OF = {
	PLAYER_EQUIPMENT_CHANGED = "gear", SKILL_LINES_CHANGED = "profs", PLAYER_LEVEL_UP = "gear",
	QUEST_TURNED_IN = "att", QUEST_ACCEPTED = "att", QUEST_REMOVED = "att", QUEST_LOG_UPDATE = "att",
	BAG_UPDATE_DELAYED = "own", UPDATE_INSTANCE_INFO = "lock", UPDATE_FACTION = "rep",
	TRAIT_CONFIG_UPDATED = "spec", ACTIVE_TALENT_GROUP_CHANGED = "spec", PLAYER_TALENT_UPDATE = "spec",
}
Chars.SECTION_OF = SECTION_OF -- tests
local sentSnap, sentPrint -- the last snapshot sent, and its fingerprint

function Chars.Broadcast(force)
	if (ns.Demo and ns.Demo.active) then return end
	local me = ns.Me()
	if not (ns.g and me) then return end
	local cur = ns.g.chars[me]
	local all = force or dirty.all or not cur or cur.by ~= me
	local function Need(section) return all or dirty[section] end
	local snap = { level = UnitLevel("player"), ilvl = ItemLevel(), u = ns.Now(), by = me, pvp = RankOf("player") or 0 }
	if Need("att") then
		snap.att, snap.prog = CollectAttunements()
		snap.rq = ns.Prep.CollectQuests() -- Raid Prep quests done
	else
		snap.att, snap.prog, snap.rq = cur.att, cur.prog, cur.rq
	end
	if Need("rep") then snap.rep = ns.Prep.CollectReps() else snap.rep = cur.rep end
	if Need("gear") then
		local gs, complete = GearScore()
		snap.gs = gs
		if not complete then Chars.ScheduleRetry() end -- some item info not cached yet
	else
		snap.gs = cur.gs
	end
	if Need("profs") then
		snap.profs = CollectProfessions()
		snap.rcp = ns.Recipes.Collect(snap.profs)
	else
		snap.profs, snap.rcp = cur.profs, cur.rcp
	end
	if Need("spec") then snap.spec = CollectSpecs() else snap.spec = cur.spec end
	if Need("own") then snap.own = ns.Prep.Collect(cur and cur.own) else snap.own = cur.own end
	if Need("lock") then snap.lock = Chars.CollectLockouts() else snap.lock = cur.lock end
	wipe(dirty)
	local fp = Fingerprint(snap)
	local before = (cur == sentSnap and sentPrint) or (cur and Fingerprint(cur))
	if not force and before == fp then return end
	ns.g.chars[me] = snap
	sentSnap, sentPrint = snap, fp
	ns.Comm.Send("GUILD", ns.Comm.EncChar(me, snap))
	ns.Fire("DATA")
end

-- Throttled: equipment swaps, bag, quest log and talent updates fire in bursts. At most one
-- check every 10 s, and Broadcast only sends when something actually changed.
-- Never collects in combat: the check waits until combat ends.
local timer, afterCombat
local function Schedule(section)
	if section then dirty[section] = true end -- nil: just run the pending check
	if timer then return end
	timer = C_Timer.NewTimer(10, function()
		timer = nil
		if InCombatLockdown() then afterCombat = true return end
		Chars.Broadcast(false)
	end)
end

function Chars.RequestUpdate() Schedule("profs") end -- e.g. after a profession window scan

-- Item info arrives asynchronously after login; retry a few times for a complete GearScore.
local retries = 0
function Chars.ScheduleRetry()
	if retries >= 5 then return end
	retries = retries + 1
	Schedule("gear")
end

function Chars.Init()
	ns.Recipes.Init()
	local f = CreateFrame("Frame")
	for _, e in ipairs({ "PLAYER_EQUIPMENT_CHANGED", "SKILL_LINES_CHANGED", "PLAYER_LEVEL_UP", "QUEST_TURNED_IN",
		"BAG_UPDATE_DELAYED", "QUEST_ACCEPTED", "QUEST_REMOVED", "QUEST_LOG_UPDATE",
		"TRAIT_CONFIG_UPDATED", "ACTIVE_TALENT_GROUP_CHANGED", "PLAYER_TALENT_UPDATE",
		"UPDATE_INSTANCE_INFO", "BOSS_KILL", "UPDATE_FACTION", "PLAYER_PVP_RANK_CHANGED",
		"PLAYER_TARGET_CHANGED", "UPDATE_MOUSEOVER_UNIT", "GROUP_ROSTER_UPDATE" }) do
		pcall(f.RegisterEvent, f, e) -- tolerate events a client build doesn't have
	end
	f:RegisterEvent("PLAYER_REGEN_ENABLED")
	if RequestRaidInfo then RequestRaidInfo() end -- my raid IDs, for the guild overview
	f:SetScript("OnEvent", function(_, event)
		if event == "PLAYER_TARGET_CHANGED" then SeeRank("target")
		elseif event == "UPDATE_MOUSEOVER_UNIT" then SeeRank("mouseover")
		elseif event == "GROUP_ROSTER_UPDATE" then
			if not InCombatLockdown() then
				local prefix, count = IsInRaid() and "raid" or "party", IsInRaid() and GetNumGroupMembers() or GetNumSubgroupMembers()
				for i = 1, count do SeeRank(prefix .. i) end
			end
		elseif event == "BOSS_KILL" then
			if RequestRaidInfo then RequestRaidInfo() end -- the new kill arrives with UPDATE_INSTANCE_INFO
		elseif event ~= "PLAYER_REGEN_ENABLED" then Schedule(SECTION_OF[event])
		elseif afterCombat then afterCombat = false; Schedule() end
	end)
end

-- Called when the Characters tab is opened: the one moment chain data is "needed".
-- Loads ForeverDB only if this character's chains aren't cached yet.
function Chars.EnsureChains()
	if InCombatLockdown() then return end
	local added = false
	for _, a in ipairs(ns.ATTUNEMENTS) do
		if not ChainFor(a, false) and ChainFor(a, true) then added = true end
	end
	if added then dirty.att = true; Chars.Broadcast(false) end
end

---------------------------------------------------------------------------
-- Formatting helpers
---------------------------------------------------------------------------

-- One spec group's build: lead tree name, role, "31/20/0". nil without points.
local function SpecInfo(sp, group)
	local b = sp and sp.g[group]
	if not b then return nil end
	local n, best, lead = #sp.n, 0, nil
	local pts = {}
	for i = 1, n do
		pts[i] = b[i] or 0
		if pts[i] > best then best, lead = pts[i], i end
	end
	if not lead then return nil end
	return sp.n[lead], b[n + 1] or "", table.concat(pts, "/")
end
Chars.SpecInfo = SpecInfo

-- "[role] Fury (17/34/0)", optionally marked active.
local function SpecLine(sp, group, markActive)
	local name, role, pts = SpecInfo(sp, group)
	if not name then return GRAY_FONT_COLOR:WrapTextInColorCode(L["No talents"]) end
	local text = ns.RoleIcon(role) .. " " .. name .. " " .. GRAY_FONT_COLOR:WrapTextInColorCode("(" .. pts .. ")")
	if markActive and sp.a == group then text = text .. " " .. GREEN_FONT_COLOR:WrapTextInColorCode("active") end
	return text
end

-- Spec column: active spec, plus the other spec's role icon when dual spec is learned.
local function SpecShort(sp)
	if not sp then return "" end
	local name, role = SpecInfo(sp, sp.a)
	local text = name and (ns.RoleIcon(role) .. " " .. name) or ""
	local other = sp.a == 1 and 2 or 1
	local _, otherRole = SpecInfo(sp, other)
	if otherRole then text = text .. GRAY_FONT_COLOR:WrapTextInColorCode(" / ") .. ns.RoleIcon(otherRole) end
	return text
end

local function HasAtt(c, key)
	for _, k in ipairs(c.att or {}) do if k == key then return true end end
	return false
end

-- "Ony" green when attuned, "Ony 7/16" yellow in progress, grey otherwise.
local function AttText(c, a)
	if HasAtt(c, a.key) then return GREEN_FONT_COLOR:WrapTextInColorCode(a.short) end
	local p = c.prog and c.prog[a.key]
	if p and p[2] > 0 and (p[1] > 0 or p[3]) then
		return NORMAL_FONT_COLOR:WrapTextInColorCode(("%s %d/%d"):format(a.short, p[1], p[2]))
	elseif p and p[3] then
		return NORMAL_FONT_COLOR:WrapTextInColorCode(a.short .. " ...")
	end
	return GRAY_FONT_COLOR:WrapTextInColorCode(a.short)
end

-- One light per attunement in the list (the game's own indicator icons):
-- green = done, yellow = in progress, red = not started.
local LIGHT = {
	done = [[|TInterface\COMMON\Indicator-Green:14:14|t]],
	progress = [[|TInterface\COMMON\Indicator-Yellow:14:14|t]],
	none = [[|TInterface\COMMON\Indicator-Red:14:14|t]],
}
local function AttState(c, a)
	if HasAtt(c, a.key) then return "done" end
	local p = c.prog and c.prog[a.key]
	if p and ((p[1] or 0) > 0 or p[3]) then return "progress" end
	return "none"
end
Chars.AttState = AttState -- tests

-- Row tooltip: which light is which, with the step count.
local function AttLightsTooltip(owner, c)
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	GameTooltip:SetText(L["Attunements"], 1, 1, 1)
	for _, a in ipairs(ns.ATTUNEMENTS) do
		local state, p = AttState(c, a), c.prog and c.prog[a.key]
		local status
		if state == "done" then status = GREEN_FONT_COLOR:WrapTextInColorCode(L[a.labels and a.labels[1] or "Attuned"])
		elseif state == "progress" then
			status = NORMAL_FONT_COLOR:WrapTextInColorCode((p and (p[2] or 0) > 0) and ("%d/%d"):format(p[1], p[2]) or L["In progress"])
		else status = RED_FONT_COLOR:WrapTextInColorCode(L[a.labels and a.labels[3] or "Not attuned"]) end
		GameTooltip:AddDoubleLine(LIGHT[state] .. " " .. a.name, status, 1, 1, 1)
	end
	GameTooltip:Show()
end

-- "Now: <quest> - <objectives>" for the step a character is on, from their quest log.
local function CurrentText(c, a)
	local p = c and c.prog and c.prog[a.key]
	local cur = p and type(p[3]) == "table" and p[3]
	if not cur then return nil end
	local title = (type(cur[2]) == "string" and cur[2] ~= "") and cur[2] or (L["Quest "] .. tostring(cur[1]))
	local text = L["Now: "] .. title
	if cur[4] then
		text = text .. " - " .. GREEN_FONT_COLOR:WrapTextInColorCode(L["ready to turn in"])
	elseif type(cur[3]) == "string" and cur[3] ~= "" then
		text = text .. " - " .. cur[3]
	end
	return text
end

function Chars.Summary(c)
	local lines = { (L["Level %d, item level %d, GearScore %d"]):format(c.level or 0, c.ilvl or 0, c.gs or 0) }
	if c.spec then
		local specs = { SpecLine(c.spec, 1, #c.spec.g > 1) }
		if c.spec.g[2] ~= nil then specs[2] = SpecLine(c.spec, 2, true) end
		lines[#lines + 1] = L["Spec: "] .. table.concat(specs, ",  ")
	end
	local profs = {}
	for _, p in ipairs(c.profs or {}) do profs[#profs + 1] = ("%s %d"):format(p[1], p[2]) end
	if #profs > 0 then lines[#lines + 1] = table.concat(profs, ", ") end
	local att = {}
	for _, a in ipairs(ns.ATTUNEMENTS) do att[#att + 1] = AttText(c, a) end
	lines[#lines + 1] = L["Attunements: "] .. table.concat(att, ", ")
	for _, a in ipairs(ns.ATTUNEMENTS) do
		local now = CurrentText(c, a)
		if now then lines[#lines + 1] = a.short .. " " .. now end
	end
	return table.concat(lines, "\n")
end

local function Ago(u)
	local s = ns.Now() - (u or 0)
	if s < 3600 then return (L["%d min ago"]):format(math.max(1, math.floor(s / 60))) end
	if s < 86400 then return (L["%d h ago"]):format(math.floor(s / 3600)) end
	return (L["%d days ago"]):format(math.floor(s / 86400))
end

local READY = "|TInterface\\RaidFrame\\ReadyCheck-Ready:14:14|t"
local NOT_READY = "|TInterface\\RaidFrame\\ReadyCheck-NotReady:14:14|t"

-- Tooltip for one attunement line. First hover is what loads ForeverDB.
local function AttTooltip(owner, a, name)
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	GameTooltip:SetText(a.name, 1, 1, 1)
	if a.note then GameTooltip:AddLine(ns.AttNote(a), 1, 1, 1, true) end
	local c = ns.GetChar(name)
	local isMe = name == ns.Me()
	if ns.FDB.Available() then -- saved answers; ForeverDB loads only for one not seen before
		for _, id in ipairs(a.items or {}) do
			local itemName, quality, icon = ns.FDB.Item(id)
			if itemName then
				local color = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality or 1]
				local text = (icon and ("|T" .. icon .. ":14:14|t ") or "") .. (color and color.hex .. itemName .. "|r" or itemName)
				GameTooltip:AddLine(L["Requires: "] .. text)
			end
		end
		if isMe and a.steps then
			GameTooltip:AddLine(" ")
			GameTooltip:AddLine(L["Your progress:"])
			local attuned = c and HasAtt(c, a.key)
			for i, step in ipairs(a.steps) do
				local done = attuned or AnyDone(step)
				local title = ns.FDB.QuestName(step[1]) or (L["Quest "] .. step[1])
				GameTooltip:AddLine(("%s %d. %s"):format(done and READY or NOT_READY, i, title),
					done and 0.6 or 1, done and 0.6 or 1, done and 0.6 or 1)
			end
		elseif isMe then
			local chain = ChainFor(a, true)
			if chain and #chain > 0 then
				GameTooltip:AddLine(" ")
				GameTooltip:AddLine(L["Your progress:"])
				local attuned = c and HasAtt(c, a.key)
				for i, q in ipairs(chain) do
					local done = attuned or QuestDone(q)
					GameTooltip:AddLine(("%s %d. %s"):format(done and READY or NOT_READY, i, ns.FDB.QuestName(q) or (L["Quest "] .. q)),
						done and 0.6 or 1, done and 0.6 or 1, done and 0.6 or 1)
				end
			end
		end
	else
		local status = ns.FDB.Status()
		if status then GameTooltip:AddLine(status, 0.6, 0.6, 0.6, true) end
	end
	if not isMe and c and c.prog and c.prog[a.key] and not HasAtt(c, a.key) then
		local p = c.prog[a.key]
		if p[2] > 0 then GameTooltip:AddLine((L["Quest chain progress: %d / %d"]):format(p[1], p[2]), 1, 1, 1) end
		local now = CurrentText(c, a)
		if now then GameTooltip:AddLine(now, 1, 1, 1, true) end
	end
	GameTooltip:Show()
end

---------------------------------------------------------------------------
-- Page
---------------------------------------------------------------------------
local COLS = {
	{ key = "name", label = NAME or "Name", width = 122 },
	{ key = "level", label = LEVEL_ABBR or "Lvl", width = 28, justify = "CENTER" },
	{ key = "ilvl", label = "iLvl", width = 34, justify = "CENTER" },
	{ key = "gs", label = "GS", width = 40, justify = "CENTER" },
	{ key = "pvp", label = L["Rank"], width = 40, justify = "CENTER" },
	{ key = "spec", label = L["Spec"], width = 106 },
	{ key = "att", label = L["Attunements"], width = 70, justify = "CENTER" },
}
local GETTERS = {
	name = function(d) return d.short end,
	level = function(d) return d.level end,
	ilvl = function(d) return d.c and d.c.ilvl or -1 end,
	gs = function(d) return d.c and d.c.gs or -1 end,
	pvp = function(d) return Chars.Rank(d.name, d.c) or -1 end,
	spec = function(d)
		local sp = d.c and d.c.spec
		local name, role = SpecInfo(sp, sp and sp.a)
		return name and (role .. name) or "~"
	end,
	att = function(d)
		if not d.c then return -1 end
		local score = #d.c.att * 1000
		for _, p in pairs(d.c.prog or {}) do score = score + p[1] end
		return score
	end,
}

local function MatchesFilter(c, filter)
	if not filter then return true end
	if not c then return false end
	local has = HasAtt(c, filter.att)
	if filter.state then -- step lists: "done" / "progress" / "none"
		local p = c.prog and c.prog[filter.att]
		local started = p and ((p[1] or 0) > 0 or p[3] ~= nil)
		if filter.state == "done" then return has end
		if filter.state == "progress" then return not has and started and true or false end
		return not has and not started
	end
	return has == filter.has
end

function Chars:Build(page)
	self.page = page
	page:HookScript("OnShow", function() Chars.EnsureChains() end)

	local search = CreateFrame("EditBox", nil, page, "SearchBoxTemplate")
	search:SetSize(140, 20)
	search:SetPoint("TOPLEFT", 12, -32)
	search:HookScript("OnTextChanged", function() self:Refresh() end)
	self.search = search

	self.attFilters = {}
	local dd = W.Dropdown(page, 170)
	dd:SetPoint("LEFT", search, "RIGHT", 8, 0)
	dd:SetDefaultText(L["All characters"])
	dd:SetupMenu(function(_, root)
		local function Is(v) return self.filter == v end
		local function Set(v) self.filter = v; self:Refresh() end
		root:CreateRadio(L["All characters"], Is, Set, nil)
		root:CreateTitle(L["Attunements"])
		for _, a in ipairs(ns.ATTUNEMENTS) do
			self.attFilters[a.key .. "1"] = self.attFilters[a.key .. "1"] or { att = a.key, has = true }
			self.attFilters[a.key .. "0"] = self.attFilters[a.key .. "0"] or { att = a.key, has = false }
			local sub = root:CreateButton(a.name)
			if a.labels then
				for i, state in ipairs({ "done", "progress", "none" }) do
					local k = a.key .. state
					self.attFilters[k] = self.attFilters[k] or { att = a.key, state = state }
					sub:CreateRadio(L[a.labels[i]], Is, Set, self.attFilters[k])
				end
			else
				sub:CreateRadio(L["Attuned"], Is, Set, self.attFilters[a.key .. "1"])
				sub:CreateRadio(L["Not attuned"], Is, Set, self.attFilters[a.key .. "0"])
			end
		end
	end)

	self.offline = W.Checkbox(page, SHOW_OFFLINE_MEMBERS or "Show Offline Members", function(cb)
		ns.db.showOffline = cb:GetChecked()
		self:Refresh()
	end)
	self.offline:SetPoint("LEFT", dd, "RIGHT", 8, 0)

	local list = W.ColumnList(page, COLS, function(key) W.ToggleSort(self.sort, key); self:Refresh() end,
		20, function(row, data) self:InitRow(row, data) end)
	self.box = list.box

	-- Detail
	local d = W.DetailInset(page, list)
	self.detail = d
	d.empty = W.Label(d, L["Select a character."], "GameFontDisable", "CENTER")
	d.empty:SetPoint("CENTER")

	local body = CreateFrame("Frame", nil, d)
	body:SetAllPoints()
	d.body = body
	d.name = W.Label(body, "", "GameFontNormalLarge")
	d.name:SetPoint("TOPLEFT", 14, -14)
	d.sub = W.Label(body, "", "GameFontHighlightSmall")
	d.sub:SetPoint("TOPLEFT", d.name, "BOTTOMLEFT", 0, -6)
	d.gear = W.Label(body, "", "GameFontHighlightSmall")
	d.gear:SetPoint("TOPLEFT", d.sub, "BOTTOMLEFT", 0, -4)
	d.updated = W.Label(body, "", "GameFontDisableSmall")
	d.updated:SetPoint("TOPLEFT", d.gear, "BOTTOMLEFT", 0, -4)
	local specTitle = W.Label(body, L["Specialization"], "GameFontNormal")
	specTitle:SetPoint("TOPLEFT", 14, -98)
	d.spec = W.Label(body, "", "GameFontHighlightSmall")
	d.spec:SetPoint("TOPLEFT", specTitle, "BOTTOMLEFT", 0, -6)
	d.spec:SetSpacing(4)
	local attTitle = W.Label(body, L["Attunements"], "GameFontNormal")
	attTitle:SetPoint("TOPLEFT", d.spec, "BOTTOMLEFT", 0, -16)

	-- One hoverable line per attunement (tooltip = details from ForeverDB).
	d.attRows = {}
	local prev = attTitle
	for _, a in ipairs(ns.ATTUNEMENTS) do
		local row = CreateFrame("Frame", nil, body)
		row:SetSize(270, 18)
		row:EnableMouse(true)
		row:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, prev == attTitle and -4 or 0)
		row.text = W.Label(row, "", "GameFontHighlightSmall")
		row.text:SetPoint("TOPLEFT", 0, -2)
		row.now = W.Label(row, "", "GameFontHighlightSmall")
		row.now:SetPoint("TOPLEFT", row.text, "BOTTOMLEFT", 18, -3)
		row.now:SetWidth(250)
		row.now:SetWordWrap(true)
		row:SetScript("OnEnter", function(r) AttTooltip(r, a, self.selected) end)
		row:SetScript("OnLeave", GameTooltip_Hide)
		row.att = a
		d.attRows[#d.attRows + 1] = row
		prev = row
	end
end

function Chars:InitRow(row, data)
	if not row.fields then row.fields = W.RowColumns(row, COLS) end
	local f, c = row.fields, data.c
	f.name:SetText(ns.ColoredName(data.name, true))
	f.level:SetText(data.level)
	if c then
		f.ilvl:SetText(c.ilvl > 0 and c.ilvl or "")
		f.gs:SetText((c.gs or 0) > 0 and c.gs or "")
		f.spec:SetText(SpecShort(c.spec))
		local lights = {}
		for _, a in ipairs(ns.ATTUNEMENTS) do lights[#lights + 1] = LIGHT[AttState(c, a)] end
		f.att:SetText(table.concat(lights, " "))
	else
		f.ilvl:SetText("")
		f.gs:SetText("")
		f.spec:SetText(GRAY_FONT_COLOR:WrapTextInColorCode(L["No addon data"]))
		f.att:SetText("")
	end
	local rank, _, seen = Chars.Rank(data.name, c)
	if rank and rank > 0 then
		local text = Chars.RankIcon(rank, 13) .. " " .. rank
		f.pvp:SetText(seen and GRAY_FONT_COLOR:WrapTextInColorCode(text) or text)
	else
		f.pvp:SetText(rank == 0 and GRAY_FONT_COLOR:WrapTextInColorCode("-") or "")
	end
	row.Stripe:SetShown(data.idx % 2 == 0)
	row.Selected:SetShown(data.name == self.selected)
	row:SetScript("OnClick", function() self.selected = data.name; self:Refresh() end)
	row:SetScript("OnEnter", c and function(r) AttLightsTooltip(r, c) end or nil)
	row:SetScript("OnLeave", GameTooltip_Hide)
end

function Chars:RefreshDetail()
	local d, name = self.detail, self.selected
	local info = name and ns.roster[name]
	d.empty:SetShown(not info)
	d.body:SetShown(info ~= nil)
	if not info then return end

	local c = ns.GetChar(name)
	d.name:SetText(ns.ColoredName(name))
	local class = info.class and (LOCALIZED_CLASS_NAMES_MALE[info.class] or info.class) or ""
	d.sub:SetText((L["Level %d %s"]):format(c and c.level or info.level or 0, class))
	local rank, at, seen = Chars.Rank(name, c)
	local rankText = ""
	if rank then
		rankText = rank > 0 and (Chars.RankIcon(rank, 14) .. " " .. Chars.RankName(rank) .. (" (%s %d)"):format(L["Rank"], rank))
			or L["No PvP rank"]
		if seen then rankText = rankText .. GRAY_FONT_COLOR:WrapTextInColorCode("  " .. L["seen "] .. Ago(at)) end
	end
	d.gear:SetText((c and (L["Item level %d   GearScore %d"]):format(c.ilvl or 0, c.gs or 0) or "")
		.. ((c and rankText ~= "") and "   " or "") .. rankText)
	d.updated:SetText(c and (L["Updated "] .. Ago(c.u)) or L["No data shared yet (addon not installed?)."])

	local sp = c and c.spec
	if sp then
		local dual = sp.g[2] ~= nil
		local lines = {}
		for g = 1, dual and 2 or 1 do
			lines[g] = (dual and ((g == 1 and L["Primary: "] or L["Secondary: "])) or "") .. SpecLine(sp, g, dual)
		end
		d.spec:SetText(table.concat(lines, "\n"))
	else
		d.spec:SetText(GRAY_FONT_COLOR:WrapTextInColorCode(c and L["Not shared yet"] or (NONE or "None")))
	end

	for _, row in ipairs(d.attRows) do
		local a = row.att
		local has = c and HasAtt(c, a.key)
		local p = c and c.prog and c.prog[a.key]
		local suffix = (not has and p and p[2] > 0) and GRAY_FONT_COLOR:WrapTextInColorCode((" (%d/%d)"):format(p[1], p[2])) or ""
		row.text:SetText((has and READY or NOT_READY) .. " " .. (has and a.name or GRAY_FONT_COLOR:WrapTextInColorCode(a.name)) .. suffix)
		local now = not has and CurrentText(c, a)
		row.now:SetText(now or "")
		row:SetHeight(now and (22 + row.now:GetStringHeight()) or 18)
	end
end

function Chars:Refresh()
	if not (self.page and ns.g) then return end
	self.offline:SetChecked(ns.db.showOffline)
	local search = (self.search:GetText() or ""):lower()
	local list = {}
	for _, info in ipairs(ns.rosterList) do
		if ns.db.showOffline or info.online then
			local short = ns.Short(info.name)
			local c = ns.GetChar(info.name)
			if (search == "" or short:lower():find(search, 1, true)) and MatchesFilter(c, self.filter) then
				list[#list + 1] = { name = info.name, short = short, c = c, level = c and c.level or info.level or 0 }
			end
		end
	end
	table.sort(list, W.Sorter(self.sort, GETTERS))
	for i, d in ipairs(list) do d.idx = i end
	self.box:SetList(list)
	self:RefreshDetail()
end
