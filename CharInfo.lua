local _, ns = ...
local L = ns.L

-- "Character details": values about the current character that the game knows but the
-- character pane doesn't show (or shows only in tooltips): hit, weapon skill, defense,
-- armor reduction, resistances, regen while casting, run speed... Shown as a page in the
-- addon's settings (Esc > Options > AddOns > Starhall > Character details).
--
-- Every value is read with pcall and skipped when this client lacks the function, so the
-- page only lists what WoW Forever really provides.
local CI = {}
ns.CharInfo = CI

local function Call(fn, ...)
	if type(fn) ~= "function" then return nil end
	local r = { pcall(fn, ...) }
	if not r[1] then return nil end
	return unpack(r, 2)
end
-- Values the game keeps secret (in combat, on newer clients) can't be compared or printed: skipped too.
local readable = canaccessvalue or function(v) return not (issecretvalue and issecretvalue(v)) end
local function Num(v) return type(v) == "number" and readable(v) and v == v and v or nil end -- drop nil/NaN/secret
local function Pct(v) v = Num(v); return v and ("%.2f%%"):format(v) or nil end

-- Classic armor formula for an attacker of level 60 and above.
function CI.ArmorReduction(armor, level)
	local k = 467.5 * level - 22167.5
	if armor <= 0 then return 0 end
	return math.min(75, armor / (armor + k) * 100)
end

-- Rows: { header = "..." } or { label, value, tip }.
function CI.Collect()
	local rows = {}
	local function Header(text) rows[#rows + 1] = { header = text } end
	local function Add(label, value, tip) if value then rows[#rows + 1] = { label, value, tip } end end
	local unit = "player"

	-- Melee
	Header(MELEE or L["Melee"])
	Add(L["Hit chance bonus"], Pct(Call(GetHitModifier)), L["From gear, talents and buffs. Lowers the chance to miss."])
	Add(L["Critical strike chance"], Pct(Call(GetCritChance)))
	local mb, mm, ob, om = Call(UnitAttackBothHands, unit)
	if Num(mb) then
		local main = ("%d"):format(mb + (Num(mm) or 0))
		if Num(ob) and ob > 0 then main = main .. (" / %d"):format(ob + (Num(om) or 0)) end
		Add(L["Weapon skill"], main, L["Main hand / off hand. Higher weapon skill means fewer misses and weaker glancing blows against higher-level enemies."])
	end
	local ms, os_ = Call(UnitAttackSpeed, unit)
	if Num(ms) then Add(L["Attack speed"], Num(os_) and ("%.2f s / %.2f s"):format(ms, os_) or ("%.2f s"):format(ms)) end
	local apBase, apPos, apNeg = Call(UnitAttackPower, unit)
	if Num(apBase) then Add(STAT_ATTACK_POWER or L["Attack power"], ("%d"):format(apBase + (Num(apPos) or 0) + (Num(apNeg) or 0))) end
	local expertise = Num(Call(GetExpertise))
	Add(L["Expertise"], expertise and ("%d"):format(expertise) or nil)
	Add(L["Armor penetration"], Pct(Call(GetArmorPenetration)))

	-- Ranged (only for characters with a ranged weapon skill)
	local rBase, rMod = Call(UnitRangedAttack, unit)
	if Num(rBase) and rBase > 0 then
		Header(RANGED or L["Ranged"])
		Add(L["Weapon skill"], ("%d"):format(rBase + (Num(rMod) or 0)))
		Add(L["Critical strike chance"], Pct(Call(GetRangedCritChance)))
		local rs = Call(UnitRangedDamage, unit)
		if Num(rs) and rs > 0 then Add(L["Attack speed"], ("%.2f s"):format(rs)) end
	end

	-- Spells
	Header(SPELLS or L["Spells"])
	Add(L["Spell hit chance bonus"], Pct(Call(GetSpellHitModifier)), L["From gear, talents and buffs. Lowers the chance that a spell misses or is resisted."])
	local crit, dmg = nil, nil
	for school = 2, 7 do
		local c, d = Num(Call(GetSpellCritChance, school)), Num(Call(GetSpellBonusDamage, school))
		if c and (not crit or c > crit) then crit = c end
		if d and (not dmg or d > dmg) then dmg = d end
	end
	Add(L["Spell critical strike chance"], Pct(crit), L["Highest of all spell schools."])
	Add(L["Spell damage"], dmg and ("%d"):format(dmg) or nil, L["Highest of all spell schools."])
	local heal = Num(Call(GetSpellBonusHealing))
	Add(L["Bonus healing"], heal and ("%d"):format(heal) or nil)
	local pen = Num(Call(GetSpellPenetration))
	Add(L["Spell penetration"], pen and pen > 0 and ("%d"):format(pen) or nil)
	Add(L["Haste"], Pct(Call(GetHaste)))
	local powerType = Call(UnitPowerType, unit)
	if powerType == 0 then
		local base, casting = Call(GetManaRegen)
		if Num(base) then
			Add(L["Mana regeneration"], (L["%d per 5 s (%d while casting)"]):format(base * 5, (Num(casting) or 0) * 5),
				L["'While casting' is what you get inside the five-second rule."])
		end
	end

	-- Defense
	Header(DEFENSE or L["Defense"])
	local dBase, dMod = Call(UnitDefense, unit)
	if Num(dBase) then
		Add(DEFENSE or L["Defense"], ("%d"):format(dBase + (Num(dMod) or 0)),
			L["Higher defense lowers the chance that enemies hit you or land critical strikes."])
	end
	Add(L["Dodge chance"], Pct(Call(GetDodgeChance)))
	Add(L["Parry chance"], Pct(Call(GetParryChance)))
	Add(L["Block chance"], Pct(Call(GetBlockChance)))
	local _, armor = Call(UnitArmor, unit)
	if Num(armor) then
		Add(L["Armor reduction vs. level 63"], ("%.1f%%"):format(CI.ArmorReduction(armor, 63)),
			(L["Estimate with the classic armor formula: physical damage from a level 63 boss is reduced by this much (%d armor)."]):format(armor))
	end

	-- Resistances, with the game's own school names
	Header(RESISTANCE_LABEL or L["Resistances"])
	for i = 2, 6 do
		local _, total = Call(UnitResistance, unit, i)
		local name = _G["RESISTANCE" .. i .. "_NAME"]
		if Num(total) and type(name) == "string" then Add(name, ("%d"):format(total)) end
	end

	-- Other
	Header(OTHER or L["Other"])
	local _, run = Call(GetUnitSpeed, unit)
	if Num(run) and run > 0 then Add(L["Run speed"], ("%d%%"):format(math.floor(run / 7 * 100 + 0.5))) end
	local overall, equipped = Call(GetAverageItemLevel)
	if Num(equipped) then Add(L["Item level (equipped / best in bags)"], ("%.1f / %.1f"):format(equipped, Num(overall) or equipped)) end
	local lowest, sum, n = nil, 0, 0
	for slot = 1, 19 do
		local cur, max = Call(GetInventoryItemDurability, slot)
		if Num(cur) and Num(max) and max > 0 then
			local p = cur / max * 100
			lowest = (not lowest or p < lowest) and p or lowest
			sum, n = sum + p, n + 1
		end
	end
	if n > 0 then Add(DURABILITY or L["Durability"], (L["%d%% average, lowest item %d%%"]):format(sum / n, lowest)) end
	local maxLevel = Num(Call(GetMaxLevelForPlayerExpansion)) or 60
	local level = Num(Call(UnitLevel, unit))
	if level and level < maxLevel then
		local rested, xpMax = Num(Call(GetXPExhaustion)), Num(Call(UnitXPMax, unit))
		if rested and xpMax and xpMax > 0 then Add(L["Rested experience"], ("%d (%d%%)"):format(rested, rested / xpMax * 100)) end
	end
	-- Drop headers with nothing under them.
	local out = {}
	for i, r in ipairs(rows) do
		if not (r.header and (not rows[i + 1] or rows[i + 1].header)) then out[#out + 1] = r end
	end
	return out
end

---------------------------------------------------------------------------
-- Settings page
---------------------------------------------------------------------------
local LINE = 17

function CI.BuildPanel()
	local f = CreateFrame("Frame")
	f:Hide()
	f.title = f:CreateFontString(nil, "ARTWORK", "GameFontHighlightHuge")
	f.title:SetPoint("TOPLEFT", 10, -10)
	f.title:SetText(L["Character details"])
	f.sub = f:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	f.sub:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -6)
	f.sub:SetPoint("RIGHT", -20, 0)
	f.sub:SetJustifyH("LEFT")
	f.sub:SetText(L["Values the game knows about this character but doesn't show on the character pane. Hover a line for details. They update while this page is open."])
	f.lines = {}

	local function Line(i)
		local l = f.lines[i]
		if l then return l end
		---@class StarhallInfoLine: Frame
		---@field tip string? tooltip text
		l = CreateFrame("Frame", nil, f)
		l:SetHeight(LINE)
		l.label = l:CreateFontString(nil, "ARTWORK", "GameFontNormal")
		l.label:SetPoint("LEFT")
		l.value = l:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
		l.value:SetPoint("LEFT", 230, 0)
		l:SetScript("OnEnter", function(self)
			if not self.tip then return end
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(self.label:GetText(), 1, 1, 1)
			GameTooltip:AddLine(self.tip, nil, nil, nil, true)
			GameTooltip:Show()
		end)
		l:SetScript("OnLeave", GameTooltip_Hide)
		f.lines[i] = l
		return l
	end

	function f.Refresh()
		local rows = CI.Collect()
		local col, y, top = 0, 0, -66
		local perColumn = math.ceil(#rows / 2) + 1
		for i, r in ipairs(rows) do
			-- Two columns; a header never ends a column.
			if col == 0 and y >= perColumn and r.header then col, y = 1, 0 end
			local l = Line(i)
			l:ClearAllPoints()
			l:SetPoint("TOPLEFT", 14 + col * 330, top - y * LINE - (r.header and y > 0 and 6 or 0))
			l:SetWidth(320)
			if r.header then
				l.label:SetFontObject(GameFontNormalLarge)
				l.label:SetText(r.header)
				l.value:SetText("")
				l.tip = nil
				y = y + 1.4
			else
				l.label:SetFontObject(GameFontNormal)
				l.label:SetText(r[1])
				l.value:SetText(r[2])
				l.tip = r[3]
				y = y + 1
			end
			l:Show()
		end
		for i = #rows + 1, #f.lines do f.lines[i]:Hide() end
	end

	f:SetScript("OnShow", function()
		f.Refresh()
		f.ticker = C_Timer.NewTicker(1, f.Refresh)
	end)
	f:SetScript("OnHide", function()
		if f.ticker then f.ticker:Cancel(); f.ticker = nil end
	end)
	return f
end
