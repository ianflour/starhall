local _, ns = ...
local L = ns.L

-- Auction house: search for an item (with Auctionator when it is installed, else the game's
-- own auction house) and the last known price of an item. Prices come from Auctionator's
-- scans first; without it, from what the player's own searches showed (saved per account).
local AH = {}
ns.AH = AH

local CALLER = "Starhall"
local KEEP_DAYS = 30

local function API()
	local a = rawget(_G, "Auctionator") -- another addon: nil when not installed
	return type(a) == "table" and type(a.API) == "table" and type(a.API.v1) == "table" and a.API.v1 or nil
end
AH.Auctionator = function() return API() ~= nil end

function AH.IsOpen() return AH.open == true end

-- Copper as gold/silver/copper with coin icons. Copper is left out from 1 gold up.
local GOLD = "|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t"
local SILVER = "|TInterface\\MoneyFrame\\UI-SilverIcon:0:0:2:0|t"
local COPPER = "|TInterface\\MoneyFrame\\UI-CopperIcon:0:0:2:0|t"
function AH.Money(copper)
	copper = math.floor(copper or 0)
	local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
	local out = {}
	if g > 0 then out[#out + 1] = g .. GOLD end
	if s > 0 then out[#out + 1] = s .. SILVER end
	if g == 0 and (c > 0 or s == 0) then out[#out + 1] = c .. COPPER end
	return table.concat(out, " ")
end

local function Saved()
	if not ns.db then return nil end
	ns.db.ahPrices = ns.db.ahPrices or {}
	return ns.db.ahPrices
end

-- Price of one item in copper, and where it came from ("Auctionator" or nil for own searches).
function AH.Price(item)
	if not item or item <= 0 then return nil end
	local api = API()
	if api and api.GetAuctionPriceByItemID then
		local ok, price = pcall(api.GetAuctionPriceByItemID, CALLER, item)
		if ok and type(price) == "number" and price > 0 then return price, "Auctionator" end
	end
	local saved = Saved()
	local e = saved and saved[item]
	if type(e) == "table" and type(e[1]) == "number" then return e[1], nil end
	return nil
end

local changed = false
local function Changed()
	if changed then return end
	changed = true
	C_Timer.After(0.5, function() changed = false; ns.Fire("AH") end)
end

local function Record(item, price)
	local saved = Saved()
	if not (saved and type(item) == "number" and type(price) == "number" and price > 0) then return end
	local now = time()
	local e = saved[item]
	-- One search can list an item several times (item levels): keep the lowest of this minute.
	if e and now - (e[2] or 0) < 60 and e[1] <= price then return end
	saved[item] = { price, now }
	Changed()
end
AH.Record = Record -- tests

local function Prune()
	local saved = Saved()
	if not saved then return end
	local old = time() - KEEP_DAYS * 86400
	for item, e in pairs(saved) do
		if type(e) ~= "table" or (e[2] or 0) < old then saved[item] = nil end
	end
end

-- Search the auction house for an item, or several (Auctionator shows them as one list).
function AH.Search(items)
	if not AH.IsOpen() then return false end
	if type(items) == "number" then items = { items } end
	local names = {}
	for _, item in ipairs(items) do
		local name = ns.ItemName(item)
		if name then names[#names + 1] = name end
	end
	if #names == 0 then return false end
	local api = API()
	if api and api.MultiSearchExact and pcall(api.MultiSearchExact, CALLER, names) then return true end
	local f = AuctionHouseFrame
	if not (f and f.SearchBar and f.SetSearchText) then return false end
	if C_AuctionHouse and C_AuctionHouse.IsThrottledMessageSystemReady and not C_AuctionHouse.IsThrottledMessageSystemReady() then
		return false
	end
	if f.SetDisplayMode and AuctionHouseFrameDisplayMode then f:SetDisplayMode(AuctionHouseFrameDisplayMode.Buy) end
	local cats = f.GetCategoriesList and f:GetCategoriesList()
	if cats and cats.SetSelectedCategory then cats:SetSelectedCategory(nil) end
	f:SetSearchText(names[1])
	f.SearchBar:StartSearch()
	return true
end

-- Tooltip lines for an item's price: "Auction house: 1g each" (+ where it came from).
function AH.TooltipLines(item)
	local price, source = AH.Price(item)
	if not price then return nil end
	return (L["Auction house: %s each"]):format(AH.Money(price)), source and (L["Price from %s."]):format(source)
		or L["Price from your own auction house searches."]
end

---------------------------------------------------------------------------
-- Events: open/closed, and the prices the game's own auction house shows.
---------------------------------------------------------------------------
local function OnBrowse()
	local list = C_AuctionHouse and C_AuctionHouse.GetBrowseResults and C_AuctionHouse.GetBrowseResults()
	if type(list) ~= "table" then return end
	local low = {}
	for _, r in ipairs(list) do
		local id, price = r.itemKey and r.itemKey.itemID, r.minPrice
		if id and type(price) == "number" and price > 0 and (not low[id] or price < low[id]) then low[id] = price end
	end
	for id, price in pairs(low) do Record(id, price) end
end

function AH.Init()
	local f = CreateFrame("Frame")
	for _, e in ipairs({ "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED", "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED",
		"AUCTION_HOUSE_BROWSE_RESULTS_ADDED", "COMMODITY_SEARCH_RESULTS_UPDATED", "ITEM_SEARCH_RESULTS_UPDATED" }) do
		pcall(f.RegisterEvent, f, e)
	end
	f:SetScript("OnEvent", function(_, event, arg)
		if event == "AUCTION_HOUSE_SHOW" then
			AH.open = true
			Prune()
			ns.Fire("AH")
		elseif event == "AUCTION_HOUSE_CLOSED" then
			AH.open = false
			ns.Fire("AH")
		elseif event == "COMMODITY_SEARCH_RESULTS_UPDATED" then
			local r = C_AuctionHouse.GetCommoditySearchResultInfo and C_AuctionHouse.GetCommoditySearchResultInfo(arg, 1)
			if type(r) == "table" then Record(arg, r.unitPrice) end
		elseif event == "ITEM_SEARCH_RESULTS_UPDATED" then
			local r = type(arg) == "table" and C_AuctionHouse.GetItemSearchResultInfo and C_AuctionHouse.GetItemSearchResultInfo(arg, 1)
			if type(r) == "table" then Record(arg.itemID, r.buyoutAmount) end
		else
			OnBrowse()
		end
	end)
end
