"""Runs KuroKit's Bags module against a pretend game: Blizzard's bag state (individual or combined), a small
inventory and bank, frames that record where they are put."""
import sys

import re

import lupa

src = open(sys.argv[1], encoding="utf-8").read()
MODE = sys.argv[2] if len(sys.argv) > 2 else "individual"
# "dual" in place of the mode: DS Forever plays the game (its add-ons loaded, the game's gamepad interface
# on); the module stays off and Blizzard's bag frames stay where they are.
DUAL = MODE == "dual"
# Polestar paints by its own call for a bag window (Polestar.API.PaintBagButton, since 0.4.5); a third argument
# "api" is still taken, and changes nothing.
API = True
lua = lupa.LuaRuntime(unpack_returned_tuples=True)

HARNESS = r"""
local src, MODE, API = ...
local combined = MODE == "combined"
local combat = false
local frames = {}
local function Region(kind, name, parent, template)
    local f = { kind = kind, name = name, parent = parent, template = template, shown = true, scripts = {},
        scale = 1, alpha = 1 }
    -- (anything not written out below: a method that does nothing)
    setmetatable(f, { __index = function(_, k)
        if type(k) == "string" and k:match("^[A-Z]") then return function() end end
    end })
    function f:SetID(id) self.id = id end
    function f:GetID() return self.id end
    function f:GetParent() return self.parent end
    function f:SetParent(p) self.parent = p end
    function f:Show() local was = self.shown self.shown = true if not was and self.scripts.OnShow then self.scripts.OnShow(self) end end
    function f:Hide() local was = self.shown self.shown = false if was and self.scripts.OnHide then self.scripts.OnHide(self) end end
    function f:IsShown() return self.shown end
    function f:SetScript(n, fn) self.scripts[n] = fn end
    function f:SetPoint(point, rel, relPoint, x, y) self.x, self.y = x, y end
    function f:SetSize(w, h) self.w, self.h = w, h end
    function f:SetWidth(w) self.w = w end
    function f:SetText(s) self.text = s end
    function f:SetScale(s) self.scale = s end
    function f:GetScale() return self.scale end
    function f:SetAlpha(a) self.alpha = a end
    function f:GetAlpha() return self.alpha end
    function f:SetTexture(t) self.texture = t end
    function f:SetAtlas(a) self.atlas = a end
    function f:SetShown(on) self.shown = on end
    function f:CreateFontString() return Region("FontString", nil, self) end
    function f:CreateTexture() return Region("Texture", nil, self) end
    function f:GetBagID() return self.parent:GetID() end
    function f:SetHasItem(t) self.has = t end
    function f:SetItemButtonTexture(t) self.tex = t end
    function f:GetStringWidth() return #(self.text or "") * 6 end
    frames[#frames + 1] = f
    if name then _G[name] = f end
    if template == "ContainerFrameItemButtonTemplate" then f.icon = Region("Texture", nil, f) end
    return f
end
function CreateFrame(kind, name, parent, template)
    assert(not combat or template ~= "ContainerFrameItemButtonTemplate", "an item button made in combat")
    return Region(kind, name, parent, template)
end
UIParent = Region("Frame", "UIParent")
UISpecialFrames = {}
tinsert, wipe = table.insert, function(t) for k in pairs(t) do t[k] = nil end end
GameTooltip = Region("GameTooltip")
function GameTooltip_Hide() end
SOUNDKIT = setmetatable({}, { __index = function() return 1 end })
function PlaySound() end
function InCombatLockdown() return combat end
Enum = { ItemClass = { Consumable = 0, Container = 1, Weapon = 2, Gem = 3, Armor = 4, Reagent = 5, Projectile = 6,
    Tradegoods = 7, Recipe = 9, Quiver = 11, Questitem = 12, Key = 13, Miscellaneous = 15 },
    BankType = { Character = 0 }, BagIndex = { ReagentBag = 5 } }
NUM_TOTAL_BAG_FRAMES, NUM_CONTAINER_FRAMES, KEYRING_CONTAINER, NUM_BAG_SLOTS = 5, 7, -1, 4

-- The inventory: bag -> slot -> { id, name, class, quality, count, new, bound, quest }. Bag 6 is the bank's.
local SIZES = { [0] = 16, [1] = 10, [2] = 0, [3] = 0, [4] = 0, [5] = 4, [6] = 8 }
local KEYS = 4
local bags = { [-1] = { [2] = { id = 7146, name = "The Scarlet Key", class = 13, quality = 1 } },
    [0] = {
        [1] = { id = 6948, name = "Hearthstone", class = 15, quality = 1, bound = true },
        [2] = { id = 118, name = "Minor Healing Potion", class = 0, quality = 1, count = 5 },
        [3] = { id = 2589, name = "Linen Cloth", class = 7, quality = 1, count = 20 },
        [4] = { id = 2589, name = "Linen Cloth", class = 7, quality = 1, count = 7 },
        [5] = { id = 7073, name = "Broken Fang", class = 15, quality = 0 },
        [6] = { id = 2092, name = "Worn Dagger", class = 2, quality = 1 },
        [7] = { id = 2318, name = "Light Leather", class = 7, quality = 1, count = 3, new = true },
        [9] = { id = 6256, name = "Fishing Pole", class = 2, quality = 1 },
        [10] = { id = 779, name = "Shiny Seashell", class = 15, quality = 0 },
        [11] = { id = 5051, name = "Dig Rat", class = 12, quality = 1, quest = true },
        [12] = { id = 9000, name = "Basic Campfire Kit", class = 0, quality = 1, bound = true },
    },
    [1] = { [1] = { id = 2385, name = "Tarnished Chain Leggings", class = 4, quality = 2, bound = true },
        [4] = { id = 858, name = "Lesser Healing Potion", class = 0, quality = 1, count = 2 } },
    [5] = { [2] = { id = 2318, name = "Light Leather", class = 7, quality = 1, count = 4 } },
    [6] = { [3] = { id = 2589, name = "Linen Cloth", class = 7, quality = 1, count = 10 },
        [5] = { id = 2385, name = "Tarnished Chain Leggings", class = 4, quality = 2, bound = true } } }
local function item(bag, slot) return bags[bag] and bags[bag][slot] end
function GetKeyRingSize() return KEYS end
C_Container = {
    GetContainerNumSlots = function(bag) return SIZES[bag] or 0 end,
    GetContainerItemInfo = function(bag, slot)
        local it = item(bag, slot)
        if not it then return nil end
        return { iconFileID = it.id, stackCount = it.count or 1, quality = it.quality, itemID = it.id,
            hyperlink = "item:" .. it.id, isLocked = false, itemName = it.name, isBound = it.bound or false }
    end,
    GetContainerItemQuestInfo = function(bag, slot)
        local it = item(bag, slot)
        return { isQuestItem = it and it.quest or false }
    end,
    ContainerIDToInventoryID = function(bag) return 30 + bag end,
    -- (bag 5 is a crafting bag: it only takes some things)
    GetContainerNumFreeSlots = function(bag)
        local n = 0
        for slot = 1, SIZES[bag] or 0 do if not item(bag, slot) then n = n + 1 end end
        return n, bag == 5 and 8 or 0
    end,
    SortBags = function() end,
}
function GetInventoryItemTexture(_, slot) return slot == 31 and "bag-icon" or slot == 35 and "craft-icon" or nil end
function CursorHasItem() return false end
local picked = 0
function PickupBagFromSlot() picked = picked + 1 end
function PutItemInBag() end
C_NewItems = { IsNewItem = function(bag, slot) local it = item(bag, slot) return it and it.new or false end,
    ClearAll = function() for _, bag in pairs(bags) do for _, it in pairs(bag) do it.new = nil end end end }
C_Item = { GetItemInfoInstant = function(id)
    for _, bag in pairs(bags) do for _, it in pairs(bag) do if it.id == id then return id, "", "", "", 1, it.class, 0 end end end
end, GetDetailedItemLevelInfo = function() return 12 end }
C_ActionBar = { ShouldShowKeyring = function() return true end }
local dual = MODE == "dual"
C_AddOns = { IsAddOnLoaded = function(name) return dual and name == "WowCompanion" end }
local bankClosed = 0
C_Bank = { FetchPurchasedBankTabIDs = function() return { 6 } end, CloseBankFrame = function() bankClosed = bankClosed + 1 end }
BankFrame = Region("Frame", "BankFrame")
BankFrame.shown = false
local timers = {}
C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
for _, name in ipairs({ "ClearItemButtonOverlay", "SetItemButtonQuality", "SetItemButtonDesaturated" }) do _G[name] = function() end end
function SetItemButtonCount(button, n) button.count = n end

-- Blizzard's bags, as far as their state goes: a frame a bag (individual) or one for the held bags (combined).
local open = {}
ContainerFrameCombinedBags = Region("Frame", "ContainerFrameCombinedBags")
for i = 1, 7 do Region("Frame", "ContainerFrame" .. i) end
local function has(bag) return bag == 0 or bag == -1 or (bag <= 5 and (SIZES[bag] or 0) > 0) end
function IsBagOpen(bag)
    if combined and bag >= 0 and bag <= 4 then return open.all == true end
    return open[bag] == true
end
function OpenBag(bag) if not has(bag) then return end if combined and bag >= 0 and bag <= 4 then open.all = true else open[bag] = true end end
function CloseBag(bag) if combined and bag >= 0 and bag <= 4 then open.all = nil else open[bag] = nil end end
function OpenBackpack() OpenBag(0) end
function CloseBackpack() CloseBag(0) end
function CloseAllBags() open = {} end
function ToggleBackpack()
    if combined then if open.all then open.all = nil else open.all = true end
    elseif open[0] then CloseAllBags() else open[0] = true end
end
function ToggleBag(bag)
    if combined and bag >= 0 and bag <= 4 then ToggleBackpack() return end
    if open[bag] then if bag == 0 then CloseAllBags() else open[bag] = nil end elseif has(bag) then open[bag] = true end
end
function OpenAllBags()
    for bag = 0, 5 do if IsBagOpen(bag) then return end end
    for bag = 0, 5 do OpenBag(bag) end
end
function ToggleAllBags()
    local n, total = 0, 1
    if IsBagOpen(0) then n = n + 1 CloseBackpack() end
    if IsBagOpen(-1) then n = n + 1 CloseBag(-1) end
    for bag = 1, 5 do
        if not (combined and bag <= 4) then
            if (SIZES[bag] or 0) > 0 then total = total + 1 end
            if IsBagOpen(bag) then CloseBag(bag) n = n + 1 end
        end
    end
    if n < total then for bag = 0, 5 do OpenBag(bag) end end
end
function hooksecurefunc(name, hook)
    local orig = _G[name]
    _G[name] = function(...) local a, b = orig(...) hook(...) return a, b end
end

local ns, kept, handlers, printed = {}, nil, {}, {}
function ns.DualScreen() return C_AddOns.IsAddOnLoaded("WowCompanion") end
function ns:NewModule() kept = {} return kept end
function ns.safecall(f, ...) return f(...) end
function ns:On(event, fn) handlers[event] = handlers[event] or {} table.insert(handlers[event], fn) end
function ns:Print(s) printed[#printed + 1] = s end
-- (Auction Prices' answer: linen and the leggings are better auctioned; the leggings are bound, though)
function ns.AuctionBetter(id, name, count)
    assert(type(name) == "string" and type(count) == "number")
    return id == 2589 or id == 2385
end
assert(EUI_Bags == nil)
assert(load(src, "Bags"))("KuroKit", ns)
assert(EUI_Bags == nil, "a stand-in table for an older Polestar is still put up")
local marked = {}
Polestar = { API = { PaintBagButton = function(button, bag, slot, link)
    assert(type(bag) == "number" and type(slot) == "number")
    marked[button] = link or false
end } }
kept:OnEnable()
return {
    inside = function(f, w)
        while f do
            if f == w then return true end
            f = f.parent
        end
        return false
    end,
    frames = frames, bags = bags, printed = printed, module = kept, ns = ns, marked = marked,
    fire = function(event, ...) for _, fn in ipairs(handlers[event] or {}) do fn(event, ...) end end,
    tick = function(dt)
        local due = timers
        timers = {}
        for _, fn in ipairs(due) do fn() end
        for _, name in ipairs({ "KuroKitBags", "KuroKitBank" }) do
            local w = _G[name]
            if w.shown and w.scripts.OnUpdate then w.scripts.OnUpdate(w, dt or 0.3) end
        end
    end,
    setCombat = function(on) combat = on end,
    openState = function() local n = 0 for _ in pairs(open) do n = n + 1 end return n end,
    hideBlizzard = function() open = {} end,
    bankClosed = function() return bankClosed end,
    picked = function() return picked end,
}
"""

env = lua.execute("return function(...) " + HARNESS + " end")(src, MODE, API)
g = lua.globals()
if DUAL:
    # DS Forever plays the game: no window of ours, Blizzard's bag frames not put away, and the reason said
    assert g.KuroKitBags is None and g.KuroKitBank is None, "the bag window was built beside DS Forever"
    assert g.ContainerFrameCombinedBags.parent is None, "Blizzard's bag frame was put away"
    env.module.OnSlash(env.module)
    assert "DS Forever" in env.printed[len(env.printed)], list(env.printed.values())
    print("dual ok: with DS Forever playing the game the module stays off and leaves Blizzard's bag frames alone")
    sys.exit(0)
w, bw = g.KuroKitBags, g.KuroKitBank
GROUPS = ("New", "Consumable", "Quest", "Weapon", "Armor", "Other", "Reagent", "Trade Goods", "Recipe", "Profession",
          "Camping", "Ammo", "Bags", "Keys", "Miscellaneous", "Junk", "Empty")
TITLES = ("Soulbound", "Equipment", "Crafting")


def under(window):
    return [f for f in env.frames.values() if env.inside(f, window)]


def buttons(window):
    return [f for f in under(window) if f.template == "ContainerFrameItemButtonTemplate"]


def shown(window):
    return [b for b in buttons(window) if b.shown]


def texts(window, names):
    return [f for f in under(window) if f.kind == "FontString" and f.shown and f.text in names]


def order(fs):
    return [h.text for h in sorted(fs, key=lambda h: (-h.y, h.x))]


print("mode:", MODE, "(Polestar's own call paints the marks)" if API else "")
assert len(buttons(w)) == 16 + 10 + 4 + 4, len(buttons(w))
assert all(b.parent.id in (-1, 0, 1, 5) for b in buttons(w))
assert g.ContainerFrame1.parent is not None and g.ContainerFrame1.parent.shown is False
assert not w.shown
env.tick()
assert not w.shown
print("1 ok: %d buttons made, each under its bag's frame; Blizzard's frames are under a hidden one" % len(buttons(w)))

# The bag key: the window opens, and so do all of Blizzard's bags.
g.ToggleAllBags()
assert not w.shown
env.tick()
assert w.shown and g.IsBagOpen(0) and g.IsBagOpen(1)
env.tick()
names = order(texts(w, GROUPS))
assert names == ["New", "Consumable", "Quest", "Armor", "Other", "Weapon", "Trade Goods", "Profession", "Camping",
                 "Keys", "Junk", "Empty"], names
assert order(texts(w, TITLES)) == ["Soulbound", "Equipment", "Crafting"], order(texts(w, TITLES))
up = shown(w)
assert len(up) == 16, len(up)
free = sorted([b for b in up if not b.has], key=lambda b: -b.count)
assert [b.count for b in free] == [26 - 13, 3], [b.count for b in free]
assert free[1].parent.id == 5 and free[1].icon.alpha == 0.4 and free[0].icon.alpha == 1
assert free[1].tex == "craft-icon"
linen = [b for b in up if b.tex == 2589]
assert len(linen) == 1 and linen[0].count == 27, [(b.count) for b in linen]
cells = {(round(b.x), round(b.y)) for b in up}
assert len(cells) == len(up), "two buttons at one place"
assert all(0 <= b.x <= 11 * 42 and b.y <= -15 for b in up)
for h in texts(w, GROUPS):
    below = [b for b in up if round(b.x) == round(h.x) and round(b.y) == round(h.y - 15)]
    assert len(below) == 1, (h.text, h.x, h.y)
assert 12 + 9 * 42 - 5 + 10 <= w.w <= 12 + 12 * 42 - 5 + 10 and w.h > 64 + 36
gaps = sorted({round(b.x) for b in up})
auction = [f for f in env.frames.values() if f.kind == "FontString" and f.text == "AH" and f.shown]
assert len(auction) == 1 and auction[0].parent.tex == 2589, "the letters AH: on the linen only"
assert len([b for b in up if env.marked[b]]) == 14 and env.marked[free[0]] is False
print("2 ok: the bag key opens the window: %s; titles %s; 13 items in %d buttons (27 linen as one) and one "
      "free slot standing for %d, the crafting bag's 3 as another; Polestar's painter got every button; "
      "size %d x %d" % (", ".join(names), ", ".join(TITLES), len(up) - 2, free[0].count, w.w, w.h))

# The same key closes both.
g.ToggleAllBags()
env.tick()
assert not w.shown and env.openState() == 0
# The backpack key or a bag bar button opens everything too; the backpack key closes it again.
g.ToggleBag(1)
env.tick()
assert w.shown and g.IsBagOpen(0) and g.IsBagOpen(1)
env.tick()
g.ToggleBackpack()
env.tick()
assert not w.shown and env.openState() == 0, env.openState()
print("3 ok: one bag opened opens all; the backpack key closes all")

# A merchant opens them; Escape (Blizzard hides its frames without a call) is seen within a look.
g.OpenAllBags()
env.tick()
assert w.shown
env.hideBlizzard()
env.tick(0.3)
assert not w.shown
# Closing the window (its close button, Escape through UISpecialFrames) closes Blizzard's.
g.OpenAllBags()
env.tick()
assert w.shown
w.Hide(w)
assert env.openState() == 0
env.tick()
assert not w.shown
print("4 ok: follows Blizzard's bags closing behind its back; closing the window closes them")

# What was new stays in New while the window is open, and no longer is after it closed.
assert env.bags[0][7].new is None, "closing the window didn't clear what was new"
env.bags[0][7].new = True
g.OpenAllBags()
env.tick()
env.tick()
assert "New" in order(texts(w, GROUPS))
env.bags[0][7].new = None
env.fire("BAG_UPDATE", 0)
env.tick()
assert "New" in order(texts(w, GROUPS))
g.CloseAllBags()
env.tick()
g.OpenAllBags()
env.tick()
env.tick()
assert "New" not in order(texts(w, GROUPS))
# In combat nothing is made, and what is there still lays out.
env.setCombat(True)
env.bags[0][13] = lua.table(id=4306, name="Silk Cloth", quality=1, count=20, **{"class": 7})
env.fire("BAG_UPDATE", 0)
env.tick()
assert len(shown(w)) == 16, len(shown(w))  # (silk added; the leather no longer new joins the crafting bag's)
env.setCombat(False)
print("5 ok: New holds while open and clears on close; a change in combat lays out without making buttons")

# The bag slots: four of them, the first with its bag's picture; a click picks the bag up.
slots = [f for f in under(w) if f.kind == "Button" and f.w == 26]
assert len(slots) == 5, len(slots)
icons = [f.texture for s in slots for f in under(s) if f.kind == "Texture" and f.texture]
assert icons.count("bag-icon") == 1 and len(icons) == 5, icons
slots[0].scripts.OnClick(slots[0])
assert env.picked() == 1
# A click on "New": what was new is seen.
env.bags[0][7].new = True
env.fire("BAG_UPDATE", 0)
env.tick()
assert "New" in order(texts(w, GROUPS))
clear = [f for f in under(w) if f.kind == "Button" and f.h == 17 and f.shown]
assert len(clear) == 1, len(clear)
clear[0].scripts.OnClick(clear[0])
env.tick()
assert "New" not in order(texts(w, GROUPS)) and env.bags[0][7].new is None
assert not [f for f in under(w) if f.kind == "Button" and f.h == 17 and f.shown]
print("6 ok: five bag slots (the crafting bag's too), each with its bag's picture or the empty slot's; a click picks the bag up; "
      "a click on New clears it")

# The bank: ours opens in place of Blizzard's, which is shrunk away; closing ours ends the visit.
bf = g.BankFrame
bf.shown = True
env.fire("BANKFRAME_OPENED")
env.tick()
env.tick()
assert bw.shown and bf.scale == 0.001 and bf.alpha == 0 and env.ns.windowsLeave[bf]
bank_up = shown(bw)
assert len(buttons(bw)) == 8 and all(b.parent.id == 6 for b in buttons(bw))
assert order(texts(bw, GROUPS)) == ["Armor", "Trade Goods", "Empty"], order(texts(bw, GROUPS))
assert len(bank_up) == 3 and [b.count for b in bank_up if not b.has] == [6]
bw.Hide(bw)
assert env.bankClosed() == 1
bf.shown = False
env.fire("BANKFRAME_CLOSED")
assert bf.scale == 1 and bf.alpha == 1 and not bw.shown and env.bankClosed() == 1
# Blizzard's own bank for a visit: ours steps aside without ending the visit.
bf.shown = True
env.fire("BANKFRAME_OPENED")
env.tick()
own = [f for f in under(bw) if f.text == "Blizzard's bank"][0]
own.scripts.OnClick(own)
assert not bw.shown and bf.scale == 1 and env.bankClosed() == 1
print("7 ok: the bank window stands in for Blizzard's (tucked away, put back after); its bank button hands "
      "the visit to Blizzard's")
env.module.OnSlash(env.module)
for line in env.printed.values():
    print("   | " + line)

# The Camping group's names: exact (an everyday word inside another item's name is no match), the blueprints by
# how they start, the seeds by how they end.
block = re.search(r"local CAMPING = \{\}.*?\nlocal function Camping\(name\).*?\nend\n", src, re.S).group(0)
camping = lupa.LuaRuntime().execute(block + "return function(name) return Camping(name:lower()) and true or false end")
for name, expected in (("Anvil", True), ("Loom", True), ("Repair Bot", True), ("Cozy Sleeping Bag", True),
                       ("Blueprint: Loom", True), ("Scarce Herb Seeds", True), ("Plague Doctor's Laboratory", True),
                       ("Gloomrise Toxin Sample", False), ("Field Repair Bot 74A", False), ("Black Lodestone", False),
                       ("Rig Blueprints", False), ("Linen Cloth", False)):
    assert camping(name) is expected, name
print("8 ok: the Camping group takes the camp's items by their exact names, the blueprints and the seeds")
