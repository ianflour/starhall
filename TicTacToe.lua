local _, ns = ...
local L = ns.L
local Kit = ns.GameKit

-- Tic-tac-toe for waiting time (flights, dungeon and raid breaks): a small window you
-- can keep open anywhere. Play a guild member who runs the addon, or the computer.
--
-- Multiplayer runs over the guild addon channel (Comm record "T"; everyone ignores
-- games that aren't theirs):
--   T M id n cell      move number n (1-9) in cell 1-9
-- (plus the shared invite / quit / resume records, see Games.lua; the inviter plays X
-- and starts). Both clients check every move (right player, right number, empty cell)
-- and work out the result themselves. During combat or an encounter's messaging
-- lockdown, moves arrive as soon as it ends (as all addon messages do).
local LINES = { { 1, 2, 3 }, { 4, 5, 6 }, { 7, 8, 9 }, { 1, 4, 7 }, { 2, 5, 8 }, { 3, 6, 9 }, { 1, 5, 9 }, { 3, 5, 7 } }
local CELL = 56
local COLOR = { X = "|cff66ccff", O = "|cffffb000" }

-- game = { id, opp, first, mark ("X"|"O"), board = {9}, n = moves made, state, result, line }
---@class StarhallTTT: StarhallGame
local TTT = {}
ns.TTT = TTT

-- "X", "O", "draw" or nil, and the winning line.
function TTT.Winner(board)
	for _, l in ipairs(LINES) do
		local a = board[l[1]]
		if a and a == board[l[2]] and a == board[l[3]] then return a, l end
	end
	for i = 1, 9 do if not board[i] then return nil end end
	return "draw"
end

-- Whose turn: X moves on even move counts.
function TTT.Turn(g) return g.n % 2 == 0 and "X" or "O" end

local function Other(mark) return mark == "X" and "O" or "X" end

-- Applies a move by `mark` in `cell`. Returns true if it was legal.
local function Apply(g, mark, cell)
	if g.state ~= "active" or TTT.Turn(g) ~= mark or type(cell) ~= "number" or cell < 1 or cell > 9
		or cell ~= math.floor(cell) or g.board[cell] then
		return false
	end
	g.board[cell] = mark
	g.n = g.n + 1
	local w, line = TTT.Winner(g.board)
	if w then
		g.line = line
		TTT.Finish(g, w == "draw" and "draw" or w == g.mark and "win" or "loss")
	end
	return true
end

---------------------------------------------------------------------------
-- The computer: win, block, centre, corner, side (with a little randomness so
-- it can be beaten now and then).
---------------------------------------------------------------------------
function TTT.ComputerMove(board, mark)
	local function Find(m)
		for _, l in ipairs(LINES) do
			local count, empty = 0, nil
			for _, c in ipairs(l) do
				if board[c] == m then count = count + 1 elseif not board[c] then empty = c end
			end
			if count == 2 and empty then return empty end
		end
	end
	local cell = Find(mark) or Find(Other(mark))
	if cell then return cell end
	if not board[5] and math.random(10) > 2 then return 5 end
	local free = {}
	for _, c in ipairs({ 1, 3, 7, 9 }) do if not board[c] then free[#free + 1] = c end end
	if #free == 0 or math.random(10) <= 2 then
		for c = 1, 9 do if not board[c] then free[#free + 1] = c end end
	end
	return free[math.random(#free)]
end

local function ComputerTurn(g)
	if g.opp ~= Kit.COMPUTER or g.state ~= "active" or TTT.Turn(g) == g.mark then return end
	C_Timer.After(0.6, function()
		if TTT.game == g and g.state == "active" and TTT.Turn(g) ~= g.mark then
			Apply(g, Other(g.mark), TTT.ComputerMove(g.board, Other(g.mark)))
			TTT.Refresh()
		end
	end)
end

Kit.New(TTT, {
	kind = "T",
	name = L["Tic-tac-toe"],
	slash = "/starhall ttt",
	stats = "tttStats",
	frameName = "StarhallTicTacToe",
	title = L["Tic-tac-toe"],
	width = CELL * 3 + 48,
	height = CELL * 3 + 150,
	invitedText = L["%s challenges you to tic-tac-toe. /starhall ttt to answer."],

	NewGame = function(g)
		g.mark, g.board, g.n = g.first and "X" or "O", {}, 0
	end,

	OnStart = ComputerTurn,

	-- My last move may not have reached them before the game paused: send it again
	-- (a move they already have is ignored, its number is taken).
	OnResume = function(g)
		ComputerTurn(g)
		local last = g.lastMove
		if g.opp ~= Kit.COMPUTER and last and last[1] == g.n then TTT.Send("M", g.id, last[1], last[2]) end
	end,

	-- The board, cell by cell: both sides must have made the same moves.
	Digest = function(g)
		local s = {}
		for i = 1, 9 do s[i] = g.board[i] or "-" end
		return table.concat(s)
	end,

	-- One side is a single move ahead (it's sent again on resume).
	Close = function(g, digest)
		if type(digest) ~= "string" or #digest ~= 9 then return false end
		local diff = 0
		for i = 1, 9 do
			local mine, theirs = g.board[i] or "-", digest:sub(i, i)
			if mine ~= theirs then
				if mine ~= "-" and theirs ~= "-" then return false end
				diff = diff + 1
			end
		end
		return diff == 1
	end,

	Progress = function(g)
		return (L["Move %d, %s"]):format(g.n + 1, TTT.Turn(g) == g.mark and L["your turn"] or L["their turn"])
	end,

	OnRecord = function(g, sub, r)
		if sub == "M" then
			local n, cell = r[4], r[5]
			if type(n) == "number" and n == g.n + 1 then Apply(g, Other(g.mark), cell) end
		end
	end,

	ActiveText = function(g)
		if TTT.Turn(g) == g.mark then return (L["Your turn (%s)"]):format(COLOR[g.mark] .. g.mark .. "|r") end
		return (L["%s's turn"]):format(TTT.Short(g.opp))
	end,

	Build = function(f)
		f.cells = {}
		for i = 1, 9 do
			local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
			b:SetSize(CELL - 4, CELL - 4)
			local col, row = (i - 1) % 3, math.floor((i - 1) / 3)
			b:SetPoint("TOPLEFT", 24 + col * CELL, -64 - row * CELL)
			local fs = b:GetFontString()
			if fs then fs:SetFontObject(GameFontNormalHuge) end
			b:SetScript("OnClick", function() TTT.Click(i) end)
			f.cells[i] = b
		end
	end,

	Draw = function(f, g)
		local myTurn = g and g.state == "active" and TTT.Turn(g) == g.mark
		local win = {}
		if g and g.state == "done" then
			for _, c in ipairs(g.line or {}) do win[c] = true end
		end
		for i, b in ipairs(f.cells) do
			local m = g and g.board and g.board[i]
			b:SetText(m and ((win[i] and "|cff40ff40" or COLOR[m]) .. m .. "|r") or "")
			b:SetEnabled(myTurn and not m or false)
		end
	end,
})

function TTT.Click(cell)
	local g = TTT.game
	if not g or g.state ~= "active" or TTT.Turn(g) ~= g.mark then return end
	local n = g.n + 1
	if not Apply(g, g.mark, cell) then return end
	if g.opp == Kit.COMPUTER then
		ComputerTurn(g)
	else
		g.lastMove = { n, cell }
		TTT.Send("M", g.id, n, cell)
	end
	TTT.Refresh()
end

-- A one-time hint per session when a flight starts.
function TTT.Init()
	local f = CreateFrame("Frame")
	f:RegisterEvent("PLAYER_CONTROL_LOST")
	f:SetScript("OnEvent", function()
		C_Timer.After(1, function()
			if TTT.hinted or ns.db.tttFlightHint == false or not (UnitOnTaxi and UnitOnTaxi("player")) then return end
			TTT.hinted = true
			ns.Print(L["Long flight? /starhall ttt, /starhall ships or /starhall rps for a quick game."])
		end)
	end)
	ns.On("DATA", TTT.CheckOpponent) -- roster changes (someone went offline)
end
