-- Quest Dialogue (the light replacement for DialogueUI): Blizzard's own
-- quest, gossip and book windows, left where and as they are, and polished
-- in place.
--   keys       Space (on the controller its first button) is the page's way
--              forward: read on while there is more text below, then Accept /
--              Continue / Complete; on a list the first quest you can hand
--              in, else the first on offer (never a plain gossip option:
--              those can cost money). On a quest you can't hand in yet it
--              says goodbye. 1-9 pick a list entry, or a reward (picking is
--              all: Complete still takes Space or a click). In a book Space
--              turns the page and Backspace turns it back. The controller's
--              second button leaves.
--              Safety: nothing with Shift / Ctrl / Alt held, nothing in
--              combat (the keys are the game's again), a short pause after
--              every page so one press can't answer two, and a key that
--              isn't ours goes on to the game.
--   hints      a small bronze key cap beside the button Space presses (on a
--              list: bottom left, with the quest it would pick), numbers in
--              front of list entries and on reward choices
--   reading    more air between the lines of quest text (QuestFont, so the
--              quest log too), pages fade in softly, the game's "instant
--              quest text" switched on once (the scrolling text keeps Accept
--              greyed out until it is done)
--   quest      its level in the difficulty colour, its kind (Elite,
--              Dungeon...) and group size in the band under the title bar
--   hand-in    required items show how many you have ("3/8", red when short)
--   view       the quest, gossip and book windows as our own view
--              (QuestPage.lua; option): what is said as a line at the bottom
--              of the screen, a passage at a time (Tab and the mouse wheel
--              step on, Backspace back), and everything you act on floating
--              at the right, always there. So Space acts at once there, with
--              nothing to read on first; in a book it reads on, then turns
--              the page, then closes it. With a controller the D-pad moves
--              over list rows and reward choices and steps the line. The
--              game's windows stay under it, out of sight, and keep doing
--              the work.
--   look       without the view (and for books): the game's windows a fifth
--              larger (until you scale one yourself: Movable Windows), list
--              entries as inked boxes with room around the text, the scroll
--              bar gone while there is nothing to scroll, the window fading
--              in
--   stage      while you talk (quest and gossip windows, not books) the rest
--              of the interface fades out, the chat log stays, and soft dark
--              bars close in from the top and bottom of the screen; back at
--              once in combat, in a cinematic, and for the rest of the
--              conversation as soon as you press any other key (bags, map,
--              moving; not the chat keys). Option.
--   camera     turns to who you talk to, as DialogueUI's does: it zooms in
--              as far as suits their size, lowers itself to eye level, pitches toward
--              the speaker and puts your character to the side away from
--              the window; everything back as it was afterwards. Option.
--   narration  with Spoken installed: the word being read is marked in the
--              window's own text, which scrolls along with it (in the view:
--              the line follows the voice from passage to passage)
-- Blizzard's gamepad interface: our view works under it too. Its windows
-- stay out of sight under the view as ever (their footer with them), its
-- cursor is out of sight meanwhile, and the controller's buttons are ours
-- while the view is up (the key frame takes them before the game's bindings
-- do): the same buttons as with that interface off. A popup that comes up
-- gets the buttons and the cursor back. Without our view (the option off)
-- the game's gamepad windows are left alone: no keys, hints, stage or camera.
-- Steps aside while DialogueUI is loaded (it switches Blizzard's windows off).
--
-- How: nothing of Blizzard's is replaced. Post-hooks (HookScript on the
-- panels' OnShow: the XML holds their handlers by reference, so a hook on the
-- global names alone would miss them) and our own child regions.
-- Keys: one frame of ours takes key presses while a window is up and passes
-- on what it doesn't use (SetPropagateKeyboardInput, which is off limits in
-- combat: the frame hides when combat starts). It presses Blizzard's own
-- buttons, so their checks (reward not chosen, PvP quest, gold cost) stay.
-- Numbers in the gossip list: post-hooks on the row mixins' Setup, set before
-- the first row exists, so Blizzard measures the rows with the number in.
-- Stage: UIParent's alpha, with the windows that must stay (SetIgnoreParentAlpha
-- on them, harmless otherwise); Spoken's narrator window is moved onto our
-- stage through its public SetPlayerHost, or, while our own view shows what
-- is said itself, onto a frame that is never shown (so it is out of sight
-- and back in its place afterwards, still reading). Two things don't go with
-- UIParent's alpha. A 3D model (a PlayerModel and its kin, another addon's
-- portraits say) draws at its own alpha: every model frame under UIParent is
-- looked up as the interface goes out (one walk over the frames) and its
-- model alpha goes down and comes back with the interface's. The minimap's
-- blips are drawn by the game: the minimap is hidden once the interface is
-- out and shown again first thing. A watchdog ticks once a second
-- while the interface is out or the camera is ours so neither can stay so.
-- Camera: the game's interact focus (the test_camera... settings; their
-- values before are kept in the saved settings until they are put back, so
-- a crash can't leave them set), "pitchlimit" lowered during the way in and
-- released again, CameraZoomIn / Out. How far in: by the speaker's height,
-- read from their model's bounding box once it has loaded in a ModelScene of
-- our own that is never seen (DialogueUI's idea); a few yards where that
-- can't be read. The game answers the first of those
-- settings after every login or reload with its "experimental camera
-- features" popup (there is no accepting it for good): its event is taken
-- off the game's event frame right before our first use, as DialogueUI does.
-- Narration: Spoken's public API (GetCaption: the word being read;
-- SplitCaption: our own copy of the text cut the same way). In our own view
-- the word itself is coloured (the text set again with a colour code round
-- it); in the game's windows nothing of the text is changed and a mark goes
-- behind the word, its place from
-- FontString:CalculateScreenAreaFromCharacterSpan.
-- Cost: nothing while no window is up; per page a handful of calls; per
-- frame the fades and the camera's way in and out (about a second), and one
-- call into Spoken while a window is up with it installed.
local _, ns = ...

local M = ns:NewModule("QuestDialogue", {
    title = "Quest Dialogue",
    group = "Quests",
    desc = "Quests and gossip as a scene instead of a window: what is said in large type at the bottom of the "
        .. "screen, a passage at a time, with the objectives, rewards and answers floating at the right. Space "
        .. "accepts, continues or completes at once (on a list: the first quest to hand in, else the first on "
        .. "offer), 1-9 pick a list entry or a reward, Tab or the mouse wheel steps through the text (Backspace "
        .. "back). With Spoken the line follows the voice and the word being read is marked. The camera turns to "
        .. "who you talk to and the interface steps aside. Books read the same way: Space reads on, then turns the "
        .. "page, then closes the book. With a controller the D-pad moves over the rows and steps the line. Steps "
        .. "aside while DialogueUI is enabled. /kk questdialogue shows what it sees.",
    defaults = { hideUI = true, camera = true, page = true },
    options = {
        { type = "checkbox", key = "page", name = "Dialogue view instead of windows",
          tooltip = "Quests, gossip and books without a window: what is said at the bottom of the screen in large "
              .. "type, a passage at a time (Tab, the mouse wheel or a click for the next; Backspace or right click "
              .. "back), and the objectives, rewards and answers floating at the right, always there. Off: the "
              .. "game's own windows, polished in place (there Space reads on before it accepts). A book page with "
              .. "a picture always uses the game's window." },
        { type = "checkbox", key = "camera", name = "Camera turns to who you talk to",
          tooltip = "While you talk to someone the camera zooms in as far as suits their size, comes down to eye "
              .. "level, looks at them and puts your character to the side. Zoom and camera settings go back to "
              .. "what they were afterwards. The "
              .. "game's warning about experimental camera features no longer pops up with this on. Off if camera "
              .. "movement bothers you." },
        { type = "checkbox", key = "hideUI", name = "Hide the interface while talking",
          tooltip = "While a quest or gossip window is open (or a book, in the dialogue view) the rest of the "
              .. "interface fades out and dark bars close in from the top and bottom; the chat log stays. It comes "
              .. "back when the window closes, in combat, "
              .. "and as soon as you press any key that isn't Space, a number or a chat key (bags, map, moving)." },
    },
})

local LINE_SPACING = 3        -- px between lines of quest text (Blizzard: 0)
local PAGE_FADE = 0.25        -- seconds a page takes to fade in
local GUARD = 0.25            -- seconds after a page came up (or was answered) that Space waits
local READ_SLACK = 6          -- px of text below the window that don't count as "more to read"
local MAX_KEYS = 9
local UI_FADE = 0.3           -- seconds the interface takes to fade out / in
local LINGER = 0.25           -- seconds without a window before the interface comes back (page changes)
local BAR_HEIGHT = 0.2        -- the dark bars: share of the screen's height each
local BAR_ALPHA = 0.6         -- ...and how dark at the screen's edge
local TAG_HEIGHT, TAG_PAD, TAG_GAP = 16, 6, 6
local TAG_TITLE_WIDTH = 210   -- the quest's name on a list's key cap
local SHORT_COLOR = { 1, 0.3, 0.25 } -- a required item you don't have enough of
local READ_ON = "read on"
local WINDOW_SCALE = 1.2      -- the windows' size until you scale one yourself (Movable Windows)
local INTRO = 0.2             -- seconds a window takes to fade in when a conversation starts
local ROW_PAD, ROW_MIN = 10, 24 -- a list row: this much taller than its text, at least this tall
local ROW_EDGE = { 0.3, 0.17, 0.04, 0.5 }   -- its inked edge
local ROW_FILL = { 1, 0.93, 0.74, 0.55 }    -- ...and inside (laid over the edge's colour)
-- The camera while you talk (the recipe DialogueUI uses).
local CAM_IN, CAM_OUT = 1, 0.5 -- seconds in and out
local CAM_ZOOM = 4            -- yards it zooms in to (never out) while the speaker's height isn't known
local CAM_ZOOM_PER, CAM_ZOOM_BASE = 1.7, 0.5 -- ...and by their height: this many yards per yard of it, plus this
local CAM_ZOOM_NEAR, CAM_ZOOM_FAR = 2.5, 22  -- ...within these
local CAM_MEASURE = 0.12      -- seconds the zoom waits for that height (their model has to load)
local CAM_MIN_ZOOM = 1.5      -- closer than this (first person) it is left alone
local CAM_SHOULDER = 1.5      -- how far your character steps aside
local CAM_PITCH = 15          -- the pitch limit it comes down to on the way in (the game's: 88)
local CAM_CVARS = { "test_cameraTargetFocusInteractEnable", "test_cameraTargetFocusInteractStrengthPitch",
    "test_cameraTargetFocusInteractStrengthYaw", "test_cameraOverShoulder", "test_cameraHeadMovementStrength",
    "CameraKeepCharacterCentered", "CameraReduceUnexpectedMovement" }
-- Keys (by what they are bound to) that don't call the interface back.
local QUIET = { OPENCHAT = true, OPENCHATSLASH = true, REPLY = true, REPLY2 = true, CHATPAGEUP = true,
    CHATPAGEDOWN = true, CHATBOTTOM = true, SCREENSHOT = true, TOGGLEMUSIC = true, TOGGLESOUND = true,
    MASTERVOLUMEUP = true, MASTERVOLUMEDOWN = true }
local MARK_COLOR = { 0.8, 0.38, 0.05, 0.4 } -- the word being read: behind it, in the game's windows
local MARK_TEXT = "|cffffcf1a"  -- ...and in our own view the word itself, in this colour
local MARK_AHEAD = 6          -- words a line may differ from the narration before a word goes unmarked

-- Windows that stay while the rest of the interface is out.
local KEEP = { "QuestFrame", "GossipFrame", "ItemTextFrame", "GameTooltip", "ItemRefTooltip", "ShoppingTooltip1",
    "ShoppingTooltip2", "StaticPopup1", "StaticPopup2", "StaticPopup3", "StaticPopup4", "UIErrorsFrame",
    "DropDownList1", "DropDownList2", "TalkingHeadFrame", "SubtitlesFrame", "SmartNavigation" }
local SCROLLS = { detail = "QuestDetailScrollFrame", progress = "QuestProgressScrollFrame",
    reward = "QuestRewardScrollFrame", greeting = "QuestGreetingScrollFrame", book = "ItemTextScrollFrame" }
local MODIFIERS = { LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true, LALT = true, RALT = true,
    LMETA = true, RMETA = true }

local standby = false     -- DialogueUI is loaded, or DS Forever plays the game: nothing of ours runs (who)
local keys                -- the frame that takes the key presses
local pageAt = 0          -- when the page last changed or was answered
local questTag, gossipTag -- the key caps
local facts               -- the quest's level and kind
local host, bars, driver  -- the stage: Spoken's host, the dark bars, the fade
local away, spokenAt      -- a frame never shown, for Spoken's window; where that window was last put
local cursorAway = false  -- the game's gamepad cursor is out of sight
local hidden = false      -- the interface is (going) out
local revealed = false    -- you reached for the interface during this conversation
local alpha = 1           -- UIParent's alpha as last set here
local watchdog
local kept = {}           -- [frame] = true: stays with the windows
local models = {}         -- [a 3D model's frame] = its own alpha, while the interface is out
local mapOut = false      -- the minimap is hidden (by us)
local list, listAt = {}   -- the gossip window's entries in its order, and the GetTime() they were read at
local lastTalk = -10      -- when a quest or gossip window last came or went
local fades = setmetatable({}, { __mode = "k" }) -- [frame] = its fade-in

-- What the page (QuestPage.lua) shares with this file: filled in below.
local D = { M = M }
ns.QuestDialogue = D

local function Secret(v) return issecretvalue and issecretvalue(v) end

-- Whether our own page stands in for the game's quest and gossip windows.
local function ViewOn() return D.view ~= nil and D.view.On() and true or false end

-- Whether `page` shows in that view: a book only while its page fits there
-- (not one with a picture, or still being deciphered).
local function InView(page)
    return ViewOn() and (page ~= "book" or D.view.BookFits()) and true or false
end

local function GamepadUI()
    return InputUtil and InputUtil.IsGamepadUIEnabled and InputUtil.IsGamepadUIEnabled() and true or false
end

-- The game's gamepad interface with its own windows (our view off): theirs,
-- nothing of ours runs.
local function PadOnly() return GamepadUI() and not ViewOn() end

-- A popup is up (a confirmation, say): the controller is its.
local function PopupUp()
    for i = 1, STATICPOPUP_NUMDIALOGS or 4 do
        local popup = _G["StaticPopup" .. i]
        if popup and popup:IsShown() then return true end
    end
    return false
end

-- Which page is up: "detail", "progress", "reward", "greeting" (the quest
-- window), "gossip" or "book"; nil for none.
local function Page()
    if QuestFrame:IsShown() then
        if QuestFrameDetailPanel:IsShown() then return "detail" end
        if QuestFrameProgressPanel:IsShown() then return "progress" end
        if QuestFrameRewardPanel:IsShown() then return "reward" end
        if QuestFrameGreetingPanel:IsShown() then return "greeting" end
        return nil
    end
    if GossipFrame:IsShown() then return "gossip" end
    if ItemTextFrame:IsShown() then return "book" end
end

local function Talking() return QuestFrame:IsShown() or GossipFrame:IsShown() end

-- What the stage is set for: a conversation, or a book in our view.
local function Staging() return Talking() or InView("book") end

---------------------------------------------------------------------------
-- Reading: scrolling, fading in
---------------------------------------------------------------------------
local function ScrollFor(page)
    -- (our own view has nothing to read on: what is said is its line, the
    -- rest is always there)
    if InView(page) then return nil end
    return SCROLLS[page] and _G[SCROLLS[page]]
end

local function MoreToRead(page)
    local scroll = ScrollFor(page)
    if not (scroll and scroll:IsVisible()) then return false end
    return scroll:GetVerticalScrollRange() - scroll:GetVerticalScroll() > READ_SLACK
end

local function ReadOn(page)
    local scroll = ScrollFor(page)
    local bar = scroll.ScrollBar
    if bar and bar.ScrollPageInDirection then
        bar:ScrollPageInDirection(1)
    else
        local range = scroll:GetVerticalScrollRange()
        scroll:SetVerticalScroll(math.min(range, scroll:GetVerticalScroll() + scroll:GetHeight() * 0.9))
    end
end

-- The scroll bar out of sight while there is nothing to scroll.
local function Bar(scroll)
    local bar = scroll and scroll.ScrollBar
    if bar then bar:SetAlpha(scroll:GetVerticalScrollRange() > 1 and 1 or 0) end
end

local function GossipBar()
    local panel = GossipFrame.GreetingPanel
    if panel and panel.ScrollBar and panel.ScrollBox and panel.ScrollBox.HasScrollableExtent then
        panel.ScrollBar:SetAlpha(panel.ScrollBox:HasScrollableExtent() and 1 or 0)
    end
end

-- A window fading in as a conversation starts.
local intros = setmetatable({}, { __mode = "k" })
local function Intro(frame)
    local group = intros[frame]
    if not group then
        group = frame:CreateAnimationGroup()
        local fade = group:CreateAnimation("Alpha")
        fade:SetFromAlpha(0)
        fade:SetToAlpha(1)
        fade:SetDuration(INTRO)
        fade:SetSmoothing("OUT")
        intros[frame] = group
    end
    group:Stop()
    group:Play()
end

local function FadeIn(frame)
    if not frame then return end
    local group = fades[frame]
    if not group then
        group = frame:CreateAnimationGroup()
        local fade = group:CreateAnimation("Alpha")
        fade:SetFromAlpha(0)
        fade:SetToAlpha(1)
        fade:SetDuration(PAGE_FADE)
        fade:SetSmoothing("OUT")
        fades[frame] = group
    end
    group:Stop()
    group:Play()
end

---------------------------------------------------------------------------
-- Lists: the gossip window's entries, what Space and the numbers pick
---------------------------------------------------------------------------
local function ByOrder(a, b) return (a.orderIndex or 0) < (b.orderIndex or 0) end

-- Blizzard's order: quests on offer, your quests, then the options.
local function GossipList(fresh)
    local now = GetTime()
    if listAt == now and not fresh then return list end
    listAt = now
    wipe(list)
    for _, quest in ipairs(C_GossipInfo.GetAvailableQuests() or {}) do
        list[#list + 1] = { kind = "available", id = quest.questID, title = quest.title, ignored = quest.isIgnored,
            info = quest }
    end
    for _, quest in ipairs(C_GossipInfo.GetActiveQuests() or {}) do
        list[#list + 1] = { kind = "active", id = quest.questID, title = quest.title, complete = quest.isComplete,
            info = quest }
    end
    local options = C_GossipInfo.GetOptions() or {}
    table.sort(options, ByOrder)
    for _, option in ipairs(options) do
        list[#list + 1] = { kind = "option", id = option.orderIndex, title = option.name, info = option }
    end
    return list
end

local function GossipIndex(kind, id)
    for i, entry in ipairs(GossipList()) do
        if entry.kind == kind and entry.id == id then return i end
    end
end

-- What Space picks on a list: the first quest ready to hand in, else the
-- first on offer. Its title, the call that picks it and what that takes,
-- and its number in the list.
local function ListPick(page)
    if page == "greeting" then
        local active = GetNumActiveQuests() or 0
        for i = 1, active do
            local title, complete = GetActiveTitle(i)
            if complete then return title, SelectActiveQuest, i, i end
        end
        if (GetNumAvailableQuests() or 0) > 0 then
            return GetAvailableTitle(1), SelectAvailableQuest, 1, active + 1
        end
    elseif page == "gossip" then
        local entries = GossipList(true)
        for n, entry in ipairs(entries) do
            if entry.kind == "active" and entry.complete then
                return entry.title, C_GossipInfo.SelectActiveQuest, entry.id, n
            end
        end
        for n, entry in ipairs(entries) do
            if entry.kind == "available" and not entry.ignored then
                return entry.title, C_GossipInfo.SelectAvailableQuest, entry.id, n
            end
        end
    end
end

-- A number key. Whether the key is ours on this page (also when no entry
-- has that number: it must not reach the action bar from a list).
local function PickNumber(page, n)
    if page == "gossip" then
        local entry = GossipList(true)[n]
        if entry then
            if entry.kind == "available" then
                C_GossipInfo.SelectAvailableQuest(entry.id)
            elseif entry.kind == "active" then
                C_GossipInfo.SelectActiveQuest(entry.id)
            else
                C_GossipInfo.SelectOptionByIndex(entry.id)
            end
            PlaySound(SOUNDKIT.IG_QUEST_LIST_SELECT)
            pageAt = GetTime()
        end
        return true
    elseif page == "greeting" then
        local active = GetNumActiveQuests() or 0
        local picked = true
        if n <= active then
            SelectActiveQuest(n)
        elseif n - active <= (GetNumAvailableQuests() or 0) then
            SelectAvailableQuest(n - active)
        else
            picked = false
        end
        if picked then
            PlaySound(SOUNDKIT.IG_QUEST_LIST_SELECT)
            pageAt = GetTime()
        end
        return true
    elseif page == "reward" then
        if (GetNumQuestChoices() or 0) < 2 then return false end
        for _, button in ipairs(QuestInfoRewardsFrame.RewardButtons or {}) do
            if button:IsShown() and button.type == "choice" and button:GetID() == n then
                button:Click()
                break
            end
        end
        return true
    end
    return false
end

---------------------------------------------------------------------------
-- Keys
---------------------------------------------------------------------------
-- (The game's gamepad interface hides its windows' buttons and clicks them
-- all the same: there a button counts while what it sits on is in view.)
local function Press(button)
    if not (button and button:IsEnabled()) then return end
    local parent = button:GetParent()
    if button:IsVisible() or (GamepadUI() and parent and parent:IsVisible()) then button:Click() end
end

local Leave -- (below)

-- Space: the page's way forward. Whether the key is ours.
local function Forward(page)
    if GetTime() - pageAt < GUARD then return true end
    if MoreToRead(page) then
        ReadOn(page)
        return true
    end
    if page == "detail" then
        Press(QuestFrameAcceptButton)
    elseif page == "progress" then
        Press(IsQuestCompletable() and QuestFrameCompleteButton or QuestFrameGoodbyeButton)
    elseif page == "reward" then
        Press(QuestFrameCompleteQuestButton)
    elseif page == "book" then
        -- (in our view: the next passage, then the next page, then the book is closed)
        local ours = InView(page)
        if ours and D.view.Step(1) then return true end
        if not ItemTextHasNextPage() then
            if ours then return Leave(page) end
            return false
        end
        ItemTextNextPage()
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
    else
        local _, pick, arg = ListPick(page)
        if not pick then return false end
        pick(arg)
        PlaySound(SOUNDKIT.IG_QUEST_LIST_SELECT)
    end
    pageAt = GetTime()
    return true
end

function Leave(page)
    local frame = page == "gossip" and GossipFrame or page == "book" and ItemTextFrame or QuestFrame
    Press(frame.CloseButton or _G[frame:GetName() .. "CloseButton"])
    return true
end

-- Backspace in a book: the passage before (in our view), else the page before.
local function Back(page)
    if page ~= "book" then return false end
    if InView(page) and D.view.Step(-1) then return true end
    if ItemTextGetPage() > 1 then
        ItemTextPrevPage()
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
    end
    return true
end

local Stage -- (below)

local function OnKey(key)
    if MODIFIERS[key] or key == "PRINTSCREEN" then return false end
    local page = Page()
    if not page or IsModifierKeyDown() then return false end
    if key:find("^PAD") and PopupUp() then return false end
    if InView(page) then
        -- Our view: the controller's D-pad, and the keys that step its line.
        if key:find("^PAD") and D.view.Pad(key, page) then return true end
        if key == "TAB" then
            D.view.Step(1)
            return true
        elseif key == "BACKSPACE" and page ~= "book" then
            D.view.Step(-1)
            return true
        end
    end
    if key == "SPACE" or key == "PAD1" then return Forward(page) end
    if key == "PAD2" then return Leave(page) end
    if key == "BACKSPACE" and page == "book" then return Back(page) end
    local n = #key == 1 and tonumber(key)
    if n and n >= 1 and n <= MAX_KEYS then return PickNumber(page, n) end
    -- Any other key: you are reaching for the interface (the chat log is in
    -- view anyway, so not for the chat keys).
    if hidden and not key:find("^PAD") then
        local lookup = C_KeyBindings and C_KeyBindings.GetBindingByKey or GetBindingByKey
        local ok, action = pcall(lookup, key)
        if not (ok and type(action) == "string" and QUIET[action]) then
            revealed = true
            Stage()
        end
    end
    return false
end

local function KeysWanted()
    return (QuestFrame:IsShown() or GossipFrame:IsShown() or ItemTextFrame:IsShown())
        and not InCombatLockdown() and not PadOnly()
end

---------------------------------------------------------------------------
-- Hints: the key caps, the numbers
---------------------------------------------------------------------------
-- Whether rows and rewards carry their key's number (no number keys on a
-- controller).
local function Numbered()
    return not standby and not PadOnly() and not ns.PadActive()
end

-- A key's name for its cap: the way forward (the default), "leave", "step"
-- (the line's next passage) or "back". { the controller's button, its name
-- where the game has none, the keyboard's key }
local KEY_NAMES = { forward = { "PAD1", "A", "Space" }, leave = { "PAD2", "B", "Esc" },
    step = { "PADDRIGHT", "Right", "Tab" }, back = { "PADDLEFT", "Left", "Bksp" } }
local function KeyName(which)
    local names = KEY_NAMES[which] or KEY_NAMES.forward
    if ns.PadActive() then
        local ok, text = pcall(GetBindingText, names[1])
        if ok and type(text) == "string" and not Secret(text) and text ~= "" then return text end
        return names[2]
    end
    return names[3]
end

-- A key cap in Forever's plate: dark outline, bronze line, dark inside.
-- (`scale`: larger or smaller than that, its lines still whole pixels.)
local function NewTag(parent, scale)
    local tag = CreateFrame("Frame", nil, parent)
    tag:SetHeight(TAG_HEIGHT)
    tag:SetFrameLevel(parent:GetFrameLevel() + 20)
    if scale then tag:SetScale(scale) end
    local px = PixelUtil and PixelUtil.GetNearestPixelSize(1, tag:GetEffectiveScale(), 1) or 1
    if not px or px <= 0 then px = 1 end
    local outline = ns.RoundShape(tag, -8, ns.PLATE_OUTLINE, 3)
    local bronze = ns.RoundShape(tag, -7, nil, 2)
    local inside = ns.RoundShape(tag, -6, ns.PLATE_RIM, 1)
    ns.ShadeShape(bronze, ns.PLATE_BRONZE_TOP, ns.PLATE_BRONZE_BOTTOM)
    ns.AnchorShape(outline, tag, 0, px)
    ns.AnchorShape(bronze, tag, 1, px)
    ns.AnchorShape(inside, tag, 2, px)
    tag.text = tag:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    tag.text:SetPoint("LEFT", TAG_PAD, 0)
    tag.text:SetWordWrap(false)
    tag:Hide()
    return tag
end

local function ShowTag(tag, text, point, relativeTo, relativePoint, x, y, maxWidth)
    tag.text:SetWidth(0)
    tag.text:SetText(text)
    local width = tag.text:GetStringWidth()
    if maxWidth and width > maxWidth then
        width = maxWidth
        tag.text:SetWidth(maxWidth)
    end
    tag:SetWidth(width + 2 * TAG_PAD)
    tag:ClearAllPoints()
    tag:SetPoint(point, relativeTo, relativePoint, x, y)
    tag:Show()
end

local function Hint()
    if not questTag then return end
    questTag:Hide()
    gossipTag:Hide()
    if ViewOn() then return D.view.Hint() end
    local page = Page()
    if not page or page == "book" or not (keys and keys:IsShown()) then return end
    local key = KeyName()
    if page == "gossip" or page == "greeting" then
        local title = ListPick(page)
        local frame = page == "gossip" and GossipFrame or QuestFrame
        if MoreToRead(page) then
            ShowTag(page == "gossip" and gossipTag or questTag, key .. ": " .. READ_ON, "BOTTOMLEFT", frame,
                "BOTTOMLEFT", 8, 6)
        elseif type(title) == "string" and not Secret(title) then
            ShowTag(page == "gossip" and gossipTag or questTag, key .. ": " .. title, "BOTTOMLEFT", frame,
                "BOTTOMLEFT", 8, 6, TAG_TITLE_WIDTH)
        end
        return
    end
    local text = MoreToRead(page) and key .. ": " .. READ_ON or key
    if page == "progress" and not IsQuestCompletable() then
        ShowTag(questTag, text, "RIGHT", QuestFrameGoodbyeButton, "LEFT", -TAG_GAP, 0)
    else
        local button = page == "detail" and QuestFrameAcceptButton or page == "progress" and QuestFrameCompleteButton
            or QuestFrameCompleteQuestButton
        ShowTag(questTag, text, "LEFT", button, "RIGHT", TAG_GAP, 0)
    end
end

-- A list row: its number in front.
local function Prefix(button, n)
    if not n or n > MAX_KEYS or not Numbered() then return false end
    local text = button:GetText()
    if type(text) ~= "string" or Secret(text) or text == "" or text:find("^%d%. ") then return false end
    button:SetText(n .. ". " .. text)
    return true
end

-- A list row as an inked box: an edge and a lighter inside under its icon
-- and text, which sit in its middle with room around them. Once per row
-- (rows are reused).
local boxed = setmetatable({}, { __mode = "k" })
local function Box(button)
    if boxed[button] then return end
    boxed[button] = true
    local px = PixelUtil and PixelUtil.GetNearestPixelSize(1, button:GetEffectiveScale(), 1) or 1
    if not px or px <= 0 then px = 1 end
    -- (a pixel of parchment between two rows)
    local area = button:CreateTexture(nil, "BACKGROUND", nil, -8)
    area:SetColorTexture(0, 0, 0, 0)
    area:SetPoint("TOPLEFT", 0, -px)
    area:SetPoint("BOTTOMRIGHT", 0, px)
    ns.AnchorShape(ns.RoundShape(button, -8, ROW_EDGE, 2), area, 0, px)
    ns.AnchorShape(ns.RoundShape(button, -7, ROW_FILL, 1), area, 1, px)
    if button.Icon then
        button.Icon:ClearAllPoints()
        button.Icon:SetPoint("LEFT", 6, 0)
    end
    local text = button:GetFontString()
    if text then
        text:ClearAllPoints()
        text:SetPoint("LEFT", 26, 0)
        text:SetWidth(266)
    end
end

local function DressRow(button, n)
    Box(button)
    Prefix(button, n)
    button:SetHeight(math.max(ROW_MIN, (button:GetTextHeight() or 0) + ROW_PAD))
end

local function NumberGossipRow(button, kind, id)
    DressRow(button, GossipIndex(kind, id))
end

local function NumberGreeting()
    local pool = QuestFrameGreetingPanel.titleButtonPool
    if not pool then return end
    local active = GetNumActiveQuests() or 0
    for button in pool:EnumerateActive() do
        local id = button:GetID()
        DressRow(button, button.isActive == 1 and id or active + id)
    end
end

-- Reward choices: their number on the icon, on the hand-in page.
local numbers = setmetatable({}, { __mode = "k" }) -- [reward button] = its number
local function NumberRewards()
    for _, number in pairs(numbers) do number:Hide() end
    if not (QuestFrameRewardPanel:IsShown() and Numbered() and keys and keys:IsShown()) then return end
    if (GetNumQuestChoices() or 0) < 2 then return end
    for _, button in ipairs(QuestInfoRewardsFrame.RewardButtons or {}) do
        local n = button:GetID()
        if button:IsShown() and button.type == "choice" and n <= MAX_KEYS then
            local number = numbers[button]
            if not number then
                number = button:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
                number:SetPoint("BOTTOMLEFT", button.Icon or button, "BOTTOMLEFT", 2, 2)
                number:SetTextColor(1, 0.82, 0)
                numbers[button] = number
            end
            number:SetText(n)
            number:Show()
        end
    end
end

---------------------------------------------------------------------------
-- The quest's level and kind; what you have of the required items
---------------------------------------------------------------------------
local function FactsText()
    local page = Page()
    if not (page == "detail" or page == "progress" or page == "reward") then return "" end
    local id = GetQuestID()
    if type(id) ~= "number" or id == 0 then return "" end
    local text = ""
    local level = C_QuestLog.GetQuestDifficultyLevel and C_QuestLog.GetQuestDifficultyLevel(id)
    if type(level) == "number" and not Secret(level) and level > 0 then
        local color = GetQuestDifficultyColor(level) or NORMAL_FONT_COLOR
        text = ("|cff%02x%02x%02x%s %d|r"):format(color.r * 255, color.g * 255, color.b * 255, LEVEL or "Level", level)
    end
    local tag = C_QuestLog.GetQuestTagInfo and C_QuestLog.GetQuestTagInfo(id)
    local kind = tag and tag.tagName
    if type(kind) == "string" and not Secret(kind) and kind ~= "" then
        text = text .. (text ~= "" and "   " or "") .. kind
    end
    local group = C_QuestLog.GetSuggestedGroupSize and C_QuestLog.GetSuggestedGroupSize(id)
    if type(group) == "number" and not Secret(group) and group > 1 then
        text = text .. (text ~= "" and "   " or "") .. (GROUP or "Group") .. " (" .. group .. ")"
    end
    return text
end

local function Facts()
    if not facts then return end
    local bar = QuestFrame.FriendshipStatusBar
    local text = (bar and bar:IsShown()) and "" or FactsText()
    facts:SetText(text)
    facts:SetShown(text ~= "")
end

local function ItemCounts()
    for i = 1, MAX_REQUIRED_ITEMS or 6 do
        local button = _G["QuestProgressItem" .. i]
        local count = button and (button.Count or _G["QuestProgressItem" .. i .. "Count"])
        if count and button:IsShown() and button.objectType == "item" then
            local slot = button:GetID()
            local link = GetQuestItemLink("required", slot)
            local _, _, need = GetQuestItemInfo("required", slot)
            local id = link and C_Item.GetItemInfoInstant(link)
            local have = id and C_Item.GetItemCount(id)
            if type(need) == "number" and type(have) == "number" and (need > 1 or have < need) then
                count:SetText(have .. "/" .. need)
                if have < need then
                    count:SetTextColor(SHORT_COLOR[1], SHORT_COLOR[2], SHORT_COLOR[3])
                else
                    count:SetTextColor(1, 1, 1)
                end
                count:Show()
            end
        end
    end
end

---------------------------------------------------------------------------
-- The stage: the rest of the interface out while you talk
---------------------------------------------------------------------------
local function SpokenHost(frame)
    local spoken = _G.Spoken
    if type(spoken) == "table" and type(spoken.SetPlayerHost) == "function" then
        pcall(spoken.SetPlayerHost, spoken, frame)
    end
end

local function Keep(frame)
    if frame and frame.SetIgnoreParentAlpha and not kept[frame] then
        kept[frame] = true
        pcall(frame.SetIgnoreParentAlpha, frame, true)
    end
end

local function KeepAll()
    for _, name in ipairs(KEEP) do Keep(_G[name]) end
    for i = 1, NUM_CHAT_WINDOWS or 10 do Keep(_G["ChatFrame" .. i]) end
    Keep(ns.lootFeedHolder)
end

-- Whether a frame goes out with the interface: under UIParent, with nothing
-- on the way that keeps its own alpha.
local function Fades(frame)
    for _ = 1, 40 do
        if frame == UIParent then return true end
        if not frame or kept[frame] or frame:IsIgnoringParentAlpha() then return false end
        frame = frame:GetParent()
    end
    return false
end

-- A 3D model draws at its own alpha, whatever it sits on (another addon's
-- portraits stayed in view): those that should go out, with the alpha they
-- have.
local function FindModels()
    if not EnumerateFrames then return end
    local frame = EnumerateFrames()
    while frame do
        if not frame:IsForbidden() and frame.SetModelAlpha and models[frame] == nil then
            local ok, fades = pcall(Fades, frame)
            if ok and fades then
                local read, own = pcall(frame.GetModelAlpha, frame)
                models[frame] = read and type(own) == "number" and own or 1
            end
        end
        frame = EnumerateFrames(frame)
    end
end

local function FadeModels()
    for frame, own in pairs(models) do pcall(frame.SetModelAlpha, frame, own * alpha) end
end

-- The minimap's blips (the game draws them itself) don't fade either: the
-- minimap is hidden once the interface is out, and back first thing.
local function MapOut(out)
    if out == mapOut then return end
    local map = _G.Minimap
    if not (type(map) == "table" and map.SetShown) then return end
    if out and not map:IsShown() then return end -- (hidden already, not by us)
    mapOut = out
    map:SetShown(not out)
end

local function Apply()
    UIParent:SetAlpha(alpha)
    bars:SetAlpha(1 - alpha)
    FadeModels()
end

-- The game's gamepad cursor (it stays with the windows while the interface
-- is out): out of sight while our view is up, where it would point at the
-- game's window under it; back for a popup, which needs it.
local function PadCursor()
    local cursor = _G.SmartNavigation
    if not (type(cursor) == "table" and cursor.SetAlpha) then return end
    local want = GamepadUI() and ViewOn() and Staging() and not PopupUp()
    if want == cursorAway then return end
    cursorAway = want
    cursor:SetAlpha(want and 0 or 1)
end

-- Where Spoken's own window goes: out of sight while our view shows the
-- line itself, onto the stage while the interface is out, else its own place.
local function SpokenPlace()
    if not host then return end
    local frame = nil
    if ViewOn() and Staging() then
        frame = away
    elseif hidden or alpha < 1 then
        frame = host
    end
    if frame == spokenAt then return end
    spokenAt = frame
    SpokenHost(frame)
end

-- The interface is fully back.
local function Settle()
    SpokenPlace()
    host:Hide()
    MapOut(false)
    wipe(models) -- (each has its own alpha again: Apply)
end

local function WantHidden()
    return M.db.hideUI and not revealed and Staging() and not InCombatLockdown() and not PadOnly()
        and UIParent:IsShown()
end

-- Our own view sits on shade while the interface is out, on a plate otherwise.
local function ViewMode()
    if D.view and D.view.Mode then ns.safecall(D.view.Mode) end
end

function Stage()
    if not host then return end
    if not Staging() then revealed = false end -- (the conversation is over)
    local want = WantHidden() and true or false
    if want == hidden then return end
    hidden = want
    ViewMode()
    if want then
        KeepAll()
        FindModels()
        host:Show()
    else
        MapOut(false)
    end
    SpokenPlace()
    driver:Show()
end

-- At once, whatever the fade was doing (combat, cinematics, loading screens).
local function Restore()
    if not host or (not hidden and alpha == 1) then return end
    local was = hidden
    hidden = false
    if was then ViewMode() end
    alpha = 1
    Apply()
    driver:Hide()
    Settle()
end

local function OnFade(_, elapsed)
    local target = hidden and 0 or 1
    local step = elapsed / UI_FADE
    if alpha < target then alpha = math.min(target, alpha + step) else alpha = math.max(target, alpha - step) end
    Apply()
    if alpha == target then
        driver:Hide()
        if hidden then MapOut(true) else Settle() end
    end
end

local function BuildStage()
    host = CreateFrame("Frame") -- (no parent: it stays when UIParent's alpha goes)
    host:SetAllPoints(UIParent)
    host:SetFrameStrata("BACKGROUND")
    host:Hide()
    away = CreateFrame("Frame")
    away:SetAllPoints(UIParent)
    away:Hide()
    bars = CreateFrame("Frame", nil, host)
    bars:SetAllPoints(host)
    bars:SetAlpha(0)
    local clear, dark = CreateColor(0, 0, 0, 0), CreateColor(0, 0, 0, BAR_ALPHA)
    local top = bars:CreateTexture(nil, "BACKGROUND")
    top:SetColorTexture(1, 1, 1, 1)
    top:SetGradient("VERTICAL", clear, dark)
    top:SetPoint("TOPLEFT")
    top:SetPoint("TOPRIGHT")
    local bottom = bars:CreateTexture(nil, "BACKGROUND")
    bottom:SetColorTexture(1, 1, 1, 1)
    bottom:SetGradient("VERTICAL", dark, clear)
    bottom:SetPoint("BOTTOMLEFT")
    bottom:SetPoint("BOTTOMRIGHT")
    local function Size()
        local height = (host:GetHeight() or 0) * BAR_HEIGHT
        if height > 0 then
            top:SetHeight(height)
            bottom:SetHeight(height)
        end
    end
    host:SetScript("OnShow", Size)
    host:SetScript("OnSizeChanged", Size)
    driver = CreateFrame("Frame")
    driver:Hide()
    driver:SetScript("OnUpdate", function(self, elapsed) ns.safecall(OnFade, self, elapsed) end)
end

---------------------------------------------------------------------------
-- The camera: to who you talk to
---------------------------------------------------------------------------
local camDriver
local camOn = false       -- the camera is (going) ours
local camLevel = 0        -- 0 the game's camera, 1 the talking one
local camTarget = 0
local camShoulderFrom, camShoulderTo = 0, 0
local camOldZoom
local camPitchSent
local camWant, camHeight  -- the zoom that suits the speaker, and their height (nil: not known)
local camZoomAt           -- the zoom last asked for
local measureActor        -- their model, where nobody sees it (false: not on this client)
local measureAsk = 0      -- how often it was asked for

local function CVarGet(name)
    local ok, value = pcall(C_CVar.GetCVar, name)
    if ok and type(value) == "string" then return value end
end

local function CVarSet(name, value) pcall(C_CVar.SetCVar, name, value) end

local function PitchLimit(value)
    value = math.floor(value + 0.5)
    if value == camPitchSent or not ConsoleExec then return end
    camPitchSent = value
    pcall(ConsoleExec, "pitchlimit " .. value)
end

local function ZoomTo(goal)
    if not (GetCameraZoom and CameraZoomIn and CameraZoomOut) then return end
    local diff = GetCameraZoom() - goal
    if diff > 0.1 then CameraZoomIn(diff) elseif diff < -0.1 then CameraZoomOut(-diff) end
end

local function CamApply()
    local eased = math.sin(camLevel * math.pi / 2)
    CVarSet("test_cameraTargetFocusInteractStrengthPitch", ("%.2f"):format(eased))
    CVarSet("test_cameraOverShoulder", ("%.2f"):format(camShoulderFrom + (camShoulderTo - camShoulderFrom) * eased))
    -- Down to eye level on the way in, then free again (it stays down by itself).
    if camTarget == 1 and camLevel < 1 then PitchLimit(88 + (CAM_PITCH - 88) * eased) else PitchLimit(88) end
end

-- The game's own camera settings back.
local function CamRelease()
    local backup = M.db.camBackup
    if backup then
        for cvar, value in pairs(backup) do CVarSet(cvar, value) end
        M.db.camBackup = nil
    end
    camPitchSent = nil
    PitchLimit(88)
end

local function Other(unit)
    local ok, there = pcall(UnitExists, unit)
    if not ok or Secret(there) or not there then return false end
    local same
    ok, same = pcall(UnitIsUnit, unit, "player")
    return ok and not Secret(same) and not same
end

-- Somebody to turn to (not a quest from an item, or one you gave yourself).
local function Speaker() return Other("npc") or Other("questnpc") end

-- Which side your character steps to: away from the window.
local function Side()
    local frame = ViewOn() and D.view.frame or QuestFrame:IsShown() and QuestFrame or GossipFrame
    local x, screen = frame:GetCenter(), UIParent:GetCenter()
    if not (x and screen) then return -1 end
    return x * frame:GetEffectiveScale() < screen * UIParent:GetEffectiveScale() and -1 or 1
end

-- The zoom for this conversation: by the speaker's height where that is
-- known, and never further out than you were.
local function CamZoom()
    if not (camOn and camOldZoom) then return end
    local goal = math.min(camOldZoom, camWant or CAM_ZOOM)
    if camZoomAt and math.abs(camZoomAt - goal) < 0.3 then return end
    camZoomAt = goal
    ZoomTo(goal)
end

-- The speaker's model has loaded: how tall it is.
local function Measured(actor)
    local ok, _, _, low, _, _, high = pcall(actor.GetActiveBoundingBox, actor)
    pcall(actor.ClearModel, actor)
    if not ok or Secret(low) or Secret(high) or type(low) ~= "number" or type(high) ~= "number" then return end
    local height = high - low
    if height <= 0 then return end
    camHeight = height
    camWant = math.max(CAM_ZOOM_NEAR, math.min(CAM_ZOOM_FAR, height * CAM_ZOOM_PER + CAM_ZOOM_BASE))
    if camOn and camLevel == 1 then CamZoom() end -- (late: the camera is there already)
end

-- Asks for the speaker's height: their model in a scene of our own that is
-- never seen; Measured hears of it once it has loaded.
local function Measure(unit)
    camWant, camHeight = nil, nil
    if measureActor == false then return end
    local hush = C_Secrets and C_Secrets.ShouldUnitIdentityBeSecret
    if hush then
        local ok, secret = pcall(hush, unit)
        if not ok or Secret(secret) or secret then return end
    end
    if not measureActor then
        measureActor = false
        local ok, scene = pcall(CreateFrame, "ModelScene")
        if not (ok and scene and scene.CreateActor) then return end
        scene:SetSize(1, 1)
        -- Never seen: off the screen, and see-through for good measure (a
        -- model draws whatever its frame's alpha).
        scene:SetPoint("BOTTOMRIGHT", UIParent, "TOPLEFT", -400, 400)
        scene:SetAlpha(0)
        local made, actor = pcall(scene.CreateActor, scene)
        if not (made and actor and actor.SetModelByUnit and actor.GetActiveBoundingBox) then return end
        if not pcall(actor.SetScript, actor, "OnModelLoaded", function(self) ns.safecall(Measured, self) end) then
            return
        end
        if actor.SetAlpha then pcall(actor.SetAlpha, actor, 0) end
        measureActor = actor
    end
    pcall(measureActor.SetModelByUnit, measureActor, unit)
    -- (a model that never reports back is not kept either)
    measureAsk = measureAsk + 1
    local ask = measureAsk
    C_Timer.After(2, function()
        if ask == measureAsk and measureActor then pcall(measureActor.ClearModel, measureActor) end
    end)
end

-- The game's "experimental camera features" popup, which comes back after
-- every login and reload: not for our own use of them (its Disable button
-- would reset them in the middle of a conversation). Once, before the first.
local warningOff = false
local function NoWarning()
    if warningOff then return end
    warningOff = true
    local event = "EXPERIMENTAL_CVAR_CONFIRMATION_NEEDED"
    if GameEvent and GameEvent.UnregisterInternalEvent then pcall(GameEvent.UnregisterInternalEvent, event) end
    if UIParent:IsEventRegistered(event) then UIParent:UnregisterEvent(event) end -- (where it lived before)
end

local function CamIn()
    if not (GetCameraZoom and C_CVar and C_CVar.GetCVar and camDriver) then return end
    local zoom = GetCameraZoom()
    if type(zoom) ~= "number" or zoom < CAM_MIN_ZOOM then return end
    if not CVarGet("test_cameraTargetFocusInteractEnable") then return end -- (no such camera on this client)
    if not M.db.camBackup then
        local backup = {}
        for _, cvar in ipairs(CAM_CVARS) do backup[cvar] = CVarGet(cvar) end
        M.db.camBackup = backup
        camShoulderFrom = tonumber(backup.test_cameraOverShoulder) or 0
        camOldZoom = zoom
    end
    camOn = true
    NoWarning()
    CVarSet("test_cameraTargetFocusInteractEnable", "1")
    CVarSet("test_cameraTargetFocusInteractStrengthYaw", "0")
    CVarSet("test_cameraHeadMovementStrength", "0")
    CVarSet("CameraKeepCharacterCentered", "0")
    CVarSet("CameraReduceUnexpectedMovement", "0")
    camShoulderTo = Side() * CAM_SHOULDER
    camTarget = 1
    camDriver:Show()
    -- The zoom waits a moment for the speaker's height (a few yards without).
    camZoomAt = nil
    Measure(Other("npc") and "npc" or "questnpc")
    C_Timer.After(CAM_MEASURE, function() ns.safecall(CamZoom) end)
end

-- Back, eased.
local function CamOut()
    if not camOn then return end
    camOn = false
    camTarget = 0
    camDriver:Show()
    if camOldZoom then ZoomTo(camOldZoom) end
end

-- Back at once (cinematics, loading screens, logging out).
local function CamRestore()
    if not (camOn or camLevel > 0 or M.db.camBackup) then return end
    camOn = false
    camLevel, camTarget = 0, 0
    if camDriver then camDriver:Hide() end
    CamRelease()
    if camOldZoom then ZoomTo(camOldZoom) end
    camOldZoom = nil
end

local function OnCamera(_, elapsed)
    local step = elapsed / (camTarget == 1 and CAM_IN or CAM_OUT)
    if camLevel < camTarget then
        camLevel = math.min(camTarget, camLevel + step)
    else
        camLevel = math.max(camTarget, camLevel - step)
    end
    CamApply()
    if camLevel == camTarget then
        camDriver:Hide()
        if camTarget == 0 then
            CamRelease()
            camOldZoom = nil
        else
            CamZoom() -- (a height that came in on the way)
        end
    end
end

local function Camera()
    if camOn then
        if not Talking() or not M.db.camera then CamOut() end
    elseif M.db.camera and Talking() and not InCombatLockdown() and not PadOnly() and Speaker() then
        CamIn()
    end
end

-- Stage and camera, and the watchdog while either is ours.
local function Scene()
    Stage()
    SpokenPlace()
    PadCursor()
    Camera()
    if hidden then FadeModels() end -- (a model its owner set anew)
    if hidden or camOn then
        if not watchdog then watchdog = C_Timer.NewTicker(1, function() ns.safecall(Scene) end) end
    elseif watchdog then
        watchdog:Cancel()
        watchdog = nil
    end
end

---------------------------------------------------------------------------
-- Narration (Spoken): the word being read, marked in the window's text
---------------------------------------------------------------------------
local spoken              -- Spoken's API table, when it has what this needs
local markDriver
local markClip, markPageAt, markWord, markScrolled
local markAt = {}         -- [the narration's word] = the index of ours it is
local ourWords, ourTexts = {}, {} -- our copy of the page, cut as Spoken cuts: the words, and each one's font string
local ourKeys = {}        -- ...each word bare (lower case, no punctuation), to compare
local ourBeats = {}       -- ...and the passage of our view's line it is in, if it is
local ourLines = {}       -- ...and, in our own view, the plain text it is part of
local tinted, tintedText, tintedPlain -- the text with the word coloured: the font string, what it shows, what it showed
local marks = setmetatable({}, { __mode = "k" }) -- [a text's parent] = its mark
local markShown
local pageTexts = {}

local function Bare(text)
    if type(text) ~= "string" then return "" end
    local bare = text:lower():gsub("[%p%s]", "")
    return bare ~= "" and bare or text
end

local function HideMark()
    if markShown then
        markShown:Hide()
        markShown = nil
    end
    if tinted then
        -- (plain again, while it still shows what was put there)
        if tinted:GetText() == tintedText then tinted:SetText(tintedPlain) end
        tinted, tintedText, tintedPlain = nil, nil, nil
    end
end

-- The page's texts a narration may be reading, in reading order.
local function PageTexts(page)
    wipe(pageTexts)
    if InView(page) then return D.view.Texts(pageTexts) end
    if page == "detail" then
        pageTexts[1], pageTexts[2] = QuestInfoDescriptionText, QuestInfoObjectivesText
    elseif page == "reward" then
        pageTexts[1] = QuestInfoRewardText
    elseif page == "progress" then
        pageTexts[1] = QuestProgressText
    elseif page == "greeting" then
        pageTexts[1] = GreetingText
    elseif page == "gossip" then
        local box = GossipFrame.GreetingPanel and GossipFrame.GreetingPanel.ScrollBox
        if box and box.ForEachFrame then
            box:ForEachFrame(function(frame)
                if frame.GreetingText then pageTexts[#pageTexts + 1] = frame.GreetingText end
            end)
        end
    end
    return pageTexts
end

-- Lines the narration's words up with the page's. Whether enough of them
-- were found to call it the same text.
local function Align(caption, page)
    wipe(markAt)
    wipe(ourWords)
    wipe(ourTexts)
    wipe(ourKeys)
    wipe(ourBeats)
    wipe(ourLines)
    local own = InView(page)
    for _, entry in ipairs(PageTexts(page)) do
        -- (a font string, or a passage of our view's line: { beat, line, text })
        local text, line, beat = entry, nil, entry.beat
        if beat then
            text, line = entry.text, entry.line
        else
            line = text:IsVisible() and text:GetText()
        end
        if type(line) == "string" and not Secret(line) and line ~= "" then
            local ok, words = pcall(spoken.SplitCaption, spoken, line)
            if ok and type(words) == "table" then
                -- (ours to colour: a text of our own view without escape codes in it)
                local plain = own and not line:find("|", 1, true) and line or nil
                for _, word in ipairs(words) do
                    local n = #ourWords + 1
                    ourWords[n], ourTexts[n], ourKeys[n], ourBeats[n] = word, text, Bare(word.text), beat
                    ourLines[n] = plain
                end
            end
        end
    end
    local theirs = caption.words
    if type(theirs) ~= "table" or #ourWords == 0 then return false end
    local at, found = 1, 0
    for i, word in ipairs(theirs) do
        local key = Bare(word.text)
        for k = at, math.min(#ourWords, at + MARK_AHEAD) do
            if ourKeys[k] == key then
                markAt[i] = k
                at = k + 1
                found = found + 1
                break
            end
        end
    end
    return found >= 3 and found >= 0.4 * math.min(#theirs, #ourWords)
end

-- `plain`: the text is our own view's and shows this: the word itself is
-- coloured. Else (the game's windows) a mark goes behind it.
local function Mark(text, word, plain)
    if plain then
        if markShown or (tinted and tinted ~= text) then HideMark() end
        local tint = plain:sub(1, word.first - 1) .. MARK_TEXT .. plain:sub(word.first, word.last) .. "|r"
            .. plain:sub(word.last + 1)
        text:SetText(tint)
        tinted, tintedText, tintedPlain = text, tint, plain
        return
    end
    if tinted then HideMark() end
    local ok, areas = pcall(text.CalculateScreenAreaFromCharacterSpan, text, word.first, word.last)
    local area = ok and type(areas) == "table" and areas[1]
    if not area or Secret(area.left) or type(area.left) ~= "number" then return HideMark() end
    local parent = text:GetParent()
    local mark = marks[parent]
    if not mark then
        mark = parent:CreateTexture(nil, "BACKGROUND", nil, -6)
        mark:SetColorTexture(MARK_COLOR[1], MARK_COLOR[2], MARK_COLOR[3], MARK_COLOR[4])
        marks[parent] = mark
    end
    if markShown and markShown ~= mark then markShown:Hide() end
    mark:ClearAllPoints()
    mark:SetPoint("BOTTOMLEFT", text, "BOTTOMLEFT", area.left - 2, area.bottom - 1)
    mark:SetPoint("TOPRIGHT", text, "BOTTOMLEFT", area.left + area.width + 2, area.bottom + area.height + 1)
    mark:Show()
    markShown = mark
end

local function OnNarration()
    local page = Page()
    local ok, caption = pcall(spoken.GetCaption, spoken)
    if not page or not ok or type(caption) ~= "table" or not caption.speaking or not caption.activeWord then
        return HideMark()
    end
    if caption.clip ~= markClip or pageAt ~= markPageAt then
        markClip, markPageAt, markWord = caption.clip, pageAt, nil
        HideMark() -- (first: the texts are read plain)
        if not Align(caption, page) then wipe(markAt) end
    end
    local index = caption.activeWord
    if index == markWord then
        -- (placed last frame: the text scrolls along once the word is below
        -- the window, a page per word at most)
        local scroll = markShown and markScrolled ~= index and ScrollFor(page)
        local low, edge = scroll and markShown:GetBottom(), scroll and scroll:GetBottom()
        if low and edge and low < edge and MoreToRead(page) then
            markScrolled = index
            ReadOn(page)
        end
        return
    end
    markWord = index
    local ours = markAt[index]
    if not ours then return end -- (a word not found: the mark stays where it was)
    -- In our view's line: its passage comes into view, unless you stepped
    -- to another by hand (then nothing is marked).
    local beat = ourBeats[ours]
    if beat and not (D.view and D.view.Follow(beat)) then return HideMark() end
    Mark(ourTexts[ours], ourWords[ours], ourLines[ours])
end

local function FindSpoken()
    local api = _G.Spoken
    if type(api) ~= "table" or type(api.GetCaption) ~= "function" or type(api.SplitCaption) ~= "function"
        or type(api.IsCompatible) ~= "function" then
        return nil
    end
    local ok, fits = pcall(api.IsCompatible, api, 1)
    return ok and fits and api or nil
end

---------------------------------------------------------------------------
-- Wiring
---------------------------------------------------------------------------
-- A window came up or went.
local function Changed(frame, shown)
    local own = ViewOn()
    if D.view then D.view.Show(own, Staging()) end
    if frame and shown and (frame == ItemTextFrame or GetTime() - lastTalk > 2 * LINGER) then
        Intro((own and (frame ~= ItemTextFrame or InView("book"))) and D.view.root or frame)
    end
    if frame and frame ~= ItemTextFrame then lastTalk = GetTime() end
    if keys then keys:SetShown(KeysWanted()) end
    if markDriver then markDriver:SetShown(Page() ~= nil) end
    Hint()
    NumberRewards()
    if Staging() then
        Scene()
    elseif hidden or revealed or camOn or spokenAt or cursorAway then
        -- (a moment: the gossip window closes before the quest window opens)
        C_Timer.After(LINGER, function() ns.safecall(Scene) end)
    end
end

-- A quest page came up.
local function OnPage(child, scroll)
    pageAt = GetTime()
    if ViewOn() then
        D.view.Render()
        FadeIn(D.view.child)
    elseif GetCVar("instantQuestText") ~= "0" then
        FadeIn(child) -- (else Blizzard fades the page itself)
    end
    if keys then keys:SetShown(KeysWanted()) end
    if markDriver then markDriver:SetShown(true) end
    Bar(scroll)
    Hint()
    Facts()
    NumberRewards()
end

-- For the page.
D.Secret, D.GamepadUI, D.Page, D.Talking = Secret, GamepadUI, Page, Talking
D.GossipList, D.ListPick, D.PickNumber, D.Press, D.Leave = GossipList, ListPick, PickNumber, Press, Leave
D.NewTag, D.ShowTag, D.KeyName, D.Numbered, D.Box = NewTag, ShowTag, KeyName, Numbered, Box
D.MoreToRead, D.Bar, D.Hint, D.FactsText = MoreToRead, Bar, Hint, FactsText
D.Forward, D.FadeIn, D.HideMark, D.Back = Forward, FadeIn, HideMark, Back
-- A text of the view was set anew: the word being read is coloured in it again.
function D.Remark() markWord = nil end
-- Whether a page came up (or was answered) just now: a press must not answer two.
function D.Guarded() return GetTime() - pageAt < GUARD end
function D.KeysOn() return keys ~= nil and keys:IsShown() end
function D.Hidden() return hidden end

function M:OnEnable()
    if C_AddOns.IsAddOnLoaded("DialogueUI") then
        standby = "DialogueUI"
        return
    end
    -- (DS Forever shows what an NPC says on its second screen and goes by the game's quest windows being shown,
    -- where they stand, to know one is open and who gets the buttons)
    if ns.DualScreen and ns.DualScreen() then
        standby = "DS Forever"
        return
    end
    if not (QuestFrame and GossipFrame and ItemTextFrame) then return end
    CamRelease() -- (camera settings a crash left ours, if any)

    -- Larger, until you scale a window yourself (Movable Windows keeps that).
    local windows = ns:GetModule("Windows")
    local saved = windows and windows.db and windows.db.windows
    if saved then saved.KuroKitQuestPage = nil end -- (the view was a movable window once: it places itself now)
    for _, frame in ipairs({ QuestFrame, GossipFrame, ItemTextFrame }) do
        if not (saved and saved[frame:GetName()]) and not InCombatLockdown() then frame:SetScale(WINDOW_SCALE) end
    end

    -- The scrolling text keeps Accept greyed out until it is done: instant, once.
    if not self.db.textSeeded then
        self.db.textSeeded = true
        if GetCVar("instantQuestText") == "0" then SetCVar("instantQuestText", "1") end
    end
    if QuestFont and QuestFont.SetSpacing and (QuestFont:GetSpacing() or 0) < LINE_SPACING then
        QuestFont:SetSpacing(LINE_SPACING)
    end

    questTag = NewTag(QuestFrame)
    gossipTag = NewTag(GossipFrame)
    facts = QuestFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    facts:SetPoint("LEFT", QuestFrame, "TOPLEFT", 76, -41)
    facts:Hide()
    BuildStage()
    if D.view then D.view.Build() end
    camDriver = CreateFrame("Frame")
    camDriver:Hide()
    camDriver:SetScript("OnUpdate", function(self, elapsed) ns.safecall(OnCamera, self, elapsed) end)
    spoken = FindSpoken()
    if spoken then
        markDriver = CreateFrame("Frame")
        markDriver:Hide()
        markDriver:SetScript("OnUpdate", function() ns.safecall(OnNarration) end)
        markDriver:SetScript("OnHide", HideMark)
    end

    keys = CreateFrame("Frame", nil, UIParent)
    keys:SetSize(1, 1)
    keys:SetPoint("TOPLEFT")
    keys:Hide()
    -- A controller's buttons come as presses of their own kind (OnGamePadButtonDown, for a frame that asks
    -- for them), not as keys: taken the same way, by the same names (PAD1, PADDUP ...). Should the game tell
    -- one press both ways, it is acted on once. A button's letting go goes where its press went: a press
    -- the game had whose letting go was kept here would leave the game thinking the button still held.
    ns:OutOfCombat(function()
        keys:SetPropagateKeyboardInput(true)
        keys:EnableKeyboard(true)
        if keys.EnableGamePadButton then keys:EnableGamePadButton(true) end
    end)
    local took, lastKey, lastAt, lastUsed = {}, nil, nil, false
    local function Press(self, key)
        if InCombatLockdown() then return end -- (propagation was left on when combat began)
        local used = false
        if type(key) == "string" and not Secret(key) then
            if key == lastKey and GetTime() == lastAt then
                used = lastUsed
            else
                local ok, did = ns.safecall(OnKey, key)
                used = ok and did and true or false
            end
            lastKey, lastAt, lastUsed = key, GetTime(), used
            took[key] = used or nil
        end
        self:SetPropagateKeyboardInput(not used)
    end
    keys:SetScript("OnKeyDown", Press)
    keys:SetScript("OnGamePadButtonDown", Press)
    keys:SetScript("OnGamePadButtonUp", function(self, key)
        if InCombatLockdown() or type(key) ~= "string" or Secret(key) then return end
        self:SetPropagateKeyboardInput(not took[key])
        took[key] = nil
    end)

    -- The quest window's pages.
    QuestFrameDetailPanel:HookScript("OnShow", function()
        ns.safecall(OnPage, QuestDetailScrollChildFrame, QuestDetailScrollFrame)
    end)
    QuestFrameProgressPanel:HookScript("OnShow", function()
        ns.safecall(OnPage, QuestProgressScrollChildFrame, QuestProgressScrollFrame)
    end)
    QuestFrameRewardPanel:HookScript("OnShow", function()
        ns.safecall(OnPage, QuestRewardScrollChildFrame, QuestRewardScrollFrame)
    end)
    QuestFrameGreetingPanel:HookScript("OnShow", function()
        ns.safecall(NumberGreeting)
        ns.safecall(OnPage, QuestGreetingScrollChildFrame, QuestGreetingScrollFrame)
    end)
    -- (your quest log changing re-lists the greeting through the global name)
    local function Redraw()
        if ViewOn() and QuestFrame:IsShown() then ns.safecall(D.view.Render) end
    end
    hooksecurefunc("QuestFrameGreetingPanel_OnShow", function()
        ns.safecall(NumberGreeting)
        Redraw()
        ns.safecall(Hint)
    end)
    hooksecurefunc("QuestInfo_Display", function()
        if D.view then ns.safecall(D.view.Display) end
        ns.safecall(NumberRewards)
    end)
    -- (item data arriving: Blizzard lays the rewards out again, by this name)
    hooksecurefunc("QuestInfo_ShowRewards", Redraw)
    hooksecurefunc("QuestFrameProgressItems_Update", function()
        ns.safecall(ItemCounts)
        Redraw()
        ns.safecall(Hint)
    end)
    for _, name in pairs(SCROLLS) do
        local scroll = _G[name]
        if scroll and name ~= "ItemTextScrollFrame" then
            scroll:HookScript("OnVerticalScroll", function() ns.safecall(Hint) end)
            scroll:HookScript("OnScrollRangeChanged", function(self)
                ns.safecall(Bar, self)
                ns.safecall(Hint)
            end)
        end
    end

    -- The gossip window: numbers on its rows (hooked before the first row
    -- exists: rows take their methods from these tables when created).
    if GossipOptionButtonMixin then
        hooksecurefunc(GossipOptionButtonMixin, "Setup", function(button, info)
            if info then ns.safecall(NumberGossipRow, button, "option", info.orderIndex) end
        end)
    end
    if GossipAvailableQuestButtonMixin then
        hooksecurefunc(GossipAvailableQuestButtonMixin, "Setup", function(button, info)
            if info then ns.safecall(NumberGossipRow, button, "available", info.questID) end
        end)
    end
    if GossipActiveQuestButtonMixin then
        hooksecurefunc(GossipActiveQuestButtonMixin, "Setup", function(button, info)
            if info then ns.safecall(NumberGossipRow, button, "active", info.questID) end
        end)
    end
    if GossipFrame.HandleShow then
        hooksecurefunc(GossipFrame, "HandleShow", function()
            pageAt = GetTime()
            if ViewOn() then
                ns.safecall(FadeIn, D.view.child)
            else
                ns.safecall(FadeIn, GossipFrame.GreetingPanel and GossipFrame.GreetingPanel.ScrollBox)
            end
        end)
    end
    if GossipFrame.Update then
        hooksecurefunc(GossipFrame, "Update", function()
            pageAt = GetTime() -- (the list was laid out again: the narration's place is looked up anew)
            ns.safecall(GossipBar)
            if ViewOn() and GossipFrame:IsShown() then ns.safecall(D.view.Render) end
            ns.safecall(Hint)
        end)
    end
    ns:On("ITEM_TEXT_READY", function()
        pageAt = GetTime()
        FadeIn(ItemTextScrollFrame)
        -- (a page turned: into our view if it fits there, once Blizzard has laid it out)
        C_Timer.After(0, function()
            if not ItemTextFrame:IsShown() then return end
            ns.safecall(Changed)
            pageAt = GetTime() -- (the narration's place is looked up anew, in the new page)
        end)
    end)

    for _, frame in ipairs({ QuestFrame, GossipFrame, ItemTextFrame }) do
        frame:HookScript("OnShow", function(self) ns.safecall(Changed, self, true) end)
        frame:HookScript("OnHide", function(self) ns.safecall(Changed, self, false) end)
    end
    -- (a popup takes the gamepad cursor back, and gives it up again)
    for i = 1, STATICPOPUP_NUMDIALOGS or 4 do
        local popup = _G["StaticPopup" .. i]
        if popup then
            popup:HookScript("OnShow", function() ns.safecall(PadCursor) end)
            popup:HookScript("OnHide", function() ns.safecall(PadCursor) end)
        end
    end
    ns.OnInputMode(function()
        Hint()
        NumberRewards()
    end)

    -- Combat: the keys are the game's again (propagation can't be changed in
    -- it), and the interface is back at once.
    ns:On("PLAYER_REGEN_DISABLED", function()
        if not InCombatLockdown() then keys:SetPropagateKeyboardInput(true) end
        keys:Hide()
        Restore()
        CamOut()
        Hint()
        NumberRewards()
    end)
    ns:On("PLAYER_REGEN_ENABLED", function() Changed() end)
    local function AtOnce()
        Restore()
        CamRestore()
    end
    ns:On("CINEMATIC_START", AtOnce)
    ns:On("PLAY_MOVIE", AtOnce)
    ns:On("PLAYER_LEAVING_WORLD", AtOnce)
    ns:On("PLAYER_ENTERING_WORLD", AtOnce)
    ns:On("PLAYER_LOGOUT", CamRestore)
end

function M:OnOptionChanged()
    Scene()
end

function M:OnSlash()
    if standby then
        ns:Print(standby == "DS Forever"
            and "Quest Dialogue: standing by, DS Forever shows what an NPC says on its second screen."
            or "Quest Dialogue: standing by, DialogueUI is enabled (it switches the game's quest windows off).")
        return
    end
    local page = Page()
    ns:Print(("Quest Dialogue: page %s, keys %s, interface %s%s"):format(page or "none",
        keys and keys:IsShown() and "on" or "off", hidden and "out" or "in", revealed and " (called back)" or ""))
    ns:Print(("  gamepad interface %s, controller in hand %s, instant quest text %s, line spacing %s"):format(
        GamepadUI() and "on" or "off", ns.PadActive() and "yes" or "no", tostring(GetCVar("instantQuestText")),
        tostring(QuestFont and QuestFont:GetSpacing())))
    ns:Print("  view: " .. (ViewOn() and ("ours, " .. D.view.Status()) or "the game's windows")
        .. (GamepadUI() and (", the game's gamepad cursor " .. (cursorAway and "out of sight" or "in view")) or ""))
    ns:Print(("  camera %s (somebody to turn to: %s, zoom %s, the game's interact focus: %s)"):format(
        camOn and "ours" or "the game's", Speaker() and "yes" or "no",
        tostring(GetCameraZoom and ("%.1f"):format(GetCameraZoom())),
        CVarGet("test_cameraTargetFocusInteractEnable") and "there" or "not on this client"))
    local held = 0
    for _ in pairs(models) do held = held + 1 end
    ns:Print(("  out with the interface: %d 3D model(s), the minimap %s"):format(held,
        mapOut and "hidden" or "in view"))
    ns:Print(("  speaker's height %s, zoom for it %s%s"):format(camHeight and ("%.1f"):format(camHeight) or "not read",
        camWant and ("%.1f"):format(camWant) or "-",
        measureActor == false and " (no model scene on this client)" or ""))
    if spoken then
        ns:Print("  Spoken's own window: " .. (spokenAt == nil and "in its place" or spokenAt == away
            and "out of sight (our view shows the line)" or "on our stage"))
        local ok, caption = pcall(spoken.GetCaption, spoken)
        local found = 0
        for _ in pairs(markAt) do found = found + 1 end
        ns:Print(("  Spoken: %s, word %s, %d of its words found in the window's text"):format(
            ok and type(caption) == "table" and (caption.speaking and "reading" or "a line, not speaking") or "silent",
            ok and type(caption) == "table" and tostring(caption.activeWord) or "-", found))
    else
        ns:Print("  Spoken: not found (or without its caption API)")
    end
    if page then
        local title = (page == "gossip" or page == "greeting") and ListPick(page)
        ns:Print(("  more to read: %s; Space picks: %s"):format(MoreToRead(page) and "yes" or "no",
            type(title) == "string" and not Secret(title) and title or "-"))
    end
    if page == "gossip" then
        for i, entry in ipairs(GossipList(true)) do
            ns:Print(("  %d. %s: %s"):format(i, entry.kind, tostring(entry.title)))
        end
    end
    local id = GetQuestID and GetQuestID()
    if QuestFrame:IsShown() and type(id) == "number" and id > 0 then
        ns:Print(("  quest %d, level %s"):format(id,
            tostring(C_QuestLog.GetQuestDifficultyLevel and C_QuestLog.GetQuestDifficultyLevel(id))))
    end
end
