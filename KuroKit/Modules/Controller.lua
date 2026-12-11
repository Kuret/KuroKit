-- Controller: play with a controller on your own interface, the game's gamepad interface off. The controller
-- has a bar of its own (Modules/ControllerBar.lua), shown in place of the keyboard's bars while it is in hand:
-- press a key of the keyboard and the keyboard's bars are back (the mouse alone changes nothing: it is how
-- spells are dragged onto the controller's bar).
-- The keyboard's bars are the keyboard's alone: nothing of the controller's lies on them.
--   * eight places a layer: the D-pad left, up, right, down and X, Y, B, A, in that order (the shape of the
--     game's own gamepad bars, and of DS Forever's on a handheld)
--   * four layers: no trigger, the left trigger, the right trigger, both. The triggers are Shift and Ctrl to
--     the game (its own "emulate modifier" settings); both triggers are one layer whichever is held first
--   * the same spells as on the handheld: the game keeps the actions of its gamepad bars in action slots of
--     their own, with your character, and the controller's bar presses and shows those very slots. What you
--     place here is there on the handheld, and the other way round, with nothing to copy
--   * without a trigger the face buttons have jobs, as they have in the game's gamepad interface: A jumps, B
--     cancels, X is the context button: interact when something to interact with is in reach (loot, talk, pick
--     up), sit down or stand up beside a campfire, a spell of its own otherwise; Y is a spell of its own. Those
--     two spells are this interface's alone: the game has no slot for them (on a handheld DS Forever's "In
--     combat" X and Y are their like)
--   * LT+LB clicks the Buff Helper offer and RT+RB summons a random favorite mount directly: chords the game's
--     gamepad bars have no places for. A handheld has no such chords to give out (DS Forever: places and the
--     stick clicks only), so the same two are also macros of ours to put on a place there, "KK Buff" and
--     "KK Mount" (made once; /kk controller macros makes them again)
--   * LB targets the nearest friend and RB the nearest enemy (what a tap of them is in the game's gamepad
--     interface), R3 the nearest enemy too, L3 is autorun, View / Back opens the map
-- Nothing is written to your key bindings: these are override bindings of ours, there while this module is on
-- and the controller is switched on in the game.
-- The swap: from the first press of a controller button its bar is up and every action bar of the keyboard's
-- (the main bar, bottom left and right, the side bars and Edit Mode's three more) is out of sight: faded to
-- nothing, their buttons deaf to the mouse. It stays so until a key of the keyboard is pressed: the mouse may
-- be used meanwhile, to drag spells onto the controller's bar. Never in Edit Mode.
-- /kk controller arrange keeps the controller's bar up on the keyboard too (a drag takes a spell off it then).
-- Filling it with the controller alone: in an open window Y takes what the mark is on (a spell in the
-- spellbook, a thing in the bags, a macro), as a drag with the mouse does; then the button it is to go on, with
-- a trigger held for that layer, puts it there, and B lets go of it. What lay there is in hand next.
-- Macro wheels (Modules/ControllerWheel.lua): four wheels of eight spells for what is seldom needed. A wheel's
-- button brings it up, the right stick (or the D-pad) picks a slice, letting go casts it. Its button is a job
-- (wheel1-wheel4, given as any job: /kk controller set <button> wheel1) or its macro on a spot of the bar
-- (KK Wheel 1-4); /kk controller wheel <1-4> shows one to fill with the mouse, and with something in hand a
-- wheel's pick puts it on that slice.
--
-- Two layouts (the setting "Controller"; "Automatic" is the Steam Controller's unless the game names a
-- PlayStation or Nintendo controller: through Steam Input the game sees an Xbox pad, or none it can name, so
-- there is no telling a Steam Controller from the real thing). The same shape, and:
--   * Steam Controller: what a plain controller hasn't got, on top of it. The grips are four more buttons, shown
--     between the D-pad and the face buttons: L5 casts the Buff Helper offer and R5 summons a random favorite
--     mount; L4 and R4 are two more spells, slots of this interface's own as X's and Y's are.
--     B cancels: it stops your cast, and out of a fight it is Escape while
--     there is a window to close or a target to clear (never the game menu: that is the menu wheel's). The left
--     trackpad's four clicks are the macro pad
--     (Modules/ControllerPad.lua): a grid of twenty actions of your choice, walked through with them. The
--     right trackpad is the mouse: while this layout is on, the mouse moving or clicking doesn't count as
--     "back on mouse and keyboard" (a key does).
--     The game can't read the grips and trackpads by itself: its controller library (SDL 2) knows the first
--     Steam Controller and the Deck, not this one, and a remapper's stand-in (Steam Input, SteamlessController)
--     is an Xbox pad, which has neither. So they are keys, given out once in the remapper: the grips
--     L4 R4 L5 R5 as F9-F12 (or F13-F16, Steam Input's usual ones for a Deck, which the game on Windows is
--     said not to take as keys at all), the trackpad's clicks up right down left as F5-F8.
--   * any other controller: the shape alone.
-- Both: Start pressed and let go opens the bags; Start held brings up the menu wheel (Modules/ControllerWheel.lua:
-- the game's windows, the game menu with its settings, inspect, as the game's own gamepad menu radial), the job
-- "start". B cancels: it stops a cast and, with something to close or clear, is Escape.
-- Both: while a window is open B alone is Escape, so B closes it: looked for a few times a second out of a
-- fight (the game's panels, the game menu, the loot window, and every window Escape closes: UISpecialFrames);
-- in a fight B is the cancel that stops a cast (or what you gave it).
-- And while a window is open the D-pad walks its buttons, A clicks and X right-clicks (Modules/ControllerNav.lua).
-- A thing that waits for a place on the ground (a campfire out of the bags: the circle): A places it, B lets go.
-- Any button can be given something else: /kk controller set <button> <1-8 | job | job+place | own | none |
-- default> (a place of the layers: 1-4 the D-pad's, 5 X's, 6 Y's, 7 B's, 8 A's; a job such as "enemy" or
-- "bags"; a binding command of the game; a job alone and a place with a trigger: "cancel+7"; "own", for a grip:
-- a spell slot of its own), kept per layout;
-- /kk controller buttons lists the buttons, what each does and the jobs there are; /kk controller reset.
-- The jobs pad1-pad4 make any four buttons the macro pad's (up, right, down, left).
-- Windows (a vendor, a quest, the bags), on a controller without a mouse of its own: the game's own controller
-- cursor, switched on by the game as a window opens (its setting GamePadCursorAutoEnable, ours while we bind):
-- the right stick moves the pointer, A is the left click and B the right one, until the window is closed.
-- With that setting on, the game's Escape with nothing to close switches that pointer on instead of opening the
-- game menu, and A is a click from then on (B is Escape only with something to close). On the Steam
-- Controller, whose right trackpad is the mouse, the setting is off.
--
-- How: SetOverrideBinding from a frame of ours, out of combat (the bindings stand through combat); a place is
-- bound to the click of the secure button that presses its slot. The context
-- button: out of combat its binding follows what is in reach (PLAYER_SOFT_INTERACT_CHANGED, and a look five
-- times a second while there is something to interact with or a campfire by); in combat a secure state handler
-- swaps it by the macro condition [@softinteract,exists], with the soft interact range shortened for the fight
-- so that "there" means "in reach". The swap: the controller's bar is plain frames (shown and hidden at any
-- time); the keyboard's bars are faded with SetAlpha (theirs to call in a fight too), their buttons' mouse is
-- switched off and on out of combat only (a swap in a fight: that part waits for its end).
-- Stands aside while the game's gamepad interface is on (its own bindings and bars rule then).
-- /kk controller: what it sees and binds; /kk controller keys: names every key and button you press for half
-- a minute (to see what the grips and trackpads send); /kk controller raw: every controller the game has, and
-- for half a minute each of their raw buttons and axes as you use it (a button the game gets but has no name
-- for shows there); /kk controller buffs: your buffs by name (a campfire's); /kk controller slots: what the
-- game's own gamepad bars hold (their storage slots: where DS Forever keeps your spells on a handheld);
-- /kk controller arrange: the controller's bar up on mouse and keyboard, to fill it (again: done; arrange
-- reset: the bar back where it stood before you moved it); /kk controller wheel: what the macro wheels hold
-- (wheel <1-4>: that wheel on the screen, to fill).
-- Cost: nothing while no controller is switched on; with one, events only, and that five-a-second look while
-- something to interact with is by (the bar's own cost: Modules/ControllerBar.lua).
local _, ns = ...

local M = ns:NewModule("Controller", {
    title = "Controller",
    group = "Controller",
    desc = "Play with a controller on your own interface (the game's gamepad interface off). The controller "
        .. "has a bar of its own, shown in place of the keyboard's bars while you hold it: the D-pad's four "
        .. "spells as a cross, X Y B A as a diamond, each with its left trigger, right trigger and both triggers "
        .. "spell in small beside it (hold a trigger and its layer takes the large spots). Touch the keyboard "
        .. "and your own bars are back. Its spells are the game's own gamepad slots, so a handheld has the same "
        .. "ones on the same buttons. Drag spells onto it with the mouse, or use the controller alone: in the "
        .. "spellbook Y takes the marked spell, then press the button it goes on. Four macro wheels hold what "
        .. "you seldom need: a wheel's button brings it up, the right stick picks, letting go casts. "
        .. "Without a trigger A jumps, B cancels, X is a context button (interact, sit by a campfire, else its "
        .. "spell) and Y is a spell. LB and RB target the nearest friend and enemy; LT+LB casts the Buff "
        .. "Helper offer and RT+RB summons a random favorite mount (for a handheld, where those have to lie on a "
        .. "place: the macros KK Buff and KK Mount do the same). In an open window the D-pad walks its "
        .. "buttons, A clicks, X right-clicks and B closes it. "
        .. "The left trackpad is a macro pad: a grid of twenty actions of your choice to walk through. "
        .. "/kk controller buttons lists what each button does; /kk controller set gives one something else.",
    defaults = { layout = "auto" },
    options = {
        { type = "dropdown", key = "layout", name = "Controller",
          tooltip = "Which buttons there are to give out. The Steam Controller's layout uses its grips and "
              .. "trackpads, as the keys Steam Input sends for them (/kk controller names them).",
          values = {
              { "auto", "Automatic", "The Steam Controller's layout, unless the game names a PlayStation or "
                  .. "Nintendo controller." },
              { "steam", "Steam Controller", "Its grips L5 and R5 as the buff offer and the mount, L4 and R4 "
                  .. "as two more spells, the left trackpad as the macro pad, the right one as the mouse." },
              { "standard", "Other controller", "The D-pad and the face buttons." },
          } },
        { type = "button", name = "Macro pad", text = "Set up",
          tooltip = "A grid of twenty actions on the left trackpad: a press brings it up, the arrows move the "
              .. "mark, A uses the slot. Spells, items, macros, windows, emotes and more.",
          onClick = function() if ns.ControllerPad then ns.ControllerPad.Config() end end },
        { type = "button", name = "Controller bar", text = "Arrange",
          tooltip = "Keeps the controller's bar up while you use the mouse and keyboard, so that you can drag "
              .. "spells onto it. Click again when done (/kk controller arrange).",
          onClick = function() ns:GetModule("Controller"):OnSlash("arrange") end },
        { type = "button", name = "Macro wheels", text = "Set up",
          tooltip = "Four wheels of eight spells, items or macros for what you seldom need. Shows a wheel to "
              .. "drop them on, and makes its macro (KK Wheel 1) to put on a spot of the controller's bar; or "
              .. "give a wheel a button of its own: /kk controller set <button> wheel1.",
          onClick = function() ns:GetModule("Controller"):OnSlash("wheel 1") end },
    },
})

local MODS = { "", "SHIFT-", "CTRL-", "CTRL-SHIFT-" }   -- the layers: none, left trigger, right trigger, both
local OTHER_MAKERS = { [0x054C] = true, [0x057E] = true }   -- Sony, Nintendo: never Steam Input's stand-in
-- The game's settings while we bind (what they were is kept, and put back when we don't): the triggers as
-- Shift and Ctrl, and the game's own cursor for windows, its clicks on A and B (not on a trigger of ours).
-- That cursor not for what waits for a place (GamePadCursorForTargeting, on by itself in a fresh game): the
-- circle stays where you aim, a spell of the bars is placed by its own button a second time, and a thing out
-- of the bags by A (below).
local CVARS = {
    GamePadEmulateShift = "PADLTRIGGER", GamePadEmulateCtrl = "PADRTRIGGER", GamePadEmulateAlt = "none",
    GamePadCursorAutoEnable = "1", GamePadCursorLeftClick = "PAD1", GamePadCursorRightClick = "PAD2",
    GamePadCursorForTargeting = "0",
}
local COMBAT_REACH = "8"       -- SoftTargetInteractRange in combat (yards): "there" as good as "in reach"
local LOOK = 0.2               -- seconds between looks at what is in reach
-- A campfire by, as far as the game tells: a buff on you whose name has one of these in it (lower case).
local CAMPFIRE = { "campfire", "cozy fire", "bonfire" }

-- A layout: the controller's buttons (id: its name for /kk controller set; the keys that press it; where the
-- game has no picture of it, a short name and maybe the picture of a direction; a grip: where it stands between
-- the bar's groups (its column, its row) and which slot of our own is its), what each does unless you gave
-- it something else (a number: that place of each layer; a word: a job of JOBS, or "own": its own slot;
-- { job, place }: the job alone and the place with a trigger), and the keyboard keys that count as the
-- controller's (a remapper sends them for buttons the game's own controller support doesn't know).
-- The places are those of the game's own gamepad bars (Blizzard_GamepadActionBars: 1-4 the D-pad left, up,
-- right, down; 5-8 X Y B A, which without a trigger are its interact, inspect, back and jump).
local LAYOUTS = {
    steam = {
        name = "Steam Controller",
        buttons = {
            { id = "X", keys = { "PAD3" } }, { id = "Y", keys = { "PAD4" } }, { id = "B", keys = { "PAD2" } },
            { id = "L1", keys = { "PADLSHOULDER" } }, { id = "R1", keys = { "PADRSHOULDER" } },
            -- (the grips: the game's paddles, as its controller library numbers them (1 and 3 right, 2 and 4
            -- left, the upper one first); F9-F12 for a remapper, keys every keyboard has; F13-F16, Steam
            -- Input's usual ones for a Deck's grips, where the game takes them)
            { id = "R4", keys = { "PADPADDLE1", "F10", "F14" }, name = "R4", grip = { 2, 1 }, own = 4 },
            { id = "R5", keys = { "PADPADDLE3", "F12", "F16" }, name = "R5", grip = { 2, 2 }, own = 6 },
            { id = "L4", keys = { "PADPADDLE2", "F9", "F13" }, name = "L4", grip = { 1, 1 }, own = 3 },
            { id = "L5", keys = { "PADPADDLE4", "F11", "F15" }, name = "L5", grip = { 1, 2 }, own = 5 },
            { id = "LEFT", keys = { "PADDLEFT" } }, { id = "UP", keys = { "PADDUP" } },
            { id = "RIGHT", keys = { "PADDRIGHT" } }, { id = "DOWN", keys = { "PADDDOWN" } },
            -- (the left trackpad's four clicks, as the keys a remapper sends for them)
            { id = "TLEFT", keys = { "F8" }, name = "T", picture = "PADDLEFT" },
            { id = "TUP", keys = { "F5" }, name = "T", picture = "PADDUP" },
            { id = "TRIGHT", keys = { "F6" }, name = "T", picture = "PADDRIGHT" },
            { id = "TDOWN", keys = { "F7" }, name = "T", picture = "PADDDOWN" },
            { id = "L3", keys = { "PADLSTICK" } }, { id = "R3", keys = { "PADRSTICK" } },
            { id = "VIEW", keys = { "PADBACK" } }, { id = "MENU", keys = { "PADFORWARD" } },
        },
        does = {
            LEFT = 1, UP = 2, RIGHT = 3, DOWN = 4, X = 5, Y = 6, B = { "cancel", 7 },
            L1 = "friend", R1 = "enemy", L4 = "own", R4 = "own", L5 = "buff", R5 = "mount",
            TUP = "pad1", TRIGHT = "pad2", TDOWN = "pad3", TLEFT = "pad4",
            L3 = "autorun", R3 = "enemy", VIEW = "map", MENU = "start",
        },
        owned = { F5 = true, F6 = true, F7 = true, F8 = true, F9 = true, F10 = true, F11 = true, F12 = true,
            F13 = true, F14 = true, F15 = true, F16 = true },
        mouse = true,
    },
    standard = {
        name = "controller",
        buttons = {
            { id = "X", keys = { "PAD3" } }, { id = "Y", keys = { "PAD4" } }, { id = "B", keys = { "PAD2" } },
            { id = "L1", keys = { "PADLSHOULDER" } }, { id = "R1", keys = { "PADRSHOULDER" } },
            { id = "LEFT", keys = { "PADDLEFT" } }, { id = "UP", keys = { "PADDUP" } },
            { id = "RIGHT", keys = { "PADDRIGHT" } }, { id = "DOWN", keys = { "PADDDOWN" } },
            { id = "L3", keys = { "PADLSTICK" } }, { id = "R3", keys = { "PADRSTICK" } },
            { id = "VIEW", keys = { "PADBACK" } }, { id = "MENU", keys = { "PADFORWARD" } },
        },
        does = { LEFT = 1, UP = 2, RIGHT = 3, DOWN = 4, X = 5, Y = 6, B = { "cancel", 7 },
            L1 = "friend", R1 = "enemy", L3 = "autorun", R3 = "enemy", VIEW = "map", MENU = "start" },
        owned = {},
    },
}

-- The jobs a button can have besides a slot of the bars: a word -> the game's binding command.
local JOBS = {
    buff = "CLICK KuroKitBuffButton:LeftButton", mount = "CLICK KuroKitControllerMount:LeftButton",
    enemy = "TARGETNEARESTENEMY", prevenemy = "TARGETPREVIOUSENEMY", friend = "TARGETNEARESTFRIEND",
    prevfriend = "TARGETPREVIOUSFRIEND", self = "TARGETSELF", last = "TARGETLASTTARGET", assist = "ASSISTTARGET",
    party1 = "TARGETPARTYMEMBER1", party2 = "TARGETPARTYMEMBER2", party3 = "TARGETPARTYMEMBER3",
    party4 = "TARGETPARTYMEMBER4", petattack = "PETATTACK", autorun = "TOGGLEAUTORUN", bags = "OPENALLBAGS",
    map = "TOGGLEWORLDMAP", menu = "TOGGLEGAMEMENU", character = "TOGGLECHARACTER0", spellbook = "TOGGLESPELLBOOK",
    talents = "TOGGLETALENTS", quests = "TOGGLEQUESTLOG", social = "TOGGLESOCIAL",
    -- (cancel: a secure button of ours that stops your cast; Escape while there is something for it, see
    -- CancelApply)
    cancel = "CLICK KuroKitControllerCancel:LeftButton",
    -- (the macro pad's four buttons: up, right, down, left; Modules/ControllerPad.lua)
    pad1 = "CLICK KuroKitControllerPad:up", pad2 = "CLICK KuroKitControllerPad:right",
    pad3 = "CLICK KuroKitControllerPad:down", pad4 = "CLICK KuroKitControllerPad:left",
    -- (the macro wheels' buttons; Modules/ControllerWheel.lua)
    wheel1 = "CLICK KuroKitWheel:1", wheel2 = "CLICK KuroKitWheel:2", wheel3 = "CLICK KuroKitWheel:3",
    wheel4 = "CLICK KuroKitWheel:4", menuwheel = "CLICK KuroKitWheel:5",
    -- (Start's: pressed and let go, the bags; held, the menu wheel)
    start = "CLICK KuroKitWheelStart:LeftButton",
    -- (your target's menu, as the game's gamepad interface's inspect; Modules/ControllerPad.lua)
    inspect = "CLICK KuroKitControllerInspect:LeftButton",
}
local PAD = { pad1 = 1, pad2 = 2, pad3 = 3, pad4 = 4 }
-- The places' and the layers' names, as /kk controller slots says them.
local PLACES = { "left", "up", "right", "down", "X", "Y", "B", "A" }
local BAR = { "", "LT+", "RT+", "LT+RT+" }
-- Chords that are no place of the bars: [button id] = { [layer] = job } (not for a button you gave a slot).
local CHORDS = { L1 = { [2] = "buff" }, R1 = { [3] = "mount" } }
-- The same two for a handheld, as macros to put on a place there (the buttons they click are ours).
local MACROS = {
    { name = "KK Mount", icon = "Ability_Mount_RidingHorse", body = "/click KuroKitControllerMount" },
    -- (its text is the Buff Helper's to write: the offer itself, see WriteMacro there)
    { name = "KK Buff", icon = "INV_Misc_QuestionMark", body = "" },
}

-- The keyboard's action bars, out of sight while the controller's bar is up: a frame -> its buttons' names.
-- (The stance and the pet bar stay: they are no spells of the keyboard's keys.)
local KEY_BARS = { MainActionBar = "ActionButton", MultiBarBottomLeft = "MultiBarBottomLeftButton",
    MultiBarBottomRight = "MultiBarBottomRightButton", MultiBarRight = "MultiBarRightButton",
    MultiBarLeft = "MultiBarLeftButton", MultiBar5 = "MultiBar5Button", MultiBar6 = "MultiBar6Button",
    MultiBar7 = "MultiBar7Button" }
-- What can be put on a spot of the controller's bar, as the game names it in hand.
local DROPS = { spell = true, item = true, macro = true, petaction = true, mount = true, companion = true,
    flyout = true, equipmentset = true }
-- The places that have no slot of the game's without a trigger, and get one of ours: X's and Y's (the number:
-- which of our own slots, Modules/ControllerBar.lua's Own; a grip's is in its layout).
local OWN = { [5] = 1, [6] = 2 }
-- What X does now, as the bar says it over X's spell.
local NOTES = { INTERACTTARGET = "interact", SITORSTAND = "sit" }

local binder, context            -- the frames that own the bindings: the bars' and fixed ones, the context button's
local plan = {}                  -- what is bound now (see Plan)
local barsOut = false            -- the controller's bar is up, the keyboard's bars out of sight
local inHand = false             -- a controller button was pressed, and no key of the keyboard since
local arranging = false          -- the controller's bar stays up on mouse and keyboard (/kk controller arrange)
local editMode = false           -- Edit Mode is open: every bar as the game shows it
local contextNow                 -- the context button's command as last bound out of combat
local looker                     -- the frame that looks at what is in reach
local campfire = false           -- a campfire's buff on you, as last read (when your buffs changed)
local cancelNow = false          -- B is Escape now (a window is open)
local closer                     -- the frame that looks for open windows
local placing = false            -- A is a click in the world now (something waits for a place)
local placer                     -- the frame that owns that binding, and the line that says so
local taken = false              -- what is in hand was taken with the controller (Y in an open window)
local dropping = false           -- the bar's buttons put it on their spots now
local dropper                    -- the button that does so: the owner of those bindings and of the line that says so

local function Secret(v) return issecretvalue and issecretvalue(v) end

---------------------------------------------------------------------------
-- Which controller, and whether we bind at all
---------------------------------------------------------------------------
-- Every controller the game tells of: { id, state (its raw state: name, maker, buttons, axes), active }.
local function Devices()
    local list = {}
    if not (C_GamePad and C_GamePad.GetDeviceRawState) then return list end
    local function Ask(fn) if fn then return pcall(fn) end end
    local okActive, active = Ask(C_GamePad.GetActiveDeviceID)
    local ids = {}
    local okAll, all = Ask(C_GamePad.GetAllDeviceIDs)
    if okAll and type(all) == "table" then
        for _, id in ipairs(all) do ids[#ids + 1] = id end
    end
    if #ids == 0 and okActive and type(active) == "number" then ids[1] = active end
    for _, id in ipairs(ids) do
        local ok, state = pcall(C_GamePad.GetDeviceRawState, id)
        if ok and type(state) == "table" then
            list[#list + 1] = { id = id, state = state, active = okActive and id == active }
        end
    end
    return list
end

-- The controller in hand, by the game's own name for it (nil: none it tells of).
local function Device()
    local list = Devices()
    for _, device in ipairs(list) do
        if device.active then return device.state end
    end
    return list[1] and list[1].state
end

local function Layout()
    local want = M.db.layout
    if want == "steam" or want == "standard" then return LAYOUTS[want], want end
    local device = Device()
    if device and not Secret(device.vendorID) and OTHER_MAKERS[device.vendorID] then
        return LAYOUTS.standard, "standard"
    end
    return LAYOUTS.steam, "steam"
end

-- Ours to bind: the controller switched on in the game, its own gamepad interface off.
local function Active()
    return ns:IsModuleEnabled("Controller") and ns.PadEnabled() and not ns.PadInterface()
end

---------------------------------------------------------------------------
-- The plan: what each button, alone and with the triggers, is to do
---------------------------------------------------------------------------
-- custom: what you gave a button yourself, { [id] = a place's number, a job or command, { job, place }, or
-- false for nothing }.
-- -> { binds = { { chord, command } }, does = { [id] = what it does now },
--      pad = { [direction] = the keys of that pad button },
--      cancel = { [B's key] = its command, or false for none },
--      slots = { [layer] = { [place 1-8] = the action slot that is that place } },
--      presses = { [slot] = true: bound, so its secure button has to be there },
--      heads = { [place] = the button that presses it: { key, name, picture } }: the places there are to show,
--      jobs = { [place] = the job its button has without a trigger, in place of a slot },
--      grips = { { name, at, slot or job } }: the grips to show,
--      drops = { { chord, slot } }: every chord that presses a spot, and that spot's slot,
--      usable = whether there is a slot to press at all (the game has storage for its gamepad bars) }
-- What a button is given, taken apart: -> its job (a word of JOBS or a command; nil for none), its place of
-- the layers (nil for none). Both: the job alone, the place with a trigger.
local function Parts(what)
    if type(what) == "number" then return nil, what end
    if type(what) == "table" then return what[1], what[2] end
    return what or nil, nil
end

-- A place of a layer -> its action slot: the game's own gamepad slot, or where it has none one of ours (X's
-- and Y's without a trigger); nil for none (B's and A's without a trigger).
local function Place(layer, place)
    local Bar = ns.ControllerBar
    if not Bar or place < 1 or place > #PLACES then return nil end
    return Bar.Slot(layer, place) or (layer == 1 and OWN[place] and Bar.Own(OWN[place])) or nil
end

local function Plan(layout, custom, buffEnabled)
    local Bar = ns.ControllerBar
    local out = { binds = {}, does = {}, pad = {}, slots = { {}, {}, {}, {} }, presses = {}, heads = {}, jobs = {},
        grips = {}, drops = {} }
    for m = 1, #MODS do
        for i = 1, #PLACES do out.slots[m][i] = Place(m, i) end
    end
    local function Press(slot)
        out.presses[slot] = true
        return Bar.Command(slot)
    end
    -- (a job as the bar names it: its word, or "key" for a binding command of the game)
    local function Word(job) return job and (JOBS[job] and job or "key") or nil end
    for _, button in ipairs(layout.buttons) do
        local what = custom and custom[button.id]
        if what == nil then what = layout.does[button.id] end
        out.does[button.id] = what or nil
        local job, place = Parts(what)
        if job == "buff" and not buffEnabled then job = nil end   -- (the offer: only while Buff Helper is on)
        -- (a slot of its own: a grip's)
        local own = job == "own" and Bar and button.own and Bar.Own(button.own) or nil
        local command = job and (JOBS[job] or job)
        if job == "own" then command = own and Press(own) or nil end
        if command then
            for _, key in ipairs(button.keys) do
                out.binds[#out.binds + 1] = { key, command }
                if own then out.drops[#out.drops + 1] = { key, own } end
            end
            if PAD[job] then out.pad[PAD[job]] = button.keys end
        end
        if button.grip then
            out.grips[#out.grips + 1] = { name = button.name or button.id, at = button.grip, slot = own,
                job = job ~= "own" and (Word(job) or (place and PLACES[place])) or nil }
        end
        -- (its place, in every layer; with a trigger only where the button has a job alone)
        for m = job and 2 or 1, place and #MODS or 0 do
            local slot = out.slots[m][place]
            if slot then
                local press = Press(slot)
                for _, key in ipairs(button.keys) do
                    out.binds[#out.binds + 1] = { MODS[m] .. key, press }
                    out.drops[#out.drops + 1] = { MODS[m] .. key, slot }
                end
            end
        end
        if place then
            -- (shown on the bar: the button whose place this is by the layout, else the first that presses it)
            local _, natural = Parts(layout.does[button.id])
            if not out.heads[place] or natural == place then
                out.heads[place] = { key = button.keys[1], name = button.name, picture = button.picture }
                out.jobs[place] = Word(job)
            end
        end
    end
    out.binds[#out.binds + 1] = { "PAD1", "JUMP" }
    for m = 2, #MODS do
        -- (A with a trigger: its place of that layer, as every other button's)
        local slot = out.slots[m][#PLACES]
        if slot then
            out.binds[#out.binds + 1] = { MODS[m] .. "PAD1", Press(slot) }
            out.drops[#out.drops + 1] = { MODS[m] .. "PAD1", slot }
        end
    end
    if not out.heads[#PLACES] then out.heads[#PLACES], out.jobs[#PLACES] = { key = "PAD1" }, "jump" end
    -- (the chords that are no place: the Buff Helper offer while that module is on, and the mount)
    for _, button in ipairs(layout.buttons) do
        local _, slot = Parts(out.does[button.id])
        for m, job in pairs(not slot and CHORDS[button.id] or {}) do
            if job ~= "buff" or buffEnabled then
                for _, key in ipairs(button.keys) do out.binds[#out.binds + 1] = { MODS[m] .. key, JOBS[job] } end
            end
        end
    end
    table.sort(out.binds, function(a, b) return a[1] < b[1] end)
    -- (B alone, which is Escape while a window is open: its keys, and what each does otherwise)
    out.cancel = {}
    for _, button in ipairs(layout.buttons) do
        if button.id == "B" then
            for _, key in ipairs(button.keys) do out.cancel[key] = false end
        end
    end
    for _, bind in ipairs(out.binds) do
        if out.cancel[bind[1]] ~= nil then out.cancel[bind[1]] = bind[2] end
    end
    out.cancels = Parts(out.does.B) == "cancel"   -- (B is the cancel button: Escape for a target too)
    out.usable = next(out.presses) ~= nil
    return out
end
M.Plan, M.LAYOUTS, M.JOBS, M.Parts = Plan, LAYOUTS, JOBS, Parts   -- (for tools/tests/controller_test.py)

---------------------------------------------------------------------------
-- The swap: the controller's bar for the keyboard's bars
---------------------------------------------------------------------------
-- The game's picture of a button (it writes them "|A:atlas:14:14|a"), at another size where one is given.
local function Glyph(key, size)
    local text = GetBindingText(key, 1)
    if type(text) ~= "string" then return key end
    if size then text = (text:gsub("(|A:[^:|]+):%d+:%d+|a", "%1:" .. size .. ":" .. size .. "|a")) end
    return text
end

-- The layer the triggers held now make (1: none held).
local function Held()
    local shift, ctrl = IsShiftKeyDown(), IsControlKeyDown()
    return (shift and ctrl and 4) or (ctrl and 3) or (shift and 2) or 1
end

local GLYPH = 18   -- a button's picture on the controller's bar (the game's own are 14)

-- What the controller's bar is to show (Modules/ControllerBar.lua's Show): every place a button presses, with
-- that button's picture (one the game has none of: its name, with a direction's picture for a trackpad's
-- click), its slot in each layer and the job it has without a trigger; and the grips.
local function View()
    local data = { db = M.db, arrange = arranging, held = Held(), places = {}, grips = plan.grips or {} }
    for place, head in pairs(plan.heads or {}) do
        local slots = {}
        for m = 1, #MODS do slots[m] = plan.slots[m][place] end
        local job = plan.jobs[place]
        if job then slots[1] = nil end
        local glyph = head.picture and (head.name or "") .. Glyph(head.picture, GLYPH) or head.name
            or Glyph(head.key, GLYPH)
        data.places[place] = { glyph = glyph, slots = slots, jobs = { job } }
    end
    return data
end

-- The keyboard's bars: deaf to the mouse while they are out of sight (never changed in a fight). Their buttons,
-- and the bar frames themselves where they take the mouse (the main bar does, over the whole of its width, and
-- lies over the controller's bar: a spell dropped there would land on the faded bar). A frame gets the mouse
-- back only where it had it.
local barMouse = {}   -- [bar frame's name] = true: it took the mouse, and was made deaf to it
local function BarsMouse()
    if InCombatLockdown() then return end
    for name in pairs(KEY_BARS) do
        local bar = _G[name]
        if bar and bar.EnableMouse and bar.IsMouseEnabled then
            if barsOut and bar:IsMouseEnabled() then
                barMouse[name] = true
                bar:EnableMouse(false)
            elseif not barsOut and barMouse[name] then
                barMouse[name] = nil
                bar:EnableMouse(true)
            end
        end
    end
    for _, prefix in pairs(KEY_BARS) do
        for i = 1, 12 do
            local button = _G[prefix .. i]
            if button and button.EnableMouse then button:EnableMouse(not barsOut) end
        end
    end
end

-- The controller in hand (or its bar being arranged): its bar up, the keyboard's bars out of sight. Else the
-- other way round. In hand: from a press of one of its buttons until a key of the keyboard; what the mouse
-- does between the two changes nothing (ns.PadActive() goes by the mouse too, and is not asked here).
-- (ns.barsOut: for Modules/FrameFade.lua, which fades the bars too and leaves these at nothing meanwhile.)
local function Swap()
    local Bar = ns.ControllerBar
    local on = Active() and plan.usable and (inHand or arranging) and not editMode or false
    if Bar then Bar.Show(on and View() or nil) end
    if on == barsOut then return end
    barsOut = on
    ns.barsOut = on and KEY_BARS or nil
    local alpha = on and 0 or (ns.BarsAlpha and ns.BarsAlpha() or 1)
    for name in pairs(KEY_BARS) do
        local bar = _G[name]
        if bar then bar:SetAlpha(alpha) end
    end
    ns:OutOfCombat(BarsMouse)
end

---------------------------------------------------------------------------
-- The context button (X alone)
---------------------------------------------------------------------------
-- (Not in a fight: the game keeps your buffs from addons there, and says so with an error; X is the secure
-- swap's then anyway. What was read last stands until the fight is over.)
local function NearCampfire()
    if not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then return false end
    if InCombatLockdown() then return campfire end
    for i = 1, 40 do
        local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
        if not ok or not aura then return false end
        local name = aura.name
        if type(name) == "string" and not Secret(name) then
            name = name:lower()
            for _, part in ipairs(CAMPFIRE) do
                if name:find(part, 1, true) then return true end
            end
        end
    end
    return false
end

local function Reachable(unit)
    local there = UnitExists(unit) or (unit == "softinteract" and UnitIsGameObject and UnitIsGameObject(unit))
    if Secret(there) or not there then return false end
    local near = UnitIsInInteractRange and UnitIsInInteractRange(unit)
    return not Secret(near) and near and true or false
end

-- What X does now: interact with what is in reach, sit by a campfire, otherwise leave its binding alone.
local function ContextCommand()
    if Reachable("softinteract") then return "INTERACTTARGET" end
    if UnitExists("target") and UnitIsInteractable and UnitIsInteractable("target") and Reachable("target") then
        return "INTERACTTARGET"
    end
    if campfire and not IsMounted() and not IsSwimming() then return "SITORSTAND" end
    return nil
end

-- Over X's spell on the controller's bar: what X does now, where that is not its spell.
local function ContextNote(command)
    local Bar = ns.ControllerBar
    if not Bar then return end
    for place, head in pairs(plan.heads or {}) do
        if head.key == "PAD3" then Bar.Note(place, NOTES[command or ""]) end
    end
end

local function ContextApply()
    if InCombatLockdown() or not context then return end
    -- (the macro pad's grid is up: A is its "use" until it closes)
    if ns.ControllerPad and ns.ControllerPad.IsOpen() then return end
    -- (a window is being walked: X is its right-click, Modules/ControllerNav.lua)
    local walking = ns.ControllerNav and ns.ControllerNav.IsOn()
    -- (what is in hand is being put on the bar: X is its spot's)
    local command = Active() and not walking and not dropping and ContextCommand() or nil
    if command == contextNow then return end
    contextNow = command
    ClearOverrideBindings(context)
    if command then SetOverrideBinding(context, true, "PAD3", command) end
    ContextNote(command)
end

-- Something to look at: a soft interact target or a target (their reach changes as you walk), or a buff that
-- may be a campfire's. Else nothing is looked at until one of them changes.
local function ContextWatch()
    if not looker then return end
    local watch = Active() and ns.PadActive() and not InCombatLockdown()
        and (UnitExists("softinteract") or (UnitIsGameObject and UnitIsGameObject("softinteract"))
            or UnitExists("target") or campfire)
    looker:SetShown(watch and true or false)
    ContextApply()
end

local function ContextBuild()
    if context then return end
    context = CreateFrame("Frame", "KuroKitControllerContext", UIParent, "SecureHandlerStateTemplate")
    -- (in combat, where our own code may not bind: the game's secure code swaps it, by what there is to
    -- interact with; out of combat the snippet leaves it to ContextApply, which knows the reach)
    context:SetAttribute("_onstate-reach", [[
        if not PlayerInCombat() or self:GetAttribute("paused") then return end
        self:ClearBindings()
        if newstate == "interact" then self:SetBinding(true, "PAD3", "INTERACTTARGET") end
    ]])
    RegisterStateDriver(context, "reach", "[@softinteract,exists] interact; normal")
    -- (in a fight the swap is the game's: the bar says what X does by the state it swaps on)
    context:HookScript("OnAttributeChanged", function(self, name, value)
        if name ~= "state-reach" or not InCombatLockdown() or self:GetAttribute("paused") then return end
        ns.safecall(ContextNote, value == "interact" and "INTERACTTARGET" or nil)
    end)
    looker = CreateFrame("Frame")
    looker:Hide()
    looker.since = 0
    looker:SetScript("OnUpdate", function(self, elapsed)
        self.since = self.since + elapsed
        if self.since < LOOK then return end
        self.since = 0
        ns.safecall(ContextWatch)
    end)
end

-- A fight: "there" has to mean "in reach" for the secure swap, so the soft interact range is short for it.
local function CombatReach(fighting)
    if not Active() then fighting = false end
    if fighting and not M.db.reachBefore then
        M.db.reachBefore = GetCVar("SoftTargetInteractRange")
        SetCVar("SoftTargetInteractRange", COMBAT_REACH)
    elseif not fighting and M.db.reachBefore then
        SetCVar("SoftTargetInteractRange", M.db.reachBefore)
        M.db.reachBefore = nil
    end
end

---------------------------------------------------------------------------
-- A places what waits for a place
---------------------------------------------------------------------------
-- A thing that waits for a place on the ground (the circle: a campfire out of the bags, a toy, an area spell).
-- A spell of the bars is placed by its own button a second time; a thing out of the bags has no button. So
-- while the game waits for a place (SpellIsTargeting), out of a fight: A is a click in the world, as the left
-- mouse button's (the game's own binding for it, CAMERAORSELECTORMOVE), which places it where the circle is,
-- and B is Escape, which lets go of it; a line on the screen says so. The walk over an open window's buttons
-- stands aside meanwhile (A is its click otherwise). Never changed in a fight, and given back as one starts.
local function PlaceHint(show)
    if not show then
        if placer and placer.hint then placer.hint:Hide() end
        return
    end
    if not placer.hint then
        placer.hint = placer:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        placer.hint:SetPoint("CENTER", UIParent, "CENTER", 0, -90)
    end
    local cancel = next(plan.cancel or {})
    placer.hint:SetText(Glyph("PAD1", 18) .. " place" .. (cancel and "     " .. Glyph(cancel, 18) .. " cancel" or ""))
    placer.hint:Show()
end

local function PlaceApply()
    if InCombatLockdown() then return end
    local active = Active() and ns.PadActive() and true or false
    local want = active and SpellIsTargeting ~= nil and SpellIsTargeting() and true or false
    if want == placing then return end
    placing = want
    if not placer then
        placer = CreateFrame("Frame", "KuroKitControllerPlace", UIParent)
        placer:SetFrameStrata("HIGH")
    end
    ClearOverrideBindings(placer)
    if want then
        SetOverrideBinding(placer, true, "PAD1", "CAMERAORSELECTORMOVE")
        for key in pairs(plan.cancel or {}) do SetOverrideBinding(placer, true, key, "TOGGLEGAMEMENU") end
    end
    PlaceHint(want)
    if ns.ControllerNav then ns.ControllerNav.Look(active, want or dropping) end
end

-- A fight starts (bindings are still ours to change in this moment): A and B are their own again.
local function PlaceStop()
    if not (placing and placer) or InCombatLockdown() then return end
    placing = false
    ClearOverrideBindings(placer)
    PlaceHint(false)
end

---------------------------------------------------------------------------
-- B closes a window
---------------------------------------------------------------------------
local PANELS = { "left", "center", "right", "doublewide", "fullscreen" }

local function Shown(frame)
    return type(frame) == "table" and frame.IsShown and not (frame.IsForbidden and frame:IsForbidden())
        and frame:IsShown() and true or false
end

-- Something Escape would close is open.
local function WindowOpen()
    if GetUIPanel then
        for _, key in ipairs(PANELS) do
            if GetUIPanel(key) then return true end
        end
    end
    if Shown(GameMenuFrame) or Shown(LootFrame) or Shown(ContainerFrameCombinedBags) then return true end
    for i = 1, 13 do
        if Shown(_G["ContainerFrame" .. i]) then return true end
    end
    for _, name in ipairs(UISpecialFrames or {}) do
        if Shown(_G[name]) then return true end
    end
    -- (an open menu of the game's, as the target's from inspect: Escape closes it first)
    if Menu and Menu.GetManager then
        local ok, open = pcall(function() return Menu.GetManager():IsAnyMenuOpen() end)
        if ok and open == true then return true end
    end
    return false
end

-- B alone: Escape while a window is open, else what the plan gave it (never changed in a fight). Where B is
-- the cancel button, Escape while you have a target too: it stops a cast first, then clears the target. With
-- neither it is the cancel button's own click, which only stops a cast: Escape would open the game menu.
local function CancelApply()
    if InCombatLockdown() or not binder or not plan.cancel then return end
    local open = Active() and ns.PadActive() and (WindowOpen() or (plan.cancels and UnitExists("target")))
        or false
    if open == cancelNow then return end
    cancelNow = open
    for key, command in pairs(plan.cancel) do
        SetOverrideBinding(binder, false, key, open and "TOGGLEGAMEMENU" or command or nil)
    end
end

local function CancelWatch()
    if not closer then
        closer = CreateFrame("Frame")
        closer.since = 0
        -- (the cancel button itself: stops your cast, also in a fight)
        local stop = CreateFrame("Button", "KuroKitControllerCancel", UIParent, "SecureActionButtonTemplate")
        stop:RegisterForClicks("AnyDown", "AnyUp")
        stop:SetAttribute("useOnKeyDown", true)
        stop:SetAttribute("type", "macro")
        stop:SetAttribute("macrotext", "/stopcasting")
        -- (while B is Escape: every frame, so that a second press right after the last window closed, or the
        -- target went, isn't Escape still, which would open the game menu)
        -- (and, at the slower pace: the walk over an open window's buttons, Modules/ControllerNav.lua)
        closer:SetScript("OnUpdate", function(self, elapsed)
            self.since = self.since + elapsed
            local due = self.since >= LOOK
            if not due and not cancelNow then return end
            ns.safecall(CancelApply)
            if not due then return end
            self.since = 0
            -- (and whether something waits for a place, should the game not have said so)
            ns.safecall(PlaceApply)
            if ns.ControllerNav then ns.safecall(ns.ControllerNav.Look, true, placing or dropping) end
        end)
    end
    local looking = Active() and ns.PadActive() and not InCombatLockdown() and true or false
    closer:SetShown(looking)
    CancelApply()
    PlaceApply()
    if ns.ControllerNav then ns.ControllerNav.Look(looking, placing or dropping) end
end

---------------------------------------------------------------------------
-- Filling the bar with the controller alone
---------------------------------------------------------------------------
-- Y on the marked button of an open window takes what it holds in hand (Modules/ControllerNav.lua). While it
-- is there, out of a fight: every button that presses a spot of the controller's bar puts it on that spot
-- instead (with a trigger held: that layer's), and B lets go of it; a line on the screen says so. What lay on
-- the spot is in hand next, to go somewhere else or to be let go. A spot that holds a macro wheel's macro keeps
-- its own press: the wheel comes up, and its pick takes what is in hand (Modules/ControllerWheel.lua). The walk
-- over the window's buttons and the context button stand aside meanwhile. Not for what the mouse picked up (its
-- drop is the mouse's), nor for a thing that A clicked into hand in the bags, which the D-pad carries on.
local function Holding()
    local kind = GetCursorInfo and GetCursorInfo()
    return kind ~= nil and not Secret(kind) and DROPS[kind] or false
end

-- A spot holds a macro wheel's macro.
local function WheelMacro(slot)
    local Wheel = ns.ControllerWheel
    local ok, kind, id = pcall(GetActionInfo, slot)
    if not (Wheel and ok and kind == "macro" and GetMacroInfo) or Secret(id) then return false end
    return Wheel.IsMacro(GetMacroInfo(id))
end

local function DropHint(show)
    if not dropper then return end
    if not show then
        if dropper.hint then dropper.hint:Hide() end
        return
    end
    if not dropper.hint then
        dropper.hint = dropper:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        dropper.hint:SetPoint("CENTER", UIParent, "CENTER", 0, -90)
    end
    local cancel = next(plan.cancel or {})
    dropper.hint:SetText("Press the button it goes on (hold a trigger for its layer)"
        .. (cancel and "     " .. Glyph(cancel, 18) .. " let go" or ""))
    dropper.hint:Show()
end

-- Our side given back; what is in hand stays there.
local function DropEnd()
    if not dropper then return end
    dropping = false
    ClearOverrideBindings(dropper)
    DropHint(false)
end

local DropApply

-- A button pressed with something in hand: onto its spot (what: the slot's number), or let go ("cancel").
local function DropOn(what)
    if InCombatLockdown() then return end
    local slot = tonumber(what)
    if slot then PlaceAction(slot) else ClearCursor() end
    DropApply()   -- (the game says so too: CURSOR_CHANGED)
end

function DropApply()
    if InCombatLockdown() then return end
    local holding = Holding()
    if not holding then taken = false end
    local Wheel = ns.ControllerWheel
    local want = taken and holding and Active() and plan.usable and not (Wheel and Wheel.IsOpen()) or false
    if want == dropping then return end
    if want then
        if not dropper then
            dropper = CreateFrame("Button", "KuroKitControllerDrop", UIParent)
            dropper:RegisterForClicks("AnyDown")
            dropper:SetScript("OnClick", function(_, what) ns.safecall(DropOn, what) end)
        end
        dropping = true
        ClearOverrideBindings(dropper)
        for _, drop in ipairs(plan.drops or {}) do
            if not WheelMacro(drop[2]) then
                SetOverrideBindingClick(dropper, true, drop[1], "KuroKitControllerDrop", tostring(drop[2]))
            end
        end
        for key in pairs(plan.cancel or {}) do
            SetOverrideBindingClick(dropper, true, key, "KuroKitControllerDrop", "cancel")
        end
        DropHint(true)
    else
        DropEnd()
    end
    -- (X and the walk over the window: aside, or back)
    contextNow = false
    ContextWatch()
    CancelWatch()
end

-- Modules/ControllerNav.lua's Y took something.
local function Took()
    if not Holding() then return end
    taken = true
    DropApply()
end

---------------------------------------------------------------------------
-- Binding
---------------------------------------------------------------------------
-- The game's settings of ours (CVARS) while we bind; what they were is kept, and put back when we don't.
-- (A layout with a mouse of its own: no cursor of the game's.)
local function Triggers(on, layout)
    if on then
        M.db.cvars = M.db.cvars or {}
        for name, value in pairs(CVARS) do
            if name == "GamePadCursorAutoEnable" and layout and layout.mouse then value = "0" end
            local now = GetCVar(name)
            if now ~= value then
                if M.db.cvars[name] == nil then M.db.cvars[name] = now or "none" end
                SetCVar(name, value)
            end
        end
    elseif M.db.cvars then
        for name, value in pairs(M.db.cvars) do SetCVar(name, value) end
        M.db.cvars = nil
    end
end

-- Keyboard mounting belongs to the addon even when its controller layout is off.
local mount, keyboardMountBound
local function UpdateKeyboardMount()
    if not mount then
        mount = CreateFrame("Button", "KuroKitControllerMount", UIParent)
        -- (a key bound to it comes as a press and a release: the press summons. A macro's /click comes as one
        -- of the two, by the game's "cast on key down" setting: a release with no press before it summons too)
        mount:RegisterForClicks("AnyDown", "AnyUp")
        mount:SetScript("OnClick", function(self, _, down)
            if down then
                self.pressed = true
            elseif self.pressed then
                self.pressed = nil
                return
            end
            ns.safecall(C_MountJournal.SummonByID, 0)
        end)
    end
    local free = (GetBindingAction("CTRL-SPACE", false) or "") == ""
    if free == keyboardMountBound then return end
    keyboardMountBound = free
    if free then
        SetOverrideBindingClick(mount, false, "CTRL-SPACE", "KuroKitControllerMount", "LeftButton")
    else
        ClearOverrideBindings(mount)
    end
end

-- The two macros, where they aren't there yet: once by itself (a macro you deleted stays deleted), and again
-- when asked. -> the names made, or nil where the game has no macros to make now.
local function MakeMacros(again)
    if InCombatLockdown() or not (CreateMacro and GetMacroIndexByName) then return nil end
    if M.db.macros and not again then return {} end
    local made = {}
    for _, macro in ipairs(MACROS) do
        if (GetMacroIndexByName(macro.name) or 0) == 0 and pcall(CreateMacro, macro.name, macro.icon, macro.body) then
            made[#made + 1] = macro.name
        end
    end
    M.db.macros = true
    if #made > 0 then
        ns:Print(("Controller: made the macro%s %s (the mount and the Buff Helper offer, for a place on a handheld's "
            .. "bars; here they are RT+RB and LT+LB)"):format(#made > 1 and "s" or "", table.concat(made, " and ")))
    end
    return made
end

ns:On("PLAYER_LOGIN", function() ns:OutOfCombat(UpdateKeyboardMount) end)
ns:On("UPDATE_BINDINGS", function() ns:OutOfCombat(UpdateKeyboardMount) end)

local function Apply()
    if InCombatLockdown() then return ns:OutOfCombat(function() ns.safecall(Apply) end) end
    if not binder then binder = CreateFrame("Frame", "KuroKitControllerBinder", UIParent) end
    ClearOverrideBindings(binder)
    local layout, which = Layout()
    if Active() then
        Triggers(true, layout)
        plan = Plan(layout, M.db.custom and M.db.custom[which], ns:IsModuleEnabled("BuffHelper"))
        -- (the secure buttons that press the slots: made here, out of combat)
        for slot in pairs(plan.presses) do ns.ControllerBar.Press(slot) end
        for _, bind in ipairs(plan.binds) do
            if bind[2] == JOBS.buff then
                SetOverrideBindingClick(binder, true, bind[1], "KuroKitBuffButton", "LeftButton")
            else
                SetOverrideBinding(binder, false, bind[1], bind[2])
            end
        end
        ns.PadOwnedKeys(layout.owned, layout.mouse)
        ContextBuild()
    else
        Triggers(false)
        plan = {}
        ns.PadOwnedKeys(nil, false)
    end
    if ns.ControllerPad then
        ns.ControllerPad.Inspector()
        ns.ControllerPad.Apply(plan.pad, Active(), context, function()
            contextNow = false
            ContextWatch()
        end)
    end
    if ns.ControllerWheel then
        ns.ControllerWheel.Apply(Active())
        ns.ControllerWheel.Setup(function() ns.safecall(DropApply) end)
    end
    if ns.ControllerNav then ns.ControllerNav.Setup(ContextWatch, Took) end
    DropEnd()   -- (bound anew, by the plan as it is now)
    contextNow, cancelNow = false, false   -- (bound anew)
    campfire = Active() and NearCampfire() or false
    ContextWatch()
    CancelWatch()
    CombatReach(false)
    DropApply()
    Swap()
end

local queued
local function ApplySoon()
    if queued then return end
    queued = true
    C_Timer.After(0.3, function()
        queued = nil
        ns.safecall(Apply)
    end)
end

---------------------------------------------------------------------------
-- /kk controller
---------------------------------------------------------------------------
local listener
local function ListenKeys()
    if InCombatLockdown() then return ns:Print("Controller: not in combat") end
    if not listener then
        listener = CreateFrame("Frame", nil, UIParent)
        listener:SetSize(1, 1)
        listener:SetPoint("TOPLEFT")
        listener:SetPropagateKeyboardInput(true)
        listener:SetScript("OnKeyDown", function(_, key)
            if type(key) ~= "string" or Secret(key) then return end
            local chord = CreateKeyChordStringUsingMetaKeyState and CreateKeyChordStringUsingMetaKeyState(key) or key
            local command = GetBindingAction(chord, true)
            ns:Print(("  %s  ->  %s"):format(chord, command ~= "" and command or "nothing"))
        end)
    end
    listener:EnableKeyboard(true)
    ns:Print("Controller: press the controller's buttons one by one (the grips and trackpads too); each key the "
        .. "game sees is named here, for 30 seconds. Nothing named: the game doesn't get that button.")
    C_Timer.After(30, function()
        if InCombatLockdown() then return ns:OutOfCombat(function() listener:EnableKeyboard(false) end) end
        listener:EnableKeyboard(false)
        ns:Print("Controller: done listening")
    end)
end

local function DeviceLine(device)
    local s = device.state
    return ("%s%s, maker %04X, product %04X, %d raw buttons, %d raw axes"):format(device.active and "(in hand) " or "",
        tostring(s.name), s.vendorID or 0, s.productID or 0, s.rawButtonCount or 0, s.rawAxisCount or 0)
end

-- Every controller the game has, and for half a minute each raw button and axis of theirs as it is used: a
-- grip or trackpad the game gets but has no name for shows here (and could then be given one in the game).
local prober
local function ListenRaw()
    local devices = Devices()
    if #devices == 0 then
        return ns:Print("Controller: the game names no controller (press a button on it first, then try again)")
    end
    for _, device in ipairs(devices) do ns:Print(("  controller %d: %s"):format(device.id, DeviceLine(device))) end
    ns:Print("Controller: press the grips and trackpads now; each raw button or axis the game gets from them is "
        .. "named here, for 30 seconds. Nothing named: the game doesn't get them, they have to be keys.")
    prober = prober or CreateFrame("Frame")
    local seen, left = {}, 30
    prober:SetScript("OnUpdate", function(self, elapsed)
        left = left - elapsed
        if left <= 0 then
            self:SetScript("OnUpdate", nil)
            return ns:Print("Controller: done listening")
        end
        for _, device in ipairs(Devices()) do
            for kind, values in pairs({ button = device.state.rawButtons, axis = device.state.rawAxes }) do
                for i, value in pairs(type(values) == "table" and values or {}) do
                    local used = not Secret(value) and (value == true or (type(value) == "number"
                        and math.abs(value) > 0.6))
                    local key = device.id .. kind .. i
                    if used and not seen[key] then
                        seen[key] = true
                        ns:Print(("  controller %d: raw %s %d"):format(device.id, kind, i))
                    end
                end
            end
        end
    end)
end

-- /kk controller slots: what the game's own gamepad bars hold. Their actions live in storage slots past the
-- keyboard bars' (the game's own sum, Blizzard_GamepadActionBars/ActionBindingUtil.lua: a page is four bars of
-- eight places, the first bar's X Y B A kept for the game's own jobs and given no storage). DS Forever fills
-- them on a handheld; read here to see whether the same spells could be pressed from this interface.
local function SaySlots()
    local K = Constants and Constants.GamepadActionBarConstants
    local ok, first = pcall(function() return C_GamepadUI.GetFirstGamepadActionStorageSlotIndex() end)
    if not (ok and type(first) == "number" and K) then
        return ns:Print("Controller: this game tells of no storage for its gamepad bars")
    end
    local perBar, reserved = K.NUM_SLOTS_PER_GAMEPAD_ACTION_BAR or 8,
        K.NUM_RESERVED_SLOTS_PER_GAMEPAD_ACTION_BAR_PAGE_UNIT or 4
    local perPage = K.NUM_PAGEABLE_SLOTS_PER_GAMEPAD_ACTION_BAR_PAGE_UNIT_STANDARD_PAGE or 32
    local pages = K.NUM_STANDARD_PAGES_PER_GAMEPAD_ACTION_BAR_PAGE_UNIT or 3
    local valid = C_GamepadUI.IsValidGamepadActionStorageSlotIndex
    ns:Print(("Controller: the game's gamepad bars keep their actions from slot %d on (%d pages of %d places, %d "
        .. "of them the game's own); the first one valid: %s"):format(first, pages, perPage, reserved,
        valid and tostring(valid(first)) or "not told"))
    for page = 1, pages do
        local parts = {}
        for unit = 1, perPage do
            -- (the first bar's reserved places have no storage; the places after them move down by as many)
            local kept = unit > perBar - reserved and unit <= perBar
            if not kept then
                local slot = first + (page - 1) * (perPage - reserved) + unit - 1 - (unit > perBar and reserved or 0)
                local got, kind, id = pcall(GetActionInfo, slot)
                if got and kind and not Secret(kind) then
                    local name
                    if kind == "spell" and C_Spell and C_Spell.GetSpellName then name = C_Spell.GetSpellName(id) end
                    if kind == "item" and C_Item and C_Item.GetItemInfo then name = C_Item.GetItemInfo(id) end
                    if kind == "macro" and GetMacroInfo then name = GetMacroInfo(id) end
                    local bar, place = math.floor((unit - 1) / perBar) + 1, (unit - 1) % perBar + 1
                    parts[#parts + 1] = ("%s%s = %s (slot %d)"):format(BAR[bar] or (bar .. ":"),
                        PLACES[place] or place, type(name) == "string" and not Secret(name) and name
                            or (kind .. " " .. tostring(id)), slot)
                end
            end
        end
        ns:Print(("  page %d: %s"):format(page, #parts > 0 and table.concat(parts, ", ") or "empty"))
    end
end

local function Does(what)
    local job, slot = Parts(what)
    if job and slot then return ("%s (place %d with a trigger)"):format(tostring(job), slot) end
    if slot then return "place " .. slot end
    return job and tostring(job) or "nothing"
end

-- /kk controller buttons: every button of the layout and what it does (yours marked), and the jobs there are.
local function SayButtons()
    local layout, which = Layout()
    local custom = M.db.custom and M.db.custom[which] or {}
    local parts = {}
    for _, button in ipairs(layout.buttons) do
        local what = custom[button.id]
        if what == nil then what = layout.does[button.id] end
        local name = button.id:lower()
        parts[#parts + 1] = ("%s = %s%s"):format(name, Does(what), custom[button.id] ~= nil and "*" or "")
    end
    ns:Print(("Controller: the %s's buttons (* yours): %s"):format(layout.name, table.concat(parts, ", ")))
    local jobs = {}
    for job in pairs(JOBS) do jobs[#jobs + 1] = job end
    table.sort(jobs)
    ns:Print("  /kk controller set <button> <1-8 | job | job+place | own | none | default>; /kk controller reset; "
        .. "a place: 1-4 the D-pad's (left, up, right, down), 5 X's, 6 Y's, 7 B's, 8 A's, in every layer; "
        .. "job+place (cancel+7): the job alone, the place with a trigger; own (a grip): a spell slot of its "
        .. "own; jobs: " .. table.concat(jobs, " ") .. " (or a binding command of the game, in capitals: a bar's "
        .. "button too, as MULTIACTIONBAR2BUTTON9)")
end

-- /kk controller set x 5 | set tup friend | set l1 none | set x default | set r3 TOGGLEMINIMAP | set y self+6
local function SetButton(args)
    local layout, which = Layout()
    local id, what = args:match("^%s*%S+%s+(%S+)%s+(%S+)")
    local button
    for _, b in ipairs(layout.buttons) do
        if id and b.id == id:upper() then button = b end
    end
    local value, known = nil, true
    local word = what and what:lower()
    local slot = tonumber(what)
    local job, with = (what or ""):match("^([%a_][%w_]*)%+(%d+)$")
    if not button or not what then
        known = false
    elseif job then
        -- (a job alone, a slot with a trigger)
        job = JOBS[job:lower()] and job:lower() or job:match("^%u[%u%d_]+$")
        with = tonumber(with)
        known = job ~= nil and with >= 1 and with <= #PLACES
        value = { job, with }
    elseif word == "default" then
        value = nil
    elseif word == "none" then
        value = false
    elseif word == "own" then
        known = button.own ~= nil   -- (a grip: the others have no slot of their own to press)
        value = word
    elseif slot then
        known = slot >= 1 and slot <= #PLACES and slot == math.floor(slot)
        value = slot
    elseif JOBS[word] then
        value = word
    elseif what:match("^%u[%u%d_]+$") then
        value = what
    else
        known = false
    end
    if not known then return SayButtons() end
    M.db.custom = M.db.custom or {}
    M.db.custom[which] = M.db.custom[which] or {}
    M.db.custom[which][button.id] = value
    if value == nil then value = layout.does[button.id] end
    ns:Print(("Controller: %s = %s"):format(button.id:lower(), Does(value)))
    ApplySoon()
end

function M:OnSlash(args)
    local what = type(args) == "string" and args:lower():match("^%s*(%S*)") or ""
    if what == "keys" then return ns.safecall(ListenKeys) end
    if what == "buttons" then return ns.safecall(SayButtons) end
    if what == "pad" then return ns.ControllerPad and ns.safecall(ns.ControllerPad.Config) end
    if what == "set" then return ns.safecall(SetButton, args) end
    if what == "reset" then
        local _, which = Layout()
        if M.db.custom then M.db.custom[which] = nil end
        ns:Print("Controller: every button does what the layout gives it again")
        return ApplySoon()
    end
    if what == "raw" then return ns.safecall(ListenRaw) end
    if what == "slots" then return ns.safecall(SaySlots) end
    if what == "macros" then
        local made = MakeMacros(true)
        if not made then return ns:Print("Controller: no macros can be made now (not in a fight)") end
        if #made == 0 then ns:Print("Controller: the macros KK Mount and KK Buff are there already") end
        return
    end
    if what == "wheel" or what == "wheels" then
        if not ns.ControllerWheel then return end
        return ns.safecall(ns.ControllerWheel.Slash, args:lower():match("^%s*%S+%s+(%S+)"))
    end
    if what == "arrange" then
        if (args:lower():match("^%s*%S+%s+(%S+)") or "") == "reset" then
            if ns.ControllerBar then ns.ControllerBar.Reset(M.db) end
            return ns:Print("Controller: the controller's bar stands where it stood before you moved it")
        end
        if not (Active() and plan.usable) then
            return ns:Print("Controller: no bar to arrange (" .. (not ns.PadEnabled() and "the controller is switched "
                .. "off in the game" or ns.PadInterface() and "the game's gamepad interface is on: its own bars are "
                .. "the controller's" or "this game keeps no slots for its gamepad bars") .. ")")
        end
        if InCombatLockdown() then return ns:Print("Controller: not in a fight") end
        arranging = not arranging
        ns:Print(arranging and "Controller: the controller's bar stays up now. Drag spells from the spellbook onto "
            .. "its spots (the small ones are the triggers': left, right, both; Shift and Ctrl show a layer "
            .. "large); drag one off to take it away; Alt-drag moves the bar. /kk controller arrange again when "
            .. "done" or "Controller: done arranging")
        return ns.safecall(Swap)
    end
    if what == "buffs" then
        local names = {}
        for i = 1, 40 do
            local aura = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex and C_UnitAuras.GetAuraDataByIndex("player", i,
                "HELPFUL")
            if not aura then break end
            if type(aura.name) == "string" and not Secret(aura.name) then
                names[#names + 1] = ("%s (%s)"):format(aura.name, tostring(aura.spellId))
            end
        end
        ns:Print("Controller: your buffs: " .. (#names > 0 and table.concat(names, ", ") or "none")
            .. ("; resting: %s; a campfire by, as read: %s"):format(IsResting() and "yes" or "no",
                NearCampfire() and "yes" or "no"))
        return
    end
    local devices = Devices()
    local layout, which = Layout()
    ns:Print(("Controller: %s; the game's controller input %s, its gamepad interface %s; playing with: %s (%s)"):format(
        Active() and "binding" or "not binding", ns.PadEnabled() and "on" or "off", ns.PadInterface() and "on" or "off",
        ns.PadActive() and "the controller" or "mouse and keyboard", ns.InputModeReason()))
    ns:Print(("  layout: %s (setting: %s); the game's controllers: %s"):format(layout.name, tostring(M.db.layout),
        #devices == 0 and "none told" or ""))
    for _, device in ipairs(devices) do ns:Print(("    %d: %s"):format(device.id, DeviceLine(device))) end
    ns:Print(("  triggers: Shift = %s, Ctrl = %s, Alt = %s; X alone: %s"):format(
        tostring(GetCVar("GamePadEmulateShift")), tostring(GetCVar("GamePadEmulateCtrl")),
        tostring(GetCVar("GamePadEmulateAlt")), tostring(contextNow or "normal binding")))
    local Bar = ns.ControllerBar
    local first, own = Bar and Bar.Slot(1, 1), Bar and Bar.Own(1)
    ns:Print(("  the controller's bar: %s%s; its spells: %s; X's and Y's own and the grips': %s; the keyboard's "
        .. "bars: %s"):format(Bar and Bar.IsShown() and "up" or "down",
        (arranging and " (arranging)" or "") .. (inHand and " (in hand, until a key of the keyboard)" or ""),
        first and ("the game's gamepad slots, from " .. first .. " (a handheld's)") or "none: this game keeps no "
            .. "slots for its gamepad bars", own and ("slots from " .. own) or "none",
        barsOut and "out of sight" or "as they are"))
    ns:Print(("  LT+LB (the Buff Helper offer): %s; RT+RB (the mount): %s"):format(
        GetBindingAction("SHIFT-PADLSHOULDER", true) or "", GetBindingAction("CTRL-PADRSHOULDER", true) or ""))
    ns:Print(("  windows: the game's cursor comes with a window: %s; on now: %s; left click %s, right click %s"):format(
        GetCVar("GamePadCursorAutoEnable") == "1" and "yes" or "no",
        IsGamePadCursorControlEnabled and IsGamePadCursorControlEnabled() and "yes" or "no",
        tostring(GetCVar("GamePadCursorLeftClick")), tostring(GetCVar("GamePadCursorRightClick"))))
    if which == "steam" then
        ns:Print("  in your remapper, for the buttons the game doesn't get by itself: grips L4 R4 L5 R5 = F9 F10 F11 "
            .. "F12, left trackpad up right down left = F5 F6 F7 F8, right trackpad = mouse")
    end
    local lines = {}
    for _, bind in ipairs(plan.binds or {}) do lines[#lines + 1] = bind[1] .. "=" .. bind[2] end
    ns:Print(("  %d bindings%s"):format(#lines, what == "all" and (": " .. table.concat(lines, ", "))
        or " (/kk controller all lists them; /kk controller buttons says what each button does)"))
end

function M:OnOptionChanged() ApplySoon() end

function M:OnEnable()
    ns:On("PLAYER_ENTERING_WORLD", ApplySoon)
    ns:On("UPDATE_BINDINGS", ApplySoon)
    ns:On("GAME_PAD_CONNECTED", ApplySoon)
    ns:On("GAME_PAD_DISCONNECTED", ApplySoon)
    ns:On("CVAR_UPDATE", function(_, name)
        if name == "GamePadEnable" then ApplySoon() end
    end)
    -- (the game's gamepad interface switched on or off: its bindings, or ours)
    ns:On("INPUT_DEVICE_INTERFACE_TRANSITION", ApplySoon)
    ns.OnInputMode(function(isPad)
        if isPad then inHand = true end
        ns.safecall(Swap)
        ns.safecall(ContextWatch)
        ns.safecall(CancelWatch)
    end)
    -- (a key of the keyboard: its bars again. The mouse alone leaves the controller's bar up)
    if ns.OnKeyboardKey then
        ns.OnKeyboardKey(function()
            if not inHand then return end
            inHand = false
            ns.safecall(Swap)
        end)
    end
    -- (something in hand, or no longer: the buttons put it on the bar while Y took it)
    ns:On("CURSOR_CHANGED", function() ns.safecall(DropApply) end)
    ns:On("MODIFIER_STATE_CHANGED", function()
        if barsOut and ns.ControllerBar then ns.safecall(ns.ControllerBar.Held, Held()) end
    end)
    -- (Edit Mode: every bar as the game shows it, ours out of the way)
    if EventRegistry and EventRegistry.RegisterCallback then
        EventRegistry:RegisterCallback("EditMode.Enter", function() editMode = true ns.safecall(Swap) end, M)
        EventRegistry:RegisterCallback("EditMode.Exit", function() editMode = false ns.safecall(Swap) end, M)
    end
    M.db.sync = nil   -- (an earlier version's: the keyboard's bars kept the same as the handheld's)
    ns:On("PLAYER_ENTERING_WORLD", function() ns:OutOfCombat(function() ns.safecall(MakeMacros) end) end)
    ns:On("PLAYER_SOFT_INTERACT_CHANGED", function() ns.safecall(ContextWatch) end)
    -- (the game waits for a place, or no longer does: at once, where it says so)
    if C_EventUtils and C_EventUtils.IsEventValid and C_EventUtils.IsEventValid("CURRENT_SPELL_CAST_CHANGED") then
        ns:On("CURRENT_SPELL_CAST_CHANGED", function() ns.safecall(PlaceApply) end)
    end
    ns:On("PLAYER_TARGET_CHANGED", function()
        ns.safecall(ContextWatch)
        ns.safecall(CancelApply)
    end)
    ns:On("UNIT_AURA", function(_, unit)
        if unit ~= "player" or not Active() then return end
        campfire = NearCampfire()
        ns.safecall(ContextWatch)
    end)
    ns:On("PLAYER_REGEN_DISABLED", function()
        -- (still ours to bind in this moment: the fight starts with the current secure interact state, the
        -- secure swap takes it from there; B is the plan's through the fight)
        if looker then looker:Hide() end
        if closer then closer:Hide() end
        -- (a fight is no time to arrange: your own bars back, where the controller isn't in hand)
        if arranging then
            arranging = false
            ns.safecall(Swap)
        end
        PlaceStop()
        -- (and what Y took is let go of: no button of a fight puts it down)
        if dropping and not InCombatLockdown() then
            taken = false
            DropEnd()
            ClearCursor()
        end
        if ns.ControllerNav then ns.ControllerNav.Stop() end
        if cancelNow and binder and plan.cancel and not InCombatLockdown() then
            cancelNow = false
            for key, command in pairs(plan.cancel) do SetOverrideBinding(binder, false, key, command or nil) end
        end
        if context and Active() and not InCombatLockdown()
            and not (ns.ControllerPad and ns.ControllerPad.IsOpen()) then
            contextNow = context:GetAttribute("state-reach") == "interact" and "INTERACTTARGET" or nil
            ClearOverrideBindings(context)
            if contextNow then SetOverrideBinding(context, true, "PAD3", contextNow) end
            ContextNote(contextNow)
        end
        ns.safecall(CombatReach, true)
    end)
    ns:On("PLAYER_REGEN_ENABLED", function()
        ns.safecall(CombatReach, false)
        campfire = Active() and NearCampfire() or false   -- (not read in the fight)
        contextNow = false
        ns.safecall(ContextWatch)
        ns.safecall(CancelWatch)
    end)
end

-- Switched off (a reload later): the trigger settings and the reach as they were before.
ns:On("PLAYER_LOGIN", function()
    if ns:IsModuleEnabled("Controller") or not M.db then return end
    if M.db.cvars then Triggers(false) end
    if M.db.reachBefore then CombatReach(false) end
end)
