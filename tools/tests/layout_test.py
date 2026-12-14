"""Runs KuroKit's Polestar skin and layout against a pretend Polestar: regions that keep their anchors (and
refuse anchor rings, as the game does), and Polestar's own passes over them played by hand.

The pretend Polestar is 0.4.5: it has the hooks guideHere, guideJourney and cardLayout and the Journey among the
window's parts (and says so through Theme.HasCapability): the layout takes those, reads nothing of the Journey's
own table and follows none of Polestar's own functions. A second argument "hooks" is still taken; it changes
nothing."""
import sys

import lupa

src = open(sys.argv[1], encoding="utf-8").read()
lua = lupa.LuaRuntime(unpack_returned_tuples=True)

HARNESS = r"""
local src = ...
local function Region(width, right)
    local f = { points = {}, shown = true, width = width or 0, justify = "LEFT", right = right, alpha = 1 }
    setmetatable(f, { __index = function(_, k)
        -- (a method the pretend region lacks is an error; a part it doesn't have is nil, as in the game)
        if type(k) == "string" and (k:match("^Set") or k:match("^Get") or k:match("^Is") or k:match("^Clear")
            or k:match("^Create") or k:match("^Hook") or k == "Show" or k == "Hide") then
            error("the pretend region has no " .. k, 2)
        end
    end })
    function f:SetPoint(point, rel, relPoint, x, y)
        local function hangsOn(a, b, depth)
            if a == b then return true end
            if depth > 20 or type(a) ~= "table" or not a.points then return false end
            for _, p in ipairs(a.points) do
                if hangsOn(p[2], b, depth + 1) then return true end
            end
            return false
        end
        assert(not hangsOn(rel, self, 0), "an anchor to a region that hangs on this one")
        for i, p in ipairs(self.points) do
            if p[1] == point then
                -- (moved sideways: its right end goes along; a region with two anchors moves once)
                if self.right and p[2] == rel and i == 1 then self.right = self.right + (x - p[4]) end
                p[2], p[3], p[4], p[5] = rel, relPoint, x, y
                return
            end
        end
        self.points[#self.points + 1] = { point, rel, relPoint, x, y }
    end
    function f:ClearAllPoints() self.points = {} end
    function f:GetNumPoints() return #self.points end
    function f:GetPoint(i) local p = self.points[i] if p then return p[1], p[2], p[3], p[4], p[5] end end
    function f:SetJustifyH(j) self.justify = j end
    function f:SetWordWrap() end
    function f:SetFont(file, size, flags) self.font = { file, size, flags } end
    function f:GetFont() if self.font then return self.font[1], self.font[2], self.font[3] end return "x", 12, "" end
    function f:SetTextColor(r, g, b) self.color = { r, g, b } end
    function f:SetText(s) self.text = s end
    function f:GetText() return self.text end
    function f:GetStringWidth() return #(self.text or "") * 6 end
    function f:GetUnboundedStringWidth() return #(self.text or "") * 6 end
    function f:GetWrappedWidth() return math.min(#(self.text or "") * 6, self.width > 0 and self.width or 1e9) end
    function f:SetWidth(w) self.width = w end
    function f:GetWidth() return self.width end
    function f:GetRight() return self.right end
    function f:GetTop() return self.top end
    function f:GetBottom() return self.bottom end
    function f:Show() self.shown = true end
    function f:Hide() self.shown = false end
    function f:IsShown() return self.shown end
    function f:IsVisible() return self.shown end -- (its parents aren't followed)
    function f:SetAlpha(a) self.alpha = a end
    function f:SetSize(w) self.width = w end
    function f:GetEffectiveScale() return 1 end
    function f:SetFrameLevel(l) self.level = l end
    function f:GetFrameLevel() return self.level or 3 end
    function f:HookScript(_, fn) self.hooked = fn end
    function f:GetChildren() return table.unpack(self.children or {}) end
    function f:SetClampRectInsets(l, r, t, b) self.clamp = { l, r, t, b } end
    function f:CreateFontString() return Region() end
    function f:GetStringHeight() return self.font and self.font[2] or 12 end
    function f:GetHeight() return self.height or 12 end
    function f:SetHeight(h) self.height = h end
    function f:SetShadowOffset(x, y) self.shadow = { x, y } end
    function f:SetShadowColor() end
    function f:GetShadowOffset() if self.shadow then return self.shadow[1], self.shadow[2] end return 0, 0 end
    function f:GetName() return nil end
    function f:GetJustifyH() return self.justify or "LEFT" end
    function f:GetScript() return self.leave end
    function f:GetParent() return self.parent end
    return f
end
local made = {}
function CreateFrame() local f = Region() made[#made + 1] = f return f end
UIParent = Region(2000, 2000)
local followed = {}
function hooksecurefunc(t, name, hook)
    followed[name] = true
    local orig = t[name]
    t[name] = function(...) local a = orig(...) hook(...) return a end
end
local settings = { ["ui.skin"] = "halo", ["ui.layout"] = "atlas", ["ui.fontOutline"] = "outline" }
local skins, layouts = {}, {}
Polestar = {
    Theme = {
        API_VERSION = 2,
        RegisterSkin = function(id, spec) skins[id] = spec return true end,
        RegisterLayout = function(id, spec) layouts[id] = spec return true end,
        SetLayout = function(id) settings["ui.layout"] = id return true end,
        SkinId = function() return settings["ui.skin"] end,
        LayoutId = function() return settings["ui.layout"] end,
        SkinInfo = function() return {} end,
        LayoutInfo = function() return {} end,
        GuideParts = function() return LiveParts end,
        OutlineFlags = function()
            return ({ outline = "OUTLINE", thick = "THICKOUTLINE" })[settings["ui.fontOutline"]] or ""
        end,
        HasCapability = function(name)
            return name == "guideParts.journey" or name == "surfaces.cardLayout"
        end,
    },
    -- (Polestar lays "While you're here" out by itself too, through this function of its own, and says so)
    UI = { GuideFrame = { LayoutHere = function() if PolestarLaysHereOut then PolestarLaysHereOut() end return 40 end },
        -- (and places its pop-up card by itself, laying it out its own way each time)
        ClassToast = { Place = function() if PolestarPlacesToast then PolestarPlacesToast() end end } },
    Set = function(path, value) settings[path] = value end,
    Get = function(path) return settings[path] end,
}
local ns, kept, printed = {}, nil, {}
function ns:NewModule() kept = { db = {} } return kept end
function ns:On() end
function ns:IsModuleEnabled() return true end
function ns.safecall(f, ...) return f(...) end
local soon = {}
C_Timer = { After = function(_, fn) soon[#soon + 1] = fn end,
    NewTicker = function(_, fn) ticker = fn return {} end }
local trackerHidden
function ns.TrackerCorner() return 1500, 900 end
function ns.SetTrackerHidden(hidden) trackerHidden = hidden end
function ns:Print(s) printed[#printed + 1] = s end
local barOn = {}
function ns.TrackerFont(kind)
    return { GetFont = function() return "friz.ttf", kind == "zone" and 16 or 13, "" end,
        GetShadowOffset = function() return 1, -1 end, GetShadowColor = function() return 0, 0, 0, 1 end }
end
function ns.TrackerColor(key) if key == "Header" then return 0.75, 0.61, 0 elseif key == "Complete" then return 0.6, 0.6, 0.6 end return 0.8, 0.8, 0.8 end
function ns.TrackerScale() return 1.2 end
function ns.TrackerZoneBar(frame, nameWidth, width, right)
    local bar = { name = nameWidth, width = width, right = right, shown = true, Hide = function(self) self.shown = false end }
    barOn[frame] = bar
    return bar
end
assert(load(src, "PolestarSkin"))("KuroKit", ns)
return { Region = Region, skins = skins, layouts = layouts, settings = settings, module = kept, printed = printed,
    bar = function(frame) return barOn[frame] end, ns = ns, followed = followed,
    holders = function() local out = {} for frame in pairs(barOn) do out[#out + 1] = frame end return out end,
    later = function() local due = soon soon = {} for _, fn in ipairs(due) do fn() end end,
    trackerHidden = function() return trackerHidden end }
"""

env = lua.execute("return function(...) " + HARNESS + " end")(src)
skin, layout = env.skins["kurokit"], env.layouts["kurokit"]
assert skin is not None and layout is not None, "the skin or the layout didn't register"
hooks = layout.hooks
# (Polestar's own functions for "While you're here" and the pop-up card as it made them, to compare with at 7b)
here_func = lua.globals().Polestar.UI.GuideFrame.LayoutHere
place_func = lua.globals().Polestar.UI.ClassToast.Place
# (the later hooks, which this Polestar has: an older one refuses a layout with a hook it doesn't know)
LATER = ["cardLayout", "guideHere", "guideJourney"]
assert sorted(hooks.keys()) == sorted(LATER + ["guideLayout", "guidePerson", "guidePlace", "guideRender", "guideRow",
                                               "guideShows", "guideTitle"]), sorted(hooks.keys())
assert hooks.guideShows("progressFoot") is False and hooks.guideShows("tip") is None
print("1 ok: the skin and the layout register with Polestar")

R = env.Region


def points(region):
    return [(p[1], p[3], p[4], p[5]) for p in (region.points[i + 1] for i in range(len(region.points)))]


def said():
    return list(env.printed.values())


# The window: 310 wide; its rows (300 wide) end 10 short of its right edge.
window, nav, person, body, goals = R(310, 310), R(310, 310), R(300, 300), R(310, 310), R(300, 300)
rows = []
for words, reserve in (("Accept Proof of Profit", 0), ("Kill Mudfin Warrior", 24)):
    row = R(300, 300)
    row.Text, row.Sub, row.Icon, row.Check = R(), R(), R(20), R(16)
    row.Text.SetPoint(row.Text, "TOPLEFT", row, "TOPLEFT", 30, -6)
    row.words, row.reserve = words, reserve
    rows.append(row)
# (Polestar's reward pick under the second row's lines: "Take <item> - best vendor value", its chevron made at
# the line's left once)
pick = R(270)
pick.Text, pick.Gain, pick.Chevron = R(), R(), R(10)
pick.Gain.Hide(pick.Gain)
pick.Chevron.Hide(pick.Chevron)
pick.Chevron.SetPoint(pick.Chevron, "LEFT", pick, "LEFT", 0, 0)
pick.Text.SetText(pick.Text, "Take Shinkicker Boots - best vendor value")
rows[1].psGearPick = pick
# (Polestar's line is 16 high, its words 11; the row as Polestar measured it, 60 high)
lua.execute("""local pick, row = ...
pick.height, row.height = 16, 60
function pick:GetHeight() return self.height end
function pick.Text:GetStringHeight() return 11 end
function row:GetHeight() return self.height end
function row:SetHeight(h) self.height = h end""", pick, rows[1])
nav.Title, nav.Steps, nav.Menu, nav.Skip = R(), R(80), R(20), R(40)
nav.Title.SetText(nav.Title, "Riverglades")
one, two = R(18), R(18)
two.Hide(two)
nav.psButtons = lua.table(one, two)
nav.Steps.SetPoint(nav.Steps, "LEFT", nav, "LEFT", 4, 0)
nav.Menu.SetPoint(nav.Menu, "RIGHT", nav, "RIGHT", -8, 0)
one.SetPoint(one, "RIGHT", nav.Menu, "LEFT", 0, 0)
two.SetPoint(two, "RIGHT", one, "LEFT", 0, 0)
nav.Skip.SetPoint(nav.Skip, "RIGHT", one, "LEFT", -2, 0)
nav.Title.SetPoint(nav.Title, "LEFT", nav.Steps, "RIGHT", 8, 0)
person.Name, person.Where, person.Why, person.Icon = R(), R(), R(), R(20)
person.Name.SetText(person.Name, "Ghostmaw |Tgroup:0:0|t")    # (a mark after the name: a group is advised)
tip, after = R(300, 300), R(310, 310)
tip.Text, after.Text, after.Count = R(240, 270), R(200, 212), R()
tip.Text.SetPoint(tip.Text, "TOPLEFT", tip, "TOPLEFT", 30, -6)
tip.Text.SetText(tip.Text, "North up the road")
tip.Toggle = R(18)
after.Text.SetPoint(after.Text, "LEFT", after, "LEFT", 12, 0)
here = R(300)
here.Panel, here.Edge, here.Label = R(), R(), R(96, 108)
here.Label.SetPoint(here.Label, "TOPLEFT", here, "TOPLEFT", 12, -9)
hrow = R(300, 300)
hrow.Icon, hrow.Text, hrow.Sub, hrow.Dist, hrow.Close = R(16), R(200), R(200), R(), R(18)
hrow.Text.SetText(hrow.Text, "Kill Jumbo Crawfish")
hrow.Sub.SetText(hrow.Sub, "Step 39")
hrow.Dist.SetText(hrow.Dist, "40 yd")
here.Label.bottom = -26
here.Rows = lua.table(hrow)
pace, other = R(300, 300), R(300)
pace.Text, pace.Rest, pace.Icon = R(250, 288), R(), R(12)
pace.Icon.SetPoint(pace.Icon, "LEFT", pace, "LEFT", 12, -1)
pace.Text.SetText(pace.Text, "On pace for level 44")
pace.Text.SetPoint(pace.Text, "LEFT", pace.Icon, "RIGHT", 7, 0)
pace.Text.SetPoint(pace.Text, "RIGHT", pace, "RIGHT", -12, 0)
pace.Rest.SetPoint(pace.Rest, "TOPLEFT", pace.Text, "BOTTOMLEFT", 0, -3)
body.children = lua.table(other, pace)
fold = R(300, 300)
fold.Text, fold.Icon, fold.Chevron = R(240), R(12), R(10)
fold.Text.SetText(fold.Text, "3 done")
fold.Icon.SetPoint(fold.Icon, "CENTER", fold, "TOPLEFT", 18, -12)
goals.Child = R(300)
goals.Child.children = lua.table(rows[0], rows[1], fold)
banner = R(310, 310)
banner.Fill, banner.Rule, banner.Icon, banner.Text, banner.Close = R(), R(), R(13), R(250, 283), R(24)
banner.Jump, banner.Later = R(60), R(50)
banner.Close.SetPoint(banner.Close, "TOPRIGHT", banner, "TOPRIGHT", -5, -3)
banner.Jump.Label, banner.Jump.Arrow, banner.Later.Label = R(), R(11), R()
banner.Jump.Label.SetPoint(banner.Jump.Label, "LEFT", banner.Jump, "LEFT", 0, 0)
banner.Jump.Arrow.SetPoint(banner.Jump.Arrow, "LEFT", banner.Jump.Label, "RIGHT", 3, 0)
banner.Later.Label.SetPoint(banner.Later.Label, "LEFT", banner.Later, "LEFT", 0, 0)
banner.Text.SetText(banner.Text, "Escort: Helping Hands")
banner.Icon.SetPoint(banner.Icon, "TOPLEFT", banner, "TOPLEFT", 12, -10)
banner.Text.SetPoint(banner.Text, "TOPLEFT", banner, "TOPLEFT", 33, -9)
# Along the way: a heading, a rule and two rows (a glyph, a text), laid out by Polestar from the window's left.
along = R(310, 310)
along.Label, along.Rule = R(120, 132), R()
along.Label.SetPoint(along.Label, "LEFT", along, "TOPLEFT", 12, -11)
along.Label.SetText(along.Label, "Along the way, until step 76")
arows = []
for words, top in (("Collect Beast Entrails 13/15", -24), ("Kill Eastsea Musketeer 3/10", -46)):
    arow = R(310, 310)
    arow.Icon, arow.Text = R(13), R(240, 270)
    arow.Text.SetPoint(arow.Text, "TOPLEFT", arow, "TOPLEFT", 42, -4)
    arow.Text.SetText(arow.Text, words)
    arow.top = top
    arows.append(arow)
along.children = lua.table(*arows)
parts = lua.table(window=window, rows=lua.table(*rows), nav=nav, person=person, tip=tip, after=after, here=here,
                  body=body, goals=goals, banner=banner, along=along)


def polestar_pass(text_x=None, render=False):
    """Polestar paints the rows (guideRow), lays the header out (guidePerson), measures the rows, then runs
    guideLayout; a full render runs guideRender after."""
    for row in rows:
        row.Text.SetText(row.Text, row.words)
        hooks.guideRow(row, None, lua.table(current=True))
    person.Name.SetPoint(person.Name, "TOPLEFT", person, "TOPLEFT", 30, -10)
    assert hooks.guidePerson(person, 284, 40) is None
    moved = text_x is not None and text_x != polestar_pass.x
    if moved:
        polestar_pass.x = text_x
    text_x = polestar_pass.x
    for row in rows:
        if moved:    # (a skin change: Polestar's own anchor is back, beside ours, at its new place)
            row.Text.SetPoint(row.Text, "TOPLEFT", row, "TOPLEFT", text_x, -6)
        right = 8 + row.reserve + (16 if row.Check.shown else 0)
        row.Text.SetWidth(row.Text, 300 - text_x - right)
        row.Sub.ClearAllPoints(row.Sub)
        row.Sub.SetPoint(row.Sub, "TOPLEFT", row.Text, "BOTTOMLEFT", 0, -2)
        if row.psGearPick is not None:  # (GearPick.Paint and .Measure: the words at the left, the line from the left)
            p = row.psGearPick
            p.Text.ClearAllPoints(p.Text)
            p.Text.SetPoint(p.Text, "LEFT", p.Chevron if p.Chevron.shown else p, "RIGHT" if p.Chevron.shown else "LEFT",
                            4 if p.Chevron.shown else 0, 0)
            p.ClearAllPoints(p)
            p.SetPoint(p, "TOPLEFT", row.Text, "BOTTOMLEFT", 0, -3)
            row.Sub.ClearAllPoints(row.Sub)
            row.Sub.SetPoint(row.Sub, "TOPLEFT", p, "BOTTOMLEFT", 0, -3)
            row.height = 60
        if row.Alt is not None:     # (a row's own button: Polestar puts it at the right each time)
            row.Alt.ClearAllPoints(row.Alt)
            if getattr(row, "altMid", False):   # (super compact, Polestar 0.5: on the row's middle)
                row.Alt.SetPoint(row.Alt, "RIGHT", row, "RIGHT", -4, 0)
            else:
                row.Alt.SetPoint(row.Alt, "TOPRIGHT", row, "TOPRIGHT", -4, -2)
    tip.Text.SetPoint(tip.Text, "TOPLEFT", tip, "TOPLEFT", 30, -6)
    tip.Text.right = 270
    tip.Toggle.SetPoint(tip.Toggle, "TOPLEFT", tip, "TOPLEFT", 10, -3)
    # (Polestar anchors the rows of While you're here, and its heading, anew on every pass)
    here.Label.ClearAllPoints(here.Label)
    here.Label.SetPoint(here.Label, "TOPLEFT", here, "TOPLEFT", 12, -9)
    here.Label.right = 108
    hrow.ClearAllPoints(hrow)
    hrow.SetPoint(hrow, "TOPLEFT", here, "TOPLEFT", 0, -24)
    hrow.Text.top = -31         # (the row's text stands 5 under the heading's: 9 short of the gap wanted)
    hrow.Text.right = 230
    hrow.Icon.ClearAllPoints(hrow.Icon)
    hrow.Icon.SetPoint(hrow.Icon, "CENTER", hrow, "TOPLEFT", 20, -16)
    hrow.Text.ClearAllPoints(hrow.Text)
    hrow.Text.SetPoint(hrow.Text, "TOPLEFT", hrow, "TOPLEFT", 30, -8)
    # (Polestar puts the notice's links under its text's left end on every pass)
    banner.Text.SetText(banner.Text, "Escort: Helping Hands\nOptional: the route doesn't need it.")
    for link, x in ((banner.Jump, 0), (banner.Later, 70)):
        link.ClearAllPoints(link)
        link.SetPoint(link, "TOPLEFT", banner.Text, "BOTTOMLEFT", x, -4)
    room = hooks.guideLayout(parts, 310, 120)
    if render:
        hooks.guideRender(None, parts)
    return room


polestar_pass.x = 30
for i in range(3):
    assert polestar_pass(render=(i == 0), text_x=(26 if i == 2 else None)) == 24
a, b = rows
assert a.Text.text == "- Accept Proof of Profit" and not a.Icon.shown and not a.Check.shown
assert abs(a.Text.font[2] - 15.6) < 1e-6 and abs(a.Text.shadow[1] - 1.2) < 1e-6 and a.Text.font[3] == "OUTLINE" and list(a.Text.color.values()) == [0.8, 0.8, 0.8]
# (the tracker's font is drawn outlined as Polestar's own texts are while its outline is on, else as the tracker's)
env.settings["ui.fontOutline"] = "none"
hooks.guideRow(a, None, None)
assert a.Text.font[3] == "", a.Text.font
env.settings["ui.fontOutline"] = "outline"
hooks.guideRow(a, None, None)
assert a.Text.font[3] == "OUTLINE", a.Text.font
# (the edge is 8 in from a row's right: 292 across the window)
assert points(a.Text) == [("TOPRIGHT", "TOPRIGHT", -8, -6)] and a.Text.justify == "RIGHT"
assert points(b.Text) == [("TOPRIGHT", "TOPRIGHT", -32, -6)]
assert points(a.Sub) == [("TOPRIGHT", "BOTTOMRIGHT", 0, -2)]
# (the reward pick: under the text, out to the edge as the line under it is, its words ending there at its top; the
# line under it hangs from those words; both 2 further off than Polestar has them, the row 4 taller for it, so that
# the 5 Polestar keeps under the words go under the step)
assert points(pick) == [("TOPRIGHT", "BOTTOMRIGHT", 24, -5)], points(pick)
assert points(pick.Text) == [("TOPRIGHT", "TOPRIGHT", 0, 0)] and pick.Text.justify == "RIGHT", points(pick.Text)
assert points(b.Sub) == [("TOPRIGHT", "TOPRIGHT", 0, -16)], points(b.Sub)
assert b.height == 64, b.height
hooks.guideLayout(parts, 310, 120)
assert b.height == 64, "the row grew twice"
# (/kk polestarskin parts: the fonts of the lines around the pick, as drawn)
lua.execute("LiveParts = ...", parts)
before = len(said())
env.module.OnSlash(env.module, "parts")
fonts = [line for line in said()[before:] if " font: " in line]
assert [line.split(" font: ")[0].strip() for line in fonts] == ["name", "place", "goal", "reward pick", "line under"], fonts
lua.execute("local printed = ... for i = #printed, 1, -1 do printed[i] = nil end", env.printed)
# (on a 1440 high screen a pixel is 768/1440 of a unit: the words' top at 100.1 is pixel 187.69, so they go up by
# 0.31 of a pixel; their right end at 200 is pixel 375 already)
lua.execute("PixelUtil = { GetPixelToUIUnitFactor = function() return 768 / 1440 end }")
pick.Text.top, pick.Text.right = 100.1, 200
hooks.guideLayout(parts, 310, 120)
(name, _, x, y), = points(pick.Text)
assert name == "TOPRIGHT" and abs(x) < 1e-9 and abs(y - (188 - 100.1 * 1440 / 768) * 768 / 1440) < 1e-9, points(pick.Text)
lua.execute("PixelUtil = nil")
pick.Text.top, pick.Text.right = None, None
hooks.guideLayout(parts, 310, 120)
assert points(pick.Text) == [("TOPRIGHT", "TOPRIGHT", 0, 0)] and b.height == 64, points(pick.Text)
# (an upgrade: the gain at the very end, the words before it, the chevron just before the words)
pick.Gain.Show(pick.Gain)
pick.Gain.SetText(pick.Gain, "+12%")
pick.Chevron.Show(pick.Chevron)
pick.Text.SetText(pick.Text, "Thornroot Club")
polestar_pass()
assert points(pick.Gain) == [("TOPRIGHT", "TOPRIGHT", 0, 0)], points(pick.Gain)
assert points(pick.Text) == [("TOPRIGHT", "TOPRIGHT", -32, 0)], points(pick.Text)
assert points(pick.Chevron) == [("RIGHT", "TOPRIGHT", -(32 + 14 * 6 + 4), -5.5)], points(pick.Chevron)
# (the window may hang past the screen's edge by its margin right of the text)
assert list(window.clamp.values()) == [0, -18, 0, 0], list(window.clamp.values())
# (a step whose rows all keep room for a button of their own: the edge stays where it is, and the button goes
# before the text, 144 wide, which itself ends at the edge)
a.Alt, a.reserve = R(20), 24   # (Polestar 0.4.5 keeps the button's width and 4 more)
polestar_pass()
assert points(a.Text) == [("TOPRIGHT", "TOPRIGHT", -8, -6)], points(a.Text)
assert points(a.Alt) == [("TOPRIGHT", "TOPRIGHT", -(8 + 144 + 4), -2)], points(a.Alt)
assert list(window.clamp.values()) == [0, -18, 0, 0], list(window.clamp.values())
a.altMid = True                 # (super compact: Polestar 0.5 hangs it on the row's middle; before the text all the same)
polestar_pass()
assert points(a.Alt) == [("RIGHT", "RIGHT", -(8 + 144 + 4), 0)], points(a.Alt)
a.altMid = False
a.Alt.Hide(a.Alt)
a.reserve = 0
polestar_pass()
assert points(a.Text) == [("TOPRIGHT", "TOPRIGHT", -8, -6)], points(a.Text)
print("2 ok: goal rows: the tracker's font (at its size on screen) and colour, '- ' once, glyph and tick box off; "
      "text to the right edge less the room Polestar keeps for a count, the line under it out to the edge")

assert points(person.Name) == [("TOPRIGHT", "TOPRIGHT", -8, -10)] and person.Name.justify == "RIGHT"
assert person.Where.justify == "RIGHT" and not person.Icon.shown
assert list(person.Name.color.values()) == [0.75, 0.61, 0]
assert person.Name.text == "|Tgroup:0:0|t Ghostmaw", person.Name.text
print("3 ok: who to see: the name to the edge in the tracker's title colour, the lines under it right-aligned")

# The heading alone on its row, ending at the edge (18 in from the header's right), over the bar.
assert nav.psFitTitle is True
assert points(nav.Title) == [("RIGHT", "RIGHT", -18, 0)] and nav.Title.justify == "RIGHT"
assert nav.Title.width == 310 - 18 - 8 and abs(nav.Title.font[2] - 19.2) < 1e-6
assert list(nav.Title.color.values()) == [1, 0.82, 0]
bar = env.bar(nav)
assert (bar.name, bar.width, bar.right) == (66 + 6, 310 + 6, 6 - 18), (bar.name, bar.width, bar.right)
# (the window by the screen's right edge: the bar runs out to it, as the tracker's)
g0 = lua.globals()
g0.UIParent.right = 330
polestar_pass()
bar = env.bar(nav)
assert (bar.name, bar.width, bar.right) == (66 + 38, 310 + 38, 38 - 18), (bar.name, bar.width, bar.right)
g0.UIParent.right = 2000
polestar_pass()
# The controls: a row at the bottom of the window, ending at the edge, each anchored to the window.
total = 80 + 2 + 20 + 2 + 18 + 2 + 40
start = (292 - 310) - total
assert points(nav.Steps) == [("LEFT", "BOTTOMRIGHT", start, 12)], points(nav.Steps)
assert points(nav.Menu) == [("LEFT", "BOTTOMRIGHT", start + 82, 12)]
assert points(one) == [("LEFT", "BOTTOMRIGHT", start + 104, 12)]
assert points(nav.Skip) == [("LEFT", "BOTTOMRIGHT", start + 124, 12)] and len(points(two)) == 1
print("4 ok: the heading alone on its row at the edge, in the zone font over the tracker's bar; the controls a "
      "row at the bottom of the window, in room asked of Polestar")

# The tip, the next step, the pace lines and the folded line: to the edge.
assert tip.Text.justify == "RIGHT" and tip.Text.right == 292 and points(tip.Text) == [("TOPLEFT", "TOPLEFT", 52, -6)]
assert after.Text.justify == "RIGHT" and after.Text.right == 292
assert pace.Text.justify == "RIGHT" and pace.Rest.justify == "RIGHT"
assert points(pace.Text) == [("LEFT", "RIGHT", 7, 0), ("RIGHT", "RIGHT", -8, 0)], points(pace.Text)
# (the marks Polestar keeps at the left: just before their text, on the anchor Polestar itself uses)
assert points(pace.Icon) == [("LEFT", "LEFT", 300 - 8 - 120 - 7 - 12, -1)], points(pace.Icon)
assert points(tip.Toggle) == [("TOPLEFT", "TOPLEFT", 300 - 8 - 102 - 4 - 18, -3)], points(tip.Toggle)
assert points(pace.Rest) == [("TOPRIGHT", "BOTTOMRIGHT", 0, -3)]
assert fold.Text.justify == "RIGHT" and points(fold.Icon) == [("RIGHT", "TOPRIGHT", -(36 + 6), -7)], points(fold.Icon)
# Along the way: the rows "- ..." at the edge without glyphs, the heading a section's over the first row, at the edge
a1, a2 = arows
assert a1.Text.text == "- Collect Beast Entrails 13/15" and a1.Text.justify == "RIGHT" and not a1.Icon.shown
assert a1.Text.right == 292 and a2.Text.right == 292 and not a2.Icon.shown
assert points(along.Label) == [("BOTTOMRIGHT", "TOPRIGHT", 0, 14)], points(along.Label)
same = lua.eval("function(a, b) return rawequal(a, b) end")
assert same(along.Label.points[1][2], a1.Text), "the heading hangs over the first row's words"
holder = [h for h in env.holders().values() if h.level is not None]
assert holder and all(h.level == 2 for h in holder), [h.level for h in holder]
assert abs(along.Label.font[2] - 19.2) < 1e-6 and list(along.Label.color.values()) == [1, 0.82, 0]
assert along.Rule.alpha == 0
# (Polestar writes the rows' words anew at a render: put right again then, once)
a1.Text.SetText(a1.Text, "Collect Beast Entrails 14/15")
a1.Icon.Show(a1.Icon)
hooks.guideRender(None, parts)
assert a1.Text.text == "- Collect Beast Entrails 14/15" and not a1.Icon.shown and a1.Text.right == 292
assert here.Panel.alpha == 0 and here.Edge.alpha == 0
# The rows of While you're here: text right-aligned, the glyph before it, the heading to the edge.
assert hrow.Text.justify == "RIGHT" and hrow.Sub.justify == "RIGHT" and here.Label.right == 292
assert hrow.Text.text == "- Kill Jumbo Crawfish" and not hrow.Icon.shown
# (the gap under its heading as the tracker's: the rows 9 further down, measured where they stand)
assert points(hrow) == [("TOPLEFT", "TOPLEFT", 0, -33)], points(hrow)
# (the distance at the end of the line under the text, its own column and the close button gone, the text out
# to the edge)
assert hrow.Sub.text == "Step 39  \u00b7  40 yd" and not hrow.Dist.shown and not hrow.Close.shown
assert hrow.Text.right == 292
# (its heading as a section's: the zone font, gold, over a bar of its own)
assert abs(here.Label.font[2] - 19.2) < 1e-6 and list(here.Label.color.values()) == [1, 0.82, 0]
# Polestar lays the block out by itself (a distance changed): it is put right again at once.
g = lua.globals()
g.LiveParts = parts


def relaid():
    hrow.ClearAllPoints(hrow)
    hrow.SetPoint(hrow, "TOPLEFT", here, "TOPLEFT", 0, -24)
    hrow.Dist.SetText(hrow.Dist, "35 yd")
    here.Label.ClearAllPoints(here.Label)
    here.Label.SetPoint(here.Label, "TOPLEFT", here, "TOPLEFT", 12, -9)
    here.Label.right = 108
    hrow.Icon.Show(hrow.Icon)
    hooks.guideHere(here, 310)                      # (Polestar's own word that it laid the block out)


g.PolestarLaysHereOut = relaid
assert g.Polestar.UI.GuideFrame.LayoutHere(310) == 40
assert here.Label.right == 292 and not hrow.Icon.shown and points(hrow) == [("TOPLEFT", "TOPLEFT", 0, -33)]
assert hrow.Sub.text == "Step 39  \u00b7  35 yd", hrow.Sub.text
# The two cards Polestar hands over one at a time, after laying each out.
other = R(280)
other.Wash, other.Stripe, other.Head, other.Title, other.Icon, other.Go = R(), R(), R(230), R(208), R(16), R(12)
other.Title.SetText(other.Title, "Clear 'em Out")
other.repainted = 0
other.leave = lua.eval("function(self) self.repainted = self.repainted + 1 end")
klass = R(280)
klass.Glow, klass.Stripe, klass.Ring, klass.Badge = R(), R(), R(40), R(60)
klass.Head, klass.Title, klass.Learn, klass.LearnHit = R(142), R(202), R(202), R()
klass.Trip, klass.Only, klass.Accept = R(252), R(252), R()
klass.Accept.Text = R()
klass.Trip.SetPoint(klass.Trip, "TOPLEFT", klass, "TOPLEFT", 14, -100)
for _ in range(2):
    other.Head.ClearAllPoints(other.Head)
    other.Head.SetPoint(other.Head, "TOPLEFT", other, "TOPLEFT", 13, -7)
    other.Icon.ClearAllPoints(other.Icon)
    other.Icon.SetPoint(other.Icon, "TOPLEFT", other.Head, "BOTTOMLEFT", 0, -5)
    other.Title.ClearAllPoints(other.Title)
    other.Title.SetPoint(other.Title, "TOPLEFT", other.Icon, "TOPRIGHT", 6, 1)
    assert hooks.guidePlace("otherTab", other, 300, 40) is None
    klass.Head.font = None      # (Polestar gives the line its own small font back before it measures)
    klass.Trip.SetPoint(klass.Trip, "TOPLEFT", klass, "TOPLEFT", 14, -100)
    klass.Ring.ClearAllPoints(klass.Ring)
    klass.Ring.SetPoint(klass.Ring, "TOPLEFT", klass, "TOPLEFT", 16, -16)
    klass.Badge.ClearAllPoints(klass.Badge)
    klass.Badge.SetPoint(klass.Badge, "TOPRIGHT", klass, "TOPRIGHT", -10, -10)
    for key, down in (("Head", -12), ("Title", -36), ("Learn", -56), ("Accept", -76)):
        klass[key].ClearAllPoints(klass[key])
        klass[key].SetPoint(klass[key], "TOPLEFT", klass, "TOPLEFT", 68, down)
    klass.Accept.SetPoint(klass.Accept, "RIGHT", klass, "RIGHT", -10, 0)
    klass.LearnHit.ClearAllPoints(klass.LearnHit)
    klass.LearnHit.SetPoint(klass.LearnHit, "TOPLEFT", klass.Learn, "TOPLEFT", 0, 0)
    assert hooks.guidePlace("classCard", klass, 300, 120) is None
    assert hooks.guidePlace("tip", tip, 300, 20) is None
assert other.Head.justify == "RIGHT" and other.Title.justify == "RIGHT"
assert [round(v, 1) for v in points(other.Title)[0][2:]] == [0, -((12 + 15.6) / 2 + 4)], points(other.Title)
assert points(other.Title)[0][:2] == ("TOPRIGHT", "TOPRIGHT")
assert points(other.Icon) == [("TOPRIGHT", "TOPRIGHT", -(78 + 6), 1)], points(other.Icon)
assert points(klass.Ring) == [("TOPRIGHT", "TOPRIGHT", -16, -16)] and points(klass.Badge) == [("TOPLEFT", "TOPLEFT", 10, -10)]
assert points(klass.Head) == [("TOPLEFT", "TOPLEFT", 10 + 60, -12)], points(klass.Head)
# (the heading is 7 taller in the zone font than Polestar measured: what is under it goes down by that)
assert abs(klass.Head.font[2] - 15.6) < 1e-6 and abs(other.Head.font[2] - 15.6) < 1e-6
assert list(klass.Head.color.values()) == [0.75, 0.61, 0] and env.bar(klass) is None
assert [round(v, 1) for v in points(klass.Title)[0][2:]] == [10, -39.6] and klass.Title.justify == "RIGHT"
assert [round(v, 1) for v in points(klass.Trip)[0][2:]] == [14, -103.6]
# (the other guide's card: Polestar's own plain look, asked for and painted; its heading's gold held)
assert other.psPlain is True and other.repainted == 2
other.Head.SetTextColor(other.Head, 0.5, 0.8, 1)
assert list(other.Head.color.values()) == [0.75, 0.61, 0]
assert points(klass.LearnHit) == [("TOPRIGHT", "TOPRIGHT", 0, 0)]
assert [round(v, 1) for v in points(klass.Accept)[0][2:]] == [10, -79.6] and points(klass.Accept)[1] == ("RIGHT", "RIGHT", -68, 0)
assert klass.Accept.Text.justify == "RIGHT" and klass.Trip.justify == "RIGHT" and klass.Glow.alpha == 0
# Polestar's pop-up card (a dungeon is open): a frame of its own, 310 wide as the window, which Polestar lays
# out left-aligned whenever it places it. The edge is 18 in from the window's right, so from the card's too.
toast = R(310, 310)
toast.Stripe, toast.Rule, toast.Close, toast.Ring = R(4), R(), R(24), R(40)
toast.Ring.height = 40
toast.Head, toast.Title, toast.Giver, toast.Route, toast.Badge = R(150), R(200), R(220), R(220), R(96)
toast.Badge.height = 18
toast.Route.Hide(toast.Route)
toast.Head.SetText(toast.Head, "LEVEL 44 DUNGEON")                      # 96 wide
toast.Title.SetText(toast.Title, "Stronghold is open to you")
toast.Giver.SetText(toast.Giver, "4 quests to pick up")                 # 114 wide
toast.Act, toast.More, toast.Later, toast.Off, toast.Open, toast.ShowMe = R(140), R(130), R(60), R(110), R(100), R(80)
for key, words in (("Act", "Pick up the quests"), ("More", "Open in Dungeons"), ("Later", "Later"), ("Off", "Turn these off")):
    toast[key].Label = R()
    toast[key].Label.SetText(toast[key].Label, words)
    toast[key].height = 28
toast.Open.Hide(toast.Open)
toast.ShowMe.Hide(toast.ShowMe)
toast.SpellRow = lua.table()
toast.height = 150
lua.globals().Polestar.UI.ClassToast.frame = toast


def polestar_places_toast():
    toast.Stripe.Show(toast.Stripe)
    toast.Rule.Show(toast.Rule)
    toast.Title.font = None
    for key, x, y in (("Ring", 18, -14), ("Head", 70, -14), ("Title", 70, -30), ("Giver", 70, -50)):
        toast[key].ClearAllPoints(toast[key])
        toast[key].SetPoint(toast[key], "TOPLEFT", toast, "TOPLEFT", x, y)
    toast.Badge.ClearAllPoints(toast.Badge)
    toast.Badge.SetPoint(toast.Badge, "TOPRIGHT", toast, "TOPRIGHT", -34, -12)
    toast.Act.ClearAllPoints(toast.Act)
    toast.Act.SetPoint(toast.Act, "TOPLEFT", toast, "TOPLEFT", 18, -84)
    toast.More.ClearAllPoints(toast.More)
    toast.More.SetPoint(toast.More, "LEFT", toast.Act, "RIGHT", 8, 0)
    toast.Later.ClearAllPoints(toast.Later)
    toast.Later.SetPoint(toast.Later, "TOPLEFT", toast, "TOPLEFT", 18, -116)
    toast.Off.ClearAllPoints(toast.Off)
    toast.Off.SetPoint(toast.Off, "LEFT", toast.Later, "RIGHT", 4, 0)
    toast.height = 158
    hooks.cardLayout(toast, "headsup", 310)         # (Polestar's own word that it laid the card out)
    toast.Show(toast)                               # (Polestar shows it after laying it out: the first time too)


lua.globals().PolestarPlacesToast = polestar_places_toast
window.right = 310
toast.Hide(toast)                                   # (a card that comes up anew: hidden while Polestar lays it out)
lua.globals().Polestar.UI.ClassToast.Place(False)
assert not toast.Stripe.shown and not toast.Close.shown, "a card laid out before it shows was left undressed"
assert points(toast.Title) == [("TOPRIGHT", "TOPRIGHT", -18, -14)], points(toast.Title)
for _ in range(2):                                  # (Polestar places it; then the window's own pass goes over it)
    lua.globals().Polestar.UI.ClassToast.Place(False)
    polestar_pass()
assert not toast.Stripe.shown and not toast.Rule.shown and not toast.Close.shown
# (the title as the section's heading: the zone font, gold, over a bar, at the edge)
assert points(toast.Title) == [("TOPRIGHT", "TOPRIGHT", -18, -14)] and toast.Title.justify == "RIGHT"
assert abs(toast.Title.font[2] - 19.2) < 1e-6 and list(toast.Title.color.values()) == [1, 0.82, 0]
# (under it, 14 below its words: the header at the edge with the badge before it, then the line)
down = 14 + 19.2 + 14
assert [round(v, 1) for v in points(toast.Head)[0][2:]] == [-18, round(-down, 1)], points(toast.Head)
assert toast.Head.justify == "RIGHT" and toast.Giver.justify == "RIGHT"
assert [round(v, 1) for v in points(toast.Badge)[0][2:]] == [-(18 + 96 + 8), round(-(down + 6), 1)], points(toast.Badge)
assert points(toast.Badge)[0][:2] == ("RIGHT", "TOPRIGHT")
line = down + (12 + 18) / 2 + 4
assert [round(v, 1) for v in points(toast.Giver)[0][2:]] == [-18, round(-line, 1)], points(toast.Giver)
# (the medallion just before the widest of them: the header with its badge, 96 + 8 + 96)
assert [round(v, 1) for v in points(toast.Ring)[0][2:]] == [-(18 + 200 + 12), round(-down, 1)], points(toast.Ring)
# (the buttons: 140 + 8 + 130 + 4 + 60 + 4 + 110 don't fit in 278, so "Later" starts a second row; each row
# ends at the edge, a button without a box by its words: "Open in Dungeons" is 96 of 130 wide, 17 a side)
first = down + 40 + 8
assert [round(v, 1) for v in points(toast.More)[0][2:]] == [-(18 - 17), round(-first, 1)], points(toast.More)
assert [round(v, 1) for v in points(toast.Act)[0][2:]] == [-(18 - 17 + 130 + 8), round(-first, 1)], points(toast.Act)
# ("Turn these off" is 84 of 110 wide, 13 a side)
assert [round(v, 1) for v in points(toast.Off)[0][2:]] == [-(18 - 13), round(-(first + 32), 1)], points(toast.Off)
assert [round(v, 1) for v in points(toast.Later)[0][2:]] == [-(18 - 13 + 110 + 4), round(-(first + 32), 1)]
assert abs(toast.height - (first + 32 + 28 + 14)) < 1e-6, toast.height
assert not said(), said()
print("5b ok: the pop-up card as a section: its title the heading, lines and medallion to the edge, button rows "
      "ending at the edge, again after Polestar places it")

# A notice: no ground, its text to the edge, its glyph before the text, its links under the text's right end.
assert banner.Fill.alpha == 0 and banner.Text.justify == "RIGHT" and banner.Text.right == 292
# (its first line is the section's heading, a text of ours; the rest stands under it)
assert banner.Text.text == "Optional: the route doesn't need it."
assert [round(v, 1) for v in points(banner.Text)[0][2:]] == [42, -9 - 16 - 4], points(banner.Text)
assert points(banner.Icon) == [("TOPLEFT", "TOPLEFT", 310 - 18 - 126 - 8 - 13, -10)], points(banner.Icon)
assert points(banner.Jump) == [("TOPLEFT", "BOTTOMLEFT", 130, -4)], points(banner.Jump)
assert points(banner.Later) == [("TOPLEFT", "BOTTOMLEFT", 200, -4)], points(banner.Later)
# (the close button before the glyph, a link's words at its right end with the arrow before them)
assert points(banner.Close) == [("TOPLEFT", "TOPLEFT", 310 - 18 - 126 - 8 - 13 - 2 - 24, -3)], points(banner.Close)
assert points(banner.Jump.Label) == [("RIGHT", "RIGHT", 0, 0)] and points(banner.Jump.Arrow) == [("RIGHT", "LEFT", -3, 0)]
assert points(banner.Later.Label) == [("RIGHT", "RIGHT", 0, 0)]
after.Count.SetText(after.Count, "2 of 8")
after.Text.SetPoint(after.Text, "LEFT", after, "LEFT", 12, 0)
after.Text.right = 212
polestar_pass()
assert after.Text.right == 212, "the next step was moved under its count"
print("5 ok: the tip, the next step (while its count is empty), the pace lines and a folded line end at the "
      "edge; no box round While you're here")

# Several guides open: Polestar's menu of them is the heading, its name ending at the edge.
sw = R(40)
sw.Label, sw.Badge, sw.Icon, sw.Chevron = R(), R(15), R(14), R(10)
sw.Label.SetText(sw.Label, "Riverglades")
parts.tabSwitch = sw
polestar_pass(render=True)
helper = nav.Title.points[1][2]
assert points(helper) == [("LEFT", "RIGHT", -(18 + 66 + 29), 0)], points(helper)
assert points(nav.Title) == [("LEFT", "LEFT", 7, 0), ("RIGHT", "RIGHT", 18 + 15 + 6 + 22 - 18, 0)]
assert points(sw) == [("LEFT", "LEFT", 0, 0)]
assert sw.Icon.alpha == 0 and sw.Badge.alpha == 0 and sw.Chevron.alpha == 0
assert sw.Icon.width == 0.001 and sw.Chevron.width == 0.001 and sw.Badge.width == 15
assert list(sw.Label.color.values()) == [1, 0.82, 0] and env.bar(nav).name == 66 + 6
sw.Label.SetTextColor(sw.Label, 1, 1, 1)
sw.hooked(sw)
assert list(sw.Label.color.values()) == [1, 0.82, 0]
assert not said(), said()
print("6 ok: the menu of guides as the heading: its name ends at the edge in gold, its glyph, count and arrow clear")

# The Journey (the list of the way there): Polestar's own panel, under the step. Its heading's arrow ends 14 in
# from the window's right, a row's time too; the edge is 18 in.
jf, jhead, jdest, jmore, jrow = R(310, 310), R(310, 310), R(260, 299), R(0, 120), R(310, 310)
jf.parent = body
jhead.Label, jhead.Icon, jhead.Close, jhead.Time = R(42, 56), R(12, 296), R(20, 302), R(30)
jhead.Label.SetPoint(jhead.Label, "LEFT", jhead, "LEFT", 14, 0)
jhead.Icon.SetPoint(jhead.Icon, "RIGHT", jhead, "RIGHT", -14, 0)
jhead.Close.SetPoint(jhead.Close, "RIGHT", jhead, "RIGHT", -8, 0)
jhead.Close.Hide(jhead.Close)
jhead.Time.SetPoint(jhead.Time, "RIGHT", jhead.Icon, "LEFT", -60, 0)
jdest.SetPoint(jdest, "LEFT", jf, "TOPLEFT", 39, -9)
jmore.Hide(jmore)
jrow.Text, jrow.Time, jrow.Icon, jrow.Num, jrow.Sub, jrow.Bar = R(170), R(56, 296), R(13), R(22), R(226), R(2)
jrow.Num.SetPoint(jrow.Num, "LEFT", jrow, "TOPLEFT", 4, -12)
jrow.Icon.SetPoint(jrow.Icon, "LEFT", jrow, "TOPLEFT", 37, -12)
jrow.Text.SetPoint(jrow.Text, "LEFT", jrow.Icon, "RIGHT", 9, 0)
jrow.Time.SetPoint(jrow.Time, "RIGHT", jrow, "TOPRIGHT", -14, -12)
jrow.Sub.SetPoint(jrow.Sub, "TOPLEFT", jrow.Text, "BOTTOMLEFT", 0, -2)
jrow.Text.SetText(jrow.Text, "Hearth to Farholde Keep")
# (the Journey among the window's parts, its pieces on its frame by name; its own table has only the function
# that writes the rows, and nothing of it is read)
jf.Head, jf.Dest, jf.More, jf.Rows = jhead, jdest, jmore, lua.table(jrow)
parts.journey = jf
journey = lua.table(Refresh=lua.eval("function() if PolestarWritesJourney then PolestarWritesJourney() end end"))
g.Polestar.UI.JourneyPanel = journey


def writes(words, wrote=True):
    """Polestar writes a row, and says so (not on its countdown, which writes the times)."""
    def run():
        jrow.Text.SetText(jrow.Text, words)
        if wrote:
            hooks.guideJourney(jf)
    return run


hooks.guideLayout(parts, 310, 120)
assert points(jhead.Icon) == [("RIGHT", "RIGHT", -18, 0)] and points(jhead.Label) == [("RIGHT", "LEFT", -10, 0)]
assert abs(jhead.Label.font[2] - 15.6) < 1e-6 and list(jhead.Label.color.values()) == [0.75, 0.61, 0]
assert jdest.justify == "RIGHT" and jdest.right == 292 and jmore.justify == "LEFT"
assert points(jrow.Time) == [("RIGHT", "TOPRIGHT", -18, -12)] and jrow.Time.right == 292
assert points(jrow.Text) == [("RIGHT", "LEFT", -8, 0)] and jrow.Text.justify == "RIGHT"
# (the glyph before the words, 23 letters wide, and the number before the glyph; the line under them out to the edge)
assert points(jrow.Icon) == [("RIGHT", "RIGHT", -(138 + 7), 0)] and points(jrow.Num) == [("RIGHT", "LEFT", -6, 0)]
assert points(jrow.Sub) == [("TOPRIGHT", "BOTTOMRIGHT", 64, -2)] and jrow.Sub.justify == "RIGHT"
assert jrow.Bar.alpha == 0
# (a second pass moves nothing; Polestar writing a row anew by itself puts the glyph before the new words)
hooks.guideLayout(parts, 310, 120)
assert points(jrow.Time) == [("RIGHT", "TOPRIGHT", -18, -12)] and points(jhead.Icon) == [("RIGHT", "RIGHT", -18, 0)]
g.PolestarWritesJourney = writes("Walk to the dock")
journey.Refresh()
assert points(jrow.Icon) == [("RIGHT", "RIGHT", -(96 + 7), 0)], points(jrow.Icon)
# (Polestar refreshes it every second for its countdown: with the same words, nothing is touched)
jrow.Icon.ClearAllPoints(jrow.Icon)
g.PolestarWritesJourney = writes("Walk to the dock", wrote=False)
journey.Refresh()
assert points(jrow.Icon) == [], "the row was dressed again though nothing changed"
g.PolestarWritesJourney = writes("Walk to the quay")
journey.Refresh()
assert points(jrow.Icon) == [("RIGHT", "RIGHT", -(96 + 7), 0)], points(jrow.Icon)
# (the x of a way to a point of your own: it goes to the edge, and the arrow, which Polestar hangs on it, with it)
jhead.Close.Show(jhead.Close)
jhead.Icon.ClearAllPoints(jhead.Icon)
jhead.Icon.SetPoint(jhead.Icon, "RIGHT", jhead.Close, "LEFT", -2, 0)
hooks.guideLayout(parts, 310, 120)
assert points(jhead.Close) == [("RIGHT", "RIGHT", -18, 0)] and points(jhead.Icon) == [("RIGHT", "LEFT", -2, 0)]
jhead.Close.Hide(jhead.Close)
jhead.Icon.ClearAllPoints(jhead.Icon)
jhead.Icon.SetPoint(jhead.Icon, "RIGHT", jhead, "RIGHT", -14, 0)
jhead.Icon.right = 296
hooks.guideLayout(parts, 310, 120)
assert points(jhead.Icon) == [("RIGHT", "RIGHT", -18, 0)]
# (Polestar laying it out by a way no hook follows: "To ..." and the row back as it has them; the watch, once a
# second, dresses them again, and leaves them be once they are right)
jdest.ClearAllPoints(jdest)
jdest.SetPoint(jdest, "LEFT", jf, "TOPLEFT", 39, -9)
jdest.SetJustifyH(jdest, "LEFT")
jdest.right = 299
jrow.Text.SetJustifyH(jrow.Text, "LEFT")
watch = g.ticker
assert watch, "no watch on the Journey"
watch()
assert jdest.justify == "RIGHT" and points(jdest) == [("LEFT", "TOPLEFT", 39 - 7, -9)], points(jdest)
assert jrow.Text.justify == "RIGHT"
# (the temporary diagnostic says once that it kept what happened)
assert said() == ["Polestar Skin: the Journey was found left-aligned again and put right; what happened is kept "
                  "(/kk polestarskin journey)"], said()
for key in list(env.printed.keys()):
    env.printed[key] = None
jdest.right = 292
jrow.Icon.ClearAllPoints(jrow.Icon)
watch()
assert points(jrow.Icon) == [], "the watch dressed a Journey that was right"
jrow.Icon.SetPoint(jrow.Icon, "RIGHT", jrow.Text, "RIGHT", -(96 + 7), 0)
print("6b ok: the Journey: its heading's name before the time and the arrow at the edge, a row's time at the edge "
      "with its text, glyph and number before it; laid out again by a way no hook follows, dressed again")

# The layout leaves: as Polestar had it.
layout.onLeave("kurokit", parts, True)
assert points(a.Text) == [("TOPLEFT", "TOPLEFT", 26, -6)] and a.Text.justify == "LEFT"
assert a.Icon.shown and a.Check.shown and a.Sub.justify == "LEFT" and points(a.Sub) == [("TOPLEFT", "BOTTOMLEFT", 0, -2)]
assert pick.Text.justify == "LEFT" and points(pick.Chevron) == [("LEFT", "LEFT", 0, 0)] and b.height == 60
assert points(person.Name) == [("TOPLEFT", "TOPLEFT", 30, -10)] and person.Icon.shown
assert person.Name.text == "Ghostmaw |Tgroup:0:0|t", person.Name.text
assert points(banner.Close) == [("TOPRIGHT", "TOPRIGHT", -5, -3)], points(banner.Close)
assert points(banner.Jump.Label) == [("LEFT", "LEFT", 0, 0)] and points(banner.Jump.Arrow) == [("LEFT", "RIGHT", 3, 0)]
assert nav.psFitTitle is None and nav.Title.justify == "LEFT" and points(nav.Menu) == [("RIGHT", "RIGHT", -8, 0)]
assert points(nav.Steps) == [("LEFT", "LEFT", 4, 0)] and sw.Icon.alpha == 1 and here.Panel.alpha == 1
assert points(nav.Title) == [("LEFT", "RIGHT", 8, 0)], points(nav.Title)
assert sw.Icon.width == 14 and sw.Chevron.width == 10
assert points(pace.Icon) == [("LEFT", "LEFT", 12, -1)] and points(tip.Toggle) == [("TOPLEFT", "TOPLEFT", 10, -3)]
assert tip.Text.justify == "LEFT" and points(tip.Text) == [("TOPLEFT", "TOPLEFT", 30, -6)]
assert list(window.clamp.values()) == [0, 0, 0, 0]
assert pace.Text.justify == "LEFT" and points(pace.Rest) == [("TOPLEFT", "BOTTOMLEFT", 0, -3)]
assert points(pace.Text) == [("LEFT", "RIGHT", 7, 0), ("RIGHT", "RIGHT", -12, 0)], points(pace.Text)
assert fold.Text.justify == "LEFT" and points(fold.Icon) == [("CENTER", "TOPLEFT", 18, -12)]
assert points(along.Label) == [("LEFT", "TOPLEFT", 12, -11)] and along.Label.justify == "LEFT"
assert a1.Icon.shown and a1.Text.justify == "LEFT" and along.Rule.alpha == 1
assert banner.Fill.alpha == 1 and banner.Text.justify == "LEFT"
assert other.psPlain is None and other.Title.justify == "LEFT" and klass.Glow.alpha == 1
other.Head.SetTextColor(other.Head, 0.5, 0.8, 1)
assert list(other.Head.color.values()) == [0.5, 0.8, 1], "the heading's gold is still held after leaving"
assert klass.Title.justify == "LEFT" and klass.Accept.Text.justify == "LEFT" and hrow.Text.justify == "LEFT"
assert hrow.Dist.shown and hrow.Close.shown and hrow.Sub.text == "Step 39"
# (the pop-up card: its close button back, and Polestar's own layout asked for again and left alone)
assert toast.Close.shown and toast.Stripe.shown and points(toast.Title) == [("TOPLEFT", "TOPLEFT", 70, -30)]
assert toast.Giver.justify == "LEFT" and toast.height == 158
assert points(banner.Text) == [("TOPLEFT", "TOPLEFT", 33, -9)] and points(banner.Icon) == [("TOPLEFT", "TOPLEFT", 12, -10)]
# (the Journey: every piece of a row back on what Polestar hung it on)
assert points(jrow.Icon) == [("LEFT", "TOPLEFT", 37, -12)] and points(jrow.Text) == [("LEFT", "RIGHT", 9, 0)]
assert points(jrow.Num) == [("LEFT", "TOPLEFT", 4, -12)] and points(jrow.Sub) == [("TOPLEFT", "BOTTOMLEFT", 0, -2)]
assert points(jrow.Time) == [("RIGHT", "TOPRIGHT", -14, -12)] and jrow.Bar.alpha == 1
assert jrow.Text.justify == "LEFT" and jrow.Sub.justify == "LEFT" and jdest.justify == "LEFT"
assert points(jhead.Icon) == [("RIGHT", "RIGHT", -14, 0)] and points(jhead.Label) == [("LEFT", "LEFT", 14, 0)]
assert points(jhead.Close) == [("RIGHT", "RIGHT", -8, 0)], points(jhead.Close)
layout.onLeave("kurokit", None, True)
assert not said(), said()
print("7 ok: leaving puts the anchors, the glyphs, the tick boxes and the alignment back")

# Polestar's own functions for the three are left alone: no post-hook on any of them, and each the same function.
theirs = sorted(name for name in ("LayoutHere", "Refresh", "Place") if env.followed[name])
assert theirs == [], theirs
assert same(g.Polestar.UI.JourneyPanel.Refresh, journey.Refresh)
assert same(g.Polestar.UI.GuideFrame.LayoutHere, here_func) and same(g.Polestar.UI.ClassToast.Place, place_func)
print("7b ok: Polestar's hooks for While you're here, the Journey and the pop-up card are taken, and none of its own "
      "functions followed")

# A part that errors is kept from Polestar, said once, and the rest goes on.
# A fresh install: picked by itself at the first login with Polestar there, once.
assert env.settings["ui.skin"] == "halo" and env.settings["ui.layout"] == "atlas"
env.module.OnEnable(env.module)
assert env.settings["ui.skin"] == "kurokit" and env.settings["ui.layout"] == "kurokit"
assert env.settings["toasts.headsup.place"] == "below" and len(said()) == 1 and "tracker's look" in said()[0]
# (the guide to the tracker's place: its text's end, 18 in from the window's right, at the tracker's right)
window.right = 310
polestar_pass()
env.later()
assert list(env.settings["ui.pos"].values()) == [1500 + 18 - 310, 900], list(env.settings["ui.pos"].values())
assert env.trackerHidden() is True
# (for the quest button: the guide shown or not, through Polestar's own setting)
assert env.ns.GuideShown() is True
env.ns.SetGuideShown(False)
assert env.settings["ui.shown"] is False and env.ns.GuideShown() is False
env.ns.SetGuideShown(True)
env.module.OnSlash(env.module, "off")
assert env.settings["ui.skin"] == "halo" and env.settings["ui.layout"] == "atlas"
env.module.OnEnable(env.module)
assert env.settings["ui.skin"] == "halo", "picked unasked again after it was turned off"
first = len(said())
broken = R(300)
broken.Text = R()
broken.Text.SetPoint(broken.Text, "TOPLEFT", broken, "TOPLEFT", 30, -6)
broken.Text.SetText(broken.Text, "Kill 5 boars")
broken.Icon = lua.eval("{ IsShown = function() error('no such glyph') end, Hide = function() end }")
hooks.guideRow(broken, None, None)
hooks.guideRow(broken, None, None)
assert len(said()) == first + 1 and "a goal row" in said()[-1] and "no such glyph" in said()[-1], said()
env.module.OnSlash(env.module, "")
assert env.settings["ui.skin"] == "kurokit" and env.settings["ui.layout"] == "kurokit"
# Polestar's pop-up card: under the window while the layout is in use (also when the layout comes at login).
assert env.settings["toasts.headsup.place"] == "below"
env.settings["toasts.headsup.place"] = None
layout.onApply("kurokit")
assert env.settings["toasts.headsup.place"] == "below"
env.module.OnSlash(env.module, "off")
assert env.settings["ui.skin"] == "halo" and env.settings["ui.layout"] == "atlas", dict(env.settings)
assert env.settings["toasts.headsup.place"] == "above"
print("8 ok: an error in a part is kept from Polestar and said once; /kk polestarskin picks both and off goes back")
