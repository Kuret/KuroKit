"""First Person Hands against a small fake of the game.

    tools/.venv/Scripts/python.exe -I tools/tests/firstperson_test.py KuroKit/Modules/FirstPerson.lua

Shown only in first person (and not dead, in an animal form or in a vehicle). The main hand's weapon at the lower right
(a two-handed one in the middle), a shield, tome or mirrored off-hand weapon at the lower left, all in the gloves
you wear (cloth with none). A cast raises the glowing left hand (a two-handed weapon lowered meanwhile), an
instant spell flashes it; a melee move swings the weapon, two weapons take turns; auto attack swings at your
speed. Ranged attacks bring the ranged weapon out for a while (a bow drawn while Auto Shot runs). Food and drink,
the hearthstone and riding have their own pictures. A change of picture slides the old one down first.
"""
import sys

import lupa

src = open(sys.argv[1], encoding="utf-8").read()
lua = lupa.LuaRuntime(unpack_returned_tuples=True)
make = lua.execute(r"""return function(src)
now = 100
function GetTime() return now end
screenWidth = 1600
zoom, dead, taxi, vehicle, mounted, falling, speed, indoors, hour = 0, false, false, false, false, false, 0, false, 12
autoAttack, autoShot, power, class = false, false, 0, "MAGE"
inv = {}   -- slot -> { classID, subclassID, equipLoc }
info = {}    -- spell id -> { name, maxRange }
casting = nil -- { startMS, endMS }
function GetCameraZoom() return zoom end
function UnitIsDeadOrGhost() return dead end
function UnitOnTaxi() return taxi end
form, faction = nil, "Alliance"
function GetShapeshiftFormID() return form end
function UnitFactionGroup() return faction end
PRIEST_SHADOWFORM = 28
ANIMAL_FORMS = { [1] = {}, [5] = {}, [16] = {} }

function UnitInVehicle() return vehicle end
function IsMounted() return mounted end
function IsFalling() return falling end
function GetUnitSpeed() if secretSpeed then return "secret" end return speed end
function IsPlayerMoving() return speed > 0 end
function IsIndoors() return indoors end
function GetGameTime() return hour, 0 end
fight = false
function InCombatLockdown() return fight end
function UnitAffectingCombat() return fight end
function IsCurrentSpell(id) return id == 6603 and autoAttack end
function IsAutoRepeatSpell(name) return autoShot and name == "Auto Shot" end
function UnitAttackSpeed() return 2.4, 1.8 end
function UnitPowerType() return power end
function UnitClass() return "x", class end
function UnitCastingInfo() if casting then return "x", "x", "x", casting[1], casting[2] end end
function UnitChannelInfo() if casting then return "x", "x", "x", casting[1], casting[2] end end
function GetInventoryItemID(_, slot) if inv[slot] then return 1000 + slot end end
C_Item = { GetItemInfoInstant = function(id)
    local it = inv[id - 1000]
    return id, "t", "s", it[3] or "", 0, it[1], it[2]
end }
enchanted = false
function C_Item.GetWeaponEnchantInfo(slot) return { { hasEnchant = slot == 0 and enchanted } } end
math.randomseed(7) -- (the fidgets and the flinch's shake: the same every run)
Enum = { WeaponSlot = { MainHand = 0, OffHand = 1, Ranged = 2 } }
auras = {}   -- name -> seconds left (0: no end)
C_UnitAuras = { GetAuraDataBySpellName = function(_, name)
    if fight then return nil end -- (secret in a fight: here, nothing; the module mustn't look then)
    if auras[name] then return { name = name, expirationTime = auras[name] > 0 and now + auras[name] or 0 } end
end }
C_Secrets = { ShouldAurasBeSecret = function() return fight end }
active = nil  -- the journal's active mount
C_MountJournal = { GetMountFromSpell = function(id) if id == 458 then return 6 end end,
    GetMountIDs = function() return { 6, 11, 99 } end,
    GetMountInfoByID = function(id) return "mount " .. id, 0, 0, id == active end }
C_Spell = {
    GetSpellName = function(id) return info[id] and info[id][1] end,
    GetSpellInfo = function(id) if info[id] then return { name = info[id][1], maxRange = info[id][2] or 0 } end end,
}

local function Region(kind)
    local r = { shown = true, kind = kind }
    function r:SetPoint(...) r.anchor = { ... } end
    function r:ClearAllPoints() end
    function r:SetAllPoints() end
    function r:SetSize(w, h) r.w, r.h = w, h end
    function r:SetFrameStrata() end
    function r:EnableMouse() end
    function r:Show() r.shown = true end
    function r:Hide() r.shown = false end
    function r:SetShown(v) r.shown = v and true or false end
    function r:IsShown() return r.shown end
    function r:SetAlpha(a) r.alpha = a end
    function r:SetScale(s) r.scale = s end
    function r:SetRotation(a) r.rotation = a end
    function r:GetLeft() return 100 end
    function r:GetBottom() return -50 end
    function r:SetTexture(t) r.texture = t end
    function r:SetTexCoord(...) r.coord = { ... } end
    function r:SetVertexColor(v, g, b) r.light, r.color = v, { v, g, b } end
    function r:SetBlendMode() end
    function r:SetSnapToPixelGrid(v) r.snap = v end
    function r:SetTexelSnappingBias(v) r.bias = v end
    function r:SetScript(k, fn) r[k] = fn end
    function r:RegisterEvent(e) r.events = r.events or {} r.events[e] = true end
    function r:RegisterUnitEvent(e) r.events = r.events or {} r.events[e] = true end
    function r:CreateTexture() return Region("texture") end
    function r:GetHeight() return 1000 end
    function r:GetWidth() return screenWidth end
    function r:CreateAnimationGroup()
        local g = { plays = 0 }
        function g:CreateAnimation()
            local a = {}
            for _, k in ipairs({ "SetOrder", "SetSmoothing", "SetDuration", "SetOrigin" }) do a[k] = function() end end
            function a:SetOffset(x, y) a.x, a.y = x, y end
            function a:SetDegrees(d) a.deg = d end
            return a
        end
        function g:Stop() end
        function g:Play() g.plays = g.plays + 1 end
        return g
    end
    return r
end
WorldFrame = Region()
frames = {}
function CreateFrame(_, _, parent) local f = Region("frame") f.parent = parent frames[#frames + 1] = f return f end

local ns = { modules = {} }
NS = ns
printed = {}
function ns:Print(s) printed[#printed + 1] = s end
function ns.safecall(fn, ...) return true, fn(...) end
function ns:NewModule(name, opts)
    local m = { name = name, db = setmetatable({}, { __index = opts.defaults }) }
    ns.modules[name] = m
    return m
end
assert(load(src, "FirstPerson"))("KuroKit", ns)
M = ns.modules.FirstPerson
-- without the art addon (KuroKit_FirstPerson) the module stays off and says why
artLoaded = false
C_AddOns = { IsAddOnLoaded = function(name) return artLoaded and name == "KuroKit_FirstPerson" end }
assert(not M:OnEnable(), "off without the art addon")
assert(#frames == 0 and printed[1] and printed[1]:find("KuroKit_FirstPerson", 1, true), "says the art is missing")
printed = {}
artLoaded = true
assert(M:OnEnable(), "enabled")
-- frames: root, the three layers (two, right, left), the events, the driver
root, events, driver = frames[1], frames[5], frames[6]
function Layer(name)
    for i = 2, 4 do
        local f = frames[i]
        if f.name == name then return f end
    end
end
function Frame(dt) now = now + (dt or 1 / 60) driver.OnUpdate(driver, dt or 1 / 60) end
function Fire(e, ...) events.OnEvent(events, e, ...) end
return M
end""")

M = make(src)
G = lua.globals()
WEAPON, ARMOR = 2, 4


def frames(n=40):
    for _ in range(n):
        G.Frame()


def equip(slot, cls=None, sub=None, loc=None):
    G.inv[slot] = None if cls is None else lua.table(cls, sub, loc)
    G.Fire("PLAYER_EQUIPMENT_CHANGED")
    frames()


def shown(name):
    layer = G.Layer(name)
    if not (G.root.shown and layer.shown):
        return None
    pic = str(layer.tex.texture).rsplit("\\", 1)[-1]
    return pic + (" (mirrored)" if layer.tex.coord and layer.tex.coord[1] == 1 else "")


def plays(name):
    return G.Layer(name).moves


def spell(id, name, reach=0):
    G.info[id] = lua.table(name, reach)


def check(what, got, want):
    assert got == want, f"{what}: got {got!r}, want {want!r}"


def case(name):
    def wrap(fn):
        fn()
        print("ok", name)
        return fn
    return wrap


spell(6603, "Auto Attack", 5)
spell(75, "Auto Shot", 35)
spell(433, "Food")
spell(430, "Drink")
spell(8690, "Hearthstone")
spell(458, "Brown Horse")
spell(133, "Fireball", 35)
spell(122, "Frost Nova", 0)
spell(78, "Heroic Strike", 5)
spell(6673, "Battle Shout", 0)
spell(19434, "Aimed Shot", 35)
spell(5143, "Arcane Missiles", 30)
spell(99001, "Bandage Food")  # (a name that only contains "Food" is not food)


@case("only in first person; bare hands in cloth")
def _():
    G.zoom = 5
    frames()
    check("third person", G.root.shown, False)
    G.zoom = 0
    frames()
    check("right", shown("right"), "unarmed_cloth")
    check("the empty left hand", shown("left"), "free_left_cloth")
    G.dead = True
    frames(2)
    check("dead", G.root.shown, False)
    G.dead = False
    frames()


@case("weapons and gloves")
def _():
    equip(16, WEAPON, 7)
    check("sword", shown("right"), "sword1h_cloth")
    equip(10, ARMOR, 4)
    check("plate gloves", shown("right"), "sword1h_plate")
    equip(17, ARMOR, 6)
    check("shield", shown("left"), "shield_plate")
    equip(17, ARMOR, 0, "INVTYPE_HOLDABLE")
    check("tome", shown("left"), "offhand_plate")
    equip(17, WEAPON, 15)
    check("dual wield", shown("left"), "dagger_plate (mirrored)")
    equip(17)
    equip(16, WEAPON, 1)
    check("two-hander in the middle", shown("two"), "axe2h_plate")
    check("no right", shown("right"), None)
    equip(10, ARMOR, 2)
    check("leather", shown("two"), "axe2h_leather")


@case("a change slides the old picture down first")
def _():
    equip(16, WEAPON, 10)
    check("staff in the right hand", shown("right"), "staff_leather")
    G.inv[16] = lua.table(WEAPON, 4)
    G.Fire("PLAYER_EQUIPMENT_CHANGED")
    G.Frame()
    check("the staff goes down first", shown("right"), "staff_leather")
    frames()
    check("mace up", shown("right"), "mace1h_leather")
    check("all the way up", G.Layer("right").pos, 1)


@case("a cast raises the glowing hand; the cast ends")
def _():
    G.casting = lua.table(int(G.now * 1000), int(G.now * 1000) + 2500)
    G.Fire("UNIT_SPELLCAST_START", "player", "guid", 133)
    frames(30)
    check("cast hand", shown("left"), "cast_leather")
    glow = G.Layer("left").glow
    check("glow on", glow.shown, True)
    check("glow sized", glow.w > 0, True)
    G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 133)
    G.Fire("UNIT_SPELLCAST_STOP", "player", "guid", 133)
    G.casting = None
    frames(10)
    check("still up a moment", shown("left"), "cast_leather")
    frames(60)
    check("down after: the empty hand again", shown("left"), "free_left_leather")
    check("glow off", glow.shown, False)


@case("two-handed weapon lowered while casting")
def _():
    equip(16, WEAPON, 8)
    G.casting = lua.table(int(G.now * 1000), int(G.now * 1000) + 2000)
    G.Fire("UNIT_SPELLCAST_START", "player", "guid", 133)
    frames(40)
    check("cast hand", shown("left"), "cast_leather")
    check("sword lowered", round(G.Layer("two").pos, 2), 0.55)
    G.Fire("UNIT_SPELLCAST_INTERRUPTED", "player", "guid", 133)
    G.casting = None
    frames(60)
    check("back up", G.Layer("two").pos, 1)
    check("hand down", shown("left"), None)


@case("a channel stays up until it stops")
def _():
    G.casting = lua.table(int(G.now * 1000), int(G.now * 1000) + 3000)
    G.Fire("UNIT_SPELLCAST_CHANNEL_START", "player", "guid", 5143)
    G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 5143)
    frames(90)
    check("channelling", shown("left"), "cast_leather")
    G.Fire("UNIT_SPELLCAST_CHANNEL_STOP", "player", "guid", 5143)
    frames(60)
    check("stopped", shown("left"), None)


@case("melee: swings; two weapons take turns; auto attack at your speed")
def _():
    equip(16, WEAPON, 7)
    equip(17, WEAPON, 7)
    r, l = plays("right"), plays("left")
    G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 78)
    G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 78)
    check("right swung", plays("right") - r, 1)
    check("left swung", plays("left") - l, 1)
    equip(17)
    r = plays("right")
    G.autoAttack = True
    frames(60 * 5)  # (5 s at 2.4 s a swing: now, 2.4, 4.8)
    G.autoAttack = False
    check("auto attack swings", plays("right") - r, 3)


@case("instant spells: a caster's hand flashes, a fighter's weapon moves")
def _():
    G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 122)
    frames(15)
    check("flash", shown("left"), "cast_leather")
    frames(60)
    check("gone", shown("left"), "free_left_leather")
    G.power = 1
    r = plays("right")
    G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 6673)
    frames(15)
    check("no cast hand for a shout", shown("left"), "free_left_leather")
    check("weapon moves", plays("right") - r, 1)
    G.power = 0


@case("ranged: the bow comes out, drawn while Auto Shot runs; then back")
def _():
    equip(18, WEAPON, 2)
    G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 75)
    G.autoShot = True
    frames()
    check("drawn", shown("two"), "bow_drawn_leather")
    check("sword away", shown("right"), None)
    G.autoShot = False
    frames()
    check("held", shown("left"), "bow_idle_leather")
    frames(60 * 7)
    check("back to the sword", shown("right"), "sword1h_leather")
    G["class"] = "HUNTER"
    G.casting = lua.table(int(G.now * 1000), int(G.now * 1000) + 3000)
    G.Fire("UNIT_SPELLCAST_START", "player", "guid", 19434)
    frames()
    check("aimed shot draws", shown("two"), "bow_drawn_leather")
    p = plays("two")
    G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 19434)
    check("released", plays("two") - p, 1)
    G.casting = None
    G["class"] = "MAGE"
    frames(60 * 7)
    equip(18, WEAPON, 3)
    G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 75)
    frames()
    check("gun", shown("two"), "gun_leather")
    frames(60 * 7)
    equip(18, WEAPON, 19)
    G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 5019)
    frames()
    check("wand in the right", shown("right"), "wand_leather")
    frames(60 * 7)
    check("sword again", shown("right"), "sword1h_leather")


@case("food, drink, the hearthstone, riding")
def _():
    G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 433)
    frames()
    check("food", shown("right"), "food_leather")
    G.speed = 7
    frames()
    G.speed = 0
    frames()
    check("walking stops eating", shown("right"), "sword1h_leather")
    G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 430)
    frames()
    check("drink", shown("right"), "drink_leather")
    frames(60 * 31)
    check("not forever", shown("right"), "sword1h_leather")
    G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 99001)
    frames()
    check("not food", shown("right"), "sword1h_leather")
    G.casting = lua.table(int(G.now * 1000), int(G.now * 1000) + 10000)
    G.Fire("UNIT_SPELLCAST_START", "player", "guid", 8690)
    frames()
    check("hearthstone", shown("right"), "hearthstone_leather")
    check("no cast hand", shown("left"), None)
    G.Fire("UNIT_SPELLCAST_INTERRUPTED", "player", "guid", 8690)
    G.casting = None
    frames()
    check("put away", shown("right"), "sword1h_leather")
    G.casting = lua.table(int(G.now * 1000), int(G.now * 1000) + 3000)
    G.Fire("UNIT_SPELLCAST_START", "player", "guid", 458)
    frames()
    check("summoning: the bridle", shown("right"), "bridle_leather")
    check("no cast hand for it", shown("left"), None)
    G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 458)
    G.Fire("UNIT_SPELLCAST_STOP", "player", "guid", 458)
    G.casting = None
    G.mounted = True
    frames()
    check("reins", shown("two"), "reins_leather")
    check("no sword", shown("right"), None)
    G.mounted = False
    frames()


@case("darker indoors and at night")
def _():
    G.Frame(3)
    check("day", G.Layer("right").tex.light, 1)
    G.indoors = True
    G.Frame(3)
    check("indoors", G.Layer("right").tex.light, 0.78)
    G.indoors = False
    G.hour = 23
    G.Frame(3)
    check("night", G.Layer("right").tex.light, 0.62)
    G.hour = 12
    G.Frame(3)


@case("a secret spell id is ignored")
def _():
    G.issecretvalue = lua.eval("function(v) return v == 'secret' end")
    G.Fire("UNIT_SPELLCAST_START", "player", "guid", "secret")
    frames()
    check("nothing", shown("left"), "free_left_leather")
    M.OnSlash(M, "")
    check("slash", "main hand sword1h" in G.printed[1], True)


@case("in a fight your speed is secret: moving is still seen")
def _():
    G.secretSpeed = True
    G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 433)
    frames()
    check("eating", shown("right"), "food_leather")
    G.speed = 7
    frames()
    G.speed = 0
    frames()
    check("moving stops it", shown("right"), "sword1h_leather")
    G.secretSpeed = False


@case("the hands keep to the middle of a wide screen")
def _():
    equip(17, ARMOR, 6)
    frames()
    right, left = G.Layer("right").anchor, G.Layer("left").anchor
    check("anchored on the middle", (right[1], right[3], left[1], left[3]), ("BOTTOMRIGHT", "BOTTOM", "BOTTOMLEFT", "BOTTOM"))
    near = lambda got, want: abs(got - want) <= 8  # (the hands breathe)
    check("16:10: to the edges, less a margin", near(right[4], 800 - 34), True)
    G.screenWidth = 2400
    frames()
    check("21:9: no further apart", (near(G.Layer("right").anchor[4], 886), near(G.Layer("left").anchor[4], -886)), (True, True))
    G.screenWidth = 1200
    frames()
    check("4:3: to its edges", near(G.Layer("right").anchor[4], 600 - 34), True)
    G.screenWidth = 1600


@case("the hands never rise far enough to show the arm's end")
def _():
    G.casting = lua.table(int(G.now * 1000), int(G.now * 1000) + 3000)
    G.Fire("UNIT_SPELLCAST_START", "player", "guid", 133)
    G.falling = True
    top = -1e9
    for _ in range(170):
        G.Frame()
        top = max(top, G.Layer("left").anchor[5])
    G.falling = False
    G.Fire("UNIT_SPELLCAST_STOP", "player", "guid", 133)
    G.casting = None
    frames(60)
    check("always below the bottom edge", top < 0, True)


@case("the hands move: breathing, walking, turning, landing")
def _():
    def y():
        return G.Layer("right").anchor[5]
    def x():
        return G.Layer("right").anchor[4]
    ys = []
    for _ in range(120):
        G.Frame()
        ys.append(y())
    check("breathing", max(ys) - min(ys) > 2, True)
    G.speed = 7
    ys, xs = [], []
    for _ in range(120):
        G.Frame()
        ys.append(y())
        xs.append(x())
    G.speed = 0
    check("walking bobs more", max(ys) - min(ys) > 15, True)
    check("and sways", max(xs) - min(xs) > 10, True)
    frames(120)
    G.facing = 0.0
    G.GetPlayerFacing = lua.eval("function() return facing end")
    still = x()
    for _ in range(20):
        G.facing = G.facing + 0.05  # (turning left)
        G.Frame()
    check("lags right when turning left", x() - still > 15, True)
    G.GetPlayerFacing = None
    frames(120)
    G.falling = True
    frames(30)
    up = y()
    G.falling = False
    low = min(y() for _ in range(15) if G.Frame() is None)
    check("landing knocks them down", up - low > 20, True)
    frames(120)


@case("a swing: winds up, fades into the strike frame with a trail and a shake, comes back")
def _():
    equip(16, WEAPON, 7)
    equip(17)
    frames(60)
    right = G.Layer("right")
    check("strike frame loaded", str(right.alt.texture).rsplit("\\", 1)[-1], "sword1h_strike_leather")
    G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 78)
    into, trail, turns, x0 = [], [], [], right.anchor[4]
    xs = []
    for _ in range(30):
        G.Frame()
        into.append(right.alt.alpha)
        trail.append(right.trail.shown and right.trail.alpha or 0)
        turns.append(right.tex.rotation)
        xs.append(right.anchor[4])
    check("into the strike frame", max(into) > 0.9, True)
    check("a trail", max(trail) > 0.5, True)
    check("winds up (clockwise) then swings through (counterclockwise)", min(turns) < -0.1 and max(turns) > 0.3, True)
    check("toward the middle", min(xs) < x0 - 40, True)
    frames(30)
    check("back to rest", (round(right.alt.alpha, 3), round(right.tex.rotation, 3), right.trail.shown), (0, 0, False))
    # dual wielding: the left hand's swing goes the mirror way
    equip(17, WEAPON, 7)
    frames(60)
    G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 78)
    G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 78)
    left = G.Layer("left")
    lt = []
    for _ in range(14):
        G.Frame()
        lt.append(left.tex.rotation)
    check("mirrored swing", max(lt) > 0.1 and min(lt) < -0.3, True)
    frames(40)
    equip(17)
    frames(60)


@case("a spell goes off: the hand throws it forward and the light flies off")
def _():
    G.casting = lua.table(int(G.now * 1000), int(G.now * 1000) + 2000)
    G.Fire("UNIT_SPELLCAST_START", "player", "guid", 133)
    counts = []
    for _ in range(110):
        G.Frame()
        counts.append(sum(1 for i in range(1, 7) if G.Layer("left").sparks[i].shown))
    check("sparks gather as the cast fills", counts[20] < counts[-1] and counts[-1] >= 5, True)
    left = G.Layer("left")
    check("second frame of the cast hand", str(left.alt.texture).rsplit("\\", 1)[-1], "cast_release_leather")
    m = left.moves
    G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 133)
    G.Fire("UNIT_SPELLCAST_STOP", "player", "guid", 133)
    G.casting = None
    G.Frame()
    check("release", left.moves - m, 1)
    bolt_seen = False
    into = 0
    for _ in range(20):
        G.Frame()
        into = max(into, left.alt.alpha)
        bolt_seen = bolt_seen or any(f.shown and f.texture and str(f.texture).endswith("glow") and f is not left.glow
                                     for f in [G.bolt] if f)
    check("into the release frame", into > 0.9, True)
    frames(90)
    # an instant spell: the hand comes up, then throws it
    m = left.moves
    G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 122)
    frames(20)
    check("instant: thrown once the hand is up", left.moves - m, 1)
    frames(90)


@case("in a fight: the hands come up ready; a fighter's empty hand makes a fist, a caster's stays open")
def _():
    frames(120)
    calm = G.Layer("right").anchor[5]
    G.fight = True
    frames(120)
    check("a caster's stays open", shown("left"), "free_left_leather")
    check("up and ready", G.Layer("right").anchor[5] - calm > 30, True)
    G.power = 1
    frames(120)
    check("a fighter's fist", shown("left"), "free_fist_leather")
    G.fight = False
    frames(120)
    check("relaxed again", shown("left"), "free_left_leather")
    G.power = 0


@case("idle a while: a fidget")
def _():
    m = G.Layer("right").moves
    frames(60 * 20)
    check("fidgets", G.Layer("right").moves - m >= 1, True)


@case("hit: a flinch")
def _():
    frames(60)
    before = G.Layer("right").anchor[5]
    G.Fire("UNIT_COMBAT", "player", "WOUND", "", 5, 1)
    lows = []
    for _ in range(12):
        G.Frame()
        lows.append(G.Layer("right").anchor[5])
    check("knocked down", before - min(lows) > 15, True)
    frames(60)
    G.Fire("UNIT_COMBAT", "player", "HEAL", "", 5, 1)
    before = G.Layer("right").anchor[5]
    lows = []
    for _ in range(12):
        G.Frame()
        lows.append(G.Layer("right").anchor[5])
    check("not for a heal", before - min(lows) < 8, True)


@case("riding: the reins bounce with the gait, no sway")
def _():
    G.mounted = True
    frames(60)
    G.speed = 14
    ys, xs = [], []
    for _ in range(120):
        G.Frame()
        ys.append(G.Layer("two").anchor[5])
        xs.append(G.Layer("two").anchor[4])
    G.speed = 0
    G.mounted = False
    frames(60)
    check("bounces", max(ys) - min(ys) > 20, True)
    check("no sideways sway", max(xs) - min(xs) < 8, True)


@case("a channel: the hand held out forward in a claw, sparks streaming off it")
def _():
    G.casting = lua.table(int(G.now * 1000), int(G.now * 1000) + 3000)
    G.Fire("UNIT_SPELLCAST_CHANNEL_START", "player", "guid", 5143)
    G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 5143)
    frames(60)
    left = G.Layer("left")
    check("the claw frame", (str(left.alt.texture).rsplit("\\", 1)[-1], left.alt.alpha > 0.9), ("cast_channel_leather", True))
    stream = [left.stream[i] for i in range(1, 13)]
    check("sparks streaming", sum(1 for p in stream if p.shown), 12)
    x0 = stream[0].anchor[4]
    frames(5)
    check("they move", stream[0].anchor[4] != x0, True)
    check("no sparks closing in", any(left.sparks[i].shown for i in range(1, 7)), False)
    G.Fire("UNIT_SPELLCAST_CHANNEL_STOP", "player", "guid", 5143)
    G.casting = None
    frames(60)
    check("stream gone", any(p.shown for p in stream), False)
    frames(60)


@case("an instant spell: the hand snaps forward, a ring of sparks bursts off it")
def _():
    left = G.Layer("left")
    m = left.moves
    G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 122)
    seen, into = 0, 0
    for _ in range(30):
        G.Frame()
        seen = max(seen, sum(1 for i in range(1, 13) if left.stream[i].shown))
        into = max(into, left.alt.alpha or 0)
    check("snap", left.moves - m, 1)
    check("the release frame (not the claw)", str(left.alt.texture).rsplit("\\", 1)[-1], "cast_release_leather")
    check("burst", seen, 12)
    check("into the release frame", into > 0.9, True)
    frames(90)
    check("burst over", any(left.stream[i].shown for i in range(1, 13)), False)


@case("a wand out: the left hand stays, and casts")
def _():
    equip(18, WEAPON, 19)
    G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 5019)
    frames(30)
    check("wand", shown("right"), "wand_leather")
    check("left hand there", shown("left"), "free_left_leather")
    G.casting = lua.table(int(G.now * 1000), int(G.now * 1000) + 2000)
    G.Fire("UNIT_SPELLCAST_START", "player", "guid", 133)
    frames(30)
    check("casting with the wand out", (shown("right"), shown("left")), ("wand_leather", "cast_leather"))
    G.Fire("UNIT_SPELLCAST_STOP", "player", "guid", 133)
    G.casting = None
    frames(60 * 8)
    equip(18)


@case("Shadowform while channelling: the dark aura and the smoke go with the claw")
def _():
    G.form = 28
    G.Fire("UPDATE_SHAPESHIFT_FORM")
    G.casting = lua.table(int(G.now * 1000), int(G.now * 1000) + 3000)
    G.Fire("UNIT_SPELLCAST_CHANNEL_START", "player", "guid", 5143)
    frames(10)
    left = G.Layer("left")
    def smoke_x():
        xs = [left.wisps[i].anchor[4] for i in range(1, 11) if left.wisps[i].shown]
        return sum(xs) / len(xs)
    frames(60)
    check("the claw's aura", (str(left.shadeAlt.texture).rsplit("\\", 1)[-1], left.shadeAlt.shown,
                              left.shadeAlt.alpha > 0.6, left.shade.alpha < 0.2), ("cast_channel_shade", True, True, True))
    during = smoke_x()
    G.Fire("UNIT_SPELLCAST_CHANNEL_STOP", "player", "guid", 5143)
    G.casting = None
    frames(60)
    check("the open hand's aura again", (left.shade.alpha > 0.6, left.shadeAlt.shown), (True, False))
    check("the smoke went with the claw", during - smoke_x() > 0.08 * left.size, True)
    G.form = None
    G.Fire("UPDATE_SHAPESHIFT_FORM")
    frames(30)
    check("no aura", (left.shade.shown, left.shadeAlt.shown), (False, False))


@case("Shadowform: violet hands, smoke, a violet light; a druid's paws; no hands in other animal forms")
def _():
    G.form = 28
    G.Fire("UPDATE_SHAPESHIFT_FORM")
    frames(30)
    right = G.Layer("right")
    check("tinted", right.tex.light < 0.7, True)
    check("smoke", sum(1 for i in range(1, 11) if right.wisps[i].shown) >= 7, True)
    check("a dark aura", (right.shade.shown, right.shade.color[1] < 0.1), (True, True))
    G.form = None
    G.Fire("UPDATE_SHAPESHIFT_FORM")
    frames(30)
    check("plain again", right.tex.light, 1)
    check("no smoke", any(right.wisps[i].shown for i in range(1, 11)), False)
    check("no aura", right.shade.shown, False)
    G.form = 16
    G.Fire("UPDATE_SHAPESHIFT_FORM")
    frames(2)
    check("Ghost Wolf: no hands", G.root.shown, False)
    G.form = 5
    G.Fire("UPDATE_SHAPESHIFT_FORM")
    frames(60)
    check("bear form: paws", (shown("two"), shown("right"), shown("left")), ("paw_bear", None, None))
    G.form = 1
    G.Fire("UPDATE_SHAPESHIFT_FORM")
    frames(60)
    check("cat form: paws", shown("two"), "paw_cat")
    G.form = None
    G.Fire("UPDATE_SHAPESHIFT_FORM")
    frames(60)
    check("back", G.root.shown, True)


@case("a flight path: the faction's beast, wing beats, banking into turns")
def _():
    G.taxi = True
    frames(60)
    check("griffin", shown("two"), "flight_alliance_leather")
    check("no other hands", (shown("right"), shown("left")), (None, None))
    ys = []
    for _ in range(90):
        G.Frame()
        ys.append(G.Layer("two").anchor[5])
    check("wing beats", max(ys) - min(ys) > 15, True)
    G.facing = 0
    G.GetPlayerFacing = lua.eval("function() return facing end")
    turns = []
    for _ in range(90):
        G.facing = G.facing + 0.6 / 60
        G.Frame()
        turns.append(G.Layer("two").tex.rotation)
    check("banks left into a left turn", turns[-1] > 0.1, True)
    G.GetPlayerFacing = None
    G.taxi = False
    G.faction = "Horde"
    G.Fire("PLAYER_ENTERING_WORLD")
    G.taxi = True
    frames(90)
    check("wyvern", shown("two"), "flight_horde_leather")
    G.taxi = False
    G.faction = "Alliance"
    G.Fire("PLAYER_ENTERING_WORLD")
    frames(90)
    check("off the flight path", shown("two"), None)


spell(642, "Divine Shield")
spell(8024, "Flametongue Weapon")
spell(324, "Lightning Shield")
spell(1784, "Stealth")


def rim(name):
    layer = G.Layer(name)
    return layer.halo.shown and layer.halo.alpha > 0.05 and tuple(round(c, 2) for c in layer.halo.color.values())


@case("buffs on the hands: read out of a fight, from your casts in one")
def _():
    equip(16, WEAPON, 7)
    G.auras["Divine Shield"] = 10
    G.Fire("UNIT_AURA", "player")
    frames(10)
    check("a shield's golden rim", rim("right"), (1, 0.8, 0.3))
    check("on the left hand too", bool(rim("left")), True)
    check("its own outline", str(G.Layer("right").halo.texture).rsplit("\\", 1)[-1], "sword1h_halo")
    G.auras["Divine Shield"] = None
    G.Fire("UNIT_AURA", "player")
    frames(10)
    check("gone", rim("right"), False)
    # in a fight the buffs can't be read: your cast of it shows it for its time
    G.fight = True
    G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 642)
    frames(10)
    check("cast in a fight", rim("right"), (1, 0.8, 0.3))
    frames(60 * 13)
    check("over after its time", rim("right"), False)
    G.fight = False
    frames(60)


@case("a weapon imbue lights the weapon hand only, and is remembered")
def _():
    G.enchanted = True
    G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 8024)
    frames(10)
    check("flametongue on the sword hand", rim("right"), (1, 0.45, 0.15))
    check("not the other hand", rim("left"), False)
    check("remembered", G.M.db.imbue, "Flametongue Weapon")
    G.enchanted = False
    frames(70)
    check("gone with the enchant", (rim("right"), G.M.db.imbue), (False, None))


@case("Lightning Shield's orbs; stealth fades the hands")
def _():
    G.auras["Lightning Shield"] = 600
    G.Fire("UNIT_AURA", "player")
    frames(10)
    right = G.Layer("right")
    check("three orbs", sum(1 for i in range(1, 4) if right.orbs[i].shown), 3)
    check("none on the left", any(G.Layer("left").orbs[i].shown for i in range(1, 4)), False)
    G.auras["Lightning Shield"] = None
    G.Fire("UNIT_AURA", "player")
    frames(10)
    check("orbs gone", any(right.orbs[i].shown for i in range(1, 4)), False)
    G.form = 30
    G.Fire("UPDATE_SHAPESHIFT_FORM")
    frames(10)
    check("faded", right.alpha, 0.4)
    G.form = None
    G.Fire("UPDATE_SHAPESHIFT_FORM")
    frames(10)
    check("back", right.alpha, 1)
    equip(16)


lambda_spell = lua.eval("function(id) if id == 458 then return 6 elseif id == 777 then return 11 end end")
aura_at = lua.eval("function(_, i) if i == 1 then return { spellId = 777 } end end")


@case("riding a painted mount: its head behind the reins, its coat tinted; others only the reins")
def _():
    G.NS.FirstPersonMounts = lua.table_from({6: lua.table("horse", 0.2, 0.3, 0.4), 11: lua.table("horse_pinto")})
    equip(10, ARMOR, 2)
    two = G.Layer("two")
    name = lambda t: str(t.texture).rsplit("\\", 1)[-1]
    G.active = 6
    G.mounted = True
    frames(60)
    check("the reins to the bit", shown("two"), "reins_bit_leather")
    check("the horse", (name(two.mount), two.mount.shown), ("mount_horse", True))
    check("its coat", (name(two.coat), two.coat.shown), ("mount_horse_coat", True))
    light = two.mount.light
    check("tinted", [round(c / light, 3) for c in two.coat.color.values()], [0.2, 0.3, 0.4])
    G.speed = 14
    G.Fire("UNIT_AURA", "player")
    for _ in range(30):
        G.Frame()
        check("turns with the hands", two.mount.rotation, two.tex.rotation)
    G.speed = 0
    # another mount: down, and up with its own
    G.mounted = False
    frames(60)
    G.active = 11
    G.mounted = True
    frames(60)
    check("the pinto", (name(two.mount), two.mount.shown, two.coat.shown), ("mount_horse_pinto", True, False))
    # one without a painting: only the reins
    G.mounted = False
    frames(60)
    G.active = 99
    G.mounted = True
    frames(60)
    check("unpainted", (shown("two"), two.mount.shown), ("reins_leather", False))
    # the journal a moment late: found on a later look
    G.mounted = False
    frames(60)
    G.active = None
    G.mounted = True
    frames(10)
    check("not known yet", shown("two"), "reins_leather")
    G.active = 6
    frames(120)
    check("found", (shown("two"), name(two.mount)), ("reins_bit_leather", "mount_horse"))
    # not active in the journal (a mount from elsewhere): found by its buff
    G.mounted = False
    frames(60)
    G.active = None
    G.C_MountJournal.GetMountFromSpell = lambda_spell
    G.C_UnitAuras.GetAuraDataByIndex = aura_at
    G.mounted = True
    frames(120)
    check("by its buff", (shown("two"), name(two.mount)), ("reins_bit_leather", "mount_horse_pinto"))
    G.mounted = False
    frames(60)
    check("off", two.shown, False)
    G.active = None
