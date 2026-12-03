-- Heal hints: beside each raid-style party frame a small grid of your heals,
-- each always in the same slot; the one that fits that player's health lights
-- up, the rest stay dim. A click casts it on that player (your target stays).
-- After them your cures, lit in the debuff's colour while that player has
-- something they remove, and last your big cooldowns (the rescues), lit only
-- for somebody about to die. Pets (the small frames under the party) get the
-- heals alone. For priests, druids, paladins and shamans.
-- Alone (no group) the same grid for yourself sits under the Arc HUD's
-- health arc (beside your player frame without the Arc HUD) and fades with
-- the player frame.
-- In a raid there is no room (and 40 times 13 buttons is too much): every
-- raid frame shows the heal that fits as one icon, and holding Alt over a
-- raid frame opens the grid for that player beside it, until Alt is let go.
-- Only for a healing spec: shown while your talent points in your class's
-- healing trees are at least those in its other trees (a priest: Discipline
-- and Holy against Shadow), or while your group has you as its healer. It
-- follows a respec and a spec switch. /kk healhints on | off: always or
-- never on this character, whatever the spec; auto: by spec again.
-- (In place of the SmartHeal addon: its idea of health bands the client
-- applies, without its own party rows, options, messages and statistics.)
--
-- Why one fixed button per heal: health is a secret value, so an addon can't
-- decide in combat which spell a button casts. The player's click decides;
-- the lighting is the hint.
--
-- How a heal's hint works: for every slot a step curve says in which part of
-- the health bar (0..1) that heal is the right one. The game applies the
-- curve to the hidden health (UnitHealthPercent with a curve, incoming heals
-- counted) and its answer goes straight into SetAlpha: we never see it.
-- The bands come from what is readable:
--   * each heal's amount (the numbers in its description: gear included)
--     and cast time
--   * the player's maximum health when the game shows it; else yours, more
--     for a tank; else the largest heal counts as HEAL_SHARE of a bar
--   * how fast they lose health (UNIT_COMBAT, when its amounts are readable)
--   * your heal-over-time and shield on them and your cooldowns, known from
--     your own casts (auras and cooldowns are hidden in a fight)
--   * whether you have the mana (C_Spell.IsSpellUsable): a heal you can't
--     pay for is tinted blue and the hint moves to one you can
-- The pick for a health level: nothing above IGNORE missing; the fast heal
-- under EMERGENCY; the heal-over-time for a small gap; else the smallest
-- heal that covers the gap (plus what they lose while you cast) and lands
-- before they'd die, else the largest that lands in time. Lit as well: the
-- shield when they are low or dying fast (unless it can't be cast on them),
-- instant heals with a short cooldown in an emergency while they are ready,
-- and the heal for both of you while you are hurt too (its lit part sits in
-- a frame whose alpha follows your own health: the two multiply).
-- The rescues (cooldowns of minutes: Divine Grace, Lay on Hands) are no part
-- of that: they stand apart and light white, only under RESCUE_BELOW health
-- or with RESCUE_DYING seconds to live.
--
-- How a cure's hint works: in a fight an addon can't read anybody's debuffs
-- (every read throws on this client). The game can show them: a
-- CustomAuraContainer on each cure button, for the frame's unit, with one
-- slot for the harmful auras you can remove of the kinds that cure removes.
-- The game shows and hides the slot's frame (the lit icon) and colours its
-- edge by the debuff's kind; we never learn whether it is shown.
--
-- The strip: secure buttons on Blizzard's party member frames (children, so
-- they show, hide and fade out of range with them, and cast on the frame's
-- unit through "useparent-unit"); made and laid out only out of combat.
-- Beside the frame in two rows within its height: the special heals over
-- the direct ones, then a column of cures, then a column of rescues (a pet's
-- frame is half as high: one row). A party laid out in a row has them over
-- each frame, within its width: a line of special heals, a line of direct
-- ones, a line of cures and rescues. The pets' frames sit in a row of their
-- own under the party's there: their heals go under them.
--
-- In a raid. The hint: on each raid frame the icons of the heals a pick can
-- be (heal over time, fast heal, the direct ones), all on one spot, each
-- with its band as alpha: the game shows the one that fits. A rescue's band
-- is a white edge round it. Plain textures, so they follow Blizzard's frames
-- in a fight too.
-- The grid: one set of secure buttons on a secure frame of our own (the
-- pop-out). An addon can't move or re-aim buttons in a fight; the game's
-- secure handlers can. A state driver tells the pop-out when Alt goes down
-- in a raid; its restricted snippet finds the raid frame under the mouse
-- (frame references handed over out of combat), takes that frame's unit and
-- place and shows itself; Alt up hides it. The buttons cast on the
-- pop-out's unit ("useparent-unit"), laid out beside it like a party
-- member's. Its own unit attribute changing tells us whose health to light
-- it for. No script of Blizzard's raid frames is touched. On hover alone it
-- would be in the way: it covers the raid frames beside it, so the mouse
-- could never reach those.
-- Its cures aren't lit (the game's aura display can't change player in a
-- fight): they carry their debuff kind's colour, as Blizzard's cure pulse
-- on the raid frame does.
--
-- Alone. A secure frame of our own stands in for a party member's frame,
-- with "player" as its unit and the grid beside it. With the Arc HUD: under
-- your arc's lower tip, below its health and power texts, the grid's right
-- edge on theirs (where you look at your health in a fight). Without: as
-- large as your player frame's block and put where that is, the grid on the
-- side away from the screen's middle. Placed by screen position, not
-- anchored (those frames must stay free to be laid out), always in the same
-- spot. A secure state driver hides it in a group. It takes the
-- player frame's alpha (so it fades as Frame Fading fades that), and while
-- unseen out of combat its buttons take no clicks.
-- Cost: a few SetAlpha calls per health event of a group member (or yours),
-- and a check of the bands twice a second.
local _, ns = ...

local M = ns:NewModule("HealHints", {
    title = "Heal Hints",
    group = "Gameplay",
    desc = "Healers: beside each raid-style party frame a small grid of your heals, cures and big cooldowns. The "
        .. "heal that fits that player's health lights up, a cure while they have something it removes, a big "
        .. "cooldown only for somebody about to die; a click casts it on them without changing your target. In a "
        .. "raid each frame shows the heal that fits as an icon; hold Alt over a raid frame for its grid. Alone, "
        .. "your own grid sits under the Arc HUD's health arc (beside your player frame without the Arc HUD). "
        .. "Hidden while your talents aren't a healing spec (/kk healhints on shows them anyway).",
})

local MAX_HEALS = 9                -- heal buttons on a strip,
local MAX_CURES = 2                -- ... cure buttons after them,
local MAX_RESCUES = 2              -- ... and the big cooldowns last
local MAX_SLOTS = MAX_HEALS + MAX_RESCUES
local MIN_DIRECT = 3               -- direct heal ranks at least,
local MAX_DIRECT = 5               -- ... and at most (they share a row)
local ICON_MAX = 28                -- the icons: at most this,
local ICON_MIN = 15                -- ... and at least this for a second row (or the lines wrap)
local SOLO_ICON = 32               -- your own grid's icons (nothing beside it to fit between)
local SOLO_GAP = 6                 -- your own grid under the Arc HUD's texts
local ROW_MARGIN = 2               -- px free round a frame's icons (each frame's stand apart)
local GAP = 2                      -- px between icons
local STRIP_GAP = 4                -- px between the frame and its strip
local CURE_GAP = 6                 -- px between the heals, the cures and the rescues
local DIM = 0.3                    -- an unlit icon
local TICK = 0.5                   -- seconds between checks of what the bands depend on

-- The pick (shares of a health bar; seconds).
local IGNORE = 0.08                -- less missing than this: no hint
local EMERGENCY = 0.45             -- health under this: the fast heal, the instants
local HOT_MAX = 0.16               -- a gap up to this: the heal-over-time
local COVER = 0.9                  -- a heal fits when it covers this much of the gap
local REACTION = 0.3               -- seconds before your cast starts
local SAFETY = 0.7                 -- a cast must land within this share of the time they have left
local SHIELD_BELOW = 0.5           -- the shield: health under this,
local DYING = 4                    -- ... or this few seconds to live (the instants too)
local BOTH_GAP = 0.2               -- the heal for both of you: each missing this much
local RESCUE_BELOW = 0.2           -- a rescue: health under this,
local RESCUE_DYING = 2             -- ... or this few seconds to live
local HEAL_SHARE = 0.6             -- nobody's health known: the largest heal counts as this much of a bar
local TANK_HEALTH = 1.4            -- a tank's health against yours, when theirs is hidden
local DAMAGE_TIME = 4              -- seconds the damage taken is averaged over
local SHIELD_LOCK = 15             -- seconds after your shield before they can have another (Weakened Soul)
local STEPS = 50                   -- health levels a band is worked out for
local CURE_FILTER = "HARMFUL|RAID" -- the harmful auras you can remove (Blizzard's dispel displays' filter)
local CURE_SLOT = "cure"

-- The talent trees that heal, by their place in the talent window (left to
-- right, as the game lists them).
local HEAL_TREES = {
    PRIEST = { true, true, false },   -- Discipline, Holy; not Shadow
    PALADIN = { true, false, false }, -- Holy; not Protection, Retribution
    DRUID = { false, false, true },   -- Restoration; not Balance, Feral
    SHAMAN = { false, false, true },  -- Restoration; not Elemental, Enhancement
}

-- Glow colours by kind (a cure's comes from the debuff).
local COLORS = {
    hot = { 0.3, 1, 0.4 },
    shield = { 0.4, 0.7, 1 },
    flash = { 1, 0.3, 0.25 },
    heal = { 1, 0.82, 0.2 },
    instant = { 1, 0.55, 0.1 },
    both = { 1, 0.82, 0.2 },
    rescue = { 1, 1, 1 },
}
-- A debuff kind's colour (the demo's lit cures, the raid pop-out's cures).
local TYPE_COLORS = {
    Magic = { 0.2, 0.6, 1 }, Curse = { 0.6, 0, 1 }, Disease = { 0.6, 0.4, 0 }, Poison = { 0, 0.6, 0 },
}
-- In a raid.
local HINT_SHARE = 0.5             -- the hint icon: this much of the health bar's height,
local HINT_MIN, HINT_MAX = 12, 22  -- ... within these
local POP_PAD = 3                  -- px of dark backing round the pop-out's grid
local POP_OPEN = "[mod:alt,group:raid] open; closed" -- when the pop-out is open

-- Your heals (spell IDs, every rank, lowest first; the highest you know is
-- the slot's, cast by name where `named`: Forever's own spells, whose higher
-- ranks' IDs aren't all known here).
--   hot      heals over `time` seconds          shield   absorbs
--   flash    the fast heal                      heal     the ladder to pick ranks from
--   instant  an emergency heal on a short cooldown of `cd` seconds
--            (`needsHot`: only on your heal-over-time)
--   both     heals them and you
--   rescue   a big cooldown (minutes): apart from the heals, lit only for
--            somebody about to die
-- `leaves`: a heal-over-time of that many seconds stays behind;
-- `notSelf` / `selfOnly`: never lit on your own strip / on anybody else's.
local FAMILIES = {
    PRIEST = {
        { kind = "hot", time = 15, ranks = { 139, 6074, 6075, 6076, 6077, 6078, 10927, 10928, 10929, 25315 } },   -- Renew
        { kind = "shield", ranks = { 17, 592, 600, 3747, 6065, 6066, 10898, 10899, 10900, 10901 } },             -- Power Word: Shield
        { kind = "flash", ranks = { 2061, 9472, 9473, 9474, 10915, 10916, 10917 } },                             -- Flash Heal
        { kind = "instant", cd = 12, named = true, ranks = { 402174, 1240720, 1240721, 1316995 } },              -- Penance
        { kind = "both", named = true, notSelf = true, ranks = { 401937 } },                                     -- Binding Heal
        { kind = "rescue", cd = 600, named = true, notSelf = true, ranks = { 1277370 } },                        -- Divine Grace
        { kind = "rescue", cd = 600, selfOnly = true, ranks = { 13908, 19236, 19238, 19240, 19241, 19242, 19243 } }, -- Desperate Prayer
        { kind = "heal", ranks = { 2050, 2052, 2053 } },                                                         -- Lesser Heal
        { kind = "heal", ranks = { 2054, 2055, 6063, 6064 } },                                                   -- Heal
        { kind = "heal", ranks = { 2060, 10963, 10964, 10965, 25314 } },                                         -- Greater Heal
    },
    DRUID = {
        { kind = "hot", time = 12, ranks = { 774, 1058, 1430, 2090, 2091, 3627, 8910, 9839, 9840, 9841, 25299 } }, -- Rejuvenation
        { kind = "flash", leaves = 21, ranks = { 8936, 8938, 8939, 8940, 8941, 9750, 9856, 9857, 9858 } },       -- Regrowth
        { kind = "instant", cd = 15, needsHot = true, ranks = { 18562 } },                                       -- Swiftmend
        { kind = "heal", ranks = { 5185, 5186, 5187, 5188, 5189, 6778, 8903, 9758, 9888, 9889, 25297 } },        -- Healing Touch
    },
    PALADIN = {
        { kind = "instant", cd = 30, ranks = { 20473, 20929, 20930 } },                                          -- Holy Shock
        { kind = "rescue", cd = 3600, ranks = { 633, 2800, 10310 } },                                            -- Lay on Hands
        { kind = "heal", ranks = { 19750, 19939, 19940, 19941, 19942, 19943 } },                                 -- Flash of Light
        { kind = "heal", ranks = { 635, 639, 647, 1026, 1042, 3472, 10328, 10329, 25292 } },                     -- Holy Light
    },
    SHAMAN = {
        { kind = "hot", time = 15, cd = 12, named = true, ranks = { 409954 } },                                  -- Riptide
        { kind = "flash", ranks = { 8004, 8008, 8010, 10466, 10467, 10468 } },                                   -- Lesser Healing Wave
        { kind = "heal", ranks = { 331, 332, 547, 913, 939, 959, 8005, 10395, 10396, 25357 } },                  -- Healing Wave
    },
}

-- Your cures: per button the spells that can fill it, the best first, each
-- with the kinds of debuff it removes.
local CURES = {
    PRIEST = {
        { { id = 988, types = { Magic = true } }, { id = 527, types = { Magic = true } } },                      -- Dispel Magic
        { { id = 552, types = { Disease = true } }, { id = 528, types = { Disease = true } } },                  -- Abolish / Cure Disease
    },
    DRUID = {
        { { id = 2782, types = { Curse = true } } },                                                             -- Remove Curse
        { { id = 2893, types = { Poison = true } }, { id = 8946, types = { Poison = true } } },                  -- Abolish / Cure Poison
    },
    PALADIN = {
        { { id = 4987, types = { Magic = true, Disease = true, Poison = true } },                                -- Cleanse
          { id = 1152, types = { Disease = true, Poison = true } } },                                            -- Purify
    },
    SHAMAN = {
        { { id = 526, types = { Poison = true } } },                                                             -- Cure Poison
        { { id = 2870, types = { Disease = true } } },                                                           -- Cure Disease
    },
}

---------------------------------------------------------------------------
-- State
---------------------------------------------------------------------------
local ladder = {}        -- the heal slots: { id, cast, name, kind, icon, rank, amount, castTime, ... }
local largestHeal        -- the most a direct heal of them heals
local cures = {}         -- the cure slots: { id, name, icon, types, typesKey }
local ladderVersion = 0
local byName = {}        -- spell name -> its heal slot's entry (for your casts)
local strips = {}        -- member frame -> { member, unit, buttons, cures, ... }
local byUnit = {}        -- unit token -> strip
local maxHealth = {}     -- guid -> maximum health, when the game showed it
local myHealth           -- yours, when the game showed it
local damage = {}        -- unit token -> { amount, at }: damage taken lately, decaying
local hotUntil = {}      -- guid -> when your heal-over-time on them ends
local leftUntil = {}     -- guid -> when a heal-over-time another heal of yours left ends
local lockUntil = {}     -- guid -> when they can have your shield again
local readyAt = {}       -- spell name -> when its cooldown ends
local avail = {}         -- [slot] = false while you can't cast it (no mana, cooldown)
local poor = {}          -- [slot] = true while you lack the mana
local availKey = 0
local pending            -- your cast under way: { guid, name, at }
local selfCurve          -- 1 while you miss BOTH_GAP of your health
local ticker
local warned
local waiting = false    -- a description was asked for: SPELL_DATA_LOAD_RESULT brings it
local sawDamage = false  -- UNIT_COMBAT gave a readable amount (for /kk healhints)
local cureState          -- nil: not tried; true: the game's aura display works; else why not
local demo               -- /kk healhints test running: { p, down, left, shown, anchor }
local demoArmed = false  -- ... asked for with no strip in sight: starts when Edit Mode shows the frames
local hints = {}         -- raid frame -> its hint (like a strip: unit, a curve per slot)
local hintByUnit = {}    -- unit token -> hint
local pop, popStrip      -- the raid pop-out and its strip (among `strips`, marked `pop`)
local solo, soloStrip    -- your own grid while not in a group, likewise (marked `solo`)
local soloMouse = true   -- its buttons take clicks (not while unseen)
local popFrames, popSkipped = 0, 0 -- raid frames the pop-out knows; ones it may not touch
local wanted = false     -- the hints are for you now (see Wanted); else no spells are loaded and nothing shows
local wantedWhy = "not set up (no heals for this class, or not loaded yet)" -- ... and why, for /kk healhints
local settled = false    -- a few seconds in: talents still unreadable now count as "show"
local lastWanted         -- what your talents said last (a change is said in chat)

local function Secret(v) return issecretvalue and issecretvalue(v) end

local function Plain(v)
    if Secret(v) then return nil end
    return v
end

local function Known(id)
    if C_SpellBook and C_SpellBook.IsSpellKnown then return C_SpellBook.IsSpellKnown(id) end
    return IsPlayerSpell and IsPlayerSpell(id)
end

---------------------------------------------------------------------------
-- Your heals and cures
---------------------------------------------------------------------------
-- What a heal heals, from the numbers in its description (any language):
-- the first "low to high" pair, else the first number.
local numbers = {}
local function Amount(spell)
    local text = Plain(C_Spell.GetSpellDescription(spell))
    if type(text) ~= "string" or text == "" then
        C_Spell.RequestLoadSpellData(spell) -- (SPELL_DATA_LOAD_RESULT: read again)
        waiting = true
        return nil
    end
    -- Thousands separators: 1,966 / 1.966 / 1 966.
    text = text:gsub("(%d)[,%.](%d%d%d)", "%1%2"):gsub("(%d)\194\160(%d%d%d)", "%1%2")
    wipe(numbers)
    for n in text:gmatch("%d+") do numbers[#numbers + 1] = tonumber(n) end
    for i = 1, #numbers - 1 do
        local low, high = numbers[i], numbers[i + 1]
        if high >= low and high <= low * 1.6 + 5 then return (low + high) / 2 end
    end
    return numbers[1]
end

-- A family's slot: its highest known rank (by name for Forever's own).
local function Entry(family, id, rank)
    local name = C_Spell.GetSpellName(id)
    local info = family.named and name and C_Spell.GetSpellInfo(name) or C_Spell.GetSpellInfo(id)
    if not (info and name) then return nil end
    local castTime = Plain(info.castTime)
    local direct = family.kind == "heal" or family.kind == "flash"
    return {
        id = info.spellID or id, cast = family.named and name or id, name = name, kind = family.kind,
        icon = info.iconID, rank = rank, time = family.time, cd = family.cd,
        needsHot = family.needsHot, leaves = family.leaves, notSelf = family.notSelf, selfOnly = family.selfOnly,
        amount = direct and Amount(family.named and name or id) or nil,
        castTime = type(castTime) == "number" and castTime / 1000 or 1.5,
    }
end

-- Talent points per tree of your active spec, left to right as the talent
-- window has them: { { name, points } }; nil while they can't be read.
local function TreePoints()
    if not (C_Traits and C_Traits.GetConfigInfo and C_Traits.GetGroupDisplayInfoByTreeID and C_Traits.GetGroupCurrencyInfo) then
        return nil
    end
    local spec = C_SpecializationInfo
    local group = spec and spec.GetActiveSpecGroup and spec.GetActiveSpecGroup()
    local config = group and spec.GetCombatConfigIDForSpecGroup and spec.GetCombatConfigIDForSpecGroup(group)
    if not config and C_ClassTalents and C_ClassTalents.GetActiveConfigID then config = C_ClassTalents.GetActiveConfigID() end
    local info = config and C_Traits.GetConfigInfo(config)
    local tree = info and info.treeIDs and info.treeIDs[1]
    local displays = tree and C_Traits.GetGroupDisplayInfoByTreeID(tree)
    if not displays or #displays == 0 then return nil end
    local ids = {}
    for index, display in ipairs(displays) do ids[index] = display.groupID end
    local spent = {}
    for _, entry in ipairs(C_Traits.GetGroupCurrencyInfo(config, ids) or {}) do
        local currency = entry.currencyInfos and entry.currencyInfos[1]
        spent[entry.traitNodeGroupID] = currency and Plain(currency.spent) or 0
    end
    local trees = {}
    for index, display in ipairs(displays) do
        trees[index] = { name = display.displayName or ("tree " .. index), points = spent[display.groupID] or 0 }
    end
    return trees
end

-- Whether the hints are for you now, why (for /kk healhints), and whether
-- that came from your talents.
local function Wanted()
    local mode = M.db and M.db.show and M.db.show[UnitGUID("player") or ""]
    if mode == "on" then return true, "always on this character (/kk healhints auto: by spec again)" end
    if mode == "off" then return false, "never on this character (/kk healhints auto: by spec again)" end
    local role = UnitGroupRolesAssigned and UnitGroupRolesAssigned("player")
    if not Secret(role) and role == "HEALER" then return true, "your group has you as its healer" end
    local _, class = UnitClass("player")
    local heals = HEAL_TREES[class]
    local ok, trees = pcall(TreePoints)
    if not (ok and trees and heals) then
        return settled, settled and "your talents can't be read, so shown" or "your talents aren't read yet"
    end
    local healing, other, parts = 0, 0, {}
    for index, tree in ipairs(trees) do
        if heals[index] then healing = healing + tree.points else other = other + tree.points end
        parts[#parts + 1] = tree.name .. " " .. tree.points
    end
    local is = healing >= other
    return is, table.concat(parts, ", ") .. (is and ": a healing spec" or ": not a healing spec"), true
end

-- The slots: every family's highest rank, then direct heals from small to
-- large: of all the ranks you know, the ones nearest equal steps up to the
-- largest; the rescues last. Then the cures. Returns whether anything changed.
local function LoadLadder()
    local _, class = UnitClass("player")
    local slots, direct, rescues = {}, {}, {}
    -- (Not for you now: no spells, so nothing is laid out or lit.)
    for _, family in ipairs(wanted and FAMILIES[class] or {}) do
        local top
        for rank, id in ipairs(family.ranks) do
            if Known(id) then
                local entry = Entry(family, id, rank)
                if entry then
                    if family.kind == "heal" then direct[#direct + 1] = entry else top = entry end
                end
            end
        end
        if top and top.kind == "rescue" then
            if #rescues < MAX_RESCUES then rescues[#rescues + 1] = top end
        elseif top and #slots < MAX_HEALS - MIN_DIRECT then
            slots[#slots + 1] = top
        end
    end
    table.sort(direct, function(a, b)
        if (a.amount or 0) ~= (b.amount or 0) then return (a.amount or 0) < (b.amount or 0) end
        return a.id < b.id
    end)
    local room = math.min(MAX_DIRECT, MAX_HEALS - #slots)
    if #direct <= room then
        for _, entry in ipairs(direct) do slots[#slots + 1] = entry end
    else
        local largest, taken = direct[#direct].amount or #direct, {}
        for k = 1, room do
            local want, best = largest * k / room, nil
            for i, entry in ipairs(direct) do
                local amount = entry.amount or i
                if not taken[i] and (not best or math.abs(amount - want) < math.abs((direct[best].amount or best) - want)) then
                    best = i
                end
            end
            if best then taken[best] = true end
        end
        for i, entry in ipairs(direct) do
            if taken[i] then slots[#slots + 1] = entry end
        end
    end
    for _, entry in ipairs(rescues) do slots[#slots + 1] = entry end
    local found = {}
    for _, options in ipairs(wanted and CURES[class] or {}) do
        for _, option in ipairs(options) do
            local info = Known(option.id) and C_Spell.GetSpellInfo(option.id)
            if info then
                local kinds = {}
                for kind in pairs(option.types) do kinds[#kinds + 1] = kind end
                table.sort(kinds)
                found[#found + 1] = { id = option.id, name = info.name, icon = info.iconID, types = option.types,
                    typesKey = table.concat(kinds, ",") }
                break
            end
        end
        if #found == MAX_CURES then break end
    end
    -- Changed? (The bands follow the amounts; the buttons the spells.)
    local same = #slots == #ladder and #found == #cures
    for i = 1, #slots do
        local old = ladder[i]
        same = same and old and old.id == slots[i].id and old.amount == slots[i].amount and old.castTime == slots[i].castTime
    end
    for i = 1, #found do same = same and cures[i] and cures[i].id == found[i].id end
    if same then return false end
    ladder, cures = slots, found
    ladderVersion = ladderVersion + 1
    wipe(byName)
    largestHeal = nil
    for _, entry in ipairs(ladder) do
        byName[entry.name] = entry
        if entry.amount and entry.amount > (largestHeal or 0) then largestHeal = entry.amount end
    end
    return true
end

---------------------------------------------------------------------------
-- What the bands depend on
---------------------------------------------------------------------------
local function GuidOf(unit)
    local guid = UnitGUID(unit)
    if type(guid) ~= "string" or Secret(guid) then return nil end
    return guid
end

-- A player's maximum health: read, else guessed from yours.
local function MaxHealth(unit, guid)
    local own = Plain(UnitHealthMax("player"))
    if type(own) == "number" and own > 0 then myHealth = own end
    local theirs = Plain(UnitHealthMax(unit))
    if type(theirs) == "number" and theirs > 0 then
        if guid then maxHealth[guid] = theirs end
        return theirs
    end
    if guid and maxHealth[guid] then return maxHealth[guid] end
    if not myHealth then return nil end
    local guess = myHealth
    local _, class = UnitClass(unit)
    if UnitGroupRolesAssigned(unit) == "TANK" or Plain(class) == "WARRIOR" then guess = guess * TANK_HEALTH end
    local level, mine = Plain(UnitLevel(unit)), Plain(UnitLevel("player"))
    if type(level) == "number" and type(mine) == "number" and level > 0 and mine > 0 then guess = guess * level / mine end
    return guess
end

-- Damage a unit took lately, per second.
local function DamageRate(unit, now)
    local d = damage[unit]
    if not d then return 0 end
    return d.amount * math.exp(-(now - d.at) / DAMAGE_TIME) / DAMAGE_TIME
end

local function OnUnitCombat(_, unit, action, _, amount)
    if not (byUnit[unit] or hintByUnit[unit]) or Secret(action) or action ~= "WOUND" then return end
    if Secret(amount) or type(amount) ~= "number" or amount <= 0 then return end
    local now = GetTime()
    local d = damage[unit]
    if not d then
        d = { amount = 0, at = now }
        damage[unit] = d
    end
    d.amount = d.amount * math.exp(-(now - d.at) / DAMAGE_TIME) + amount
    d.at = now
    sawDamage = true
end

-- Which slots you can cast now: the mana for them, off cooldown. Returns
-- whether that changed (the bands follow it; a heal you can't pay for is blue).
local function CheckAvailable(now)
    local key = 0
    for slot, entry in ipairs(ladder) do
        local _, noMana = C_Spell.IsSpellUsable(entry.id)
        poor[slot] = Plain(noMana) == true
        avail[slot] = not poor[slot] and (readyAt[entry.name] or 0) <= now
        if avail[slot] then key = key + 2 ^ slot end
        if poor[slot] then key = key + 2 ^ (slot + MAX_SLOTS) end
    end
    if key == availKey then return false end
    availKey = key
    for _, strip in pairs(strips) do
        for slot = 1, #ladder do
            local button = strip.buttons[slot]
            if poor[slot] then button.dim:SetVertexColor(0.45, 0.45, 1) else button.dim:SetVertexColor(1, 1, 1) end
        end
    end
    return true
end

---------------------------------------------------------------------------
-- The bands
---------------------------------------------------------------------------
local lit = {}           -- scratch: [slot][step] = true
for slot = 1, MAX_SLOTS do lit[slot] = {} end

-- Which slot fits health level p (0..1): `scale` is a health bar in heal
-- points, `rate` what they lose per second in bars. Returns a slot or nil.
local function Pick(p, scale, rate, hotOn)
    local gap = 1 - p
    if gap < IGNORE then return nil end
    local left = rate > 0 and p / rate or math.huge -- seconds to live
    local hot, flash
    for slot, entry in ipairs(ladder) do
        if avail[slot] then
            if entry.kind == "hot" then hot = slot elseif entry.kind == "flash" then flash = slot end
        end
    end
    if flash and p < EMERGENCY then return flash end
    -- A small gap, nobody dying: the heal-over-time (already on them: nothing).
    if gap <= HOT_MAX and left > 6 and (hot or hotOn) then
        if hotOn then return nil end
        return hot
    end
    -- The smallest direct heal that covers the gap and what they lose while
    -- you cast, of those landing in time.
    local largest, fastest
    for slot, entry in ipairs(ladder) do
        if entry.kind == "heal" and avail[slot] then
            local time = entry.castTime + REACTION
            if not fastest or time < ladder[fastest].castTime + REACTION then fastest = slot end
            if time <= left * SAFETY then
                largest = slot
                if (entry.amount or 0) / scale >= (gap + rate * time) * COVER then return slot end
            end
        end
    end
    if flash then
        local time = ladder[flash].castTime + REACTION
        if time <= left * SAFETY and (ladder[flash].amount or 0) / scale >= (gap + rate * time) * COVER then return flash end
    end
    return largest or flash or fastest or hot
end

-- Whether a slot lit beside the pick (shield, instants, the heal for both,
-- rescues) is on at health level p.
local function AlsoLit(entry, p, rate, isSelf, shieldOff, anyHot)
    if 1 - p < IGNORE or (entry.notSelf and isSelf) or (entry.selfOnly and not isSelf) then return false end
    local dying = rate > 0 and p / rate < DYING
    if entry.kind == "shield" then
        return not shieldOff and (p < SHIELD_BELOW or dying)
    elseif entry.kind == "instant" then
        if entry.needsHot and not anyHot then return false end
        return p < EMERGENCY or dying
    elseif entry.kind == "rescue" then
        return p < RESCUE_BELOW or (rate > 0 and p / rate < RESCUE_DYING)
    elseif entry.kind == "both" then
        return 1 - p >= BOTH_GAP
    end
    return false
end

-- A strip's bands as curves: 1 where a slot is lit, 0 elsewhere.
local function BuildBands(strip, scale, rate, isSelf, hotOn, shieldOff, anyHot)
    for slot = 1, #ladder do wipe(lit[slot]) end
    for step = 1, STEPS do
        local p = (step - 0.5) / STEPS
        local pick = Pick(p, scale, rate, hotOn)
        if pick then lit[pick][step] = true end
        for slot, entry in ipairs(ladder) do
            if avail[slot] and AlsoLit(entry, p, rate, isSelf, shieldOff, anyHot) then lit[slot][step] = true end
        end
    end
    for slot = 1, #ladder do
        local curve = strip.buttons[slot].curve
        curve:ClearPoints()
        local on = lit[slot][1] or false
        curve:AddPoint(0, on and 1 or 0)
        for step = 2, STEPS do
            local now = lit[slot][step] or false
            if now ~= on then
                on = now
                curve:AddPoint((step - 1) / STEPS, on and 1 or 0)
            end
        end
        if on then curve:AddPoint(1, 0) end -- (full health: never lit)
    end
end

-- The lighting, from the hidden health.
local function Apply(strip)
    local unit = strip.unit
    if demo or not unit or not strip.ready or not UnitExists(unit) then return end
    local dead, connected = UnitIsDeadOrGhost(unit), UnitIsConnected(unit)
    local gone = (not Secret(dead) and dead) or (not Secret(connected) and connected == false)
    for slot = 1, #ladder do
        local button = strip.buttons[slot]
        if not button.skip then -- (a raid hint shows only some of the slots)
            local value = gone and 0 or UnitHealthPercent(unit, true, button.curve)
            button.glow:SetAlpha(value)
            button.bright:SetAlpha(value)
        end
    end
end

-- The heal for both of you: its lit part only while you are hurt too.
local function ApplySelf()
    if demo then return end
    for slot, entry in ipairs(ladder) do
        if entry.kind == "both" then
            local value = UnitHealthPercent("player", true, selfCurve)
            for _, strip in pairs(strips) do
                if strip.ready then strip.buttons[slot].lit:SetAlpha(value) end
            end
        end
    end
end

-- Bands again when what they depend on changed.
local function Refresh(strip, now)
    local unit = strip.unit
    if not unit or not strip.ready or #ladder == 0 or not UnitExists(unit) then return end
    local guid = GuidOf(unit)
    local health = MaxHealth(unit, guid)
    local scale = health or ((largestHeal or 1) / HEAL_SHARE)
    if scale <= 0 then scale = 1 end
    scale = math.floor(scale + 0.5)
    local rate = health and DamageRate(unit, now) / health or 0
    -- (Steps of 2% of a bar per second; of 5% on a raid frame: fewer bands to work out.)
    local steps = strip.hint and 20 or 50
    rate = math.floor(rate * steps + 0.5) / steps
    -- (The demo in Edit Mode, where every frame is you: one stays you, the rest count as others.)
    local isSelf = (unit == "player" or (guid ~= nil and guid == GuidOf("player")))
        and not (demo and strip ~= byUnit.player)
    local hotOn = guid and (hotUntil[guid] or 0) > now or false
    local shieldOff = guid and (lockUntil[guid] or 0) > now or false
    local anyHot = hotOn or (guid and (leftUntil[guid] or 0) > now) or false
    local flags = (isSelf and 8 or 0) + (hotOn and 4 or 0) + (shieldOff and 2 or 0) + (anyHot and 1 or 0)
    if strip.scale == scale and strip.rate == rate and strip.flags == flags and strip.availKey == availKey
        and strip.version == ladderVersion and strip.guid == guid then
        return
    end
    strip.scale, strip.rate, strip.flags, strip.availKey = scale, rate, flags, availKey
    strip.version, strip.guid = ladderVersion, guid
    BuildBands(strip, scale, rate, isSelf, hotOn, shieldOff, anyHot)
    Apply(strip)
end

local function RefreshAll()
    local now = GetTime()
    CheckAvailable(now)
    for _, strip in pairs(strips) do
        if strip.member:IsVisible() then Refresh(strip, now) end
    end
    for _, hint in pairs(hints) do Refresh(hint, now) end
end

---------------------------------------------------------------------------
-- Your casts: the heal-over-time and the shield you put on somebody, and
-- your cooldowns
---------------------------------------------------------------------------
local function UnitByName(name)
    if type(name) ~= "string" or Secret(name) then return nil end
    for _, units in ipairs({ byUnit, hintByUnit }) do
        for unit in pairs(units) do
            local short = UnitName(unit)
            if (not Secret(short) and short == name) or ns.UnitFullName(unit) == name then return unit end
        end
    end
end

-- A cast on `unit` begins: remembered when it leaves something on them.
local function NoteCast(unit, name)
    local entry = name and byName[name]
    if not (entry and (entry.kind == "hot" or entry.kind == "shield" or entry.leaves)) then return end
    local guid = unit and GuidOf(unit)
    if guid then pending = { guid = guid, name = name, at = GetTime() } end
end

local function OnSent(_, unit, target, _, id)
    if unit ~= "player" or Secret(id) then return end
    NoteCast(UnitByName(target), C_Spell.GetSpellName(id))
end

local function OnSucceeded(_, unit, _, id)
    if unit ~= "player" or Secret(id) then return end
    local name = C_Spell.GetSpellName(id)
    local entry = name and byName[name]
    if not entry then return end
    local now = GetTime()
    if entry.cd then
        readyAt[name] = now + entry.cd
        for _, strip in pairs(strips) do
            for slot, other in ipairs(ladder) do
                if other == entry and strip.ready then strip.buttons[slot].cooldown:SetCooldown(now, entry.cd) end
            end
        end
    end
    if pending and pending.name == name and now - pending.at < 5 then
        if entry.kind == "hot" then
            hotUntil[pending.guid] = now + (entry.time or 15)
        elseif entry.kind == "shield" then
            lockUntil[pending.guid] = now + SHIELD_LOCK
        elseif entry.leaves then
            leftUntil[pending.guid] = now + entry.leaves
        end
        pending = nil
    end
    RefreshAll()
end

---------------------------------------------------------------------------
-- The cures: the game's own aura display on each cure button
---------------------------------------------------------------------------
-- The slot's frame as the game makes it: over the cure's face (under the
-- button, which takes the click), the cure's icon bright and an edge the
-- game colours by the debuff's kind. The game shows and hides it.
local function DressCure(frame, button, px)
    frame:ClearAllPoints()
    frame:SetAllPoints(button.face)
    pcall(frame.EnableMouse, frame, false)
    local glow = frame:CreateTexture(nil, "BACKGROUND")
    glow:SetColorTexture(1, 1, 1, 1)
    glow:SetPoint("TOPLEFT", -2 * px, 2 * px)
    glow:SetPoint("BOTTOMRIGHT", 2 * px, -2 * px)
    frame:AddDispelTypeTexture(glow, {
        style = Enum.CustomAuraButtonDispelTypeTextureStyle.PreserveAsset, showWhenHarmful = true,
    })
    local bright = frame:CreateTexture(nil, "ARTWORK")
    bright:SetAllPoints()
    bright:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    bright:SetTexture(button.icon)
    button.cureBright = bright
end

-- A cure button's aura display for the kinds its cure removes. Out of combat.
local function SetCure(button, entry, unit, px)
    if cureState ~= nil and cureState ~= true then return end
    local ok, err = pcall(function()
        local filters = { includeDispelTypes = CopyTable(entry.types) }
        if not button.box then
            local first = unit or "player" -- (a unit before the slot; the frame's own follows)
            local box = CreateFrame("AuraContainer", nil, button.face, "CustomAuraContainerTemplate")
            box:SetAllPoints(button.face)
            pcall(box.EnableMouse, box, false)
            box:SetUnit(first)
            local dressed, why
            box:AddAuraSlot(CURE_SLOT, CURE_FILTER, {
                candidateFilters = filters,
                initializeFrame = function(frame) dressed, why = pcall(DressCure, frame, button, px) end,
            })
            if dressed == false then error(why, 0) end
            button.box, button.boxUnit, button.typesKey = box, first, entry.typesKey
        elseif button.typesKey ~= entry.typesKey then
            button.box:SetAuraSlotCandidateFilters(CURE_SLOT, filters)
            button.typesKey = entry.typesKey
        end
        if button.cureBright then button.cureBright:SetTexture(entry.icon) end
    end)
    cureState = ok or tostring(err)
end

-- The aura displays follow their frame's unit. A refused change (in a fight)
-- comes again after it.
local unitsLater = false
local function SetCureUnits()
    local refused = false
    for _, strip in pairs(strips) do
        for _, button in ipairs(strip.cures) do
            if button.box and strip.unit and button.boxUnit ~= strip.unit then
                if pcall(button.box.SetUnit, button.box, strip.unit) then
                    button.boxUnit = strip.unit
                else
                    refused = true
                end
            end
        end
    end
    if refused and not unitsLater then
        unitsLater = true
        ns:OutOfCombat(function()
            unitsLater = false
            SetCureUnits()
        end)
    end
end

---------------------------------------------------------------------------
-- The strips
---------------------------------------------------------------------------
local function ShowTooltip(self)
    if not self.spell then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetSpellByID(self.spell)
    GameTooltip:Show()
end

-- A heal button carries its own looks. A cure button is bare: its looks are
-- on a plain frame under it (the face), with the game's aura display, so the
-- click always reaches the button whatever that display does with the mouse.
local function CreateButton(member, isCure)
    local button = CreateFrame("Button", nil, member, "SecureActionButtonTemplate")
    button:RegisterForClicks("LeftButtonUp", "LeftButtonDown")
    button:SetAttribute("type", "spell")
    button:SetAttribute("useparent-unit", true)
    button:SetFrameLevel(member:GetFrameLevel() + (isCure and 9 or 5))
    local face = button
    if isCure then
        face = CreateFrame("Frame", nil, member)
        face:SetAllPoints(button)
        face:SetFrameLevel(member:GetFrameLevel() + 5)
    end
    button.face = face
    local outline = face:CreateTexture(nil, "BACKGROUND", nil, 0)
    outline:SetColorTexture(0, 0, 0, 0.9)
    button.outline = outline
    local dim = face:CreateTexture(nil, "ARTWORK", nil, 0)
    dim:SetAllPoints()
    dim:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    dim:SetDesaturated(true)
    dim:SetAlpha(DIM)
    button.dim = dim
    button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    button:SetScript("OnEnter", ShowTooltip)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    if isCure then return button end
    -- The lit part, on a frame of its own (see "the heal for both of you").
    local holder = CreateFrame("Frame", nil, button)
    holder:SetAllPoints()
    button.lit = holder
    local glow = holder:CreateTexture(nil, "BACKGROUND")
    glow:SetAlpha(0)
    button.glow = glow
    local bright = holder:CreateTexture(nil, "ARTWORK")
    bright:SetAllPoints()
    bright:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    bright:SetAlpha(0)
    button.bright = bright
    local rank = holder:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    rank:SetPoint("BOTTOMRIGHT", 0, 1)
    button.rank = rank
    local cooldown = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
    cooldown:SetAllPoints()
    cooldown:SetFrameLevel(holder:GetFrameLevel() + 1)
    cooldown:SetDrawEdge(false)
    button.cooldown = cooldown
    button.curve = C_CurveUtil.CreateCurve()
    button.curve:SetType(Enum.LuaCurveType.Step)
    button.curve:AddPoint(0, 0)
    button:SetScript("PostClick", function(self)
        ns.safecall(NoteCast, member.unit or member:GetAttribute("unit"), self.spellName)
    end)
    return button
end

-- Whether the party is laid out in a row.
local function InRow()
    local party = CompactPartyFrame
    return party and EditModeManagerFrame and EditModeManagerFrame.ShouldRaidFrameUseHorizontalRaidGroups
        and EditModeManagerFrame:ShouldRaidFrameUseHorizontalRaidGroups(party.groupType) or false
end

-- Beside the frame (the side with more room), in two rows within its height
-- (one on a pet's): the special heals over the direct ones, then the cures
-- and the rescues, a column each. A party in a row: over the frame, within
-- its width, a line for the special heals, one for the direct ones and one
-- for the cures and rescues; a pet's two lines of heals under its frame (the
-- pets' row is under the party's). At the screen's top, with no room over
-- the frames, all go under the pets' row: the party's lines, then the pets'.
-- In whole screen pixels. Out of combat.
local function LayoutStrip(strip)
    local member, mini = strip.member, strip.mini
    local px = PixelUtil.GetNearestPixelSize(1, member:GetEffectiveScale(), 1)
    if not px or px <= 0 then px = 1 end
    local width, height = member:GetWidth(), member:GetHeight()
    local gap, groupGap, margin = GAP * px, CURE_GAP * px, ROW_MARGIN * px
    local function Snap(v) return math.max(px, math.floor(v / px + 0.01) * px) end
    local inRow = not (strip.pop or strip.solo) and InRow()

    -- The buttons' spells and looks; who stands in which group. A pet: the
    -- heals alone.
    local specials, directs, cureButtons, rescues = {}, {}, {}, {}
    for slot, button in ipairs(strip.buttons) do
        local entry = ladder[slot]
        local shown = entry ~= nil and not (mini and entry.kind == "rescue")
        button:SetShown(shown)
        if entry then
            local color = COLORS[entry.kind]
            button.spell, button.spellName = entry.id, entry.name
            button:SetAttribute("spell", entry.cast)
            button.dim:SetTexture(entry.icon)
            button.bright:SetTexture(entry.icon)
            button.glow:SetColorTexture(color[1], color[2], color[3], 1)
            button.glow:ClearAllPoints()
            button.glow:SetPoint("TOPLEFT", -2 * px, 2 * px)
            button.glow:SetPoint("BOTTOMRIGHT", 2 * px, -2 * px)
            button.rank:SetText(entry.kind == "heal" and entry.rank or "")
            button.lit:SetAlpha(1)
            local ends = readyAt[entry.name]
            if entry.cd and ends and ends > GetTime() then
                button.cooldown:SetCooldown(ends - entry.cd, entry.cd)
            else
                button.cooldown:Clear()
            end
        end
        if shown then
            local group = entry.kind == "rescue" and rescues or entry.kind == "heal" and directs or specials
            group[#group + 1] = button
        end
    end
    for index, button in ipairs(strip.cures) do
        local entry = cures[index]
        button:SetShown(entry ~= nil)
        button.face:SetShown(entry ~= nil)
        if entry then
            button.spell, button.icon = entry.id, entry.icon
            button:SetAttribute("spell", entry.id)
            button.dim:SetTexture(entry.icon)
            if strip.pop then
                -- (Not lit there: in full colour, edged in its debuff kind's.)
                local color = TYPE_COLORS[entry.types.Magic and "Magic" or next(entry.types)] or TYPE_COLORS.Magic
                button.dim:SetDesaturated(false)
                button.dim:SetAlpha(1)
                button.outline:SetColorTexture(color[1], color[2], color[3], 1)
            end
            cureButtons[#cureButtons + 1] = button
        end
    end

    local size
    local function Put(button, point, relative, x, y)
        button:SetSize(size, size)
        button.outline:ClearAllPoints()
        button.outline:SetPoint("TOPLEFT", -px, px)
        button.outline:SetPoint("BOTTOMRIGHT", px, -px)
        button:ClearAllPoints()
        button:SetPoint(point, member, relative, x, y)
    end

    if inRow then
        -- Icons as large as a party member's longest line allows within the
        -- frame's width (a pet's frame is as wide: the same icons); a narrow
        -- frame wraps its lines.
        local party = CompactPartyFrame
        local room = width - 2 * margin
        local counts = { special = 0, heal = 0, rescue = 0 }
        for _, entry in ipairs(ladder) do
            local kind = (entry.kind == "heal" or entry.kind == "rescue") and entry.kind or "special"
            counts[kind] = counts[kind] + 1
        end
        local utility = #cures + counts.rescue
        local longest = math.max(counts.special, counts.heal, utility, 1)
        size = Snap(math.max(ICON_MIN, math.min(ICON_MAX, (room - (longest - 1) * gap) / longest)))
        local step = size + gap
        local perLine = math.max(1, math.floor((room + gap) / step + 0.01))
        -- A party member's lines, and whether they have the room over the frames.
        local memberLines = math.ceil(counts.special / perLine) + math.ceil(counts.heal / perLine)
            + math.ceil(utility / perLine)
        local memberTall = memberLines * step - gap
        local first = party and party.memberUnitFrames and party.memberUnitFrames[1]
        local top = first and first:GetTop() or member:GetTop()
        local screen = UIParent:GetHeight() * UIParent:GetEffectiveScale() / member:GetEffectiveScale()
        local under = top and top + STRIP_GAP * px + memberTall + 2 * px > screen or false

        local spots, line, column = {}, 0, 0
        local function Add(button, lead)
            if column >= perLine then line, column = line + 1, 0 end
            spots[#spots + 1] = { button = button, x = margin + column * step + lead, line = line }
            column = column + 1
        end
        local function NextLine()
            if column > 0 then line, column = line + 1, 0 end
        end
        for _, button in ipairs(specials) do Add(button, 0) end
        NextLine()
        for _, button in ipairs(directs) do Add(button, 0) end
        NextLine()
        -- (The rescues a little apart from the cures, when the line has the room.)
        local lead = #cureButtons > 0 and utility * step - gap + groupGap <= room and groupGap or 0
        for _, button in ipairs(cureButtons) do Add(button, 0) end
        for _, button in ipairs(rescues) do Add(button, lead) end
        NextLine()

        -- From the frame's bottom down to the first line, when under it:
        -- a party member's lines clear the pets' row, a pet's the party's lines.
        local down = STRIP_GAP * px
        if mini then
            if under then down = down + memberTall + groupGap end
        elseif under and CompactRaidFrameContainer and CompactRaidFrameContainer.displayPets
            and party and party.petUnitFrames and party.petUnitFrames[1] then
            down = down + (party.petUnitFrames[1]:GetHeight() or 0)
        end
        for _, spot in ipairs(spots) do
            if mini or under then
                Put(spot.button, "TOPLEFT", "BOTTOMLEFT", spot.x, -(down + spot.line * step))
            else
                Put(spot.button, "BOTTOMLEFT", "TOPLEFT", spot.x, STRIP_GAP * px + (line - 1 - spot.line) * step)
            end
        end
    else
        local function Fit(n) return (height - 2 * margin - (n - 1) * gap) / n end
        local rows = Fit(2) >= ICON_MIN and 2 or 1
        size = Snap(math.min(ICON_MAX, Fit(rows)))
        -- (Your own grid: two rows of large icons, centred on the player frame's block.)
        if strip.solo then rows, size = 2, Snap(SOLO_ICON) end
        local step = size + gap
        -- The heals' columns: a row each for the special and the direct ones.
        local heals = #specials + #directs
        local cols, skip = heals, 0 -- (skip: cells left empty before the direct heals)
        if rows == 2 then
            if #specials > 0 and #directs > 0 then
                cols = math.max(#specials, #directs)
                skip = cols - #specials
            else
                cols = math.ceil(heals / 2)
            end
        end
        local cureCols, rescueCols = math.ceil(#cureButtons / rows), math.ceil(#rescues / rows)
        local total = STRIP_GAP * px + (heals > 0 and cols * step - gap or 0)
            + (cureCols > 0 and groupGap + cureCols * step - gap or 0)
            + (rescueCols > 0 and groupGap + rescueCols * step - gap or 0)
        local right = member:GetRight()
        local screen = UIParent:GetWidth() * UIParent:GetEffectiveScale() / member:GetEffectiveScale()
        local left = false
        if strip.solo and strip.arcX then
            left = false -- (under the Arc HUD's arc: SetupSolo puts it in place)
        elseif strip.solo then
            -- Beside your player frame: the side away from the screen's
            -- middle, when the grid has the room there.
            local from = member:GetLeft()
            left = from and right and (from + right) / 2 < screen / 2 or false
            if left and from - total - 2 * px < 0 then
                left = false
            elseif not left and right and right + total + 2 * px > screen then
                left = true
            end
        elseif not strip.pop then
            left = right and right + total + 2 * px > screen or false
        end
        local top = math.floor((height - (rows * size + (rows - 1) * gap)) / 2 / px + 0.01) * px
        -- (For the pop-out's backing and its way round the screen's edge.)
        strip.gridFrom, strip.gridReach = STRIP_GAP * px, total
        strip.gridTop, strip.gridTall = top, rows * size + (rows - 1) * gap
        local function Beside(button, x, y)
            if left then
                Put(button, "TOPRIGHT", "TOPLEFT", -x, -y)
            else
                Put(button, "TOPLEFT", "TOPRIGHT", x, -y)
            end
        end
        local x = STRIP_GAP * px
        for index = 1, heals do
            local button = specials[index] or directs[index - #specials]
            local cell = index - 1 + (index > #specials and skip or 0)
            Beside(button, x + (cell % cols) * step, top + math.floor(cell / cols) * step)
        end
        if heals > 0 then x = x + cols * step - gap + groupGap end
        for _, group in ipairs({ cureButtons, rescues }) do
            for index, button in ipairs(group) do
                Beside(button, x + math.floor((index - 1) / rows) * step, top + ((index - 1) % rows) * step)
            end
            if #group > 0 then x = x + math.ceil(#group / rows) * step - gap + groupGap end
        end
    end
    for index, entry in ipairs(cures) do
        local button = strip.cures[index]
        if button and not strip.pop then SetCure(button, entry, strip.unit, px) end
    end
    strip.ready = true
    strip.version = nil
end

---------------------------------------------------------------------------
-- In a raid: a hint on every raid frame, and the pop-out grid (see the top)
---------------------------------------------------------------------------
local NOTHING = { SetAlpha = function() end }

-- Blizzard's raid frames by name: the ones in one flow, the ones in groups.
local function EachRaidFrame(fn)
    for index = 1, 100 do
        local frame = _G["CompactRaidFrame" .. index]
        if not frame then break end
        if not (frame.IsForbidden and frame:IsForbidden()) then fn(frame) end
    end
    for group = 1, 8 do
        for index = 1, 5 do
            local frame = _G["CompactRaidGroup" .. group .. "Member" .. index]
            if frame and not (frame.IsForbidden and frame:IsForbidden()) then fn(frame) end
        end
    end
end

-- A strip with nothing to show (not a healing spec): its buttons away, to
-- be laid out anew when there is. Out of combat.
local function HideStrip(strip)
    for _, button in ipairs(strip.buttons) do button:Hide() end
    for _, button in ipairs(strip.cures) do
        button:Hide()
        button.face:Hide()
    end
    strip.ready = false
end

-- (The small frames of pets and tanks' targets.)
local function Mini(frame)
    return DefaultCompactMiniFrameSetup ~= nil and frame.updateAllSetupFunc == DefaultCompactMiniFrameSetup
end

local function CreateHint(frame)
    local holder = CreateFrame("Frame", nil, frame)
    holder:SetAllPoints(frame)
    holder:SetFrameLevel(frame:GetFrameLevel() + 7)
    local hint = { member = frame, holder = holder, hint = true, buttons = {}, cures = {} }
    for slot = 1, MAX_SLOTS do
        local curve = C_CurveUtil.CreateCurve()
        curve:SetType(Enum.LuaCurveType.Step)
        curve:AddPoint(0, 0)
        hint.buttons[slot] = { curve = curve, glow = NOTHING, bright = NOTHING, skip = true }
    end
    return hint
end

-- A hint's looks: per slot a pick can be, its icon in the middle of the
-- health bar (a direct heal's with its rank) on a dark edge; per rescue a
-- wider white edge. All unseen until their bands say otherwise.
local function LayoutHint(hint)
    local frame, holder = hint.member, hint.holder
    local px = PixelUtil.GetNearestPixelSize(1, frame:GetEffectiveScale(), 1)
    if not px or px <= 0 then px = 1 end
    local cell = frame.healthBar or frame
    local height = cell:GetHeight() or 0
    local size = math.floor(math.max(HINT_MIN, math.min(HINT_MAX, height * HINT_SHARE)) / px + 0.5) * px
    for slot, b in ipairs(hint.buttons) do
        local entry = ladder[slot]
        local kind = entry and entry.kind
        local pick = kind == "hot" or kind == "flash" or kind == "heal"
        if (pick or kind == "rescue") and not b.edge then
            b.edge = holder:CreateTexture(nil, "BACKGROUND")
        end
        if pick and not b.icon then
            b.icon = holder:CreateTexture(nil, "ARTWORK")
            b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            b.text = holder:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
            -- (Icon and rank as one: the hidden health's answer goes to both.)
            b.both = { SetAlpha = function(_, value)
                b.icon:SetAlpha(value)
                if b.ranked then b.text:SetAlpha(value) end
            end }
        end
        if b.edge then b.edge:SetAlpha(0) end
        if b.icon then
            b.icon:SetAlpha(0)
            b.text:SetAlpha(0)
        end
        if pick then
            b.icon:SetTexture(entry.icon)
            b.icon:SetSize(size, size)
            b.icon:ClearAllPoints()
            b.icon:SetPoint("CENTER", cell, "CENTER")
            b.ranked = kind == "heal"
            b.text:SetText(b.ranked and entry.rank or "")
            b.text:ClearAllPoints()
            b.text:SetPoint("BOTTOMRIGHT", b.icon, "BOTTOMRIGHT", 1, 0)
            b.edge:SetDrawLayer("BACKGROUND", 1)
            b.edge:SetColorTexture(0, 0, 0, 1)
            b.edge:ClearAllPoints()
            b.edge:SetPoint("CENTER", cell, "CENTER")
            b.edge:SetSize(size + 2 * px, size + 2 * px)
            b.glow, b.bright, b.skip = b.edge, b.both, false
        elseif kind == "rescue" then
            b.edge:SetDrawLayer("BACKGROUND", 0)
            b.edge:SetColorTexture(1, 1, 1, 1)
            b.edge:ClearAllPoints()
            b.edge:SetPoint("CENTER", cell, "CENTER")
            b.edge:SetSize(size + 6 * px, size + 6 * px)
            b.glow, b.bright, b.skip = b.edge, NOTHING, false
        else
            b.glow, b.bright, b.skip = NOTHING, NOTHING, true
        end
    end
    hint.ready, hint.version, hint.laid, hint.height = true, nil, ladderVersion, height
end

-- Which raid frame shows whom, with a hint on each. Also in a fight (plain
-- frames and textures; a frame Blizzard won't let us onto then gets its
-- hint later).
local function SyncRaid()
    wipe(hintByUnit)
    if #ladder == 0 then
        -- (Not a healing spec any more: the hints unseen.)
        for _, hint in pairs(hints) do
            if hint.laid ~= ladderVersion then LayoutHint(hint) end
            hint.unit = nil
        end
        return
    end
    local raid = IsInRaid()
    if not raid and not next(hints) then return end
    EachRaidFrame(function(frame)
        local unit = raid and frame:IsShown() and frame.unit or nil
        if type(unit) ~= "string" then unit = nil end
        local hint = hints[frame]
        if not hint and unit and not Mini(frame) then
            local ok, made = pcall(CreateHint, frame)
            if ok then
                hint = made
                hints[frame] = hint
            end
        end
        if not hint then return end
        local cell = frame.healthBar or frame
        if hint.laid ~= ladderVersion or hint.height ~= (cell:GetHeight() or 0) then LayoutHint(hint) end
        hint.unit = unit
        if unit then hintByUnit[unit] = hint end
    end)
end

-- The pop-out's restricted snippet (the game runs it, in a fight too): Alt
-- down in a raid: onto the raid frame under the mouse, with its unit, the
-- grid on its right (or its left, at the screen's edge). Alt up: gone.
local POP_SNIPPET = [[
    if newstate ~= "open" then
        self:Hide()
        return
    end
    for index = 1, self:GetAttribute("frames") or 0 do
        local frame = self:GetFrameRef("frame" .. index)
        if frame and frame:IsVisible() and frame:IsUnderMouse() then
            local unit = frame:GetAttribute("unit")
            if not unit then return end
            local x = 0
            local left, _, width = frame:GetRect()
            if left and width and left + width + self:GetAttribute("reach") > self:GetAttribute("edge") then
                x = self:GetAttribute("shift")
            end
            self:SetAttribute("unit", unit)
            self:ClearAllPoints()
            self:SetPoint("TOPLEFT", frame, "TOPLEFT", x, 0)
            self:Show()
            return
        end
    end
]]

-- The pop-out took a raid frame's unit (or shows again): lit for them.
local function PopUnit(unit)
    popStrip.unit = type(unit) == "string" and unit or nil
    if not (popStrip.unit and popStrip.ready) then return end
    Refresh(popStrip, GetTime())
    Apply(popStrip)
    ApplySelf()
    local name = UnitName(popStrip.unit) -- (maybe hidden: handed on unread)
    pcall(pop.label.SetText, pop.label, name)
end

-- Out of combat.
local function BuildPop()
    pop = CreateFrame("Frame", "KuroKitHealPop", UIParent, "SecureHandlerStateTemplate")
    pop:SetFrameStrata("HIGH")
    pop:Hide()
    pop:SetAttribute("_onstate-open", POP_SNIPPET)
    -- A dark backing (the grid lies over other raid frames) and who it is for.
    local art = CreateFrame("Frame", nil, pop)
    art:SetFrameLevel(pop:GetFrameLevel() + 1)
    pop.back = art:CreateTexture(nil, "BACKGROUND")
    pop.back:SetColorTexture(0, 0, 0, 0.85)
    pop.label = art:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    ns.OutlineText(pop.label)
    pop.label:SetPoint("BOTTOMLEFT", pop.back, "TOPLEFT", 0, 2)
    popStrip = { member = pop, pop = true, buttons = {}, cures = {} }
    for slot = 1, MAX_SLOTS do popStrip.buttons[slot] = CreateButton(pop) end
    for index = 1, MAX_CURES do popStrip.cures[index] = CreateButton(pop, true) end
    strips[pop] = popStrip
    pop:HookScript("OnAttributeChanged", function(_, name, value)
        if name == "unit" then ns.safecall(PopUnit, value) end
    end)
    pop:HookScript("OnShow", function() ns.safecall(PopUnit, pop:GetAttribute("unit")) end)
    RegisterStateDriver(pop, "open", POP_OPEN)
end

-- A raid frame the secure handlers may touch (one with access restrictions
-- would cost the pop-out its own access: left out).
local function Unrestricted(frame)
    for _, check in ipairs({ "HasAccessConstraints", "HasAnyForbiddenAspects" }) do
        if frame[check] then
            local ok, value = pcall(frame[check], frame)
            if not ok or Secret(value) or value then return false end
        end
    end
    return true
end

-- The pop-out: the raid frames it can open on, its size (a raid frame's)
-- and its grid. Out of combat, in a raid.
local function SetupRaid(again)
    -- (Nothing to show: Alt opens nothing.)
    if pop and (#ladder == 0) ~= (pop.off or false) then
        pop.off = #ladder == 0
        if pop.off then
            UnregisterStateDriver(pop, "open")
            pop:Hide()
            HideStrip(popStrip)
        else
            RegisterStateDriver(pop, "open", POP_OPEN)
        end
    end
    if #ladder == 0 or not IsInRaid() then return end
    if not pop then BuildPop() end
    local sample
    popFrames, popSkipped = 0, 0
    EachRaidFrame(function(frame)
        if Unrestricted(frame) then
            popFrames = popFrames + 1
            SecureHandlerSetFrameRef(pop, "frame" .. popFrames, frame)
            if not sample and frame:IsShown() and not Mini(frame) then sample = frame end
        else
            popSkipped = popSkipped + 1
        end
    end)
    pop:SetAttribute("frames", popFrames)
    if not sample then return end
    local scale = sample:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local width, height = sample:GetSize()
    if not (again or not popStrip.ready or popStrip.width ~= width or popStrip.height ~= height
        or popStrip.scale ~= scale) then
        return
    end
    popStrip.width, popStrip.height, popStrip.scale = width, height, scale
    pop:SetScale(scale)
    pop:SetSize(width, height)
    LayoutStrip(popStrip)
    local px = PixelUtil.GetNearestPixelSize(1, pop:GetEffectiveScale(), 1)
    if not px or px <= 0 then px = 1 end
    local pad = POP_PAD * px
    pop.back:ClearAllPoints()
    pop.back:SetPoint("TOPLEFT", pop, "TOPRIGHT", popStrip.gridFrom - pad, pad - popStrip.gridTop)
    pop.back:SetSize(popStrip.gridReach - popStrip.gridFrom + 2 * pad, popStrip.gridTall + 2 * pad)
    -- For the snippet, in the raid frames' own measure: how far the grid
    -- reaches right of a frame, where the screen ends, and the way left.
    pop:SetAttribute("reach", popStrip.gridReach + pad + px)
    pop:SetAttribute("edge", UIParent:GetWidth() * UIParent:GetEffectiveScale() / sample:GetEffectiveScale())
    pop:SetAttribute("shift", -(popStrip.gridFrom + popStrip.gridReach + width))
end

---------------------------------------------------------------------------
-- Alone: your own grid beside your player frame (see the top)
---------------------------------------------------------------------------
-- As the player frame fades (Frame Fading), so does the grid; the demo
-- shows it in full. Unseen out of combat: no clicks either.
local function SoloFade()
    if not solo then return end
    local value = 1
    if not demo and PlayerFrame then
        local alpha = PlayerFrame:GetAlpha()
        if type(alpha) == "number" and not Secret(alpha) then value = alpha end
    end
    solo:SetAlpha(value)
    local mouse = value > 0.05
    if mouse ~= soloMouse and not InCombatLockdown() then
        soloMouse = mouse
        for _, button in ipairs(soloStrip.buttons) do button:EnableMouse(mouse) end
        for _, button in ipairs(soloStrip.cures) do button:EnableMouse(mouse) end
    end
end

-- A fight starts (just before the lockdown): the clicks are back.
local function SoloArm()
    if not solo or soloMouse then return end
    soloMouse = true
    for _, button in ipairs(soloStrip.buttons) do button:EnableMouse(true) end
    for _, button in ipairs(soloStrip.cures) do button:EnableMouse(true) end
end

-- Where the stand-in goes: { key, scale, x, y, width, height, arc }.
-- With the Arc HUD: `x, y` is where the grid's top right belongs, under the
-- texts below your arc's lower tip. Else your player frame's block (the
-- unit frame skin's plate; Blizzard's frame without that skin).
local function SoloSpot()
    local A = ns.ArcHUD
    local side = A and ns:IsModuleEnabled("ArcHUD") and A.sides and A.sides.player
    local anchor = side and side.anchor
    local spot
    if anchor and A.TEXT_X and A.HEALTH_FONT_SIZE and A.POWER_FONT_SIZE then
        local left, bottom = Plain(anchor:GetLeft()), Plain(anchor:GetBottom())
        if left and bottom then
            spot = {
                arc = true, scale = anchor:GetEffectiveScale() / UIParent:GetEffectiveScale(),
                x = left + A.SIDE_W * A.TEXT_X,
                y = bottom - (2 * (A.TEXT_GAP or 0) + A.HEALTH_FONT_SIZE + A.POWER_FONT_SIZE + SOLO_GAP),
                width = 1, height = 2 * SOLO_ICON + GAP,
            }
        end
    end
    if not spot then
        local plate = ns.UnitFramePlate and ns.UnitFramePlate("player")
        local ref = plate and plate:GetNumPoints() > 0 and plate or PlayerFrame
        local left, top = Plain(ref:GetLeft()), Plain(ref:GetTop())
        local width, height = Plain(ref:GetWidth()), Plain(ref:GetHeight())
        if not (left and top and width and height and width > 0 and height > 0) then return nil end
        spot = { scale = ref:GetEffectiveScale() / UIParent:GetEffectiveScale(), x = left, y = top, width = width, height = height }
    end
    spot.key = ("%s %.1f %.1f %.1f %.1f %.3f"):format(spot.arc and "arc" or "frame", spot.x, spot.y, spot.width,
        spot.height, spot.scale)
    return spot
end

-- Out of combat.
local function SetupSolo(again)
    if #ladder == 0 or not PlayerFrame then
        if soloStrip and soloStrip.ready then HideStrip(soloStrip) end
        return
    end
    if not solo then
        solo = CreateFrame("Frame", "KuroKitHealSolo", UIParent, "SecureFrameTemplate")
        solo:SetAttribute("unit", "player")
        soloStrip = { member = solo, solo = true, unit = "player", buttons = {}, cures = {} }
        for slot = 1, MAX_SLOTS do soloStrip.buttons[slot] = CreateButton(solo) end
        for index = 1, MAX_CURES do soloStrip.cures[index] = CreateButton(solo, true) end
        strips[solo] = soloStrip
        RegisterStateDriver(solo, "visibility", "[group] hide; show")
        hooksecurefunc(PlayerFrame, "SetAlpha", function() ns.safecall(SoloFade) end)
        again = true
    end
    -- Laid out again when the spells changed or its spot moved.
    local spot = SoloSpot()
    local strip = soloStrip
    if spot and (again or spot.key ~= strip.spot) then
        strip.spot = spot.key
        strip.arcX, strip.arcY = spot.arc and spot.x or nil, spot.arc and spot.y or nil
        solo:SetScale(spot.scale)
        solo:SetSize(spot.width, spot.height)
        solo:ClearAllPoints()
        solo:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", spot.x, spot.y)
        LayoutStrip(strip)
    elseif again and strip.spot then
        LayoutStrip(strip)
    end
    -- Under the arc: the grid (laid out to the stand-in's right) ends where
    -- the arc's texts end.
    if strip.arcX and strip.gridReach then
        solo:ClearAllPoints()
        solo:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", strip.arcX - strip.gridReach, strip.arcY)
    end
    SoloFade()
end

-- Which frame shows whom (Blizzard re-sorts them; no protected calls here).
local function MapUnits()
    wipe(byUnit)
    for member, strip in pairs(strips) do
        if not (strip.pop or strip.solo) then -- (the pop-out's unit is its own affair; yours is you)
            local unit = member.unit
            strip.unit = type(unit) == "string" and unit or nil
            if strip.unit then byUnit[strip.unit] = strip end
        end
    end
    -- (Alone, Blizzard's unseen party frame still names you: your own grid counts.)
    if soloStrip and not IsInGroup() then byUnit.player = soloStrip end
    SetCureUnits()
end

local function Active()
    return #ladder > 0
end

local function Tick()
    if not Active() then
        if ticker then
            ticker:Cancel()
            ticker = nil
        end
        return
    end
    SyncRaid()
    RefreshAll()
end

local function ApplyAll()
    for _, strip in pairs(strips) do Apply(strip) end
    for _, hint in pairs(hints) do Apply(hint) end
    ApplySelf()
end

-- Strips on the party frames Blizzard has by now (in a raid: the hints and
-- the pop-out); laid out again when the spells or the frames changed
-- (`again`). Out of combat: the spells change only here, so the buttons and
-- the bands always agree.
local function Setup(again)
    waiting = false
    local is, why, known = Wanted()
    wanted, wantedWhy = is, why
    if known then
        if lastWanted ~= nil and lastWanted ~= is then
            ns:Print(("Heal Hints %s (%s). /kk healhints on or off overrides that."):format(is and "shown" or "hidden", why))
        end
        lastWanted = is
    end
    if LoadLadder() then again = true end
    local party = CompactPartyFrame
    local members = party and party.memberUnitFrames or {}
    -- (A pet's frame, `mini`: the heals alone.)
    local function Strip(member, mini)
        local strip = strips[member]
        if not strip and #ladder > 0 then
            strip = { member = member, mini = mini, buttons = {}, cures = {} }
            for slot = 1, MAX_SLOTS do strip.buttons[slot] = CreateButton(member) end
            if not mini then
                for index = 1, MAX_CURES do strip.cures[index] = CreateButton(member, true) end
            end
            strips[member] = strip
        end
        if strip then
            local unit = member.unit
            strip.unit = type(unit) == "string" and unit or nil
            if #ladder == 0 then
                if strip.ready then HideStrip(strip) end
            elseif again or not strip.ready then
                LayoutStrip(strip)
            end
        end
    end
    for _, member in ipairs(members) do Strip(member) end
    for _, member in ipairs(party and party.petUnitFrames or {}) do Strip(member, true) end
    SetupSolo(again)
    SetupRaid(again)
    SyncRaid()
    MapUnits()
    availKey = -1 -- (the blue tint again on buttons laid out anew)
    RefreshAll()
    ApplyAll()
    if Active() and not ticker then ticker = C_Timer.NewTicker(TICK, function() ns.safecall(Tick) end) end
    -- Raid-style party frames off: say so once, the strips have nowhere to go.
    if Active() and IsInGroup() and not IsInRaid() and not warned and EditModeManagerFrame and EditModeManagerFrame.UseRaidStylePartyFrames
        and not EditModeManagerFrame:UseRaidStylePartyFrames() then
        warned = true
        ns:Print("Heal Hints needs raid-style party frames (Edit Mode > Party Frames > Use Raid-Style Party Frames).")
    end
end

local setupQueued, setupAgain = false, false
local function RunSetup()
    setupQueued = false
    local again = setupAgain
    setupAgain = false
    Setup(again)
end
local function QueueSetup()
    if setupQueued then return end
    setupQueued = true
    C_Timer.After(0.2, function() ns:OutOfCombat(RunSetup) end)
end
-- The spells may have changed.
local function SetupSoon() QueueSetup() end
-- The frames may have changed (size, place, scale): lay out again.
local function LayoutSoon()
    setupAgain = true
    QueueSetup()
end

local function OnHealth(_, unit)
    local strip = byUnit[unit]
    if strip then Apply(strip) end
    local hint = hintByUnit[unit]
    if hint then Apply(hint) end
    if popStrip and popStrip.unit == unit and pop:IsShown() then Apply(popStrip) end
    if unit == "player" then ApplySelf() end
end

---------------------------------------------------------------------------
-- /kk healhints test: the strips in sight (your party's, or Edit Mode's
-- party frames when alone) lit for a pretend health going down and up, by
-- the same bands as the real thing; the cures take turns. Ends by itself,
-- with the command again, when Edit Mode closes or a fight starts.
---------------------------------------------------------------------------
local DEMO_SPEED = 0.12            -- of a health bar per second
local DEMO_LOW = 0.05
local DEMO_TIME = 60               -- seconds
local demoFrame

local function DemoCure(button, entry, on)
    if on and not button.demoBright then
        local face = button.face
        local glow = face:CreateTexture(nil, "ARTWORK", nil, 1)
        glow:SetPoint("TOPLEFT", button.outline, "TOPLEFT", -1, 1)
        glow:SetPoint("BOTTOMRIGHT", button.outline, "BOTTOMRIGHT", 1, -1)
        local bright = face:CreateTexture(nil, "ARTWORK", nil, 2)
        bright:SetAllPoints()
        bright:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        button.demoGlow, button.demoBright = glow, bright
    end
    if not button.demoBright then return end
    if on then
        local color = TYPE_COLORS[next(entry.types)] or TYPE_COLORS.Magic
        button.demoGlow:SetColorTexture(color[1], color[2], color[3], 1)
        button.demoBright:SetTexture(entry.icon)
    end
    button.demoGlow:SetShown(on)
    button.demoBright:SetShown(on)
end

-- The strips in sight at the demo's health; false when there are none.
local function DemoDraw()
    local p = demo.p
    local hurt = selfCurve:Evaluate(p)
    local first
    for _, strip in pairs(strips) do
        if strip.ready and strip.member:IsVisible() then
            if not first or (strip.member:GetTop() or 0) > (first:GetTop() or 0) then first = strip.member end
            for slot, entry in ipairs(ladder) do
                local button = strip.buttons[slot]
                local value = button.curve:Evaluate(p)
                button.glow:SetAlpha(value)
                button.bright:SetAlpha(value)
                if entry.kind == "both" then button.lit:SetAlpha(hurt) end
            end
            -- The cures take turns: the first higher up, the second lower.
            for index, entry in ipairs(cures) do
                local on = (index == 1 and p < 0.8 and p > 0.55) or (index == 2 and p < 0.5 and p > 0.25)
                if strip.cures[index] then DemoCure(strip.cures[index], entry, on) end
            end
        end
    end
    if not first then return false end
    local percent = math.floor(p * 100 + 0.5)
    if demo.shown ~= percent or demo.anchor ~= first then
        demo.shown, demo.anchor = percent, first
        demoFrame.text:ClearAllPoints()
        demoFrame.text:SetPoint("BOTTOMLEFT", first, "TOPLEFT", 0, 6)
        demoFrame.text:SetFormattedText("Heal Hints demo: %d%% health", percent)
    end
    return true
end

local function StopDemo()
    if not demo then return end
    demo = nil
    demoFrame:Hide()
    for _, strip in pairs(strips) do
        for index, entry in ipairs(cures) do
            if strip.cures[index] then DemoCure(strip.cures[index], entry, false) end
        end
        for slot = 1, #ladder do
            local button = strip.buttons[slot]
            button.glow:SetAlpha(0)
            button.bright:SetAlpha(0)
            button.lit:SetAlpha(1)
        end
    end
    RefreshAll() -- (the bands as they really are again)
    for _, strip in pairs(strips) do Apply(strip) end
    ApplySelf()
    SoloFade()
end

local function DemoStep(elapsed)
    if not demo then return end
    demo.left = demo.left - elapsed
    demo.p = demo.p + (demo.down and -1 or 1) * DEMO_SPEED * elapsed
    if demo.p <= DEMO_LOW then demo.p, demo.down = DEMO_LOW, false end
    if demo.p >= 1 then demo.p, demo.down = 1, true end
    if demo.left <= 0 or not DemoDraw() then StopDemo() end
end

local function StartDemo()
    demoArmed = false
    if not demo and #ladder == 0 then
        ns:Print(("Heal Hints demo: nothing to show (%s). /kk healhints on shows them anyway."):format(wantedWhy))
    end
    if demo or #ladder == 0 then return end
    if not demoFrame then
        demoFrame = CreateFrame("Frame", nil, UIParent)
        demoFrame:SetFrameStrata("HIGH")
        demoFrame:SetSize(1, 1)
        demoFrame:SetPoint("CENTER")
        demoFrame.text = demoFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        ns.OutlineText(demoFrame.text)
        demoFrame:SetScript("OnUpdate", function(_, elapsed) ns.safecall(DemoStep, elapsed) end)
    end
    demo = { p = 1, down = true, left = DEMO_TIME }
    SoloFade()   -- (your own grid in full, whatever the player frame's fade)
    MapUnits()   -- (Edit Mode shows every party frame as you)
    RefreshAll() -- (the bands, also with nobody grouped)
    if DemoDraw() then
        demoFrame:Show()
        ns:Print("Heal Hints demo: a pretend health going down and up for a minute. /kk healhints test stops it.")
    else
        demo = nil
        demoArmed = true
        SoloFade()
        ns:Print("Heal Hints demo: no party frames in sight. Open Edit Mode (Party Frames ticked, raid-style on) and it starts there.")
    end
end

-- /kk healhints: your heals as read, and what the game shows of each party
-- member (for a report when the hints look wrong). /kk healhints test: see above.
-- /kk healhints on | off | auto: always, never, or by spec and group role
-- (this character).
function M:OnSlash(args)
    local word = args and args:lower():match("^%s*(%S+)")
    if word == "test" then
        if demo then StopDemo() else StartDemo() end
        return
    end
    if word == "on" or word == "off" or word == "auto" then
        local guid = UnitGUID("player")
        if not (guid and self.db and self.db.show) then
            ns:Print("heal hints: no heals for this class")
            return
        end
        self.db.show[guid] = word ~= "auto" and word or nil
        ns:Print(("Heal Hints: %s on this character%s"):format(word == "on" and "always shown" or word == "off" and "never shown"
            or "shown by your spec and group role", InCombatLockdown() and " (after this fight)" or ""))
        LayoutSoon()
        return
    end
    ns:Print(("heal hints: %s (%s)"):format(wanted and "shown" or "hidden", wantedWhy))
    ns:Print(("  %d heals, %d cures, damage amounts %s"):format(#ladder, #cures,
        sawDamage and "readable" or "not seen yet"))
    for slot, entry in ipairs(ladder) do
        ns:Print(("  %d. %s%s (%s): heals %s, %.1f s%s%s"):format(slot, entry.name, entry.kind == "heal" and (" " .. entry.rank) or "",
            entry.kind, entry.amount and tostring(math.floor(entry.amount)) or "-", entry.castTime,
            poor[slot] and ", no mana" or "", (readyAt[entry.name] or 0) > GetTime() and ", on cooldown" or ""))
    end
    for _, entry in ipairs(cures) do ns:Print(("  cure: %s (%s)"):format(entry.name, entry.typesKey)) end
    ns:Print("  cure lighting: " .. (cureState == true and "the game's aura display"
        or cureState == nil and "not set up yet" or ("unavailable: " .. tostring(cureState))))
    local count = 0
    for _, strip in pairs(strips) do
        count = count + 1
        local unit = strip.unit
        if unit and UnitExists(unit) then
            local guid = GuidOf(unit)
            local used = MaxHealth(unit, guid)
            ns:Print(("  %s: max health %s, used %s"):format(unit, Plain(UnitHealthMax(unit)) and "readable" or "hidden",
                used and tostring(math.floor(used)) or "none (largest heal = 60% of a bar)"))
        end
    end
    if count == 0 then
        ns:Print("  no strips: they are made out of combat, on raid-style party frames (Edit Mode > Party Frames)")
    end
    local hinted, shown = 0, 0
    for _, hint in pairs(hints) do
        hinted = hinted + 1
        if hint.unit then shown = shown + 1 end
    end
    ns:Print(("  raid: %d frames with a hint (%d in use); pop-out (hold Alt over a raid frame) %s"):format(hinted, shown,
        pop and ("knows %d frames, %d left out"):format(popFrames, popSkipped) or "not made yet (made in a raid, out of combat)"))
end

function M:OnEnable()
    local _, class = UnitClass("player")
    if not FAMILIES[class] then return end
    if not (C_CurveUtil and C_CurveUtil.CreateCurve and UnitHealthPercent and Enum.LuaCurveType) then return end
    self.db.show = self.db.show or {} -- [character] = "on" / "off" (/kk healhints on | off)
    selfCurve = C_CurveUtil.CreateCurve()
    selfCurve:SetType(Enum.LuaCurveType.Step)
    selfCurve:AddPoint(0, 1)
    selfCurve:AddPoint(1 - BOTH_GAP, 0)
    local function Remap()
        SyncRaid()
        MapUnits()
        RefreshAll()
        ApplyAll()
    end
    if CompactPartyFrame_Generate then hooksecurefunc("CompactPartyFrame_Generate", LayoutSoon) end
    -- Blizzard laid the party out again (its members, its pets, a setting
    -- changed in Edit Mode): who is where, and the strips to match.
    if CompactRaidGroup_UpdateLayout then
        hooksecurefunc("CompactRaidGroup_UpdateLayout", function(frame)
            if frame ~= CompactPartyFrame then return end
            C_Timer.After(0, function() ns.safecall(Remap) end)
            LayoutSoon()
        end)
    end
    ns:On("UNIT_PET", function() C_Timer.After(0, function() ns.safecall(Remap) end) end)
    -- (The talent and role events: whether the hints are for you may have changed.)
    for _, event in ipairs({ "SPELLS_CHANGED", "LEARNED_SPELL_IN_SKILL_LINE", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_TALENT_UPDATE",
        "ACTIVE_COMBAT_CONFIG_CHANGED", "TRAIT_CONFIG_UPDATED", "PLAYER_ROLES_ASSIGNED" }) do
        ns:On(event, SetupSoon)
    end
    ns:On("SPELL_DATA_LOAD_RESULT", function() if waiting then SetupSoon() end end)
    for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "EDIT_MODE_LAYOUTS_UPDATED", "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED" }) do
        ns:On(event, LayoutSoon)
    end
    ns:On("GROUP_ROSTER_UPDATE", function()
        -- (After Blizzard gave the frames their units.)
        C_Timer.After(0, function() ns.safecall(Remap) end)
        SetupSoon()
    end)
    if EditModeManagerFrame then
        EditModeManagerFrame:HookScript("OnHide", function()
            ns.safecall(StopDemo)
            LayoutSoon()
        end)
        -- (A demo asked for with nobody grouped: Edit Mode shows the party frames.)
        EditModeManagerFrame:HookScript("OnShow", function()
            if demoArmed then C_Timer.After(0.5, function() ns.safecall(StartDemo) end) end
        end)
    end
    ns:On("PLAYER_REGEN_DISABLED", function()
        SoloArm()
        StopDemo()
    end)
    for _, event in ipairs({ "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_HEAL_PREDICTION", "UNIT_CONNECTION" }) do
        ns:On(event, OnHealth)
    end
    ns:On("UNIT_COMBAT", OnUnitCombat)
    ns:On("UNIT_SPELLCAST_SENT", OnSent)
    ns:On("UNIT_SPELLCAST_SUCCEEDED", OnSucceeded)
    LayoutSoon()
    -- (Once more when the other modules have laid out the player frame; and
    -- talents that can't be read by now won't keep the hints away.)
    C_Timer.After(3, function()
        settled = true
        SetupSoon()
    end)
end
