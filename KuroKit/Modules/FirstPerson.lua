-- First Person Hands: in first person (the camera zoomed all the way in) your hands are drawn at the bottom of the
-- screen, holding what you hold, as in a first-person game. Universal rather than per class or spell: one painted
-- picture per kind of weapon (the main hand at the lower right, an off-hand weapon mirrored at the lower left, a
-- shield or a held tome there too, your empty left hand when it holds nothing, a two-handed weapon in the middle),
-- and per kind of action:
--   a melee attack      the weapon winds up, swings through (a painted strike frame, a trail of light, a small
--                       shake on the hit) and comes back; dagger, fist and bare hands thrust instead; dual wielding
--                       takes turns; auto attack swings at your weapon's speed
--   a ranged attack     the ranged weapon comes out for a while: a bow drawn while Auto Shot is on and released at
--                       each shot, a gun or crossbow kicks back, a knife is thrown, a wand flicks
--   a spell             the left hand comes up palm up while it is cast, a ball of light above it in your class's
--                       colour that grows as the cast fills, sparks closing in around it; when the spell goes off
--                       the hand thrusts forward (a painted release frame) and the light flies off; a hunter's
--                       aimed shot draws the bow instead
--   a channelled spell  the hand is held out forward in a straining claw (a painted channel frame) gripping the
--                       light, a stream of sparks flowing from it to the middle of the screen until it stops
--   an instant spell    the hand snaps forward and the light bursts from the palm in a ring of sparks
--   food, drink         a drumstick or a tankard while you eat or drink
--   the hearthstone     the stone on your palm while it is cast
--   summoning a mount   a bridle held up while it is cast
--   riding              the mount's neck and head in front of you, both hands on its reins, bouncing with its
--                       gait: one painting per kind of beast (and its armoured swift kind), its coat tinted in the
--                       mount's own colour; a mount without a painting shows only the reins
--   a flight path       both hands on the harness of a griffin (Alliance) or a wyvern (Horde): lifted and dropped
--                       by the wing beats, banking into the turns
-- Shadowform darkens the hands to violet, wraps them in a dark aura with shadows smoking off them, and turns the
-- light violet. A druid in cat
-- or bear form sees its paws; in the other animal forms (and a shaman's Ghost Wolf) there are no hands to show.
-- Buffs show on the hands as a soft rim of light in their colour: a shield (Divine Shield, Divine Protection,
-- Blessing of Protection, Power Word: Shield, Ice Barrier, Mana Shield) shimmers; Ice Block frosts the hands;
-- a warrior's rage (Death Wish, Recklessness, Berserker Rage, Bloodrage, Enrage) throbs red, Berserker Stance
-- faintly; Inner Fire glows warm; a paladin's seal or a shaman's weapon imbue lights the weapon hand in its
-- colour; Lightning Shield's orbs circle the hand; stealth (Stealth, Shadowmeld) fades the hands.
-- In a fight the hands come up ready (an empty left hand makes a fist); out of one they hang lower and relaxed,
-- and now and then fidget (a turn of the weapon, a look at it). They breathe, bob and sway as you walk (more when
-- you run), lag behind when you turn, float in the air and dip on landing, flinch when you're hit, change by
-- sliding down and back up, and are darker indoors and at night. The gloves follow the ones you wear: cloth (also
-- with none), leather, mail or plate. On a wide screen the hands keep near the middle.
--
-- How: what you hold is read from your equipment (C_Item.GetItemInfoInstant: the weapon's and the gloves' kind);
-- what you do from your casts (UNIT_SPELLCAST_*): a spell with a cast time or channel, or one reaching further
-- than melee, is a spell; one reaching only melee range a melee attack (C_Spell.GetSpellInfo's range); Auto Shot,
-- Shoot and Throw, and a hunter's shots, ranged. Auto attack (IsCurrentSpell) swings at UnitAttackSpeed. Food and
-- drink are told by their spell's name (the game's own "Food" and "Drink", so in any language); a mount's summon by
-- C_MountJournal.GetMountFromSpell; a hit on you by UNIT_COMBAT's "WOUND"; a form by GetShapeshiftFormID (the game's
-- PRIEST_SHADOWFORM, ANIMAL_FORMS); the mount ridden by the journal's active one (C_MountJournal.GetMountInfoByID),
-- its painting and colour from Data/FirstPersonMounts.lua; a flight path by UnitOnTaxi, its beast by UnitFactionGroup; a buff by its name
-- (C_UnitAuras.GetAuraDataBySpellName, so any rank) while buffs can be read (C_Secrets.ShouldAurasBeSecret: not in a
-- fight), in a fight from your own casts of it, for about as long as it lasts; a weapon imbue from the cast and the
-- main hand's enchant (C_Item.GetWeaponEnchantInfo), remembered across a reload. In first person: GetCameraZoom under
-- FIRST. Every move is a list of keyframes (offset, turn, how far into the painted second frame) played frame by
-- frame on top of the walking, turning and stance; Texture:SetRotation turns the whole picture here (it isn't
-- clipped). The pictures hang from WorldFrame, so they stay when the interface is hidden.
-- Art: in the separate addon KuroKit_FirstPerson (its own download: about 190 MB of pictures, kept out of KuroKit
-- and its repository), Media/<picture>_<glove>.tga (the paws: <picture>.tga), <picture>_halo.tga and _shade.tga, made by
-- tools/make_firstperson.py from the painted sources; a mount: mount_<kind>.tga behind the reins_bit picture (they
-- meet at the bit rings), and over it mount_<kind>_coat.tga, its coat in grey, tinted.
local _, ns = ...

local M = ns:NewModule("FirstPerson", {
    title = "First Person Hands",
    group = "General",
    enabledByDefault = false,
    desc = "In first person (zoomed all the way in) your hands are drawn at the bottom of the screen, holding what "
        .. "you hold: one painted picture per kind of weapon, a shield or tome in the left hand, the left hand "
        .. "casting a ball of light, the weapon swinging as you attack, a bow, gun or wand for ranged attacks, food, "
        .. "drink, the hearthstone, a bridle while you summon a mount, your mount's head and its reins, and a "
        .. "griffin's or wyvern's "
        .. "harness on a flight path. The gloves follow the ones you wear; the hands come up in a fight and move "
        .. "with you; Shadowform darkens them, a druid sees its paws, and shields, seals, weapon imbues, rage, "
        .. "Inner Fire, Ice Block, Lightning Shield and stealth show on them. The pictures are a separate "
        .. "download: the KuroKit_FirstPerson addon, installed beside KuroKit.",
    defaults = { size = 85, imbue = nil },
    options = {
        { type = "slider", key = "size", name = "Size", min = 50, max = 120, step = 5,
            format = function(value) return ("%d%% of the screen's height"):format(value) end,
            tooltip = "How big the hands are drawn." },
    },
})

local ART = "KuroKit_FirstPerson" -- the addon with the pictures; without it the module stays off
local MEDIA = "Interface\\AddOns\\" .. ART .. "\\Media\\"
local FIRST = 0.6           -- yards: closer than this the camera is in first person
local SLIDE = 6             -- the hands' slide down and up: share of the way a second
local RANGED_FOR = 6        -- seconds a ranged weapon stays out after a ranged attack
local EAT_FOR = 30          -- seconds of eating or drinking at most
local LIGHT_EVERY = 2       -- seconds between looks at indoors and the time of day
local AUTO_ATTACK, AUTO_SHOT, HEARTHSTONE = 6603, 75, 8690
local FOOD, DRINK = 433, 430 -- (their names are the game's "Food" and "Drink")
local SHOOT = { [75] = true, [5019] = true, [3018] = true, [2764] = true, [2567] = true }
local RUN = 7               -- yards a second: moving while your speed is secret
local SINK = 0.1            -- the pictures stand this far (share of their size) below the screen's bottom edge, and
                            -- move up no further than that: the arm's painted end never shows
local SPREAD = 0.92         -- the hands' outer edges at most this many screen heights from the middle
local MELEE = 6             -- yards: a spell reaching no further is a melee attack
local FLASH = 0.6           -- seconds the casting hand stays up after its spell went off
local FIDGET = { 9, 16 }    -- seconds standing idle before a fidget, at least and at most
local SHADOWFORM = PRIEST_SHADOWFORM or 28 -- (GetShapeshiftFormID's)
local SHADOW = { 0.36, 0.27, 0.55 }        -- the hands' tint in Shadowform
local SHADOW_LIGHT = { 0.62, 0.32, 1 }     -- the spell's light in Shadowform
local FROST = { 0.72, 0.88, 1 }            -- the hands' tint in Ice Block
local WING_BEAT = 1.25      -- seconds a flight path beast's wing beat takes
local MOUNT_LOOK = 1        -- seconds between looks in the journal for the mount ridden, while it isn't known
local STEALTH_FORM = ROGUE_STEALTH or 30
local BERSERKER_FORM = 19   -- (a warrior's GetShapeshiftFormID in Berserker Stance)
-- Paws for the druid forms that have them (GetShapeshiftFormID; dire bear form is 8).
local PAWS = { [DRUID_CAT_FORM or 1] = "paw_cat", [DRUID_BEAR_FORM or 5] = "paw_bear", [8] = "paw_bear" }
local BARE = { paw_cat = true, paw_bear = true } -- (pictures without glove variants)
-- Buffs on the hands, in order (the first one on shows its rim of light): spell (any rank: told by name), how,
-- colour, seconds it lasts from your cast (in a fight, where the buff itself can't be read; 0: only when read).
local BUFFS = {
    { 642, "shield", { 1, 0.8, 0.3 }, 12 },       -- Divine Shield
    { 498, "shield", { 1, 0.8, 0.3 }, 8 },        -- Divine Protection
    { 1022, "shield", { 1, 0.8, 0.3 }, 10 },      -- Blessing of Protection
    { 11958, "frost", { 0.6, 0.85, 1 }, 10 },     -- Ice Block
    { 17, "shield", { 1, 0.95, 0.75 }, 30 },      -- Power Word: Shield
    { 11426, "shield", { 0.5, 0.8, 1 }, 60 },     -- Ice Barrier
    { 1463, "shield", { 0.72, 0.5, 1 }, 60 },     -- Mana Shield
    { 12292, "rage", { 1, 0.2, 0.1 }, 30 },       -- Death Wish
    { 1719, "rage", { 1, 0.2, 0.1 }, 15 },        -- Recklessness
    { 18499, "rage", { 1, 0.3, 0.1 }, 10 },       -- Berserker Rage
    { 2687, "rage", { 1, 0.3, 0.1 }, 10 },        -- Bloodrage
    { 12880, "rage", { 1, 0.3, 0.1 }, 0 },        -- Enrage (a talent's: not cast)
    { 588, "aura", { 1, 0.85, 0.55 }, 600 },      -- Inner Fire
    { 20154, "weapon", { 1, 0.82, 0.4 }, 30 },    -- Seal of Righteousness
    { 21082, "weapon", { 1, 0.75, 0.35 }, 30 },   -- Seal of the Crusader
    { 20375, "weapon", { 1, 0.68, 0.3 }, 30 },    -- Seal of Command
    { 20165, "weapon", { 1, 0.95, 0.6 }, 30 },    -- Seal of Light
    { 20166, "weapon", { 0.55, 0.8, 1 }, 30 },    -- Seal of Wisdom
    { 20164, "weapon", { 0.9, 0.8, 0.55 }, 30 },  -- Seal of Justice
    { 324, "orbs", { 0.6, 0.8, 1 }, 600 },        -- Lightning Shield
    { 1784, "fade", nil, 0 },                     -- Stealth (also its form)
    { 20580, "fade", nil, 0 },                    -- Shadowmeld (moving ends it: only when read)
}
-- A shaman's weapon imbues (cast on the main hand): their colours.
local IMBUES = {
    { 8017, { 0.9, 0.62, 0.3 } },   -- Rockbiter Weapon
    { 8024, { 1, 0.45, 0.15 } },    -- Flametongue Weapon
    { 8033, { 0.45, 0.75, 1 } },    -- Frostbrand Weapon
    { 8232, { 0.75, 1, 0.85 } },    -- Windfury Weapon
}
local BUFFS_EVERY = 1       -- seconds between looks at your buffs and your weapon's enchant

-- Which hand: right (lower right), left (lower left), two (bottom middle).
local LAYER = {
    sword1h = "right", axe1h = "right", mace1h = "right", dagger = "right", fist = "right", unarmed = "right",
    wand = "right", staff = "right", fishingpole = "right", thrown = "right", food = "right", drink = "right",
    hearthstone = "right", bridle = "right",
    polearm = "two", sword2h = "two", axe2h = "two", mace2h = "two", bow_drawn = "two", gun = "two",
    crossbow = "two", reins = "two", reins_bit = "two", flight_alliance = "two", flight_horde = "two", paw_cat = "two", paw_bear = "two",
    bow_idle = "left", cast = "left", shield = "left", offhand = "left", free_left = "left", free_fist = "left",
}
-- The weapon kinds (Enum.ItemWeaponSubclass) as pictures.
local WEAPON = {
    [0] = "axe1h", [1] = "axe2h", [2] = "bow", [3] = "gun", [4] = "mace1h", [5] = "mace2h", [6] = "polearm",
    [7] = "sword1h", [8] = "sword2h", [9] = "sword1h", [10] = "staff", [13] = "fist", [14] = "sword1h",
    [15] = "dagger", [16] = "thrown", [18] = "crossbow", [19] = "wand", [20] = "fishingpole",
}
local RANGED = { bow = true, gun = true, crossbow = true, thrown = true, wand = true }
-- Gloves (Enum.ItemArmorSubclass); none or anything else: cloth.
local GLOVE = { [1] = "cloth", [2] = "leather", [3] = "mail", [4] = "plate" }
-- How each picture attacks (the rest: "swing", or "heave" with both hands), and which have a painted strike frame.
local ATTACK = { dagger = "thrust", fist = "thrust", unarmed = "thrust", thrown = "throw", wand = "flick",
    gun = "kick", crossbow = "kick", bow_drawn = "loose", bow_idle = "flick", fishingpole = "flick", paw_cat = "swing" }
local STRIKES = { sword1h = true, axe1h = true, mace1h = true, dagger = true, fist = true, unarmed = true,
    staff = true, polearm = true, sword2h = true, axe2h = true, mace2h = true }
-- Where the light sits on the casting hand's pictures (share of the picture from its top left).
local ORB = { cast = { 0.355, 0.575 }, cast_release = { 0.49, 0.43 }, cast_channel = { 0.513, 0.421 } }

-- The moves: keyframes { at (share of the move), x, y (shares of the picture's size: + is right and up, toward
-- the middle for the right hand is -), turn (degrees, + is counterclockwise), into (0 to 1: the painted second
-- frame) }, eased between; `trail` the share at which a swing's trail of light is brightest, `hit` when it lands.
local MOVES = {
    swing = { time = 0.42, trail = 0.45, hit = 0.45,
        { 0, 0, 0, 0, 0 }, { 0.25, 0.03, 0.035, -12, 0 }, { 0.45, -0.1, -0.04, 26, 1 },
        { 0.58, -0.11, -0.05, 28, 1 }, { 1, 0, 0, 0, 0 } },
    heave = { time = 0.62, trail = 0.45, hit = 0.45,
        { 0, 0, 0, 0, 0 }, { 0.28, 0.04, 0.05, -10, 0 }, { 0.45, -0.08, -0.06, 20, 1 },
        { 0.6, -0.09, -0.07, 22, 1 }, { 1, 0, 0, 0, 0 } },
    thrust = { time = 0.32, hit = 0.42,
        { 0, 0, 0, 0, 0 }, { 0.22, 0.025, -0.035, -3, 0 }, { 0.42, -0.06, 0.06, 2, 1 },
        { 0.6, -0.06, 0.06, 2, 1 }, { 1, 0, 0, 0, 0 } },
    throw = { time = 0.45,
        { 0, 0, 0, 0, 0 }, { 0.3, 0.04, -0.04, -10, 0 }, { 0.5, -0.08, 0.12, 12, 0 }, { 1, 0, 0, 0, 0 } },
    kick = { time = 0.35,
        { 0, 0, 0, 0, 0 }, { 0.12, 0.01, -0.05, 4, 0 }, { 1, 0, 0, 0, 0 } },
    loose = { time = 0.3,
        { 0, 0, 0, 0, 0 }, { 0.15, 0, -0.025, 0, 0 }, { 1, 0, 0, 0, 0 } },
    flick = { time = 0.3,
        { 0, 0, 0, 0, 0 }, { 0.35, -0.03, 0.05, 6, 0 }, { 1, 0, 0, 0, 0 } },
    release = { time = 0.5,
        { 0, 0, 0, 0, 0 }, { 0.22, -0.07, 0.05, 0, 1 }, { 0.55, -0.07, 0.05, 0, 1 }, { 1, 0, 0, 0, 0 } },
    snap = { time = 0.36,
        { 0, 0, 0, 0, 0 }, { 0.18, -0.05, 0.07, -5, 1 }, { 0.45, -0.05, 0.07, -5, 1 }, { 1, 0, 0, 0, 0 } },
    twirl = { time = 1.1,
        { 0, 0, 0, 0, 0 }, { 0.3, 0, 0.02, -16, 0 }, { 0.62, 0, 0.02, 12, 0 }, { 1, 0, 0, 0, 0 } },
    look = { time = 1.7,
        { 0, 0, 0, 0, 0 }, { 0.28, -0.06, 0.06, 8, 0 }, { 0.72, -0.06, 0.06, 8, 0 }, { 1, 0, 0, 0, 0 } },
}

local root, layers, bolt
local gear = { main = "unarmed", glove = "cloth" }
local casting, castStart, castEnd, channel -- a spell being cast or channelled
local aiming, flashUntil = false, 0         -- a hunter's shot being cast (the bow drawn); the hand up after a spell
local eating, eatUntil, rangedUntil = nil, 0, 0
local holding, holdingId -- the hearthstone or a bridle, while its cast runs
local nextSwing, swingSpeed, offTurn = 0, 2, false
local lightAt, light = 0, 1
local orbColor = { 1, 0.85, 0.5 }
local shake = { untilAt = 0, size = 0 }
local fidgetAt = 0
local releaseAt -- an instant spell went off: the casting hand throws it as soon as it is up
local burst      -- an instant spell's ring of sparks: { start, seed }
local channelIn = 0 -- 0 to 1: the hand held out forward for a channel
local shadow, beast = false, false -- in Shadowform; in an animal form without paws
local paws, stealthed, berserker = nil, false, false -- the paws' picture; in a stealth form; in Berserker Stance
local buffOn, buffNames = {}, {} -- per BUFFS entry: until when it's on (math.huge: as long as it's there); its name
local imbue, buffsAt = nil, 0    -- the weapon imbue's colour
local faction = "alliance"

local function Secret(v) return issecretvalue and issecretvalue(v) end
local function Clamp(v, lo, hi) return v < lo and lo or v > hi and hi or v end

---------------------------------------------------------------------------
-- What you hold
---------------------------------------------------------------------------
local function Kind(slot)
    local id = GetInventoryItemID("player", slot)
    if not (id and C_Item and C_Item.GetItemInfoInstant) then return end
    local _, _, _, equipLoc, _, classID, subclassID = C_Item.GetItemInfoInstant(id)
    return classID, subclassID, equipLoc
end

local function ReadGear()
    local class, sub = Kind(16)
    local main = class == 2 and WEAPON[sub] or nil
    if main == "bow" then main = nil end
    gear.main = main or "unarmed"
    class, sub, gear.offLoc = Kind(17)
    gear.off, gear.offMirror = nil, false
    if class == 4 and sub == 6 then
        gear.off = "shield"
    elseif class == 4 and gear.offLoc == "INVTYPE_HOLDABLE" then
        gear.off = "offhand"
    elseif class == 2 and WEAPON[sub] and LAYER[WEAPON[sub]] == "right" then
        gear.off, gear.offMirror = WEAPON[sub], true
    end
    class, sub = Kind(18)
    gear.ranged = class == 2 and RANGED[WEAPON[sub] or ""] and WEAPON[sub] or nil
    class, sub = Kind(10)
    gear.glove = class == 4 and GLOVE[sub] or "cloth"
    -- (your attack speed is secret in a fight: read out of one, kept for it)
    local ok, speed = pcall(UnitAttackSpeed, "player")
    if ok and type(speed) == "number" and not Secret(speed) and speed > 0 then swingSpeed = speed end
end

-- The light's colour: your class's, toward white; your faction (the flight path's beast).
local function ReadColor()
    local _, class = UnitClass("player")
    local c = type(class) == "string" and not Secret(class) and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if c then orbColor = { 0.45 + 0.55 * c.r, 0.45 + 0.55 * c.g, 0.45 + 0.55 * c.b } end
    local ok, horde = pcall(function() return UnitFactionGroup("player") == "Horde" end)
    faction = ok and horde and "horde" or "alliance"
end

-- Shadowform; an animal form (no hands then).
local function ReadForm()
    local ok, form = pcall(GetShapeshiftFormID)
    if not ok or Secret(form) or type(form) ~= "number" then form = nil end
    shadow = form == SHADOWFORM
    paws = form and PAWS[form]
    beast = not paws and form ~= nil and ANIMAL_FORMS ~= nil and ANIMAL_FORMS[form] ~= nil
    stealthed = form == STEALTH_FORM
    local _, class = UnitClass("player")
    berserker = form == BERSERKER_FORM and class == "WARRIOR"
end

local function OrbColor()
    local c = shadow and SHADOW_LIGHT or orbColor
    return c[1], c[2], c[3]
end

---------------------------------------------------------------------------
-- What you do
---------------------------------------------------------------------------
local function SpellName(id)
    if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(id) end
    return GetSpellInfo and (GetSpellInfo(id)) or nil
end

local function Range(id)
    local info = C_Spell and C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(id)
    if type(info) == "table" then return info.maxRange or 0 end
    if GetSpellInfo then
        local _, _, _, _, _, maxRange = GetSpellInfo(id)
        return maxRange or 0
    end
    return 0
end

local function Hunter()
    local _, class = UnitClass("player")
    return class == "HUNTER"
end

-- Rage or energy: a fighter's own moves are no spells (a shout, a stomp: the weapon moves, no hand glows).
local function Fighter()
    local ok, power = pcall(UnitPowerType, "player")
    return ok and not Secret(power) and (power == 1 or power == 3)
end

-- "shot", "melee", "move" (a fighter's move that isn't a strike) or "spell".
local function Classify(id)
    if SHOOT[id] then return "shot" end
    local reach = Range(id)
    if reach > 0 and reach <= MELEE then return "melee" end
    if reach > MELEE and Hunter() and (gear.ranged == "bow" or gear.ranged == "gun" or gear.ranged == "crossbow") then
        return "shot"
    end
    if Fighter() then return "move" end
    return "spell"
end

-- "food" or "drink" if the spell is eating or drinking (told by its name: the game's own, in any language).
local function Eats(id)
    local name = SpellName(id)
    if not name then return end
    if name == SpellName(DRINK) then return "drink" end
    if name == SpellName(FOOD) then return "food" end
end

local function InFight()
    local fight = UnitAffectingCombat and UnitAffectingCombat("player")
    if Secret(fight) then fight = nil end
    return fight or InCombatLockdown() or false
end

---------------------------------------------------------------------------
-- Buffs
---------------------------------------------------------------------------
local function BuffName(i)
    if not buffNames[i] then buffNames[i] = SpellName(BUFFS[i][1]) end
    return buffNames[i]
end

-- Whether your buffs can be read now (in a fight they are secret).
local function BuffsReadable()
    if C_Secrets and C_Secrets.ShouldAurasBeSecret then
        local ok, secret = pcall(C_Secrets.ShouldAurasBeSecret)
        return ok and secret == false
    end
    return not InCombatLockdown()
end

-- Whether the main hand carries a temporary enchant (an imbue, a poison, an oil).
local function Enchanted()
    if not (C_Item and C_Item.GetWeaponEnchantInfo and Enum and Enum.WeaponSlot) then return end
    local ok, enchants = pcall(C_Item.GetWeaponEnchantInfo, Enum.WeaponSlot.MainHand)
    if not ok or type(enchants) ~= "table" or Secret(enchants) then return end
    for _, enchant in pairs(enchants) do
        if type(enchant) == "table" and enchant.hasEnchant == true then return true end
    end
    return false
end

local function ImbueColor(name)
    if not name then return end
    for _, imbued in ipairs(IMBUES) do
        if SpellName(imbued[1]) == name then return imbued[2] end
    end
end

-- Looks at your buffs (when they can be read) and your weapon's enchant.
local function ReadBuffs(now)
    buffsAt = now + BUFFS_EVERY
    if BuffsReadable() and C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName then
        for i in ipairs(BUFFS) do
            local name = BuffName(i)
            if name then
                local ok, aura = pcall(C_UnitAuras.GetAuraDataBySpellName, "player", name, "HELPFUL")
                if ok and not Secret(aura) then
                    if type(aura) ~= "table" then
                        buffOn[i] = nil
                    else
                        local ends = aura.expirationTime
                        buffOn[i] = type(ends) == "number" and not Secret(ends) and ends > 0 and ends or math.huge
                    end
                end
            end
        end
    end
    local enchanted = Enchanted()
    if enchanted == false then
        imbue, M.db.imbue = nil, nil
    elseif enchanted and not imbue then
        imbue = ImbueColor(M.db.imbue) -- (cast before a reload)
    end
end

-- One of your spells went off: a buff from the list, or a weapon imbue.
local function BuffCast(id, now)
    local name = SpellName(id)
    if not name then return end
    for i, buff in ipairs(BUFFS) do
        if buff[4] > 0 and BuffName(i) == name then buffOn[i] = now + buff[4] end
    end
    local color = ImbueColor(name)
    if color then imbue, M.db.imbue = color, name end
end

-- What shows now: the rim of light's { how, colour }, Lightning Shield's colour, whether faded, frosted.
local look = {}
local function Look(now)
    look.how, look.color, look.orbs, look.fade, look.frost = nil, nil, nil, stealthed, false
    for i, buff in ipairs(BUFFS) do
        if buffOn[i] and buffOn[i] > now then
            local how = buff[2]
            if how == "fade" then
                look.fade = true
            elseif how == "orbs" then
                look.orbs = buff[3]
            elseif not look.how then
                look.how, look.color = how, buff[3]
                if how == "frost" then look.frost = true end
            end
        elseif buffOn[i] then
            buffOn[i] = nil
        end
    end
    if not look.how and imbue then look.how, look.color = "weapon", imbue end
    if not look.how and berserker then look.how, look.color = "stance", { 1, 0.25, 0.1 } end
    if not look.how and shadow then look.how, look.color = "stance", { 0.55, 0.25, 0.95 } end
    return look
end

---------------------------------------------------------------------------
-- The pictures
---------------------------------------------------------------------------
local function Size() return WorldFrame:GetHeight() * M.db.size / 100 end

local function Additive(parent, file, layer)
    local tex = parent:CreateTexture(nil, layer or "OVERLAY")
    tex:SetTexture(MEDIA .. file)
    tex:SetBlendMode("ADD")
    tex:Hide()
    return tex
end

local function BuildLayer(name, point)
    local holder = CreateFrame("Frame", nil, root)
    holder.name, holder.point = name, point
    holder.tex = holder:CreateTexture(nil, "ARTWORK", nil, 1)
    holder.tex:SetAllPoints()
    -- (Shadowform's dark aura, behind the picture)
    holder.shade = holder:CreateTexture(nil, "ARTWORK", nil, 0)
    holder.shade:SetAllPoints()
    holder.shade:Hide()
    -- (and behind the second frame, faded over as the second frame is)
    holder.shadeAlt = holder:CreateTexture(nil, "ARTWORK", nil, 0)
    holder.shadeAlt:SetAllPoints()
    holder.shadeAlt:Hide()
    -- (the painted second frame of a move: a strike, the cast's release; faded in over the picture)
    holder.alt = holder:CreateTexture(nil, "ARTWORK", nil, 2)
    holder.alt:SetAllPoints()
    holder.alt:SetAlpha(0)
    holder.trail = Additive(holder, "swoosh")
    holder.trail:SetAllPoints()
    -- (a buff's rim of light around the picture and around its second frame)
    holder.halo = Additive(holder, "glow", "ARTWORK")
    holder.halo:SetAllPoints()
    holder.haloAlt = Additive(holder, "glow", "ARTWORK")
    holder.haloAlt:SetAllPoints()
    -- (Lightning Shield's orbs)
    holder.orbs = {}
    for i = 1, 3 do holder.orbs[i] = Additive(holder, "glow") end
    if name == "two" then
        -- (the mount: its painting behind the hands, its coat tinted over that)
        holder.mount = holder:CreateTexture(nil, "ARTWORK", nil, -3)
        holder.mount:SetAllPoints()
        holder.mount:Hide()
        holder.coat = holder:CreateTexture(nil, "ARTWORK", nil, -2)
        holder.coat:SetAllPoints()
        holder.coat:Hide()
    end
    holder.pos = 0 -- 0: down out of sight, 1: up
    holder.moves = 0
    if name == "left" then
        holder.glow = Additive(holder, "glow")
        holder.sparks = {}   -- (closing in on the light while a cast fills)
        for i = 1, 6 do holder.sparks[i] = Additive(holder, "spark") end
        holder.stream = {}   -- (flowing off a channel, bursting off an instant spell)
        for i = 1, 12 do holder.stream[i] = Additive(holder, "spark") end
    end
    -- (Shadowform's smoke: dark wisps and violet ones, rising off the hand)
    holder.wisps = {}
    for i = 1, 10 do
        local wisp = holder:CreateTexture(nil, "OVERLAY")
        wisp:SetTexture(MEDIA .. "wisp")
        wisp:SetBlendMode(i % 2 == 0 and "ADD" or "BLEND")
        wisp:Hide()
        holder.wisps[i] = wisp
    end
    return holder
end

local function Fit(layer)
    local size = Size()
    layer.size = size
    layer:SetSize(size, size)
end

-- The pictures are stretched well beyond their pixels: filtered smoothly, never snapped to the screen's
-- pixel grid (that steps their edges as they move). Set again after each texture, which resets it.
local function Smooth(tex)
    if tex.SetSnapToPixelGrid then
        tex:SetSnapToPixelGrid(false)
        tex:SetTexelSnappingBias(0)
    end
end

local function HasSecond(picture) return picture and (STRIKES[picture] or picture == "cast") end

local function File(picture) return MEDIA .. picture .. (BARE[picture] and "" or "_" .. gear.glove) end

-- The mount under the reins (an entry of ns.FirstPersonMounts), or none.
local function SetMount(layer, mount)
    layer.mountShown = mount
    if not layer.mount then return end
    layer.mount:SetShown(mount ~= nil)
    layer.coat:SetShown(mount ~= nil and mount[2] ~= nil)
    if not mount then return end
    layer.mount:SetTexture(MEDIA .. "mount_" .. mount[1])
    Smooth(layer.mount)
    if mount[2] then
        layer.coat:SetTexture(MEDIA .. "mount_" .. mount[1] .. "_coat")
        Smooth(layer.coat)
    end
    lightAt = 0 -- (its light and colour at once)
end

local function SetPicture(layer, picture, mirror, mount)
    layer.picture, layer.mirror = picture, mirror
    layer.move = nil
    SetMount(layer, picture and mount or nil)
    if not picture then
        layer.tex:SetTexture(nil)
        layer.alt:SetTexture(nil)
        return
    end
    layer.tex:SetTexture(File(picture))
    local second = HasSecond(picture) and (picture == "cast" and "cast_release" or picture .. "_strike")
    layer.alt:SetTexture(second and File(second) or nil)
    layer.second = second
    layer.halo:SetTexture(MEDIA .. picture .. "_halo")
    layer.haloAlt:SetTexture(second and (MEDIA .. second .. "_halo") or nil)
    layer.shade:SetTexture(MEDIA .. picture .. "_shade")
    layer.shadeAlt:SetTexture(second and (MEDIA .. second .. "_shade") or nil)
    for _, tex in ipairs({ layer.tex, layer.alt, layer.trail, layer.halo, layer.haloAlt, layer.shade, layer.shadeAlt }) do
        Smooth(tex)
        if mirror then tex:SetTexCoord(1, 0, 0, 1) else tex:SetTexCoord(0, 1, 0, 1) end
    end
    Fit(layer)
end

-- Starts a move on a layer.
local function Play(layer, how)
    if not (layer and layer.picture and MOVES[how]) then return end
    layer.move = { how = how, start = GetTime() }
    layer.moves = layer.moves + 1
end

-- A move's pose at time `now`: x, y, turn, into, trail, and whether it is over.
local function Ease(t) return t * t * (3 - 2 * t) end
local function Pose(move, now)
    local def = MOVES[move.how]
    local t = (now - move.start) / def.time
    if t >= 1 then return 0, 0, 0, 0, 0, true end
    local a, b = def[1], def[#def]
    for i = 2, #def do
        if def[i][1] >= t then a, b = def[i - 1], def[i] break end
    end
    local f = b[1] > a[1] and Ease((t - a[1]) / (b[1] - a[1])) or 1
    local function lerp(k) return a[k] + (b[k] - a[k]) * f end
    local trail = 0
    if def.trail then trail = math.max(0, 1 - math.abs(t - def.trail) / 0.14) end
    if def.hit and not move.hit and t >= def.hit then
        move.hit = true
        shake.untilAt, shake.size = now + 0.16, def.time > 0.5 and 0.012 or 0.007
    end
    return lerp(2), lerp(3), lerp(4), lerp(5), trail, false
end

---------------------------------------------------------------------------
-- What shows now
---------------------------------------------------------------------------
-- The mount you ride: its entry in ns.FirstPersonMounts ({ picture, r, g, b }), or nil (none painted, or not
-- known yet). Looked up in the journal (its active mount) once you're mounted, again now and then until found;
-- failing that, in your buffs (a mount's is its summon spell: C_MountJournal.GetMountFromSpell).
local ridden, riddenAt = nil, 0  -- the mount's ID; when the journal is next looked in
local function Ridden(now)
    if not ridden and now >= riddenAt and C_MountJournal and C_MountJournal.GetMountIDs then
        riddenAt = now + MOUNT_LOOK
        for _, id in ipairs(C_MountJournal.GetMountIDs() or {}) do
            if select(4, C_MountJournal.GetMountInfoByID(id)) then ridden = id break end
        end
        if not ridden and C_UnitAuras and C_UnitAuras.GetAuraDataByIndex and C_MountJournal.GetMountFromSpell then
            for i = 1, 40 do
                local aura = C_UnitAuras.GetAuraDataByIndex("player", i, "HELPFUL")
                if not aura then break end
                local spell = aura.spellId
                if type(spell) == "number" and not Secret(spell) then
                    local id = C_MountJournal.GetMountFromSpell(spell)
                    if id then ridden = id break end
                end
            end
        end
    end
    return ridden and ns.FirstPersonMounts and ns.FirstPersonMounts[ridden] or nil
end

-- { right = picture, left = picture, leftMirror = bool, two = picture, low = the two-handed one lowered,
--   mount = the mount under the reins }
local function Wanted(now, fight)
    local want = {}
    if not IsMounted() then ridden, riddenAt = nil, 0 end
    if UnitOnTaxi and UnitOnTaxi("player") then want.two = "flight_" .. faction return want end
    if paws then want.two = paws return want end
    if IsMounted() then
        want.mount = Ridden(now)
        want.two = want.mount and "reins_bit" or "reins"
        return want
    end
    if holding then want.right = holding return want end
    if eating then want.right = eating return want end
    local spell = casting or now < flashUntil
    -- (the empty left hand: a fist in a fighter's fight, relaxed otherwise)
    local free = fight and Fighter() and "free_fist" or "free_left"
    local ranged = gear.ranged and (now < rangedUntil or aiming)
    if ranged then
        local kind = gear.ranged
        if kind == "bow" then
            if aiming or (IsAutoRepeatSpell and IsAutoRepeatSpell(SpellName(AUTO_SHOT) or "")) then
                want.two = "bow_drawn"
            else
                want.left = "bow_idle"
            end
        elseif kind == "gun" or kind == "crossbow" then
            want.two = kind
        else
            want.right = kind -- thrown, wand: the left hand as with any one-handed weapon
            if spell then
                want.left = "cast"
            elseif gear.off then
                want.left, want.leftMirror = gear.off, gear.offMirror
            else
                want.left = free
            end
        end
        return want
    end
    local main = gear.main
    if LAYER[main] == "two" then
        want.two = main
        if spell then want.left, want.low = "cast", true end
    else
        want.right = main
        if spell then
            want.left = "cast"
        elseif gear.off then
            want.left, want.leftMirror = gear.off, gear.offMirror
        else
            want.left = free
        end
    end
    return want
end

local function Show(layer, picture, mirror, dt, low, mount)
    local target = picture and (low and 0.55 or 1) or 0
    if picture ~= layer.picture or (picture and mirror ~= layer.mirror) or layer.gloveShown ~= gear.glove
        or mount ~= layer.mountShown then
        -- (down first, then the new one comes up)
        layer.pos = math.max(0, layer.pos - SLIDE * dt)
        if layer.pos <= 0 then
            SetPicture(layer, picture, mirror, mount)
            layer.gloveShown = gear.glove
        end
    elseif layer.pos < target then
        layer.pos = math.min(target, layer.pos + SLIDE * dt)
    elseif layer.pos > target then
        layer.pos = math.max(target, layer.pos - SLIDE * dt)
    end
    layer:SetShown(layer.picture ~= nil and layer.pos > 0)
end

-- How fast you move (yards a second). Your speed is secret in a fight: then whether you move at all, at a run.
local function Speed()
    local speed = GetUnitSpeed and GetUnitSpeed("player")
    if type(speed) == "number" and not Secret(speed) then return speed end
    local moving = IsPlayerMoving and IsPlayerMoving()
    if moving and not Secret(moving) then return RUN end
    return 0
end

---------------------------------------------------------------------------
-- Motion
---------------------------------------------------------------------------
-- The hands breathe when you stand, bob and sway when you walk (in step with your speed; on a mount a gallop's
-- bounce). On top of that they hang on a spring (a little bounce): up and ready in a fight, lower out of one;
-- behind the turn when you turn (they lag the way the world goes by); floating up in the air; taking off,
-- landing and being hit knock them down. On a flight path the beast's wing beats lift and drop them and they bank
-- into the turns. In shares of the picture's size: motion.x, motion.y in all, motion.walkX the walking sway (the
-- two hands go opposite ways), motion.stance 0 (relaxed) to 1 (ready), motion.bank degrees.
local STIFF, DAMP = 110, 13
local motion = { x = 0, y = 0, sx = 0, sy = 0, vx = 0, vy = 0, walkX = 0, phase = 0, walk = 0, turn = 0, stance = 0,
    wing = 0, bank = 0 }
local lastFacing, wasFalling

local function Move(dt, now, fight)
    local m = motion
    dt = math.min(dt, 0.05)
    local flying = UnitOnTaxi and UnitOnTaxi("player") and true or false
    local speed = flying and 0 or Speed()
    local falling = not flying and IsFalling() and true or false
    local mounted = IsMounted() and true or false
    if speed > 0 and not falling then m.phase = m.phase + dt * (mounted and (5 + speed * 0.35) or (3 + speed * 0.8)) end
    m.walk = m.walk + (Clamp(speed / RUN, 0, 1.6) * (falling and 0 or 1) - m.walk) * math.min(1, dt * 6)
    m.walkX = mounted and 0 or math.sin(m.phase) * 0.022 * m.walk
    local bx = math.sin(now * 0.9) * 0.004
    local by = math.sin(now * 1.7) * 0.007 - math.abs(math.cos(m.phase)) * (mounted and 0.045 or 0.035) * m.walk
    m.stance = m.stance + ((fight and 1 or 0) - m.stance) * math.min(1, dt * 4)
    local tx, ty = 0, 0.02 + 0.05 * m.stance
    -- (turning left makes your facing grow; the world goes right by, and the hands lag that way)
    local facing = GetPlayerFacing and GetPlayerFacing()
    if type(facing) == "number" and not Secret(facing) and dt > 0 then
        if lastFacing then
            local d = facing - lastFacing
            if d > math.pi then d = d - 2 * math.pi elseif d < -math.pi then d = d + 2 * math.pi end
            m.turn = m.turn + (d / dt - m.turn) * math.min(1, dt * 12)
        end
        lastFacing = facing
    else
        lastFacing = nil
        m.turn = m.turn * (1 - math.min(1, dt * 12))
    end
    tx = tx + Clamp(m.turn * 0.03, -0.08, 0.08)
    if flying then
        -- (a wing beat: a lift on the downstroke, a sag after it; a shiver of wind; a bank into the turn)
        m.wing = m.wing + dt * 2 * math.pi / WING_BEAT
        by = by + math.sin(m.wing) * 0.02 + math.sin(m.wing * 2) * 0.006
        bx = bx + math.sin(now * 0.7) * 0.006 + math.sin(now * 23) * 0.0015
        m.bank = m.bank + (Clamp(m.turn * 18, -14, 14) - m.bank) * math.min(1, dt * 3)
    else
        m.bank = m.bank * (1 - math.min(1, dt * 6))
    end
    if falling then ty = ty + 0.03 end
    if falling ~= wasFalling and wasFalling ~= nil then
        m.vy = m.vy - (falling and 0.35 or 0.7)
    end
    wasFalling = falling
    m.vx = m.vx + (STIFF * (tx - m.sx) - DAMP * m.vx) * dt
    m.vy = m.vy + (STIFF * (ty - m.sy) - DAMP * m.vy) * dt
    m.sx, m.sy = m.sx + m.vx * dt, m.sy + m.vy * dt
    m.x, m.y = m.sx + bx, m.sy + by
end

-- A hit on you: a flinch.
local function Flinch()
    motion.vy = motion.vy - 0.8
    shake.untilAt, shake.size = GetTime() + 0.22, 0.012
end

local function Light(now)
    if now < lightAt then return end
    lightAt = now + LIGHT_EVERY
    light = 1
    if IsIndoors and IsIndoors() then
        light = 0.78
    elseif GetGameTime then
        local hour, minute = GetGameTime()
        local t = hour + minute / 60
        -- (full light from 7 to 19, dark from 21 to 5, in between a blend)
        if t >= 21 or t < 5 then
            light = 0.62
        elseif t < 7 then
            light = 0.62 + 0.38 * (t - 5) / 2
        elseif t > 19 then
            light = 1 - 0.38 * (t - 19) / 2
        end
    end
    local tint = shadow and SHADOW or look.frost and FROST or { 1, 1, 1 }
    for _, layer in pairs(layers) do
        layer.tex:SetVertexColor(light * tint[1], light * tint[2], light * tint[3])
        layer.alt:SetVertexColor(light * tint[1], light * tint[2], light * tint[3])
    end
    -- (the mount: only the light; its coat in its colour)
    local two = layers.two
    local mount = two.mountShown
    if two.mount and mount then
        two.mount:SetVertexColor(light, light, light)
        if mount[2] then two.coat:SetVertexColor(light * mount[2], light * mount[3], light * mount[4]) end
    end
end

local function Visible()
    if GetCameraZoom() >= FIRST then return false end
    if UnitIsDeadOrGhost("player") then return false end
    if beast then return false end
    if UnitInVehicle and UnitInVehicle("player") then return false end
    return true
end

-- Now and then, standing idle out of a fight: a fidget with what the main hand holds.
local function Fidget(now, fight)
    local layer = layers.two.picture and layers.two or layers.right
    local idle = not fight and Speed() == 0 and not IsFalling() and not casting and not layer.move
        and layer.picture and layer.pos >= 1
    if not idle then
        fidgetAt = math.max(fidgetAt, now + FIDGET[1])
        return
    end
    if now < fidgetAt then return end
    fidgetAt = now + FIDGET[1] + math.random() * (FIDGET[2] - FIDGET[1])
    Play(layer, math.random() < 0.5 and "twirl" or "look")
end

---------------------------------------------------------------------------
-- The cast's light
---------------------------------------------------------------------------
-- How far the cast has come (a channel's runs out), its flash after it went off; nil without one.
local function Fill(now)
    if casting and castEnd > castStart then
        local fill = Clamp((now - castStart) / (castEnd - castStart), 0, 1)
        return channel and 1 - fill * 0.5 or fill
    elseif now < flashUntil then
        return math.min(1, (flashUntil - now) / FLASH)
    end
end

local function Orb(now, fill)
    local layer = layers.left
    local glow, sparks = layer.glow, layer.sparks
    local how = layer.move and layer.move.how
    local forward = how == "release" or how == "snap"
    local picture = layer.picture == "cast"
        and (channelIn > 0.5 and "cast_channel" or forward and "cast_release" or "cast")
    if not (fill and picture) then
        glow:Hide()
        for _, spark in ipairs(sparks) do spark:Hide() end
        return
    end
    local size = layer.size or Size()
    local at = ORB[picture]
    local cx, cy = at[1] * size, -at[2] * size
    if layer.mirror then cx = size - cx end
    local r, g, b = OrbColor()
    -- (a channel's light throbs harder)
    local pulse = channelIn > 0.5 and 0.7 + 0.3 * math.sin(now * 15) or 0.85 + 0.15 * math.sin(now * 9)
    local across = size * (0.16 + 0.22 * fill) * (0.95 + 0.05 * math.sin(now * 13))
    glow:ClearAllPoints()
    glow:SetPoint("CENTER", layer, "TOPLEFT", cx, cy)
    glow:SetSize(across, across)
    glow:SetVertexColor(r, g, b)
    glow:SetAlpha((0.4 + 0.6 * fill) * pulse)
    glow:Show()
    -- (sparks circling in toward the light as the cast fills; none once it went off)
    local count = casting and not channel and math.ceil(fill * #sparks) or 0
    for i, spark in ipairs(sparks) do
        if i <= count then
            local angle = now * (2.4 + i * 0.3) + i * 2 * math.pi / #sparks
            local radius = size * (0.2 - 0.12 * fill) * (1 + 0.15 * math.sin(now * 5 + i))
            spark:ClearAllPoints()
            spark:SetPoint("CENTER", layer, "TOPLEFT", cx + math.cos(angle) * radius, cy + math.sin(angle) * radius * 0.6)
            spark:SetSize(size * 0.05, size * 0.05)
            spark:SetVertexColor(r, g, b)
            spark:SetAlpha(0.5 + 0.5 * math.sin(now * 11 + i))
            spark:Show()
        else
            spark:Hide()
        end
    end
end

-- Where on the casting hand's picture the light is (from its top left), and where the middle of the screen is
-- from there.
local function Palm(layer, picture)
    local size = layer.size or Size()
    local at = ORB[picture]
    local cx = at[1] * size
    if layer.mirror then cx = size - cx end
    return cx, -at[2] * size
end

local function Middle(layer)
    local left, bottom = layer:GetLeft(), layer:GetBottom()
    if not (left and bottom) then return end
    local size = layer.size or Size()
    return root:GetWidth() / 2 - left, root:GetHeight() * 0.55 - (bottom + size)
end

-- A channel's sparks flowing from the palm to the middle of the screen; an instant spell's ring of sparks
-- bursting from the palm.
local function Stream(now)
    local layer = layers.left
    local parts = layer.stream
    local t = burst and (now - burst.start) / 0.45
    if t and t >= 1 then burst, t = nil, nil end
    local flowing = casting and channel and channelIn > 0.3 and layer.picture == "cast" and layer:IsShown()
    local tx, ty
    if flowing then tx, ty = Middle(layer) end
    if not (tx or (t and layer.picture == "cast")) then
        for _, part in ipairs(parts) do part:Hide() end
        return
    end
    local size = layer.size or Size()
    local cx, cy = Palm(layer, tx and "cast_channel" or "cast_release")
    local r, g, b = OrbColor()
    for i, part in ipairs(parts) do
        local x, y, across, alpha
        if tx then
            local f = (now * 1.4 + i / #parts) % 1
            local wobble = math.sin(now * 7 + i * 1.7) * size * 0.03 * (1 - f)
            x, y = cx + (tx - cx) * f + wobble, cy + (ty - cy) * f + wobble * 0.5
            across, alpha = size * (0.07 - 0.045 * f), math.sin(math.pi * f) * 0.9 * channelIn
        else
            local angle = burst.seed + i * 2 * math.pi / #parts
            local reach = size * (0.03 + 0.27 * Ease(t)) * (0.8 + 0.2 * math.sin(i * 2.3))
            x, y = cx + math.cos(angle) * reach, cy + math.sin(angle) * reach * 0.75
            across, alpha = size * 0.065 * (1 - 0.6 * t), 1 - t * t
        end
        part:ClearAllPoints()
        part:SetPoint("CENTER", layer, "TOPLEFT", x, y)
        part:SetSize(across, across)
        part:SetVertexColor(r, g, b)
        part:SetAlpha(alpha)
        part:Show()
    end
end

-- Shadowform: smoke rising off the hands (from about where they are in the pictures), dark and violet in turns.
local SMOKE = { right = { { 0.62, 0.62 } }, left = { { 0.38, 0.62 } }, two = { { 0.32, 0.64 }, { 0.68, 0.64 } } }
local SMOKE_FOR = 1.7 -- seconds a wisp rises
local function Smoke(layer, now)
    local on = shadow and layer:IsShown() and layer.picture
    for i, wisp in ipairs(layer.wisps) do
        if not on then
            wisp:Hide()
        else
            local size = layer.size or Size()
            local cycle = now / SMOKE_FOR + i / #layer.wisps
            local f, n = cycle % 1, math.floor(cycle)
            local spots = SMOKE[layer.name]
            local spot = spots[(n + i) % #spots + 1]
            -- (off the hand where it is: moved along as the second frame comes over, by as much as its light
            -- stands elsewhere, as the claw of a channel does)
            local from, to = ORB[layer.picture], layer.second and ORB[layer.second]
            local k = from and to and layer.into or 0
            spot = { spot[1] + (k > 0 and (to[1] - from[1]) * k or 0), spot[2] + (k > 0 and (to[2] - from[2]) * k or 0) }
            -- (each rise starts somewhere else about the hand)
            local jx, jy = math.sin(n * 12.9898 + i * 4.1) * 0.09, math.sin(n * 78.233 + i * 2.7) * 0.1
            local x = (spot[1] + jx + math.sin(now * 1.3 + i) * 0.03 * f) * size
            local y = -(spot[2] + jy - 0.28 * f) * size
            wisp:ClearAllPoints()
            wisp:SetPoint("CENTER", layer, "TOPLEFT", layer.mirror and size - x or x, y)
            local across = size * (0.12 + 0.22 * f)
            wisp:SetSize(across, across)
            local fade = math.sin(math.pi * f)
            if i % 2 == 0 then
                wisp:SetVertexColor(0.45, 0.2, 0.75)
                wisp:SetAlpha(0.3 * fade)
            else
                wisp:SetVertexColor(0.05, 0.01, 0.1)
                wisp:SetAlpha(0.75 * fade)
            end
            wisp:Show()
        end
    end
end

-- The spell's light flying off from the hand toward the middle of the screen.
local function Bolt(now)
    if not bolt.start then bolt:Hide() return end
    local t = (now - bolt.start) / 0.32
    if t >= 1 then bolt.start = nil bolt:Hide() return end
    local e = Ease(t)
    local x = bolt.x0 + (bolt.x1 - bolt.x0) * e
    local y = bolt.y0 + (bolt.y1 - bolt.y0) * e
    local across = bolt.size * (1 - 0.8 * e)
    bolt:ClearAllPoints()
    bolt:SetPoint("CENTER", root, "BOTTOMLEFT", x, y)
    bolt:SetSize(across, across)
    bolt:SetVertexColor(OrbColor())
    bolt:SetAlpha(1 - t * t)
    bolt:Show()
end

local function Launch()
    local layer = layers.left
    if not (layer:IsShown() and layer.picture == "cast") then return end
    local left, bottom = layer:GetLeft(), layer:GetBottom()
    if not (left and bottom) then return end
    local size = layer.size or Size()
    local at = ORB.cast_release
    bolt.x0, bolt.y0 = left + at[1] * size, bottom + (1 - at[2]) * size
    bolt.x1, bolt.y1 = root:GetWidth() / 2, root:GetHeight() * 0.55
    bolt.size = size * 0.32
    bolt.start = GetTime()
end

---------------------------------------------------------------------------
-- Buffs on the hands
---------------------------------------------------------------------------
-- The layer holding the main hand's weapon (or both hands).
local function MainLayer() return layers.right.picture and layers.right or layers.two end

-- A buff's rim of light around the picture, turned with it, faded across into its second frame.
local function Rim(layer, now, into, radians, pivot)
    local how = look.how
    local a
    if not how or not layer.picture or (how == "weapon" and layer ~= MainLayer()) then
        a = nil
    elseif how == "shield" then
        a = 0.6 + 0.25 * math.sin(now * 5.5) * math.sin(now * 1.7)
    elseif how == "frost" then
        a = 0.85
    elseif how == "rage" then
        a = 0.4 + 0.35 * math.max(0, math.sin(now * 4.2)) ^ 3
    elseif how == "aura" then
        a = 0.4 + 0.12 * math.sin(now * 2)
    elseif how == "weapon" then
        a = 0.6 + 0.2 * math.sin(now * 3)
    else -- (a stance)
        a = 0.22 + 0.08 * math.sin(now * 2)
    end
    if not a then
        layer.halo:Hide()
        layer.haloAlt:Hide()
        return
    end
    local c = look.color
    layer.halo:SetVertexColor(c[1], c[2], c[3])
    layer.halo:SetRotation(radians, pivot)
    layer.halo:SetAlpha(a * (1 - into))
    layer.halo:Show()
    if layer.second then
        layer.haloAlt:SetVertexColor(c[1], c[2], c[3])
        layer.haloAlt:SetRotation(radians * 0.3, pivot)
        layer.haloAlt:SetAlpha(a * into)
        layer.haloAlt:Show()
    else
        layer.haloAlt:Hide()
    end
end

-- Lightning Shield's orbs circling the weapon hand.
local ORBIT = { right = { 0.6, 0.55 }, two = { 0.5, 0.55 }, left = { 0.4, 0.55 } }
local function Orbit(layer, now)
    local c = look.orbs
    local on = c and layer.picture and layer == MainLayer()
    for i, orb in ipairs(layer.orbs) do
        if not on then
            orb:Hide()
        else
            local size = layer.size or Size()
            local spot = ORBIT[layer.name]
            local angle = now * 2.2 + i * 2 * math.pi / #layer.orbs
            local x, y = (spot[1] + math.cos(angle) * 0.14) * size, -(spot[2] + math.sin(angle) * 0.05) * size
            orb:ClearAllPoints()
            orb:SetPoint("CENTER", layer, "TOPLEFT", x, y)
            -- (the ones behind the hand are smaller and dimmer)
            local near = 0.75 + 0.25 * math.sin(angle)
            orb:SetSize(size * 0.07 * near, size * 0.07 * near)
            orb:SetVertexColor(c[1], c[2], c[3])
            orb:SetAlpha((0.6 + 0.4 * math.sin(now * 23 + i * 2)) * near)
            orb:Show()
        end
    end
end

---------------------------------------------------------------------------
-- Every frame
---------------------------------------------------------------------------
local function Place(layer, now, fill)
    local size = layer.size or Size()
    local inward = layer.name == "left" and 1 or layer.name == "right" and -1 or 0
    local flip = layer.name == "left" and -1 or 1
    -- (the walking sway goes opposite ways for the two hands; a ready stance draws them in a little)
    local x = motion.x + (layer.name == "left" and -motion.walkX or motion.walkX) + inward * 0.02 * motion.stance
    local y = motion.y
    local turn, into, trail = 0, 0, 0
    if fill and layer.picture == "cast" then
        x = x + math.sin(now * 31) * 0.002 * fill
        y = y + 0.045 * fill + math.sin(now * 27) * 0.002 * fill
        -- (a channel: held out forward toward the middle, the release frame, straining)
        if channelIn > 0 then
            -- (the claw strains: a tremble, a slow clench)
            x = x + inward * 0.06 * channelIn + math.sin(now * 37) * 0.005 * channelIn
            y = y + (0.02 + 0.006 * math.sin(now * 3.1)) * channelIn
            into = channelIn
        end
    end
    if layer.name == "two" then turn = motion.bank end
    -- the move under way
    if layer.move then
        local mx, my, done
        local mturn, minto
        mx, my, mturn, minto, trail, done = Pose(layer.move, now)
        if done then layer.move = nil end
        -- (a move is drawn for the right hand: the left hand's goes the mirror way)
        x, y, turn, into = x + mx * flip, y + my, turn + mturn * flip, math.max(into, minto)
    end
    if now < shake.untilAt then
        local k = (shake.untilAt - now) / 0.2
        x = x + (math.random() - 0.5) * shake.size * k
        y = y + (math.random() - 0.5) * shake.size * k
    end
    local at = 0
    if layer.name ~= "two" then
        -- (the hands keep to the middle of a wide screen: as far apart as on a 16:10 one at most)
        local half = math.min(root:GetWidth() / 2, root:GetHeight() * SPREAD) - 0.04 * size
        at = layer.name == "left" and -half or half
    end
    local drop = (1 - layer.pos) * size * 0.7
    y = math.min(y, SINK - 0.005) - SINK
    layer:ClearAllPoints()
    layer:SetPoint(layer.point, root, "BOTTOM", at + x * size, y * size - drop)
    -- (turning about the wrist, low in the picture on the hand's side)
    local pivot = { x = layer.name == "two" and 0.5 or (layer.name == "left" and 0.3 or 0.7), y = 0.15 }
    if CreateVector2D then pivot = CreateVector2D(pivot.x, pivot.y) end
    local radians = math.rad(turn)
    -- (the casting hand's second frame: the clawed channel one during a channel, else the thrown release)
    if layer.picture == "cast" then
        local second = (casting and channel or channelIn > 0.02) and "cast_channel" or "cast_release"
        if layer.second ~= second then
            layer.second = second
            layer.alt:SetTexture(File(second))
            layer.haloAlt:SetTexture(MEDIA .. second .. "_halo")
            layer.shadeAlt:SetTexture(MEDIA .. second .. "_shade")
            Smooth(layer.alt)
            Smooth(layer.haloAlt)
            Smooth(layer.shadeAlt)
        end
    end
    layer.tex:SetRotation(radians, pivot)
    if layer.mount then
        layer.mount:SetRotation(radians, pivot)
        layer.coat:SetRotation(radians, pivot)
    end
    layer.alt:SetRotation(radians * 0.3, pivot)
    into = layer.second and into or 0
    layer.into = into
    layer.alt:SetAlpha(into)
    layer.tex:SetAlpha(1 - into * 0.95)
    -- (stealth: the hands faded)
    layer:SetAlpha(look.fade and 0.4 or 1)
    if shadow and layer.picture then
        -- (the dark aura of whichever frame shows: crossed over with the pictures)
        local dark = 0.85 + 0.15 * math.sin(now * 1.8)
        layer.shade:SetRotation(radians, pivot)
        layer.shade:SetVertexColor(0.07, 0.01, 0.13)
        layer.shade:SetAlpha(dark * (1 - into))
        layer.shade:Show()
        if layer.second and into > 0 then
            layer.shadeAlt:SetRotation(radians * 0.3, pivot)
            layer.shadeAlt:SetVertexColor(0.07, 0.01, 0.13)
            layer.shadeAlt:SetAlpha(dark * into)
            layer.shadeAlt:Show()
        else
            layer.shadeAlt:Hide()
        end
    else
        layer.shade:Hide()
        layer.shadeAlt:Hide()
    end
    Rim(layer, now, into, radians, pivot)
    Orbit(layer, now)
    if trail > 0 and layer.second then
        layer.trail:SetRotation(radians, pivot)
        layer.trail:SetAlpha(trail * 0.75)
        layer.trail:SetVertexColor(light, light, light)
        layer.trail:Show()
    else
        layer.trail:Hide()
    end
end

local function Step(dt)
    if not Visible() then root:Hide() return end
    root:Show()
    local now = GetTime()
    local fight = InFight()
    if now >= buffsAt then ReadBuffs(now) end
    local frosted = look.frost
    Look(now)
    if look.frost ~= frosted then lightAt = 0 end
    Light(now)
    if eating and (now > eatUntil or Speed() > 0 or IsFalling() or fight) then
        eating = nil
    end
    -- auto attack: a swing at your weapon's speed
    if IsCurrentSpell and IsCurrentSpell(AUTO_ATTACK) and not casting then
        if now >= nextSwing then
            -- (dual wielding: the two hands take turns, so twice as often)
            nextSwing = now + math.max(0.6, gear.offMirror and swingSpeed / 2 or swingSpeed)
            M.Attack("melee")
        end
    else
        nextSwing = math.max(nextSwing, now)
    end
    local want = Wanted(now, fight)
    channelIn = channelIn + (((casting and channel) and 1 or 0) - channelIn) * math.min(1, dt * 8)
    Move(dt, now, fight)
    Show(layers.right, want.right, false, dt)
    Show(layers.left, want.left, want.leftMirror, dt)
    Show(layers.two, want.two, false, dt, want.low, want.mount)
    Fidget(now, fight)
    if releaseAt and (now - releaseAt > 0.8 or layers.left.picture == "cast" and layers.left.pos > 0.7) then
        if now - releaseAt <= 0.8 then M.Attack("instant") end
        releaseAt = nil
    end
    local fill = Fill(now)
    for _, layer in pairs(layers) do Place(layer, now, fill) end
    Orb(now, fill)
    Stream(now)
    Bolt(now)
    for _, layer in pairs(layers) do Smoke(layer, now) end
end

-- An attack of some kind: the weapon that makes it moves.
function M.Attack(kind)
    if not root or not root:IsShown() then return end
    if kind == "shot" then
        local layer = gear.ranged == "bow" and (layers.two.picture == "bow_drawn" and layers.two or layers.left)
            or (gear.ranged == "thrown" or gear.ranged == "wand") and layers.right or layers.two
        Play(layer, ATTACK[layer.picture] or "kick")
        return
    end
    if kind == "spell" then
        if layers.left.picture == "cast" then
            Play(layers.left, "release")
            Launch()
        end
        return
    end
    if kind == "instant" then
        if layers.left.picture == "cast" then
            Play(layers.left, "snap")
            burst = { start = GetTime(), seed = math.random() * math.pi }
        end
        return
    end
    if kind == "move" then
        Play(layers.two.picture and layers.two or layers.right, "flick")
        return
    end
    -- melee: two-handed, or right and left taking turns when dual wielding
    if layers.two.picture and not layers.right.picture then
        Play(layers.two, ATTACK[layers.two.picture] or "heave")
        return
    end
    local layer = layers.right
    if gear.offMirror and offTurn and layers.left.picture == gear.off then layer = layers.left end
    offTurn = not offTurn
    Play(layer, ATTACK[layer.picture] or "swing")
end

---------------------------------------------------------------------------
-- Casts
---------------------------------------------------------------------------
local function CastStarted(id, channelled)
    if id == HEARTHSTONE then holding, holdingId = "hearthstone", id return end
    if C_MountJournal and C_MountJournal.GetMountFromSpell and C_MountJournal.GetMountFromSpell(id) then
        holding, holdingId = "bridle", id
        return
    end
    local eats = Eats(id)
    if eats then eating, eatUntil = eats, GetTime() + EAT_FOR return end
    eating = nil
    local kind = Classify(id)
    if kind == "shot" then
        aiming, rangedUntil = true, GetTime() + RANGED_FOR
        return
    end
    if kind ~= "spell" then return end
    local _, _, _, startMS, endMS
    if channelled then
        _, _, _, startMS, endMS = UnitChannelInfo("player")
    else
        _, _, _, startMS, endMS = UnitCastingInfo("player")
    end
    casting, channel = id, channelled
    local now = GetTime()
    castStart = type(startMS) == "number" and not Secret(startMS) and startMS / 1000 or now
    castEnd = type(endMS) == "number" and not Secret(endMS) and endMS / 1000 or now + 1.5
end

-- A cast or channel stopped, was interrupted or failed.
local function CastEnded(id)
    if id == holdingId then holding, holdingId = nil, nil end
    if casting and (id == casting or id == nil) then
        casting, channel = nil, false
    end
    aiming = false
end

local function Succeeded(id)
    local now = GetTime()
    BuffCast(id, now)
    if id == holdingId then holding, holdingId = nil, nil return end
    if aiming then
        aiming, rangedUntil = false, now + RANGED_FOR
        M.Attack("shot")
        return
    end
    if casting == id then
        -- (a channel's success comes as it starts: it stays up until it stops)
        if not channel then
            casting, flashUntil = nil, now + FLASH
            M.Attack("spell")
        end
        return
    end
    local eats = Eats(id)
    if eats then eating, eatUntil = eats, now + EAT_FOR return end
    if id == AUTO_ATTACK then return end
    local kind = Classify(id)
    if kind == "shot" then rangedUntil = now + RANGED_FOR end
    if kind == "spell" then
        flashUntil, releaseAt = now + FLASH + 0.3, now
        return
    end
    M.Attack(kind)
end

---------------------------------------------------------------------------
-- On
---------------------------------------------------------------------------
local function HasArt() return C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded(ART) end

function M:OnEnable()
    if not (GetCameraZoom and C_Item and C_Item.GetItemInfoInstant) then return end
    if not HasArt() then
        ns:Print("First Person Hands needs its pictures: install the " .. ART .. " addon beside KuroKit "
            .. "(and enable it), then restart the game.")
        return
    end
    root = CreateFrame("Frame", nil, WorldFrame)
    root:SetAllPoints(WorldFrame)
    root:SetFrameStrata("BACKGROUND")
    root:EnableMouse(false)
    root:Hide()
    layers = {
        two = BuildLayer("two", "BOTTOM"),
        right = BuildLayer("right", "BOTTOMRIGHT"),
        left = BuildLayer("left", "BOTTOMLEFT"),
    }
    bolt = Additive(root, "glow")
    for _, layer in pairs(layers) do Fit(layer) end
    ReadGear()
    ReadColor()
    ReadForm()

    local events = CreateFrame("Frame")
    events:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
    events:RegisterEvent("PLAYER_ENTERING_WORLD")
    events:RegisterEvent("DISPLAY_SIZE_CHANGED")
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
    events:RegisterEvent("UPDATE_SHAPESHIFT_FORM")
    events:RegisterEvent("UPDATE_SHAPESHIFT_FORMS")
    for _, event in ipairs({ "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_STOP",
        "UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_FAILED",
        "UNIT_SPELLCAST_SUCCEEDED", "UNIT_COMBAT", "UNIT_AURA" }) do
        events:RegisterUnitEvent(event, "player")
    end
    events:SetScript("OnEvent", function(_, event, unit, a, id)
        if event == "PLAYER_EQUIPMENT_CHANGED" or event == "PLAYER_ENTERING_WORLD" or event == "PLAYER_REGEN_ENABLED" then
            ReadGear()
            ReadColor()
            ReadForm()
            return
        elseif event == "UPDATE_SHAPESHIFT_FORM" or event == "UPDATE_SHAPESHIFT_FORMS" then
            ReadForm()
            lightAt = 0 -- (the tint at once)
            return
        elseif event == "DISPLAY_SIZE_CHANGED" then
            for _, layer in pairs(layers) do Fit(layer) end
            return
        elseif event == "UNIT_AURA" then
            buffsAt = 0 -- (a look at them on the next frame)
            return
        elseif event == "UNIT_COMBAT" then
            -- (what kind of hit it is can be read; the amount is secret)
            local ok, wound = pcall(function() return a == "WOUND" end)
            if ok and wound and root:IsShown() then Flinch() end
            return
        end
        if Secret(id) or type(id) ~= "number" then return end
        if event == "UNIT_SPELLCAST_START" then
            CastStarted(id, false)
        elseif event == "UNIT_SPELLCAST_CHANNEL_START" then
            CastStarted(id, true)
        elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
            Succeeded(id)
        elseif event == "UNIT_SPELLCAST_FAILED" then
            -- (pressing another spell mid-cast fails that one, not the cast)
            if id == casting or id == holdingId then CastEnded(id) end
        else
            CastEnded(id)
        end
    end)
    local driver = CreateFrame("Frame")
    driver:SetScript("OnUpdate", function(_, dt) ns.safecall(Step, dt) end)
    return true
end

function M:OnOptionChanged(key)
    if key == "size" and layers then
        for _, layer in pairs(layers) do Fit(layer) end
    end
end

function M:OnSlash()
    if not root then
        ns:Print(HasArt() and "First Person Hands: off (turn it on in the settings, then reload)."
            or ("First Person Hands: off, its pictures are missing (install the " .. ART .. " addon, then restart the game)."))
        return
    end
    ReadGear()
    ns:Print(("First Person Hands: main hand %s, off hand %s%s, ranged %s, gloves %s; camera at %.1f yards (first "
        .. "person under %.1f)."):format(gear.main, tostring(gear.off), gear.offMirror and " (mirrored)" or "",
        tostring(gear.ranged), gear.glove, GetCameraZoom(), FIRST))
    if IsMounted() then
        local mount = Ridden(GetTime())
        local name = ridden and C_MountJournal.GetMountInfoByID(ridden)
        ns:Print(("First Person Hands: riding %s (mount %s): %s."):format(tostring(name), tostring(ridden),
            mount and ("its picture is mount_" .. mount[1] .. (mount[2] and ", tinted" or ""))
                or "no picture for it yet (the plain reins)"))
    end
end
