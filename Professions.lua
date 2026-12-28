local _, ns = ...
local W = ns.W
local L = ns.L

-- Professions tab: every recipe the guild's characters have learned (all professions and
-- skill levels), the raid-relevant catalogue (legendary components, epic gear, raid
-- consumables and enchants) as its own view, plus everyone's professions.
--
-- Which recipes a character knows is read from their own profession windows: the game
-- only lists learned recipes while a profession window is open. Each character keeps
-- its last scan (SavedVariables) and syncs the result. Between scans, IsPlayerSpell
-- picks up raid recipes learned since then.
local R = {}
ns.Recipes = R

R.CATEGORIES = {
	{ key = "LEGENDARY", label = L["Legendary"] },
	{ key = "CONSUME", label = L["Raid consumables"] },
	{ key = "FOOD", label = L["Buff food"] },
	{ key = "ENCHANT", label = L["Raid enchants"] },
	{ key = "MATS", label = L["Key materials"] },
	{ key = "EPIC", label = L["Epic gear"] },
}
local CAT_LABEL, CAT_ORDER = {}, {}
for i, c in ipairs(R.CATEGORIES) do CAT_LABEL[c.key], CAT_ORDER[c.key] = c.label, i end
local CAT_QUALITY = { LEGENDARY = 5, EPIC = 4 }

-- Skill line ID -> English name, icon.
R.PROFESSIONS = {
	[171] = { "Alchemy", "Trade_Alchemy" },
	[164] = { "Blacksmithing", "Trade_BlackSmithing" },
	[333] = { "Enchanting", "Trade_Engraving" },
	[202] = { "Engineering", "Trade_Engineering" },
	[165] = { "Leatherworking", "Trade_LeatherWorking" },
	[197] = { "Tailoring", "Trade_Tailoring" },
	[185] = { "Cooking", "INV_Misc_Food_15" },
	[129] = { "First Aid", "Spell_Holy_SealOfSacrifice" },
	[186] = { "Mining", "Trade_Mining" },
}
local LINE_BY_NAME = {}
for line, p in pairs(R.PROFESSIONS) do LINE_BY_NAME[p[1]] = line end

-- Catalogue index (RecipeData.lua).
local byID, byLine, all = {}, {}, {}
---@class StarhallRecipe
---@field id number recipe spell ID
---@field cat string category key
---@field line number profession skill line
---@field learn number skill needed to learn it
---@field item number? crafted item ID
---@field en string English name (fallback)

for _, e in ipairs(ns.RECIPES) do
	---@cast e any[] { id, category, skill line, skill, item, English name }
	---@type StarhallRecipe
	local r = { id = e[1], cat = e[2], line = e[3], learn = e[4], item = e[5] ~= 0 and e[5] or nil, en = e[6] }
	byID[r.id] = r
	byLine[r.line] = byLine[r.line] or {}
	table.insert(byLine[r.line], r)
	all[#all + 1] = r
end
R.byID, R.byLine = byID, byLine

local function Readable(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) end

-- A recipe outside the catalogue gets a small record the first time it is shown:
-- { id, line, en } (no category or skill; the crafted item is looked up on demand).
local others = {}
function R.Get(id, line)
	if type(id) ~= "number" then return nil end
	local r = byID[id]
	if r then return r end
	r = others[id]
	if not r then
		if not line then return nil end
		r = { id = id, line = line, en = "#" .. id }
		others[id] = r
	end
	return r
end

local names = {}
function R.Name(r)
	local n = names[r.id]
	if n then return n end
	n = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(r.id)
	n = (type(n) == "string" and Readable(n) and n ~= "") and n or r.en
	names[r.id] = n
	return n
end

function R.ProfName(line)
	local n = C_TradeSkillUI and C_TradeSkillUI.GetTradeSkillDisplayName and C_TradeSkillUI.GetTradeSkillDisplayName(line)
	if type(n) == "string" and n ~= "" then return n end
	return R.PROFESSIONS[line] and R.PROFESSIONS[line][1] or "?"
end

function R.ProfIcon(line, size)
	local p = R.PROFESSIONS[line]
	return p and ("|TInterface\\Icons\\" .. p[2] .. ":" .. (size or 14) .. ":" .. (size or 14) .. "|t") or ""
end

-- Skill line of a synced profession entry { name, rank, max, icon, primary, line }.
function R.LineOf(p)
	if type(p[6]) == "number" and p[6] ~= 0 then return p[6] end
	return LINE_BY_NAME[p[1]]
end

local function Quality(r, text)
	local q = CAT_QUALITY[r.cat]
	local c = q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
	if c and type(c.hex) == "string" then return c.hex .. text .. "|r" end
	return text
end
R.Colored = function(r) return Quality(r, R.Name(r)) end

-- Materials of a recipe: { { itemID, count }, ... }, read from the game by recipe ID (works
-- for recipes nobody has learned too). nil while the game hasn't got the data.
local reagents = {}
function R.Reagents(id)
	if reagents[id] then return reagents[id] end
	local T = C_TradeSkillUI
	if not (T and T.GetRecipeSchematic) then return nil end
	local ok, s = pcall(T.GetRecipeSchematic, id, false)
	if not (ok and type(s) == "table" and type(s.reagentSlotSchematics) == "table") then return nil end
	local list = {}
	for _, slot in ipairs(s.reagentSlotSchematics) do
		local first = slot.reagents and slot.reagents[1]
		-- Basic (required) reagents only; optional/finishing slots are not part of the recipe.
		local basic = slot.reagentType == nil or slot.reagentType == 1
			or (Enum and Enum.CraftingReagentType and slot.reagentType == Enum.CraftingReagentType.Basic)
		if basic and first and first.itemID and (slot.quantityRequired or 0) > 0 then
			list[#list + 1] = { first.itemID, slot.quantityRequired }
		end
	end
	if #list == 0 then return nil end
	reagents[id] = list
	return list
end

---------------------------------------------------------------------------
-- Reading the player's own recipes
---------------------------------------------------------------------------
local function Scans()
	local me = ns.Me()
	ns.db.recipeScan = ns.db.recipeScan or {}
	ns.db.recipeScan[me] = ns.db.recipeScan[me] or {}
	return ns.db.recipeScan[me]
end

local function Known(id) return ns.KnowsSpell(id) end

local MAX_IDS = 500 -- per profession

-- For the character snapshot: { { line, scanned, 0?, id, ... }, ... } for each of the
-- player's professions. A 0 before the IDs (2.16+) says the list holds every learned recipe
-- of that profession; without it only raid recipes were read. Raid recipes come first:
-- clients before 2.16 keep the first 300 IDs and show only the raid ones.
function R.Collect(profs)
	local scans, out, current = Scans(), {}, {}
	for _, p in ipairs(profs) do
		local line = R.LineOf(p)
		if line and R.PROFESSIONS[line] and not current[line] then
			current[line] = true
			local scan, raid, rest, have = scans[line], {}, {}, {}
			for _, id in ipairs(scan or {}) do
				if id ~= 0 and not have[id] then
					have[id] = true
					if byID[id] then raid[#raid + 1] = id else rest[#rest + 1] = id end
				end
			end
			for _, r in ipairs(byLine[line] or {}) do -- learned since the last scan
				if not have[r.id] and Known(r.id) then raid[#raid + 1] = r.id end
			end
			table.sort(raid)
			table.sort(rest)
			local entry = { line, scan ~= nil }
			if scan and scan[1] == 0 then entry[3] = 0 end
			for _, id in ipairs(raid) do entry[#entry + 1] = id end
			for _, id in ipairs(rest) do
				if #entry >= MAX_IDS + 3 then break end
				entry[#entry + 1] = id
			end
			out[#out + 1] = entry
		end
	end
	for line in pairs(scans) do -- a dropped profession forgets its recipes
		if not current[line] then scans[line] = nil end
	end
	return out
end

-- The profession a recipe belongs to, from the game (parent line first). nil when unknown.
local function GameLine(T, id)
	if not T.GetTradeSkillLineForRecipe then return nil end
	local ok, line, _, parent = pcall(T.GetTradeSkillLineForRecipe, id)
	if not ok then return nil end
	if Readable(parent) and R.PROFESSIONS[parent] then return parent end
	if Readable(line) and R.PROFESSIONS[line] then return line end
end

-- Profession window open: record every learned recipe of that profession (and raid
-- recipes of other professions the window happens to list).
local function Scan()
	local T = C_TradeSkillUI
	if not (ns.g and T and T.GetAllRecipeIDs and T.GetRecipeInfo) or InCombatLockdown() then return end
	if ns.Demo and ns.Demo.active then return end -- nothing saved under the invented name
	-- Someone else's profession (chat link, guild list) or an NPC crafting window.
	for _, f in ipairs({ "IsTradeSkillLinked", "IsTradeSkillGuild", "IsTradeSkillGuildMember", "IsNPCCrafting", "IsRuneforging" }) do
		if T[f] and T[f]() then return end
	end
	local ids = T.GetAllRecipeIDs()
	if type(ids) ~= "table" or #ids == 0 then return end
	local window = GameLine(T, ids[1]) -- recipes outside the catalogue belong to it
	local known = {}
	if window then known[window] = {} end
	for _, id in ipairs(ids) do
		local r = byID[id]
		local line = r and r.line or window
		if line then
			known[line] = known[line] or {}
			local info = T.GetRecipeInfo(id)
			if info and Readable(info.learned) and info.learned then table.insert(known[line], id) end
		end
	end
	local scans, changed = Scans(), false
	for line, list in pairs(known) do
		table.sort(list)
		if line == window then table.insert(list, 1, 0) end -- the full list
		while #list > MAX_IDS + 1 do table.remove(list) end
		local old = scans[line]
		-- A raid-only look at another profession doesn't replace its full list.
		if line ~= window and old and old[1] == 0 then list = nil end
		if list and (not old or table.concat(old, ",") ~= table.concat(list, ",")) then
			scans[line], changed = list, true
		end
	end
	if changed then ns.Chars.RequestUpdate() end
end

-- A recipe learned with the profession window closed (trainer, recipe item): added to
-- that profession's full list if there is one.
local function Learned(id)
	if type(id) ~= "number" or byID[id] then return false end
	local T = C_TradeSkillUI
	local line = T and GameLine(T, id)
	local scan = line and ns.db.recipeScan and ns.db.recipeScan[ns.Me()] and ns.db.recipeScan[ns.Me()][line]
	if not (scan and scan[1] == 0) then return false end
	for _, have in ipairs(scan) do if have == id then return false end end
	scan[#scan + 1] = id
	table.sort(scan)
	return true
end

function R.Init()
	local f, pending = CreateFrame("Frame"), false
	for _, e in ipairs({ "TRADE_SKILL_SHOW", "TRADE_SKILL_LIST_UPDATE", "TRADE_SKILL_DATA_SOURCE_CHANGED", "NEW_RECIPE_LEARNED" }) do
		pcall(f.RegisterEvent, f, e)
	end
	f:SetScript("OnEvent", function(_, event, id)
		if event == "NEW_RECIPE_LEARNED" then
			if byID[id] or Learned(id) then ns.Chars.RequestUpdate() end -- IsPlayerSpell sees raid ones now
			if not (C_TradeSkillUI and C_TradeSkillUI.IsTradeSkillReady and C_TradeSkillUI.IsTradeSkillReady()) then return end
		end
		if pending then return end -- the list fires many updates while it fills
		pending = true
		C_Timer.After(1, function() pending = false; Scan() end)
	end)
end
R.Scan = Scan -- tests

---------------------------------------------------------------------------
-- Guild index: who knows what (rebuilt when the tab refreshes)
---------------------------------------------------------------------------
-- crafters[id] = { names } (every recipe), lineOf[id] = profession, scanned[name][line] = true
-- when its raid recipes were read, full[name][line] = true when all its recipes were (2.16+),
-- withProf[line] = { names } (members with that profession, from any addon user),
-- counts[name] = raid recipes, countsAll[name] = all recipes
local function BuildIndex()
	local crafters, scanned, withProf, counts = {}, {}, {}, {}
	local full, countsAll, lineOf = {}, {}, {}
	for name, c in pairs(ns.g.chars) do
		if ns.roster[name] then
			for _, p in ipairs(c.profs or {}) do
				local line = R.LineOf(p)
				if line then withProf[line] = withProf[line] or {}; table.insert(withProf[line], name) end
			end
			local n, total, seen = 0, 0, {}
			for _, e in ipairs(c.rcp or {}) do
				if e[2] then scanned[name] = scanned[name] or {}; scanned[name][e[1]] = true end
				if e[3] == 0 then full[name] = full[name] or {}; full[name][e[1]] = true end
				local known = R.PROFESSIONS[e[1]] ~= nil
				for i = 3, #e do
					local id = e[i]
					if id ~= 0 and not seen[id] and (byID[id] or known) then
						seen[id] = true
						crafters[id] = crafters[id] or {}
						table.insert(crafters[id], name)
						lineOf[id] = byID[id] and byID[id].line or lineOf[id] or e[1]
						total = total + 1
						if byID[id] then n = n + 1 end
					end
				end
			end
			counts[name], countsAll[name] = n, total
		end
	end
	return { crafters = crafters, scanned = scanned, full = full, withProf = withProf, counts = counts,
		countsAll = countsAll, lineOf = lineOf }
end
R.BuildIndex = BuildIndex

local function ByName(a, b) return ns.Short(a) < ns.Short(b) end

-- Online first, then by name.
local function SortPeople(list)
	table.sort(list, function(a, b)
		local oa, ob = ns.roster[a] and ns.roster[a].online, ns.roster[b] and ns.roster[b].online
		if oa ~= ob then return oa and true or false end
		return ByName(a, b)
	end)
	return list
end

local function OnlineCount(list)
	local n = 0
	for _, name in ipairs(list or {}) do if ns.roster[name] and ns.roster[name].online then n = n + 1 end end
	return n
end

---------------------------------------------------------------------------
-- Page
---------------------------------------------------------------------------
-- view: "all" (every recipe known in the guild), "recipes" (raid catalogue) or "crafters".
local Profs = { view = "all", sort = { key = "name", asc = true } }
ns.Pages = ns.Pages or {}
ns.Pages.Profs = Profs

local RECIPE_COLS = {
	{ key = "name", label = L["Recipe"], width = 262 },
	{ key = "prof", label = L["Profession"], width = 100 },
	{ key = "who", label = L["Crafters"], width = 78, justify = "CENTER" },
}
local CRAFTER_COLS = {
	{ key = "name", label = NAME or "Name", width = 112 },
	{ key = "p1", label = L["Profession"], width = 118 },
	{ key = "p2", label = L["Profession"], width = 118 },
	{ key = "cook", label = L["Cook"], width = 46, justify = "CENTER" },
	{ key = "known", label = L["Recipes"], width = 46, justify = "CENTER" },
}

local function Primary(c, n)
	local i = 0
	for _, p in ipairs(c.profs or {}) do
		if p[5] then i = i + 1; if i == n then return p end end
	end
end
local function Secondary(c, line)
	for _, p in ipairs(c.profs or {}) do if R.LineOf(p) == line then return p end end
end
local function ProfCell(p)
	if not p then return "" end
	local line = R.LineOf(p)
	local icon = line and R.ProfIcon(line) or ((p[4] and p[4] ~= 0) and ("|T" .. p[4] .. ":14:14|t") or "")
	return ("%s %s %s"):format(icon, p[1], HIGHLIGHT_FONT_COLOR:WrapTextInColorCode(p[2]))
end

local CRAFTER_GETTERS = {
	name = function(d) return d.short end,
	p1 = function(d) local p = Primary(d.c, 1); return p and p[1] or "~" end,
	p2 = function(d) local p = Primary(d.c, 2); return p and p[1] or "~" end,
	cook = function(d) local p = Secondary(d.c, 185); return p and p[2] or -1 end,
	known = function(d) return d.known end,
}

local function ListPanel(page, cols, onSort, init)
	return W.ColumnList(page, cols, onSort, 20, init)
end

-- A magnifier that searches the auction house (Auctionator when installed) for an item or a list.
local searchFor = setmetatable({}, { __mode = "k" }) -- button -> item ID or list of item IDs
local function SearchButton(parent)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(14, 14)
	b:SetNormalTexture("Interface\\Common\\UI-Searchbox-Icon")
	b:SetHighlightTexture("Interface\\Common\\UI-Searchbox-Icon", "ADD")
	b:SetScript("OnClick", function(self) if searchFor[self] then ns.AH.Search(searchFor[self]) end end)
	b:SetScript("OnLeave", GameTooltip_Hide)
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		local items = searchFor[self]
		local many = type(items) == "table" and #items > 1
		if ns.AH.Auctionator() then
			GameTooltip:SetText(many and L["Search all materials with Auctionator"] or L["Search the auction house with Auctionator"], 1, 1, 1)
		else
			GameTooltip:SetText(L["Search the auction house"], 1, 1, 1)
		end
		GameTooltip:Show()
	end)
	b:Hide()
	return b
end

-- Shows the magnifier for `items` (an item ID or a list) while the auction house is open.
local function ShowSearch(b, items)
	searchFor[b] = items
	local show = items ~= nil and ns.AH.IsOpen()
	if show and type(items) == "table" and #items > 1 and not ns.AH.Auctionator() then show = false end
	b:SetShown(show)
	return show
end

-- Price lines under an item tooltip.
local function AddPriceLines(item)
	local price, from = ns.AH.TooltipLines(item)
	if price then
		GameTooltip:AddLine(price, 1, 1, 1)
		GameTooltip:AddLine(from, 0.6, 0.6, 0.6, true)
	end
end

function Profs:Build(page)
	self.page = page
	local saved = ns.db and ns.db.profsView
	if saved == "all" or saved == "recipes" or saved == "crafters" then self.view = saved end

	local view = W.Dropdown(page, 120)
	view:SetPoint("TOPLEFT", 8, -30)
	view:SetupMenu(function(_, root)
		local function Is(v) return self.view == v end
		local function Set(v)
			self.view, self.selected = v, nil
			if v == "all" and self.learn == "nobody" then self.learn = nil end
			if ns.db then ns.db.profsView = v end
			self:Refresh()
		end
		root:CreateRadio(L["All recipes"], Is, Set, "all")
		root:CreateRadio(L["Raid recipes"], Is, Set, "recipes")
		root:CreateRadio(L["Crafters"], Is, Set, "crafters")
	end)

	local search = CreateFrame("EditBox", nil, page, "SearchBoxTemplate")
	search:SetSize(100, 20)
	search:SetPoint("LEFT", view, "RIGHT", 10, 0)
	search:HookScript("OnTextChanged", function() self:Refresh() end)
	self.search = search

	local prof = W.Dropdown(page, 120)
	prof:SetPoint("LEFT", search, "RIGHT", 8, 0)
	prof:SetupMenu(function(_, root)
		local function Is(v) return self.line == v end
		local function Set(v) self.line = v; self:Refresh() end
		root:CreateRadio(L["All professions"], Is, Set, nil)
		local lines = {}
		for line in pairs(R.PROFESSIONS) do lines[#lines + 1] = line end
		table.sort(lines, function(a, b) return R.ProfName(a) < R.ProfName(b) end)
		for _, line in ipairs(lines) do root:CreateRadio(R.ProfIcon(line) .. " " .. R.ProfName(line), Is, Set, line) end
	end)

	self.profDropdown = prof

	local cat = W.Dropdown(page, 125)
	cat:SetPoint("LEFT", prof, "RIGHT", 8, 0)
	cat:SetupMenu(function(_, root)
		local function Is(v) return self.cat == v end
		local function Set(v) self.cat = v; self:Refresh() end
		root:CreateRadio(L["All categories"], Is, Set, nil)
		for _, c in ipairs(R.CATEGORIES) do root:CreateRadio(c.label, Is, Set, c.key) end
	end)
	self.catDropdown = cat

	-- Learned / missing: by this character, or by nobody in the guild.
	local learn = W.Dropdown(page, 125)
	learn:SetPoint("LEFT", cat, "RIGHT", 8, 0)
	learn:SetupMenu(function(_, root)
		local function Is(v) return self.learn == v end
		local function Set(v) self.learn = v; self:Refresh() end
		root:CreateRadio(L["Learned and missing"], Is, Set, nil)
		root:CreateRadio(L["Learned by me"], Is, Set, "mine")
		root:CreateRadio(L["Missing for me"], Is, Set, "missing")
		-- Every recipe in the "all" view is known by someone.
		if self.view ~= "all" then root:CreateRadio(L["Nobody in the guild"], Is, Set, "nobody") end
		-- One guild character's recipes: everyone who has shared recipes.
		local who = root:CreateButton(L["Learned by ..."])
		local index = self.index or R.BuildIndex()
		local counts = self.view == "all" and index.countsAll or index.counts
		local learners = {}
		for name, n in pairs(counts) do if n > 0 and ns.roster[name] then learners[#learners + 1] = name end end
		table.sort(learners, ByName)
		local function IsWho(v) return self.learn == "who" and self.learnWho == v end
		local function SetWho(v) self.learn, self.learnWho = "who", v; self:Refresh() end
		for _, name in ipairs(learners) do
			who:CreateRadio(("%s (%d)"):format(ns.ColoredName(name, true), counts[name]), IsWho, SetWho, name)
		end
		if #learners == 0 then who:CreateTitle(L["Nobody has shared recipes yet."]) end
	end)
	self.learnDropdown = learn

	self.knownOnly = W.Checkbox(page, L["Craftable only"], function(cb)
		self.onlyKnown = cb:GetChecked()
		self:Refresh()
	end)
	self.knownOnly:SetPoint("LEFT", learn, "RIGHT", 6, 0)

	self.recipeList = ListPanel(page, RECIPE_COLS, nil, function(row, data) self:InitRecipeRow(row, data) end)
	self.crafterList = ListPanel(page, CRAFTER_COLS, function(key) W.ToggleSort(self.sort, key); self:Refresh() end,
		function(row, data) self:InitCrafterRow(row, data) end)

	self.hint = W.Label(page, L["Recipes are read when a member opens their profession window with the addon installed."], "GameFontDisableSmall")
	self.hint:SetPoint("BOTTOMLEFT", 10, 8)

	-- Detail
	local d = W.DetailInset(page, self.recipeList)
	self.detail = d
	d.empty = W.Label(d, "", "GameFontDisable", "CENTER")
	d.empty:SetPoint("CENTER")
	d.empty:SetWidth(260)
	d.head = CreateFrame("Frame", nil, d)
	d.head:SetPoint("TOPLEFT", 10, -10)
	d.head:SetPoint("TOPRIGHT", -10, -10)
	d.head:SetHeight(44)
	d.head:EnableMouse(true)
	d.head:SetScript("OnLeave", GameTooltip_Hide)
	d.head:SetScript("OnMouseUp", function()
		local r = R.Get(self.selected)
		if r then ns.LinkClick(r.item, r.id) end
	end)
	d.icon = d.head:CreateTexture(nil, "ARTWORK")
	d.icon:SetSize(36, 36)
	d.icon:SetPoint("TOPLEFT")
	d.title = W.Label(d.head, "", "GameFontNormalLarge")
	d.title:SetPoint("TOPLEFT", d.icon, "TOPRIGHT", 8, -1)
	d.title:SetPoint("RIGHT", -20, 0)
	d.title:SetWordWrap(false)
	d.search = SearchButton(d.head)
	d.search:SetPoint("TOPRIGHT", 0, -2)
	d.sub = W.Label(d.head, "", "GameFontHighlightSmall")
	d.sub:SetPoint("TOPLEFT", d.title, "BOTTOMLEFT", 0, -4)
	d.sub:SetPoint("RIGHT")
	d.box = W.ScrollList(d, 18, function(row, data) self:InitDetailRow(row, data) end)
	d.box:SetPoint("TOPLEFT", 8, -60)
	d.box:SetPoint("BOTTOMRIGHT", -26, 8)
end

---------------------------------------------------------------------------
-- Rows
---------------------------------------------------------------------------
local function HeaderRow(row, text)
	row.Stripe:Hide()
	row.Selected:Hide()
	row:SetScript("OnClick", nil)
	row:SetScript("OnEnter", nil)
	return text
end

-- Category headers open and close like the stock trade skill list (+/- buttons).
local PLUS = "|TInterface\\Buttons\\UI-PlusButton-Up:14:14|t "
local MINUS = "|TInterface\\Buttons\\UI-MinusButton-Up:14:14|t "

-- Closed categories, kept between sessions: StarhallDB.profsCollapsed[key] = true.
function Profs:Collapsed()
	ns.db.profsCollapsed = ns.db.profsCollapsed or {}
	return ns.db.profsCollapsed
end

function Profs:ToggleCategory(key, every)
	local closed = self:Collapsed()
	local close = not closed[key]
	if every then -- shift-click: every category follows this one
		if self.view == "all" then
			for line in pairs(R.PROFESSIONS) do closed["L" .. line] = close or nil end
		else
			for _, c in ipairs(R.CATEGORIES) do closed[c.key] = close or nil end
		end
	else
		closed[key] = close or nil
	end
	self:Refresh()
end

function Profs:InitRecipeRow(row, data)
	if not row.fields then row.fields = W.RowColumns(row, RECIPE_COLS) end
	local f = row.fields
	if data.header then
		local text = (data.collapsed and PLUS or MINUS) .. HeaderRow(row, data.header)
		f.name:SetText(NORMAL_FONT_COLOR:WrapTextInColorCode(text))
		f.prof:SetText("")
		f.who:SetText("")
		row:SetScript("OnClick", function() self:ToggleCategory(data.cat, IsShiftKeyDown()) end)
		row:SetScript("OnEnter", function(r)
			GameTooltip:SetOwner(r, "ANCHOR_RIGHT")
			GameTooltip:SetText(data.collapsed and L["Click to open"] or L["Click to close"], 1, 1, 1)
			GameTooltip:AddLine(L["Shift-click to open or close all categories."], nil, nil, nil, true)
			GameTooltip:Show()
		end)
		row:SetScript("OnLeave", GameTooltip_Hide)
		return
	end
	local r = data.r
	f.name:SetText(R.Colored(r))
	f.prof:SetText(R.ProfIcon(r.line) .. " " .. R.ProfName(r.line))
	local n, online = #(data.crafters or {}), OnlineCount(data.crafters)
	if n == 0 then
		f.who:SetText(GRAY_FONT_COLOR:WrapTextInColorCode(NONE or "None"))
	elseif online > 0 then
		f.who:SetText(("%d  %s"):format(n, GREEN_FONT_COLOR:WrapTextInColorCode("(" .. online .. ")")))
	else
		f.who:SetText(n)
	end
	row.Stripe:SetShown(data.idx % 2 == 0)
	row.Selected:SetShown(self.selected == r.id)
	row:SetScript("OnEnter", nil)
	row:SetScript("OnClick", function()
		if ns.LinkClick(r.item, r.id) then return end
		self.selected = r.id; self:Refresh()
	end)
end

function Profs:InitCrafterRow(row, data)
	if not row.fields then row.fields = W.RowColumns(row, CRAFTER_COLS) end
	local f, c = row.fields, data.c
	f.name:SetText(ns.ColoredName(data.name, true))
	f.p1:SetText(ProfCell(Primary(c, 1)))
	f.p2:SetText(ProfCell(Primary(c, 2)))
	local cook = Secondary(c, 185)
	f.cook:SetText(cook and cook[2] or "")
	f.known:SetText(data.known > 0 and data.known or "")
	row.Stripe:SetShown(data.idx % 2 == 0)
	row.Selected:SetShown(self.selected == data.name)
	row:SetScript("OnEnter", nil)
	row:SetScript("OnClick", function() self.selected = data.name; self:Refresh() end)
end

local function RecipeTooltip(owner, r)
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	if r.item then GameTooltip:SetItemByID(r.item) else GameTooltip:SetSpellByID(r.id) end
	GameTooltip:Show()
end

function Profs:InitDetailRow(row, data)
	if not row.text then
		row.search = SearchButton(row)
		row.search:SetPoint("RIGHT", -4, 0)
		row.price = W.Label(row, "", "GameFontHighlightSmall", "RIGHT")
		row.price:SetWordWrap(false)
		row.text = W.Label(row, "", "GameFontHighlightSmall")
		row.text:SetPoint("LEFT", 6, 0)
		row.text:SetPoint("RIGHT", row.price, "LEFT", -6, 0)
		row.text:SetWordWrap(false)
	end
	row.Selected:Hide()
	row:SetScript("OnClick", nil)
	row:SetScript("OnLeave", GameTooltip_Hide)
	local searching = ShowSearch(row.search, data.search)
	row.price:SetPoint("RIGHT", row, "RIGHT", searching and -22 or -6, 0)
	row.price:SetText(data.price or "")
	if data.header then
		row.Stripe:Hide()
		row.text:SetFontObject(GameFontNormal)
		row.text:SetText(data.header)
		row:SetScript("OnEnter", data.tip and function(r)
			GameTooltip:SetOwner(r, "ANCHOR_RIGHT")
			GameTooltip:SetText(data.tip[1], 1, 1, 1)
			for i = 2, #data.tip do GameTooltip:AddLine(data.tip[i], nil, nil, nil, true) end
			GameTooltip:Show()
		end or nil)
		return
	end
	row.text:SetFontObject(GameFontHighlightSmall)
	row.text:SetText(data.text)
	row.Stripe:SetShown(data.idx % 2 == 0)
	if data.request and ns.Trade then
		-- A crafter under a recipe: click to ask them to craft it (Trade tab).
		row:SetScript("OnClick", function() ns.Trade:StartRequest(data.request, data.spell) end)
		row:SetScript("OnEnter", function(r)
			GameTooltip:SetOwner(r, "ANCHOR_RIGHT")
			GameTooltip:SetText(ns.ColoredName(data.request), 1, 1, 1)
			GameTooltip:AddLine(L["Click to ask them to craft it."], nil, nil, nil, true)
			GameTooltip:Show()
		end)
	elseif data.item then
		row:SetScript("OnClick", function()
			if ns.LinkClick(data.item) then return end
			-- A material: click to post it as wanted on the trade board.
			if data.want and ns.Trade then ns.Trade:StartPost("want", data.item, data.want) end
		end)
		row:SetScript("OnEnter", function(r)
			GameTooltip:SetOwner(r, "ANCHOR_RIGHT")
			GameTooltip:SetItemByID(data.item)
			AddPriceLines(data.item)
			if data.want and ns.Trade then GameTooltip:AddLine(L["Click to post it as wanted on the trade board."], 0.2, 1, 0.2, true) end
			GameTooltip:Show()
		end)
	elseif data.tip then
		row:SetScript("OnEnter", function(r)
			GameTooltip:SetOwner(r, "ANCHOR_RIGHT")
			GameTooltip:SetText(data.tip[1], 1, 1, 1)
			for i = 2, #data.tip do GameTooltip:AddLine(data.tip[i], nil, nil, nil, true) end
			GameTooltip:Show()
		end)
	else
		row:SetScript("OnEnter", data.r and function(r) RecipeTooltip(r, data.r) end or nil)
		if data.r then row:SetScript("OnClick", function() ns.LinkClick(data.r.item, data.r.id) end) end
	end
end

---------------------------------------------------------------------------
-- Refresh
---------------------------------------------------------------------------
local function Matches(text, search) return search == "" or text:lower():find(search, 1, true) ~= nil end

-- Learned / missing filter. "Missing for me" only counts professions this character has.
function Profs:LearnFilter(index)
	if not self.learn then return function() return true end end
	if self.learn == "who" then
		local who = self.learnWho
		return function(_, crafters)
			for _, n in ipairs(crafters or {}) do if n == who then return true end end
			return false
		end
	end
	local me = ns.Me()
	local myLines = {}
	local c = ns.g.chars[me]
	for _, p in ipairs(c and c.profs or {}) do
		local line = R.LineOf(p)
		if line then myLines[line] = true end
	end
	return function(r, crafters)
		local mine = false
		for _, n in ipairs(crafters or {}) do if n == me then mine = true break end end
		if not mine and r.line and myLines[r.line] and ns.KnowsSpell(r.id) then mine = true end
		if self.learn == "mine" then return mine end
		if self.learn == "missing" then return not mine and myLines[r.line] == true end
		return not crafters -- "nobody"
	end
end

function Profs:RecipeRows(index, search)
	local rows = {}
	local learnOK = self:LearnFilter(index)
	for _, cat in ipairs(R.CATEGORIES) do
		if not self.cat or self.cat == cat.key then
			local group = {}
			for _, r in ipairs(all) do
				local crafters = index.crafters[r.id]
				if r.cat == cat.key and (not self.line or self.line == r.line) and Matches(R.Name(r), search)
					and (not self.onlyKnown or crafters) and learnOK(r, crafters) then
					group[#group + 1] = { r = r, crafters = crafters }
				end
			end
			if #group > 0 then
				table.sort(group, function(a, b)
					if a.r.line ~= b.r.line then return R.ProfName(a.r.line) < R.ProfName(b.r.line) end
					return R.Name(a.r) < R.Name(b.r)
				end)
				-- A closed category keeps its header (with what the filters matched) and hides its recipes.
				local collapsed = self:Collapsed()[cat.key] == true
				rows[#rows + 1] = { header = ("%s (%d)"):format(cat.label, #group), cat = cat.key, collapsed = collapsed }
				if not collapsed then
					for _, g in ipairs(group) do rows[#rows + 1] = g end
				end
			end
		end
	end
	return rows
end

-- Every recipe a guild character knows, by profession (headers open and close like categories).
function Profs:AllRows(index, search)
	local learnOK = self:LearnFilter(index)
	local groups, lines = {}, {}
	for id, crafters in pairs(index.crafters) do
		local line = index.lineOf[id]
		local r = line and (not self.line or self.line == line) and R.Get(id, line)
		if r and Matches(R.Name(r), search) and learnOK(r, crafters) then
			if not groups[line] then groups[line] = {}; lines[#lines + 1] = line end
			table.insert(groups[line], { r = r, crafters = crafters })
		end
	end
	table.sort(lines, function(a, b) return R.ProfName(a) < R.ProfName(b) end)
	local rows, closed = {}, self:Collapsed()
	for _, line in ipairs(lines) do
		local group, key = groups[line], "L" .. line
		table.sort(group, function(a, b)
			local na, nb = R.Name(a.r), R.Name(b.r)
			if na ~= nb then return na < nb end
			return a.r.id < b.r.id
		end)
		local collapsed = closed[key] == true
		rows[#rows + 1] = { header = ("%s %s (%d)"):format(R.ProfIcon(line), R.ProfName(line), #group), cat = key, collapsed = collapsed }
		if not collapsed then
			for _, g in ipairs(group) do rows[#rows + 1] = g end
		end
	end
	return rows
end

function Profs:CrafterRows(index, search)
	local rows = {}
	for name, c in pairs(ns.g.chars) do
		local short = ns.Short(name)
		if ns.roster[name] and #(c.profs or {}) > 0 and Matches(short, search) then
			local ok = not self.line
			for _, p in ipairs(c.profs) do if R.LineOf(p) == self.line then ok = true end end
			if ok then rows[#rows + 1] = { name = name, short = short, c = c, known = index.countsAll[name] or 0 } end
		end
	end
	table.sort(rows, W.Sorter(self.sort, CRAFTER_GETTERS))
	return rows
end

function Profs:Refresh()
	if not (self.page and ns.g) then return end
	local index = BuildIndex()
	self.index = index
	local search = (self.search:GetText() or ""):lower()
	local recipes, raid = self.view ~= "crafters", self.view == "recipes"
	self.recipeList:SetShown(recipes)
	self.crafterList:SetShown(not recipes)
	self.catDropdown:SetShown(raid)
	self.learnDropdown:SetShown(recipes)
	self.knownOnly:SetShown(raid)
	-- Without the category menu the learned menu moves up next to the profession menu.
	self.learnDropdown:ClearAllPoints()
	self.learnDropdown:SetPoint("LEFT", raid and self.catDropdown or self.profDropdown, "RIGHT", 8, 0)
	local rows
	if raid then rows = self:RecipeRows(index, search)
	elseif recipes then rows = self:AllRows(index, search)
	else rows = self:CrafterRows(index, search) end
	for i, r in ipairs(rows) do r.idx = i end
	;(recipes and self.recipeList or self.crafterList).box:SetList(rows)
	if recipes then self:ShowRecipe(index) else self:ShowCrafter(index) end
end

---------------------------------------------------------------------------
-- Where a recipe is learned (RecipeSources.lua, generated from ForeverDB).
---------------------------------------------------------------------------
local function Pct(chance)
	if type(chance) ~= "number" or chance <= 0 then return nil end
	local p = chance / 100
	return p < 1 and ("%.1f%%"):format(p) or ("%d%%"):format(math.floor(p + 0.5))
end

local function FactionText(f)
	if f == "A" then return PLAYER_FACTION_COLOR_ALLIANCE and PLAYER_FACTION_COLOR_ALLIANCE:WrapTextInColorCode(FACTION_ALLIANCE or "Alliance") or (FACTION_ALLIANCE or "Alliance") end
	if f == "H" then return PLAYER_FACTION_COLOR_HORDE and PLAYER_FACTION_COLOR_HORDE:WrapTextInColorCode(FACTION_HORDE or "Horde") or (FACTION_HORDE or "Horde") end
end

local function Gray(s) return GRAY_FONT_COLOR:WrapTextInColorCode(s) end
local QUEST_DONE_ICON = "|TInterface\\RaidFrame\\ReadyCheck-Ready:14:14|t"
local QUEST_OPEN_ICON = "|TInterface\\RaidFrame\\ReadyCheck-NotReady:14:14|t"

-- One detail row per source: a short line, the details in its tooltip.
local function QuestTitle(q) return ns.FDB.QuestName(q) or (L["Quest "] .. q) end

-- A quest chain leading to a source quest: the line under the quest (where the chain starts, or
-- the step the player is on) and the tooltip lines (every step, like an attunement's progress).
local function ChainRows(ci, lines)
	lines[#lines + 1] = " "
	lines[#lines + 1] = L["Your progress:"]
	for i, q in ipairs(ci.chain) do
		local done = ns.QuestDone(q)
		local text = ("%s %d. %s"):format(done and QUEST_DONE_ICON or QUEST_OPEN_ICON, i, QuestTitle(q))
		lines[#lines + 1] = done and Gray(text) or HIGHLIGHT_FONT_COLOR:WrapTextInColorCode(text)
	end
	local count = Gray(("  %d/%d"):format(ci.done, #ci.chain))
	local step, text = ci.step, nil
	if step then
		local title = (type(step[2]) == "string" and step[2] ~= "") and step[2] or QuestTitle(step[1])
		text = L["Now: "] .. title .. count
		if step[4] then
			lines[#lines + 1] = GREEN_FONT_COLOR:WrapTextInColorCode(L["Now: "] .. title .. " - " .. L["ready to turn in"])
		elseif step[3] ~= "" then
			lines[#lines + 1] = L["Now: "] .. title .. " - " .. step[3]
		end
	elseif ci.done == 0 then
		local giver = ns.FDB.QuestGiver(ci.chain[1])
		text = (L["Starts with: %s"]):format(QuestTitle(ci.chain[1])) .. (giver and Gray("  " .. (L["Given by %s"]):format(giver)) or "")
	elseif ci.next then
		text = (L["Next: %s"]):format(QuestTitle(ci.chain[ci.next])) .. count
	end
	return text and { text = "      " .. text, tip = lines } or nil
end

-- One source: its row, and for a quest that ends a chain a second row with the chain.
local function SourceRow(e)
	local kind = e[1]
	local label, name, extra, tip, chain
	if kind == "v" or kind == "t" then
		label = kind == "v" and L["Vendor: %s"] or L["Trainer: %s"]
		name = e[2]
		local bits = {}
		if e[4] then bits[#bits + 1] = e[4] end
		if FactionText(e[5]) then bits[#bits + 1] = FactionText(e[5]) end
		if e[6] then bits[#bits + 1] = L["limited stock"] end
		extra = table.concat(bits, ", ")
		tip = { e[2], e[3] and ("<" .. e[3] .. ">") or nil, e[4], FactionText(e[5]), e[6] and L["Limited stock: the vendor sells one and restocks it after a while."] or nil }
	elseif kind == "d" or kind == "o" then
		label = kind == "d" and L["Drop: %s"] or L["Found in: %s"]
		name = e[2]
		local bits = {}
		if e[3] then bits[#bits + 1] = e[3] end
		bits[#bits + 1] = Pct(e[4]) or L["rate unknown"]
		extra = table.concat(bits, ", ")
	elseif kind == "c" then
		label, name, extra = L["Inside: %s"], e[2], Pct(e[3]) or L["rate unknown"]
	elseif kind == "q" then
		label, name = L["Quest: %s"], e[2]
		local bits = {}
		if e[3] and e[3] > 0 then bits[#bits + 1] = (L["level %d"]):format(e[3]) end
		if e[5] then bits[#bits + 1] = e[5] end
		if FactionText(e[6]) then bits[#bits + 1] = FactionText(e[6]) end
		extra = table.concat(bits, ", ")
		tip = { e[2], e[4] and (L["Given by %s"]):format(e[4]) or nil, e[5], FactionText(e[6]) }
		-- Already done on this character (the game only knows the player's own quests).
		if e[7] and ns.QuestDone and ns.QuestDone(e[7]) then
			label = QUEST_DONE_ICON .. " " .. label
			extra = GREEN_FONT_COLOR:WrapTextInColorCode(L["Completed"]) .. (extra ~= "" and ("  " .. extra) or "")
			tip[6] = GREEN_FONT_COLOR:WrapTextInColorCode(L["You completed this quest on this character."])
		elseif e[7] and ns.FDB then
			chain = ns.FDB.ChainInfo(e[7])
		end
	elseif kind == "r" then
		local r = byID[e[2]]
		if not r then return nil end
		return { text = (L["Crafted: %s"]):format(R.Colored(r)) .. Gray(("  %s %d"):format(R.ProfName(r.line), r.learn)), r = r }
	elseif kind == "w" then
		return { text = (L["World drop from level %d"]):format(e[2]) }
	elseif kind == "more" then
		return { text = Gray((L["...and %d more"]):format(e[2])) }
	else
		return nil
	end
	local text = label:format(name) .. (extra and extra ~= "" and Gray("  " .. extra) or "")
	local lines = {}
	for i = 1, 6 do if tip and tip[i] then lines[#lines + 1] = tip[i] end end
	local sub = chain and ChainRows(chain, lines) or nil
	return { text = text, tip = tip and lines or nil }, sub
end
ns.SourceRow = SourceRow

local function AddSourceRows(rows, spell)
	local list = ns.RECIPE_SOURCES and ns.RECIPE_SOURCES[spell]
	if not list and not byID[spell] then return end -- outside the catalogue: no source data
	rows[#rows + 1] = { header = L["Where to get the recipe"] }
	local found = false
	for _, e in ipairs(list or {}) do
		if e[1] == "i" then
			local item = tonumber(e[2])
			local name = ns.ItemName(item) or Gray("...") -- redrawn when loaded
			rows[#rows + 1] = { text = (L["Recipe: %s"]):format(name), item = item }
		else
			local row, sub = SourceRow(e)
			if row then rows[#rows + 1] = row; found = true end
			if sub then rows[#rows + 1] = sub end
		end
	end
	if not found then
		rows[#rows + 1] = { text = Gray(list and list[1] and L["Source not in ForeverDB yet. Try the Auction House."]
			or L["Not in ForeverDB yet."]) }
	end
end

local function SetHead(d, show)
	d.head:SetShown(show)
	d.box:SetShown(show)
	d.empty:SetShown(not show)
end

-- Item a recipe outside the catalogue makes: from the game, else ForeverDB (looked up once).
local function CraftedItem(r)
	if r.item or r.cat or r.looked then return r.item end
	if InCombatLockdown() then return nil end
	r.looked = true
	local T = C_TradeSkillUI
	if T and T.GetRecipeSchematic then
		local ok, s = pcall(T.GetRecipeSchematic, r.id, false)
		local item = ok and type(s) == "table" and s.outputItemID
		if Readable(item) and type(item) == "number" and item > 0 then r.item = item end
	end
	if not r.item and ns.FDB and ns.FDB.CraftedItem then r.item = ns.FDB.CraftedItem(r.id) end
	return r.item
end

function Profs:ShowRecipe(index)
	local d, r = self.detail, R.Get(self.selected, (index.lineOf or {})[self.selected])
	SetHead(d, r ~= nil)
	if not r then
		d.empty:SetText(L["Select a recipe to see who can craft it."])
		return
	end
	CraftedItem(r)
	local icon = r.item and C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(r.item)
	if not icon and C_Spell and C_Spell.GetSpellTexture then icon = C_Spell.GetSpellTexture(r.id) end
	d.icon:SetTexture(icon or 134400)
	d.title:SetText(R.Colored(r))
	local sub = ("%s %s"):format(R.ProfIcon(r.line), R.ProfName(r.line))
	if r.learn then sub = sub .. " " .. r.learn end
	if r.cat then sub = sub .. "  ·  " .. CAT_LABEL[r.cat] end
	local own = r.item and ns.AH.Price(r.item)
	if own then sub = sub .. "  ·  " .. (L["Auction: %s"]):format(ns.AH.Money(own)) end
	d.sub:SetText(sub)
	ShowSearch(d.search, r.item)
	d.head:SetScript("OnEnter", function(h) RecipeTooltip(h, r); if r.item then AddPriceLines(r.item); GameTooltip:Show() end end)

	local rows, crafters = {}, SortPeople({ unpack(index.crafters[r.id] or {}) })
	-- Materials, from the game by recipe ID (names in the client's language).
	local mats = R.Reagents(r.id)
	if mats then
		local head = { header = L["Materials"] }
		rows[#rows + 1] = head
		local total, missing, all = 0, {}, {}
		for _, m in ipairs(mats) do
			local name = ns.ItemName(m[1]) or GRAY_FONT_COLOR:WrapTextInColorCode("...") -- redrawn when loaded
			local matIcon = C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(m[1]) or 134400
			local have = C_Item and C_Item.GetItemCount and C_Item.GetItemCount(m[1], true) or 0
			local count = have >= m[2] and GREEN_FONT_COLOR:WrapTextInColorCode(("%d/%d"):format(have, m[2]))
				or ("%d/%d"):format(have, m[2])
			local unit = ns.AH.Price(m[1])
			if unit then total = total + unit * m[2] else missing[#missing + 1] = ns.ItemName(m[1]) or ("#" .. m[1]) end
			all[#all + 1] = m[1]
			rows[#rows + 1] = { text = ("|T%s:14:14|t %s  %s"):format(matIcon, name, count), item = m[1],
				want = math.max(1, m[2] - have), search = m[1], price = unit and ns.AH.Money(unit * m[2]) or nil }
		end
		-- The header: what all the materials cost at the auction house, and a search for all of them.
		head.search = #all > 0 and all or nil
		if total > 0 then
			head.price = ns.AH.Money(total)
			head.tip = { L["Auction price of the materials"] }
			if #missing > 0 then head.tip[2] = (L["No auction price yet for: %s"]):format(table.concat(missing, ", ")) end
			head.tip[#head.tip + 1] = L["Prices come from Auctionator, or from your own auction house searches."]
		end
	end
	AddSourceRows(rows, r.id)
	rows[#rows + 1] = { header = (L["Can craft (%d)"]):format(#crafters) }
	if #crafters == 0 then rows[#rows + 1] = { text = GRAY_FONT_COLOR:WrapTextInColorCode(L["Nobody in the guild yet."]) } end
	local me = ns.Me()
	for _, name in ipairs(crafters) do
		local online = ns.roster[name].online
		rows[#rows + 1] = { text = ns.ColoredName(name, true) .. (online and "" or GRAY_FONT_COLOR:WrapTextInColorCode(L["  (offline)"])),
			request = name ~= me and name or nil, spell = r.id }
	end
	-- Members with this profession whose recipes haven't been read yet (all of them for a
	-- recipe outside the catalogue, the raid ones for a catalogue recipe).
	local unknown, known = {}, {}
	local read = r.cat and index.scanned or index.full or {}
	for _, name in ipairs(crafters) do known[name] = true end
	for _, name in ipairs(index.withProf[r.line] or {}) do
		if not known[name] and not (read[name] and read[name][r.line]) then unknown[#unknown + 1] = name end
	end
	if #unknown > 0 then
		rows[#rows + 1] = { header = (L["Not checked yet (%d)"]):format(#unknown) }
		for _, name in ipairs(SortPeople(unknown)) do
			rows[#rows + 1] = { text = ns.ColoredName(name, true) .. GRAY_FONT_COLOR:WrapTextInColorCode(L["  must open "] .. R.ProfName(r.line)) }
		end
	end
	for i, row in ipairs(rows) do row.idx = i end
	d.box:SetList(rows)
end

function Profs:ShowCrafter(index)
	local d, name = self.detail, self.selected
	local c = name and ns.roster[name] and ns.GetChar(name)
	SetHead(d, c ~= nil)
	if not c then
		d.empty:SetText(L["Select a character to see their recipes."])
		return
	end
	d.icon:SetTexture((Primary(c, 1) and Primary(c, 1)[4] ~= 0 and Primary(c, 1)[4]) or 134400)
	d.title:SetText(ns.ColoredName(name))
	local profs = {}
	for _, p in ipairs(c.profs or {}) do profs[#profs + 1] = ("%s %d"):format(p[1], p[2]) end
	d.sub:SetText(table.concat(profs, ", "))
	d.head:SetScript("OnEnter", nil)

	local mine, fullLines, byProf, profLines = {}, {}, {}, {}
	for _, e in ipairs(c.rcp or {}) do
		local line = e[1]
		if e[3] == 0 then fullLines[line] = true end
		for i = 3, #e do
			local id = e[i]
			if byID[id] then mine[#mine + 1] = byID[id] end
			-- Fully read professions: every recipe (raid ones too, so each list is complete).
			local r = id ~= 0 and fullLines[line] and R.PROFESSIONS[line] and R.Get(id, line)
			if r then
				if not byProf[line] then byProf[line] = {}; profLines[#profLines + 1] = line end
				table.insert(byProf[line], r)
			end
		end
	end
	table.sort(mine, function(a, b)
		if a.cat ~= b.cat then return CAT_ORDER[a.cat] < CAT_ORDER[b.cat] end
		return R.Name(a) < R.Name(b)
	end)
	local rows, cat = {}, nil
	for _, r in ipairs(mine) do
		if r.cat ~= cat then
			cat = r.cat
			rows[#rows + 1] = { header = CAT_LABEL[cat] }
		end
		rows[#rows + 1] = { text = R.ProfIcon(r.line) .. " " .. R.Colored(r), r = r }
	end
	if #mine == 0 then rows[#rows + 1] = { text = GRAY_FONT_COLOR:WrapTextInColorCode(L["No raid recipes known."]) } end
	table.sort(profLines, function(a, b) return R.ProfName(a) < R.ProfName(b) end)
	for _, line in ipairs(profLines) do
		local list = byProf[line]
		table.sort(list, function(a, b) return R.Name(a) < R.Name(b) end)
		rows[#rows + 1] = { header = ("%s %s (%d)"):format(R.ProfIcon(line), R.ProfName(line), #list) }
		for _, r in ipairs(list) do rows[#rows + 1] = { text = R.Colored(r), r = r } end
	end
	for _, p in ipairs(c.profs or {}) do
		local line = R.LineOf(p)
		if line and R.PROFESSIONS[line] and not fullLines[line] then
			rows[#rows + 1] = { text = GRAY_FONT_COLOR:WrapTextInColorCode(p[1] .. L[": not checked yet (open the profession window)."]) }
		end
	end
	for i, row in ipairs(rows) do row.idx = i end
	d.box:SetList(rows)
end
