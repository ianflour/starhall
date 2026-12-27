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

-- Bosses: { name, creature type (short), details for the tooltip }. Numbers, tactics and types
-- from talentsforever.com (read Dec 18, 2026): Warcraft Logs of Dec 11-14 (after the Dec 10
-- nerfs), which the site scales by Blizzard's Dec 16 hotfix; the bosses nobody has killed yet
-- (Del'lynar, Ravus & Darlissa, Sonya) use game data scaled to level 60. Hotfix percentages
-- from Blizzard's "WoW: Forever Hotfixes" post (Dec 16 and 17). Names, order and the
-- boss-to-encounter mapping come from the client's DungeonEncounter table and the "Conqueror"
-- achievements (build 71346). Abilities are datamined from the client plus the keys and
-- hotfixes the server sent at raid launch (Dec 10, 2026), which unlocked the encrypted boss
-- spells; re-dumped Dec 18 (build 71542, DBCache 71427): the Dec 16 spell changes match the
-- post, and the hotfixes added Umbrinoth's and the last three Barrow bosses' loot. Which spell
-- belongs to which boss is read from the spell texts and names. Creature types are partly
-- guessed: "?" marks the unconfirmed. Dec 27 (build 71619, ForeverDB 2026.12.27): Del'lynar, Ravus &
-- Darlissa, Sonya and Umbrinoth from talentsforever.com kill logs (Dec 17-19, Sonya's spirits after the
-- Dec 21 nerf); the client now names Sonya's encounter "Sonya Darkhallow".
Prep.RAIDS = {
	{
		key = "BARROW", name = "Barrow Deeps", mapID = 3052, size = 10, attune = "BWD",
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
			"8 bosses, plus the hidden Umbrinoth:",
			"bring Sonya back to life after her kill.",
			"Bosses 1-5 drop shards for the Brooch",
			"of the Wardens. With the Intricate Filigree",
			"(Honored, Nelanna Keeneye, Winterspring)",
			"it opens the prison with the last bosses.",
			"Dead? A Fallen Warden by the Winterspring",
			"entrance ports ghosts to Mount Hyjal.",
			"Weekly lockout.",
			"Raid weapons: Holy, vs Demons & Undead.",
		},
		bosses = {
			{ "Chillhowl", "Beast (yeti)", "Numbers from Dec 11-14 logs with the Dec 16 hotfix applied (14% less health, swings 10% weaker, Stalagmite Upheaval 10%, Blizzard 20%). Now one of the easiest: 18% of pulls wipe. Stalagmite Upheaval: bursts under a player for ~1,400 frost within 5 yards, about a third of all damage and the top killer: stay 5 yards apart. Rime Slam: 1 sec cast, ~2,190 frost on the tank every 10 sec; each Bitter Cold stack makes the next one 2% stronger: swap tanks at about 10 stacks. Snowlder Toss: a boulder on a marked player, ~3,500 frost and a knockback within 5 yards: step 6 yards aside. Frigid Squall (about 33 sec in, then every 51 sec) pulls everyone in for 10 sec while Blizzard deals ~585 frost every 2 sec: a healing cooldown for each, and be 20 yards out when it ends. Then Furious Smash: ~2,500 frost within 20 yards, leaving Snowdrift ice (~1,250 frost every 2 sec). Tank him along the wall and move 30-50 yards to clean floor after each Smash." },
			{ "Well of Sorrow", "Elemental (water)", "Numbers from Dec 11-14 logs with the Dec 16 hotfix applied (enrage a minute later, Merciless Flood and Power Overwhelming 25% weaker, Corrupted Tears 10% less health). Enrage at 5 min: 150% faster attacks: save damage cooldowns for the end. Power Overwhelming: on 3 players about 11 sec in, then every 30 sec; near it spells cost no mana and haste grows 3% per stack, but every 3 sec the carrier and everyone within 8 yards take ~30 frost per stack, half of all damage: clear it in a Corrupted Tear's Fel Drenched puddle at about 18 stacks (that blocks it for 30 sec). Merciless Flood: 2 sec cast about every 28 sec, ~1,100-1,250 frost to everyone, about 7 per kill: top the raid up before it. Violent Swell: ~937 frost to everyone several times per sec while nobody is in melee; it kills the most, so a tank stays in melee all fight. Hydraulic Press: ~2,700-2,800 frost on the tank about every 18 sec. 3 Corrupted Tears at 30 sec, then every 40 sec: kill them one at a time, on markers 8-10 yards apart. Spread 8 yards apart." },
			{ "Amethrax", "Giant (crystal)", "Numbers from Dec 11-14 logs with the Dec 16 hotfix applied (20% less health, swings and Crystal Breaker 20% weaker, Geode Pulse and Unstable Amethyst 25%, Jagged Wounds 15 sec). Crystal Breaker: 1 sec cone about 40, 50 and 60 sec into each loop, ~6,250 physical before armor (~4,150 on a geared tank) with knockback; it wipes its target's threat, and Jagged Wounds makes the next one 50% stronger for 15 sec: the other tank taunts at once, backs to a wall, melee stay out of his front. Geode Pulse: 1.9 sec cast about 6 and 18 sec into each loop, ~845 arcane to everyone, then ~125 per sec for 5 sec, about half of all damage: top the raid up in the gap. Unstable Amethyst: ~470 arcane per sec near a crystal, and crystals never go away: walk him clockwise, never back through old ones. Amethyst Attunement (3 sec cast, about 30 sec in) grows a big crystal where he stands: move 25 yards on; Amethyst Expulsion (about 1:01) grows a second one: move 30-40 yards. Amethyst Cleave is in the game data but hit nobody in logged kills." },
			{ "Khalith the Dreadspinner", "Beast (spider)", "Two spiders: Khalith (small, can't be tanked: every 21 sec she fixates a player for 20 sec, so kite her around Arrax through the melee and keep her slowed) and Broodweaver Arrax (large, tanked, half again Khalith's health). When one dies the other enrages about 10 sec later: bring them down within seconds of each other. Numbers from Dec 11-14 logs with the Dec 16 hotfix applied (10% less health, Arrax's swings 30% weaker, Khalith slower, Ruinous Blight 15% weaker and its poison 25%, Dreadful Pierce 30%). Ruinous Blight: from 20 sec, every 25 sec, ~1,950 nature to everyone, then a poison of ~280 every 3 sec for 15 sec, two thirds of all damage and the top killer: cure it fast (paladins, druids, shamans) and meet every Blight at full health. Dreadful Pierce: Arrax's 2 sec cast every 15 sec, ~2,200-2,400 on the tank: a shield or cooldown for each. Coiled Gallows cocoons a player (~11,350 health: break it at once); Binding Webs slow by 30%. Slow Khalith: Hamstring, Crippling Poison, Frost Shock, Earthbind." },
			{ "Elder Tangleclaw", "Humanoid (furbolg)", "Numbers from Dec 11-14 logs with the Dec 16 hotfix applied (10% less health on him, 20% less on his totems and bubbles; swings, Rumblers and Chain Lightning 20% weaker, Crushing Waters 25%). His swings are over half of all damage and kill the most: tank cooldowns, above all while the Wind totem stands (Furious Assault: each swing speeds his attacks by 10% until it dies). From about 15 sec, two of four totems every 45-55 sec, ~19,500 health each, hurt only by single-target damage; kill order Fire, Water, Wind, Earth. Fire: Flame Nova, ~510 fire to everyone every 3 sec, each one 20% stronger for a minute. Water: Crushing Waters traps a player in a bubble (~525 every 1.5 sec, no casting) that stays after the totem dies: break every bubble (Blessing of Protection frees them). Earth: 4 Raging Rumblers, then one more every 5 sec: a tank holds them, don't kill them; the totem's death removes them all. Chain Lightning: 3 sec cast every 14.5 sec, ~1,750 nature, jumps to up to 5 more: stay 5 yards apart. At 30% Totemic Resurgence brings back every totem: the hardest part." },
			{ "Ravus and Darlissa", "Demon (sayaad)", "Encounter \"Torment of the Sayaad\". Numbers from kill logs since the Dec 16 hotfix (40% less health, swings 40% weaker, Ravish 35%, Passion Nova 20%, Out With a Bang 30%, charmed players' extra health 25% less): 37% of pulls wipe (77% before). They share ~580,000 health: keep them 40+ yards apart. Ravish: first at ~12 sec, then every ~13 sec, ~7,450 physical before armor (~2,100-3,000 on a geared tank). Passion Nova: ~1,000-1,190 shadow within 30 yards every ~20 sec: healers stay ~30 yards from each boss. Out With a Bang: ~1,820 after 6 sec, then Wicked Discharge, a pool of ~810 per sec for the rest of the fight. Primal Attraction: from 25 sec, every 40 sec, charms players and pulls them toward their boss; a charmed player has 2.5 times their health: break each charm (~7,500-11,000 damage) before they get there, since Heartbreak kills a charmed player within 15 yards of their boss (the first death in most wipes). Within ~15 yards of each other the bosses get Love Crazed: 50% faster swings, +300 per hit. One bait per boss, 40+ yards away." },
			{ "Del'lynar Songwood", "Humanoid (night elf)", "Numbers from kill logs since the Dec 16 hotfix (20% less health, swings 20% weaker, Arcane Orb's burst a third weaker, Runic Tempest 40% weaker and once instead of pulsing, a longer pause before Inexorable Advance): 53% of pulls wipe (76% before). Arcane Orb: 57% of all damage and the top killer. It flies at his target: 3 players stand in front of every Orb and take ~930 each, then the burst hits all 10 for ~1,500 (~6,000 each with no blockers). Blockers get Arcane Vulnerability for 30 sec (the next Orb hits them for ~5,500): never the same three twice in a row, and tanks swap after each Orb. Arcane Cascade: his images blast ~1,350 within 8 yards every 2 sec for 24 sec. Inexorable Advance: he teleports, ~3,300 arcane within 10 yards, and leaves Overflowing Mana (~740 every half second for 6 sec): run to the far wall. Runic Tempest: ~450 once. Time Stop at about 9%: the raid is stunned 12 sec." },
			{ "Sonya Darkhallow", "Humanoid (warden)", "The hardest Barrow boss: 80% of pulls wipe; ~800,000 health. Numbers from kill logs since the Dec 16 hotfix (20% less health on her and the Avatar, swings 15% weaker, Fan of Knives softer and 10 yards, Enveloping Shadows halved) and the Dec 21 one (her spirits' Shadow Sphere 25% weaker, now ~550-580). Shadow Strike: ~1,700, then ~1,100 every 2 sec for 14 sec and 95% less armor: tanks swap on every Strike. Shadow Barrage: ~3,500 within 10 yards, the first death in a third of wipes: stack, then step out together, and out of the Shadow Pools (~470 per sec). Fan of Knives: ~2,100 physical, then a bleed every 3 sec for 15 sec. Enveloping Shadows at 75%, 50% and 25%: ~140 per sec for 22 sec. Avatar of Vengeance (~228,000 health) and its spirits kill the most players: kill it fast. Mark of the Raven: a beam, ~1,700 arcane per sec. At about 20% she is stunned 10 sec and takes 15% more damage: burn her. Since Dec 18 she no longer stays stuck in combat, and everyone in the kill can loot the Cache of the Wardens." },
			{ "Umbrinoth", "Demon (pit lord)", "The hidden 9th boss, not part of Conqueror of the Deeps: bring Sonya back to life after her kill to fight him. ~2.26 million health, berserk at about 8.5 min; still few kills (most pulls wipe). Rain of Chaos: ~4,000+ fire to everyone every 30-32 sec, over half of all damage: fire resistance helps. Infernal Slash: ~10,000 fire split among everyone in its cone every ~20 sec, and a 20 sec debuff makes the next one worse: the tank turns him to the raid so 5 or more share each one. Marks of the Legion on 2 players: Mark of Doom kills them and those nearby after 10 sec; it is a curse (druids, mages) and removing it deals ~600 shadow nearby: spread first. Mark of Chaos leaves Legion Flames, then an Infernal: carry it to his side and drop the Infernals by the far wall. Portals at 80% (Fel Imps: Phase Explosion ~2,200 fire when they blink), 60% (an Enraged Felguard, ~75,000 health), 40% (Felhunters, ~32,000 health each: their link heals him ~1,500 per sec until stunned) and all three at 20%. Cave In at about 15%. Fiery Remains: ~3,900 to everyone within 15 yards when he dies. Loot: Left and Right Tusk of Umbrinoth, Umbrinoth's Heart." },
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
			{ "Bandalar", "Humanoid (centaur)", "Numbers from Dec 11-14 logs with the Dec 16 hotfix applied (swings 30% weaker, Thorns Aura 40%, Heaven's Wrath and Wild Slash 25%, Treants' swings 20%). Now one of the easiest: 20% of pulls wipe. Heaven's Wrath: 2 sec cast on 3 players about 52 sec into each minute-long loop, can't be dispelled; about 6 sec later ~2,250 nature to them and everyone within 10 yards: run 10 yards out (never past his front) and come straight back; the top killer. Thorns Aura: ~85 nature to every melee attacker per swing, almost half of all damage: heal the melee and tanks. Wild Slash: 1 sec cast every ~20 sec, ~4,000 nature in a 15-yard cone: face him away. Force of Nature: 10 sec channel 20 sec in, then every 61 sec, about 7 Treants (~28,000 health): an off-tank drags them onto him for cleave. Entangling Roots: 9 sec root on up to 5 players, magic: dispel it on anyone who also has Heaven's Wrath." },
			{ "Ancient of Decay", "Elemental? Undead?", "Numbers from Dec 11-14 logs with the Dec 16 hotfix applied (35% less health, swings 30% weaker, Mycosis 40%, half as many exploding mushrooms, Spore Explosion 60% weaker and once per player per 3 sec). Mycosis: a disease on 3 players every 12-13 sec, ~310-475 nature per sec until removed, half of all damage and the top killer; priests, paladins and shamans dispel it (not druids), but each dispel grows a fungus patch and gives Spore-Scarred (+20% nature damage taken for 5 min, stacks): dispel at the edge of the group. Putrefaction (3 sec cast, then an 8 sec channel, every 51 sec): mushrooms grow under each player and burst after 5 sec: walk clockwise to fresh ground, the tank pulls him after. Putrid Strike: ~3,300 on the tank every ~13 sec. Rotting Breath: everyone within 15 yards in front takes 25% less healing for 30 sec: face him away, tanks swap on each breath." },
			{ "Time-Lost Battalion", "Humanoid?", "Three commanders, one at a time: Vaelorian the Sightless first; Basaltus the Colossus (stone giant) joins when Vaelorian is a little under half health, Astraea, Spritewing Matriarch (faerie dragon) when Basaltus is; each comes back below half and they die one at a time. All three up at once kills the most: an off-tank holds the troops and taunts each returning commander at once. Numbers from Dec 11-14 logs with the Dec 16 hotfix applied (40% less health on each commander, swings 20% weaker, Boulder Toss 60%, Phasic Rend 25%, Chaotic Attack weaker with an 8-yard splash, Prismatic Aegis 60,000). Basaltus: Boulder Toss, 2 sec cast, ~1,800 to everyone in its line (turn him away); Avalanche Wave, 4 sec cast, ~650 physical to all and throws them up. Vaelorian: Chaotic Attack, ~1,400 chaos within 8 yards of random players (stay 8 yards apart); Fel Kindling on 5 players for 20 sec, ~515 fire per sec to them and those near, magic: dispel fast; Chaos Brand on the tank leaves fel fire (~937 per sec); Metamorphosis about 35-40 sec after he arrives, ~1,400 to a few players every 1-2 sec. Astraea: Phasic Rend, ~640 arcane per hit on her tank, builds up and goes off on the raid; Prismatic Aegis, a shield that soaks 60,000 damage while bolts hit a player and those beside them for ~2,000-2,300 arcane every 2 sec: break it; Arcane Bloom, ~937 arcane per sec and ~3,000 if it lasts 5 sec, magic: dispel at once." },
			{ "Sylvestris Dusksong", "Humanoid (night elf)", "Encounter \"Sylvestris and Stormwraith\": they share one health pool (Everlasting Bond). Numbers from Dec 11-14 logs with the Dec 16 hotfix applied (30% less health, Ricochet and her shots 40% weaker, Storm Leap 30%, Ruination on 5 players with 15 sec to remove it). Stormwraith flies off at the pull and lands at about 75% (a second tank picks it up); she mounts at about 50%. Elune's Grace: one of them takes 99% less damage: hit the other. Shoot: after each Storm Leap she shoots nearby players for about 4 sec; the top killer: heal them and stay spread. Storm Leap: every 16 sec from 80%, ~1,950 nature on a player and a 30% slow within 10 yards: stay 10 yards apart. Ricochet: 2 sec cast every 11 sec, ~850 physical per hop to up to 20 players. Charged Shot: 4 sec cast every 17 sec, ~9,300 before armor and a knockback on her tank: tank cooldown. Rain of Arrows: ~1,400 physical per hit while in it: step out at once. Ruination: a curse on 5 players every 30-35 sec, ~8,669-10,075 shadow after 15 sec: mages and druids remove it. Lightning Aura: ~190 nature every 2.5 sec within 10 yards of Stormwraith once she mounts; Rupture: a bleed on the bird's tank." },
			{ "Old Gloomlurker", "Beast? Undead?", "Numbers from Dec 11-14 logs with the Dec 16 hotfix applied (swings 30% weaker, Gruesome Wail 25%, Mournful Blow 40%, Horrors 30% less health, Writhing Agony every 3 sec instead of 2). The tank pulls him into the lake; nobody leaves the water (it resets him). Beseech the Mists: 3 sec cast 33 sec in, then every 44 sec, a Mist-Forgotten Horror (~39,000 health) within 50 yards, hidden by fog past ~30 yards; within 30 yards of him it heals 10% per sec (Renewing Fog): walk him away from it. While it lives it channels Writhing Agony, ~328 nature to the raid every 3 sec, the top killer: kill each Horror within 20 sec. Gruesome Wail: every 16-20 sec, ~975 physical to everyone within 30 yards, a third of all damage: heal through it. Mournful Blow (every 35 sec): ~1,000 on the tank, knocks back and drops threat: the second tank stays close. Foglurkers add melee damage." },
			{ "Gharalis the Abyssal", "Beast (lizard)", "Numbers from Dec 11-14 logs with the Dec 16 hotfix applied (swings 30% weaker, Boiling Scream 30%, Vicious Bite 40% and its bleed half, Reeking Miasma every 2 sec, Kathris 25% weaker in this fight). Before the pull, ranged carry Pearls of Elune from the lake to the empty stands (each lasts about a minute; avoid the fish). Boiling Scream: 2 sec cast every 20-35 sec, ~650-1,050 physical to everyone within 60 yards (depending on armor), then a bleed of ~130-210 every 2 sec for 30 sec, not dispellable: half of all damage, a healing cooldown each time. After each Scream the water boils (~2,000-3,000 every half second): nobody in the water then. His swings kill the most: keep the tank topped. Vicious Bite: ~5,900 physical on the tank plus a bleed of ~625 per sec for 20 sec. Rotting Spit: ~1,900 shadow within 10 yards and a nature pool (~843-1,031 per sec for 40 sec): step out, walk him in a slow circle. Reeking Miasma: 3 players, a 30% slow and nature damage every 2 sec to them and anyone within 8 yards; not dispellable, wash it off in the water once the boiling has stopped. At about 40% Kathris's ghost flees (Piercing Wail: raid stunned 8 sec, top everyone up first); an off-tank picks her up. When she returns (Unstable Possession) he deals 5% more and takes 20% more damage: use cooldowns." },
			{ "Kathris the Haunted", "Undead?", "Her fight starts at about 40% health. Numbers from Dec 11-14 logs with the Dec 16 hotfix applied (20% less health, Fragmented Souls 80% less health, Tortured Mind on 5 players and 30% weaker, Haunt, Shriek and Shrouding Bolt less often). Still among the hardest: 84% of pulls wiped before Dec 16. Fractured Soul (Soul Rip): at 30%, 20% and 10% marks 5, 8 and 10 players; after 5 sec each takes 30% of their health as shadow, is stunned 2 sec, and a Fragmented Soul splits off: marked players run out. Malady: each soul that reaches her gives everyone within 100 yards ~480 shadow per sec (stacks); the top killer by far, so stun and kill every soul before Soul Tether calls them to her. Each soul also gives her 2% more damage (Soul Vigor). Haunt: 1.5 sec cast about every 80 sec, ~530 shadow per sec for 5 sec to everyone, a third of all damage: a healing cooldown each time. Shriek: 2 sec cast about every 20 sec, kick every one; if it lands, over 2,000 shadow and a 6 sec silence for the raid. Shrouding Bolt: ~5,000-5,900 shadow on the tank and 2 near them, and the next one deals double for 15 sec: the other tank taunts after each. Tortured Mind: a curse on 5 players that becomes mind control after 12 sec: remove it (mages, druids). Aura of Fear: 3 sec fear on the melee." },
			{ "Anara Chillwind", "Humanoid (night elf)", "Encounter \"Priestess of the Eclipse\". Numbers from Dec 12-14 logs with the Dec 16 hotfix applied (10% less health, swings 15% weaker, Lunar Mark on 3 players, Starfall and Umbral Mark 30% weaker, Lunar Fire 13%, Lunar Venting a quarter, Lunar and Umbral Expulsion 20% and 10 yards instead of 20, Singularity ticks every second). 79% of pulls wiped before Dec 16. Lunar Mark: 3 players about 7, 28 and 50 sec in, ~800 arcane per sec until dispelled, leaving a slowing Collapsing Star (~445-492 every 2 sec); the top killer: dispel at the edge beside the raid and step out of the star. Starfall: 2.5 sec cast at about 18, 36 and 55 sec, a star on each player's spot about 3 sec later, ~4,000 arcane within 3 yards: everyone moves 3+ yards clockwise. Lunar Fire (about 10 and 42 sec) and Umbral Fire (about 1:33 and 2:05) on the tank: ~1,700 arcane (Umbral: ~2,000 shadow) within 20 yards of the tank every 4 sec, and a burst of ~2,400-2,650 within 10 yards: the tank walks 20 yards out, the other tank taunts, dispel within ~4 sec. Lunar Cascade near 1:03: three hits of ~2,000 arcane, each a knockback: stack on her south side and walk back in. Umbral Mark (about 1:24 and 1:55): ~1,050-1,200 shadow every 3 sec on 3 players until dispelled, leaving an Umbral Void that pulls and kills on touch: spread in a line at the edge, dispel, walk away. Singularity (about 2:20): 2 sec cast, a 15 sec gravity well that drags players in, ~3,280 when it ends: the tank drags her away, everyone else out." },
			{ "Elder Minderel", "Humanoid (night elf)", "Encounter \"The Restoration of Ala'ro\". Minderel takes no damage until Ala'ro, a friendly polar bear, is healed to full; since Dec 17 the first heal on Ala'ro starts the fight. Numbers from Dec 11-14 logs with the Dec 16 hotfix applied (20% less health on Minderel, Ala'ro and the Huntresses, Moonfire 20% weaker and its ticks 35%, Enfeeble 35%, Glaives jump to 2 players, Prismatic Afflictions on 4 players, Cyclone and Lucent Beam less often). Moonfire: on 7 players, ~1,450-1,700 arcane, then ~775 every 3 sec for 12 sec, almost half of all damage. Melee swings kill the most: Druids of the Claw go berserk and kill tanks, so chain-stun them, don't tank them. Huntresses Aelandra and Sylandris: tank them apart and kill one at a time; at 50% Lunar Rage, 5 sec cast, ~2,655 arcane within 12 yards then ~2,000 per sec: leave and switch to the other. Lucent Beam on 6-10 players: ~1,050 arcane and a ground patch (~950 every 3 sec) 3 sec later: walk off. Bloom: a poison on 4 players, ~609-640 nature per sec for 30 sec: cure fast. Enfeeble: a curse with a ~2,400 burst unless removed within 10 sec. Two Druids of the Talon about every 30 sec cast Debilitate (~1,500 nature per stack every 3 sec): kill them as they land. Cyclone: 6 sec stun, step out of its line. Crystallize (every 45 sec once Ala'ro is full): 10 sec stun, and he takes 25% more fire meanwhile: save fire damage for it." },
			{ "Tracker Stillwind", "Humanoid (night elf)", "Numbers from Dec 11-14 logs with the Dec 16 hotfix applied (30% less health, swings 15% weaker, no more Biting Chill or Thrash, Serrated Barb on 5 players with its hit 25% and bleed 30% weaker, Multi-Shot 30%). Serrated Barb: about 15-20 sec in, then about every 60 sec, hits 5 players for ~1,650-2,100 physical, then ~770-840 every 3 sec for 15 sec: the top killer, heal barbed players at once. The fight alternates fire and frost halves. Fire: Burning Blade, ~2,600-2,800 fire on the tank and anyone within 5 yards: melee stand behind; Multi-Shot twice, a 4 sec cone of ~850-1,100 physical per sec: step sideways. Frost: Chilling Blade stacks on the tank (~382 frost per tick for 15 sec); Pierce Armor about 1:02 and 1:25, ~1,093 physical and 75% less armor for 15 sec: taunt on every Pierce Armor, otherwise swap at 2 Chilling Blade stacks. Freezing Arrow: rings under about 5 players: step off within 3 sec (Freezing Trap: 6 sec frozen, ~1,900-2,100 frost; its ice slows 35%); one assigned player springs one in the centre before each Howling Wind. Howling Wind (about 1:00 and 1:29): a light push north, east or west, then a hard one 7 sec later, and off the plateau kills: stand on the middle ice and walk into the light push." },
			{ "Council of Thorns", "Humanoid (night elf)", "Four druids share one health pool (~1.8 million) and die together: Elder Sendariel, Lady Starsong, Baelin Ashleaf and Mave Whisperwind; four tanks, pulled apart. 91% of pulls wiped before Dec 16. Numbers from Dec 11-14 logs with the Dec 16 hotfix applied (15% less health, Treants half; Hurricane 40% weaker, ticking every 3 sec with half the slow and 15 sec later; Maul and Starsurge 25%; Mass Insect Swarm on 5 players; Baelin's roar +5% instead of 10%; a pillar no longer blocks Starsong's casts). Melee swings kill the most: tank cooldowns, and pick up loose Treants. Hurricane: 3 sec cast about 33 sec in, then about every 64 sec, a 30 sec storm, ~800-960 nature every 3 sec and a 25% slow: walk out at once. Mass Insect Swarm: a poison on 5 players about every 47 sec, ~950-1,150 nature every 3 sec for 21 sec and 25% less hit chance: cure at once. Baelin Ashleaf: a 70 sec loop, 30 sec in cat form, then about 25 sec in bear form with Maul (~2,800 on the tank every ~5 sec): tank cooldowns. Starsurge: 3 sec cast, ~2,900-2,950 arcane on one player; Arcane Wrath and Sunfire on the tank, ~761-801. Barkskin: Sendariel takes 75% less nearly all fight: leave him alone. Tranquility (Mave, from 21 sec, every ~22 sec): heals the council ~350,000: kick every one." },
			{ "Nythus the Dreambound", "Dragonkin?", "Numbers from Dec 11-14 logs with the Dec 16 hotfix applied (20% less health, swings 25% weaker, Rootbound Agony and Emerald Lightning 40%, brambles 30% less health and no longer stunnable, Crushing Embrace 25 sec). He never moves. Rootbound Agony: ~150 nature to everyone every 2 sec all fight, over half of all damage: heal the raid all fight. Crushing Brambles: 5 players about 30 sec in, then about every 51 sec (nature every 1.5 sec, can't act); each bramble (~17,500 health) kills its player when Crushing Embrace (25 sec cast) ends, the top killer: break them, or fear or Freezing Trap a bramble about to finish. Emerald Lightning: 2 sec cast every ~16 sec at the farthest player, ~1,500 nature, jumps to anyone within 12 yards: one or two hunters wait 13 yards out alone. Breath of Decay: 3 sec frontal cast every ~18 sec, ~3,749 nature and +60% nature damage taken for 30 sec: point him away, tanks swap on each breath. Anguished Outburst: ~1,874 nature to everyone: top the raid up. Unstable Dream (once, about 51 sec in): a knockback; for 30 sec the raid gets mana back and 15% haste but takes 15% more damage: taunt straight back, heal freely. Dreamless Waking: he is stunned 10 sec and takes double damage: save cooldowns for it." },
			{ "The Wild King", "Humanoid (night elf)", "The last boss: Valdrus Blackthorne. Numbers from Dec 11-14 logs (22 guilds) with the Dec 16 hotfix applied (40% less health, swings 30% weaker, Dreamfall 60%, Wild Spirits 25% less health and their blast halved, Dire Laceration and Malignancy weaker, cocoons 30% less health). Convoke the Spirits: from about 65%, a Wild Spirit (~19,000 health) every 8 sec fixates a player and blasts ~3,450 nature within 10 yards if it reaches them: the top killer, ranged kill each at once, walk it past the boss. Dreamfall: from 85%, 3 sec cast, then ~130-140 nature to everyone every 2 sec for the rest of the fight, about two thirds of all damage: pace your mana. Dire Laceration (raven form): ~750 physical every 2 sec for 30 sec and half healing: the other tank taunts after each. Malignancy (spider form): a poison on up to 5 players, ~1,000 nature every 3 sec for 30 sec: cure. Spider form also puts Silken Tombs (~10,500 health) on 5 players: break them with area damage. Lizard form: Savage Slam, ~2,812 physical within 15 yards and a 4 sec stun (melee don't chase), and Chain Lightning, harder with each hop: stand 10 yards off the tank. Dreadful Screech: fear on up to 5, magic: Tremor Totem, dispel. Wild Form at about 44% (15 sec cast) mixes every form and adds Assimilation pools (~1,718 nature that heal him: step out): use every cooldown. \"The Wild King Must Die\" gave no reward at launch (a known issue)." },
		},
		consumables = Join({
			{ r = { 17577 }, note = "arcane: Anara (Starfall, Lunar Cascade), Minderel's Moonfire, Astraea", best = { "ALL" } },
			{ r = { 17578 }, note = "shadow: Kathris (Malady, Haunt), Anara's Umbral Mark, Ruination, Rotting Spit", best = { "ALL" } },
			{ r = { 17576 }, note = "nature: Bandalar, Gloomlurker's Horrors, Mycosis, Hurricane, Nythus, Dreamfall", best = { "ALL" } },
			{ r = { 17575 }, note = "frost: Tracker Stillwind's traps and Chilling Blade", best = { "ALL" } },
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
			{ "Onyxia", "Dragonkin", "Phase 1: tank & fire breath. Phase 2: airborne, fireballs and whelps. Phase 3: Deep Breath, Bellowing Roar (fear), lava eruptions. Blizzard: tuned up and much tougher than before; all three phases are fire attacks, Deep Breath cleaned up. Dec 16 hotfix: Onyxia 33% less health, her Lair Guards and whelps 30% less. The game files hold a hidden 10 min enrage timer. Datamined: Summon Lair Guard, probably the Onyxian Lair Guards (Blast Nova and Ignite Weapon: fire damage around them)." },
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
