-- Controller macro pad (part of the Controller module): a grid of twenty actions you walk through.
-- Its four buttons are the ones with the jobs pad1-pad4 (the Steam Controller's left trackpad: its clicks up,
-- right, down and left). A press of any of them brings the grid up, the mark on the slot you used last; the
-- four then move the mark (round the edges), A does the marked action and the grid is gone, B closes it
-- without. Out of a fight it also closes by itself when left alone for a few seconds.
-- What an action can be (set up in a window: /kk controller pad, or the button in the module's settings):
--   * a spell, an item or a macro of yours (picked from a list, or dropped on the slot)
--   * a window (map, bags, character ...)
--   * an emote
--   * another action: targeting, follow, dismount, inspect (the target's menu, as the game's gamepad interface
--     has it) ... and a few of the game's own keys (interact, autorun)
-- Kept per class (spells differ), with a starting set of windows, emotes and targeting.
-- The same list of actions is the macro wheels' (Modules/ControllerWheel.lua) and the controller bar's (a KK
-- macro made for one, Modules/ControllerBar.lua): Pad.Choose shows it, Pad.Secure says how a secure button
-- does an action, Pad.Macro makes the macro.
--
-- How: everything a fight allows is done by the game's secure code. A secure button (KuroKitControllerPad)
-- takes the four buttons' presses: it shows the grid, keeps the marked slot, and binds A to that slot's secure
-- action button (spell / item / macro / a line of macro text for emotes and targeting) and B to closing; each
-- action button closes the grid before it acts (a wrapped OnClick). While the grid is up the context button
-- of Modules/Controller.lua stands aside (its frame is told "paused" and given X back on closing).
-- A window opens by a click on the game's own button for it, its micro menu's (CharacterMicroButton ...),
-- through a line of macro text ("/click"): the game's own secure click, so the protected ones (the spellbook,
-- the talents) open too, in a fight as well. A window that has no such button (the map, the bags, the friends)
-- and one of the game's own keys (interact, autorun) can only be bound straight to A, as the keyboard has it,
-- with our code closing the grid after: in a fight, where our code may not unbind, such a slot closes the grid
-- without acting (a fight that starts or ends with the grid up swaps A). A window's binding run from addon code
-- is no way: the game blocks that for its protected windows, with a "KuroKit has been blocked" notice.
-- Cost: nothing until a pad button is pressed; the setup window is built when first opened.
local _, ns = ...

local Pad = {}
ns.ControllerPad = Pad

local HEADER, BUTTON = "KuroKitControllerPad", "KuroKitControllerPadButton"
local CLOSE = "CLICK " .. HEADER .. ":close"
local COLS, ROWS = 5, 4
local SLOTS = COLS * ROWS
local STAY = 6                 -- seconds the grid stays when left alone (out of a fight)
local ICON, STEP, EDGE = 40, 46, 14   -- a slot's icon, the slots' pitch, the panel's margin
local EMPTY = "Interface\\PaperDoll\\UI-Backpack-EmptySlot"
local SPEECH = "Interface\\GossipFrame\\GossipGossipIcon"

-- Windows: key -> label, icon, then how it opens: click = the game's own button for it (a secure "/click": in
-- a fight too), or command = the game's binding (bound straight to the pad's A: not in a fight) and run = a
-- line of script (a wheel's and a bar macro's way, where there is nothing to bind); look = the picture the
-- game's own gamepad menu radial gives it (Blizzard_Gamepad/UI/Radials/GamepadRadial.lua).
local MENUS = {
    map = { "Map", "Interface\\Icons\\INV_Misc_Map_01", command = "TOGGLEWORLDMAP", run = "ToggleWorldMap()",
        look = "gamepad-radial-icon-quests" },
    bags = { "Bags", "Interface\\Icons\\INV_Misc_Bag_08", command = "OPENALLBAGS", run = "ToggleAllBags()",
        look = "gamepad-radial-icon-bags" },
    character = { "Character", "Interface\\Icons\\INV_Chest_Chain", click = "CharacterMicroButton",
        look = "gamepad-radial-icon-character" },
    quests = { "Quest log", "Interface\\Icons\\INV_Scroll_03", click = "QuestLogMicroButton",
        look = "gamepad-radial-icon-quests" },
    spellbook = { "Spellbook", "Interface\\Icons\\INV_Misc_Book_09", click = "SpellbookMicroButton",
        look = "gamepad-radial-icon-spellbook" },
    talents = { "Talents", "Interface\\Icons\\Ability_Marksmanship", click = "TalentMicroButton",
        look = "gamepad-radial-icon-talents" },
    professions = { "Professions", "Interface\\Icons\\INV_Misc_Note_01", click = "ProfessionMicroButton",
        look = "gamepad-radial-icon-professions" },
    social = { "Friends", "Interface\\Icons\\INV_Misc_GroupLooking", command = "TOGGLESOCIAL",
        run = "ToggleFriendsFrame(1)", look = "gamepad-radial-icon-social" },
    guild = { "Guild & communities", "Interface\\Icons\\INV_Shirt_GuildTabard_01", click = "GuildMicroButton",
        look = "gamepad-radial-icon-communities" },
    groupfinder = { "Group finder", "Interface\\Icons\\INV_Helmet_08", click = "LFDMicroButton",
        look = "gamepad-radial-icon-groupfinder" },
    collections = { "Collections", "Interface\\Icons\\Ability_Mount_RidingHorse", click = "CollectionsMicroButton",
        look = "gamepad-radial-icon-collections" },
    calendar = { "Calendar", "Interface\\Icons\\INV_Misc_PocketWatch_01", run = "ToggleCalendar()",
        look = "gamepad-radial-icon-calendar" },
    -- (the game menu itself, by its own button: Escape's other work, closing and clearing, is B's)
    -- (the game's micro button opens its menu only under the mouse: our own secure button does, out of a fight)
    gamemenu = { "Game menu", "Interface\\Icons\\INV_Misc_Gear_01", click = "KuroKitControllerGameMenu",
        look = "gamepad-radial-icon-gamemenu" },
}
local MENU_ORDER = { "map", "bags", "character", "quests", "spellbook", "talents", "professions", "social", "guild",
    "groupfinder", "collections", "calendar", "gamemenu" }

-- Other actions: key -> label, icon, and a line of macro text (secure: a fight allows it) or one of the
-- game's binding commands that no macro can do (bound straight to the button: not in a fight).
local ACTIONS = {
    enemy = { "Nearest enemy", "Interface\\Icons\\Ability_Hunter_SniperShot", slash = "/targetenemy" },
    friend = { "Next friend", "Interface\\Icons\\Spell_Holy_Heal", slash = "/targetfriend" },
    self = { "Target yourself", "Interface\\Icons\\Spell_Holy_SealOfProtection", slash = "/target player" },
    last = { "Last target", "Interface\\Icons\\Ability_Tracking", slash = "/targetlasttarget" },
    assist = { "Assist", "Interface\\Icons\\Ability_Warrior_BattleShout", slash = "/assist" },
    clear = { "Clear target", "Interface\\Icons\\Spell_Nature_Invisibilty", slash = "/cleartarget" },
    follow = { "Follow", "Interface\\Icons\\Ability_Rogue_Sprint", slash = "/follow" },
    attack = { "Attack", "Interface\\Icons\\INV_Sword_04", slash = "/startattack" },
    petattack = { "Pet attack", "Interface\\Icons\\Ability_Hunter_Pet_Wolf", slash = "/petattack" },
    stop = { "Stop casting", "Interface\\Icons\\Spell_Frost_Stun", slash = "/stopcasting" },
    -- (as the game's gamepad interface: your target's menu, with Inspect, Trade, Whisper, Invite ... in it;
    -- by a secure button of ours, Pad.Inspector)
    inspect = { "Inspect (the target's menu)", "Interface\\Icons\\INV_Misc_Spyglass_03", menu = "target",
        look = "crosshair_inspect_32" },
    dismount = { "Dismount", "Interface\\Icons\\Ability_Mount_RidingHorse", slash = "/dismount" },
    interact = { "Interact", "Interface\\Icons\\INV_Misc_Gear_02", command = "INTERACTTARGET" },
    autorun = { "Autorun", "Interface\\Icons\\Ability_Rogue_FleetFooted", command = "TOGGLEAUTORUN" },
    walk = { "Walk / run", "Interface\\Icons\\INV_Boots_05", command = "TOGGLERUN" },
    sheath = { "Sheathe weapon", "Interface\\Icons\\INV_Sword_27", command = "TOGGLESHEATH" },
}
local ACTION_ORDER = { "enemy", "friend", "self", "last", "assist", "clear", "follow", "attack", "petattack", "stop",
    "inspect", "dismount", "interact", "autorun", "walk", "sheath" }
local INSPECT = "KuroKitControllerInspect"   -- (the secure button that opens the target's menu)
local GAME_MENU = "KuroKitControllerGameMenu"   -- (the secure button that opens the game menu)
local EMOTE_LOOK = 3750314                    -- (the game's gamepad radial's picture for an emote)

local EMOTES = { "WAVE", "HELLO", "BYE", "THANK", "WELCOME", "CHEER", "DANCE", "BOW", "SALUTE", "LAUGH", "NOD", "NO",
    "POINT", "SIT", "KNEEL", "SLEEP", "CRY", "ROAR", "FLEX", "APPLAUD", "CONGRATULATE", "FOLLOW", "WAIT", "HEALME",
    "OOM", "HELPME", "INCOMING", "CHARGE", "FLEE", "TRAIN" }

-- The set a class starts with, row by row.
local START = {
    [1] = { kind = "menu", key = "map" }, [2] = { kind = "menu", key = "bags" },
    [3] = { kind = "menu", key = "character" }, [4] = { kind = "menu", key = "quests" },
    [5] = { kind = "menu", key = "spellbook" },
    [6] = { kind = "menu", key = "talents" }, [7] = { kind = "menu", key = "social" },
    [8] = { kind = "menu", key = "gamemenu" },
    [11] = { kind = "emote", token = "WAVE" }, [12] = { kind = "emote", token = "THANK" },
    [13] = { kind = "emote", token = "DANCE" }, [14] = { kind = "emote", token = "CHEER" },
    [15] = { kind = "emote", token = "HELLO" },
    [16] = { kind = "action", key = "self" }, [17] = { kind = "action", key = "friend" },
    [18] = { kind = "action", key = "last" }, [19] = { kind = "action", key = "assist" },
    [20] = { kind = "action", key = "enemy" },
}

local header                 -- the secure button the pad's presses go to
local grid                   -- the panel
local cells, marks, buttons = {}, {}, {}   -- per slot: its icon, its mark, its secure action button
local names = {}             -- per slot: the action's name (the panel's caption while it is marked)
local padKeys, padOn = {}, false   -- [direction] = the keys of that pad button; whether the pad is bound
local context, onClose       -- Modules/Controller.lua's context button frame, and its "the grid closed"
local activity = 0           -- counts what happens on the grid (its timer goes by the last)
local config                 -- the setup window

---------------------------------------------------------------------------
-- What is on the pad
---------------------------------------------------------------------------
local function Entries()
    local module = ns:GetModule("Controller")
    local db = module and module.db
    if not db then return {} end
    local _, class = UnitClass("player")
    class = class or "ANY"
    db.pad = nil   -- (the first build's sixteen slots in four groups)
    db.grid = db.grid or {}
    if not db.grid[class] then
        local set = {}
        for i, entry in pairs(START) do
            set[i] = {}
            for k, v in pairs(entry) do set[i][k] = v end
        end
        db.grid[class] = set
    end
    return db.grid[class]
end

-- An emote's token -> its slash command, as the game names them.
local emoteSlash
local function EmoteSlash(token)
    if not emoteSlash then
        emoteSlash = {}
        for i = 1, 800 do
            local known, slash = _G["EMOTE" .. i .. "_TOKEN"], _G["EMOTE" .. i .. "_CMD1"]
            if type(known) == "string" and type(slash) == "string" then emoteSlash[known] = slash end
        end
    end
    return emoteSlash[token] or ("/" .. token:lower())
end

local function EmoteName(token)
    local slash = EmoteSlash(token)
    return slash:sub(2, 2):upper() .. slash:sub(3)
end

-- An action's icon and name, and the picture the game's gamepad interface gives it where it has one (an atlas's
-- name, or a file's number): the wheels draw that.
local function Describe(entry)
    if not entry then return EMPTY, "" end
    if entry.kind == "spell" then
        return C_Spell.GetSpellTexture(entry.id) or EMPTY, C_Spell.GetSpellName(entry.id) or "Spell"
    elseif entry.kind == "item" then
        return C_Item.GetItemIconByID(entry.id) or EMPTY, C_Item.GetItemInfo(entry.id) or "Item"
    elseif entry.kind == "macro" then
        local name, icon = GetMacroInfo(entry.name)
        return icon or EMPTY, name or entry.name
    elseif entry.kind == "menu" and MENUS[entry.key] then
        return MENUS[entry.key][2], MENUS[entry.key][1], MENUS[entry.key].look
    elseif entry.kind == "action" and ACTIONS[entry.key] then
        return ACTIONS[entry.key][2], ACTIONS[entry.key][1], ACTIONS[entry.key].look
    elseif entry.kind == "emote" then
        return SPEECH, EmoteName(entry.token), EMOTE_LOOK
    end
    return EMPTY, ""
end
Pad.Describe = Describe

---------------------------------------------------------------------------
-- The secure part
---------------------------------------------------------------------------
-- Closing, by secure code (SELF: the header): A and B are no longer the grid's, the context button has X
-- again (in a fight by what its own state says; out of one our code sets it as the grid hides, which is why
-- the hiding comes last), and the grid goes.
local CLOSING = [[
    local grid, ctx = SELF:GetFrameRef("grid"), SELF:GetFrameRef("context")
    SELF:ClearBindings()
    if ctx then
        ctx:SetAttribute("paused", nil)
        if PlayerInCombat() and ctx:GetAttribute("state-reach") == "interact" then
            ctx:SetBinding(true, "PAD3", "INTERACTTARGET")
        end
    end
    grid:Hide()
]]

-- Before a slot's button acts: the grid closes.
local UNBIND = "if down then\n" .. CLOSING:gsub("SELF", "owner") .. "\nend"

-- A press of a pad button (the header's click; its "mouse button" says which: up, right, down, left, or
-- close): the grid comes up, or the mark moves; A is bound to the marked slot.
local PRESS = ([[
    if not down then return end
    if button == "close" then
        CLOSING
        return
    end
    local grid, ctx = self:GetFrameRef("grid"), self:GetFrameRef("context")
    local sel = self:GetAttribute("sel") or 1
    if grid:IsShown() then
        if button == "up" then
            sel = sel - COLS
            if sel < 1 then sel = sel + SLOTS end
        elseif button == "down" then
            sel = sel + COLS
            if sel > SLOTS then sel = sel - SLOTS end
        elseif button == "left" then
            sel = (sel - 1) % COLS == 0 and sel + COLS - 1 or sel - 1
        elseif button == "right" then
            sel = sel % COLS == 0 and sel - COLS + 1 or sel + 1
        end
        self:SetAttribute("sel", sel)
    else
        grid:Show()
        if ctx then
            ctx:SetAttribute("paused", true)
            ctx:ClearBindings()
        end
        self:SetBinding(true, "PAD2", "CLOSE")
    end
    for i = 1, SLOTS do
        local mark = self:GetFrameRef("mark" .. i)
        if i == sel then mark:Show() else mark:Hide() end
    end
    self:SetBinding(true, "PAD1", self:GetAttribute((PlayerInCombat() and "fight" or "pick") .. sel))
]]):gsub("CLOSING", (CLOSING:gsub("SELF", "self"))):gsub("COLS", COLS):gsub("SLOTS", SLOTS)
    :gsub('"CLOSE"', ("%q"):format(CLOSE))

-- How a secure action button does an action -> its type, and the one attribute more it needs (name, value);
-- nil where only a binding of the game's does it (one of its own keys).
local function Secure(entry)
    if not entry then return nil end
    if entry.kind == "spell" then
        return "spell", "spell", entry.id
    elseif entry.kind == "item" then
        return "item", "item", "item:" .. entry.id
    elseif entry.kind == "macro" then
        return "macro", "macro", entry.name
    elseif entry.kind == "emote" then
        return "macro", "macrotext", EmoteSlash(entry.token)
    elseif entry.kind == "menu" and MENUS[entry.key] then
        local window = MENUS[entry.key]
        if window.click then return "macro", "macrotext", "/click " .. window.click end
        if window.run then return "macro", "macrotext", "/run " .. window.run end
    elseif entry.kind == "action" and ACTIONS[entry.key] then
        local action = ACTIONS[entry.key]
        if action.slash then return "macro", "macrotext", action.slash end
        if action.menu then return "togglemenu", "unit", action.menu end
    end
    return nil
end
Pad.Secure = Secure
-- (the attributes Secure may set, all cleared before)
Pad.FIELDS = { "spell", "item", "macro", "macrotext", "unit" }

-- A secure action button made to do an action (out of a fight).
local function Arm(button, entry)
    button:SetAttribute("type", nil)
    for _, name in ipairs(Pad.FIELDS) do button:SetAttribute(name, nil) end
    local kind, field, value = Secure(entry)
    if not kind then return end
    button:SetAttribute("type", kind)
    button:SetAttribute(field, value)
end

-- The button that opens your target's menu, as the game's gamepad interface's inspect does (a secure click:
-- the menu's protected lines work too). Made out of a fight -> whether it is there.
local inspector
function Pad.Inspector()
    if inspector then return true end
    if InCombatLockdown() then return false end
    inspector = CreateFrame("Button", INSPECT, UIParent, "SecureActionButtonTemplate")
    inspector:RegisterForClicks("AnyUp")
    inspector:SetAttribute("type", "togglemenu")
    inspector:SetAttribute("unit", "target")
    -- The game menu, by secure code (as the game's own gamepad menu wheel shows it): the menu makes its buttons
    -- each time it shows, so shown by our plain code they would be ours (Settings, Edit Mode, Log Out blocked).
    -- Its micro button opens it only with the mouse over it. Secure code may show it out of a fight only; a
    -- second press leaves it to B (Escape), which the game's own closing goes by.
    if GameMenuFrame then
        local menu = CreateFrame("Button", GAME_MENU, UIParent, "SecureHandlerClickTemplate")
        menu:RegisterForClicks("AnyUp")
        menu:SetFrameRef("menu", GameMenuFrame)
        menu.Opened = function()
            if SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPEN then PlaySound(SOUNDKIT.IG_MAINMENU_OPEN) end
        end
        menu:SetAttribute("_onclick", [[
            if PlayerInCombat() then return end
            local frame = self:GetFrameRef("menu")
            if frame:IsShown() then return end
            frame:Show()
            self:CallMethod("Opened")
        ]])
    end
    return true
end

-- The lines of a macro that does an action (the bar's: a macro of ours made for it), nil where none can.
function Pad.Body(entry)
    local kind, field, value = Secure(entry)
    if field == "macrotext" then return value end
    if kind == "togglemenu" then return "/click " .. INSPECT end
    return nil
end

-- One of our macros that does an action (for a spot of the controller's bar: "KK" and its word, account-wide),
-- made or brought up to date out of a fight -> its name, nil where none could be (no room left among the macros).
function Pad.Macro(entry)
    local body = Pad.Body(entry)
    if not body or InCombatLockdown() or not (CreateMacro and EditMacro and GetMacroIndexByName) then return nil end
    if body == "/click " .. INSPECT then Pad.Inspector() end
    local word = entry.key or (entry.token and entry.token:lower()) or ""
    local name = ("KK " .. word:sub(1, 1):upper() .. word:sub(2)):sub(1, 16)
    local icon = Describe(entry)
    if type(icon) == "string" then icon = icon:gsub("^Interface\\Icons\\", "") end
    local index = GetMacroIndexByName(name) or 0
    if index == 0 then
        if not pcall(CreateMacro, name, icon, body) then return nil end
    else
        pcall(EditMacro, index, name, icon, body)
    end
    return name
end

-- What A is bound to on a slot, out of a fight and in one.
local function Picks(i, entry)
    local action = entry and entry.kind == "action" and ACTIONS[entry.key]
    if action and action.command then return action.command, CLOSE end
    local window = entry and entry.kind == "menu" and MENUS[entry.key]
    if window and not window.click then return window.command, CLOSE end
    local click = entry and ("CLICK %s%d:LeftButton"):format(BUTTON, i) or CLOSE
    return click, click
end

-- Our side of closing: out of a fight, after a pick the secure code didn't see (one of the game's own keys),
-- or when the grid was left alone.
local function Close()
    if not header or InCombatLockdown() or not grid:IsShown() then return end
    ClearOverrideBindings(header)
    if context then context:SetAttribute("paused", nil) end
    grid:Hide()
end

-- Something happened on the grid: it stays for a while longer.
local function Touch()
    activity = activity + 1
    local mine = activity
    C_Timer.After(STAY, function()
        if mine == activity then ns.safecall(Close) end
    end)
end

-- A fight starts or ends with the grid up: A goes by that side's list (the event of a start comes just before
-- bindings are locked), and after a fight the grid is on its timer again.
local function Rebind(fight)
    if not grid or not grid:IsShown() then return end
    local sel = header:GetAttribute("sel") or 1
    SetOverrideBinding(header, true, "PAD1", header:GetAttribute((fight and "fight" or "pick") .. sel))
    if not fight then Touch() end
end

local function Build()
    if header then return end
    header = CreateFrame("Button", HEADER, UIParent, "SecureHandlerClickTemplate")
    header:RegisterForClicks("AnyDown", "AnyUp")
    header:SetAttribute("_onclick", PRESS)
    grid = CreateFrame("Frame", HEADER .. "Grid", UIParent, "SecureFrameTemplate, BackdropTemplate")
    grid:SetSize(EDGE * 2 + (COLS - 1) * STEP + ICON, EDGE * 2 + (ROWS - 1) * STEP + ICON + 34)
    grid:SetPoint("CENTER", UIParent, "CENTER", 0, -110)
    grid:SetFrameStrata("DIALOG")
    grid:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14,
        insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    grid:SetBackdropColor(0, 0, 0, 0.85)
    grid:Hide()
    header:SetFrameRef("grid", grid)
    local caption = grid:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    caption:SetPoint("BOTTOM", grid, "BOTTOM", 0, 26)
    local keys = grid:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    keys:SetPoint("BOTTOM", grid, "BOTTOM", 0, 10)
    keys:SetText(("%s use    %s close"):format(GetBindingText("PAD1", 1) or "A", GetBindingText("PAD2", 1) or "B"))
    for i = 1, SLOTS do
        local col, row = (i - 1) % COLS, math.floor((i - 1) / COLS)
        local x, y = EDGE + col * STEP + ICON / 2, -(EDGE + row * STEP + ICON / 2)
        local icon = grid:CreateTexture(nil, "ARTWORK")
        icon:SetSize(ICON, ICON)
        icon:SetPoint("CENTER", grid, "TOPLEFT", x, y)
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        local rim = grid:CreateTexture(nil, "OVERLAY")
        rim:SetTexture("Interface\\Buttons\\UI-Quickslot2")
        rim:SetSize(ICON * 64 / 36, ICON * 64 / 36)
        rim:SetPoint("CENTER", icon, "CENTER", 0, -1)
        cells[i] = icon
        -- (the mark: a frame of its own, so that secure code can show it on the slot it is on)
        local mark = CreateFrame("Frame", nil, grid, "SecureFrameTemplate")
        mark:SetSize(ICON + 4, ICON + 4)
        mark:SetPoint("CENTER", grid, "TOPLEFT", x, y)
        local glow = mark:CreateTexture(nil, "OVERLAY")
        glow:SetAllPoints(mark)
        glow:SetTexture("Interface\\Buttons\\CheckButtonHilight")
        glow:SetBlendMode("ADD")
        mark:Hide()
        mark:HookScript("OnShow", function() caption:SetText(names[i] ~= "" and names[i] or "Empty") end)
        header:SetFrameRef("mark" .. i, mark)
        marks[i] = mark
        local button = CreateFrame("Button", BUTTON .. i, UIParent, "SecureActionButtonTemplate")
        button:RegisterForClicks("AnyDown", "AnyUp")
        button:SetAttribute("useOnKeyDown", true)
        header:WrapScript(button, "OnClick", UNBIND)
        buttons[i] = button
    end
    ns:On("PLAYER_REGEN_DISABLED", function() ns.safecall(Rebind, true) end)
    ns:On("PLAYER_REGEN_ENABLED", function() ns.safecall(Rebind, false) end)
    -- (while the grid is up: a pad button keeps it there; A on a window or one of the game's own keys, a pick
    -- the secure code doesn't see, closes it a moment after the key did its work. Every press passes on to the
    -- game; a controller's button comes as a key or as a button of its own, by the client)
    local watch = CreateFrame("Frame", nil, UIParent)
    watch:SetSize(1, 1)
    watch:SetPoint("TOPLEFT")
    watch:Hide()
    watch:SetPropagateKeyboardInput(true)
    watch:EnableKeyboard(true)
    if watch.EnableGamePadButton then watch:EnableGamePadButton(true) end
    local function Pressed(_, key)
        if type(key) ~= "string" or (issecretvalue and issecretvalue(key)) or not grid:IsShown() then return end
        if key == "PAD1" then return C_Timer.After(0, function() ns.safecall(Close) end) end
        for _, keys in pairs(padKeys) do
            for _, mine in ipairs(keys) do
                if mine == key then return Touch() end
            end
        end
    end
    watch:SetScript("OnKeyDown", Pressed)
    watch:SetScript("OnGamePadButtonDown", Pressed)
    grid:HookScript("OnShow", function()
        watch:Show()
        Touch()
    end)
    -- (closed, by whichever side: the context button's own X again, by what is in reach)
    grid:HookScript("OnHide", function()
        watch:Hide()
        activity = activity + 1
        if onClose then ns.safecall(onClose) end
    end)
end

local Redraw

-- From Modules/Controller.lua (out of a fight): the keys of the four pad buttons, whether they are bound,
-- the context button's frame and what to call when the grid closed.
function Pad.Apply(keys, on, contextFrame, closed)
    padKeys, padOn = keys or {}, on and true or false
    context, onClose = contextFrame, closed
    if not padOn then return Close() end
    Build()
    if context then header:SetFrameRef("context", context) end
    local entries = Entries()
    for i = 1, SLOTS do
        local entry = entries[i]
        local window = entry and entry.kind == "menu" and MENUS[entry.key]
        Arm(buttons[i], not (window and not window.click) and entry or nil)   -- (such a window is A's binding)
        local icon, name = Describe(entry)
        cells[i]:SetTexture(icon)
        cells[i]:SetAlpha(entry and 1 or 0.35)
        names[i] = name
        local pick, fight = Picks(i, entry)
        header:SetAttribute("pick" .. i, pick)
        header:SetAttribute("fight" .. i, fight)
    end
    Close()
end

function Pad.IsOpen() return grid ~= nil and grid:IsShown() end

-- A slot gets an action (nil: none); the pad is made anew when a fight allows.
function Pad.Set(i, entry)
    Entries()[i] = entry
    if Redraw then Redraw() end
    ns:OutOfCombat(function()
        if padOn then ns.safecall(Pad.Apply, padKeys, true, context, onClose) end
    end)
end
Pad.Entries, Pad.Describe = Entries, Describe   -- (Describe: the wheels' and the bar's too)

---------------------------------------------------------------------------
-- The setup window
---------------------------------------------------------------------------
local function Line(icon, name) return ("|T%s:16|t %s"):format(tostring(icon), name) end

-- Your spells (not the passive ones, the highest rank of each), by name.
local function Spells()
    local list, seen = {}, {}
    local bank = Enum.SpellBookSpellBank.Player
    for line = 1, C_SpellBook.GetNumSpellBookSkillLines() or 0 do
        local info = C_SpellBook.GetSpellBookSkillLineInfo(line)
        if info and not info.offSpecID then
            for slot = info.itemIndexOffset + 1, info.itemIndexOffset + info.numSpellBookItems do
                local spell = C_SpellBook.GetSpellBookItemInfo(slot, bank)
                if spell and spell.itemType == Enum.SpellBookItemType.Spell and not spell.isPassive and spell.spellID
                    and spell.name and not seen[spell.name]
                    and not C_SpellBook.IsSpellBookItemLowRank(slot, bank) then
                    seen[spell.name] = true
                    list[#list + 1] = { id = spell.spellID, name = spell.name, icon = spell.iconID }
                end
            end
        end
    end
    table.sort(list, function(a, b) return a.name < b.name end)
    return list
end

-- What is in your bags and can be used, by name.
local function Items()
    local list, seen = {}, {}
    for bag = 0, 4 do
        for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            local id = info and info.itemID
            if id and not seen[id] and C_Item.GetItemSpell(id) then
                seen[id] = true
                list[#list + 1] = { id = id, name = C_Item.GetItemInfo(id) or ("item " .. id), icon = info.iconFileID }
            end
        end
    end
    table.sort(list, function(a, b) return a.name < b.name end)
    return list
end

local function Macros()
    local list = {}
    local account, character = GetNumMacros()
    local base = Constants and Constants.MacroConsts and Constants.MacroConsts.MAX_ACCOUNT_MACROS or 120
    for i = 1, (account or 0) do
        local name, icon = GetMacroInfo(i)
        if name then list[#list + 1] = { name = name, icon = icon } end
    end
    for i = base + 1, base + (character or 0) do
        local name, icon = GetMacroInfo(i)
        if name then list[#list + 1] = { name = name, icon = icon } end
    end
    return list
end

local function Where(i)
    return ("Row %d, slot %d"):format(math.floor((i - 1) / COLS) + 1, (i - 1) % COLS + 1)
end

-- A list as a submenu (a long one scrolls); an empty one says so.
local function Submenu(root, title, list, none, each)
    local sub = root:CreateButton(title)
    if #list == 0 then
        sub:CreateButton(none):SetEnabled(false)
    else
        if #list > 18 and sub.SetScrollMode then sub:SetScrollMode(400) end
        for _, item in ipairs(list) do each(sub, item) end
    end
end

-- A window that is there in this game (its button may be missing from it).
local function Present(key)
    local window = MENUS[key]
    return not window.click or _G[window.click] ~= nil
end

-- The list of actions as a menu at owner: title, set(entry) for a choice (nil: empty). how: "pad" (everything,
-- the game's own keys marked "not in a fight"), "wheel" (what a secure button does: no keys of the game's),
-- "bar" (the same, without spells, items and macros, which go on the bar by drag).
function Pad.Choose(owner, title, set, how)
    if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
    local pad = how == "pad"
    MenuUtil.CreateContextMenu(owner, function(_, root)
        root:CreateTitle(title)
        if how ~= "bar" then
            Submenu(root, "Spells", Spells(), "No spells", function(sub, spell)
                sub:CreateButton(Line(spell.icon, spell.name), function() set({ kind = "spell", id = spell.id }) end)
            end)
            Submenu(root, "Items", Items(), "Nothing to use in your bags", function(sub, item)
                sub:CreateButton(Line(item.icon, item.name), function() set({ kind = "item", id = item.id }) end)
            end)
            Submenu(root, "Macros", Macros(), "No macros", function(sub, macro)
                sub:CreateButton(Line(macro.icon, macro.name), function()
                    set({ kind = "macro", name = macro.name })
                end)
            end)
        end
        local windows = {}
        for _, key in ipairs(MENU_ORDER) do
            if Present(key) and (pad or Secure({ kind = "menu", key = key })) then windows[#windows + 1] = key end
        end
        Submenu(root, "Windows", windows, "", function(sub, key)
            local window = MENUS[key]
            local late = pad and not window.click
            sub:CreateButton(Line(window[2], window[1] .. (late and " (not in a fight)" or "")), function()
                set({ kind = "menu", key = key })
            end)
        end)
        Submenu(root, "Emotes", EMOTES, "", function(sub, token)
            sub:CreateButton(EmoteName(token), function() set({ kind = "emote", token = token }) end)
        end)
        local actions = {}
        for _, key in ipairs(ACTION_ORDER) do
            if pad or Secure({ kind = "action", key = key }) then actions[#actions + 1] = key end
        end
        Submenu(root, "Other actions", actions, "", function(sub, key)
            local action = ACTIONS[key]
            sub:CreateButton(Line(action[2], action[1] .. (action.command and " (not in a fight)" or "")), function()
                set({ kind = "action", key = key })
            end)
        end)
        root:CreateDivider()
        root:CreateButton("Empty", function() set(nil) end)
    end)
end

local function Menu(owner, i)
    Pad.Choose(owner, Where(i), function(entry) Pad.Set(i, entry) end, "pad")
end

-- A spell, an item or a macro on the pointer, dropped on a slot.
local function Drop(i)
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
    if not entry then return false end
    ClearCursor()
    Pad.Set(i, entry)
    return true
end

function Redraw()
    if not config then return end
    local entries = Entries()
    for i, slot in ipairs(config.slots) do
        local icon = Describe(entries[i])
        slot.icon:SetTexture(icon)
        slot.icon:SetAlpha(entries[i] and 1 or 0.5)
    end
end

local function ConfigBuild()
    config = CreateFrame("Frame", "KuroKitControllerPadConfig", UIParent, "ButtonFrameTemplate")
    ButtonFrameTemplate_HidePortrait(config)
    config:SetSize(340, 370)
    config:SetPoint("CENTER")
    config:SetFrameStrata("HIGH")
    config:SetToplevel(true)
    config:EnableMouse(true)
    config:SetMovable(true)
    config:RegisterForDrag("LeftButton")
    config:SetScript("OnDragStart", config.StartMoving)
    config:SetScript("OnDragStop", config.StopMovingOrSizing)
    if config.SetTitle then config:SetTitle("Controller macro pad") end
    tinsert(UISpecialFrames, "KuroKitControllerPadConfig")
    local hint = config:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    hint:SetPoint("BOTTOM", config, "BOTTOM", 0, 40)
    hint:SetWidth(300)
    hint:SetText("Click a slot to choose what it does, or drop a spell, an item or a macro on it. In the game: "
        .. "a press of the pad brings the grid up, its arrows move the mark, A uses the slot, B closes.")
    config.slots = {}
    local left, top = (340 - ((COLS - 1) * STEP + ICON)) / 2 + ICON / 2, -80
    for i = 1, SLOTS do
        local slot = CreateFrame("Button", nil, config)
        slot:SetSize(ICON, ICON)
        slot:SetPoint("CENTER", config, "TOPLEFT", left + ((i - 1) % COLS) * STEP,
            top - math.floor((i - 1) / COLS) * STEP)
        slot.icon = slot:CreateTexture(nil, "ARTWORK")
        slot.icon:SetAllPoints(slot)
        slot.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        slot:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
        slot:RegisterForClicks("AnyUp")
        slot:SetScript("OnClick", function(self)
            if not Drop(i) then Menu(self, i) end
        end)
        slot:SetScript("OnReceiveDrag", function() Drop(i) end)
        slot:SetScript("OnEnter", function(self)
            local _, label = Describe(Entries()[i])
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(label ~= "" and label or "Empty")
            GameTooltip:AddLine(Where(i), 1, 1, 1)
            GameTooltip:Show()
        end)
        slot:SetScript("OnLeave", function() GameTooltip:Hide() end)
        config.slots[i] = slot
    end
end

-- /kk controller pad, and the button in the module's settings.
function Pad.Config()
    if not config then
        ConfigBuild()
        config:Hide()
    end
    Redraw()
    config:SetShown(not config:IsShown())
end
