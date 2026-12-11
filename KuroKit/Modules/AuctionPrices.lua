-- Auction prices: what things go for at the auction house, remembered and
-- shown where it helps.
--   * a "Scan prices" button in the auction house's title bar reads the lowest
--     buyout of everything on offer (a minute or so), showing how far it is as
--     a percentage; whatever you browse or look up yourself is remembered too,
--     without the button
--   * item tooltips get an "Auction" line with that price a piece, right under
--     the vendor's sell price, how much more (or less) than the vendor that
--     is after the auction house's cut, and how many days old it is. Green
--     and "better": auctioning it brings clearly more than the vendor. Grey:
--     it doesn't, sell it to a vendor. (Not on things bound to you.) Under a
--     stack's sell price there is also what a vendor gives for one of it. In
--     the Bags windows the better ones carry the letters AH
--   * the sell tab lists what in your bags can be auctioned, under Blizzard's
--     list of what is on offer: the better ones first, the rest, and last
--     the things one is kept of (a profession's tool, camp gear: only the
--     second one of those counts as for sale; what a quest still asks for;
--     and what you say to keep, by a right-click, remembered). A click puts
--     one up for sale, all of it there is. "Auction all" over the better
--     ones puts them up one after another, a click for each
--   * the professions window gets a line under a recipe's reagents: what the
--     reagents cost (the vendor's price where a vendor you've visited sells
--     them cheaper), what the product goes for, and what is left after the
--     auction house's cut
--   * on Blizzard's own sell tab the price is filled in when the game leaves
--     it empty: just under the lowest one on offer now (a copper; the same
--     price where that lowest one is your own), else under the remembered one
--   * on the Auctions tab, your auctions that somebody is under are tinted
--     red and say "undercut"
-- No price history, no shopping lists, no selling of its own.
--
-- How: Blizzard's browse list gives, for every kind of item on offer, its
-- lowest price and how many there are. The scan asks for that list with an
-- empty search and keeps asking for the next part until it is whole, never
-- faster than the game's own message throttle allows; the same events carry
-- your own searches. Prices are kept per realm and faction, by item ID (gear
-- with a random suffix shares an ID: the cheapest of them counts), with the
-- day they were seen. The game doesn't say how long the list is, so the
-- scan's percentage is against the number of kinds the last whole scan came
-- to (99% until it is done, should there be more now). The tooltip line is
-- added from the game's own call for the sell price's line, which runs after
-- Blizzard has written that one; where a tooltip has no such line, at its
-- end. Auctioning counts as better when, after the auction house's cut, it
-- brings at least 15% of the vendor's price more than the vendor, and
-- at least a silver more on a full stack: less than that isn't worth the
-- walk, the deposit and the chance it doesn't sell. The Bags windows ask the
-- same question (ns.AuctionBetter) to mark their items, and say what is a
-- tool or camp gear (ns.KeepItem). The sell tab's list is item buttons of
-- our own, not the bags' (a click calls the auction house frame's own
-- SetPostItem, what a right-click in the bags comes to), in a frame that
-- takes its room from the bottom of Blizzard's list. Whether one of your
-- auctions is undercut is known for sure once what is on offer for it was
-- looked up this visit (a click on it does that, and so does putting the
-- same thing up for sale): those results say which lines are yours. Until
-- then it goes by the remembered lowest price, if that is from today (the
-- Scan prices button makes all of them so); the marks are put on the rows of
-- Blizzard's list after it has filled them in. Vendor prices are
-- learned when a merchant's window opens (unlimited stock only). The sell tab's price box is only written
-- while it is empty or still holds what was written here, after Blizzard's
-- own code has run (hooks, never replacing its functions); where the game
-- fills in a price itself, this stays out of it.
-- Cost: nothing outside the auction house but a table look-up per item
-- tooltip; a scan handles a few hundred results per message.
local _, ns = ...

local M = ns:NewModule("AuctionPrices", {
    title = "Auction Prices",
    group = "Items",
    desc = "Remembers the lowest auction price of items (a Scan prices button on the auction house, and whatever "
        .. "you browse) and shows it on item tooltips (green where auctioning clearly beats the vendor, grey "
        .. "where it doesn't), as reagent cost and profit on the professions window, and as the price filled in "
        .. "on the sell tab (just under the lowest), which also lists what in your bags can be auctioned. Your "
        .. "own auctions that somebody is under are marked.",
    defaults = { realms = {}, vendor = {}, keep = {} },
})

local CUT = 0.05            -- the auction house's share of a sale
local MARGIN = 0.15         -- auctioning is better from this share of the vendor's price more than the vendor...
local LEAST = 100           -- ...and this much copper more on a full stack
local DAY = 86400
local QUERY = { searchString = "", sorts = {}, filters = {}, itemClassFilters = {} }
local GOLD, WHITE, GREEN, GREY = { 1, 0.82, 0 }, { 1, 1, 1 }, { 0.25, 0.9, 0.25 }, { 0.6, 0.6, 0.6 }

local store                 -- this realm and faction's { prices = { [item] = copper }, days = { [item] = day } }
local current = {}          -- the result list being read: item -> its lowest price in it
local scanning = false      -- a scan is under way
local waiting               -- what the scan sends once the game takes messages again: "start" or "more"
local read = 0              -- items priced by this scan
local expected              -- how many it should come to: what the last whole scan came to
local offer                 -- the sell tab's list of what could be auctioned: { frame, content, buttons, ... }
local offerDue = false      -- it is to be made up again
local OfferSoon, MarksSoon, RunLabel -- (below)
local placed = setmetatable({}, { __mode = "k" }) -- tooltip -> the data whose line is under its sell price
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

-- A random suffix ("of the Bear"): the suffix's number in an item's link (its seventh field), or a number given;
-- nil for none. Gear with suffixes shares its item ID, so each suffix has its own price too (store.variants, by
-- "item:suffix"), beside the item's cheapest.
local function SuffixOf(which)
    if type(which) == "number" then return which ~= 0 and math.abs(which) or nil end
    if type(which) ~= "string" then return nil end
    local fields = which:match("item:([%-%d:]+)")
    if not fields then return nil end
    local n, suffix = 0, nil
    for field in (fields .. ":"):gmatch("([^:]*):") do
        n = n + 1
        if n == 7 then suffix = tonumber(field) break end
    end
    return suffix and suffix ~= 0 and math.abs(suffix) or nil
end

-- An item's remembered price a piece, and how many days old it is. `which`: its link or its suffix's number, for
-- that suffix's price where one is known (else the item's cheapest).
local function Price(id, which)
    local s = Store()
    local suffix = SuffixOf(which)
    if suffix and s.variants then
        local key = id .. ":" .. suffix
        local price = s.variants[key]
        if price then return price, math.max(0, Today() - ((s.variantDays or {})[key] or 0)), true end
    end
    local price = s.prices[id]
    if price then return price, math.max(0, Today() - (s.days[id] or 0)) end
end
ns.AuctionPrice = Price

local function Record(id, price, suffix)
    local s = Store()
    suffix = SuffixOf(suffix)
    if suffix then
        s.variants, s.variantDays = s.variants or {}, s.variantDays or {}
        local key = id .. ":" .. suffix
        s.variants[key], s.variantDays[key] = price, Today()
    else
        s.prices[id], s.days[id] = price, Today()
    end
    OfferSoon() -- (what is better auctioned goes by these, and which of your auctions somebody is under)
    MarksSoon()
end

local function Money(copper) return GetMoneyString(math.floor(copper + 0.5), true) end

---------------------------------------------------------------------------
-- Reading the browse list
---------------------------------------------------------------------------
-- How far the scan is: a percentage where an earlier whole scan says what to expect, else the count.
local function Progress()
    if expected and expected > 0 then
        return ("%d%%"):format(math.min(99, math.floor(read / expected * 100)))
    end
    return tostring(read)
end

local function Label()
    if not button then return end
    button:SetText(scanning and ("Scanning " .. Progress()) or "Scan prices")
end

-- What a whole scan should come to: the last one's count; for a scan from before that was kept, every price known.
local function Expected()
    local s = Store()
    if s.kinds then return s.kinds end
    if not s.scanned then return end
    local count = 0
    for _ in pairs(s.prices) do count = count + 1 end
    return count
end

-- A part of the list: every kind of item in it, at its lowest price (the cheapest of those that share an ID), and
-- each random suffix's lowest.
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
            local suffix = SuffixOf(Plain(key.itemSuffix))
            if suffix then
                local variant = id .. ":" .. suffix
                if not current[variant] or price < current[variant] then
                    current[variant] = price
                    Record(id, price, suffix)
                end
            end
        end
    end
end

local function Finish(why)
    if not scanning then return end
    scanning, waiting = false, nil
    if not why then -- (a scan cut short isn't one to date the prices by, or to measure the next against)
        local s = Store()
        s.scanned, s.kinds = time(), read
    end
    ns:Print(("Auction Prices: %d kinds of item priced%s"):format(read, why and (" (" .. why .. ")") or ""))
    if ns.BagsStale then ns.BagsStale() end -- (their marks go by these prices)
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
    scanning, read, expected = true, 0, Expected()
    wipe(current)
    Label()
    Send("start")
end

---------------------------------------------------------------------------
-- Tooltips
---------------------------------------------------------------------------
-- What a vendor gives for one of an item, and how many of it go in a stack.
local function Vendor(id)
    local _, _, _, _, _, _, _, stack, _, _, sell = C_Item.GetItemInfo(id)
    return Plain(sell), Plain(stack) or 1
end

-- Whether auctioning an item at a price beats selling it to a vendor by enough: true, false, or nil where a
-- vendor doesn't buy it. And how much more than the vendor it brings after the cut, as a share of the vendor's.
local function Worth(id, price)
    local sell, stack = Vendor(id)
    if not sell or sell <= 0 then return end
    local gain = price * (1 - CUT) - sell
    return gain >= sell * MARGIN and gain * math.max(1, stack) >= LEAST, gain / sell
end

-- Whether the tooltip says the thing is bound to you already (so it can't be auctioned).
-- Whether one of an item is kept whatever it would fetch: a profession's tool or a piece of camp gear (the Bags
-- module knows them by name), of the kind that doesn't stack.
local function Keep(id, name)
    if not (ns.KeepItem and ns.KeepItem(name)) then return false end
    local _, stack = Vendor(id)
    return stack == 1
end

-- The names in the quest log's own "bring me these" goals, for where Polestar isn't there to ask.
local questTexts
local function QuestTexts()
    if questTexts then return questTexts end
    questTexts = {}
    local log = C_QuestLog
    if not (log and log.GetNumQuestLogEntries and log.GetInfo and log.GetQuestObjectives) then return questTexts end
    for index = 1, log.GetNumQuestLogEntries() or 0 do
        local info = log.GetInfo(index)
        if info and not info.isHeader and info.questID then
            for _, goal in ipairs(log.GetQuestObjectives(info.questID) or {}) do
                if goal.type == "item" and type(goal.text) == "string" then
                    questTexts[#questTexts + 1] = goal.text:lower()
                end
            end
        end
    end
    return questTexts
end

-- Whether a quest still asks for an item: Polestar's word where it is there (the quests in the log and those
-- ahead in its guide; its own call for it, Polestar.API.IsItemNeeded, since Polestar 0.4.5), and the log's own
-- goals that name it.
local function QuestNeeds(id, name)
    local api = type(_G.Polestar) == "table" and _G.Polestar.API
    local ask = type(api) == "table" and api.IsItemNeeded
    if type(ask) == "function" then
        local ok, needed = pcall(ask, id)
        if ok and needed then return true end
    end
    if type(name) ~= "string" or name == "" then return false end
    name = name:lower()
    for _, text in ipairs(QuestTexts()) do
        if text:find(name, 1, true) then return true end
    end
    return false
end

-- Why a thing isn't for sale by itself: "yours" (you said to keep it, by a right-click in the sell tab's list),
-- "quest" (one still asks for it), "tool" (one of it is kept); nil: it is for sale (also where you said so).
local function KeepKind(id, name)
    local own = M.db and M.db.keep and M.db.keep[id]
    if own == true then return "yours" end
    if own == false then return nil end
    if QuestNeeds(id, name) then return "quest" end
    if Keep(id, name) then return "tool" end
end

-- For the Bags windows: whether an item (one not bound to you) is better auctioned than sold to a vendor. With
-- its name and how many there are: not what is kept (of a tool: not the one that is).
function ns.AuctionBetter(id, name, count, link)
    if not (M.db and ns:IsModuleEnabled("AuctionPrices")) then return false end
    local kind = KeepKind(id, name)
    if kind and (kind ~= "tool" or (count or 1) <= 1) then return false end
    local price = Price(id, link)
    return price ~= nil and Worth(id, price) == true
end

local function Bound(data)
    local kind = Enum.TooltipDataLineType and Enum.TooltipDataLineType.ItemBinding
    local how = Enum.TooltipDataItemBinding
    if not (kind and how and type(data.lines) == "table") then return false end
    for _, line in ipairs(data.lines) do
        if line.type == kind then
            local held = Plain(line.bonding)
            return held ~= nil
                and (held == how.Soulbound or held == how.Quest or held == how.Account or held == how.BnetAccount)
        end
    end
    return false
end

local function AuctionLine(tooltip, data, each)
    local id = Plain(data.id)
    if not id then return end
    -- (the item's link, for a random suffix's own price)
    local link = type(data.hyperlink) == "string" and data.hyperlink or nil
    if not link and tooltip.GetItem then
        local ok, _, got = pcall(tooltip.GetItem, tooltip)
        link = ok and type(got) == "string" and got or nil
    end
    local price, age = Price(id, link)
    if not price or Bound(data) then return end
    local worth, share = Worth(id, price)
    local notes = {}
    if worth then notes[#notes + 1] = "better" end
    if share then notes[#notes + 1] = ("%+d%%"):format(math.floor(share * 100 + 0.5)) end
    if age >= 1 then notes[#notes + 1] = ("%d d ago"):format(age) end
    local note = notes[1] and table.concat(notes, ", ")
    local colour = (worth and GREEN) or (worth == false and GREY) or WHITE
    local label = each and "Auction each" or "Auction"
    tooltip:AddDoubleLine(note and ("%s (%s)"):format(label, note) or label, Money(price),
        GOLD[1], GOLD[2], GOLD[3], colour[1], colour[2], colour[3])
end

-- The game has just written an item's sell price: the auction's goes under it.
local function OnSellPrice(tooltip, line)
    if tooltip:IsForbidden() or tooltip.isShopping or not Plain(line and line.price) then return end
    local info = tooltip.GetProcessingTooltipInfo and tooltip:GetProcessingTooltipInfo()
    local data = info and info.tooltipData
    if type(data) ~= "table" or data.type ~= Enum.TooltipDataType.Item or placed[tooltip] == data then return end
    placed[tooltip] = data
    -- (the game's price is for the stack being looked at: under it, what one of it gives)
    local id = Plain(data.id)
    local sell = id and Vendor(id)
    local held = sell and sell > 0 and math.floor(line.price / sell + 0.5) or 1
    if held > 1 then
        tooltip:AddDoubleLine(("Each (stack of %d)"):format(held), Money(sell),
            GOLD[1], GOLD[2], GOLD[3], WHITE[1], WHITE[2], WHITE[3])
    end
    AuctionLine(tooltip, data, held > 1)
end

-- An item's tooltip is whole: the line goes at its end where no sell price took it.
local function OnItemTooltip(tooltip, data)
    if tooltip:IsForbidden() or type(data) ~= "table" then return end
    if placed[tooltip] == data then
        placed[tooltip] = nil
        return
    end
    placed[tooltip] = nil
    AuctionLine(tooltip, data)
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

-- A price into a sell frame's box, while that is empty or still holds the one put there from here: the least
-- under the lowest price given (a copper, or a silver where the auction house takes no coppers), or that price
-- itself where it is your own auction's.
local function Fill(frame, price, own)
    local state, input = selling[frame], frame.PriceInput
    if not (state and price and input and input.GetAmount and input.SetAmount) or GameFills() then return end
    local step = 1
    if C_AuctionHouse.SupportsCopperValues and not C_AuctionHouse.SupportsCopperValues() then
        price, step = math.ceil(price / 100) * 100, 100
    end
    price = math.floor(price + 0.5)
    if not own then price = math.max(step, price - step) end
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
    local link = C_Item.GetItemLink and C_Item.GetItemLink(itemLocation)
    selling[frame] = { id = id, link = link }
    -- (after Blizzard's own SetItem has run to its end)
    C_Timer.After(0, function()
        local state = selling[frame]
        if state and state.id == id then ns.safecall(Fill, frame, (Price(id, link))) end
    end)
end

---------------------------------------------------------------------------
-- Your own auctions: which somebody is under
---------------------------------------------------------------------------
local liveItems, liveGoods = {}, {} -- this visit: the lowest price others ask, by item key and by commodity
                                    -- (false: nobody else has it up)
local undercuts = setmetatable({}, { __mode = "k" }) -- a row of the Auctions tab -> its { tint, label }
local marksDue = false
local ownList               -- Blizzard's list of your auctions

local function KeyOf(itemKey)
    return ("%d:%d:%d"):format(Plain(itemKey.itemID) or 0, Plain(itemKey.itemLevel) or 0,
        Plain(itemKey.itemSuffix) or 0)
end

-- Whether one of your auctions asks more than somebody else does: true, false, or nil where that isn't known.
-- Known from what is on offer where that was looked up this visit (a click on the auction does it); else from
-- the remembered lowest price, if that is from today and the thing isn't gear that shares its ID with other
-- makes of it.
local function Undercut(info)
    local key = type(info) == "table" and info.itemKey
    local id, price = key and Plain(key.itemID), key and Plain(info.buyoutAmount)
    if not (id and price and price > 0) then return end
    if Enum.AuctionStatus and info.status ~= Enum.AuctionStatus.Active then return end
    local other = liveItems[KeyOf(key)]
    if other == nil then other = liveGoods[id] end
    if other ~= nil then return other ~= false and other < price end
    -- (gear with a random suffix: only by that suffix's own price)
    local suffix = SuffixOf(Plain(key.itemSuffix))
    local lowest, age, own = Price(id, suffix)
    if suffix and not own then return end
    if lowest and age == 0 then return lowest < price end
end
ns.AuctionUndercut = Undercut

local function Marks()
    marksDue = false
    local box = ownList and ownList.ScrollBox
    if not (box and box.GetView and box:GetView() and box.ForEachFrame) then return end
    box:ForEachFrame(function(row)
        local on = Undercut(row.rowData) == true
        local mark = undercuts[row]
        if on and not mark then
            mark = { tint = row:CreateTexture(nil, "BACKGROUND", nil, 1),
                label = row:CreateFontString(nil, "OVERLAY", "GameFontRedSmall") }
            mark.tint:SetAllPoints(row)
            mark.tint:SetColorTexture(1, 0.1, 0.1, 0.18)
            mark.label:SetText("undercut")
            undercuts[row] = mark
        end
        if mark then
            mark.tint:SetShown(on)
            mark.label:SetShown(on)
        end
        if on then
            -- (at the end of the name's column: where the bid's cell starts now, measured from the row. Not tied
            -- to that cell: Blizzard hands its cells from row to row, and the label would go with it)
            local bid = type(row.cells) == "table" and row.cells[2]
            local left, right = bid and bid.GetLeft and bid:GetLeft(), row:GetRight()
            mark.label:ClearAllPoints()
            mark.label:SetPoint("RIGHT", row, "RIGHT", ((left and right) and (left - right) or -287) - 6, 0)
        end
    end)
end

function MarksSoon()
    if marksDue or not ownList then return end
    marksDue = true
    C_Timer.After(0, function() ns.safecall(Marks) end)
end

local function BuildMarks()
    local own = AuctionHouseFrame.AuctionsFrame
    local list = own and own.AllAuctionsList
    local box = list and list.ScrollBox
    local events = ScrollBoxListMixin and ScrollBoxListMixin.Event
    if ownList or not (box and box.RegisterCallback and events and events.OnInitializedFrame) then return end
    ownList = list
    -- (a row is filled in by Blizzard's own call for this; the marks follow a moment later)
    box:RegisterCallback(events.OnInitializedFrame, function() MarksSoon() end, M)
end

-- The prices on offer now for what is being looked up (on the sell tab, by a search of yours, or by a click on
-- one of your auctions): the lowest of all, whether that one is yours, and the lowest of anybody else's.
local function OnItemResults(_, itemKey)
    local id = itemKey and Plain(itemKey.itemID)
    if not id then return end
    local lowest, mine, other
    for index = 1, C_AuctionHouse.GetNumItemSearchResults(itemKey) or 0 do
        local result = C_AuctionHouse.GetItemSearchResultInfo(itemKey, index)
        local price = result and Plain(result.buyoutAmount)
        if price and price > 0 then
            local own = result.containsOwnerItem == true
            if not lowest or price < lowest then
                lowest, mine = price, own
            elseif price == lowest and own then
                mine = true
            end
            if not own and (not other or price < other) then other = price end
        end
    end
    liveItems[KeyOf(itemKey)] = other or false
    MarksSoon()
    local frame = AuctionHouseFrame and AuctionHouseFrame.ItemSellFrame
    local state = frame and frame:IsShown() and selling[frame]
    if state and state.id ~= id then state = nil end
    if lowest then
        local suffix = SuffixOf(Plain(itemKey.itemSuffix))
        if suffix then Record(id, lowest, suffix) else Record(id, lowest) end
        if state then Fill(frame, lowest, mine) end
    end
    -- (what is on offer for the thing in the form is known now: "Auction all" may post it)
    if state then
        state.live = true
        RunLabel()
        C_Timer.After(0.2, function() ns.safecall(RunLabel) end)
    end
end

local function OnCommodityResults(_, id)
    id = Plain(id)
    if not id then return end
    local lowest, mine, other
    for index = 1, C_AuctionHouse.GetNumCommoditySearchResults(id) or 0 do
        local result = C_AuctionHouse.GetCommoditySearchResultInfo(id, index)
        local price = result and Plain(result.unitPrice)
        if price and price > 0 then
            -- (a line holds everybody's at that price: yours alone, or with others')
            local own = result.containsOwnerItem == true
            local shared = not own or (Plain(result.numOwnerItems) or 0) < (Plain(result.quantity) or 0)
            if not lowest or price < lowest then lowest, mine = price, own end
            if shared and (not other or price < other) then other = price end
        end
    end
    liveGoods[id] = other or false
    MarksSoon()
    local frame = AuctionHouseFrame and AuctionHouseFrame.CommoditiesSellFrame
    local state = frame and frame:IsShown() and selling[frame]
    if state and state.id ~= id then state = nil end
    if lowest then
        Record(id, lowest)
        if state then Fill(frame, lowest, mine) end
    end
    -- (what is on offer for the thing in the form is known now: "Auction all" may post it)
    if state then
        state.live = true
        RunLabel()
        C_Timer.After(0.2, function() ns.safecall(RunLabel) end)
    end
end

---------------------------------------------------------------------------
-- What you could auction, on the sell tab
---------------------------------------------------------------------------
local OFFER_HEIGHT = 230    -- the list's height, taken from under Blizzard's list of what is on offer
local OFFER_COLUMNS, OFFER_STEP, OFFER_HEADER = 9, 42, 18
local OFFER_GROUPS = { "Better at auction", "Other", "Likely to keep" }

-- Everything in the bags that the auction house takes: identical things as one, with every slot they are in.
local function Sellable()
    local byLink, list = {}, {}
    local last = math.max(NUM_TOTAL_BAG_FRAMES or 4, Enum.BagIndex and Enum.BagIndex.ReagentBag or 0)
    for bag = 0, last do
        for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            local link = info and not info.isBound and info.itemID and info.hyperlink
            if link and C_AuctionHouse.IsSellItemValid(ItemLocation:CreateFromBagAndSlot(bag, slot), false) then
                local entry = byLink[link]
                if not entry then
                    entry = { id = info.itemID, link = link, icon = info.iconFileID, quality = info.quality or 1,
                        name = info.itemName or C_Item.GetItemInfo(info.itemID) or "", count = 0, slots = {} }
                    byLink[link] = entry
                    list[#list + 1] = entry
                end
                entry.count = entry.count + (info.stackCount or 1)
                entry.slots[#entry.slots + 1] = { bag, slot }
            end
        end
    end
    return list
end

local function OfferBefore(a, b)
    if a.quality ~= b.quality then return a.quality > b.quality end
    if a.name ~= b.name then return a.name < b.name end
    return a.id < b.id
end

-- Those in three groups: better auctioned, the rest, and what is kept: what you said to keep, what a quest still
-- asks for, and one of a tool or a piece of camp gear (any more of that are for sale like anything else).
local function Grouped()
    local groups = { {}, {}, {} }
    for _, entry in ipairs(Sellable()) do
        local sale = entry
        local kind = KeepKind(entry.id, entry.name)
        if kind == "tool" then
            groups[3][#groups[3] + 1] = { id = entry.id, link = entry.link, icon = entry.icon,
                quality = entry.quality, name = entry.name, count = 1, slots = { entry.slots[1] }, kept = kind }
            table.remove(entry.slots, 1)
            entry.count = #entry.slots
            if entry.count == 0 then sale = nil end
        elseif kind then
            entry.kept = kind
            groups[3][#groups[3] + 1] = entry
            sale = nil
        end
        if sale then
            local price = Price(sale.id, sale.link)
            local group = groups[(price ~= nil and Worth(sale.id, price) == true) and 1 or 2]
            group[#group + 1] = sale
        end
    end
    for _, group in ipairs(groups) do table.sort(group, OfferBefore) end
    return groups
end

-- The sell tab's form that has a thing in it.
local function Loaded()
    for _, key in ipairs({ "ItemSellFrame", "CommoditiesSellFrame" }) do
        local form = AuctionHouseFrame[key]
        if form and form:IsShown() and form.GetItem and form:GetItem() then return form end
    end
end

-- A thing into the form, as a right-click on it in the bags does; and all of it there is rather than the one
-- stack (of a tool one is kept of: only those that are for sale).
local function OfferSell(entry)
    local at = entry.slots[1]
    if not at then return end
    AuctionHouseFrame:SetPostItem(ItemLocation:CreateFromBagAndSlot(at[1], at[2]))
    local form = Loaded()
    local input = form and form.QuantityInput
    if input and input.SetQuantity and form.GetMaxQuantity then
        input:SetQuantity(math.max(1, math.min(entry.count, form:GetMaxQuantity() or 1)))
        if form.UpdatePostState then form:UpdatePostState() end
    end
end

-- A right-click: kept from now on, or for sale again (also what a rule keeps, if you say so).
local function OfferKeep(entry)
    M.db.keep = M.db.keep or {}
    local keep, id = M.db.keep, entry.id
    if entry.kept then
        keep[id] = nil
        if KeepKind(id, entry.name) then keep[id] = false end
    elseif keep[id] == false then
        keep[id] = nil
    else
        keep[id] = true
    end
    OfferSoon()
    if ns.BagsStale then ns.BagsStale() end
end

---------------------------------------------------------------------------
-- "Auction all": the better ones, one after another
---------------------------------------------------------------------------
-- The game takes one auction for one click, so this is a button to keep clicking: a click puts the next of the
-- better ones in the form; once what is on offer for it has come in (and the price with it), the next click
-- presses Blizzard's own button for it and the one after is put in.
local run                   -- the thing it put in the form: { id, link }
local runDone = {}          -- the links it has posted this visit

local function RunLeft()
    local left = 0
    for _, entry in ipairs(offer.better or {}) do
        if not runDone[entry.link] then left = left + 1 end
    end
    return left
end

-- The form, while it holds the run's thing; and whether that can be posted now.
local function RunForm()
    local form = Loaded()
    local state = form and selling[form]
    if not (run and state and state.id == run.id) or runDone[run.link] then return end
    local post = form.PostButton
    return form, (state.live and post and post:IsEnabled()) and true or false
end

function RunLabel()
    local go = offer and offer.all
    if not go then return end
    local left = RunLeft()
    go:SetShown(#(offer.better or {}) > 0)
    local form, ready = RunForm()
    if form then
        go:SetText(ready and ("Post (%d left)"):format(left) or "Fetching price")
    else
        go:SetText(left > 0 and ("Auction all (%d)"):format(left) or "All posted")
    end
end

local function RunNext()
    run = nil
    for _, entry in ipairs(offer.better or {}) do
        if not runDone[entry.link] then
            run = { id = entry.id, link = entry.link }
            OfferSell(entry)
            break
        end
    end
    RunLabel()
end

local function RunClick()
    local form, ready = RunForm()
    if not form then
        RunNext()
    elseif ready then
        runDone[run.link] = true
        form.PostButton:Click()
        C_Timer.After(0.5, function() ns.safecall(RunNext) end)
        RunLabel()
    end
end

-- A click puts the thing up for sale; a right-click keeps it (or no longer).
local function OfferClick(button, mouse)
    local entry = button.entry
    if not (entry and entry.slots[1]) then return end
    if IsModifiedClick() and HandleModifiedItemClick(entry.link) then return end
    if mouse == "RightButton" then
        OfferKeep(entry)
    else
        run = nil
        OfferSell(entry)
        RunLabel()
    end
end

local KEPT_WHY = { yours = "You keep this.", quest = "A quest still asks for this.",
    tool = "One of these is kept." }

local function OfferButton(index)
    local button = CreateFrame("ItemButton", nil, offer.content)
    button:SetScript("OnClick", function(self, mouse) ns.safecall(OfferClick, self, mouse) end)
    button:SetScript("OnEnter", function(self)
        local entry = self.entry
        local at = entry and entry.slots[1]
        if not at then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetBagItem(at[1], at[2])
        GameTooltip:AddLine(entry.kept and (KEPT_WHY[entry.kept] .. " Right-click: for sale after all")
            or "Right-click: keep this, don't offer it for sale", 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", GameTooltip_Hide)
    offer.buttons[index] = button
    return button
end

local function Offer()
    offerDue = false
    if not (offer and offer.frame:IsShown()) then return end
    local used, y = 0, 0
    local groups = Grouped()
    offer.better = groups[1]
    for index, group in ipairs(groups) do
        local header = offer.headers[index]
        header:SetShown(#group > 0)
        if #group > 0 then
            header:ClearAllPoints()
            header:SetPoint("TOPLEFT", offer.content, "TOPLEFT", 2, -y)
            y = y + OFFER_HEADER
            for i, entry in ipairs(group) do
                used = used + 1
                local button = offer.buttons[used] or OfferButton(used)
                local column, row = (i - 1) % OFFER_COLUMNS, math.floor((i - 1) / OFFER_COLUMNS)
                button:ClearAllPoints()
                button:SetPoint("TOPLEFT", offer.content, "TOPLEFT", column * OFFER_STEP, -(y + row * OFFER_STEP))
                button.entry = entry
                SetItemButtonTexture(button, entry.icon)
                SetItemButtonCount(button, entry.count)
                SetItemButtonQuality(button, entry.quality, entry.link)
                button:Show()
            end
            y = y + math.ceil(#group / OFFER_COLUMNS) * OFFER_STEP + 4
        end
    end
    for i = used + 1, #offer.buttons do offer.buttons[i]:Hide() end
    offer.none:SetShown(used == 0)
    offer.content:SetHeight(math.max(1, y))
    RunLabel()
end

function OfferSoon()
    if offerDue or not offer then return end
    offerDue = true
    C_Timer.After(0.05, function() ns.safecall(Offer) end)
end

-- The list, under Blizzard's list of what is on offer (which ends that much higher), while either of the sell
-- tab's forms is up.
local function BuildOffer()
    local house = AuctionHouseFrame
    local sell, goods, list = house.ItemSellFrame, house.CommoditiesSellFrame, house.ItemSellList
    if offer or not (sell and goods and list and house.SetPostItem and ItemLocation) then return end
    list:SetPoint("BOTTOMLEFT", sell, "BOTTOMRIGHT", 1, OFFER_HEIGHT + 2)
    local frame = CreateFrame("Frame", nil, house)
    frame:SetPoint("TOPLEFT", sell, "BOTTOMRIGHT", 1, OFFER_HEIGHT)
    frame:SetPoint("BOTTOMLEFT", sell, "BOTTOMRIGHT", 1, 0)
    frame:SetPoint("RIGHT", house, "RIGHT", -5, 0)
    frame:SetFrameLevel(list:GetFrameLevel() + 5)
    -- (the game's inset look; that template draws at its parent's level, so it is a child of this)
    local inset = CreateFrame("Frame", nil, frame, "InsetFrameTemplate")
    inset:SetAllPoints(frame)
    local scroll = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 8, -8)
    scroll:SetPoint("BOTTOMRIGHT", -28, 6)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(OFFER_COLUMNS * OFFER_STEP, 1)
    scroll:SetScrollChild(content)
    offer = { frame = frame, content = content, buttons = {}, headers = {} }
    for index, title in ipairs(OFFER_GROUPS) do
        local header = content:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
        header:SetText(title)
        offer.headers[index] = header
    end
    offer.none = frame:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    offer.none:SetPoint("CENTER")
    offer.none:SetText("Nothing in your bags can be auctioned")
    -- ("Auction all", on the line of the first group's name: that of the better ones whenever there are any)
    local all = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
    all:SetSize(118, 18)
    all:SetPoint("TOPRIGHT", content, "TOPRIGHT", -4, 1)
    all:SetScript("OnClick", function() ns.safecall(RunClick) end)
    all:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Auction all", 1, 1, 1)
        GameTooltip:AddLine("Puts the things here up for sale one after another: all of each, just under the lowest "
            .. "price. The game wants a click for every auction, so keep clicking.", GOLD[1], GOLD[2], GOLD[3], true)
        GameTooltip:Show()
    end)
    all:SetScript("OnLeave", GameTooltip_Hide)
    offer.all = all
    local function Shown()
        local on = sell:IsShown() or goods:IsShown()
        frame:SetShown(on)
        if on then OfferSoon() end
        RunLabel()
    end
    for _, form in ipairs({ sell, goods }) do
        form:HookScript("OnShow", Shown)
        form:HookScript("OnHide", Shown)
        -- (Blizzard's own button comes on a moment after the price is in: "Auction all" says so then)
        if form.UpdatePostButtonState then
            hooksecurefunc(form, "UpdatePostButtonState", function() ns.safecall(RunLabel) end)
        end
    end
    Shown()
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
    ns.safecall(BuildOffer)
    ns.safecall(BuildMarks)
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
        scanning and ("scanning, %s so far"):format(Progress())
            or "/kk auctionprices scan starts one at the auction house"))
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
        wipe(liveItems)
        wipe(liveGoods)
        run = nil
        wipe(runDone)
    end)
    ns:On("OWNED_AUCTIONS_UPDATED", function() MarksSoon() end)
    ns:On("ITEM_SEARCH_RESULTS_UPDATED", OnItemResults)
    ns:On("COMMODITY_SEARCH_RESULTS_UPDATED", OnCommodityResults)
    ns:On("MERCHANT_SHOW", LearnVendor)
    ns:On("BAG_UPDATE_DELAYED", function() OfferSoon() end)
    ns:On("QUEST_LOG_UPDATE", function()
        questTexts = nil
        OfferSoon()
    end)
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
        ns.safecall(OnItemTooltip, tooltip, data)
    end)
    local sellPrice = Enum.TooltipDataLineType and Enum.TooltipDataLineType.SellPrice
    if sellPrice and TooltipDataProcessor.AddLinePostCall then
        TooltipDataProcessor.AddLinePostCall(sellPrice, function(tooltip, line)
            ns.safecall(OnSellPrice, tooltip, line)
        end)
    end
    -- Blizzard's auction house and professions windows come with their own addons, when first opened.
    local wanted = { Blizzard_AuctionHouseUI = HookAuctionHouse, Blizzard_Professions = HookProfessions }
    for name, hook in pairs(wanted) do
        if C_AddOns.IsAddOnLoaded(name) then hook() end
    end
    ns:On("ADDON_LOADED", function(_, name)
        if wanted[name] then ns.safecall(wanted[name]) end
    end)
end
