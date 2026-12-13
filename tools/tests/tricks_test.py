"""Tricks against a small fake of the game.

    tools/.venv/Scripts/python.exe -I tools/tests/tricks_test.py KuroKit/Modules/Tricks.lua

A spin in the air is a trick (180 a half turn, counted from 170 degrees), turning back after a half turn is a
Switch, taking off backwards a Fakie and sideways a Strafe (read from where you went against the way you faced),
a long fall a Big Drop, a spell cast in the air a trick of its own, all worth half again on a mount. Jumps taken
within the link window chain into a combo worth its points times its tricks, the same trick again worth less; the
combo is banked when no jump follows in time or a jump does nothing, lost on a fight or fall damage. A jump taken
on the frame you land counts the landing. Nothing scores without a facing (instances).
"""
import math
import sys

import lupa

src = open(sys.argv[1], encoding="utf-8").read()
lua = lupa.LuaRuntime(unpack_returned_tuples=True)
make = lua.execute(r"""return function(src)
now = 100
function GetTime() return now end
falling, facing, combat, dead, swimming, mounted = false, 0, false, false, false, false
posX, posY = 0, 0 -- (north, west: UnitPosition gives north first)
function IsFalling() return falling end
function GetPlayerFacing() return facing end
function UnitPosition() return posX, posY, 0, 0 end
function InCombatLockdown() return combat end
function UnitIsDeadOrGhost() return dead end
function IsSwimming() return swimming end
function IsFlying() return false end
function UnitOnTaxi() return false end
function UnitInVehicle() return false end
function IsMounted() return mounted end
function C_Spell_Name(id) return ({ [1953] = "Blink", [2983] = "Sprint" })[id] end
C_Spell = { GetSpellName = C_Spell_Name }
function BreakUpLargeNumbers(n) return tostring(n) end
STANDARD_TEXT_FONT = "font"
SOUNDKIT = { LOOT_WINDOW_COIN_SOUND = 120, MONEY_FRAME_OPEN = 891, IG_QUEST_LOG_ABANDON_QUEST = 846 }
played = {}
function PlaySound(id) played[#played + 1] = id end
function JumpOrAscendStart() end
function hooksecurefunc(name, fn)
    local orig = _G[name]
    _G[name] = function(...) orig(...) fn(...) end
end

local function Region()
    local r = { shown = true, alpha = 1, text = "", w = 0 }
    function r:SetPoint() end
    function r:ClearAllPoints() end
    function r:SetSize(w) r.w = w end
    function r:SetWidth(w) r.w = w end
    function r:SetFrameStrata() end
    function r:EnableMouse() end
    function r:Show() r.shown = true end
    function r:Hide() r.shown = false end
    function r:IsShown() return r.shown end
    function r:SetAlpha(a) r.alpha = a end
    function r:SetFont() end
    function r:SetShadowOffset() end
    function r:SetShadowColor() end
    function r:SetTextColor() end
    function r:SetJustifyH() end
    function r:SetMaxLines() end
    function r:SetWordWrap() end
    function r:SetText(t) r.text = t or "" end
    function r:SetColorTexture() end
    function r:SetScript(k, fn) r[k] = fn end
    function r:RegisterUnitEvent() end
    function r:CreateFontString() return Region() end
    function r:CreateTexture() return Region() end
    function r:GetEffectiveScale() return 1 end
    function r:GetWidth() return 1600 end
    return r
end
UIParent = Region()
frames = {}
function CreateFrame() local f = Region() frames[#frames + 1] = f return f end

local ns = { modules = {} }
local handlers = {}
printed = {}
function ns:On(e, fn) handlers[e] = handlers[e] or {} table.insert(handlers[e], fn) end
function Fire(e, ...) for _, fn in ipairs(handlers[e] or {}) do fn(e, ...) end end
function ns:Print(s) printed[#printed + 1] = s end
function ns:NewModule(name, opts)
    local m = { name = name, db = setmetatable({}, { __index = opts.defaults }) }
    ns.modules[name] = m
    return m
end
assert(load(src, "Tricks"))("KuroKit", ns)
local M = ns.modules.Tricks
assert(M:OnEnable(), "enabled")
-- the readout is the first frame, the driver the second, the hits' listener the third
ui, driver, hits = frames[1], frames[2], frames[3]
function Frame(dt) now = now + (dt or 1 / 60) driver.OnUpdate(driver, dt) end
return M
end""")

M = make(src)
G = lua.globals()
ui = G.ui

def frames(n, dt=1 / 60):
    for _ in range(n):
        G.Frame(dt)

def jump(turn=0.0, time=0.6, move=None, spells=(), during=None):
    """Off the ground for `time` seconds, turning `turn` radians evenly (a list: one leg after another);
    `move`: yards a second, the way you go against the way you face at takeoff (0 forward, pi back)."""
    legs = turn if isinstance(turn, list) else [turn]
    G.falling = True
    G.Frame()                                           # (the takeoff frame)
    n = max(1, int(time * 60))
    face0 = G.facing
    per = [leg / (n / len(legs)) for leg in legs]
    for i in range(n):
        if move is not None:
            way = face0 + move[1]
            G.posX = G.posX + math.cos(way) * move[0] / 60
            G.posY = G.posY + math.sin(way) * move[0] / 60
        G.facing = (G.facing + per[min(len(legs) - 1, i * len(legs) // n)]) % (2 * math.pi)
        if i == n // 2:
            for s in spells:
                G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", s)
            if during:
                during()
        G.Frame()
    G.falling = False
    G.Frame()

def readout():
    return (lua.eval("function() return ui.tricks.text end")(), lua.eval("function() return ui.points.text end")())

# 1. a 360, banked when no jump follows
jump(2 * math.pi)
tricks, pts = readout()
assert tricks == "360" and "250" in pts and "x 1" in pts, (tricks, pts)
frames(70)
tricks, pts = readout()
assert pts.startswith("New best!") and "+250" in pts, pts
assert M.db.best == 250 and M.db.bestLine == "360"
assert list(G.played.values()) == [891], list(G.played.values())   # (a new best: the purse)
print("1 ok: a 360 is 250 x 1, banked after the link window: a new best")

# 2. a combo: 180, a fakie 360, a 360 back with a Switch and a Blink; the second 360 is worn
frames(200)
jump(math.pi * 0.97)                                    # 175 degrees: a 180
frames(20)                                              # a third of a second on the ground
jump(2 * math.pi, move=(7, math.pi))                    # backwards: Fakie 360
frames(10)
jump([2 * math.pi, -2 * math.pi], time=0.9, spells=[1953])   # 360 right, 360 left: 720 with a Switch
tricks, pts = readout()
assert tricks == "180 + Fakie 360 + 720 + Switch + Blink", tricks
base = 100 + (250 + 100) + 700 + 150 + 250
assert pts == "|cffffd133%d|r |cffffffffx 5|r" % base, pts
frames(70)
assert M.db.best == base * 5, M.db.best
print("2 ok: 180 + Fakie 360 + 720 + Switch + Blink = %d x 5" % base)

# 3. the same trick again is worth less: 360, 360, 360 = 250 + 190 + 125
frames(200)
for _ in range(3):
    jump(2 * math.pi)
    frames(10)
tricks, pts = readout()
assert tricks == "360 + 360 + 360" and "%d" % (250 + 190 + 125) in pts, (tricks, pts)
frames(70)
assert list(G.played.values())[-1] == 120, list(G.played.values())   # (landed, no new best: the clink)
print("3 ok: a trick again is worth 75%, then 50%; landed without a new best: a coin's clink")

# 4. a fight in the middle of a combo: lost
frames(200)
best, session_pts = M.db.best, None
jump(2 * math.pi)
frames(5)
G.combat = True
G.Frame()
tricks, pts = readout()
assert pts.startswith("Bail!") and "in a fight" in pts, pts
G.combat = False
frames(200)
print("4 ok: a fight loses the combo")

# 5. fall damage: a hit on you (UNIT_COMBAT WOUND; your health itself is secret) just after landing: lost
def hit(kind="WOUND"):
    lua.eval("function(kind) hits.OnEvent(hits, 'UNIT_COMBAT', 'player', kind, '', 0, 1) end")(kind)

jump(2 * math.pi, time=2.0)
hit()
tricks, pts = readout()
assert tricks == "360 + Big Drop" and pts.startswith("Bail!") and "fall damage" in pts, (tricks, pts)
frames(200)
# told late: after the link ran out (0.75 s), before the check's end (1 s): the waiting combo is lost
jump(2 * math.pi, time=2.0)
frames(50)
tricks, pts = readout()
assert not pts.startswith("Landed") and not pts.startswith("New best"), "held while the check runs"
hit()
tricks, pts = readout()
assert pts.startswith("Bail!") and "fall damage" in pts, pts
frames(200)
# fall damage in a chained combo: the whole combo goes
jump(2 * math.pi)
frames(10)
jump(math.pi, time=1.6)
hit()
tricks, pts = readout()
assert tricks == "360 + 180 + Big Drop" and pts.startswith("Bail!"), (tricks, pts)
frames(200)
# a hit while in the air (told before the landing is seen): lost at the landing
jump(2 * math.pi, during=hit)
tricks, pts = readout()
assert pts.startswith("Bail!"), pts
frames(200)
# another kind of event, or a hit long after the landing: no bail
jump(2 * math.pi, time=2.0)
hit("HEAL")
frames(70)
tricks, pts = readout()
assert pts.startswith("Landed!") or pts.startswith("New best!"), pts
hit()
tricks, pts = readout()
assert not pts.startswith("Bail!"), pts
frames(200)
print("5 ok: a hit on you loses the combo, in the air, just after, told late or in a chain; a heal or a later hit doesn't")

# 6. a jump on the very frame of landing (never 'not falling'): still a landing, the combo goes on
G.falling = True
n = 36
for i in range(n):
    G.facing = (G.facing + 2 * math.pi / n) % (2 * math.pi)
    G.Frame()
lua.execute("JumpOrAscendStart()")                     # (pressed while the game says falling: no landing)
G.Frame()
lua.execute("falling = false JumpOrAscendStart() falling = true")  # on the ground for no frame at all
for i in range(n):
    G.facing = (G.facing + 2 * math.pi / n) % (2 * math.pi)
    G.Frame()
G.falling = False
G.Frame()
tricks, pts = readout()
assert tricks == "360 + 360", tricks
frames(70)
print("6 ok: a jump taken the frame you land chains")

# 7. a plain jump ends the combo; mounted is worth half again; sideways is a Strafe
frames(200)
G.mounted = True
jump(2 * math.pi, move=(10, math.pi / 2))
G.mounted = False
tricks, pts = readout()
assert tricks == "Mounted Strafe 360" and "490" in pts, (tricks, pts)   # (250 + 75) x 1.5 = 487.5
frames(10)
jump(0)
frames(70)                                              # (once the landing's fall damage check is over)
tricks, pts = readout()
assert pts.startswith("Landed!") or pts.startswith("New best!"), pts
print("7 ok: Mounted Strafe 360 = 490; a jump with no trick banks the combo")

# 8. no facing (an instance): nothing scores
frames(200)
G.facing = None
lua.execute("facing = nil")
G.falling = True
frames(40)
G.falling = False
G.Frame()
assert not lua.eval("function() return ui.shown end")() or "360" not in readout()[0]
lua.execute("facing = 0")
print("8 ok: nothing scores without a facing")

# 9. above the controller bar while it is up, above the action bars otherwise
lua.execute("""
placed = {}
function ui:SetPoint(_, _, _, _, y) placed[#placed + 1] = y end
local function Bar(name, top, shown)
    _G[name] = { IsShown = function() return shown end, GetTop = function() return top end,
        GetCenter = function() return 800 end, GetEffectiveScale = function() return 1 end }
end
Bar("MainActionBar", 90, true)
Bar("KuroKitControllerBar", 260, true)
""")
frames(200)
jump(2 * math.pi)
assert G.placed[len(G.placed)] == 260 + 24, G.placed[len(G.placed)]
lua.execute("KuroKitControllerBar.IsShown = function() return false end")
frames(200)
jump(2 * math.pi)
assert G.placed[len(G.placed)] == 90 + 24, G.placed[len(G.placed)]
print("9 ok: the readout stands above the controller bar while it is up, above the action bars otherwise")

M.OnSlash(M, "")
assert any("best combo" in s for s in G.printed.values())
print("all ok")
