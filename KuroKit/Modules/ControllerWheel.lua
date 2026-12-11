-- Controller macro wheels (part of the Controller module): what you seldom need, off the bar and still at hand.
-- Four wheels of eight slices. A wheel's button brings it up in the middle of the screen; push the right stick
-- toward a slice (or press the D-pad: two directions together for a slice between them) and let go: that slice
-- is cast and the wheel is gone. LB or RB (the index fingers are free while the right thumb aims), B, or the
-- wheel's button again, closes it without: what is picked is let go of, nothing is cast.
-- A wheel's button is what you make it:
--   * a controller button of its own: /kk controller set <button> wheel1 (to wheel4)
--   * a spot of the controller's bar, in any layer: each wheel has a macro, "KK Wheel 1" to "KK Wheel 4" (made
--     when the wheel is first shown to fill), to put there as any spell
-- What a slice can be: a spell, an item or a macro of yours, a window, an emote or another action (the macro
-- pad's list, Modules/ControllerPad.lua: targeting, inspect ...). Kept per class.
-- The menu wheel (the fifth): the game's windows, as the game's own gamepad menu radial has them and drawn as
-- it is (Blizzard_Gamepad/UI/Radials/GamepadRadial.lua): the character, collections, inspect (your target's
-- menu), the spellbook, the game menu (its settings in it), friends, the map, the talents; one for every
-- character, changed as any wheel. Its button is Start held: Start pressed and let go at once opens the bags
-- (the job "start", on Start in both layouts). Its own job "menuwheel", its macro KK Menu.
-- Filling a wheel:
--   * with the mouse: /kk controller wheel 1 (or the button in the module's settings; /kk controller wheel
--     menu: the menu wheel) shows the wheel: drop things on its slices, click one to choose from the list,
--     right click one to empty it, drag one off to take it away. A wheel brought up by its button takes the
--     mouse the same way.
--   * with the controller: with something in hand (Y on a spell in the spellbook, Modules/ControllerNav.lua)
--     bring the wheel up and pick a slice: it is put there instead of cast.
--
-- How: the game's secure code does all of it, as a wheel is for a fight too. A secure button (KuroKitWheel)
-- takes the wheel's press: it shows the ring and binds the right stick's four directions and the D-pad's to
-- four secure action buttons, one a direction (the game gives a button one release however many keys hold it),
-- and B to closing. The stick's directions come as keys only while the game's setting GamePadStickAxisButtons
-- is on: ours while the ring is up. Each of the four, before it acts (a wrapped OnClick), notes its key held
-- or let go. The pick is the slice nearest the stick's own angle (the restricted environment's
-- GetGamePadState), read at every press and release and on every frame between: a state driver of ours fires
-- on each tick of the game's state driver manager because its handler clears the state again, and that manager
-- ticks every frame while the ring is up (its "updatetime": set and put back by secure code alone, so that
-- nothing of an addon's is left in the manager that sets every bar's state). Reading the stick that way is an
-- idea of SimpleController's (Piefayth, MIT), which has it from Forever Tweaks; the code here is our own. With
-- the last key let go, the button is given the picked slice's action and its click goes through, on the key's
-- way up. A press that comes through a macro's /click is one edge only (a press or a release, by the game's
-- "cast on key down" setting): either opens the wheel.
-- The right stick turns the camera too, and the game's own turning speeds can't be set to nothing (its settings
-- go from half speed up). So the camera's part of the stick is caught while the ring is up: on each frame the
-- game hands the sticks to the frames that take them as four events, the two raw sticks (Left, Right) and then
-- the two it acts on (Movement, Camera); a frame of ours that sees them all and passes them on shows a second
-- one, which keeps what it gets, once Movement has gone by, so that it keeps Camera alone; walking goes on. It
-- stays so after the ring has gone until the stick is let go (a moment at most), so the camera doesn't swing.
-- (The idea is ConsolePort's, as SimpleController measured it; the code is our own.)
-- Start held: the secure code has no clock, so a hold is counted in the state driver manager's ticks, its pace
-- set to a twentieth of a second while Start is down (and put back after, as for the ring): six ticks, about a
-- third of a second, and the menu wheel comes up; let go before, and Start's own button opens the bags.
-- Cost: nothing until a wheel is up; then a look a frame at what is picked.
local _, ns = ...

local Wheel = {}
ns.ControllerWheel = Wheel

local HEAD, AIM = "KuroKitWheel", "KuroKitWheelAim"
local CLOSE = "CLICK " .. HEAD .. ":close"
local WHEELS, SLICES = 4, 8
local MENU = WHEELS + 1                 -- the menu wheel's number
local START = HEAD .. "Start"           -- the secure button Start is bound to: a tap opens the bags
local HOLD, HOLD_PACE = 6, 0.05         -- Start held this many ticks of the manager, at this pace: the menu wheel
local TAP = "/run ToggleAllBags()"      -- (what a tap of Start does: the bags, as the game's key for them)
-- The menu wheel as it starts: the first slice up, then clockwise.
local MENU_START = { { kind = "menu", key = "character" }, { kind = "menu", key = "collections" },
    { kind = "action", key = "inspect" }, { kind = "menu", key = "spellbook" }, { kind = "menu", key = "gamemenu" },
    { kind = "menu", key = "social" }, { kind = "menu", key = "map" }, { kind = "menu", key = "talents" } }
local MACRO = "KK Wheel "
local MACRO_ICONS = { "INV_Misc_Gear_01", "INV_Misc_Gear_02", "INV_Misc_Gear_03", "INV_Misc_Gear_04" }
local MODS = { "", "SHIFT-", "CTRL-", "CTRL-SHIFT-" }   -- (a trigger may still be held: the wheel's own layer)
-- The keys that close the wheel without a cast: the shoulders, which a hand on the stick can still press, and B.
local CANCEL = { "PADLSHOULDER", "PADRSHOULDER", "PAD2" }
-- The keys that aim, by direction: up, right, down, left.
local KEYS = { { "PADRSTICKUP", "PADDUP" }, { "PADRSTICKRIGHT", "PADDRIGHT" }, { "PADRSTICKDOWN", "PADDDOWN" },
    { "PADRSTICKLEFT", "PADDLEFT" } }
-- The slices, as they are named: the first one up, then clockwise.
local WAYS = { "up", "up right", "right", "down right", "down", "down left", "left", "up left" }
-- The look: the game's own radial flyout's (Blizzard_GamepadActionBars/FlyoutRadial.lua, its round style), by
-- the same art and measures, a little larger.
local RADIUS, ICON, SCALE = 60, 36, 1.4   -- from the middle to a slice's, a slice's icon, the ring's scale
local ARROW = 38                          -- from the middle to the arrow that points at the picked slice
local LOOK = { base = "gamepad-flyout-circular-base", backdrop = "gamepad-flyout-circular-slot-backdrop",
    normal = "gamepad-flyout-circular-slot-normal", mask = "gamepad-flyout-circular-slot-mask",
    picked = "gamepad-flyout-circular-slot-over-border", indicator = "gamepad-flyout-selection-indicator",
    arrow = "gamepad-largecursor" }
-- The menu wheel's look: the game's gamepad menu radial's, at its own size (the ring's scale undone).
local MENU_LOOK = { base = "gamepad-radial-menu-wheelbg", picked = "gamepad-radial-menu-selected",
    distance = 150, icon = 38 }
-- The game's settings while the ring is up (what they were is kept, and put back as it goes; an earlier
-- version's camera speeds, kept then, are put back too).
local CVARS = { GamePadStickAxisButtons = "1" }
local AFTER = 0.6   -- seconds at most that the camera stick stays caught after the ring has gone

local header                 -- the secure button a wheel's press goes to
local ring                   -- the wheel on the screen
local strip                  -- under it while it is being filled: the four wheels' tabs
local looks = {}             -- the two looks: [1] the flyout's (wheels 1-4), [2] the menu radial's
local slices, names = {}, {} -- per slice: its button (the flyout's), its action's name
local editing = false        -- shown to be filled (no stick, no bindings)
local shownPick, shownPlacing    -- what the look says now
local changed                -- Modules/Controller.lua's "a wheel came up or went"
local passer, catcher        -- the frames that see the sticks, and that catch the camera's part

---------------------------------------------------------------------------
-- What is on the wheels
---------------------------------------------------------------------------
local function Entries()
    local module = ns:GetModule("Controller")
    local db = module and module.db
    if not db then return {} end
    local _, class = UnitClass("player")
    class = class or "ANY"
    db.wheels = db.wheels or {}
    db.wheels[class] = db.wheels[class] or {}
    local set = db.wheels[class]
    for n = 1, WHEELS do set[n] = set[n] or {} end
    -- (the menu wheel is every character's: kept beside the classes' wheels, not in them)
    if not db.menuWheel then
        db.menuWheel = {}
        for i, entry in ipairs(MENU_START) do db.menuWheel[i] = { kind = entry.kind, key = entry.key } end
    end
    local all = {}
    for n = 1, WHEELS do all[n] = set[n] end
    all[MENU] = db.menuWheel
    return all
end

-- A wheel as it is named.
local function Named(n) return n == MENU and "the menu wheel" or ("wheel " .. n) end

local function Describe(entry)
    if ns.ControllerPad then return ns.ControllerPad.Describe(entry) end
    return nil, ""
end

-- What a slice's secure button is given: its type, and the one attribute more it needs (name, value).
local function Told(entry)
    if not entry then return nil end
    if entry.kind == "spell" then
        -- (by its name where the game tells it: the rank you know now, not the one that was dropped here)
        local name = C_Spell.GetSpellName(entry.id)
        return "spell", "spell", type(name) == "string" and name or entry.id
    end
    if ns.ControllerPad then return ns.ControllerPad.Secure(entry) end
end

---------------------------------------------------------------------------
-- The secure part
---------------------------------------------------------------------------
-- (self: the header) The slice nearest a direction (x to the right, y up) is the pick.
local POINT = ([[
    local x, y = ...
    local best, most
    for slice = 1, SLICES do
        local turn = (slice - 1) * 6.2831853 / SLICES
        local along = x * math.sin(turn) + y * math.cos(turn)
        if not most or along > most then best, most = slice, along end
    end
    if best ~= self:GetAttribute("pick") then self:SetAttribute("pick", best) end
]]):gsub("SLICES", SLICES)

-- (self: the header) The right stick's own direction, where it is pushed out far enough to mean one.
local AIMING = [[
    local state = GetGamePadState()
    local stick = state and state.sticks and state.sticks[2]
    local x, y = stick and stick.x, stick and stick.y
    if x and y and x * x + y * y >= 0.09 then self:RunAttribute("point", x, y) end
]]

-- (self: the header) The wheel goes: its keys given back, the manager's pace as it was.
local SHUT = [[
    self:ClearBindings()
    self:GetFrameRef("ring"):Hide()
    local pace, driver = self:GetAttribute("pace"), self:GetFrameRef("driver")
    if pace then
        self:SetAttribute("pace", nil)
        if driver then driver:SetAttribute("updatetime", pace) end
    end
]]

-- (the lines that bind the aim buttons and B, in every layer: a trigger may still be held)
local function Binds()
    local lines = {}
    for _, mod in ipairs(MODS) do
        for way, keys in ipairs(KEYS) do
            for _, key in ipairs(keys) do
                lines[#lines + 1] = ('self:SetBinding(true, %q, "CLICK %s%d:LeftButton")'):format(mod .. key, AIM, way)
            end
        end
        for _, key in ipairs(CANCEL) do
            lines[#lines + 1] = ("self:SetBinding(true, %q, %q)"):format(mod .. key, CLOSE)
        end
    end
    return table.concat(lines, "\n")
end

-- (self: the header) A wheel comes up (its number given): its slices picked from now on, the stick read on every
-- frame (the manager's pace, and the sampler set off).
local OPEN = ([[
    local wheel = ...
    self:SetAttribute("wheel", wheel)
    self:SetAttribute("pick", nil)
    for way = 1, 4 do self:SetAttribute("held" .. way, nil) end
    self:GetFrameRef("ring"):Show()
    BINDS
    local driver = self:GetFrameRef("driver")
    if driver then
        if not self:GetAttribute("pace") then
            self:SetAttribute("pace", driver:GetAttribute("updatetime") or 0.2)
        end
        driver:SetAttribute("updatetime", 0)
    end
    self:GetFrameRef("sampler"):SetAttribute("state-tick", nil)
]]):gsub("BINDS", function() return Binds() end)

-- A wheel's press (the header's click; its "mouse button" is the wheel's number, or "close"). A key gives a
-- press and a release, of which the press counts; a macro's /click gives one of the two, and that one counts.
-- The wheel that is up closes (its own button again), or makes way for the one asked for.
local PRESS = ([[
    if button == "close" then
        if down then self:RunAttribute("shut") end
        return
    end
    if down then
        self:SetAttribute("pressed", 1)
    elseif self:GetAttribute("pressed") then
        self:SetAttribute("pressed", nil)
        return
    end
    local wheel = tonumber(button) or 1
    if wheel < 1 or wheel > WHEELS then return end
    if self:GetFrameRef("ring"):IsShown() then
        local same = self:GetAttribute("wheel") == wheel
        self:RunAttribute("shut")
        if same then return end
    end
    self:SetAttribute("holding", nil)
    self:RunAttribute("open", wheel)
]]):gsub("WHEELS", MENU)

-- Before Start's button acts (self: that button, owner: the header). The press: the wheel that is up closes,
-- or the count of a hold begins (the manager ticking at its hold pace); never an action of its own. The
-- release: a tap (the menu wheel didn't come up) goes through, and the button opens the bags.
local STARTING = ([[
    if down then
        if owner:GetFrameRef("ring"):IsShown() then
            owner:RunAttribute("shut")
            owner:SetAttribute("holding", nil)
            return false
        end
        owner:SetAttribute("holding", 0)
        local driver = owner:GetFrameRef("driver")
        if driver then
            if not owner:GetAttribute("pace") then
                owner:SetAttribute("pace", driver:GetAttribute("updatetime") or 0.2)
            end
            driver:SetAttribute("updatetime", PACE)
        end
        owner:GetFrameRef("sampler"):SetAttribute("state-tick", nil)
        return false
    end
    if owner:GetAttribute("holding") == nil then return false end
    owner:SetAttribute("holding", nil)
]]):gsub("PACE", HOLD_PACE)

-- Before one of the four direction buttons acts (self: that button, owner: the header). A press: its key is
-- held, and the pick is where the held keys point (the D-pad's way) unless the stick says so itself. A release:
-- with keys still held nothing more; with the last one let go the pick is used: put on the slice, with
-- something in hand, else the button becomes that slice's action and its click goes through.
local TURN = [[
    local way = self:GetAttribute("way")
    if not owner:GetFrameRef("ring"):IsShown() then
        owner:SetAttribute("held" .. way, nil)
        return false
    end
    if down then
        owner:SetAttribute("held" .. way, 1)
        local x = (owner:GetAttribute("held2") and 1 or 0) - (owner:GetAttribute("held4") and 1 or 0)
        local y = (owner:GetAttribute("held1") and 1 or 0) - (owner:GetAttribute("held3") and 1 or 0)
        if x ~= 0 or y ~= 0 then owner:RunAttribute("point", x, y) end
        owner:RunAttribute("aim")
        return false
    end
    -- (a key that was down before the wheel came up: its release is nothing of the wheel's)
    if not owner:GetAttribute("held" .. way) then return false end
    owner:SetAttribute("held" .. way, nil)
    owner:RunAttribute("aim")
    for other = 1, 4 do
        if owner:GetAttribute("held" .. other) then return false end
    end
    local wheel, pick = owner:GetAttribute("wheel"), owner:GetAttribute("pick")
    if not (wheel and pick) then return false end
    if owner:GetAttribute("placing") then
        owner:RunAttribute("shut")
        owner:CallMethod("Store", wheel, pick)
        return false
    end
    local slice = wheel .. "-" .. pick
    local kind = owner:GetAttribute("type" .. slice)
    if not kind then return false end
    self:SetAttribute("type", kind)
    self:SetAttribute("spell", nil)
    self:SetAttribute("item", nil)
    self:SetAttribute("macro", nil)
    self:SetAttribute("macrotext", nil)
    self:SetAttribute("unit", nil)
    self:SetAttribute(owner:GetAttribute("field" .. slice), owner:GetAttribute("value" .. slice))
    owner:RunAttribute("shut")
]]

-- The sampler's state came round again (a tick of the manager): the stick is read, and the state cleared so
-- that the next tick sets it anew. Start held: one more tick of the hold, and at the last the menu wheel. The
-- ring gone some other way than by its own closing (or Start let go): the manager's pace back, and the state
-- left as it is, which makes this the last tick.
local TICK = ([[
    if newstate ~= "tick" then return end
    local head = self:GetFrameRef("head")
    local holding = head:GetAttribute("holding")
    if holding then
        if holding + 1 >= HOLD then
            head:SetAttribute("holding", nil)
            head:RunAttribute("open", MENU)
        else
            head:SetAttribute("holding", holding + 1)
        end
        self:SetAttribute("state-tick", nil)
        return
    end
    if not head:GetFrameRef("ring"):IsShown() then
        local pace, driver = head:GetAttribute("pace"), head:GetFrameRef("driver")
        if pace then
            head:SetAttribute("pace", nil)
            if driver then driver:SetAttribute("updatetime", pace) end
        end
        return
    end
    head:RunAttribute("aim")
    self:SetAttribute("state-tick", nil)
]]):gsub("HOLD", HOLD):gsub("MENU", MENU)

-- The slices' actions, told to the header (out of a fight).
local function Arm()
    if not header or InCombatLockdown() then return end
    local set = Entries()
    for n = 1, MENU do
        for s = 1, SLICES do
            local kind, field, value = Told(set[n] and set[n][s])
            header:SetAttribute("type" .. n .. "-" .. s, kind)
            header:SetAttribute("field" .. n .. "-" .. s, kind and field or nil)
            header:SetAttribute("value" .. n .. "-" .. s, kind and value or nil)
        end
    end
end

-- Something a wheel can hold is in hand: a pick puts it on that slice (out of a fight; never changed in one).
local function Placing()
    if not header or InCombatLockdown() then return end
    local kind = GetCursorInfo()
    if issecretvalue and issecretvalue(kind) then kind = nil end
    header:SetAttribute("placing", (kind == "spell" or kind == "item" or kind == "macro") and 1 or nil)
end

---------------------------------------------------------------------------
-- The look, and the mouse
---------------------------------------------------------------------------
local function Shown() return ring ~= nil and ring:IsShown() end

-- The look of the wheel that is up: the menu wheel's, or the flyout's.
local function Look()
    return looks[header:GetAttribute("wheel") == MENU and 2 or 1]
end

local function Paint()
    if not Shown() then return end
    local look = Look()
    for _, other in ipairs(looks) do other:SetShown(other == look) end
    local set = Entries()[header:GetAttribute("wheel") or 1] or {}
    for s = 1, SLICES do
        local icon, name, picture = Describe(set[s])
        local slice = look.slices[s]
        -- (the menu wheel: the game's own picture for a window or an emote, where it has one)
        if look.radial and type(picture) == "string" then
            slice.icon:SetAtlas(picture)
        else
            slice.icon:SetTexture(look.radial and picture or icon)
            slice.icon:SetTexCoord(0, 1, 0, 1)
        end
        slice.icon:SetAlpha(set[s] and 1 or 0.3)
        if slice.label then slice.label:SetText(name or "") end
        names[s] = name
    end
    -- (being filled, never in a fight: the tabs under the look that is up)
    if editing and not InCombatLockdown() then
        strip:ClearAllPoints()
        strip:SetPoint("TOP", look.hint, "BOTTOM", 0, -6)
    end
    shownPick = false   -- (said anew)
end

-- What is picked, as the header has it: that slice lit and pointed at, its name under the ring.
local function Mark()
    local pick = header:GetAttribute("pick")
    local placing = header:GetAttribute("placing") and true or false
    if pick == shownPick and placing == shownPlacing then return end
    shownPick, shownPlacing = pick, placing
    -- (as the game's: the picked slice lit, a light turned toward it and an arrow pointing at it; each made in
    -- its place beforehand, so that nothing is moved here, in a fight too)
    local look = Look()
    for s = 1, SLICES do
        look.slices[s].glow:SetShown(s == pick)
        if look.arrows then look.arrows[s]:SetShown(s == pick) end
    end
    if look.indicator then
        look.indicator:SetShown(pick ~= nil)
        if pick then look.indicator:SetRotation(math.pi - (pick - 1) * 2 * math.pi / SLICES) end
    end
    local name = pick and names[pick]
    local wheel = header:GetAttribute("wheel") or 1
    look.caption:SetText(pick and (name ~= "" and name or "Empty")
        or (wheel == MENU and (FRAME_LABEL_MAIN_MENU or "Main Menu") or ("Wheel " .. wheel)))
    look.hint:SetText(placing and "pick its slice"
        or editing and "drop spells here, click one to choose\nright click empties"
        or ((GetBindingText("PADLSHOULDER", 1) or "LB") .. " " .. (GetBindingText("PADRSHOULDER", 1) or "RB")
            .. " " .. (GetBindingText("PAD2", 1) or "B") .. " cancel"))
end

-- The game's settings of ours while the ring is up, and as they were when it goes.
local function Settings(on)
    local module = ns:GetModule("Controller")
    local db = module and module.db
    if not db then return end
    if on then
        db.wheelCvars = db.wheelCvars or {}
        for name, value in pairs(CVARS) do
            local now = GetCVar(name)
            if now ~= nil and now ~= value then
                if db.wheelCvars[name] == nil then db.wheelCvars[name] = now end
                pcall(SetCVar, name, value)
            end
        end
    elseif db.wheelCvars then
        for name, value in pairs(db.wheelCvars) do pcall(SetCVar, name, value) end
        db.wheelCvars = nil
    end
end

-- The right stick pushed out, as the game reads it now.
local function RightPushed()
    if not (C_GamePad and C_GamePad.GetDeviceMappedState) then return false end
    local ok, state = pcall(C_GamePad.GetDeviceMappedState)
    local stick = ok and type(state) == "table" and type(state.sticks) == "table" and state.sticks[2]
    local len = type(stick) == "table" and stick.len
    return type(len) == "number" and not (issecretvalue and issecretvalue(len)) and len > 0.2 or false
end

-- The camera stick caught (see the notes at the top). Plain frames: shown and hidden in a fight too; what they
-- take and pass on is set once, as they are made (out of a fight).
local function Catchers()
    passer = CreateFrame("Frame", HEAD .. "Pass", UIParent)
    passer:SetFrameStrata("BACKGROUND")
    catcher = CreateFrame("Frame", HEAD .. "Catch", UIParent)
    catcher:SetFrameStrata("TOOLTIP")
    if passer.EnableGamePadStick then
        passer:SetPropagateKeyboardInput(true)
        passer:EnableGamePadStick(true)
        catcher:SetPropagateKeyboardInput(false)
        catcher:EnableGamePadStick(true)
        catcher:SetScript("OnGamePadStick", function() end)
    end
    passer:Hide()
    catcher:Hide()
    local walked, waiting = false, false   -- this frame: the left stick's event came; Camera is next but one
    passer:SetScript("OnGamePadStick", function(_, stick, x, y)
        if stick == "Left" then
            walked = true
        elseif stick == "Right" then
            if (x ~= 0 or y ~= 0) and not catcher:IsShown() then
                -- (Movement comes next where the left stick is pushed too: Camera after it)
                if walked then waiting = true else catcher:Show() end
            end
        elseif stick == "Movement" and waiting then
            waiting = false
            catcher:Show()
        end
    end)
    passer:SetScript("OnUpdate", function(self, elapsed)
        walked, waiting = false, false
        catcher:Hide()
        if ring:IsShown() then return end
        self.after = (self.after or 0) + elapsed
        if self.after >= AFTER or not RightPushed() then self:Hide() end
    end)
end

-- Our side of closing (out of a fight): the Done button, a wheel shown to be filled.
local function Close()
    if not Shown() or InCombatLockdown() then return end
    ClearOverrideBindings(header)
    ring:Hide()
end

local MENU_MACRO = "KK Menu"   -- (the menu wheel's macro)
function Wheel.IsMacro(name)
    return type(name) == "string" and (name:find("^" .. MACRO .. "%d$") ~= nil or name == MENU_MACRO)
end

-- What is in hand goes on a slice.
local function Store(n, s)
    if InCombatLockdown() then return end
    local kind, a, _, spellID = GetCursorInfo()
    local entry
    if kind == "spell" and spellID then
        entry = { kind = "spell", id = spellID }
    elseif kind == "item" and a then
        entry = { kind = "item", id = a }
    elseif kind == "macro" and a then
        local name = GetMacroInfo(a)
        entry = name and { kind = "macro", name = name }
    end
    if not entry then return ns:Print("Controller: a wheel takes a spell, an item or a macro") end
    if entry.kind == "macro" and Wheel.IsMacro(entry.name) then
        return ns:Print("Controller: a wheel's own macro brings a wheel up: it goes on the bar, not on a wheel")
    end
    ClearCursor()
    Wheel.Set(n, s, entry)
    local _, name = Describe(entry)
    ns:Print(("Controller: %s, %s: %s"):format(Named(n), WAYS[s], tostring(name)))
end

-- A slice clicked or dropped on with the mouse (with nothing in hand: the list of actions); dragged off.
local function Clicked(s, button, owner)
    if InCombatLockdown() then return ns:Print("Controller: a wheel is filled out of a fight") end
    local n = header:GetAttribute("wheel") or 1
    if button == "RightButton" then return Wheel.Set(n, s, nil) end
    if GetCursorInfo() then return Store(n, s) end
    if ns.ControllerPad and owner then
        ns.ControllerPad.Choose(owner, ("%s, %s"):format(Named(n), WAYS[s]), function(entry)
            Wheel.Set(n, s, entry)
        end, "wheel")
    end
end

local function Lift(s)
    if InCombatLockdown() then return end
    local n = header:GetAttribute("wheel") or 1
    local entry = (Entries()[n] or {})[s]
    if not entry then return end
    if entry.kind == "spell" then
        C_Spell.PickupSpell(entry.id)
    elseif entry.kind == "item" then
        C_Item.PickupItem(entry.id)
    elseif entry.kind == "macro" then
        PickupMacro(entry.name)
    else
        return   -- (a window, an emote, an action: nothing to hold; right click empties it)
    end
    Wheel.Set(n, s, nil)
end

local function Build()
    if header then return end
    header = CreateFrame("Button", HEAD, UIParent, "SecureHandlerClickTemplate")
    header:RegisterForClicks("AnyDown", "AnyUp")
    header:SetAttribute("_onclick", PRESS)
    header:SetAttribute("point", POINT)
    header:SetAttribute("aim", AIMING)
    header:SetAttribute("shut", SHUT)
    header:SetAttribute("open", OPEN)
    -- (called by the secure code, out of a fight: what is in hand goes on the picked slice)
    header.Store = function(_, n, s) ns.safecall(Store, n, s) end
    ring = CreateFrame("Frame", HEAD .. "Ring", UIParent, "SecureFrameTemplate")
    ring:SetSize(2 * RADIUS + 2 * ICON, 2 * RADIUS + 2 * ICON)
    ring:SetScale(SCALE)
    ring:SetPoint("CENTER", UIParent, "CENTER", 0, -20 / SCALE)
    ring:SetFrameStrata("DIALOG")
    ring:Hide()
    header:SetFrameRef("ring", ring)
    if SecureStateDriverManager then header:SetFrameRef("driver", SecureStateDriverManager) end
    local sampler = CreateFrame("Frame", HEAD .. "Sampler", UIParent, "SecureHandlerStateTemplate")
    sampler:SetFrameRef("head", header)
    sampler:SetAttribute("_onstate-tick", TICK)
    RegisterStateDriver(sampler, "tick", "tick")
    header:SetFrameRef("sampler", sampler)
    for way = 1, #KEYS do
        local aim = CreateFrame("Button", AIM .. way, UIParent, "SecureActionButtonTemplate")
        aim:RegisterForClicks("AnyDown", "AnyUp")
        aim:SetAttribute("useOnKeyDown", false)
        aim:SetAttribute("way", way)
        header:WrapScript(aim, "OnClick", TURN)
    end

    -- Start's button: a tap opens the bags; held, the menu wheel comes up (STARTING, TICK)
    local start = CreateFrame("Button", START, UIParent, "SecureActionButtonTemplate")
    start:RegisterForClicks("AnyDown", "AnyUp")
    start:SetAttribute("useOnKeyDown", false)
    start:SetAttribute("type", "macro")
    start:SetAttribute("macrotext", TAP)
    header:WrapScript(start, "OnClick", STARTING)

    -- (the two looks: plain frames in the ring, one shown at a time)
    local function Slice(look, s, size)
        local slice = CreateFrame("Button", nil, look)
        slice:SetSize(size, size)
        slice:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        slice:RegisterForDrag("LeftButton")
        slice:SetScript("OnClick", function(self, button) ns.safecall(Clicked, s, button, self) end)
        slice:SetScript("OnReceiveDrag", function(self) ns.safecall(Clicked, s, "LeftButton", self) end)
        slice:SetScript("OnDragStart", function() ns.safecall(Lift, s) end)
        slice:SetScript("OnEnter", function(self)
            if (names[s] or "") == "" then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(names[s])
            GameTooltip:Show()
        end)
        slice:SetScript("OnLeave", function() GameTooltip:Hide() end)
        return slice
    end
    local function Words(look, under, width)
        look.caption = look:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        look.caption:SetPoint("TOP", under, "BOTTOM", 0, 2)
        look.caption:SetWidth(width)
        look.hint = look:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
        look.hint:SetPoint("TOP", look.caption, "BOTTOM", 0, -3)
        look.hint:SetWidth(width)
    end

    -- The flyout's: its round base, a backdrop under each slot, the light turned toward the pick, an arrow
    local flyout = CreateFrame("Frame", nil, ring)
    flyout:SetAllPoints(ring)
    flyout.slices, flyout.arrows = slices, {}
    local back = flyout:CreateTexture(nil, "BACKGROUND", nil, 0)
    back:SetPoint("CENTER")
    back:SetAtlas(LOOK.base, true)
    flyout.indicator = flyout:CreateTexture(nil, "BACKGROUND", nil, 2)
    flyout.indicator:SetPoint("CENTER")
    flyout.indicator:SetAtlas(LOOK.indicator, true)
    flyout.indicator:Hide()
    Words(flyout, ring, 2 * RADIUS + 2 * ICON)
    for s = 1, SLICES do
        local turn = (s - 1) * 2 * math.pi / SLICES
        local x, y = math.floor(RADIUS * math.sin(turn) + 0.5), math.floor(RADIUS * math.cos(turn) + 0.5)
        local backdrop = flyout:CreateTexture(nil, "BACKGROUND", nil, 1)
        backdrop:SetPoint("CENTER", flyout, "CENTER", x, y)
        backdrop:SetAtlas(LOOK.backdrop, true)
        local slice = Slice(flyout, s, ICON)
        slice:SetPoint("CENTER", flyout, "CENTER", x, y)
        local normal = slice:CreateTexture(nil, "BACKGROUND")
        normal:SetPoint("CENTER")
        normal:SetAtlas(LOOK.normal, true)
        slice.icon = slice:CreateTexture(nil, "BORDER")
        slice.icon:SetPoint("CENTER")
        slice.icon:SetSize(ICON, ICON)
        local mask = slice:CreateMaskTexture()
        mask:SetPoint("CENTER")
        mask:SetAtlas(LOOK.mask, true)
        slice.icon:AddMaskTexture(mask)
        slice.glow = slice:CreateTexture(nil, "ARTWORK")
        slice.glow:SetPoint("CENTER")
        slice.glow:SetAtlas(LOOK.picked, true)
        slice.glow:Hide()
        slices[s] = slice
        local arrow = flyout:CreateTexture(nil, "OVERLAY")
        arrow:SetSize(21, 35)
        arrow:SetPoint("CENTER", flyout, "CENTER", ARROW * math.sin(turn), ARROW * math.cos(turn))
        arrow:SetAtlas(LOOK.arrow)
        arrow:SetRotation(math.pi / 2 - turn)
        arrow:Hide()
        flyout.arrows[s] = arrow
    end

    -- The menu radial's: its wheel, the picked segment lit (one light a segment, turned to it), each window's
    -- picture with its name under it, the game's "Main Menu" over it
    local radial = CreateFrame("Frame", nil, ring)
    radial:SetScale(1 / SCALE)
    radial:SetPoint("CENTER", ring, "CENTER")
    radial:SetSize(2 * MENU_LOOK.distance + 100, 2 * MENU_LOOK.distance + 100)
    radial.slices, radial.radial = {}, true
    local wheelBack = radial:CreateTexture(nil, "BACKGROUND", nil, 0)
    wheelBack:SetPoint("CENTER")
    wheelBack:SetAtlas(MENU_LOOK.base, true)
    local title = radial:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("BOTTOM", radial, "TOP", 0, 4)
    title:SetTextColor(1, 1, 1)
    title:SetText(FRAME_LABEL_MAIN_MENU or "Main Menu")
    Words(radial, radial, 2 * MENU_LOOK.distance)
    for s = 1, SLICES do
        local turn = (s - 1) * 2 * math.pi / SLICES
        local x = math.floor(MENU_LOOK.distance * math.sin(turn) + 0.5)
        local y = math.floor(MENU_LOOK.distance * math.cos(turn) + 0.5)
        local slice = Slice(radial, s, 60)
        slice:SetPoint("CENTER", radial, "CENTER", x, y)
        slice.glow = radial:CreateTexture(nil, "BACKGROUND", nil, 1)
        slice.glow:SetPoint("CENTER", radial, "CENTER", x, y)
        slice.glow:SetAtlas(MENU_LOOK.picked, true)
        slice.glow:SetRotation(math.pi - turn)
        slice.glow:Hide()
        slice.icon = slice:CreateTexture(nil, "OVERLAY")
        slice.icon:SetPoint("CENTER")
        slice.icon:SetSize(MENU_LOOK.icon, MENU_LOOK.icon)
        slice.label = slice:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        slice.label:SetPoint("CENTER", slice, "CENTER", 0, -35)
        slice.label:SetSize(80, 40)
        slice.label:SetWordWrap(true)
        radial.slices[s] = slice
    end
    radial:Hide()
    looks[1], looks[2] = flyout, radial
    -- (while it is being filled: the five wheels to switch between, and Done)
    strip = CreateFrame("Frame", nil, ring)
    strip:SetSize(WHEELS * 30 + 60 + 70, 22)
    strip:SetPoint("TOP", flyout.hint, "BOTTOM", 0, -6)
    for n = 1, MENU do
        local tab = CreateFrame("Button", nil, strip, "UIPanelButtonTemplate")
        tab:SetSize(n == MENU and 56 or 28, 22)
        tab:SetPoint("LEFT", strip, "LEFT", (n - 1) * 30, 0)
        tab:SetText(n == MENU and "Menu" or n)
        tab:SetScript("OnClick", function() ns.safecall(Wheel.Edit, n) end)
    end
    local done = CreateFrame("Button", nil, strip, "UIPanelButtonTemplate")
    done:SetSize(64, 22)
    done:SetPoint("RIGHT", strip, "RIGHT", 0, 0)
    done:SetText("Done")
    done:SetScript("OnClick", function() ns.safecall(Close) end)

    local look = CreateFrame("Frame", nil, ring)
    look:SetScript("OnUpdate", function() ns.safecall(Mark) end)
    Catchers()
    ring:HookScript("OnShow", function()
        if not editing then
            ns.safecall(Settings, true)
            passer.after = 0
            passer:Show()
        end
        strip:SetShown(editing)
        ns.safecall(Paint)
        if changed then ns.safecall(changed) end
    end)
    ring:HookScript("OnHide", function()
        editing = false
        passer.after = 0   -- (it stays until the stick is let go)
        ns.safecall(Settings, false)
        if changed then ns.safecall(changed) end
    end)
    ns:On("CURSOR_CHANGED", function() ns.safecall(Placing) end)
    ns:On("PLAYER_REGEN_ENABLED", function() ns.safecall(Placing) end)
    -- (a fight starts, attributes still ours to set in this moment: a pick is a cast again, and a wheel shown
    -- to be filled goes)
    ns:On("PLAYER_REGEN_DISABLED", function()
        if InCombatLockdown() then return end
        header:SetAttribute("placing", nil)
        if editing then ns.safecall(Close) end
    end)
end

---------------------------------------------------------------------------
-- For Modules/Controller.lua
---------------------------------------------------------------------------
-- (out of a fight) on: the controller's bindings are ours.
function Wheel.Apply(on)
    if InCombatLockdown() then return end
    if not on then return Close() end
    Build()
    Arm()
    Placing()
end

function Wheel.IsOpen() return Shown() end
Wheel.Entries, Wheel.Slices = Entries, slices   -- (for tools/tests/controller_test.py)
function Wheel.Setup(fn) changed = fn end

-- A slice gets an action (nil: none).
function Wheel.Set(n, s, entry)
    local set = Entries()[n]
    if not set then return end
    set[s] = entry
    Paint()
    ns:OutOfCombat(Arm)
end

-- A wheel's macro, made where it isn't there yet (-> whether it was made now).
function Wheel.Macro(n)
    local name = n == MENU and MENU_MACRO or MACRO .. n
    if InCombatLockdown() or not (CreateMacro and GetMacroIndexByName) then return false end
    if (GetMacroIndexByName(name) or 0) ~= 0 then return false end
    return (pcall(CreateMacro, name, MACRO_ICONS[n] or "INV_Misc_Gear_01", "/click " .. HEAD .. " " .. n)) and true
        or false
end

-- A wheel on the screen, to be filled with the mouse.
function Wheel.Edit(n)
    if InCombatLockdown() then return ns:Print("Controller: a wheel is filled out of a fight") end
    Build()
    Arm()
    local made = Wheel.Macro(n)
    editing = true
    header:SetAttribute("wheel", n)
    header:SetAttribute("pick", nil)
    if ring:IsShown() then
        strip:Show()
        Paint()
    else
        ring:Show()
    end
    local macro = n == MENU and MENU_MACRO or MACRO .. n
    ns:Print(("Controller: %s. Drop spells, items and macros on its slices, or click one to choose a window, an "
        .. "emote or another action (right click empties one). Its button: %s, or its macro %s%s on a spot of the "
        .. "controller's bar"):format(Named(n),
        n == MENU and "Start held" or ("/kk controller set <button> wheel" .. n),
        macro, made and " (made just now, in your macros)" or ""))
end

-- /kk controller wheel: what the wheels hold; /kk controller wheel 2: that wheel, to fill (again: done).
function Wheel.Slash(word)
    local n = word == "menu" and MENU or tonumber(word)
    if n and n >= 1 and n <= MENU and n == math.floor(n) then
        if editing and Shown() and header:GetAttribute("wheel") == n then return Close() end
        return Wheel.Edit(n)
    end
    ns:Print("Controller: the macro wheels (a wheel's button brings it up, the right stick or the D-pad picks, "
        .. "letting go casts; B closes)")
    local set = Entries()
    for w = 1, MENU do
        local parts = {}
        for s = 1, SLICES do
            local entry = set[w] and set[w][s]
            if entry then
                local _, name = Describe(entry)
                parts[#parts + 1] = WAYS[s] .. " = " .. tostring(name)
            end
        end
        ns:Print(("  %s: %s"):format(Named(w), #parts > 0 and table.concat(parts, ", ") or "empty"))
    end
    ns:Print("  /kk controller wheel <1-4 | menu> shows a wheel to fill with the mouse. A wheel's button: /kk "
        .. "controller set <button> wheel1 (to wheel4, menuwheel), or its macro (KK Wheel 1 to 4, KK Menu) on a spot "
        .. "of the controller's bar; the menu wheel's is Start held")
end

-- The game left with the ring up: its settings as they were.
ns:On("PLAYER_LOGIN", function() ns.safecall(Settings, false) end)
