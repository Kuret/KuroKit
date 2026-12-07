"""Runs KuroKit's Zone Progress against a pretend Polestar: the quests sorted by zone over frames; those not for you
(another side, class, a profession), repeatable ones and a breadcrumb another closed left out; done, in your log, open
and later counted; the note for the map's names; the card's groups by level; a click points Polestar's arrow at the
giver; a hand-in counts again."""
import sys

import lupa

src = open(sys.argv[1], encoding="utf-8").read()
mapcard = open(sys.argv[1].replace("ZoneProgress.lua", "MapCard.lua"), encoding="utf-8").read()
lua = lupa.LuaRuntime(unpack_returned_tuples=True)
env = lua.execute(r"""return function(src, mapcard)
local frames = {}
local function Region(kind)
    local f = { shown = true, kind = kind, scripts = {}, height = 0, scroll = 0 }
    setmetatable(f, { __index = function(_, k)
        if type(k) == "string" and k:match("^[A-Z]") then return function() end end
    end })
    function f:Show() self.shown = true end
    function f:Hide() self.shown = false end
    function f:IsShown() return self.shown end
    function f:SetText(s) self.text = s end
    function f:SetTextColor(r, g, b) self.color = { r, g, b } end
    function f:SetHeight(h) self.height = h end
    function f:SetSize(w, h) self.width, self.height = w, h end
    function f:GetHeight() return self.height end
    function f:GetFrameLevel() return 5 end
    function f:SetScript(name, fn) self.scripts[name] = fn end
    function f:CreateFontString() local t = Region("text") frames[#frames + 1] = t return t end
    function f:CreateTexture() return Region("texture") end
    function f:GetVerticalScroll() return self.scroll end
    function f:SetVerticalScroll(v) self.scroll = v end
    return f
end
function CreateFrame(kind, name, parent, template)
    local f = Region(kind)
    f.template = template
    frames[#frames + 1] = f
    return f
end
WorldMapFrame = Region("map")
WorldMapFrame.ScrollContainer = Region("sc")
WorldMapFrame.ScrollContainer.height = 600
GameTooltip = Region("tip")
local tickers = {}
C_Timer = {
    After = function(_, fn) fn() end,
    NewTicker = function(_, fn)
        local t = { live = true }
        function t:Cancel() self.live = false end
        tickers[#tickers + 1] = { t = t, fn = fn }
        return t
    end,
}
local done, log = { [1] = true, [9] = true }, { [2] = true }
C_QuestLog = {
    IsQuestFlaggedCompleted = function(id) return done[id] or false end,
    GetLogIndexForQuestID = function(id) return log[id] and 1 or nil end,
}
C_Map = { GetMapInfo = function(id) return { name = id == 1429 and "Elwynn Forest" or "Westfall" } end }
function UnitLevel() return 10 end
function GetQuestDifficultyColor() return { r = 1, g = 1, b = 0 } end

local quests = {
    [1] = { id = 1, title = "Done one", level = 2, zone = 1429 },
    [2] = { id = 2, title = "In the log", level = 4, zone = 1429 },
    [3] = { id = 3, title = "Open now", level = 5, zone = 1429, start = { npc = { 100 } } },
    [4] = { id = 4, title = "After open now", level = 6, zone = 1429, pre = { 3 } },
    [5] = { id = 5, title = "Too high", level = 14, minLevel = 12, zone = 1429 },
    [6] = { id = 6, title = "Horde only", level = 5, zone = 1429, side = "H" },
    [7] = { id = 7, title = "Again and again", level = 5, zone = 1429, repeatable = true },
    [8] = { id = 8, title = "Breadcrumb", level = 5, zone = 1429, closedBy = { 9 } },
    [9] = { id = 9, title = "The other way", level = 5, zone = 1436 },
    [10] = { id = 10, title = "Needs a profession", level = 5, zone = 1429, skill = 164 },
}
local guided
Polestar = { Codex = {}, Lookup = {}, Dungeons = {} }
local C, L = Polestar.Codex, Polestar.Lookup
function C.IsLoaded() return true end
function C.Each(kind, fn) for id = 1, 10 do fn(id, quests[id].title) end end
function C.Quest(id) return quests[id] end
function C.Npc(id) return id == 100 and { name = "Marshal", spawns = { { map = 1436, x = 1, y = 1 },
    { map = 1429, x = 42.1, y = 65.5 } } } or nil end
function C.Object() return nil end
function L.PlayerInfo() return { code = "A", level = 10 } end
function L.QuestBlock(q, p)
    if q.side and q.side ~= p.code then return "faction" end
    if q.skill then return "profession" end
    if q.minLevel and q.minLevel > p.level then return "level" end
    if done[q.id] then return "done" end
end
function Polestar.Dungeons.GuideToPoint(point, label) guided = { point = point, label = label } end

local events, ns, kept, printed = {}, {}, nil, {}
function ns:NewModule() kept = {} return kept end
function ns.safecall(f, ...) return f(...) end
function ns:On(event, fn) events[event] = events[event] or {} table.insert(events[event], fn) end
function ns:IsModuleEnabled() return true end
function ns:Print(s) printed[#printed + 1] = s end
local stale = 0
function ns.TerrainNotesStale() stale = stale + 1 end
assert(load(mapcard, "MapCard"))("KuroKit", ns)
assert(load(src, "ZoneProgress"))("KuroKit", ns)
kept.db = {}
kept:OnEnable()
local function shown()
    local out = {}
    for _, f in ipairs(frames) do if f.shown and type(f.text) == "string" and f.text ~= "" then out[#out + 1] = f.text end end
    return out
end
return {
    ns = ns, printed = printed, module = kept,
    tick = function() for _, t in ipairs(tickers) do if t.t.live then t.fn() end end end,
    stale = function() return stale end,
    guided = function() return guided end,
    shown = shown,
    finish = function(id) done[id] = true log[id] = nil for _, fn in ipairs(events.QUEST_TURNED_IN) do fn() end end,
    rows = function()
        local out = {}
        for _, f in ipairs(frames) do
            if f.kind == "Button" and f.shown and f.quest then out[#out + 1] = f end
        end
        return out
    end,
}
end
""")(src, mapcard)

extra = env.ns.TerrainZoneExtra
assert extra.Note(1429) is None, "a note before the quests were sorted"
env.tick()
assert env.stale() == 1, "the names weren't told the notes are there"
note = extra.Note(1429)
assert note.endswith("1/5|r"), note
print("1 ok: sorted over frames; another side's, a profession's, repeatable and a closed breadcrumb don't count")

extra.Click(1429)
text = " | ".join(env.shown().values())
assert "Elwynn Forest" in text and "Quests: 1 of 5 done" in text, text
for part in ("In your log (1)", "Open now (1)", "Later (2)"):
    assert part in text, (part, text)
later = [r.text.text for r in env.rows().values()]
assert later == ["In the log", "Open now", "After open now", "Too high"], later
print("2 ok: the card lists the zone's quests: in your log, open now, later, by level")

row = [r for r in env.rows().values() if r.text.text == "Open now"][0]
row.scripts["OnClick"](row)
g = env.guided()
assert g.point.map == 1429 and g.point.x == 42.1 and g.label == "Marshal", g
print("3 ok: a click points Polestar's arrow at the giver, in this zone")

env.finish(2)
assert extra.Note(1429).endswith("2/5|r")
env.module.OnSlash(env.module)
assert any("10 quests" not in p and "quests in" in p for p in env.printed.values()), list(env.printed.values())
print("4 ok: a hand-in counts again")
