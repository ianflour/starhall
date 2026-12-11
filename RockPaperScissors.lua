local _, ns = ...
local L = ns.L
local Kit = ns.GameKit

-- Rock paper scissors, best of three (draws are replayed), against the computer or a
-- guild member. The guild channel is readable by everyone, so a pick is first sent as a
-- salted hash and only revealed once both sides have committed (Comm record "R"):
--   R C id round hash          my pick for this round, hidden
--   R V id round pick salt     revealed after I saw their hash; checked against it
-- (plus the shared invite records, see Games.lua).
local WIN_AT = 2
local PICKS = { "r", "p", "s" }
local BEATS = { r = "s", p = "r", s = "p" }
local NAME = { r = "Rock", p = "Paper", s = "Scissors" }

---@class StarhallRPS: StarhallGame
local RPS = {}
ns.RPS = RPS
local function Commit(g, round, pick, salt) return Kit.Hash(g.id .. ":" .. round .. ":" .. pick .. ":" .. salt) end

-- "win", "loss" or "draw" for my pick against theirs.
local function Judge(mine, theirs)
	if mine == theirs then return "draw" end
	return BEATS[mine] == theirs and "win" or "loss"
end

local function NewRound(g)
	g.pick, g.salt, g.theirHash, g.theirPick, g.revealed = nil, nil, nil, nil, nil
end

local function Resolve(g)
	if not (g.pick and g.theirPick) then return end
	local w = Judge(g.pick, g.theirPick)
	g.last = { mine = g.pick, theirs = g.theirPick, w = w }
	if w == "win" then g.me = g.me + 1 elseif w == "loss" then g.them = g.them + 1 end
	g.round = g.round + 1
	NewRound(g)
	if g.me >= WIN_AT then RPS.Finish(g, "win")
	elseif g.them >= WIN_AT then RPS.Finish(g, "loss") end
end

local function TryReveal(g)
	if g.pick and g.theirHash and not g.revealed then
		g.revealed = true
		RPS.Send("V", g.id, g.round, g.pick, g.salt)
	end
	if g.revealed then Resolve(g) end
end

Kit.New(RPS, {
	kind = "R",
	name = L["Rock paper scissors"],
	slash = "/starhall rps",
	stats = "rpsStats",
	frameName = "StarhallRockPaperScissors",
	title = L["Rock paper scissors"],
	width = 300,
	height = 262,
	invitedText = L["%s challenges you to rock paper scissors. /starhall rps to answer."],

	NewGame = function(g)
		g.round, g.me, g.them = 1, 0, 0
		NewRound(g)
	end,

	Digest = function(g) return g.round .. ":" .. g.me .. ":" .. g.them end,

	-- Picks made before the pause are dropped: the round is played again.
	OnResume = function(g) NewRound(g) end,

	Progress = function(g) return (L["You %d : %d %s"]):format(g.me, g.them, RPS.Short(g.opp)) end,

	OnRecord = function(g, sub, r)
		if g.state ~= "active" or r[4] ~= g.round then return end
		if sub == "C" then
			if g.theirHash or type(r[5]) ~= "string" or #r[5] > 32 then return end
			g.theirHash = r[5]
			TryReveal(g)
		elseif sub == "V" then
			local pick, salt = r[5], r[6]
			if g.theirPick or not g.theirHash or not BEATS[pick] or type(salt) ~= "string" or #salt > 32 then return end
			if Commit(g, g.round, pick, salt) ~= g.theirHash then
				g.state, g.result = "done", "cheat"
				return
			end
			g.theirPick = pick
			TryReveal(g)
		end
	end,

	ActiveText = function(g)
		if not g.pick then return (L["Round %d: pick one."]):format(g.round) end
		return (L["Waiting for %s..."]):format(RPS.Short(g.opp))
	end,

	Build = function(f)
		local W = ns.W
		f.score = f:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
		f.score:SetPoint("TOP", 0, -64)
		f.picks = {}
		for i, p in ipairs(PICKS) do
			local b = W.Button(f, L[NAME[p]], 84)
			b:SetPoint("TOPLEFT", 16 + (i - 1) * 90, -96)
			b:SetScript("OnClick", function() RPS.Pick(p) end)
			f.picks[p] = b
		end
		f.last = f:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
		f.last:SetPoint("TOPLEFT", 14, -132)
		f.last:SetPoint("TOPRIGHT", -14, -132)
		f.last:SetHeight(40)
		f.last:SetJustifyH("CENTER")
	end,

	Draw = function(f, g)
		local playing = g and g.state == "active"
		f.score:SetText(g and g.round and (L["You %d : %d %s"]):format(g.me, g.them, RPS.Short(g.opp)) or "")
		for p, b in pairs(f.picks) do
			b:SetEnabled(playing and not g.pick or false)
			b:SetText((g and g.pick == p) and ("|cff40ff40" .. L[NAME[p]] .. "|r") or L[NAME[p]])
		end
		local last = g and g.last
		if last then
			local verdict = last.w == "win" and GREEN_FONT_COLOR:WrapTextInColorCode(L["You take the round."])
				or last.w == "loss" and RED_FONT_COLOR:WrapTextInColorCode((L["%s takes the round."]):format(RPS.Short(g.opp)))
				or L["Same pick: replay."]
			f.last:SetText((L["%s against %s"]):format(L[NAME[last.mine]], L[NAME[last.theirs]]) .. "\n" .. verdict)
		else
			f.last:SetText(g and g.state == "active" and (L["First to %d round wins."]):format(WIN_AT) or "")
		end
	end,
})
RPS.Judge = Judge
RPS.Commit = Commit

function RPS.Pick(pick)
	local g = RPS.game
	if not (g and g.state == "active" and not g.pick and BEATS[pick]) then return end
	g.pick = pick
	if g.opp == Kit.COMPUTER then
		g.theirPick = PICKS[math.random(3)]
		Resolve(g)
	else
		g.salt = Kit.Salt()
		RPS.Send("C", g.id, g.round, Commit(g, g.round, pick, g.salt))
		TryReveal(g)
	end
	RPS.Refresh()
end

function RPS.Init()
	ns.On("DATA", RPS.CheckOpponent) -- roster changes (someone went offline)
end
