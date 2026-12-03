-- Kill marker: on enemy health bars, the point from which a finishing spell
-- of yours works. A thin tick marks the point on the bar; once their health
-- is at or under it, the part of the bar below the tick lights in the
-- spell's colour and pulses: cast now. On your target's and focus's unit
-- frame, the Arc HUD's target arc and enemy nameplates. What is marked, per
-- class, for the spells you know (MARKS):
--   priest    Shadow Word: Death: where it kills. On Forever it costs you
--             30% of your maximum health when its target survives, so it is
--             free only as a finishing blow.
--   warlock   Shadowburn: where it kills (a kill gives a Soul Shard);
--             Decimation (talent): 35%, under which Shadow Bolt and Searing
--             Pain speed up Soul Fire
--   warrior   Execute: 20%, under which it can be used
--   paladin   Hammer of Wrath: 20%, under which it can be used
-- Two kinds of point:
--   kill      the lowest damage in the spell's description (your gear
--             included), so a low roll still kills. Not counted: what raises
--             the damage (Shadowform, Shadow Weaving, a crit: the mark is
--             cautious then) and what lowers it (a partial resist, a shield
--             on the enemy: the spell can still fail to kill).
--   percent   a share of their health: the first percentage in the spell's
--             description where that is the one (`read`), else the number
--             here.
--
-- How: an enemy's health, and often its maximum, is secret to addons, so
-- nothing is compared here. Two hidden status bars per mark:
--   place   over the health bar, its fill ending at the point (kill: range
--           0..their maximum health, value the damage; percent: 0..1, value
--           the share); the tick is anchored to that edge
--   gate    full while they are above the point, empty from the point down
--           (kill: range damage..damage + 1, value their health; percent:
--           share..share + a sliver, value their health's share). What
--           lights sits in a clipping window that is the gate's empty part.
-- On the arc the tick and the lit part are the health ring's own image seen
-- through windows anchored to the place bar's fill (a slice across the
-- point, and everything under it).
--
-- Your dots (any class): the damage your damage-over-time spells on an enemy
-- still have to do, taken off the end of its health: that part of the bar is
-- darkened, with a tick where its health ends up when they have run out.
-- Enough to kill: the health that is left flashes brighter and a skull on a
-- dark disc throbs in the middle of the bar, larger than a thin bar is high
-- (the bars' texts sit at their ends: nothing here covers them); on the arc
-- the health that is left flashes white, the skull on the ring's lower tip.
--   what a dot does   its description ("... 852 Shadow damage over 18 sec",
--                     English clients): the total and the time; ticks every
--                     3 seconds where the time divides by 3, else 2, else 1
--                     (1 for anything up to 5 seconds: a channel)
--   whose it is       a debuff on an enemy can't be read in combat and the
--                     combat log is closed to addons: a dot you cast is put
--                     on your target (as it was when the cast left you) and
--                     runs on your own clock from there. Cast again: the
--                     clock starts over. A dot cast on a mouseover or focus
--                     is put on your target.
--   did it land       UNIT_COMBAT still tells what happens to an enemy in
--                     view (your target, focus, a nameplate), though not
--                     whose doing it is:
--                       an avoid (MISS, RESIST, IMMUNE, ...) on it right at
--                       your cast: the dot is taken off again (a recast: the
--                       one before it stays). Not in the dot's school (the
--                       miss may be someone else's): out of sight until it
--                       ticks. A dodge or parry is no answer to a spell.
--                       a hit in the dot's school from its first tick time
--                       on: it landed. None by its second tick: taken off
--                       (a resist or immunity that wasn't told).
--                     Erring low: another attack avoided in the same instant
--                     takes a dot off that did land.
--   which enemy       by its GUID where that can be read (the open world);
--                     where it is secret (dungeons) by its nameplate unit
--                     while that is in view (UnitIsUnit with your target is
--                     allowed), else by "your target" until you change it.
-- Not counted: other players' dots, what raises or lowers a tick (their
-- debuffs, resists), healing they get.
-- The same two bars; the place bar runs from the bar's start to the edge of
-- their health and fills backwards from that edge, range 0..their health,
-- value the damage: its fill is the health your dots will take (all of it
-- when they kill).
-- Cost: four status bar calls per mark (six for the dots on a bar) and health event of your target,
-- your focus or a nameplate; the spells' descriptions read at most every
-- REREAD seconds; with dots up, their clocks looked at every DOT_STEP.
local _, ns = ...

local M = ns:NewModule("KillMark", {
    title = "Kill Marker",
    group = "Gameplay",
    desc = "A tick on enemy health bars (target and focus frame, Arc HUD, nameplates) where your finishing spell "
        .. "starts to work; once the enemy is under it, that part of the bar lights up and pulses. Only for "
        .. "spells you know. Priest: where Shadow Word: Death kills even on its lowest roll, so it won't cost you "
        .. "30% of your health. Warlock: where Shadowburn kills (a Soul Shard), and Decimation's 35%. Warrior: "
        .. "Execute's 20%. Paladin: Hammer of Wrath's 20%. Not counted: a resist or a shield on the enemy, and "
        .. "whether the spell is off cooldown. Every class: the damage your dots on an enemy still have to do is "
        .. "darkened at the end of its health, with a yellow tick where its health ends up; when your dots alone "
        .. "will kill it, the health that is left flashes and a skull throbs in the middle of the bar. Only your "
        .. "own dots, from the damage in their descriptions; a dot is put on the enemy you had targeted when "
        .. "you cast it, and taken off again when it was resisted, missed or never ticks. /kk killmark shows "
        .. "what was read, /kk killmark test draws a pretend dot on your target.",
})

-- What is marked (see the top). `spells`: rank 1 of the spell (Forever's own
-- ID first where it has one): your rank is found by its name. `color`: the
-- lit part (added to the bar's colour).
local SHADOW = { 0.7, 0.4, 1 }
local MARKS = {
    PRIEST = {
        { spells = { 1309595, 32379 }, kill = true, color = SHADOW },             -- Shadow Word: Death
    },
    WARLOCK = {
        { spells = { 440870 }, percent = 35, color = { 1, 0.45, 0.1 } },          -- Decimation
        { spells = { 17877 }, kill = true, color = SHADOW },                      -- Shadowburn
    },
    WARRIOR = {
        { spells = { 5308 }, percent = 20, read = true, color = { 1, 0.3, 0.15 } }, -- Execute
    },
    PALADIN = {
        { spells = { 24275 }, percent = 20, read = true, color = { 1, 0.8, 0.3 } }, -- Hammer of Wrath
    },
}
local WHITE = "Interface\\Buttons\\WHITE8X8"
local TICK_WIDTH = 2
local TICK_ALPHA = 0.75
local ZONE_ALPHA = 0.55
local ARC_TICK = 3             -- the tick across the arc, UI units high
local PULSE_LOW = 0.45         -- the lit part's dimmest point
local PULSE_TIME = 0.4         -- seconds per half pulse
local PAD = 2                  -- the gate's window reaches this far past the bar (the tick's edges)
local REREAD = 2               -- seconds between reads of the descriptions (spell power buffs come and go)
local SLIVER = 0.0001          -- a percent gate's width, as a share of their health
local DOT = { 1, 0.85, 0.3 }   -- your dots: the tick where their health ends up
-- Your dots will kill: the health that is left (white: no health bar is; on the arc over it, on a bar added
-- to it, so its texts stay readable), how fast it flashes, and the skull.
local LETHAL, LETHAL_ALPHA, LETHAL_ADD, LETHAL_TIME = { 1, 1, 1 }, 0.75, 0.5, 0.25
local SKULL = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull"
local DISC = "Interface\\CharacterFrame\\TempPortraitAlphaMask" -- (a white disc: the dark one behind the skull)
local SKULL_SIZE, SKULL_ARC = 20, 22 -- in the middle of a bar, on the arc's lower tip
local SKULL_THROB = 1.25             -- it grows to this and back
local DISC_SIZE, DISC_ALPHA = 1.2, 0.7 -- the disc: of the skull's size, how dark
local DOT_DARK = 0.5           -- how dark the health your dots will take is drawn
local DOT_STEP = 0.1           -- seconds between looks at your dots' clocks
local DOT_SENT = 4             -- a cast on its way this long: given up on
local TEST_TIME = 10           -- /kk killmark test: seconds
-- UNIT_COMBAT: what an avoided attack is called, and the schools' numbers.
local AVOIDS = { MISS = true, DODGE = true, PARRY = true, EVADE = true, IMMUNE = true, DEFLECT = true, RESIST = true,
    REFLECT = true }
local MELEE_AVOIDS = { DODGE = true, PARRY = true, DEFLECT = true } -- (no spell is dodged or parried)
local SURE_AVOIDS = { IMMUNE = true, EVADE = true, REFLECT = true }  -- (taken as yours whatever school is told)
local SCHOOLS = { Physical = 1, Holy = 2, Fire = 4, Nature = 8, Frost = 16, Shadow = 32, Arcane = 64 }
local OUTCOME_AFTER = 0.4      -- an avoid this soon after your cast is its answer,
local OUTCOME_BEFORE = 0.25    -- or this shortly before it (the events come in either order)
local TICK_SLACK = 0.75        -- a hit this near one of a dot's tick times is its tick
local EASE = Enum.StatusBarInterpolation and Enum.StatusBarInterpolation.ExponentialEaseOut

local defs = {}                -- your class's MARKS
local live = {}                -- [index in defs] = { id, name, value, text } while you know that spell
local readAt = 0
local barMarks = setmetatable({}, { __mode = "k" }) -- [health bar] = { [index in defs] = mark { frame, place, gate } }
local arcMarks = {}            -- [index in defs] = the mark on the Arc HUD's target arc
local plates = {}              -- [nameplate unit] = its health bar
local current = {}             -- [target / focus] = the health bar its marks are on now
-- Your dots
local dotInfo = {}             -- [spell ID] = { at, dot { id, name, total, seconds, ticks, step, channel, text } or nil }
local mobs = {}                -- [GUID, else nameplate unit, else "target"] = { [dot's name] = record }; a record:
                               -- { dot, at, expires, before (the one it replaced), decided, doubt, proven, unseen }
local plateUnits = {}          -- [nameplate unit] = true while it is in view
local targetPlate              -- your target's nameplate unit
local dotValue = {}            -- [unit] = the damage shown for its dots
local dotBars = setmetatable({}, { __mode = "k" }) -- [health bar] = its dot mark (false: can't be hung on it)
local dotArc                   -- the dot mark on the Arc HUD's target arc
local dotState = {}            -- (.value: handed to Show)
local sent                     -- a dot's cast on its way: { key, at }
local lastCast                 -- your last spell that went off: { id, name, dot, key } (for /kk killmark)
local lastAvoid = {}           -- the last avoid no dot of yours answered for: .key, .action, .school, .at
local lastHit = {}             -- the last UNIT_COMBAT on your target: .action, .school, .at (for /kk killmark)
local lastDrop                 -- the last dot taken off again, and why (for /kk killmark)
local testUntil                -- /kk killmark test: a pretend dot on your target until then
local clock = CreateFrame("Frame") -- runs while a dot of yours is on someone in view
clock:Hide()

local function Secret(v) return issecretvalue and issecretvalue(v) end

---------------------------------------------------------------------------
-- The spells
---------------------------------------------------------------------------
local function Clean(text)
    text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    return text
end

-- The lowest damage in a description (any language): the low end of the
-- first "low to high" pair, else the first number.
-- Without colour codes and thousands separators (1,966 / 1.966 / 1 966).
local function Plain(text)
    text = Clean(text):gsub("(%d)[,%.](%d%d%d)", "%1%2"):gsub("(%d)\194\160(%d%d%d)", "%1%2")
    return text
end

local function MinDamage(text)
    text = Plain(text)
    local first, last
    for digits in text:gmatch("%d+") do
        local n = tonumber(digits)
        first = first or n
        if last and n >= last and n <= last * 1.6 + 5 then return last end
        last = n
    end
    return first
end

-- The first percentage in a description ("20%", "20 %").
local function Percent(text)
    local n = tonumber(Clean(text):match("(%d+)[%s\194\160]*%%"))
    return n and n > 0 and n < 100 and n or nil
end

-- A mark's spell as you know it now; nil while you don't. `before`: what was
-- read last, kept while the description can't be read.
local function ReadOne(def, before)
    for _, id in ipairs(def.spells) do
        local name = C_Spell.GetSpellName(id)
        local info = name and C_Spell.GetSpellInfo(name) -- (by name: the rank you have)
        local known = info and info.spellID and C_SpellBook.IsSpellKnown(info.spellID) and info.spellID
        -- (a talent's passive may not be in the spellbook by name)
        if not known and IsPlayerSpell and IsPlayerSpell(id) then known = id end
        if known then
            local fixed = def.percent and { id = known, name = name, value = def.percent / 100 }
            if not (def.kill or def.read) then return fixed end
            local text = C_Spell.GetSpellDescription(known)
            if Secret(text) or type(text) ~= "string" or text == "" then
                if not Secret(text) then C_Spell.RequestLoadSpellData(known) end
                return before or fixed
            end
            if def.kill then
                local damage = MinDamage(text)
                return damage and { id = known, name = name, value = damage, text = text }
            end
            fixed.value = (Percent(text) or def.percent) / 100
            fixed.text = text
            return fixed
        end
    end
    return nil
end

-- Reads the spells again when that is due (`now`: at once); whether a point
-- changed.
local function Reread(now)
    local time = GetTime()
    if not now and time - readAt < REREAD then return false end
    readAt = time
    local changed = false
    for i, def in ipairs(defs) do
        local before = live[i]
        local after = ReadOne(def, before)
        if (before and before.value) ~= (after and after.value) then changed = true end
        live[i] = after
    end
    return changed
end

---------------------------------------------------------------------------
-- The marks
---------------------------------------------------------------------------
local function HiddenBar(parent, vertical)
    local bar = CreateFrame("StatusBar", nil, parent)
    bar:SetStatusBarTexture(WHITE)
    bar:GetStatusBarTexture():SetAlpha(0)
    if vertical then bar:SetOrientation("VERTICAL") end
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(0)
    return bar
end

-- The gate over `area` and its window: the gate's empty part, so the
-- window's children show only while the gate is empty. (Where the client
-- refuses that anchoring the window stays hidden: nothing ever lights.)
local function NewGate(parent, area, pad)
    pad = pad or PAD
    local gate = HiddenBar(parent)
    gate:SetPoint("TOPLEFT", area, "TOPLEFT", -pad, pad)
    gate:SetPoint("BOTTOMRIGHT", area, "BOTTOMRIGHT", pad, -pad)
    gate:SetValue(1)
    local window = CreateFrame("Frame", nil, gate)
    window:SetClipsChildren(true)
    local ok = pcall(function()
        window:SetPoint("TOPLEFT", gate:GetStatusBarTexture(), "TOPRIGHT")
        window:SetPoint("BOTTOMRIGHT", gate, "BOTTOMRIGHT")
    end)
    if not ok then window:Hide() end
    return gate, window, ok
end

-- The lit part's slow pulse (started again whenever it comes back in view);
-- `time`: seconds per half pulse, where not PULSE_TIME.
local function Pulse(frame, time)
    local group = frame:CreateAnimationGroup()
    group:SetLooping("BOUNCE")
    local fade = group:CreateAnimation("Alpha")
    fade:SetFromAlpha(1)
    fade:SetToAlpha(PULSE_LOW)
    fade:SetDuration(time or PULSE_TIME)
    fade:SetSmoothing("IN_OUT")
    frame:SetScript("OnShow", function() group:Play() end)
    group:Play()
end

-- The skull for dots that will kill: in a gate's `window` (so only then),
-- at `level`, on a dark disc, throbbing. Its frame, to be put in place.
local function Skull(window, level, size)
    local frame = CreateFrame("Frame", nil, window)
    frame:SetSize(size, size)
    frame:SetFrameLevel(level)
    local disc = frame:CreateTexture(nil, "ARTWORK")
    disc:SetTexture(DISC)
    disc:SetVertexColor(0, 0, 0, DISC_ALPHA)
    disc:SetSize(size * DISC_SIZE, size * DISC_SIZE)
    disc:SetPoint("CENTER")
    local skull = frame:CreateTexture(nil, "OVERLAY")
    skull:SetTexture(SKULL)
    skull:SetAllPoints()
    local group = frame:CreateAnimationGroup()
    group:SetLooping("BOUNCE")
    local grow = group:CreateAnimation("Scale")
    grow:SetScaleFrom(1, 1)
    grow:SetScaleTo(SKULL_THROB, SKULL_THROB)
    grow:SetDuration(LETHAL_TIME * 2)
    grow:SetSmoothing("IN_OUT")
    frame:SetScript("OnShow", function() group:Play() end)
    group:Play()
    return frame
end

-- A straight health bar's mark for defs[i].
local function BarMark(host, i)
    local set = barMarks[host]
    if not set then
        set = {}
        barMarks[host] = set
    end
    if set[i] then return set[i] end
    local color = defs[i].color
    local reverse = host.GetReverseFill and host:GetReverseFill() or false
    local edge = reverse and "LEFT" or "RIGHT"
    local place = HiddenBar(host)
    place:SetAllPoints(host)
    place:SetFrameLevel(host:GetFrameLevel() + 1)
    place:SetReverseFill(reverse)
    local fill = place:GetStatusBarTexture()
    local function Tick(parent, width, alpha)
        local tick = parent:CreateTexture(nil, "OVERLAY")
        tick:SetColorTexture(1, 1, 1, alpha)
        tick:SetWidth(width)
        tick:SetPoint("TOP", fill, "TOP" .. edge)
        tick:SetPoint("BOTTOM", fill, "BOTTOM" .. edge)
    end
    Tick(place, TICK_WIDTH, TICK_ALPHA)
    local gate, window, gated = NewGate(place, host)
    local lit = CreateFrame("Frame", nil, window)
    lit:SetAllPoints(gate)
    local zone = lit:CreateTexture(nil, "ARTWORK")
    zone:SetAllPoints(fill)
    zone:SetColorTexture(color[1], color[2], color[3], ZONE_ALPHA)
    zone:SetBlendMode("ADD")
    Tick(lit, TICK_WIDTH + 1, 1)
    Pulse(lit)
    set[i] = { frame = place, place = place, gate = gate, gated = gated, kill = defs[i].kill }
    return set[i]
end

-- The Arc HUD's target arc's mark for defs[i] (`create`: build it if it
-- isn't there).
local function ArcMark(i, create)
    if arcMarks[i] or not create then return arcMarks[i] end
    local A = ns.ArcHUD
    local s = A and A.sides and A.sides.target
    if not (s and A.FillRange) then return nil end
    local color = defs[i].color
    -- The health ring's fill rows in the arc's frame: health runs straight
    -- up them, from the ring's lower tip to where it meets the portrait.
    local low, high = A.FillRange(A.OUTER_RING)
    local span = 1 / (high - low)
    local rows = CreateFrame("Frame", nil, s.frame)
    rows:SetPoint("BOTTOMLEFT", s.frame, "BOTTOMLEFT", 0, -low * span * A.SIDE_H)
    rows:SetPoint("BOTTOMRIGHT", s.frame, "BOTTOMRIGHT", 0, -low * span * A.SIDE_H)
    rows:SetHeight(span * A.SIDE_H)
    rows:SetFrameLevel(s.power:GetFrameLevel() + 1)
    local place = HiddenBar(rows, true)
    place:SetAllPoints(rows)
    local fill = place:GetStatusBarTexture()
    -- The health ring's image, as far as `window` lets it show.
    local function Ring(window, r, g, b, alpha, blend)
        local ring = window:CreateTexture(nil, "ARTWORK")
        ring:SetAllPoints(s.frame)
        ring:SetTexture(A.MEDIA .. "ArcOuterRight")
        ring:SetBlendMode(blend)
        ring:SetVertexColor(r, g, b, alpha)
    end
    -- A window `height` high across the point.
    local function Slice(parent, height)
        local window = CreateFrame("Frame", nil, parent)
        window:SetClipsChildren(true)
        window:SetPoint("TOPLEFT", fill, "TOPLEFT", 0, height / 2)
        window:SetPoint("BOTTOMRIGHT", fill, "TOPRIGHT", 0, -height / 2)
        return window
    end
    Ring(Slice(place, ARC_TICK), 1, 1, 1, TICK_ALPHA, "BLEND")
    local gate, window, gated = NewGate(place, s.frame)
    local lit = CreateFrame("Frame", nil, window)
    lit:SetAllPoints(s.frame)
    local zone = CreateFrame("Frame", nil, lit) -- (everything under the point)
    zone:SetClipsChildren(true)
    zone:SetAllPoints(fill)
    Ring(zone, color[1], color[2], color[3], 1, "ADD")
    Ring(Slice(lit, ARC_TICK + 1), 1, 1, 1, 1, "BLEND")
    Pulse(lit)
    arcMarks[i] = { frame = rows, place = place, gate = gate, gated = gated, kill = defs[i].kill }
    return arcMarks[i]
end

-- A straight health bar's dot mark (`create`: build it if it isn't there):
-- its place bar runs from the bar's start to the edge of their health and
-- fills backwards from that edge. That edge is a hidden bar of our own with
-- their health in it (`mirror`), not the host's fill: nothing here hangs on
-- a texture of the game's own bars (a nameplate's).
local function DotBar(host, create)
    if dotBars[host] ~= nil or not create then return dotBars[host] or nil end
    dotBars[host] = false
    if not host.GetStatusBarTexture then return nil end
    local reverse = host.GetReverseFill and host:GetReverseFill() or false
    local edge, far = reverse and "LEFT" or "RIGHT", reverse and "RIGHT" or "LEFT"
    local mirror = HiddenBar(host)
    mirror:SetAllPoints(host)
    mirror:SetReverseFill(reverse)
    local health = mirror:GetStatusBarTexture()
    local place = HiddenBar(host)
    place:SetFrameLevel(host:GetFrameLevel() + 1)
    place:SetReverseFill(not reverse)
    place:Hide()
    if not pcall(function()
        place:SetPoint("TOP" .. far, host, "TOP" .. far)
        place:SetPoint("BOTTOM" .. edge, health, "BOTTOM" .. edge)
    end) then return nil end
    local fill = place:GetStatusBarTexture()
    local dark = place:CreateTexture(nil, "ARTWORK")
    dark:SetAllPoints(fill)
    dark:SetColorTexture(0, 0, 0, DOT_DARK)
    local tick = place:CreateTexture(nil, "OVERLAY")
    tick:SetColorTexture(DOT[1], DOT[2], DOT[3], 1)
    tick:SetWidth(TICK_WIDTH)
    tick:SetPoint("TOP", fill, "TOP" .. far)
    tick:SetPoint("BOTTOM", fill, "BOTTOM" .. far)
    -- Your dots will kill: the health that is left flashing brighter, and
    -- the skull in the bar's middle (taller than a thin bar: the gate
    -- reaches that far out).
    local gate, window, gated = NewGate(place, host, SKULL_SIZE * DISC_SIZE * SKULL_THROB / 2 + 1)
    local lit = CreateFrame("Frame", nil, window)
    lit:SetAllPoints(gate)
    local zone = lit:CreateTexture(nil, "ARTWORK")
    zone:SetAllPoints(place)
    zone:SetColorTexture(LETHAL[1], LETHAL[2], LETHAL[3], LETHAL_ADD)
    zone:SetBlendMode("ADD")
    Pulse(lit, LETHAL_TIME)
    Skull(window, lit:GetFrameLevel() + 1, SKULL_SIZE):SetPoint("CENTER", host, "CENTER")
    dotBars[host] = { frame = place, place = place, gate = gate, gated = gated, dot = true, mirror = mirror }
    return dotBars[host]
end

-- The Arc HUD's target arc's dot mark (`create`: build it if it isn't
-- there): the same, down the health ring from where their health stands.
local function DotArc(create)
    if dotArc ~= nil or not create then return dotArc or nil end
    local A = ns.ArcHUD
    local s = A and A.sides and A.sides.target
    if not (s and s.health and A.FillRange and A.ArcPoint and A.ARC_HALF) then return nil end
    dotArc = false -- (stays so when building it fails)
    local health = s.health:GetStatusBarTexture()
    local low, high = A.FillRange(A.OUTER_RING)
    local span = 1 / (high - low)
    local rows = CreateFrame("Frame", nil, s.frame) -- (the health ring's fill rows, as in ArcMark)
    rows:SetPoint("BOTTOMLEFT", s.frame, "BOTTOMLEFT", 0, -low * span * A.SIDE_H)
    rows:SetPoint("BOTTOMRIGHT", s.frame, "BOTTOMRIGHT", 0, -low * span * A.SIDE_H)
    rows:SetHeight(span * A.SIDE_H)
    rows:SetFrameLevel(s.power:GetFrameLevel() + 1)
    rows:Hide()
    local place = HiddenBar(rows, true) -- (from the ring's lower tip up to their health)
    place:SetReverseFill(true)
    place:SetPoint("TOPLEFT", health, "TOPLEFT")
    place:SetPoint("BOTTOMRIGHT", rows, "BOTTOMRIGHT")
    local fill = place:GetStatusBarTexture()
    local function Ring(window, r, g, b, alpha, blend)
        local ring = window:CreateTexture(nil, "ARTWORK")
        ring:SetAllPoints(s.frame)
        ring:SetTexture(A.MEDIA .. "ArcOuterRight")
        ring:SetBlendMode(blend)
        ring:SetVertexColor(r, g, b, alpha)
    end
    local function Window(parent, area)
        local window = CreateFrame("Frame", nil, parent)
        window:SetClipsChildren(true)
        if area then window:SetAllPoints(area) end
        return window
    end
    Ring(Window(place, fill), 0, 0, 0, DOT_DARK, "BLEND")
    local slice = Window(place) -- (across where their health ends up)
    slice:SetPoint("TOPLEFT", fill, "BOTTOMLEFT", 0, ARC_TICK / 2)
    slice:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT", 0, -ARC_TICK / 2)
    Ring(slice, DOT[1], DOT[2], DOT[3], 1, "BLEND")
    local gate, window, gated = NewGate(rows, s.frame)
    local lit = CreateFrame("Frame", nil, window)
    lit:SetAllPoints(s.frame)
    local left = Window(lit, place) -- (the health that is left)
    Ring(left, LETHAL[1], LETHAL[2], LETHAL[3], LETHAL_ALPHA, "BLEND")
    Pulse(lit, LETHAL_TIME)
    -- The skull on the ring's lower tip, where their health runs out.
    local x, y = A.ArcPoint(A.ARC_HALF, false, (A.OUTER_RING[1] + A.OUTER_RING[2]) / 2)
    Skull(window, left:GetFrameLevel() + 1, SKULL_ARC):SetPoint("CENTER", s.frame, "TOPLEFT", x, -y)
    dotArc = { frame = rows, place = place, gate = gate, gated = gated, dot = true }
    return dotArc
end

---------------------------------------------------------------------------
-- Feeding them
---------------------------------------------------------------------------
-- (Their health, its share and their maximum may be secret: only handed to
-- the bars.)
local function Feed(mark, unit, value)
    if mark.mirror then
        mark.mirror:SetMinMaxValues(0, UnitHealthMax(unit))
        mark.mirror:SetValue(UnitHealth(unit))
    end
    if mark.dot and testUntil and (unit == "target" or unit == targetPlate) then
        -- /kk killmark test: a quarter of their health, then enough to kill.
        mark.place:SetMinMaxValues(0, 1)
        mark.place:SetValue(0.25)
        mark.gate:SetMinMaxValues(0, 1)
        mark.gate:SetValue(testUntil - GetTime() > TEST_TIME / 2 and 1 or 0)
    elseif mark.dot then
        mark.place:SetMinMaxValues(0, UnitHealth(unit))
        if EASE then mark.place:SetValue(value, EASE) else mark.place:SetValue(value) end
        mark.gate:SetMinMaxValues(value, value + 1)
        mark.gate:SetValue(UnitHealth(unit))
    elseif mark.kill then
        mark.place:SetMinMaxValues(0, UnitHealthMax(unit))
        mark.place:SetValue(value)
        mark.gate:SetMinMaxValues(value, value + 1)
        mark.gate:SetValue(UnitHealth(unit))
    else
        mark.place:SetMinMaxValues(0, 1)
        mark.place:SetValue(value)
        mark.gate:SetMinMaxValues(value, value + SLIVER)
        mark.gate:SetValue(UnitHealthPercent(unit, false))
    end
end

-- `state`: the mark's spell as read (live[i]); none: out of sight.
local function Show(mark, unit, state)
    mark.frame:SetShown(state and pcall(Feed, mark, unit, state.value) or false)
end

-- A living enemy you can attack.
local function Wanted(unit)
    if not UnitExists(unit) then return false end
    local attackable = UnitCanAttack("player", unit)
    if Secret(attackable) or not attackable then return false end
    local dead = UnitIsDeadOrGhost(unit)
    return Secret(dead) or not dead
end

---------------------------------------------------------------------------
-- Your dots
---------------------------------------------------------------------------
-- What a spell does over time, from its description; nil for a spell that
-- is no dot.
local function DotInfo(id)
    local now = GetTime()
    local info = dotInfo[id]
    if info and now - info.at < REREAD then return info.dot end
    local text = C_Spell.GetSpellDescription(id)
    if Secret(text) or type(text) ~= "string" or text == "" then
        if not Secret(text) then C_Spell.RequestLoadSpellData(id) end
        return info and info.dot or nil
    end
    local plain = Plain(text)
    local at, _, total, school, seconds = plain:find("(%d+)%s+(%a*)%s*damage over (%d+%.?%d*) sec")
    total, seconds = tonumber(total), tonumber(seconds)
    -- ("Heals the target of 45 damage over 15 sec": no dot)
    if at and plain:sub(1, at):match("[^%.]*$"):find("[Hh]eal") then total = nil end
    local dot
    if total and seconds and total > 0 and seconds > 0 then
        local step = seconds <= 5 and 1 or (seconds % 3 == 0 and 3) or (seconds % 2 == 0 and 2) or 1
        local ticks = math.max(1, math.floor(seconds / step + 0.5))
        dot = { id = id, name = C_Spell.GetSpellName(id) or tostring(id), total = total, seconds = seconds,
            ticks = ticks, step = seconds / ticks, channel = seconds <= 5, text = text,
            mask = school == "" and SCHOOLS.Physical or SCHOOLS[school] } -- (a school not known: any)
    end
    dotInfo[id] = { at = now, dot = dot }
    return dot
end

-- A spell of yours that is a dot.
local function CastDot(id)
    if Secret(id) or type(id) ~= "number" then return nil end
    return DotInfo(id)
end

local function Same(a, b)
    local ok, same = pcall(UnitIsUnit, a, b)
    return ok and not Secret(same) and same == true
end

local function PlateOf(unit)
    for plate in pairs(plateUnits) do
        if Same(plate, unit) then return plate end
    end
    return nil
end

-- What `unit`'s dots are kept by; nil: not known whose they would be.
local function MobKey(unit)
    local ok, guid = pcall(UnitGUID, unit)
    if ok and not Secret(guid) and type(guid) == "string" then return guid end
    if unit == "target" then return targetPlate or "target" end
    if plateUnits[unit] then return unit end
    if Same(unit, "target") then return targetPlate or "target" end
    return PlateOf(unit)
end

-- The damage your dots on `unit` still have to do: their ticks to come.
local function DotDamage(unit, now)
    local key = MobKey(unit)
    local set = key and mobs[key]
    if not set then return 0 end
    local sum = 0
    for _, rec in pairs(set) do
        local left = rec.expires - now
        if left > 0 and not rec.doubt then
            local dot = rec.dot
            sum = sum + dot.total / dot.ticks * math.min(dot.ticks, math.floor(left / dot.step) + 1)
        end
    end
    return math.floor(sum + 0.5)
end

-- Whether what happens to this enemy reaches us now: it is your target,
-- your focus or has a nameplate.
local function InView(key)
    if key == "target" or plateUnits[key] then return true end
    if MobKey("target") == key or MobKey("focus") == key then return true end
    for plate in pairs(plateUnits) do
        if MobKey(plate) == key then return true end
    end
    return false
end

-- Whether a school told by UNIT_COMBAT is a dot's; nil: not told.
local function Fits(school, dot)
    if not dot.mask or Secret(school) or type(school) ~= "number" or school == 0 then return nil end
    return bit.band(school, dot.mask) ~= 0
end

-- Takes a dot off again: it didn't land. The one it replaced stays.
local function Undo(key, name, rec, why)
    local set = mobs[key]
    if not set or set[name] ~= rec then return end
    local before = rec.before
    set[name] = (before and before.expires > GetTime()) and before or nil
    lastDrop = name .. ": " .. why
end

-- An avoid on an enemy: the answer to the dot you just cast on it, if there
-- is one. Whether it was.
local function Avoided(key, action, school, now)
    local set = mobs[key]
    if not set then return false end
    for name, rec in pairs(set) do
        local dot = rec.dot
        local physical = dot.mask == SCHOOLS.Physical
        if not rec.decided and now - rec.at <= OUTCOME_AFTER and (physical or not MELEE_AVOIDS[action]) then
            rec.decided = true
            if SURE_AVOIDS[action] or physical or Fits(school, dot) or rec.before then
                Undo(key, name, rec, action)
            else
                rec.doubt = true -- (maybe someone else's miss: its first tick will tell)
                lastDrop = name .. ": " .. action .. " in another school, out of sight until it ticks"
            end
            return true
        end
    end
    return false
end

-- A hit on an enemy: a dot of yours that hasn't shown itself yet and is due
-- to tick now has landed. Whether one had been in doubt.
local function Hit(key, school, now)
    local set = mobs[key]
    if not set then return false end
    local changed = false
    for _, rec in pairs(set) do
        local dot = rec.dot
        local since = now - rec.at
        -- (from its first tick time on; not held to the exact rhythm: a dot
        -- that flies to its target, a Fireball's burn, starts later than the cast)
        if not rec.proven and Fits(school, dot) ~= false and since >= dot.step - TICK_SLACK then
            changed = changed or rec.doubt or false
            rec.proven, rec.doubt, rec.decided = true, nil, true
        end
    end
    return changed
end

-- What Show takes for `unit`'s dots; nil with nothing to come.
local function DotState(unit, wanted)
    if wanted and testUntil and (unit == "target" or unit == targetPlate) then
        dotValue[unit] = -1 -- (looked at again every step)
        dotState.value = 1
        return dotState
    end
    local damage = wanted and DotDamage(unit, GetTime()) or 0
    dotValue[unit] = damage
    if damage <= 0 then return nil end
    dotState.value = damage
    return dotState
end

-- The health bar in view on the target's / focus's unit frame: the Unit
-- Frames skin's own bar, else Blizzard's.
local function FrameBar(unit)
    local own = ns.OwnHealthBar and ns.OwnHealthBar(unit)
    if own then return own end
    local frame = unit == "target" and TargetFrame or FocusFrame
    local content = frame and frame.TargetFrameContent
    local main = content and content.TargetFrameContentMain
    local container = main and main.HealthBarsContainer
    return container and container.HealthBar
end

local function RefreshBar(host, unit, wanted)
    local set = barMarks[host]
    for i = 1, #defs do
        local state = wanted and live[i]
        local mark = state and BarMark(host, i) or (set and set[i])
        if mark then Show(mark, unit, state) end
    end
    local state = DotState(unit, wanted)
    local mark = DotBar(host, state)
    if mark then Show(mark, unit, state) end
end

local function Refresh(unit)
    local wanted = Wanted(unit)
    if unit == "target" or unit == "focus" then
        local host = FrameBar(unit)
        local old = current[unit]
        if old and old ~= host then RefreshBar(old, unit, false) end
        current[unit] = host
        if host then RefreshBar(host, unit, wanted) end
        if unit == "target" then
            for i = 1, #defs do
                local state = wanted and live[i]
                local mark = ArcMark(i, state)
                if mark then Show(mark, unit, state) end
            end
            local state = DotState(unit, wanted)
            local mark = DotArc(state)
            if mark then Show(mark, unit, state) end
        end
    elseif plates[unit] then
        RefreshBar(plates[unit], unit, wanted)
    end
end

local function RefreshAll()
    Refresh("target")
    Refresh("focus")
    for unit in pairs(plates) do Refresh(unit) end
end

local function OnUnit(_, unit)
    if not (unit == "target" or unit == "focus" or plates[unit]) then return end
    if Reread() then RefreshAll() else Refresh(unit) end
end

-- Another target: the dots kept by "your target" were the old one's.
local function OnTarget()
    mobs.target = nil
    if sent and sent.key == "target" then sent = nil end
    targetPlate = UnitExists("target") and PlateOf("target") or nil
    OnUnit(nil, "target")
end

-- A dot's cast leaves you: it is for your target as it is now.
local function OnSent(_, unit, _, _, id)
    if unit ~= "player" or not CastDot(id) then return end
    sent = Wanted("target") and { key = MobKey("target"), at = GetTime() } or nil
end

-- It went off: the dot runs from now.
local function OnSucceeded(_, unit, _, id)
    if unit ~= "player" or Secret(id) then return end
    local dot = CastDot(id)
    local now = GetTime()
    local key
    if dot then
        key = sent and now - sent.at <= DOT_SENT and sent.key or (Wanted("target") and MobKey("target")) or nil
        sent = nil
    end
    lastCast = { id = id, name = C_Spell.GetSpellName(id), dot = dot, key = key }
    if not key then return end
    mobs[key] = mobs[key] or {}
    local before = mobs[key][dot.name]
    mobs[key][dot.name] = { dot = dot, at = now, expires = now + dot.seconds,
        before = before and not before.doubt and before or nil }
    -- (its answer may have come just before it)
    if lastAvoid.key == key and now - lastAvoid.at <= OUTCOME_BEFORE then
        Avoided(key, lastAvoid.action, lastAvoid.school, now)
        lastAvoid.key = nil
    end
    clock:Show()
    RefreshAll()
end

-- Something happens to an enemy in view.
local function OnCombat(_, unit, action, _, _, school)
    if Secret(unit) or Secret(action) or not (unit == "target" or unit == "focus" or plateUnits[unit]) then return end
    local now = GetTime()
    if unit == "target" then lastHit.action, lastHit.school, lastHit.at = action, school, now end
    local key = MobKey(unit)
    if not key then return end
    local changed = false
    if AVOIDS[action] then
        changed = Avoided(key, action, school, now)
        if changed then lastAvoid.key = nil else
            lastAvoid.key, lastAvoid.action, lastAvoid.school, lastAvoid.at = key, action, school, now
        end
    elseif action == "WOUND" or action == "ABSORB" then
        changed = Hit(key, school, now)
    end
    if changed then RefreshAll() end
end

-- Your channel ends: what it would still have done is off.
local function OnChannelStop(_, unit)
    if unit ~= "player" then return end
    local any = false
    for _, set in pairs(mobs) do
        for name, rec in pairs(set) do
            if rec.dot.channel then
                set[name] = nil
                any = true
            end
        end
    end
    if any then RefreshAll() end
end

-- The clocks: a tick gone by is a tick less to come.
local waited = 0
clock:SetScript("OnUpdate", function(_, elapsed)
    waited = waited + elapsed
    if waited < DOT_STEP then return end
    waited = 0
    local now = GetTime()
    if testUntil and now >= testUntil then testUntil = nil end
    for key, set in pairs(mobs) do
        for name, rec in pairs(set) do
            if now >= rec.expires then
                set[name] = nil
            elseif not rec.proven and not rec.unseen then
                -- No tick seen by its second one, in view all the while: it
                -- isn't there.
                if not InView(key) then
                    rec.unseen = true
                elseif now > rec.at + 2 * rec.dot.step + TICK_SLACK then
                    Undo(key, name, rec, "no tick seen")
                end
            end
        end
        if not next(set) then mobs[key] = nil end
    end
    local function Look(unit)
        if DotDamage(unit, now) ~= (dotValue[unit] or 0) then ns.safecall(Refresh, unit) end
    end
    Look("target")
    Look("focus")
    for unit in pairs(plates) do Look(unit) end
    if not next(mobs) and not testUntil then clock:Hide() end
end)

local function PlateBar(unit)
    local plate = C_NamePlate.GetNamePlateForUnit(unit) -- no forbidden plates
    local frame = plate and plate.UnitFrame
    if not frame or frame:IsForbidden() then return nil end
    return frame.healthBar or (frame.HealthBarsContainer and frame.HealthBarsContainer.healthBar)
end

local function OnPlateAdded(_, unit)
    plateUnits[unit] = true
    mobs[unit] = nil
    if Same(unit, "target") then
        -- Your target comes into view: its dots are kept by its nameplate now.
        targetPlate = unit
        mobs[unit], mobs.target = mobs.target, nil
        if sent and sent.key == "target" then sent.key = unit end
    end
    plates[unit] = PlateBar(unit)
    OnUnit(nil, unit)
    if targetPlate == unit then Refresh("target") end
end

local function OnPlateRemoved(_, unit)
    local bar = plates[unit]
    plates[unit] = nil
    if bar then RefreshBar(bar, unit, false) end -- (the pooled plate may come back for a friend)
    plateUnits[unit], dotValue[unit] = nil, nil
    if targetPlate == unit then
        -- Your target goes out of view: its dots stay with "your target".
        targetPlate = nil
        mobs.target = mobs[unit]
        if sent and sent.key == unit then sent.key = "target" end
    elseif sent and sent.key == unit then
        sent = nil
    end
    mobs[unit] = nil
end

-- /kk killmark: what was read.
function M:OnSlash(args)
    if type(args) == "string" and args:lower():find("test", 1, true) then
        -- A pretend dot on your target: is the mark drawn at all?
        if not Wanted("target") then
            ns:Print("kill marker test: target an enemy first")
            return
        end
        testUntil = GetTime() + TEST_TIME
        clock:Show()
        Refresh("target")
        if targetPlate then Refresh(targetPlate) end
        ns:Print(("kill marker test: for %d seconds your target's health bars show a dot taking a quarter of its "
            .. "health, then one that kills"):format(TEST_TIME))
        return
    end
    Reread(true)
    RefreshAll()
    local known = 0
    for i = 1, #defs do
        local state = live[i]
        if state then
            known = known + 1
            if defs[i].kill then
                ns:Print(("kill marker: %s (spell %d) marked at %s health, the lowest damage in its description:"):format(
                    state.name, state.id, tostring(state.value)))
            else
                ns:Print(("kill marker: %s (spell %d) marked at %d%% of their health%s"):format(state.name, state.id,
                    math.floor(state.value * 100 + 0.5), state.text and ", read from its description:" or ""))
            end
            if state.text then ns:Print("  " .. state.text) end
        end
    end
    if known == 0 then
        ns:Print(#defs == 0 and "kill marker: no finishing spell to mark for this class (your dots are)"
            or "kill marker: none of its finishing spells are in your spellbook (your dots are marked)")
    end
    if not UnitExists("target") then
        ns:Print("  no target: target an enemy for what is marked on it")
        return
    end
    -- Your dots on the target.
    Refresh("target")
    local now = GetTime()
    local key = MobKey("target")
    local set = mobs[key] or {}
    local count = 0
    for _ in pairs(set) do count = count + 1 end
    ns:Print(("kill marker, your dots on the target (kept by %s): %d, %d damage to come"):format(key, count,
        DotDamage("target", now)))
    for _, rec in pairs(set) do
        local dot = rec.dot
        ns:Print(("  %s: %d over %s sec in %d ticks, %.1f sec left, %s"):format(dot.name, dot.total,
            tostring(dot.seconds), dot.ticks, math.max(0, rec.expires - now), rec.proven and "seen ticking"
            or rec.doubt and "in doubt (not counted until it ticks)" or "no tick seen yet"))
    end
    local function School(school) return Secret(school) and "hidden" or tostring(school) end
    if lastHit.at then
        ns:Print(("  last combat event on your target: %s, school %s, %.1f sec ago"):format(tostring(lastHit.action),
            School(lastHit.school), now - lastHit.at))
    else
        ns:Print("  no combat event on your target seen yet (hits, misses and resists come as UNIT_COMBAT)")
    end
    if lastDrop then ns:Print("  last dot taken off again: " .. lastDrop) end
    if lastCast then
        ns:Print(("  your last spell: %s (spell %d), %s"):format(tostring(lastCast.name), lastCast.id,
            lastCast.dot and ("a dot, put on " .. tostring(lastCast.key or "nobody: no enemy targeted"))
            or "no dot: no \"damage over N sec\" in its description"))
    else
        ns:Print("  no spell of yours seen going off yet")
    end
    local function State(mark)
        if mark == false then return "can't be hung there" end
        return mark and (mark.frame:IsShown() and "shown" or "hidden") or "not built"
    end
    local dotPlate = PlateBar("target")
    ns:Print(("  dot mark on the unit frame: %s, the arc: %s, the nameplate: %s"):format(
        State(current.target and dotBars[current.target]), State(dotArc), State(dotPlate and dotBars[dotPlate])))
    if known == 0 then return end
    local function Count(set)
        local shown, ungated = 0, 0
        for i = 1, #defs do
            local mark = set and set[i]
            if mark and mark.frame:IsShown() then
                shown = shown + 1
                if not mark.gated then ungated = ungated + 1 end
            end
        end
        return shown .. (ungated > 0 and (" (" .. ungated .. " tick only: the lit part can't be gated here)") or "")
    end
    local max = UnitHealthMax("target")
    local plateBar = PlateBar("target")
    ns:Print(("  target: %s, max health %s; marks on the unit frame: %s, the arc: %s, the nameplate: %s"):format(
        Wanted("target") and "an enemy" or "not marked (no living enemy)", Secret(max) and "hidden" or tostring(max),
        Count(current.target and barMarks[current.target]), Count(arcMarks), Count(plateBar and barMarks[plateBar])))
end

function M:OnEnable()
    local _, class = UnitClass("player")
    defs = MARKS[class] or {} -- (no finishing spell: your dots alone)
    local function Reload()
        Reread(true)
        RefreshAll()
    end
    ns:On("PLAYER_TARGET_CHANGED", OnTarget)
    ns:On("PLAYER_FOCUS_CHANGED", function() OnUnit(nil, "focus") end)
    ns:On("NAME_PLATE_UNIT_ADDED", OnPlateAdded)
    ns:On("NAME_PLATE_UNIT_REMOVED", OnPlateRemoved)
    ns:On("UNIT_SPELLCAST_SENT", OnSent)
    ns:On("UNIT_SPELLCAST_SUCCEEDED", OnSucceeded)
    ns:On("UNIT_SPELLCAST_CHANNEL_STOP", OnChannelStop)
    ns:On("UNIT_COMBAT", OnCombat)
    -- (a death, an enemy turning friendly: flags and faction)
    for _, event in ipairs({ "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_FLAGS", "UNIT_FACTION" }) do
        ns:On(event, OnUnit)
    end
    -- A new rank or talent, other gear, a level: the points change.
    for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "SPELLS_CHANGED", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_LEVEL_UP",
        "PLAYER_TALENT_UPDATE", "TRAIT_CONFIG_UPDATED" }) do
        ns:On(event, Reload)
    end
    Reload()
end
