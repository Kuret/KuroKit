"""Runs KuroKit's TerrainMap.lua against a small pretend world map (Blizzard's
view rules as read from MapCanvas_ScrollContainerMixin.lua) and checks the
view math: tile placement, wheel zoom about the cursor, leaving a zone,
the map under the view following, a drag past a zone's edge, and both
continents on the world's map.

    terrain_test.py <TerrainMap.lua> [points | rect | none]

How the pretend game places a continent on the world's map: `points` (by
GetMapPosFromWorldPos; GetMapRectOnMap cut off at the map's edge), `rect`
(only GetMapRectOnMap, whole), `none` (neither soundly: no world)."""
import os
import sys

import lupa

MODE = sys.argv[2] if len(sys.argv) > 2 else "points"
lua = lupa.LuaRuntime(unpack_returned_tuples=True)
src = open(sys.argv[1], encoding="utf-8").read()
data = open(os.path.join(os.path.dirname(sys.argv[1]), "..", "Data", "MinimapTiles.lua"), encoding="utf-8").read()
sea = open(os.path.join(os.path.dirname(sys.argv[1]), "..", "Data", "MinimapSea.lua"), encoding="utf-8").read()
fog = open(os.path.join(os.path.dirname(sys.argv[1]), "..", "Data", "MapFog.lua"), encoding="utf-8").read()
inside = open(os.path.join(os.path.dirname(sys.argv[1]), "..", "Data", "MinimapInside.lua"), encoding="utf-8").read()
isle = open(os.path.join(os.path.dirname(sys.argv[1]), "..", "Data", "MapIsle.lua"), encoding="utf-8").read()

HARNESS = r"""
local src, MODE, data, sea, fog, inside, isle = ...
local MAPS = {
    [947]  = { name = "Azeroth", mapType = 1, parentMapID = 0 },
    [1415] = { name = "Eastern Kingdoms", mapType = 2, parentMapID = 947, cont = 0,
               north = 11176.34, west = 18171.97, south = -15973.34, east = -22569.21 },
    [1414] = { name = "Kalimdor", mapType = 2, parentMapID = 947, cont = 1,
               north = 12799.9, west = 17066.6, south = -11733.3, east = -19733.21 },
    [1429] = { name = "Elwynn Forest", mapType = 3, parentMapID = 1415, cont = 0,
               north = -7939.58, west = 1535.42, south = -10254.17, east = -1935.42 },
    [1453] = { name = "Stormwind City", mapType = 3, parentMapID = 1429, cont = 0,
               north = -7939.58 + 0, west = 1722.92, south = -9154.17 + 0, east = -14.58 },
    [1433] = { name = "Redridge", mapType = 3, parentMapID = 1415, cont = 0,
               north = -8575.0, west = -1570.83, south = -10022.92, east = -3741.67 },
    [1411] = { name = "Durotar", mapType = 3, parentMapID = 1414, cont = 1,
               north = 1808.33, west = -1962.5, south = -1716.67, east = -7250.0 },
    -- (a world of its own, its map straight under the world's, with no place on it)
    [2521] = { name = "Zephras Isle", mapType = 3, parentMapID = 947, cont = 2991,
               north = 4956.2, west = 4231.2, south = 1247.9, east = -1331.2 },
}
-- The world's map in each continent's yards: width, height, left, top.
local WORLD = { [0] = { 44688.53, 29795.11, 32601.04, 9894.93 }, [1] = { 44878.66, 29916.10, 8723.96, 14824.53 } }
Enum = { UIMapType = { Cosmic = 0, World = 1, Continent = 2, Zone = 3, Dungeon = 4 } }
local function vec(x, y) return { x = x, y = y, GetXY = function(self) return self.x, self.y end } end
CreateVector2D = vec
local function Clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end
local function OnWorld(cont, north, west)
    local w = WORLD[cont]
    return (w[3] - west) / w[1], (w[4] - north) / w[2]
end
local function Descends(id, top)
    local at = MAPS[id]
    while at do
        if at.parentMapID == top then return true end
        at = MAPS[at.parentMapID]
    end
    return false
end
C_Map = {
    GetMapInfo = function(id) local m = MAPS[id] if m then m.mapID = id end return m end,
    GetWorldPosFromMapPos = function(id, p)
        local m = MAPS[id]
        if not (m and m.north) then return nil end
        return m.cont, vec(m.north - p.y * (m.north - m.south), m.west - p.x * (m.west - m.east))
    end,
    -- (the child map whose rectangle holds the point; the smallest of them)
    GetMapInfoAtPosition = function(id, x, y)
        local best
        for child, m in pairs(MAPS) do
            if m.parentMapID == id and m.north and (id ~= 947 or WORLD[m.cont]) then
                local l, t, r, b
                if id == 947 then
                    l, t = OnWorld(m.cont, m.north, m.west)
                    r, b = OnWorld(m.cont, m.south, m.east)
                else
                    local p = MAPS[id]
                    l, r = (p.west - m.west) / (p.west - p.east), (p.west - m.east) / (p.west - p.east)
                    t, b = (p.north - m.north) / (p.north - p.south), (p.north - m.south) / (p.north - p.south)
                end
                if x >= l and x <= r and y >= t and y <= b and (not best or m.west - m.east < best.west - best.east) then
                    best = m
                    best.mapID = child
                end
            end
        end
        return best
    end,
    GetMapArtLayers = function() return { { layerWidth = 1002, layerHeight = 668 } } end,
    GetMapChildrenInfo = function(top, mapType)
        local out = {}
        for id, m in pairs(MAPS) do
            if m.mapType == mapType and Descends(id, top) then out[#out + 1] = { mapID = id } end
        end
        return out
    end,
    -- (a point off the world's map: nothing)
    GetMapPosFromWorldPos = MODE == "points" and function(cont, p, id)
        if id ~= 947 then
            -- (a point on a map of its own continent)
            local m = MAPS[id]
            if not (m and m.cont == cont) then return nil end
            return id, vec((m.west - p.y) / (m.west - m.east), (m.north - p.x) / (m.north - m.south))
        end
        local u, v = OnWorld(cont, p.x, p.y)
        if u < 0 or u > 1 or v < 0 or v > 1 then return nil end
        return id, vec(u, v)
    end or nil,
    -- (cut off at the world's edge unless MODE is "rect")
    GetMapRectOnMap = function(id, top)
        assert(top == 947)
        local m = MAPS[id]
        local l, t = OnWorld(m.cont, m.north, m.west)
        local r, b = OnWorld(m.cont, m.south, m.east)
        if MODE ~= "rect" then l, r, t, b = Clamp(l, 0, 1), Clamp(r, 0, 1), Clamp(t, 0, 1), Clamp(b, 0, 1) end
        return l, r, t, b
    end,
}
local now, combat, cursorX, cursorY = 0, false, 500, 330
local padOn, closed, pin = false, 0, nil
function HideUIPanel() closed = closed + 1 end
UiMapPoint = { CreateFromCoordinates = function(id, x, y) return { id = id, x = x, y = y } end }
GetTime = function() return now end
InCombatLockdown = function() return combat end
GetCursorPosition = function() return cursorX, cursorY end
geterrorhandler = function() return function(e) error(e, 0) end end
function hooksecurefunc(t, name, fn)
    local orig = t[name]
    t[name] = function(...) local r = orig(...) fn(...) return r end
end

-- Blizzard's scroll container, as far as the module uses it.
local sc = { w = 1000, h = 660, scripts = {}, mouseButtonInfo = { LeftButton = { down = false } } }
function sc:GetWidth() return self.w end
function sc:GetHeight() return self.h end
function sc:GetEffectiveScale() return 1 end
function sc:GetLeft() return 0 end
function sc:GetTop() return self.h end
function sc:GetCanvasScale() return self.currentScale or 1 end
function sc:GetCurrentScrollX() return self.currentScrollX end
function sc:GetCurrentScrollY() return self.currentScrollY end
function sc:GetScript(n) return self.scripts[n] end
function sc:SetScript(n, f) self.scripts[n] = f end
function sc:InstantPanAndZoom(scale, x, y)
    self.currentScale = scale
    local xo = math.min((self.w * .5 / scale) / 1002, .5)
    local yo = math.min((self.h * .5 / scale) / 668, .5)
    self.currentScrollX, self.currentScrollY = Clamp(x, xo, 1 - xo), Clamp(y, yo, 1 - yo)
end
sc.scripts.OnMouseWheel = function() error("Blizzard's wheel ran") end
function sc:HookScript(name, f) self.hooks = self.hooks or {} self.hooks[name] = f end

local textures = {}
local function Texture()
    local t = { shown = false }
    function t:SetSnapToPixelGrid() end
    function t:SetWidth(w) self.w = w end
    function t:SetShown(on) self.shown = on and true or false end
    function t:SetTexelSnappingBias() end
    function t:SetDrawLayer(_, sub) self.sub = sub end
    function t:SetAllPoints() end
    function t:SetColorTexture() end
    function t:SetTexture(id)
        self.id = type(id) == "number" and id or nil
        self.file = type(id) == "string" and id or nil
    end
    function t:SetBlendMode(mode) self.blend = mode end
    function t:SetTexCoord(l, r, u, d) self.coords = { l, r, u, d } end
    function t:SetAlpha(a) self.alpha = a end
    function t:SetRotation(r) self.turned = r end
    function t:SetVertexColor(r, g, b, a) self.tint = { r, g, b, a } end
    function t:ClearAllPoints() end
    function t:SetPoint(_, _, _, x, y) self.x, self.y = x, y end
    function t:SetSize(w, h) self.w, self.h = w, h end
    function t:AddMaskTexture() end
    function t:Show() self.shown = true end
    function t:Hide() self.shown = false end
    textures[#textures + 1] = t
    return t
end
local texts = {}
local function Text()
    local f = { shown = true }
    function f:SetFont(file, size, flags) self.font, self.size, self.flags = file, size, flags end
    function f:SetTextColor(r, g, b) self.color = { r, g, b } end
    function f:SetShadowColor() end
    function f:SetShadowOffset() end
    function f:SetText(s) self.text = s end
    function f:GetStringWidth() return #self.text * self.size * 0.5 end
    function f:SetPoint(_, _, _, x, y) self.x, self.y = x, y end
    function f:SetAlpha(a) self.alpha = a end
    function f:SetJustifyH(how) self.justify = how end
    function f:Show() self.shown = true end
    function f:Hide() self.shown = false end
    texts[#texts + 1] = f
    return f
end
GameFontNormal = { GetFont = function() return "font.ttf", 12, "" end }
local layer, first
local pads = {}
function CreateFrame()
    layer = { scripts = {}, shown = true }
    first = first or layer
    function layer:SetClipsChildren() end
    function layer:ClearAllPoints() end
    function layer:Show() self.shown = true end
    function layer:Hide() self.shown = false end
    function layer:IsShown() return self.shown end
    function layer:SetShown(on) self.shown = on and true or false end
    layer.CreateFontString = function() return Text() end
    function layer:SetAllPoints() end
    function layer:SetFrameLevel(l) self.level = l end
    function layer:GetFrameLevel() return self.level end
    function layer:EnableMouse() end
    function layer:GetSize() return 1002, 668 end
    function layer:SetScript(n, f) self.scripts[n] = f end
    function layer:EnableGamePadStick() self.pad = true end
    function layer:EnableGamePadButton() end
    function layer:SetPropagateKeyboardInput(on) self.passes = on end
    function layer:CreateMaskTexture() return Texture() end
    if pads then pads[#pads + 1] = layer end
    layer.CreateTexture = function(_, _, level, _, sub) local t = Texture() t.level, t.sub = level, sub return t end
    return layer
end
WorldMapFrame = { ScrollContainer = sc, switches = 0 }
function WorldMapFrame:GetCanvas() return {} end
function WorldMapFrame:GetMapID() return self.mapID end
function WorldMapFrame:OnMapChanged() end
local glow = Texture()
function WorldMapFrame:EnumeratePinsByTemplate(template)
    assert(template == "MapHighlightPinTemplate")
    local done = false
    return function() if not done then done = true return { HighlightTexture = glow } end end
end
-- Blizzard's click: to the map under the cursor (a continent on the world's map, a zone on a continent's).
function WorldMapFrame:NavigateToCursor()
    local x = sc.currentScrollX + (cursorX - sc.w / 2) / (sc.currentScale * 1002)
    local y = sc.currentScrollY + ((sc.h - cursorY) - sc.h / 2) / (sc.currentScale * 668)
    local info = C_Map.GetMapInfoAtPosition(self.mapID, x, y)
    if info then self:SetMapID(info.mapID) return true end
    return false
end
function WorldMapFrame:SetMapID(id)
    self.mapID = id
    self.switches = self.switches + 1
    sc:InstantPanAndZoom(math.min(sc.w / 1002, sc.h / 668), .5, .5)
    self:OnMapChanged()
end

-- The game's own tiles (which exist where), each named by its continent and place.
local ns = {}
assert(load(data, "MinimapTiles"))("KuroKit", ns)
assert(load(sea, "MinimapSea"))("KuroKit", ns)
assert(load(fog, "MapFog"))("KuroKit", ns)
assert(load(inside, "MinimapInside"))("KuroKit", ns)
assert(load(isle, "MapIsle"))("KuroKit", ns)
-- Elwynn's and Durotar's art, and what is explored of Elwynn: its first two pieces.
local ARTS = { [1429] = 1228, [1411] = 1194, [2521] = 2031 }
C_Map.GetMapArtID = function(id) return ARTS[id] end
C_Map.GetAreaInfo = function(id) return "Area " .. id end
C_Map.GetMapLevels = function() return 0, 0 end -- (as this game's does: the levels come from the data)
function UnitLevel() return 30 end
function GetQuestDifficultyColor(level) return { r = level / 100, g = 0.5, b = 0.5 } end
for id, m in pairs(MAPS) do m.name = m.name or ("Map " .. id) end
local explored = {}
for key in pairs(ns.MapFog[1228]) do
    if #explored < 2 then
        local x, y = key:match("^(-?%d+):(-?%d+)$")
        explored[#explored + 1] = { offsetX = tonumber(x), offsetY = tonumber(y), textureWidth = 1, textureHeight = 1 }
    end
end
C_MapExplorationInfo = { GetExploredMapTextures = function(id) return id == 1429 and explored or {} end }
for cont, list in pairs(ns.MinimapTiles) do
    for key in pairs(list) do list[key] = (cont + 1) * 100000 + key end
end
local kept, printed = {}, {}
function ns:NewModule() return kept end
function ns.safecall(f, ...) return f(...) end
function ns:On() end
function ns:Print(s) printed[#printed + 1] = s end
function ns.PadActive() return padOn end
local padEnabled, padInterface, padSeen = false, false, 0
function ns.PadEnabled() return padEnabled end
function ns.PadInterface() return padInterface end
function ns.PadSeen() padSeen = padSeen + 1 end
C_Map.SetUserWaypoint = function(point) pin = point end
C_Map.HasUserWaypoint = function() return pin ~= nil end
C_Map.ClearUserWaypoint = function() pin = nil end
C_Map.CanSetUserWaypointOnMap = function(id) return MAPS[id] and MAPS[id].mapType == 3 end
C_Map.GetBestMapForUnit = function() return 1429 end
C_Map.GetPlayerMapPosition = function() return vec(0.25, 0.75) end
assert(load(src, "TerrainMap"))("KuroKit", ns)
kept:OnEnable()
return {
    ns = ns, sc = sc, textures = textures, texts = texts, glow = glow, MAPS = MAPS, WORLD = WORLD, module = kept, printed = printed,
    setTime = function(t) now = t end,
    setCursor = function(x, y) cursorX, cursorY = x, y end,
    setCombat = function(on) combat = on end,
    setPad = function(on) padOn = on padEnabled = on end,
    setPadEnabled = function(on) padEnabled = on end,
    setPadInterface = function(on) padInterface = on end,
    padSeen = function() return padSeen end,
    pad = function() for _, f in ipairs(pads) do if f.pad then return f end end end,
    closed = function() return closed end,
    pin = function() return pin end,
    layer = function() return first end,
}
"""

env = lua.execute("return function(...) " + HARNESS + " end")(src, MODE, data, sea, fog, inside, isle)
g = lua.globals()
sc, wm, MAPS = env.sc, g.WorldMapFrame, env.MAPS
clock = [0.0]
last = [None]
FIT = min(1000 / 1002, 660 / 668)


def frame(dt=0.02):
    clock[0] += dt
    env.setTime(clock[0])
    cx, cy = g.GetCursorPosition()
    if sc.mouseButtonInfo.LeftButton.down and last[0] and sc.currentScale > FIT + 1e-9:
        dx, dy = (cx - last[0][0]) / (sc.currentScale * 1002), (cy - last[0][1]) / (sc.currentScale * 668)
        sc.InstantPanAndZoom(sc, sc.currentScale, sc.currentScrollX - dx, sc.currentScrollY + dy)
    last[0] = (cx, cy)
    env.layer().scripts.OnUpdate(env.layer(), dt)


def edges(map_id):
    """A map's edges in its own continent's yards (the world's map: in the Eastern Kingdoms')."""
    if map_id == 947:
        w = env.WORLD[0]
        return w[4], w[3], w[4] - w[2], w[3] - w[1]
    m = MAPS[map_id]
    return m.north, m.west, m.south, m.east


def view():
    north, west, south, east = edges(wm.mapID)
    return (north - sc.currentScrollY * (north - south), west - sc.currentScrollX * (west - east),
            sc.currentScale * 1002 / (west - east))


def under_cursor():
    """The point under the cursor, in the yards of the map shown."""
    north, west, south, east = edges(wm.mapID)
    cx, cy = g.GetCursorPosition()
    u = sc.currentScrollX + (cx - 500) / (sc.currentScale * 1002)
    v = sc.currentScrollY + ((660 - cy) - 330) / (sc.currentScale * 668)
    return north - v * (north - south), west - u * (west - east)


def shown():
    return [t for t in env.textures.values() if t.shown and t.id and t.turned is None]


def close(a, b, tol):
    assert abs(a - b) <= tol, (a, b, tol)


def tile_at(px, py, tile_id):
    """The shown tile `tile_id`, which has to lie over the canvas point (px, py)."""
    hit = [t for t in shown() if t.id == tile_id and t.x <= px <= t.x + t.w and -t.y <= py <= -t.y + t.h]
    assert len(hit) == 1, (tile_id, px, py, [(t.x, t.y, t.w, t.h) for t in shown() if t.id == tile_id])
    return hit[0]


print("mode: %s" % MODE)

# 1. Elwynn, fitted: the tile over Goldshire sits over Goldshire's place on the map.
wm.SetMapID(wm, 1429)
for _ in range(30):
    frame()
gx, gy = (1535.42 - 62) / 3470.84 * 1002, (-7939.58 + 9464) / 2314.59 * 668
hit = tile_at(gx, gy, 100000 + 31 * 64 + 49)
close(hit.w, 533.333 / 3470.84 * 1002, 0.01)
assert all(t.id < 200000 for t in shown()), "the other continent's tiles are up on Elwynn"
print("1 ok: %d tiles up on Elwynn; Goldshire's tile is %d" % (len(shown()), hit.id))
assert wm.mapID == 1429 and wm.switches == 1, (wm.mapID, wm.switches)

# 2. Wheel in three clicks with the cursor right of and below the middle: the point under it stays.
env.setCursor(700, 200)  # 200 right of the middle, 130 below it (the view is 1000 x 660, y up)
n0, w0, z0 = view()
px, py = under_cursor()
for _ in range(3):
    sc.scripts.OnMouseWheel(sc, 1)
for _ in range(120):
    frame()
n1, w1, z1 = view()
close(z1 / z0, 1.3 ** 3, 0.01)
qx, qy = under_cursor()
close(qx, px, 1.0)
close(qy, py, 1.0)
assert wm.mapID == 1429, wm.mapID
print("2 ok: zoom %.3f -> %.3f, the point under the cursor moved %.2f / %.2f yards" % (z0, z1, qx - px, qy - py))

# 3. Wheel out past Elwynn's fit: the view moves to the continent's map, the same middle (cursor centred).
env.setCursor(500, 330)
n1, w1, z1 = view()
for _ in range(6):
    sc.scripts.OnMouseWheel(sc, -1)
for _ in range(12):
    frame()
assert wm.mapID == 1415, wm.mapID
for _ in range(100):
    frame(0.01)  # (short of the rest time in one go: still moving)
n2, w2, z2 = view()
close(n2, n1, 2.0)
close(w2, w1, 2.0)
close(z2 / z1, 1.3 ** -6, 0.01)
print("3 ok: on the continent's map at zoom %.4f, middle kept (%.1f, %.1f); %d tiles up"
      % (z2, n2 - n1, w2 - w1, len(shown())))

# 4. Zoom back in over Goldshire and rest: the map under the view becomes Elwynn again, the view unchanged.
before = wm.switches
for _ in range(8):
    sc.scripts.OnMouseWheel(sc, 1)
for _ in range(25):
    frame(0.01)  # (the zoom still under way: the map under it hasn't followed yet)
assert wm.mapID == 1415, wm.mapID
for _ in range(60):
    frame(0.004)
n3, w3, z3 = view()
for _ in range(40):
    frame(0.05)
n4, w4, z4 = view()
assert wm.mapID == 1429, wm.mapID
close(n4, n3, 0.5)
close(w4, w3, 0.5)
close(z4, z3, 1e-6)
assert wm.switches == before + 1, (wm.switches, before)
print("4 ok: rested, the map under the view is Elwynn again (one switch), view kept; zoom %.3f" % z4)

# 5. Drag east past Elwynn's edge: the view goes on, on the continent's map.
sc.mouseButtonInfo.LeftButton.down = True
env.setCursor(500, 330)
frame()
n5, w5, z5 = view()
for step in range(1, 41):
    env.setCursor(500 - step * 40, 330)  # the cursor goes left: the view goes east
    frame()
n6, w6, z6 = view()
assert wm.mapID == 1415, wm.mapID
close(w6, w5 - 1600 / z5, 3.0)
close(n6, n5, 1.0)
sc.mouseButtonInfo.LeftButton.down = False
for _ in range(40):
    frame(0.05)
print("5 ok: dragged %.0f yards east, onto the continent's map; at rest the map under the view is %s, %d tiles up"
      % (w5 - w6, MAPS[wm.mapID].name, len(shown())))

# 6. Wheel all the way out: the world's map, both continents on it, each tile at its place there.
env.setCursor(500, 330)
for _ in range(40):
    sc.scripts.OnMouseWheel(sc, -1)
for _ in range(200):
    frame()
if MODE == "none":
    assert wm.mapID == 1415, wm.mapID
    close(sc.currentScale, FIT, 1e-6)
    assert all(t.id < 200000 for t in shown())
    print("6 ok: no sound place on the world's map: the continent's map stays the outermost")
else:
    assert wm.mapID == 947, wm.mapID
    close(sc.currentScale, FIT, 1e-6)
    W0, W1 = env.WORLD[0], env.WORLD[1]
    # Goldshire (Eastern Kingdoms, 9464 south, 62 west) and Orgrimmar (Kalimdor, 1500 north, 4400 east).
    tile_at((W0[3] - 62) / W0[1] * 1002, (W0[4] + 9464) / W0[2] * 668, 100000 + 31 * 64 + 49)
    orgrimmar = tile_at((W1[3] + 4400) / W1[1] * 1002, (W1[4] - 1500) / W1[2] * 668, 200000 + 40 * 64 + 29)
    close(orgrimmar.w, 533.333 / W1[1] * 1002, 0.001)
    both = (sum(1 for t in shown() if t.id < 200000), sum(1 for t in shown() if t.id >= 200000))
    assert both[0] > 600 and both[1] > 700, both
    print("6 ok: the world's map, %d + %d tiles up; Goldshire's and Orgrimmar's tiles lie where the game has them"
          % both)

    # 7. Wheel in over the middle of Durotar and rest: the map under the view is Durotar, the point kept.
    north, west, south, east = edges(1411)
    dn, dw = (north + south) / 2, (west + east) / 2
    u, v = (W1[3] - dw) / W1[1], (W1[4] - dn) / W1[2]
    env.setCursor(500 + (u - 0.5) * 1002 * FIT, 660 - (330 + (v - 0.5) * 668 * FIT))
    before = wm.switches
    for _ in range(10):
        sc.scripts.OnMouseWheel(sc, 1)
    for _ in range(150):
        frame(0.004)
    assert wm.mapID == 947, wm.mapID
    for _ in range(40):
        frame(0.05)
    assert wm.mapID == 1411 and wm.switches == before + 1, (wm.mapID, wm.switches - before)
    qn, qw = under_cursor()
    close(qn, dn, 3.0)
    close(qw, dw, 3.0)
    assert all(t.id >= 200000 for t in shown()), "the other continent's tiles are up on Durotar"
    print("7 ok: zoomed in from the world onto Durotar (one switch); its middle is %.1f / %.1f yards from the cursor"
          % (qn - dn, qw - dw))

    # 8. Drag west out of Durotar, then on past Kalimdor's map: its continent's map, then the world's.
    for _ in range(4):
        sc.scripts.OnMouseWheel(sc, -1)
    for _ in range(100):
        frame()
    sc.mouseButtonInfo.LeftButton.down = True
    env.setCursor(500, 330)
    frame()
    seen = [wm.mapID]
    for step in range(1, 400):
        env.setCursor(500 + step * 40, 330)  # the cursor goes right: the view goes west
        frame()
        if wm.mapID != seen[-1]:
            seen.append(wm.mapID)
    sc.mouseButtonInfo.LeftButton.down = False
    assert seen[-2:] == [1414, 947], seen
    print("8 ok: dragged west out of Kalimdor: the maps under the view were %s" % " > ".join(MAPS[i].name for i in seen))

    # The world's map again, fitted: each continent's sea lies over its tiles, and the continents aren't lit.
    for _ in range(40):
        frame(0.05)
    env.setCursor(500, 330)
    for _ in range(40):
        sc.scripts.OnMouseWheel(sc, -1)
    for _ in range(200):
        frame()
    assert wm.mapID == 947 and env.glow.alpha == 0, (wm.mapID, env.glow.alpha)
    files = [t for t in env.textures.values() if t.shown and t.file and "Fog" not in t.file]
    # The sea over a tile lies on its tile, and shows its own part of a page.
    tinted = [t for t in files if "\\Sea" in t.file or "\\Isle" in t.file]
    # (the isle's sea lies over what the continents show at its place)
    assert all((t.sub == 1) == ("\\Isle" in t.file) for t in tinted), "the isle's sea is under"
    assert len(tinted) == len(files) > 800 and all(t.blend is None and t.level == "OVERLAY" for t in tinted)
    by_place = {(round(t.x, 3), round(t.y, 3)): t for t in shown()}
    on_tile = 0
    for t in tinted:
        tile = by_place.get((round(t.x, 3), round(t.y, 3)))
        if tile:
            on_tile += 1
            close(t.w, tile.w, 1e-6)
            close(t.h, tile.h, 1e-6)
        left, right, up, down = t.coords[1], t.coords[2], t.coords[3], t.coords[4]
        close(right - left, 64 / 1024, 1e-9)
        close(down - up, 64 / 1024, 1e-9)
        assert round(left * 1024 - 1) % 66 == 0 and round(up * 1024 - 1) % 66 == 0, (left, up)
    assert on_tile > 700, on_tile
    hidden = sum(1 for cont in (0, 1) for key in env.ns.MinimapSea[cont].hidden)
    assert hidden > 150 and len(shown()) < 736 + 976 + 72 - 150, (hidden, len(shown()))
    assert len({(t.file, tuple(t.coords.values())) for t in tinted}) == len(tinted), "two tiles share a tint"
    print("9 ok: %d tiles carry their sea, %d of them over a tile; %d tiles of open sea aren't drawn; no continent lit"
          % (len(tinted), on_tile, hidden))

    # A click on the world's map over the middle of Durotar: Durotar, fitted. A click on the open sea: nothing.
    env.setCursor(500 + (u - 0.5) * 1002 * FIT, 660 - (330 + (v - 0.5) * 668 * FIT))
    wm.NavigateToCursor(wm)
    assert wm.mapID == 1411, wm.mapID
    close(sc.currentScale, FIT, 1e-9)
    frame()
    assert env.glow.alpha == 1, env.glow.alpha
    for _ in range(40):
        sc.scripts.OnMouseWheel(sc, -1)
    for _ in range(200):
        frame()
    assert wm.mapID == 947, wm.mapID
    n0, w0, z0 = view()
    before = wm.switches
    env.setCursor(500, 600)  # (the sea north of the middle: inside Kalimdor's map's rectangle or no continent's)
    wm.NavigateToCursor(wm)
    frame()
    n1, w1, z1 = view()
    assert wm.mapID == 947, wm.mapID
    close(n1, n0, 0.01)
    close(w1, w0, 0.01)
    close(z1, z0, 1e-9)
    assert wm.switches == before + 2, wm.switches - before  # (Blizzard's to the continent, ours back)
    print("10 ok: a click on the world's map goes to the zone (Durotar, fitted); one on the sea leaves the view")

    # The fog: Elwynn's and Durotar's pieces, less the two of Elwynn's that are explored; each over its zone.
    fogs = [t for t in env.textures.values() if t.shown and t.file and "Fog" in t.file]
    want = sum(len(list(env.ns.MapFog[art].keys())) for art in (1228, 1194, 2031)) - 2      # (and the isle's)
    assert len(fogs) == want and all(t.tint[4] == 0.5 and t.level == "OVERLAY" for t in fogs), (len(fogs), want)
    boxes = []
    for zone, w in ((1429, W0), (1411, W1)):
        north, west, south, east = edges(zone)
        boxes.append(((w[3] - west) / w[1] * 1002, (w[4] - north) / w[2] * 668,
                      (w[3] - east) / w[1] * 1002, (w[4] - south) / w[2] * 668))
    # (and the isle's, round where the data puts its middle on the world's map)
    half_w, half_h = (4231.2 + 1331.2) / W0[1] * 1002 / 2, (4956.2 - 1247.9) / W0[2] * 668 / 2
    boxes.append((0.523 * 1002 - half_w, 0.738 * 668 - half_h, 0.523 * 1002 + half_w, 0.738 * 668 + half_h))
    for t in fogs:
        assert any(l - 0.5 <= t.x and t.x + t.w <= r + 0.5 and u - 0.5 <= -t.y and -t.y + t.h <= d + 0.5
                   for l, u, r, d in boxes), (t.x, t.y, t.w, t.h, boxes)
    print("11 ok: fog over %d pieces of Elwynn and Durotar, each within its zone; the explored ones are clear"
          % len(fogs))

    # A cave (the first of the list, on the Eastern Kingdoms) comes up when the view closes in on it.
    place = env.ns.MinimapInside[1]
    pictures = len(place[6]) // 7
    inner = [t for t in env.textures.values() if t.turned is not None]
    assert not inner, "a cave is built before it is in view"
    cn, cw = (place[2] + place[4]) / 2, (place[3] + place[5]) / 2
    wm.SetMapID(wm, 1415)
    north, west, south, east = edges(1415)
    for zoom, shown_part in ((0.1, 0), (1.0, 1)):
        sc.InstantPanAndZoom(sc, zoom * (west - east) / 1002, (west - cw) / (west - east), (north - cn) / (north - south))
        frame(0.001)
        inner = [t for t in env.textures.values() if t.turned is not None and t.shown and t.level == "ARTWORK"]
        shades = [t for t in env.textures.values() if t.turned is not None and t.shown and t.level == "BACKGROUND"]
        assert len(inner) == pictures * shown_part, (zoom, len(inner), pictures)
        assert len(shades) == 2 * pictures * shown_part and all(t.alpha < 0.35 for t in shades), len(shades)
    assert all(t.alpha == 1 for t in inner)
    first = inner[0]
    side = place[6][4]
    close(first.x + first.w / 2, (west - place[6][3]) / (west - east) * 1002, 0.01)
    close(-first.y + first.h / 2, (north - place[6][2]) / (north - south) * 668, 0.01)
    close(first.w, side / (west - east) * 1002, 0.001)
    print("12 ok: a cave's %d pictures come up at close zoom, each at its place, and not from further out" % pictures)
    wm.SetMapID(wm, 947)
    for _ in range(10):
        frame()

    # Names. On the world's map: both continents', and no area's.
    def written():
        return [f for f in env.texts.values() if f.shown and f.alpha is not None]

    def apart(names):
        for i, a in enumerate(names):
            for b in names[i + 1:]:
                wide = (a.GetStringWidth(a) + b.GetStringWidth(b)) / 2
                assert abs(a.x - b.x) >= wide or abs(a.y - b.y) >= (a.size + b.size) / 2, (a.text, b.text)

    for _ in range(3):
        frame()
    up = written()
    lands = [f for f in up if f.size == 22]
    assert len(lands) == 2 and all(f.alpha == 1 for f in lands), [(f.text, f.alpha) for f in lands]
    assert not [f for f in up if f.size == 11], "an area's name on the world's map"
    assert all(abs(f.x) < 500 and abs(f.y) < 330 for f in up)
    apart(up)
    world_names = len(up)
    # On Elwynn, fitted: its areas' names, each over its piece, the unexplored ones dimmer; no two touch.
    wm.SetMapID(wm, 1429)
    for _ in range(3):
        frame()
    up = written()
    areas = [f for f in up if f.size == 11]
    pieces = env.ns.MapFog[1228]
    assert len(areas) >= 5, len(areas)
    assert not [f for f in up if f.size == 22], "a continent's name on a zone"
    assert sorted({f.alpha for f in areas}) == [0.55, 1], sorted({f.alpha for f in areas})
    assert len([f for f in areas if f.alpha == 1]) <= 2
    apart(up)
    scale = sc.currentScale
    spots = {}
    for key in pieces.keys():
        at = pieces[key]
        spots["Area %d" % at[11]] = ((at[8] * 8 / 1002 - 0.5) * 1002 * scale, (at[9] * 8 / 668 - 0.5) * 668 * scale)
    for f in areas:
        close(f.x, spots[f.text][0], 0.6)
        close(-f.y, spots[f.text][1], 0.6)
    print("13 ok: names: %d on the world's map (both continents'), %d areas' on Elwynn of its %d pieces, each "
          "over its piece, the unexplored dimmer, none touching" % (world_names, len(areas), len(list(pieces.keys()))))
    # A zone's levels under its name (on the continent's map), coloured for a player past them.
    wm.SetMapID(wm, 1415)
    for _ in range(3):
        frame()
    up = written()
    levels = [f for f in up if f.text == "1-10"]
    assert len(levels) == 1 and levels[0].size == 12, [(f.text, f.size) for f in up]
    over = [f for f in up if f.size == 15 and f.x == levels[0].x]
    assert len(over) == 1 and abs((over[0].y - levels[0].y) - 14.5) < 1e-6, [(f.text, f.y) for f in over]
    assert levels[0].color[1] == 0.08 and levels[0].alpha == over[0].alpha
    apart(up)
    # Blizzard pans after our frame: the names follow in the same frame.
    wm.SetMapID(wm, 1429)
    sc.InstantPanAndZoom(sc, 2.0, 0.5, 0.5)
    frame()
    before = {f.text: f.x for f in written()}
    sc.InstantPanAndZoom(sc, 2.0, 0.51, 0.5)
    sc.hooks.OnUpdate(sc, 0.02)
    after = {f.text: f.x for f in written()}
    both = [name for name in before if name in after]
    assert both
    for name in both:
        close(before[name] - after[name], 0.01 * 1002 * 2.0, 0.01)
    print("14 ok: a zone's levels under its name; %d names follow a pan made after our frame, in that frame"
          % len(both))
    wm.SetMapID(wm, 947)
    for _ in range(10):
        frame()

env.module.OnSlash(env.module)
for line in env.printed.values():
    print("   | " + line)

# In combat the wheel is Blizzard's.
env.setCombat(True)
try:
    sc.scripts.OnMouseWheel(sc, 1)
    raise SystemExit("9 failed: our wheel ran in combat")
except lupa.LuaError as e:
    assert "Blizzard's wheel ran" in str(e), e
print("9 ok: in combat the wheel is Blizzard's")

# 10. What else draws on the map is told the view: a place in the world comes out where the map has it.
env.setCombat(False)
told = []
env.ns.WatchTerrainMap(lambda v: told.append(v))
wm.SetMapID(wm, 1429)
for _ in range(30):
    frame()
    sc.hooks.OnUpdate(sc, 0.02)
v = told[-1]
assert v is not None and v.top == 947 and v.parent is not None, v
north, west, zoom = view()
close(v.zoom, zoom, 1e-6)
px, py = v.At(0, north - 100, west - 250)           # (100 yards south and 250 east of the view's middle)
close(px, 250 * zoom, 0.05)
close(py, -100 * zoom, 0.6)
assert v.At(5555, 0, 0) is None, "a continent that isn't on the map has a place"
stamp = v.stamp
sc.hooks.OnUpdate(sc, 0.02)
assert told[-1].stamp == stamp, "the view's stamp counts up while nothing moved"
wm.SetMapID(wm, 9999)
frame()
assert told[-1] is None, "not told that the map is no longer one with tiles"
print("10 ok: a watcher gets the view each frame, a world place in px from its middle, and nil when it is gone")

# 11. Zephras Isle: a world of its own, drawn in the sea between the continents where the data puts its middle.
wm.SetMapID(wm, 2521)
for _ in range(40):
    frame()
    sc.hooks.OnUpdate(sc, 0.02)
v = told[-1]
assert v is not None and v.top == 947, "the isle's map isn't under the world's"
isle_tiles = [t for t in shown() if t.id // 100000 == 2992]
assert len(isle_tiles) >= 30, len(isle_tiles)
world = env.WORLD[0]
want_north, want_west = world[4] - 0.738 * world[2], world[3] - 0.523 * world[1]
mid_north, mid_west = (4956.2 + 1247.9) / 2, (4231.2 - 1331.2) / 2
px, py = v.At(2991, mid_north, mid_west)            # (the isle's own middle, in px from the view's)
north, west, zoom = view()                          # (the view, in the isle's own yards)
close(px, (west - mid_west) * zoom, 0.5)
close(py, -(north - mid_north) * zoom, 0.5)
ex, ey = v.At(0, want_north, want_west)             # (the same spot, as the Eastern Kingdoms have it)
close(px, ex, 1.0)
close(py, ey, 1.0)
# (its fog and its names are in the data as any zone's: nothing of it is explored here, so all of it is dimmed,
# and its areas are named)
fogged = [t for t in env.textures.values() if t.shown and t.file and "Fog" in t.file]
assert len(fogged) >= 10, len(fogged)
named = [t.text for t in env.texts.values() if t.shown and t.text]
assert any(text.startswith("Area 16") or text.startswith("Area 17") for text in named), named
print("11 ok: Zephras Isle is under the world's map, its %d tiles up, its middle where the data puts it; "
      "%d fog pieces up with it, its areas named" % (len(isle_tiles), len(fogged)))

# 12. The controller: while it is what you play with, the right stick moves the view, the triggers zoom, A puts
# a pin at the view's middle, Y goes to you, B closes; other buttons pass through; nothing of it in combat.
wm.SetMapID(wm, 1429)
for _ in range(30):
    frame()
assert env.pad() is None or not env.pad().shown, "the controller's frame is up without a controller"
env.setPad(True)
frame()
pad = env.pad()
assert pad is not None and pad.shown
n0, w0, z0 = view()
# (the left stick is the game's: handed on; the camera's stick is taken, so the camera stays still)
assert pad.scripts.OnGamePadStick(pad, "Left", 1, 1) is True
assert pad.scripts.OnGamePadStick(pad, "Right", 0, 0) is False
for _ in range(10):
    frame()
n0, w0, z0 = view()
pad.scripts.OnGamePadStick(pad, "Right", 1, 0)
pad.scripts.OnGamePadButtonDown(pad, "PADRTRIGGER")
assert pad.passes is False
for _ in range(10):
    frame()
pad.scripts.OnGamePadStick(pad, "Right", 0, 0)
pad.scripts.OnGamePadButtonUp(pad, "PADRTRIGGER")
n1, w1, z1 = view()
assert z1 > z0 * 1.1 and w1 < w0 - 20, (z0, z1, w0, w1)
close(n1, n0, 1.0)
pad.scripts.OnGamePadButtonDown(pad, "PADDUP")      # (not ours: on to the game)
assert pad.passes is True
# (the camera's stick as buttons: taken, and they steer: west and north here, until they are let go)
nb, wb, zb = view()
pad.scripts.OnGamePadButtonDown(pad, "PADRSTICKLEFT")
assert pad.passes is False
pad.scripts.OnGamePadButtonDown(pad, "PADRSTICKUP")
for _ in range(10):
    frame()
na, wa, za = view()
assert wa > wb + 20 and na > nb + 20, (wb, wa, nb, na)
pad.scripts.OnGamePadButtonUp(pad, "PADRSTICKLEFT")
pad.scripts.OnGamePadButtonUp(pad, "PADRSTICKUP")
for _ in range(5):
    frame()
close(view()[1], wa, 1.0)
for _ in range(40):
    frame()
# A: a pin at the view's middle on the zone shown; A again takes it away.
# (on a map that takes none, the first map under that point that does: where the game can say which)
zone = MAPS[wm.mapID].mapType == 3
pad.scripts.OnGamePadButtonDown(pad, "PAD1")
point = env.pin()
if zone or MODE == "points":
    assert point is not None and MAPS[point.id].mapType == 3, (point, wm.mapID)
    if zone:
        close(point.x, sc.currentScrollX, 1e-9)
    pad.scripts.OnGamePadButtonDown(pad, "PAD1")
assert env.pin() is None
# Y: to where you are (a quarter across Elwynn, three quarters down).
pad.scripts.OnGamePadButtonDown(pad, "PAD4")
frame()
north, west, zoom = view()
m = MAPS[1429]
close(north, m.north - 0.75 * (m.north - m.south), 2.0)
close(west, m.west - 0.25 * (m.west - m.east), 2.0)
assert zoom >= 0.12 - 1e-9
# In combat the frame is down and nothing moves; B closes the map.
env.setCombat(True)
frame()
assert not pad.shown
env.setCombat(False)
frame()
assert pad.shown
pad.scripts.OnGamePadButtonDown(pad, "PAD2")
assert env.closed() == 1
# A button the game has, held while one of ours is pressed: its letting go goes to the game too, as its press did
# (else the game thinks it still held).
pad.scripts.OnGamePadButtonDown(pad, "PADLSHOULDER")
assert pad.passes is True
pad.scripts.OnGamePadButtonDown(pad, "PADRSTICKLEFT")
assert pad.passes is False
pad.scripts.OnGamePadButtonUp(pad, "PADLSHOULDER")
assert pad.passes is True, "the game's button let go here, kept from the game"
pad.scripts.OnGamePadButtonUp(pad, "PADRSTICKLEFT")
assert pad.passes is False, "ours let go: kept here, as its press was"
for _ in range(3):
    frame()
# A trigger held: its "up" can come while it is still held (it stands in for a modifier key, say). Where the
# controller's own state says it is held, that is what counts: zooming goes on until the state says let go.
lua.execute("""
PadButtons, QuestShown = {}, false
C_GamePad = {
    ButtonIndexToBinding = function(i) return ({ [0] = "PADDUP", [1] = "PADRTRIGGER", [2] = "PADLTRIGGER" })[i] end,
    GetDeviceMappedState = function()
        return { buttons = { false, PadButtons.R or false, PadButtons.L or false } }
    end,
}
-- The quest log: a heading and three quests, 20 high each, in a list 50 high (its top at 200).
QuestRows, QuestClicks, Tracked = {}, {}, nil
local function Row(id, index, top)
    local row = { questID = id, questLogIndex = index, top = top }
    function row:IsShown() return true end
    function row:GetTop() return self.top + QuestScrollFrame.v end
    function row:GetBottom() return self:GetTop() - 20 end
    function row:GetFrameLevel() return 3 end
    function row:Click(button) QuestClicks[#QuestClicks + 1] = (self.questID or ("head" .. self.questLogIndex)) .. ":" .. button end
    return row
end
-- (as Blizzard's pools: the active objects are the keys)
local function Pool(list)
    local active = {}
    for _, row in ipairs(list) do active[row] = true end
    return { EnumerateActive = function() return pairs(active) end }
end
local heads, titles = { Row(nil, 1, 200) }, { Row(301, 2, 180), Row(302, 3, 160), Row(303, 4, 140) }
QuestScrollFrame = { v = 40, IsVisible = function() return QuestShown end,
    GetVerticalScroll = function(s) return s.v end, SetVerticalScroll = function(s, v) s.v = v end,
    GetVerticalScrollRange = function() return 300 end,
    GetTop = function() return 200 + 40 end, GetBottom = function() return 150 + 40 end,
    titleFramePool = Pool(titles), headerFramePool = Pool(heads) }
QuestDetailsShown = false
QuestMapFrame = { DetailsFrame = { IsShown = function() return QuestDetailsShown end,
    BackFrame = { BackButton = { Click = function() QuestDetailsShown = false; QuestClicks[#QuestClicks + 1] = "back" end } } } }
C_SuperTrack = { SetSuperTrackedQuestID = function(id) Tracked = id end, GetSuperTrackedQuestID = function() return Tracked end,
    ClearAllSuperTracked = function() Tracked = nil end }
""")

frame()
pad.scripts.OnGamePadStick(pad, "Right", 0, 0)
g.PadButtons.R = True
z0 = view()[2]
pad.scripts.OnGamePadButtonDown(pad, "PADRTRIGGER")
pad.scripts.OnGamePadButtonUp(pad, "PADRTRIGGER")       # (too early: still held)
for _ in range(10):
    frame()
z1 = view()[2]
assert z1 > z0 * 1.1, (z0, z1)
g.PadButtons.R = False
for _ in range(5):
    frame()
z2 = view()[2]
for _ in range(5):
    frame()
close(view()[2], z2, z2 * 1e-6)
# (a trigger that stands in for a modifier key: no press at all while it is held, then press and letting go
# together when it is let go. Held, it zooms all the same; the late press and letting go change nothing.)
g.PadButtons.R = True
for _ in range(10):
    frame()
z3 = view()[2]
assert z3 > z2 * 1.1, (z2, z3)
g.PadButtons.R = False
pad.scripts.OnGamePadButtonDown(pad, "PADRTRIGGER")
pad.scripts.OnGamePadButtonUp(pad, "PADRTRIGGER")
for _ in range(5):
    frame()
close(view()[2], z3, z3 * 0.02)
# The D-pad: right gives the controller to the quest log (where there is one), whose list the stick then scrolls
# while the map stays; the triggers and A are the game's there; left gives it back to the map.
pad.scripts.OnGamePadButtonDown(pad, "PADDRIGHT")
assert pad.passes is True, "the D-pad was taken with no quest log to go to"
g.QuestShown = True
pad.scripts.OnGamePadButtonDown(pad, "PADDRIGHT")
assert pad.passes is False
before = view()
pad.scripts.OnGamePadStick(pad, "Right", 1, -1)
for _ in range(10):
    frame()
assert g.QuestScrollFrame.v > 40 + 50, g.QuestScrollFrame.v
assert view() == before, "the map moved while the quest log had the controller"
pad.scripts.OnGamePadStick(pad, "Right", 0, 0)
pad.scripts.OnGamePadButtonDown(pad, "PADRTRIGGER")
assert pad.passes is True, "the trigger is the game's while the quest log has the controller"
# (the D-pad picks a row, the first one to start with, marked; A opens it: a quest's text, a heading folds)
frame()
pad.scripts.OnGamePadButtonDown(pad, "PADDDOWN")
pad.scripts.OnGamePadButtonDown(pad, "PADDDOWN")
assert pad.passes is False
pad.scripts.OnGamePadButtonDown(pad, "PAD1")
assert list(g.QuestClicks.values()) == ["302:LeftButton"], list(g.QuestClicks.values())
# (the picked row kept in the list's view: two rows down from the top of a 50 high list scrolls it)
assert g.QuestScrollFrame.v >= 40, g.QuestScrollFrame.v
# (Y focuses that quest, and again lets it go)
pad.scripts.OnGamePadButtonDown(pad, "PAD4")
assert g.Tracked == 302
pad.scripts.OnGamePadButtonDown(pad, "PAD4")
assert g.Tracked is None
# (a quest's text open: B goes back to the list; on the list, B closes the map)
g.QuestDetailsShown = True
frame()
pad.scripts.OnGamePadButtonDown(pad, "PAD2")
assert list(g.QuestClicks.values())[-1] == "back" and not g.QuestDetailsShown
pad.scripts.OnGamePadButtonDown(pad, "PADDUP")
pad.scripts.OnGamePadButtonDown(pad, "PADDUP")
pad.scripts.OnGamePadButtonDown(pad, "PADDUP")
pad.scripts.OnGamePadButtonDown(pad, "PAD1")
assert list(g.QuestClicks.values())[-1] == "head1:LeftButton", "up past the top stays on the first row"
pad.scripts.OnGamePadStick(pad, "Right", 1, -1)
pad.scripts.OnGamePadButtonDown(pad, "PADDLEFT")
assert pad.passes is False
for _ in range(5):
    frame()
assert view()[1] < before[1] - 5, "back on the map, the stick moves it again"
pad.scripts.OnGamePadStick(pad, "Right", 0, 0)
g.QuestShown = False
env.setPad(False)
frame()
assert not pad.shown
# A controller switched on while you play with the mouse: the frame takes the stick (which says the controller is
# what you play with now), its dot and line stay away until then.
env.setPadEnabled(True)
frame()
assert pad.shown and not pad.marks.shown
seen = env.padSeen()
pad.scripts.OnGamePadStick(pad, "Right", 1, 0)
assert env.padSeen() == seen + 1
pad.scripts.OnGamePadStick(pad, "Right", 0, 0)
# The game's gamepad interface: our frame stays down (the game's own controls steer its map).
env.setPad(True)
env.setPadInterface(True)
frame()
assert not pad.shown
print("12 ok: the controller steers the map: stick and triggers, a pin at the middle, to you, close; not in combat; "
      "the camera's stick alone is taken; a held trigger keeps zooming; the D-pad to the quest log, a row picked "
      "and opened, a quest focused, back; "
      "not with the game's gamepad interface")

# 13. The gamepad interface: Blizzard's own controls steer. Where they ask for a pan the map shown can't follow,
# the view goes a map out; a zoom closer than Blizzard's closest is ours and holds while the stick is held; with
# the quest log having the controller, nothing of this runs.
wm.SetMapID(wm, 1429)
for _ in range(30):
    frame()
g.PadFocus = True
wm.IsCanvasGamepadFocus = lua.eval("function() return PadFocus end")
sc.gamepadScrollSpeed = lua.table(X=0, Y=0)
sc.gamepadZoom, sc.gamepadZoomSpeed = 0, 1.0
g.PadMost = sc.currentScale * 2
sc.GetScaleForMaxZoom = lua.eval("function() return PadMost end")


def native(dt=0.02):
    """A frame: Blizzard's own zoom puts its closest back while its stick is held, then our part after it."""
    if sc.gamepadZoom != 0 and sc.currentScale > g.PadMost:
        sc.InstantPanAndZoom(sc, g.PadMost, sc.currentScrollX, sc.currentScrollY)
    sc.hooks.OnUpdate(sc, dt)
    frame(dt)


assert wm.mapID == 1429
# (a pan east at the fitted zone: Elwynn can't follow, so the view goes out to the continent and on)
sc.gamepadScrollSpeed.X = 600
n0, w0, z0 = view()
for _ in range(10):
    native()
n1, w1, z1 = view()
assert wm.mapID != 1429 and w1 < w0 - 1, (wm.mapID, w0, w1)
sc.gamepadScrollSpeed.X = 0
# (zoomed to Blizzard's closest, the stick still held: closer, and held there frame after frame)
g.PadMost = sc.currentScale
sc.gamepadZoom = 1.0
for _ in range(20):
    native()
n2, w2, z2 = view()
assert sc.currentScale > g.PadMost * 1.3, (sc.currentScale, g.PadMost)
sc.gamepadZoom = 0
for _ in range(5):
    native()
close(view()[2], z2, z2 * 0.01)
# (the quest log has the controller: the map's pan is not carried on)
g.PadFocus = False
sc.gamepadScrollSpeed.X = 600
before = view()
for _ in range(3):
    native()
close(view()[1], before[1], 1e-6)
sc.gamepadScrollSpeed.X = 0
env.setPadInterface(False)
env.setPad(False)
print("13 ok: the gamepad interface: a pan past the map shown goes a map out, a zoom past Blizzard's closest "
      "holds; nothing while the quest log has the controller")
