-- Auction prices: what things go for at the auction house, remembered and
-- shown where it helps.
--   * a "Scan prices" button in the auction house's title bar reads the lowest
--     buyout of everything on offer (a minute or so); whatever you browse or
--     look up yourself is remembered too, without the button
--   * item tooltips get an "Auction" line with that price a piece, and how
--     many days old it is
--   * the professions window gets a line under a recipe's reagents: what the
--     reagents cost (the vendor's price where a vendor you've visited sells
--     them cheaper), what the product goes for, and what is left after the
--     auction house's cut
--   * on Blizzard's own sell tab the price is filled in when the game leaves
--     it empty: the lowest one on offer now, else the remembered one
-- No price history, no shopping lists, no selling of its own.
--
-- How: Blizzard's browse list gives, for every kind of item on offer, its
-- lowest price and how many there are. The scan asks for that list with an
-- empty search and keeps asking for the next part until it is whole, never
-- faster than the game's own message throttle allows; the same events carry
-- your own searches. Prices are kept per realm and faction, by item ID (gear
-- with a random suffix shares an ID: the cheapest of them counts), with the
-- day they were seen. Vendor prices are learned when a merchant's window
-- opens (unlimited stock only). The sell tab's price box is only written
-- while it is empty or still holds what was written here, after Blizzard's
-- own code has run (hooks, never replacing its functions); where the game
-- fills in a price itself, this stays out of it.
-- Cost: nothing outside the auction house but a table look-up per item
-- tooltip; a scan handles a few hundred results per message.
local _, ns = ...

local M = ns:NewModule("AuctionPrices", {
    title = "Auction Prices",
    group = "Gameplay",
    desc = "Remembers the lowest auction price of items (a Scan prices button on the auction house, and whatever "
        .. "you browse) and shows it on item tooltips, as reagent cost and profit on the professions window, and "
        .. "as the price filled in on the sell tab.",
    defaults = { realms = {}, vendor = {} },
})

local CUT = 0.05            -- the auction house's share of a sale
local DAY = 86400
local QUERY = { searchString = "", sorts = {}, filters = {}, itemClassFilters = {} }
local GOLD = { 1, 0.82, 0 }

local store                 -- this realm and faction's { prices = { [item] = copper }, days = { [item] = day } }
local current = {}          -- the result list being read: item -> its lowest price in it
local scanning = false      -- a scan is under way
local waiting               -- what the scan sends once the game takes messages again: "start" or "more"
local read = 0              -- items priced by this scan
local button                -- the scan button
local recipeLine            -- the line on the professions window
local selling = {}          -- sell frame -> { id = the item in it, set = the price written here }

local function Plain(v)
    if type(v) == "number" and not (issecretvalue and issecretvalue(v)) then return v end
end

local function Today() return math.floor(time() / DAY) end

local function Store()
    if not store then
        local key = (GetRealmName() or "?") .. "-" .. (UnitFactionGroup("player") or "?")
        store = M.db.realms[key]
        if not store then
            store = { prices = {}, days = {} }
            M.db.realms[key] = store
        end
    end
    return store
end

-- An item's remembered price a piece, and how many days old it is.
local function Price(id)
    local s = Store()
    local price = s.prices[id]
    if price then return price, math.max(0, Today() - (s.days[id] or 0)) end
end
ns.AuctionPrice = Price

local function Record(id, price)
    local s = Store()
    s.prices[id], s.days[id] = price, Today()
end

local function Money(copper) return GetMoneyString(math.floor(copper + 0.5), true) end

---------------------------------------------------------------------------
-- Reading the browse list
---------------------------------------------------------------------------
local function Label()
    if not button then return end
    button:SetText(scanning and ("Scanning %d"):format(read) or "Scan prices")
end

-- A part of the list: every kind of item in it, at its lowest price (the cheapest of those that share an ID).
local function Take(results)
    for _, result in ipairs(results or {}) do
        local key = result.itemKey
        local id, price, quantity = key and Plain(key.itemID), Plain(result.minPrice), Plain(result.totalQuantity)
        if id and price and price > 0 and quantity and quantity > 0 and (key.battlePetSpeciesID or 0) == 0 then
            if not current[id] then read = read + 1 end
            if not current[id] or price < current[id] then
                current[id] = price
                Record(id, price)
            end
        end
    end
end

local function Finish(why)
    if not scanning then return end
    scanning, waiting = false, nil
    if not why then Store().scanned = time() end -- (a scan cut short isn't one to date the prices by)
    ns:Print(("Auction Prices: %d kinds of item priced%s"):format(read, why and (" (" .. why .. ")") or ""))
    Label()
end

-- The scan's next message, when the game takes one.
local function Send(what)
    if not C_AuctionHouse.IsThrottledMessageSystemReady() then
        waiting = what
        return
    end
    waiting = nil
    if what == "start" then
        C_AuctionHouse.SendBrowseQuery(QUERY)
    else
        C_AuctionHouse.RequestMoreBrowseResults()
    end
end

local function More()
    Label()
    if not scanning then return end
    if C_AuctionHouse.HasFullBrowseResults() then Finish() else Send("more") end
end

local function Scan()
    if scanning then return end
    if not (AuctionHouseFrame and AuctionHouseFrame:IsShown()) then
        ns:Print("Auction Prices: open the auction house to scan")
        return
    end
    scanning, read = true, 0
    wipe(current)
    Label()
    Send("start")
end

---------------------------------------------------------------------------
-- Tooltips
---------------------------------------------------------------------------
local function OnItemTooltip(tooltip, data)
    if tooltip:IsForbidden() then return end
    local id = data and Plain(data.id)
    if not id then return end
    local price, age = Price(id)
    if not price then return end
    local label = age >= 1 and ("Auction (%d d ago)"):format(age) or "Auction"
    tooltip:AddDoubleLine(label, Money(price), GOLD[1], GOLD[2], GOLD[3], 1, 1, 1)
end

---------------------------------------------------------------------------
-- Vendors and recipes
---------------------------------------------------------------------------
local function LearnVendor()
    if not (C_MerchantFrame and C_MerchantFrame.GetItemInfo and GetMerchantItemID) then return end
    for index = 1, GetMerchantNumItems() or 0 do
        local info, id = C_MerchantFrame.GetItemInfo(index), GetMerchantItemID(index)
        if info and id and info.numAvailable == -1 and not info.hasExtendedCost and (info.price or 0) > 0 then
            M.db.vendor[id] = info.price / math.max(1, info.stackCount or 1)
        end
    end
end

-- What one of an item costs to get: the cheaper of a vendor's and the auction house's price.
local function Cost(id)
    local auction, vendor = Price(id), M.db.vendor[id]
    if auction and vendor then return math.min(auction, vendor) end
    return auction or vendor
end

local function UpdateRecipe(form)
    if not recipeLine then
        recipeLine = form:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        recipeLine:SetJustifyH("LEFT")
        if form.Reagents then
            recipeLine:SetPoint("TOPLEFT", form.Reagents, "BOTTOMLEFT", 0, -8)
        else
            recipeLine:SetPoint("BOTTOMLEFT", form, "BOTTOMLEFT", 30, 20)
        end
    end
    recipeLine:Hide()
    local info = form.GetRecipeInfo and form:GetRecipeInfo()
    local recipe = info and info.recipeID
    local schematic = recipe and C_TradeSkillUI.GetRecipeSchematic(recipe, false)
    if not schematic then return end
    local cost, unknown, counted = 0, 0, 0
    local basic = Enum.CraftingReagentType and Enum.CraftingReagentType.Basic or 1
    for _, slot in ipairs(schematic.reagentSlotSchematics or {}) do
        if slot.reagentType == basic then
            local id = slot.reagents and slot.reagents[1] and slot.reagents[1].itemID
            local each = id and Cost(id)
            counted = counted + 1
            if each then cost = cost + each * (slot.quantityRequired or 1) else unknown = unknown + 1 end
        end
    end
    if counted == 0 then return end
    local output = schematic.outputItemID
    if not output and C_TradeSkillUI.GetRecipeOutputItemData then
        local data = C_TradeSkillUI.GetRecipeOutputItemData(recipe)
        output = data and data.itemID
    end
    local sale = output and Price(output)
    local parts = {}
    if unknown < counted then
        parts[#parts + 1] = "|cffffd100Reagents:|r " .. Money(cost)
            .. (unknown > 0 and (" + %d unpriced"):format(unknown) or "")
    else
        parts[#parts + 1] = "|cffffd100Reagents:|r no prices yet"
    end
    if sale then
        local made = math.max(1, schematic.quantityMin or 1)
        parts[#parts + 1] = "|cffffd100Auction:|r " .. Money(sale * made)
        if unknown == 0 then
            local profit = sale * made * (1 - CUT) - cost
            parts[#parts + 1] = (profit >= 0 and "|cff40e640+" or "|cffff5050-") .. Money(math.abs(profit)) .. "|r"
        end
    end
    recipeLine:SetText(table.concat(parts, "   "))
    recipeLine:Show()
end

local function HookProfessions()
    local form = ProfessionsFrame and ProfessionsFrame.CraftingPage and ProfessionsFrame.CraftingPage.SchematicForm
    if not (form and form.Init) then return end
    hooksecurefunc(form, "Init", function(self) ns.safecall(UpdateRecipe, self) end)
end

---------------------------------------------------------------------------
-- The sell tab
---------------------------------------------------------------------------
-- Where the game fills in a price itself (and replaces it with the lowest on offer), this stays out of it.
local function GameFills()
    return C_AuctionHouse.ShouldAutoPopulatePrice and C_AuctionHouse.ShouldAutoPopulatePrice()
end

-- A price into a sell frame's box, while that is empty or still holds the one put there from here.
local function Fill(frame, price)
    local state, input = selling[frame], frame.PriceInput
    if not (state and price and input and input.GetAmount and input.SetAmount) or GameFills() then return end
    if C_AuctionHouse.SupportsCopperValues and not C_AuctionHouse.SupportsCopperValues() then
        price = math.ceil(price / 100) * 100
    end
    price = math.floor(price + 0.5)
    local now = input:GetAmount() or 0
    if now == 0 or now == state.set then
        input:SetAmount(price)
        state.set = price
    end
end

local function OnSellItem(frame, itemLocation)
    selling[frame] = nil
    if not (itemLocation and C_Item.DoesItemExist(itemLocation)) then return end
    local id = C_Item.GetItemID(itemLocation)
    if not id then return end
    selling[frame] = { id = id }
    -- (after Blizzard's own SetItem has run to its end)
    C_Timer.After(0, function()
        local state = selling[frame]
        if state and state.id == id then ns.safecall(Fill, frame, (Price(id))) end
    end)
end

-- The prices on offer now for what is being looked up (on the sell tab, or by a search of yours).
local function OnItemResults(_, itemKey)
    local id = itemKey and Plain(itemKey.itemID)
    if not id then return end
    local lowest
    for index = 1, C_AuctionHouse.GetNumItemSearchResults(itemKey) or 0 do
        local result = C_AuctionHouse.GetItemSearchResultInfo(itemKey, index)
        local price = result and Plain(result.buyoutAmount)
        if price and price > 0 and (not lowest or price < lowest) then lowest = price end
    end
    if not lowest then return end
    Record(id, lowest)
    local frame = AuctionHouseFrame and AuctionHouseFrame.ItemSellFrame
    if frame and frame:IsShown() and selling[frame] and selling[frame].id == id then Fill(frame, lowest) end
end

local function OnCommodityResults(_, id)
    id = Plain(id)
    if not id then return end
    local lowest
    for index = 1, C_AuctionHouse.GetNumCommoditySearchResults(id) or 0 do
        local result = C_AuctionHouse.GetCommoditySearchResultInfo(id, index)
        local price = result and Plain(result.unitPrice)
        if price and price > 0 and (not lowest or price < lowest) then lowest = price end
    end
    if not lowest then return end
    Record(id, lowest)
    local frame = AuctionHouseFrame and AuctionHouseFrame.CommoditiesSellFrame
    if frame and frame:IsShown() and selling[frame] and selling[frame].id == id then Fill(frame, lowest) end
end

local function HookAuctionHouse()
    if button or not AuctionHouseFrame then return end
    button = CreateFrame("Button", nil, AuctionHouseFrame, "UIPanelButtonTemplate")
    button:SetSize(110, 20)
    if AuctionHouseFrame.CloseButton then
        button:SetPoint("RIGHT", AuctionHouseFrame.CloseButton, "LEFT", -6, 0)
    else
        button:SetPoint("TOPRIGHT", AuctionHouseFrame, "TOPRIGHT", -34, -1)
    end
    button:SetFrameLevel((AuctionHouseFrame.CloseButton or button):GetFrameLevel() + 1)
    button:SetScript("OnClick", function() ns.safecall(Scan) end)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
        GameTooltip:SetText("Scan prices", 1, 1, 1)
        local scanned = Store().scanned
        GameTooltip:AddLine(scanned and ("Reads the lowest price of everything on offer. Last scan %d min ago.")
            :format(math.floor((time() - scanned) / 60)) or "Reads the lowest price of everything on offer.",
            GOLD[1], GOLD[2], GOLD[3], true)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", GameTooltip_Hide)
    Label()
    for _, key in ipairs({ "ItemSellFrame", "CommoditiesSellFrame" }) do
        local frame = AuctionHouseFrame[key]
        if frame and frame.SetItem then
            hooksecurefunc(frame, "SetItem", function(self, itemLocation)
                ns.safecall(OnSellItem, self, itemLocation)
            end)
        end
    end
end

function M:OnSlash(args)
    if type(args) == "string" and args:match("^%s*scan%s*$") then
        Scan()
        return
    end
    local s, count, vendors = Store(), 0, 0
    for _ in pairs(s.prices) do count = count + 1 end
    for _ in pairs(M.db.vendor) do vendors = vendors + 1 end
    ns:Print(("Auction Prices: %d items priced on this realm and faction, %d vendor prices; last scan %s; %s")
        :format(count, vendors, s.scanned and (math.floor((time() - s.scanned) / 60) .. " min ago") or "never",
        scanning and ("scanning, %d so far"):format(read) or "/kk auctionprices scan starts one at the auction house"))
end

function M:OnEnable()
    if not (C_AuctionHouse and C_AuctionHouse.SendBrowseQuery and C_AuctionHouse.GetBrowseResults) then return end
    ns:On("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", function()
        wipe(current)
        Take(C_AuctionHouse.GetBrowseResults())
        More()
    end)
    ns:On("AUCTION_HOUSE_BROWSE_RESULTS_ADDED", function(_, added)
        Take(added)
        More()
    end)
    ns:On("AUCTION_HOUSE_BROWSE_FAILURE", function() Finish("the game refused the list") end)
    ns:On("AUCTION_HOUSE_THROTTLED_SYSTEM_READY", function()
        if scanning and waiting then Send(waiting) end
    end)
    ns:On("AUCTION_HOUSE_CLOSED", function()
        Finish("the auction house closed")
        wipe(selling)
    end)
    ns:On("ITEM_SEARCH_RESULTS_UPDATED", OnItemResults)
    ns:On("COMMODITY_SEARCH_RESULTS_UPDATED", OnCommodityResults)
    ns:On("MERCHANT_SHOW", LearnVendor)
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
        ns.safecall(OnItemTooltip, tooltip, data)
    end)
    -- Blizzard's auction house and professions windows come with their own addons, when first opened.
    local wanted = { Blizzard_AuctionHouseUI = HookAuctionHouse, Blizzard_Professions = HookProfessions }
    for name, hook in pairs(wanted) do
        if C_AddOns.IsAddOnLoaded(name) then hook() end
    end
    ns:On("ADDON_LOADED", function(_, name)
        if wanted[name] then ns.safecall(wanted[name]) end
    end)
end
