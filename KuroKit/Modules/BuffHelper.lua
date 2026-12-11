-- Buff Helper: a small bronze block under your character that offers the
-- buff worth casting now, and a /thank for players who buff you. (In place of the
-- Manners addon: its buff list and top-up timing, without its options, looks
-- and chat lines.)
--
-- What it offers, first match wins (out of combat only):
--   1. your own buffs (Inner Fire, an armor, a paladin aura, an aspect...)
--      when missing or running out (Manners' timing, see LEAD_*: 4.5 min
--      before a 30 min buff on you ends; a quarter of their charges)
--   2. somebody who buffed you in the last OWED_WINDOW seconds, without yours
--   3. your class's buff for others on yourself, missing or running out
--   4. your group, missing or running out
--   5. players nearby (your target, mouseover, nameplates), missing it
-- Skipped: players of your class who can cast the same themselves, players
-- flagged for PvP while you aren't, anybody out of range. Low-level players
-- get the highest rank they can take (a rank reaches 10 levels below its
-- own). Paladins give one blessing per player: Kings if known, else Wisdom
-- (mana users) or Might, and not one another paladin already gave.
-- Quiet in combat, resting (cities, inns), mounted, on a flight path, dead.
--
-- The block: Forever's bronze plate (as the unit frames'), the spell icon in
-- one cell, the spell name and who it's for (class colour) in the other.
-- Below the Arc HUD's cast arc (or Blizzard's player cast bar with the Arc
-- HUD off), so Edit Mode moves it with the player cast bar. A click on it or
-- the key in Key Bindings > KuroKit casts.
--
-- How it casts: the block is a secure button running a macro set out of combat (and again
-- just before each click): "/target Name", "/cast Spell", then your own
-- target handed back. WoW Forever doesn't resolve [@unit] casting, so the
-- macro targets by name (the full "First Surname"), as Manners does.
-- The same text is kept in the game's macro "KK Buff" where there is one (for a handheld's
-- bars: see WriteMacro).
--
-- /thank: when another player's buff from the list lands on you (or is
-- recast), you /thank them: once per THANK_PLAYER seconds per player
-- (THANK_MEMBER for your group), THANK_GAP between any two, never in combat,
-- instances or stealth. Only players the client has a unit for (targeted,
-- grouped, a nameplate) can be thanked: it names the buff's caster.
local _, ns = ...

local M = ns:NewModule("BuffHelper", {
    title = "Buff Helper",
    group = "Combat",
    desc = "A small bronze block under your character offers your missing buffs, then players who buffed you, your group "
        .. "and players nearby without your buff. Click it or bind a key in Key Bindings > KuroKit. Players who buff you get a /thank.",
})

local BUTTON_NAME = "KuroKitBuffButton"
local BINDING = "CLICK " .. BUTTON_NAME .. ":LeftButton"
_G["BINDING_NAME_" .. BINDING] = "Buff Helper: cast the offered buff"

local TICK = 1                 -- seconds between checks out of combat (range and timers have no events)
local OWED_WINDOW = 120        -- seconds somebody who buffed you is offered your buff first
local THANK_PLAYER = 300       -- seconds before thanking the same player again
local THANK_MEMBER = 1800      -- ... a member of your group
local THANK_GAP = 10           -- seconds between any two thanks
local RECAST_JUMP = 3          -- a buff on you whose end moved this far later was recast
local LEAD_SHARE = 0.10        -- a buff "runs out" in its last tenth of its time...
local LEAD_MIN, LEAD_MAX = 15, 300 -- ... at least / at most this many seconds,
local LEAD_MAX_HOURLY, LEAD_MAX_TOP = 120, 600 -- ... the most growing 2 min per hour past the first, to 10 min;
local LEAD_YOU = 1.5           -- ... half again as early on you (no fixing it once a fight is on),
local LEAD_INSTANCE = 2        -- ... twice as early in a dungeon or raid (fights and drinking take minutes),
                               -- and never over half its time
local CHARGES_SHARE = 0.25     -- ... or down to this share of its charges
local RANK_REACH = 10          -- a rank lands on players down to this many levels below its own
local CACHE_AGE = 10           -- seconds a player's read buffs are trusted without an aura event
local CACHE_MAX = 300          -- players remembered before the memory is cleared
-- The block: Forever's plate (ns.RoundShape). Ring, divider and radius in
-- screen pixels; the rest in UI units, rounded to whole pixels.
local PLATE_RING = 3           -- outline + bronze + rim
local PLATE_DIVIDER = 3        -- rim + bronze + rim, between the cells
local PLATE_RADIUS = 3
local ICON_SIZE = 32           -- the icon cell
local TEXT_PAD = 6             -- the text cell's room left and right of the text
local CELL_MIN, CELL_MAX = 100, 220 -- the text cell's width
local ARC_GAP = 8              -- between the cast arc's spell name and the block
local TEXT_BELOW = 15          -- Blizzard's cast bar text's reach below the bar
local CASTBAR_GAP = 8          -- below that text (Arc HUD off)

---------------------------------------------------------------------------
-- The buffs (WoW Forever's spell IDs, every rank, highest first)
---------------------------------------------------------------------------
-- Your own: families of which one is up at a time. `charges`: casts give
-- this many (top-up at a quarter). `noSuggest`: counts as up, never offered
-- (an aspect you switch to on purpose). A family of several spells offers
-- the one you had up last.
local OWN = {
    MAGE = {
        { key = "armor", spells = {
            { key = "molten", ranks = { 428741 } },
            { key = "frost", ranks = { 10220, 10219, 7320, 7302, 7301, 7300, 168 } },
            { key = "mage", ranks = { 22783, 22782, 6117 } },
        } },
    },
    PRIEST = {
        { key = "innerfire", spells = { { key = "innerfire", ranks = { 10952, 10951, 1006, 602, 7128, 588 }, charges = 20 } } },
        { key = "touchofweakness", spells = { { key = "touchofweakness", ranks = { 19266, 19265, 19264, 19262, 19261, 2652 } } } },
        { key = "shadowguard", spells = { { key = "shadowguard", ranks = { 19312, 19311, 19310, 19309, 19308, 18137 }, charges = 3 } } },
    },
    WARLOCK = {
        { key = "armor", spells = {
            { key = "fel", ranks = { 403619 } },
            { key = "demon", ranks = { 11735, 11734, 11733, 1086, 706, 696, 687 } },
        } },
    },
    PALADIN = {
        { key = "aura", spells = {
            { key = "devotion", ranks = { 10293, 10292, 1032, 10291, 643, 10290, 465 } },
            { key = "retribution", ranks = { 10301, 10300, 10299, 10298, 7294 } },
            { key = "concentration", ranks = { 19746 } },
            { key = "shadowres", ranks = { 19896, 19895, 19876 } },
            { key = "frostres", ranks = { 19898, 19897, 19888 } },
            { key = "fireres", ranks = { 19900, 19899, 19891 } },
            { key = "sanctity", ranks = { 20218 } },
        } },
    },
    HUNTER = {
        { key = "aspect", spells = {
            { key = "falcon", ranks = { 469145 } },
            { key = "hawk", ranks = { 25296, 14322, 14321, 14320, 14319, 14318, 13165 } },
            { key = "monkey", ranks = { 13163 } },
            { key = "wild", ranks = { 20190, 20043 } },
            { key = "beast", ranks = { 1299447, 1299446, 1299445, 13161 } },
            { key = "cheetah", ranks = { 5118 }, noSuggest = true },
            { key = "pack", ranks = { 13159 }, noSuggest = true },
            { key = "viper", ranks = { 415423 }, noSuggest = true },
        } },
        { key = "trueshot", spells = { { key = "trueshot", ranks = { 20906, 20905, 19506, 1299348, 1299346 } } } },
        { key = "heartofthelion", spells = { { key = "heartofthelion", ranks = { 409583, 409580 } } } },
    },
    SHAMAN = {
        { key = "shield", spells = {
            { key = "lightning", ranks = { 10432, 10431, 8134, 945, 905, 325, 324 }, charges = 3 },
            { key = "water", ranks = { 408510 }, charges = 3 },
        } },
    },
}

-- For others (and you): `group` its group versions and `blockers` auras
-- that do the same (scrolls, Forever's camp buffs, like buffs): they count
-- as it up and are never cast. `mana`: mana users only; `tank`: your
-- group's tanks only; `talent`: never skipped for players of your class.
-- Paladin blessings (`blessing`) are picked per player.
local OTHERS = {
    MAGE = {
        { key = "intellect", ranks = { 10157, 10156, 1461, 1460, 1459 }, mana = true, group = { 23028 },
            blockers = { 1229513, 8096, 8097, 8098, 12176, 364161, 13326, 16876 } },
    },
    PRIEST = {
        { key = "fortitude", ranks = { 10938, 10937, 2791, 1245, 1244, 1243 }, group = { 21564, 21562 },
            blockers = { 1230124, 8099, 8100, 8101, 12178 } },
        { key = "spirit", ranks = { 27841, 14819, 14818, 14752 }, mana = true, group = { 27681 },
            blockers = { 1229718, 8112, 8113, 8114, 12177 } },
    },
    DRUID = {
        { key = "motw", ranks = { 9885, 9884, 8907, 5234, 6756, 5232, 1126 }, group = { 21850, 21849 } },
        { key = "thorns", ranks = { 9910, 9756, 8914, 1075, 782, 467 }, tank = true },
    },
    PALADIN = {
        { key = "kings", ranks = { 20217 }, group = { 25898 }, blessing = true },
        { key = "wisdom", ranks = { 25290, 19854, 19853, 19852, 19850, 19742 }, group = { 25918, 25894 }, blessing = true },
        { key = "might", ranks = { 25291, 19838, 19837, 19836, 19835, 19834, 19740 }, group = { 25916, 25782 }, blessing = true },
    },
}

-- The level each rank is learned at (the trainers'), for the rank a
-- low-level player can take and for "they can cast it themselves".
local RANK_LEVEL = {
    [1459] = 1, [1460] = 14, [1461] = 28, [10156] = 42, [10157] = 56,
    [1243] = 1, [1244] = 12, [1245] = 24, [2791] = 36, [10937] = 48, [10938] = 60,
    [14752] = 30, [14818] = 40, [14819] = 50, [27841] = 60,
    [1126] = 1, [5232] = 10, [6756] = 20, [5234] = 30, [8907] = 40, [9884] = 50, [9885] = 60,
    [467] = 6, [782] = 14, [1075] = 24, [8914] = 34, [9756] = 44, [9910] = 54,
    [20217] = 20,
    [19742] = 14, [19850] = 24, [19852] = 34, [19853] = 44, [19854] = 54, [25290] = 60,
    [19740] = 4, [19834] = 12, [19835] = 22, [19836] = 32, [19837] = 42, [19838] = 52, [25291] = 60,
}

-- Buffs from others you /thank for: everybody's buffs for others, their group
-- versions, and the ones nobody is offered (Shadow Protection, Unending
-- Breath, Detect Invisibility).
local FAVOURS = {}
do
    for _, list in pairs(OTHERS) do
        for _, buff in ipairs(list) do
            for _, id in ipairs(buff.ranks) do FAVOURS[id] = true end
            for _, id in ipairs(buff.group or {}) do FAVOURS[id] = true end
        end
    end
    for _, id in ipairs({ 10958, 10957, 976, 27683, 5697, 11743, 2970, 132 }) do FAVOURS[id] = true end
end

local MANA_CLASS = { MAGE = true, PRIEST = true, WARLOCK = true, DRUID = true, PALADIN = true, SHAMAN = true, HUNTER = true }

---------------------------------------------------------------------------
-- State
---------------------------------------------------------------------------
local myClass
local own = {}          -- your known own families { def, spells = { { def, name, icon, id } }, ids }
local others = {}       -- your known buffs for others { def, name, icon, top, ranks, ids, learned }
local blessings = {}    -- by key, the known paladin blessings among `others`
local cache = {}        -- guid -> what that player needs (see Read)
local cacheSize = 0
local owed = {}         -- guid -> when they buffed you
local thanked = {}      -- guid -> when you last thanked them
local lastThank = -100
local favourEnds = {}   -- your favour auras: auraInstanceID -> expirationTime
local plates = {}       -- nameplate unit tokens present
local button, offer     -- the secure button; what it offers now (a reused table) or nil
local ticker, soon
local editing = false

local PARTY, RAID = {}, {}
for i = 1, 4 do PARTY[i] = "party" .. i end
for i = 1, 40 do RAID[i] = "raid" .. i end

local function Secret(v) return issecretvalue and issecretvalue(v) end

local function Known(id)
    if C_SpellBook and C_SpellBook.IsSpellKnown then return C_SpellBook.IsSpellKnown(id) end
    return IsPlayerSpell and IsPlayerSpell(id)
end

local function ToSet(list, into)
    for _, id in ipairs(list) do into[#into + 1] = id end
    return into
end

-- Your known buffs, from the data (again at every spell change).
local function LoadSpells()
    wipe(own)
    wipe(others)
    wipe(blessings)
    for _, def in ipairs(OWN[myClass] or {}) do
        local family = { def = def, spells = {}, ids = {} }
        for _, spell in ipairs(def.spells) do
            ToSet(spell.ranks, family.ids)
            for _, id in ipairs(spell.ranks) do
                if Known(id) then
                    if not spell.noSuggest then
                        family.spells[#family.spells + 1] = { def = spell, id = id,
                            name = C_Spell.GetSpellName(id), icon = C_Spell.GetSpellTexture(id) }
                    end
                    break
                end
            end
        end
        if #family.spells > 0 then own[#own + 1] = family end
    end
    for _, def in ipairs(OTHERS[myClass] or {}) do
        local ranks = {}
        for _, id in ipairs(def.ranks) do
            if Known(id) then ranks[#ranks + 1] = id end
        end
        if #ranks > 0 then
            local top = ranks[1]
            local buff = { def = def, top = top, ranks = ranks, name = C_Spell.GetSpellName(top),
                icon = C_Spell.GetSpellTexture(top), learned = RANK_LEVEL[top] or 1,
                ids = ToSet(def.blockers or {}, ToSet(def.group or {}, ToSet(def.ranks, {}))) }
            others[#others + 1] = buff
            if def.blessing then blessings[def.key] = buff end
        end
    end
    wipe(cache)
    cacheSize = 0
end

---------------------------------------------------------------------------
-- Reading a player's buffs (out of combat: aura data is readable then)
---------------------------------------------------------------------------
local present = {}      -- scratch: spellId -> aura, for the player being read

-- false when the client withholds them (secret).
local function ReadAuras(unit)
    wipe(present)
    for i = 1, 40 do
        local aura = C_UnitAuras.GetAuraDataByIndex(unit, i, "HELPFUL")
        if not aura then break end
        local id = aura.spellId
        if Secret(id) then return false end
        present[id] = aura
    end
    return true
end

local function Find(ids)
    for i = 1, #ids do
        local aura = present[ids[i]]
        if aura then return aura end
    end
end

local function FromYou(aura)
    local source = aura.sourceUnit
    return type(source) == "string" and not Secret(source) and UnitIsUnit(source, "player")
end

-- How much earlier than usual buffs on this player run out (LEAD_YOU, LEAD_INSTANCE).
local function LeadScale(isYou)
    local _, kind = IsInInstance()
    return (isYou and LEAD_YOU or 1) * ((kind == "party" or kind == "raid") and LEAD_INSTANCE or 1)
end

-- When a buff counts as running out (GetTime()), math.huge for never.
local function DueAt(aura, scale, charges)
    local due = math.huge
    local ends, length = aura.expirationTime, aura.duration
    if type(ends) == "number" and type(length) == "number" and not Secret(ends) and not Secret(length)
        and ends > 0 and length > 0 then
        local most = LEAD_MAX
        if length > 3600 then most = math.min(LEAD_MAX_TOP, LEAD_MAX + LEAD_MAX_HOURLY * (length - 3600) / 3600) end
        local lead = math.min(math.max(length * LEAD_SHARE, LEAD_MIN), most) * scale
        due = ends - math.min(lead, length / 2)
    end
    if charges then
        local left = aura.charges
        if type(left) ~= "number" or Secret(left) or left <= 0 then left = aura.applications end
        if type(left) == "number" and not Secret(left) and left > 0 and left <= charges * CHARGES_SHARE then due = 0 end
    end
    return due
end

-- The spell of an own family to offer: the one you had up last, else the first known.
local function OwnSpell(family)
    local picks = M.db.picks
    local pick = picks[myClass .. "." .. family.def.key]
    for _, spell in ipairs(family.spells) do
        if spell.def.key == pick then return spell end
    end
    return family.spells[1]
end

-- Remembers which spell of a family is up.
local function NotePick(family, aura)
    if #family.def.spells < 2 then return end
    for _, spell in ipairs(family.def.spells) do
        for _, id in ipairs(spell.ranks) do
            if id == aura.spellId then
                M.db.picks[myClass .. "." .. family.def.key] = spell.key
                return
            end
        end
    end
end

-- What a player's buffs say they need: entry.missing / entry.dueBuff +
-- entry.dueAt (top-ups), and for you entry.ownMissing / entry.ownDue +
-- entry.ownDueAt. nil when unreadable.
local function Read(unit, guid, isYou)
    local entry = cache[guid]
    local now = GetTime()
    if entry and now - entry.at < CACHE_AGE then return entry end
    if not ReadAuras(unit) then return nil end
    if not entry then
        if cacheSize >= CACHE_MAX then wipe(cache) cacheSize = 0 end
        entry = {}
        cache[guid] = entry
        cacheSize = cacheSize + 1
    end
    entry.at = now
    entry.missing, entry.dueBuff, entry.dueAt = nil, nil, math.huge
    entry.ownMissing, entry.ownDue, entry.ownDueAt = nil, nil, math.huge
    local scale = LeadScale(isYou)

    if isYou then
        for _, family in ipairs(own) do
            local aura = Find(family.ids)
            if not aura then
                if not entry.ownMissing then entry.ownMissing = OwnSpell(family) end
            else
                NotePick(family, aura)
                local spell = OwnSpell(family)
                local due = DueAt(aura, scale, spell.def.charges)
                if due < entry.ownDueAt then entry.ownDue, entry.ownDueAt = spell, due end
            end
        end
    end

    local _, class = UnitClass(unit)
    local level = UnitLevel(unit)
    if Secret(level) or type(level) ~= "number" or level <= 0 then level = 999 end
    local tank = not isYou and UnitGroupRolesAssigned and UnitGroupRolesAssigned(unit) == "TANK"
    entry.level = level

    -- Paladin blessings: yours (one per player), or the first wanted one
    -- nobody gave.
    if next(blessings) then
        local mine
        for _, buff in pairs(blessings) do
            local aura = Find(buff.ids)
            if aura and FromYou(aura) then mine = buff entry.dueBuff, entry.dueAt = buff, DueAt(aura, scale) end
        end
        if not mine then
            local kings, second = blessings.kings, MANA_CLASS[class] and blessings.wisdom or blessings.might
            if kings and not Find(kings.ids) then
                entry.missing = kings
            elseif second and not Find(second.ids) then
                entry.missing = second
            end
        end
    end

    for _, buff in ipairs(others) do
        local def = buff.def
        if not def.blessing and not entry.missing
            and (not def.mana or MANA_CLASS[class])
            and (not def.tank or tank)
            and (isYou or def.talent or class ~= myClass or level < buff.learned) then
            local aura = Find(buff.ids)
            if not aura then
                entry.missing = buff
            else
                local due = DueAt(aura, scale)
                if due < entry.dueAt then entry.dueBuff, entry.dueAt = buff, due end
            end
        end
    end
    return entry
end

local function Forget(unit)
    local guid = UnitGUID(unit)
    if guid and not Secret(guid) then cache[guid] = nil end
end

---------------------------------------------------------------------------
-- Choosing
---------------------------------------------------------------------------
local function Usable(id)
    local usable = C_Spell.IsSpellUsable(id)
    return usable and not Secret(usable)
end

-- The name to /cast for this player's level: the plain name for your best
-- rank, "Name(Rank N)" for a lower one; nil when the rank's words aren't
-- loaded yet (asked for) or no rank reaches them.
local function CastName(buff, level)
    for _, id in ipairs(buff.ranks) do
        local needs = RANK_LEVEL[id]
        if not needs or level >= needs - RANK_REACH then
            if id == buff.top then return buff.name, id end
            local words = C_Spell.GetSpellSubtext(id)
            if type(words) == "string" and words ~= "" and not Secret(words) then return buff.name .. "(" .. words .. ")", id end
            if C_Spell.RequestLoadSpellData then C_Spell.RequestLoadSpellData(id) end
            return nil
        end
    end
end

local function Suppressed()
    return InCombatLockdown() or UnitAffectingCombat("player") or IsResting() or IsMounted()
        or UnitOnTaxi("player") or UnitIsDeadOrGhost("player") or (UnitInVehicle and UnitInVehicle("player"))
end

-- A player the button may buff: a friendly, visible, living player, not
-- flagged for PvP unless you are.
local function Buffable(unit)
    return UnitExists(unit) and UnitIsPlayer(unit) and UnitCanAssist("player", unit) and UnitIsConnected(unit)
        and UnitIsVisible(unit) and not UnitIsDeadOrGhost(unit) and (not UnitIsPVP(unit) or UnitIsPVP("player"))
end

local seen = {}         -- scratch: guids checked this round
local best = {}         -- scratch: the best candidate this round

local function Consider(unit, rank, topUp, now)
    if best.rank <= 2 or not Buffable(unit) then return end
    local guid = UnitGUID(unit)
    if not guid or Secret(guid) or seen[guid] then return end
    seen[guid] = true
    local isYou = rank == 3
    if owed[guid] and now - owed[guid] <= OWED_WINDOW then rank = 2 end
    if rank >= best.rank then return end
    local entry = Read(unit, guid, isYou)
    if not entry then return end
    local buff = entry.missing
    if not buff and topUp and entry.dueAt <= now then buff = entry.dueBuff end
    if not buff or rank >= best.rank then return end
    if not isYou and C_Spell.IsSpellInRange(buff.top, unit) ~= true then return end
    if not Usable(buff.top) then return end
    local cast, id = CastName(buff, isYou and 999 or entry.level)
    if not cast then return end
    local name, short
    if not isYou then
        name, short = ns.UnitFullName(unit), UnitName(unit)
        if not name then return end -- (secret: they can't be targeted by name)
    end
    best.rank, best.unit, best.guid, best.cast, best.id, best.icon = rank, unit, guid, cast, id, buff.icon
    best.name, best.short = name, short
end

local Offer

local function Evaluate()
    soon = nil
    if not button or editing then return end
    if Suppressed() or (#own == 0 and #others == 0) then return Offer(nil) end
    local now = GetTime()
    wipe(seen)
    best.rank = math.huge

    -- 1. Your own buffs.
    local guid = UnitGUID("player")
    local entry = guid and not Secret(guid) and Read("player", guid, true)
    if entry then
        local spell = entry.ownMissing or (entry.ownDueAt <= now and entry.ownDue) or nil
        if spell and Usable(spell.id) then
            best.rank, best.unit, best.guid, best.cast, best.id, best.icon = 1, "player", guid, spell.name, spell.id, spell.icon
            best.name, best.short, best.selfOnly = nil, nil, true
            return Offer(best)
        end
    end
    best.selfOnly = false
    if #others == 0 then return Offer(nil) end

    -- 2-5. Others (and you): owed > you > group > nearby.
    Consider("player", 3, true, now)
    if IsInRaid() then
        for i = 1, GetNumGroupMembers() do Consider(RAID[i], 4, true, now) end
    elseif IsInGroup() then
        for i = 1, 4 do Consider(PARTY[i], 4, true, now) end
    end
    Consider("target", 5, false, now)
    Consider("mouseover", 5, false, now)
    for unit in pairs(plates) do Consider(unit, 5, false, now) end
    Offer(best.rank < math.huge and best or nil)
end

local function EvaluateSoon()
    if not soon then
        soon = true
        C_Timer.After(0.1, Evaluate)
    end
end

---------------------------------------------------------------------------
-- The button
---------------------------------------------------------------------------
-- The macro for the offer, built for your target as it is now.
local function Macro(o)
    local cast = "/cast " .. o.cast
    if o.selfOnly then return cast end
    local targetGUID = UnitGUID("target")
    if targetGUID and not Secret(targetGUID) and targetGUID == o.guid then return cast end -- (already targeted)
    -- You, with no friendly target: a buff lands on you by itself.
    if o.unit == "player" and not (UnitExists("target") and UnitCanAssist("player", "target")) then return cast end
    local name = o.name or ns.UnitFullName("player")
    if not name then return "" end
    local back = UnitExists("target") and "/targetlasttarget" or "/cleartarget"
    return "/target " .. name .. "\n" .. cast .. "\n" .. back
end

-- The same offer as a macro of the game's, "KK Buff" (made by the Controller module for a handheld's gamepad
-- bars, whose places hold a spell, an item or a macro and no button of ours): its text is the offer's own,
-- written whenever the offer or your target changes, with the offered spell as its icon (a question mark while
-- there is none). Not a /click on the block: clicked from inside a macro the block cast nothing in the game
-- (2026-12-09), while a key bound to it did.
local MACRO_NAME, MACRO_ICON, MACRO_MAX = "KK Buff", "INV_Misc_QuestionMark", 255
local function WriteMacro()
    if InCombatLockdown() or not (GetMacroIndexByName and GetMacroInfo and EditMacro) then return end
    local index = GetMacroIndexByName(MACRO_NAME)
    if type(index) ~= "number" or index == 0 then return end
    local body = offer and Macro(offer) or ""
    if offer and #body + 13 <= MACRO_MAX then body = "#showtooltip\n" .. body end
    local _, _, now = GetMacroInfo(index)
    if now ~= body then EditMacro(index, nil, MACRO_ICON, body) end
end

local function Arm()
    if InCombatLockdown() then return end
    button:SetAttribute("macrotext", offer and Macro(offer) or "")
    ns.safecall(WriteMacro)
end

local function SetShown(shown)
    if InCombatLockdown() then
        button:SetAlpha(shown and 1 or 0)
        ns:OutOfCombat(Evaluate)
        return
    end
    button:SetAlpha(1)
    button:SetShown(shown)
end

-- One screen pixel in the button's units.
local function Pixel()
    local px = PixelUtil and PixelUtil.GetNearestPixelSize(1, button:GetEffectiveScale(), 1) or 1
    return (px and px > 0) and px or 1
end

-- Below the Arc HUD's cast arc and its spell name, or below Blizzard's
-- player cast bar and its text when the Arc HUD is off: both sit on the
-- player cast bar's Edit Mode spot. By screen position, not anchored, so
-- those frames never become protected; on a whole screen pixel.
local function Place()
    if InCombatLockdown() then return end
    local A = ns.ArcHUD
    local ref, below
    if ns:IsModuleEnabled("ArcHUD") and A and A.castFrame then
        ref, below = A.castFrame, (A.TEXT_GAP or 0) + (A.NAME_FONT_SIZE or 0) + ARC_GAP
    elseif PlayerCastingBarFrame then
        ref, below = PlayerCastingBarFrame, TEXT_BELOW + CASTBAR_GAP
    else
        return
    end
    local x, bottom = ref:GetCenter(), ref:GetBottom()
    if not (x and bottom) then return end
    local scale = ref:GetEffectiveScale() / button:GetEffectiveScale()
    local px = Pixel()
    local left = math.floor((x * scale - button:GetWidth() / 2) / px + 0.5) * px
    local top = math.floor((bottom - below) * scale / px + 0.5) * px
    button:ClearAllPoints()
    button:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
end

-- The block in whole screen pixels: ring, icon cell, divider, text cell
-- (as wide as the longer text), ring.
local function Layout()
    local px = Pixel()
    local function Pixels(v) return math.max(1, math.floor(v / px + 0.5)) end
    local R, D = PLATE_RING, PLATE_DIVIDER
    local icon = Pixels(ICON_SIZE)
    local textWidth = math.max(button.spell:GetUnboundedStringWidth(), button.who:IsShown() and button.who:GetUnboundedStringWidth() or 0)
    local cell = Pixels(math.min(math.max(textWidth + 2 * TEXT_PAD, CELL_MIN), CELL_MAX))
    button:SetSize((R + icon + D + cell + R) * px, (R + icon + R) * px)
    button.icon:ClearAllPoints()
    button.icon:SetPoint("TOPLEFT", R * px, -R * px)
    button.icon:SetSize(icon * px, icon * px)
    button.cell:ClearAllPoints()
    button.cell:SetPoint("TOPLEFT", (R + icon + D) * px, -R * px)
    button.cell:SetPoint("BOTTOMRIGHT", -R * px, R * px)
    button.spell:SetWidth(cell * px - 2 * TEXT_PAD)
    button.who:SetWidth(cell * px - 2 * TEXT_PAD)
    local plate = button.plate
    ns.AnchorShape(plate.outline, button, 0, px)
    ns.AnchorShape(plate.bronze, button, 1, px)
    ns.AnchorShape(plate.iconRim, button.icon, -1, px)
    ns.AnchorShape(plate.cellRim, button.cell, -1, px)
end

local current = {}      -- the offer shown (a copy of `best`)

function Offer(o)
    if not o then
        if offer then
            offer = nil
            Arm()
            SetShown(false)
        end
        return
    end
    if InCombatLockdown() then return end
    local changed = not offer or offer.id ~= o.id or offer.guid ~= o.guid or offer.cast ~= o.cast
    current.unit, current.guid, current.cast, current.id, current.icon = o.unit, o.guid, o.cast, o.id, o.icon
    current.name, current.short, current.selfOnly = o.name, o.short, o.selfOnly
    offer = current
    if changed then
        button.icon:SetTexture(o.icon)
        -- The spell (its rank only for a lower one), then who it's for in
        -- their class colour; no name for you.
        button.spell:SetText((o.cast:gsub("%(", " (")))
        button.spell:ClearAllPoints()
        if o.short then
            local _, class = UnitClass(o.unit)
            local color = class and not Secret(class) and RAID_CLASS_COLORS[class]
            button.who:SetText(o.short)
            button.who:SetTextColor(color and color.r or 1, color and color.g or 1, color and color.b or 1)
            button.who:Show()
            button.spell:SetPoint("BOTTOMLEFT", button.cell, "LEFT", TEXT_PAD, 1)
        else
            button.who:Hide()
            button.spell:SetPoint("LEFT", button.cell, "LEFT", TEXT_PAD, 0)
        end
        Layout()
        Place()
        Arm() -- (and again just before each click, for the target you have then)
        button.fadeIn:Restart()
    else
        Arm() -- (the same offer, maybe another target of yours: the macro has no "just before a press")
    end
    SetShown(true)
end

local function ShowTooltip(self)
    if editing or not offer then return end
    self.glow:Show()
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetSpellByID(offer.id)
    if offer.name then GameTooltip:AddLine(offer.name, 1, 1, 1) end
    GameTooltip:Show()
end

local function HideTooltip(self)
    self.glow:Hide()
    GameTooltip:Hide()
end

-- Forever's bronze plate (as the unit frame skin's and raid frames'): a dark
-- outline, a bronze line lighter at the top and a dark rim round each cell,
-- with stepped corners. The icon in the first cell, the texts in the second.
local function BuildButton()
    button = CreateFrame("Button", BUTTON_NAME, UIParent, "SecureActionButtonTemplate")
    button:SetSize(1, 1)
    button:SetFrameStrata("MEDIUM")
    button:RegisterForClicks("LeftButtonUp", "LeftButtonDown")
    -- (it casts on the release, whatever the game's "cast on key down" setting: a macro's /click is a release
    -- alone, which a button that goes by that setting lets pass; a bound key and the mouse release too)
    button:SetAttribute("useOnKeyDown", false)
    button:SetAttribute("type", "macro")
    button:SetAttribute("macrotext", "")
    button:Hide()

    button.plate = {
        outline = ns.RoundShape(button, -8, ns.PLATE_OUTLINE, PLATE_RADIUS),
        bronze = ns.RoundShape(button, -7, nil, PLATE_RADIUS - 1),
        iconRim = ns.RoundShape(button, -6, ns.PLATE_RIM, 1),
        cellRim = ns.RoundShape(button, -6, ns.PLATE_RIM, 1),
    }
    ns.ShadeShape(button.plate.bronze, ns.PLATE_BRONZE_TOP, ns.PLATE_BRONZE_BOTTOM)
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    button.icon = icon
    -- The text cell; lights up on hover, with the icon.
    local cell = button:CreateTexture(nil, "ARTWORK")
    cell:SetColorTexture(1, 1, 1, 0.08)
    cell:SetBlendMode("ADD")
    cell:Hide()
    button.cell, button.glow = cell, cell
    button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    button:GetHighlightTexture():SetAllPoints(icon)
    local spell = button:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    spell:SetWordWrap(false)
    spell:SetJustifyH("LEFT")
    button.spell = spell
    local who = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    who:SetWordWrap(false)
    who:SetJustifyH("LEFT")
    who:SetPoint("TOPLEFT", cell, "LEFT", TEXT_PAD, -2)
    button.who = who

    local fadeIn = button:CreateAnimationGroup()
    fadeIn:SetToFinalAlpha(true)
    local alpha = fadeIn:CreateAnimation("Alpha")
    alpha:SetFromAlpha(0)
    alpha:SetToAlpha(1)
    alpha:SetDuration(0.25)
    button.fadeIn = fadeIn

    button:SetScript("PreClick", function() ns.safecall(Arm) end)
    button:SetScript("OnEnter", ShowTooltip)
    button:SetScript("OnLeave", HideTooltip)
end

-- Edit Mode shows Blizzard's cast bar (and the cast arc) there instead;
-- moving it moves the block.
local function SetEditing(on)
    editing = on
    if InCombatLockdown() then return ns:OutOfCombat(function() SetEditing(editing) end) end
    offer = nil
    button:SetAttribute("macrotext", "")
    ns.safecall(WriteMacro)
    button:Hide()
    if not on then Evaluate() end
end

---------------------------------------------------------------------------
-- /thank and favours owed
---------------------------------------------------------------------------
local function Thank(unit, guid)
    if InCombatLockdown() or IsInInstance() or IsStealthed() then return end
    local now = GetTime()
    if now - lastThank < THANK_GAP then return end
    local wait = (UnitInParty(unit) or UnitInRaid(unit)) and THANK_MEMBER or THANK_PLAYER
    if thanked[guid] and now - thanked[guid] < wait then return end
    thanked[guid], lastThank = now, now
    local emote = C_ChatInfo and C_ChatInfo.PerformEmote or DoEmote
    if emote then pcall(emote, "THANK", unit) end
end

-- A buff on you: new (or recast) and from another player -> owed and thanked.
local function CheckFavour(aura, added)
    local id, instance, ends = aura.spellId, aura.auraInstanceID, aura.expirationTime
    if Secret(id) or Secret(instance) or Secret(ends) or not FAVOURS[id] then return end
    local before = favourEnds[instance]
    favourEnds[instance] = ends
    if not added and not (before and ends > before + RECAST_JUMP) then return end
    local source = aura.sourceUnit
    if type(source) ~= "string" or Secret(source) or UnitIsUnit(source, "player") or not UnitIsPlayer(source) then return end
    local guid = UnitGUID(source)
    if not guid or Secret(guid) then return end
    owed[guid] = GetTime()
    Thank(source, guid)
end

-- Your favour auras as they are now (no thanks): at login, a full update,
-- after combat (what landed in it goes unthanked).
local function BaselineFavours()
    wipe(favourEnds)
    if InCombatLockdown() then return end
    for i = 1, 40 do
        local aura = C_UnitAuras.GetAuraDataByIndex("player", i, "HELPFUL")
        if not aura then break end
        local id, instance, ends = aura.spellId, aura.auraInstanceID, aura.expirationTime
        if Secret(id) then return end
        if FAVOURS[id] and not Secret(instance) and not Secret(ends) then favourEnds[instance] = ends end
    end
end

local function OnPlayerAura(info)
    if InCombatLockdown() then return end -- (the payload can be secret)
    if not info or info.isFullUpdate then return BaselineFavours() end
    if info.addedAuras then
        for _, aura in ipairs(info.addedAuras) do CheckFavour(aura, true) end
    end
    if info.updatedAuraInstanceIDs then
        for _, instance in ipairs(info.updatedAuraInstanceIDs) do
            local aura = C_UnitAuras.GetAuraDataByAuraInstanceID("player", instance)
            if aura then CheckFavour(aura, false) end
        end
    end
    if info.removedAuraInstanceIDs then
        for _, instance in ipairs(info.removedAuraInstanceIDs) do favourEnds[instance] = nil end
    end
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local function StartTicker()
    if not ticker then ticker = C_Timer.NewTicker(TICK, function() ns.safecall(Evaluate) end) end
end

local function StopTicker()
    if ticker then ticker:Cancel() ticker = nil end
end

function M:OnLoad()
    self.db.positions = nil -- (the old movable button's)
    if type(rawget(self.db, "picks")) ~= "table" then self.db.picks = {} end
end

function M:OnEnable()
    myClass = select(2, UnitClass("player"))
    BuildButton()
    LoadSpells()
    BaselineFavours()
    -- (the macro's text is the last session's until something is offered: the offer of now, or none)
    ns:On("PLAYER_ENTERING_WORLD", function() ns:OutOfCombat(function() ns.safecall(WriteMacro) end) end)

    if PlayerCastingBarFrame then
        hooksecurefunc(PlayerCastingBarFrame, "SetPoint", function()
            if offer and not InCombatLockdown() then Place() end
        end)
    end
    EventRegistry:RegisterCallback("EditMode.Enter", function() ns.safecall(SetEditing, true) end, M)
    EventRegistry:RegisterCallback("EditMode.Exit", function() ns.safecall(SetEditing, false) end, M)
    for _, event in ipairs({ "EDIT_MODE_LAYOUTS_UPDATED", "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED" }) do
        ns:On(event, function()
            if offer then Place() end
        end)
    end

    ns:On("UNIT_AURA", function(_, unit, info)
        if InCombatLockdown() then return end
        if unit == "player" then OnPlayerAura(info) end
        Forget(unit)
        if unit == "player" or (offer and unit == offer.unit) then EvaluateSoon() end
    end)
    ns:On("SPELLS_CHANGED", function()
        if not InCombatLockdown() then LoadSpells() EvaluateSoon() end
    end)
    ns:On("NAME_PLATE_UNIT_ADDED", function(_, unit) plates[unit] = true Forget(unit) end)
    ns:On("NAME_PLATE_UNIT_REMOVED", function(_, unit) plates[unit] = nil end)
    ns:On("PLAYER_TARGET_CHANGED", function() Forget("target") EvaluateSoon() end)
    ns:On("UPDATE_MOUSEOVER_UNIT", function() Forget("mouseover") end)
    ns:On("GROUP_ROSTER_UPDATE", function() wipe(cache) cacheSize = 0 EvaluateSoon() end)
    ns:On("PLAYER_ROLES_ASSIGNED", function() wipe(cache) cacheSize = 0 end)
    ns:On("UNIT_LEVEL", function(_, unit) Forget(unit) end)
    ns:On("PLAYER_REGEN_DISABLED", function()
        StopTicker()
        if offer then
            offer = nil
            button:SetAttribute("macrotext", "")
            ns.safecall(WriteMacro)
            SetShown(false)
        end
    end)
    ns:On("PLAYER_REGEN_ENABLED", function()
        BaselineFavours()
        StartTicker()
        EvaluateSoon()
    end)
    for _, event in ipairs({ "PLAYER_UPDATE_RESTING", "PLAYER_MOUNT_DISPLAY_CHANGED", "PLAYER_DEAD", "PLAYER_ALIVE",
        "PLAYER_UNGHOST", "PLAYER_CONTROL_GAINED", "PLAYER_CONTROL_LOST" }) do
        ns:On(event, EvaluateSoon)
    end
    ns:On("PLAYER_ENTERING_WORLD", function()
        wipe(plates)
        wipe(cache)
        cacheSize = 0
        BaselineFavours()
        EvaluateSoon()
    end)

    if not InCombatLockdown() then StartTicker() end
end
