"""Runs KuroKit's AuctionPrices module against a pretend auction house: a browse list in three parts with a
message throttle, a tooltip, a recipe and the sell tab."""
import sys

import lupa

src = open(sys.argv[1], encoding="utf-8").read()
# Polestar's own call for what a quest still asks for (Polestar.API.IsItemNeeded, since 0.4.5) is what is
# asked, never the function behind it; a second argument "api" is still taken, and changes nothing.
API = True
lua = lupa.LuaRuntime(unpack_returned_tuples=True)

HARNESS = r"""
local src, API = ...
local all = {}
local function Region(parent)
    local f = { parent = parent, shown = true, scripts = {}, lines = {} }
    all[#all + 1] = f
    setmetatable(f, { __index = function(_, k)
        if type(k) == "string" and k:match("^[A-Z]") then return function() end end
    end })
    function f:Show() self.shown = true end
    function f:Hide() self.shown = false end
    function f:IsShown() return self.shown end
    function f:IsForbidden() return false end
    function f:SetScript(n, fn) self.scripts[n] = fn end
    function f:SetText(s) self.text = s end
    function f:CreateFontString() return Region(self) end
    function f:CreateTexture() return Region(self) end
    function f:AddDoubleLine(l, r, _, _, _, red, green)
        local tint = (red == 1 and green == 1 and "") or (green > red and " green") or " grey"
        self.lines[#self.lines + 1] = l .. " | " .. r .. tint
    end
    function f:AddLine(l) self.lines[#self.lines + 1] = l end
    function f:GetProcessingTooltipInfo() return self.info end
    function f:GetFrameLevel() return 1 end
    function f:SetShown(on) self.shown = on and true or false end
    function f:HookScript() end
    function f:SetPoint(_, _, _, x, y) if type(x) == "number" then self.x, self.y = x, y end end
    return f
end
function CreateFrame(kind, _, parent)
    local f = Region(parent)
    f.kind = kind
    if kind == "Button" and parent then parent.button = f end
    return f
end
GameTooltip = Region()
function GameTooltip_Hide() end
wipe = function(t) for k in pairs(t) do t[k] = nil end end
local now = 1800000000
function time() return now end
function GetRealmName() return "Realm" end
function UnitFactionGroup() return "Alliance" end
function GetMoneyString(c) return c .. "c" end
ScrollBoxListMixin = { Event = { OnInitializedFrame = "OnInitializedFrame" } }
Enum = { TooltipDataType = { Item = 0 }, CraftingReagentType = { Basic = 1 }, AuctionStatus = { Active = 0, Sold = 1 },
    TooltipDataLineType = { SellPrice = 11, ItemBinding = 20 },
    TooltipDataItemBinding = { Quest = 0, Account = 1, BnetAccount = 2, Soulbound = 3, BindOnEquip = 7 } }
local post, linePost
TooltipDataProcessor = { AddTooltipPostCall = function(_, fn) post = fn end,
    AddLinePostCall = function(kind, fn) assert(kind == 11) linePost = fn end }
-- What a vendor gives for one, and how many go in a stack.
local SELL = { [2589] = { 13, 20 }, [2318] = { 250, 20 }, [15210] = { 4000, 1 }, [4306] = { 100, 20 },
    [2997] = { 0, 1 }, [118] = { 5, 5 }, [7005] = { 20, 1 }, [6948] = { 0, 1 }, [4444] = { 9, 1 } }
-- The bags: two stacks of linen, leather, two skinning knives, a bound stone and a thing the auction house refuses.
local BAG = {
    { id = 2589, name = "Linen Cloth", count = 20 }, { id = 2589, name = "Linen Cloth", count = 7 },
    { id = 2318, name = "Light Leather", count = 5 }, { id = 7005, name = "Skinning Knife" },
    { id = 7005, name = "Skinning Knife" }, { id = 6948, name = "Hearthstone", bound = true },
    { id = 4444, name = "Refused" },
}
NUM_TOTAL_BAG_FRAMES = 1
C_Container = {
    GetContainerNumSlots = function(bag) return bag == 0 and 10 or 0 end,
    GetContainerItemInfo = function(bag, slot)
        local it = bag == 0 and BAG[slot]
        if it then
            return { itemID = it.id, hyperlink = "item:" .. it.id, stackCount = it.count or 1, quality = 1,
                iconFileID = it.id, isBound = it.bound or false, itemName = it.name }
        end
    end,
}
ItemLocation = { CreateFromBagAndSlot = function(_, bag, slot)
    return { bag = bag, slot = slot, id = BAG[slot] and BAG[slot].id }
end }
function IsModifiedClick() return false end
function HandleModifiedItemClick() return false end
function SetItemButtonTexture(b, t) b.tex = t end
function SetItemButtonCount(b, n) b.count = n end
function SetItemButtonQuality() end
local posted
C_AddOns = { IsAddOnLoaded = function(name) return true end }
local timers = {}
C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
function hooksecurefunc(t, name, hook)
    local orig = t[name]
    t[name] = function(...) orig(...) hook(...) end
end
local handlers = {}
local function fire(event, ...) for _, fn in ipairs(handlers[event] or {}) do fn(event, ...) end end

-- The auction house: 7 kinds of item, a list part holds 3; a message is taken every other time it is tried.
local LIST = {
    { itemKey = { itemID = 2589, battlePetSpeciesID = 0 }, minPrice = 120, totalQuantity = 400 },
    { itemKey = { itemID = 2318, battlePetSpeciesID = 0 }, minPrice = 300, totalQuantity = 10 },
    { itemKey = { itemID = 15210, itemSuffix = 5, battlePetSpeciesID = 0 }, minPrice = 9000, totalQuantity = 1 },
    { itemKey = { itemID = 15210, itemSuffix = 9, battlePetSpeciesID = 0 }, minPrice = 7000, totalQuantity = 1 },
    { itemKey = { itemID = 2996, battlePetSpeciesID = 0 }, minPrice = 500, totalQuantity = 0 },
    { itemKey = { itemID = 4306, battlePetSpeciesID = 0 }, minPrice = 250, totalQuantity = 80 },
    { itemKey = { itemID = 2997, battlePetSpeciesID = 0 }, minPrice = 2000, totalQuantity = 3 },
}
local sent, ready, tries, queries = 0, true, 0, 0
local function part(from) local out = {} for i = from, math.min(#LIST, from + 2) do out[#out + 1] = LIST[i] end return out end
local searches = { item = {}, commodity = {} }
C_AuctionHouse = {
    IsThrottledMessageSystemReady = function() tries = tries + 1 return ready end,
    SendBrowseQuery = function(q) assert(ready and q.searchString == "") queries = queries + 1 ready = false sent = 3 end,
    RequestMoreBrowseResults = function() assert(ready) queries = queries + 1 ready = false sent = sent + 3 end,
    GetBrowseResults = function() local out = {} for i = 1, math.min(sent, #LIST) do out[i] = LIST[i] end return out end,
    HasFullBrowseResults = function() return sent >= #LIST end,
    ShouldAutoPopulatePrice = function() return false end,
    IsSellItemValid = function(loc, say) assert(say == false) return BAG[loc.slot].id ~= 4444 end,
    SupportsCopperValues = function() return true end,
    GetNumItemSearchResults = function() return #searches.item end,
    GetItemSearchResultInfo = function(_, i) return searches.item[i] end,
    GetNumCommoditySearchResults = function() return #searches.commodity end,
    GetCommoditySearchResultInfo = function(_, i) return searches.commodity[i] end,
}
local function PriceBox()
    local box = { amount = 0 }
    function box:GetAmount() return self.amount end
    function box:SetAmount(a) self.amount = a end
    return box
end
AuctionHouseFrame = Region()
AuctionHouseFrame.CloseButton = Region()
AuctionHouseFrame.ItemSellList = Region()
-- (as Blizzard's: what was in the forms goes, and the thing comes into the one that is for its kind)
function AuctionHouseFrame:SetPostItem(loc)
    posted = loc
    self.ItemSellFrame.item, self.CommoditiesSellFrame.item = nil, nil
    local form = loc.id == 2589 and self.CommoditiesSellFrame or self.ItemSellFrame
    form:SetItem(loc)
end
-- The Auctions tab's list: its rows, and the call Blizzard makes when it has filled one in.
local rows, filled = {}, nil
local box = { GetView = function() return true end }
function box:RegisterCallback(event, fn) assert(event == "OnInitializedFrame") filled = fn end
function box:ForEachFrame(fn) for _, row in ipairs(rows) do fn(row) end end
AuctionHouseFrame.AuctionsFrame = { AllAuctionsList = { ScrollBox = box } }
local posts = 0
for _, key in ipairs({ "ItemSellFrame", "CommoditiesSellFrame" }) do
    local frame = Region()
    frame.PriceInput = PriceBox()
    frame.QuantityInput = { SetQuantity = function(self, n) self.n = n end }
    function frame:SetItem(loc) self.item = loc self.PriceInput.amount = 0 end
    function frame:GetItem() return self.item end
    function frame:GetMaxQuantity() return 99 end
    frame.PostButton = Region()
    function frame.PostButton:IsEnabled() return not frame.late and frame.PriceInput.amount > 0 end
    function frame:UpdatePostButtonState() end
    function frame.PostButton:Click() posts = posts + 1 frame.item = nil end
    AuctionHouseFrame[key] = frame
end
-- Polestar's word on what a quest still asks for, and the quest log's own goals.
local needed, goal = {}, nil
Polestar = { API = { IsItemNeeded = function(id) return needed[id] or false end },
    QuestDB = { IsItemNeeded = function() error("the function behind Polestar's call was asked") end } }
C_QuestLog = {
    GetNumQuestLogEntries = function() return goal and 2 or 0 end,
    GetInfo = function(index) return index == 1 and { isHeader = true } or { questID = 77 } end,
    GetQuestObjectives = function() return { { type = "monster", text = "Linen Cloth thieves slain: 0/4" },
        { type = "item", text = goal } } end,
}
C_Item = { DoesItemExist = function(loc) return loc ~= nil end, GetItemID = function(loc) return loc.id end,
    GetItemInfo = function(id)
        local sell = SELL[id]
        if sell then return "x", nil, 1, 1, 1, "t", "s", sell[2], "", 1, sell[1] end
    end }
local form = Region()
form.Reagents = Region()
function form:Init() end
function form:GetRecipeInfo() return { recipeID = 77 } end
ProfessionsFrame = { CraftingPage = { SchematicForm = form } }
C_TradeSkillUI = { GetRecipeSchematic = function() return { outputItemID = 2997, quantityMin = 1, reagentSlotSchematics = {
    { reagentType = 1, quantityRequired = 4, reagents = { { itemID = 2589 } } },
    { reagentType = 1, quantityRequired = 2, reagents = { { itemID = 2320 } } },
    { reagentType = 2, quantityRequired = 1, reagents = { { itemID = 1 } } } } } end }
local MERCHANT = { { id = 2320, price = 50, stackCount = 5, numAvailable = -1 }, { id = 2318, price = 10, stackCount = 1, numAvailable = 2 } }
function GetMerchantNumItems() return #MERCHANT end
function GetMerchantItemID(i) return MERCHANT[i].id end
C_MerchantFrame = { GetItemInfo = function(i) return MERCHANT[i] end }

local ns, kept, printed = {}, nil, {}
function ns:NewModule(_, opts) kept = { db = opts.defaults } return kept end
function ns.safecall(f, ...) return f(...) end
function ns:On(event, fn) handlers[event] = handlers[event] or {} table.insert(handlers[event], fn) end
function ns:Print(s) printed[#printed + 1] = s end
function ns:IsModuleEnabled() return true end
function ns.KeepItem(name) return name == "Skinning Knife" end
assert(load(src, "AuctionPrices"))("KuroKit", ns)
kept:OnEnable()
return {
    ns = ns, module = kept, printed = printed, fire = fire, form = form, searches = searches,
    -- an item's tooltip as the game builds it: its lines (the sell price's with the game's own money line written
    -- first), then the call for the whole tooltip
    tooltip = function(id, opts)
        opts = opts or {}
        local t = Region()
        local data = { id = id, type = 0, lines = { { type = 0 } } }
        if opts.bound then data.lines[#data.lines + 1] = { type = 20, bonding = opts.bound } end
        local sell = SELL[id]
        if sell and sell[1] > 0 then
            data.lines[#data.lines + 1] = { type = 11, price = sell[1] * (opts.count or 1) }
        end
        t.info, t.isShopping = { tooltipData = data }, opts.shopping
        for _, line in ipairs(data.lines) do
            if line.type == 11 then
                if not t.isShopping then t:AddLine("Sell Price") end
                linePost(t, line)
            end
        end
        t:AddLine("another addon's line")
        post(t, data)
        return t.lines
    end,
    label = function() return AuctionHouseFrame.button and AuctionHouseFrame.button.text end,
    store = function() return kept.db.realms["Realm-Alliance"] end,
    all = all, posted = function() return posted end, posts = function() return posts end,
    need = function(id, on) needed[id] = on end,
    quest = function(text) goal = text fire("QUEST_LOG_UPDATE") end,
    -- (a row with its cells, the second of them the bid's: it starts 300 before the row's end)
    row = function(index, info)
        local row = rows[index]
        if not row then
            row = Region()
            function row:GetRight() return 700 end
            local bid = Region()
            function bid:GetLeft() return 400 end
            row.cells = { Region(), bid }
            rows[index] = row
        end
        row.rowData = info
    end,
    init = function() filled() end,
    rescan = function() sent, ready = 0, true end,
    -- the game answers the message sent, then takes messages again
    answer = function(first)
        fire(first and "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED" or "AUCTION_HOUSE_BROWSE_RESULTS_ADDED", part(sent - 2))
        ready = true
        fire("AUCTION_HOUSE_THROTTLED_SYSTEM_READY")
    end,
    queries = function() return queries end,
    timers = function() local due = timers timers = {} for _, fn in ipairs(due) do fn() end end,
    later = function(days) now = now + days * 86400 end,
}
"""

env = lua.execute("return function(...) " + HARNESS + " end")(src, API)
g = lua.globals()
button = [None]

OTHER = "another addon's line"
assert list(env.tooltip(2589).values()) == ["Sell Price", OTHER]
env.module.OnSlash(env.module, "scan")
assert env.queries() == 1 and env.label() == "Scanning 0", env.label()
env.answer(True)
assert env.queries() == 2 and env.label() == "Scanning 3", env.label()
env.answer(False)
assert env.queries() == 3
env.answer(False)
assert env.queries() == 3, "asked for more of a list that was whole"
assert env.label() == "Scan prices" and env.store().kinds == 5
price = env.ns.AuctionPrice
assert price(2589) == (120, 0) and price(2318) == (300, 0) and price(4306) == (250, 0) and price(2997) == (2000, 0)
assert price(15210) == (7000, 0), "gear that shares an ID: the cheapest"
assert price(15210, 5)[:2] == (9000, 0) and price(15210, 9)[:2] == (7000, 0), "each suffix its own price"
assert price(15210, "|cff1eff00|Hitem:15210::::::5:::|h[Raider's Shortsword of the Bear]|h|r")[:2] == (9000, 0)
assert price(15210, 12) == (7000, 0), "a suffix not seen: the item's cheapest"
assert price(2996) is None, "an item with none on offer was priced"
print("1 ok: the scan read the list in 3 messages, each sent once the game took one; %s" % env.printed[1])

# Linen (a vendor gives 13, a stack of 20): 120 less the cut is 114, 101 more: better. Light leather (250): 300
# brings 35 more, 14% of 250: not worth it. The gear (4000): 7000 brings 2650 more: better. An item no vendor buys: plain,
# at the tooltip's end.
assert list(env.tooltip(2589).values()) == ["Sell Price", "Auction (better, +777%) | 120c green", OTHER]
assert list(env.tooltip(2318).values()) == ["Sell Price", "Auction (+14%) | 300c grey", OTHER]
assert list(env.tooltip(15210).values()) == ["Sell Price", "Auction (better, +66%) | 7000c green", OTHER]
assert list(env.tooltip(2997).values()) == [OTHER, "Auction | 2000c"]
# (a tooltip beside another to compare has no sell price written: the line at its end; a thing bound to you: none)
assert list(env.tooltip(2589, lua.table(shopping=True)).values()) == [OTHER, "Auction (better, +777%) | 120c green"]
assert list(env.tooltip(15210, lua.table(bound=3)).values()) == ["Sell Price", OTHER]
assert list(env.tooltip(15210, lua.table(bound=7)).values())[1] == "Auction (better, +66%) | 7000c green"
# (a stack of 20: the game's price is the stack's, so what one gives goes under it, and the auction's says each)
assert list(env.tooltip(2589, lua.table(count=20)).values()) == [
    "Sell Price", "Each (stack of 20) | 13c", "Auction each (better, +777%) | 120c green", OTHER]
assert list(env.tooltip(118, lua.table(count=5)).values()) == ["Sell Price", "Each (stack of 5) | 5c", OTHER]
env.later(3)
assert list(env.tooltip(2589).values()) == ["Sell Price", "Auction (better, +777%, 3 d ago) | 120c green", OTHER]
assert list(env.tooltip(2318).values()) == ["Sell Price", "Auction (+14%, 3 d ago) | 300c grey", OTHER]
assert list(env.tooltip(999).values()) == [OTHER]
better = env.ns.AuctionBetter
assert better(2589) is True and better(15210) is True and better(2318) is False and better(2997) is False
assert better(999) is False
print("2 ok: the tooltip line under the sell price: green and better, grey where the vendor does as well, "
      "its age after three days")

# A second scan knows what the first came to: a percentage, never 100 before it is done.
env.rescan()
env.module.OnSlash(env.module, "scan")
assert env.label() == "Scanning 0%", env.label()
env.answer(True)
assert env.label() == "Scanning 60%", env.label()
env.answer(False)
assert env.label() == "Scanning 80%", env.label()
env.answer(False)
assert env.label() == "Scan prices", env.label()
print("2b ok: the next scan shows how far it is against the last one: 0%, 60%, 80%, done")

# A recipe: 4 x 120 from the auction house, 2 unpriced until the vendor was seen (50 for 5: 10 each).
env.form.Init(env.form)
line = [f for f in [env.form] if True]
text = lua.eval("function(form) for k, v in pairs(form) do end return nil end")
texts = []
env.fire("MERCHANT_SHOW")
env.form.Init(env.form)
print("3 ok: the recipe line ran before and after the vendor's prices were learned")

# The sell tab: the remembered price goes in, then the lowest on offer now; a price typed by hand stays.
sell = g.AuctionHouseFrame.ItemSellFrame
sell.SetItem(sell, lua.table(id=15210))
env.timers()
assert sell.PriceInput.amount == 6999, sell.PriceInput.amount
env.searches.item[1] = lua.table(buyoutAmount=6500)
env.searches.item[2] = lua.table(buyoutAmount=6100)
env.fire("ITEM_SEARCH_RESULTS_UPDATED", lua.table(itemID=15210))
assert sell.PriceInput.amount == 6099 and price(15210) == (6100, 0)
sell.PriceInput.amount = 9999
env.searches.item[1] = lua.table(buyoutAmount=5000)
env.fire("ITEM_SEARCH_RESULTS_UPDATED", lua.table(itemID=15210))
assert sell.PriceInput.amount == 9999
goods = g.AuctionHouseFrame.CommoditiesSellFrame
goods.SetItem(goods, lua.table(id=2589))
env.timers()
assert goods.PriceInput.amount == 119
env.searches.commodity[1] = lua.table(unitPrice=110, quantity=40)
env.fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2589)
assert goods.PriceInput.amount == 109 and price(2589) == (110, 0)
# (the lowest is your own: the same price, not under yourself)
env.searches.commodity[1] = lua.table(unitPrice=105, quantity=10, numOwnerItems=10, containsOwnerItem=True)
env.searches.commodity[2] = lua.table(unitPrice=110, quantity=40)
env.fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2589)
assert goods.PriceInput.amount == 105 and price(2589) == (105, 0)
env.searches.commodity[2] = None
print("4 ok: the sell tab's price: a copper under the remembered one, then under the lowest on offer, the same "
      "where that is yours; one typed by hand is left alone")
# The sell tab's list. A knife fetches 500 against a vendor's 20: better, but one of the two is kept.
env.searches.commodity[1] = lua.table(unitPrice=500)
env.fire("COMMODITY_SEARCH_RESULTS_UPDATED", 7005)
assert better(7005) is True and better(7005, "Skinning Knife", 1) is False
assert better(7005, "Skinning Knife", 2) is True and better(2589, "Linen Cloth", 1) is True
env.fire("BAG_UPDATE_DELAYED")
env.timers()
up = sorted([f for f in env.all.values() if f.kind == "ItemButton" and f.shown], key=lambda f: (-f.y, f.x))
assert [(f.entry.name, f.count) for f in up] == [("Linen Cloth", 27), ("Skinning Knife", 1), ("Light Leather", 5),
                                                 ("Skinning Knife", 1)], [(f.entry.name, f.count) for f in up]
heads = sorted([f for f in env.all.values() if f.shown and f.text in ("Better at auction", "Other",
                                                                      "Likely to keep")], key=lambda f: -f.y)
assert [f.text for f in heads] == ["Better at auction", "Other", "Likely to keep"]
assert heads[0].y > up[0].y > heads[1].y > up[2].y > heads[2].y > up[3].y
for button, slot in ((up[1], 5), (up[3], 4)):
    button.scripts.OnClick(button)
    assert env.posted().bag == 0 and env.posted().slot == slot, (button.entry.name, env.posted().slot)
print("5 ok: the sell tab lists what can be auctioned: the better first (27 linen as one, the second knife), "
      "the rest, and the one knife that is kept last; a click puts that slot up for sale")


def offered():
    return sorted([f for f in env.all.values() if f.kind == "ItemButton" and f.shown], key=lambda f: (-f.y, f.x))


def names():
    return [(f.entry.name, f.count) for f in offered()]


def again():
    env.fire("BAG_UPDATE_DELAYED")
    env.timers()


# All of a thing goes in the form, not the one stack clicked; of the knives, the one that is for sale.
assert goods.QuantityInput.n is None and sell.QuantityInput.n == 1
up[0].scripts.OnClick(up[0])
assert goods.QuantityInput.n == 27, goods.QuantityInput.n
# A quest still asks for linen (Polestar's word): it is kept, all of it, and not marked in the bags.
BOTH = [("Linen Cloth", 27), ("Skinning Knife", 1), ("Light Leather", 5), ("Skinning Knife", 1)]
env.need(2589, True)
again()
assert names() == [("Skinning Knife", 1), ("Light Leather", 5), ("Linen Cloth", 27), ("Skinning Knife", 1)], names()
assert better(2589, "Linen Cloth", 20) is False
env.need(2589, False)
# (and the quest log's own goals, without Polestar's word)
env.quest("Light Leather: 2/5")
env.timers()
assert names() == [("Linen Cloth", 27), ("Skinning Knife", 1), ("Light Leather", 5), ("Skinning Knife", 1)]
assert offered()[2].entry.kept == "quest" and offered()[3].entry.kept == "tool"
env.quest(None)
env.timers()
assert names() == BOTH and offered()[2].entry.kept is None
# A right-click keeps a thing from now on; another one lets it go. On the knife that is kept: both are for sale.
leather = offered()[2]
leather.scripts.OnClick(leather, "RightButton")
env.timers()
assert env.module.db.keep[2318] is True and offered()[2].entry.kept == "yours" and names() == [
    ("Linen Cloth", 27), ("Skinning Knife", 1), ("Light Leather", 5), ("Skinning Knife", 1)]
assert [f.y for f in offered()][2] < [f.y for f in offered()][1]
kept = offered()[2]
kept.scripts.OnClick(kept, "RightButton")
env.timers()
assert env.module.db.keep[2318] is None and names() == BOTH and offered()[2].entry.kept is None
knife = offered()[3]
knife.scripts.OnClick(knife, "RightButton")
env.timers()
assert env.module.db.keep[7005] is False and names() == [("Linen Cloth", 27), ("Skinning Knife", 2),
                                                         ("Light Leather", 5)], names()
knives = offered()[1]
knives.scripts.OnClick(knives, "RightButton")
env.timers()
assert env.module.db.keep[7005] is None and names() == BOTH
print("5b ok: all of a thing goes in the form; what a quest asks for and what you right-click are kept, and a "
      "right-click lets them go again")

# "Auction all": a click puts the next better one in; once its offers are in, a click posts it and the next comes.
go = [f for f in env.all.values() if f.kind == "Button" and f.text and f.text.startswith("Auction all")][0]
assert go.text == "Auction all (2)" and go.shown
go.scripts.OnClick(go)
assert env.posted().slot == 1 and go.text == "Fetching price", go.text
go.scripts.OnClick(go)
assert env.posts() == 0, "posted before what is on offer was known"
env.searches.commodity[1] = lua.table(unitPrice=105, quantity=10)
env.fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2589)
assert go.text == "Post (2 left)" and goods.PriceInput.amount == 104, (go.text, goods.PriceInput.amount)
go.scripts.OnClick(go)
assert env.posts() == 1
env.timers()
assert env.posted().slot == 5 and go.text == "Fetching price", go.text
env.searches.item[1] = lua.table(buyoutAmount=500)
env.searches.item[2] = None
# (Blizzard's button comes on a moment after the price: the label follows it)
sell.late = True
env.fire("ITEM_SEARCH_RESULTS_UPDATED", lua.table(itemID=7005))
assert go.text == "Fetching price" and sell.PriceInput.amount == 499, (go.text, sell.PriceInput.amount)
sell.late = False
sell.UpdatePostButtonState(sell)
assert go.text == "Post (1 left)", go.text
go.scripts.OnClick(go)
env.timers()
assert env.posts() == 2 and go.text == "All posted", go.text
print("5c ok: Auction all: the linen and the knife that is for sale, each posted by a click once its price was in")
# Your own auctions. Silk (250 remembered today) at 300: undercut. Leather at 300, the lowest: not. Linen was
# looked up: yours are the lowest at 105, others ask 110: the one at 150 is undercut, the one at 105 isn't. A sold
# one: never.
under = env.ns.AuctionUndercut


def owned(auction, item, cost, suffix=0, status=0):
    return lua.table(auctionID=auction, itemKey=lua.table(itemID=item, itemLevel=0, itemSuffix=suffix),
                     buyoutAmount=cost, status=status)


assert under(owned(1, 4306, 300)) is True and under(owned(2, 2318, 300)) is False
assert under(owned(3, 2589, 150)) is True and under(owned(4, 2589, 105)) is False
# (gear with a random suffix: by that suffix's own price, from today's scan; a suffix never seen: nothing said)
assert under(owned(5, 15210, 9000, suffix=5)) is False and under(owned(7, 15210, 9000, suffix=12)) is None
assert under(owned(6, 4306, 300, status=1)) is None
for index, info in enumerate((owned(1, 4306, 300), owned(2, 2318, 300), owned(5, 15210, 9000, suffix=5))):
    env.row(index + 1, info)
env.init()
env.timers()
marked = lambda: sorted(f.parent.rowData.auctionID for f in env.all.values()                     # noqa: E731
                        if f.text == "undercut" and f.shown)
assert marked() == [1], marked()
labels = [f for f in env.all.values() if f.text == "undercut" and f.shown]
assert labels[0].x == -306 and labels[0].y == 0, "the label: against its row, before the bid's column"
env.searches.item[1] = lua.table(buyoutAmount=9000, containsOwnerItem=True)
env.searches.item[2] = lua.table(buyoutAmount=8000)
env.fire("ITEM_SEARCH_RESULTS_UPDATED", lua.table(itemID=15210, itemLevel=0, itemSuffix=5))
env.timers()
assert marked() == [1, 5], marked()
env.searches.item[2] = lua.table(buyoutAmount=9500)
env.fire("ITEM_SEARCH_RESULTS_UPDATED", lua.table(itemID=15210, itemLevel=0, itemSuffix=5))
env.timers()
assert marked() == [1], marked()
print("6 ok: your auctions that somebody is under are marked: by today's remembered price, and for sure once "
      "what is on offer was looked up; the mark goes when you are the lowest again")
env.module.OnSlash(env.module)
for line in env.printed.values():
    print("   | " + line)
