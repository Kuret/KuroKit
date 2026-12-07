-- Bags: one bag window and one bank window in the default look, with the
-- items grouped the way the owner had them in Baganator:
--     New
--     Consumable, Quest
--     Soulbound:  Weapon, Armor, Other
--     Equipment:  Weapon, Armor
--     Crafting:   Reagent, Trade Goods, Recipe
--     Profession, Camping, Ammo, Bags, Keys, Miscellaneous, Other
--     Junk, Empty
-- Identical items show as one button with their total; the free slots as
-- one, with their count (drop an item on it as on any slot), and those of a
-- bag that only takes some things (a crafting bag) as one of their own, with
-- that bag's picture. A click on "New" says you've seen them.
--   * the bag window opens and closes wherever the game's bags do: the bag
--     keys, the bag bar, a merchant, the bank, the mail; Escape closes it
--   * the bank window opens with the bank, in place of Blizzard's; its bank
--     button brings Blizzard's back for that visit (to buy a slot)
--   * the items are the game's own bag buttons, so clicks, drags, tooltips,
--     selling, banking, splitting, links and cooldowns are Blizzard's
--   * search at the top; at the bottom the bag slots (drag a bag in or
--     out), the free slots and your money
--   * equipment has its item level in a corner, junk is grey, and Polestar's
--     marks show on the items
--   * with Auction Prices on, what is better auctioned than sold to a vendor
--     has the letters AH in its bottom left corner (not the one profession
--     tool or piece of camp gear you'd keep)
--   * with Movable Windows on, both move and scale like the other windows
--
-- How: a button from Blizzard's own template (ContainerFrameItemButton-
-- Template) for every slot, made once, out of combat, each under a plain
-- frame whose ID is its bag (the template reads its bag from its parent's
-- ID; writing the button's own bag field would taint item use). A button
-- stays its slot's for good; the layout only moves them. They are refreshed
-- the way Blizzard's bag frames refresh theirs.
-- Blizzard's bag frames keep working, out of sight (under a hidden frame):
-- every way the game opens or closes bags still runs its own code on them,
-- and the bag window follows a frame later: shown while they are open, and
-- closing them when it is closed. Bags opened one at a time (a bag bar click)
-- open all of them, so there is one state: open or closed. The keyring's
-- keys are in the window too (its Blizzard frame is one of the hidden ones).
-- Blizzard's bank frame has to stay shown for the bank to stay open (hiding
-- it ends the visit), so it is shrunk to nothing and made clear instead.
-- The Profession and Camping groups go by the items' English names.
-- Polestar's marks: Polestar paints bag buttons of the addons it knows. One
-- of those hands it every button through a global table EUI_Bags with one
-- function; where that addon isn't installed, this file puts up that table
-- (before Polestar loads: KuroKit comes first in the alphabet) and hands
-- Polestar our buttons the same way.
-- Off while Baganator or another bag addon is loaded.
-- Cost: nothing while closed but a flag per bag event; open, one layout per
-- frame at most when something changed, and a look at Blizzard's state four
-- times a second.
local _, ns = ...

local M = ns:NewModule("Bags", {
    title = "Bags",
    group = "Interface",
    desc = "A bag window and a bank window in the default look with the items grouped (consumables, soulbound, "
        .. "equipment, crafting, profession, camping, junk last), identical items as one and the free slots as "
        .. "one. They open wherever the game's bags and bank do. Not while Baganator is on.",
})

local SIZE = 37         -- an item button (the template's own size)
local GAP = 5           -- between buttons
local STEP = SIZE + GAP
local HEADER = 15       -- a group's name over its items
local BLOCK_GAP = 9     -- under a group
local TITLE = 20        -- a part's title ("Soulbound")
local RULE_GAP = 8      -- round the line between two parts
local GROUP_GAP = 14    -- between two groups side by side
local MIN_COLUMNS = 9   -- a window is never narrower than this many items (room for its bottom row)
local PAD_LEFT, PAD_RIGHT, PAD_TOP, PAD_BOTTOM = 12, 10, 64, 46 -- (the bottom: the bag slots' row and room over it)
local SLOT = 26         -- a bag slot's button
local POLL = 0.25       -- seconds between looks at Blizzard's bags while open
local TUCKED = 0.001    -- Blizzard's bank frame's scale while ours stands in
local OTHER_ADDONS = { "Baganator", "BagSmith", "Bagnon", "AdiBags", "ArkInventory", "EllesmereUIBags" }
local EMPTY_BAG = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Bag"

-- The window's parts, each a row of groups (and a title for some), in order.
local PARTS = {
    { "New" },
    { "Consumable", "Quest" },
    { title = "Soulbound", "BoundWeapon", "BoundArmor", "BoundOther" },
    { title = "Equipment", "Weapon", "Armor" },
    { title = "Crafting", "Reagent", "TradeGoods", "Recipe" },
    { "Profession", "Camping", "Ammo", "Bags", "Keys", "Miscellaneous", "Other" },
    { "Junk", "Free" },
}
local LABEL = { BoundWeapon = "Weapon", BoundArmor = "Armor", BoundOther = "Other", TradeGoods = "Trade Goods",
    Free = "Empty" }
local RANK, GROUP = {}, {} -- a group's place in that order; and there: its name and its part
for index, part in ipairs(PARTS) do
    for _, key in ipairs(part) do
        GROUP[#GROUP + 1] = { label = LABEL[key] or key, part = index }
        RANK[key] = #GROUP
    end
end
-- An item's group by its class (Enum.ItemClass), for what no rule caught.
local BY_CLASS = {}
for member, key in pairs({ Consumable = "Consumable", Questitem = "Quest", Weapon = "Weapon", Armor = "Armor",
    Reagent = "Reagent", Tradegoods = "TradeGoods", Gem = "TradeGoods", Recipe = "Recipe", Projectile = "Ammo",
    Quiver = "Bags", Container = "Bags", Key = "Keys", Miscellaneous = "Miscellaneous" }) do
    local class = Enum.ItemClass and Enum.ItemClass[member]
    if class then BY_CLASS[class] = RANK[key] end
end
local WEAPON, ARMOR = Enum.ItemClass and Enum.ItemClass.Weapon, Enum.ItemClass and Enum.ItemClass.Armor
local GEAR = { [RANK.Weapon] = true, [RANK.Armor] = true, [RANK.BoundWeapon] = true, [RANK.BoundArmor] = true }
-- The owner's own two groups. Profession: items whose (English) name holds one of these.
local PROFESSION = { "runed copper rod", "runed silver rod", "runed golden rod", "runed truesilver rod",
    "runed arcanite rod", "flint and tinder", "fishing pole", "skinning knife", "mining pick", "blacksmith hammer",
    "arclight spanner", "gyromatic micro-adjustor", "philosopher's stone", "salt shaker" }
-- Camping: WoW Forever's camp, by the items' exact (English) names as the game's item table has them (build
-- 1.60.1.71139). Exact, because many are everyday words ("Anvil", "Loom", "Repair Bot") that other items'
-- names hold. What is placed at a camp, what powers one of those, the sleeping bag and the camper's lure;
-- and, by how a name starts or ends, the blueprints that teach placing one and the greenhouse's seeds.
local CAMPING = {}
for _, name in ipairs({
    -- (the campfires and what stands round them)
    "basic campfire kit", "journeyman campfire kit", "expert campfire kit", "camp tent", "camp chair",
    "cozy sleeping bag", "faction banner", "enchanted lute", "fish bowl", "first aid kit", "incense candle",
    "lodestone", "mana well", "cookie's feast", "field guide", "rock garden", "collecting basket",
    -- (the camp's workshops)
    "anvil", "sharpening wheel", "master forge", "molten foundry", "arcane forge", "arcane salvager", "iron oven",
    "fermenter", "alchemy laboratory", "plague doctor's laboratory", "toxin study", "anarchist's workbench",
    "trapper's workbench", "tanning rack", "spinning wheel", "sewing machine", "loom", "greenhouse",
    "seed hybridizer", "fishing hut", "fishing rack", "repair bot", "reagent bot",
    -- (what powers a workshop)
    "lich's index finger", "golem heart", "maker's spark", "essence of anarchy", "undeath engine", "bottled screams",
    "camper's lure",
}) do
    CAMPING[name] = true
end
local function Camping(name)
    return CAMPING[name] or name:sub(1, 11) == "blueprint: " or name:sub(-10) == "herb seeds"
end

-- Polestar's marks (see the top): the painters handed to EUI_Bags.RegisterItemOverlayIcon, by who gave them.
local painters = {}
if _G.EUI_Bags == nil then
    _G.EUI_Bags = { RegisterItemOverlayIcon = function(name, paint)
        if type(paint) == "function" then painters[name or #painters + 1] = paint end
    end }
end

local bags, bank        -- the two windows (views, below); nil while the module is off
local banished          -- the hidden frame Blizzard's bag frames are under
local lastBag = 4       -- the last bag Blizzard's bag frames count
local lastHeld = 4      -- the last bag there is (a crafting bag comes after those)
local keyring           -- the keyring's bag ID while this client has one, else nil
local levels = {}       -- button -> its item level text
local auctions = {}     -- button -> its "AH"
local details = {}      -- what a painter is handed with a button: { bag, slot, info, itemLink }
local pending = false   -- a look at Blizzard's bags is due
local syncing = false   -- we are the one opening or closing them
local sincePoll = 0
local bankWas           -- Blizzard's bank frame's scale and alpha before it was tucked away
local ownBank = false   -- Blizzard's bank frame is the one in use this visit
local leaving = false   -- our bank window is closing without the bank closing

local function Slots(bag)
    if bag == keyring then return GetKeyRingSize() or 0 end
    return C_Container.GetContainerNumSlots(bag) or 0
end

---------------------------------------------------------------------------
-- Blizzard's bags: out of sight, and their state
---------------------------------------------------------------------------
local function Banish()
    for i = 1, NUM_CONTAINER_FRAMES or 6 do
        local frame = _G["ContainerFrame" .. i]
        if frame then frame:SetParent(banished) end
    end
    if ContainerFrameCombinedBags then ContainerFrameCombinedBags:SetParent(banished) end
end

-- How many of the bags are open on Blizzard's side, of how many there are; and whether the keyring is.
local function OpenCount()
    local open, all = 0, 0
    for bag = 0, lastBag do
        if bag == 0 or Slots(bag) > 0 then
            all = all + 1
            if IsBagOpen(bag) then open = open + 1 end
        end
    end
    return open, all, keyring ~= nil and IsBagOpen(keyring)
end

local function CloseBlizzard()
    CloseAllBags()
    if keyring and IsBagOpen(keyring) then CloseBag(keyring) end
end

-- The bag window follows Blizzard's bags: any of them opened while it is closed opens it (and the rest of
-- them: one state for all); any of them closed while it is open closes it and them.
local function Sync()
    pending = false
    if syncing or not bags then return end
    syncing = true
    local open, all, keys = OpenCount()
    if bags.window:IsShown() then
        if open < all then
            CloseBlizzard()
            bags.window:Hide()
        end
    elseif open > 0 or keys then
        for bag = 0, lastBag do
            if (bag == 0 or Slots(bag) > 0) and not IsBagOpen(bag) then
                if bag == 0 then OpenBackpack() else OpenBag(bag) end
            end
        end
        -- (the game may refuse to open bags at all: then this stays closed too)
        if OpenCount() > 0 then bags.window:Show() else CloseBlizzard() end
    end
    syncing = false
end

-- After any of Blizzard's bag calls, once it has run to its end (they call each other).
local function Later()
    if pending then return end
    pending = true
    C_Timer.After(0, function() ns.safecall(Sync) end)
end

---------------------------------------------------------------------------
-- Buttons
---------------------------------------------------------------------------
-- A button for every slot a view has; made out of combat only. True when none is missing.
local function EnsureButtons(view)
    local complete = true
    for _, bag in ipairs(view.Bags()) do
        local slots = Slots(bag)
        local row = view.buttons[bag]
        if slots > (row and #row or 0) then
            if InCombatLockdown() then
                complete = false
            else
                if not row then
                    local frame = CreateFrame("Frame", nil, view.content)
                    frame:SetAllPoints(view.content)
                    frame:SetID(bag)
                    view.bagFrames[bag] = frame
                    row = {}
                    view.buttons[bag] = row
                end
                for slot = #row + 1, slots do
                    local button = CreateFrame("ItemButton", nil, view.bagFrames[bag],
                        "ContainerFrameItemButtonTemplate")
                    button:SetID(slot)
                    button:Hide()
                    row[slot] = button
                end
            end
        end
    end
    return complete
end

local function LevelText(button)
    local text = levels[button]
    if not text then
        text = button:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
        text:SetPoint("TOPLEFT", button, "TOPLEFT", 2, -2)
        levels[button] = text
    end
    return text
end

-- A slot's button brought up to date, as Blizzard's bag frames do theirs (ContainerFrameMixin:UpdateItems).
local function Paint(entry)
    local button, bag, slot, info = entry.button, entry.bag, entry.slot, entry.info
    local texture, quality = info and info.iconFileID, info and info.quality
    local quest = C_Container.GetContainerItemQuestInfo(bag, slot)
    ClearItemButtonOverlay(button)
    button:SetHasItem(texture)
    button:SetItemButtonTexture(texture)
    button:SyncAppearanceWithHasItem()
    SetItemButtonQuality(button, quality, info and info.hyperlink, false, info and info.isBound)
    -- (identical items stand as one, with their total; the free slots as one, with their number)
    SetItemButtonCount(button, entry.total or (info and info.stackCount))
    button:UpdateExtended()
    button:UpdateQuestItem(quest and quest.isQuestItem, quest and quest.questID, quest and quest.isActive)
    button:UpdateNewItem(quality)
    button:UpdateJunkItem(quality, info and info.hasNoValue)
    button:UpdateItemContextMatching()
    button:UpdateCooldown(texture)
    button:SetReadable(info and info.isReadable)
    button:SetMatchesSearch(not (info and info.isFiltered))
    -- Ours: junk grey, and an item level on equipment.
    SetItemButtonDesaturated(button, (info and info.isLocked) or entry.rank == RANK.Junk)
    -- (the free slots of a bag that only takes some things: that bag's picture, faint)
    if entry.picture then button:SetItemButtonTexture(entry.picture) end
    if button.icon and button.icon.SetAlpha then button.icon:SetAlpha(entry.picture and 0.4 or 1) end
    local level = GEAR[entry.rank] and info.hyperlink and C_Item.GetDetailedItemLevelInfo
        and C_Item.GetDetailedItemLevelInfo(info.hyperlink)
    if level and level > 1 then
        local text = LevelText(button)
        text:SetText(level)
        text:Show()
    elseif levels[button] then
        levels[button]:Hide()
    end
    -- What is better auctioned than sold to a vendor (Auction Prices knows): the letters AH.
    local auction = info and entry.id and not info.isBound and ns.AuctionBetter
        and ns.AuctionBetter(entry.id, info.itemName, entry.total or info.stackCount, info.hyperlink)
    local mark = auctions[button]
    if auction and not mark then
        mark = button:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
        mark:SetPoint("BOTTOMLEFT", button, "BOTTOMLEFT", 2, 2)
        mark:SetText("AH")
        mark:SetTextColor(0.25, 0.9, 0.25)
        auctions[button] = mark
    end
    if mark then mark:SetShown(auction and true or false) end
    -- Polestar's marks (an empty slot too: it takes its marks off).
    if next(painters) then
        details.bag, details.slot, details.info, details.itemLink = bag, slot, info, info and info.hyperlink
        for _, paint in pairs(painters) do pcall(paint, button, details) end
    end
end

local function Named(name, list)
    for _, part in ipairs(list) do
        if name:find(part, 1, true) then return true end
    end
    return false
end

-- For Auction Prices: whether a thing is one you'd keep one of whatever it would fetch: a profession's tool or
-- a piece of camp gear (not the blueprints and the seeds).
function ns.KeepItem(name)
    name = type(name) == "string" and name:lower() or ""
    return Named(name, PROFESSION) or CAMPING[name] == true
end

-- The group an item goes in.
local function Rank(view, bag, slot, info, class)
    if view.recent and view.recent[bag * 1000 + slot] then return RANK.New end
    local name = type(info.itemName) == "string" and info.itemName:lower() or ""
    if Named(name, PROFESSION) then return RANK.Profession end
    if Camping(name) then return RANK.Camping end
    if info.quality == 0 and not info.hasNoValue then return RANK.Junk end
    if bag == keyring then return RANK.Keys end
    if info.isBound then
        return class == WEAPON and RANK.BoundWeapon or class == ARMOR and RANK.BoundArmor or RANK.BoundOther
    end
    local quest = C_Container.GetContainerItemQuestInfo(bag, slot)
    if quest and (quest.isQuestItem or quest.questID) then return RANK.Quest end
    return BY_CLASS[class] or RANK.Other
end

local function Before(a, b)
    if a.rank ~= b.rank then return a.rank < b.rank end
    if a.quality ~= b.quality then return a.quality > b.quality end
    if a.class ~= b.class then return a.class < b.class end
    if a.sub ~= b.sub then return a.sub < b.sub end
    if a.id ~= b.id then return a.id < b.id end
    if a.link ~= b.link then return a.link < b.link end
    if a.count ~= b.count then return a.count > b.count end
    if a.bag ~= b.bag then return a.bag < b.bag end
    return a.slot < b.slot
end

---------------------------------------------------------------------------
-- The layout
---------------------------------------------------------------------------
-- A font string or texture of a view's, the `index`-th of its kind (made when first needed).
local function Piece(view, kind, index, make)
    local list = view[kind]
    local piece = list[index]
    if not piece then
        piece = make(view.content)
        list[index] = piece
    end
    piece:Show()
    return piece
end

local function NewHeader(content)
    local header = content:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    header:SetJustifyH("LEFT")
    header:SetWordWrap(false)
    return header
end

local function NewTitle(content)
    local title = content:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    title:SetJustifyH("LEFT")
    return title
end

local function NewRule(content)
    local rule = content:CreateTexture(nil, "ARTWORK")
    rule:SetColorTexture(1, 1, 1, 0.14)
    rule:SetHeight(1)
    return rule
end

local function Layout(view)
    view.dirty = false
    EnsureButtons(view)
    local columns, entries, shown = view.columns, view.entries, view.shown
    local count, free, freeEntry, special = 0, 0, nil, nil
    for _, bag in ipairs(view.Bags()) do
        local row, slots = view.buttons[bag], Slots(bag)
        -- (a bag that only takes some things has its free slots counted by themselves)
        local family = bag ~= keyring and C_Container.GetContainerNumFreeSlots
            and select(2, C_Container.GetContainerNumFreeSlots(bag))
        local own = type(family) == "number" and family ~= 0 and { rank = RANK.Free, total = 0, bag = bag }
        for slot, button in ipairs(row or {}) do
            local key = bag * 1000 + slot
            local info = slot <= slots and C_Container.GetContainerItemInfo(bag, slot) or nil
            if info and info.itemID then
                if view.recent then
                    if C_NewItems.IsNewItem(bag, slot) then
                        view.recent[key] = info.itemID
                    elseif view.recent[key] ~= info.itemID then
                        view.recent[key] = nil
                    end
                end
                count = count + 1
                local entry = entries[count] or {}
                entries[count] = entry
                local _, _, _, _, _, class, sub = C_Item.GetItemInfoInstant(info.itemID)
                entry.button, entry.bag, entry.slot, entry.info = button, bag, slot, info
                entry.rank, entry.quality = Rank(view, bag, slot, info, class), info.quality or 1
                entry.class, entry.sub = class or 99, sub or 99
                entry.id, entry.count, entry.total = info.itemID, info.stackCount or 1, nil
                entry.link = type(info.hyperlink) == "string" and info.hyperlink or ""
            else
                if view.recent then view.recent[key] = nil end
                button:Hide()
                -- (a free slot of the keyring isn't one to put things in)
                if slot <= slots and bag ~= keyring then
                    if own then
                        own.total = own.total + 1
                        if not own.button then own.button, own.slot = button, slot end
                    else
                        free = free + 1
                        freeEntry = freeEntry or { button = button, bag = bag, slot = slot }
                    end
                end
            end
        end
        if own and own.button then
            local ok, slot = pcall(C_Container.ContainerIDToInventoryID, bag)
            own.picture = ok and slot and GetInventoryItemTexture("player", slot) or nil
            special = special or {}
            special[#special + 1] = own
        end
    end
    for i = #entries, count + 1, -1 do entries[i] = nil end
    table.sort(entries, Before)
    -- Identical items in a group: one button (the largest stack's) with their total.
    local n = 0
    for _, entry in ipairs(entries) do
        local lead = shown[n]
        if lead and lead.rank == entry.rank and lead.link ~= "" and lead.link == entry.link then
            lead.total = (lead.total or lead.count) + entry.count
            entry.button:Hide()
        else
            n = n + 1
            shown[n] = entry
        end
    end
    -- The free slots: the first of them, last in the window.
    if freeEntry then
        freeEntry.rank, freeEntry.total = RANK.Free, free
        n = n + 1
        shown[n] = freeEntry
    end
    for _, own in ipairs(special or {}) do
        n = n + 1
        shown[n] = own
    end
    for i = #shown, n + 1, -1 do shown[i] = nil end

    -- A part a line (or more), under a line across and its title; in it the groups side by side, each as
    -- wide as its items or its name, while they fit a row; a group that needs more than a row has rows to
    -- itself. The window is as wide as its widest row.
    local most = columns * STEP - GAP
    local x, y, part, index, widest = 0, 0, nil, 1, 0
    local headers, titles, rules = 0, 0, 0
    local clear = view.clearNew
    if clear then clear:Hide() end
    while index <= n do
        local rank, last = shown[index].rank, index
        while last < n and shown[last + 1].rank == rank do last = last + 1 end
        local group, size = GROUP[rank], last - index + 1
        headers = headers + 1
        local header = Piece(view, "headers", headers, NewHeader)
        header:SetWidth(0)
        header:SetText(group.label)
        local wide = math.max(math.min(size, columns) * STEP - GAP, math.ceil(header:GetStringWidth() or 0))
        if group.part ~= part then
            if x > 0 then x, y = 0, y + HEADER + SIZE + BLOCK_GAP end
            if part then
                rules = rules + 1
                local rule = Piece(view, "rules", rules, NewRule)
                rule:SetPoint("TOPLEFT", view.content, "TOPLEFT", 0, -(y - 1))
                rule:SetPoint("TOPRIGHT", view.content, "TOPRIGHT", 0, -(y - 1))
                y = y + RULE_GAP
            end
            part = group.part
            if PARTS[part].title then
                titles = titles + 1
                local title = Piece(view, "titles", titles, NewTitle)
                title:SetText(PARTS[part].title)
                title:SetPoint("TOPLEFT", view.content, "TOPLEFT", 0, -y)
                y = y + TITLE
            end
        elseif x > 0 and x + wide > most then
            x, y = 0, y + HEADER + SIZE + BLOCK_GAP
        end
        header:SetPoint("TOPLEFT", view.content, "TOPLEFT", x, -y)
        if clear and rank == RANK.New then
            clear:SetPoint("TOPLEFT", header, "TOPLEFT", -2, 2)
            clear:SetSize(wide + 4, HEADER + 2)
            clear:Show()
        end
        for i = 0, size - 1 do
            local entry = shown[index + i]
            entry.button:ClearAllPoints()
            entry.button:SetPoint("TOPLEFT", view.content, "TOPLEFT", x + (i % columns) * STEP,
                -(y + HEADER + math.floor(i / columns) * STEP))
            Paint(entry)
            entry.button:Show()
        end
        widest = math.max(widest, x + wide)
        local rows = math.ceil(size / columns)
        if rows > 1 then
            x, y = 0, y + HEADER + rows * STEP - GAP + BLOCK_GAP
        else
            x = x + wide + GROUP_GAP
        end
        index = last + 1
    end
    if x > 0 then y = y + HEADER + SIZE + BLOCK_GAP end
    for i = headers + 1, #view.headers do view.headers[i]:Hide() end
    for i = titles + 1, #view.titles do view.titles[i]:Hide() end
    for i = rules + 1, #view.rules do view.rules[i]:Hide() end
    view.freeText:SetText(free .. " free")
    view.window:SetSize(PAD_LEFT + math.max(widest, MIN_COLUMNS * STEP - GAP) + PAD_RIGHT,
        PAD_TOP + math.max(SIZE, y - BLOCK_GAP) + PAD_BOTTOM)
    if view.After then view.After() end
end

local function Stale()
    if bags then bags.dirty = true end
    if bank then bank.dirty = true end
end
ns.BagsStale = Stale

---------------------------------------------------------------------------
-- The windows
---------------------------------------------------------------------------
-- A window with its place for the items: { window, content, freeText, buttons, ... }.
local function NewView(name, title, icon, columns, Bags)
    local view = { columns = columns, Bags = Bags, dirty = true, bagFrames = {}, buttons = {}, entries = {},
        shown = {}, headers = {}, titles = {}, rules = {} }
    local window = CreateFrame("Frame", name, UIParent, "PortraitFrameFlatTemplate")
    window:SetFrameStrata("MEDIUM")
    window:SetToplevel(true)
    window:EnableMouse(true)
    window:SetClampedToScreen(true)
    window:SetSize(PAD_LEFT + columns * STEP - GAP + PAD_RIGHT, 300)
    window:Hide()
    if window.SetPortraitToAsset then window:SetPortraitToAsset(icon) end
    if window.SetTitle then window:SetTitle(title) end
    window.onCloseCallback = function() window:Hide() end
    tinsert(UISpecialFrames, name)
    view.window = window
    view.content = CreateFrame("Frame", nil, window)
    view.content:SetPoint("TOPLEFT", window, "TOPLEFT", PAD_LEFT, -PAD_TOP)
    view.content:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -PAD_RIGHT, PAD_BOTTOM)
    view.freeText = window:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    view.freeText:SetPoint("BOTTOMLEFT", window, "BOTTOMLEFT", PAD_LEFT + 2, 13)
    return view
end

-- The bag slots: each shows its bag; a click or drag picks it up, an item or bag dropped on it goes in.
local function BagSlots(view)
    view.slots = {}
    for bag = 1, lastHeld do
        local ok, slot = pcall(C_Container.ContainerIDToInventoryID, bag)
        if not (ok and type(slot) == "number") then break end
        local button = CreateFrame("Button", nil, view.window)
        button:SetSize(SLOT, SLOT)
        button:SetPoint("BOTTOMLEFT", view.window, "BOTTOMLEFT", PAD_LEFT + (bag - 1) * (SLOT + 3), 6)
        button.icon = button:CreateTexture(nil, "ARTWORK")
        button.icon:SetAllPoints()
        button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
        button:RegisterForDrag("LeftButton")
        button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        local function Move()
            if InCombatLockdown() then return end
            if CursorHasItem() then PutItemInBag(slot) else PickupBagFromSlot(slot) end
        end
        button:SetScript("OnClick", Move)
        button:SetScript("OnDragStart", Move)
        button:SetScript("OnReceiveDrag", Move)
        button:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            if not GameTooltip:SetInventoryItem("player", slot) then
                GameTooltip:SetText(EQUIP_CONTAINER or "Bag slot", 1, 1, 1)
            end
            GameTooltip:Show()
        end)
        button:SetScript("OnLeave", GameTooltip_Hide)
        view.slots[bag] = { button = button, slot = slot }
    end
    if #view.slots > 0 then
        view.freeText:ClearAllPoints()
        view.freeText:SetPoint("LEFT", view.slots[#view.slots].button, "RIGHT", 8, 0)
    end
    view.After = function()
        for _, at in ipairs(view.slots) do
            at.button.icon:SetTexture(GetInventoryItemTexture("player", at.slot) or EMPTY_BAG)
        end
    end
end

local function BuildBags()
    bags = NewView("KuroKitBags", COMBINED_BAG_TITLE or "Bags", "Interface/Icons/Inv_misc_bag_08", 12, function()
        local list = {}
        if keyring then list[1] = keyring end
        for bag = 0, lastHeld do list[#list + 1] = bag end
        return list
    end)
    bags.recent = {}
    local window = bags.window
    window:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -90, 130)
    local search = CreateFrame("EditBox", "KuroKitBagsSearch", window, "BagSearchBoxTemplate")
    search:SetSize(170, 20)
    search:SetPoint("TOPLEFT", window, "TOPLEFT", 70, -34)
    local money = CreateFrame("Frame", "KuroKitBagsMoney", window, "ContainerMoneyFrameTemplate")
    money:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -4, 11)
    if type(money.Border) == "table" then money.Border:Hide() end -- (the box round it: the window is frame enough)
    BagSlots(bags)
    -- "New", clicked: they have been seen.
    local clear = CreateFrame("Button", nil, bags.content)
    clear:SetScript("OnClick", function()
        wipe(bags.recent)
        C_NewItems.ClearAll()
        bags.dirty = true
    end)
    clear:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT")
        GameTooltip:SetText("Click: these are no longer new", 1, 1, 1)
        GameTooltip:Show()
    end)
    clear:SetScript("OnLeave", GameTooltip_Hide)
    clear:Hide()
    bags.clearNew = clear

    window:SetScript("OnShow", function()
        PlaySound(SOUNDKIT.IG_BACKPACK_OPEN)
        bags.dirty, sincePoll = true, 0
    end)
    window:SetScript("OnHide", function()
        PlaySound(SOUNDKIT.IG_BACKPACK_CLOSE)
        -- (as Blizzard's bags do when they close: what was new no longer is)
        wipe(bags.recent)
        C_NewItems.ClearAll()
        if not syncing then
            syncing = true
            ns.safecall(CloseBlizzard)
            syncing = false
        end
    end)
    window:SetScript("OnUpdate", function(_, elapsed)
        if bags.dirty then ns.safecall(Layout, bags) end
        sincePoll = sincePoll + elapsed
        if sincePoll >= POLL then
            sincePoll = 0
            -- (Escape and the like hide Blizzard's frames without a call we could follow)
            local open = OpenCount()
            if open == 0 and not pending then window:Hide() end
        end
    end)
end

---------------------------------------------------------------------------
-- The bank
---------------------------------------------------------------------------
-- Blizzard's bank frame out of the way, or back as it was.
local function Tuck(away)
    if not BankFrame then return end
    ns.windowsLeave = ns.windowsLeave or {}
    ns.windowsLeave[BankFrame] = away or nil
    if away then
        bankWas = bankWas or { scale = BankFrame:GetScale(), alpha = BankFrame:GetAlpha() }
        BankFrame:SetScale(TUCKED)
        BankFrame:SetAlpha(0)
    elseif bankWas then
        BankFrame:SetScale(bankWas.scale)
        BankFrame:SetAlpha(bankWas.alpha)
        bankWas = nil
    end
end

local function BankBags()
    local list = C_Bank.FetchPurchasedBankTabIDs(Enum.BankType.Character) or {}
    table.sort(list)
    return list
end

local function OpenBank()
    if ownBank or not (bank and BankFrame and BankFrame:IsShown()) then return end
    Tuck(true)
    bank.dirty = true
    bank.window:Show()
end

local function BuildBank()
    bank = NewView("KuroKitBank", BANK or "Bank", "Interface/Icons/Inv_misc_bag_10", 18, BankBags)
    local window = bank.window
    window:SetPoint("BOTTOMRIGHT", bags.window, "BOTTOMLEFT", -12, 0)
    -- Blizzard's own bank window for the rest of this visit: to buy a slot, or should ours fall short.
    local own = CreateFrame("Button", nil, window, "UIPanelButtonTemplate")
    own:SetSize(130, 22)
    own:SetPoint("TOPLEFT", window, "TOPLEFT", 70, -33)
    own:SetText("Blizzard's bank")
    own:SetScript("OnClick", function()
        ownBank, leaving = true, true
        window:Hide()
        leaving = false
        Tuck(false)
    end)
    window:SetScript("OnShow", function() bank.dirty = true end)
    window:SetScript("OnHide", function()
        -- (closing the window ends the visit, as closing Blizzard's does)
        if not leaving and C_Bank.CloseBankFrame then C_Bank.CloseBankFrame() end
    end)
    window:SetScript("OnUpdate", function()
        if bank.dirty then ns.safecall(Layout, bank) end
    end)
    ns:On("BANKFRAME_OPENED", function()
        ownBank = false
        -- (once Blizzard has put its own frame up)
        C_Timer.After(0, function() ns.safecall(OpenBank) end)
    end)
    ns:On("BANKFRAME_CLOSED", function()
        leaving = true
        window:Hide()
        leaving = false
        Tuck(false)
    end)
end

function M:OnSlash()
    if not bags then
        ns:Print("Bags: off (another bag addon is loaded, or the game's bag frames aren't there)")
        return
    end
    local open, all, keys = OpenCount()
    local made, marks = 0, 0
    for _, view in ipairs({ bags, bank }) do
        for _, row in pairs(view.buttons) do made = made + #row end
    end
    for _ in pairs(painters) do marks = marks + 1 end
    ns:Print(("Bags: window %s; Blizzard's bags %d of %d open%s; %d buttons made, %d shown in the bags")
        :format(bags.window:IsShown() and "open" or "closed", open, all, keys and ", keyring open" or "", made,
        #bags.shown))
    ns:Print(("  bank window %s (%d shown, Blizzard's own %s); %d addon(s) paint marks on the items")
        :format(bank and bank.window:IsShown() and "open" or "closed", bank and #bank.shown or 0,
        ownBank and "in use" or bankWas and "tucked away" or "as it is", marks))
end

function M:OnEnable()
    for _, name in ipairs(OTHER_ADDONS) do
        if C_AddOns.IsAddOnLoaded(name) then return end
    end
    if not (ContainerFrameCombinedBags and IsBagOpen and C_Container and C_Container.GetContainerItemInfo) then
        return
    end
    lastBag = NUM_TOTAL_BAG_FRAMES or 4
    lastHeld = math.max(lastBag, Enum.BagIndex and Enum.BagIndex.ReagentBag or 0)
    if KEYRING_CONTAINER and GetKeyRingSize and C_ActionBar.ShouldShowKeyring and C_ActionBar.ShouldShowKeyring() then
        keyring = KEYRING_CONTAINER
    end
    BuildBags()
    if C_Bank and C_Bank.FetchPurchasedBankTabIDs and Enum.BankType then BuildBank() end
    banished = CreateFrame("Frame")
    banished:Hide()
    Banish()
    -- (Blizzard moves its bag frames under whatever fills the screen, and back)
    for _, name in ipairs({ "ContainerFrame_SetFullScreenFrame", "ContainerFrame_ClearFullScreenFrame" }) do
        if _G[name] then hooksecurefunc(name, Banish) end
    end
    for _, name in ipairs({ "ToggleBackpack", "ToggleBag", "ToggleAllBags", "OpenBag", "OpenBackpack", "OpenAllBags",
        "CloseBag", "CloseBackpack", "CloseAllBags" }) do
        if _G[name] then hooksecurefunc(name, Later) end
    end
    for _, event in ipairs({ "BAG_UPDATE", "BAG_UPDATE_DELAYED", "BAG_UPDATE_COOLDOWN", "BAG_NEW_ITEMS_UPDATED",
        "BAG_CONTAINER_UPDATE", "ITEM_LOCK_CHANGED", "INVENTORY_SEARCH_UPDATE", "QUEST_ACCEPTED", "QUEST_REMOVED",
        "MERCHANT_SHOW", "MERCHANT_CLOSED", "GET_ITEM_INFO_RECEIVED", "PLAYERBANKSLOTS_CHANGED",
        "BANK_TABS_CHANGED" }) do
        ns:On(event, Stale)
    end
    -- Buttons are made out of combat: now, and for what a fight kept from being made, after it.
    ns:On("PLAYER_REGEN_ENABLED", function()
        if EnsureButtons(bags) then bags.dirty = true end
    end)
    ns.safecall(EnsureButtons, bags)
    if ns.ScanWindows then ns.ScanWindows() end
    Later()
end
