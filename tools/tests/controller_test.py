"""Runs KuroKit's Controller module against a pretend game with a keyboard bound as the author's is (1-= the main
bar, Shift the bottom left bar, Ctrl the bottom right one, Ctrl+Space a button of the right bar): the plan for
both layouts (the shape of the game's own gamepad bars: the D-pad places 1-4, X Y B A 5-8, each bound to the
secure button of ours that presses its slot of the game's gamepad bars), the override bindings set, the triggers'
settings taken and given back, the controller's own bar (Modules/ControllerBar.lua) up and the keyboard's bars
out of sight while the controller is in hand, and the context button (interact in reach, sit by a campfire, jump;
a jump as a fight starts, with the reach shortened for it). Then the macro pad (Modules/ControllerPad.lua): its
grid's secure snippets run as the game would run them, the walk of the mark, A and B, what a slot can be, a fight
starting and ending with the grid up, and the grid closing by itself. Last, in a game anew: the controller's bar
filled with the mouse, arranged, in Edit Mode and in a fight, and the two macros; filled with the controller
alone (Y takes, a button puts down); and the macro wheels (Modules/ControllerWheel.lua): their secure snippets run
as the game would run them, the stick and the D-pad picking, a cast, a pick that puts what is in hand on a slice,
and a wheel filled with the mouse."""
import sys

import lupa

src = open(sys.argv[1], encoding="utf-8").read()
pad_src = open(sys.argv[2], encoding="utf-8").read()
nav_src = open(sys.argv[3], encoding="utf-8").read()
bar_src = open(sys.argv[4], encoding="utf-8").read()
wheel_src = open(sys.argv[5], encoding="utf-8").read()
lua = lupa.LuaRuntime(unpack_returned_tuples=True)
make = lua.execute(r"""return function(src, padSrc, navSrc, barSrc, wheelSrc)
local binds, cvars, events, modes, buttons, typed = {}, {}, {}, {}, {}, {}
local pad, padInterface, combat = false, false, false
local soft, softNear, auras, shift, ctrl = false, false, {}, false, false
local device = { name = "DualSense", vendorID = 0x054C, productID = 0x0CE6, rawButtonCount = 16, rawAxisCount = 6 }
local keys = {}
local row = { "1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "-", "=" }
for i, key in ipairs(row) do
    keys[key] = "ACTIONBUTTON" .. i
    keys["SHIFT-" .. key] = "MULTIACTIONBAR1BUTTON" .. i
    keys["CTRL-" .. key] = "MULTIACTIONBAR2BUTTON" .. i
end
keys["SHIFT-SPACE"], keys["SHIFT-PAD1"] = "JUMP", "INTERACTTARGET"
keys["CTRL-SPACE"], keys["SPACE"] = "MULTIACTIONBAR3BUTTON12", "JUMP"

-- (what a frame has only where it is a list of the game's: not made up for every frame)
local LISTS = { ScrollToElementDataIndex = true, FindElementDataIndex = true, FindElementData = true, FindFrame = true,
    GetElementData = true, GetVerticalScroll = true, GetVerticalScrollRange = true, SetVerticalScroll = true }
local function Region()
    local f = { shown = true }
    setmetatable(f, { __index = function(_, k)
        if type(k) == "string" and k:match("^[A-Z]") and not LISTS[k] then return function() end end
    end })
    function f:SetShown(on)
        local was = self.shown
        self.shown = on and true or false
        local hook = self.shown and self.OnShowHook or self.OnHideHook
        if was ~= self.shown and hook then hook(self) end
    end
    function f:Show() self:SetShown(true) end
    function f:Hide() self:SetShown(false) end
    function f:IsShown() return self.shown end
    function f:SetText(t) self.text = t end
    function f:GetText() return self.text end
    function f:SetScript(name, fn) self[name .. "Script"] = fn end
    function f:SetAttribute(name, value) self[name] = value end
    function f:GetAttribute(name) return rawget(self, name) end
    function f:SetFrameRef(name, frame) self["ref-" .. name] = frame end
    function f:GetFrameRef(name) return rawget(self, "ref-" .. name) end
    function f:SetBinding(priority, key, command) SetOverrideBinding(self, priority, key, command) end
    function f:ClearBindings() ClearOverrideBindings(self) end
    function f:CreateTexture()
        local t = Region()
        self.textures = self.textures or {}
        table.insert(self.textures, t)
        return t
    end
    function f:CreateFontString() return Region() end
    function f:CreateMaskTexture() return Region() end
    function f:SetTexture(t) self.texture, self.atlas = t, nil end
    function f:SetAtlas(a) self.atlas, self.texture = a, nil end
    function f:HookScript(name, fn) self[name .. "Hook"] = fn end
    function f:WrapScript(target, _, pre) target.wrap = pre end
    -- (the restricted environment's: a snippet kept in an attribute, run with self and what it is given)
    function f:RunAttribute(name, ...)
        local body = assert(rawget(self, name), name)
        return assert(load("local self = ...\nreturn (function(...)\n" .. body .. "\nend)(select(2, ...))"))(self, ...)
    end
    function f:CallMethod(name, ...) return self[name](self, ...) end
    function f:GetFrameLevel() return 1 end
    function f:SetVertexColor(r, g, b) self.color = { r, g, b } end
    function f:SetCooldownFromDurationObject(duration) self.duration = duration end
    function f:SetAlpha(alpha) self.alpha = alpha end
    function f:SetDesaturated(on) self.desaturated = on end
    function f:EnableMouse(on) self.mouse = on end
    function f:IsMouseEnabled() return self.mouse == true end
    function f:Clear() self.duration = nil end
    return f
end
local frames = {}
function CreateFrame(_, name) local f = Region() f.frameName = name frames[#frames + 1] = f return f end
UIParent = Region()
for prefix, bar in pairs({ ActionButton = "MainActionBar", MultiBarBottomLeftButton = "MultiBarBottomLeft",
    MultiBarBottomRightButton = "MultiBarBottomRight", MultiBarRightButton = "MultiBarRight",
    MultiBarLeftButton = "MultiBarLeft" }) do
    _G[bar] = Region()
    for i = 1, 12 do
        local b = Region()
        b.HotKey = Region()
        b.HotKey.text = prefix .. i
        function b:UpdateHotkeys() self.HotKey.text = prefix .. i end
        _G[prefix .. i] = b
        buttons[prefix .. i] = b
        -- (a bar's own action slots, as the game numbers them)
        b.action = i + (({ MultiBarBottomLeftButton = 60, MultiBarBottomRightButton = 48, MultiBarRightButton = 24,
            MultiBarLeftButton = 36 })[prefix] or 0)
    end
end
MultiBarLeft.shown = false
MainActionBar.mouse = true   -- (the main bar takes the mouse itself, as the game's does)
function hooksecurefunc(t, name, fn)
    local old = t[name]
    t[name] = function(...) old(...) fn(...) end
end
function RegisterStateDriver(frame, state, rule) frame.driver = rule end
function UnregisterStateDriver(frame) frame.driver = nil end
local mountCalls = {}
C_MountJournal = { SummonByID = function(id) table.insert(mountCalls, id) end }
function GetBindingKey(command)
    for key, c in pairs(keys) do if c == command and not key:find("-", 1, true) then return key end end
end
function GetBindingAction(chord) return keys[chord] or "" end
function GetBindingText(key) return "|A:" .. key .. ":14:14|a" end
function SetOverrideBinding(owner, priority, key, command)
    binds[owner] = binds[owner] or {}
    binds[owner][key] = command
end
function SetOverrideBindingClick(owner, priority, key, name, button)
    SetOverrideBinding(owner, priority, key, "CLICK " .. name .. ":" .. button)
end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
GameTooltip = { owner = nil, hidden = 0 }
function GameTooltip:IsOwned(frame) return self.owner == frame end
function GameTooltip:Hide() self.owner = nil self.hidden = self.hidden + 1 end
function ClearOverrideBindings(owner)
    binds[owner] = {}
    if owner.frameName then binds[owner.frameName] = (binds[owner.frameName] or 0) + 1 end
end
function GetCVar(name) return cvars[name] end
function SetCVar(name, value) cvars[name] = tostring(value) end
cvars.GamePadEmulateAlt, cvars.GamePadEmulateCtrl, cvars.SoftTargetInteractRange = "PADRTRIGGER", "none", "60"
cvars.GamePadCursorAutoEnable, cvars.GamePadCursorLeftClick, cvars.GamePadCursorRightClick = "0", "PAD1", "PADLTRIGGER"
cvars.GamePadStickAxisButtons, cvars.GamePadCameraYawSpeed, cvars.GamePadCameraPitchSpeed = "0", "1", "0.8"
-- (the controller's sticks, as the restricted environment reads them; the game's state driver manager)
local rightStick = { x = 0, y = 0 }
function GetGamePadState() return { sticks = { { x = 0, y = 0 }, rightStick } } end
SecureStateDriverManager = Region()
SecureStateDriverManager.updatetime = 0.2
function InCombatLockdown() return combat end
local aiming = false
function SpellIsTargeting() return aiming end
C_EventUtils = { IsEventValid = function(name)
    return name == "CURRENT_SPELL_CAST_CHANGED" or name == "ACTIVE_TALENT_GROUP_CHANGED"
end }
local panel
function GetUIPanel(key) return key == "center" and panel or nil end
UISpecialFrames = { "KuroKitTestWindow", "NoSuchWindow" }
function IsShiftKeyDown() return shift end
function IsControlKeyDown() return ctrl end
function IsMounted() return false end
function IsSwimming() return false end
function IsResting() return false end
local target = false
function UnitExists(unit) return (unit == "softinteract" and soft) or (unit == "target" and target) end
function UnitIsGameObject() return false end
function UnitIsInteractable() return false end
function UnitIsInInteractRange(unit) return unit == "softinteract" and softNear end
local secretAuras = false
C_UnitAuras = { GetAuraDataByIndex = function(_, i)
    if secretAuras then error("Auras cannot be accessed when secret while tainted") end
    return auras[i] and { name = auras[i], spellId = i } or nil
end }
C_GamePad = { GetActiveDeviceID = function() return 1 end, GetAllDeviceIDs = function() return { 1 } end,
    GetDeviceMappedState = function()
        local x, y = rightStick.x, rightStick.y
        return { labelStyle = "Shapes",
            sticks = { { x = 0, y = 0, len = 0 }, { x = x, y = y, len = math.sqrt(x * x + y * y) } } }
    end,
    GetDeviceRawState = function() return device end }
-- (timers run at once, until a test asks for the ones of a second and more to wait for the clock)
local clock, ran, timers, waiting = 100, {}, {}, false
C_Timer = { After = function(delay, fn)
    if waiting and delay >= 1 then timers[#timers + 1] = { at = clock + delay, fn = fn } else fn() end
end }
function GetTime() return clock end
function PlayerInCombat() return combat end
function RunBinding(command) ran[#ran + 1] = command end
function UnitClass() return "Priest", "PRIEST" end
function GetMacroInfo(name) return name, "macroicon" end
local macros = {}
function GetMacroIndexByName(name) for i, macro in ipairs(macros) do if macro[1] == name then return i end end return 0 end
function CreateMacro(name, icon, body) macros[#macros + 1] = { name, icon, body } return #macros end
C_Spell = { GetSpellTexture = function(id) return "icon" .. id end,
    GetSpellName = function(id) return "Spell " .. id end }
C_Item = { GetItemIconByID = function(id) return "itemicon" .. id end,
    GetItemInfo = function(id) return "Item " .. id end }

Constants = { GamepadActionBarConstants = { NUM_SLOTS_PER_GAMEPAD_ACTION_BAR = 8,
    NUM_RESERVED_SLOTS_PER_GAMEPAD_ACTION_BAR_PAGE_UNIT = 4, NUM_STANDARD_PAGES_PER_GAMEPAD_ACTION_BAR_PAGE_UNIT = 3,
    NUM_PAGEABLE_SLOTS_PER_GAMEPAD_ACTION_BAR_PAGE_UNIT_STANDARD_PAGE = 32 } }
C_GamepadUI = { GetFirstGamepadActionStorageSlotIndex = function() return 181 end,
    IsValidGamepadActionStorageSlotIndex = function(slot) return slot >= 181 end }
local stored = { [181] = { "spell", 17 }, [185] = { "spell", 589 }, [218] = { "item", 6948 } }
function GetActionInfo(slot) if stored[slot] then return stored[slot][1], stored[slot][2] end end
local far = {}
C_ActionBar = {
    HasAction = function(slot) return stored[slot] ~= nil end,
    GetActionTexture = function(slot) return stored[slot] and (stored[slot][1] .. stored[slot][2]) or nil end,
    IsUsableAction = function() return true, false end,
    IsActionInRange = function(slot) if far[slot] then return false end return true end,
    GetActionCooldownDuration = function(slot) return "duration" .. slot end,
    GetActionDisplayCount = function() return "5" end,
    IsConsumableAction = function(slot) return stored[slot] ~= nil and stored[slot][1] == "item" end,
    IsStackableAction = function() return false end,
}
local alt, modified = false, false
function IsAltKeyDown() return alt end
function IsModifiedClick() return modified end
local editCalls = {}
EventRegistry = { RegisterCallback = function(_, name, fn) editCalls[name] = fn end }
-- (the cursor, as the game moves actions with it; keepWorks: whether a pick-up can leave the action in its slot)
local cursor, keepWorks, guid, talentSet = nil, true, "Player-1-0001", 1
function GetCursorInfo() if cursor then return cursor[1], cursor[2], nil, cursor[2] end end
function ClearCursor() cursor = nil end
function PickupAction(slot, keep)
    cursor = stored[slot]
    if not (keep and keepWorks) then stored[slot] = nil end
end
function PlaceAction(slot) cursor, stored[slot] = stored[slot], cursor end
C_Spell.PickupSpell = function(id) cursor = { "spell", id } end
function PickupMacro(id) cursor = { "macro", id } end
C_Item.PickupItem = function(id) cursor = { "item", id } end
C_SpellBook = { PickupSpellBookItem = function(slot) cursor = { "spell", 1000 + slot } end }
function UnitGUID() return guid end
C_SpecializationInfo = { GetActiveSpecGroup = function() return talentSet end }

local ns, M, printed = {}, nil, {}
function ns:NewModule(_, opts) M = { db = { layout = opts.defaults.layout } } return M end
function ns.safecall(f, ...) return f(...) end
function ns:On(event, fn) events[event] = events[event] or {} table.insert(events[event], fn) end
local afterFight = {}
function ns:OutOfCombat(fn) if combat then afterFight[#afterFight + 1] = fn else fn() end end
local function FightOver()
    local queue = afterFight
    afterFight = {}
    for _, fn in ipairs(queue) do fn() end
end
-- (a spot of the controller's bar, as the tests look at it)
local function Tell(spot)
    -- (art: a job's icon where it has one, the game's atlas or a picture; empty: an empty spot's picture)
    local special = spot.special.shown and (spot.special.atlas or spot.special.texture) or nil
    return { slot = spot.slot, shown = spot.shown, has = spot.has, word = spot.label and spot.label.text,
        art = special, grey = spot.special.desaturated, empty = spot.empty.shown and spot.empty.atlas or nil,
        glyph = spot.glyph and spot.glyph.text, lit = spot.push.shown, texture = spot.icon.texture,
        duration = spot.cooldown.duration, color = spot.icon.color, count = spot.count and spot.count.text,
        spot = spot }
end
function ns:IsModuleEnabled() return true end
function ns:GetModule() return M end
function ns:Print(s) printed[#printed + 1] = s end
function ns.PadEnabled() return true end
function ns.PadInterface() return padInterface end
function ns.PadActive() return pad end
function ns.InputModeReason() return "test" end
function ns.OnInputMode(fn) modes[#modes + 1] = fn end
function ns.OnKeyboardKey(fn) typed[#typed + 1] = fn end
local ownedKeys, mouseIsPad
function ns.PadOwnedKeys(set, mouse) ownedKeys, mouseIsPad = set or {}, mouse end
assert(load(src, "Controller"))("KuroKit", ns)
assert(load(padSrc, "ControllerPad"))("KuroKit", ns)
assert(load(navSrc, "ControllerNav"))("KuroKit", ns)
assert(load(barSrc, "ControllerBar"))("KuroKit", ns)
assert(load(wheelSrc, "ControllerWheel"))("KuroKit", ns)
M:OnEnable()
local function fire(event, ...) for _, fn in ipairs(events[event] or {}) do fn(event, ...) end end
local function owner(name)
    for o, set in pairs(binds) do if type(o) == "table" and o.frameName == name then return set end end
    return {}
end
return {
    M = M, fire = fire, printed = printed, buttons = buttons, cvars = cvars,
    -- (the action slots: one set, as the game says so; what one holds; the cursor; the talent set)
    store = function(slot, kind, id)
        stored[slot] = kind and { kind, id } or nil
        fire("ACTIONBAR_SLOT_CHANGED", slot)
    end,
    slot = function(slot) return stored[slot] and (stored[slot][1] .. stored[slot][2]) or nil end,
    quiet = function(slot, kind, id) stored[slot] = kind and { kind, id } or nil end,
    cursor = function(kind) cursor = kind and { kind, 1 } or nil end,
    keep = function(on) keepWorks = on end,
    talents = function(set) talentSet = set fire("ACTIVE_TALENT_GROUP_CHANGED") end,
    macros = macros,
    bars = function() return owner("KuroKitControllerBinder") end,
    context = function() return owner("KuroKitControllerContext").PAD3 end,
    mountCalls = mountCalls, keyboardBindings = keys,
    -- (the controller in hand, or put down: for a key of the keyboard, or, mouse, for the mouse alone)
    hand = function(on, mouse)
        pad = on
        for _, fn in ipairs(modes) do fn(on) end
        if not on and not mouse then for _, fn in ipairs(typed) do fn("A") end end
    end,
    soft = function(there, near) soft, softNear = there, near fire("PLAYER_SOFT_INTERACT_CHANGED") end,
    aura = function(name) auras = name and { name } or {} fire("UNIT_AURA", "player") end,
    held = function(s, c) shift, ctrl = s, c fire("MODIFIER_STATE_CHANGED") end,
    -- (as the game does: the event that a fight starts comes just before bindings are locked)
    fight = function(on)
        if on then
            fire("PLAYER_REGEN_DISABLED")
            combat = true
        else
            combat = false
            FightOver()
            fire("PLAYER_REGEN_ENABLED")
        end
    end,
    interface = function(on) padInterface = on fire("INPUT_DEVICE_INTERFACE_TRANSITION") end,
    device = function(name, vendor) device.name, device.vendorID = name, vendor fire("GAME_PAD_CONNECTED") end,
    option = function(value) M.db.layout = value M:OnOptionChanged() end,
    owned = function() return ownedKeys, mouseIsPad end,
    raw = function(button, axis)
        device.rawButtons, device.rawAxes = { false, false, false }, { 0, 0 }
        if button then device.rawButtons[button] = true end
        if axis then device.rawAxes[axis] = 1 end
    end,
    frame = function(name)
        for _, f in ipairs(frames) do if f.frameName == name then return f end end
    end,
    key = function(key)
        for _, f in ipairs(frames) do if f.OnKeyDownScript then f.OnKeyDownScript(f, key) end end
    end,
    padkey = function(key)
        for _, f in ipairs(frames) do
            if f.OnGamePadButtonDownScript and f.shown then f.OnGamePadButtonDownScript(f, key) end
        end
    end,
    combat = function(on) combat = on if not on then FightOver() end end,
    -- (the controller's bar: what a place's spots hold, a grip's spot, an event of its frame, the mouse's keys,
    -- a spot out of range, Edit Mode, whether the keyboard's bars are named as out of sight)
    look = function(place)
        local out = {}
        for k, spot in pairs(ns.ControllerBar.Look(place)) do out[k] = Tell(spot) end
        return out
    end,
    grip = function(i) return Tell(ns.ControllerBar.Look(nil, i)) end,
    barEvent = function(event)
        for _, f in ipairs(frames) do
            if f.frameName == "KuroKitControllerBar" then f.OnEventScript(f, event) end
        end
    end,
    keysHeld = function(a, m) alt, modified = a, m end,
    far = function(slot, on) far[slot] = on end,
    editMode = function(on) editCalls[on and "EditMode.Enter" or "EditMode.Exit"]() end,
    barsOut = function() return ns.barsOut ~= nil end,
    thing = function(name) return _G[name] end,
    -- (what is in hand; the right stick; the wheels; a window's button that a drag takes something from, as the
    -- spellbook's are: its own drag script, or its spellbook line's slot)
    held_thing = function() return cursor and (cursor[1] .. cursor[2]) or nil end,
    stick = function(x, y) rightStick.x, rightStick.y = x, y end,
    wheel = function() return ns.ControllerWheel end,
    wheelSet = function(n, s, kind, id) ns.ControllerWheel.Set(n, s, kind and { kind = kind, id = id } or nil) end,
    driver = SecureStateDriverManager,
    drags = function(button, kind, id) button.dragScript = function() cursor = { kind, id } end end,
    book = function(button, slot) button.owner = { slotIndex = slot, spellBank = 0, OnIconDragStart = true } end,
    -- (something waits for a place on the ground, or no longer does; said: the game says so with its event)
    aiming = function(on, said) aiming = on if said then fire("CURRENT_SPELL_CAST_CHANGED") end end,
    target = function(on) target = on fire("PLAYER_TARGET_CHANGED") end,
    panel = function(on) panel = on and Region() or nil end,
    -- (a window with buttons: { name, x, y, enabled, inList }; the list shows what lies between y 80 and 320)
    window = function(spec)
        local function Widget(kind, x, y, w, h)
            local f = Region()
            f.kids, f.entered = {}, 0
            function f:GetChildren() return table.unpack(self.kids) end
            f.cx, f.cy = x, y
            function f:GetCenter() return self.cx, self.cy end
            function f:GetHeight() return h end
            function f:GetSize() return w, h end
            function f:GetEffectiveScale() return 1 end
            function f:IsObjectType(t) return t == kind end
            function f:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
            function f:IsMouseEnabled() return kind == "Button" end
            function f:IsEnabled() return self.enabled ~= false end
            function f:IsForbidden() return false end
            function f:DoesClipChildren() return false end
            function f:GetParent() return rawget(self, "owner") end
            function f:GetScript(name)
                if name == "OnDragStart" then return rawget(self, "dragScript") end
                if name == "OnEnter" then
                    return function(self) self.entered = self.entered + 1 GameTooltip.owner = self end
                end
                if name == "OnLeave" then return function(self) self.entered = self.entered - 1 end end
            end
            return f
        end
        if not spec then panel = nil return end
        panel = Widget("Frame", 300, 200, 400, 300)
        local list = Widget("ScrollFrame", 300, 200, 400, 240)
        list.parent = panel
        panel.kids[1] = list
        panel.buttons = {}
        for _, b in ipairs(spec) do
            local w = Widget("Button", b[2], b[3], 36, 36)
            w.enabled, w.label = b[4], b[1]
            w.parent = b[5] and list or panel
            table.insert(w.parent.kids, w)
            panel.buttons[b[1]] = w
        end
        return panel
    end,
    named = function(name, frame) _G[name] = frame end,
    tooltip = function() return GameTooltip.owner end,
    special = function(on)
        KuroKitTestWindow = KuroKitTestWindow or Region()
        KuroKitTestWindow.shown = on
    end,
    secret = function(on) secretAuras = on end,
    ran = ran,
    later = function(seconds)
        clock = clock + seconds
        local due = timers
        timers = {}
        for _, timer in ipairs(due) do
            if timer.at <= clock then timer.fn() else timers[#timers + 1] = timer end
        end
    end,
    wait = function(on) waiting = on end,
    -- (the game's secure code: a snippet run with the names it is given)
    snippet = function(names, body, ...) return assert(load("local " .. names .. " = ...\n" .. body))(...) end,
    binding = function(name, key)
        for o, set in pairs(binds) do if type(o) == "table" and o.frameName == name then return set[key] end end
    end,
    padset = function(i, kind, value)
        local entry = kind and { kind = kind }
        if kind == "spell" or kind == "item" then entry.id = value
        elseif kind == "macro" then entry.name = value
        elseif kind == "emote" then entry.token = value
        elseif kind then entry.key = value end
        ns.ControllerPad.Set(i, entry)
    end,
    cleared = function(name) return binds[name] end,
    update = function(elapsed)
        for _, f in ipairs(frames) do if f.OnUpdateScript then f.OnUpdateScript(f, elapsed) end end
    end,
}
end
""")
env = make(src, pad_src, nav_src, bar_src, wheel_src)
S = lambda slot: "CLICK KuroKitControllerSlot%d:LeftButton" % slot

# 1: any controller, eight a layer (the D-pad, X Y B A), each place bound to the secure button of ours that
# presses its slot of the game's gamepad bars (181 on: the D-pad's 181-184, the left trigger's eight from 185, the
# right trigger's from 193, both from 201); X and Y without a trigger have no slot there and get one of ours (257,
# 258: the last bar of the last page). Without a trigger A jumps and B cancels; LB and RB target; the trigger
# settings taken. Nothing of the keyboard's bars is pressed
env.fire("PLAYER_LOGIN")
mount_owner = "KuroKitControllerMount"
assert env.binding(mount_owner, "CTRL-SPACE") is None
env.keyboardBindings["CTRL-SPACE"] = None
env.fire("UPDATE_BINDINGS")
assert env.binding(mount_owner, "CTRL-SPACE") == "CLICK KuroKitControllerMount:LeftButton"
env.keyboardBindings["CTRL-SPACE"] = "MULTIACTIONBAR3BUTTON12"
env.fire("UPDATE_BINDINGS")
assert env.binding(mount_owner, "CTRL-SPACE") is None
env.fire("PLAYER_ENTERING_WORLD")
b = dict(env.bars().items())
assert b["PAD1"] == "JUMP" and b["PADDLEFT"] == S(181) and b["PADDDOWN"] == S(184), b
assert b["PAD3"] == S(257) and b["PAD4"] == S(258), b
assert b["PAD2"] == "CLICK KuroKitControllerCancel:LeftButton", "B alone is a slot: " + str(b["PAD2"])
assert b["SHIFT-PADDLEFT"] == S(185) and b["SHIFT-PAD4"] == S(190)
assert b["CTRL-PADDLEFT"] == S(193) and b["CTRL-PADDUP"] == S(194) and b["CTRL-PAD4"] == S(198), b.get("CTRL-PAD4")
assert b["CTRL-SHIFT-PADDLEFT"] == S(201) and b["CTRL-SHIFT-PAD3"] == S(205) and b["CTRL-SHIFT-PAD4"] == S(206)
# (a trigger with B, with A: the last two places of its layer)
assert (b["SHIFT-PAD2"], b["SHIFT-PAD1"]) == (S(191), S(192))
assert (b["CTRL-PAD2"], b["CTRL-PAD1"]) == (S(199), S(200))
assert (b["CTRL-SHIFT-PAD2"], b["CTRL-SHIFT-PAD1"]) == (S(207), S(208))
assert not any(v.startswith(("ACTIONBUTTON", "MULTIACTIONBAR")) for v in b.values()), "a keyboard bar is pressed"
# (the secure button of a slot: an action button for it, on the press)
press = env.frame("KuroKitControllerSlot185")
assert (press.type, press.action, press.useOnKeyDown) == ("action", 185, True)
assert b["PADLSHOULDER"] == "TARGETNEARESTFRIEND" and b["PADRSHOULDER"] == "TARGETNEARESTENEMY"
# (the Buff Helper offer is LT+LB and the mount RT+RB, the other chords of LB and RB stay free)
assert b["SHIFT-PADLSHOULDER"] == "CLICK KuroKitBuffButton:LeftButton" and b["CTRL-PADRSHOULDER"] == "CLICK KuroKitControllerMount:LeftButton"
assert "CTRL-PADLSHOULDER" not in b and "SHIFT-PADRSHOULDER" not in b and "CTRL-SHIFT-PADRSHOULDER" not in b
# (the mount's button: a bound key's press summons and its release doesn't; a macro's /click, which may come as
# a release alone, summons too)
m = env.frame("KuroKitControllerMount")
m.OnClickScript(m, "LeftButton", True)
m.OnClickScript(m, "LeftButton", False)
assert list(env.mountCalls.values()) == [0]
m.OnClickScript(m, "LeftButton", False)
assert list(env.mountCalls.values()) == [0, 0]
assert b["PADLSTICK"] == "TOGGLEAUTORUN" and b["PADRSTICK"] == "TARGETNEARESTENEMY"
assert b["PADBACK"] == "TOGGLEWORLDMAP" and b["PADFORWARD"] == "CLICK KuroKitWheelStart:LeftButton"
assert "PADPADDLE1" not in b and "F13" not in b
assert (env.cvars.GamePadEmulateShift, env.cvars.GamePadEmulateCtrl, env.cvars.GamePadEmulateAlt) == (
    "PADLTRIGGER", "PADRTRIGGER", "none")
assert env.M.db.cvars.GamePadEmulateAlt == "PADRTRIGGER" and env.M.db.cvars.GamePadEmulateCtrl == "none"
# (the game's cursor for windows: on with a window, its clicks on A and B; the old right click was a trigger)
assert (env.cvars.GamePadCursorAutoEnable, env.cvars.GamePadCursorLeftClick, env.cvars.GamePadCursorRightClick) == (
    "1", "PAD1", "PAD2")
assert env.M.db.cvars.GamePadCursorAutoEnable == "0" and env.M.db.cvars.GamePadCursorRightClick == "PADLTRIGGER"
print("1 ok: a PlayStation controller: eight a layer, each place the game's own gamepad slot; X and Y their own")

# 2: the Steam Controller: the same shape; its grips (L4 R4 L5 R5: the game's paddles, and the keys a remapper
# sends, F9-F12 or F13-F16): L5 is the Buff Helper offer and R5 the mount, L4 and R4 are two more spells, slots
# of our own (259, 260) whatever trigger is held; Start opens the bags, the game menu
# has no button; the left trackpad's clicks (F5-F8) are the macro pad's arrows, View opens the map. Its keys
# count as the controller's and its trackpad's mouse says nothing.
# Automatic takes it for every controller the game can't tell from a remapper's stand-in (an Xbox pad, or none)
env.device("Xbox 360 Controller", 0x045E)
b = dict(env.bars().items())
assert b["PAD1"] == "JUMP" and b["PAD3"] == S(257) and b["PAD4"] == S(258), b
assert b["PADLSHOULDER"] == "TARGETNEARESTFRIEND" and b["PADRSHOULDER"] == "TARGETNEARESTENEMY", b
assert b["PADPADDLE4"] == b["F11"] == b["F15"] == "CLICK KuroKitBuffButton:LeftButton", b.get("F11")
assert b["PADPADDLE3"] == b["F12"] == b["F16"] == "CLICK KuroKitControllerMount:LeftButton", b.get("F12")
assert b["PADPADDLE2"] == b["F9"] == b["F13"] == S(259), b.get("F9")
assert b["PADPADDLE1"] == b["F10"] == b["F14"] == S(260), b.get("F10")
assert not any(k.endswith(("-F9", "-F10", "-PADPADDLE1", "-PADPADDLE2")) for k in b), "a grip has layers"
assert b["PAD2"] == "CLICK KuroKitControllerCancel:LeftButton" and "TOGGLEGAMEMENU" not in b.values()
assert b["SHIFT-PAD2"] == S(191) and b["CTRL-SHIFT-PAD2"] == S(207)
assert b["PADDLEFT"] == S(181) and b["PADDDOWN"] == S(184)
assert b["CTRL-PADRSHOULDER"] == "CLICK KuroKitControllerMount:LeftButton" and b["SHIFT-PADLSHOULDER"] == "CLICK KuroKitBuffButton:LeftButton"
assert b["CTRL-PAD1"] == S(200) and b["SHIFT-PAD1"] == S(192)
assert b["CTRL-PADDDOWN"] == S(196) and b["CTRL-SHIFT-PADDDOWN"] == S(204)
assert b["PADRSTICK"] == "TARGETNEARESTENEMY" and b["PADLSTICK"] == "TOGGLEAUTORUN"
assert b["PADFORWARD"] == "CLICK KuroKitWheelStart:LeftButton"
assert (b["F5"], b["F6"], b["F7"], b["F8"]) == tuple(
    "CLICK KuroKitControllerPad:" + way for way in ("up", "right", "down", "left"))
assert b["PADBACK"] == "TOGGLEWORLDMAP"
owned, mouse = env.owned()
assert owned["F13"] and owned["F9"] and owned["F5"] and mouse
# (its trackpad is the mouse: the game's cursor for windows stays off, so that Escape is Escape; what the
# setting was before us is still the one kept)
assert env.cvars.GamePadCursorAutoEnable == "0" and env.M.db.cvars.GamePadCursorRightClick == "PADLTRIGGER"
env.option("standard")
assert env.cvars.GamePadCursorAutoEnable == "1" and env.M.db.cvars.GamePadCursorAutoEnable == "0"
# (both triggers are one layer whichever is held first: no frame of ours watches their order)
assert env.frame("KuroKitControllerTriggerOrder") is None
env.option("auto")
assert env.cvars.GamePadCursorAutoEnable == "0"
PAD_UP = "CLICK KuroKitControllerPad:up"
env.device("Pro Controller", 0x057E)
assert "F5" not in dict(env.bars().items())
env.option("steam")
assert dict(env.bars().items())["F5"] == PAD_UP, "the setting doesn't pick the layout"
env.option("standard")
env.device("Steam Controller", 0x28DE)
assert "F5" not in dict(env.bars().items()), "the setting doesn't pick the other layout"
env.option("auto")
assert dict(env.bars().items())["F5"] == PAD_UP
print("2 ok: the Steam Controller: the same shape, the grips, the trackpad as the macro pad; Automatic's pick")

# 3: the swap: with the controller in hand its own bar is up and every action bar of the keyboard's is out of
# sight (faded to nothing, their buttons deaf to the mouse; the side bars too); the mouse alone changes nothing (it
# drags spells onto the bar); a key of the keyboard: the other way round. The bar: a place's large spot is the layer held, the small spots the other three (the left
# trigger's, the right trigger's, both), and the layer held swaps places with the first; an empty small spot is
# not shown; B and A without a trigger say their jobs; the grips between
main, side = env.thing("MainActionBar"), env.thing("MultiBarRight")
assert env.frame("KuroKitControllerBar") is None and main.alpha is None and not env.barsOut()
env.hand(True)
bar = env.frame("KuroKitControllerBar")
assert bar.shown and env.barsOut()
assert (main.alpha, env.thing("MultiBarBottomLeft").alpha, env.thing("MultiBarBottomRight").alpha) == (0, 0, 0)
assert side.alpha == 0 and env.thing("MultiBarLeft").alpha == 0 and env.buttons["ActionButton1"].mouse is False
assert env.buttons["MultiBarBottomRightButton12"].mouse is False and env.buttons["MultiBarRightButton1"].mouse is False
assert main.mouse is False and side.mouse is None, "the faded main bar still takes a drop over the controller's bar"
def spots(place):
    look = env.look(place)
    return tuple(look[k].slot for k in (1, 2, 3, 4))
def up(place):
    look = env.look(place)
    return tuple(bool(look[k].shown) for k in (1, 2, 3, 4))
left = env.look(1)
assert spots(1) == (181, 185, 193, 201), spots(1)
assert up(1) == (True, True, False, False), "an empty small spot shows, or a filled one doesn't"
assert left[1].glyph == "|A:PADDLEFT:18:18|a" and left[1].has and left[1].texture == "spell17", left[1].glyph
assert left[1].duration == "duration181" and left[3].duration is None
assert spots(4) == (184, 188, 196, 204) and spots(6) == (258, 190, 198, 206), spots(6)
# (B's and A's jobs: the game's own icons for back and jump, no word)
assert spots(7) == (None, 191, 199, 207) and env.look(7)[1].art == "128-redbutton-exit", env.look(7)[1].art
assert spots(8) == (None, 192, 200, 208) and env.look(8)[1].art == "gamepad-ability-icon-jump"
assert env.look(7)[1].word == "" and not env.look(7)[1].empty
# (the D-pad's places square, the face buttons' round, as the game's own bar has them)
assert env.look(1)[1].spot.push.atlas == "gamepad-actionbar-squareslot-border-pressed"
assert env.look(8)[1].spot.push.atlas == "gamepad-actionbar-circleslot-border-pressed"
assert env.look(8)[1].glyph == "|A:PAD1:18:18|a"
# (a trigger held: its layer large, the first layer in that trigger's small spot)
env.held(True, False)
assert spots(1) == (185, 181, 193, 201), spots(1)
assert env.look(7)[1].slot == 191 and env.look(7)[1].word == "" and env.look(7)[1].art is None
env.held(False, True)
assert spots(1) == (193, 185, 181, 201) and up(1) == (True, True, True, False), up(1)
env.held(True, True)
assert spots(1) == (201, 185, 193, 181), spots(1)
env.held(False, False)
assert spots(1) == (181, 185, 193, 201)
# (the grips, as the layout lists them: R4, R5, L4, L5)
grips = [env.grip(i) for i in (1, 2, 3, 4)]
assert [g.glyph for g in grips] == ["R4", "R5", "L4", "L5"], [g.glyph for g in grips]
assert [g.slot for g in grips] == [260, None, 259, None] and (grips[1].word, grips[3].word) == ("", "")
# (the mount: the game's "random favorite mount" spell's picture; the buff: grey while nothing is offered, the
# offered spell's picture while the Buff Helper's button shows one)
assert grips[1].art == "icon150544" and grips[3].art.endswith("Spell_Holy_WordFortitude") and grips[3].grey
# (an empty place: the game's picture of its button, the face buttons' by the controller's labels; a grip's the
# plain empty slot)
assert env.look(2)[1].empty == "gamepad-actionbar-squareslot-generic-dpadup-normal", env.look(2)[1].empty
assert env.look(5)[1].empty == "gamepad-actionbar-circleslot-ps-square-normal", env.look(5)[1].empty
assert env.look(1)[1].empty is None and grips[3].empty is None
assert env.grip(1).empty == "gamepad-actionbar-slot-bg-empty"
# (the Buff Helper offers a spell: its picture, in colour, at the next look)
offer = lua.eval('{ shown = true, icon = { texture = "icon-offer" } }')
lua.execute("""local offer = ...
function offer:IsShown() return self.shown end
function offer.icon:GetTexture() return self.texture end
KuroKitBuffButton = offer""", offer)
env.update(1)
assert env.grip(4).art == "icon-offer" and not env.grip(4).grey, env.grip(4).art
lua.execute("KuroKitBuffButton = nil")
# (a button down: the spot that shows its slot is lit until it is up)
press = env.frame("KuroKitControllerSlot181")
press.PostClickScript(press, "LeftButton", True)
assert env.look(1)[1].lit
press.PostClickScript(press, "LeftButton", False)
assert not env.look(1)[1].lit
# (out of range: red, at the bar's next look)
env.far(181, True)
env.update(1)
assert tuple(env.look(1)[1].color.values()) == (0.85, 0.2, 0.2)
env.far(181, False)
env.update(1)
assert tuple(env.look(1)[1].color.values()) == (1, 1, 1)
env.hand(False, True)
assert bar.shown and env.barsOut() and main.alpha == 0, "the mouse moved and the keyboard's bars are back"
env.hand(False)
assert not bar.shown and not env.barsOut() and main.alpha == 1 and env.buttons["ActionButton1"].mouse is True
assert side.alpha == 1 and env.buttons["MultiBarRightButton1"].mouse is True
assert main.mouse is True and side.mouse is None, "a bar frame got the mouse that never had it, or lost it"
print("3 ok: the controller in hand: its own bar up, layer by layer, every bar of the keyboard's out of sight")

# 4: the context button: jump; interact with what is in reach (not with what is only there); sit by a campfire
env.hand(True)
assert env.context() is None, env.context()
env.soft(True, False)
assert env.context() is None, "interacts with something out of reach"
env.soft(True, True)
assert env.context() == "INTERACTTARGET" and env.look(5)[1].art == "Interface\\Cursor\\Interact", env.look(5)[1].art
assert env.look(5)[1].word == "" and not env.look(5)[1].spot.icon.shown
env.soft(False, False)
env.aura("Cozy Fire")
assert env.context() == "SITORSTAND" and env.look(5)[1].word == "sit"
env.aura(None)
assert env.context() is None and env.look(5)[1].word == "" and env.look(5)[1].art is None
# (in a fight the game keeps your buffs from addons, with an error: they aren't read there, and are after it)
env.fight(True)
env.secret(True)
env.aura("Cozy Fire")
env.secret(False)
env.fight(False)
assert env.context() == "SITORSTAND", env.context()
env.aura(None)
print("4 ok: X alone: interact in reach, sit or stand by a campfire, normal X binding otherwise")

# 5: a fight starts on a jump with the reach shortened (the secure swap goes by what is there), and gives both back
env.soft(True, True)
env.fight(True)
assert env.context() is None and env.cvars.SoftTargetInteractRange == "8"
ctx = env.frame("KuroKitControllerContext")
env.snippet("self, newstate", ctx["_onstate-reach"], ctx, "interact")
assert env.context() == "INTERACTTARGET" and env.binding("KuroKitControllerContext", "PAD1") is None
env.fight(False)
assert env.context() == "INTERACTTARGET" and env.cvars.SoftTargetInteractRange == "60"
env.soft(False, False)
print("5 ok: a fight: a jump and a short reach for the secure swap; after it, what is in reach and the old range")

# 6: the game's gamepad interface on: nothing of ours bound, the settings as they were, our bar down and the
# keyboard's bars as they are
env.interface(True)
assert not dict(env.bars().items()) and env.context() is None
assert not bar.shown and main.alpha == 1 and not env.barsOut()
assert env.cvars.GamePadEmulateAlt == "PADRTRIGGER" and env.cvars.GamePadEmulateCtrl == "none"
assert env.cvars.GamePadCursorAutoEnable == "0" and env.cvars.GamePadCursorRightClick == "PADLTRIGGER"
env.interface(False)
assert dict(env.bars().items())["F5"] == PAD_UP and bar.shown and main.alpha == 0
print("6 ok: with the game's gamepad interface on, nothing is bound and the game's settings are given back")

# 7: /kk controller says what it sees
env.M.OnSlash(env.M, "")
said = " | ".join(env.printed.values())
assert "binding" in said and "Steam Controller" in said and "F9 F10 F11 F12" in said, said
assert "maker 28DE" in said and "the game's cursor comes with a window: no" in said, said
assert "the controller's bar: up (in hand, until a key of the keyboard); its spells: the game's gamepad slots, " \
    "from 181" in said, said
assert "the grips': slots from 257; the keyboard's bars: out of sight" in said, said
print("7 ok: /kk controller names the controller, the layout and what Steam Input has to send")

# 7b: /kk controller slots reads the game's gamepad bars' own storage: each page's actions by their place
before = len(env.printed)
env.M.OnSlash(env.M, "slots")
said = [line for i, line in sorted(env.printed.items()) if i > before]
assert "from slot 181 on" in said[0] and "the first one valid: true" in said[0], said[0]
assert "left = Spell 17 (slot 181)" in said[1] and "LT+left = Spell 589 (slot 185)" in said[1], said[1]
assert "page 2: LT+Y = Item 6948 (slot 218)" in said[2] and "page 3: empty" in said[3], said
print("7b ok: /kk controller slots names what the game's gamepad bars hold, by page and place")

# 8: /kk controller raw names every controller, then each raw button and axis as it is used (once), and stops
before = len(env.printed)
env.raw(None, None)
env.M.OnSlash(env.M, "raw")
env.update(1)
env.raw(3, 2)
env.update(1)
env.update(1)
env.update(30)
said = [line for i, line in sorted(env.printed.items()) if i > before]
assert any("controller 1: (in hand) Steam Controller" in line for line in said), said
assert sum("raw button 3" in line for line in said) == 1 and sum("raw axis 2" in line for line in said) == 1, said
assert "done listening" in said[-1], said
print("8 ok: /kk controller raw names the game's controllers and each raw button and axis used")

# 9: /kk controller set: a button gets a place of the layers, a job, a command of the game, a slot of its own (a
# grip) or nothing; the bar shows the button whose place it is by the layout; reset gives the layout's own back
def say(text):
    env.M.OnSlash(env.M, text)
    return dict(env.bars().items())
b = say("set tup 9")
assert b["F5"] == "CLICK KuroKitControllerPad:up", "a place there isn't was taken"
b = say("set tup 2")
assert b["F5"] == S(182) and b["CTRL-F5"] == S(194) and b["CTRL-SHIFT-F5"] == S(202)
b = say("set l4 2")
assert b["F9"] == b["PADPADDLE2"] == S(182) and b["SHIFT-F13"] == S(186), b.get("F9")
env.hand(True)
assert env.look(2)[1].glyph == "|A:PADDUP:18:18|a", env.look(2)[1].glyph
assert (env.grip(3).slot, env.grip(3).word) == (None, "up"), env.grip(3).word
b = say("set l4 none")
assert "F9" not in b and "PADPADDLE2" not in b and b["F5"] == S(182)
assert (env.grip(3).slot, env.grip(3).word) == (None, "")
# (a grip given a button of a keyboard bar by its command: pressed, and named as a key on our bar)
b = say("set l5 MULTIACTIONBAR2BUTTON9")
assert b["F11"] == b["PADPADDLE4"] == "MULTIACTIONBAR2BUTTON9", b.get("F11")
assert env.grip(4).word == "key"
# (a slot of its own: a grip's to have, no other button's)
b = say("set l5 own")
assert b["F11"] == b["PADPADDLE4"] == S(261) and env.grip(4).slot == 261, b.get("F11")
before = len(env.printed)
b = say("set l1 own")
assert b["PADLSHOULDER"] == "TARGETNEARESTFRIEND" and "the Steam Controller's buttons" in env.printed[before + 1]
b = say("set L1 assist")
assert b["PADLSHOULDER"] == "ASSISTTARGET"
# (a job alone and a slot with a trigger, as B has by itself)
before = len(env.printed)
b = say("set y self+6")
assert b["PAD4"] == "TARGETSELF" and b["SHIFT-PAD4"] == S(190), b
assert "y = self (place 6 with a trigger)" in env.printed[before + 1], env.printed[before + 1]
assert (env.look(6)[1].slot, env.look(6)[1].word) == (None, "self")
b = say("set y nonsense+6")
assert b["PAD4"] == "TARGETSELF", "a job there isn't was taken"
b = say("set r3 TOGGLEMINIMAP")
assert b["PADRSTICK"] == "TOGGLEMINIMAP"
before = len(env.printed)
b = say("set r3 nonsense")
assert b["PADRSTICK"] == "TOGGLEMINIMAP" and "tup = place 2*" in env.printed[before + 1], env.printed[before + 1]
assert "b = cancel (place 7 with a trigger)," in env.printed[before + 1], env.printed[before + 1]
b = say("set tup default")
assert b["F5"] == "CLICK KuroKitControllerPad:up"
b = say("reset")
assert b["F9"] == S(259) and b["F11"] == "CLICK KuroKitBuffButton:LeftButton" and b["PADLSHOULDER"] == "TARGETNEARESTFRIEND"
assert b["PADFORWARD"] == "CLICK KuroKitWheelStart:LeftButton" and b["F5"] == "CLICK KuroKitControllerPad:up"
assert b["PAD4"] == S(258) and env.look(6)[1].slot == 258
assert not env.M.db.custom.steam
env.hand(False)
print("9 ok: /kk controller set gives a button a place, a job, a command, its own slot or nothing; reset undoes it")

# The macro pad as the game would run it: a press of a pad button is a click on the secure header (its snippet),
# A is whatever the header bound PAD1 to: a slot's secure button (its wrapped snippet first, then our hook), the
# header's "close", or one of the game's own commands (which the game runs: here it is only named). Our own
# code sees the press too, as a key or as a controller button (by the client: the tests take turns).
HEADER, GRID = "KuroKitControllerPad", "KuroKitControllerPadGrid"
header, grid = env.frame(HEADER), env.frame(GRID)
def pad(way):
    env.key({"up": "F5", "right": "F6", "down": "F7", "left": "F8"}.get(way, "PAD2"))
    env.snippet("self, button, down", header["_onclick"], header, way, True)
    env.snippet("self, button, down", header["_onclick"], header, way, False)
presses = [0]
def a():
    bound = env.binding(HEADER, "PAD1")
    presses[0] += 1
    (env.key if presses[0] % 2 else env.padkey)("PAD1")
    if bound == "CLICK %s:close" % HEADER:
        pad("close")
    elif bound and bound.startswith("CLICK "):
        button = env.frame(bound[6:].split(":")[0])
        env.snippet("owner, self, button, down", button.wrap, header, button, "LeftButton", True)
        env.snippet("owner, self, button, down", button.wrap, header, button, "LeftButton", False)
    return bound
def marked():
    shown = [n for n in range(1, 21) if header["ref-mark%d" % n].shown]
    assert len(shown) == 1, shown
    return shown[0]
def slot(n):
    return "CLICK KuroKitControllerPadButton%d:LeftButton" % n

# 10: the grid: a press brings it up (the mark on slot 1, A on that slot, B on closing, the context button aside),
# the arrows walk it (round the edges), B closes it and the context button has X again
env.wait(True)
env.hand(True)
assert not grid.shown and env.context() is None
pad("down")
assert grid.shown and marked() == 1 and header["sel"] in (None, 1), "the first press moves the mark"
assert env.binding(HEADER, "PAD1") == "TOGGLEWORLDMAP" and env.binding(HEADER, "PAD2") == "CLICK %s:close" % HEADER
assert env.context() is None and env.frame("KuroKitControllerContext")["paused"] is True
walk = []
for way in ("right", "down", "left", "left", "up", "up", "down", "down", "down", "down", "right"):
    pad(way)
    walk.append(marked())
assert walk == [2, 7, 6, 10, 5, 20, 5, 10, 15, 20, 16], walk
assert env.binding(HEADER, "PAD1") == slot(16)
env.soft(True, True)
assert env.context() is None, "the context button takes X back while the grid is up"
pad("close")
assert not grid.shown and env.binding(HEADER, "PAD1") is None and env.binding(HEADER, "PAD2") is None
assert env.context() == "INTERACTTARGET" and env.frame("KuroKitControllerContext")["paused"] is None
env.soft(False, False)
assert env.context() is None
pad("up")
assert grid.shown and marked() == 16, "the mark isn't where it was left"
print("10 ok: the grid: a press brings it up, the arrows walk it round the edges, B closes, X is the context's again")

# 11: A uses the marked slot and the grid is gone: targeting and emotes by a line of macro text; a window with a
# micro button is a click on it (in a fight too), one without is the game's own binding on A itself (never run by
# our code, which the game blocks for its protected windows), the grid closed by us after; an empty slot only closes
me, wave, window = (env.frame("KuroKitControllerPadButton%d" % n) for n in (16, 11, 1))
assert (me["type"], me["macrotext"]) == ("macro", "/target player") and me["useOnKeyDown"] is True
assert (wave["type"], wave["macrotext"]) == ("macro", "/wave") and window["type"] is None
assert a() == slot(16) and not grid.shown and env.context() is None and len(env.ran) == 0
pad("up")
for way in ("down", "right", "down", "up"):   # 16 -> 1 -> 2 -> 7 -> 2: slot 2 is the bags
    pad(way)
assert marked() == 2 and env.binding(HEADER, "PAD1") == "OPENALLBAGS"
assert header["pick5"] == header["fight5"] == slot(5), "a window with a micro button is its click, in a fight too"
book = env.frame("KuroKitControllerPadButton5")
assert (book["type"], book["macrotext"]) == ("macro", "/click SpellbookMicroButton")
assert a() == "OPENALLBAGS" and not grid.shown and env.context() is None, "the grid stays over the window"
assert len(env.ran) == 0, "a window's binding is run from addon code"
pad("up")
pad("down")
pad("down")   # 2 -> 7 -> 12 ... slot 9 is empty: two to the right of 7
pad("up")
pad("right")
pad("right")
assert marked() == 9 and env.binding(HEADER, "PAD1") == "CLICK %s:close" % HEADER
assert a() and not grid.shown and len(env.ran) == 0
print("11 ok: A uses the marked slot and closes the grid; a window is the game's binding; an empty slot only closes")

# 12: a slot gets a spell, an item, one of the game's own keys or nothing, kept for the class. One of the game's own
# keys is bound straight to A, our code closing the grid after; in a fight such a slot only closes
env.padset(9, "spell", 17)
env.padset(10, "action", "autorun")
env.padset(8, None, None)
env.padset(6, "item", 6948)
nine, six = env.frame("KuroKitControllerPadButton9"), env.frame("KuroKitControllerPadButton6")
assert (nine["type"], nine["spell"]) == ("spell", 17) and (six["type"], six["item"]) == ("item", "item:6948")
assert env.M.db.grid.PRIEST[9].id == 17 and env.M.db.grid.PRIEST[8] is None and env.M.db.pad is None
assert (header["pick9"], header["fight9"]) == (slot(9), slot(9))
assert (header["pick10"], header["fight10"]) == ("TOGGLEAUTORUN", "CLICK %s:close" % HEADER)
assert header["pick8"] == "CLICK %s:close" % HEADER
pad("up")
assert marked() == 9
pad("right")
assert env.binding(HEADER, "PAD1") == "TOGGLEAUTORUN"
assert a() == "TOGGLEAUTORUN" and not grid.shown and env.context() is None, "the grid stays after a game key"
pad("up")
env.fight(True)   # (a fight starts with the grid up: A by the fight's list)
assert grid.shown and env.binding(HEADER, "PAD1") == "CLICK %s:close" % HEADER
pad("left")
assert env.binding(HEADER, "PAD1") == slot(9)
pad("right")
env.fight(False)
assert grid.shown and env.binding(HEADER, "PAD1") == "TOGGLEAUTORUN" and env.context() is None
env.fight(True)
assert a() and not grid.shown and env.context() is None, "a close in a fight leaves A unbound"
env.fight(False)
print("12 ok: a slot takes a spell, an item, a key of the game's or nothing; a fight swaps what A may do")

# 13: left alone the grid closes by itself, counted from the last press, and not in a fight (it does after one)
pad("up")
env.later(4)
pad("left")
env.later(4)
assert grid.shown, "the grid closes while it is being walked"
env.later(3)
assert not grid.shown and env.binding(HEADER, "PAD1") is None and env.context() is None
pad("up")
env.fight(True)
env.later(10)
assert grid.shown, "closes in a fight (which our code may not)"
env.fight(False)
env.later(5)
assert grid.shown
env.later(2)
assert not grid.shown
env.hand(False)
print("13 ok: the grid left alone closes by itself, but not in a fight")

# 14: B. Alone it is the cancel button (with a trigger: its place of that layer, all along): a secure button of ours that stops a cast, and out of a
# fight the game's Escape while there is a window to close (a panel of the game's, or any window Escape closes) or
# a target to clear: never with neither, where Escape would open the game menu. In a fight it only stops a cast
CANCEL = "CLICK KuroKitControllerCancel:LeftButton"
stop = env.frame("KuroKitControllerCancel")
assert (stop["type"], stop["macrotext"], stop["useOnKeyDown"]) == ("macro", "/stopcasting", True)
env.hand(True)
env.special(False)
env.update(1)
def b_is():
    return dict(env.bars().items()).get("PAD2")
assert b_is() == CANCEL
env.panel(True)
env.update(1)
assert b_is() == "TOGGLEGAMEMENU" and dict(env.bars().items())["SHIFT-PAD2"] == S(191)
env.fight(True)
assert b_is() == CANCEL, "B is Escape in a fight"
env.update(1)
assert b_is() == CANCEL
env.fight(False)
assert b_is() == "TOGGLEGAMEMENU", "the window still open after the fight is forgotten"
env.panel(False)
env.update(0.01)   # (the very next frame: a second press must not be Escape still)
assert b_is() == CANCEL
env.special(True)
env.update(1)
assert b_is() == "TOGGLEGAMEMENU"
env.hand(False)
assert b_is() == CANCEL, "B stays Escape with the controller put down"
env.special(False)
env.hand(True)
env.target(True)
assert b_is() == "TOGGLEGAMEMENU", "B doesn't clear a target"
env.target(False)
assert b_is() == CANCEL, "B is Escape with nothing for it: the game menu"
# (a B given a slot of the bar for itself: Escape for a window only)
env.M.OnSlash(env.M, "set b 3")
assert b_is() == S(183) and dict(env.bars().items())["SHIFT-PAD2"] == S(187)
env.target(True)
assert b_is() == S(183), "a target makes a bar's B Escape"
env.panel(True)
env.update(1)
assert b_is() == "TOGGLEGAMEMENU" and dict(env.bars().items())["SHIFT-PAD2"] == S(187)
env.panel(False)
env.target(False)
env.update(1)
env.M.OnSlash(env.M, "set b none")
env.panel(True)
env.update(1)
assert b_is() == "TOGGLEGAMEMENU"
env.panel(False)
env.update(1)
assert b_is() is None, "a B given nothing gets something back"
env.M.OnSlash(env.M, "reset")
env.hand(False)
print("14 ok: B cancels: Escape for a window or a target out of a fight, else it only stops a cast")

# 15: a window open: the D-pad walks its buttons, A clicks the marked one and X right-clicks it (a secure button
# of the game's "click" kind, given the marked button), the context button stands aside; a fight or the window's
# closing gives the buttons back to the bars. A greyed-out button and one scrolled out of its list are passed over
NAV = "KuroKitControllerNav"
env.hand(True)
env.update(1)
assert env.binding(NAV, "PADDUP") is None and env.context() is None
win = env.window(lua.eval("""{ { "a", 120, 320, true }, { "b", 160, 320, true }, { "c", 200, 320, false },
    { "d", 240, 320, true }, { "e", 120, 270, true, true }, { "f", 160, 270, true, true },
    { "g", 120, 60, true, true }, { "close", 480, 340, true } }"""))
env.update(1)
click = env.frame("KuroKitControllerNavClick")
def at():
    return click["clickbutton"].label if click["clickbutton"] else None
assert env.binding(NAV, "PADDUP") == "CLICK KuroKitControllerNavMove:up"
assert env.binding(NAV, "PAD1") == "CLICK %sClick:LeftButton" % NAV
assert env.binding(NAV, "PAD3") == "CLICK %sClick:RightButton" % NAV
assert (click["type"], click["useOnKeyDown"]) == ("click", False) and env.context() is None
assert at() == "a" and win.buttons["a"].entered == 1, at()
move = env.frame("KuroKitControllerNavMove")
def go(way):
    move.OnClickScript(move, way, True)
    return at()
assert go("right") == "b" and win.buttons["a"].entered == 0 and win.buttons["b"].entered == 1
assert go("right") == "d", "a greyed-out button is walked onto"
assert go("right") == "close" and go("right") == "close"
assert go("left") == "d" and go("down") == "f", at()
assert go("left") == "e" and go("down") == "e", "a button scrolled out of its list is walked onto"
assert go("up") == "a"
env.fight(True)
assert env.binding(NAV, "PAD1") is None and click["clickbutton"] is None and env.context() is None
assert go("right") is None
env.fight(False)
env.update(1)
assert env.binding(NAV, "PAD1") is not None and at() == "a" and env.context() is None
# (the marked button gone: the nearest one left; the window closed: the bars' buttons again, at once)
win.buttons["a"].shown = False
env.update(0.01)
assert at() == "b", at()
assert env.tooltip() is not None
env.window(None)
win.shown = False
env.update(0.01)
assert env.binding(NAV, "PADDUP") is None and click["clickbutton"] is None and env.context() is None
assert env.tooltip() is None, "the closed window's tooltip is left up"
# (a pop-up question alone never takes the buttons; beside a window the mark goes to its last button, the "no")
ask = env.window(lua.eval('{ { "yes", 240, 300, true }, { "no", 360, 300, true } }'))
env.window(None)
env.named("StaticPopup1", ask)
env.update(1)
assert env.binding(NAV, "PAD1") is None and env.context() is None
shop = env.window(lua.eval('{ { "item", 120, 320, true } }'))
env.update(1)
assert env.binding(NAV, "PAD1") is not None and at() == "no", at()
assert go("left") == "yes"
env.named("StaticPopup1", None)
ask.shown = False
env.window(None)
shop.shown = False
env.update(1)
assert env.binding(NAV, "PAD1") is None
# (a window with a controller view of its own: left to its module)
quest = env.window(lua.eval('{ { "accept", 120, 320, true } }'))
env.named("QuestFrame", quest)
env.update(1)
assert env.binding(NAV, "PADDUP") is None and env.context() is None
env.named("QuestFrame", None)
env.update(1)
assert env.binding(NAV, "PADDUP") is not None
# (the macro pad's grid comes up over a window: the buttons are the grid's, and the walk's again after)
pad("up")
env.update(0.01)
assert env.binding(NAV, "PAD1") is None and env.binding(HEADER, "PAD1") is not None
pad("close")
env.update(1)
assert env.binding(NAV, "PAD1") is not None and env.context() is None
env.window(None)
quest.shown = False
env.update(1)
env.hand(False)
print("15 ok: an open window is walked with the D-pad, A and X click; a fight or closing it gives the bars back")

# 16: a thing out of the bags that waits for a place on the ground (a campfire: the circle). Out of a fight A is a
# click in the world, which places it, and B Escape, which lets go; a line on the screen says so; the walk over
# the open bag stands aside and comes back after. A fight gives A and B back at its start
PLACE = "KuroKitControllerPlace"
env.hand(True)
env.update(1)
assert env.cvars["GamePadCursorForTargeting"] == "0", "the game's own cursor would come up for the circle"
bag = env.window(lua.eval('{ { "campfire", 120, 320, true }, { "bread", 160, 320, true } }'))
env.update(1)
go("right")
assert env.binding(NAV, "PAD1") is not None and env.binding(PLACE, "PAD1") is None and at() == "bread"
env.aiming(True, True)
assert env.binding(PLACE, "PAD1") == "CAMERAORSELECTORMOVE" and env.binding(PLACE, "PAD2") == "TOGGLEGAMEMENU"
assert env.binding(NAV, "PAD1") is None, "A is still the bag button's click: the campfire is used again"
hint = env.frame(PLACE).hint
assert hint.shown and "place" in hint.text and "cancel" in hint.text, hint.text
env.update(1)                                # (a look later: still so, the walk still aside)
assert env.binding(PLACE, "PAD1") == "CAMERAORSELECTORMOVE" and env.binding(NAV, "PAD1") is None
env.aiming(False, True)                      # (placed, or let go)
assert env.binding(PLACE, "PAD1") is None and env.binding(PLACE, "PAD2") is None and not hint.shown
assert env.binding(NAV, "PAD1") is not None, "the walk over the bag didn't come back"
assert at() == "bread", "the mark came back somewhere else: " + str(at())
# (a game that doesn't say so: seen at the next look)
env.aiming(True, False)
assert env.binding(PLACE, "PAD1") is None
env.update(1)
assert env.binding(PLACE, "PAD1") == "CAMERAORSELECTORMOVE" and env.binding(NAV, "PAD1") is None
# (a fight starts with the circle up: A and B are the fight's; nothing is changed in it; seen again after it)
env.fight(True)
assert env.binding(PLACE, "PAD1") is None and not hint.shown
env.aiming(True, True)
assert env.binding(PLACE, "PAD1") is None
env.fight(False)
env.update(1)
assert env.binding(PLACE, "PAD1") == "CAMERAORSELECTORMOVE"
# (the controller put down: the mouse places it)
env.hand(False)
assert env.binding(PLACE, "PAD1") is None and not hint.shown
env.aiming(False, True)
env.window(None)
bag.shown = False
env.update(1)
print("16 ok: what waits for a place: A places it and B lets go, the walk over the bag aside; not in a fight")

# A game anew (the pretend game above is replaced by it).
env = make(src, pad_src, nav_src, bar_src, wheel_src)
said = lambda: " | ".join(env.printed.values())
last = lambda: list(env.printed.values())[-1]
def spots(place):
    look = env.look(place)
    return tuple(look[k].slot for k in (1, 2, 3, 4))
def up(place):
    look = env.look(place)
    return tuple(bool(look[k].shown) for k in (1, 2, 3, 4))

# 17: the bar is filled with the mouse: something on the cursor makes the empty small spots show; dropped (or
# clicked) on a spot it is placed in that spot's slot, which is the handheld's place itself: nothing is copied,
# and the keyboard's bars keep what they have. Dragged off with the game's pick-up modifier it is taken; a
# plain drag takes nothing. Never in a fight
env.quiet(1, "spell", 100)       # the keyboard's main bar 1
env.fire("PLAYER_LOGIN")
env.fire("PLAYER_ENTERING_WORLD")
env.hand(True)
assert spots(1) == (181, 185, 193, 201) and up(1) == (True, True, False, False), up(1)
env.cursor("spell")
env.barEvent("CURSOR_CHANGED")
assert up(1) == (True, True, True, True), "an empty small spot doesn't show for something to drop"
rt = env.look(1)[3].spot
rt.OnReceiveDragScript(rt)
assert env.slot(193) == "spell1" and env.look(1)[3].has and env.slot(1) == "spell100", env.slot(193)
env.barEvent("CURSOR_CHANGED")
assert up(1) == (True, True, True, False), up(1)
# (a click with a full cursor on a large spot: placed there, what was there comes onto the cursor)
env.cursor("item")
large = env.look(1)[1].spot
large.OnClickScript(large)
assert env.slot(181) == "item1", env.slot(181)
env.cursor(None)
# (what is used up shows how many are left)
assert env.look(1)[1].count == "5", env.look(1)[1].count
rt.OnDragStartScript(rt)
assert env.slot(193) == "spell1", "a plain drag took a spell off the bar"
env.keysHeld(False, True)
rt.OnDragStartScript(rt)
assert env.slot(193) is None and not env.look(1)[3].has
env.keysHeld(False, False)
env.cursor("spell")
env.combat(True)
rt.OnClickScript(rt)
assert env.slot(193) is None, "placed in a fight"
env.combat(False)
env.cursor(None)
env.barEvent("CURSOR_CHANGED")
# (a slot filled elsewhere, as on the handheld: shown at the bar's own event)
env.quiet(201, "spell", 7)
env.barEvent("ACTIONBAR_SLOT_CHANGED")
assert env.look(1)[4].has and up(1) == (True, True, False, True), up(1)
env.hand(False)
print("17 ok: the bar is filled with the mouse, slot by slot; the keyboard's bars keep what they have")

# 18: /kk controller arrange: the bar up on mouse and keyboard (the keyboard's bars out of sight meanwhile), the
# empty small spots shown, a plain drag takes a spell; again: done. Not with the game's gamepad interface on, and
# a fight ends it
main, bar = env.thing("MainActionBar"), env.frame("KuroKitControllerBar")
assert not bar.shown and main.alpha == 1
env.M.OnSlash(env.M, "arrange")
assert bar.shown and main.alpha == 0 and "stays up now" in last(), last()
assert up(2) == (True, True, True, True), up(2)
dpad = env.look(1)[4].spot
dpad.OnDragStartScript(dpad)
assert env.slot(201) is None, "a plain drag takes nothing while arranging"
env.cursor(None)
env.held(True, False)
assert spots(1) == (185, 181, 193, 201), "Shift doesn't show the left trigger's layer while arranging"
env.held(False, False)
env.M.OnSlash(env.M, "arrange")
assert not bar.shown and main.alpha == 1 and "done arranging" in last()
env.M.OnSlash(env.M, "arrange")
env.fight(True)
assert not bar.shown and main.alpha == 1, "a fight leaves the bar up on mouse and keyboard"
env.fight(False)
assert env.buttons["ActionButton1"].mouse is True
env.interface(True)
env.M.OnSlash(env.M, "arrange")
assert not bar.shown and "its own bars are the controller's" in last(), last()
env.interface(False)
env.M.OnSlash(env.M, "arrange reset")
assert env.M.db.bar is None and "where it stood" in last()
print("18 ok: /kk controller arrange keeps the bar up for the mouse; a fight ends it")

# 19: a swap in a fight: the bar and the fade at once, the buttons' mouse at the fight's end; Edit Mode: every
# bar as the game shows it
env.fight(True)
env.hand(True)
assert bar.shown and main.alpha == 0 and env.buttons["ActionButton1"].mouse is True
env.fight(False)
assert env.buttons["ActionButton1"].mouse is False
env.fight(True)
env.hand(False)
assert not bar.shown and main.alpha == 1 and env.buttons["ActionButton1"].mouse is False
env.fight(False)
assert env.buttons["ActionButton1"].mouse is True
env.hand(True)
env.editMode(True)
assert not bar.shown and main.alpha == 1 and env.buttons["ActionButton1"].mouse is True
env.editMode(False)
assert bar.shown and main.alpha == 0
env.hand(False)
print("19 ok: a swap in a fight: the mouse part waits for its end; Edit Mode shows every bar")

# 20: the same two as macros, for a place on a handheld's bars: made once by themselves (the mount's clicks our
# button; the buff's is empty, for the Buff Helper to write its offer into), not again after you deleted one; /kk controller macros makes what is missing; never in a fight
made = [(m[1], m[3]) for m in env.macros.values()]
assert made == [("KK Mount", "/click KuroKitControllerMount"), ("KK Buff", "")], made
assert any("made the macros KK Mount and KK Buff" in line for line in env.printed.values())
env.macros[1][1] = "Something else"
env.fire("PLAYER_ENTERING_WORLD")
assert len(env.macros) == 2, "a deleted macro came back by itself"
env.combat(True)
env.M.OnSlash(env.M, "macros")
assert len(env.macros) == 2 and "not in a fight" in list(env.printed.values())[-1]
env.combat(False)
env.M.OnSlash(env.M, "macros")
assert len(env.macros) == 3 and env.macros[3][1] == "KK Mount", len(env.macros)
assert "made the macro KK Mount" in list(env.printed.values())[-1], list(env.printed.values())[-1]
env.M.OnSlash(env.M, "macros")
assert len(env.macros) == 3 and "there already" in list(env.printed.values())[-1]
print("20 ok: the macros KK Mount and KK Buff are made once, and again only when asked")

# 21: the bar filled with the controller alone: in an open window (the spellbook) Y takes the marked spell, as a
# drag does; then every button that presses a spot puts it there (a trigger held: that layer's), B lets go, a
# line says so, the walk over the window and X stand aside. What lay on the spot is in hand next. Something the
# mouse picked up is the mouse's to drop; a spot that holds a wheel's macro keeps its press (the wheel takes it);
# a fight lets go of it
NAV, DROP = "KuroKitControllerNav", "KuroKitControllerDrop"
env.hand(True)
env.update(1)
book = env.window(lua.eval('{ { "smite", 120, 320, true }, { "heal", 160, 320, true } }'))
env.book(book.buttons["smite"], 5)
env.drags(book.buttons["heal"], "macro", "Heal them")
env.update(1)
click, move = env.frame("KuroKitControllerNavClick"), env.frame("KuroKitControllerNavMove")
assert env.binding(NAV, "PAD4") == "CLICK KuroKitControllerNavMove:take", env.binding(NAV, "PAD4")
assert click["clickbutton"].label == "smite"
move.OnClickScript(move, "take", True)
D = lambda slot: "CLICK KuroKitControllerDrop:%s" % slot
assert env.held_thing() == "spell1005", env.held_thing()
assert env.binding(DROP, "PADDLEFT") == D(181) and env.binding(DROP, "SHIFT-PADDLEFT") == D(185)
assert env.binding(DROP, "CTRL-SHIFT-PAD1") == D(208) and env.binding(DROP, "PAD3") == D(257)
assert env.binding(DROP, "PAD2") == D("cancel") and env.binding(DROP, "PAD1") is None, env.binding(DROP, "PAD1")
assert env.binding(NAV, "PAD1") is None and env.context() is None
hint = env.frame(DROP).hint
assert hint.shown and "Press the button it goes on" in hint.text and "let go" in hint.text, hint.text
drop = env.frame(DROP)
drop.OnClickScript(drop, "193", True)
assert env.slot(193) == "spell1005" and env.held_thing() is None
assert env.binding(DROP, "PADDLEFT") is None and not hint.shown
assert env.binding(NAV, "PAD1") is not None and click["clickbutton"].label == "smite", "the walk didn't come back"
# (onto a filled spot: what lay there is in hand next, still to be put down; B lets go of it)
move.OnClickScript(move, "right", True)
move.OnClickScript(move, "take", True)
assert env.held_thing() == "macroHeal them" and env.binding(DROP, "PADDLEFT") == D(181)
drop.OnClickScript(drop, "181", True)
assert env.slot(181) == "macroHeal them" and env.held_thing() == "item1", env.held_thing()
assert env.binding(DROP, "PADDLEFT") == D(181), "what came into hand can't be put down"
drop.OnClickScript(drop, "cancel", True)
assert env.held_thing() is None and env.binding(DROP, "PADDLEFT") is None
# (picked up with the mouse: the mouse's to drop)
env.cursor("spell")
env.fire("CURSOR_CHANGED")
assert env.binding(DROP, "PADDLEFT") is None and env.binding(NAV, "PAD1") is not None
env.cursor(None)
env.fire("CURSOR_CHANGED")
# (a spot that holds a wheel's macro: its press brings the wheel up, to take it there)
env.quiet(184, "macro", "KK Wheel 1")
move.OnClickScript(move, "left", True)
move.OnClickScript(move, "take", True)
assert env.binding(DROP, "PADDDOWN") is None and env.binding(DROP, "PADDRIGHT") == D(183)
# (a fight: let go of, the buttons the fight's)
env.fight(True)
assert env.held_thing() is None and env.binding(DROP, "PADDRIGHT") is None and not hint.shown
env.fight(False)
env.quiet(184, None, None)
env.window(None)
book.shown = False
env.update(1)
env.hand(False)
print("21 ok: Y takes a spell out of the spellbook and a button puts it on its spot; B lets go; not in a fight")

# 22: the macro wheels. A wheel's button (a job, or its macro's /click: one edge) brings the ring up and binds the
# right stick's directions and the D-pad (every layer) to the four aim buttons, B to closing; the stick is read on
# every frame (the state driver manager's pace at nothing meanwhile, and the camera's speeds); the last direction
# let go casts the pick. Two D-pad directions pick the slice between; the wheel's button again closes it. With
# something in hand the pick puts it on that slice; a fight makes a pick a cast again. Filled with the mouse too
WHEEL = "KuroKitWheel"
env.hand(True)
env.M.OnSlash(env.M, "set l1 wheel1")
assert env.bars()["PADLSHOULDER"] == "CLICK KuroKitWheel:1", env.bars()["PADLSHOULDER"]
head, sampler = env.frame(WHEEL), env.frame("KuroKitWheelSampler")
ring = env.frame("KuroKitWheelRing")
env.wheelSet(1, 3, "spell", 589)
assert (head["type1-3"], head["value1-3"]) == ("spell", "Spell 589") and head["type1-1"] is None
def press(n, down=True):
    env.snippet("self, button, down", head["_onclick"], head, str(n), down)
def aim(way, down):
    button = env.frame("KuroKitWheelAim%d" % way)
    return button, env.snippet("self, owner, button, down", button.wrap, button, head, "LeftButton", down)
def tick():
    env.snippet("self, newstate", sampler["_onstate-tick"], sampler, "tick")
press(1)
assert ring.shown and env.binding(WHEEL, "PADRSTICKRIGHT") == "CLICK KuroKitWheelAim2:LeftButton"
assert env.binding(WHEEL, "CTRL-SHIFT-PADDUP") == "CLICK KuroKitWheelAim1:LeftButton"
assert env.binding(WHEEL, "PAD2") == env.binding(WHEEL, "SHIFT-PAD2") == "CLICK KuroKitWheel:close"
assert env.binding(WHEEL, "PADLSHOULDER") == env.binding(WHEEL, "CTRL-SHIFT-PADRSHOULDER") == "CLICK KuroKitWheel:close"
assert env.driver.updatetime == 0 and head["pace"] == 0.2 and sampler["state-tick"] is None
assert (env.cvars.GamePadStickAxisButtons, env.cvars.GamePadCameraYawSpeed) == ("1", "1")
# (the camera stick caught: the sticks' four events come in the game's order, Left Right Movement Camera; once
# Movement has gone by a frame of ours keeps the rest, which is Camera; each frame anew)
passer, catcher = env.frame("KuroKitWheelPass"), env.frame("KuroKitWheelCatch")
assert passer.shown and not catcher.shown
passer.OnGamePadStickScript(passer, "Left", 0.5, 0)
passer.OnGamePadStickScript(passer, "Right", 1, 0)
assert not catcher.shown, "the walking stick's Movement would be caught too"
passer.OnGamePadStickScript(passer, "Movement", 0.5, 0)
assert catcher.shown
env.update(0.01)
assert not catcher.shown and passer.shown
passer.OnGamePadStickScript(passer, "Right", 1, 0)
assert catcher.shown, "standing still, the camera stick isn't caught"
env.update(0.01)
press(1, False)
assert ring.shown, "the release of the wheel's own button closed it"
env.stick(1, 0)
right, held = aim(2, True)
assert held is False and head["pick"] == 3, head["pick"]
env.stick(0.1, 0.9)
tick()
assert head["pick"] == 1 and sampler["state-tick"] is None, head["pick"]
env.stick(0.95, -0.1)
tick()
assert head["pick"] == 3
# (the look, the game's flyout's: the picked slice lit, the others not)
env.update(0.01)
lit = [bool(sl.glow.shown) for sl in env.wheel().Slices.values()]
assert lit == [False, False, True, False, False, False, False, False], lit
_, went = aim(2, False)
assert went is None and (right["type"], right["spell"]) == ("spell", "Spell 589"), right["spell"]
assert not ring.shown and env.binding(WHEEL, "PADRSTICKRIGHT") is None and env.driver.updatetime == 0.2
assert head["pace"] is None and env.cvars.GamePadStickAxisButtons == "0" and env.cvars.GamePadCameraYawSpeed == "1"
# (the ring gone with the stick still out: the camera stick stays caught until it is let go)
env.update(0.1)
assert passer.shown, "the camera swings round as the wheel closes"
env.stick(0, 0)
env.update(0.01)
assert not passer.shown and not catcher.shown
# (the D-pad, the stick let go: up and right together pick the slice between; an empty slice casts nothing)
env.stick(0, 0)
press(1)
aim(1, True)
aim(2, True)
assert head["pick"] == 2
assert aim(1, False)[1] is False and ring.shown
assert aim(2, False)[1] is False and ring.shown, "an empty slice closed the wheel"
press(1)
assert not ring.shown, "its own button again leaves the wheel up"
press(1, False)
# (a cancel while the stick still aims, with a shoulder: the wheel goes, and letting the stick go casts nothing)
press(1)
press(1, False)
env.stick(1, 0)
right, _ = aim(2, True)
right["type"] = None
assert head["pick"] == 3 and ring.shown
press("close")
assert not ring.shown and env.binding(WHEEL, "PADRSTICKRIGHT") is None
assert aim(2, False)[1] is False and right["type"] is None, "the pick was cast after a cancel"
env.stick(0, 0)
env.update(0.01)
# (a macro's /click, which may come as a release alone: the wheel comes up too)
press(2, False)
assert ring.shown and head["wheel"] == 2
press("close")
assert not ring.shown
# (something in hand: the pick puts it on that slice)
env.cursor("spell")
env.fire("CURSOR_CHANGED")
assert head["placing"] == 1
press(1)
env.stick(-1, 0)
aim(4, True)
_, went = aim(4, False)
assert went is False and env.held_thing() is None and head["type1-7"] == "spell", head["type1-7"]
assert "wheel 1, left: Spell 1" in list(env.printed.values())[-1], list(env.printed.values())[-1]
env.cursor("spell")
env.fire("CURSOR_CHANGED")
env.fight(True)
assert head["placing"] is None, "in a fight a pick would put the spell down, not cast"
env.fight(False)
env.cursor(None)
env.fire("CURSOR_CHANGED")
# (filled with the mouse: the wheel on the screen, its macro made; a drop, a right click empties)
env.M.OnSlash(env.M, "wheel 2")
assert ring.shown and head["wheel"] == 2 and env.cvars.GamePadStickAxisButtons == "0"
assert ["/click KuroKitWheel 2"] == [m[3] for m in env.macros.values() if m[1] == "KK Wheel 2"]
slices = env.wheel().Slices
env.cursor("item")
slices[4].OnReceiveDragScript(slices[4])
assert head["type2-4"] == "item" and head["value2-4"] == "item:1" and env.held_thing() is None
slices[4].OnClickScript(slices[4], "RightButton")
assert head["type2-4"] is None
env.M.OnSlash(env.M, "wheel 2")
assert not ring.shown
env.M.OnSlash(env.M, "wheel")
assert any("wheel 1: right = Spell 589, left = Spell 1" in line for line in env.printed.values())
env.M.OnSlash(env.M, "set l1 default")
env.hand(False)
print("22 ok: the macro wheels: the stick or the D-pad picks, letting go casts; what is in hand goes on a slice")

# 23: a scrolling list in a window (a trainer's spells): at the last row in sight the D-pad scrolls the list a row
# and the mark goes onto that row; at the list's end it leaves the list as ever. Both kinds: the game's list of rows
# (frames only for the rows in sight) and a plain scroll frame
env.hand(True)
env.update(1)
spec = '{ { "top", 120, 340, true }, { "e", 120, 250, true, true }, { "g", 120, 60, true, true }, { "train", 480, 40, true } }'
win = env.window(lua.eval(spec))
lst, rows_ = win.kids[1], lua.eval("{ { i = 1 }, { i = 2 } }")
lua.eval("""function(list, e, g, rows)
    list.FindElementDataIndex = function(_, data) return data.i end
    list.FindElementData = function(_, i) return rows[i] end
    list.ScrollToElementDataIndex = function(_, i)
        list.scrolled = i
        if i == 2 then e.cy, g.cy = 400, 200 else e.cy, g.cy = 250, 60 end
    end
    list.FindFrame = function(_, data) return data == rows[1] and e or g end
    e.GetElementData = function() return rows[1] end
    g.GetElementData = function() return rows[2] end
    e.owner, g.owner = list, list
end""")(lst, win.buttons["e"], win.buttons["g"], rows_)
env.update(1)
click, move = env.frame("KuroKitControllerNavClick"), env.frame("KuroKitControllerNavMove")
def at():
    return click["clickbutton"].label if click["clickbutton"] else None
def go(way):
    move.OnClickScript(move, way, True)
    return at()
assert at() == "top" and go("down") == "e", at()
assert go("down") == "g" and lst.scrolled == 2, "the list didn't scroll to its next row: " + str(at())
assert go("down") == "train", "the list's end doesn't lead out of it"
assert go("up") == "g" and go("up") == "e" and lst.scrolled == 1, at()
env.window(None)
win.shown = False
env.update(1)
# (a plain scroll frame: scrolled by the marked row's height, as far as it goes)
win = env.window(lua.eval(spec))
lst = win.kids[1]
lua.eval("""function(list, e, g)
    list.at = 0
    list.GetVerticalScroll = function() return list.at end
    list.GetVerticalScrollRange = function() return 40 end
    list.SetVerticalScroll = function(_, v) list.at = v e.cy, g.cy = 250 + v, 60 + v end
    e.owner, g.owner = list, list
end""")(lst, win.buttons["e"], win.buttons["g"])
env.update(1)
assert go("down") == "e" and go("down") == "g" and lst.at == 40, (at(), lst.at)
assert go("down") == "train", at()
env.window(None)
win.shown = False
env.update(1)
env.hand(False)
print("23 ok: the D-pad scrolls a window's list a row at its edge, and leaves it at its end")

# 24: Start: a tap opens the bags (the release goes through to the button's macro), held it brings the menu wheel
# up (the manager's ticks at the hold pace counted) and its release is nothing; Start again closes it. The menu
# wheel's slices are the windows' micro buttons (a click, in a fight too) and the target's menu (inspect)
env.hand(True)
assert env.bars()["PADFORWARD"] == "CLICK KuroKitWheelStart:LeftButton", env.bars()["PADFORWARD"]
head, sampler, ring = env.frame(WHEEL), env.frame("KuroKitWheelSampler"), env.frame("KuroKitWheelRing")
start = env.frame("KuroKitWheelStart")
assert (start["type"], start["macrotext"]) == ("macro", "/run ToggleAllBags()")
def starting(down):
    return env.snippet("self, owner, button, down", start.wrap, start, head, "LeftButton", down)
def tick():
    env.snippet("self, newstate", sampler["_onstate-tick"], sampler, "tick")
assert not ring.shown
assert starting(True) is False and head["holding"] == 0 and env.driver.updatetime == 0.05
tick()
tick()
assert starting(False) is not False and head["holding"] is None and not ring.shown, "a tap didn't open the bags"
tick()
assert env.driver.updatetime == 0.2 and head["pace"] is None, "the manager's pace isn't back after a tap"
assert starting(True) is False
for _ in range(6):
    tick()
assert ring.shown and head["wheel"] == 5 and head["holding"] is None, "held, the menu wheel didn't come up"
assert env.binding(WHEEL, "PADRSTICKUP") == "CLICK KuroKitWheelAim1:LeftButton"
assert starting(False) is False, "the hold's release opened the bags"
assert starting(True) is False and not ring.shown, "Start again doesn't close the menu wheel"
starting(False)
tick()
assert (head["type5-1"], head["field5-1"], head["value5-1"]) == ("macro", "macrotext", "/click CharacterMicroButton")
assert (head["type5-3"], head["field5-3"], head["value5-3"]) == ("togglemenu", "unit", "target")
assert head["value5-5"] == "/click KuroKitControllerGameMenu", head["value5-5"]
inspect = env.frame("KuroKitControllerInspect")
assert (inspect["type"], inspect["unit"]) == ("togglemenu", "target")
env.hand(False)
print("24 ok: Start: a tap opens the bags, held the menu wheel comes up; its slices are windows and inspect")
