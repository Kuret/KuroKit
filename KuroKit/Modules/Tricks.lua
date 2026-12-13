-- Tricks: jumping scored like a skate game. What you do in the air is a trick with points: a spin (180, 360,
-- 540...), turning back the other way mid-air (Switch), taking off backwards (Fakie) or sideways (Strafe), a long
-- fall (Big Drop, Huge Drop), a spell cast in the air (named after it), all on a mount worth half again (Mounted).
-- Tricks chain into a combo while each next jump leaves the ground soon after the landing (LINK; a bar under the
-- points runs down meanwhile): the combo's points times the number of tricks in it. The same trick again in one
-- combo is worth less each time (WORN). The combo is banked ("Landed!") once no jump follows in time, or a jump
-- does no trick (a moment later: a landing's fall damage is told late); it is lost ("Bail!") when you take damage
-- from the landing, get into a fight or die. Landing in water, flying, a taxi or a vehicle bank it. Your best
-- combo is kept (all characters), and the session's total. The readout stands in the middle above the action
-- bars (or the controller bar), and fades away a moment after the combo ends.
--
-- How: every frame, out of combat, whether you are in the air (IsFalling) and which way you face
-- (GetPlayerFacing: nil in instances, so nothing scores there). The turn in the air is followed as a run in one
-- direction; a turn back of more than REVERSE starts a run the other way, and a run of at least a half turn that
-- reverses is a Switch. The halves of all runs together make the spin (a half counts from 180 - FORGIVE degrees).
-- The way you move is read once, shortly after taking off, from where you are (UnitPosition) against the way you
-- faced. A jump taken on the very frame you land never shows "not in the air", so pressing jump on the ground
-- (JumpOrAscendStart) also counts as a landing. Fall damage: a hit on you (UNIT_COMBAT "WOUND", what draws the
-- damage numbers on your portrait) from taking off until HURT seconds after the landing (it comes a moment late).
-- Your health itself is secret to addons here, in a fight or not. A combo whose link ran out meanwhile waits for
-- the check before it is banked. `/kk tricks debug` says what is seen.
local _, ns = ...

local M = ns:NewModule("Tricks", {
    title = "Tricks",
    group = "General",
    enabledByDefault = false,
    desc = "Jumping scored like a skate game: spins, switches, fakies, big drops and spells cast in the air are "
        .. "tricks; jumps linked soon after each landing make a combo, its points times its number of tricks. Land "
        .. "it to bank it, take fall damage or get into a fight and it's lost. Out of combat, not in instances. "
        .. "/kk tricks shows your best combo.",
    defaults = { sounds = true, best = 0, bestLine = "" },
    options = {
        { type = "checkbox", key = "sounds", name = "Sounds",
            tooltip = "A coin's clink when a combo is landed, a purse of coins for a new best, and a low note for a bail." },
    },
})

local LINK = 0.75                 -- seconds on the ground before the combo is banked
local FORGIVE = math.rad(10)      -- a half turn counts from 170 degrees
local REVERSE = math.rad(30)      -- turning back this far starts a run the other way
local MOVE_AFTER = 0.12           -- seconds after taking off: the way you move is read
local MOVE_SPEED = 2              -- yards a second: slower is a standing jump
local BIG_DROP, HUGE_DROP = 1.4, 3 -- seconds in the air
local HURT = 1                    -- seconds after landing in which losing health is fall damage
local HOLD, FADE = 2.5, 0.6       -- seconds the result stays, then fades
local TAU = 2 * math.pi

local SWITCH, FAKIE, STRAFE, SPELL = 150, 100, 75, 250
local MOUNTED = 1.5
local WORN = { 1, 0.75, 0.5, 0.25 } -- the same trick again in a combo; after the last, LEAST
local LEAST = 0.1

local GOLD = { 1, 0.82, 0.2 }
local LANDED = { 0.45, 1, 0.45 }
local BAILED = { 1, 0.25, 0.2 }
-- (quiet ones: a coin's clink for points banked, a purse of them for a new best)
local SOUNDS = {
    landed = { "LOOT_WINDOW_COIN_SOUND" },
    best = { "MONEY_FRAME_OPEN", "LOOT_WINDOW_COIN_SOUND" },
    bail = { "IG_QUEST_LOG_ABANDON_QUEST", "IG_PLAYER_INVITE_DECLINE" },
}

local function SpinPoints(halves) return 100 * halves + 25 * halves * (halves - 1) end

-- The jump in progress
local air, takeoffAt, facing0, lastFacing, pos0, moveRead, moved, mounted
local run, reach, dir, halvesDone, switches, spells
-- The combo
local combo, landedAt
local pending                     -- a combo whose link ran out, waiting for its last landing's fall damage check
local hurtInAir, checkUntil -- a hit on you in the air; the end of the check after a landing
local debug = false
local session = 0
local ui, fadeFrom

local function Round(n) return math.floor(n / 5 + 0.5) * 5 end
local function Number(n)
    n = math.floor(n + 0.5)
    return BreakUpLargeNumbers and BreakUpLargeNumbers(n) or tostring(n)
end

local function Sound(kind)
    if not M.db.sounds or not (SOUNDKIT and PlaySound) then return end
    for _, name in ipairs(SOUNDS[kind]) do
        if SOUNDKIT[name] then PlaySound(SOUNDKIT[name]) return end
    end
end

---------------------------------------------------------------------------
-- The readout
---------------------------------------------------------------------------
-- (KuroKitControllerBar: the Controller module's own bar, which takes the action bars' place on a controller)
local BARS = { "MainActionBar", "MainMenuBar", "MultiBarBottomLeft", "MultiBarBottomRight", "KuroKitControllerBar" }

-- Just above the action bars in the middle of the screen (wherever Edit Mode put them), or the controller bar.
local function Baseline()
    local top, scale = 0, UIParent:GetEffectiveScale()
    local mid = UIParent:GetWidth() / 2
    for _, name in ipairs(BARS) do
        local bar = _G[name]
        if type(bar) == "table" and bar.IsShown and bar:IsShown() and bar.GetTop and bar:GetTop() then
            local own = bar:GetEffectiveScale() / scale
            local x = bar:GetCenter()
            if x and math.abs(x * own - mid) < UIParent:GetWidth() / 4 then
                top = math.max(top, bar:GetTop() * own)
            end
        end
    end
    return (top > 0 and top or 120) + 24
end

local function Font(fs, size, outline)
    fs:SetFont(STANDARD_TEXT_FONT, size, outline or "OUTLINE")
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 0.8)
end

local function BuildUI()
    ui = CreateFrame("Frame", nil, UIParent)
    ui:SetSize(760, 120)
    ui:SetFrameStrata("MEDIUM")
    ui:EnableMouse(false)
    ui:Hide()

    ui.session = ui:CreateFontString(nil, "OVERLAY")
    Font(ui.session, 11)
    ui.session:SetPoint("BOTTOM", 0, 0)
    ui.session:SetTextColor(0.8, 0.8, 0.8)

    ui.link = ui:CreateTexture(nil, "OVERLAY")
    ui.link:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.85)
    ui.link:SetSize(160, 3)
    ui.link:SetPoint("BOTTOM", 0, 18)

    ui.points = ui:CreateFontString(nil, "OVERLAY")
    Font(ui.points, 30, "THICKOUTLINE")
    ui.points:SetPoint("BOTTOM", 0, 26)

    ui.tricks = ui:CreateFontString(nil, "OVERLAY")
    Font(ui.tricks, 15)
    ui.tricks:SetPoint("BOTTOM", ui.points, "TOP", 0, 6)
    ui.tricks:SetWidth(760)
    ui.tricks:SetJustifyH("CENTER")
    if ui.tricks.SetMaxLines then ui.tricks:SetMaxLines(2) end
    ui.tricks:SetWordWrap(true)

    if ui.points.CreateAnimationGroup then
        ui.pop = ui.points:CreateAnimationGroup()
        local grow = ui.pop:CreateAnimation("Scale")
        grow:SetScaleFrom(1.35, 1.35)
        grow:SetScaleTo(1, 1)
        grow:SetDuration(0.18)
        grow:SetSmoothing("OUT")
    end
end

local function Place()
    ui:ClearAllPoints()
    ui:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, Baseline())
end

local function SessionLine()
    local best = M.db.best > 0 and ("  ·  Best combo %s"):format(Number(M.db.best)) or ""
    ui.session:SetText(("Session %s%s"):format(Number(session), best))
end

-- The combo's tricks, the jump in the air after them (grey).
local function TrickLine(live, of)
    of = of or combo
    local list, names = of and of.list or {}, {}
    -- (a long combo: its start goes, the end stays readable)
    local first = math.max(1, #list - 13)
    for i = first, #list do names[#names + 1] = list[i].name end
    if live and live ~= "" then names[#names + 1] = "|cff9a9a9a" .. live .. "|r" end
    ui.tricks:SetText((first > 1 and "... " or "") .. table.concat(names, " + "))
end

local function ShowCombo(live)
    Place() -- (each time: the controller bar and the keyboard's bars swap as you pick one up)
    fadeFrom = nil
    ui:SetAlpha(1)
    ui:Show()
    TrickLine(live)
    if combo and combo.count > 0 then
        ui.points:SetText(("|cffffd133%s|r |cffffffffx %d|r"):format(Number(combo.base), combo.count))
    else
        ui.points:SetText("")
    end
    SessionLine()
end

local function Pop() if ui.pop then ui.pop:Stop() ui.pop:Play() end end

local function Result(text, color, hold)
    ui.points:SetText(text)
    ui.points:SetTextColor(color[1], color[2], color[3])
    ui.link:Hide()
    SessionLine()
    Pop()
    fadeFrom = GetTime() + (hold or HOLD)
end

---------------------------------------------------------------------------
-- Scoring
---------------------------------------------------------------------------
local function NewCombo() return { list = {}, base = 0, count = 0, uses = {} } end

local function Add(name, points, key)
    combo = combo or NewCombo()
    key = key or name
    local n = (combo.uses[key] or 0) + 1
    combo.uses[key] = n
    points = Round(points * (WORN[n] or LEAST))
    combo.list[#combo.list + 1] = { name = name, points = points }
    combo.base = combo.base + points
    combo.count = combo.count + 1
end

-- (`c`: the combo going on, or the one waiting for its check)
local function Done(c)
    if c == combo then combo, landedAt = nil, nil end
    if c == pending then pending = nil end
end

local function Bank(c)
    c = c or combo
    if not (c and c.count > 0) then Done(c) return end
    local total = c.base * c.count
    session = session + total
    local best = total > M.db.best
    if best then
        M.db.best = total
        local names = {}
        for i, trick in ipairs(c.list) do names[i] = trick.name end
        M.db.bestLine = table.concat(names, " + ")
    end
    if ui then
        TrickLine(nil, c)
        Result(("%s  +%s"):format(best and "New best!" or "Landed!", Number(total)), best and GOLD or LANDED)
    end
    Sound(best and "best" or "landed")
    Done(c)
end

local function Bail(why, c)
    c = c or combo
    if not (c and c.count > 0) then Done(c) return end
    if ui then
        TrickLine(nil, c)
        Result(("Bail!  |cffb0b0b0%s|r"):format(why or ""), BAILED)
    end
    Sound("bail")
    Done(c)
end

-- The combo ends: banked now, or once its last landing's fall damage check is over.
local function Close()
    if not combo then return end
    if checkUntil then
        pending, combo, landedAt = combo, nil, nil
        if ui then ui.link:Hide() end
    else
        Bank()
    end
end

local function Debug(text, ...)
    if debug then ns:Print("Tricks: " .. text:format(...)) end
end

-- The spin so far: the halves of the runs done and of the one going on.
local function Halves()
    return halvesDone + math.floor(reach / (math.pi - FORGIVE))
end

-- The jump's tricks, as they would land now.
local function JumpTricks(now)
    local tricks = {}
    local halves = Halves()
    local stance = moved == "fakie" and "Fakie " or moved == "strafe" and "Strafe " or ""
    local points = (moved == "fakie" and FAKIE or moved == "strafe" and STRAFE or 0)
    local main
    if halves > 0 then
        main = stance .. (halves * 180)
        points = points + SpinPoints(halves)
    elseif stance ~= "" then
        main = stance .. "Hop"
    end
    local factor = mounted and MOUNTED or 1
    if main then tricks[#tricks + 1] = { (mounted and "Mounted " or "") .. main, points * factor, main } end
    for _ = 1, switches do tricks[#tricks + 1] = { "Switch", SWITCH * factor } end
    local time = now - takeoffAt
    if time >= HUGE_DROP then
        tricks[#tricks + 1] = { "Huge Drop", (300 + 200 * (time - BIG_DROP)) * factor }
    elseif time >= BIG_DROP then
        tricks[#tricks + 1] = { "Big Drop", (100 + 200 * (time - BIG_DROP)) * factor }
    end
    for _, name in ipairs(spells) do tricks[#tricks + 1] = { name, SPELL * factor } end
    return tricks
end

-- What the jump has so far, for the readout in the air.
local function Live()
    local halves = Halves()
    local parts = {}
    if halves > 0 then parts[#parts + 1] = tostring(halves * 180) end
    for _ = 1, switches do parts[#parts + 1] = "Switch" end
    for _, name in ipairs(spells) do parts[#parts + 1] = name end
    return table.concat(parts, " + ")
end

local function Takeoff(now, facing)
    air, takeoffAt = true, now
    facing0, lastFacing = facing, facing
    run, reach, dir, halvesDone, switches = 0, 0, nil, 0, 0
    spells, moved, moveRead = {}, nil, false
    mounted = IsMounted() and true or false
    hurtInAir = false
    Debug("off the ground")
    -- (the world's x runs north and comes first, its y runs west: as in Modules/DungeonMap.lua)
    local north, west = UnitPosition("player")
    pos0 = north and { north, west } or nil
end

local function Land(now)
    air = false
    checkUntil = now + HURT
    Debug("landed%s", hurtInAir and ", hit in the air" or "")
    local tricks = JumpTricks(now)
    if #tricks == 0 then
        if hurtInAir then Bail("fall damage", combo or pending) else Close() end
        return
    end
    for _, trick in ipairs(tricks) do Add(trick[1], trick[2], trick[3]) end
    if hurtInAir then Bail("fall damage") return end
    landedAt = now
    if ui then
        ui.points:SetTextColor(1, 1, 1)
        ui.link:Show()
        ShowCombo()
        Pop()
    end
end

-- The turn since the last frame (radians, either way).
local function Turn(d)
    if d == 0 then return end
    local sign = d > 0 and 1 or -1
    if not dir then dir = sign end
    run = run + d * dir
    if run > reach then reach = run end
    if reach - run > REVERSE then
        -- turned back: this run ends at its reach, the new one has already come (reach - run)
        local halves = math.floor(reach / (math.pi - FORGIVE))
        if halves > 0 then switches = switches + 1 end
        halvesDone = halvesDone + halves
        dir = -dir
        run = reach - run
        reach = run
    end
end

-- Forward, backwards (fakie) or sideways (strafe), from where you went against the way you faced.
local function ReadMove()
    moveRead = true
    if not pos0 then return end
    local nowNorth, nowWest = UnitPosition("player")
    if not nowNorth then return end
    local north, west = nowNorth - pos0[1], nowWest - pos0[2]
    local time = GetTime() - takeoffAt
    if time <= 0 or math.sqrt(west * west + north * north) / time < MOVE_SPEED then return end
    local way = math.atan2 and math.atan2(west, north) or math.atan(west, north)
    local c = math.cos(way - facing0)
    if c < -0.6 then moved = "fakie" elseif c <= 0.6 then moved = "strafe" end
end

---------------------------------------------------------------------------
-- Every frame
---------------------------------------------------------------------------
local hopped = false

local function Blocked()
    if InCombatLockdown() then return "bail", "in a fight" end
    if UnitIsDeadOrGhost("player") then return "bail", "dead" end
    if IsSwimming() or IsFlying() or (UnitOnTaxi and UnitOnTaxi("player"))
        or (UnitInVehicle and UnitInVehicle("player")) then
        return "bank"
    end
    if not GetPlayerFacing() then return "bank" end
end

local function Step(now)
    if fadeFrom then
        local k = (now - fadeFrom) / FADE
        if k >= 1 then
            fadeFrom = nil
            ui:Hide()
        elseif k > 0 then
            ui:SetAlpha(1 - k)
        end
    end

    if checkUntil and not air and now > checkUntil then checkUntil = nil end
    if pending and not checkUntil then Bank(pending) end

    local blocked, why = Blocked()
    if blocked == "bail" then
        air, checkUntil = false, nil
        if pending then Bail(why, pending) end
        if combo then Bail(why) end
        return
    elseif blocked then
        if air then Land(now) end
        air = false
        Close()
        return
    end

    local falling = IsFalling()
    if falling and air and hopped then
        -- landed and off again between two frames
        local facing = lastFacing
        Land(now)
        Takeoff(now, facing)
    end
    hopped = false
    -- (before a takeoff is read: a jump after the window doesn't save it)
    if not air and landedAt and now - landedAt > LINK then Close() end
    if ui and landedAt and not air then
        ui.link:SetWidth(math.max(1, 160 * (1 - (now - landedAt) / LINK)))
    end

    if falling then
        local facing = GetPlayerFacing()
        if not air then
            Takeoff(now, facing)
            if landedAt and ui then ui.link:Hide() end
            return
        end
        local d = facing - lastFacing
        if d > math.pi then d = d - TAU elseif d < -math.pi then d = d + TAU end
        lastFacing = facing
        Turn(d)
        if not moveRead and now - takeoffAt >= MOVE_AFTER then ReadMove() end
        local live = Live()
        if ui and (combo or live ~= "") then ShowCombo(live) end
    elseif air then
        Land(now)
    end
end

---------------------------------------------------------------------------
-- On
---------------------------------------------------------------------------
function M:OnEnable()
    if not (IsFalling and GetPlayerFacing and UnitPosition) then return end
    BuildUI()
    if JumpOrAscendStart then
        hooksecurefunc("JumpOrAscendStart", function() if not IsFalling() then hopped = true end end)
    end
    local driver = CreateFrame("Frame")
    driver:SetScript("OnUpdate", function() Step(GetTime()) end)

    ns:On("UNIT_SPELLCAST_SUCCEEDED", function(_, unit, _, spellID)
        if unit ~= "player" or not air or not spellID then return end
        local name = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(spellID)
            or GetSpellInfo and GetSpellInfo(spellID)
        if not name then return end
        for _, seen in ipairs(spells) do if seen == name then return end end
        spells[#spells + 1] = name
    end)
    -- fall damage: a hit on you in the air or just after the landing (the amount is secret, the kind is not)
    local hits = CreateFrame("Frame")
    hits:RegisterUnitEvent("UNIT_COMBAT", "player")
    hits:SetScript("OnEvent", function(_, _, unit, kind)
        if unit ~= "player" then return end
        local ok, wound = pcall(function() return kind == "WOUND" end)
        Debug("a hit on you: %s", ok and tostring(kind) or "?")
        if not (ok and wound) then return end
        if air then
            hurtInAir = true
        elseif checkUntil and GetTime() <= checkUntil then
            checkUntil = nil
            Bail("fall damage", pending or combo)
        end
    end)
    ns:On("UI_SCALE_CHANGED", function() if ui:IsShown() then Place() end end)
    return true
end

function M:OnSlash(args)
    args = (args or ""):lower()
    if args == "debug" then
        debug = not debug
        ns:Print(("Tricks: debug %s (each takeoff, landing and hit on you)."):format(
            debug and "on" or "off"))
        return
    end
    if args == "reset" then
        M.db.best, M.db.bestLine = 0, ""
        ns:Print("Tricks: best combo cleared.")
        return
    end
    if M.db.best > 0 then
        ns:Print(("Tricks: best combo %s (%s)."):format(Number(M.db.best), M.db.bestLine))
    else
        ns:Print("Tricks: no combo landed yet.")
    end
    ns:Print(("  This session: %s. /kk tricks reset clears the best combo; /kk tricks debug shows what the fall "
        .. "damage check sees."):format(Number(session)))
end
