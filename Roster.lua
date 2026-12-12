local _, ns = ...
local W = ns.W
local L = ns.L

-- Roster tab: guild members with addon-shared role, main/alt link, notes and officer notes.
local Roster = { sort = { key = "name", asc = true } }
ns.Pages = ns.Pages or {}
ns.Pages.Roster = Roster

local EMPTY = {}
local COLS = {
	{ key = "name", label = NAME or "Name", width = 112 },
	{ key = "level", label = LEVEL_ABBR or "Lvl", width = 34, justify = "CENTER" },
	{ key = "role", label = ROLE or "Role", width = 42, justify = "CENTER" },
	{ key = "zone", label = L["Location"], width = 104 },
	{ key = "main", label = L["Main"], width = 80 },
	{ key = "note", label = LABEL_NOTE or "Note", width = 76 },
}
local GETTERS = {
	name = function(d) return d.short end,
	level = function(d) return d.info.level or 0 end,
	role = function(d) return d.rec.role or "" end,
	-- Online members first, by zone; offline ones after, by their last known zone.
	zone = function(d) return (d.info.online and "0" or "1") .. (d.info.zone or ""):lower() end,
	main = function(d) return (d.rec.main or ""):lower() end,
	note = function(d) return (d.rec.note or ""):lower() end,
}

local function LastOnline(info)
	if info.online then
		return GREEN_FONT_COLOR:WrapTextInColorCode(info.zone or L["Online"])
	end
	-- Whole phrases (singular and plural) so they translate.
	local function Say(n, one, many) return (n == 1 and L[one] or L[many]):format(n) end
	if info.lastY > 0 then return Say(info.lastY, "Offline: %d year", "Offline: %d years")
	elseif info.lastM > 0 then return Say(info.lastM, "Offline: %d month", "Offline: %d months")
	elseif info.lastD > 0 then return Say(info.lastD, "Offline: %d day", "Offline: %d days")
	elseif info.lastH > 0 then return Say(info.lastH, "Offline: %d hour", "Offline: %d hours")
	else return L["Offline: less than an hour"] end
end
Roster.LastOnline = LastOnline -- the Bank tab too

---------------------------------------------------------------------------
-- Build
---------------------------------------------------------------------------
function Roster:Build(page)
	self.page = page

	local search = CreateFrame("EditBox", nil, page, "SearchBoxTemplate")
	search:SetSize(160, 20)
	search:SetPoint("TOPLEFT", 12, -32)
	search:HookScript("OnTextChanged", function() self:Refresh() end)
	self.search = search

	local offline = W.Checkbox(page, SHOW_OFFLINE_MEMBERS or "Show Offline Members", function(cb)
		ns.db.showOffline = cb:GetChecked()
		self:Refresh()
	end)
	offline:SetPoint("LEFT", search, "RIGHT", 10, 0)
	self.offline = offline

	-- List
	local list = W.ColumnList(page, COLS, function(key) W.ToggleSort(self.sort, key); self:Refresh() end,
		20, function(row, data) self:InitRow(row, data) end)
	self.box = list.box

	self.count = W.Label(page, "", "GameFontHighlightSmall", "RIGHT")
	self.count:SetPoint("RIGHT", list, "TOPRIGHT", -4, 40)

	self:BuildDetail(page, list)
end

function Roster:InitRow(row, data)
	if not row.fields then
		row.fields = W.RowColumns(row, COLS)
		row.fields.role:Hide()
		row.roleIcon = row:CreateTexture(nil, "ARTWORK")
		row.roleIcon:SetSize(16, 16)
		row.roleIcon:SetPoint("CENTER", row.fields.role, "CENTER")
		row.role2Icon = row:CreateTexture(nil, "ARTWORK")
		row.role2Icon:SetSize(13, 13)
	end
	local f, info, rec = row.fields, data.info, data.rec
	f.name:SetText(ns.ColoredName(data.name, true))
	f.level:SetText(info.level or "")
	-- Main role (or bank), and the second role smaller beside it.
	local atlas2 = ns.ROLE_ATLAS[rec.role2 or ""]
	row.roleIcon:ClearAllPoints()
	row.roleIcon:SetPoint("CENTER", row.fields.role, "CENTER", atlas2 and -7 or 0, 0)
	local hasRole = ns.SetRoleIcon(row.roleIcon, rec.role)
	row.role2Icon:ClearAllPoints()
	row.role2Icon:SetPoint("LEFT", row.roleIcon, "RIGHT", 1, -1)
	row.role2Icon:SetShown(atlas2 ~= nil and hasRole)
	if atlas2 then row.role2Icon:SetAtlas(atlas2); row.role2Icon:SetAlpha(0.85) end
	f.zone:SetText(info.zone or "")
	f.main:SetText(rec.main or "")
	f.note:SetText(rec.note or "")
	local r, g, b = 1, 1, 1
	if not info.online then r, g, b = 0.5, 0.5, 0.5 end
	f.level:SetTextColor(r, g, b); f.main:SetTextColor(r, g, b); f.note:SetTextColor(r, g, b); f.zone:SetTextColor(r, g, b)
	row.Stripe:SetShown(data.idx % 2 == 0)
	row.Selected:SetShown(data.name == self.selected)
	row:SetScript("OnClick", function() self:Select(data.name) end)
end

---------------------------------------------------------------------------
-- Detail panel
---------------------------------------------------------------------------
function Roster:BuildDetail(page, list)
	local d = W.DetailInset(page, list)
	self.detail = d

	d.empty = W.Label(d, L["Select a guild member."], "GameFontDisable", "CENTER")
	d.empty:SetPoint("CENTER")

	local body = CreateFrame("Frame", nil, d)
	body:SetAllPoints()
	d.body = body

	local function Field(label, y)
		local l = W.Label(body, label, "GameFontNormalSmall")
		l:SetPoint("TOPLEFT", 14, y)
		return l
	end

	d.name = W.Label(body, "", "GameFontNormalLarge")
	d.name:SetPoint("TOPLEFT", 14, -14)
	d.sub = W.Label(body, "", "GameFontHighlightSmall")
	d.sub:SetPoint("TOPLEFT", d.name, "BOTTOMLEFT", 0, -6)
	d.status = W.Label(body, "", "GameFontHighlightSmall")
	d.status:SetPoint("TOPLEFT", d.sub, "BOTTOMLEFT", 0, -4)
	d.gnote = W.Label(body, "", "GameFontDisableSmall")
	d.gnote:SetPoint("TOPLEFT", d.status, "BOTTOMLEFT", 0, -4)
	d.gnote:SetPoint("RIGHT", -14, 0)

	Field(ROLE or "Role", -104)
	-- Role and second role share the row: left margin to the centre, centre to the right
	-- margin (same 14px margins as the text above), 8px apart.
	d.role = W.Dropdown(body, 140)
	d.role:SetPoint("TOPLEFT", body, "TOPLEFT", 14, -120)
	d.role:SetPoint("TOPRIGHT", body, "TOP", -4, -120)
	d.role:SetupMenu(function(_, root)
		local function Is(v) return (self.editRole or "") == v end
		local function Set(v)
			self.editRole = v
			-- No second role without a first, nor for a bank character.
			if v == "" or v == ns.BANK or self.editRole2 == v then self.editRole2 = "" end
			d.role2:GenerateMenu()
			d.role2:SetEnabled(ns.CanEditMember(self.selected) and v ~= ns.BANK)
		end
		root:CreateRadio(NONE or "None", Is, Set, "")
		for _, r in ipairs(ns.ROLES) do root:CreateRadio(ns.RoleIcon(r) .. " " .. ns.ROLE_LABEL[r], Is, Set, r) end
		root:CreateDivider()
		root:CreateRadio(ns.RoleIcon(ns.BANK) .. " " .. L["Bank character"], Is, Set, ns.BANK)
	end)
	-- Second role (off-spec): any role but the first.
	d.role2 = W.Dropdown(body, 140)
	d.role2:SetPoint("TOPLEFT", body, "TOP", 4, -120)
	d.role2:SetPoint("TOPRIGHT", body, "TOPRIGHT", -14, -120)
	d.role2:SetDefaultText(L["Second role"])
	d.role2:SetupMenu(function(_, root)
		local function Is(v) return (self.editRole2 or "") == v end
		local function Set(v) self.editRole2 = v end
		root:CreateRadio(L["No second role"], Is, Set, "")
		for _, r in ipairs(ns.ROLES) do
			if r ~= (self.editRole or "") and (self.editRole or "") ~= "" and self.editRole ~= ns.BANK then
				root:CreateRadio(ns.RoleIcon(r) .. " " .. ns.ROLE_LABEL[r], Is, Set, r)
			end
		end
	end)

	Field(L["Main character"], -156)
	d.main = W.EditBox(body, 240, 48)
	d.main:SetPoint("TOPLEFT", 20, -170)

	Field(LABEL_NOTE or "Note", -200)
	d.note = W.EditBox(body, 240, 120)
	d.note:SetPoint("TOPLEFT", 20, -214)

	d.onoteLabel = Field(OFFICER_NOTE_COLON or "Officer Note:", -244)
	d.onote = W.EditBox(body, 240, 200)
	d.onote:SetPoint("TOPLEFT", 20, -258)

	d.alts = W.Label(body, "", "GameFontHighlightSmall")
	d.alts:SetPoint("TOPLEFT", 14, -292)
	d.alts:SetPoint("RIGHT", -14, 0)
	d.alts:SetWordWrap(true)

	d.char = W.Label(body, "", "GameFontHighlightSmall")
	d.char:SetPoint("TOPLEFT", d.alts, "BOTTOMLEFT", 0, -10)
	d.char:SetPoint("RIGHT", -14, 0)
	d.char:SetWordWrap(true)

	d.hint = W.Label(body, "", "GameFontDisableSmall")
	d.hint:SetPoint("BOTTOMLEFT", 14, 14)
	d.hint:SetPoint("RIGHT", -110, 0)

	d.save = W.Button(body, SAVE or "Save", 90)
	d.save:SetPoint("BOTTOMRIGHT", -10, 10)
	d.save:SetScript("OnClick", function() self:Save() end)
end

function Roster:Select(name)
	self.selected = name
	self.loadedFor = nil
	self:Refresh()
end

function Roster:LoadFields(name)
	local d, rec = self.detail, ns.GetMember(name) or EMPTY
	self.editRole, self.editRole2 = rec.role or "", rec.role2 or ""
	d.role:GenerateMenu()
	d.role2:GenerateMenu()
	d.main:SetText(rec.main or "")
	d.note:SetText(rec.note or "")
	d.onote:SetText(ns.GetONote(name) or "")
	self.loadedFor, self.loadedU = name, rec.u
end

function Roster:RefreshDetail()
	local d, name = self.detail, self.selected
	local info = name and ns.roster[name]
	d.empty:SetShown(not info)
	d.body:SetShown(info ~= nil)
	if not info then return end

	local rec = ns.GetMember(name) or EMPTY
	local editing = d.main:HasFocus() or d.note:HasFocus() or d.onote:HasFocus()
	if self.loadedFor ~= name or (rec.u ~= self.loadedU and not editing) then self:LoadFields(name) end

	d.name:SetText(ns.ColoredName(name))
	d.sub:SetText((L["%s - Level %d %s"]):format(info.rankName or "", info.level or 0,
		info.class and (LOCALIZED_CLASS_NAMES_MALE[info.class] or info.class) or ""))
	d.status:SetText(LastOnline(info))
	d.gnote:SetText(info.note ~= "" and (L["Guild note: "] .. info.note) or "")

	local canEdit, officer = ns.CanEditMember(name), ns.IAmOfficer()
	d.role:SetEnabled(canEdit)
	d.role2:SetEnabled(canEdit and self.editRole ~= ns.BANK)
	d.main:SetEditable(canEdit)
	d.note:SetEditable(canEdit)
	d.save:SetEnabled(canEdit)
	d.onoteLabel:SetShown(officer)
	d.onote:SetShown(officer)
	d.onote:SetEditable(officer)
	d.hint:SetText(canEdit and "" or L["You can only edit your own entry."])

	-- Alts: anyone whose "main" points at this character.
	local short, alts = ns.Short(name):lower(), {}
	for other, r in pairs(ns.g.members) do
		if other ~= name and (r.main or ""):lower() == short then alts[#alts + 1] = ns.ColoredName(other) end
	end
	table.sort(alts)
	d.alts:SetText(#alts > 0 and (NORMAL_FONT_COLOR:WrapTextInColorCode(L["Alts: "]) .. table.concat(alts, ", ")) or "")

	local c = ns.GetChar(name)
	d.char:SetText(c and ns.Chars.Summary(c) or GRAY_FONT_COLOR:WrapTextInColorCode(L["No character data shared yet."]))
end

function Roster:Save()
	local name, d = self.selected, self.detail
	if not (name and ns.g and ns.CanEditMember(name)) then return end
	d.main:ClearFocus(); d.note:ClearFocus(); d.onote:ClearFocus()
	local role, main, note = self.editRole or "", strtrim(d.main:GetText()), strtrim(d.note:GetText())
	local role2 = (role ~= "" and role ~= ns.BANK and self.editRole2 ~= role) and (self.editRole2 or "") or ""
	local rec = ns.GetMember(name) or EMPTY
	if role ~= (rec.role or "") or role2 ~= (rec.role2 or "") or main ~= (rec.main or "") or note ~= (rec.note or "") then
		ns.SetMember(name, role, main, note, role2)
	end
	if ns.IAmOfficer() then
		local onote = strtrim(d.onote:GetText())
		if onote ~= (ns.GetONote(name) or "") then ns.SetONote(name, onote) end
	end
	self.loadedFor = nil
	self:Refresh()
end

---------------------------------------------------------------------------
-- Refresh
---------------------------------------------------------------------------
function Roster:Refresh()
	if not (self.page and ns.g) then return end
	self.offline:SetChecked(ns.db.showOffline)
	local search = (self.search:GetText() or ""):lower()
	local list, online = {}, 0
	for _, info in ipairs(ns.rosterList) do
		if info.online then online = online + 1 end
		if ns.db.showOffline or info.online then
			local rec = ns.GetMember(info.name) or EMPTY
			local short = ns.Short(info.name)
			if search == "" or short:lower():find(search, 1, true)
					or (info.zone or ""):lower():find(search, 1, true)
				or (rec.main or ""):lower():find(search, 1, true)
				or (rec.note or ""):lower():find(search, 1, true) then
				list[#list + 1] = { name = info.name, short = short, info = info, rec = rec }
			end
		end
	end
	table.sort(list, W.Sorter(self.sort, GETTERS))
	for i, d in ipairs(list) do d.idx = i end
	self.count:SetText((L["%d / %d online"]):format(online, #ns.rosterList))
	self.box:SetList(list)
	self:RefreshDetail()
end
