-- Dungeon card: a dungeon's bosses, their loot and how to beat them, on the
-- world map. Click a dungeon's door on the Terrain Map (Modules/MapMarks.lua),
-- or open the map inside a dungeon, and a card comes up in the map's top
-- right corner:
--     Zul'Farrak                                   x
--     Dungeon, levels 44-54, best at 45 - Tanaris
--     1. Antu'sul                              lvl 48
--        [loot icons]
--     2. Witch Doctor Zum'rah                  lvl 46
--        Heals and raises zombies from the graves: kill him fast, then...
--        Tank: ...
--     Quests: 2 in your log, 7 in all     Map   Way there
-- Beside it, for the classic dungeons, the map of the inside with a mark at
-- each boss (Modules/DungeonMap.lua): by itself inside a dungeon, from the
-- "Map" button outside; a mark's click unfolds that boss on the card.
-- A boss's name unfolds its notes: a few short lines, then what the tank,
-- the healer and the damage dealers each have to watch (yours first, when
-- the group gave you a role). Inside, the bosses you killed this visit are
-- ticked off and the next one is unfolded by itself. Loot icons show the
-- item's tooltip; shift-click links it. "Quests" opens Polestar's own page
-- of the dungeon, "Way there" points its arrow at the door.
-- Every dungeon and raid, for those hard to find on the map: "Dungeons" and
-- "Raids" crumbs at the right end of the map's place bar (World > Kalimdor
-- > ...), made as its own crumbs are, each a menu by level (levels in the
-- colour of how they stand to yours); one picked shows the map on its way
-- in (Polestar's pin on the door) and its card. One "Instances" crumb where
-- the place bar's own crumbs leave too little room, none where too little
-- for that.
--
-- Where it comes from: the dungeons, their bosses in the order they're
-- killed and the loot each drops are Polestar's (Polestar.Dungeons); the
-- notes are our own, written for this (Data/DungeonTactics.lua). Without
-- Polestar there is no card.
-- The maps: this client's own tables have none of the inside of a dungeon,
-- but the classic dungeons' pictures are still in its storage; which is
-- which and where the bosses stand: Data/DungeonMaps.lua. Its own new
-- dungeons have no map: the card alone.
-- How the kills are seen: inside a dungeon only, a won encounter (the game's
-- ENCOUNTER_END, its encounter ID or name one of that dungeon's bosses), or a
-- dying unit in the combat log (UNIT_DIED) whose creature ID is one of them.
-- They are kept (in db.run: a reload inside keeps them) while you stay in, or
-- come back within a quarter of an hour, and start over when the dungeon is
-- run anew (a creature of another copy of it dies). Which boss is fought: the
-- game's ENCOUNTER_START, else a boss in combat as a boss unit, your target or
-- focus. Inside, the bosses also stand in the quest tracker's place, with the
-- notes of the one fought up through the fight (Modules/DungeonList.lua). Where
-- the game says where you are, your place at a boss's death is kept as its
-- spot (db.spots[dungeon][boss] = { x, y, z, at }): its mark on the map from
-- then on where the data has none (tools/dungeon_spots.py reads them out for
-- tools/dungeon_pins.json). A mark can be set by hand too: right-click a boss
-- on the card, then click its spot on the map (db.placed[dungeon][boss] =
-- { floor, x, y, at, layout }, over any other; right-click the mark to take
-- it away; a mark set on maps the dungeon no longer has, another layout, is
-- set aside: neither shown nor shared).
-- Sharing: /kk dungeoncard share shows those spots (the ones KuroKit's data
-- doesn't have, and every one set by hand) as one line of text to copy, to
-- paste in KuroKit's "Boss spots" issue form: dungeon, boss and place only,
-- no names of players. tools/dungeon_spots.py reads such lines back.
-- Cost: nothing outside dungeons while the card is closed; inside, a look at
-- each death in the combat log, and at your target and the boss units in combat
-- until a boss is found.
local _, ns = ...

local M = ns:NewModule("DungeonCard", {
    title = "Dungeon Card",
    group = "Map & Travel",
    desc = "On the world map: click a dungeon's door (or open the map inside one) for its bosses in order, their "
        .. "loot, and short notes on beating each, with what the tank, healer and damage dealers should watch. "
        .. "Inside a dungeon its bosses stand in the quest tracker's place; the boss you fight shows its notes "
        .. "there through the fight, and is ticked off when won. Needs Polestar for the dungeons' data.",
    defaults = {},
})

local ICON, GAP = 20, 2
local FOOT = 26           -- the card's foot: its buttons; with the other dungeon's line, more
local KEEP = 15 * 60      -- seconds outside after which a dungeon's kills are forgotten
local ROLE = {            -- a role's line: its label and colour; the group's role names
    { key = "tank", label = "Tank", color = "ff6fa8ff", role = "TANK" },
    { key = "heal", label = "Healer", color = "ff6fe07a", role = "HEALER" },
    { key = "dps", label = "DPS", color = "ffff8a6a", role = "DAMAGER" },
}
local TAG = { rare = "rare", optional = "optional", event = "event" }
local SKULL = "|TInterface\\TargetingFrame\\UI-TargetingFrame-Skull:12:12|t"
local TICK = "|TInterface\\RaidFrame\\ReadyCheck-Ready:12:12|t "

local card, content, foot                -- the card (Modules/MapCard.lua), what it scrolls, its buttons
local heads, texts, icons = {}, {}, {}   -- pools: boss lines, text lines, loot buttons
local used                               -- how many of each pool this layout took
local current                            -- what the card shows: { keys, key, bosses }
local unfolded = {}                      -- a boss's name -> true/false, as clicked (else: the next one inside)
local killed, visit = {}, nil            -- this run's kills (db.run.killed), the dungeon it is in
local dismissed                          -- the dungeon you closed the card for, inside it

---------------------------------------------------------------------------
-- Polestar's dungeons
---------------------------------------------------------------------------
local function Dungeons()
    local polestar = _G.Polestar
    local d = type(polestar) == "table" and polestar.Dungeons
    if type(d) == "table" and type(d.Get) == "function" and type(d.Bosses) == "function" then return d end
end

local function Secret(v) return issecretvalue and issecretvalue(v) end

local function Npc(guid)
    if type(guid) ~= "string" or Secret(guid) then return nil end
    local kind, _, _, _, _, id = strsplit("-", guid)
    if kind == "Creature" or kind == "Vehicle" then return tonumber(id) end
end

-- A boss killed this run: by its creature (seen dying), or by name (its encounter won).
local function Dead(boss) return (boss.npc and killed[boss.npc]) or killed[boss.name] or nil end

-- The dungeon you are in: its key, or nil.
local function Inside()
    local inside, kind = IsInInstance()
    if not inside or (kind ~= "party" and kind ~= "raid") then return nil end
    local d = Dungeons()
    local id = select(8, GetInstanceInfo())
    return d and type(id) == "number" and d.ForMap(id) or nil
end

---------------------------------------------------------------------------
-- The card's parts
---------------------------------------------------------------------------
local function Text(font)
    used.texts = used.texts + 1
    local fs = texts[used.texts]
    if not fs then
        fs = content:CreateFontString(nil, "OVERLAY")
        fs:SetJustifyH("LEFT")
        fs:SetWordWrap(true)
        texts[used.texts] = fs
    end
    fs:SetFontObject(font)
    fs:SetTextColor(1, 1, 1)
    fs:ClearAllPoints()
    fs:Show()
    return fs
end

local function ItemTip(button)
    GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
    GameTooltip:SetItemByID(button.item)
    GameTooltip:Show()
end

local function Icon()
    used.icons = used.icons + 1
    local b = icons[used.icons]
    if not b then
        b = CreateFrame("Button", nil, content)
        b:SetSize(ICON, ICON)
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetAllPoints(b)
        b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        b.edge = b:CreateTexture(nil, "OVERLAY")
        b.edge:SetTexture("Interface\\Common\\WhiteIconFrame")
        b.edge:SetAllPoints(b)
        b:SetScript("OnEnter", function(self) ns.safecall(ItemTip, self) end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        b:SetScript("OnClick", function(self)
            local link = select(2, C_Item.GetItemInfo(self.item))
            if link and IsModifiedClick() then HandleModifiedItemClick(link) end
        end)
        icons[used.icons] = b
    end
    b:ClearAllPoints()
    b:Show()
    return b
end

local function Head()
    used.heads = used.heads + 1
    local h = heads[used.heads]
    if not h then
        h = CreateFrame("Button", nil, content)
        h:SetHeight(18)
        h.fold = h:CreateTexture(nil, "ARTWORK")
        h.fold:SetSize(11, 11)
        h.fold:SetPoint("LEFT", h, "LEFT", 0, 0)
        h.name = h:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        h.name:SetPoint("LEFT", h, "LEFT", 15, 0)
        h.name:SetJustifyH("LEFT")
        h.right = h:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        h.right:SetPoint("RIGHT", h, "RIGHT", 0, 0)
        h.name:SetPoint("RIGHT", h.right, "LEFT", -6, 0)
        h.name:SetWordWrap(false)
        local glow = h:CreateTexture(nil, "HIGHLIGHT")
        glow:SetAllPoints(h)
        glow:SetColorTexture(1, 1, 1, 0.06)
        heads[used.heads] = h
    end
    h:ClearAllPoints()
    h:Show()
    return h
end

---------------------------------------------------------------------------
-- What it shows
---------------------------------------------------------------------------
local function Tactics(key, boss)
    local all = ns.DungeonTactics and ns.DungeonTactics[key]
    return all and all[boss.name]
end

-- The first boss not yet killed this visit, inside this dungeon (an encounter, not a rare or a side one first).
local function NextBoss()
    if not (current and current.key == Inside()) then return nil end
    for _, boss in ipairs(current.bosses) do
        if not Dead(boss) and not boss.role then return boss.name end
    end
end

local function Open(boss, nextName)
    local said = unfolded[boss.name]
    if said ~= nil then return said end
    return boss.name == nextName
end

local function LevelText(level)
    if level == 9999 or level == -1 then return SKULL end
    return type(level) == "number" and level > 0 and ("lvl " .. level) or ""
end

local MapUp, Focus, Arm
local SHARE_FORM = "github.com/Kuret/KuroKit/issues/new?template=boss-spots.yml"
local hinted                             -- the hint about sharing said this session

-- The spots kept in game worth sharing: those set by hand (a correction too), and those learned where KuroKit's
-- data has no mark. -> { "key~boss~p~floor~x~y" or "key~boss~d~x~y~z", ... }
local function Shareable()
    local out, have, layout = {}, {}, {}
    for _, data in pairs(ns.DungeonMaps or {}) do
        for _, pin in ipairs(data.pins or {}) do have[data.key .. "~" .. pin.boss] = true end
        layout[data.key] = data.layout
    end
    local function Clean(s) return (tostring(s):gsub("[~;|]", " ")) end
    for key, bosses in pairs(M.db.placed or {}) do
        for boss, at in pairs(bosses) do
            -- (a mark set on the maps this dungeon had before: on another picture, so not shared)
            if at.layout == layout[key] then
                out[#out + 1] = ("%s~%s~p~%d~%.4f~%.4f%s"):format(Clean(key), Clean(boss), at.floor, at.x, at.y,
                    at.layout and ("~" .. Clean(at.layout)) or "")
            end
        end
    end
    for key, bosses in pairs(M.db.spots or {}) do
        -- (a spot in the world: of no use for a dungeon drawn with another's maps, which have no world in them)
        for boss, at in pairs(layout[key] and {} or bosses) do
            local placed = M.db.placed and M.db.placed[key] and M.db.placed[key][boss]
            if placed and placed.layout ~= layout[key] then placed = nil end
            if not placed and not have[key .. "~" .. boss] then
                out[#out + 1] = ("%s~%s~d~%.1f~%.1f~%.1f"):format(Clean(key), Clean(boss), at.x, at.y, at.z or 0)
            end
        end
    end
    table.sort(out)
    return out
end

local function Share()
    local spots = Shareable()
    if #spots == 0 then
        ns:Print("Dungeon Card: no boss spots to share yet (place a boss's mark by hand, or kill a boss inside "
            .. "where the game tells KuroKit where you are)")
        return
    end
    local version = C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata("KuroKit", "Version") or "?"
    local line = ("KuroKit boss spots 1 (v%s): %s"):format(version, table.concat(spots, "; "))
    if not StaticPopupDialogs.KUROKIT_SHARE_SPOTS then
        StaticPopupDialogs.KUROKIT_SHARE_SPOTS = {
            text = "%s",
            button1 = OKAY,
            hasEditBox = true,
            editBoxWidth = 360,
            maxLetters = 0,
            timeout = 0,
            whileDead = true,
            hideOnEscape = true,
            OnShow = function(self, data)
                local box = self.editBox or self.EditBox
                if box then
                    box:SetText(data or "")
                    box:HighlightText()
                    box:SetFocus()
                end
            end,
            EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
        }
    end
    StaticPopup_Show("KUROKIT_SHARE_SPOTS", ("%d boss spot%s to share. Copy the line (Ctrl+C) and paste it in "
        .. "KuroKit's "
        .. "Boss spots form:\n%s"):format(#spots, #spots == 1 and "" or "s", SHARE_FORM), nil, line)
end

-- A spot kept: once a session, where to share it.
local function Hint()
    if hinted then return end
    hinted = true
    ns:Print("Dungeon Card: a boss's spot is kept. /kk dungeoncard share gives a line to send them to KuroKit's "
        .. "author, so others get the marks too.")
end

local function Layout()
    if not (card and current) then return end
    local d = Dungeons()
    local info = d and d.Get(current.key)
    if not info then card:Hide() return end
    used = { texts = 0, icons = 0, heads = 0 }
    local width = card.width - 4
    card.title:SetText(info.name)
    local kind = info.kind == "raid" and "Raid" or "Dungeon"
    local levels = info.minLevel and (info.maxLevel and info.maxLevel ~= info.minLevel
        and (" levels %d-%d"):format(info.minLevel, info.maxLevel) or (" level %d"):format(info.minLevel)) or ""
    local best = d.BestAt and d.BestAt(current.key)
    local line = kind .. "," .. levels .. (best and (", best at " .. best) or "")
    if info.zoneName then line = line .. " - " .. info.zoneName end
    card.sub:SetText(line)

    local mine = UnitGroupRolesAssigned and UnitGroupRolesAssigned("player")
    local nextName = NextBoss()
    local y = 0
    current.at, current.numbers, current.dead = {}, {}, {}
    for number, boss in ipairs(current.bosses) do
        current.at[boss.name], current.numbers[boss.name] = y, number
        current.dead[boss.name] = Dead(boss)
        local h = Head()
        h:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
        h:SetWidth(width)
        local dead = Dead(boss)
        local notes = Tactics(current.key, boss)
        local open = notes and Open(boss, nextName)
        h.name:SetText((dead and TICK or "") .. number .. ". " .. boss.name)
        if dead then h.name:SetTextColor(0.5, 0.5, 0.5)
        elseif boss.role then h.name:SetTextColor(0.75, 0.75, 0.75)
        else h.name:SetTextColor(1, 0.82, 0) end
        local tag = TAG[boss.role]
        h.right:SetText(tag and (tag .. (LevelText(boss.level) ~= "" and ", " .. LevelText(boss.level) or ""))
            or LevelText(boss.level))
        if notes then
            h.fold:SetTexture(open and "Interface\\Buttons\\UI-MinusButton-Up"
                or "Interface\\Buttons\\UI-PlusButton-Up")
            h.fold:Show()
        else
            h.fold:Hide()
        end
        h:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        h:SetScript("OnClick", function(_, button)
            if button == "RightButton" then
                ns.safecall(Arm, boss.name)
            elseif notes then
                unfolded[boss.name] = not open
                ns.safecall(Layout)
            end
        end)
        y = y + 18
        -- (its loot, in rows)
        local loot = type(boss.loot) == "table" and boss.loot or {}
        local across = math.floor((width - 15 + GAP) / (ICON + GAP))
        for i, item in ipairs(loot) do
            local b = Icon()
            b.item = item
            local col, row = (i - 1) % across, math.floor((i - 1) / across)
            b:SetPoint("TOPLEFT", content, "TOPLEFT", 15 + col * (ICON + GAP), -(y + 1 + row * (ICON + GAP)))
            b.icon:SetTexture(C_Item.GetItemIconByID(item) or 134400)
            local quality = C_Item.GetItemQualityByID(item)
            local color = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
            if color then
                b.edge:SetVertexColor(color.r, color.g, color.b)
                b.edge:Show()
            else
                b.edge:Hide()
                if C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(item) end
            end
            b:SetAlpha(dead and 0.5 or 1)
        end
        if #loot > 0 then y = y + math.ceil(#loot / across) * (ICON + GAP) + 3 end
        -- (its notes, unfolded)
        if open then
            for _, said in ipairs(notes) do
                local fs = Text("GameFontHighlightSmall")
                fs:SetWidth(width - 15)
                fs:SetPoint("TOPLEFT", content, "TOPLEFT", 15, -y)
                fs:SetText(said)
                y = y + fs:GetStringHeight() + 3
            end
            -- (yours first, when the group gave you one)
            local order = {}
            for _, r in ipairs(ROLE) do if r.role == mine then order[#order + 1] = r end end
            for _, r in ipairs(ROLE) do if r.role ~= mine then order[#order + 1] = r end end
            for _, r in ipairs(order) do
                if notes[r.key] then
                    local fs = Text("GameFontHighlightSmall")
                    fs:SetWidth(width - 15)
                    fs:SetPoint("TOPLEFT", content, "TOPLEFT", 15, -y)
                    fs:SetText(("|c%s%s:|r %s"):format(r.color, r.label, notes[r.key]))
                    if mine and mine ~= "NONE" and r.role ~= mine then fs:SetTextColor(0.7, 0.7, 0.7) end
                    y = y + fs:GetStringHeight() + 3
                end
            end
            y = y + 3
        end
        y = y + 2
    end
    if #current.bosses == 0 then
        local fs = Text("GameFontDisableSmall")
        fs:SetWidth(width)
        fs:SetPoint("TOPLEFT", content, "TOPLEFT", 0, 0)
        fs:SetText("Polestar knows no bosses here.")
        y = fs:GetStringHeight() + 4
    end
    for i = used.texts + 1, #texts do texts[i]:Hide() end
    for i = used.icons + 1, #icons do icons[i]:Hide() end
    for i = used.heads + 1, #heads do heads[i]:Hide() end
    content:SetSize(width, math.max(1, y))

    -- (the foot: its quests, the way there, the other dungeon behind the same door)
    local faction = UnitFactionGroup("player") == "Horde" and "H" or "A"
    local quests = d.Quests and d.Quests(current.key, faction) or {}
    local inLog = 0
    for _, q in ipairs(quests) do
        if q.id and C_QuestLog.GetLogIndexForQuestID and C_QuestLog.GetLogIndexForQuestID(q.id) then
            inLog = inLog + 1
        end
    end
    foot.quests:SetText(#quests == 0 and "No quests" or inLog > 0
        and ("Quests: %d in your log, %d in all"):format(inLog, #quests) or ("Quests: %d"):format(#quests))
    foot.way:SetShown(Inside() ~= current.key and d.GuideTo ~= nil)
    foot.map:SetShown(ns.DungeonMapHas and ns.DungeonMapHas(current.key) or false)
    foot.map:SetText(ns.DungeonMapShown and ns.DungeonMapShown() == current.key and "Hide map" or "Map")
    foot.map:ClearAllPoints()
    if foot.way:IsShown() then
        foot.map:SetPoint("RIGHT", foot.way, "LEFT", -12, 0)
    else
        foot.map:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -card.pad, 8)
    end
    local other
    for _, k in ipairs(current.keys) do if k ~= current.key then other = k end end
    local otherInfo = other and d.Get(other)
    foot.other.key = other
    foot.other:SetText(otherInfo and ("Also: " .. otherInfo.name) or "")
    foot.other:SetShown(otherInfo ~= nil)

    card:Fit(y, otherInfo and FOOT + 16 or FOOT)
    -- (its map, when up: the numbers and the kills as the card has them)
    if ns.DungeonMapShown and ns.DungeonMapShown() == current.key then MapUp() end
end

-- The map of the dungeon on the card, beside it.
MapUp = function()
    if not (current and ns.DungeonMapShow) then return end
    local key = current.key
    ns.DungeonMapShow(key, { here = Inside() == key, next = NextBoss(), numbers = current.numbers,
        dead = current.dead, onPin = Focus, learned = M.db.spots and M.db.spots[key],
        placed = M.db.placed and M.db.placed[key],
        onPlace = function(boss, floor, x, y)
            M.db.placed = M.db.placed or {}
            M.db.placed[key] = M.db.placed[key] or {}
            M.db.placed[key][boss] = { floor = floor, x = x, y = y, at = time(),
                layout = ns.DungeonMapLayoutOf and ns.DungeonMapLayoutOf(key) or nil }
            Hint()
            MapUp()
        end,
        onUnplace = function(boss)
            if M.db.placed and M.db.placed[key] then M.db.placed[key][boss] = nil end
            MapUp()
        end })
end

-- A boss's mark to set by hand: the map up, its next click sets it.
Arm = function(name)
    if not (current and ns.DungeonMapHas and ns.DungeonMapHas(current.key)) then
        ns:Print("Dungeon Card: this dungeon has no map to put a mark on")
        return
    end
    if ns.DungeonMapShown() ~= current.key then
        MapUp()
        Layout()
    end
    ns.DungeonMapArm(name)
end

-- A boss's notes unfolded and in sight on the card (a mark on the map was clicked).
Focus = function(name)
    if not current then return end
    unfolded[name] = true
    Layout()
    local at = current.at and current.at[name]
    if at then card.scroll:SetVerticalScroll(math.max(0, math.min(card.range or 0, at - 4))) end
end

---------------------------------------------------------------------------
-- The card
---------------------------------------------------------------------------
local function FootButton(parent, text)
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(14)
    local fs = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    fs:SetPoint("LEFT", b, "LEFT", 0, 0)
    b:SetFontString(fs)
    b:SetNormalFontObject("GameFontNormalSmall")
    b:SetHighlightFontObject("GameFontHighlightSmall")
    b:SetText(text or "")
    hooksecurefunc(b, "SetText", function(self) self:SetWidth((self:GetFontString():GetStringWidth() or 0) + 2) end)
    b:SetWidth((fs:GetStringWidth() or 0) + 2)
    return b
end

local function Build()
    if card then return end
    card = ns.NewMapCard("DungeonCard")
    content = card.content
    -- (closed: by its button, inside it stays closed this visit; or by the other card: the map goes too)
    card.close:SetScript("OnClick", function()
        dismissed = Inside()
        card:Hide()
        if ns.DungeonMapHide then ns.DungeonMapHide() end
    end)
    card.OnClose = function() if ns.DungeonMapHide then ns.DungeonMapHide() end end

    foot = {}
    foot.quests = FootButton(card)
    foot.quests:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", card.pad, 8)
    foot.quests:SetScript("OnClick", function()
        local d = Dungeons()
        if d and d.Open and current then d.Open(current.key) end
    end)
    foot.way = FootButton(card, "Way there")
    foot.way:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -card.pad, 8)
    foot.way:SetScript("OnClick", function()
        local d = Dungeons()
        if d and d.GuideTo and current then d.GuideTo(current.key) end
    end)
    foot.other = FootButton(card)
    foot.other:SetPoint("BOTTOMLEFT", foot.quests, "TOPLEFT", 0, 4)
    foot.other:SetScript("OnClick", function(self)
        if not (current and self.key) then return end
        current.key = self.key
        local d = Dungeons()
        current.bosses = d and d.Bosses(self.key) or {}
        card.scroll:SetVerticalScroll(0)
        if ns.DungeonMapShown and ns.DungeonMapShown() then
            if ns.DungeonMapHas(self.key) then MapUp() else ns.DungeonMapHide() end
        end
        ns.safecall(Layout)
    end)
    foot.map = FootButton(card, "Map")
    foot.map:SetScript("OnClick", function()
        if ns.DungeonMapShown and ns.DungeonMapShown() == (current and current.key) then
            ns.DungeonMapHide()
        else
            MapUp()
        end
        ns.safecall(Layout)
    end)
end

-- Show a dungeon's card: by its key, or a list of keys (two dungeons behind one door); the first shows. Its map
-- with it inside the dungeon (or when `map` says so); a map of another dungeon goes.
local function Show(keys, map)
    local d = Dungeons()
    if not (d and WorldMapFrame) then return false end
    if type(keys) ~= "table" then keys = { keys } end
    if not keys[1] then return false end
    Build()
    if not (current and current.key == keys[1]) then unfolded = {} end
    current = { keys = keys, key = keys[1], bosses = d.Bosses(keys[1]) or {} }
    card.scroll:SetVerticalScroll(0)
    local mapped = ns.DungeonMapShown and ns.DungeonMapShown()
    if map or Inside() == keys[1] or mapped == keys[1] then
        ns.safecall(Layout)
        MapUp()
    elseif mapped then
        ns.DungeonMapHide()
    end
    ns.safecall(Layout)
    return true
end

-- For Modules/MapMarks.lua: a door's name ("Ruins of Ahn'Qiraj / Ahn'Qiraj Temple": two) -> the card.
function ns.DungeonCardOpen(name)
    if not (M.db and ns:IsModuleEnabled("DungeonCard")) then return false end
    local d = Dungeons()
    if not (d and d.Find and type(name) == "string") then return false end
    local keys = {}
    for part in (name .. " / "):gmatch("(.-) / ") do
        local key = d.Find(part)
        if key then keys[#keys + 1] = key end
    end
    dismissed = nil
    return Show(keys)
end

function ns.DungeonCardReady()
    return M.db and ns:IsModuleEnabled("DungeonCard") and Dungeons() ~= nil
end

---------------------------------------------------------------------------
-- Inside a dungeon
---------------------------------------------------------------------------
-- The run: the dungeon you are in (or were, a little while ago), its copy and its kills, kept in db.run so a
-- reload inside keeps the ticks: { key, copy, killed = { [npc or boss name] = true }, left = time() | nil }.
-- The copy is the instance's own number in every creature's GUID (Creature-0-server-map-COPY-npc-spawn): a
-- creature of another copy dying means the dungeon was reset and run again, so its kills start over.
local hereBosses                         -- the bosses of the dungeon you are in (Polestar's), for the kills
local demo                               -- a pretend run, to see the boss list outside a dungeon
                                         --   (/kk dungeoncard demo): { key, bosses, killed, fight }; only the
                                         --   list sees it; ended by "demo off", a reload, or a dungeon
local fight                              -- the boss being fought: { name (nil: one Polestar doesn't know),
                                         --   label (the game's name for it), encounter (seen by the game's event) }

local function Changed()
    if card and card:IsShown() then ns.safecall(Layout) end
    if ns.DungeonRunChanged then ns.safecall(ns.DungeonRunChanged) end
end

local function NewRun(key, copy)
    M.db.run = { key = key, copy = copy, killed = {} }
    killed, fight, dismissed = M.db.run.killed, nil, nil
end

-- A boss killed this run (once): ticked, and its spot kept where the game says where you are.
local function Kill(boss)
    if Dead(boss) then return end
    killed[boss.npc or boss.name] = true
    local wx, wy, wz = UnitPosition("player")
    if wx and wy and not Secret(wx) then
        M.db.spots = M.db.spots or {}
        M.db.spots[visit] = M.db.spots[visit] or {}
        M.db.spots[visit][boss.name] = { x = math.floor(wx * 10 + 0.5) / 10, y = math.floor(wy * 10 + 0.5) / 10,
            z = wz and math.floor(wz * 10 + 0.5) / 10 or nil, at = time() }
        Hint()
    end
end

local function OnDeath()
    local _, event, _, _, _, _, _, guid = CombatLogGetCurrentEventInfo()
    if event ~= "UNIT_DIED" or type(guid) ~= "string" or Secret(guid) or not hereBosses then return end
    local kind, _, _, _, copy, id = strsplit("-", guid)
    if kind ~= "Creature" and kind ~= "Vehicle" then return end
    local run = M.db.run
    if copy and run then
        if run.copy and run.copy ~= copy then
            NewRun(visit, copy)
            Changed()
        end
        M.db.run.copy = copy
    end
    local npc = tonumber(id)
    for _, boss in ipairs(hereBosses) do
        if npc and boss.npc == npc then
            Kill(boss)
            if fight and fight.name == boss.name and not fight.encounter then fight = nil end
            Changed()
            return
        end
    end
end

-- A name as compared: lower case, letters and digits only.
local function Plain(s)
    if type(s) ~= "string" or Secret(s) then return nil end
    return (s:lower():gsub("[^%w]", ""))
end

-- The boss of an encounter the game names: by its encounter ID (Polestar's), else by name, whole or in part
-- (an encounter can be named after a group: "The Seven", "Lord Cobrahn").
local function BossFor(id, name)
    if not hereBosses then return nil end
    if type(id) == "number" and not Secret(id) then
        for _, boss in ipairs(hereBosses) do if boss.encounter == id then return boss end end
    end
    local want = Plain(name)
    if not want or #want < 4 then return nil end
    for _, boss in ipairs(hereBosses) do if Plain(boss.name) == want then return boss end end
    for _, boss in ipairs(hereBosses) do
        local have = Plain(boss.name)
        if have and #have >= 4 and (have:find(want, 1, true) or want:find(have, 1, true)) then return boss end
    end
end

local function OnEncounterStart(_, id, name)
    local boss = BossFor(id, name)
    fight = { name = boss and boss.name, label = not Secret(name) and name or nil, encounter = true }
    Changed()
end

local function OnEncounterEnd(_, id, name, _, _, success)
    local boss = BossFor(id, name)
    if boss and success == 1 then Kill(boss) end
    fight = nil
    Changed()
end

-- Without the game's encounter events (a boss it has none for): the fight starts when you are in combat with
-- a boss as one of the game's boss units, or as your target or focus; it ends with the combat or the boss.
local UNITS = { "boss1", "boss2", "boss3", "boss4", "boss5", "target", "focus" }
local function LookForBoss()
    if fight or not hereBosses or not UnitAffectingCombat("player") then return end
    for _, unit in ipairs(UNITS) do
        local npc = UnitExists(unit) and not UnitIsDead(unit) and Npc(UnitGUID(unit))
        if npc then
            for _, boss in ipairs(hereBosses) do
                if boss.npc == npc and not boss.role and not Dead(boss) then
                    fight = { name = boss.name, label = boss.name }
                    Changed()
                    return
                end
            end
        end
    end
end

local function OnCombatEnd()
    if fight and not fight.encounter then
        fight = nil
        Changed()
    end
end

local function LookSoon() C_Timer.After(0.2, function() ns.safecall(LookForBoss) end) end
local INSIDE_EVENTS = {
    COMBAT_LOG_EVENT_UNFILTERED = OnDeath,
    ENCOUNTER_START = OnEncounterStart,
    ENCOUNTER_END = OnEncounterEnd,
    PLAYER_REGEN_DISABLED = LookSoon,
    PLAYER_TARGET_CHANGED = LookForBoss,
    INSTANCE_ENCOUNTER_ENGAGE_UNIT = LookForBoss,
    PLAYER_REGEN_ENABLED = OnCombatEnd,
}
-- (an event this client doesn't have is left out: registering it would fail)
local function Known(event)
    local utils = C_EventUtils
    return not (utils and utils.IsEventValid) or utils.IsEventValid(event)
end

local function Watch()
    local key = Inside()
    for event, fn in pairs(INSIDE_EVENTS) do ns:Off(event, fn) end
    local run = M.db.run
    if key then
        demo = nil
        -- (another dungeon, or back after a long while: its kills start over)
        if not (run and run.key == key and type(run.killed) == "table")
            or (run.left and time() - run.left > KEEP) then
            NewRun(key)
        end
        M.db.run.left = nil
        killed, visit = M.db.run.killed, key
        local d = Dungeons()
        hereBosses = d and d.Bosses(key) or nil
        -- (its bosses on the card, before the map was opened)
        if d and not (current and current.key == key) then
            current = { keys = { key }, key = key, bosses = hereBosses or {} }
            unfolded = {}
        end
        for event, fn in pairs(INSIDE_EVENTS) do if Known(event) then ns:On(event, fn) end end
    else
        if visit and run and not run.left then run.left = time() end
        hereBosses, fight = nil, nil
    end
    Changed()
end

-- For Modules/DungeonList.lua (the bosses in the quest tracker's place, inside): the run as it stands, or nil
-- outside a dungeon: { key, name, bosses, dead = function(boss), fight = { name, label } | nil, state = the
-- table the list keeps its own (aside: swapped away with the quest button) and the copy in }.
function ns.DungeonRun()
    if not (M.db and ns:IsModuleEnabled("DungeonCard")) then return nil end
    local d = Dungeons()
    if demo then
        local info = d and d.Get(demo.key)
        return { key = demo.key, name = (info and info.name or demo.key) .. " (demo)", bosses = demo.bosses,
            dead = function(boss) return demo.killed[boss.name] end, fight = demo.fight, state = demo }
    end
    if not (visit and hereBosses and M.db.run and Inside() == visit) then return nil end
    local info = d and d.Get(visit)
    return { key = visit, name = info and info.name or visit, bosses = hereBosses, dead = Dead, fight = fight,
        state = M.db.run }
end

-- /kk dungeoncard demo [dungeon | fight | win | off]
local function Demo(args)
    local d = Dungeons()
    local named = (args or ""):match("^%s*(.-)%s*$")
    local what = named:lower()
    local function Next()
        for _, boss in ipairs(demo.bosses) do
            if not boss.role and not demo.killed[boss.name] then return boss end
        end
    end
    if what == "off" then
        if demo then ns:Print("Dungeon Card: demo over") end
        demo = nil
    elseif what == "fight" or what == "win" then
        if not demo then return ns:Print("Dungeon Card: start the demo first: /kk dungeoncard demo [dungeon]") end
        if what == "fight" then
            local boss = Next()
            if not boss then return ns:Print("Dungeon Card: every boss of the demo is dead (demo off, or another)") end
            demo.fight = { name = boss.name, label = boss.name, encounter = true }
            ns:Print("Dungeon Card: pretend fight with " .. boss.name .. "; /kk dungeoncard demo win to win it")
        else
            local boss = demo.fight and demo.fight.name or (Next() and Next().name)
            if boss then demo.killed[boss] = true end
            demo.fight = nil
        end
    elseif Inside() then
        return ns:Print("Dungeon Card: you are in a dungeon: the list is the real one here")
    else
        local key = named ~= "" and d.Find(named) or nil
        if named ~= "" and not key then return ns:Print("Dungeon Card: no dungeon by that name") end
        -- (by default: a dungeon for your level that has notes)
        if not key then
            local mine, best = UnitLevel("player") or 1, nil
            for _, info in ipairs(d.List and d.List() or {}) do
                local gap = math.abs((d.BestAt and d.BestAt(info.key) or info.minLevel or 0) - mine)
                if info.kind ~= "raid" and ns.DungeonTactics and ns.DungeonTactics[info.key]
                    and (not best or gap < best) then
                    key, best = info.key, gap
                end
            end
        end
        if not key then return ns:Print("Dungeon Card: no dungeon to show") end
        demo = { key = key, bosses = d.Bosses(key) or {}, killed = {} }
        local first = Next()
        if first then demo.killed[first.name] = true end
        ns:Print("Dungeon Card: demo of the boss list in the quest tracker's place (the first boss ticked off). "
            .. "/kk dungeoncard demo fight, then demo win; demo off to end it")
    end
    Changed()
end

-- A boss's notes (Data/DungeonTactics.lua) and the role lines' labels and colours, for the same.
function ns.DungeonNotes(key, boss) return Tactics(key, boss) end
ns.DungeonRoles = ROLE

---------------------------------------------------------------------------
-- Every dungeon and raid: crumbs at the right end of the map's place bar, a menu by level
---------------------------------------------------------------------------
-- Levels in the colour of how they stand to yours (as the Terrain Map colours a zone's).
local function LevelHex(low, high)
    local mine = UnitLevel("player") or 1
    local color
    if not low then return "ffd100" end
    if mine < low then
        color = GetQuestDifficultyColor and GetQuestDifficultyColor(low)
    elseif mine > (high or low) then
        color = GetQuestDifficultyColor and GetQuestDifficultyColor(math.max(1, (high or low) - 2))
    else
        color = QuestDifficultyColors and QuestDifficultyColors.difficult
    end
    if not color then return "ffd100" end
    return ("%02x%02x%02x"):format(color.r * 255, color.g * 255, color.b * 255)
end

-- A dungeon from the list: the map on its door's zone (Polestar's own pin on the door), and its card.
local function Pick(key)
    local d = Dungeons()
    if not d then return end
    if d.ShowOnMap and not InCombatLockdown() then ns.safecall(d.ShowOnMap, key) end
    dismissed = nil
    Show(key)
end

-- The rows of one menu: the dungeons, the raids, or both under their titles; by level.
local function Fill(root, kind)
    local d = Dungeons()
    if not (d and d.List) then return end
    local sc = WorldMapFrame and WorldMapFrame.ScrollContainer
    root:SetScrollMode(math.max(240, math.min(640, (sc and sc:GetHeight() or 500) - 20)))
    local list = d.List() or {}
    for _, raid in ipairs({ false, true }) do
        if kind == "all" or (kind == "raid") == raid then
            if kind == "all" then root:CreateTitle(raid and "Raids" or "Dungeons") end
            for _, info in ipairs(list) do
                if (info.kind == "raid") == raid then
                    local levels = info.minLevel and ((info.maxLevel and info.maxLevel ~= info.minLevel)
                        and ("%d-%d"):format(info.minLevel, info.maxLevel) or tostring(info.minLevel)) or ""
                    local text = ("%s  |cff%s%s|r"):format(info.name, LevelHex(info.minLevel, info.maxLevel), levels)
                    local button = root:CreateButton(text, function() ns.safecall(Pick, info.key) end)
                    if button.SetTooltip then
                        button:SetTooltip(function(tooltip)
                            GameTooltip_SetTitle(tooltip, info.name)
                            local best = d.BestAt and d.BestAt(info.key)
                            GameTooltip_AddNormalLine(tooltip, ("%s, levels %s%s"):format(raid and "Raid" or "Dungeon",
                                levels, best and (", best at " .. best) or ""))
                            if info.zoneName then GameTooltip_AddHighlightLine(tooltip, info.zoneName) end
                            GameTooltip_AddInstructionLine(tooltip, "Click: its card, and the map on its way in")
                        end)
                    end
                end
            end
        end
    end
end

-- Crumbs at the right end of the map's place bar, made from Blizzard's own crumb (its NavButtonTemplate: the tile,
-- the arrow, the menu arrow) but mirrored, as the right end's counterpart of its crumbs at the left: each arrow
-- points left, drawn before its crumb, and the last crumb's flat end meets the bar's right edge. Not in Blizzard's
-- list: "Dungeons" and "Raids", each opening its menu (the crumb or its arrow). Blizzard's crumbs grow from the
-- left; where they would come within GAP of ours (after a change of them, or of the map's size), the two become one
-- ("Instances", both lists), and where even that one would touch, ours go.
local CHEVRON, GAP = 21, 12   -- the arrow drawn before a crumb; the least room between theirs and ours
local PAD, MENU = 10, 27      -- the text from a crumb's left; its menu arrow's width (and 2 from its right)
local crumbs = {}

-- An arrow texture of the template, mirrored and put before the crumb.
local function Mirror(arrow, b)
    local l, r, t, bottom = 0, 0, 0, 0
    if arrow.GetTexCoord then
        local ulx, uly, _, lly, urx = arrow:GetTexCoord()
        if ulx and urx then l, r, t, bottom = ulx, urx, uly, lly end
    end
    if r > l then arrow:SetTexCoord(r, l, t, bottom) end
    arrow:ClearAllPoints()
    arrow:SetPoint("RIGHT", b, "LEFT", 0, 0)
end

-- covered: how much of the crumb's right the next crumb's arrow lies over (its menu arrow kept clear of it).
local function Crumb(id, label, covered)
    local bar = WorldMapFrame.NavBar
    local b = crumbs[id]
    if not b then
        b = CreateFrame("Button", nil, bar, "NavButtonTemplate")
        b:SetScript("OnShow", nil)          -- (Blizzard's builds its menu from the bar's own list)
        b:RegisterForClicks("LeftButtonUp")
        if b.arrowUp then Mirror(b.arrowUp, b) end
        if b.arrowDown then Mirror(b.arrowDown, b) end
        b.text:ClearAllPoints()
        b.text:SetPoint("LEFT", b, "LEFT", PAD, 0)
        -- One target, the whole crumb: its menu arrow only drawn (and where the menu hangs from). A click opens
        -- the menu, the next one closes it: the crumb takes the mouse-down that would close an open menu first
        -- (and open it again on the click), as Blizzard's dropdown button does.
        local arrow = b.MenuArrowButton
        arrow:Show()
        arrow:EnableMouse(false)
        arrow:EnableMouseWheel(false)
        arrow:SetupMenu(function(_, root) ns.safecall(Fill, root, id) end)
        b.HandlesGlobalMouseEvent = function(_, button, event)
            return event == "GLOBAL_MOUSE_DOWN" and button == "LeftButton"
        end
        b:SetScript("OnClick", function(self)
            local menu = self.MenuArrowButton
            if menu:IsMenuOpen() then menu:CloseMenu() else menu:OpenMenu() end
        end)
        b.kurokitCrumb = id
        crumbs[id] = b
    end
    b:SetText(label)
    b.MenuArrowButton:ClearAllPoints()
    b.MenuArrowButton:SetPoint("RIGHT", b, "TOPRIGHT", -(2 + covered), -15)
    b:SetWidth(PAD + b.text:GetStringWidth() + 4 + MENU + 2 + covered)
    return b
end

-- How far right Blizzard's own crumbs reach, their arrows included (nil: unknown).
local function TheirRight(bar)
    local most
    for _, button in ipairs(type(bar.navList) == "table" and bar.navList or {}) do
        local right = button:IsShown() and button:GetRight()
        if right and (not most or right + CHEVRON > most) then most = right + CHEVRON end
    end
    return most
end

local function Crumbs()
    local map = WorldMapFrame
    local bar = map and map.NavBar
    if type(bar) ~= "table" or not bar.GetRight then return end
    if not M.crumbSized and bar.HookScript then
        M.crumbSized = true
        bar:HookScript("OnSizeChanged", function() ns.safecall(Crumbs) end)
    end
    local on = ns:IsModuleEnabled("DungeonCard") and Dungeons() ~= nil and bar:IsShown()
    local dungeons = Crumb("dungeon", "Dungeons", CHEVRON)
    local raids, all = Crumb("raid", "Raids", 0), Crumb("all", "Instances", 0)
    for _, b in pairs(crumbs) do b:Hide() end
    if not on then return end
    local theirs, right = TheirRight(bar), bar:GetRight()
    local function Fits(width) return not (theirs and right) or right - width - CHEVRON - GAP >= theirs end
    local base = bar:GetFrameLevel()
    if Fits(dungeons:GetWidth() + raids:GetWidth()) then
        -- (mirrored chaining: the later crumb's arrow over the earlier one's end, so the later one above it)
        raids:ClearAllPoints()
        raids:SetPoint("RIGHT", bar, "RIGHT", 0, 0)
        raids:SetFrameLevel(base + 2)
        dungeons:ClearAllPoints()
        dungeons:SetPoint("RIGHT", raids, "LEFT", 0, 0)
        dungeons:SetFrameLevel(base + 1)
        raids:Show()
        dungeons:Show()
    elseif Fits(all:GetWidth()) then
        all:ClearAllPoints()
        all:SetPoint("RIGHT", bar, "RIGHT", 0, 0)
        all:SetFrameLevel(base + 1)
        all:Show()
    end
end

local function MapShown()
    ns.safecall(Crumbs)
    local key = Inside()
    if key and key ~= dismissed then
        Show(key)
    elseif card and current and current.key ~= key and not card:IsShown() then
        current = nil
    end
end

function M:OnSlash(args)
    if type(args) == "string" and args:lower():match("^%s*share") then ns.safecall(Share) return end
    local d = Dungeons()
    if not d then ns:Print("Dungeon Card: needs Polestar") return end
    if type(args) == "string" and args:lower():match("^%s*demo") then
        ns.safecall(Demo, args:match("^%s*%a%a%a%a(.*)$"))
        return
    end
    local count, bosses = 0, 0
    for _, list in pairs(ns.DungeonTactics or {}) do
        count = count + 1
        for _ in pairs(list) do bosses = bosses + 1 end
    end
    ns:Print(("Dungeon Card: notes for %d bosses in %d dungeons; inside: %s; showing: %s"):format(bosses, count,
        tostring(Inside() or "no dungeon"), tostring(current and current.key or "nothing")))
    -- (inside: whether the game says where you are, for your arrow on the dungeon's map)
    local wx, wy, wz = UnitPosition("player")
    ns:Print(("  where the game says you are: %s; maps for %d dungeons"):format(
        wx and ("%.1f, %.1f, %.1f"):format(wx, wy, wz or 0) or "not told (no arrow on the map)",
        (function() local n = 0 for _ in pairs(ns.DungeonMaps or {}) do n = n + 1 end return n end)()))
    if type(args) == "string" and args:match("%S") then
        local key = d.Find(args:match("^%s*(.-)%s*$"))
        if not key then ns:Print("  no dungeon by that name") return end
        if not WorldMapFrame:IsShown() and not InCombatLockdown() then ToggleWorldMap() end
        dismissed = nil
        Show(key)
    end
end

function M:OnEnable()
    local function Hook()
        if not WorldMapFrame or M.hooked then return end
        M.hooked = true
        WorldMapFrame:HookScript("OnShow", function() ns.safecall(MapShown) end)
    end
    Hook()
    ns:On("ADDON_LOADED", function(_, name) if name == "Blizzard_WorldMap" then Hook() end end)
    -- (the place bar's crumbs change with the map shown: ours make room or step back after each change)
    if type(NavBar_CheckLength) == "function" and not M.crumbHooked then
        M.crumbHooked = true
        hooksecurefunc("NavBar_CheckLength", function(bar)
            if WorldMapFrame and bar == WorldMapFrame.NavBar then ns.safecall(Crumbs) end
        end)
    end
    ns:On("PLAYER_ENTERING_WORLD", function() ns.safecall(Watch) end)
    ns:On("ZONE_CHANGED_NEW_AREA", function() ns.safecall(Watch) end)
    ns:On("GET_ITEM_INFO_RECEIVED", function()
        if card and card:IsShown() and not M.relayout then
            M.relayout = true
            C_Timer.After(0.2, function() M.relayout = nil ns.safecall(Layout) end)
        end
    end)
    ns:On("QUEST_LOG_UPDATE", function()
        if card and card:IsShown() and not M.relayout then
            M.relayout = true
            C_Timer.After(0.5, function() M.relayout = nil ns.safecall(Layout) end)
        end
    end)
end
