"""Runs KuroKit's Map Marks against a pretend game and a pretend Terrain Map view: the ships' places from the
clock, the docks' times, which marks show at which zoom and for which side, and Polestar's own marks off and back.

    tools/.venv/Scripts/python.exe -I tools/tests/marks_test.py KuroKit/Modules/MapMarks.lua
"""
import math
import os
import sys

import lupa

module = sys.argv[1]
src = open(module, encoding="utf-8").read()
data = open(os.path.join(os.path.dirname(module), "..", "Data", "MapMarks.lua"), encoding="utf-8").read()
lua = lupa.LuaRuntime(unpack_returned_tuples=True)
env = lua.execute("""
local data, src = ...
local frames, tip, second, clock = {}, { lines = {} }, 1000, 500
local function Region()
    local f = { shown = true, alpha = 1 }
    function f:SetSize(w) self.size = w end
    function f:SetFrameLevel() end
    function f:GetFrameLevel() return 1 end
    function f:CreateTexture() return Region() end
    function f:CreateMaskTexture() return Region() end
    function f:CreateFontString() return Region() end
    function f:SetAllPoints() end
    function f:SetTexture(t) self.texture = t end
    function f:SetAtlas(a) self.atlas = a end
    function f:SetTexCoord() end
    function f:SetColorTexture() end
    function f:AddMaskTexture() end
    function f:SetFont() end
    function f:GetFont() return "font.ttf", 10, "" end
    function f:SetPoint(_, _, _, x, y) self.x, self.y = x, y end
    function f:SetText(s) self.text = s end
    function f:SetTextColor(r, g, b) self.color = { r, g, b } end
    function f:SetAlpha(a) self.alpha = a end
    function f:EnableMouse() end
    function f:SetMouseClickEnabled(on) self.clicks = on end
    function f:SetMouseMotionEnabled() end
    function f:SetScript(name, fn) self[name] = fn end
    function f:Show() self.shown = true end
    function f:Hide() self.shown = false end
    return f
end
function CreateFrame() local f = Region() frames[#frames + 1] = f return f end
GameFontNormalSmall = Region()
GameTooltip = { SetOwner = function(self, owner) self.owner = owner tip.lines = {} end,
    AddLine = function(_, text) tip.lines[#tip.lines + 1] = text end, Show = function() end,
    Hide = function(self) self.owner = nil end, IsOwned = function(self, owner) return self.owner == owner end }
function GetServerTime() return second end
function CreateVector2D(x, y) return { x = x, y = y } end
-- (a zone's map in the world: map 1455 a square of 1000 yards with its top left at 100 north, 200 west)
C_Map = { GetWorldPosFromMapPos = function(map, at)
    if map ~= 1455 then return nil end
    return 0, { GetXY = function() return 100 - at.y * 1000, 200 - at.x * 1000 end }
end }
function GetTime() return clock end
local faction = "Horde"
function UnitFactionGroup() return faction end
local settings = { ["maps.dungeonPins"] = true, ["maps.taxiPins"] = false, ["maps.dockPins"] = true }
Polestar = { Get = function(path) return settings[path] end, Set = function(path, value) settings[path] = value end }
local ns, module, watch, events, on, printed = {}, nil, nil, {}, true, {}
function ns:NewModule() module = { db = {} } return module end
function ns:On(event, fn) events[event] = fn end
function ns:IsModuleEnabled() return on end
function ns.safecall(fn, ...) return fn(...) end
function ns.WatchTerrainMap(fn) watch = fn end
function ns:Print(s) printed[#printed + 1] = s end
assert(load(data, "MapMarksData"))("KuroKit", ns)
assert(load(src, "MapMarks"))("KuroKit", ns)
local view = { parent = Region(), zoom = 0.02, halfW = 500, halfH = 330, stamp = 1, top = 947, north = 0, west = 0 }
function view.At(cont, x, y)
    if cont ~= 0 and cont ~= 1 then return nil end
    return (view.west - y) * view.zoom, (x - view.north) * view.zoom
end
return {
    data = ns.MapMarks, module = module, frames = frames, tip = tip, settings = settings, printed = printed,
    enable = function() module.OnEnable(module) end,
    slash = function() module.OnSlash(module) end,
    show = function(north, west, zoom)
        view.north, view.west, view.zoom, view.stamp = north, west, zoom, view.stamp + 1
        watch(view)
    end,
    tick = function() watch(view) end,
    gone = function() watch(nil) end,
    time = function(s, c) second, clock = s, c end,
    login = function(enabled) on = enabled events.PLAYER_LOGIN() end,
    faction = function(name) faction = name end,
}
""", data, src)

routes = {route.path: route for route in env.data.routes.values()}
ferry = routes[303]
P = ferry.period


def up(kind_test):
    return [f for f in env.frames.values() if f.shown and kind_test(f)]


# Polestar's own marks: those that are on go off and are remembered.
env.enable()
assert env.settings["maps.dungeonPins"] is False and env.settings["maps.dockPins"] is False
assert sorted(env.module.db.polestar.keys()) == ["maps.dockPins", "maps.dungeonPins"]
print("1 ok: Polestar's dungeon and dock marks go off while the module is on, and are remembered")

# The ferry lies at Feathermoon for the first 30 s of its round (and its last 30): the clock says where it is.
stop1, stop2 = ferry.stops[1], ferry.stops[2]
env.time(1000 * P + 15, 100.0)                      # (15 s into a round; no tick seen yet: half a second on)
env.show(stop1[2], stop1[3], 0.5)
ships = up(lambda f: f.icon and f.icon.atlas == "Ships_GalleonA-Map")
here = [f for f in ships if abs(f.x) < 1 and abs(f.y) < 1]
assert len(here) == 1, [(round(f.x), round(f.y)) for f in ships]
ship = here[0]
assert ship.clicks is False, "a mark takes the map's clicks"
ship.OnEnter(ship)
assert list(env.tip.lines.values()) == ["Boat: Feathermoon - The Forgotten Coast", "At Feathermoon, leaves in 0:14"], \
    list(env.tip.lines.values())
ship.OnLeave(ship)
# (a dock's time beside it, from that zoom on)
docks = [f for f in env.frames.values() if f.shown and f.timer and abs(f.x) < 1 and abs(f.y) < 1]
assert len(docks) == 1 and docks[0].timer.shown and docks[0].timer.text == "0:14", docks[0].timer.text
docks[0].OnEnter(docks[0])
assert list(env.tip.lines.values()) == ["Feathermoon", "Boat to The Forgotten Coast", "Leaves in 0:14"]
docks[0].OnLeave(docks[0])
print("2 ok: a ship lies at its dock when its round says so; the dock's time and both tooltips say when it leaves")

# Under way: a minute in it is half a minute from the far dock, between the two; the server's second ticking
# over sets the clock's fraction.
env.time(1000 * P + 60, 145.0)
env.tick()
env.time(1000 * P + 61, 145.9)                      # (the tick: the fraction counts from here)
env.tick()
env.time(1000 * P + 61, 146.4)                      # (half a second later, the same server second)
env.tick()
ship.OnEnter(ship)
assert list(env.tip.lines.values())[1] == "Arrives at The Forgotten Coast in 0:29", list(env.tip.lines.values())
ship.OnLeave(ship)
there = ((ship.y / 0.5 + stop1[2]), (stop1[3] - ship.x / 0.5))
far = math.dist((stop1[2], stop1[3]), (stop2[2], stop2[3]))
assert 50 < math.dist(there, (stop1[2], stop1[3])) < far and math.dist(there, (stop2[2], stop2[3])) < far
print("3 ok: under way it is between its docks, and the tooltip counts down to the next one")

# No ship ever slides through a jump: sampled through each round, a step is a sail's or a jump.
check = lua.eval("""function(route)
    local worst, jumps = 0, 0
    for i = 1, #route.x do
        local j = i % #route.x + 1
        local far = math.sqrt((route.x[j] - route.x[i]) ^ 2 + (route.y[j] - route.y[i]) ^ 2)
        if route.cont[i] ~= route.cont[j] or far > route.step * 45 then jumps = jumps + 1
        elseif far > worst then worst = far end
    end
    return worst, jumps
end""")
for path, route in sorted(routes.items()):
    worst, jumps = check(route)
    assert worst <= route.step * 30 * 1.05 and 0 <= jumps <= 3, (path, worst, jumps)
    assert abs(len(route.x) * route.step - route.period) <= route.step, path
print("4 ok: every round is sailed at no more than a ship's speed, with at most a jump or two between continents")

# Which marks show: ships and docks always, doors from a continent's view, flight masters closer; your side's.
env.show(0, 0, 0.02)
flights = lambda f: f.icon and f.icon.atlas and f.icon.atlas.startswith("TaxiNode_")      # noqa: E731
doors = lambda f: f.icon and f.icon.atlas in ("Dungeon", "Raid")            # noqa: E731
assert not up(flights) and not up(doors) and up(lambda f: f.icon and f.icon.atlas == "FlightMasterFerry")
env.show(-7500, -1100, 0.05)                        # (Blackrock Mountain, a continent's view)
assert len(up(doors)) >= 3 and not up(flights)
env.show(1677.6, -4315.7, 0.2)                      # (Orgrimmar)
mine = up(flights)
assert len(mine) >= 1 and all(abs(f.x) <= 500 + 18 for f in mine)
assert all(f.icon.atlas in ("TaxiNode_Horde", "TaxiNode_Neutral") for f in mine), [f.icon.atlas for f in mine]
# (a new dungeon: its spot on a zone's map, placed in the world by the game; its levels in the tooltip)
env.show(100 - 0.479 * 1000, 200 - 0.277 * 1000, 0.3)
hall = [f for f in up(doors) if abs(f.x) < 1 and abs(f.y) < 1]
assert len(hall) == 1, [(round(f.x), round(f.y)) for f in up(doors)]
hall[0].OnEnter(hall[0])
assert list(env.tip.lines.values()) == ["The Hall of Thanes", "Dungeon, levels 13-18"], list(env.tip.lines.values())
hall[0].OnLeave(hall[0])
env.gone()
assert not up(lambda f: f.icon)
horde = sum(1 for at in env.data.flights.values() if at[5] in ("H", "N"))
alliance = sum(1 for at in env.data.flights.values() if at[5] in ("A", "N"))
assert 25 <= horde <= 50 and 25 <= alliance <= 50, (horde, alliance)
print("5 ok: doors from a continent's view, flight masters closer in and only your side's; all gone with the map")

env.slash()
assert any("Feathermoon" in line for line in env.printed.values()), list(env.printed.values())[:3]
env.login(False)
assert env.settings["maps.dungeonPins"] is True and env.settings["maps.dockPins"] is True
assert env.settings["maps.taxiPins"] is False and env.module.db.polestar is None
print("6 ok: /kk mapmarks lists the routes; with the module off, Polestar's marks are put back as they were")
