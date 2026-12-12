local _, ns = ...
local W = ns.W
local L = ns.L

-- Raids & Events tab. Everything comes from the Blizzard calendar and the client's raid
-- lockout info; nothing is stored or synced by the addon: the calendar lives on the
-- server, so guild events and announcements are in every member's calendar already.
-- Officers can create those here (New event). Data is re-read every time the tab is
-- opened. Reminders (bottom of this file) read the calendar in the background.
local Events = {}
ns.Pages = ns.Pages or {}
ns.Pages.Events = Events

local DAYS_AHEAD = 35
local SHOWN_TYPES = {
	GUILD_EVENT = L["Guild Event"],
	GUILD_ANNOUNCEMENT = L["Guild Announcement"],
	PLAYER = L["Event"],
	COMMUNITY_EVENT = L["Community Event"],
	RAID_RESET = L["Raid Reset"],
	RAID_LOCKOUT = L["Your Lockout Ends"],
}

-- Of the game's holidays only the Darkmoon Faire and the PvP weekends ("Call to Arms")
-- are listed. The calendar gives no kind for a holiday, only its title in the client's
-- language, so they are recognised by words in it (every language Starhall supports).
local HOLIDAY_WORDS = {
	dmf = { "darkmoon", "dunkelmond", "sombrelune", "luna negra", "negraluna", "новолуни", "Новолуни", "暗月" },
	pvp = {
		"call to arms", "battleground", "warsong", "arathi", "alterac",
		"ruf zu den waffen", "schlachtfeld", "kriegshymnen", "alteractal",
		"appel aux armes", "champ de bataille", "chanteguerres",
		"llamada a las armas", "campo de batalla", "grito de guerra",
		"chamado às armas", "chamado as armas", "campo de batalha", "brado guerreiro",
		"призыв к оружию", "Призыв к оружию", "поле боя", "Поле боя", "песни войны", "Песни Войны",
		"арати", "Арати", "альтерак", "Альтерак",
		"战斗的召唤", "战场", "战歌", "阿拉希", "奥特兰克",
	},
}
local HOLIDAY_LABEL = { dmf = L["Darkmoon Faire"], pvp = L["PvP event"] }

-- "dmf", "pvp" or nil for a holiday title.
function Events.HolidayKind(title)
	if type(title) ~= "string" or title == "" then return nil end
	local lower = title:lower() -- ASCII only: Cyrillic words are listed with and without a capital
	for kind, words in pairs(HOLIDAY_WORDS) do
		for _, w in ipairs(words) do
			if lower:find(w, 1, true) or title:find(w, 1, true) then return kind end
		end
	end
end

local function TypeLabel(data)
	return data.holiday and HOLIDAY_LABEL[data.holiday] or SHOWN_TYPES[data.ctype] or ""
end

-- Enum.CalendarStatus: Invited 0, Available 1, Declined 2, Confirmed 3, Out 4,
-- Standby 5, Signedup 6, NotSignedup 7, Tentative 8.
local STATUS = {
	[0] = { CALENDAR_STATUS_INVITED or "Invited", "NORMAL" },
	[1] = { CALENDAR_STATUS_ACCEPTED or "Accepted", "GREEN" },
	[2] = { CALENDAR_STATUS_DECLINED or "Declined", "RED" },
	[3] = { CALENDAR_STATUS_CONFIRMED or "Confirmed", "GREEN" },
	[4] = { CALENDAR_STATUS_OUT or "Out", "RED" },
	[5] = { CALENDAR_STATUS_STANDBY or "Standby", "NORMAL" },
	[6] = { CALENDAR_STATUS_SIGNEDUP or "Signed Up", "GREEN" },
	[7] = { CALENDAR_STATUS_NOT_SIGNEDUP or "Not Signed Up", "GRAY" },
	[8] = { CALENDAR_STATUS_TENTATIVE or "Tentative", "NORMAL" },
}
local STATUS_RANK = { [3] = 1, [1] = 2, [6] = 2, [8] = 3, [5] = 4, [0] = 5, [7] = 6, [4] = 7, [2] = 8 }

local function StatusText(st)
	local s = st and STATUS[st]
	if not s then return "" end
	local color = _G[s[2] .. "_FONT_COLOR"]
	return color and color:WrapTextInColorCode(s[1]) or s[1]
end

-- Inside instances/encounters/PvP the calendar answers with secret values (Forever's
-- SecretInChatMessagingLockdown); those can't be read by addons and are skipped.
-- Values the game may keep secret (instances, encounters): read only if accessible.
-- canaccessvalue is the current check; older clients only have issecretvalue (or neither).
local canaccessvalue = canaccessvalue or function(v) return not (issecretvalue and issecretvalue(v)) end
local Readable = canaccessvalue

local function Locked()
	return C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown() or false
end

local function BlizzardCalendarOpen()
	return CalendarFrame ~= nil and CalendarFrame:IsShown()
end

-- CalendarTime (server time) -> epoch, for sorting and formatting.
local function Epoch(t)
	return time({ year = t.year, month = t.month, day = t.monthDay, hour = t.hour or 0, min = t.minute or 0, sec = 0 })
end

local function When(epoch, withTime)
	return date(withTime == false and "%a %d %b" or "%a %d %b, %H:%M", epoch)
end

local function Countdown(seconds)
	seconds = math.max(0, seconds or 0)
	local d, h, m = math.floor(seconds / 86400), math.floor(seconds % 86400 / 3600), math.floor(seconds % 3600 / 60)
	if d > 0 then return ("%dd %dh"):format(d, h) end
	if h > 0 then return ("%dh %dm"):format(h, m) end
	return ("%dm"):format(m)
end

---------------------------------------------------------------------------
-- Reading the calendar
---------------------------------------------------------------------------
local function ReadCalendar()
	if (ns.Demo and ns.Demo.active) then return ns.Demo.Calendar() end
	local list, seen = {}, {}
	if not (C_Calendar and C_DateAndTime) or Locked() then return list end
	local today = C_DateAndTime.GetCurrentCalendarTime()
	if not (today and Readable(today)) then return list end
	local startEpoch = Epoch({ year = today.year, month = today.month, monthDay = today.monthDay })
	local endEpoch = startEpoch + DAYS_AHEAD * 86400

	for offset = 0, 2 do
		local info = C_Calendar.GetMonthInfo(offset)
		if not info then break end
		for day = 1, info.numDays do
			local dayEpoch = Epoch({ year = info.year, month = info.month, monthDay = day })
			if dayEpoch >= startEpoch and dayEpoch < endEpoch then
				for index = 1, C_Calendar.GetNumDayEvents(offset, day) do
					local e = C_Calendar.GetDayEvent(offset, day, index)
					local ctype, seq = e and Readable(e) and e.calendarType, e and Readable(e) and e.sequenceType
					local holiday = ctype == "HOLIDAY" and canaccessvalue(e.title) and Events.HolidayKind(e.title) or nil
					-- A holiday appears on every day it runs (START, ONGOING, END) with the same
					-- start time: listed once, while it hasn't ended.
					if ctype and canaccessvalue(ctype) and canaccessvalue(seq) and (SHOWN_TYPES[ctype] or holiday)
						and seq ~= "INFO" and (holiday or seq ~= "END") then
						local t = e.startTime and Readable(e.startTime) and Epoch(e.startTime) or dayEpoch
						local ends = holiday and e.endTime and Readable(e.endTime) and Epoch(e.endTime) or nil
						local key = ctype .. "|" .. tostring(e.title) .. "|" .. t
						if not seen[key] and not (ends and ends < startEpoch) then
							seen[key] = true
							list[#list + 1] = {
								kind = "calendar", t = t, title = e.title or "", ctype = ctype,
								icon = e.iconTexture, status = e.inviteStatus,
								offset = offset, day = day, index = index,
								difficulty = e.difficultyName, holiday = holiday, ends = ends,
							}
						end
					end
				end
			end
		end
	end
	return list
end

local function ReadLockouts()
	if (ns.Demo and ns.Demo.active) then return ns.Demo.Lockouts() end
	local out = {}
	if not GetNumSavedInstances then return out end
	for i = 1, GetNumSavedInstances() do
		local name, _, reset, _, locked, extended, _, isRaid, maxPlayers, difficultyName, numEncounters, progress = GetSavedInstanceInfo(i)
		if name and (locked or extended) and reset and reset > 0 then
			out[#out + 1] = {
				name = name, raid = isRaid, size = maxPlayers, difficulty = difficultyName,
				bosses = numEncounters or 0, killed = progress or 0, expires = time() + reset, extended = extended,
			}
		end
	end
	table.sort(out, function(a, b)
		if a.raid ~= b.raid then return a.raid end
		return a.name < b.name
	end)
	return out
end

local function WeeklyReset()
	local s = C_DateAndTime and C_DateAndTime.GetSecondsUntilWeeklyReset and C_DateAndTime.GetSecondsUntilWeeklyReset()
	return s and time() + s or nil
end

---------------------------------------------------------------------------
-- Build
---------------------------------------------------------------------------
function Events:Build(page)
	self.page = page

	local list = W.Inset(page)
	list:SetPoint("TOPLEFT", 4, -60)
	list:SetPoint("BOTTOMLEFT", 4, 26)
	list:SetWidth(470)

	local header = W.Label(page, L["Next "] .. DAYS_AHEAD .. L[" days (server time)"], "GameFontNormal")
	header:SetPoint("BOTTOMLEFT", list, "TOPLEFT", 8, 12)

	self.box = W.ScrollList(list, 40, function(row, data) self:InitRow(row, data) end)
	self.box:SetPoint("TOPLEFT", 4, -4)
	self.box:SetPoint("BOTTOMRIGHT", -22, 4)

	self.emptyList = W.Label(list, "", "GameFontDisable", "CENTER")
	self.emptyList:SetPoint("CENTER")
	self.emptyList:SetWidth(400)

	self.calBtn = W.Button(page, L["Open Calendar"], 130)
	self.calBtn:SetPoint("BOTTOMRIGHT", -6, 3)
	self.newBtn = W.Button(page, L["New event"], 110)
	self.newBtn:SetPoint("RIGHT", self.calBtn, "LEFT", -4, 0)
	self.newBtn:SetScript("OnClick", function() self:StartCreate() end)
	self.calBtn:SetScript("OnClick", function()
		if ToggleCalendar then ToggleCalendar()
		elseif C_AddOns.LoadAddOn("Blizzard_Calendar") and Calendar_Toggle then Calendar_Toggle() end
	end)

	local d = W.Inset(page)
	d:SetPoint("TOPLEFT", list, "TOPRIGHT", 2, 0)
	d:SetPoint("BOTTOMRIGHT", -6, 26)
	self.detail = d
	self:BuildLockouts(d)
	self:BuildEvent(d)
	self:BuildCreate(d)

	-- Listen to the calendar only while this tab is visible.
	local ev = CreateFrame("Frame")
	ev:SetScript("OnEvent", function(_, event, ...) self:OnEvent(event, ...) end)
	self.listener = ev
	page:HookScript("OnShow", function() self:Reload() end)
	page:HookScript("OnHide", function()
		ev:UnregisterAllEvents()
		if self.openedEvent then C_Calendar.CloseEvent(); self.openedEvent = nil end
	end)
end

-- Called every time the tab opens: ask the server for fresh calendar + lockout data.
function Events:Reload()
	local ev = self.listener
	for _, e in ipairs({ "CALENDAR_UPDATE_EVENT_LIST", "CALENDAR_OPEN_EVENT", "CALENDAR_UPDATE_INVITE_LIST",
		"CALENDAR_UPDATE_EVENT", "UPDATE_INSTANCE_INFO", "CALENDAR_UPDATE_ERROR" }) do
		pcall(ev.RegisterEvent, ev, e)
	end
	if RequestRaidInfo then RequestRaidInfo() end
	if C_Calendar and not BlizzardCalendarOpen() then
		local today = C_DateAndTime.GetCurrentCalendarTime()
		if today and canaccessvalue(today) and canaccessvalue(today.month) and canaccessvalue(today.year) then
			C_Calendar.SetAbsMonth(today.month, today.year)
		end
		C_Calendar.OpenCalendar()
	end
	self:Refresh()
end

function Events:OnEvent(event, ...)
	if event == "CALENDAR_UPDATE_ERROR" then -- e.g. the server refused a new event
		local msg = ...
		if type(msg) == "string" and canaccessvalue(msg) and msg ~= "" then
			ns.Print(msg)
			if self.createView then self.createView.status:SetText(RED_FONT_COLOR:WrapTextInColorCode(msg)) end
		end
		return
	end
	if event == "CALENDAR_OPEN_EVENT" or event == "CALENDAR_UPDATE_INVITE_LIST" or event == "CALENDAR_UPDATE_EVENT" then
		if self.openedEvent then self:RenderEvent() end
		if event == "CALENDAR_UPDATE_EVENT" then self:Refresh() end
	else
		self:Refresh()
	end
end

function Events:InitRow(row, data)
	if not row.title then
		row.icon = row:CreateTexture(nil, "ARTWORK")
		row.icon:SetSize(28, 28)
		row.icon:SetPoint("LEFT", 6, 0)
		row.title = W.Label(row, "", "GameFontNormal")
		row.title:SetPoint("TOPLEFT", 42, -5)
		row.title:SetPoint("RIGHT", -110, 0)
		row.title:SetWordWrap(false)
		row.when = W.Label(row, "", "GameFontHighlightSmall")
		row.when:SetPoint("BOTTOMLEFT", 42, 6)
		row.when:SetPoint("RIGHT", -110, 0)
		row.when:SetWordWrap(false)
		row.status = W.Label(row, "", "GameFontHighlightSmall", "RIGHT")
		row.status:SetPoint("RIGHT", -8, 0)
	end
	row.icon:SetTexture(data.icon or "Interface\\Icons\\INV_Misc_PocketWatch_01")
	if data.kind == "weekly" then
		row.title:SetText(L["Weekly raid reset"])
		row.when:SetText(When(data.t) .. L["  -  in "] .. Countdown(data.t - time()))
		row.status:SetText("")
	else
		local title = data.title
		if data.ctype == "RAID_RESET" then title = L["Raid reset: "] .. title
		elseif data.ctype == "RAID_LOCKOUT" then title = L["Lockout ends: "] .. title end
		row.title:SetText(title)
		local timed = data.ctype ~= "RAID_RESET" and data.ctype ~= "RAID_LOCKOUT" and not data.holiday
		local span = data.holiday and data.ends and (When(data.t, false) .. " - " .. When(data.ends, false)) or When(data.t, timed)
		row.when:SetText(span .. "  -  " .. TypeLabel(data))
		row.status:SetText(StatusText(data.status))
	end
	row.Stripe:SetShown(data.idx % 2 == 0)
	row.Selected:SetShown(self.selectedKey == data.key)
	row:SetScript("OnClick", function() self:Select(data) end)
end

---------------------------------------------------------------------------
-- Right panel: lockouts (default) or one calendar event
---------------------------------------------------------------------------
function Events:BuildLockouts(d)
	local v = CreateFrame("Frame", nil, d)
	v:SetAllPoints()
	self.lockView = v
	v.title = W.Label(v, L["Raid Lockouts"], "GameFontNormalLarge")
	v.title:SetPoint("TOPLEFT", 14, -14)
	v.reset = W.Label(v, "", "GameFontHighlight")
	v.reset:SetPoint("TOPLEFT", v.title, "BOTTOMLEFT", 0, -6)
	v.body = W.Label(v, "", "GameFontHighlightSmall")
	v.body:SetPoint("TOPLEFT", v.reset, "BOTTOMLEFT", 0, -14)
	v.body:SetPoint("RIGHT", -14, 0)
	v.body:SetSpacing(4)
end

-- Names in this client's language only, never another member's language:
--   raid:   the client names it from the instance ID; else a report from a member whose game is
--           in my language (mine first); else, for old versions that send neither, any report.
--   bosses: my own client's names for the killed positions (if I'm saved there too); else the
--           names from a same-language report that knows as many kills; else none ("3/9 bosses").
local function Localize(g, reports, me, locale)
	local zone = g.inst > 0 and GetRealZoneText and GetRealZoneText(g.inst)
	local same = {}
	for _, r in ipairs(reports) do
		if r.locale == locale then same[#same + 1] = r end
	end
	table.sort(same, function(a, b) if (a.who == me) ~= (b.who == me) then return a.who == me end return a.who < b.who end)
	if type(zone) == "string" and zone ~= "" then g.raid = zone
	elseif same[1] then g.raid = same[1].raid
	else
		g.raid = reports[1].raid
		for _, r in ipairs(reports) do if r.raid < g.raid then g.raid = r.raid end end
	end
	g.dead = nil
	local best
	for _, r in ipairs(reports) do if r.killed == g.killed and #r.deadAt > 0 then best = r break end end
	local mine = best and ns.Chars.MyBossNames and ns.Chars.MyBossNames(g.inst)
	if mine then
		local names = {}
		for _, j in ipairs(best.deadAt) do if mine[j] then names[#names + 1] = mine[j] end end
		if #names == #best.deadAt then g.dead = names end
	end
	if not g.dead then
		for _, r in ipairs(same) do
			if r.killed == g.killed and #r.dead > 0 then g.dead = r.dead break end
		end
	end
end

-- One entry per raid ID (the same for everyone saved together, whatever language their game is
-- in), with who is saved to it and how far it is.
function Events.GuildLockouts(chars, now)
	local groups, byKey = {}, {}
	for name, c in pairs(chars or {}) do
		for _, l in ipairs(c.lock or {}) do
			if l[5] > now then
				local key = l[2]
				local g = byKey[key]
				if not g then
					g = { raid = l[1], id = l[2], killed = -1, total = l[4], expires = l[5], diff = l[6], members = {}, dead = {},
						inst = 0, reports = {} }
					byKey[key] = g
					groups[#groups + 1] = g
				end
				g.members[#g.members + 1] = name
				if (l[9] or 0) > 0 then g.inst = l[9] end
				g.reports[#g.reports + 1] = { who = name, raid = l[1], locale = l[10] or "", killed = l[3], dead = l[8] or {}, deadAt = l[11] or {} }
				if l[3] > g.killed then g.killed = l[3] end -- the latest report knows the most kills
				if l[5] > g.expires then g.expires = l[5] end
			end
		end
	end
	local me, locale = ns.Me and ns.Me(), ns.GameLocale()
	for _, g in ipairs(groups) do
		table.sort(g.members)
		Localize(g, g.reports, me, locale)
		g.reports = nil
	end
	table.sort(groups, function(a, b)
		if a.raid ~= b.raid then return a.raid < b.raid end
		if #a.members ~= #b.members then return #a.members > #b.members end
		return a.id < b.id
	end)
	return groups
end

local function ClassName(name)
	local info = ns.roster[name]
	local color = info and info.class and C_ClassColor.GetClassColor(info.class)
	return color and color:WrapTextInColorCode(ns.Short(name)) or ns.Short(name)
end

function Events:InitLockRow(row, g)
	if not row.top then
		row.top = W.Label(row, "", "GameFontNormalSmall")
		row.top:SetPoint("TOPLEFT", 8, -4)
		row.top:SetPoint("RIGHT", -8, 0)
		row.top:SetWordWrap(false)
		row.dead = W.Label(row, "", "GameFontDisableSmall")
		row.dead:SetPoint("TOPLEFT", row.top, "BOTTOMLEFT", 0, -3)
		row.dead:SetPoint("RIGHT", -8, 0)
		row.dead:SetWordWrap(false)
		row.who = W.Label(row, "", "GameFontHighlightSmall")
		row.who:SetPoint("BOTTOMLEFT", 8, 5)
		row.who:SetPoint("RIGHT", -8, 0)
		row.who:SetWordWrap(false)
	end
	local done = g.total > 0 and g.killed >= g.total
	local progress = g.total > 0 and ((done and GREEN_FONT_COLOR or HIGHLIGHT_FONT_COLOR):WrapTextInColorCode(("%d/%d"):format(g.killed, g.total))) or ""
	row.top:SetText(("%s  %s  %s"):format(g.raid, GRAY_FONT_COLOR:WrapTextInColorCode("ID " .. g.id), progress))
	row.dead:SetText(g.killed <= 0 and L["No boss killed yet"]
		or (g.dead and #g.dead > 0) and (L["Killed: "] .. table.concat(g.dead, ", "))
		or (L["%d/%d bosses"]):format(g.killed, g.total))
	local names = {}
	for i, n in ipairs(g.members) do
		if i > 4 then names[#names + 1] = ("+%d"):format(#g.members - 4) break end
		names[#names + 1] = ClassName(n)
	end
	row.who:SetText(("%d: %s"):format(#g.members, table.concat(names, ", ")))
	row.Stripe:SetShown(g.idx % 2 == 0)
	row.Selected:Hide()
	row:SetScript("OnClick", nil)
	row:SetScript("OnEnter", function(r)
		GameTooltip:SetOwner(r, "ANCHOR_RIGHT")
		GameTooltip:AddLine(g.raid .. (g.diff ~= "" and (" (" .. g.diff .. ")") or ""))
		GameTooltip:AddLine(("ID %d  -  %s"):format(g.id, (L["expires %s"]):format(When(g.expires))), 1, 1, 1)
		if g.total > 0 then
			GameTooltip:AddLine((L["%d/%d bosses"]):format(g.killed, g.total) .. ((g.dead and #g.dead > 0) and (": " .. table.concat(g.dead, ", ")) or ""), 1, 1, 1, true)
		end
		GameTooltip:AddLine(" ")
		local all = {}
		for _, n in ipairs(g.members) do all[#all + 1] = ClassName(n) end
		GameTooltip:AddLine(table.concat(all, ", "), 1, 1, 1, true)
		GameTooltip:Show()
	end)
	row:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

function Events:RenderLockouts()
	local v = self.lockView
	local weekly = WeeklyReset()
	v.reset:SetText(weekly and (L["Weekly reset: %s (in %s)"]):format(When(weekly), Countdown(weekly - time())) or "")
	local lines = {}
	for _, l in ipairs(ReadLockouts()) do
		local name = NORMAL_FONT_COLOR:WrapTextInColorCode(l.name)
		local extra = l.difficulty and l.difficulty ~= "" and (" (" .. l.difficulty .. ")") or ""
		local done = l.bosses > 0 and l.killed >= l.bosses
		local bosses = l.bosses > 0 and ((done and GREEN_FONT_COLOR or HIGHLIGHT_FONT_COLOR):WrapTextInColorCode((L["%d/%d bosses"]):format(l.killed, l.bosses))) or ""
		lines[#lines + 1] = (L["%s%s  %s\n   ID expires %s%s"]):format(name, extra, bosses, When(l.expires),
			l.extended and GRAY_FONT_COLOR:WrapTextInColorCode(L[" (extended)"]) or "")
	end
	v.body:SetText(#lines > 0 and table.concat(lines, "\n") or GRAY_FONT_COLOR:WrapTextInColorCode(L["You are not saved to any raid or dungeon."]))
end

-- The raid a calendar event is for: the raid picked as the event's picture in the calendar
-- (its map ID and name), else a raid whose full name is in the event title. nil if neither.
function Events.EventRaid(info, title, groups)
	if info and info.eventType == 0 and info.textureIndex and C_Calendar.EventGetTextures then
		local tex = C_Calendar.EventGetTextures(info.eventType)
		local t = type(tex) == "table" and tex[info.textureIndex]
		if t and Readable(t) and (t.mapId or t.title) then return { map = t.mapId or 0, name = t.title or "" } end
	end
	if type(title) == "string" and title ~= "" and canaccessvalue(title) then
		local lower, best = title:lower(), nil
		for _, g in ipairs(groups or {}) do -- the longest raid name in the title wins
			if g.raid ~= "" and lower:find(g.raid:lower(), 1, true) and (not best or #g.raid > #best.name) then
				best = { map = g.inst, name = g.raid }
			end
		end
		return best
	end
end

-- Guild raid IDs for one raid (by map ID, or by name for members on versions that don't send it).
function Events.RaidLockouts(groups, raid)
	local out = {}
	if not raid then return out end
	for _, g in ipairs(groups) do
		if (raid.map > 0 and g.inst == raid.map) or (g.raid == raid.name and raid.name ~= "") then out[#out + 1] = g end
	end
	for i, g in ipairs(out) do g.idx = i end
	return out
end

function Events:BuildEvent(d)
	local v = CreateFrame("Frame", nil, d)
	v:SetAllPoints()
	v:Hide()
	self.eventView = v

	v.title = W.Label(v, "", "GameFontNormalLarge")
	v.title:SetPoint("TOPLEFT", 14, -14)
	v.title:SetPoint("RIGHT", -14, 0)
	v.when = W.Label(v, "", "GameFontHighlight")
	v.when:SetPoint("TOPLEFT", v.title, "BOTTOMLEFT", 0, -6)
	v.by = W.Label(v, "", "GameFontDisableSmall")
	v.by:SetPoint("TOPLEFT", v.when, "BOTTOMLEFT", 0, -4)
	v.desc = W.Label(v, "", "GameFontHighlightSmall")
	v.desc:SetPoint("TOPLEFT", v.by, "BOTTOMLEFT", 0, -8)
	v.desc:SetPoint("RIGHT", -14, 0)
	v.desc:SetWordWrap(true)
	v.desc:SetMaxLines(4)
	v.counts = W.Label(v, "", "GameFontHighlightSmall")
	v.counts:SetPoint("TOPLEFT", v.desc, "BOTTOMLEFT", 0, -8)

	v.box = W.ScrollList(v, 18, function(row, data) self:InitInviteRow(row, data) end)
	v.box:SetPoint("TOPLEFT", 8, -150)
	v.box:SetPoint("BOTTOMRIGHT", -26, 40)

	v.note = W.Label(v, "", "GameFontDisableSmall", "CENTER")
	v.note:SetPoint("CENTER", v.box, "CENTER")
	v.note:SetWidth(240)

	-- Raid events: the guild's raid IDs for that raid, as members' addons report them.
	v.lockTitle = W.Label(v, "", "GameFontNormal")
	v.lockTitle:SetPoint("TOPLEFT", v.box, "BOTTOMLEFT", 6, -10)
	v.lockTitle:SetPoint("RIGHT", -14, 0)
	v.lockTitle:SetWordWrap(false)
	v.locks = W.ScrollList(v, 52, function(row, data) self:InitLockRow(row, data) end)
	v.locks:SetPoint("TOPLEFT", v.lockTitle, "BOTTOMLEFT", -6, -4)
	v.locks:SetPoint("BOTTOMRIGHT", -26, 40)
	v.lockEmpty = W.Label(v, L["Nobody in the guild has reported a raid ID for this raid. Members need this addon (and to log in once)."],
		"GameFontDisableSmall", "CENTER")
	v.lockEmpty:SetPoint("TOP", v.locks, "TOP", 0, -14)
	v.lockEmpty:SetPoint("LEFT", 14, 0)
	v.lockEmpty:SetPoint("RIGHT", -14, 0)

	v.accept = W.Button(v, CALENDAR_STATUS_ACCEPTED or "Accept", 92)
	v.accept:SetPoint("BOTTOMLEFT", 8, 10)
	v.tentative = W.Button(v, CALENDAR_STATUS_TENTATIVE or "Tentative", 92)
	v.tentative:SetPoint("LEFT", v.accept, "RIGHT", 4, 0)
	v.decline = W.Button(v, DECLINE or "Decline", 92)
	v.decline:SetPoint("LEFT", v.tentative, "RIGHT", 4, 0)
	v.accept:SetScript("OnClick", function() self:Respond("yes") end)
	v.tentative:SetScript("OnClick", function() self:Respond("maybe") end)
	v.decline:SetScript("OnClick", function() self:Respond("no") end)
end

function Events:InitInviteRow(row, data)
	if not row.name then
		row:EnableMouse(false)
		row.icon = row:CreateTexture(nil, "ARTWORK")
		row.icon:SetSize(14, 14)
		row.icon:SetPoint("LEFT", 6, 0)
		row.name = W.Label(row, "", "GameFontHighlightSmall")
		row.name:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
		row.status = W.Label(row, "", "GameFontHighlightSmall", "RIGHT")
		row.status:SetPoint("RIGHT", -6, 0)
	end
	local atlas = data.role and ns.ROLE_ATLAS[data.role]
	row.icon:SetShown(atlas ~= nil)
	if atlas then row.icon:SetAtlas(atlas) end
	local color = data.class and C_ClassColor.GetClassColor(data.class)
	row.name:SetText(color and color:WrapTextInColorCode(data.name) or data.name)
	row.status:SetText(StatusText(data.status))
	row.Stripe:SetShown(data.idx % 2 == 0)
	row.Selected:Hide()
end

function Events:Select(data)
	self.creating = false
	self.resignUp = nil -- a switch still waiting belongs to the event that was open
	self.selectedKey = data.key
	if self.openedEvent then C_Calendar.CloseEvent(); self.openedEvent = nil end
	if data.kind == "calendar" and data.ctype ~= "RAID_RESET" and data.ctype ~= "RAID_LOCKOUT" and not data.holiday then
		self.selectedEvent = data
		if data.demo then
			-- demo event: details come with it, the real calendar is not opened
		elseif not BlizzardCalendarOpen() and C_Calendar.OpenEvent(data.offset, data.day, data.index) then
			self.openedEvent = data
		end
	else
		self.selectedEvent = nil
	end
	self:Refresh()
end

-- Answering an event: answer = "yes", "maybe" or "no".
-- Invitations take EventAvailable / EventTentative / EventDecline. Guild sign-up events (what
-- "New event" makes) work differently: EventSignUp / EventTentative put you on the list, and once
-- you're on it the game's own calendar only offers Remove. To switch between signed up and
-- tentative there, Starhall changes your own entry when the server offers that status, or takes
-- you off the list and signs you up again with the new answer (see Events:ResignUpIfDue).
local AVAILABLE, DECLINED, SIGNEDUP, NOT_SIGNEDUP, TENTATIVE = 1, 2, 6, 7, 8
local SIGNUP_INVITE = (Enum and Enum.CalendarInviteType and Enum.CalendarInviteType.Signup) or 1

function Events.IsSignUpEvent(info)
	return info ~= nil and info.inviteType == SIGNUP_INVITE
end

-- My own row in the opened event's invite list (its index), or nil.
local function MyInviteIndex()
	local me = UnitGUID("player")
	for i = 1, C_Calendar.GetNumInvites() or 0 do
		local inv = C_Calendar.EventGetInvite(i)
		if inv and Readable(inv) and (inv.inviteIsMine or (me and inv.guid == me)) then return i end
	end
end

-- Does the server let me set my own entry to this status?
local function Offers(index, status)
	if not (index and C_Calendar.EventSetInviteStatus and C_Calendar.EventGetStatusOptions) then return false end
	for _, o in ipairs(C_Calendar.EventGetStatusOptions(index) or {}) do
		if o.status == status then return true end
	end
	return false
end

function Events:Respond(answer)
	if not self.openedEvent then return end
	local info = C_Calendar.GetEventInfo()
	if not (info and Readable(info)) then return end
	self.resignUp = nil
	if not Events.IsSignUpEvent(info) then
		if answer == "yes" then C_Calendar.EventAvailable()
		elseif answer == "maybe" then C_Calendar.EventTentative()
		else C_Calendar.EventDecline() end
	else
		local want = answer == "yes" and SIGNEDUP or answer == "maybe" and TENTATIVE or nil
		local status = info.inviteStatus
		if status == nil or status == NOT_SIGNEDUP then
			if want == SIGNEDUP then C_Calendar.EventSignUp()
			elseif want == TENTATIVE then C_Calendar.EventTentative() end
		elseif want ~= status then
			local index = want and MyInviteIndex()
			if want and Offers(index, want) then
				C_Calendar.EventSetInviteStatus(index, want)
			else
				-- Off the list; once the server confirms, ResignUpIfDue signs up again with the new answer.
				self.resignUp = want
				C_Calendar.RemoveEvent()
			end
		end
	end
	C_Calendar.OpenCalendar() -- refresh my status in the list
end

-- Second half of switching a sign-up: called with the opened event's info on every redraw.
function Events:ResignUpIfDue(info)
	local want = self.resignUp
	if not want or not (info and info.inviteStatus == NOT_SIGNEDUP) then return end
	self.resignUp = nil
	if want == SIGNEDUP then C_Calendar.EventSignUp() else C_Calendar.EventTentative() end
	C_Calendar.OpenCalendar()
end

-- Answer buttons for the opened event. Sign-up events: "Sign Up" / Tentative / Remove, where the
-- button for the status you already have is off, so you can switch between the other two.
-- Invitations: Accept / Tentative / Decline, the same way.
function Events.SetAnswerButtons(v, info, demo)
	local status = info.inviteStatus
	local open = not demo and not info.isLocked
	if Events.IsSignUpEvent(info) then
		local onList = status ~= nil and status ~= NOT_SIGNEDUP
		v.accept:SetText(onList and (ACCEPT or "Accept") or (CALENDAR_SIGNUP or "Sign Up"))
		v.decline:SetText(REMOVE or "Remove")
		v.accept:SetEnabled(open and status ~= SIGNEDUP and status ~= 3) -- 3: confirmed by an officer
		v.tentative:SetEnabled(open and status ~= TENTATIVE)
		v.decline:SetEnabled(open and onList)
	else
		local canRespond = open and status ~= nil
		v.accept:SetText(ACCEPT or "Accept")
		v.decline:SetText(DECLINE or "Decline")
		v.accept:SetEnabled(canRespond and status ~= AVAILABLE and status ~= 3)
		v.tentative:SetEnabled(canRespond and status ~= TENTATIVE)
		v.decline:SetEnabled(canRespond and status ~= DECLINED)
	end
end

-- Renders the event opened with C_Calendar.OpenEvent (called on CALENDAR_OPEN_EVENT).
-- Shows the raid ID section under the sign-ups for a raid event, hides it otherwise.
function Events:RenderEventLocks(info, data)
	local v = self.eventView
	local groups = (ns.Demo and ns.Demo.active) and {} or Events.GuildLockouts(ns.g and ns.g.chars, ns.Now())
	local raid = Events.EventRaid(info, data.title, groups)
	local shown = raid ~= nil
	v.box:ClearAllPoints()
	v.box:SetPoint("TOPLEFT", 8, -150)
	if shown then
		v.box:SetPoint("RIGHT", -26, 0)
		v.box:SetHeight(math.max(60, (v:GetHeight() - 150 - 40) * 0.5))
	else
		v.box:SetPoint("BOTTOMRIGHT", -26, 40)
	end
	v.lockTitle:SetShown(shown)
	v.locks:SetShown(shown)
	local list = Events.RaidLockouts(groups, raid)
	v.lockEmpty:SetShown(shown and #list == 0)
	if not shown then return end
	local name = raid.name ~= "" and raid.name or (raid.map > 0 and GetRealZoneText and GetRealZoneText(raid.map)) or ""
	v.lockTitle:SetText((L["Guild raid IDs: %s"]):format(name))
	v.locks:SetList(list)
end

function Events:RenderEvent()
	local v, data = self.eventView, self.selectedEvent
	if not data then return end
	v.title:SetText(data.title)
	v.when:SetText(When(data.t) .. L[" (server time)"])

	local info = data.demo or (self.openedEvent and C_Calendar.GetEventInfo())
	if not (info and Readable(info)) then
		v.by:SetText(TypeLabel(data))
		v.desc:SetText("")
		v.counts:SetText("")
		v.box:SetList({})
		v.note:SetText(BlizzardCalendarOpen() and L["Close the Blizzard calendar to see details here."]
			or Locked() and L["Calendar details are hidden while in an instance."]
			or L["Loading..."])
		for _, b in ipairs({ v.accept, v.tentative, v.decline }) do b:Disable() end
		self:RenderEventLocks(nil, data)
		return
	end

	v.by:SetText(TypeLabel(data) .. (info.creator and (L[" by "] .. info.creator) or ""))
	v.desc:SetText(info.description or "")

	local rows, counts = {}, { TANK = 0, HEALER = 0, DAMAGER = 0, yes = 0 }
	local count = data.demo and #data.demo.invites or (C_Calendar.GetNumInvites() or 0)
	for i = 1, count do
		local inv = data.demo and data.demo.invites[i] or C_Calendar.EventGetInvite(i)
		if inv and Readable(inv) and inv.name then
			local rec = ns.GetMember(ns.FullName(inv.name))
			local role = rec and ns.ROLE_ATLAS[rec.role] and rec.role or nil -- raid roles only (not bank)
			rows[#rows + 1] = { name = inv.name, class = inv.classFilename, status = inv.inviteStatus, role = role }
			if inv.inviteStatus == 1 or inv.inviteStatus == 3 or inv.inviteStatus == 6 then
				counts.yes = counts.yes + 1
				if role then counts[role] = counts[role] + 1 end
			end
		end
	end
	table.sort(rows, function(a, b)
		local ra, rb = STATUS_RANK[a.status] or 9, STATUS_RANK[b.status] or 9
		if ra ~= rb then return ra < rb end
		return a.name < b.name
	end)
	for i, r in ipairs(rows) do r.idx = i end
	v.box:SetList(rows)
	v.note:SetText(#rows == 0 and L["No sign-ups yet."] or "")
	v.counts:SetText((L["%d coming:  %s %d  %s %d  %s %d"]):format(counts.yes,
		ns.RoleIcon("TANK"), counts.TANK, ns.RoleIcon("HEALER"), counts.HEALER, ns.RoleIcon("DAMAGER"), counts.DAMAGER))

	if not data.demo then self:ResignUpIfDue(info) end
	Events.SetAnswerButtons(v, info, data.demo ~= nil)
	self:RenderEventLocks(info, data)
end

---------------------------------------------------------------------------
-- Refresh
---------------------------------------------------------------------------
function Events:Refresh()
	if not self.page then return end
	local list
	if not C_Calendar then
		list = {}
		self.emptyList:SetText(L["The calendar isn't available on this client."])
	elseif Locked() then
		list = {}
		self.emptyList:SetText(L["The calendar is hidden while in a dungeon, raid or PvP match."])
	else
		list = ReadCalendar()
		self.emptyList:SetText(L["No upcoming events in the calendar."])
	end

	local hasReset = false
	for _, e in ipairs(list) do if e.ctype == "RAID_RESET" then hasReset = true break end end
	local weekly = WeeklyReset()
	if weekly and not hasReset then
		list[#list + 1] = { kind = "weekly", t = weekly, icon = "Interface\\Icons\\INV_Misc_PocketWatch_01" }
	end

	table.sort(list, function(a, b)
		if a.t ~= b.t then return a.t < b.t end
		return (a.title or "") < (b.title or "")
	end)
	for i, e in ipairs(list) do
		e.idx = i
		e.key = (e.ctype or e.kind) .. "|" .. (e.title or "") .. "|" .. e.t
	end
	self.box:SetList(list)
	self.emptyList:SetShown(#list == 0)

	self.newBtn:SetShown(Events.CanCreate())
	local creating = self.creating and Events.CanCreate()
	local showEvent = not creating and self.selectedEvent ~= nil
	self.createView:SetShown(creating)
	self.eventView:SetShown(showEvent)
	self.lockView:SetShown(not creating and not showEvent)
	if creating then self:RenderCreate()
	elseif showEvent then self:RenderEvent() else self:RenderLockouts() end
end

---------------------------------------------------------------------------
-- New event: a guild event (members sign up) or a guild announcement, saved to the
-- server calendar, so it shows in every guild member's calendar, addon or not.
-- C_Calendar.AddEvent needs a mouse click, so it runs straight from the Create button.
---------------------------------------------------------------------------
local EVENT_TYPES = { -- Enum.CalendarEventType
	{ 0, CALENDAR_TYPE_RAID or "Raid" }, { 1, CALENDAR_TYPE_DUNGEON or "Dungeon" }, { 2, CALENDAR_TYPE_PVP or "PvP" },
	{ 3, CALENDAR_TYPE_MEETING or "Meeting" }, { 4, CALENDAR_TYPE_OTHER or "Other" },
}
local DAYS_TO_PICK = 30

-- Guild events need the guild's calendar permission (by rank, set by the guild master).
function Events.CanCreate()
	if not (C_Calendar and C_Calendar.CreateGuildSignUpEvent and C_Calendar.AddEvent) or not IsInGuild() then return false end
	if (ns.Demo and ns.Demo.active) then return false end
	if type(CanEditGuildEvent) == "function" then return CanEditGuildEvent() and true or false end
	return ns.IAmOfficer()
end

-- Server "today" at noon, as epoch (noon keeps day steps clear of daylight saving changes).
local function ServerToday()
	local t = C_DateAndTime and C_DateAndTime.GetCurrentCalendarTime and C_DateAndTime.GetCurrentCalendarTime()
	if not (t and Readable(t)) then return nil end
	return time({ year = t.year, month = t.month, day = t.monthDay, hour = 12 })
end

function Events:BuildCreate(d)
	local v = CreateFrame("Frame", nil, d)
	v:SetAllPoints()
	v:Hide()
	self.createView = v
	v.heading = W.Label(v, L["New guild event"], "GameFontNormalLarge")
	v.heading:SetPoint("TOPLEFT", 14, -14)
	v.hint = W.Label(v, L["Saved to the game calendar: every guild member sees it."], "GameFontDisableSmall")
	v.hint:SetPoint("TOPLEFT", v.heading, "BOTTOMLEFT", 0, -4)
	v.hint:SetPoint("RIGHT", -14, 0)
	local y = -62
	local function Row(label)
		local l = W.Label(v, label, "GameFontNormalSmall")
		l:SetPoint("TOPLEFT", 14, y - 4)
		y = y - 32
		return y + 32
	end
	local function Pick(width, fill)
		local dd = W.Dropdown(v, width)
		dd:SetupMenu(function(_, root) fill(root) end)
		return dd
	end
	-- The menu is built when the dropdown is set up, before there is a draft: nothing is picked then.
	local function Is(field) return function(val) return self.draft ~= nil and self.draft[field] == val end end
	local function Set(field) return function(val) if self.draft then self.draft[field] = val end end end

	local top = Row(L["Title"])
	v.titleBox = W.EditBox(v, 190, 31)
	v.titleBox:SetPoint("TOPLEFT", 96, top)
	top = Row(L["Kind"])
	v.kind = Pick(190, function(root)
		root:CreateRadio(L["Guild event (sign-ups)"], Is("kind"), Set("kind"), "event")
		root:CreateRadio(L["Guild announcement"], Is("kind"), Set("kind"), "announce")
	end)
	v.kind:SetPoint("TOPLEFT", 92, top + 4)
	top = Row(L["Type"])
	v.etype = Pick(190, function(root)
		for _, t in ipairs(EVENT_TYPES) do root:CreateRadio(t[2], Is("etype"), Set("etype"), t[1]) end
	end)
	v.etype:SetPoint("TOPLEFT", 92, top + 4)
	top = Row(L["Day"])
	v.day = Pick(190, function(root)
		local today = ServerToday()
		if not today then return end
		for i = 0, DAYS_TO_PICK do
			local e = today + i * 86400 -- noon, so a DST change keeps the day
			root:CreateRadio(date("%a %d %b", e), Is("day"), Set("day"), i)
		end
	end)
	v.day:SetPoint("TOPLEFT", 92, top + 4)
	top = Row(L["Time"])
	v.hour = Pick(80, function(root)
		for h = 0, 23 do root:CreateRadio(("%02d"):format(h), Is("hour"), Set("hour"), h) end
	end)
	v.hour:SetPoint("TOPLEFT", 92, top + 4)
	v.minute = Pick(80, function(root)
		for m = 0, 45, 15 do root:CreateRadio(("%02d"):format(m), Is("minute"), Set("minute"), m) end
	end)
	v.minute:SetPoint("LEFT", v.hour, "RIGHT", 6, 0)
	v.serverTime = W.Label(v, L["server time"], "GameFontDisableSmall")
	v.serverTime:SetPoint("LEFT", v.minute, "RIGHT", 6, 0)
	top = Row(L["Description"])
	v.descBox = W.EditBox(v, 190, 255)
	v.descBox:SetPoint("TOPLEFT", 96, top)

	v.status = W.Label(v, "", "GameFontHighlightSmall")
	v.status:SetPoint("TOPLEFT", 14, y - 8)
	v.status:SetPoint("RIGHT", -14, 0)
	v.create = W.Button(v, L["Create"], 100)
	v.create:SetPoint("BOTTOMLEFT", 8, 10)
	v.create:SetScript("OnClick", function() self:CreateEvent() end)
	v.cancel = W.Button(v, CANCEL or "Cancel", 100)
	v.cancel:SetPoint("LEFT", v.create, "RIGHT", 4, 0)
	v.cancel:SetScript("OnClick", function() self.creating = false; self:Refresh() end)
end

function Events:StartCreate()
	self.creating = true
	self.selectedEvent, self.selectedKey = nil, nil
	if self.openedEvent then C_Calendar.CloseEvent(); self.openedEvent = nil end
	self.draft = { kind = "event", etype = 0, day = 1, hour = 20, minute = 0 }
	local v = self.createView
	v.titleBox:SetText("")
	v.descBox:SetText("")
	v.status:SetText("")
	self:Refresh()
	v.titleBox:SetFocus()
end

function Events:RenderCreate()
	local v = self.createView
	for _, dd in ipairs({ v.kind, v.etype, v.day, v.hour, v.minute }) do
		if dd.GenerateMenu then dd:GenerateMenu() end -- shows the current choice as the button text
	end
end

-- Server-time epoch of the drafted start, and its date parts.
---@return integer?, {year: integer, month: integer, day: integer}?
function Events.DraftStart(draft)
	local today = ServerToday()
	if not today then return nil end
	local noon = today + (draft.day or 0) * 86400
	local d = { year = tonumber(date("%Y", noon)) or 0, month = tonumber(date("%m", noon)) or 0, day = tonumber(date("%d", noon)) or 0 }
	return time({ year = d.year, month = d.month, day = d.day, hour = draft.hour, min = draft.minute }), d
end

function Events:CreateEvent()
	local v, draft = self.createView, self.draft
	local function Fail(msg) v.status:SetText(RED_FONT_COLOR:WrapTextInColorCode(msg)) end
	local title = strtrim(v.titleBox:GetText() or "")
	if title == "" then return Fail(L["Give the event a title."]) end
	if BlizzardCalendarOpen() then return Fail(L["Close the Blizzard calendar first."]) end
	if Locked() then return Fail(L["The calendar is hidden while in a dungeon, raid or PvP match."]) end
	local start, d = Events.DraftStart(draft)
	local now = ServerToday() and Epoch(C_DateAndTime.GetCurrentCalendarTime())
	if not (start and d and now) then return Fail(L["The calendar isn't available on this client."]) end
	if start <= now then return Fail(L["That time has already passed."]) end
	if C_Calendar.CanAddEvent and not C_Calendar.CanAddEvent() then return Fail(L["The calendar is full: no more events can be added."]) end
	if self.openedEvent then C_Calendar.CloseEvent(); self.openedEvent = nil end
	local ok, err = pcall(function()
		if draft.kind == "announce" and C_Calendar.CreateGuildAnnouncementEvent then
			C_Calendar.CreateGuildAnnouncementEvent()
		else
			C_Calendar.CreateGuildSignUpEvent()
		end
		C_Calendar.EventSetTitle(title)
		C_Calendar.EventSetDescription(strtrim(v.descBox:GetText() or ""))
		C_Calendar.EventSetType(draft.etype)
		C_Calendar.EventSetDate(d.month, d.day, d.year)
		C_Calendar.EventSetTime(draft.hour, draft.minute)
		C_Calendar.AddEvent()
	end)
	if not ok then return Fail(L["The game didn't accept the event: "] .. tostring(err)) end
	ns.Print((L["Event created: %s, %s (server time). It's in every guild member's calendar."]):format(title, When(start)))
	self.creating = false
	C_Calendar.OpenCalendar() -- the list picks it up on CALENDAR_UPDATE_EVENT_LIST
	self:Refresh()
end

---------------------------------------------------------------------------
-- Reminders: a chat line, a banner (like a raid warning) and a sound before each
-- upcoming calendar event and when it starts. Everyone with the addon gets them, window
-- open or not; the calendar is re-read in the background every 10 minutes.
---------------------------------------------------------------------------
local REMIND_TYPES = { GUILD_EVENT = true, GUILD_ANNOUNCEMENT = true, PLAYER = true, COMMUNITY_EVENT = true }
local SKIP_STATUS = { [2] = true, [4] = true } -- declined, out
local LATE = 5 * 60 -- a reminder missed by more than this (offline, loading screen) is skipped
Events.REMIND_LEADS = { 5, 10, 15, 30, 60 }
local upcoming = {}

local function ServerNow()
	local t = C_DateAndTime and C_DateAndTime.GetCurrentCalendarTime and C_DateAndTime.GetCurrentCalendarTime()
	if not (t and Readable(t)) then return nil end
	return Epoch(t)
end

function Events.ReminderKey(e) return e.ctype .. "|" .. e.title .. "|" .. e.t end

-- From a calendar read: the events of the next day that reminders are for.
function Events.Upcoming(list, now)
	local out = {}
	for _, e in ipairs(list) do
		if REMIND_TYPES[e.ctype] and not SKIP_STATUS[e.status] and e.t >= now - LATE and e.t <= now + 86400 then
			out[#out + 1] = e
		end
	end
	return out
end

function Events.Remind(e, mins)
	local text = mins > 0 and (L["%s starts in %d min (%s)."]):format(e.title, mins, date("%H:%M", e.t))
		or (L["%s starts now."]):format(e.title)
	ns.Print(text)
	if RaidNotice_AddMessage and RaidWarningFrame and ChatTypeInfo and ChatTypeInfo.RAID_WARNING then
		pcall(RaidNotice_AddMessage, RaidWarningFrame, text, ChatTypeInfo.RAID_WARNING)
	end
	if PlaySound and SOUNDKIT and SOUNDKIT.RAID_WARNING then pcall(PlaySound, SOUNDKIT.RAID_WARNING, "Master") end
end

-- Fires what is due: the set number of minutes before each event, and at its start.
-- Fired reminders are remembered across reloads (db.reminded) and dropped after 2 days.
function Events.CheckReminders(now, list)
	local db = ns.db
	if not (db and db.remindEvents) or (ns.Demo and ns.Demo.active) then return end
	now = now or ServerNow()
	if not now then return end
	db.reminded = db.reminded or {}
	local lead = tonumber(db.remindLead) or 15
	for _, e in ipairs(list or upcoming) do
		local key = Events.ReminderKey(e)
		for _, mins in ipairs({ lead, 0 }) do
			local at, k = e.t - mins * 60, key .. "|" .. mins
			if now >= at and now < at + LATE and not db.reminded[k] then
				db.reminded[k] = e.t
				Events.Remind(e, mins)
			end
		end
	end
	for k, t in pairs(db.reminded) do
		if type(t) ~= "number" or t < now - 2 * 86400 then db.reminded[k] = nil end
	end
end

-- Once per session: what's on today (still to come).
function Events.TodaySummary(list, now)
	local today, parts = date("%Y%m%d", now), {}
	for _, e in ipairs(list) do
		if e.t >= now and date("%Y%m%d", e.t) == today then
			parts[#parts + 1] = ("%s %s"):format(date("%H:%M", e.t), e.title)
		end
	end
	if #parts > 0 then ns.Print(L["Today in the calendar: "] .. table.concat(parts, ", ")) end
	return #parts
end

local function RefreshUpcoming()
	local now = ServerNow()
	if not now or Locked() or (ns.Demo and ns.Demo.active) then return end
	upcoming = Events.Upcoming(ReadCalendar(), now)
	if not Events.summaryDone and ns.db and ns.db.remindEvents then
		Events.summaryDone = true
		Events.TodaySummary(upcoming, now)
	end
	Events.CheckReminders(now)
end

-- Asks the server for the calendar (it answers with CALENDAR_UPDATE_EVENT_LIST), unless
-- the Blizzard calendar or this tab already manage it.
local function AskCalendar()
	if not C_Calendar or not IsInGuild() or Locked() or BlizzardCalendarOpen() then return end
	if Events.page and Events.page:IsVisible() then return end
	local today = C_DateAndTime.GetCurrentCalendarTime()
	if today and canaccessvalue(today) and canaccessvalue(today.month) and canaccessvalue(today.year) then
		C_Calendar.SetAbsMonth(today.month, today.year)
	end
	C_Calendar.OpenCalendar()
end

function Events.InitReminders()
	if not (C_Calendar and C_DateAndTime) or Events.reminderFrame then return end
	local f = CreateFrame("Frame")
	pcall(f.RegisterEvent, f, "CALENDAR_UPDATE_EVENT_LIST")
	f:SetScript("OnEvent", RefreshUpcoming)
	Events.reminderFrame = f
	C_Timer.After(20, AskCalendar) -- after the login screen settles
	C_Timer.NewTicker(600, AskCalendar)
	C_Timer.NewTicker(15, function() Events.CheckReminders() end)
end
Events.ReadCalendar = ReadCalendar
