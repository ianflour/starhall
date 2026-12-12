local _, ns = ...
local W = ns.W
local L = ns.L

-- Classes & Roles tab: how the guild is spread over classes and roles. Classes and
-- levels come from the guild roster (everyone); roles come from the Roster tab entries,
-- or from the active talent spec for members who haven't set one.
local Comp = { filters = { online = false, maxLevel = false, mains = false } }
ns.Pages = ns.Pages or {}
ns.Pages.Comp = Comp

local ROLE_ORDER = { "TANK", "HEALER", "DAMAGER", "" }
local ROLE_TITLE = { TANK = L["Tanks"], HEALER = L["Healers"], DAMAGER = L["Damage"], [""] = L["No role set"] }

local COLS = {
	{ key = "class", label = CLASS or "Class", width = 128 },
	{ key = "total", label = L["Members"], width = 56, justify = "CENTER" },
	{ key = "online", label = L["Online"], width = 48, justify = "CENTER" },
	{ key = "max", label = L["Max lvl"], width = 50, justify = "CENTER" },
	{ key = "TANK", label = L["Tank"], width = 38, justify = "CENTER" },
	{ key = "HEALER", label = L["Heal"], width = 38, justify = "CENTER" },
	{ key = "DAMAGER", label = "DPS", width = 38, justify = "CENTER" },
	{ key = "none", label = L["No role"], width = 44, justify = "CENTER" },
}

local BAR_WIDTH = W.ColumnsWidth(COLS) - 2 -- share bar at 100%: under every column

local function MaxLevel()
	return (GetMaxLevelForPlayerExpansion and GetMaxLevelForPlayerExpansion()) or MAX_PLAYER_LEVEL or 60
end

local function ClassName(class)
	return LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class] or class
end

-- Members that pass the filters, with their role.
function Comp:Members()
	local out, maxLevel, f = {}, MaxLevel(), self.filters
	for _, info in ipairs(ns.rosterList) do
		local rec = ns.GetMember(info.name)
		local main = rec and rec.main or ""
		local isAlt = main ~= "" and main:lower() ~= ns.Short(info.name):lower()
		-- Bank characters don't raid: they have their own tab.
		if info.class and (not f.online or info.online) and (not f.maxLevel or (info.level or 0) >= maxLevel)
			and (not f.mains or not isAlt) and not (rec and rec.role == ns.BANK) then
			-- The role set in the Roster tab wins; otherwise the active spec's role.
			local role = rec and rec.role or ""
			if role == "" then
				local c = ns.GetChar(info.name)
				local _, specRole = ns.Chars.SpecInfo(c and c.spec, c and c.spec and c.spec.a)
				role = specRole or ""
			end
			out[#out + 1] = { name = info.name, info = info, role = role, role2 = rec and rec.role2 or "" }
		end
	end
	return out
end

---------------------------------------------------------------------------
-- Build
---------------------------------------------------------------------------
function Comp:Build(page)
	self.page = page

	local x = 8
	for _, def in ipairs({ { "online", L["Online only"] }, { "maxLevel", L["Max level only"] }, { "mains", L["Mains only"] } }) do
		local cb = W.Checkbox(page, def[2], function(b)
			self.filters[def[1]] = b:GetChecked()
			self:Refresh()
		end)
		cb:SetPoint("TOPLEFT", x, -30)
		x = x + 130
	end

	local list = W.ColumnList(page, COLS, nil, 22, function(row, data) self:InitRow(row, data) end)
	self.box = list.box

	self.summary = W.Label(page, "", "GameFontHighlightSmall")
	self.summary:SetPoint("BOTTOMLEFT", 8, 8)

	local d = W.DetailInset(page, list)
	self.detail = d
	d.title = W.Label(d, "", "GameFontNormalLarge")
	d.title:SetPoint("TOPLEFT", 14, -14)
	d.hint = W.Label(d, "", "GameFontDisableSmall")
	d.hint:SetPoint("TOPLEFT", d.title, "BOTTOMLEFT", 0, -4)
	d.box = W.ScrollList(d, 18, function(row, data) self:InitMemberRow(row, data) end)
	d.box:SetPoint("TOPLEFT", 8, -52)
	d.box:SetPoint("BOTTOMRIGHT", -26, 8)
end

function Comp:InitRow(row, data)
	if not row.fields then
		row.bar = row:CreateTexture(nil, "BACKGROUND", nil, 1)
		row.bar:SetPoint("TOPLEFT", 0, -1)
		row.bar:SetPoint("BOTTOMLEFT", 0, 1)
		row.fields = W.RowColumns(row, COLS)
		row.icon = row:CreateTexture(nil, "ARTWORK")
		row.icon:SetSize(16, 16)
		row.icon:SetPoint("LEFT", 6, 0)
		row.fields.class:ClearAllPoints()
		row.fields.class:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
	end
	local f = row.fields
	local color = C_ClassColor.GetClassColor(data.class)
	row.icon:SetAtlas("classicon-" .. data.class:lower())
	f.class:SetText(color and color:WrapTextInColorCode(ClassName(data.class)) or ClassName(data.class))
	f.total:SetText(data.total)
	f.online:SetText(data.online)
	f.max:SetText(data.max)
	f.TANK:SetText(data.TANK > 0 and data.TANK or "")
	f.HEALER:SetText(data.HEALER > 0 and data.HEALER or "")
	f.DAMAGER:SetText(data.DAMAGER > 0 and data.DAMAGER or "")
	f.none:SetText(data.none > 0 and GRAY_FONT_COLOR:WrapTextInColorCode(data.none) or "")
	-- Static share-of-guild bar in the class colour.
	local share = data.total / math.max(1, data.biggest)
	row.bar:SetWidth(math.max(1, share * BAR_WIDTH))
	if color then row.bar:SetColorTexture(color.r, color.g, color.b, 0.15) end
	row.Stripe:Hide()
	row.Selected:SetShown(self.selected == data.class)
	row:SetScript("OnClick", function()
		self.selected = (self.selected ~= data.class) and data.class or nil
		self:Refresh()
	end)
end

function Comp:InitMemberRow(row, data)
	if not row.name then
		row:EnableMouse(false)
		row.icon = row:CreateTexture(nil, "ARTWORK")
		row.icon:SetSize(14, 14)
		row.icon:SetPoint("LEFT", 6, 0)
		row.name = W.Label(row, "", "GameFontHighlightSmall")
		row.name:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
		row.extra = W.Label(row, "", "GameFontHighlightSmall", "RIGHT")
		row.extra:SetPoint("RIGHT", -6, 0)
		row.name:SetPoint("RIGHT", row.extra, "LEFT", -6, 0)
		row.name:SetWordWrap(false)
	end
	row.Selected:Hide()
	if data.header then
		row.icon:Hide()
		row.name:SetFontObject(GameFontNormal)
		row.name:SetText(data.header)
		row.extra:SetText("")
		row.Stripe:Hide()
		return
	end
	row.name:SetFontObject(GameFontHighlightSmall)
	local atlas = ns.ROLE_ATLAS[data.role]
	row.icon:SetShown(atlas ~= nil)
	if atlas then row.icon:SetAtlas(atlas) end
	row.icon:SetAlpha(data.second and 0.5 or 1)
	row.name:SetText(ns.ColoredName(data.name, true)
		.. (data.second and GRAY_FONT_COLOR:WrapTextInColorCode("  " .. L["(2nd role)"]) or ""))
	local c = ns.GetChar(data.name)
	local extra = LEVEL_ABBR and (LEVEL_ABBR .. " " .. (data.info.level or 0)) or tostring(data.info.level or 0)
	if c and (c.gs or 0) > 0 then extra = extra .. "  GS " .. c.gs end
	row.extra:SetText(extra)
	row.Stripe:SetShown(data.idx % 2 == 0)
end

---------------------------------------------------------------------------
-- Refresh
---------------------------------------------------------------------------
function Comp:Refresh()
	if not (self.page and ns.g) then return end
	local members, maxLevel = self:Members(), MaxLevel()
	local byClass, roles = {}, { TANK = 0, HEALER = 0, DAMAGER = 0, [""] = 0 }
	for _, m in ipairs(members) do
		local cl = byClass[m.info.class]
		if not cl then
			cl = { class = m.info.class, total = 0, online = 0, max = 0, TANK = 0, HEALER = 0, DAMAGER = 0, none = 0 }
			byClass[m.info.class] = cl
		end
		cl.total = cl.total + 1
		if m.info.online then cl.online = cl.online + 1 end
		if (m.info.level or 0) >= maxLevel then cl.max = cl.max + 1 end
		if cl[m.role] then cl[m.role] = cl[m.role] + 1 else cl.none = cl.none + 1 end
		roles[m.role] = (roles[m.role] or 0) + 1
	end

	local list, biggest = {}, 1
	for _, cl in pairs(byClass) do list[#list + 1] = cl; biggest = math.max(biggest, cl.total) end
	table.sort(list, function(a, b)
		if a.total ~= b.total then return a.total > b.total end
		return ClassName(a.class) < ClassName(b.class)
	end)
	for i, cl in ipairs(list) do cl.idx, cl.biggest = i, biggest end
	self.box:SetList(list)

	self.summary:SetText((L["%d members:  %s %d   %s %d   %s %d   %s"]):format(#members,
		ns.RoleIcon("TANK"), roles.TANK, ns.RoleIcon("HEALER"), roles.HEALER, ns.RoleIcon("DAMAGER"), roles.DAMAGER,
		GRAY_FONT_COLOR:WrapTextInColorCode(roles[""] .. L[" without a role"])))

	-- Right panel: members grouped by role (all classes, or the selected one).
	local d = self.detail
	if self.selected and not byClass[self.selected] then self.selected = nil end
	d.title:SetText(self.selected and ClassName(self.selected) or L["All classes"])
	d.hint:SetText(self.selected and L["Click the class again to show everyone."] or L["Click a class to see only its members."])
	local rows = {}
	local function ByShort(a, b) return ns.Short(a.name) < ns.Short(b.name) end
	for _, role in ipairs(ROLE_ORDER) do
		local group, second = {}, {}
		for _, m in ipairs(members) do
			if not self.selected or m.info.class == self.selected then
				if m.role == role then group[#group + 1] = m
				elseif role ~= "" and m.role2 == role then
					second[#second + 1] = { name = m.name, info = m.info, role = role, second = true }
				end
			end
		end
		if #group + #second > 0 then
			table.sort(group, ByShort)
			table.sort(second, ByShort)
			local count = #second > 0 and (L["%d + %d second role"]):format(#group, #second) or tostring(#group)
			rows[#rows + 1] = { header = ("%s (%s)"):format(ROLE_TITLE[role], count) }
			for _, m in ipairs(group) do rows[#rows + 1] = m end
			for _, m in ipairs(second) do rows[#rows + 1] = m end
		end
	end
	for i, r in ipairs(rows) do r.idx = i end
	d.box:SetList(rows)
end
