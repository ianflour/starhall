local _, ns = ...
local L = ns.L

-- Shared parts of the two-player mini-games (tic-tac-toe, battleships, rock paper
-- scissors): invites, turns of who-starts, stats, unfinished games kept between
-- sessions, a small movable window with the usual Computer / Challenge... / Accept /
-- Decline / Give up / Resume / Play again buttons.
--
-- Every game has its own Comm record kind (one letter); the shared sub-records are
--   K I id to      invite `to` (the inviter starts)
--   K A id         accept (an invite, or a resume)
--   K D id why     decline ("busy", "no"; for a resume also "gone" or "mismatch")
--   K Q id         quit / give up
--   K U id to dg   resume a paused game; dg = the game's digest, so both sides can
--                  see they still have the same position
-- and everything else goes to the game's own OnRecord. Messages travel on the guild
-- addon channel, which every member can read: hidden choices are only ever sent as a
-- salted hash first (Kit.Hash) and revealed once the other side has committed too.
--
-- Unfinished games: a game that is still running at logout or /reload is saved in
-- StarhallDB.savedGames[me] and comes back paused at the next login. A game against a
-- guild member also pauses when they go offline. Paused games are listed on the Games
-- tab; resuming one against a member asks their client to continue it (it answers by
-- itself), and when a paused opponent comes back online the game continues by itself.
local Kit = {}
ns.GameKit = Kit

Kit.COMPUTER = "*computer*"
Kit.games = {}            -- every game module, in the order they were made
local INVITE_TTL = 60
local RESUME_TTL = 30     -- seconds to wait for the other side to continue a paused game
local RETRY = 20          -- seconds between automatic resume attempts
local SAVE_LIMIT = 10     -- paused games kept per game type

---------------------------------------------------------------------------
-- Commitments
---------------------------------------------------------------------------
-- Two independent 32-bit string hashes (kept below 2^53 so plain Lua numbers stay exact).
function Kit.Hash(s)
	local a, b = 5381, 2166136
	for i = 1, #s do
		local c = s:byte(i)
		a = (a * 33 + c) % 4294967296
		b = (b * 131 + c * 7 + 1) % 4294967296
	end
	return ("%08x%08x"):format(a, b)
end

function Kit.Salt()
	return ("%06x%06x"):format(math.random(0, 0xffffff), math.random(0, 0xffffff))
end

-- Running (or waiting to run again) and not decided yet.
function Kit.Unfinished(g)
	return g ~= nil and (g.state == "active" or g.state == "paused" or g.state == "resuming")
end

-- The opponent is online and runs the addon.
local function Reachable(name)
	if name == Kit.COMPUTER then return true end
	for _, n in ipairs(ns.Comm and ns.Comm.OnlinePeerNames and ns.Comm.OnlinePeerNames() or {}) do
		if n == name then return true end
	end
	return false
end
Kit.Reachable = Reachable

-- The Games tab lists unfinished games: redraw it when one changes.
function Kit.Changed()
	local G = ns.Gamble
	if G and G.page and G.page:IsVisible() and G.view == "minigames" then G:Refresh() end
end

---------------------------------------------------------------------------
-- A game "class"
---------------------------------------------------------------------------
-- def = {
--   kind = "S",                 Comm record kind
--   name,                       the game's name (Games tab)
--   slash,                      the command that opens its window ("/starhall ttt")
--   stats = "shipStats",        key in ns.db
--   frameName, title,           window
--   invitedText,                chat line when someone challenges me (%s = their name)
--   NewGame(g),                 fill in game-specific fields
--   OnStart(g),                 the game became active (both players, or vs computer)
--   OnRecord(g, sub, r),        a game record from the opponent of the current game
--   OnQuit(g),                  optional: the game ended early (give up, offline...)
--   OnResume(g),                optional: a paused game runs again (both sides call it)
--   Digest(g),                  optional: short text both sides agree on while in step
--   Close(g, digest),           optional: their digest differs only by a move still in
--                               flight, which OnResume sends again
--   Progress(g),                optional: one line on how far the game is (Games tab)
--   Build(f),                   add the game's own widgets to the window
--   Draw(f, g),                 draw them
--   ActiveText(g),              status line while playing
-- }
---@class StarhallGame
---@field def table
---@field game table?
---@field saved table[]
---@field frame table?
---@field computerFirst boolean?
---@field Short fun(name: string): string
---@field Send fun(...)
---@field Stats fun(opp: string): table
---@field Finish fun(g: table, outcome: string, result: string?)
---@field Void fun(g: table, result: string)
---@field Busy fun(): boolean
---@field PlayComputer fun()
---@field Invite fun(name: string)
---@field Accept fun()
---@field Decline fun()
---@field Quit fun()
---@field Resume fun(id: string, quiet: boolean?): boolean?
---@field Abandon fun(id: string)
---@field Find fun(id: string): table?, integer?
---@field Unfinished fun(): table[]
---@field OnMessage fun(sender: string, r: table)
---@field CheckOpponent fun()
---@field StatusText fun(g: table?): string
---@field Opponents fun(): string[]
---@field Build fun(): table
---@field Refresh fun()
---@field Show fun()
---@field Toggle fun()

-- Fills in the shared methods of game table M.
---@param M StarhallGame
function Kit.New(M, def)
	M.def, M.game, M.saved = def, nil, {}
	Kit.games[#Kit.games + 1] = M
	local counter = 0

	function M.Short(name) return name == Kit.COMPUTER and L["Computer"] or ns.Short(name) end

	function M.Send(...)
		if ns.Comm and ns.Comm.Send then ns.Comm.Send("GUILD", { def.kind, ... }) end
	end

	function M.Stats(opp)
		local all = ns.db[def.stats] or {}
		ns.db[def.stats] = all
		all[opp] = all[opp] or { w = 0, l = 0, d = 0 }
		return all[opp]
	end

	-- outcome: "win", "loss" or "draw"; result: what the status line shows (defaults to outcome).
	function M.Finish(g, outcome, result)
		if g.state == "done" then return end
		g.state, g.outcome, g.result = "done", outcome, result or outcome
		local s = M.Stats(g.opp)
		if outcome == "win" then s.w = s.w + 1 elseif outcome == "loss" then s.l = s.l + 1 else s.d = s.d + 1 end
		if outcome == "win" and SOUNDKIT and SOUNDKIT.UI_GARRISON_MISSION_COMPLETE_ENCOUNTER_CHANCE then
			PlaySound(SOUNDKIT.UI_GARRISON_MISSION_COMPLETE_ENCOUNTER_CHANCE)
		end
	end

	-- Takes back a counted result (the other side's answers turned out not to match).
	function M.Void(g, result)
		local s = M.Stats(g.opp)
		if g.outcome == "win" then s.w = math.max(0, s.w - 1)
		elseif g.outcome == "loss" then s.l = math.max(0, s.l - 1)
		elseif g.outcome == "draw" then s.d = math.max(0, s.d - 1) end
		g.state, g.outcome, g.result = "done", nil, result
	end

	local function Digest(g) return def.Digest and tostring(def.Digest(g)) or "" end

	-- The current game, or a paused one, by id (and its place in M.saved).
	function M.Find(id)
		if M.game and M.game.id == id then return M.game end
		for i, g in ipairs(M.saved) do
			if g.id == id then return g, i end
		end
	end

	-- Every unfinished game of this type: the current one first, then the paused ones, newest first.
	function M.Unfinished()
		local list = {}
		if Kit.Unfinished(M.game) then list[1] = M.game end
		for i = #M.saved, 1, -1 do list[#list + 1] = M.saved[i] end
		return list
	end

	local function Pause(g, why)
		g.state, g.result, g.saved = "paused", why, ns.Now()
	end

	-- Puts the current game aside if it isn't finished, so another one can be played.
	local function Park()
		local g = M.game
		if not g then return end
		M.game = nil
		if Kit.Unfinished(g) then
			Pause(g)
			M.saved[#M.saved + 1] = g
			while #M.saved > SAVE_LIMIT do table.remove(M.saved, 1) end
		end
	end

	-- Makes room for a new or resumed game. A running game against the computer is
	-- thrown away when a new one starts (as before), but kept when an older game resumes.
	local function Clear(keepComputer)
		local g = M.game
		if not g then return end
		if g.state == "paused" or g.state == "resuming" or (keepComputer and g.state == "active" and g.opp == Kit.COMPUTER) then
			Park()
		else
			M.Quit()
		end
	end

	local function NewGame(opp, first, state, id)
		if not id then
			counter = counter + 1
			id = ("%s-%d-%d"):format(ns.Short(ns.Me()), ns.Now(), counter)
		end
		local g = { id = id, opp = opp, first = first, state = state, t = GetTime() }
		if def.NewGame then def.NewGame(g) end
		M.game = g
		return g
	end

	local function Start(g)
		g.state = "active"
		if def.OnStart then def.OnStart(g) end
	end

	local function Continue(g)
		g.state, g.result, g.asked = "active", nil, nil
		if def.OnResume then def.OnResume(g) end
	end

	function M.Busy()
		local g = M.game
		return g ~= nil and (g.state == "active" or g.state == "inviting" or g.state == "resuming") and g.opp ~= Kit.COMPUTER
	end

	-- Whether a paused game can be taken up now (nothing else against a member running).
	local function Free()
		return not M.Busy() and not (M.game and M.game.state == "invited")
	end
	M.Free = Free

	function M.PlayComputer()
		Clear()
		M.computerFirst = not M.computerFirst -- the computer starts every other game
		Start(NewGame(Kit.COMPUTER, not M.computerFirst, "active"))
		M.Refresh()
	end

	function M.Invite(name)
		if not name or name == ns.Me() then return end
		Clear()
		local g = NewGame(name, true, "inviting")
		M.Send("I", g.id, name)
		M.Refresh()
		C_Timer.After(INVITE_TTL, function()
			if M.game == g and g.state == "inviting" then
				g.state, g.result = "done", "expired"
				M.Refresh()
			end
		end)
	end

	function M.Accept()
		local g = M.game
		if not (g and g.state == "invited") then return end
		M.Send("A", g.id)
		Start(g)
		M.Refresh()
	end

	function M.Decline()
		local g = M.game
		if not (g and g.state == "invited") then return end
		M.Send("D", g.id, "no")
		M.game = nil
		M.Refresh()
	end

	-- Gives up a game against a member (a loss); a game against the computer is just dropped.
	local function GiveUp(g)
		if g.opp ~= Kit.COMPUTER then
			M.Send("Q", g.id)
			if Kit.Unfinished(g) then M.Finish(g, "loss") end -- giving up counts as a loss
		end
	end

	function M.Quit()
		local g = M.game
		if not g then return end
		if g.state == "inviting" then
			M.Send("Q", g.id)
		elseif Kit.Unfinished(g) then
			GiveUp(g)
		elseif g.state == "invited" then
			M.Send("D", g.id, "no")
		end
		if def.OnQuit then def.OnQuit(g) end
		M.game = nil
	end

	-- Gives up (or drops) any unfinished game, current or paused.
	function M.Abandon(id)
		local g, i = M.Find(id)
		if not g then return end
		if g == M.game then
			M.Quit()
		else
			GiveUp(g)
			table.remove(M.saved, i)
		end
		M.Refresh()
	end

	-- Takes up a paused game again. Against a member, their client is asked to continue
	-- it; it says yes by itself if it has the same game and isn't playing another one.
	-- quiet: started by the addon itself (don't open the window).
	function M.Resume(id, quiet)
		local g, i = M.Find(id)
		if not (g and g.state == "paused") then return end
		if not Free() then
			if not quiet then ns.Print(L["Finish your current game first."]) end
			return
		end
		if i then
			table.remove(M.saved, i)
			Clear(true)
			M.game = g
		end
		if g.opp == Kit.COMPUTER then
			Continue(g)
		elseif not Reachable(g.opp) then
			g.result = "offline"
		else
			g.state, g.result, g.asked = "resuming", nil, GetTime()
			M.Send("U", g.id, g.opp, Digest(g))
			C_Timer.After(RESUME_TTL, function()
				if g.state == "resuming" then
					Pause(g, "noanswer")
					M.Refresh()
				end
			end)
		end
		if quiet then M.Refresh() else M.Show() end
		return true
	end

	-- Their client asks to continue a paused game with me.
	local function OnResume(sender, id, digest)
		local g, i = M.Find(id)
		if not (g and g.opp == sender and Kit.Unfinished(g)) then
			M.Send("D", id, "gone")
			return
		end
		if Digest(g) ~= digest and not (def.Close and def.Close(g, digest)) then
			M.Send("D", id, "mismatch")
			if i then table.remove(M.saved, i) end
			g.state, g.result = "done", "mismatch"
			return
		end
		if i then
			if not Free() then
				M.Send("D", id, "busy")
				return
			end
			table.remove(M.saved, i)
			Clear(true)
			M.game = g
		end
		M.Send("A", id)
		Continue(g)
		if SOUNDKIT and SOUNDKIT.READY_CHECK then PlaySound(SOUNDKIT.READY_CHECK) end
		ns.Print((L["Your %s game with %s continues. %s"]):format(def.name, ns.Short(sender), def.slash))
	end

	function M.OnMessage(sender, r)
		local sub, id, me = r[2], r[3], ns.Me()
		if type(sub) ~= "string" or type(id) ~= "string" or #id > 64 then return end
		local g = M.game
		if sub == "I" then
			if r[4] ~= me then return end
			if M.Busy() or (g and g.state == "invited") then
				M.Send("D", id, "busy")
				return
			end
			Clear(true)
			local invited = NewGame(sender, false, "invited", id)
			if SOUNDKIT and SOUNDKIT.READY_CHECK then PlaySound(SOUNDKIT.READY_CHECK) end
			ns.Print((def.invitedText):format(ns.Short(sender)))
			if not InCombatLockdown() then M.Show() end
			C_Timer.After(INVITE_TTL, function()
				if M.game == invited and invited.state == "invited" then M.game = nil; M.Refresh() end
			end)
			M.Refresh()
			return
		end
		if sub == "U" then
			if r[4] ~= me or type(r[5]) ~= "string" then return end
			OnResume(sender, id, r[5])
			M.Refresh()
			return
		end
		if sub == "Q" then
			-- They gave up: also a paused game of ours that isn't the current one.
			local q, i = M.Find(id)
			if q and i and q.opp == sender then
				M.Finish(q, "win", "oppquit")
				table.remove(M.saved, i)
				ns.Print((L["%s gave up your %s game. You win!"]):format(ns.Short(sender), def.name))
				M.Refresh()
				return
			end
		end
		if not (g and g.id == id and g.opp == sender) then return end
		if sub == "A" then
			if g.state == "inviting" then
				if SOUNDKIT and SOUNDKIT.READY_CHECK then PlaySound(SOUNDKIT.READY_CHECK) end
				Start(g)
			elseif g.state == "resuming" then
				Continue(g)
				if SOUNDKIT and SOUNDKIT.READY_CHECK then PlaySound(SOUNDKIT.READY_CHECK) end
			else
				return
			end
		elseif sub == "D" then
			if g.state == "inviting" then
				g.state, g.result = "done", r[4] == "busy" and "busy" or "declined"
			elseif g.state == "resuming" then
				if r[4] == "busy" then Pause(g, "busy")
				else g.state, g.result = "done", r[4] == "mismatch" and "mismatch" or "gone" end
			else
				return
			end
		elseif sub == "Q" then
			if Kit.Unfinished(g) then M.Finish(g, "win", "oppquit")
			elseif g.state == "invited" then M.game = nil end
		elseif (g.state == "active" or g.state == "done") and def.OnRecord then -- "done": end-of-game reveals
			def.OnRecord(g, sub, r)
		end
		M.Refresh()
	end

	-- Roster changes. The opponent went offline mid-game: the game pauses (an unanswered
	-- invite ends). A paused opponent is back: ask them to continue.
	function M.CheckOpponent()
		local g = M.game
		if not g or g.opp == Kit.COMPUTER then return end
		local info = ns.roster[g.opp]
		local gone = info and not info.online
		if gone and g.state == "inviting" then
			g.state, g.result = "done", "left"
			M.Refresh()
		elseif gone and (g.state == "active" or g.state == "resuming") then
			Pause(g, "offline")
			M.Refresh()
		elseif g.state == "paused" and (g.result == nil or g.result == "offline") and Reachable(g.opp)
			and (not g.asked or GetTime() - g.asked >= RETRY) then
			M.Resume(g.id, true)
		end
	end

	---------------------------------------------------------------------------
	-- Window
	---------------------------------------------------------------------------
	function M.StatusText(g)
		if not g then return L["Play the computer or challenge a guild member."] end
		local opp = M.Short(g.opp)
		if g.state == "inviting" then return (L["Waiting for %s to accept..."]):format(opp) end
		if g.state == "invited" then return (L["%s challenges you."]):format(opp) end
		if g.state == "active" then return def.ActiveText(g) end
		if g.state == "resuming" then return (L["Asking %s to continue..."]):format(opp) end
		local r = g.result
		if g.state == "paused" then
			if g.opp == Kit.COMPUTER then return L["Game paused."] end
			if r == "busy" then return (L["%s is playing another game. Resume later."]):format(opp) end
			if r == "noanswer" then return (L["%s didn't answer. Resume later."]):format(opp) end
			if not Reachable(g.opp) then return (L["Paused: %s is offline. It continues when they're back."]):format(opp) end
			return L["Game paused."]
		end
		if r == "draw" then return L["Draw."] end
		if r == "expired" then return (L["%s didn't answer."]):format(opp) end
		if r == "declined" then return (L["%s declined."]):format(opp) end
		if r == "busy" then return (L["%s is already playing."]):format(opp) end
		if r == "left" then return (L["%s went offline."]):format(opp) end
		if r == "gone" then return (L["%s no longer has this game. Not counted."]):format(opp) end
		if r == "mismatch" then return (L["This game no longer matches %s's. Not counted."]):format(opp) end
		if r == "cheat" then return RED_FONT_COLOR:WrapTextInColorCode((L["%s's answers don't match their hidden choice. Not counted."]):format(opp)) end
		if r == "oppquit" then return GREEN_FONT_COLOR:WrapTextInColorCode((L["%s gave up. You win!"]):format(opp)) end
		if r == "win" then return GREEN_FONT_COLOR:WrapTextInColorCode(L["You win!"]) end
		return RED_FONT_COLOR:WrapTextInColorCode((L["%s wins."]):format(opp))
	end

	local function Opponents()
		local list = {}
		for _, name in ipairs(ns.Comm.OnlinePeerNames and ns.Comm.OnlinePeerNames() or {}) do list[#list + 1] = name end
		table.sort(list, function(a, b) return ns.Short(a) < ns.Short(b) end)
		return list
	end
	M.Opponents = Opponents

	function M.Build()
		if M.frame then return M.frame end
		local W = ns.W
		local f = CreateFrame("Frame", def.frameName, UIParent, "BasicFrameTemplateWithInset")
		f:SetSize(def.width, def.height)
		f:SetPoint("CENTER", 300, 0)
		f:SetFrameStrata("MEDIUM")
		f:SetToplevel(true)
		f:EnableMouse(true)
		f:SetMovable(true)
		f:SetClampedToScreen(true)
		f:RegisterForDrag("LeftButton")
		f:SetScript("OnDragStart", f.StartMoving)
		f:SetScript("OnDragStop", f.StopMovingOrSizing)
		f:Hide()
		ns.SpecialFrame(def.frameName) -- Escape closes it, like other windows
		if type(f.TitleText) == "table" then f.TitleText:SetText(def.title) end

		f.status = f:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
		f.status:SetPoint("TOPLEFT", 14, -30)
		f.status:SetPoint("TOPRIGHT", -14, -30)
		f.status:SetHeight(30)
		f.status:SetJustifyH("CENTER")

		f.record = f:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
		f.record:SetPoint("BOTTOM", 0, 66)

		f.vsComputer = W.Button(f, L["Computer"], 80)
		f.vsComputer:SetPoint("BOTTOMLEFT", 14, 40)
		f.vsComputer:SetScript("OnClick", function() M.PlayComputer() end)
		f.vsGuild = W.Dropdown(f, 104)
		f.vsGuild:SetPoint("LEFT", f.vsComputer, "RIGHT", 6, 0)
		f.vsGuild:SetDefaultText(L["Challenge..."])
		f.vsGuild:SetupMenu(function(_, root)
			local list = Opponents()
			if #list == 0 then
				root:CreateTitle(L["Nobody online with the addon"])
				return
			end
			for _, name in ipairs(list) do
				root:CreateButton(ns.ColoredName(name), function() M.Invite(name) end)
			end
		end)

		f.accept = W.Button(f, ACCEPT or "Accept", 90)
		f.accept:SetPoint("BOTTOMLEFT", 14, 12)
		f.accept:SetScript("OnClick", function() M.Accept() end)
		f.decline = W.Button(f, DECLINE or "Decline", 90)
		f.decline:SetPoint("LEFT", f.accept, "RIGHT", 6, 0)
		f.decline:SetScript("OnClick", function() M.Decline() end)
		f.quit = W.Button(f, L["Give up"], 90)
		f.quit:SetPoint("BOTTOMLEFT", 14, 12)
		f.quit:SetScript("OnClick", function() M.Quit(); M.Refresh() end)
		f.resume = W.Button(f, L["Resume"], 90)
		f.resume:SetPoint("LEFT", f.quit, "RIGHT", 6, 0)
		f.resume:SetScript("OnClick", function() if M.game then M.Resume(M.game.id) end end)
		f.again = W.Button(f, L["Play again"], 90)
		f.again:SetPoint("BOTTOMLEFT", 14, 12)
		f.again:SetScript("OnClick", function()
			local g = M.game
			if not g then return end
			if g.opp == Kit.COMPUTER then M.PlayComputer() else M.Invite(g.opp) end
		end)
		def.Build(f)
		M.frame = f
		return f
	end

	function M.Refresh()
		Kit.Changed()
		local f = M.frame
		if not (f and f:IsShown()) then return end
		local g = M.game
		f.status:SetText(M.StatusText(g))
		if g then
			local s = M.Stats(g.opp)
			f.record:SetText((L["vs %s: %d won, %d lost, %d drawn"]):format(M.Short(g.opp), s.w, s.l, s.d))
		else
			local n = #M.saved
			f.record:SetText(n > 0 and (L["Unfinished games: %d (Starhall, Games tab)"]):format(n) or "")
		end
		local state = g and g.state
		-- Starting another game would end this one: only offered when nothing is running
		-- (a paused game is kept, and can be resumed from the Games tab).
		local free = not (state == "active" or state == "inviting" or state == "invited" or state == "resuming")
		local vsComputer = g and g.opp == Kit.COMPUTER and state == "active"
		f.vsComputer:SetShown(free or vsComputer or false)
		f.vsGuild:SetShown(free or vsComputer or false)
		f.accept:SetShown(state == "invited")
		f.decline:SetShown(state == "invited")
		f.quit:SetShown(state == "active" or state == "inviting" or state == "paused" or state == "resuming")
		f.quit:SetText(state == "inviting" and (CANCEL or "Cancel") or L["Give up"])
		f.resume:SetShown(state == "paused")
		f.again:SetShown(g ~= nil and state == "done" and g.result ~= "left")
		def.Draw(f, g)
	end

	function M.Show()
		local f = M.Build()
		f:Show()
		M.Refresh()
	end

	function M.Toggle()
		local f = M.Build()
		if f:IsShown() then f:Hide() else M.Show() end
	end
end

-- Opens a mini-game by its slash name.
function Kit.Open(name)
	local game = ({ ttt = ns.TTT, tictactoe = ns.TTT, ships = ns.Ships, battleships = ns.Ships, rps = ns.RPS })[name]
	if game then game.Toggle() end
	return game ~= nil
end

---------------------------------------------------------------------------
-- Unfinished games between sessions
---------------------------------------------------------------------------
-- Every unfinished game of every type: { M = module, g = game }, current ones first.
function Kit.AllUnfinished()
	local out = {}
	for _, M in ipairs(Kit.games) do
		for _, g in ipairs(M.Unfinished()) do out[#out + 1] = { M = M, g = g } end
	end
	table.sort(out, function(a, b)
		local ca, cb = a.g == a.M.game, b.g == b.M.game
		if ca ~= cb then return ca end
		return (a.g.saved or 0) > (b.g.saved or 0)
	end)
	return out
end

-- Writes the unfinished games to StarhallDB (at logout and /reload).
function Kit.Save()
	if not (Kit.loaded and ns.db) then return end
	local me = ns.Me()
	if not me then return end
	local list, now = {}, ns.Now()
	for _, M in ipairs(Kit.games) do
		for _, g in ipairs(M.Unfinished()) do
			local copy = {}
			for k, v in pairs(g) do copy[k] = v end
			copy.state, copy.result, copy.asked, copy.t = "paused", nil, nil, nil
			copy.kind, copy.saved = M.def.kind, g.saved or now
			list[#list + 1] = copy
		end
	end
	ns.db.savedGames = ns.db.savedGames or {}
	ns.db.savedGames[me] = #list > 0 and list or nil
end

-- Reads them back at login (paused) and says so once.
function Kit.Load()
	Kit.loaded = true
	local all, me = ns.db.savedGames, ns.Me()
	local list = type(all) == "table" and me and all[me]
	if type(list) ~= "table" then return end
	local byKind = {}
	for _, M in ipairs(Kit.games) do byKind[M.def.kind] = M end
	local n = 0
	for _, g in ipairs(list) do
		local M = type(g) == "table" and byKind[g.kind]
		if M and type(g.id) == "string" and type(g.opp) == "string" and #M.saved < SAVE_LIMIT then
			g.kind, g.state, g.t = nil, "paused", GetTime()
			M.saved[#M.saved + 1] = g
			n = n + 1
		end
	end
	if n > 0 then
		ns.Print((L["You have %d unfinished mini-games. Starhall, Games tab: Unfinished mini-games."]):format(n))
	end
end

function Kit.Init()
	Kit.Load()
	local f = CreateFrame("Frame")
	f:RegisterEvent("PLAYER_LOGOUT")
	f:SetScript("OnEvent", Kit.Save)
	-- A paused game against someone who is online right now: ask them to continue
	-- (their client still has it running if they never saw us leave, e.g. a quick /reload).
	C_Timer.After(15, function()
		for _, M in ipairs(Kit.games) do
			if not M.game then
				local g = M.saved[#M.saved]
				if g and g.opp ~= Kit.COMPUTER and Reachable(g.opp) then M.Resume(g.id, true) end
			end
		end
	end)
end
