"""Runs KuroKit's Dungeon Card against a pretend Polestar: a door's name opens its dungeon (two behind one door),
the bosses in order with their loot, a boss's notes unfolded by a click, the group's role first; inside, a boss's
death ticks it off and unfolds the next, and the dungeon's map is up with its marks numbered as the card numbers
the bosses (a mark's click unfolds its boss); outside its "Map" button; closing it inside keeps it closed for that
visit. Loads Modules/MapCard.lua and Modules/DungeonMap.lua from beside the module."""
import os
import sys

import lupa

module = open(sys.argv[1], encoding="utf-8").read()
data = open(sys.argv[2], encoding="utf-8").read() if len(sys.argv) > 2 else None
here = os.path.dirname(sys.argv[1])
mapcard = open(os.path.join(here, "MapCard.lua"), encoding="utf-8").read()
dungeonmap = open(os.path.join(here, "DungeonMap.lua"), encoding="utf-8").read()
lua = lupa.LuaRuntime(unpack_returned_tuples=True)
env = lua.execute(r"""return function(src, data, mapcard, dungeonmap)
local frames = {}
local function Region(kind)
    local f = { shown = true, kind = kind, scripts = {}, height = 0, scroll = 0 }
    setmetatable(f, { __index = function(_, k)
        if type(k) == "string" and k:match("^[A-Z]") then return function() end end
    end })
    function f:Show() self.shown = true end
    function f:Hide() self.shown = false end
    function f:SetShown(on) self.shown = on and true or false end
    function f:IsShown() return self.shown end
    function f:SetText(s) self.text = s end
    function f:GetText() return self.text end
    function f:SetTextColor(r, g, b) self.color = { r, g, b } end
    function f:GetStringHeight() return 12 end
    function f:GetStringWidth() return 40 end
    function f:SetHeight(h) self.height = h end
    function f:GetHeight() return self.height ~= 0 and self.height or 600 end
    function f:SetSize(w, h) self.width, self.height = w, h end
    function f:SetWidth(w) self.width = w end
    function f:GetWidth() return self.width or 900 end
    function f:CreateMaskTexture() return Region("mask") end
    function f:GetEffectiveScale() return 1 end
    function f:GetLeft() return 0 end
    function f:GetTop() return 600 end
    function f:SetPoint(a, rel, b, x, y) self.at = { a, rel, b, x, y } end
    function f:GetFrameLevel() return 5 end
    function f:SetScript(name, fn) self.scripts[name] = fn end
    function f:GetScript(name) return self.scripts[name] end
    function f:HookScript(name, fn) self.scripts[name] = fn end
    function f:CreateFontString() local t = Region("text") frames[#frames + 1] = t return t end
    function f:CreateTexture() return Region("texture") end
    function f:SetFontString(fs) self.fs = fs end
    function f:GetFontString() return self.fs end
    function f:GetVerticalScroll() return self.scroll end
    function f:SetVerticalScroll(v) self.scroll = v end
    function f:SetTexture(t) self.texture = t end
    return f
end
function CreateFrame(kind, name, parent, template)
    local f = Region(kind)
    f.template = template
    frames[#frames + 1] = f
    return f
end
function hooksecurefunc(t, name, fn)
    local old = t[name]
    t[name] = function(...) local r = old(...) fn(...) return r end
end
function strsplit(sep, s)
    local out = {}
    for part in (s .. sep):gmatch("(.-)" .. sep:gsub("%-", "%%-")) do out[#out + 1] = part end
    return table.unpack(out)
end
WorldMapFrame = Region("map")
WorldMapFrame.ScrollContainer = Region("sc")
WorldMapFrame.ScrollContainer.height = 600
WorldMapFrame.shown = false
GameTooltip = Region("tip")
ITEM_QUALITY_COLORS = { [2] = { r = 0, g = 1, b = 0 }, [3] = { r = 0, g = 0.4, b = 1 } }
C_Item = {
    GetItemIconByID = function(id) return 1000 + id end,
    GetItemQualityByID = function(id) return id % 2 == 0 and 2 or 3 end,
    GetItemInfo = function() return nil end,
}
C_QuestLog = { GetLogIndexForQuestID = function(id) return id == 501 and 4 or nil end }
C_Timer = { After = function(_, fn) fn() end }
function UnitFactionGroup() return "Alliance" end
local role = "NONE"
function UnitGroupRolesAssigned() return role end
local where
function UnitPosition() if where then return where[1], where[2], where[3] end end
function time() return 5000 end
function GetCursorPosition() return 300, 300 end
StaticPopupDialogs, OKAY = {}, "Okay"
local shared
function StaticPopup_Show(name, text, _, data) shared = { name = name, text = text, data = data } end
C_AddOns = { GetAddOnMetadata = function() return "0.13.0" end }
local inside, instanceID = false, 0
function IsInInstance() return inside, inside and "party" or "none" end
function GetInstanceInfo() return "x", "party", 1, "", 5, 0, false, instanceID end
local now = 100
function GetTime() return now end
function InCombatLockdown() return false end
function ToggleWorldMap() WorldMapFrame.shown = true end
local deathGuid
function CombatLogGetCurrentEventInfo() return 0, "UNIT_DIED", false, "", "", 0, 0, deathGuid end

local opened, guided
Polestar = { Dungeons = {} }
local D = Polestar.Dungeons
local info = {
    zf = { key = "zf", name = "Zul'Farrak", kind = "dungeon", minLevel = 44, maxLevel = 54, zoneName = "Tanaris" },
    aq20 = { key = "aq20", name = "Ruins of Ahn'Qiraj", kind = "raid", minLevel = 60 },
    aq40 = { key = "aq40", name = "Ahn'Qiraj Temple", kind = "raid", minLevel = 60 },
    hot = { key = "hot", name = "The Hall of Thanes", kind = "dungeon", minLevel = 13, maxLevel = 18 },
}
local bosses = {
    zf = {
        { name = "Antu'sul", npc = 8127, level = 48, loot = { 9640, 9641 } },
        { name = "Witch Doctor Zum'rah", npc = 7271, level = 46, loot = { 18082 } },
        { name = "Zerillis", npc = 10082, level = 45, role = "rare", loot = {} },
        { name = "Chief Ukorz Sandscalp", npc = 7267, level = 48, loot = {} },
    },
    aq20 = { { name = "Kurinnaxx", npc = 15348, level = 9999, loot = {} } },
    aq40 = { { name = "The Prophet Skeram", npc = 15263, level = 9999, loot = {} } },
    hot = { { name = "Faldrim Anvilmar", npc = 261306, loot = {} }, { name = "Plunder", npc = 261311, loot = {} } },
}
function D.Get(key) return info[key] end
function D.Bosses(key) return bosses[key] or {} end
function D.BestAt(key) return key == "zf" and 45 or nil end
function D.ForMap(id) return id == 209 and "zf" or id == 3065 and "hot" or nil end
function D.Find(text)
    for key, i in pairs(info) do if i.name == text or i.name:find(text, 1, true) then return key end end
end
function D.Quests(key) return key == "zf" and { { id = 501 }, { id = 502 }, { id = 503 } } or {} end
function D.Open(key) opened = key end
function D.GuideTo(key) guided = key end

local events, ns, kept, printed = {}, {}, nil, {}
function ns:NewModule() kept = {} return kept end
function ns.safecall(f, ...) return f(...) end
function ns:On(event, fn) events[event] = events[event] or {} table.insert(events[event], fn) end
function ns:Off(event, fn)
    local list = events[event] or {}
    for i = #list, 1, -1 do if list[i] == fn then table.remove(list, i) end end
end
function ns:IsModuleEnabled() return true end
function ns:Print(s) printed[#printed + 1] = s end
if data then assert(load(data, "DungeonTactics"))("KuroKit", ns) end
ns.DungeonMaps = { [209] = { key = "zf", floors = { { name = "Zul'Farrak", w = 1002, h = 668, tw = 256, th = 256,
    cols = 4, rows = 3, tiles = { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12 }, boxes = {} } },
    pins = { { floor = 1, x = 0.5, y = 0.5, boss = "Antu'sul" }, { floor = 1, x = 0.2, y = 0.3,
        boss = "Witch Doctor Zum'rah" } } } }
function unpack(t) return table.unpack(t) end
-- (a dungeon drawn from minimap pictures: tiles 31-32 east, 30-31 south)
ns.DungeonMaps[3065] = { key = "hot", floors = { { name = "The Hall of Thanes", minimap = true,
    region = { 31.4, 30.75, 32.6, 32.3 }, tiles = { [31 * 64 + 30] = 1, [32 * 64 + 30] = 2, [31 * 64 + 31] = 3,
    [32 * 64 + 31] = 4, [31 * 64 + 32] = 5, [32 * 64 + 32] = 6 } } }, pins = {} }
assert(load(mapcard, "MapCard"))("KuroKit", ns)
assert(load(dungeonmap, "DungeonMap"))("KuroKit", ns)
ns.DungeonTactics = ns.DungeonTactics or {}
ns.DungeonTactics.zf = ns.DungeonTactics.zf or {}
ns.DungeonTactics.zf["Witch Doctor Zum'rah"] = { "Kill him fast; zombies rise from the graves.",
    tank = "Pick up the zombies.", heal = "Stay out of the graveyard.", dps = "Interrupt Shadow Bolt." }
assert(load(src, "DungeonCard"))("KuroKit", ns)
kept.db = {}
kept:OnEnable()

local function fire(event, ...) for _, fn in ipairs(events[event] or {}) do fn(event, ...) end end
local function shown(kind)
    local out = {}
    for _, f in ipairs(frames) do
        if f.shown and type(f.text) == "string" and f.text ~= "" and (not kind or f.kind == kind) then out[#out + 1] = f.text end
    end
    return out
end
local function heads()
    local out = {}
    for _, f in ipairs(frames) do
        if f.kind == "Button" and f.shown and f.name and f.name.text then out[#out + 1] = f end
    end
    return out
end
local function icons()
    local out = {}
    for _, f in ipairs(frames) do
        if f.kind == "Button" and f.shown and f.icon and f.item then out[#out + 1] = f end
    end
    return out
end
local function pins()
    local out = {}
    for _, f in ipairs(frames) do
        if f.kind == "Button" and f.shown and f.boss and f.text then out[#out + 1] = f end
    end
    return out
end
local function button(text)
    for _, f in ipairs(frames) do
        if f.kind == "Button" and f.fs and f.text == text then return f end
    end
end
return {
    ns = ns, fire = fire, shown = shown, heads = heads, icons = icons, printed = printed, module = kept,
    pins = pins, button = button,
    opened = function() return opened end, guided = function() return guided end,
    role = function(r) role = r end,
    enter = function(id) inside, instanceID = id ~= nil, id or 0 fire("PLAYER_ENTERING_WORLD") end,
    die = function(guid) deathGuid = guid fire("COMBAT_LOG_EVENT_UNFILTERED") end,
    mapShow = function() WorldMapFrame.shown = true WorldMapFrame.scripts.OnShow() end,
    later = function(s) now = now + s end,
    shared = function() return shared end,
    wheel = function(delta)
        for _, f in ipairs(frames) do
            if f.scripts.OnMouseWheel and f.scripts.OnMouseDown then f.scripts.OnMouseWheel(f, delta) end
        end
    end,
    click = function()
        for _, f in ipairs(frames) do
            if f.scripts.OnMouseUp and f.scripts.OnMouseDown then
                f.scripts.OnMouseDown(f, "LeftButton")
                f.scripts.OnMouseUp(f, "LeftButton")
            end
        end
    end,
    rightclick = function()
        for _, f in ipairs(frames) do
            if f.scripts.OnMouseUp and f.scripts.OnMouseDown then f.scripts.OnMouseUp(f, "RightButton") end
        end
    end,
    stand = function(x, y, z) where = x and { x, y, z } or nil end,
    close = function()
        for _, f in ipairs(frames) do if f.template == "UIPanelCloseButton" then f.scripts.OnClick() end end
    end,
    card = function()
        for _, f in ipairs(frames) do if f.template == "TooltipBackdropTemplate" then return f end end
    end,
}
end
""")(module, data, mapcard, dungeonmap)


def joined():
    return " | ".join(env.shown().values())


# 1: a door's name -> the card, bosses in order, loot icons with their quality, nothing unfolded outside
assert env.ns.DungeonCardOpen("Zul'Farrak") is True
text = joined()
assert "Zul'Farrak" in text and "Dungeon, levels 44-54, best at 45 - Tanaris" in text, text
names = [h.name.text for h in env.heads().values()]
assert names == ["1. Antu'sul", "2. Witch Doctor Zum'rah", "3. Zerillis", "4. Chief Ukorz Sandscalp"], names
assert [h.right.text for h in env.heads().values()][2] == "rare, lvl 45"
items = sorted(b.item for b in env.icons().values())
assert items == [9640, 9641, 18082], items
assert "Kill him fast" not in text, "notes unfolded outside the dungeon"
assert "Quests: 1 in your log, 3 in all" in text, text
assert env.card().shown
print("1 ok: a door opens its card: bosses in order, their loot, the quests; nothing unfolded outside")

# 2: a click unfolds a boss's notes, every role's line; the group's role first
zum = [h for h in env.heads().values() if "Zum'rah" in h.name.text][0]
zum.scripts["OnClick"]()
text = joined()
assert "Kill him fast" in text and "Tank:|r Pick up the zombies." in text, text
env.role("HEALER")
zum = [h for h in env.heads().values() if "Zum'rah" in h.name.text][0]
zum.scripts["OnClick"]()
zum = [h for h in env.heads().values() if "Zum'rah" in h.name.text][0]
zum.scripts["OnClick"]()
order = [s for s in env.shown("text").values() if ":|r" in s]
assert order[0].startswith("|cff6fe07aHealer:|r"), order
print("2 ok: a click unfolds a boss's notes, the role the group gave you first")

# 3: two dungeons behind one door: the first, and the other one a click away
env.role("NONE")
env.ns.DungeonCardOpen("Ruins of Ahn'Qiraj / Ahn'Qiraj Temple")
text = joined()
assert "Ruins of Ahn'Qiraj" in text and "Also: Ahn'Qiraj Temple" in text, text
other = [f for f in env.heads().values()]
assert [h.name.text for h in other] == ["1. Kurinnaxx"]
print("3 ok: two dungeons behind one door: the first shows, the other is offered")

# 4: inside: the card opens with the map, the next boss unfolded; a death ticks it off and unfolds the next
env.enter(209)
env.mapShow()
names = [h.name.text for h in env.heads().values()]
assert names[0] == "1. Antu'sul", names
env.die("Creature-0-1-209-1-8127-0000ABCD")
names = [h.name.text for h in env.heads().values()]
assert "ReadyCheck-Ready" in names[0], names
assert "Kill him fast" in joined(), "the next boss wasn't unfolded"
assert "Way there" not in joined(), "the way there offered inside"
assert env.ns.DungeonMapShown() == "zf", "the map isn't up inside"
marks = {p.boss: p.text.text for p in env.pins().values()}
assert marks == {"Antu'sul": 1, "Witch Doctor Zum'rah": 2}, marks
print("4 ok: inside, the map is up with its marks numbered; a boss's death ticks it off and the next boss unfolds")

# 4b: a mark's click unfolds its boss; outside, the Map button brings the map and takes it away
env.ns.DungeonCardOpen("Zul'Farrak")
mark = [p for p in env.pins().values() if p.boss == "Witch Doctor Zum'rah"][0]
mark.scripts["OnClick"](mark)
assert "Kill him fast" in joined()
env.enter(None)
env.ns.DungeonMapHide()
env.ns.DungeonCardOpen("Zul'Farrak")
assert env.ns.DungeonMapShown() is None, "the map came up outside by itself"
env.button("Map").scripts["OnClick"](env.button("Map"))
assert env.ns.DungeonMapShown() == "zf"
env.button("Hide map").scripts["OnClick"](env.button("Hide map"))
assert env.ns.DungeonMapShown() is None
env.enter(209)
print("4b ok: a mark's click unfolds its boss; outside, the Map button shows and hides the map")

# 5: closed inside stays closed this visit; a long while outside forgets the kills
card = env.card()
env.module.OnSlash(env.module, "")
assert any("inside: zf" in p for p in env.printed.values())
env.close()
assert not card.shown
env.mapShow()
assert not card.shown, "closed inside, but it came back with the map"
env.enter(None)
env.later(20 * 60)
env.enter(209)
env.mapShow()
names = [h.name.text for h in env.heads().values()]
assert "ReadyCheck" not in names[0], "kills kept after a long while outside"
print("5 ok: closed inside stays closed for the visit; back after a long while, the kills start over")

# 6: a dungeon drawn from minimap pictures; where the game says where you are, a boss's death keeps its spot,
# and its mark is on the map from then on
env.enter(None)
env.later(20 * 60)
# (tile x 32 - y / 533.33 = 32.0, tile y 32 - x / 533.33 = 31.5: inside the region)
env.stand(266.7, 0.0, 10.0)
env.enter(3065)
env.mapShow()
assert env.ns.DungeonMapShown() == "hot"
assert len(list(env.pins().values())) == 0, "a mark before any spot was known"
env.die("Creature-0-1-3065-1-261311-0000ABCD")
spot = env.module.db.spots["hot"]["Plunder"]
assert (spot.x, spot.y) == (266.7, 0.0), (spot.x, spot.y)
marks = {p.boss: p.text.text for p in env.pins().values()}
assert marks == {"Plunder": 2}, marks
mark = [p for p in env.pins().values()][0]
x, y = mark.at[4], mark.at[5]
assert x > 0 and y < 0, (x, y)
print("6 ok: a minimap-drawn floor; a boss's death where the game says where you are keeps its spot, marked")

# 7: the wheel zooms round the cursor (the marks spread out from it), a right-click shows the map whole again
before = mark.at[4]
env.wheel(1)
env.wheel(1)
after = [p for p in env.pins().values()][0].at[4]
assert after != before, "the wheel didn't zoom"
env.rightclick()
assert [p for p in env.pins().values()][0].at[4] == before, "a right-click didn't show it whole again"
print("7 ok: the wheel zooms the map round the cursor; a right-click shows it whole again")

# 8: a mark set by hand: right-click a boss on the card, click on the map; right-click the mark takes it away
head = [h for h in env.heads().values() if "Faldrim" in h.name.text][0]
head.scripts["OnClick"](head, "RightButton")
env.click()
placed = env.module.db.placed["hot"]["Faldrim Anvilmar"]
assert 0 <= placed.x <= 1 and 0 <= placed.y <= 1 and placed.floor == 1, (placed.x, placed.y)
marks = {p.boss: p.text.text for p in env.pins().values()}
assert marks.get("Faldrim Anvilmar") == 1, marks
mine = [p for p in env.pins().values() if p.boss == "Faldrim Anvilmar"][0]
mine.scripts["OnClick"](mine, "RightButton")
assert "Faldrim Anvilmar" not in env.module.db.placed["hot"]
assert "Faldrim Anvilmar" not in {p.boss for p in env.pins().values()}
print("8 ok: a boss's mark set by hand (right-click on the card, click on the map) and taken away again")

# 9: sharing: every spot set by hand and every learned one the data has no mark for, as one line; no names of players
head = [h for h in env.heads().values() if "Faldrim" in h.name.text][0]
head.scripts["OnClick"](head, "RightButton")
env.click()
env.module.OnSlash(env.module, "share")
line = env.shared().data
assert line.startswith("KuroKit boss spots 1 (v0.13.0): "), line
assert "hot~Faldrim Anvilmar~p~1~" in line and "hot~Plunder~d~266.7~0.0~10.0" in line, line
assert "Boss spots form" in env.shared().text
print("9 ok: /kk dungeoncard share gives the spots set by hand and those learned as one line to copy")

# 10: a dungeon drawn with another's maps (a layout): one texture a floor, the credit under it; marks set by hand on
# the maps it had before are set aside (not shown, not shared), and spots in the world aren't shared for it
lua.execute("""return function(ns) ns.DungeonMaps[3065] = { key = "hot", layout = "art1",
    credit = "Map: someone, somewhere", floors = { { name = "The Hall of Thanes", w = 3000, h = 2000,
    art = "Interface\\\\AddOns\\\\KuroKit\\\\Media\\\\Dungeons\\\\HallOfThanes" } },
    pins = { { floor = 1, x = 0.4, y = 0.6, boss = "Plunder" } } } end""")(env.ns)
env.ns.DungeonMapHide()
env.enter(3065)
env.mapShow()
assert env.ns.DungeonMapShown() == "hot"
marks = {p.boss: p.text.text for p in env.pins().values()}
assert marks == {"Plunder": 2}, marks   # (Faldrim's, set on the old maps: set aside)
assert "Map: someone, somewhere" in joined(), joined()
env.module.OnSlash(env.module, "share")
said = list(env.printed.values())
assert "no boss spots to share yet" in said[-1], said[-1]   # (Faldrim's old mark and Plunder's spot: not shared)
head = [h for h in env.heads().values() if "Faldrim" in h.name.text][0]
head.scripts["OnClick"](head, "RightButton")
env.click()
assert env.module.db.placed["hot"]["Faldrim Anvilmar"].layout == "art1"
assert {p.boss for p in env.pins().values()} == {"Plunder", "Faldrim Anvilmar"}
env.module.OnSlash(env.module, "share")
line = env.shared().data
assert "hot~Faldrim Anvilmar~p~1~" in line and line.split("hot~Faldrim Anvilmar~p~1~")[1].split(";")[0].endswith(
    "~art1"), line
assert "hot~Plunder~d~" not in line, line
print("10 ok: a drawn map: its credit shown, old marks set aside, new ones and the share line carry its layout")
