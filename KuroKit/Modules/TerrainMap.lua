-- Terrain Map: the world map as one map of the land, both continents, drawn
-- in the game's own minimap art (trees, roads, buildings) instead of the
-- painted maps. The wheel zooms from the whole world down to street level,
-- about the point under the cursor; dragging pans on across zone borders and
-- from one continent to the other. Pins, quest areas, your arrow and the
-- zone's name stay Blizzard's own, on top. Dungeons keep the painted map.
-- Land you haven't explored is dimmed (the fog), and zoomed in close, caves
-- and the underground cities show over the land above them. Zephras Isle,
-- which the game keeps as a world of its own with no place on the world's
-- map, lies in the sea between the continents (Data/MapIsle.lua).
--
-- How: Blizzard's map stays in charge. A frame of our own sits in its canvas
-- (so it pans and zooms with it), one level over the exploration layer and
-- under every pin, and holds a texture per minimap tile in view, each put
-- at its place in the world (a tile is 1600 / 3 yards; the map's corners in
-- world yards come from C_Map.GetWorldPosFromMapPos). The tiles are the
-- game's own files, shown by file ID (Data/MinimapTiles.lua): no art comes
-- with the addon. The sea: the tiles show water as the ground under it (deep
-- sea an uneven black, the sea bed green), and there are none further out.
-- So the map is the open sea's colour, tiles of nothing but open sea aren't
-- drawn, and over each tile near a shore lies a picture of the sea's colour
-- that is clear on land, half there at the shore and whole 350 yards out
-- (made from the game's tiles by tools/make_minimap_sea.py, Data/MinimapSea.lua;
-- no picture of the land).
-- The fog: every zone map has explored-area pieces; the land of each piece
-- that isn't explored yet is dimmed through a mask of its shape
-- (Data/MapFog.lua, tools/make_map_fog.py). Inside: a cave or underground
-- city is the game's own minimap pictures of its rooms, each at its place
-- and turned as it lies (Data/MinimapInside.lua), over the land; it comes
-- up as it gets large enough in the view. Each picture has a soft shade
-- round it: the picture again, black and a little larger, under them all.
-- (A dark box over a place's whole extent hid too much of the map.)
-- Names: the painted maps have theirs painted in, this one writes them. A
-- continent's and a zone's name come from its map; an area's (a village, a
-- lake, a camp) from the explored-area piece that is it, whose area the
-- game names (the IDs in Data/MapFog.lua). They are text in a frame over
-- the view, not in the canvas, so they keep their size at every zoom; each
-- comes up as what it names gets large enough in the view, a map's goes
-- again as the names on it take over, and of two that would touch only the
-- one that goes first is written. Under a zone's name its levels (the game's
-- own, or where it gives none, the levels its areas are explored at, from
-- Data/MapFog.lua), in the colour Blizzard's label gives them for your level. Blizzard pans the
-- map in the scroll container's OnUpdate, which can run after ours: the
-- names are put in place after that one too, or they'd trail a drag by a
-- frame.
-- The continents lie where the world's map (Azeroth) has them: each one's
-- yards are turned into one frame, the first continent's, by where the game
-- puts two of its points on that map.
--
-- The view (a point in the world and a zoom) is ours to set, through the
-- map's own InstantPanAndZoom, on whichever map lies under it:
--   * the wheel zooms about the cursor, past what that map can show
--   * a view the map under it can't show (wider than a zone, or dragged past
--     its edge) moves a map out: the continent's, then the world's, which can
--     show any view
--   * once the view rests, the map under it becomes the smallest one that
--     holds all of it (a zone, a continent), so its pins, quest areas and
--     name are that map's
-- Clicking, right-clicking and the zone menus are Blizzard's (a zone, fitted),
-- but for a click on the world's map: that goes to the zone under the cursor
-- at once (Blizzard's stops at the continent), and the continents aren't lit
-- under the cursor there.
-- In combat nothing of the map is set from here: the wheel is Blizzard's and
-- the map under the view stays; the land is still drawn.
-- With the controller (while it is what you play with, Core/Input.lua): the
-- right stick moves the view, the triggers zoom about its middle, where a
-- dot stands; A puts a pin there (or takes yours away), Y goes to where you
-- are, B closes the map. A frame over the view takes the stick and those
-- buttons while the map is up out of combat, and lets every other button
-- through to the game; the left stick is the game's as ever.
-- Cost: while the map is open, a look at the view each frame; tiles are put
-- up a few a frame as they come into view, and dropped as they leave it.
local _, ns = ...

local M = ns:NewModule("TerrainMap", {
    title = "Terrain Map",
    group = "Chat & Map",
    desc = "The world map as one map of the land, in the game's minimap art: zoom with the wheel from the whole "
        .. "world down to street level and drag across zone borders. Pins and quest areas stay on top.",
})

local TILE = 1600 / 3   -- yards a minimap tile
local GRID = 64         -- tiles a side of a continent; its middle (32, 32) is the continent's zero
local AREA = GRID * GRID
local WORLD = 947       -- Azeroth: the map with both continents on it
local WORLD_SLACK = 0.03 -- how far a continent's place on it may be off square before it isn't believed
-- Maps under the ground, where the minimap tiles are the land above: the view only moves to one that has
-- its inside to show (below), the others keep the painted map.
local SKIP = {
    [1455] = true, -- Ironforge
    [1458] = true, -- Undercity
}
for _, place in ipairs(ns.MinimapInside or {}) do
    if place.map then SKIP[place.map] = nil end
end
local FOG = { 0.01, 0.03, 0.06, 0.5 } -- over land that isn't explored: its colour and how much of it
-- A cave or city shows from this many view units across, wholly from this many, and only from this zoom on,
-- wholly from that (about twice as close as a zone fitted to the view).
local INSIDE_FROM, INSIDE_FULL = 90, 160
local INSIDE_NEAR, INSIDE_NEAREST = 0.6, 0.85
-- The shade round a picture: the picture in black this many yards larger on every side, this strong.
local INSIDE_SHADE = { { 5, 0.3 }, { 13, 0.18 } }
-- Names: each kind's text size and colour. One shows once what it names is `from` of the view's height across,
-- wholly from `full`; a map's goes again from `till` on, wholly by `gone` (a continent's map is 1.4 of the
-- view's height across when the world is fitted, a zone's 1.5 when it is). Of two that would touch, the lower
-- `rank` stays, then the larger thing.
local NAMES = {
    land = { rank = 1, size = 22, from = 0, full = 0.01, till = 1.9, gone = 2.6, color = { 1, 0.84, 0.5 } },
    zone = { rank = 2, size = 15, from = 0.045, full = 0.065, till = 0.9, gone = 1.25, color = { 1, 0.9, 0.66 } },
    area = { rank = 3, size = 11, from = 0.11, full = 0.16, color = { 0.94, 0.92, 0.86 } },
    levels = { size = 12, color = { 1, 0.82, 0 } }, -- (a zone's levels, under its name: coloured as they are)
}
local NAME_DIM = 0.55   -- the name of an area that isn't explored: this much of it
local NAME_GAP = 5      -- names stay this far apart
local LEVEL_TYPE = "PIN_FRAME_LEVEL_MAP_EXPLORATION" -- the layer goes one over this
local LEVEL_FALLBACK = 2003
local SEA = { 0.01, 0.02, 0.025 } -- the tiles' deep sea (nearly black), behind them when the sea's data is missing
local MEDIA = "Interface\\AddOns\\KuroKit\\Media\\"
local HIGHLIGHT = "MapHighlightPinTemplate" -- Blizzard's pin that lights the map under the cursor
local ZOOM_STEP = 1.3   -- a wheel click
local ZOOM_RATE = 12    -- how fast the view closes in on it (per second)
local ZOOM_MAX = 1.5    -- the closest: this much of the view's width a yard (close enough for a small cave)
local SETTLE = 0.3      -- seconds the view rests before the map under it follows
local DRAG_SLACK = 6    -- a view this far past what a map can show (in all, both sides) isn't that map's
local LOAD_A_FRAME = 60 -- tiles put up a frame at most
local FIT_SLACK = 0.999 -- (a map's own fitted view counts as one it can show)

local map, sc           -- WorldMapFrame and its scroll container
local layer, sea        -- our frame in the map's canvas, and its backing
local tints = {}        -- tile (as in `active`) -> the texture of the sea over it
local fogs = {}         -- the fog's textures up
local spareFogs = {}    -- and those not in use
local fogStale = true   -- what is explored may have changed
local inner             -- a frame over the layer, for caves and cities
local insides = {}      -- place (its number in ns.MinimapInside) -> its pictures' textures, once it has shown,
                        -- and `shade`: for each kind of shade, the pictures again
local seen = { stamp = 0 } -- the view the places inside were last looked at for
local spareTints = {}   -- textures for those, not in use
local known = {}        -- zone map -> its explored-area pieces that are explored ("x:y" -> true)
local knownStamp = 0    -- counts up as that is read again
local names             -- a frame over the view, for the names
local nameFont          -- their font's file
local rulers = {}       -- kind of name -> a text of it out of sight, to measure with
local nameLists = {}    -- outermost map -> its names (below)
local namesUp = {}      -- the names written now
local spareNames = {}   -- texts not in use
local boxes = {}        -- where names are written this pass: { x, y, half its width, half its height }
local named = { pass = 0 } -- the view the names were last written for
local highlight         -- Blizzard's texture that lights the map under the cursor, false: none
local rects = {}        -- map -> its place in the world (below), false: none
local world             -- the world's map and its continents (below), false: none
local worldNote         -- why not, or how each continent was placed
local frames = {}       -- continent -> its yards in the world's: { n0, nk, w0, wk } (north = n0 + nk * its north)
local under = {}        -- outermost map -> the maps under it
local active = {}       -- tile (continent * AREA + x * GRID + y) -> its texture
local spare = {}        -- textures not in use
local shown = 0         -- how many are
local placed = {}       -- what the tiles are laid out for: host, width, height
local ranges = {}       -- continent -> its tiles in view: { x0, x1, y0, y1, on }
local anim              -- a wheel zoom under way: { x, y (the world point held), ox, oy (where in the view), z }
local drag              -- a drag under way: the view and cursor it started at
local rest = {}         -- the view last seen, since when, and whether the map under it was chosen for it
local switching = false -- the map is changing by our hand
local origWheel

---------------------------------------------------------------------------
-- Maps in the world
---------------------------------------------------------------------------
-- A map's corners in its own continent's yards (the world's x runs north, y
-- west: `north` and `west` are the larger numbers).
local function Corners(mapID)
    local ok0, cont0, p0 = pcall(C_Map.GetWorldPosFromMapPos, mapID, CreateVector2D(0, 0))
    local ok1, cont1, p1 = pcall(C_Map.GetWorldPosFromMapPos, mapID, CreateVector2D(1, 1))
    if not (ok0 and ok1 and p0 and p1) or cont0 ~= cont1 then return nil end
    local north, west = p0:GetXY()
    local south, east = p1:GetXY()
    if type(north) ~= "number" or type(south) ~= "number" or north <= south or west <= east then return nil end
    return cont0, north, west, south, east
end

local function Art(mapID)
    local layers = C_Map.GetMapArtLayers(mapID)
    local art = layers and layers[1]
    if art and art.layerWidth and art.layerWidth > 0 and art.layerHeight > 0 then
        return art.layerWidth, art.layerHeight
    end
end

-- Where a continent's map lies on the world's: its left, right, top and
-- bottom there (0..1 of the world's map; a continent's map reaches past it).
-- Two ways to ask, the first that gives a sound answer counts.
local ON_WORLD = {
    -- From two of its points well inside the world's map.
    { "points", function(_, cont, north, west, wide, high)
        if not C_Map.GetMapPosFromWorldPos then return nil end
        local ok0, _, p0 = pcall(C_Map.GetMapPosFromWorldPos, cont,
            CreateVector2D(north - 0.4 * high, west - 0.4 * wide), WORLD)
        local ok1, _, p1 = pcall(C_Map.GetMapPosFromWorldPos, cont,
            CreateVector2D(north - 0.6 * high, west - 0.6 * wide), WORLD)
        if not (ok0 and ok1 and p0 and p1) then return nil end
        local u0, v0 = p0:GetXY()
        local u1, v1 = p1:GetXY()
        if type(u0) ~= "number" or type(u1) ~= "number" or u1 <= u0 or v1 <= v0 then return nil end
        local w, h = (u1 - u0) / 0.2, (v1 - v0) / 0.2
        return u0 - 0.4 * w, u0 + 0.6 * w, v0 - 0.4 * h, v0 + 0.6 * h
    end },
    -- As the game gives the whole map's place.
    { "rect", function(mapID)
        if not C_Map.GetMapRectOnMap then return nil end
        local ok, left, right, top, bottom = pcall(C_Map.GetMapRectOnMap, mapID, WORLD)
        if not ok or type(left) ~= "number" or type(bottom) ~= "number" or right <= left or bottom <= top then
            return nil
        end
        return left, right, top, bottom
    end },
}

-- The world: its map's place in the first continent's yards, and for each
-- continent on it how its yards become those (`frames`). Nil when the game
-- doesn't place the continents on it soundly: each continent is then a world
-- of its own, with its map the outermost.
local function World()
    if world ~= nil then return world or nil end
    world = false
    local artW, artH = Art(WORLD)
    if not artW then worldNote = "the world's map has no size" return nil end
    local found, seen = {}, {}
    for _, child in ipairs(C_Map.GetMapChildrenInfo(WORLD, Enum.UIMapType.Continent, true) or {}) do
        local cont, north, west, south, east = Corners(child.mapID)
        if cont and ns.MinimapTiles[cont] and not seen[cont] then
            seen[cont] = true
            local wide, high = west - east, north - south
            local at
            for _, way in ipairs(ON_WORLD) do
                local left, right, top, bottom = way[2](child.mapID, cont, north, west, wide, high)
                -- (the world's map in this continent's yards: as wide for its height as its art, or the
                -- answer was cut off at the map's edge)
                local w, h = left and wide / (right - left), left and high / (bottom - top)
                if left and math.abs((w / h) / (artW / artH) - 1) <= WORLD_SLACK then
                    at = { id = child.mapID, cont = cont, north = north, west = west, wide = wide, high = high,
                        left = left, right = right, top = top, bottom = bottom, w = w, h = h, way = way[1] }
                    break
                end
            end
            if not at then
                worldNote = ("map %d (continent %d) has no sound place on the world's map"):format(child.mapID, cont)
                return nil
            end
            found[#found + 1] = at
        end
    end
    if #found < 2 then worldNote = ("%d continents with tiles on the world's map"):format(#found) return nil end
    table.sort(found, function(a, b) return a.cont < b.cont end)
    local base = found[1]
    local wide, high = base.w, base.h
    local west, north = base.west + base.left * wide, base.north + base.top * high
    local rect = { id = WORLD, north = north, west = west, south = north - high, east = west - wide,
        wide = wide, high = high, artW = artW, artH = artH, top = WORLD, conts = {} }
    rect.k = (artH / high) / (artW / wide)
    local set, maps, notes = {}, {}, {}
    for _, at in ipairs(found) do
        if math.abs(at.w / wide - 1) > WORLD_SLACK then
            worldNote = ("continents %d and %d don't agree on the world's size"):format(base.cont, at.cont)
            return nil
        end
        local wk, nk = (at.right - at.left) * wide / at.wide, (at.bottom - at.top) * high / at.high
        set[at.cont] = { w0 = west - at.left * wide - at.west * wk, wk = wk,
            n0 = north - at.top * high - at.north * nk, nk = nk }
        maps[at.id] = true
        rect.conts[#rect.conts + 1] = at.cont
        notes[#notes + 1] = ("continent %d (map %d, by %s) at %.3f-%.3f across, %.3f-%.3f down, x%.4f")
            :format(at.cont, at.id, at.way, at.left, at.right, at.top, at.bottom, wk)
    end
    for cont, frame in pairs(set) do frames[cont] = frame end
    world = { rect = rect, maps = maps, isle = {} }
    -- Zephras Isle (Data/MapIsle.lua): a world of its own, whose map hangs under the world's but has no
    -- place on it. Its middle goes where the data says, in the sea between the continents, a yard of it a
    -- yard of the first continent's; from there on it is drawn as a continent is.
    local isle = ns.MapIsle
    if isle and ns.MinimapTiles[isle.world] then
        for _, mapID in ipairs(isle.maps) do
            local cont, top, left, bottom, right = Corners(mapID)
            if cont == isle.world then
                if not frames[cont] then
                    frames[cont] = { nk = 1, wk = 1, n0 = (north - isle.at[2] * high) - (top + bottom) / 2,
                        w0 = (west - isle.at[1] * wide) - (left + right) / 2 }
                    rect.conts[#rect.conts + 1] = cont
                    notes[#notes + 1] = ("the isle (world %d, map %d) at %.3f across, %.3f down"):format(
                        cont, mapID, isle.at[1], isle.at[2])
                end
                world.isle[mapID] = true
            end
        end
    end
    worldNote = table.concat(notes, "; ")
    return world
end

-- A continent's yards in the world's (as they are, for one that isn't on the
-- world's map).
local function Frame(cont)
    local frame = frames[cont]
    if not frame then
        frame = { n0 = 0, nk = 1, w0 = 0, wk = 1 }
        frames[cont] = frame
    end
    return frame
end

-- A map's place: its edges in the world's yards, its art's size, its
-- continent, the map a step out (`over`: a zone's continent, a continent's
-- world), the outermost one (`top`) and the continents drawn on it. Only the
-- world's map and zone and continent maps on a continent with tiles; nil for
-- the rest.
local function Rect(mapID)
    local rect = mapID and rects[mapID]
    if rect ~= nil then return rect or nil end
    if not mapID then return nil end
    rects[mapID] = false
    local all = World()
    if all and mapID == WORLD then
        rects[mapID] = all.rect
        return all.rect
    end
    local info = C_Map.GetMapInfo(mapID)
    local kind = Enum.UIMapType
    if not info or (info.mapType ~= kind.Zone and info.mapType ~= kind.Continent) or SKIP[mapID] then return nil end
    local cont, north, west, south, east = Corners(mapID)
    if not cont or not ns.MinimapTiles[cont] then return nil end
    local artW, artH = Art(mapID)
    if not artW then return nil end
    -- Its continent's map: the first one up. (The isle has none: it lies straight under the world's map.)
    local land, at = mapID, info
    local over, top, conts
    local isle = all and all.isle[mapID]
    while not isle and at and at.mapType ~= kind.Continent do
        land = at.parentMapID
        at = land and land > 0 and C_Map.GetMapInfo(land) or nil
    end
    if not at then return nil end
    if isle then
        over, top, conts = WORLD, WORLD, all.rect.conts
    elseif mapID ~= land then
        local landRect = Rect(land)
        if not landRect or landRect.cont ~= cont then return nil end
        over, top, conts = land, landRect.top, landRect.conts
    elseif all and all.maps[land] then
        over, top, conts = WORLD, WORLD, all.rect.conts
    else
        top, conts = land, { cont }
    end
    local frame = Frame(cont)
    north, south = frame.n0 + frame.nk * north, frame.n0 + frame.nk * south
    west, east = frame.w0 + frame.wk * west, frame.w0 + frame.wk * east
    rect = { id = mapID, cont = cont, north = north, west = west, south = south, east = east,
        wide = west - east, high = north - south, artW = artW, artH = artH, over = over, top = top, conts = conts }
    -- (the art's height a yard over its width a yard: about 1)
    rect.k = (rect.artH / rect.high) / (rect.artW / rect.wide)
    rects[mapID] = rect
    return rect
end

-- The maps under an outermost one (continents, zones, cities), each with a place.
local function Under(top)
    local list = under[top]
    if list then return list end
    list = {}
    for _, mapType in ipairs({ Enum.UIMapType.Continent, Enum.UIMapType.Zone }) do
        for _, child in ipairs(C_Map.GetMapChildrenInfo(top, mapType, true) or {}) do
            local rect = Rect(child.mapID)
            if rect and rect.top == top and rect.id ~= top then list[#list + 1] = rect end
        end
    end
    under[top] = list
    return list
end

---------------------------------------------------------------------------
-- The view: a point in the world (the world's yards north and west) and a
-- zoom (how much of the view's width a yard takes)
---------------------------------------------------------------------------
-- The zoom at which a map just fits the view (as Blizzard fits it).
local function Fit(rect)
    return math.min(sc:GetWidth() / rect.artW, sc:GetHeight() / rect.artH) * rect.artW / rect.wide
end

-- The view the map `rect` shows at a canvas scale, with (x, y) of it in the middle.
local function ViewAt(rect, scale, x, y)
    return rect.north - y * rect.high, rect.west - x * rect.wide, scale * rect.artW / rect.wide
end

-- The view now, on the map `rect` (the one shown).
local function View(rect)
    return ViewAt(rect, sc:GetCanvasScale(), sc:GetCurrentScrollX() or 0.5, sc:GetCurrentScrollY() or 0.5)
end

-- A view as the map `rect` takes it: its canvas scale and the view's middle
-- on it (0..1), and how far from an edge that middle has to stay.
local function OnMap(rect, north, west, zoom)
    local scale = zoom * rect.wide / rect.artW
    local halfW = math.min(0.5, sc:GetWidth() / 2 / (scale * rect.artW))
    local halfH = math.min(0.5, sc:GetHeight() / 2 / (scale * rect.artH))
    return scale, (rect.west - west) / rect.wide, (rect.north - north) / rect.high, halfW, halfH
end

-- Whether the map `rect` can show a view: no wider than the map, and within
-- its edges (to a few pixels).
local function CanShow(rect, north, west, zoom)
    if zoom < Fit(rect) * FIT_SLACK then return false end
    local scale, x, y, halfW, halfH = OnMap(rect, north, west, zoom)
    local slackX, slackY = DRAG_SLACK / 2 / (scale * rect.artW), DRAG_SLACK / 2 / (scale * rect.artH)
    return x >= halfW - slackX and x <= 1 - halfW + slackX and y >= halfH - slackY and y <= 1 - halfH + slackY
end

local function Switch(mapID)
    switching = true
    local ok, err = pcall(map.SetMapID, map, mapID)
    switching = false
    if not ok then geterrorhandler()(err) end
end

-- Puts a view up, on the map shown if that can show it, else on the first
-- map out from it that can (the outermost shows any view, no further out
-- than it fits).
local function Show(north, west, zoom)
    local rect = Rect(map:GetMapID())
    if not rect then return end
    local host = rect
    while host.over and not CanShow(host, north, west, zoom) do host = Rect(host.over) end
    if host ~= rect then
        Switch(host.id)
        rect = Rect(map:GetMapID())
        if not rect then return end
    end
    zoom = math.max(zoom, Fit(rect))
    local scale, x, y = OnMap(rect, north, west, zoom)
    sc:InstantPanAndZoom(scale, x, y, true)
end

-- The cursor in the view: right of and below its middle.
local function CursorOffset()
    local x, y = GetCursorPosition()
    local scale = sc:GetEffectiveScale()
    x, y = x / scale, y / scale
    return x - (sc:GetLeft() + sc:GetWidth() / 2), (sc:GetTop() - sc:GetHeight() / 2) - y, x, y
end

-- Ours to set: a map with a place, out of combat.
local function Usable()
    return not InCombatLockdown() and Rect(map:GetMapID()) ~= nil
end

local function Wheel(delta)
    local rect = Rect(map:GetMapID())
    local north, west, zoom = View(rect)
    local ox, oy = CursorOffset()
    local least = Fit(Rect(rect.top) or rect)
    local goal = (anim and anim.z or zoom) * (delta > 0 and ZOOM_STEP or 1 / ZOOM_STEP)
    goal = math.max(least, math.min(goal, math.max(ZOOM_MAX, zoom)))
    -- The point under the cursor stays under it: right of the middle is further east (less west), below it
    -- further south (less north).
    anim = { x = north - oy / (zoom * rect.k), y = west - ox / zoom, ox = ox, oy = oy, z = goal }
end

local function Animate(elapsed)
    local rect = Rect(map:GetMapID())
    if not rect then anim = nil return end
    local _, _, zoom = View(rect)
    local step = math.min(1, ZOOM_RATE * elapsed)
    local now = zoom * (anim.z / zoom) ^ step
    local done = math.abs(math.log(anim.z / now)) < 0.01
    if done then now = anim.z end
    local held = anim
    Show(held.x + held.oy / (now * rect.k), held.y + held.ox / now, now)
    if done then anim = nil end
end

-- A drag Blizzard's own panning can't follow (the map shown ends there, or
-- is fitted and doesn't pan): the view goes where the drag leads, which moves
-- it a map out. While the map shown can show where the drag leads, the
-- panning is left to Blizzard (on the outermost map always).
local function FollowDrag(rect, button)
    if not (button and button.down) then drag = nil return false end
    local north, west, zoom = View(rect)
    local _, _, cx, cy = CursorOffset()
    if not drag then
        drag = { north = north, west = west, cx = cx, cy = cy }
        return true
    end
    if not rect.over then return true end
    local wantWest = drag.west + (cx - drag.cx) / zoom
    local wantNorth = drag.north - (cy - drag.cy) / (zoom * rect.k)
    if not CanShow(rect, wantNorth, wantWest, zoom) then
        anim = nil
        Show(wantNorth, wantWest, zoom)
    end
    return true
end

-- The view rests: the map under it becomes the smallest one that can show
-- it, else the outermost.
local function Follow(rect)
    local north, west, zoom = View(rect)
    local best = Rect(rect.top)
    if not best then return end
    for _, other in ipairs(Under(rect.top)) do
        if other.wide < best.wide and CanShow(other, north, west, zoom) then best = other end
    end
    if best.id == rect.id then return end
    Switch(best.id)
    local now = Rect(map:GetMapID())
    if now and now.id == best.id then
        local scale, x, y = OnMap(now, north, west, zoom)
        sc:InstantPanAndZoom(scale, x, y, true)
    end
end

-- A click on the world's map, after Blizzard has gone to the continent under
-- the cursor: on to the zone there, fitted. No zone there (the sea): back to
-- the world's map as it was.
local function WorldClick()
    if switching or InCombatLockdown() or not world or rest.host ~= WORLD then return end
    local land = Rect(map:GetMapID())
    if not land or land.over ~= WORLD then return end
    local north, west, zoom = ViewAt(world.rect, rest.scale, rest.x, rest.y)
    local ox, oy = CursorOffset()
    north, west = north - oy / (zoom * world.rect.k), west - ox / zoom
    local x, y = (land.west - west) / land.wide, (land.north - north) / land.high
    local info = x >= 0 and x <= 1 and y >= 0 and y <= 1 and C_Map.GetMapInfoAtPosition
        and C_Map.GetMapInfoAtPosition(land.id, x, y)
    if info and info.mapID and info.mapID ~= land.id then
        Switch(info.mapID)
    else
        local scale, atX, atY = rest.scale, rest.x, rest.y
        Switch(WORLD)
        if map:GetMapID() == WORLD then sc:InstantPanAndZoom(scale, atX, atY, true) end
    end
end

-- Blizzard lights the map under the cursor (a zone on a continent's map, a
-- continent on the world's): not on the world's map, where the continents
-- are one map.
local function Highlight(on)
    if highlight == nil then
        highlight = false
        if map.EnumeratePinsByTemplate then
            for pin in map:EnumeratePinsByTemplate(HIGHLIGHT) do
                if pin.HighlightTexture then highlight = pin.HighlightTexture end
            end
        end
    end
    if highlight then highlight:SetAlpha(on and 1 or 0) end
end

---------------------------------------------------------------------------
-- Tiles and the sea
---------------------------------------------------------------------------
local function Drop(key)
    local tile, tint = active[key], tints[key]
    if tile then
        tile:Hide()
        tile:SetTexture(nil) -- (so it isn't kept in memory)
        active[key] = nil
        spare[#spare + 1] = tile
        shown = shown - 1
    end
    if tint then
        tint:Hide()
        tint:SetTexture(nil)
        tints[key] = nil
        spareTints[#spareTints + 1] = tint
    end
end

local function HideFog()
    for i = #fogs, 1, -1 do
        fogs[i]:Hide()
        spareFogs[#spareFogs + 1] = fogs[i]
        fogs[i] = nil
    end
end

local function HideInside(parts)
    for _, tex in ipairs(parts) do tex:Hide() end
    for _, shades in ipairs(parts.shade) do
        for _, tex in ipairs(shades) do tex:Hide() end
    end
    parts.on = false
end

local function DropAll()
    for key in pairs(active) do Drop(key) end
    for key in pairs(tints) do Drop(key) end
    HideFog()
    for _, parts in pairs(insides) do
        if parts.on then HideInside(parts) end
    end
    placed.host, seen.host = nil, nil
end

-- A texture of a tile's place, drawn to the fraction of a pixel: snapping
-- would leave seams between tiles.
local function NewTexture(level, sub)
    local tex = layer:CreateTexture(nil, level, nil, sub)
    tex:SetSnapToPixelGrid(false)
    tex:SetTexelSnappingBias(0)
    return tex
end

-- The sea over a tile: its part of a page of them (`slot` counts through the
-- pages; each has a pixel more round it, left outside, so the game's
-- smoothing doesn't reach into the next one).
local function SetTint(tint, data, slot)
    local cell = ns.MinimapSea.cell
    local size, page, row = cell[1], cell[2], cell[3]
    local index = slot % (row * row)
    local x, y = (index % row) * size, math.floor(index / row) * size
    tint:SetTexture(MEDIA .. data.pages[math.floor(slot / (row * row)) + 1])
    tint:SetTexCoord((x + 1) / page, (x + size - 1) / page, (y + 1) / page, (y + size - 1) / page)
end

-- A tile's texture at its place on the map `rect`, in the layer's own units.
local function Place(tile, key, rect, width, height)
    local frame = Frame(math.floor(key / AREA))
    local x, y = math.floor(key % AREA / GRID), key % GRID
    local west = frame.w0 + frame.wk * (GRID / 2 - x) * TILE
    local north = frame.n0 + frame.nk * (GRID / 2 - y) * TILE
    tile:ClearAllPoints()
    tile:SetPoint("TOPLEFT", layer, "TOPLEFT", (rect.west - west) / rect.wide * width,
        -(rect.north - north) / rect.high * height)
    tile:SetSize(TILE * frame.wk / rect.wide * width, TILE * frame.nk / rect.high * height)
end

-- A texture over a box of the world (its north-west corner and its size, in the world's yards) on the map `rect`.
local function PlaceBox(tex, rect, width, height, north, west, high, wide)
    tex:ClearAllPoints()
    tex:SetPoint("TOPLEFT", layer, "TOPLEFT", (rect.west - west) / rect.wide * width,
        -(rect.north - north) / rect.high * height)
    tex:SetSize(wide / rect.wide * width, high / rect.high * height)
end

-- The fog: over every zone's explored-area pieces that aren't explored, a dark texture of the piece's shape.
local function PlaceFog(rect, width, height)
    HideFog()
    fogStale = false
    knownStamp = knownStamp + 1
    local data = ns.MapFog
    if not (data and C_Map.GetMapArtID and C_MapExplorationInfo and C_MapExplorationInfo.GetExploredMapTextures) then
        return
    end
    local scale = data.scale
    for _, zone in ipairs(Under(rect.top)) do
        local pieces = data[C_Map.GetMapArtID(zone.id) or 0]
        if pieces then
            local explored = {}
            for _, piece in ipairs(C_MapExplorationInfo.GetExploredMapTextures(zone.id) or {}) do
                explored[piece.offsetX .. ":" .. piece.offsetY] = true
            end
            known[zone.id] = explored
            -- (a mask pixel of the zone's map in yards)
            local across, down = scale / zone.artW * zone.wide, scale / zone.artH * zone.high
            for key, at in pairs(pieces) do
                if not explored[key] then
                    local page = data.pages[at[1]]
                    local tex = table.remove(spareFogs)
                    if not tex then
                        tex = NewTexture("OVERLAY", 3)
                        tex:SetVertexColor(FOG[1], FOG[2], FOG[3], FOG[4])
                    end
                    tex:SetTexture(MEDIA .. page[1])
                    tex:SetTexCoord(at[2] / page[2], (at[2] + at[4]) / page[2], at[3] / page[3],
                        (at[3] + at[5]) / page[3])
                    PlaceBox(tex, rect, width, height, zone.north - at[7] * down, zone.west - at[6] * across,
                        at[5] * down, at[4] * across)
                    tex:Show()
                    fogs[#fogs + 1] = tex
                end
            end
        end
    end
end

-- A place inside: its pictures (each a square about the picture, turned as the place lies; past the picture
-- there is nothing), the lowest floor under the ones above it.
local function BuildInside(place)
    local parts = { shade = {} }
    local list = place[6]
    local count = #list / 7
    local function Picture(i, level, sub)
        local at = (i - 1) * 7
        local tex = inner:CreateTexture(nil, level, nil, sub)
        tex:SetSnapToPixelGrid(false)
        tex:SetTexelSnappingBias(0)
        tex:SetTexture(list[at + 1], "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE", "TRILINEAR")
        tex:SetTexCoord(0, list[at + 6], list[at + 7], 1)
        tex:SetRotation(list[at + 5])
        return tex
    end
    for i = 1, count do
        parts[i] = Picture(i, "ARTWORK", math.min(7, math.floor((i - 1) * 16 / count) - 8))
    end
    for kind in ipairs(INSIDE_SHADE) do
        parts.shade[kind] = {}
        for i = 1, count do
            local tex = Picture(i, "BACKGROUND")
            tex:SetVertexColor(0, 0, 0)
            parts.shade[kind][i] = tex
        end
    end
    return parts
end

-- Caves and cities: those in view that are large enough in it come up over the land.
local function UpdateInside(rect)
    local list = ns.MinimapInside
    if not list then return end
    local width, height = layer:GetSize()
    local north, west, zoom = View(rect)
    if seen.host == rect.id and seen.width == width and seen.height == height and seen.north == north
        and seen.west == west and seen.zoom == zoom then
        return
    end
    if seen.host ~= rect.id or seen.width ~= width or seen.height ~= height then seen.stamp = seen.stamp + 1 end
    seen.host, seen.width, seen.height, seen.north, seen.west, seen.zoom = rect.id, width, height, north, west, zoom
    local halfW, halfH = sc:GetWidth() / 2 / zoom, sc:GetHeight() / 2 / (zoom * rect.k)
    for index, place in ipairs(list) do
        local parts, alpha = insides[index], 0
        local frame = frames[place[1]]
        local drawn = false
        for _, cont in ipairs(rect.conts) do drawn = drawn or cont == place[1] end
        if drawn and frame then
            local top, bottom = frame.n0 + frame.nk * place[4], frame.n0 + frame.nk * place[2]
            local left, right = frame.w0 + frame.wk * place[5], frame.w0 + frame.wk * place[3]
            if bottom < north + halfH and top > north - halfH and right < west + halfW and left > west - halfW then
                alpha = (math.max(top - bottom, left - right) * zoom - INSIDE_FROM) / (INSIDE_FULL - INSIDE_FROM)
                alpha = math.max(0, math.min(1, alpha, (zoom - INSIDE_NEAR) / (INSIDE_NEAREST - INSIDE_NEAR)))
            end
            if alpha > 0 then
                if not parts then
                    parts = BuildInside(place)
                    insides[index] = parts
                end
                if parts.stamp ~= seen.stamp then
                    parts.stamp = seen.stamp
                    for i, tex in ipairs(parts) do
                        local at = (i - 1) * 7
                        local high, wide = place[6][at + 4] * frame.nk, place[6][at + 4] * frame.wk
                        local middleN = frame.n0 + frame.nk * place[6][at + 2]
                        local middleW = frame.w0 + frame.wk * place[6][at + 3]
                        PlaceBox(tex, rect, width, height, middleN + high / 2, middleW + wide / 2, high, wide)
                        for kind, shade in ipairs(INSIDE_SHADE) do
                            PlaceBox(parts.shade[kind][i], rect, width, height, middleN + high / 2 + shade[1],
                                middleW + wide / 2 + shade[1], high + 2 * shade[1], wide + 2 * shade[1])
                        end
                    end
                end
                for _, tex in ipairs(parts) do
                    tex:SetAlpha(alpha)
                    tex:Show()
                end
                for kind, shade in ipairs(INSIDE_SHADE) do
                    for _, tex in ipairs(parts.shade[kind]) do
                        tex:SetAlpha(alpha * shade[2])
                        tex:Show()
                    end
                end
                parts.on = true
            end
        end
        if alpha == 0 and parts and parts.on then HideInside(parts) end
    end
end

local function UpdateTiles(rect)
    local width, height = layer:GetSize()
    if width <= 0 or height <= 0 then return end
    local north, west, zoom = View(rect)
    local halfW, halfH = sc:GetWidth() / 2 / zoom, sc:GetHeight() / 2 / (zoom * rect.k)
    local moved = placed.host ~= rect.id or placed.width ~= width or placed.height ~= height
    -- Each continent's tiles in view.
    local same = not moved and not placed.more and not fogStale
    for _, range in pairs(ranges) do range.on = false end
    for _, cont in ipairs(rect.conts) do
        local frame, range = Frame(cont), ranges[cont]
        if not range then
            range = {}
            ranges[cont] = range
        end
        local x0 = math.max(0, math.floor(GRID / 2 - (west + halfW - frame.w0) / frame.wk / TILE))
        local x1 = math.min(GRID - 1, math.floor(GRID / 2 - (west - halfW - frame.w0) / frame.wk / TILE))
        local y0 = math.max(0, math.floor(GRID / 2 - (north + halfH - frame.n0) / frame.nk / TILE))
        local y1 = math.min(GRID - 1, math.floor(GRID / 2 - (north - halfH - frame.n0) / frame.nk / TILE))
        if range.x0 ~= x0 or range.x1 ~= x1 or range.y0 ~= y0 or range.y1 ~= y1 then same = false end
        range.x0, range.x1, range.y0, range.y1, range.on = x0, x1, y0, y1, true
    end
    if same then return end
    if moved then
        -- (another map under the view: the same tiles, at their place on it)
        for key, tile in pairs(active) do Place(tile, key, rect, width, height) end
        for key, tint in pairs(tints) do Place(tint, key, rect, width, height) end
        Highlight(rect.id ~= WORLD)
    end
    if moved or fogStale then PlaceFog(rect, width, height) end
    for _, set in ipairs({ active, tints }) do
        for key in pairs(set) do
            local range = ranges[math.floor(key / AREA)]
            local x, y = math.floor(key % AREA / GRID), key % GRID
            if not (range and range.on) or x < range.x0 or x > range.x1 or y < range.y0 or y > range.y1 then
                Drop(key)
            end
        end
    end
    local left = LOAD_A_FRAME
    placed.more = false
    for _, cont in ipairs(rect.conts) do
        local list, range = ns.MinimapTiles[cont], ranges[cont]
        local sea = ns.MinimapSea and ns.MinimapSea[cont]
        for x = range.x0, range.x1 do
            for y = range.y0, range.y1 do
                local id, slot = list[x * GRID + y], sea and sea.cells[x * GRID + y]
                if sea and sea.hidden[x * GRID + y] then id = nil end -- (open sea: the map's own colour)
                local key = cont * AREA + x * GRID + y
                if (id and not active[key]) or (slot and not tints[key]) then
                    if left <= 0 then placed.more = true break end
                    left = left - 1
                    -- (the isle lies over what the continents' tiles show at its place: open sea)
                    local over = ns.MapIsle and cont == ns.MapIsle.world and 1 or 0
                    if id and not active[key] then
                        local tile = table.remove(spare) or NewTexture("ARTWORK")
                        tile:SetDrawLayer("ARTWORK", over)
                        tile:SetTexture(id)
                        Place(tile, key, rect, width, height)
                        tile:Show()
                        active[key] = tile
                        shown = shown + 1
                    end
                    if slot and not tints[key] then
                        local tint = table.remove(spareTints) or NewTexture("OVERLAY")
                        tint:SetDrawLayer("OVERLAY", over)
                        SetTint(tint, sea, slot)
                        Place(tint, key, rect, width, height)
                        tint:Show()
                        tints[key] = tint
                    end
                end
            end
            if placed.more then break end
        end
        if placed.more then break end
    end
    placed.host, placed.width, placed.height = rect.id, width, height
end

---------------------------------------------------------------------------
-- Names
---------------------------------------------------------------------------
-- The names under an outermost map, those that stay when two would touch first: { kind, text, north, west
-- (where its middle goes), wide (what it names, in yards), and an area's zone and key (its piece) }.
local function Names(top)
    local list = nameLists[top]
    if list then return list end
    list = {}
    local data, maps = ns.MapFog, {}
    for _, zone in ipairs(Under(top)) do
        local info = C_Map.GetMapInfo(zone.id)
        local pieces = data and C_Map.GetMapArtID and data[C_Map.GetMapArtID(zone.id) or 0]
        local north, west = zone.north - zone.high / 2, zone.west - zone.wide / 2
        if pieces then
            -- (a mask pixel of the zone's map in yards)
            local across, down = data.scale / zone.artW * zone.wide, data.scale / zone.artH * zone.high
            local sumAcross, sumDown, sum, best = 0, 0, 0, {}
            for key, at in pairs(pieces) do
                local size = at[10]
                if size then
                    sumAcross, sumDown, sum = sumAcross + at[8] * size, sumDown + at[9] * size, sum + size
                    local name
                    for i = 11, #at do name = name or (C_Map.GetAreaInfo and C_Map.GetAreaInfo(at[i])) end
                    -- (an area in several pieces: its name on the largest)
                    if name and name ~= "" and not (best[name] and best[name].size >= size) then
                        best[name] = { kind = "area", text = name, size = size, zone = zone.id, key = key,
                            north = zone.north - at[9] * down, west = zone.west - at[8] * across,
                            wide = math.sqrt(size) * across }
                    end
                end
            end
            for _, name in pairs(best) do list[#list + 1] = name end
            -- (a zone's name over the middle of its land, which isn't the middle of its map)
            if sum > 0 then north, west = zone.north - sumDown / sum * down, zone.west - sumAcross / sum * across end
        end
        if info and info.name and info.name ~= "" then
            maps[info.name] = true
            local name = { kind = info.mapType == Enum.UIMapType.Continent and "land" or "zone",
                text = info.name, north = north, west = west, wide = zone.wide }
            -- (its levels: the game's, or where it gives none, those of the zone's areas)
            local low, high
            if C_Map.GetMapLevels then low, high = C_Map.GetMapLevels(zone.id) end
            if not (type(low) == "number" and type(high) == "number" and low > 0 and high > 0) then
                local range = data and data.levels and C_Map.GetMapArtID
                    and data.levels[C_Map.GetMapArtID(zone.id) or 0]
                low, high = range and range[1], range and range[2]
            end
            if name.kind == "zone" and low and high then
                name.low, name.high = low, high
                name.levels = low == high and tostring(high) or (low .. "-" .. high)
            end
            list[#list + 1] = name
        end
    end
    -- (an area named as a map is, a city: the map's name does)
    for i = #list, 1, -1 do
        if list[i].kind == "area" and maps[list[i].text] then table.remove(list, i) end
    end
    table.sort(list, function(a, b)
        local rankA, rankB = NAMES[a.kind].rank, NAMES[b.kind].rank
        if rankA ~= rankB then return rankA < rankB end
        if a.wide ~= b.wide then return a.wide > b.wide end
        return a.text < b.text
    end)
    nameLists[top] = list
    return list
end

local function Styled(fs, kind)
    if fs.kind == kind then return fs end
    local style = NAMES[kind]
    fs.kind = kind
    fs:SetFont(nameFont, style.size, "OUTLINE")
    fs:SetTextColor(style.color[1], style.color[2], style.color[3])
    return fs
end

local function NewName()
    local fs = names:CreateFontString(nil, "OVERLAY")
    fs:SetShadowColor(0, 0, 0, 0.9)
    fs:SetShadowOffset(1, -1)
    return fs
end

-- A text's width in a kind of name's font.
local function Width(kind, text)
    local ruler = rulers[kind]
    if not ruler then
        ruler = Styled(NewName(), kind)
        ruler:Hide()
        rulers[kind] = ruler
    end
    ruler:SetText(text)
    return ruler:GetStringWidth()
end

-- A zone's levels in the colour Blizzard's label gives them: by how they stand to yours.
local function LevelColor(low, high)
    local mine = UnitLevel("player") or 1
    local color
    if mine < low then
        color = GetQuestDifficultyColor and GetQuestDifficultyColor(low)
    elseif mine > high then
        color = GetQuestDifficultyColor and GetQuestDifficultyColor(math.max(1, high - 2))
    else
        color = QuestDifficultyColors and QuestDifficultyColors.difficult
    end
    if not color then return 1, 0.82, 0 end
    return color.r, color.g, color.b
end

-- The names in view: each at its place, as strong as its size in the view makes it, unless one that goes
-- first is in its way.
local function UpdateNames(rect)
    local north, west, zoom = View(rect)
    local halfW, halfH = sc:GetWidth() / 2, sc:GetHeight() / 2
    if named.top == rect.top and named.north == north and named.west == west and named.zoom == zoom
        and named.k == rect.k and named.halfW == halfW and named.halfH == halfH and named.known == knownStamp then
        return
    end
    named.top, named.north, named.west, named.zoom, named.k = rect.top, north, west, zoom, rect.k
    named.halfW, named.halfH, named.known = halfW, halfH, knownStamp
    named.pass = named.pass + 1
    local count = 0
    for _, name in ipairs(Names(rect.top)) do
        local style = NAMES[name.kind]
        local size = name.wide * zoom / (2 * halfH)
        local alpha = math.min(1, (size - style.from) / (style.full - style.from))
        if style.gone then alpha = math.min(alpha, (style.gone - size) / (style.gone - style.till)) end
        -- (right of the view's middle, and below it)
        local x, y = (west - name.west) * zoom, (north - name.north) * zoom * rect.k
        if alpha > 0 and math.abs(y) < halfH and math.abs(x) < halfW then
            if not name.half then
                name.half = Width(name.kind, name.text) / 2 + NAME_GAP
                if name.levels then
                    name.half = math.max(name.half, Width("levels", name.levels) / 2 + NAME_GAP)
                end
            end
            -- (with its levels under it a name is that much taller, and its middle half of that lower)
            local below = name.levels and NAMES.levels.size + 1 or 0
            local half, tall, middle = name.half, (style.size + below) / 2 + NAME_GAP, y + below / 2
            local free = true
            for i = 1, count do
                local box = boxes[i]
                if math.abs(x - box[1]) < half + box[3] and math.abs(middle - box[2]) < tall + box[4] then
                    free = false
                    break
                end
            end
            if free then
                count = count + 1
                local box = boxes[count]
                if not box then
                    box = {}
                    boxes[count] = box
                end
                box[1], box[2], box[3], box[4] = x, middle, half, tall
                local fs = name.fs
                if not fs then
                    fs = Styled(table.remove(spareNames) or NewName(), name.kind)
                    fs:SetText(name.text)
                    fs:Show()
                    name.fs = fs
                    namesUp[#namesUp + 1] = name
                    if name.levels then
                        local sub = Styled(table.remove(spareNames) or NewName(), "levels")
                        sub:SetText(name.levels)
                        sub:SetTextColor(LevelColor(name.low, name.high))
                        sub:Show()
                        name.sub = sub
                    end
                end
                local clear = name.key and known[name.zone]
                if clear and not clear[name.key] then alpha = alpha * NAME_DIM end
                fs:SetPoint("CENTER", names, "CENTER", x, -y)
                fs:SetAlpha(alpha)
                if name.sub then
                    name.sub:SetPoint("CENTER", names, "CENTER", x, -(y + (style.size + NAMES.levels.size) / 2 + 1))
                    name.sub:SetAlpha(alpha)
                end
                name.pass = named.pass
            end
        end
    end
    for i = #namesUp, 1, -1 do
        local name = namesUp[i]
        if name.pass ~= named.pass then
            name.fs:Hide()
            spareNames[#spareNames + 1] = name.fs
            name.fs = nil
            if name.sub then
                name.sub:Hide()
                spareNames[#spareNames + 1] = name.sub
                name.sub = nil
            end
            namesUp[i] = namesUp[#namesUp]
            namesUp[#namesUp] = nil
        end
    end
end

---------------------------------------------------------------------------
-- The controller
---------------------------------------------------------------------------
local PAD_PAN = 0.9     -- of the view's width a second, the stick all the way over
local PAD_ZOOM = 2.5    -- times closer (or further) a second, a trigger held
local PAD_DEAD = 0.25   -- a stick this little off its middle is at rest
local PAD_HOME = 0.12   -- the zoom "to you" closes in to at least (about a zone's)
local PAD_STICKS = { Right = true, Camera = true, Look = true }
local PAD_HINT = "Right stick: move    Triggers: zoom    A: pin    Y: you    B: close"
local pad               -- the frame that takes the controller, and what is held: x, y, closer, further

-- A pin at the view's middle, on the map shown or the first map under that point that takes one; yours
-- away, when you have one.
local function PadPin()
    if not (C_Map.SetUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates) then return end
    if C_Map.HasUserWaypoint and C_Map.HasUserWaypoint() and C_Map.ClearUserWaypoint then
        C_Map.ClearUserWaypoint()
        return
    end
    local mapID, x, y = map:GetMapID(), sc:GetCurrentScrollX(), sc:GetCurrentScrollY()
    for _ = 1, 4 do
        if not C_Map.CanSetUserWaypointOnMap or C_Map.CanSetUserWaypointOnMap(mapID) then
            C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(mapID, x, y))
            if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
                pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true)
            end
            return
        end
        -- (the map under that point, and the point on it)
        local under = C_Map.GetMapInfoAtPosition(mapID, x, y)
        if not (under and under.mapID and under.mapID ~= mapID and C_Map.GetMapPosFromWorldPos) then return end
        local cont, spot = C_Map.GetWorldPosFromMapPos(mapID, CreateVector2D(x, y))
        local _, at = C_Map.GetMapPosFromWorldPos(cont, spot, under.mapID)
        if not at then return end
        mapID = under.mapID
        x, y = at:GetXY()
    end
end

-- The view to where you are, no further out than a zone shows.
local function PadHome()
    local rect = Rect(map:GetMapID())
    local mine = rect and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local at = mine and C_Map.GetPlayerMapPosition and C_Map.GetPlayerMapPosition(mine, "player")
    if not at then return end
    local cont, spot = C_Map.GetWorldPosFromMapPos(mine, at)
    local frame = spot and frames[cont]
    if not frame then return end
    local okay = false
    for _, drawn in ipairs(rect.conts) do okay = okay or drawn == cont end
    if not okay then return end
    local x, y = spot:GetXY()
    local _, _, zoom = View(rect)
    anim = nil
    Show(frame.n0 + frame.nk * x, frame.w0 + frame.wk * y, math.max(zoom, PAD_HOME))
end

local PAD_DOWN = {
    PADRTRIGGER = function() pad.closer = true end,
    PADLTRIGGER = function() pad.further = true end,
    PAD1 = PadPin,
    PAD4 = PadHome,
    PAD2 = function() if HideUIPanel then HideUIPanel(map) end end,
}
local PAD_UP = {
    PADRTRIGGER = function() pad.closer = false end,
    PADLTRIGGER = function() pad.further = false end,
}

local function PadBuild()
    local frame = CreateFrame("Frame", nil, names)
    frame:SetAllPoints(names)
    frame:SetFrameLevel(names:GetFrameLevel() + 1)
    pad = { frame = frame, x = 0, y = 0 }
    -- (a client without the controller's scripts: no controller view)
    if not (frame.EnableGamePadStick and frame.EnableGamePadButton and frame.SetPropagateKeyboardInput) then
        pad.none = true
        frame:Hide()
        return
    end
    frame:EnableGamePadStick(true)
    frame:EnableGamePadButton(true)
    frame:SetScript("OnGamePadStick", function(_, stick, x, y)
        if PAD_STICKS[stick] then pad.x, pad.y = x or 0, y or 0 end
    end)
    frame:SetScript("OnGamePadButtonDown", function(self, button)
        local mine = PAD_DOWN[button]
        if InCombatLockdown() then return end
        self:SetPropagateKeyboardInput(not mine)
        if mine then ns.safecall(mine) end
    end)
    frame:SetScript("OnGamePadButtonUp", function(_, button)
        if PAD_UP[button] then PAD_UP[button]() end
    end)
    -- The view's middle, which the buttons act on: a dot with a dark rim.
    for _, look in ipairs({ { 9, 0, 0, 0, 0.9 }, { 5, 1, 0.82, 0, 1 } }) do
        local dot = frame:CreateTexture(nil, "OVERLAY", nil, look[1] == 5 and 2 or 1)
        dot:SetSize(look[1], look[1])
        dot:SetPoint("CENTER")
        dot:SetColorTexture(look[2], look[3], look[4], look[5])
        if frame.CreateMaskTexture then
            local mask = frame:CreateMaskTexture()
            mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIONAL",
                "CLAMPTOBLACKADDITIONAL")
            mask:SetAllPoints(dot)
            dot:AddMaskTexture(mask)
        end
    end
    local hint = frame:CreateFontString(nil, "OVERLAY")
    hint:SetFont(nameFont, 11, "OUTLINE")
    hint:SetTextColor(0.9, 0.9, 0.9)
    hint:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 8, 6)
    hint:SetText(PAD_HINT)
    frame:Hide()
end

local function PadOff()
    if pad and pad.on then
        pad.on = false
        pad.x, pad.y, pad.closer, pad.further = 0, 0, false, false
        pad.frame:Hide()
    end
end

-- Each frame the map is up out of combat: the frame that takes the controller up or down with the
-- controller being what you play with, and the view moved by what is held. True while it moves.
local function PadSteer(rect, elapsed)
    if not pad then PadBuild() end
    if pad.none or not (ns.PadActive and ns.PadActive()) then
        PadOff()
        return false
    end
    if not pad.on then
        pad.on = true
        pad.frame:Show()
    end
    local dx = math.abs(pad.x) > PAD_DEAD and pad.x or 0
    local dy = math.abs(pad.y) > PAD_DEAD and pad.y or 0
    local dz = (pad.closer and 1 or 0) - (pad.further and 1 or 0)
    if dx == 0 and dy == 0 and dz == 0 then return false end
    local north, west, zoom = View(rect)
    local top = Rect(rect.top) or rect
    -- (right is east: less west; up is north. Not past the outermost map's edges.)
    local step = PAD_PAN * sc:GetWidth() / zoom * elapsed
    west = math.max(top.east, math.min(top.west, west - dx * step))
    north = math.max(top.south, math.min(top.north, north + dy * step / rect.k))
    if dz ~= 0 then
        zoom = math.max(Fit(top), math.min(zoom * PAD_ZOOM ^ (dz * elapsed), math.max(ZOOM_MAX, zoom)))
    end
    Show(north, west, zoom)
    return true
end

---------------------------------------------------------------------------
-- For what else is drawn over the view (Modules/MapMarks.lua)
---------------------------------------------------------------------------
-- ns.WatchTerrainMap(fn): fn(view) each frame the map is up on a map with tiles, after the names are placed;
-- fn(nil) once when it no longer is. The view (one table, kept): `parent`, a frame over the view and cut off
-- at its edge, whose middle is the view's; `zoom`, px a yard; `halfW`, `halfH`, px; `top`, the outermost map;
-- `stamp`, which counts up when any of that changed; and At(continent, x, y): a place in the world (the
-- continent's own yards, x north and y west) as px right of and above the view's middle, or nil for a
-- continent that isn't on this map.
local watchers, told = {}, false
local watched = { stamp = 0 }
local lands = {}        -- continent -> its yards in the world's, for those on the map shown

function watched.At(cont, x, y)
    local frame = lands[cont]
    if not frame then return nil end
    return (watched.west - (frame.w0 + frame.wk * y)) * watched.zoom,
        -(watched.north - (frame.n0 + frame.nk * x)) * watched.zoom * watched.k
end

function ns.WatchTerrainMap(fn)
    watchers[#watchers + 1] = fn
end

local function Tell(rect)
    if #watchers == 0 then return end
    if not rect then
        if told then
            told = false
            for _, fn in ipairs(watchers) do ns.safecall(fn, nil) end
        end
        return
    end
    local north, west, zoom = View(rect)
    local halfW, halfH = sc:GetWidth() / 2, sc:GetHeight() / 2
    local v = watched
    if v.top ~= rect.top or v.north ~= north or v.west ~= west or v.zoom ~= zoom or v.k ~= rect.k
        or v.halfW ~= halfW or v.halfH ~= halfH then
        if v.top ~= rect.top then
            for cont in pairs(lands) do lands[cont] = nil end
            for _, cont in ipairs(rect.conts) do lands[cont] = Frame(cont) end
        end
        v.top, v.north, v.west, v.zoom, v.k, v.halfW, v.halfH = rect.top, north, west, zoom, rect.k, halfW, halfH
        v.stamp = v.stamp + 1
    end
    v.parent = names
    told = true
    for _, fn in ipairs(watchers) do ns.safecall(fn, v) end
end

---------------------------------------------------------------------------
-- Each frame the map is open
---------------------------------------------------------------------------
local function Update(elapsed)
    local rect = Rect(map:GetMapID())
    if not rect then
        if shown > 0 or placed.host then
            DropAll()
            Highlight(true)
        end
        sea:Hide()
        names:Hide()
        Tell(nil)
        PadOff()
        anim, drag = nil, nil
        return
    end
    sea:Show()
    names:Show()
    if not InCombatLockdown() then
        local button = sc.mouseButtonInfo and sc.mouseButtonInfo.LeftButton
        local dragging = FollowDrag(rect, button)
        -- (the controller steers as a drag does)
        dragging = PadSteer(rect, elapsed) or dragging
        if anim and not dragging then Animate(elapsed) elseif dragging then anim = nil end
        rect = Rect(map:GetMapID())
        if not rect then return end
        -- The view at rest for a while: the map under it follows, once.
        local scale, x, y = sc:GetCanvasScale(), sc:GetCurrentScrollX(), sc:GetCurrentScrollY()
        if anim or dragging or rest.host ~= rect.id or rest.scale ~= scale or rest.x ~= x or rest.y ~= y then
            rest.host, rest.scale, rest.x, rest.y = rect.id, scale, x, y
            rest.since, rest.done = GetTime(), false
        elseif not rest.done and GetTime() - rest.since >= SETTLE then
            rest.done = true
            Follow(rect)
            rect = Rect(map:GetMapID())
            if not rect then return end
        end
    else
        PadOff()
    end
    UpdateTiles(rect)
    UpdateInside(rect)
    UpdateNames(rect)
end

local function Build()
    map, sc = WorldMapFrame, WorldMapFrame.ScrollContainer
    local canvas = map:GetCanvas()
    layer = CreateFrame("Frame", nil, canvas)
    layer:SetAllPoints(canvas)
    local levels = map.GetPinFrameLevelsManager and map:GetPinFrameLevelsManager()
    local level = levels and levels.GetFrameLevelStart and levels:GetFrameLevelStart(LEVEL_TYPE)
    layer:SetFrameLevel(type(level) == "number" and level + 1 or LEVEL_FALLBACK)
    layer:EnableMouse(false)
    inner = CreateFrame("Frame", nil, layer)
    inner:SetAllPoints(layer)
    inner:SetFrameLevel(layer:GetFrameLevel() + 1)
    inner:EnableMouse(false)
    -- The names: over the view, so the canvas's zoom doesn't size them; cut off at its edge.
    names = CreateFrame("Frame", nil, sc)
    names:SetAllPoints(sc)
    names:SetFrameLevel(inner:GetFrameLevel() + 1)
    names:SetClipsChildren(true)
    names:EnableMouse(false)
    names:Hide()
    nameFont = GameFontNormal:GetFont()
    -- (after Blizzard's own panning this frame, whichever of the two runs first)
    sc:HookScript("OnUpdate", function()
        local rect = names:IsShown() and Rect(map:GetMapID())
        if rect then
            ns.safecall(UpdateNames, rect)
            ns.safecall(Tell, rect)
        end
    end)
    -- (what is explored can change while the map is closed)
    layer:SetScript("OnShow", function() fogStale = true end)
    layer:SetScript("OnHide", function() ns.safecall(Tell, nil) end)
    ns:On("MAP_EXPLORATION_UPDATED", function() fogStale = true end)
    -- The sea: over all of the view (the painted map under it is out of sight).
    sea = layer:CreateTexture(nil, "BACKGROUND")
    sea:SetAllPoints(sc)
    local deep = ns.MinimapSea and ns.MinimapSea.deep or SEA
    sea:SetColorTexture(deep[1], deep[2], deep[3])
    sea:Hide()
    layer:SetScript("OnUpdate", function(_, elapsed) ns.safecall(Update, elapsed) end)
    -- A map change that isn't ours (a click, the zone menus, the map opening): Blizzard's fitted view stands.
    hooksecurefunc(map, "OnMapChanged", function()
        if not switching then anim, drag = nil, nil end
    end)
    hooksecurefunc(map, "NavigateToCursor", function() ns.safecall(WorldClick) end)
    -- The wheel: ours on a map with a place, out of combat; Blizzard's otherwise.
    origWheel = sc:GetScript("OnMouseWheel")
    sc:SetScript("OnMouseWheel", function(self, delta)
        if Usable() then
            ns.safecall(Wheel, delta)
        elseif origWheel then
            origWheel(self, delta)
        end
    end)
end

function M:OnSlash()
    if not layer then ns:Print("Terrain Map: the world map isn't there yet") return end
    local mapID = map:GetMapID()
    local info = mapID and C_Map.GetMapInfo(mapID)
    local rect = Rect(mapID)
    ns:Print(("Terrain Map: map %s (%s, type %s), %d tiles up%s"):format(tostring(mapID), info and info.name or "?",
        info and tostring(info.mapType) or "?", shown, rect and "" or ": not a map with tiles"))
    local inside = 0
    for _, parts in pairs(insides) do inside = inside + (parts.on and 1 or 0) end
    ns:Print(("  fog over %d explored-area pieces; %d caves or cities up; %d names written")
        :format(#fogs, inside, #namesUp))
    ns:Print("  the world: " .. (World() and "" or "none, each continent by itself: ") .. tostring(worldNote))
    if not rect then return end
    local north, west, zoom = View(rect)
    ns:Print(("  continent %s (outermost map %d): north %.0f, west %.0f, south %.0f, east %.0f; art %d x %d, k %.3f")
        :format(tostring(rect.cont or "-"), rect.top, rect.north, rect.west, rect.south, rect.east, rect.artW,
        rect.artH, rect.k))
    ns:Print(("  view: north %.0f, west %.0f, zoom %.4f (this map fits at %.4f, the outermost at %.4f); "
        .. "view %.0f x %.0f, canvas scale %.3f, level %d"):format(north, west, zoom, Fit(rect),
        Fit(Rect(rect.top) or rect), sc:GetWidth(), sc:GetHeight(), sc:GetCanvasScale(), layer:GetFrameLevel()))
end

function M:OnEnable()
    if not (ns.MinimapTiles and C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return end
    local function Ready()
        return WorldMapFrame and WorldMapFrame.GetCanvas and WorldMapFrame.ScrollContainer
            and WorldMapFrame.ScrollContainer.InstantPanAndZoom
    end
    if Ready() then
        Build()
    else
        -- (the world map comes with the game's interface; in case it's loaded later)
        ns:On("ADDON_LOADED", function(_, name)
            if name == "Blizzard_WorldMap" and not layer and Ready() then Build() end
        end)
    end
end
