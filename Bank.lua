local _, ns = ...
local W = ns.W
local L = ns.L

-- Bank tab: the guild's bank characters (role "Bank" on the Roster tab), with who owns
-- each one, so members know whom to ask. Online or not, they are always listed.
local Bank = { sort = { key = "name", asc = true } }
ns.Pages = ns.Pages or {}
ns.Pages.Bank = Bank

local EMPTY = {}
local COLS = {
	{ key = "name", label = NAME or "Name", width = 120 },
	{ key = "level", label = LEVEL_ABBR or "Lvl", width = 34, justify = "CENTER" },
	{ key = "owner", label = L["Owner"], width = 112 },
	{ key = "zone", label = L["Location"], width = 104 },
	{ key = "note", label = LABEL_NOTE or "Note", width = 90 },
}
local GETTERS = {
	name = function(d) return d.short end,
	level = function(d) return d.info.level or 0 end,
	owner = function(d) return (d.rec.main or ""):lower() end,
	zone = function(d) return (d.info.online and "0" or "1") .. (d.info.zone or ""):lower() end,
	note = function(d) return (d.rec.note or ""):lower() end,
}

-- The owner's roster key, from the "Main character" field.
local function OwnerOf(rec)
	local main = rec.main or ""
	if main == "" then return nil end
	local full = ns.FullName(main)
	if full and ns.roster[full] then return full end
	for name in pairs(ns.roster) do
		if ns.Short(name):lower() == main:lower() then return name end
	end
end

-- Members whose role is Bank, still in the guild.
function Bank.List()
	local out = {}
	if not ns.g then return out end
	for name, rec in pairs(ns.g.members) do
		local info = rec.role == ns.BANK and ns.roster[name]
		if info then out[#out + 1] = { name = name, short = ns.Short(name), info = info, rec = rec } end
	end
	return out
end

---------------------------------------------------------------------------
-- Build
---------------------------------------------------------------------------
function Bank:Build(page)
	self.page = page

	local search = CreateFrame("EditBox", nil, page, "SearchBoxTemplate")
	search:SetSize(160, 20)
	search:SetPoint("TOPLEFT", 12, -32)
	search:HookScript("OnTextChanged", function() self:Refresh() end)
	self.search = search

	local list = W.ColumnList(page, COLS, function(key) W.ToggleSort(self.sort, key); self:Refresh() end,
		20, function(row, data) self:InitRow(row, data) end)
	self.box = list.box

	self.none = W.Label(list, L["No bank characters yet. Set a character's role to Bank on the Roster tab."], "GameFontDisable", "CENTER")
	self.none:SetPoint("LEFT", 20, 0)
	self.none:SetPoint("RIGHT", -20, 0)
	self.none:SetWordWrap(true)

	self.count = W.Label(page, "", "GameFontHighlightSmall", "RIGHT")
	self.count:SetPoint("RIGHT", list, "TOPRIGHT", -4, 40)

	self:BuildDetail(page, list)
end

function Bank:InitRow(row, data)
	if not row.fields then row.fields = W.RowColumns(row, COLS) end
	local f, info, rec = row.fields, data.info, data.rec
	f.name:SetText(ns.ColoredName(data.name, true))
	f.level:SetText(info.level or "")
	local owner = OwnerOf(rec)
	f.owner:SetText(owner and ns.ColoredName(owner, true) or (rec.main or ""))
	f.zone:SetText(info.zone or "")
	f.note:SetText(rec.note or "")
	local r, g, b = 1, 1, 1
	if not info.online then r, g, b = 0.5, 0.5, 0.5 end
	f.level:SetTextColor(r, g, b); f.zone:SetTextColor(r, g, b); f.note:SetTextColor(r, g, b); f.owner:SetTextColor(r, g, b)
	row.Stripe:SetShown(data.idx % 2 == 0)
	row.Selected:SetShown(data.name == self.selected)
	row:SetScript("OnClick", function() self:Select(data.name) end)
end

---------------------------------------------------------------------------
-- Detail panel
---------------------------------------------------------------------------
function Bank:BuildDetail(page, list)
	local d = W.DetailInset(page, list)
	self.detail = d

	d.empty = W.Label(d, L["Select a bank character."], "GameFontDisable", "CENTER")
	d.empty:SetPoint("CENTER")

	local body = CreateFrame("Frame", nil, d)
	body:SetAllPoints()
	d.body = body

	local function Line(anchor, font, gap)
		local l = W.Label(body, "", font or "GameFontHighlightSmall")
		l:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -(gap or 4))
		l:SetPoint("RIGHT", -14, 0)
		l:SetWordWrap(true)
		return l
	end
	d.name = W.Label(body, "", "GameFontNormalLarge")
	d.name:SetPoint("TOPLEFT", 14, -14)
	d.sub = Line(d.name, nil, 6)
	d.status = Line(d.sub)
	d.owner = Line(d.status, nil, 14)
	d.ownerStatus = Line(d.owner)
	d.note = Line(d.ownerStatus, nil, 14)
	d.gnote = Line(d.note, "GameFontDisableSmall")
	d.char = Line(d.gnote, nil, 14)

	d.whisper = W.Button(body, L["Whisper owner"], 120)
	d.whisper:SetPoint("BOTTOMLEFT", 10, 10)
	d.whisper:SetScript("OnClick", function()
		local owner = self.selected and OwnerOf(ns.GetMember(self.selected) or EMPTY)
		if owner and ns.Trade and ns.Trade.Whisper then ns.Trade.Whisper(owner) end
	end)

	d.edit = W.Button(body, L["Edit in Roster"], 120)
	d.edit:SetPoint("BOTTOMRIGHT", -10, 10)
	d.edit:SetScript("OnClick", function()
		local name = self.selected
		if not name then return end
		ns.Pages.Roster:Select(name)
		ns.UI:ShowPage("Roster")
	end)
end

function Bank:Select(name)
	self.selected = name
	self:Refresh()
end

function Bank:RefreshDetail(shown)
	local d, name = self.detail, self.selected
	local info = name and shown[name] and ns.roster[name]
	d.empty:SetShown(not info)
	d.body:SetShown(info ~= nil)
	if not info then return end
	local rec = ns.GetMember(name) or EMPTY

	d.name:SetText(ns.RoleIcon(ns.BANK, 16) .. " " .. ns.ColoredName(name))
	d.sub:SetText((L["%s - Level %d %s"]):format(info.rankName or "", info.level or 0,
		info.class and (LOCALIZED_CLASS_NAMES_MALE[info.class] or info.class) or ""))
	d.status:SetText(ns.Pages.Roster.LastOnline(info))

	local owner = OwnerOf(rec)
	local label = NORMAL_FONT_COLOR:WrapTextInColorCode(L["Owner"] .. ": ")
	if owner then
		d.owner:SetText(label .. ns.ColoredName(owner))
		d.ownerStatus:SetText(ns.Pages.Roster.LastOnline(ns.roster[owner]))
	else
		d.owner:SetText(label .. ((rec.main or "") ~= "" and rec.main or GRAY_FONT_COLOR:WrapTextInColorCode(NONE or "None")))
		d.ownerStatus:SetText(GRAY_FONT_COLOR:WrapTextInColorCode(L["Set the owner as the main character on the Roster tab."]))
	end
	d.whisper:SetEnabled(owner ~= nil and owner ~= ns.Me())

	d.note:SetText((rec.note or "") ~= "" and (NORMAL_FONT_COLOR:WrapTextInColorCode(L["Note"] .. ": ") .. rec.note) or "")
	d.gnote:SetText((info.note or "") ~= "" and (L["Guild note: "] .. info.note) or "")
	local c = ns.GetChar(name)
	d.char:SetText(c and ns.Chars.Summary(c) or "")
end

---------------------------------------------------------------------------
-- Refresh
---------------------------------------------------------------------------
function Bank:Refresh()
	if not (self.page and ns.g) then return end
	local search = (self.search:GetText() or ""):lower()
	local all, list, shown = Bank.List(), {}, {}
	for _, d in ipairs(all) do
		if search == "" or d.short:lower():find(search, 1, true)
			or (d.rec.main or ""):lower():find(search, 1, true)
			or (d.rec.note or ""):lower():find(search, 1, true)
			or (d.info.zone or ""):lower():find(search, 1, true) then
			list[#list + 1] = d
			shown[d.name] = true
		end
	end
	table.sort(list, W.Sorter(self.sort, GETTERS))
	for i, d in ipairs(list) do d.idx = i end
	self.none:SetShown(#all == 0)
	self.count:SetText((L["Bank characters: %d"]):format(#all))
	self.box:SetList(list)
	self:RefreshDetail(shown)
end
