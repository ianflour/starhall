local _, ns = ...
local L = ns.L
local W = ns.W
local Rules = ns.GambleRules

-- Games tab: guild death rolls and cross rolls for in-game gold, plus the guild's
-- "who owes whom" ledger and a leaderboard. The addon never moves gold: players pay
-- each other by trade or mail and the winner marks the debt paid.
--
-- How a game runs (the host's client is the referee, like MoneyFight's tracked matches):
--   * The host opens a game; it is announced to the guild over the addon channel
--     (G S = full game state, sent by the host only).
--   * Members join/leave while it is open (G J / G L to the host); the host starts it.
--   * Players roll with the stock /roll (the Roll button or /starhall roll). The result is
--     read from the server's own roll line (RANDOM_ROLL_RESULT), never from typed chat.
--     Roll lines only reach players nearby or in your group, so each player's client
--     also relays its own roll to the host (G R). Rolls the host saw in its own chat are
--     marked as seen; relayed ones as reported, so a doctored client stands out.
--   * When the game ends, the host records the debts as synced records (Comm "L"),
--     so every member gets the ledger.
local G = { games = {}, view = "games", sort = { key = "net", asc = false } }
ns.Gamble = G
ns.Pages = ns.Pages or {}
ns.Pages.Gamble = G

local KEEP_FINISHED = 600 -- seconds a finished/cancelled game stays in the list
local STALE = 900         -- someone else's game with no news for this long is dropped
local counter = 0

local function IsMember(name) return ns.roster[name] ~= nil end
local function Short(name) return ns.Short(name) end

---------------------------------------------------------------------------
-- Roll line matching ("%s rolls %d (%d-%d)", localized; handles "%1$s" forms)
---------------------------------------------------------------------------
function G.Matcher(fmt)
	local order, kinds, n, k = {}, {}, 0, 0
	local plain = fmt:gsub("%%(%d)%$([sd])", function(index, kind)
		n = n + 1
		order[n] = tonumber(index)
		return "%" .. kind
	end)
	plain = plain:gsub("[%^%$%(%)%.%[%]%*%+%-%?]", "%%%0")
	plain = plain:gsub("%%([sd])", function(kind)
		k = k + 1
		kinds[k] = kind
		return kind == "s" and "(.+)" or "(%d+)"
	end)
	local pattern = "^" .. plain .. "$"
	return function(msg)
		local caps = { msg:match(pattern) }
		if caps[1] == nil then return nil end
		local out = {}
		for i = 1, k do out[order[i] or i] = kinds[i] == "d" and tonumber(caps[i]) or caps[i] end
		return out[1], out[2], out[3], out[4]
	end
end

local matchRoll

---------------------------------------------------------------------------
-- Games
---------------------------------------------------------------------------
-- The unfinished game `name` is seated in (other than `except`), if any.
function G.ActiveGameOf(name, except)
	for id, g in pairs(G.games) do
		if id ~= except and (g.state == "open" or g.state == "active") and Rules.Seat(g, name) then return g end
	end
end

-- Roll lines come from CHAT_MSG_SYSTEM, which fires for every system message: only
-- listen while there is a game (a finished one still takes the host's last roll).
local listener
local function Listen()
	if not listener then return end
	local any = next(G.games) ~= nil
	if any and not listener.on then
		listener:RegisterEvent("CHAT_MSG_SYSTEM")
	elseif not any and listener.on then
		listener:UnregisterEvent("CHAT_MSG_SYSTEM")
	end
	listener.on = any
end

local function Changed()
	Listen()
	ns.Fire("GAMBLE")
	if G.page and G.page:IsShown() then G:Refresh() end
end

local function Broadcast(g)
	g.seen = GetTime()
	ns.Comm.Send("GUILD", { "G", "S", g })
	Changed()
end

local function Chat(text)
	if (ns.Demo and ns.Demo.active) then return end
	---@diagnostic disable-next-line: deprecated
	local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage -- older clients
	if send then pcall(send, "[" .. ns.NAME .. "] " .. text, "GUILD") end
end

local function StakeText(g)
	if g.mode == Rules.CROSS then return (L["up to %dg"]):format(g.wager) end
	return ("%dg"):format(g.wager)
end

function G.Open(mode, wager, start, chat)
	if not ns.g then return nil, L["Not in the guild."] end
	local me = ns.Me()
	if G.ActiveGameOf(me) then return nil, L["You are already in a game."] end
	local w, s = Rules.Validate(mode, wager, start)
	if not w then return nil, s end
	counter = counter + 1
	local id = ("%s-%d-%d"):format(Short(me), ns.Now(), counter)
	local g = Rules.New(id, mode, w, s, me)
	g.chat = chat and true or false
	G.games[id] = g
	Broadcast(g)
	if g.chat then
		Chat((L["%s opened a %s: %s%s. Join in the %s window (/starhall)."]):format(Short(me), Rules.ModeName(mode), StakeText(g),
			mode == Rules.DEATH and (L[", start 1-"] .. s) or "", ns.NAME))
	end
	return g
end

function G.Join(id)
	local g = G.games[id]
	if not g or g.state ~= "open" then return end
	if G.ActiveGameOf(ns.Me(), id) then ns.Print(L["You are already in another game."]); return end
	ns.Comm.Send("GUILD", { "G", "J", id })
end

function G.Leave(id)
	local g = G.games[id]
	if g and g.state == "open" then ns.Comm.Send("GUILD", { "G", "L", id }) end
end

function G.Start(id)
	local g = G.games[id]
	if not (g and g.host == ns.Me() and Rules.Start(g)) then return end
	Broadcast(g)
	if g.chat then
		local names = {}
		for _, p in ipairs(g.players) do names[#names + 1] = Short(p) end
		Chat((L["%s started (%s): %s. %s"]):format(Rules.ModeName(g.mode), StakeText(g), table.concat(names, ", "),
			Rules.Status(g, Short)))
	end
end

function G.Cancel(id)
	local g = G.games[id]
	if g and g.host == ns.Me() and Rules.Cancel(g) then
		Broadcast(g)
		if g.chat then Chat(Rules.ModeName(g.mode) .. L[" cancelled."]) end
	end
end

-- Rolls for me in my current game (button, /starhall roll).
function G.Roll()
	local g = G.ActiveGameOf(ns.Me())
	local max = g and Rules.CanRoll(g, ns.Me())
	if not max then ns.Print(L["It isn't your turn to roll."]); return end
	if (ns.Demo and ns.Demo.active) then ns.Print(L["Demo mode: nothing is rolled or sent."]); return end
	RandomRoll(1, max)
end

-- The finished game's debts become synced ledger records.
local function RecordDebts(g)
	local now = ns.Now()
	for i, d in ipairs(Rules.Debts(g)) do
		local key = g.id .. "|" .. i
		ns.g.debts[key] = { host = g.host, mode = g.mode, from = d[1], to = d[2], gold = d[3], paid = false, t = now, u = now, by = ns.Me() }
		ns.Comm.Publish("L", key)
	end
	ns.Fire("DATA")
end

-- Host: one roll from a player in one of my games.
local function HostRoll(g, name, roll, lo, hi, seen)
	if seen then
		-- Already relayed? Then confirm it (or flag a different number).
		for i = #g.log, 1, -1 do
			local e = g.log[i]
			if e[1] == name and not e[4] and e[3] == hi then
				if e[2] == roll then e[4] = true; Broadcast(g); return end
				ns.Print((L["|cffff7f3fWarning:|r %s reported a roll of %d, but the roll line says %d."]):format(Short(name), e[2], roll))
				return
			end
			if e[1] == name then break end
		end
	end
	local result = Rules.ApplyRoll(g, name, roll, lo, hi, seen)
	if not result or result == "notturn" or result == "already" or result == "range" then return end
	Broadcast(g)
	if result == "done" then
		RecordDebts(g)
		if g.chat then Chat(Rules.Status(g, Short) .. ".") end
	elseif result == "out" and g.chat then
		Chat((L["%s rolled a 1 and is out. %s"]):format(Short(name), Rules.Status(g, Short)))
	end
end

-- A roll line from the server.
function G.OnRollLine(text)
	if type(text) ~= "string" or (issecretvalue and issecretvalue(text)) then return end
	matchRoll = matchRoll or G.Matcher(RANDOM_ROLL_RESULT or "%s rolls %d (%d-%d)")
	local name, roll, lo, hi = matchRoll(text)
	if not (name and roll and lo and hi) then return end
	name = ns.FullName(name) or name
	local me = ns.Me()
	for _, g in pairs(G.games) do
		-- A finished game still takes roll lines: they confirm a relayed final roll.
		local live = g.state == "active" or (g.state == "done" and g.host == me)
		if live and Rules.Seat(g, name) then
			if g.host == me then
				HostRoll(g, name, roll, lo, hi, true)
			elseif name == me then
				ns.Comm.Send("GUILD", { "G", "R", g.id, roll, lo, hi }) -- relay my own roll to the host
			end
		end
	end
end

local function Whole(v, lo, hi)
	if type(v) == "number" and v == math.floor(v) and v >= lo and v <= hi then return v end
end

-- Addon traffic from a guild member (Comm has already checked the sender is one).
function G.OnMessage(sender, r)
	local sub, me = r[2], ns.Me()
	if sub == "S" then
		local g = Rules.Clean(r[3], IsMember)
		if not g or g.host ~= sender then return end
		local cur = G.games[g.id]
		if cur and cur.host == me then return end
		g.seen = GetTime()
		G.games[g.id] = g
		if not cur and g.state == "open" and ns.db.gambleNotify ~= false then
			ns.Print((L["%s opened a %s (%s). Type /starhall and open Games to join."]):format(Short(sender), Rules.ModeName(g.mode), StakeText(g)))
		end
		-- Nudge me when it becomes my turn.
		local mine = Rules.CanRoll(g, me)
		if mine and not (cur and Rules.CanRoll(cur, me)) then
			if SOUNDKIT and SOUNDKIT.READY_CHECK then PlaySound(SOUNDKIT.READY_CHECK) end
			ns.Print((L["Your turn in the %s: roll 1-%d (button in the Games tab, or /starhall roll)."]):format(Rules.ModeName(g.mode), mine))
		end
		Changed()
		return
	end
	local g = G.games[type(r[3]) == "string" and r[3] or ""]
	if not g or g.host ~= me then return end
	if sub == "J" then
		if not G.ActiveGameOf(sender, g.id) and Rules.Join(g, sender) then Broadcast(g) end
	elseif sub == "L" then
		if Rules.Leave(g, sender) then Broadcast(g) end
	elseif sub == "R" then
		local roll, lo, hi = Whole(r[4], 1, Rules.MAX_ROLL), Whole(r[5], 1, 1), Whole(r[6], 1, Rules.MAX_ROLL)
		if roll and lo and hi and roll <= hi then HostRoll(g, sender, roll, lo, hi, false) end
	end
end

-- Drop finished games after a while, and others' games whose host went quiet/offline.
function G.Expire()
	local now, me = GetTime(), ns.Me()
	for id, g in pairs(G.games) do
		local ended = g.state == "done" or g.state == "cancelled"
		local host = ns.roster[g.host]
		if (ended and now - (g.seen or 0) > KEEP_FINISHED)
			or (g.host ~= me and not ended and (now - (g.seen or 0) > STALE or (host and not host.online))) then
			G.games[id] = nil
		end
	end
	Changed()
end

function G.Init()
	listener = CreateFrame("Frame")
	listener:SetScript("OnEvent", function(_, _, text) if ns.g then G.OnRollLine(text) end end)
	Listen()
	C_Timer.NewTicker(60, G.Expire)
	-- A member who just logged in learns about my running games.
	ns.On("HELLO", function()
		for _, g in pairs(G.games) do
			if g.host == ns.Me() and (g.state == "open" or g.state == "active") then Broadcast(g) end
		end
	end)
end

---------------------------------------------------------------------------
-- Ledger
---------------------------------------------------------------------------
function G.CanMarkPaid(d) return not d.paid and (d.to == ns.Me() or ns.IAmOfficer()) end

function G.MarkPaid(key)
	local d = ns.g and ns.g.debts[key]
	if not (d and G.CanMarkPaid(d)) then return end
	local rec = {}
	for k, v in pairs(d) do rec[k] = v end
	rec.paid, rec.u, rec.by = true, ns.Now(), ns.Me()
	ns.g.debts[key] = rec
	ns.Comm.Publish("L", key)
	ns.Fire("DATA")
end

-- Per player: { name, games, won, lost, net, owed (unpaid to them), owes (unpaid by them) }
function G.Standings()
	local by, games = {}, {}
	local function P(name)
		local p = by[name]
		if not p then p = { name = name, short = Short(name), games = 0, won = 0, lost = 0, net = 0, owed = 0, owes = 0 }; by[name] = p end
		return p
	end
	for key, d in pairs(ns.g and ns.g.debts or {}) do
		local game = key:match("^(.-)|") or key
		for _, who in ipairs({ d.from, d.to }) do
			games[who] = games[who] or {}
			if not games[who][game] then games[who][game] = true; P(who).games = P(who).games + 1 end
		end
		local w, l = P(d.to), P(d.from)
		w.won, w.net, l.lost, l.net = w.won + d.gold, w.net + d.gold, l.lost + d.gold, l.net - d.gold
		if not d.paid then w.owed, l.owes = w.owed + d.gold, l.owes + d.gold end
	end
	local list = {}
	for _, p in pairs(by) do list[#list + 1] = p end
	return list, by
end

---------------------------------------------------------------------------
-- Page
---------------------------------------------------------------------------
local GAME_COLS = {
	{ key = "game", label = L["Game"], width = 150 },
	{ key = "host", label = L["Host"], width = 116 },
	{ key = "players", label = L["Players"], width = 56, justify = "CENTER" },
	{ key = "status", label = L["Status"], width = 120 },
}
local DEBT_COLS = {
	{ key = "from", label = L["Owes"], width = 112 },
	{ key = "to", label = L["To"], width = 112 },
	{ key = "gold", label = L["Gold"], width = 64, justify = "RIGHT" },
	{ key = "when", label = L["Date"], width = 70, justify = "CENTER" },
	{ key = "paid", label = L["Status"], width = 74, justify = "CENTER" },
}
local MINI_COLS = {
	{ key = "game", label = L["Game"], width = 116 },
	{ key = "opp", label = L["Opponent"], width = 110 },
	{ key = "state", label = L["Status"], width = 86 },
	{ key = "progress", label = L["Progress"], width = 130 },
}
local BOARD_COLS = {
	{ key = "rank", label = "#", width = 30, justify = "CENTER" },
	{ key = "short", label = NAME or "Name", width = 160 },
	{ key = "games", label = L["Games"], width = 60, justify = "CENTER" },
	{ key = "won", label = L["Won"], width = 70, justify = "RIGHT" },
	{ key = "lost", label = L["Lost"], width = 70, justify = "RIGHT" },
	{ key = "net", label = L["Net"], width = 56, justify = "RIGHT" },
}

local RULES = {
	D = L["Players roll in turn: the first rolls 1-start, everyone after rolls 1-(previous roll). "]
		.. L["Rolling a 1 knocks you out and the next player starts over from the start number. "]
		.. L["The last player left wins the stake from everyone who was knocked out."],
	X = L["Everyone rolls 1-stake once. The lowest roller pays the highest roller the difference in gold. "]
		.. L["Ties for highest or lowest roll again among themselves."],
}

local function Gold(n) return ("%dg"):format(n) end
local function Signed(n)
	if n > 0 then return GREEN_FONT_COLOR:WrapTextInColorCode("+" .. n .. "g") end
	if n < 0 then return RED_FONT_COLOR:WrapTextInColorCode(n .. "g") end
	return "0g"
end

function G:Build(page)
	self.page = page
	self.newMode = Rules.DEATH

	local view = W.Dropdown(page, 150)
	view:SetPoint("TOPLEFT", 8, -30)
	view:SetupMenu(function(_, root)
		local function Is(v) return self.view == v end
		local function Set(v) self.view = v; self.selected = nil; self:Refresh() end
		root:CreateRadio(L["Games"], Is, Set, "games")
		root:CreateRadio(L["Who owes whom"], Is, Set, "debts")
		root:CreateRadio(L["Leaderboard"], Is, Set, "board")
		root:CreateRadio(G.MiniGamesLabel(), Is, Set, "minigames")
	end)

	self.mineOnly = W.Checkbox(page, L["Only mine"], function(cb)
		self.onlyMine = cb:GetChecked()
		self:Refresh()
	end)
	self.mineOnly:SetPoint("LEFT", view, "RIGHT", 10, 0)

	self.newButton = W.Button(page, L["New game"], 110)
	self.newButton:SetPoint("LEFT", view, "RIGHT", 120, 0)
	self.newButton:SetScript("OnClick", function() self.selected = nil; self.view = "games"; self:Refresh() end)
	self.gamesMenu = W.Dropdown(page, 110)
	self.gamesMenu:SetPoint("LEFT", self.newButton, "RIGHT", 6, 0)
	self.gamesMenu:SetDefaultText(L["Mini-games"])
	self.gamesMenu:SetupMenu(function(_, root)
		root:CreateButton(L["Tic-tac-toe"], function() ns.TTT.Toggle() end)
		root:CreateButton(L["Battleships"], function() ns.Ships.Toggle() end)
		root:CreateButton(L["Rock paper scissors"], function() ns.RPS.Toggle() end)
		root:CreateDivider()
		root:CreateButton(G.MiniGamesLabel(), function() self.selected = nil; self.view = "minigames"; self:Refresh() end)
	end)

	self.summary = W.Label(page, "", "GameFontHighlightSmall", "RIGHT")
	self.summary:SetPoint("TOPRIGHT", -12, -36)

	self.gameList = W.ColumnList(page, GAME_COLS, nil, 20, function(row, data) self:InitGameRow(row, data) end)
	self.debtList = W.ColumnList(page, DEBT_COLS, nil, 20, function(row, data) self:InitDebtRow(row, data) end)
	self.boardList = W.ColumnList(page, BOARD_COLS, function(key) W.ToggleSort(self.sort, key); self:Refresh() end,
		20, function(row, data) self:InitBoardRow(row, data) end)
	self.miniList = W.ColumnList(page, MINI_COLS, nil, 20, function(row, data) self:InitMiniRow(row, data) end)

	self.hint = W.Label(page, L["The addon never moves gold: pay by trade or mail; the winner marks it paid."], "GameFontDisableSmall")
	self.hint:SetPoint("BOTTOMLEFT", 10, 8)

	local d = W.DetailInset(page, self.gameList)
	self.detail = d
	self:BuildForm(d)
	self:BuildGame(d)
	self:BuildDebt(d)
	self:BuildMini(d)
end

-- "New game" form.
function G:BuildForm(d)
	local f = CreateFrame("Frame", nil, d)
	f:SetAllPoints()
	d.form = f
	f.title = W.Label(f, L["New game"], "GameFontNormalLarge")
	f.title:SetPoint("TOPLEFT", 14, -14)

	local mode = W.Dropdown(f, 150)
	mode:SetPoint("TOPLEFT", 12, -44)
	mode:SetupMenu(function(_, root)
		local function Is(v) return self.newMode == v end
		local function Set(v) self.newMode = v; self:Refresh() end
		root:CreateRadio(Rules.ModeName(Rules.DEATH), Is, Set, Rules.DEATH)
		root:CreateRadio(Rules.ModeName(Rules.CROSS), Is, Set, Rules.CROSS)
	end)

	f.stakeLabel = W.Label(f, "", "GameFontHighlightSmall")
	f.stakeLabel:SetPoint("TOPLEFT", 16, -82)
	f.stake = W.EditBox(f, 90, 7)
	f.stake:SetNumeric(true)
	f.stake:SetPoint("TOPLEFT", 150, -76)
	f.stake:SetText("10")

	f.startLabel = W.Label(f, L["Start roll (empty: stake, min 100)"], "GameFontHighlightSmall")
	f.startLabel:SetPoint("TOPLEFT", 16, -110)
	f.startLabel:SetWidth(130)
	f.start = W.EditBox(f, 90, 7)
	f.start:SetNumeric(true)
	f.start:SetPoint("TOPLEFT", 150, -104)

	f.chat = W.Checkbox(f, L["Announce in guild chat"], function() end)
	f.chat:SetPoint("TOPLEFT", 12, -132)

	f.rules = W.Label(f, "", "GameFontHighlightSmall")
	f.rules:SetPoint("TOPLEFT", 16, -166)
	f.rules:SetPoint("RIGHT", -14, 0)
	f.rules:SetSpacing(2)

	f.error = W.Label(f, "", "GameFontRedSmall")
	f.error:SetPoint("BOTTOMLEFT", 16, 40)
	f.error:SetPoint("RIGHT", -14, 0)

	f.open = W.Button(f, L["Open game"], 140)
	f.open:SetPoint("BOTTOMLEFT", 12, 10)
	f.open:SetScript("OnClick", function()
		local start = self.newMode == Rules.DEATH and tonumber(f.start:GetText()) or nil
		local g, err = G.Open(self.newMode, tonumber(f.stake:GetText()), start, f.chat:GetChecked())
		f.error:SetText(err or "")
		if g then self.selected = g.id; self:Refresh() end
	end)
end

-- A selected game.
function G:BuildGame(d)
	local v = CreateFrame("Frame", nil, d)
	v:SetAllPoints()
	d.game = v
	v.title = W.Label(v, "", "GameFontNormalLarge")
	v.title:SetPoint("TOPLEFT", 14, -14)
	v.sub = W.Label(v, "", "GameFontHighlightSmall")
	v.sub:SetPoint("TOPLEFT", v.title, "BOTTOMLEFT", 0, -4)
	v.status = W.Label(v, "", "GameFontHighlight")
	v.status:SetPoint("TOPLEFT", v.sub, "BOTTOMLEFT", 0, -8)
	v.status:SetPoint("RIGHT", -12, 0)

	v.players = W.ScrollList(v, 18, function(row, data) self:InitPlayerRow(row, data) end)
	v.players:SetPoint("TOPLEFT", 8, -78)
	v.players:SetPoint("RIGHT", -26, 0)
	v.players:SetHeight(18 * 8)

	local logTitle = W.Label(v, L["Rolls"], "GameFontNormal")
	logTitle:SetPoint("TOPLEFT", 14, -230)
	v.log = W.ScrollList(v, 16, function(row, data) self:InitLogRow(row, data) end)
	v.log:SetPoint("TOPLEFT", 8, -248)
	v.log:SetPoint("BOTTOMRIGHT", -26, 66)

	v.roll = W.Button(v, L["Roll"], 138)
	v.roll:SetPoint("BOTTOMLEFT", 10, 36)
	v.roll:SetScript("OnClick", function() G.Roll() end)
	v.join = W.Button(v, L["Join"], 138)
	v.join:SetPoint("LEFT", v.roll, "RIGHT", 6, 0)
	v.join:SetScript("OnClick", function()
		local g = G.games[self.selected or ""]
		if not g then return end
		if Rules.Seat(g, ns.Me()) then G.Leave(g.id) else G.Join(g.id) end
	end)
	v.start = W.Button(v, L["Start"], 138)
	v.start:SetPoint("BOTTOMLEFT", 10, 10)
	v.start:SetScript("OnClick", function() G.Start(self.selected) end)
	v.cancel = W.Button(v, CANCEL or "Cancel", 138)
	v.cancel:SetPoint("LEFT", v.start, "RIGHT", 6, 0)
	v.cancel:SetScript("OnClick", function() G.Cancel(self.selected) end)
end

-- A selected debt.
function G:BuildDebt(d)
	local v = CreateFrame("Frame", nil, d)
	v:SetAllPoints()
	d.debt = v
	v.title = W.Label(v, "", "GameFontNormalLarge")
	v.title:SetPoint("TOPLEFT", 14, -14)
	v.text = W.Label(v, "", "GameFontHighlight")
	v.text:SetPoint("TOPLEFT", v.title, "BOTTOMLEFT", 0, -10)
	v.text:SetPoint("RIGHT", -14, 0)
	v.text:SetSpacing(4)
	v.paid = W.Button(v, L["Mark as paid"], 140)
	v.paid:SetPoint("BOTTOMLEFT", 10, 10)
	v.paid:SetScript("OnClick", function() G.MarkPaid(self.selected) end)
end

-- A selected unfinished mini-game.
function G:BuildMini(d)
	local v = CreateFrame("Frame", nil, d)
	v:SetAllPoints()
	d.mini = v
	v.title = W.Label(v, "", "GameFontNormalLarge")
	v.title:SetPoint("TOPLEFT", 14, -14)
	v.sub = W.Label(v, "", "GameFontHighlightSmall")
	v.sub:SetPoint("TOPLEFT", v.title, "BOTTOMLEFT", 0, -4)
	v.status = W.Label(v, "", "GameFontHighlight")
	v.status:SetPoint("TOPLEFT", v.sub, "BOTTOMLEFT", 0, -10)
	v.status:SetPoint("RIGHT", -12, 0)
	v.status:SetSpacing(3)
	v.help = W.Label(v, L["Unfinished games are kept when you log out or reload, and a game against a guild member pauses when one of you goes offline. When you're both online again it continues by itself, or press Resume."], "GameFontDisableSmall")
	v.help:SetPoint("BOTTOMLEFT", 14, 44)
	v.help:SetPoint("RIGHT", -14, 0)
	v.help:SetSpacing(2)
	v.resume = W.Button(v, L["Resume"], 138)
	v.resume:SetPoint("BOTTOMLEFT", 10, 10)
	v.resume:SetScript("OnClick", function()
		local e = G.MiniGame(self.selected)
		if not e then return end
		if e.g == e.M.game and e.g.state ~= "paused" then e.M.Show() else e.M.Resume(e.g.id) end
		self:Refresh()
	end)
	v.giveUp = W.Button(v, L["Give up"], 138)
	v.giveUp:SetPoint("LEFT", v.resume, "RIGHT", 6, 0)
	v.giveUp:SetScript("OnClick", function()
		local e = G.MiniGame(self.selected)
		if e then e.M.Abandon(e.g.id) end
		self:Refresh()
	end)
end

-- Unfinished mini-games (Games.lua): the menu entry with their number.
function G.MiniGamesLabel()
	local n = ns.GameKit and #ns.GameKit.AllUnfinished() or 0
	return n > 0 and (L["Unfinished mini-games (%d)"]):format(n) or L["Unfinished mini-games"]
end

local function MiniKey(e) return e.M.def.kind .. ":" .. e.g.id end

function G.MiniGame(key)
	if not (key and ns.GameKit) then return end
	for _, e in ipairs(ns.GameKit.AllUnfinished()) do
		if MiniKey(e) == key then return e end
	end
end

local function MiniState(e)
	local g = e.g
	if g.state == "active" then return GREEN_FONT_COLOR:WrapTextInColorCode(L["Playing"]) end
	if g.state == "resuming" then return L["Asking..."] end
	if g.opp ~= ns.GameKit.COMPUTER and not ns.GameKit.Reachable(g.opp) then
		return GRAY_FONT_COLOR:WrapTextInColorCode(L["Paused, offline"])
	end
	return NORMAL_FONT_COLOR:WrapTextInColorCode(L["Paused"])
end

local function MiniProgress(e)
	local def = e.M.def
	return def.Progress and def.Progress(e.g) or ""
end

function G:InitMiniRow(row, data)
	if not row.fields then row.fields = W.RowColumns(row, MINI_COLS) end
	local f, e = row.fields, data.e
	local key = MiniKey(e)
	f.game:SetText(e.M.def.name)
	f.opp:SetText(e.g.opp == ns.GameKit.COMPUTER and L["Computer"] or ns.ColoredName(e.g.opp, true))
	f.state:SetText(MiniState(e))
	f.progress:SetText(MiniProgress(e))
	row.Stripe:SetShown(data.idx % 2 == 0)
	row.Selected:SetShown(self.selected == key)
	row:SetScript("OnClick", function()
		self.selected = self.selected ~= key and key or nil
		self:Refresh()
	end)
end

function G:ShowMini(e)
	local v, g, M = self.detail.mini, e.g, e.M
	v.title:SetText(M.def.name)
	v.sub:SetText((L["Against %s"]):format(g.opp == ns.GameKit.COMPUTER and L["Computer"] or ns.ColoredName(g.opp, true))
		.. (g.saved and ("   " .. date("%d %b %H:%M", g.saved)) or ""))
	local lines = { M.StatusText(g) }
	local progress = MiniProgress(e)
	if progress ~= "" then lines[#lines + 1] = progress end
	v.status:SetText(table.concat(lines, "\n"))
	local open = g == M.game and g.state ~= "paused"
	v.resume:SetText(open and L["Open"] or L["Resume"])
	v.resume:SetEnabled(open or (g.state == "paused" and (g == M.game or M.Free())))
end

function G:InitGameRow(row, data)
	if not row.fields then row.fields = W.RowColumns(row, GAME_COLS) end
	local f, g = row.fields, data.g
	f.game:SetText(("%s, %s"):format(Rules.ModeName(g.mode), StakeText(g)))
	f.host:SetText(ns.ColoredName(g.host))
	f.players:SetText(#g.players)
	local ended = g.state == "done" or g.state == "cancelled"
	f.status:SetText(ended and GRAY_FONT_COLOR:WrapTextInColorCode(Rules.Status(g, Short)) or Rules.Status(g, Short))
	row.Stripe:SetShown(data.idx % 2 == 0)
	row.Selected:SetShown(self.selected == g.id)
	row:SetScript("OnClick", function()
		self.selected = self.selected ~= g.id and g.id or nil
		self:Refresh()
	end)
end

function G:InitDebtRow(row, data)
	if not row.fields then row.fields = W.RowColumns(row, DEBT_COLS) end
	local f, d = row.fields, data.d
	f.from:SetText(ns.ColoredName(d.from))
	f.to:SetText(ns.ColoredName(d.to))
	f.gold:SetText(Gold(d.gold))
	f.when:SetText(date("%d %b", d.t))
	f.paid:SetText(d.paid and GRAY_FONT_COLOR:WrapTextInColorCode(L["Paid"]) or NORMAL_FONT_COLOR:WrapTextInColorCode(L["Open"]))
	row.Stripe:SetShown(data.idx % 2 == 0)
	row.Selected:SetShown(self.selected == data.key)
	row:SetScript("OnClick", function()
		self.selected = self.selected ~= data.key and data.key or nil
		self:Refresh()
	end)
end

function G:InitBoardRow(row, data)
	if not row.fields then row.fields = W.RowColumns(row, BOARD_COLS) end
	local f = row.fields
	f.rank:SetText(data.idx)
	f.short:SetText(ns.ColoredName(data.name))
	f.games:SetText(data.games)
	f.won:SetText(Gold(data.won))
	f.lost:SetText(Gold(data.lost))
	f.net:SetText(Signed(data.net))
	row.Stripe:SetShown(data.idx % 2 == 0)
	row.Selected:SetShown(data.name == ns.Me())
	row:SetScript("OnClick", nil)
end

function G:InitPlayerRow(row, data)
	if not row.name then
		row:EnableMouse(false)
		row.name = W.Label(row, "", "GameFontHighlightSmall")
		row.name:SetPoint("LEFT", 6, 0)
		row.extra = W.Label(row, "", "GameFontHighlightSmall", "RIGHT")
		row.extra:SetPoint("RIGHT", -6, 0)
	end
	row.Selected:Hide()
	row.name:SetText(("%d. %s"):format(data.idx, ns.ColoredName(data.name)))
	row.extra:SetText(data.text)
	row.Stripe:SetShown(data.idx % 2 == 0)
end

function G:InitLogRow(row, data)
	if not row.text then
		row:EnableMouse(false)
		row.text = W.Label(row, "", "GameFontHighlightSmall")
		row.text:SetPoint("LEFT", 6, 0)
		row.text:SetPoint("RIGHT", -6, 0)
	end
	row.Selected:Hide()
	local e = data.e
	row.text:SetText((L["%s rolls |cffffffff%d|r (1-%d)%s"]):format(ns.ColoredName(e[1]), e[2], e[3],
		e[4] and "" or GRAY_FONT_COLOR:WrapTextInColorCode(L["  reported"])))
	row.Stripe:SetShown(data.idx % 2 == 0)
end

-- What each seated player is doing, for the game panel.
local function PlayerText(g, p)
	if g.winner == p then return GREEN_FONT_COLOR:WrapTextInColorCode(L["Winner"]) end
	if g.loser == p then return RED_FONT_COLOR:WrapTextInColorCode((L["Pays %dg"]):format(g.amount or 0)) end
	if g.state == "open" then return p == g.host and L["Host"] or "" end
	if g.mode == Rules.DEATH then
		if g.alive[p] == false then return GRAY_FONT_COLOR:WrapTextInColorCode(L["Out"]) end
		if g.turn == p then return NORMAL_FONT_COLOR:WrapTextInColorCode(L["Rolling 1-"] .. g.max) end
		return ""
	end
	local r = g.rolled[p]
	if g.pool[p] then
		return r and tostring(r) or NORMAL_FONT_COLOR:WrapTextInColorCode(L["To roll"])
	end
	return r and GRAY_FONT_COLOR:WrapTextInColorCode(tostring(r)) or ""
end

function G:ShowGame(g)
	local v, me = self.detail.game, ns.Me()
	v.title:SetText(("%s, %s"):format(Rules.ModeName(g.mode), StakeText(g)))
	v.sub:SetText((L["Host: %s%s"]):format(ns.ColoredName(g.host), g.mode == Rules.DEATH and (L["   Start: 1-"] .. g.start) or ""))
	v.status:SetText(Rules.Status(g, Short))
	local players = {}
	for i, p in ipairs(g.players) do players[i] = { idx = i, name = p, text = PlayerText(g, p) } end
	v.players:SetList(players)
	local log = {}
	for i = #g.log, 1, -1 do log[#log + 1] = { idx = #log + 1, e = g.log[i] } end
	v.log:SetList(log)

	local seated, host = Rules.Seat(g, me) ~= nil, g.host == me
	local canRoll = Rules.CanRoll(g, me)
	v.roll:SetText(canRoll and (L["Roll 1-"] .. canRoll) or L["Roll"])
	v.roll:SetEnabled(canRoll ~= nil)
	v.join:SetText(seated and L["Leave"] or L["Join"])
	v.join:SetEnabled(g.state == "open" and not host and (seated or not G.ActiveGameOf(me)))
	v.start:SetEnabled(host and g.state == "open" and #g.players >= 2)
	v.cancel:SetEnabled(host and (g.state == "open" or g.state == "active"))
end

function G:ShowDebt(key, d)
	local v = self.detail.debt
	v.title:SetText((L["%s owes %s"]):format(Short(d.from), Gold(d.gold)))
	v.text:SetText((L["To: %s\n%s hosted by %s on %s\n%s"]):format(ns.ColoredName(d.to), Rules.ModeName(d.mode),
		Short(d.host), date("%d %b %Y %H:%M", d.t),
		d.paid and GRAY_FONT_COLOR:WrapTextInColorCode(L["Paid (marked by "] .. Short(d.by) .. ")") or L["Not paid yet"]))
	v.paid:SetShown(G.CanMarkPaid(d))
end

function G:Refresh()
	if not (self.page and ns.g) then return end
	local me = ns.Me()
	self.gameList:SetShown(self.view == "games")
	self.debtList:SetShown(self.view == "debts")
	self.boardList:SetShown(self.view == "board")
	self.miniList:SetShown(self.view == "minigames")
	self.mineOnly:SetShown(self.view == "games" or self.view == "debts")

	local list, by = G.Standings()
	local mine = by[me]
	self.summary:SetText(mine and (L["You owe %s, you are owed %s"]):format(Gold(mine.owes), Gold(mine.owed)) or "")

	local d = self.detail
	d.form:Hide(); d.game:Hide(); d.debt:Hide(); d.mini:Hide()

	if self.view == "games" then
		local rows = {}
		for _, g in pairs(G.games) do
			if not self.onlyMine or Rules.Seat(g, me) then rows[#rows + 1] = { g = g } end
		end
		local ORDER = { active = 1, open = 2, done = 3, cancelled = 4 }
		table.sort(rows, function(a, b)
			if ORDER[a.g.state] ~= ORDER[b.g.state] then return ORDER[a.g.state] < ORDER[b.g.state] end
			return a.g.id < b.g.id
		end)
		for i, r in ipairs(rows) do r.idx = i end
		self.gameList.box:SetList(rows)
		local g = G.games[self.selected or ""]
		if g then
			d.game:Show()
			self:ShowGame(g)
		else
			self.selected = nil
			d.form:Show()
			local f = d.form
			f.stakeLabel:SetText(self.newMode == Rules.CROSS and L["Maximum roll (gold)"] or L["Stake (gold)"])
			f.startLabel:SetShown(self.newMode == Rules.DEATH)
			f.start:SetShown(self.newMode == Rules.DEATH)
			f.rules:SetText(RULES[self.newMode])
			f.open:SetEnabled(not G.ActiveGameOf(me))
		end
	elseif self.view == "minigames" then
		local rows = {}
		for i, e in ipairs(ns.GameKit and ns.GameKit.AllUnfinished() or {}) do rows[i] = { idx = i, e = e } end
		self.miniList.box:SetList(rows)
		local e = G.MiniGame(self.selected)
		if not e and rows[1] then
			e = rows[1].e
			self.selected = MiniKey(e)
		end
		d.mini:Show()
		if e then
			self:ShowMini(e)
		else
			self.selected = nil
			local v = d.mini
			v.title:SetText(L["Unfinished mini-games"])
			v.sub:SetText("")
			v.status:SetText(L["None right now. Start one from Mini-games."])
		end
		d.mini.resume:SetShown(e ~= nil)
		d.mini.giveUp:SetShown(e ~= nil)
	elseif self.view == "debts" then
		local rows = {}
		for key, debt in pairs(ns.g.debts) do
			if not self.onlyMine or debt.from == me or debt.to == me then rows[#rows + 1] = { key = key, d = debt } end
		end
		table.sort(rows, function(a, b)
			if a.d.paid ~= b.d.paid then return not a.d.paid end
			if a.d.t ~= b.d.t then return a.d.t > b.d.t end
			return a.key < b.key
		end)
		for i, r in ipairs(rows) do r.idx = i end
		self.debtList.box:SetList(rows)
		local debt = ns.g.debts[self.selected or ""]
		if debt then d.debt:Show(); self:ShowDebt(self.selected, debt) else self.selected = nil end
	else
		local s = self.sort
		table.sort(list, function(a, b)
			local x, y = a[s.key], b[s.key]
			if s.key == "rank" then x, y = a.net, b.net end
			if x ~= y then
				if s.asc then return x < y else return x > y end
			end
			return a.short < b.short
		end)
		for i, p in ipairs(list) do p.idx = i end
		self.boardList.box:SetList(list)
	end
end
