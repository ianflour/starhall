local _, ns = ...
local W = ns.W
local L = ns.L

-- Raid Prep tab: per raid, the likely boss types and biome, useful equipment and
-- consumables, and for each of them who in the guild has it (bags, bank, equipped)
-- and who can craft it (Professions tab data).
--
-- Boss names and order: the game's encounter list (client data, via ForeverDB). Boss
-- abilities: datamined from the client (game files and launch hotfixes; untested, may change).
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
	{ r = { 17556 }, note = "emergency heal (1050-1750)", best = { "TANK", "ALL" } },
	{ r = { 17580 }, note = "healers & casters: mana (1350-2250)", best = { "HEAL", "SPELL" } },
}
local FLASKS = {
	{ r = { 17635 }, note = "+1200 max health (tanks)", best = { "TANK" } },
	{ r = { 17636 }, note = "+2000 max mana (healers)", best = { "HEAL" } },
	{ r = { 17637 }, note = "+150 spell damage (casters)", best = { "SPELL" } },
}
-- Forever's own flasks: bonus only in Mount Hyjal, Hyjal Summit and Barrow Deeps (datamined).
local NATURAL_FLASKS = {
	-- Accuracy: +2% hit (talentsforever.com), Aggression: +2% crit (Icy Veins); Precision and Swiftness
	-- sizes aren't known.
	{ r = { 1293559 }, note = "+30 stamina; +2% hit in Hyjal & Barrow Deeps", best = { "MELEE", "HUNTER" } },
	{ r = { 1293560 }, note = "+30 stamina; +2% crit in Hyjal & Barrow Deeps", best = { "ROGUE", "WARRIOR:Fury", "HUNTER", "MAGE" } },
	{ r = { 1293561 }, note = "+30 stamina; fewer dodges & parries in Hyjal & Barrow Deeps", best = { "MELEE", "TANK" } },
	{ r = { 1293562 }, note = "+30 stamina; haste in Hyjal & Barrow Deeps", best = { "PHYS", "SPELL" } },
}
local ELIXIRS = {
	{ r = { 17571 }, note = "+25 agility, +2% crit (physical)", best = { "ROGUE", "HUNTER", "DRUID:Feral", "WARRIOR:Fury" } },
	{ r = { 11472 }, note = "+25 strength (melee)", best = { "WARRIOR", "PALADIN:Retribution", "SHAMAN:Enhancement", "DRUID:Feral" } },
	{ r = { 17557 }, note = "+18 strength & stamina (tanks, melee)", best = { "TANK", "WARRIOR:Fury" } },
	{ r = { 17573 }, note = "+35 spell damage (casters)", best = { "SPELL" } },
	{ r = { 11476 }, note = "+40 shadow damage (warlocks, shadow priests)", best = { "WARLOCK:Affliction", "WARLOCK:Demonology", "PRIEST:Shadow" } },
	{ r = { 26277 }, note = "+40 fire damage (fire mages, warlocks)", best = { "MAGE:Fire", "WARLOCK:Destruction" } },
	{ r = { 21923 }, note = "+15 frost damage (frost mages)", best = { "MAGE:Frost" } },
	{ r = { 24365 }, note = "+12 mana every 5 sec (healers)", best = { "HEAL" } },
	{ r = { 17555 }, note = "+18 intellect & spirit (healers)", best = { "PRIEST:Holy", "PRIEST:Discipline", "DRUID:Restoration", "SHAMAN:Restoration" } },
	{ r = { 17554 }, note = "+450 armor (tanks)", best = { "TANK" } },
	-- Forever's new elixirs (effects from the client's spell data).
	{ r = { 1250778 }, note = "+400 health, +500 armor", best = { "TANK" } },
	{ r = { 1250800 }, note = "+25 strength, +2% crit (melee)", best = { "WARRIOR:Fury", "WARRIOR:Arms", "PALADIN:Retribution", "SHAMAN:Enhancement" } },
	{ r = { 1250799 }, note = "+18 strength & agility (physical)", best = { "DRUID:Feral", "SHAMAN:Enhancement", "WARRIOR", "ROGUE" } },
	{ r = { 1250777 }, note = "+25 agility & intellect (hunters)", best = { "HUNTER", "SHAMAN:Enhancement" } },
	{ r = { 1250786 }, note = "+25 intellect, +2% crit (casters)", best = { "MAGE", "WARLOCK:Destruction", "SHAMAN:Elemental", "DRUID:Balance" } },
	{ r = { 1250792 }, note = "+40 nature damage (druids, shamans)", best = { "DRUID:Balance", "SHAMAN:Elemental" } },
	{ r = { 1250782 }, note = "+40 healing (healers)", best = { "HEAL" } },
	{ r = { 1250790 }, note = "+20 mana every 5 sec (healers)", best = { "HEAL" } },
	{ r = { 1250787, 1250797 }, note = "+25 spirit, +2% crit (healers)", best = { "PRIEST:Holy", "PALADIN:Holy", "DRUID:Restoration" } },
}
-- Forever's 30 sec potions: Frenzy +80 attack power, Spellblasting +47 spell damage,
-- Mender's +88 healing.
local BURST = {
	{ r = { 1251740 }, note = "30 sec burst", best = { "PHYS" } },
	{ r = { 1251734 }, note = "30 sec burst", best = { "SPELL" } },
	{ r = { 1251747 }, note = "30 sec burst", best = { "HEAL" } },
	{ r = { 17552 }, note = "rage and +60 strength for 20 sec (warriors)", best = { "WARRIOR" } },
}
-- Juju (Winterfall furbolgs, Winterspring), firewater and other buffs that count like elixirs:
-- one Strength and one Attack Power buff (Icy Veins' Forever guides).
local BUFFS = {
	{ items = { 12451 }, note = "+30 strength (not with Elixir of Greater Strength)", best = { "TANK", "MELEE" } },
	{ items = { 12460 }, note = "+40 attack power (not with firewater)", best = { "TANK", "MELEE" } },
	{ items = { 246948, 12820 }, note = "+35 attack power (not with Juju Might)", best = { "TANK", "MELEE" } },
	{ items = { 20004 }, note = "+12 health every 5 sec (tanks)", best = { "TANK" } },
	{ items = { 9088 }, note = "+10 shadow resistance; attackers take more physical damage (tanks)", best = { "TANK" } },
}
-- Blasted Lands buffs: one at a time, beside elixirs of the same stat.
local BLASTED = {
	{ items = { 8411 }, note = "Blasted Lands: +25 stamina", best = { "TANK" } },
	{ items = { 8412 }, note = "Blasted Lands: +25 agility", best = { "ROGUE", "HUNTER", "DRUID:Feral", "TANK", "WARRIOR" } },
	{ items = { 8410 }, note = "Blasted Lands: +25 strength", best = { "WARRIOR", "PALADIN:Retribution", "SHAMAN:Enhancement", "DRUID:Feral" } },
}
-- Forever's staff imbue scrolls (1 hour, staff only; effects from the client's spell data).
-- Spellbreak's spell is still encrypted in the game files.
local STAFF_IMBUES = {
	{ items = { 277502 }, note = "staff, 1 hour: +1% spell crit (casters)", best = { "MAGE", "WARLOCK:Destruction", "PRIEST:Holy", "DRUID:Balance" } },
	{ items = { 277494 }, note = "staff, 1 hour: +0.5% spell hit (casters)", best = { "SPELL" } },
	{ items = { 277500 }, note = "staff, 1 hour: +20 fire damage (fire mages, warlocks)", best = { "MAGE:Fire", "WARLOCK:Destruction" } },
	{ items = { 277501 }, note = "staff, 1 hour: +20 frost damage (frost mages)", best = { "MAGE:Frost" } },
	{ items = { 277503 }, note = "staff, 1 hour: effect still encrypted in the game files", best = { "SPELL" } },
}
-- Buff food: one Well Fed buff at a time. Effects as changed by Forever (client spell data).
local FOOD = {
	{ r = { 1225762, 1225763 }, note = "feast for the raid: +20 AP, +23 spell damage, +44 healing, +10 stamina", best = { "ALL" } },
	{ r = { 25659 }, note = "well fed: +25 stamina", best = { "TANK" } },
	{ r = { 1250145, 1250158 }, note = "well fed: +20 stamina", best = { "TANK" } },
	{ r = { 1250147, 1250148 }, note = "well fed: +20 strength", best = { "WARRIOR", "PALADIN:Retribution", "SHAMAN:Enhancement", "DRUID:Feral" } },
	{ items = { 20452 }, note = "well fed: +20 strength", best = { "WARRIOR", "PALADIN:Retribution", "SHAMAN:Enhancement", "DRUID:Feral" } },
	{ r = { 1250146, 1250149 }, note = "well fed: +20 agility", best = { "ROGUE", "HUNTER", "DRUID:Feral", "WARRIOR:Fury" } },
	{ r = { 1250143, 1250144, 1250152 }, note = "well fed: +20 intellect", best = { "HEAL", "MAGE", "WARLOCK" } },
	{ r = { 18243 }, note = "well fed: +22 spell damage", best = { "SPELL" } },
	{ r = { 18240 }, note = "well fed: +1% crit", best = { "PHYS" } },
	-- Not Well Fed: they stack with the food above.
	{ items = { 12217 }, note = "melee hits may deal fire damage; eat your Well Fed food first", best = { "MELEE" } },
	{ items = { 21151 }, note = "drink: +15 stamina, beside food and chili", best = { "ALL" } },
}
local CLEANSE = {
	{ r = { 11452 }, note = "removes a curse, disease, poison or magic effect every 5 sec", best = { "ALL" } },
	{ r = { 17572 }, note = "removes a curse, a disease and a poison", best = { "ALL" } },
	{ r = { 23787 }, note = "removes poisons (First Aid)", best = { "ALL" } },
}
local ROYAL_SEAL = { 18465, 18466, 18467, 18468, 18469, 18470, 18471, 18472, 18473 } -- one per class

---------------------------------------------------------------------------
-- Stacking. Game rules: one flask at a time; one Well Fed buff (every buff food's spell has
-- the client's Well Fed label, 4697); every potion shares one 2-minute cooldown (client spell
-- category 4, "Combat Consumable (Potion)"); a staff holds one imbue. Elixirs stack with a
-- flask, food and each other, but when two raise the same stat only the higher bonus counts
-- (community-tested, e.g. two +2% crit elixirs give 2%; not confirmed by Blizzard). Juju and
-- firewater count like elixirs: one Strength and one Attack Power buff. One Blasted Lands buff
-- at a time, beside elixirs. Dragonbreath Chili and Rumsey Rum aren't Well Fed: they stack
-- with it (Icy Veins' and RankedBoost's Forever guides).
---------------------------------------------------------------------------
local KIND = {} -- recipe or item ID -> "FLASK", "FOOD", "POTION", "IMBUE" or "ELIXIR"
local function Kind(kind, list)
	for _, e in ipairs(list) do
		for _, id in ipairs(e.r or {}) do KIND[id] = kind end
		for _, id in ipairs(e.items or {}) do KIND[id] = kind end
	end
end
Kind("FLASK", FLASKS); Kind("FLASK", NATURAL_FLASKS); Kind("ELIXIR", ELIXIRS); Kind("FOOD", FOOD)
Kind("POTION", HEAL_MANA); Kind("POTION", BURST); Kind("IMBUE", STAFF_IMBUES)
Kind("ELIXIR", BUFFS); Kind("BLASTED", BLASTED)
KIND[12217], KIND[21151] = "CHILI", "DRINK"
-- Protection, slaying, Free Action, Restorative, Purification and Stoneshield potions.
for _, id in ipairs({ 17575, 17578, 17577, 17576, 17574, 1251753, 1251752, 9224, 6624, 11452, 17572, 17570 }) do KIND[id] = "POTION" end
-- The stats each elixir or buff raises (from the client's spell data), by recipe or item.
local STATS = {
	[17571] = { "AGI", "CRIT" }, [11472] = { "STR" }, [17557] = { "STR", "STA" }, [17573] = { "SPD" },
	[11476] = { "SHADOW" }, [26277] = { "FIRE" }, [21923] = { "FROST" }, [24365] = { "MP5" },
	[17555] = { "INT", "SPI" }, [17554] = { "ARMOR" }, [1250778] = { "HP", "ARMOR" }, [1250800] = { "STR", "CRIT" },
	[1250799] = { "STR", "AGI" }, [1250777] = { "AGI", "INT" }, [1250786] = { "INT", "CRIT" }, [1250792] = { "NATURE" },
	[1250782] = { "HEAL" }, [1250790] = { "MP5" }, [1250787] = { "SPI", "CRIT" }, [1250797] = { "SPI", "CRIT" },
	[12451] = { "STR" }, [12460] = { "AP" }, [246948] = { "AP" }, [12820] = { "AP" }, [20004] = { "HP5" }, [9088] = { "SHADOWRES" },
}
Prep.KIND, Prep.STATS = KIND, STATS -- tests
local STAT_NAME = {
	AGI = L["agility"], STR = L["strength"], STA = L["stamina"], INT = L["intellect"], SPI = L["spirit"],
	CRIT = L["crit"], SPD = L["spell damage"], HEAL = L["healing"], MP5 = L["mana regeneration"], ARMOR = L["armor"],
	HP = L["health"], AP = L["attack power"], HP5 = L["health regeneration"], SHADOWRES = L["shadow resistance"], FIRE = L["fire damage"], FROST = L["frost damage"], SHADOW = L["shadow damage"], NATURE = L["nature damage"],
}

-- Best setup per role or spec: the flask, elixirs and buffs whose stats never overlap (a slot
-- lists versions of one buff: drink one), a Blasted Lands buff, one Well Fed food plus what
-- stacks with it, a staff imbue and the potions in the order to drink them. Alternatives are
-- listed best first; a raid shows only those it lists (natural flasks: Hyjal & Barrow Deeps).
local CASTER_FOOD, HEAL_FOOD = { 1225762, 1225763, 18243 }, { 1225762, 1225763, 1250143, 1250144, 1250152 }
local STR_BUFF, AP_BUFF = { 12451, 11472 }, { 12460, 246948, 12820 }
local function Caster(name, best, elixirs, imbue)
	return { name = name, best = best, flask = { 17637, 1293562 }, elixirs = elixirs, food = CASTER_FOOD,
		extras = { 21151 }, imbue = imbue, potions = { 1251734, 17580 } }
end
Prep.SETUPS = {
	{ name = "Tanks", best = { "TANK" }, flask = { 17635, 1293561 },
		elixirs = { { 1250778 }, { 17571 }, STR_BUFF, AP_BUFF, { 20004 }, { 9088 } }, blasted = { 8411, 8412, 8410 },
		food = { 25659, 1250145, 1250158, 20452 }, extras = { 12217, 21151 }, potions = { 17570, 17556 } },
	{ name = "Strength melee", best = { "WARRIOR:Arms", "WARRIOR:Fury", "PALADIN:Retribution", "SHAMAN:Enhancement" },
		flask = { 1293560, 17635 }, elixirs = { { 17571 }, STR_BUFF, AP_BUFF }, blasted = { 8410, 8412 },
		food = { 20452, 1250147, 1250148 }, extras = { 12217, 21151 }, potions = { 1251740, 17556 } },
	{ name = "Agility melee", best = { "ROGUE", "DRUID:Feral" }, flask = { 1293560, 17635 },
		elixirs = { { 17571 }, STR_BUFF, AP_BUFF }, blasted = { 8412, 8410 },
		food = { 1250146, 1250149 }, extras = { 12217, 21151 }, potions = { 1251740, 17556 } },
	{ name = "Hunters", best = { "HUNTER" }, flask = { 1293560, 17635 },
		elixirs = { { 17571 }, { 1250790 } }, blasted = { 8412 },
		food = { 1250146, 1250149 }, extras = { 21151 }, potions = { 1251740, 17580 } },
	Caster("Fire mages", { "MAGE:Fire" }, { { 17573 }, { 26277 }, { 1250786 } }, { 277500, 277502 }),
	Caster("Frost mages", { "MAGE:Frost" }, { { 17573 }, { 21923 }, { 1250786 } }, { 277501, 277502 }),
	Caster("Arcane mages", { "MAGE:Arcane" }, { { 17573 }, { 1250786 } }, { 277502, 277494 }),
	Caster("Warlocks", { "WARLOCK" }, { { 17573 }, { 11476 }, { 26277 }, { 1250786 } }, { 277502, 277494 }),
	Caster("Shadow priests", { "PRIEST:Shadow" }, { { 17573 }, { 11476 }, { 1250790 } }, { 277494 }),
	Caster("Nature casters", { "DRUID:Balance", "SHAMAN:Elemental" }, { { 17573 }, { 1250792 }, { 1250786 } }, { 277502, 277494 }),
	{ name = "Priest & druid healers", best = { "PRIEST:Holy", "PRIEST:Discipline", "DRUID:Restoration" }, flask = { 17636 },
		elixirs = { { 1250782 }, { 1250790 }, { 1250797, 1250787 } }, food = HEAL_FOOD, extras = { 21151 },
		imbue = { 277502 }, potions = { 1251747, 17580 } },
	{ name = "Paladin & shaman healers", best = { "PALADIN:Holy", "SHAMAN:Restoration" }, flask = { 17636 },
		elixirs = { { 1250782 }, { 1250790 }, { 1250786 } }, food = HEAL_FOOD, extras = { 21151 },
		imbue = { 277502 }, potions = { 1251747, 17580 } },
}
local function Join(...)
	local out = {}
	for _, list in ipairs({ ... }) do for _, e in ipairs(list) do out[#out + 1] = e end end
	return out
end

-- Bosses: { name, creature type (short), details for the tooltip }. Barrow Deeps: numbers,
-- tactics and types from talentsforever.com (Warcraft Logs of Dec 10 for the first five bosses,
-- game data scaled to level 60 for the rest; read Dec 11, 2026). Hyjal Summit and Onyxia: the
-- same site (Warcraft Logs of Dec 10 for all 13 Hyjal bosses). Names, order and the
-- boss-to-encounter mapping come from the client's DungeonEncounter table and the "Conqueror"
-- achievements (build 71346). Abilities are datamined from that build plus the keys and
-- hotfixes the server sent at raid launch (Dec 10, 2026), which unlocked the encrypted boss
-- spells; numbers and encounter names as of the Dec 11 hotfixes (bosses tuned down). Which spell belongs to which boss is read from the spell texts and names. Creature
-- types are partly guessed: "?" marks the unconfirmed.
Prep.RAIDS = {
	{
		key = "BARROW", name = "Barrow Deeps", mapID = 3052, size = 10,
		biome = "Cavernous / Underground · Stronghold (possibly Haunted)",
		picture = { file = "Interface\\AddOns\\ForeverDungeonJournal\\Media\\BarrowDeepsHome", w = 512, h = 256, cover = true, addon = "ForeverDungeonJournal" },
		quests = {
			{ faction = 2819, icon = 275977, en = "The Watchers",
				note = "Barrow Deeps faction: trash gives reputation until Friendly; Honored opens the prison" },
		},
		facts = {
			"Entrances: Winterspring (Ruins of Kel'Theril,",
			"~50,47: Chillhowl first), Mount Hyjal",
			"(Tainted Foothills, ~70,62: Well of Sorrow",
			"first), and a portal behind Varrox",
			"Bleakhoof (Blackmaw Hold). No repair vendor.",
			"8 bosses, plus Umbrinoth in the game files.",
			"Bosses 1-5 drop shards for the Brooch",
			"of the Wardens. With the Intricate Filigree",
			"(Honored, Nelanna Keeneye, Winterspring)",
			"it opens the prison with the last bosses.",
			"Weekly lockout.",
			"Raid weapons: Holy, vs Demons & Undead.",
		},
		bosses = {
			{ "Chillhowl", "Beast (yeti)", "Numbers from Dec 10 logs, before that day's hotfix (20% less health, swings 25% and Blizzard 10% weaker). Stalagmite Upheaval: runs under a player and bursts for ~1,560 frost within 5 yards; the top killer, so stay 5 yards apart. Rime Slam: 1 sec cast, ~2,190 frost on the tank; each Bitter Cold stack makes the next one 2% stronger: swap tanks at about 10 stacks. Snowlder Toss: a boulder on a marked player, ~2,970 frost within 5 yards. Frigid Squall pulls everyone in for about 10 sec while Blizzard deals ~700 frost every 2 sec: top the raid up before it. When it ends, Furious Smash: ~2,500 frost within 20 yards (be farther away), leaving Snowdrift ice (~1,250 frost every 2 sec). Tank him near the edge and move to clean floor after each Smash." },
			{ "Well of Sorrow", "Elemental (water)", "Numbers from Dec 10 logs, before that day's hotfix (20% less health, Power Overwhelming 20% weaker per stack). Enrage at 4 min: 150% faster attacks. Power Overwhelming: near it, spells cost no mana and haste grows 3% per stack, but every 3 sec you and everyone within 8 yards take frost damage; the top killer. A Corrupted Tear's Fel Drenched puddle clears it and blocks it for 30 sec. Merciless Flood: 2 sec cast, ~1,480-1,640 frost to everyone, about 7 per kill: top the raid up before it. Violent Swell: ~940 frost to everyone while nobody is in melee, so a tank stays in melee all fight. Hydraulic Press: ~2,810 frost on the tank. 3 Corrupted Tears between Power Overwhelming waves: tank them and cleave them down. Spread 8 yards apart." },
			{ "Amethrax", "Giant (crystal)", "Numbers from Dec 10 logs, before that day's hotfix (swings 25% weaker, Geode Pulse 10% weaker). Crystal Breaker: 1 sec cone, ~7,810 physical with knockback; Jagged Wounds makes the next one 50% stronger for 20 sec, so swap tanks after every Breaker, backs to a wall. It starts most wipes: melee stay out of his front. Geode Pulse: 1.9 sec cast, ~1,125 arcane to everyone, then 140 per sec for 5 sec: top the raid up before it. Unstable Amethyst: ~625 arcane per sec while in it. Amethyst Attunement draws in crystals 3-6 times per kill, then Amethyst Expulsion. Amethyst Cleave is in the game data but hit nobody in logged kills." },
			{ "Khalith the Dreadspinner", "Beast (spider)", "Two spiders: Khalith (small, can't be tanked: fixates a player about 10 times per kill) and Broodweaver Arrax (large, tanked, half again Khalith's health). If Khalith dies first Arrax goes berserk, if Arrax dies first Khalith enrages: bring them down together. Numbers from Dec 10 logs, before that day's hotfix (10% less health, swings 25% weaker, Blight 10% weaker). Ruinous Blight: ~2,110 nature to everyone, then a poison: 375 every 3 sec for 15 sec, 6-8 times per kill; the top killer. Paladins, druids and shamans cure the poison. Dreadful Pierce: Arrax's 2 sec cast, ~9,370 physical on the tank, 11-13 per kill: plan a cooldown or big heal for each. Coiled Gallows cocoons a player (break out at once); Binding Webs slow by 30%. Slow Khalith: Hamstring, Crippling Poison, Frost Shock, Earthbind." },
			{ "Elder Tangleclaw", "Humanoid (furbolg)", "About 650,000-715,000 health (estimated from kills). Numbers from Dec 10 logs, before that day's hotfix (20% less health on him, his totems and bubbles; swings 25% weaker). Two of four totems at a time, about 24,400 health each, hurt only by single-target damage. Fire: Flame Nova, ~510 fire to everyone, each one 20% stronger for a minute. Water: Crushing Waters traps a player in a bubble that hurts every 1.5 sec and blocks casting: break it (killing the totem doesn't free them). Earth: 4 Earthen Rumblers, then one more every 5 sec until the totem dies (a tank picks them up). Wind: Furious Assault, each of his swings speeds his attacks by 10% until the totem dies. Chain Lightning: 3 sec cast, ~2,000 nature, jumps to up to 5 more (spread out). Late in the fight Totemic Resurgence brings back every totem: the hardest part." },
			{ "Ravus and Darlissa", "Demon (sayaad)", "Encounter \"Torment of the Sayaad\". They share health. Primal Attraction pulls players toward their soulmate; reaching it charms them (Love Crazed), and Heartbreak kills a charmed player. At 7 charmed subjects one of them enrages. Passion Nova: 80 shadow nearby. Ravish: 310 on the tank." },
			{ "Del'lynar Songwood", "Humanoid (night elf)", "Not killed yet; numbers from game data. Arcane Orb: 4 charges, flies at his target; each player it touches takes ~780 arcane and uses a charge, and the charges left hit the raid. Runic Tempest: a rune on a player for 12 sec, ~620 arcane within 5 yards of them (move away). Inexorable Advance: he blinks, ~2,800 arcane within 10 yards of him and each of his Arcane Images (immune: Astral Presence), leaving Overflowing Mana pools (~620 every half second). Time Stop: raid stunned 12 sec. Open Portal: 5 sec cast, a portal to parts unknown." },
			{ "Sonya Darkhallow", "Humanoid (warden)", "Encounter \"The Fallen Warden\". Not killed yet; numbers from game data. Fan of Knives: ~2,650 physical around her, then a bleed every 3 sec for 15 sec. Shadowstep: she appears by a player, and a shadow wave hits their spot for ~2,340 shadow. Shadow Barrage: 3 sec cast, a ring of ~2,970 shadow with knockback that leaves Shadow Pools (~470 shadow per sec). Shadow Wave: 2 sec channel, shadow damage within 30 yards with knockback. Enveloping Shadows: 3 sec cast, she vanishes, shadow damage to all, then knives at one player's spot. Shadow Strike: shadow damage over time, -25% speed, -95% armor. Shadow and poison traps root for 6 sec. Avatar of Vengeance: 99% less damage taken, reflects spells, summons invulnerable spirits." },
			{ "Umbrinoth", "Demon (pit lord)", "In the game files as a 9th encounter, but not in the achievement: maybe hidden. Marks of the Legion on 2 players: Mark of Doom kills them and those nearby after 10 sec, and dispelling it deals 600 shadow nearby (spread out first); Mark of Chaos leaves Legion Flames, then an Infernal. Nether Tears spawn Fel Imps; Felguards and Felhunters too. Infernal Slash: 270 fire split in a cone. Rain of Chaos, Cave In (2 sec stun)." },
		},
		consumables = Join({
			{ r = { 17575 }, note = "frost: Chillhowl, Well of Sorrow", best = { "ALL" } },
			{ r = { 17578 }, note = "shadow: Sonya, Ravus & Darlissa, Mark of Doom", best = { "ALL" } },
			{ r = { 17577 }, note = "arcane: Amethrax's Geode Pulse, Del'lynar", best = { "ALL" } },
			{ r = { 17576 }, note = "nature: Khalith's Ruinous Blight, Tangleclaw's Chain Lightning", best = { "ALL" } },
			{ r = { 17574 }, note = "fire: Umbrinoth, Tangleclaw's Flame Nova", best = { "ALL" } },
			{ items = { 13180 }, note = "AoE damage to undead", best = { "ALL" } },
			{ r = { 1251753 }, note = "+180 AP vs beasts for 5 min (Chillhowl, Khalith)", best = { "PHYS" } },
			{ r = { 1251752 }, note = "+105 spell damage vs elementals for 5 min (Well of Sorrow)", best = { "SPELL" } },
		{ items = { 9224 }, note = "+180 AP vs demons for 5 min (Ravus & Darlissa, Umbrinoth)", best = { "PHYS" } },
		}, Rows(CLEANSE, { [23787] = "cures Khalith's Ruinous Blight poison" }), {
			{ r = { 6624 }, note = "stun & root immunity (webs, traps, Paralyzing Venom)", best = { "TANK", "MELEE" } },
			{ r = { 17570 }, note = "+2000 armor: Crystal Breaker, Dreadful Pierce (tanks)", best = { "TANK" } },
		}, HEAL_MANA, BURST, STAFF_IMBUES, NATURAL_FLASKS, FLASKS, ELIXIRS, BUFFS, BLASTED),
		food = FOOD,
		equipment = {
			{ items = { 277136 }, note = "opens Vord'anaar Prison inside (datamined)", best = { "ALL" } },
			{ items = { 13209 }, note = "AP vs undead", best = { "PHYS" } },
			{ items = { 19812 }, note = "spell damage vs undead", best = { "SPELL" } },
			{ items = { 13246 }, note = "AP proc vs undead", best = { "WARRIOR:Fury", "WARRIOR:Arms", "ROGUE:Combat", "PALADIN:Retribution" } },
			{ items = { 275347 }, note = "stuns undead", best = { "ALL" } },
			{ items = ROYAL_SEAL, variants = true, note = "humanoids / Cavernous / Haunted (by class)", best = { "ALL" } },
			{ items = { 279910 }, note = "beast bosses", best = { "HUNTER", "WARRIOR:Arms", "WARRIOR:Fury" } },
			{ items = { 280071 }, note = "bonus agility near elementals", best = { "ROGUE", "HUNTER", "DRUID:Feral" } },
			{ items = { 13966, 274386 }, note = "Stronghold", best = { "TANK" } },
			{ items = { 272440 }, note = "Stronghold", best = { "WARRIOR:Protection", "PALADIN:Protection" } },
			{ items = { 19287 }, note = "Stronghold", best = { "MELEE" } },
			{ items = { 11302 }, note = "Haunted", best = { "TANK" } },
			{ items = { 20512 }, note = "Haunted", best = { "HEAL", "SPELL" } },
		},
	},
	{
		key = "SUMMIT", name = "Hyjal Summit", mapID = 2981, size = 20,
		biome = "Forest & Grassland · Mountainous",
		picture = { file = "Interface\\AddOns\\ForeverDungeonJournal\\Media\\HyjalSummitHome", w = 512, h = 256, cover = true, addon = "ForeverDungeonJournal" },
		quests = {
			{ faction = 2765, icon = 274025, en = "Guardians of Hyjal",
				note = "Mount Hyjal faction: Rousing Seed Pod at Revered, tabard at Exalted" },
			{ q = { 92169 }, icon = 274379, note = "Guardians of Hyjal chain at the Summit of Eternity, by the raid's flight point" },
			{ q = { 92833 }, icon = 274379, note = "Guardians of Hyjal and Cenarion Circle reputation" },
			{ q = { 93521 }, icon = 274379, note = "Guardians of Hyjal: Ve'han's research notes" },
			{ q = { 92346, 92345 }, icon = 274379, note = "breadcrumb to Nordrassil (Darnassus / Thunder Bluff)" },
		},
		facts = {
			"At the summit of Mount Hyjal.",
			"Route: Everlook, Darkwhisper Gorge,",
			"then the Summit of Eternity flight point.",
			"13 bosses; The Wild King is last.",
			"Shrouding potions from Evie Whirlbrew",
			"(Everlook) help sneak through the gorge.",
			"Door east of the flight point, ~89,32.",
			"Bandalar first, then three paths in any",
			"order: north (Gloomlurker, Gharalis,",
			"Kathris), east (Ancient of Decay,",
			"Battalion, Sylvestris), south (Anara,",
			"Minderel, Stillwind). Then Council of",
			"Thorns, Nythus and The Wild King.",
			"Weekly lockout.",
			"Fear answers: Fear Ward, Tremor Totem.",
			"New in the files (Dec 11): Archimonde's",
			"Fall, an instance with Archimonde.",
		},
		bosses = {
			{ "Bandalar", "Humanoid (centaur)", "Numbers from Dec 10 logs, before that day's hotfix (20% less health on him and his Treants, Thorns Aura 15% weaker). Thorns Aura: ~146 nature to every melee attacker per swing, about half of all damage: heal the melee and tanks. Heaven's Wrath: 2 sec cast on 3 players, can't be dispelled; about 5 sec later ~2,980 nature to them and everyone within 10 yards: run out. It starts about a third of wipes. Wild Slash: 1 sec cast, ~5,310 nature in a 15-yard cone: face him away. Force of Nature: 10 sec channel, about 7 Treants (~28,000 health) 20 sec in, then about every minute: an off-tank drags them onto him for cleave. Entangling Roots: 9 sec root, magic: dispel it on anyone who also has Heaven's Wrath." },
			{ "Ancient of Decay", "Elemental? Undead?", "Numbers from Dec 10 logs, before that day's hotfix (20% less health, swings 25% and Mycosis 20% weaker). Mycosis: a disease, ~412 nature per sec for up to 5 min, almost half of all damage; priests, paladins and shamans dispel it (not druids), but each dispel grows a fungus patch where the player stands: dispel at the edge of the group. Spore Explosion: floor fungi hit everyone next to them after a 5 sec cast; it starts nearly half of wipes: step away. Spore-Scarred: +20% nature damage taken for 5 min. Rotting Breath: everyone within 15 yards in front takes 25% less healing for 30 sec: face him away, tanks take turns. Putrid Strike: on a player within 20 yards. Putrefaction: mushrooms grow where players stood when it began: move him and the raid to fresh ground." },
			{ "Time-Lost Battalion", "Humanoid?", "Three commanders, one at a time: Vaelorian the Sightless first; Basaltus the Colossus (stone giant) joins when Vaelorian is a little under half health, Astraea, Spritewing Matriarch (faerie dragon) when Basaltus is; each comes back below half and they die one at a time. Numbers from Dec 10 logs, before that day's hotfix (swings 25% weaker, Chaotic Attack and Phasic Rend 10%). Basaltus: Boulder Toss where he faces can kill in one hit (turn him away); Avalanche Wave, 4 sec cast, ~625 physical to all and throws them up. Vaelorian: Chaotic Attack, ~1,406 chaos within 10 yards of random players (stay 10 yards apart); Fel Kindling, ~515 fire to a player and those near, magic: dispel fast; Chaos Brand leaves fel fire (~937 per sec); Metamorphosis, demon for 20 sec. Astraea: Phasic Rend on her tank, the largest single source of damage; Prismatic Aegis, a shield that soaks 100,000 damage while missiles hit everyone near (~2,284-2,402 arcane): break it; Arcane Bloom, ~937 arcane per sec, magic: dispel once the player is clear. An off-tank holds the troops and taunts each returning commander at once." },
			{ "Sylvestris Dusksong", "Humanoid (night elf)", "Encounter \"Sylvestris and Stormwraith\": they share one health pool (Everlasting Bond). Numbers from Dec 10 logs. Stormwraith flies off at the pull and lands at about 75% (a second tank picks it up); she mounts at about 50%. Elune's Grace: one of them takes 99% less damage, about twice per kill: hit the other. Ricochet: 2 sec cast, ~1,874 physical bouncing to up to 20 players; Storm Leap: ~2,343 nature on a player and a 30% slow within 10 yards, about 23 times per kill: spread out. Charged Shot: 4 sec cast, ~7,810 physical on her target (tank cooldown). Rain of Arrows: ~1,874 physical per sec while in it. Ruination: a curse, ~8,669-10,075 shadow after 10 sec: mages and druids remove it first. Rupture: a bleed on someone within 10 yards of Stormwraith. The easiest of the 13." },
			{ "Old Gloomlurker", "Beast? Undead?", "Numbers from Dec 10 logs, before that day's hotfix (Horrors 25% less health, Gruesome Wail 10% weaker). The tank pulls him into the lake; nobody leaves the water (it resets him). Beseech the Mists: 3 sec cast, a Mist-Forgotten Horror (~56,000 health) at a random spot, hidden by fog past ~30 yards; near him it heals 10% per sec (Renewing Fog). While it lives it channels Writhing Agony, ~328 nature to the raid every 2 sec, over half of all damage: kill each Horror fast, away from him. Gruesome Wail: ~1,687 physical to everyone within 30 yards, about 5 times per kill: ranged and healers stay farther. Mournful Blow knocks the tank back and drops threat: the second tank stays close. Foglurkers add melee damage." },
			{ "Gharalis the Abyssal", "Beast (lizard)", "Numbers from Dec 10 logs, before that day's hotfix (swings 25% weaker, Boiling Scream 10% weaker and its bleed 20%). Before the pull, ranged carry Pearls of Elune from the lake to the empty stands (each lasts about a minute; avoid the fish). Boiling Scream: 2 sec cast, ~1,013-1,238 physical to everyone within 60 yards, then a bleed of ~225-275 every 2 sec for 30 sec, not dispellable: over half of all damage. Vicious Bite: ~9,841 physical on the tank plus a bleed of ~1,250 per sec for 20 sec: swap tanks after every bite. Rotting Spit: ~1,562 shadow where it lands and a nature pool (~843-1,031 per sec for 40 sec): spread, walk him in a slow circle. Reeking Miasma: 30% slow and nature damage to you and those near you; not dispellable, wash it off in the water. At about 40% Kathris's ghost flees (Piercing Wail: raid stunned 8 sec, top everyone up first); an off-tank picks her up. When she returns (Unstable Possession) he deals 5% more and takes 20% more damage: use cooldowns." },
			{ "Kathris the Haunted", "Undead?", "Her fight starts at about 40% health. Numbers from Dec 10 logs. Fractured Soul (Soul Rip): marks about 5, then 8, then 11-12 players; after 5 sec each takes 15% of their health as shadow, is stunned 2 sec, and a Fragmented Soul splits off: marked players run out. Malady: each soul that reaches her gives everyone within 100 yards ~625 shadow per sec for 5 sec; the top killer, so kill the souls before Soul Tether (3 sec cast, calls them all to her). Each soul also gives her 2% more shadow damage (Soul Vigor). Shriek: 2 sec cast every 10-15 sec, kick every one; if it lands, ~2,343 shadow and a 6 sec silence for the raid. Shrouding Bolt: ~5,057-5,877 shadow on the tank, and the next one deals double for 25 sec: the other tank taunts after each. Haunt: shadow damage to everyone for 5 sec. Tortured Mind: a curse, remove it (mages, druids). Aura of Fear: 3 sec fear within 50 yards." },
			{ "Anara Chillwind", "Humanoid (night elf)", "Encounter \"Priestess of the Eclipse\". The hardest of the 13: 94% of pulls wipe. Numbers from Dec 10 logs, before that day's hotfix (20% less health; Starfall lands half a second later and marks the ground first; Lunar Cascade and Singularity 20% weaker). Starfall: 2.5 sec cast, a star on each spot a player stood, ~4,842 arcane within 3 yards: the top killer, spread out and move. Lunar Mark: ~723-760 arcane per sec until dispelled, leaving a slowing Collapsing Star; Umbral Mark: ~1,523-1,601 shadow every 3 sec, leaving an Umbral Void that pulls within 20 yards and kills on touch: the marked player steps away before the dispel. Lunar Fire on the tank: ~2,589-2,722 arcane, then ~2,343 every 4 sec, and ~3,046-3,202 to everyone within 20 yards when it ends: swap tanks, walk out first. Lunar Cascade: she moves to the middle, ~1,306-1,443 arcane to the raid and a knockback, the largest share of damage: top the raid up. Singularity: 2 sec cast, a 15 sec gravity well (~226-250 shadow every half second, kills in the centre): run out." },
			{ "Elder Minderel", "Humanoid (night elf)", "Encounter \"The Restoration of Ala'ro\". Minderel takes no damage until Ala'ro, a friendly polar bear, is healed to full: healers do that first. Numbers from Dec 10 logs, before that day's hotfix (Minderel and Ala'ro 10% less health, Moonfire 10% weaker). Moonfire: ~1,841-2,138 arcane, then ~1,194 every 3 sec for 12 sec, about half of all damage. Huntresses Aelandra and Sylandri: tank them apart and kill one at a time; Lunar Rage, 5 sec cast, ~2,655 arcane within 12 yards then ~2,000 per sec: get away; their Glaives bounce between players. Druids of the Claw go berserk and kill tanks: chain-stun them, don't tank them. Lucent Beam (magic) and Bloom (poison, ~609-640 nature per sec for 30 sec): dispel and cure. Cyclone: 6 sec stun, step out of its line. Crystallize: 10 sec stun, and he takes 25% more fire meanwhile: save fire damage for it." },
			{ "Tracker Stillwind", "Humanoid (night elf)", "Numbers from Dec 10 logs. Serrated Barb: an arrow on a random player, ~2,226-2,460 physical, then ~1,066-1,121 every 3 sec for 15 sec: the top killer. Biting Chill: frost every 3 sec, a 10% slow, and hits 25% harder; with the Barb over half of all damage. Burning Blade: ~3,121-3,450 fire on a player within 20 yards. Pierce Armor: ~1,093 physical on the tank and 75% less armor for 15 sec: swap tanks every time. Multi-Shot: 4 sec cone, ~1,484-1,640 physical per sec: step out, face him to one side. Freezing Arrow: traps arm after 3 sec at several players' spots (Freezing Trap: 6 sec frozen, ~1,900-2,100 frost) and ice slows 35%: move within 3 sec. Howling Wind, about 4 times per kill: pushes lightly, then hard, and off the plateau kills: walk into it while it is light." },
			{ "Council of Thorns", "Humanoid (night elf)", "Four druids share one health pool and die together: Elder Sendariel, Lady Starsong, Baelin Ashleaf and Mave Whisperwind; four tanks, pulled apart. Numbers from Dec 10 logs. Hurricane: a 30 sec storm cast from up to 40 yards, ~1,336-1,476 nature every 2 sec and a 50% slow: walk out early, it starts a third of wipes. Mass Insect Swarm: a poison, ~8,855 nature over 21 sec and 25% less hit chance: cure it fast. Maul (Sendariel): ~10,153 added to a hit: tank cooldowns. Starsurge: ~3,885-3,925 arcane; Arcane Wrath and Sunfire, ~761-801. Barkskin: one druid takes 75% less for 30 sec: switch to another. Tranquility (Mave): heals the council: keep an interrupt ready. Melee swings are about half of all damage; pick up loose Treants." },
			{ "Nythus the Dreambound", "Dragonkin?", "Numbers from Dec 10 logs. Rootbound Agony: ~244-256 nature to everyone every 2 sec all fight, over half of all damage. Crushing Brambles grab a player (nature every 1.5 sec, can't act): kill (~25,000 health) or stun the bramble before Crushing Embrace (20 sec cast) kills them; it starts most wipes. Emerald Lightning jumps between up to 20 players: spread out. Breath of Decay: 3 sec frontal cast, ~3,749 nature, +60% nature damage taken for 30 sec: point him away, swap tanks every two stacks. Anguished Outburst: ~1,874 nature to everyone. Unstable Dream (once per kill): his mana stops for 30 sec, the raid gets mana back and 15% haste but takes more damage: heal freely. Dreamless Waking: he is stunned 10 sec and takes double damage: save cooldowns for it." },
			{ "The Wild King", "Humanoid (night elf)", "The last boss: Valdrus Blackthorne. Numbers from Dec 10 logs, before that day's hotfix (Dreamfall 10% weaker; Dreamfall and Convoke the Spirits now come every time). Dreamfall: 3 sec cast, then ~320-355 nature to everyone every 2 sec for the rest of the fight, about 70% of all damage. Convoke the Spirits: a Wild Spirit every 8 sec fixates a player and kills everyone within ~20 yards if it reaches them: the top killer, kite it past the boss so melee kill it. Dire Laceration: ~1,250 physical every 2 sec for 30 sec and half healing: swap tanks on each. Malignancy: a poison, ~1,250 nature every 3 sec for 30 sec: cure. Assimilation: pools that deal ~1,718 nature every 2 sec and heal him: step out. Savage Slam: charges a player, ~2,812 physical within 15 yards and a 4 sec stun: don't clump. Spider Form: Silken Tombs on about 5 players: stack and break them with area damage. Wild Form at about 45% (15 sec cast) keeps a piece of each form; Chain Lightning then starts on the main tank. Dreadful Screech: fear, magic: dispel. \"The Wild King Must Die\" gives no reward this week; Blizzard fixes it next week." },
		},
		consumables = Join({
			{ r = { 17577 }, note = "arcane: Anara (Starfall, Lunar Cascade), Minderel's Moonfire, Astraea", best = { "ALL" } },
			{ r = { 17578 }, note = "shadow: Kathris (Malady, Haunt), Anara's Umbral Mark, Ruination, Rotting Spit", best = { "ALL" } },
			{ r = { 17576 }, note = "nature: Bandalar, Gloomlurker's Horrors, Mycosis, Hurricane, Nythus, Dreamfall", best = { "ALL" } },
			{ r = { 17575 }, note = "frost: Tracker Stillwind's traps and Biting Chill", best = { "ALL" } },
			{ r = { 1251753 }, note = "+180 AP vs beasts for 5 min (Gharalis, Stormwraith)", best = { "PHYS" } },
		}, Rows(CLEANSE, { [11452] = "removes a curse every 5 sec: Ruination, Tortured Mind", [17572] = "poison & disease: Mycosis, Mass Insect Swarm, Malignancy, Bloom" }), {
			{ r = { 6624 }, note = "stuns & roots: Entangling Roots, Savage Slam, Fractured Soul, Cyclone", best = { "TANK", "MELEE" } },
			{ r = { 17570 }, note = "+2000 armor: Vicious Bite, Charged Shot, Maul (tanks)", best = { "TANK" } },
		}, HEAL_MANA, BURST, STAFF_IMBUES, NATURAL_FLASKS, FLASKS,
		Rows(ELIXIRS, { [26277] = "+40 fire damage: Elder Minderel takes 25% more while frozen" }), BUFFS, BLASTED),
		food = FOOD,
		equipment = {
			{ items = { 19120, 270275 }, note = "AP tripled in Forest", best = { "PHYS" } },
			{ items = { 270225, 270276 }, note = "Forest", best = { "SPELL", "HEAL" } },
			{ items = { 270226 }, note = "Forest", best = { "ALL" } },
			{ items = { 272060, 272062, 271904, 271906 }, note = "Forest", best = { "TANK", "ALL" } },
			{ items = { 11819 }, note = "mana, doubled in Mountainous", best = { "HEAL", "SPELL" } },
			{ items = { 13209 }, note = "undead", best = { "PHYS" } },
			{ items = { 19812 }, note = "undead", best = { "SPELL" } },
			{ items = { 13246 }, note = "undead", best = { "WARRIOR:Fury", "WARRIOR:Arms", "ROGUE:Combat", "PALADIN:Retribution" } },
			{ items = { 280071 }, note = "elementals", best = { "ROGUE", "HUNTER", "DRUID:Feral" } },
			{ items = { 22268 }, note = "Nythus? (dragonkin)", best = { "SPELL", "HEAL" } },
		},
	},
	{
		key = "ONY", name = "Onyxia's Lair", mapID = 249, size = 40, attune = "ONY",
		biome = "Cavernous / Underground",
		picture = { file = "Interface\\AddOns\\ForeverDungeonJournal\\Media\\OnyxiasLairHome", w = 512, h = 256, cover = true, addon = "ForeverDungeonJournal" },
		quests = {
			{ q = { 7491, 7496 }, icon = 18422, note = "Head of Onyxia turn-in: ring, neck or trinket (once per character)" },
			{ q = { 7635 }, icon = 18705, note = "hunters, Rhok'delar: bowstring from Onyxia's Mature Black Dragon Sinew" },
			{ q = { 7509 }, icon = 18348, note = "Quel'Serrar: Dire Maul chain, the blade is heated in Onyxia's breath" },
		},
		facts = {
			"Dustwallow Marsh. Every member needs the",
			"Drakefire Amulet in their bags to enter.",
			"Three phases: fire breaths, fireballs, fear.",
			"Attunement: Helendis Riverhorn (Burning",
			"Steppes) or Warlord Goretooth (Kargath);",
			"both end with General Drakkisath's",
			"blood (Upper Blackrock Spire).",
			"Fire resistance: Fire Resistance Aura",
			"and Totem, Gift of the Wild, Fire Ward;",
			"the amulet adds 15 when worn.",
			"Weekly lockout.",
		},
		bosses = {
			{ "Onyxia", "Dragonkin", "Phase 1: tank & fire breath. Phase 2: airborne, fireballs and whelps. Phase 3: Deep Breath, Bellowing Roar (fear), lava eruptions. Blizzard: tuned up and much tougher than before; all three phases are fire attacks, Deep Breath cleaned up. The game files hold a hidden 10 min enrage timer. Datamined: Summon Lair Guard, probably the Onyxian Lair Guards (Blast Nova and Ignite Weapon: fire damage around them)." },
		},
		consumables = Join({
			{ r = { 17574 }, note = "breaths & fireballs", best = { "ALL" } },
			{ items = { 12455 }, note = "+15 fire resistance", best = { "ALL" } },
			{ r = { 17570 }, note = "tanks", best = { "TANK" } },
		}, HEAL_MANA, BURST, STAFF_IMBUES, FLASKS, ELIXIRS, BUFFS, BLASTED),
		food = FOOD,
		equipment = {
			{ items = { 16309 }, note = "required to enter (in bags)", best = { "ALL" } },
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
			for _, id in ipairs(e.r or {}) do out[#out + 1] = { r = { id }, note = e.note, best = e.best } end
			for _, id in ipairs(e.items or {}) do out[#out + 1] = { items = { id }, note = e.note, best = e.best } end
		end
	end
	return out
end
for _, raid in ipairs(Prep.RAIDS) do
	raid.consumables, raid.equipment, raid.food = Split(raid.consumables), Split(raid.equipment), Split(raid.food or {})
end

---------------------------------------------------------------------------
-- Who profits most from an entry (`best`): "ALL", a class ("MAGE"), a spec ("MAGE:Fire") or
-- a role: TANK, HEAL, PHYS (melee and hunters), MELEE, SPELL (damage casters). Specs are the
-- talent trees; spec names are translated here, class names come from the game.
---------------------------------------------------------------------------
local SPEC_NAME = {
	["Arms"] = L["Arms"], ["Fury"] = L["Fury"], ["Protection"] = L["Protection"], ["Holy"] = L["Holy"],
	["Retribution"] = L["Retribution"], ["Beast Mastery"] = L["Beast Mastery"], ["Marksmanship"] = L["Marksmanship"],
	["Survival"] = L["Survival"], ["Assassination"] = L["Assassination"], ["Combat"] = L["Combat"],
	["Subtlety"] = L["Subtlety"], ["Discipline"] = L["Discipline"], ["Shadow"] = L["Shadow"],
	["Elemental"] = L["Elemental"], ["Enhancement"] = L["Enhancement"], ["Restoration"] = L["Restoration"],
	["Arcane"] = L["Arcane"], ["Fire"] = L["Fire"], ["Frost"] = L["Frost"], ["Affliction"] = L["Affliction"],
	["Demonology"] = L["Demonology"], ["Destruction"] = L["Destruction"], ["Balance"] = L["Balance"], ["Feral"] = L["Feral"],
}
-- { class, { spec = roles } } in the game's class order. Feral druids both tank and deal damage.
Prep.CLASSES = {
	{ "WARRIOR", { "Arms", "Fury", "Protection" } },
	{ "PALADIN", { "Holy", "Protection", "Retribution" } },
	{ "HUNTER", { "Beast Mastery", "Marksmanship", "Survival" } },
	{ "ROGUE", { "Assassination", "Combat", "Subtlety" } },
	{ "PRIEST", { "Discipline", "Holy", "Shadow" } },
	{ "SHAMAN", { "Elemental", "Enhancement", "Restoration" } },
	{ "MAGE", { "Arcane", "Fire", "Frost" } },
	{ "WARLOCK", { "Affliction", "Demonology", "Destruction" } },
	{ "DRUID", { "Balance", "Feral", "Restoration" } },
}
local ROLE_SPECS = {
	TANK = { "WARRIOR:Protection", "PALADIN:Protection", "DRUID:Feral" },
	HEAL = { "PRIEST:Holy", "PRIEST:Discipline", "PALADIN:Holy", "SHAMAN:Restoration", "DRUID:Restoration" },
	MELEE = { "WARRIOR:Fury", "WARRIOR:Arms", "ROGUE", "PALADIN:Retribution", "SHAMAN:Enhancement", "DRUID:Feral" },
	PHYS = { "WARRIOR:Fury", "WARRIOR:Arms", "ROGUE", "HUNTER", "PALADIN:Retribution", "SHAMAN:Enhancement", "DRUID:Feral" },
	SPELL = { "MAGE", "WARLOCK", "PRIEST:Shadow", "SHAMAN:Elemental", "DRUID:Balance" },
}
-- The roles the filter offers.
Prep.ROLES = {
	{ "TANK", L["Tanks"] }, { "HEAL", L["Healers"] }, { "PHYS", L["Physical damage"] }, { "SPELL", L["Spell damage"] },
}
local SPECS_OF = {}
for _, c in ipairs(Prep.CLASSES) do SPECS_OF[c[1]] = c[2] end
-- ROLE_OF["MAGE:Fire"] = { SPELL = true }
local ROLE_OF = {}
for role, list in pairs(ROLE_SPECS) do
	for _, token in ipairs(list) do
		local class, spec = token:match("^(%u+):?(.*)$")
		for _, sp in ipairs(spec ~= "" and { spec } or SPECS_OF[class]) do
			local key = class .. ":" .. sp
			ROLE_OF[key] = ROLE_OF[key] or {}
			ROLE_OF[key][role] = true
		end
	end
end

-- An entry's `best` as { all = true } or { { class, { spec, ... } or nil (every spec) }, ... },
-- in the order given (who profits most first).
local function BestBy(e)
	if e.bestBy then return e.bestBy end
	local out, byClass = {}, {}
	local function Add(token)
		if token == "ALL" then out.all = true return end
		if ROLE_SPECS[token] then for _, t in ipairs(ROLE_SPECS[token]) do Add(t) end return end
		local class, spec = token:match("^(%u+):?(.*)$")
		if not (class and SPECS_OF[class]) then return end
		local c = byClass[class]
		if not c then c = { class, {} }; byClass[class] = c; out[#out + 1] = c end
		if c.every then return end
		if spec == "" then c.every = true; c[2] = nil return end
		for _, sp in ipairs(c[2]) do if sp == spec then return end end
		table.insert(c[2], spec)
	end
	for _, token in ipairs(e.best or {}) do Add(token) end
	for _, c in ipairs(out) do
		if c[2] and #c[2] == #SPECS_OF[c[1]] then c[2] = nil; c.every = true end
	end
	e.bestBy = out
	return out
end
Prep.BestBy = BestBy -- tests

-- The filter: nil (everyone), "ROLE:TANK", "CLASS:MAGE" or "SPEC:MAGE:Fire". Entries
-- good for everyone, and those without a `best`, always show.
local function Matches(e, filter)
	if not filter or not e.best then return true end
	local by = BestBy(e)
	if by.all then return true end
	local kind, a, b = filter:match("^(%u+):([^:]+):?(.*)$")
	for _, c in ipairs(by) do
		local specs = c[2] or SPECS_OF[c[1]]
		if kind == "CLASS" and c[1] == a then return true end
		if kind == "SPEC" and c[1] == a then
			for _, sp in ipairs(specs) do if sp == b then return true end end
		end
		if kind == "ROLE" then
			for _, sp in ipairs(specs) do
				local roles = ROLE_OF[c[1] .. ":" .. sp]
				if roles and roles[a] then return true end
			end
		end
	end
	return false
end
Prep.Matches = Matches -- tests

local function ClassName(class)
	return (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class]) or class
end
local function ClassColored(class, text)
	local color = C_ClassColor and C_ClassColor.GetClassColor(class)
	return color and color:WrapTextInColorCode(text) or text
end
local function ClassIcon(class, size)
	local c = CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]
	if type(c) ~= "table" then return nil end
	local l, r, t, btm = tonumber(c[1]), tonumber(c[2]), tonumber(c[3]), tonumber(c[4])
	if not (l and r and t and btm) then return nil end
	return ("|TInterface\\TargetingFrame\\UI-Classes-Circles:%d:%d:0:0:256:256:%d:%d:%d:%d|t"):format(size, size,
		math.floor(l * 256 + 0.5), math.floor(r * 256 + 0.5), math.floor(t * 256 + 0.5), math.floor(btm * 256 + 0.5))
end
local function SpecList(specs)
	local t = {}
	for i, sp in ipairs(specs) do t[i] = SPEC_NAME[sp] or sp end
	return table.concat(t, ", ")
end

-- "Mage (Fire, Frost), Warlock", class-coloured; "Everyone" for an entry good for all.
local function BestText(e)
	local by = BestBy(e)
	if by.all and not by[1] then return L["Everyone"] end
	local parts = {}
	for _, c in ipairs(by) do
		parts[#parts + 1] = ClassColored(c[1], ClassName(c[1])) .. (c[2] and (" (" .. SpecList(c[2]) .. ")") or "")
	end
	if by.all then parts[#parts + 1] = L["Everyone"] end
	return table.concat(parts, ", ")
end

-- The list column: up to 4 class icons ("+n" past that), or "All".
local BEST_ICONS = 4
local function BestIcons(e)
	local by = BestBy(e)
	if not by[1] then return by.all and GRAY_FONT_COLOR:WrapTextInColorCode(L["All"]) or "" end
	local out, shown = {}, #by > BEST_ICONS and BEST_ICONS - 1 or #by
	for i = 1, shown do
		local c = by[i][1]
		out[#out + 1] = ClassIcon(c, 12) or ClassColored(c, ClassName(c):sub(1, 2))
	end
	if #by > shown then out[#out + 1] = GRAY_FONT_COLOR:WrapTextInColorCode("+" .. (#by - shown)) end
	return table.concat(out)
end

local function FilterLabel(filter)
	if not filter then return L["Everyone"] end
	local kind, a, b = filter:match("^(%u+):([^:]+):?(.*)$")
	if kind == "ROLE" then
		for _, r in ipairs(Prep.ROLES) do if r[1] == a then return r[2] end end
	elseif kind == "CLASS" then
		return ClassColored(a, ClassName(a))
	elseif kind == "SPEC" then
		return ClassColored(a, ClassName(a)) .. ": " .. (SPEC_NAME[b] or b)
	end
	return L["Everyone"]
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
	for _, list in ipairs({ raid.consumables, raid.food, raid.equipment }) do
		for _, e in ipairs(list) do
			for _, id in ipairs(EntryItems(e)) do
				if not WATCH[id] then WATCH[id] = true; WATCH_LIST[#WATCH_LIST + 1] = id end
			end
		end
	end
end
table.sort(WATCH_LIST)
Prep.WATCH = WATCH

-- Quests and factions of the raids' "Quests & reputation" rows: what each member's client
-- reports (quests done, standing).
local TRACK_QUESTS, TRACK_FACTIONS, TRACKED_FACTION = {}, {}, {}
for _, raid in ipairs(Prep.RAIDS) do
	for _, e in ipairs(raid.quests or {}) do
		for _, q in ipairs(e.q or {}) do TRACK_QUESTS[#TRACK_QUESTS + 1] = q end
		if e.faction and not TRACKED_FACTION[e.faction] then
			TRACKED_FACTION[e.faction] = true
			TRACK_FACTIONS[#TRACK_FACTIONS + 1] = e.faction
		end
	end
end
table.sort(TRACK_QUESTS)
Prep.TRACK_QUESTS, Prep.TRACKED_FACTION = TRACK_QUESTS, TRACKED_FACTION

-- Tracked quests this character has turned in: { questID, ... }
function Prep.CollectQuests()
	local out = {}
	local done = C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted
	if not done then return out end
	for _, q in ipairs(TRACK_QUESTS) do if done(q) then out[#out + 1] = q end end
	return out
end

-- Standing with a faction: reaction (1 Hated .. 8 Exalted), reputation earned in it, and the
-- size of the standing, or nil when this character hasn't met the faction.
local function FactionStanding(id)
	local R = C_Reputation
	if R and R.GetFactionDataByID then
		local ok, d = pcall(R.GetFactionDataByID, id)
		if not (ok and type(d) == "table" and type(d.name) == "string") then return nil end
		local reaction, lo, hi, cur = tonumber(d.reaction), tonumber(d.currentReactionThreshold) or 0, tonumber(d.nextReactionThreshold) or 0, tonumber(d.currentStanding) or 0
		if not reaction or (cur == 0 and reaction == 4) then return nil end
		return reaction, cur - lo, hi - lo
	elseif GetFactionInfoByID then
		local ok, name, _, reaction, lo, hi, cur = pcall(GetFactionInfoByID, id)
		reaction, lo, hi, cur = tonumber(reaction), tonumber(lo) or 0, tonumber(hi) or 0, tonumber(cur) or 0
		if not (ok and type(name) == "string" and reaction) or (cur == 0 and reaction == 4) then return nil end
		return reaction, cur - lo, hi - lo
	end
end

-- Tracked factions this character has met: flat { factionID, reaction, earned, size, ... }
function Prep.CollectReps()
	local out = {}
	for _, id in ipairs(TRACK_FACTIONS) do
		local reaction, earned, size = FactionStanding(id)
		if reaction then
			out[#out + 1] = id; out[#out + 1] = reaction; out[#out + 1] = math.max(0, earned or 0); out[#out + 1] = math.max(0, size or 0)
		end
	end
	return out
end

-- The faction's name from the game, in the client's language.
function Prep.FactionName(id, fallback)
	local R = C_Reputation
	if R and R.GetFactionDataByID then
		local ok, d = pcall(R.GetFactionDataByID, id)
		if ok and type(d) == "table" and type(d.name) == "string" and d.name ~= "" then return d.name end
	elseif GetFactionInfoByID then
		local ok, name = pcall(GetFactionInfoByID, id)
		if ok and type(name) == "string" and name ~= "" then return name end
	end
	return fallback
end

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
	{ key = "name", label = "Name", width = 190 },
	{ key = "note", label = L["Why"], width = 98 },
	{ key = "best", label = L["For"], width = 66 },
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
-- A quest row's quest for this character: rows with two quests list { Horde, Alliance }.
local function EntryQuest(e)
	if #e.q > 1 and UnitFactionGroup and UnitFactionGroup("player") == "Alliance" then return e.q[2] end
	return e.q[1]
end

local function EntryName(e)
	if e.faction then return Prep.FactionName(e.faction, e.en) end
	if e.q then
		local q = EntryQuest(e)
		return ns.QuestName(q) or GRAY_FONT_COLOR:WrapTextInColorCode(L["Quest "] .. q) -- until the game has loaded it
	end
	local id = EntryItems(e)[1]
	local name = id and ItemName(id)
	if name then return name end
	local r = e.r and ns.Recipes.byID[e.r[1]]
	if r then return ns.Recipes.Name(r) end
	return GRAY_FONT_COLOR:WrapTextInColorCode("...")
end

---------------------------------------------------------------------------
-- The raid's picture in a plain window. The client has no map art for these raids yet
-- (Hyjal Summit's and Barrow Deeps' map files are still encrypted), so for now each raid
-- shows DungeonJournal's cover picture, labelled as one. A real map goes in `picture` with
-- cover = false once there is one.
---------------------------------------------------------------------------
-- The picture is shown only when the addon whose file it is is installed.
local function HasPicture(raid)
	local p = raid.picture
	if not p then return false end
	if not p.addon then return true end
	local A = C_AddOns
	if not (A and A.GetAddOnInfo) then return false end
	local ok, name, _, _, _, reason = pcall(A.GetAddOnInfo, p.addon)
	return ok and name ~= nil and reason ~= "MISSING"
end
Prep.HasPicture = HasPicture -- tests

local PIC_SCALE, PIC_PAD = 2, 12

function Prep.ShowPicture(raid)
	local p = raid.picture
	if not HasPicture(raid) then return end
	local f = Prep.picFrame
	if not f then
		f = CreateFrame("Frame", "StarhallRaidPicture", UIParent, "BasicFrameTemplateWithInset")
		f:SetPoint("CENTER")
		f:SetFrameStrata("DIALOG")
		f:SetToplevel(true)
		f:SetClampedToScreen(true)
		f:EnableMouse(true)
		f:SetMovable(true)
		f:RegisterForDrag("LeftButton")
		f:SetScript("OnDragStart", f.StartMoving)
		f:SetScript("OnDragStop", f.StopMovingOrSizing)
		f:Hide()
		ns.SpecialFrame("StarhallRaidPicture")
		f.tex = f:CreateTexture(nil, "ARTWORK")
		f.tex:SetPoint("TOPLEFT", PIC_PAD, -30)
		f.note = f:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
		f.note:SetPoint("TOPLEFT", f.tex, "BOTTOMLEFT", 0, -6)
		f.note:SetPoint("TOPRIGHT", f.tex, "BOTTOMRIGHT", 0, -6)
		f.note:SetJustifyH("LEFT")
		Prep.picFrame = f
	end
	-- Twice the file's size, smaller when the screen is too small for that.
	local sw, sh = tonumber(UIParent:GetWidth()) or 1024, tonumber(UIParent:GetHeight()) or 768
	local scale = math.min(PIC_SCALE, (sw - 80) / p.w, (sh - 140) / p.h)
	local w, h = math.floor(p.w * scale), math.floor(p.h * scale)
	f.tex:SetTexture(p.file)
	f.tex:SetSize(w, h)
	f.note:SetText(p.cover and L["No map of this raid in the game files yet: this is DungeonJournal's cover picture."] or "")
	f:SetSize(w + PIC_PAD * 2, h + 30 + (p.cover and 28 or PIC_PAD))
	if type(f.TitleText) == "table" then f.TitleText:SetText(RaidName(raid)) end
	f:Show()
	f:Raise()
end

local function EntryIcon(e)
	local id = e.icon or EntryItems(e)[1]
	local icon = id and C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)
	return icon or 134400
end

local function EntryID(e) return (e.r and e.r[1]) or (e.items and e.items[1]) end
local function StatText(stats)
	local t = {}
	for i, s in ipairs(stats) do t[i] = STAT_NAME[s] or s end
	return table.concat(t, ", ")
end
-- The stats two elixirs both raise.
local function SharedStats(a, b)
	local out = {}
	for _, s in ipairs(STATS[EntryID(a)] or {}) do
		for _, o in ipairs(STATS[EntryID(b)] or {}) do if s == o then out[#out + 1] = s end end
	end
	return out
end
Prep.SharedStats = SharedStats -- tests
-- Other elixirs in `list` that raise one of e's stats: { { entry, stats }, ... }
local function Overlaps(e, list)
	local out = {}
	if not STATS[EntryID(e)] then return out end
	for _, o in ipairs(list or {}) do
		if o ~= e and STATS[EntryID(o)] then
			local shared = SharedStats(e, o)
			if shared[1] then out[#out + 1] = { o, shared } end
		end
	end
	return out
end
Prep.Overlaps = Overlaps -- tests

local STACK_RULE = {
	FLASK = L["One flask at a time: a second one replaces it."],
	FOOD = L["One Well Fed buff at a time: a second food replaces it."],
	POTION = L["All potions share one 2-minute cooldown."],
	IMBUE = L["One imbue on a staff at a time: a second one replaces it."],
	ELIXIR = L["Stacks with a flask, food and elixirs for other stats."],
	BLASTED = L["One Blasted Lands buff at a time; it stacks with elixirs."],
	CHILI = L["Not Well Fed: stacks with your food. Eat the food first."],
	DRINK = L["Not Well Fed: stacks with your food and Dragonbreath Chili."],
}
-- How an entry stacks: the rule, then (elixirs) the overlaps with the raid's other elixirs.
local function StackLines(e, list)
	local kind = KIND[EntryID(e)]
	if not kind then return {} end
	local out = { STACK_RULE[kind] }
	for _, o in ipairs(Overlaps(e, list)) do
		out[#out + 1] = (L["Overlaps with %s (%s): only the higher bonus counts."]):format(EntryName(o[1]), StatText(o[2]))
	end
	return out
end
Prep.StackLines = StackLines -- tests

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

	-- Filter by role, class or spec (kept between sessions).
	self.filter = ns.db and ns.db.prepFilter
	local fd = W.Dropdown(page, 150)
	fd:SetPoint("LEFT", dd, "RIGHT", 6, 0)
	if fd.SetSelectionTranslator then fd:SetSelectionTranslator(function() return FilterLabel(self.filter) end) end
	fd:SetupMenu(function(_, root)
		local function Is(v) return self.filter == (v or nil) end
		local function Set(v)
			self.filter = v or nil
			if ns.db then ns.db.prepFilter = self.filter end
			self.selected = nil
			self:Refresh()
		end
		root:CreateRadio(L["Everyone"], Is, Set, false)
		root:CreateTitle(L["Role"])
		for _, r in ipairs(Prep.ROLES) do root:CreateRadio(r[2], Is, Set, "ROLE:" .. r[1]) end
		root:CreateTitle(L["Class"])
		for _, c in ipairs(Prep.CLASSES) do
			local icon = ClassIcon(c[1], 14)
			local sub = root:CreateButton((icon and (icon .. " ") or "") .. ClassColored(c[1], ClassName(c[1])))
			sub:CreateRadio(L["All specs"], Is, Set, "CLASS:" .. c[1])
			for _, sp in ipairs(c[2]) do sub:CreateRadio(SPEC_NAME[sp] or sp, Is, Set, "SPEC:" .. c[1] .. ":" .. sp) end
		end
	end)
	self.filterDropdown = fd

	self.online = W.Checkbox(page, L["Count online members only"], function(cb)
		self.onlineOnly = cb:GetChecked()
		self:Refresh()
	end)
	self.online:SetPoint("LEFT", fd, "RIGHT", 10, 0)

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
		if e and not e.boss then ns.LinkClick(EntryItems(e)[1], e.r and e.r[1]) end
	end)
	-- Measures text for wrapping the boss abilities into the detail rows.
	d.measure = d:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	d.measure:Hide()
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
	-- Opens the raid's picture (raid overview only).
	d.pic = W.Button(d, "", 70)
	d.pic:SetPoint("TOPRIGHT", -10, -12)
	d.pic:SetScript("OnClick", function() Prep.ShowPicture(self.raid) end)
	d.pic:Hide()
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
local function InfoTooltip(owner, e)
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	GameTooltip:SetText(EntryName(e), 1, 1, 1)
	if e.note then GameTooltip:AddLine(L[e.note], 0.4, 1, 0.8, true) end
	GameTooltip:AddLine(e.faction and L["Click to see the guild's standing."] or L["Click to see who has done it."], 1, 0.82, 0, true)
	GameTooltip:Show()
end

local function ItemTooltip(owner, e, list)
	if e.q or e.faction then return InfoTooltip(owner, e) end
	local id = EntryItems(e)[1]
	if not id then return end
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	GameTooltip:SetItemByID(id)
	if e.note then GameTooltip:AddLine(L[e.note], 0.4, 1, 0.8, true) end
	if e.best then GameTooltip:AddLine(L["Best for"] .. ": " .. BestText(e), 1, 1, 1, true) end
	for _, line in ipairs(StackLines(e, list)) do GameTooltip:AddLine(line, 1, 0.82, 0, true) end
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
		f.best:SetText("")
		f.have:SetText("")
		f.craft:SetText("")
		return
	end
	row.Stripe:SetShown(data.idx % 2 == 0)
	if data.boss then
		-- A click shows the boss's abilities in the side panel; another click goes back.
		local b = data.boss
		row.Selected:SetShown(self.selected and self.selected.boss == b)
		row:SetScript("OnEnter", nil)
		row:SetScript("OnClick", function()
			local same = self.selected and self.selected.boss == b
			self.selected = not same and { boss = b } or nil
			self:Refresh()
		end)
		f.name:SetText("|TInterface\\TargetingFrame\\UI-TargetingFrame-Skull:14:14|t " .. b[1])
		f.note:SetText(GREEN_FONT_COLOR:WrapTextInColorCode(L[b[2]]))
		f.best:SetText("")
		f.have:SetText("")
		f.craft:SetText("")
		return
	end
	if data.setup then
		-- A click shows the role's setup in the side panel; another click goes back.
		local s = data.setup
		row.Selected:SetShown(self.selected and self.selected.setup == s)
		row:SetScript("OnEnter", nil)
		row:SetScript("OnClick", function()
			local same = self.selected and self.selected.setup == s
			self.selected = not same and { setup = s } or nil
			self:Refresh()
		end)
		f.name:SetText("|TInterface\\Icons\\INV_Potion_97:14:14|t " .. L[s.name])
		f.note:SetText(GREEN_FONT_COLOR:WrapTextInColorCode(L["no overlaps"]))
		f.best:SetText(BestIcons(s))
		f.have:SetText(data.owners)
		f.craft:SetText("")
		return
	end
	local e = data.e
	f.name:SetText(("|T%s:14:14|t %s"):format(EntryIcon(e), EntryName(e)))
	f.note:SetText(e.note and GREEN_FONT_COLOR:WrapTextInColorCode(L[e.note]) or "")
	f.best:SetText(e.best and BestIcons(e) or "")
	f.have:SetText(data.owners > 0 and data.owners or GRAY_FONT_COLOR:WrapTextInColorCode("0"))
	if not e.r then
		f.craft:SetText(GRAY_FONT_COLOR:WrapTextInColorCode("-"))
	else
		f.craft:SetText(data.crafters > 0 and data.crafters or RED_FONT_COLOR:WrapTextInColorCode("0"))
	end
	row.Selected:SetShown(self.selected == e)
	row:SetScript("OnEnter", function(r) ItemTooltip(r, e, self.raid.consumables) end)
	row:SetScript("OnClick", function()
		if not (e.q or e.faction) and ns.LinkClick(EntryItems(e)[1], e.r and e.r[1]) then return end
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

-- Members whose client reported one of a quest row's quests as done.
local function QuestDoers(e, onlineOnly)
	local want, list = {}, {}
	for _, q in ipairs(e.q) do want[q] = true end
	for name, c in pairs(ns.g.chars) do
		local info = ns.roster[name]
		if info and (not onlineOnly or info.online) and type(c.rq) == "table" then
			for _, q in ipairs(c.rq) do if want[q] then list[#list + 1] = name break end end
		end
	end
	return list
end

-- Members who have met a faction: { { name, reaction, earned, size }, ... }
local function Standings(e, onlineOnly)
	local list = {}
	for name, c in pairs(ns.g.chars) do
		local info = ns.roster[name]
		if info and (not onlineOnly or info.online) and type(c.rep) == "table" then
			for i = 1, #c.rep - 3, 4 do
				if c.rep[i] == e.faction then list[#list + 1] = { name, c.rep[i + 1], c.rep[i + 2], c.rep[i + 3] } break end
			end
		end
	end
	return list
end

-- "Revered  3500/21000" in the standing's colour, with the game's standing names.
local function StandingText(reaction, earned, size)
	local label = _G["FACTION_STANDING_LABEL" .. reaction]
	if type(label) ~= "string" then label = tostring(reaction) end
	local c = FACTION_BAR_COLORS and FACTION_BAR_COLORS[reaction]
	if type(c) == "table" and tonumber(c.r) and tonumber(c.g) and tonumber(c.b) then
		label = ("|cff%02x%02x%02x%s|r"):format(c.r * 255, c.g * 255, c.b * 255, label)
	end
	if size and size > 0 then label = label .. HIGHLIGHT_FONT_COLOR:WrapTextInColorCode(("  %d/%d"):format(earned, size)) end
	return label
end
Prep.StandingText = StandingText -- tests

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
	local setupHeader
	for _, s in ipairs(Prep.SETUPS) do
		if Matches(s, self.filter) then
			if not setupHeader then setupHeader = true; rows[#rows + 1] = { header = L["Best setup by role"] } end
			rows[#rows + 1] = { setup = s, owners = Prep.SetupOwners(raid, s, owned) }
		end
	end
	for _, section in ipairs({ { L["Useful consumables"], raid.consumables }, { L["Buff food"], raid.food },
		{ L["Useful equipment"], raid.equipment } }) do
		local header
		for _, e in ipairs(section[2]) do
			if Matches(e, self.filter) then
				if not header then header = true; rows[#rows + 1] = { header = section[1] } end
				rows[#rows + 1] = { e = e, owners = #Owners(e, owned), crafters = #Crafters(e, index, self.onlineOnly) }
			end
		end
	end
	if raid.quests and raid.quests[1] then
		rows[#rows + 1] = { header = L["Quests & reputation"] }
		for _, e in ipairs(raid.quests) do
			local n = e.faction and #Standings(e, self.onlineOnly) or #QuestDoers(e, self.onlineOnly)
			rows[#rows + 1] = { e = e, owners = n, crafters = 0 }
		end
	end
	for i, r in ipairs(rows) do r.idx = i end
	self.box:SetList(rows)
	self:RefreshDetail()
end

-- A boss's abilities, one paragraph per sentence: split at ". " outside parentheses when the
-- next word starts with a capital (Latin or Cyrillic), and after "。". Abbreviations like
-- "Sek." inside a sentence mostly stay joined; a missed split only makes a longer paragraph.
local function Sentences(text)
	local out, depth, start, i = {}, 0, 1, 1
	local n = #text
	while i <= n do
		local ch = text:sub(i, i)
		if ch == "(" or ch == "\239" and text:sub(i, i + 2) == "（" then depth = depth + 1
		elseif ch == ")" or ch == "\239" and text:sub(i, i + 2) == "）" then depth = math.max(0, depth - 1) end
		local cut
		if depth == 0 and text:sub(i, i + 1) == ". " then
			local nx, nx2 = text:byte(i + 2), text:byte(i + 3)
			if nx and ((nx >= 65 and nx <= 90) or (nx == 208 and nx2 and (nx2 == 129 or (nx2 >= 144 and nx2 <= 175)))) then
				cut = i -- keep the period, drop the space
				out[#out + 1] = text:sub(start, cut)
				start, i = i + 2, i + 2
			end
		elseif depth == 0 and text:sub(i, i + 2) == "。" and i + 2 < n then
			out[#out + 1] = text:sub(start, i + 2)
			start, i = i + 3, i + 3
			cut = true
		end
		if not cut then i = i + 1 end
	end
	local rest = text:sub(start):gsub("^%s+", ""):gsub("%s+$", "")
	if rest ~= "" then out[#out + 1] = rest end
	return out
end
Prep.Sentences = Sentences -- tests

-- Word-wraps text to `width` pixels as measured by `fs`; words wider than a line (Chinese
-- has few spaces) are broken between characters. Without a measurable font string (tests),
-- about 5 px per byte.
local function Wrap(fs, text, width)
	local function Width(t)
		fs:SetText(t)
		local w = tonumber(fs:GetStringWidth())
		return w or #t * 5
	end
	local lines, line = {}, ""
	local function Push(word)
		local try = line == "" and word or (line .. " " .. word)
		if Width(try) <= width or line == "" and Width(word) <= width then line = try return end
		if line ~= "" and Width(word) <= width then lines[#lines + 1] = line; line = word return end
		-- Too wide for a line on its own: break between UTF-8 characters.
		if line ~= "" then lines[#lines + 1] = line; line = "" end
		for ch in word:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
			if line ~= "" and Width(line .. ch) > width then lines[#lines + 1] = line; line = ch else line = line .. ch end
		end
	end
	for word in text:gmatch("%S+") do Push(word) end
	if line ~= "" then lines[#lines + 1] = line end
	return lines
end
Prep.Wrap = Wrap -- tests

---------------------------------------------------------------------------
-- Best setups
---------------------------------------------------------------------------
-- The raid's entry for a recipe or item ID (false when the raid doesn't list it).
local function RaidEntry(raid, id)
	raid.byID = raid.byID or {}
	if raid.byID[id] == nil then
		local found = false
		for _, list in ipairs({ raid.consumables, raid.food, raid.equipment }) do
			for _, e in ipairs(list) do if EntryID(e) == id then found = e break end end
			if found then break end
		end
		raid.byID[id] = found
	end
	return raid.byID[id] or nil
end
-- A slot's alternatives this raid lists, best first.
local function SlotEntries(raid, ids)
	local out = {}
	for _, id in ipairs(ids or {}) do out[#out + 1] = RaidEntry(raid, id) end
	return out
end
-- The setup's slots in this raid: { { kind, { entry, ... } }, ... }, empty slots left out.
local function SetupSlots(raid, s)
	local out = {}
	local function Add(kind, ids) local list = SlotEntries(raid, ids); if list[1] then out[#out + 1] = { kind, list } end end
	Add("FLASK", s.flask)
	for _, slot in ipairs(s.elixirs or {}) do Add("ELIXIR", slot) end
	Add("BLASTED", s.blasted)
	Add("FOOD", s.food)
	for _, id in ipairs(s.extras or {}) do Add("EXTRA", { id }) end
	Add("IMBUE", s.imbue)
	for _, id in ipairs(s.potions or {}) do Add("POTION", { id }) end
	return out
end
Prep.SetupSlots = SetupSlots -- tests

-- "5/9": the setup's slots someone in the guild has an item for.
function Prep.SetupOwners(raid, s, owned)
	local slots, have = SetupSlots(raid, s), 0
	for _, slot in ipairs(slots) do
		for _, e in ipairs(slot[2]) do if Owners(e, owned)[1] then have = have + 1 break end end
	end
	return ("%d/%d"):format(have, #slots)
end

local SLOT_HEADER = {
	FLASK = L["Flask (one at a time)"], ELIXIR = L["Elixirs & buffs (each stat once)"],
	BLASTED = L["Blasted Lands buff (one at a time)"], FOOD = L["Food (one Well Fed buff)"],
	EXTRA = L["Also with your food"], IMBUE = L["Staff imbue (staff only)"], POTION = L["Potions in this order (shared 2 min cooldown)"],
}

function Prep:SetupDetail(s, rows)
	local d, raid = self.detail, self.raid
	d.icon:SetTexture("Interface\\Icons\\INV_Potion_97")
	d.title:SetText(L[s.name])
	d.sub:SetText(BestText(s))
	d.head:SetScript("OnEnter", nil)
	local function Row(e, prefix, suffix)
		local owners, crafters = #Owners(e, self.owned), e.r and #Crafters(e, self.index, self.onlineOnly)
		local counts = crafters and (L["have %d · craft %d"]):format(owners, crafters) or (L["have %d"]):format(owners)
		return { text = (prefix or "") .. ("|T%s:14:14|t %s"):format(EntryIcon(e), EntryName(e)) .. (suffix or ""),
			price = (owners > 0 or (crafters or 0) > 0) and counts or GRAY_FONT_COLOR:WrapTextInColorCode(counts), item = EntryItems(e)[1] }
	end
	local chosen, last, potion = {}, nil, 0
	for _, slot in ipairs(SetupSlots(raid, s)) do
		local kind, list = slot[1], slot[2]
		if kind ~= last then rows[#rows + 1] = { header = SLOT_HEADER[kind] }; last = kind end
		for i, e in ipairs(list) do
			local stats = STATS[EntryID(e)]
			local suffix = stats and GRAY_FONT_COLOR:WrapTextInColorCode("  " .. StatText(stats))
				or (i > 1 and e.note and GRAY_FONT_COLOR:WrapTextInColorCode("  " .. L[e.note])) or nil
			local prefix = i > 1 and (GRAY_FONT_COLOR:WrapTextInColorCode(L["or"]) .. " ") or nil
			if kind == "POTION" then potion = potion + 1; prefix = potion .. ". " end
			if kind == "EXTRA" then prefix = "+ " end
			rows[#rows + 1] = Row(e, prefix, suffix)
			if kind == "ELIXIR" then chosen[#chosen + 1] = e end
		end
	end
	if last == "POTION" then
		rows[#rows + 1] = { text = GRAY_FONT_COLOR:WrapTextInColorCode(L["A protection potion takes a turn when a boss calls for it."]) }
	end
	-- Elixirs and buffs for these specs that add nothing next to the setup's.
	local skip = {}
	for _, o in ipairs(raid.consumables) do
		if KIND[EntryID(o)] == "ELIXIR" and STATS[EntryID(o)] then
			local mine, relevant = false, false
			for _, c in ipairs(chosen) do if c == o or EntryID(c) == EntryID(o) then mine = true end end
			for _, c in ipairs(BestBy(s)) do
				for _, sp in ipairs(c[2] or SPECS_OF[c[1]]) do
					if Matches(o, "SPEC:" .. c[1] .. ":" .. sp) then relevant = true end
				end
			end
			if not mine and relevant then
				for _, c in ipairs(chosen) do
					local shared = SharedStats(o, c)
					if shared[1] then
						skip[#skip + 1] = { text = (L["%s: its %s already comes from %s"]):format(EntryName(o), StatText(shared), EntryName(c)), item = EntryItems(o)[1] }
						break
					end
				end
			end
		end
	end
	if skip[1] then
		rows[#rows + 1] = { header = L["Skip: overlaps with this setup"] }
		for _, r in ipairs(skip) do rows[#rows + 1] = r end
	end
	rows[#rows + 1] = { header = "" }
	rows[#rows + 1] = { text = GRAY_FONT_COLOR:WrapTextInColorCode(L["Click the entry again to go back."]) }
end

function Prep:RefreshDetail()
	local d, raid, e = self.detail, self.raid, self.selected
	local rows = {}
	local boss = e and e.boss
	local pic = not e and HasPicture(raid)
	d.pic:SetShown(pic)
	if pic then d.pic:SetText(raid.picture.cover and L["Picture"] or L["Map"]) end
	d.title:SetPoint("RIGHT", d.head, "RIGHT", pic and -80 or 0, 0)
	d.sub:SetPoint("RIGHT", d.head, "RIGHT", pic and -80 or 0, 0)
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
		rows[#rows + 1] = { text = L["Click a boss to see its abilities."] }
		rows[#rows + 1] = { text = L["Click a setup to see what stacks."] }
		rows[#rows + 1] = { text = L["Filter by role, class or spec above."] }
	elseif boss then
		d.icon:SetTexture("Interface\\TargetingFrame\\UI-TargetingFrame-Skull")
		d.title:SetText(boss[1])
		d.sub:SetText(L[boss[2]])
		d.head:SetScript("OnEnter", nil)
		rows[#rows + 1] = { header = L["Abilities"] }
		if boss[3] then
			local width = tonumber(d.box:GetWidth())
			width = (width and width > 80) and (width - 30) or 250
			for _, sentence in ipairs(Sentences(L[boss[3]])) do
				for i, line in ipairs(Wrap(d.measure, sentence, width - 10)) do
					rows[#rows + 1] = { text = (i == 1 and "|cffffd100•|r " or "    ") .. line }
				end
			end
		else
			rows[#rows + 1] = { text = GRAY_FONT_COLOR:WrapTextInColorCode(L["Nothing known yet."]) }
		end
		rows[#rows + 1] = { header = "" }
		rows[#rows + 1] = { text = GRAY_FONT_COLOR:WrapTextInColorCode(L["Click the entry again to go back."]) }
	elseif e.setup then
		self:SetupDetail(e.setup, rows)
	elseif e.q or e.faction then
		d.icon:SetTexture(EntryIcon(e))
		d.title:SetText(EntryName(e))
		d.sub:SetText(e.note and L[e.note] or "")
		d.head:SetScript("OnEnter", function(h) ItemTooltip(h, e, raid.consumables) end)
		if e.faction then
			local list = Standings(e, self.onlineOnly)
			table.sort(list, function(a, b)
				if a[2] ~= b[2] then return a[2] > b[2] end
				if a[3] ~= b[3] then return a[3] > b[3] end
				return ByOnlineThenName(a, b)
			end)
			rows[#rows + 1] = { header = (L["Standing (%d)"]):format(#list) }
			if #list == 0 then rows[#rows + 1] = { text = GRAY_FONT_COLOR:WrapTextInColorCode(L["Nobody has met this faction yet (that has the addon)."]) } end
			for _, s in ipairs(list) do rows[#rows + 1] = { text = ns.ColoredName(s[1], true) .. "  " .. StandingText(s[2], s[3], s[4]) } end
		else
			local done = QuestDoers(e, self.onlineOnly)
			table.sort(done, ByOnlineThenName)
			rows[#rows + 1] = { header = (L["Done (%d)"]):format(#done) }
			if #done == 0 then rows[#rows + 1] = { text = GRAY_FONT_COLOR:WrapTextInColorCode(L["Nobody (that has the addon)."]) } end
			for _, name in ipairs(done) do rows[#rows + 1] = { text = ns.ColoredName(name, true) } end
			-- Max-level members whose addon reports quests and who haven't done it.
			local isDone, todo = {}, {}
			for _, name in ipairs(done) do isDone[name] = true end
			for _, info in ipairs(ns.rosterList) do
				local c = ns.GetChar(info.name)
				if (info.level or 0) >= MaxLevel() and (not self.onlineOnly or info.online) and c and type(c.rq) == "table" and not isDone[info.name] then
					todo[#todo + 1] = info.name
				end
			end
			if #todo > 0 then
				table.sort(todo, ByOnlineThenName)
				rows[#rows + 1] = { header = (L["Not done yet (%d, max level)"]):format(#todo) }
				for _, name in ipairs(todo) do rows[#rows + 1] = { text = ns.ColoredName(name, true) } end
			end
		end
		rows[#rows + 1] = { header = "" }
		rows[#rows + 1] = { text = GRAY_FONT_COLOR:WrapTextInColorCode(L["Click the entry again to go back."]) }
	else
		d.icon:SetTexture(EntryIcon(e))
		d.title:SetText(EntryName(e))
		d.sub:SetText(e.note and L[e.note] or "")
		d.head:SetScript("OnEnter", function(h) ItemTooltip(h, e, raid.consumables) end)
		if e.best then
			rows[#rows + 1] = { header = L["Best for"] }
			local by = BestBy(e)
			for _, c in ipairs(by) do
				local icon = ClassIcon(c[1], 14)
				rows[#rows + 1] = { text = (icon and (icon .. " ") or "") .. ClassColored(c[1], ClassName(c[1]))
					.. (c[2] and HIGHLIGHT_FONT_COLOR:WrapTextInColorCode(": " .. SpecList(c[2])) or "") }
			end
			if by.all then rows[#rows + 1] = { text = L["Everyone"] } end
		end
		local stack = StackLines(e, raid.consumables)
		if stack[1] then
			rows[#rows + 1] = { header = L["Stacking"] }
			local width = tonumber(d.box:GetWidth())
			width = (width and width > 80) and (width - 40) or 240
			for _, line in ipairs(stack) do
				for i, part in ipairs(Wrap(d.measure, line, width)) do
					rows[#rows + 1] = { text = (i == 1 and "|cffffd100•|r " or "    ") .. part }
				end
			end
		end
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
