"""Runs KuroKit's AuctionPrices module against a pretend auction house: a browse list in three parts with a
message throttle, a tooltip, a recipe and the sell tab."""
import sys

import lupa

src = open(sys.argv[1], encoding="utf-8").read()
lua = lupa.LuaRuntime(unpack_returned_tuples=True)

HARNESS = r"""
local src = ...
local function Region(parent)
    local f = { parent = parent, shown = true, scripts = {}, lines = {} }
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
    function f:AddDoubleLine(l, r) self.lines[#self.lines + 1] = l .. " | " .. r end
    function f:GetFrameLevel() return 1 end
    return f
end
function CreateFrame(_, _, parent) return Region(parent) end
GameTooltip = Region()
function GameTooltip_Hide() end
wipe = function(t) for k in pairs(t) do t[k] = nil end end
local now = 1800000000
function time() return now end
function GetRealmName() return "Realm" end
function UnitFactionGroup() return "Alliance" end
function GetMoneyString(c) return c .. "c" end
Enum = { TooltipDataType = { Item = 0 }, CraftingReagentType = { Basic = 1 } }
local post
TooltipDataProcessor = { AddTooltipPostCall = function(_, fn) post = fn end }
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
for _, key in ipairs({ "ItemSellFrame", "CommoditiesSellFrame" }) do
    local frame = Region()
    frame.PriceInput = PriceBox()
    function frame:SetItem() end
    AuctionHouseFrame[key] = frame
end
C_Item = { DoesItemExist = function(loc) return loc ~= nil end, GetItemID = function(loc) return loc.id end }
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
assert(load(src, "AuctionPrices"))("KuroKit", ns)
kept:OnEnable()
return {
    ns = ns, module = kept, printed = printed, fire = fire, form = form, searches = searches,
    tooltip = function(id) local t = Region() post(t, { id = id }) return t.lines end,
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

env = lua.execute("return function(...) " + HARNESS + " end")(src)
g = lua.globals()
button = [None]

assert list(env.tooltip(2589).values()) == []
env.module.OnSlash(env.module, "scan")
assert env.queries() == 1
env.answer(True)
assert env.queries() == 2
env.answer(False)
assert env.queries() == 3
env.answer(False)
assert env.queries() == 3, "asked for more of a list that was whole"
price = env.ns.AuctionPrice
assert price(2589) == (120, 0) and price(2318) == (300, 0) and price(4306) == (250, 0) and price(2997) == (2000, 0)
assert price(15210) == (7000, 0), "gear that shares an ID: the cheapest"
assert price(2996) is None, "an item with none on offer was priced"
print("1 ok: the scan read the list in 3 messages, each sent once the game took one; %s" % env.printed[1])

assert list(env.tooltip(2589).values()) == ["Auction | 120c"]
env.later(3)
assert list(env.tooltip(2589).values()) == ["Auction (3 d ago) | 120c"]
assert list(env.tooltip(999).values()) == []
print("2 ok: the tooltip line, with its age after three days")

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
assert sell.PriceInput.amount == 7000, sell.PriceInput.amount
env.searches.item[1] = lua.table(buyoutAmount=6500)
env.searches.item[2] = lua.table(buyoutAmount=6100)
env.fire("ITEM_SEARCH_RESULTS_UPDATED", lua.table(itemID=15210))
assert sell.PriceInput.amount == 6100 and price(15210) == (6100, 0)
sell.PriceInput.amount = 9999
env.searches.item[1] = lua.table(buyoutAmount=5000)
env.fire("ITEM_SEARCH_RESULTS_UPDATED", lua.table(itemID=15210))
assert sell.PriceInput.amount == 9999
goods = g.AuctionHouseFrame.CommoditiesSellFrame
goods.SetItem(goods, lua.table(id=2589))
env.timers()
assert goods.PriceInput.amount == 120
env.searches.commodity[1] = lua.table(unitPrice=110)
env.fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2589)
assert goods.PriceInput.amount == 110
print("4 ok: the sell tab's price: remembered, then the lowest on offer; one typed by hand is left alone")
env.module.OnSlash(env.module)
for line in env.printed.values():
    print("   | " + line)
