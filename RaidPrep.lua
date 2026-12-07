local _, ns = ...
local W = ns.W
local L = ns.L

-- Raid Prep tab: per raid, the likely boss types and biome, useful equipment and
-- consumables, and for each of them who in the guild has it (bags, bank, equipped)
-- and who can craft it (Professions tab data).
--
-- Boss names and order: the game's encounter list (client data, via ForeverDB). Boss
-- abilities: datamined from the client by community guides (untested, may change).
-- Creature types and biomes: community preview, unconfirmed (hence the "?" marks).
-- Raid sizes, entrances and the Onyxia attunement: Blizzard's raid overview. Item and
-- recipe IDs are checked against ForeverDB and the Forever client's recipe table.
local Prep = {}
ns.Prep = Prep
ns.Pages = ns.Pages or {}
ns.Pages.Prep = Prep

-- Entries: `r` = recipe spell IDs (their crafted items count as owned items), `items` =
-- item IDs, `note` = the "Why" text. Entries list IDs only: every row's name comes from
-- the game by ID, in the client's language. A group (several recipes/items) is shown as
-- one row per item with the group's note, except `variants` (versions of one item, e.g.
-- one per class). Shared rows, each with what it gives:
local function Rows(list, overrides)
	local out = {}
	for _, e in ipairs(list) do
		local copy = {}
		for k, v in pairs(e) do copy[k] = v end
		local id = (e.r and e.r[1]) or (e.items and e.items[1])
		if overrides and overrides[id] then copy.note = overrides[id] end
		out[#out + 1] = copy
	end
	return out
end
local HEAL_MANA = {
	{ r = { 17556 }, note = "emergency heal (1050-1750)" },
	{ r = { 17580 }, note = "healers & casters: mana (1350-2250)" },
}
local FLASKS = {
	{ r = { 17635 }, note = "+1200 max health (tanks)" },
	{ r = { 17636 }, note = "+2000 max mana (healers)" },
	{ r = { 17637 }, note = "+150 spell damage (casters)" },
}
-- Forever's own flasks: bonus only in Mount Hyjal, Hyjal Summit and Barrow Deeps (datamined).
local NATURAL_FLASKS = {
	{ r = { 1293559 }, note = "Forever flask: bonus in Hyjal & Barrow Deeps" },
	{ r = { 1293560 }, note = "Forever flask: bonus in Hyjal & Barrow Deeps" },
	{ r = { 1293561 }, note = "Forever flask: bonus in Hyjal & Barrow Deeps" },
	{ r = { 1293562 }, note = "Forever flask: bonus in Hyjal & Barrow Deeps" },
}
local ELIXIRS = {
	{ r = { 17571 }, note = "+25 agility, +2% crit (physical)" },
	{ r = { 11472 }, note = "+25 strength (melee)" },
	{ r = { 17557 }, note = "+18 strength & stamina (tanks, melee)" },
	{ r = { 17573 }, note = "+35 spell damage (casters)" },
	{ r = { 11476 }, note = "+40 shadow damage (warlocks, shadow priests)" },
	{ r = { 26277 }, note = "+40 fire damage (fire mages, warlocks)" },
	{ r = { 21923 }, note = "+15 frost damage (frost mages)" },
	{ r = { 24365 }, note = "+12 mana every 5 sec (healers)" },
	{ r = { 17555 }, note = "+18 intellect & spirit (healers)" },
	{ r = { 17554 }, note = "+450 armor (tanks)" },
}
local CLEANSE = {
	{ r = { 11452 }, note = "removes a curse, disease, poison or magic effect every 5 sec" },
	{ r = { 17572 }, note = "removes a curse, a disease and a poison" },
	{ r = { 23787 }, note = "removes poisons (First Aid)" },
}
local ROYAL_SEAL = { 18465, 18466, 18467, 18468, 18469, 18470, 18471, 18472, 18473 } -- one per class
local function Join(...)
	local out = {}
	for _, list in ipairs({ ... }) do for _, e in ipairs(list) do out[#out + 1] = e end end
	return out
end

-- Bosses: { name, creature type (short), details for the tooltip }. Names and order are the
-- game's own encounter list (client data via ForeverDB, Dec 2026); abilities are datamined from
-- client build 71309 and the server's hotfixes; creature types are guessed
-- from previews. "?" marks the unconfirmed.
Prep.RAIDS = {
	{
		key = "BARROW", name = "Barrow Deeps", size = 10,
		biome = "Cavernous / Underground · Stronghold (possibly Haunted)",
		facts = {
			"Entrances: Mount Hyjal, Winterspring,",
			"Blackmaw Hold (past Varrox Bleakhoof).",
			"8 bosses; Sonya Darkhallow likely last.",
			"Boss data stays encrypted until launch.",
			"Raid weapons: Holy, vs Demons & Undead.",
		},
		bosses = {
			{ "Chillhowl", "Unknown (frost?)", "Replaced Deepscar Matriarch of the BlizzCon demo. No abilities in public data yet." },
			{ "Elder Tangleclaw", "Beast? Humanoid?" },
			{ "Khalith the Dreadspinner", "Beast (spider)?", "Spider boss: expect poisons and webs (no abilities datamined yet)." },
			{ "Well of Sorrow", "Undead / Spirit?" },
			{ "Amethrax", "Crystal giant?", "Datamined crystal giant spells (Amethyst Cleave, Amethyst Expulsion, Phase Transition) are probably his." },
			{ "Del'lynar Songwood", "Humanoid? (night elf)" },
			{ "Ravus and Darlissa", "Beast? (spider pair)", "Two bosses fought together." },
			{ "Sonya Darkhallow", "Humanoid / Undead?", "Likely the final boss: the only one with a kill statistic in the client." },
		},
		consumables = Join({
			{ r = { 17575 }, note = "Chillhowl? (frost, unconfirmed)" },
			{ r = { 17578 }, note = "barrow spirits & undead (shadow)" },
			{ r = { 17577 }, note = "Amethrax? (crystal magic)" },
			{ items = { 13180 }, note = "AoE damage to undead" },
		}, CLEANSE, {
			{ r = { 6624 }, note = "stun & snare immunity (spiders' webs)" },
		}, HEAL_MANA, NATURAL_FLASKS, FLASKS, ELIXIRS),
		equipment = {
			{ items = { 277136 }, note = "opens Vord'anaar Prison inside (datamined)" },
			{ items = { 13209 }, note = "AP vs undead" },
			{ items = { 19812 }, note = "spell damage vs undead" },
			{ items = { 13246 }, note = "AP proc vs undead" },
			{ items = { 275347 }, note = "stuns undead" },
			{ items = ROYAL_SEAL, variants = true, note = "humanoids / Cavernous / Haunted (by class)" },
			{ items = { 279910 }, note = "beast bosses" },
			{ items = { 280071 }, note = "bonus agility near elementals" },
			{ items = { 13966, 274386 }, note = "Stronghold" },
			{ items = { 272440, 19287 }, note = "Stronghold" },
			{ items = { 11302, 20512 }, note = "Haunted" },
		},
	},
	{
		key = "SUMMIT", name = "Hyjal Summit", size = 20,
		biome = "Forest & Grassland · Mountainous",
		facts = {
			"At the summit of Mount Hyjal.",
			"Route: Everlook, Darkwhisper Gorge,",
			"then the Summit of Eternity flight point.",
			"13 bosses; The Wild King likely last.",
			"Opens with a guardian, then paths split.",
			"Fear answers: Fear Ward, Tremor Totem.",
		},
		bosses = {
			{ "Bandalar", "Elemental?" },
			{ "Ancient of Decay", "Elemental? Undead?", "An ancient of decay: expect disease or nature damage (no abilities datamined yet)." },
			{ "Time-Lost Battalion", "Humanoid?", "Datamined: Time-Lost Arrow." },
			{ "Sylvestris Dusksong", "Humanoid? (night elf)", "Datamined: Everlasting Bond (shares health with Stormwraith), Elune's Grace (99% less damage taken). Likely hers: Rain of Arrows, Ricochet, Charged Shot; Stormwraith's Storm Leap slows by 30%." },
			{ "Old Gloomlurker", "Beast? Undead?", "Datamined: Unnerving Mist (you only see what is close), Beseech the Mists (summons Mist-Forgotten Horrors, healed 10% per sec near him: pull them away), Revolting Strike (+10% physical damage taken, 45 sec), Gruesome Wail. The healing is Renewing Fog." },
			{ "Gharalis the Abyssal", "Undead? (crocolisk)", "Datamined: Rotting Spit (nature damage over time), Unstable Possession (+5% damage dealt, +20% damage taken)." },
			{ "Kathris the Haunted", "Undead?", "Datamined: Soul Rip (dispelling it sends a Phantasm to Kathris), Fractured Soul (2 sec stun), Soul Tether (souls that reach her deal shadow damage around her), Soul Vigor (+5% shadow damage per soul), Aura of Fear. Probably: Cause Insanity (mind control)." },
			{ "Anara Chillwind", "Humanoid? (night elf)", "Datamined: Lunar and Umbral Mark (on removal: a slowing star, or a void that kills on touch), Lunar and Umbral Fire (burst when they end), Starfall, Lunar Cascade (knockback), Singularity (15 sec gravity well that kills). Moonwells empower players inside. Spread out." },
			{ "Elder Minderel", "Elemental? Humanoid?", "Datamined: Crystallize (10 sec stun); while frozen he takes 25% more fire damage." },
			{ "Tracker Stillwind", "Humanoid?", "Probably his (hunter spells in the files): Freezing Arrow (traps arm after 3 sec: 6 sec stun, ice slows by 35%), Multi-Shot (cone), Aimed Shot." },
			{ "Council of Thorns", "Humanoid? Elemental?", "Likely (datamined): Thorns Aura (99% less damage taken, reflects damage; melee attackers take nature damage), Enfeeble (curse: 25% less damage dealt after 10 sec), Bloom (poison), Wither (30% slower movement, attacks and casts), Faerie Fire. Decurse and cure poison." },
			{ "Nythus the Dreambound", "Dragonkin?", "Datamined: Unstable Dream (30 sec: raid gains mana regeneration and haste, deals and takes 15% more damage; he regains no mana), Emerald Stasis (players commune to subdue him), Dreamless Waking (10 sec stun, he takes double damage). Probably: Dreamfall (raid-wide nature damage)." },
			{ "The Wild King", "Beast? (wild god)", "Likely the final boss (only kill statistic). Datamined: Kingly Conviction (immune to damage), Royal Defiance (Nordrassil: +20% damage, +10% haste), Assimilation (pools that drain your health into him), Convoke the Spirits (exploding spirit every 8 sec), Dreadful Screech (fear, 10 sec), Dire Laceration (50% less healing taken, 30 sec), Savage Slam (4 sec stun, 15 yards), Wild Form (15 sec cast: raven, spider and thunder lizard forms)." },
		},
		consumables = Join({
			{ r = { 17577 }, note = "Anara Chillwind: Starfall (arcane)" },
			{ r = { 17578 }, note = "shadow: Kathris, Anara's Umbral Mark" },
			{ r = { 17576 }, note = "nature: Gharalis, Council of Thorns, Wild King's pools" },
			{ r = { 17575 }, note = "Freezing Arrow traps (frost)" },
		}, Rows(CLEANSE, { [17572] = "poison & disease (Council of Thorns, Ancient of Decay?)" }), {
			{ r = { 6624 }, note = "stuns & roots: Savage Slam, Fractured Soul, Bloom" },
		}, HEAL_MANA, NATURAL_FLASKS, FLASKS,
		Rows(ELIXIRS, { [26277] = "+40 fire damage: Elder Minderel takes 25% more while frozen" })),
		equipment = {
			{ items = { 19120, 270275 }, note = "AP tripled in Forest" },
			{ items = { 270225, 270276 }, note = "Forest" },
			{ items = { 270226 }, note = "Forest" },
			{ items = { 272060, 272062, 271904, 271906 }, note = "Forest" },
			{ items = { 11819 }, note = "mana, doubled in Mountainous" },
			{ items = { 13209, 19812 }, note = "undead" },
			{ items = { 13246 }, note = "undead" },
			{ items = { 280071 }, note = "elementals" },
			{ items = { 22268 }, note = "Nythus? (dragonkin)" },
		},
	},
	{
		key = "ONY", name = "Onyxia's Lair", mapID = 249, size = 40, attune = "ONY",
		biome = "Cavernous / Underground",
		facts = {
			"Dustwallow Marsh. Every member needs the",
			"Drakefire Amulet in their bags to enter.",
			"Three phases: fire breaths, fireballs, fear.",
		},
		bosses = {
			{ "Onyxia", "Dragonkin", "Phase 1: tank & fire breath. Phase 2: airborne, fireballs and whelps. Phase 3: Deep Breath, Bellowing Roar (fear), lava eruptions. Datamined: Summon Lair Guard, probably the Onyxian Lair Guards (Blast Nova and Ignite Weapon: fire damage around them)." },
		},
		consumables = Join({
			{ r = { 17574 }, note = "breaths & fireballs" },
			{ items = { 12455 }, note = "+15 fire resistance" },
			{ r = { 1250778 }, note = "+400 health, +500 armor" },
			{ r = { 17570 }, note = "tanks" },
			{ r = { 1251740, 1251734, 1251747 }, note = "30 sec burst" },
		}, HEAL_MANA, FLASKS, ELIXIRS),
		equipment = {
			{ items = { 16309 }, note = "required to enter (in bags)" },
		},
	},
}

-- One row per item: groups become one entry per recipe and per item.
local function Split(list)
	local out = {}
	for _, e in ipairs(list) do
		if e.variants or #(e.r or {}) + #(e.items or {}) <= 1 then
			out[#out + 1] = e
		else
			for _, id in ipairs(e.r or {}) do out[#out + 1] = { r = { id }, note = e.note } end
			for _, id in ipairs(e.items or {}) do out[#out + 1] = { items = { id }, note = e.note } end
		end
	end
	return out
end
for _, raid in ipairs(Prep.RAIDS) do
	raid.consumables, raid.equipment = Split(raid.consumables), Split(raid.equipment)
end

-- Items worth tracking, and each entry's full item list (own items + crafted items).
local WATCH, WATCH_LIST = {}, {}
local function EntryItems(e)
	if e.all then return e.all end
	local all, seen = {}, {}
	local function Add(id) if id and not seen[id] then seen[id] = true; all[#all + 1] = id end end
	for _, id in ipairs(e.items or {}) do Add(id) end
	for _, id in ipairs(e.r or {}) do Add(ns.Recipes.byID[id] and ns.Recipes.byID[id].item) end
	e.all = all
	return all
end
for _, raid in ipairs(Prep.RAIDS) do
	for _, list in ipairs({ raid.consumables, raid.equipment }) do
		for _, e in ipairs(list) do
			for _, id in ipairs(EntryItems(e)) do
				if not WATCH[id] then WATCH[id] = true; WATCH_LIST[#WATCH_LIST + 1] = id end
			end
		end
	end
end
table.sort(WATCH_LIST)
Prep.WATCH = WATCH

---------------------------------------------------------------------------
-- The player's own prep items: flat { itemID, count, itemID, count, ... }
---------------------------------------------------------------------------
local function Count(id)
	local n = 0
	if C_Item and C_Item.GetItemCount then n = C_Item.GetItemCount(id, true) or 0
	---@diagnostic disable-next-line: deprecated
	elseif GetItemCount then n = GetItemCount(id, true) or 0 end -- older clients
	if n == 0 and C_Item and C_Item.IsEquippedItem and C_Item.IsEquippedItem(id) then n = 1 end
	return n
end

-- Inside a raid, potions and flasks are used all the time: keep the last count from
-- outside instead of re-sending it after every potion.
function Prep.Collect(previous)
	local _, instanceType = IsInInstance()
	if instanceType == "raid" and previous then return previous end
	local out = {}
	for _, id in ipairs(WATCH_LIST) do
		local n = Count(id)
		if n > 0 then out[#out + 1] = id; out[#out + 1] = math.min(n, 9999) end
	end
	return out
end

---------------------------------------------------------------------------
-- Page
---------------------------------------------------------------------------
local COLS = {
	{ key = "name", label = "Name", width = 218 },
	{ key = "note", label = L["Why"], width = 126 },
	{ key = "have", label = L["Have"], width = 48, justify = "CENTER" },
	{ key = "craft", label = L["Craft"], width = 48, justify = "CENTER" },
}

local function MaxLevel() return (GetMaxLevelForPlayerExpansion and GetMaxLevelForPlayerExpansion()) or 60 end

local function ItemName(id) return ns.ItemName(id) end

-- The raid's name from the game (by instance map ID) where it has one.
local function RaidName(raid)
	local zone = raid.mapID and GetRealZoneText and GetRealZoneText(raid.mapID)
	return (type(zone) == "string" and zone ~= "") and zone or L[raid.name]
end

-- The row's name, only from the game: the item's name by item ID (the crafted item for a
-- recipe), or the recipe's spell name while the item isn't loaded yet. The window redraws
-- once the game has loaded a name.
local function EntryName(e)
	local id = EntryItems(e)[1]
	local name = id and ItemName(id)
	if name then return name end
	local r = e.r and ns.Recipes.byID[e.r[1]]
	if r then return ns.Recipes.Name(r) end
	return GRAY_FONT_COLOR:WrapTextInColorCode("...")
end

local function EntryIcon(e)
	local id = EntryItems(e)[1]
	local icon = id and C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)
	return icon or 134400
end

function Prep:Build(page)
	self.page = page
	self.raid = Prep.RAIDS[1]

	local dd = W.Dropdown(page, 170)
	dd:SetPoint("TOPLEFT", 8, -30)
	dd:SetupMenu(function(_, root)
		local function Is(v) return self.raid == v end
		local function Set(v) self.raid = v; self.selected = nil; self:Refresh() end
		for _, raid in ipairs(Prep.RAIDS) do root:CreateRadio(("%s (%d)"):format(RaidName(raid), raid.size), Is, Set, raid) end
	end)

	self.online = W.Checkbox(page, L["Count online members only"], function(cb)
		self.onlineOnly = cb:GetChecked()
		self:Refresh()
	end)
	self.online:SetPoint("LEFT", dd, "RIGHT", 10, 0)

	local list = W.ColumnList(page, COLS, nil, 20, function(row, data) self:InitRow(row, data) end)
	self.box = list.box

	self.hint = W.Label(page, L["Bosses from game data; abilities datamined, types (?) unconfirmed. May change."], "GameFontDisableSmall")
	self.hint:SetPoint("BOTTOMLEFT", 10, 8)

	local d = W.DetailInset(page, list)
	self.detail = d
	d.head = CreateFrame("Frame", nil, d)
	d.head:SetPoint("TOPLEFT", 10, -10)
	d.head:SetPoint("TOPRIGHT", -10, -10)
	d.head:SetHeight(44)
	d.head:EnableMouse(true)
	d.head:SetScript("OnLeave", GameTooltip_Hide)
	d.head:SetScript("OnMouseUp", function()
		local e = self.selected
		if e then ns.LinkClick(EntryItems(e)[1], e.r and e.r[1]) end
	end)
	d.icon = d.head:CreateTexture(nil, "ARTWORK")
	d.icon:SetSize(36, 36)
	d.icon:SetPoint("TOPLEFT")
	d.title = W.Label(d.head, "", "GameFontNormalLarge")
	d.title:SetPoint("TOPLEFT", d.icon, "TOPRIGHT", 8, -1)
	d.title:SetPoint("RIGHT")
	d.title:SetWordWrap(false)
	d.sub = W.Label(d.head, "", "GameFontHighlightSmall")
	d.sub:SetPoint("TOPLEFT", d.title, "BOTTOMLEFT", 0, -4)
	d.sub:SetPoint("RIGHT")
	d.sub:SetWordWrap(false)
	d.box = W.ScrollList(d, 18, function(row, data) ns.Pages.Profs:InitDetailRow(row, data) end)
	d.box:SetPoint("TOPLEFT", 8, -60)
	d.box:SetPoint("BOTTOMRIGHT", -26, 8)
end

-- Where an entry's items come from (RecipeSources.lua, generated from ForeverDB): one detail
-- row per source, the same rows across an entry's variants only once.
local function SourceRows(e)
	local rows, seen = {}, {}
	for _, id in ipairs(e.items or {}) do
		for _, s in ipairs(ns.ITEM_SOURCES and ns.ITEM_SOURCES[id] or {}) do
			local row, chain
			if ns.SourceRow then row, chain = ns.SourceRow(s) end
			if row and not seen[row.text] then
				seen[row.text] = true
				rows[#rows + 1] = row
				if chain then rows[#rows + 1] = chain end
			end
		end
	end
	return rows
end

local TOOLTIP_SOURCES = 3
local function ItemTooltip(owner, e)
	local id = EntryItems(e)[1]
	if not id then return end
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	GameTooltip:SetItemByID(id)
	if e.note then GameTooltip:AddLine(L[e.note], 0.4, 1, 0.8, true) end
	local sources = e.items and SourceRows(e) or {}
	if sources[1] then
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine(L["Where to get it"], 1, 0.82, 0)
		for i, row in ipairs(sources) do
			if i > TOOLTIP_SOURCES then
				GameTooltip:AddLine(GRAY_FONT_COLOR:WrapTextInColorCode((L["...and %d more"]):format(#sources - TOOLTIP_SOURCES)))
				break
			end
			GameTooltip:AddLine(row.text, 1, 1, 1, true)
		end
	end
	GameTooltip:Show()
end

function Prep:InitRow(row, data)
	if not row.fields then row.fields = W.RowColumns(row, COLS) end
	local f = row.fields
	row:SetScript("OnLeave", GameTooltip_Hide)
	if data.header then
		row.Stripe:Hide()
		row.Selected:Hide()
		row:SetScript("OnClick", nil)
		row:SetScript("OnEnter", nil)
		f.name:SetText(NORMAL_FONT_COLOR:WrapTextInColorCode(data.header))
		f.note:SetText("")
		f.have:SetText("")
		f.craft:SetText("")
		return
	end
	row.Stripe:SetShown(data.idx % 2 == 0)
	if data.boss then
		row.Selected:Hide()
		row:SetScript("OnClick", nil)
		local b = data.boss
		row:SetScript("OnEnter", b[3] and function(r)
			GameTooltip:SetOwner(r, "ANCHOR_RIGHT")
			GameTooltip:SetText(b[1], 1, 1, 1)
			GameTooltip:AddLine(L[b[2]], 0.4, 1, 0.8)
			GameTooltip:AddLine(L[b[3]], 1, 0.82, 0, true)
			GameTooltip:Show()
		end or nil)
		f.name:SetText(data.boss[1] .. (data.boss[3] and GRAY_FONT_COLOR:WrapTextInColorCode(" (?)") or ""))
		f.note:SetText(GREEN_FONT_COLOR:WrapTextInColorCode(L[data.boss[2]]))
		f.have:SetText("")
		f.craft:SetText("")
		return
	end
	local e = data.e
	f.name:SetText(("|T%s:14:14|t %s"):format(EntryIcon(e), EntryName(e)))
	f.note:SetText(e.note and GREEN_FONT_COLOR:WrapTextInColorCode(L[e.note]) or "")
	f.have:SetText(data.owners > 0 and data.owners or GRAY_FONT_COLOR:WrapTextInColorCode("0"))
	if not e.r then
		f.craft:SetText(GRAY_FONT_COLOR:WrapTextInColorCode("-"))
	else
		f.craft:SetText(data.crafters > 0 and data.crafters or RED_FONT_COLOR:WrapTextInColorCode("0"))
	end
	row.Selected:SetShown(self.selected == e)
	row:SetScript("OnEnter", function(r) ItemTooltip(r, e) end)
	row:SetScript("OnClick", function()
		if ns.LinkClick(EntryItems(e)[1], e.r and e.r[1]) then return end
		self.selected = (self.selected ~= e) and e or nil; self:Refresh()
	end)
end

---------------------------------------------------------------------------
-- Refresh
---------------------------------------------------------------------------
-- owned[itemID] = { { name, count }, ... } over current guild members.
local function BuildOwners(onlineOnly)
	local owned = {}
	for name, c in pairs(ns.g.chars) do
		local info = ns.roster[name]
		if info and (not onlineOnly or info.online) and type(c.own) == "table" then
			for i = 1, #c.own - 1, 2 do
				local id, n = c.own[i], c.own[i + 1]
				if WATCH[id] then
					owned[id] = owned[id] or {}
					table.insert(owned[id], { name, n })
				end
			end
		end
	end
	return owned
end

-- Distinct people owning any of an entry's items, with their total count.
local function Owners(e, owned)
	local byName, list = {}, {}
	for _, id in ipairs(EntryItems(e)) do
		for _, o in ipairs(owned[id] or {}) do
			if not byName[o[1]] then byName[o[1]] = { o[1], 0 }; list[#list + 1] = byName[o[1]] end
			byName[o[1]][2] = byName[o[1]][2] + o[2]
		end
	end
	return list
end

local function Crafters(e, index, onlineOnly)
	local seen, list = {}, {}
	for _, id in ipairs(e.r or {}) do
		for _, name in ipairs(index.crafters[id] or {}) do
			if not seen[name] and (not onlineOnly or ns.roster[name].online) then seen[name] = true; list[#list + 1] = name end
		end
	end
	return list
end

local function ByOnlineThenName(a, b)
	local na, nb = type(a) == "table" and a[1] or a, type(b) == "table" and b[1] or b
	local oa, ob = ns.roster[na] and ns.roster[na].online, ns.roster[nb] and ns.roster[nb].online
	if oa ~= ob then return oa and true or false end
	return ns.Short(na) < ns.Short(nb)
end

function Prep:Refresh()
	if not (self.page and ns.g) then return end
	local raid = self.raid
	local owned, index = BuildOwners(self.onlineOnly), ns.Recipes.BuildIndex()
	self.owned, self.index = owned, index
	local rows = {}
	rows[#rows + 1] = { header = (L["Bosses (%d)"]):format(#raid.bosses) }
	for _, b in ipairs(raid.bosses) do rows[#rows + 1] = { boss = b } end
	for _, section in ipairs({ { L["Useful consumables"], raid.consumables }, { L["Useful equipment"], raid.equipment } }) do
		rows[#rows + 1] = { header = section[1] }
		for _, e in ipairs(section[2]) do
			rows[#rows + 1] = { e = e, owners = #Owners(e, owned), crafters = #Crafters(e, index, self.onlineOnly) }
		end
	end
	for i, r in ipairs(rows) do r.idx = i end
	self.box:SetList(rows)
	self:RefreshDetail()
end

function Prep:RefreshDetail()
	local d, raid, e = self.detail, self.raid, self.selected
	local rows = {}
	if not e then
		d.icon:SetTexture("Interface\\Icons\\INV_Misc_Book_09")
		d.title:SetText(RaidName(raid))
		d.sub:SetText((L["%d players  ·  %s"]):format(raid.size, L[raid.biome]))
		d.head:SetScript("OnEnter", nil)
		local a
		for _, att in ipairs(ns.ATTUNEMENTS) do if att.key == raid.attune then a = att end end
		if a then
			-- Attunement status of max-level members.
			local attuned, missing, unknown = {}, {}, {}
			for _, info in ipairs(ns.rosterList) do
				if (info.level or 0) >= MaxLevel() and (not self.onlineOnly or info.online) then
					local c = ns.GetChar(info.name)
					local has = false
					for _, k in ipairs(c and c.att or {}) do if k == a.key then has = true end end
					table.insert(not c and unknown or has and attuned or missing, info.name)
				end
			end
			rows[#rows + 1] = { header = (L["%s attunement"]):format(a.short) }
			rows[#rows + 1] = { text = (L["%d attuned, %d not attuned, %d unknown (max level)"]):format(#attuned, #missing, #unknown) }
			if #missing > 0 then
				rows[#rows + 1] = { header = (L["Not attuned (%d)"]):format(#missing) }
				table.sort(missing, ByOnlineThenName)
				for _, name in ipairs(missing) do rows[#rows + 1] = { text = ns.ColoredName(name, true) } end
			end
		end
		if raid.facts then
			rows[#rows + 1] = { header = L["About this raid"] }
			for _, fact in ipairs(raid.facts) do rows[#rows + 1] = { text = L[fact] } end
		end
		rows[#rows + 1] = { header = L["How to use"] }
		rows[#rows + 1] = { text = L["Click a consumable or item to see who"] }
		rows[#rows + 1] = { text = L["has it and who can craft it."] }
		rows[#rows + 1] = { text = L["Items also show where to get them."] }
		rows[#rows + 1] = { text = L["Hover a boss marked (?) for its abilities."] }
	else
		d.icon:SetTexture(EntryIcon(e))
		d.title:SetText(EntryName(e))
		d.sub:SetText(e.note and L[e.note] or "")
		d.head:SetScript("OnEnter", function(h) ItemTooltip(h, e) end)
		local owners = Owners(e, self.owned)
		table.sort(owners, ByOnlineThenName)
		rows[#rows + 1] = { header = (L["Have it (%d)"]):format(#owners) }
		if #owners == 0 then rows[#rows + 1] = { text = GRAY_FONT_COLOR:WrapTextInColorCode(L["Nobody (that has the addon)."]) } end
		for _, o in ipairs(owners) do
			rows[#rows + 1] = { text = ns.ColoredName(o[1], true) .. (o[2] > 1 and HIGHLIGHT_FONT_COLOR:WrapTextInColorCode("  x" .. o[2]) or "") }
		end
		if e.r then
			local crafters = Crafters(e, self.index, self.onlineOnly)
			table.sort(crafters, ByOnlineThenName)
			rows[#rows + 1] = { header = (L["Can craft (%d)"]):format(#crafters) }
			if #crafters == 0 then rows[#rows + 1] = { text = GRAY_FONT_COLOR:WrapTextInColorCode(L["Nobody in the guild yet."]) } end
			for _, name in ipairs(crafters) do
				local known = {}
				for _, id in ipairs(e.r) do
					for _, n in ipairs(self.index.crafters[id] or {}) do
						if n == name then known[#known + 1] = ns.Recipes.Name(ns.Recipes.byID[id]) end
					end
				end
				local what = #e.r > 1 and GRAY_FONT_COLOR:WrapTextInColorCode("  " .. table.concat(known, ", ")) or ""
				rows[#rows + 1] = { text = ns.ColoredName(name, true) .. what }
			end
		end
		if e.items then
			rows[#rows + 1] = { header = L["Where to get it"] }
			local sources = SourceRows(e)
			for _, row in ipairs(sources) do rows[#rows + 1] = row end
			if not sources[1] then
				rows[#rows + 1] = { text = GRAY_FONT_COLOR:WrapTextInColorCode(L["Not in ForeverDB yet."]) }
			end
		end
		rows[#rows + 1] = { header = "" }
		rows[#rows + 1] = { text = GRAY_FONT_COLOR:WrapTextInColorCode(L["Click the entry again to go back."]) }
	end
	for i, r in ipairs(rows) do r.idx = i end
	d.box:SetList(rows)
end
