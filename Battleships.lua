local _, ns = ...
local L = ns.L
local Kit = ns.GameKit

-- Battleships: two 10x10 grids, a fleet of five ships (5, 4, 3, 3, 2 squares), one shot
-- per turn. Play the computer or a guild member (Comm record "S"):
--   S C id hash               my fleet is placed (hash of layout + salt, layout stays hidden)
--   S F id n cell             shot number n at cell 1-100 (the inviter fires the odd shots)
--   S R id n res len          answer: "m" miss, "h" hit, "s" sunk (len = the sunk ship's size)
--   S V id layout salt        reveal at the end: the other side checks every answer it got
-- (plus the shared invite records, see Games.lua). Ships may touch but not overlap.
local SIZES = { 5, 4, 3, 3, 2 }
local N = 10
local CELLS = N * N
---@class StarhallShips: StarhallGame
local Ships = {}
ns.Ships = Ships

---------------------------------------------------------------------------
-- Boards
---------------------------------------------------------------------------
-- The next cell in direction d (1, -1, N, -N), or nil off the grid.
local function Step(c, d)
	if (d == 1 and c % N == 0) or (d == -1 and c % N == 1) then return nil end
	local n = c + d
	if n < 1 or n > CELLS then return nil end
	return n
end

local function Cells(start, dir, len)
	local list, c = { start }, start
	for _ = 2, len do
		c = Step(c, dir == "v" and N or 1)
		if not c then return nil end
		list[#list + 1] = c
	end
	return list
end

-- layout = { { start, "h"|"v" }, ... } in SIZES order. Returns a board, or nil if invalid.
local function Place(layout)
	if type(layout) ~= "table" or #layout ~= #SIZES then return nil end
	local b = { ships = {}, at = {}, shots = {}, left = #SIZES }
	for i, len in ipairs(SIZES) do
		local e = layout[i]
		local start, dir = e and e[1], e and e[2]
		if type(start) ~= "number" or start ~= math.floor(start) or start < 1 or start > CELLS
			or (dir ~= "h" and dir ~= "v") then
			return nil
		end
		local cells = Cells(start, dir, len)
		if not cells then return nil end
		for _, c in ipairs(cells) do
			if b.at[c] then return nil end
			b.at[c] = i
		end
		b.ships[i] = { cells = cells, len = len, hits = 0 }
	end
	return b
end

local function Random()
	for _ = 1, 50 do
		local layout, used, ok = {}, {}, true
		for i, len in ipairs(SIZES) do
			local placed
			for _ = 1, 200 do
				local dir = math.random(2) == 1 and "h" or "v"
				local cells = Cells(math.random(CELLS), dir, len)
				local free = cells ~= nil
				for _, c in ipairs(cells or {}) do if used[c] then free = false end end
				if cells and free then
					for _, c in ipairs(cells) do used[c] = true end
					layout[i] = { cells[1], dir }
					placed = true
					break
				end
			end
			if not placed then ok = false; break end
		end
		if ok then return layout end
	end
end

local function Encode(layout)
	local parts = {}
	for i, e in ipairs(layout) do parts[i] = e[1] .. e[2] end
	return table.concat(parts, ",")
end

local function Decode(s)
	if type(s) ~= "string" or #s > 40 then return nil end
	local layout = {}
	for start, dir in s:gmatch("(%d+)([hv])") do layout[#layout + 1] = { tonumber(start), dir } end
	return layout
end

-- Fires at a board. Returns "m", "h" or "s" (and the sunk ship's size), nil if not allowed.
local function Fire(b, cell)
	if type(cell) ~= "number" or cell ~= math.floor(cell) or cell < 1 or cell > CELLS or b.shots[cell] then return nil end
	local i = b.at[cell]
	if not i then b.shots[cell] = "m"; return "m" end
	b.shots[cell] = "h"
	local ship = b.ships[i]
	ship.hits = ship.hits + 1
	if ship.hits < ship.len then return "h" end
	b.left = b.left - 1
	return "s", ship.len
end

-- The computer's shot at board b: finish off a damaged ship along its line, otherwise
-- search on a checkerboard (every ship covers at least one of those squares).
local function AiShot(b)
	local open = {}
	for c, res in pairs(b.shots) do
		local ship = res == "h" and b.ships[b.at[c]]
		if ship and ship.hits < ship.len then open[c] = true end
	end
	local line, near = {}, {}
	for c in pairs(open) do
		for _, d in ipairs({ 1, -1, N, -N }) do
			local back = Step(c, -d)
			if back and open[back] then -- c continues a line of hits: carry on past its end
				local n = Step(c, d)
				while n and open[n] do n = Step(n, d) end
				if n and not b.shots[n] then line[#line + 1] = n end
			end
			local n = Step(c, d)
			if n and not b.shots[n] then near[#near + 1] = n end
		end
	end
	if #line > 0 then return line[math.random(#line)] end
	if #near > 0 then return near[math.random(#near)] end
	local free, any = {}, {}
	for c = 1, CELLS do
		if not b.shots[c] then
			any[#any + 1] = c
			local row, col = math.floor((c - 1) / N), (c - 1) % N
			if (row + col) % 2 == 0 then free[#free + 1] = c end
		end
	end
	if #free > 0 then return free[math.random(#free)] end
	return any[math.random(#any)]
end

---------------------------------------------------------------------------
-- Turns
---------------------------------------------------------------------------
local function Commit(g, layout, salt) return Kit.Hash(g.id .. ":" .. Encode(layout) .. ":" .. salt) end

local function MyTurn(g)
	return g.state == "active" and g.phase == "battle" and not g.pending and ((g.n % 2 == 0) == g.first)
end

local function Reveal(g)
	if g.opp ~= Kit.COMPUTER and not g.revealed then
		g.revealed = true
		Ships.Send("V", g.id, Encode(g.layout), g.salt)
	end
end

local function CpuTurn(g)
	if g.opp ~= Kit.COMPUTER or MyTurn(g) or g.state ~= "active" or g.phase ~= "battle" then return end
	C_Timer.After(0.7, function()
		if Ships.game ~= g or g.state ~= "active" or MyTurn(g) then return end
		local cell = AiShot(g.board)
		local res, len = Fire(g.board, cell)
		g.n = g.n + 1
		g.lastIn = cell
		g.note = res == "s" and (L["%s sank your ship (%d)."]):format(L["Computer"], len)
			or res == "h" and (L["%s hit your ship."]):format(L["Computer"]) or (L["%s missed."]):format(L["Computer"])
		if g.board.left == 0 then Ships.Finish(g, "loss") end
		Ships.Refresh()
	end)
end

-- The result of my shot n at cell (from the computer's board, or from the opponent's answer).
local function MyShotResult(g, cell, res, len)
	g.target[cell] = res
	g.myShots[#g.myShots + 1] = { cell, res, len }
	g.n = g.n + 1
	g.lastOut = cell
	if res == "s" then g.sunk[#g.sunk + 1] = len end
	g.note = res == "s" and (L["You sank a ship (%d)!"]):format(len) or res == "h" and L["Hit!"] or L["Miss."]
	if #g.sunk >= #SIZES then
		Ships.Finish(g, "win")
		Reveal(g)
	else
		CpuTurn(g)
	end
end

local function StartBattle(g)
	g.phase = "battle"
	CpuTurn(g)
end

-- Their revealed fleet: it must match their hash, and every answer they gave me.
local function Verify(g, layoutText, salt)
	local layout = Decode(layoutText)
	local b = layout and Place(layout)
	if not b or type(salt) ~= "string" or Commit(g, layout, salt) ~= g.theirHash then return false end
	for _, s in ipairs(g.myShots) do
		local res, len = Fire(b, s[1])
		if res ~= s[2] or (res == "s" and len ~= s[3]) then return false end
	end
	g.theirBoard = b
	return true
end

Kit.New(Ships, {
	kind = "S",
	name = L["Battleships"],
	slash = "/starhall ships",
	stats = "shipStats",
	frameName = "StarhallBattleships",
	title = L["Battleships"],
	width = 2 * N * 18 + 56,
	height = 384,
	invitedText = L["%s challenges you to battleships. /starhall ships to answer."],

	NewGame = function(g)
		g.n, g.target, g.myShots, g.sunk = 0, {}, {}, {}
	end,

	OnStart = function(g)
		g.layout = Random()
		g.board = Place(g.layout)
		g.phase = "placing"
		if g.opp == Kit.COMPUTER then g.cpu = Place(Random()) end
	end,

	-- Shots both sides have counted.
	Digest = function(g) return g.n end,

	-- A shot was in flight when the game paused: the shooter is one behind and fires it
	-- again on resume; the side that already answered it answers again.
	Close = function(g, digest)
		local n = tonumber(digest)
		return n ~= nil and math.abs(n - g.n) == 1
	end,

	OnResume = function(g)
		if g.opp == Kit.COMPUTER then
			if g.phase == "battle" then CpuTurn(g) end
			return
		end
		if g.phase == "placing" and g.ready and g.salt then
			Ships.Send("C", g.id, Commit(g, g.layout, g.salt)) -- ignored if they have it
		end
		local p = g.pending
		if p then Ships.Send("F", g.id, p.n, p.cell) end
	end,

	Progress = function(g)
		if g.phase ~= "battle" then return L["Placing fleets"] end
		return (L["Sunk: %d of %d"]):format(#g.sunk, #SIZES) .. ", " .. (L["Ships left: %d of %d"]):format(g.board.left, #SIZES)
	end,

	OnRecord = function(g, sub, r)
		if sub == "C" then
			if g.state ~= "active" or g.theirHash or type(r[4]) ~= "string" or #r[4] > 32 then return end
			g.theirHash = r[4]
			if g.ready then StartBattle(g) end
		elseif sub == "F" then
			local n, cell = r[4], r[5]
			local last = g.lastAnswer
			if last and n == last[1] and cell == g.lastIn and n == g.n then
				Ships.Send("R", g.id, n, last[2], last[3]) -- the same shot again (after a pause)
				return
			end
			if g.state ~= "active" or g.phase ~= "battle" or g.pending or MyTurn(g) or n ~= g.n + 1 then return end
			local res, len = Fire(g.board, cell)
			if not res then return end
			g.n = n
			g.lastIn = cell
			local opp = Ships.Short(g.opp)
			g.note = res == "s" and (L["%s sank your ship (%d)."]):format(opp, len)
				or res == "h" and (L["%s hit your ship."]):format(opp) or (L["%s missed."]):format(opp)
			g.lastAnswer = { n, res, len }
			Ships.Send("R", g.id, n, res, len)
			if g.board.left == 0 then
				Ships.Finish(g, "loss")
				Reveal(g)
			end
		elseif sub == "R" then
			local p, n, res, len = g.pending, r[4], r[5], r[6]
			if g.state ~= "active" or not p or n ~= p.n or (res ~= "m" and res ~= "h" and res ~= "s") then return end
			if res == "s" and type(len) ~= "number" then return end
			g.pending = nil
			MyShotResult(g, p.cell, res, len)
		elseif sub == "V" then
			if g.state ~= "done" or g.theirBoard or not g.theirHash then return end
			if not Verify(g, r[4], r[5]) then Ships.Void(g, "cheat") end
		end
	end,

	ActiveText = function(g)
		local opp = Ships.Short(g.opp)
		if g.phase == "placing" then
			if g.ready then return (L["Waiting for %s to place their fleet..."]):format(opp) end
			return L["Place your fleet: Shuffle until you like it, then Ready."]
		end
		if g.pending then return L["Firing..."] end
		if MyTurn(g) then return L["Your shot: click a square in enemy waters."] end
		return (L["%s is aiming..."]):format(opp)
	end,

	Build = function(f)
		local W = ns.W
		local SIZE = 18
		local function Grid(x, label, onClick)
			local head = f:CreateFontString(nil, "ARTWORK", "GameFontNormal")
			head:SetPoint("TOPLEFT", x, -62)
			head:SetText(label)
			local cells = {}
			for c = 1, CELLS do
				local b = CreateFrame("Button", nil, f)
				b:SetSize(SIZE - 1, SIZE - 1)
				b:SetPoint("TOPLEFT", x + ((c - 1) % N) * SIZE, -80 - math.floor((c - 1) / N) * SIZE)
				b.tex = b:CreateTexture(nil, "BACKGROUND")
				b.tex:SetAllPoints()
				b.mark = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
				b.mark:SetPoint("CENTER")
				if onClick then
					b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
					b:SetScript("OnClick", function() onClick(c) end)
				end
				cells[c] = b
			end
			return cells
		end
		f.mine = Grid(20, L["Your fleet"])
		f.theirs = Grid(36 + N * SIZE, L["Enemy waters"], function(c) Ships.Click(c) end)
		local below = -80 - N * SIZE - 6
		f.fleet = f:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
		f.fleet:SetPoint("TOPLEFT", 20, below)
		f.enemy = f:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
		f.enemy:SetPoint("TOPLEFT", 36 + N * SIZE, below)
		f.note = f:CreateFontString(nil, "ARTWORK", "GameFontNormal")
		f.note:SetPoint("TOP", 0, below - 18)

		f.ready = W.Button(f, L["Ready"], 90)
		f.ready:SetPoint("BOTTOMRIGHT", -14, 12)
		f.ready:SetScript("OnClick", function() Ships.Ready() end)
		f.shuffle = W.Button(f, L["Shuffle"], 90)
		f.shuffle:SetPoint("RIGHT", f.ready, "LEFT", -6, 0)
		f.shuffle:SetScript("OnClick", function() Ships.Shuffle() end)
	end,

	Draw = function(f, g)
		local WATER, SHIP, HIT, SUNK, SEEN = { 0.08, 0.18, 0.32 }, { 0.5, 0.5, 0.55 }, { 0.75, 0.15, 0.1 }, { 0.3, 0.05, 0.05 }, { 0.3, 0.3, 0.36 }
		local board = g and g.board
		for c, b in ipairs(f.mine) do
			local ship = board and board.at[c] and board.ships[board.at[c]]
			local shot = board and board.shots[c]
			local col = ship and (ship.hits >= ship.len and SUNK or shot and HIT or SHIP) or WATER
			b.tex:SetColorTexture(col[1], col[2], col[3])
			b.mark:SetText(shot == "m" and ((g.lastIn == c) and "|cffffff00o|r" or "o") or (shot and g.lastIn == c) and "|cffffff00x|r" or "")
		end
		local known = g and (g.cpu and g.state == "done" and g.cpu or g.theirBoard)
		local myTurn = g and MyTurn(g)
		for c, b in ipairs(f.theirs) do
			local res = g and g.target[c]
			local ship = known and known.at[c] and known.ships[known.at[c]]
			local col = res == "m" and WATER or res and HIT or ship and SEEN or WATER
			if res and res ~= "m" and ship and ship.hits >= ship.len then col = SUNK end
			b.tex:SetColorTexture(col[1], col[2], col[3])
			b.mark:SetText(res == "m" and ((g.lastOut == c) and "|cffffff00o|r" or "o") or (res and g.lastOut == c) and "|cffffff00x|r" or "")
			b:SetEnabled(myTurn and not res or false)
		end
		f.fleet:SetText(board and (L["Ships left: %d of %d"]):format(board.left, #SIZES) or "")
		f.enemy:SetText(g and g.sunk and (L["Sunk: %d of %d"]):format(#g.sunk, #SIZES) or "")
		f.note:SetText(g and g.state == "active" and g.note or "")
		local placing = g and g.state == "active" and g.phase == "placing" and not g.ready
		f.ready:SetShown(placing or false)
		f.shuffle:SetShown(placing or false)
	end,

	OnQuit = function(g) g.pending = nil end,
})
Ships.SIZES, Ships.Place, Ships.Random, Ships.Fire, Ships.AiShot = SIZES, Place, Random, Fire, AiShot
Ships.Encode, Ships.Decode, Ships.Commit, Ships.MyTurn = Encode, Decode, Commit, MyTurn

function Ships.Shuffle()
	local g = Ships.game
	if not (g and g.state == "active" and g.phase == "placing" and not g.ready) then return end
	g.layout = Random()
	g.board = Place(g.layout)
	Ships.Refresh()
end

function Ships.Ready()
	local g = Ships.game
	if not (g and g.state == "active" and g.phase == "placing" and not g.ready) then return end
	g.ready = true
	if g.opp == Kit.COMPUTER then
		StartBattle(g)
	else
		g.salt = Kit.Salt()
		Ships.Send("C", g.id, Commit(g, g.layout, g.salt))
		if g.theirHash then StartBattle(g) end
	end
	Ships.Refresh()
end

function Ships.Click(cell)
	local g = Ships.game
	if not (g and MyTurn(g)) or g.target[cell] or type(cell) ~= "number" or cell < 1 or cell > CELLS then return end
	if g.opp == Kit.COMPUTER then
		local res, len = Fire(g.cpu, cell)
		if not res then return end
		MyShotResult(g, cell, res, len)
	else
		g.pending = { n = g.n + 1, cell = cell }
		Ships.Send("F", g.id, g.n + 1, cell)
	end
	Ships.Refresh()
end

function Ships.Init()
	ns.On("DATA", Ships.CheckOpponent) -- roster changes (someone went offline)
end
