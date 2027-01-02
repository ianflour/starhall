# Starhall

## 2.16.6

- **Data:** refreshed from WoW Forever client build 1.60.1.71619 and ForeverDB 2027-01-01.

## 2.16.5

- **Data:** refreshed from WoW Forever client build 1.60.1.71619 and ForeverDB 2026-12-31.

## 2.16.4

- **Data:** refreshed from WoW Forever client build 1.60.1.71619 and ForeverDB 2026-12-30.

## 2.16.3

- **Character details:** no more "secret number" error when the page opens. Values the game keeps
  secret are left out instead of compared.

## 2.16.2

- **Data:** refreshed from WoW Forever client build 1.60.1.71619 and ForeverDB 2026-12-29.

## 2.16.1

- **Data:** refreshed from WoW Forever client build 1.60.1.71619 and ForeverDB 2026-12-28.

## 2.16.0

- **Professions, all recipes:** the tab now opens on "All recipes": every recipe a guild character has learned, in every profession and at every skill level, grouped by profession (open and close the groups like the categories). Search by name, filter by profession, or by "Learned by me", "Missing for me" and one character. The raid list is still there as "Raid recipes", and the tab remembers which view you used.
- A character's recipes are read when they open the profession window with Starhall 2.16 or newer; recipes learned later from a trainer or a recipe item are added right away. Until then their raid recipes still show.
- In the Crafters view, a character's panel lists all their recipes by profession, and the Recipes column counts all of them.
- Works with older Starhall versions in the guild: they keep seeing the raid recipes as before.
- The new texts are translated.

## 2.15.2

- **Raid Prep, the last Barrow Deeps bosses:** Del'lynar Songwood, Ravus & Darlissa, Sonya Darkhallow and Umbrinoth have been killed now, and their descriptions use numbers from the kill logs (talentsforever.com, Dec 17-19) instead of game data. For example, Ravish does ~7,450 before armor, the Arcane Orb hits each of its 3 blockers for ~930, and Sonya's Shadow Barrage does ~3,500. Sonya is the hardest (80% of pulls wipe); her spirits' Shadow Sphere is 25% weaker since Dec 21.
- **Umbrinoth** is the hidden 9th boss: bring Sonya back to life after her kill to fight him. His description now covers Rain of Chaos, the shared Infernal Slash, the portals at 80/60/40/20% and what to do about them.
- Sonya's encounter is now called "Sonya Darkhallow" in the game; since Dec 18 everyone in the kill can loot the Cache of the Wardens.
- Recipe and item sources updated from ForeverDB 2026.12.27 (new drop sources for the Winterspring Blackmaw and Deepscar recipes, and updated drop chances).
- **Fix:** an error when mousing over a guild member whose name the game keeps hidden (in instances) while Starhall looks up their PvP rank.
- The new texts are translated.

## 2.15.1

- **Recipe sources from ForeverDB 2026.12.23:** updated drop chances (the Flask of Chromatic Resistance recipe now drops from Gyth 5.3% of the time, up from 3%) and new sources for some Raid Prep items.

## 2.15.0

- **PvP rank on the Characters tab:** a new Rank column shows each guild member's honor rank (badge and number), and the detail panel names it ("Knight-Captain (Rank 8)"). Members with Starhall share their own rank with their character data. For members without it, the rank is the one you last saw on them as your target, under your mouse or in your group, shown in grey with when you saw it. The game doesn't tell addons the rank of anyone else.

## 2.14.1

- **Only raid and end-game attunements:** the Characters tab no longer tracks the dungeon keys for Upper Blackrock Spire, Scholomance and the City of Dalaran. It shows Onyxia's Lair, the Barrow Deeps Brooch of the Wardens and Tier 0.5.

## 2.14.0

- **New attunements:** the Characters tab now also tracks the **Brooch of the Wardens**, which opens Vord'anaar Prison and the last Barrow Deeps bosses, and the dungeon keys for **Upper Blackrock Spire** (Seal of Ascension), **Scholomance** (Skeleton Key) and the **City of Dalaran** (Dalaran Sewer Key). A character counts as done when it has the item or has finished the quest that gives it.
- Each attunement's tooltip says how to get it. For the brooch: bosses 1-5 drop shards for a Corrupted Gemstone, which goes to Thera Duskwhisper in Winterspring with the Intricate Filigree (Honored with The Watchers).
- Raid Prep for Barrow Deeps shows who has the brooch, the same way Onyxia's Lair shows who has the Drakefire Amulet.
- The attunement column now has room for all six lights. Molten Core isn't open on Forever yet, so its attunement isn't listed.
- The new texts are translated.

## 2.13.1

- **Raid Prep, boss data after the Dec 16 nerfs:** Blizzard's Dec 16 hotfix weakened nearly every boss in Barrow Deeps and Hyjal Summit, and Onyxia. Every boss description now has the current numbers: Warcraft Logs from Dec 11-14 (talentsforever.com), lowered by the Dec 16 changes, which the game's own data confirms. For example, Crystal Breaker now does ~6,250 (was ~7,810), Dreamfall ~130-140 (was ~320-355), Vicious Bite ~5,900 (was ~9,841) and Boulder Toss is 60% weaker.
- Timings, target counts and what kills raids most were updated as well. Tracker Stillwind no longer has Biting Chill, Lunar Mark hits 3 players, Well of Sorrow enrages at 5 minutes, and Kathris's Tortured Mind hits 5 players.
- Fixes from Dec 17: healing Ala'ro now starts Elder Minderel's fight, and in Barrow Deeps, dead players can ask a Fallen Warden at the Winterspring entrance to take them to the Mount Hyjal one.
- The game data now has the loot for Del'lynar, Ravus & Darlissa, Sonya and Umbrinoth, which makes the hidden boss Umbrinoth more likely to come.
- Item sources updated from ForeverDB 2026.12.14.
- The new texts are translated.

## 2.13.0

- **Bank characters:** a new **Bank** role on the Roster tab, for the guild's bank alts. Set the owner as the character's main.
- **New Bank tab** lists every bank character, online or not: its owner, where it is, its note and the guild note. Click one to whisper its owner, or to edit it on the Roster tab.
- Bank characters are left out of Classes & Roles, raid sign-up role counts and the calendar invite counts, and have no second role.
- Everyone in the guild needs this version to see the Bank role; older versions ignore those entries.
- The new texts are translated.

## 2.12.0

- **Raid Prep, boss tactics from talentsforever.com:** every boss in Barrow Deeps and Hyjal Summit, plus Onyxia, has a new description: what each ability does with the numbers seen in Warcraft Logs, what kills raids most, and what to do about it (spread, swap tanks, dispel, interrupt, kite). The Barrow Deeps and Hyjal logs are from Dec 10, mostly before that day's hotfix, and the texts say what the hotfix weakened. Ravus and Darlissa keep their old text, since the site has no new numbers for them.
- Boss types were confirmed or corrected: Sylvestris, Anara, Minderel, Stillwind, the Council of Thorns, The Wild King and Del'lynar are night elves, Gharalis is a lizard, the Well of Sorrow is a water elemental and Amethrax is a crystal giant.
- **Hyjal Summit:** how to get in (Shrouding potions from Evie Whirlbrew in Everlook, the door east of the flight point), the boss order on the three paths, and the weekly lockout.
- **Barrow Deeps:** the entrances, Intricate Filigree, the weekly lockout, and the Watchers.
- **Onyxia's Lair:** both attunement chains and the fire resistance sources.
- The natural flasks show their raid bonus (Accuracy +2% hit, Aggression +2% crit) in each raid's notes.
- Each raid's consumable notes now name the bosses each resistance potion is for, and the cleanses list which curses, poisons and diseases they remove. Greater Stoneshield is now suggested for tanks against Crystal Breaker and Dreadful Pierce (Barrow Deeps) and Vicious Bite, Charged Shot and Maul (Hyjal Summit). The elementals potion was taken out of Hyjal Summit's list: none of its bosses are elementals.
- The new texts are translated.

## 2.11.0

- **Raid Prep, best setup by role:** a new section lists one setup per role or spec: tanks, strength and agility melee, hunters, fire, frost and arcane mages, warlocks, shadow priests, nature casters, and the two kinds of healers. Click one to see it in the side panel: the flask, the elixirs and buffs, a Blasted Lands buff, the food and what stacks with it, the staff imbue, and the potions in the order to drink them. Each item shows how many in the guild have it and can craft it, and "or" lists the alternatives. The list column shows how many of the setup's items someone in the guild has, e.g. "7/10". The role, class or spec filter applies.
- **What stacks:** you can have one flask and one Well Fed food (from the game's own spell data), and every potion shares one 2-minute cooldown. Elixirs, juju and firewater stack with each other, but if two raise the same stat only the higher one counts. For example, Elixir of the Mongoose and Elixir of the Grizzly give +2% crit, not 4%, and Juju Power doesn't add to Elixir of Greater Strength. A setup never raises a stat twice, and its side panel lists what to skip because it overlaps. The elixir rules come from player testing, not from Blizzard.
- Every consumable's tooltip and side panel now has a "Stacking" part: its rule, and which of the raid's other elixirs it overlaps with.
- Forever's natural flasks are offered first only in Hyjal Summit and Barrow Deeps, where their bonus applies. Onyxia's setups use the Titans, Supreme Power or Distilled Wisdom.
- New in the lists: Juju Power, Juju Might, Distilled and Winterfall Firewater, Major Troll's Blood Elixir, Gift of Arthas, the three Blasted Lands buffs, Smoked Desert Dumplings, Dragonbreath Chili and Rumsey Rum Black Label (both stack with Well Fed food), Mighty Rage Potion, and Potion of Demon Slaying for Barrow Deeps' demons. Item sources were updated from ForeverDB.
- The new texts are translated.

## 2.10.1

- **Raid Prep, boss data after the Dec 10-11 hotfixes:** the bosses in Barrow Deeps and Hyjal Summit were tuned down, and the ability numbers now match the client's current data. For example, Amethrax's Crystal Breaker now does 250 (was 691), Chillhowl's Snowdrift does 40 (was 70), Mycosis does 12 per sec (was 15), Ruinous Blight does 67 (was 75) and Lunar Cascade does 40 (was 55).
- New details from the same data: Chillhowl's Blizzard, Well of Sorrow's Power Overwhelming, Gharalis' Boiling Scream, Anara's Lunar Fire and Singularity, Elder Minderel's Moonfire, The Wild King's Dreamfall, and Vaelorian's abilities in the Time-Lost Battalion.
- The game now gives the final encounter names, and Raid Prep shows them where they differ from the boss: "Sylvestris and Stormwraith", "Priestess of the Eclipse" (Anara Chillwind) and "The Restoration of Ala'ro" (Elder Minderel).
- Hyjal Summit notes mention Archimonde's Fall, a new instance in the game files with Archimonde.
- Translations updated.

## 2.10.0

- **Unfinished mini-games are kept:** a tic-tac-toe, battleships or rock paper scissors game that is still running when you log out or reload comes back next time, paused. A new "Unfinished mini-games" view on the Games tab (also under the Mini-games button) lists them with the opponent, how far the game got, and Resume and Give up buttons.
- **Games against guild members pause instead of ending:** if you or your opponent goes offline, the game pauses. When you are both online again it continues by itself, or press Resume. If a move or shot was still on its way when the game paused, it is sent again. If the two boards no longer match, the game is dropped and not counted.
- Starting a new game no longer gives up a paused one; it waits in the list.
- Both players need this version for a game against a guild member to resume.
- The new texts are translated.

## 2.9.0

- **Guild raid IDs on raid events:** the guild's raid IDs now show on calendar events for a specific raid, under the sign-ups, and list only that raid. The raid is the one picked as the event's picture in the game's calendar, or the raid named in the event title. Other events don't show them, and the default Raid Lockouts panel now shows only your own lockouts.
- The new texts are translated.

## 2.8.1

- **Guild raid IDs, one row per ID:** everyone saved to the same raid ID now shares one row, whatever language their game is in. Before, a member on a German client ("Onyxias Hort") got a second row for the same ID.
- **Always your game's language:** the raid and the killed bosses are named in your own game's language, never in a guildmate's. If your game can't name the bosses (you aren't saved there and nobody in your language reported them), the row shows the count, e.g. "1/1 bosses". Members need this version for their raids to be named this way.

## 2.8.0

- **Raid Prep, who gains the most:** every consumable, food and item now shows which classes and specs gain the most from it. A new "For" column shows class icons. The tooltip and the side panel list the classes, with specs where only some of a class benefit, e.g. Mage (Fire), Warlock (Destruction). Items that help the whole raid, such as protection potions, show "All".
- **Raid Prep filter:** a new dropdown next to the raid picker filters the list by role (tanks, healers, physical damage, spell damage), by class or by spec. Items that help everyone always stay in the list. Your choice is remembered.
- **Bosses open in the side panel:** click a boss to read its abilities in the side panel, one ability per line, instead of hovering for a long tooltip. Click it again to go back to the raid overview.
- All new texts are translated.

## 2.7.7

- **Raid Prep, staff imbue scrolls:** all three raids now list Forever's staff imbue scrolls, which last one hour on a staff: Imbue Precision (+1% spell crit), Imbue Accuracy (+0.5% spell hit), Imbue Greater Flame (+20 fire damage), Imbue Greater Frost (+20 frost damage) and Imbue Spellbreak. Spellbreak's effect is still encrypted in the game files. As with other consumables, Raid Prep shows who in the guild has them. The new texts are translated.

## 2.7.6

- **Raid Prep, raids are live:** when the raids opened, the server sent the keys for the encrypted boss data. Raid Prep now uses the decrypted game data:
  - **Barrow Deeps:** every boss now has its datamined abilities. The game files list a ninth encounter, Umbrinoth, a pit lord who isn't in the Conqueror of the Deeps achievement; he's listed last.
    - The order now follows the game's encounter list: Chillhowl (a yeti), Well of Sorrow, Amethrax, Khalith the Dreadspinner, Elder Tangleclaw (a furbolg shaman with four totems), Ravus and Darlissa (two sayaad), Del'lynar Songwood, Sonya Darkhallow and Umbrinoth.
    - The raid facts now explain the Brooch of the Wardens: the first five bosses drop its shards, and it opens the prison with the last bosses, together with Watchers reputation.
    - The protection potion notes now name each boss's damage type. Fire protection is new, for Umbrinoth and Tangleclaw's Flame Nova.
  - **Hyjal Summit:** Bandalar is a centaur and now lists Wild Slash, Entangling Roots, Heaven's Wrath and Force of Nature. Ancient of Decay and Time-Lost Battalion now list their abilities too, and Nythus gains Marked for Detonation. The Wild King is confirmed as the last boss.
  - All new texts are translated.

## 2.7.5

- **Raids & Events, switching your answer:** you can now switch between Tentative and Accepted on a guild sign-up event. Before, Accept did nothing once you had answered Tentative. The button for the answer you already gave is greyed out, so the other choices are clear. On sign-up events the third button is now Remove, which takes you off the list, as in the game's calendar.

## 2.7.4

- **Closing in combat:** the window's close button (X) now works in combat too. Before, only Escape did. This applies to every Starhall window.
- **Closes when a fight starts:** the Starhall window now closes itself when you enter combat, so it's never in the way of a fight.

## 2.7.3

- **Raid Prep, new consumables:** all three raids now list Forever's new elixirs: Phalanx, Grizzly, Ferocity, Cunning, Owl, Nature Power, Greater Cleric's, Greater Mageblood, Sages and Whale. They also list the 30-second Frenzy, Spellblasting and Mender's potions. Barrow Deeps and Hyjal Summit also list the Potions of Beast Slaying and Elemental Purging. The Professions tab tracks the new recipes.
- **Buff food has its own category:** a Buff food section in Raid Prep, between consumables and equipment, and a Buff food category in the Professions tab, where cooking recipes were filed under Raid consumables. It lists Well Fed food with Forever's changed buffs. Specklefin Feast and Grand Lobster Banquet feed the whole raid. Also listed: Dirge's Chops (+25 stamina), the new +20 stat foods (Soaring Pamplona, Bat Hachee, Prehistoric Pulled Raptor, Savory Turtle Stew, Clam Linguine, Bear Bruscitti, Steaming Stag Steak, Flank au Poivre, Swiftstrike Steak), Nightfin Soup (+22 spell damage) and Grilled Squid (+1% crit).
- **Raid Prep, Dec 9 client patch (build 71346):** Gharalis' Rotting Spit now deals shadow damage, not nature. The shadow and nature protection potion notes are updated to match. Barrow Deeps and Hyjal Summit now have instance maps in the game files, so their names show in your client's language.
- **Raid Prep, raid picture:** a Picture button on the raid overview opens the raid's picture in a plain window. You can move it, and Escape closes it. The game files have no map of these raids yet, and the Hyjal Summit and Barrow Deeps map files are still encrypted. So for now it shows DungeonJournal's cover picture, and the window says so. The button only appears when DungeonJournal is installed.
- **Raid Prep, quests & reputation:** each raid has a new section listing its quests and factions, with how many guild members have done each quest or met each faction. Click a row to see who has done the quest (and which max-level members haven't), or everyone's standing with the faction. Members share this through the addon. It counts only members on this version or newer.
  - **Onyxia's Lair:** the Head of Onyxia turn-in, the Rhok'delar bowstring quest (hunters; Onyxia drops the sinew) and The Forging of Quel'Serrar.
  - **Hyjal Summit:** Guardians of Hyjal reputation, their quest chain at the Summit of Eternity, and the Beneath Nordrassil breadcrumb.
  - **Barrow Deeps:** The Watchers. Their in-game description calls them prison wardens of an underground network, and the raid has a prison inside, so they're likely the raid's faction. That isn't confirmed: the raid's own data is still encrypted.
- Recipe and item sources updated from ForeverDB 2026.12.09.

## 2.7.2

- **Raid Prep, Onyxia:** the game files now include Summon Lair Guard, probably the Onyxian Lair Guards, with Blast Nova and Ignite Weapon (fire damage around them). It's in Onyxia's boss note.
- **Raid Prep, Old Gloomlurker:** the note now names Renewing Fog, the effect that heals his adds near him.
- Recipe and item sources updated from ForeverDB 2026.12.07 (drop chances).

## 2.7.1

- **Fewer stutters:** your character's info for the guild (gear, talents, professions, attunements, raid items, raid IDs) is no longer all read again in one go after every bag or quest log change. Only the part that changed is read: looting reads your bags, a talent change reads your talents.
- **ForeverDB loads far less often:** quest and item names, quest givers and quest chains that Starhall looked up are remembered between sessions. Hovering attunements, Raid Prep items or recipe sources no longer has to load ForeverDB (a short freeze, then several MB kept in memory) once they've been looked up. They're looked up again after a ForeverDB update.
- Recipe and item sources updated from ForeverDB 2026.12.06.

## 2.7.0

- **Professions: auction house.** While the auction house is open, every material and the crafted item get a magnifier button that searches for them. With Auctionator installed, the search uses Auctionator, and the magnifier on the Materials heading searches for all materials at once.
- **Material prices:** each material shows what the amount you need costs at the auction house, and the Materials heading shows the total. Hover a material for the price of one. Prices come from Auctionator's scans or, without Auctionator, from your own auction house searches (kept for 30 days).
- **Fixed:** opening Starhall could show an error from the Events tab (`Events.lua:672: attempt to index field 'draft'`).

## 2.6.0

- **Link items in chat:** shift-click an item or recipe anywhere in Starhall (Professions, Raid Prep, Trade, and the detail headers) to put its link in chat. Ctrl-click opens the dressing room.
- **Quest chains:** when an item comes from a quest at the end of a chain, the source shows where the chain starts and who gives the first quest. Once you've started it, it shows your current step with your progress. Hover the line to see every step, with the ones you've done checked off, as in the attunements.

## 2.5.1

- **Raid Prep and Professions:** a quest you have already completed on this character is marked with a green check and "Completed", so you can see at a glance which item quests are still open for you.

## 2.5.0

- **Raid Prep: where to get the gear.** Click an item in Useful equipment, or any consumable that is an item, to see where it comes from: the quest (with who gives it and where), the dungeon boss that drops it (with the drop chance), the vendor, or the container. Hovering an item shows its top sources too.
- **Professions:** recipe quests now also show who gives the quest and where.

## 2.4.2

- **Raid Prep:** boss notes now come from the game files themselves (client build 1.60.1.71309 plus the server's latest hotfixes), not only community sites.
  - **Hyjal Summit, new details for:**
    - The Wild King: Royal Defiance, health-draining Assimilation pools, Savage Slam, and his raven, spider and thunder lizard forms.
    - Old Gloomlurker: mist adds that heal near him.
    - Kathris the Haunted: Soul Rip phantasms, Soul Vigor and possible mind control.
    - Anara Chillwind: Lunar and Umbral Fire, and moonwells that empower players.
    - Nythus: Unstable Dream lasts 30 seconds, and players commune to subdue him.
    - Sylvestris Dusksong: likely ranged attacks.
    - Council of Thorns: Thorns Aura, curses and poisons.
    - Tracker Stillwind: likely Freezing Arrow traps.
  - **Corrections:** Dire Laceration lasts 30 seconds. Anara has no frost spells, so the frost potion now covers the Freezing Arrow traps. Free Action Potions are for Savage Slam, Fractured Soul and Bloom roots.
  - **Barrow Deeps:** its boss data stays encrypted until the raid opens.

## 2.4.1

- **Raid Prep, Hyjal Summit:** boss notes updated from the latest datamined abilities (client build 71139). Raid Prep now gives:
  - Anara Chillwind's deadly void and gravity well.
  - Nythus' Unstable Dream, which gives the raid mana and haste but makes it take 15% more damage.
  - The Wild King's damage immunity and exploding spirits.
  - Sylvestris Dusksong's shared health with Stormwraith.
  - Elder Minderel's 25% fire weakness while frozen.
  - Gharalis' possession, now listed as a likely undead crocolisk.
  - That the raid opens with a guardian before the paths split.
- Barrow Deeps has no new public data yet.

## 2.4.0

- **New Trade tab:**
  - **Crafting requests:** in Professions, pick a recipe and click a crafter to ask them to craft it, with a quantity and a note. The crafter accepts, declines or marks it done, with an optional reply. Requests reach crafters who are offline at their next login, and both sides get a chat message when something changes.
  - **Trade board:** post what you offer or need. Shift-click or drag an item into the box, or type it, and add a quantity and a note. Guildmates answer by whisper with one click. In Professions, click a missing material to post it as wanted.
  - Finished requests and closed posts go after a week, everything after 30 days.
- **Roster:** a Location column shows the zone each member is in, or was last seen in. You can sort and search by it.
- **Raids & Events:** the Darkmoon Faire and the PvP weekends (Call to Arms) from the game calendar are listed with their dates.

## 2.3.0

- **Five new languages:** French, Spanish (Spain and Latin America), Russian, Brazilian Portuguese and Simplified Chinese, alongside English and German. Starhall follows your game client's language; names of items, quests, recipes, classes and raids still come from the game itself.

## 2.2.1

- **Guild raid IDs:** a note under the list explains where the IDs come from. Each member's Starhall shares their own raid IDs. The game doesn't let anyone read another player's lockouts, so members without the addon aren't listed.

## 2.2.0

- **New event** in Raids & Events: members who may edit the guild calendar create a guild event or guild announcement (title, type, day, time, description) right in the tab. It is saved in the Blizzard calendar, so the whole guild sees it, with or without the addon.
- **Event reminders:** a chat line, a raid-warning banner and a sound before a guild or calendar event starts, and again when it starts. Not for events you declined. Choose the lead time (5 to 60 minutes) or turn them off under Esc > Options > AddOns > Starhall.
- **Guild raid IDs:** the tab lists every active raid ID in the guild, grouped by raid and ID, with who is saved to it and how far it is (bosses killed, which ones, when it expires). Each member's addon shares their own raid IDs with the guild.

## 2.1.0

**Starhall** is a guild addon for WoW Forever that works for any guild. Install it and it fills with your own guild.

- **Any guild:** the addon switches on in whatever guild you're in. Each guild's data is kept separately, and only shared with guildmates who run the addon too.
- **Your guild's tabard** on the window's portrait and on the minimap button.
- **Officer ranks per guild:** the rank that counts as officer (Esc > Options > AddOns > Starhall) is saved for each guild.
- **Commands:** `/starhall` or `/sh`. For example, `/starhall sync`, `/starhall options`, `/starhall ttt`.
- **Tabs:** Roster, Characters, Professions (including where to get each recipe), Raid Prep, Classes & Roles, Raids & Events, Polls and Games (death rolls, cross rolls, tic-tac-toe, battleships, rock paper scissors).
- **Fresh start:** this is a new addon with its own saved data and its own sync channel. It doesn't read or talk to earlier versions; remove those and set your key binding again.
