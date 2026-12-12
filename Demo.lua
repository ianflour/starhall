local _, ns = ...
local L = ns.L

-- Demo mode (/starhall demo): fills the window with an invented guild so screenshots
-- show no real players. While it runs:
--   * the real guild data is set aside (never changed) and a made-up store is used,
--   * the guild roster, calendar and lockouts come from the made-up data,
--   * nothing goes out: no sync, no guild chat, no invites, no rolls.
-- /starhall demo again reloads the UI, which brings everything back as it was.
local Demo = { active = false }
ns.Demo = Demo

function Demo.IsActive() return Demo.active end

-- Small deterministic random generator: the same guild every time.
local seed = 1
local function Rand(n)
	seed = (seed * 1103515245 + 12345) % 2147483648
	return math.floor(seed / 65536) % n + 1
end

-- name, class, level, rank, role, role2, zone, online
local MEMBERS = {
	{ "Aldric Stonebrook", "WARRIOR", 60, 1, "TANK", "DAMAGER", "Orgrimmar", true },
	{ "Brynja Frostvale", "PRIEST", 60, 0, "HEALER", "", "Orgrimmar", true },
	{ "Corvin Ashdown", "MAGE", 60, 2, "DAMAGER", "", "Blackrock Mountain", true },
	{ "Dagny Emberfall", "SHAMAN", 60, 2, "HEALER", "DAMAGER", "Blackrock Mountain", true },
	{ "Elowen Thistlewood", "DRUID", 60, 1, "HEALER", "TANK", "Moonglade", true },
	{ "Fenrick Duskmantle", "ROGUE", 60, 2, "DAMAGER", "", "Blackrock Mountain", true },
	{ "Galen Ironhollow", "WARRIOR", 60, 2, "DAMAGER", "TANK", "Burning Steppes", true },
	{ "Hesper Nightbloom", "WARLOCK", 60, 2, "DAMAGER", "", "Orgrimmar", true },
	{ "Isolde Ravencrest", "PRIEST", 60, 3, "HEALER", "DAMAGER", "Stratholme", true },
	{ "Jorund Coldridge", "HUNTER", 60, 2, "DAMAGER", "", "Winterspring", true },
	{ "Kaelith Sunwhisper", "MAGE", 60, 3, "DAMAGER", "", "Orgrimmar", true },
	{ "Liora Brightwater", "SHAMAN", 60, 2, "HEALER", "", "Orgrimmar", true },
	{ "Morwen Blackthorn", "WARLOCK", 60, 3, "DAMAGER", "", "Scholomance", true },
	{ "Nyssa Glimmerdale", "DRUID", 58, 4, "DAMAGER", "HEALER", "Un'Goro Crater", true },
	{ "Orrin Hammerfell", "WARRIOR", 60, 3, "TANK", "", "Blackrock Spire", false },
	{ "Perrin Quickfoot", "ROGUE", 60, 3, "DAMAGER", "", "Orgrimmar", false },
	{ "Rowena Hollowmere", "HUNTER", 60, 3, "DAMAGER", "", "Feralas", false },
	{ "Sable Windrunner", "PRIEST", 60, 3, "HEALER", "", "Orgrimmar", false },
	{ "Thorne Gravelstep", "WARRIOR", 57, 4, "DAMAGER", "", "Searing Gorge", false },
	{ "Ulric Deepforge", "SHAMAN", 60, 3, "DAMAGER", "HEALER", "Orgrimmar", false },
	{ "Vesper Moonshade", "MAGE", 60, 3, "DAMAGER", "", "Orgrimmar", false },
	{ "Wren Tallgrass", "HUNTER", 54, 4, "DAMAGER", "", "Tanaris", false },
	{ "Brynja Coinpurse", "WARLOCK", 41, 4, "BANK", "", "Orgrimmar", false }, -- bank alt
	{ "Aldric Lowbridge", "MAGE", 60, 4, "DAMAGER", "", "Orgrimmar", false }, -- alt
}
local ALTS = { ["Brynja Coinpurse"] = "Brynja Frostvale", ["Aldric Lowbridge"] = "Aldric Stonebrook" }
local NOTES = {
	["Aldric Stonebrook"] = "Main tank, raid leader",
	["Brynja Frostvale"] = "Healing lead",
	["Corvin Ashdown"] = "Fire / frost",
	["Elowen Thistlewood"] = "Can off-tank",
	["Brynja Coinpurse"] = "Guild bank",
}
local ONOTES = {
	["Isolde Ravencrest"] = "Trial until Sunday",
	["Nyssa Glimmerdale"] = "Recruited last week",
}
local RANKS = { [0] = "Guild Master", "Officer", "Raider", "Member", "Initiate" }

-- Talent trees (English, as shared by an English client): names, and point splits per role.
local TREES = {
	WARRIOR = { { "Arms", "Fury", "Protection" }, TANK = { 5, 15, 31 }, DAMAGER = { 20, 31, 0 } },
	PRIEST = { { "Discipline", "Holy", "Shadow" }, HEALER = { 21, 30, 0 }, DAMAGER = { 5, 0, 46 } },
	MAGE = { { "Arcane", "Fire", "Frost" }, DAMAGER = { 17, 34, 0 } },
	SHAMAN = { { "Elemental", "Enhancement", "Restoration" }, HEALER = { 0, 5, 46 }, DAMAGER = { 30, 21, 0 } },
	DRUID = { { "Balance", "Feral Combat", "Restoration" }, HEALER = { 11, 0, 40 }, TANK = { 0, 32, 19 }, DAMAGER = { 31, 0, 20 } },
	ROGUE = { { "Assassination", "Combat", "Subtlety" }, DAMAGER = { 15, 31, 5 } },
	WARLOCK = { { "Affliction", "Demonology", "Destruction" }, DAMAGER = { 30, 0, 21 } },
	HUNTER = { { "Beast Mastery", "Marksmanship", "Survival" }, DAMAGER = { 20, 31, 0 } },
	PALADIN = { { "Holy", "Protection", "Retribution" }, HEALER = { 31, 20, 0 } },
}

-- Professions by skill line; names come from the game when it can tell them.
local PROF_NAMES = {
	[171] = "Alchemy", [164] = "Blacksmithing", [333] = "Enchanting", [202] = "Engineering",
	[182] = "Herbalism", [165] = "Leatherworking", [186] = "Mining", [393] = "Skinning",
	[197] = "Tailoring", [185] = "Cooking", [129] = "First Aid", [356] = "Fishing",
}
local PROF_PAIRS = { { 171, 182 }, { 164, 186 }, { 333, 197 }, { 202, 186 }, { 165, 393 }, { 197, 333 }, { 171, 333 } }

local function ProfName(line)
	local T = C_TradeSkillUI
	local name = T and T.GetTradeSkillDisplayName and T.GetTradeSkillDisplayName(line)
	return (type(name) == "string" and name ~= "") and name or PROF_NAMES[line]
end

local function Spec(class, role, role2)
	local t = TREES[class]
	if not t then return nil end
	---@param r string role
	local function Group(r)
		local pts = t[r] or t.DAMAGER or t.HEALER
		if not pts then return false end
		return { pts[1], pts[2], pts[3], r ~= "" and r or "DAMAGER" }
	end
	local g = { Group(role ~= "" and role or "DAMAGER") }
	if role2 ~= "" and t[role2] then g[2] = Group(role2) end
	return { a = 1, n = { t[1][1], t[1][2], t[1][3] }, g = g }
end

-- Item IDs Raid Prep looks for (its consumable lists, crafted items by recipe).
local function PrepItems()
	local crafted, out, seen = {}, {}, {}
	for _, r in ipairs(ns.RECIPES or {}) do crafted[r[1]] = r[5] end
	local visited = {}
	local function Walk(t)
		if type(t) ~= "table" or visited[t] then return end
		visited[t] = true
		for _, id in ipairs(type(t.items) == "table" and t.items or {}) do
			if type(id) == "number" and not seen[id] then seen[id] = true; out[#out + 1] = id end
		end
		for _, id in ipairs(type(t.r) == "table" and t.r or {}) do
			local item = crafted[id]
			if item and item > 0 and not seen[item] then seen[item] = true; out[#out + 1] = item end
		end
		for _, v in pairs(t) do Walk(v) end
	end
	Walk(ns.Prep and ns.Prep.RAIDS)
	table.sort(out)
	return out
end

local function Recipes(line, share)
	local entry = { line, true }
	for _, r in ipairs(ns.RECIPES or {}) do
		if r[3] == line and Rand(100) <= share then entry[#entry + 1] = r[1] end
	end
	return entry
end

local function Store(now)
	seed = 7
	local g = { members = {}, onotes = {}, chars = {}, polls = {}, votes = {}, debts = {}, requests = {}, trades = {} }
	local prepItems = PrepItems()
	local me = MEMBERS[1][1]
	for k, m in ipairs(MEMBERS) do
		local name, class, level, _, role, role2 = m[1], m[2], m[3], m[4], m[5], m[6]
		g.members[name] = { role = role, role2 = role2, main = ALTS[name] or "", note = NOTES[name] or "", u = now - k * 3600, by = name }
		if ONOTES[name] then g.onotes[name] = { text = ONOTES[name], u = now - 86400, by = me } end
		if k <= 22 then -- the last ones run without the addon
			local pair = PROF_PAIRS[(k - 1) % #PROF_PAIRS + 1]
			local skill = level >= 60 and 300 or level * 5
			local profs, rcp = {}, {}
			for i, line in ipairs(pair) do
				local rank = math.max(1, skill - (i - 1) * Rand(30))
				profs[#profs + 1] = { ProfName(line), rank, 300, 0, true, line }
				if level >= 60 then rcp[#rcp + 1] = Recipes(line, 25 + Rand(50)) end
			end
			profs[#profs + 1] = { ProfName(185), 150 + Rand(150), 300, 0, false, 185 }
			profs[#profs + 1] = { ProfName(129), 300, 300, 0, false, 129 }

			local att, prog = {}, {}
			if level >= 60 then
				if k <= 14 or Rand(3) == 1 then att[#att + 1] = "ONY" else prog.ONY = { Rand(10), 14, nil } end
				local t05 = Rand(4)
				if k <= 4 or t05 == 1 then att[#att + 1] = "T05"; prog.T05 = { 29, 29, nil }
				elseif t05 == 2 then prog.T05 = { 3 + Rand(24), 29, nil } end
			end

			local own = {}
			for _, id in ipairs(prepItems) do
				if Rand(3) == 1 then own[#own + 1] = id; own[#own + 1] = Rand(20) end
			end

			-- Raid Prep quests done and standings with its factions (1 Hated .. 8 Exalted).
			local rq, rep = {}, {}
			if level >= 60 then
				for _, q in ipairs(ns.Prep.TRACK_QUESTS) do if Rand(3) == 1 then rq[#rq + 1] = q end end
				local facs = {}
				for id in pairs(ns.Prep.TRACKED_FACTION) do facs[#facs + 1] = id end
				table.sort(facs)
				for _, id in ipairs(facs) do
					if Rand(4) > 1 then
						local reaction = 4 + Rand(4)
						local size = ({ [5] = 6000, [6] = 12000, [7] = 21000, [8] = 1000 })[reaction] or 3000
						rep[#rep + 1] = id; rep[#rep + 1] = reaction; rep[#rep + 1] = Rand(size) - 1; rep[#rep + 1] = size
					end
				end
			end

			local ilvl = level >= 60 and 58 + Rand(16) or level - 4
			g.chars[name] = {
				level = level, ilvl = ilvl, gs = level >= 60 and ilvl * 22 + Rand(200) or 0, profs = profs, att = att, prog = prog,
				spec = Spec(class, role, role2), rcp = rcp, own = own, rq = rq, rep = rep, u = now - Rand(72) * 3600, by = name,
			}
		end
	end

	-- Polls: a raid sign-up, a multiple-choice poll, and one that has ended.
	local function Poll(id, owner, q, opts, raid, multi, ends, closed, created)
		g.polls[id] = { owner = owner, q = q, opts = opts, multi = multi, raid = raid, ends = ends, closed = closed,
			del = false, created = created, u = created, by = owner }
	end
	Poll("demo-raid", me, "Molten Core, Sunday 20:00", { "Coming", "Late / maybe", "Not coming" }, true, false, now + 3 * 86400, false, now - 7200)
	Poll("demo-day", MEMBERS[2][1], "Which second raid night suits you?", { "Wednesday", "Thursday", "Saturday" }, false, true, now + 5 * 86400, false, now - 86400)
	Poll("demo-old", MEMBERS[5][1], "Start Blackwing Lair next month?", { "Yes", "Not yet" }, false, false, now - 86400, false, now - 6 * 86400)
	local notes = { "", "", "", "", "late 15 min", "can bring flasks", "" }
	for k, m in ipairs(MEMBERS) do
		if k <= 20 then
			local name = m[1]
			local pick = k <= 15 and 1 or (k <= 17 and 2 or 3)
			g.votes["demo-raid|" .. name] = { c = { pick }, note = pick == 2 and notes[5] or (k == 6 and notes[6] or ""), u = now - k * 600, by = name }
			if k % 2 == 0 or k < 6 then
				local c = { (k % 3) + 1 }
				if k % 4 == 0 then c[2] = ((k + 1) % 3) + 1; table.sort(c) end
				if c[2] == c[1] then c[2] = nil end
				g.votes["demo-day|" .. name] = { c = c, note = "", u = now - k * 900, by = name }
			end
			if k <= 16 then g.votes["demo-old|" .. name] = { c = { k <= 11 and 1 or 2 }, note = "", u = now - 3 * 86400, by = name } end
		end
	end

	-- Settled and open gambling debts for the leaderboard.
	local games = {
		{ "D", 3, 6, 50 }, { "D", 6, 3, 50 }, { "X", 7, 10, 120 }, { "X", 3, 10, 80 }, { "D", 12, 7, 25 },
		{ "D", 10, 6, 40 }, { "X", 5, 3, 200 }, { "D", 8, 12, 30 }, { "D", 6, 8, 75 },
	}
	for i, d in ipairs(games) do
		local host = MEMBERS[d[2]][1]
		local t = now - (10 - i) * 86400
		g.debts[("demo-%d|1"):format(i)] = { host = host, mode = d[1], from = MEMBERS[d[2]][1], to = MEMBERS[d[3]][1],
			gold = d[4], paid = i < 7, t = t, u = t, by = host }
	end
	-- Crafting requests (two for me) and trade board posts.
	local recipes = ns.RECIPES or {}
	local asks = {
		{ 4, 1, 1, 5, "open", "for Sunday's raid", "" }, { 9, 1, 2, 1, "accepted", "", "" },
		{ 1, 6, 3, 10, "open", "", "" }, { 7, 3, 4, 2, "done", "", "here you go" },
	}
	for i, a in ipairs(asks) do
		local rec = recipes[a[3]]
		if rec then
			local t = now - i * 5400
			g.requests["demo-q" .. i] = { from = MEMBERS[a[1]][1], to = MEMBERS[a[2]][1], spell = rec[1], qty = a[4], note = a[6],
				state = a[5], reply = a[7], created = t, u = t + 600, by = MEMBERS[a[2]][1] }
		end
	end
	local posts = {
		{ 3, "offer", 12360, 4, "cheap for guildies" }, { 5, "want", 7076, 10, "" }, { 8, "offer", 14047, 20, "" },
		{ 1, "want", 12811, 2, "for an enchant" },
	}
	for i, p in ipairs(posts) do
		local t = now - i * 7200
		g.trades["demo-x" .. i] = { owner = MEMBERS[p[1]][1], kind = p[2], item = p[3], text = ns.ItemName(p[3]) or "", qty = p[4],
			note = p[5], closed = false, created = t, u = t, by = MEMBERS[p[1]][1] }
	end
	return g
end

local function Roster()
	local list, map = {}, {}
	for k, m in ipairs(MEMBERS) do
		local days = m[8] and 0 or (k % 5)
		local info = {
			name = m[1], rankName = RANKS[m[4]], rankIndex = m[4], level = m[3], class = m[2], zone = m[7],
			note = NOTES[m[1]] or "", online = m[8], lastY = 0, lastM = 0, lastD = days, lastH = m[8] and 0 or (k % 9),
		}
		list[#list + 1] = info
		map[m[1]] = info
	end
	return map, list
end

-- Calendar: a few guild events with sign-ups, plus lockouts.
function Demo.Calendar()
	local now = ns.Now()
	local day = 86400
	local base = now - now % day
	local function Invites(n)
		local out = {}
		for k = 1, n do
			local m = MEMBERS[k]
			local status = k <= n - 4 and 1 or (k <= n - 2 and 8 or 2)
			out[#out + 1] = { name = m[1], classFilename = m[2], inviteStatus = status }
		end
		return out
	end
	return {
		{ kind = "calendar", t = base + 2 * day + 19 * 3600, title = "Molten Core", ctype = "GUILD_EVENT",
			icon = "Interface\\Icons\\Spell_Fire_Incinerate", status = 1,
			demo = { creator = MEMBERS[1][1], description = "Fire resistance for Ragnaros. Bring flasks and Greater Fire Protection Potions.", invites = Invites(20) } },
		{ kind = "calendar", t = base + 4 * day + 19 * 3600, title = "Onyxia's Lair", ctype = "GUILD_EVENT",
			icon = "Interface\\Icons\\INV_Misc_Head_Dragon_Black", status = 8,
			demo = { creator = MEMBERS[2][1], description = "Quick clear before the reset.", invites = Invites(14) } },
		{ kind = "calendar", t = base + 6 * day + 18 * 3600, title = "Tier 0.5 group run", ctype = "GUILD_ANNOUNCEMENT",
			icon = "Interface\\Icons\\INV_Chest_Plate03", status = 6,
			demo = { creator = MEMBERS[5][1], description = "Stratholme and Scholomance for the Dungeon Set 2 quests.", invites = Invites(8) } },
		{ kind = "calendar", t = base - 2 * day, ends = base + 5 * day, title = "Darkmoon Faire: Mulgore", ctype = "HOLIDAY",
			holiday = "dmf", icon = "Interface\\Icons\\INV_Misc_Ticket_Darkmoon_01" },
		{ kind = "calendar", t = base + 3 * day, ends = base + 7 * day, title = "Call to Arms: Warsong Gulch", ctype = "HOLIDAY",
			holiday = "pvp", icon = "Interface\\Icons\\INV_Misc_Rune_07" },
	}
end

function Demo.Lockouts()
	local now = time()
	return {
		{ name = "Molten Core", raid = true, size = 40, difficulty = "", bosses = 10, killed = 7, expires = now + 3 * 86400 + 5 * 3600 },
		{ name = "Onyxia's Lair", raid = true, size = 40, difficulty = "", bosses = 1, killed = 1, expires = now + 4 * 86400 },
	}
end

-- Shown in the side panel ("With Starhall: n", "Rank: ...").
Demo.PEERS = 17
Demo.RANK = RANKS[1]

-- While active, Comm sends and receives nothing, guild chat, rolls and invites are
-- skipped, the roster isn't reread and the calendar comes from Demo.Calendar
-- (each checks ns.Demo.active where it happens).
function Demo.Start()
	if Demo.active then return end
	Demo.active = true
	local now = ns.Now()
	ns.me = MEMBERS[1][1]
	ns.g = Store(now)
	ns.access, ns.synced = "ok", true
	local map, list = Roster()
	wipe(ns.roster); wipe(ns.rosterList)
	for k, v in pairs(map) do ns.roster[k] = v end
	for i, v in ipairs(list) do ns.rosterList[i] = v end
	if ns.Gamble and type(ns.Gamble.games) == "table" then wipe(ns.Gamble.games) end
	ns.Print(L["Demo mode: the window shows an invented guild, and nothing is sent. Type /starhall demo again to leave it (reloads the UI)."])
	ns.Fire("DATA")
	if ns.UI then
		if ns.UI.UpdateGuild then ns.UI:UpdateGuild() end
		if not (ns.UI.frame and ns.UI.frame:IsShown()) then ns.UI:Toggle() end
	end
end

function Demo.Toggle()
	if Demo.active then ReloadUI() else Demo.Start() end
end
