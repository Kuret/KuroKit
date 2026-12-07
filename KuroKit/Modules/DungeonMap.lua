-- Dungeon map: the inside of a dungeon over the world map, with a mark at
-- each boss, for the Dungeon Card (Modules/DungeonCard.lua), which shows it
-- by itself inside a dungeon and from its "Map" button outside.
--   ns.DungeonMapShow(key, { here, next, numbers, dead, onPin, learned, placed, onPlace, onUnplace })
--       -> whether it has a map
--       key: Polestar's dungeon key; here: you are inside it; next: the next boss's name (its floor first);
--       numbers[boss name]: its number on the card; dead[boss name]: killed this visit (a grey mark);
--       onPin(boss name): a mark was clicked; learned[boss name] = { x, y, z }: a spot in the world, a mark
--       where the data has none (where it died: Modules/DungeonCard.lua); placed[boss name] = { floor, x, y }:
--       a mark set by hand, over any other; onPlace(boss, floor, x, y), onUnplace(boss): one set or taken away
--   ns.DungeonMapArm(boss name): the next click on the map sets that boss's mark (a right-click: not)
--   ns.DungeonMapHide() ; ns.DungeonMapShown() -> key or nil ; ns.DungeonMapHas(key)
-- The pictures are the client's own (the classic dungeons' maps, still in
-- its storage, by their file IDs); which is which floor and where the
-- bosses stand: Data/DungeonMaps.lua (tools/make_dungeon_maps.py). The
-- dungeons of this client's own, which the game has no map of, are drawn
-- from its minimap pictures instead: the tiles of the part of the terrain
-- the dungeon takes, as the minimap draws them, made to look like the
-- classic maps' parchment: without their colour, tinted brown and laid
-- over a parchment colour. Those Santiago Reyes has drawn (Atlas de Azeroth:
-- Forever) show his maps instead (a floor with art: one texture, shown
-- whole at its own 3:2, nothing drawn on it but the marks; his credit under
-- it, as his terms ask: see Media/Dungeons/NOTICE.md). Such a dungeon has a
-- layout; a mark set by hand on another layout (the maps it had before) is
-- set aside.
-- Where you are: where the game says (UnitPosition) and one of the floor's
-- boxes in the world holds it, an arrow on that floor, which is the one
-- shown when the map opens; where the game doesn't say inside a dungeon,
-- the floor of the next boss is.
-- The picture is as large as the map's view allows, left of the card where
-- it fits there and under the card's side where it doesn't; the wheel zooms
-- it round the cursor (up to four times), a drag moves it, a right-click
-- shows it whole again.
-- Cost: nothing while it is closed; open, where you are 10 times a second.
local _, ns = ...

local LEVEL = 7900        -- over the map's pins and names, under the card (Modules/MapCard.lua: 8000)
local CARD = 330          -- the card's width and its margin: the picture keeps left of it
local EDGE = 14
local TABS = 24           -- the floors' row over the picture
local CREDIT = 14         -- the credit's line under a drawn map, over the hint's
local PIN = 24
local ZOOM_MOST, ZOOM_STEP = 4, 1.25
local PARCHMENT = { 0.87, 0.77, 0.57 }  -- under a minimap-drawn floor
local INK = { 1, 0.86, 0.62, 0.7 }      -- its pictures without colour: this tint, this strong
local HINT = "Wheel: zoom    Drag: move    Right-click: whole map    Right-click a boss on the card: place its mark"
local TILE = 1600 / 3     -- yards a terrain tile (a minimap picture)
local EVERY = 0.1

local view, clip, arrow   -- the frame over the map; the picture's frame; you
local paper, hint         -- the parchment under a minimap-drawn floor; the line of what the mouse does
local credit              -- whose map it is, under a drawn one
local tiles, pins, tabs = {}, {}, {}
local shown               -- { key, data, floor, killed, onPin }
local since = 0

local function Data(key)
    for _, d in pairs(ns.DungeonMaps or {}) do
        if d.key == key then return d end
    end
end

function ns.DungeonMapHas(key) return Data(key) ~= nil end

-- The layout of a dungeon's maps (nil: the game's own pictures); a mark set by hand keeps the one it was set on.
function ns.DungeonMapLayoutOf(key)
    local data = Data(key)
    return data and data.layout or nil
end

function ns.DungeonMapShown() return view and view:IsShown() and shown and shown.key or nil end

-- Of two boxes holding a place, the better: the one whose floor starts nearest below it (floors over one another
-- share their x and y and differ by the height they start at; -10000: not said), then the smaller.
local function Better(gap, size, best)
    if gap ~= best[1] then return gap < best[1] end
    return size < best[2]
end

-- A place in the world on one of these floors: floor number, x, y (0..1), or nil.
local function Place(data, wx, wy, wz)
    if not (data and wx and wy) then return nil end
    local best
    for number, floor in ipairs(data.floors) do
        if floor.minimap then
            -- (a floor of minimap pictures: its part of the terrain, in tiles from the world's corner)
            local x0, y0, x1, y1 = unpack(floor.region)
            local u, v = (32 - wy / TILE - x0) / (x1 - x0), (32 - wx / TILE - y0) / (y1 - y0)
            local size = (x1 - x0) * (y1 - y0) * TILE * TILE
            if u >= 0 and u <= 1 and v >= 0 and v <= 1 and (not best or Better(1e9, size, best)) then
                best = { 1e9, size, number, u, v }
            end
        end
        for _, b in ipairs(floor.boxes or {}) do
            local x0, y0, z0, x1, y1, z1, u0, v0, u1, v1 = unpack(b)
            if wx >= x0 and wx <= x1 and wy >= y0 and wy <= y1 and (not wz or (wz >= z0 and wz <= z1)) then
                local size = (x1 - x0) * (y1 - y0)
                local gap = (wz and z0 > -9999) and (wz - z0) or 1e9
                if not best or Better(gap, size, best) then
                    best = { gap, size, number, u0 + (y1 - wy) / (y1 - y0) * (u1 - u0),
                        v0 + (x1 - wx) / (x1 - x0) * (v1 - v0) }
                end
            end
        end
    end
    if best then return best[3], best[4], best[5] end
end

-- Where you are on one of these floors: floor number, x, y (0..1), or nil.
local function Where(data)
    if not UnitPosition then return nil end
    -- (the world's x runs north and comes first, its y runs west; across a floor goes against y, down it
    -- against x: the same as tools/make_dungeon_maps.py's place)
    local wx, wy, wz = UnitPosition("player")
    return Place(data, wx, wy, wz)
end

-- The marks: those set by hand, the data's, and the spots learned for bosses neither has.
local function Marks(data, learned, placed)
    local marks, have = {}, {}
    for boss, at in pairs(placed or {}) do
        if type(at) == "table" and data.floors[at.floor] and at.layout == data.layout then
            marks[#marks + 1] = { floor = at.floor, x = at.x, y = at.y, boss = boss, placed = true }
            have[boss] = true
        end
    end
    for _, p in ipairs(data.pins) do
        if not have[p.boss] then
            marks[#marks + 1] = p
            have[p.boss] = true
        end
    end
    for boss, at in pairs(learned or {}) do
        if not have[boss] and type(at) == "table" then
            local floor, x, y = Place(data, at.x, at.y, at.z)
            if floor then marks[#marks + 1] = { floor = floor, x = x, y = y, boss = boss, learned = true } end
        end
    end
    return marks
end

local function Circle(parent, size, r, g, b, a, layer, sub)
    local t = parent:CreateTexture(nil, layer or "ARTWORK", nil, sub or 0)
    t:SetSize(size, size)
    t:SetColorTexture(r, g, b, a)
    local mask = parent:CreateMaskTexture()
    mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(t)
    t:AddMaskTexture(mask)
    return t
end

local function PinTip(pin)
    GameTooltip:SetOwner(pin, "ANCHOR_RIGHT")
    GameTooltip:AddLine(pin.boss, 1, 1, 1)
    if pin.dead then GameTooltip:AddLine("Killed this visit", 0.5, 0.9, 0.5) end
    if pin.learned then GameTooltip:AddLine("Where it died last time", 0.7, 0.7, 0.7) end
    if pin.placed then GameTooltip:AddLine("Placed by you; right-click: take it away", 0.7, 0.7, 0.7) end
    GameTooltip:AddLine("Click: its notes on the card", 0.6, 0.6, 0.6)
    GameTooltip:Show()
end

local function Pin(i)
    local pin = pins[i]
    if not pin then
        pin = CreateFrame("Button", nil, clip)
        pin:SetSize(PIN, PIN)
        pin.ring = Circle(pin, PIN, 1, 0.82, 0, 1, "ARTWORK", 0)
        pin.ring:SetPoint("CENTER")
        pin.fill = Circle(pin, PIN - 4, 0.12, 0.08, 0.04, 1, "ARTWORK", 1)
        pin.fill:SetPoint("CENTER")
        pin.text = pin:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        pin.text:SetPoint("CENTER", 0, 0)
        pin:SetScript("OnEnter", function(self) ns.safecall(PinTip, self) end)
        pin:SetScript("OnLeave", function() GameTooltip:Hide() end)
        pin:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        pin:SetScript("OnClick", function(self, button)
            if not shown then return end
            if button == "RightButton" then
                if self.placed and shown.onUnplace then ns.safecall(shown.onUnplace, self.boss) end
            elseif shown.onPin then
                ns.safecall(shown.onPin, self.boss)
            end
        end)
        pins[i] = pin
    end
    return pin
end

local function Tab(i)
    local tab = tabs[i]
    if not tab then
        tab = CreateFrame("Button", nil, view)
        tab:SetHeight(TABS - 4)
        tab.text = tab:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        tab.text:SetPoint("CENTER")
        tab.bg = tab:CreateTexture(nil, "BACKGROUND")
        tab.bg:SetAllPoints(tab)
        tab:SetScript("OnClick", function(self)
            if shown then
                shown.floor = self.floor
                shown.zoom, shown.ox, shown.oy = 1, nil, nil
                ns.safecall(ns.DungeonMapLayout)
            end
        end)
        tabs[i] = tab
    end
    return tab
end

-- The floor shown: its picture's size (a floor of minimap pictures: its part of the terrain, 256 px a tile).
local function Floor()
    local data = shown.data
    local floor = data.floors[shown.floor] or data.floors[1]
    if floor.minimap then
        local x0, y0, x1, y1 = unpack(floor.region)
        floor.w, floor.h = (x1 - x0) * 256, (y1 - y0) * 256
    end
    return floor
end

-- The picture's scale and its top-left corner in the view's frame (clip): as large as the view allows, left of
-- the card where it fits there, then zoomed and moved as asked; kept from sliding wholly out of sight.
local function Frame(floor)
    local width, height = clip:GetWidth(), clip:GetHeight()
    local base = math.max(0.05, math.min(width / floor.w, height / floor.h))
    local s = base * (shown.zoom or 1)
    local w, h = floor.w * s, floor.h * s
    local ox, oy = shown.ox, shown.oy
    if not ox then
        local left = width - CARD
        ox = w <= left and (left - w) / 2 or math.max(0, (width - w) / 2)
        oy = (height - h) / 2
    end
    ox = math.max(math.min(ox, width - 60), 60 - w)
    oy = math.max(math.min(oy, height - 60), 60 - h)
    shown.ox, shown.oy, shown.s = ox, oy, s
    return s, ox, oy
end

-- The picture of the floor shown and its marks, at its scale and place.
function ns.DungeonMapLayout()
    if not (view and shown) then return end
    local data, number = shown.data, shown.floor
    local tabbed = #data.floors > 1
    clip:ClearAllPoints()
    clip:SetPoint("TOPLEFT", view, "TOPLEFT", EDGE, -(EDGE + (tabbed and TABS or 0)))
    clip:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", -EDGE, EDGE + (data.credit and CREDIT or 0))
    credit:SetText(data.credit or "")
    credit:SetShown(data.credit and true or false)
    local floor = Floor()
    local scale, ox, oy = Frame(floor)
    local used = 0
    -- (a tile cut at the picture's edges: the minimap's tiles stand past the dungeon's part of the terrain, a
    -- map's own past its picture)
    local width, height = floor.w * scale, floor.h * scale
    local function Tile(file, x, y, size)
        local l, r = math.max(0, x), math.min(width, x + size)
        local top, bottom = math.max(0, y), math.min(height, y + size)
        if r <= l or bottom <= top then return end
        used = used + 1
        local t = tiles[used]
        if not t then
            t = clip:CreateTexture(nil, "BACKGROUND")
            tiles[used] = t
        end
        t:SetTexture(file)
        -- (a minimap picture: the parchment look; a map's own picture as it is)
        t:SetDesaturated(floor.minimap and true or false)
        if floor.minimap then
            t:SetVertexColor(INK[1], INK[2], INK[3])
            t:SetAlpha(INK[4])
        else
            t:SetVertexColor(1, 1, 1)
            t:SetAlpha(1)
        end
        t:SetTexCoord((l - x) / size, (r - x) / size, (top - y) / size, (bottom - y) / size)
        t:SetSize(r - l, bottom - top)
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT", clip, "TOPLEFT", ox + l, -(oy + top))
        t:Show()
    end
    paper:ClearAllPoints()
    paper:SetPoint("TOPLEFT", clip, "TOPLEFT", ox, -oy)
    paper:SetSize(floor.w * scale, floor.h * scale)
    paper:SetShown(floor.minimap and true or false)
    if floor.art then
        -- (a drawn map: its one texture whole, stretched back to the map's own size; cut only by the view)
        used = 1
        local t = tiles[1]
        if not t then
            t = clip:CreateTexture(nil, "BACKGROUND")
            tiles[1] = t
        end
        t:SetTexture(floor.art)
        t:SetDesaturated(false)
        t:SetVertexColor(1, 1, 1)
        t:SetAlpha(1)
        t:SetTexCoord(0, 1, 0, 1)
        t:SetSize(width, height)
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT", clip, "TOPLEFT", ox, -oy)
        t:Show()
    elseif floor.minimap then
        local x0, y0 = unpack(floor.region)
        local side = 256 * scale
        for key, file in pairs(floor.tiles) do
            local tx, ty = math.floor(key / 64), key % 64
            Tile(file, (tx - x0) * side, (ty - y0) * side, side)
        end
    else
        for i, file in ipairs(floor.tiles) do
            local row, col = math.floor((i - 1) / floor.cols), (i - 1) % floor.cols
            Tile(file, col * floor.tw * scale, row * floor.th * scale, floor.tw * scale)
        end
    end
    for i = used + 1, #tiles do tiles[i]:Hide() end
    -- (the marks: numbered as the card numbers its bosses)
    used = 0
    for _, p in ipairs(shown.marks) do
        if p.floor == number then
            used = used + 1
            local pin = Pin(used)
            pin.boss = p.boss
            pin.dead = shown.dead and shown.dead[p.boss] or false
            pin.learned = p.learned
            pin.placed = p.placed
            pin.text:SetText(shown.numbers and shown.numbers[p.boss] or "?")
            pin.ring:SetColorTexture(pin.dead and 0.45 or 1, pin.dead and 0.45 or 0.82, pin.dead and 0.45 or 0, 1)
            pin.text:SetTextColor(pin.dead and 0.6 or 1, pin.dead and 0.6 or 0.82, pin.dead and 0.6 or 0)
            pin:ClearAllPoints()
            pin:SetPoint("CENTER", clip, "TOPLEFT", ox + p.x * floor.w * scale, -(oy + p.y * floor.h * scale))
            pin:Show()
        end
    end
    for i = used + 1, #pins do pins[i]:Hide() end
    -- (the floors, over the view's top left)
    local x = 0
    for i, f in ipairs(tabbed and data.floors or {}) do
        local tab = Tab(i)
        tab.floor = i
        tab.text:SetText(f.name)
        tab:SetWidth(tab.text:GetStringWidth() + 16)
        tab:ClearAllPoints()
        tab:SetPoint("TOPLEFT", view, "TOPLEFT", EDGE + x, -EDGE)
        x = x + tab:GetWidth() + 4
        tab.bg:SetColorTexture(1, 0.82, 0, i == number and 0.35 or 0.1)
        tab.text:SetTextColor(i == number and 1 or 0.8, i == number and 0.95 or 0.8, i == number and 0.8 or 0.8)
        tab:Show()
    end
    for i = (tabbed and #data.floors or 0) + 1, #tabs do tabs[i]:Hide() end
    since = EVERY
end

-- The cursor in the view's frame (clip), px from its top left.
local function Cursor()
    local x, y = GetCursorPosition()
    local scale = clip:GetEffectiveScale()
    return x / scale - (clip:GetLeft() or 0), (clip:GetTop() or 0) - y / scale
end

-- The wheel: closer or further, the spot under the cursor staying under it.
local function Zoom(delta)
    if not shown then return end
    local before = shown.zoom or 1
    local after = math.max(1, math.min(ZOOM_MOST, before * (delta > 0 and ZOOM_STEP or 1 / ZOOM_STEP)))
    if after == before then return end
    local cx, cy = Cursor()
    local k = after / before
    shown.ox = cx - (cx - (shown.ox or 0)) * k
    shown.oy = cy - (cy - (shown.oy or 0)) * k
    shown.zoom = after
    if after == 1 then shown.ox, shown.oy = nil, nil end
    ns.DungeonMapLayout()
end

local function Track(elapsed)
    -- (a drag: the picture follows the cursor)
    if shown and shown.drag then
        local cx, cy = Cursor()
        shown.ox, shown.oy = shown.drag[3] + cx - shown.drag[1], shown.drag[4] + cy - shown.drag[2]
        ns.DungeonMapLayout()
    end
    since = since + elapsed
    if since < EVERY or not shown then return end
    since = 0
    local number, x, y = Where(shown.data)
    if number and number == shown.floor and shown.here and shown.s then
        local floor = Floor()
        arrow:ClearAllPoints()
        arrow:SetPoint("CENTER", clip, "TOPLEFT", shown.ox + x * floor.w * shown.s, -(shown.oy + y * floor.h * shown.s))
        local facing = GetPlayerFacing and GetPlayerFacing()
        if facing then arrow:SetRotation(facing) end
        arrow:Show()
    else
        arrow:Hide()
    end
end

local function Build()
    if view then return end
    local sc = WorldMapFrame.ScrollContainer
    view = CreateFrame("Frame", nil, WorldMapFrame)
    view:SetAllPoints(sc)
    view:SetFrameLevel(LEVEL)
    view:EnableMouse(true)          -- (the map under it doesn't pan or take clicks)
    view:EnableMouseWheel(true)
    view:SetScript("OnMouseWheel", function(_, delta) ns.safecall(Zoom, delta) end)
    view:SetScript("OnMouseDown", function(_, button)
        if button == "LeftButton" and shown then
            local cx, cy = Cursor()
            shown.drag = { cx, cy, shown.ox or 0, shown.oy or 0 }
        end
    end)
    view:SetScript("OnMouseUp", function(_, button)
        if not shown then return end
        local drag = shown.drag
        shown.drag = nil
        if button == "RightButton" then
            if shown.arming then
                shown.arming = nil
                hint:SetText(HINT)
                return
            end
            shown.zoom, shown.ox, shown.oy = 1, nil, nil
            ns.safecall(ns.DungeonMapLayout)
        elseif shown.arming and drag then
            -- (a click, not a drag: the boss's mark where it was)
            local cx, cy = Cursor()
            if math.abs(cx - drag[1]) + math.abs(cy - drag[2]) < 6 and shown.s then
                shown.ox, shown.oy = drag[3], drag[4]
                local floor = Floor()
                local x = (cx - shown.ox) / (floor.w * shown.s)
                local y = (cy - shown.oy) / (floor.h * shown.s)
                if x >= 0 and x <= 1 and y >= 0 and y <= 1 and shown.onPlace then
                    local boss = shown.arming
                    shown.arming = nil
                    hint:SetText(HINT)
                    ns.safecall(shown.onPlace, boss, shown.floor, math.floor(x * 10000 + 0.5) / 10000,
                        math.floor(y * 10000 + 0.5) / 10000)
                end
            end
        end
    end)
    view:SetScript("OnHide", function() if shown then shown.drag = nil end end)
    hint = view:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    hint:SetPoint("BOTTOMLEFT", view, "BOTTOMLEFT", EDGE, 4)
    hint:SetText(HINT)
    credit = view:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    credit:SetPoint("BOTTOMLEFT", view, "BOTTOMLEFT", EDGE, 4 + CREDIT)
    credit:SetTextColor(0.85, 0.75, 0.55)
    credit:Hide()
    local shade = view:CreateTexture(nil, "BACKGROUND", nil, -2)
    shade:SetAllPoints(view)
    shade:SetColorTexture(0.02, 0.02, 0.025, 0.94)
    clip = CreateFrame("Frame", nil, view)
    clip:SetClipsChildren(true)
    paper = clip:CreateTexture(nil, "BACKGROUND", nil, -8)
    paper:SetColorTexture(PARCHMENT[1], PARCHMENT[2], PARCHMENT[3])
    paper:Hide()
    arrow = clip:CreateTexture(nil, "OVERLAY", nil, 7)
    arrow:SetTexture("Interface\\Minimap\\MinimapArrow")
    arrow:SetSize(28, 28)
    arrow:Hide()
    view:SetScript("OnUpdate", function(_, elapsed) ns.safecall(Track, elapsed) end)
    view:SetScript("OnSizeChanged", function() ns.safecall(ns.DungeonMapLayout) end)
    view:Hide()
end

-- here: whether you are inside this dungeon (its floor where you are, and your arrow); numbers[boss] its number
-- on the card; dead[boss] killed this visit.
function ns.DungeonMapShow(key, opts)
    local data = Data(key)
    if not (data and WorldMapFrame) then
        if view then view:Hide() end
        return false
    end
    Build()
    opts = opts or {}
    local was = shown and shown.key == key and shown or nil
    local floor = was and was.floor or nil
    shown = { key = key, data = data, here = opts.here, numbers = opts.numbers or {}, dead = opts.dead or {},
        onPin = opts.onPin, onPlace = opts.onPlace, onUnplace = opts.onUnplace,
        marks = Marks(data, opts.learned, opts.placed) }
    -- (the same dungeon again: its zoom and place stay)
    if was then shown.zoom, shown.ox, shown.oy = was.zoom, was.ox, was.oy end
    if not floor and opts.here then floor = Where(data) end
    if not floor and opts.next then
        for _, p in ipairs(shown.marks) do if p.boss == opts.next then floor = p.floor end end
    end
    shown.floor = floor or 1
    view:Show()
    ns.DungeonMapLayout()
    return true
end

function ns.DungeonMapArm(boss)
    if not (view and view:IsShown() and shown) then return false end
    shown.arming = boss
    hint:SetText(("|cffffd100Click where %s is on this map|r    Right-click: not now"):format(boss))
    return true
end

function ns.DungeonMapHide()
    if view then view:Hide() end
end
