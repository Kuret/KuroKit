-- Quest tracker: your tracked quests grouped by zone, in Blizzard's tracker
-- look, at the Objective Tracker's Edit Mode spot.
--   * zones: the one you're in first, then A-Z; finished quests last in each
--   * click a zone name to fold it (remembered; a folded zone shows its quest
--     count); a quest log button on the minimap (in its hover row next to the
--     calendar) hides / shows the tracker. With the Polestar addon and the
--     Polestar Skin module, where the guide stands in the tracker's place,
--     the button goes round three: the quest tracker, Polestar's guide,
--     neither
--   * left-click a quest: Blizzard's own tracker click (opens the quest; the
--     untrack / chat link modifiers work as usual); right-click: a menu with
--     untrack, share, abandon and a Wowhead link
--   * usable quest items get a button left of the quest
--   * colour shows a quest's state: finished quests green, the focused quest
--     (right-click > Focus: the waypoint and map follow it) bright white-gold
--   * a quest takes the focus by itself, as in retail, so the game's waypoint
--     in the world (its marker with the distance) shows without picking one
--     by hand: see "Focus by itself" below
--   * Spoken's Play button left of a voiced quest's title (when Spoken is on)
--   * timed quests get a "Time Remaining" line that counts down
--
-- How: Blizzard's ObjectiveTrackerFrame stays where Edit Mode puts it, faded
-- to alpha 0 (never hidden: it's managed by Edit Mode) and click-through
-- (mouse off on its named click sinks); this frame is anchored to it. While
-- Edit Mode is open Blizzard's tracker shows instead, so it can be moved and
-- sized there. Left-clicks reach Blizzard's own block through a secure
-- overlay button (out of combat), so no Blizzard map or quest code runs from
-- addon code. Item buttons are secure buttons placed by screen position (not
-- anchored to the tracker) and only moved out of combat.
-- Blizzard's other tracker sections (achievements, tracked recipes, ...) fade
-- out with it. When another addon hides Blizzard's tracker (Polestar's "Hide
-- the game's quest tracker", Questie's equivalent: both Hide that frame), this
-- one hides with it.
-- Cost: one redraw per frame at most, on quest log changes.
local _, ns = ...

local M = ns:NewModule("QuestTracker", {
    title = "Quest Tracker",
    group = "Quests",
    desc = "Tracked quests grouped by zone (current zone first, finished quests last), at the Objective Tracker's "
        .. "Edit Mode spot. Click a zone to fold it; the quest button on the minimap (while hovering it) hides or shows the tracker. Right-click a quest "
        .. "for focus, untrack, share, abandon and a Wowhead link. A quest you accept takes the focus by itself "
        .. "when nothing has it, as in retail: the game's waypoint in the world shows the way to it.",
    defaults = { collapsed = false, foldedZones = {} },
})

local ZONE_HEIGHT = 25    -- unless Blizzard's section header says otherwise
local ZONE_SPACING = 9    -- px between a zone header (its bar) and its first quest
local ZONE_BAR_PAD = 2    -- px of bar left of the zone name before its fade starts
local ZONE_BAR_FADE = 18  -- px over which the bar's left end fades out
local ZONE_BAR_SKIP = 24  -- px of the art's right end left out (it tapers off there, under Blizzard's button)
local ZONE_GAP = 14       -- px above every zone header but the first
local QUEST_GAP = 10      -- px between quests
local LINE_GAP = 2        -- px between a quest's lines
local DEFAULT_BUTTON_SIZE = 22
local BUTTON_GAP = 2     -- px between the calendar and the quest button (round minimap)
local BUTTON_INSET = 4   -- px from the button's edge to its quest glyph
local PLAY_SIZE = 14      -- Spoken's Play button
local PLAY_GAP = 4
local PLAY_BOX = "QuestLog-icon-ticksquare" -- the quest log's box, which Spoken's button matches
local TIMER_WARN = 60     -- seconds left from which a timer turns red
local ITEM_SIZE = 26
local ITEM_GAP = 6        -- px between an item button and its quest
local DEFAULT_MAX_HEIGHT = 600
local MIN_MAX_HEIGHT = 150

local WOWHEAD = "https://www.wowhead.com/forever/%squest=%d"
local WOWHEAD_LANG = {
    deDE = "de/", esES = "es/", esMX = "es/", frFR = "fr/", itIT = "it/", ptBR = "pt/", ruRU = "ru/",
    koKR = "ko/", zhCN = "cn/", zhTW = "cn/",
}

-- Blizzard tracker sections whose blocks a quest left-click can go to.
local QUEST_MODULES = { "QuestObjectiveTracker", "CampaignQuestObjectiveTracker" }
-- Sections whose click sinks are switched off while faded.
local MODULES = {
    "QuestObjectiveTracker", "CampaignQuestObjectiveTracker", "AchievementObjectiveTracker",
    "ProfessionsRecipeTracker", "BonusObjectiveTracker", "WorldQuestObjectiveTracker",
    "MonthlyActivitiesObjectiveTracker", "AdventureObjectiveTracker", "InitiativeTasksObjectiveTracker",
}

-- Blizzard's tracker colours when the client has them.
local FALLBACK_COLORS = {
    Normal = { r = 0.8, g = 0.8, b = 0.8 }, NormalHighlight = { r = 1, g = 1, b = 1 },
    Header = { r = 0.75, g = 0.61, b = 0 }, HeaderHighlight = { r = 1, g = 0.82, b = 0 },
    Complete = { r = 0.6, g = 0.6, b = 0.6 }, CompleteHighlight = { r = 1, g = 1, b = 1 },
    Failed = { r = 0.75, g = 0.1, b = 0.1 }, FailedHighlight = { r = 1, g = 0.2, b = 0.2 },
}
-- Quest titles by state (hover: the Highlight one).
local TITLE_COLORS = {
    Finished = { r = 0.25, g = 0.9, b = 0.25 }, FinishedHighlight = { r = 0.55, g = 1, b = 0.55 },
    Focused = { r = 1, g = 0.95, b = 0.65 }, FocusedHighlight = { r = 1, g = 1, b = 1 },
}

local tracker, questButton, itemLayer, overlay, linkBox
local fonts = {}
local zoneArt             -- Blizzard's section header bar, read once (see ReadZoneArt)
local zoneRows, blocks, itemButtons = {}, {}, {}
local shownZones, shownBlocks = 0, 0
local pending, editing, itemsQueued = false, false, false
local HiddenByAddon
local timerTicker
local spoken           -- { ui = Spoken's quest overlay, api = Spoken } once checked; false: not available
local voiced = {}      -- [questID] = whether Spoken offers Play for it
local hookedModules = {}

local function Secret(v) return issecretvalue and issecretvalue(v) end
local function PlainNumber(v) if type(v) == "number" and not Secret(v) then return v end end
local function PlainString(v) if type(v) == "string" and not Secret(v) and v ~= "" then return v end end

local function Color(key)
    local c = TITLE_COLORS[key] or (OBJECTIVE_TRACKER_COLOR and OBJECTIVE_TRACKER_COLOR[key]) or FALLBACK_COLORS[key]
    return c.r, c.g, c.b
end

local function Text(globalName, fallback)
    return PlainString(_G[globalName]) or fallback
end

local function FontObject(...)
    for i = 1, select("#", ...) do
        local font = _G[select(i, ...)]
        if font then return font end
    end
end

---------------------------------------------------------------------------
-- Quests
---------------------------------------------------------------------------
-- The quest log: zone (its header), log index, title and "on this map" per quest.
local function ReadLog()
    local log = {}
    local zone
    for i = 1, C_QuestLog.GetNumQuestLogEntries() do
        local info = C_QuestLog.GetInfo(i)
        if info then
            if info.isHeader then
                zone = PlainString(info.title)
            elseif info.questID then
                log[info.questID] = { zone = zone, logIndex = i, title = PlainString(info.title), onMap = info.isOnMap }
            end
        end
    end
    return log
end

-- Forever's own title prefix (quest level and the like), as its quest log shows it.
local function TitlePrefix(id)
    local overrides = QuestUtilsOverrides
    if not (overrides and overrides.GetQuestTitlePrefix) then return "" end
    local level = C_QuestLog.GetQuestDifficultyLevel and C_QuestLog.GetQuestDifficultyLevel(id)
    local ok, prefix = pcall(overrides.GetQuestTitlePrefix, { questID = id, difficultyLevel = level })
    return ok and PlainString(prefix) or ""
end

local function Clock(seconds)
    seconds = math.max(0, math.floor(seconds))
    local h, m, sec = math.floor(seconds / 3600), math.floor(seconds % 3600 / 60), seconds % 60
    if h > 0 then return ("%d:%02d:%02d"):format(h, m, sec) end
    return ("%d:%02d"):format(m, sec)
end

-- A timer line's text and colour for the time left.
local function PaintTimerLine(line)
    local left = line.timerEnd - GetTime()
    line.text = ("- %s %s"):format(Text("TIME_REMAINING", "Time Remaining:"), Clock(left))
    line.kind = left <= TIMER_WARN and "Failed" or "Normal"
end

-- Seconds left per timed quest, as end times.
local function QuestTimers()
    local ends = {}
    local timers = C_QuestLog.GetQuestTimers and C_QuestLog.GetQuestTimers()
    if type(timers) == "table" then
        local now = GetTime()
        for _, t in ipairs(timers) do
            local id, left = t.questID, PlainNumber(t.questTimer)
            if id and left then ends[id] = now + left end
        end
    end
    return ends
end

local function QuestLines(q)
    local id, lines = q.id, {}
    if C_QuestLog.IsFailed and C_QuestLog.IsFailed(id) then
        lines[1] = { text = "- " .. Text("FAILED", "Failed"), kind = "Failed" }
        return lines
    end
    if q.timerEnd then
        local timer = { timerEnd = q.timerEnd }
        PaintTimerLine(timer)
        lines[1] = timer
    end
    if q.complete then
        local text = GetQuestLogCompletionText and PlainString(GetQuestLogCompletionText(q.logIndex))
        lines[#lines + 1] = { text = "- " .. (text or Text("QUEST_WATCH_QUEST_READY", "Ready for turn-in")), kind = "Normal" }
        return lines
    end
    for _, objective in ipairs(C_QuestLog.GetQuestObjectives(id) or {}) do
        local text = PlainString(objective.text)
        if text then
            if objective.type == "progressbar" and GetQuestProgressBarPercent then
                local percent = PlainNumber(GetQuestProgressBarPercent(id))
                if percent then text = ("%s (%d%%)"):format(text, percent) end
            end
            lines[#lines + 1] = { text = "- " .. text, kind = objective.finished and "Complete" or "Normal" }
        end
    end
    return lines
end

local function QuestItem(logIndex, complete)
    if not GetQuestLogSpecialItemInfo then return nil end
    local link, texture, charges, showWhenComplete = GetQuestLogSpecialItemInfo(logIndex)
    link = PlainString(link)
    local itemID = link and tonumber(link:match("item:(%d+)"))
    if not itemID or (complete and not showWhenComplete) then return nil end
    return { id = itemID, texture = texture, charges = PlainNumber(charges) or 0 }
end

local function IsCurrentZone(name, quests)
    if name == GetRealZoneText() or name == GetZoneText() then return true end
    if IsInInstance() then return name == GetInstanceInfo() end
    for _, q in ipairs(quests) do
        if q.onMap then return true end
    end
    return false
end

local function SortZones(a, b)
    if a.current ~= b.current then return a.current end
    return a.name < b.name
end

local function SortQuests(a, b)
    if a.complete ~= b.complete then return b.complete end
    return a.order < b.order
end

-- Tracked quests as zone groups, in display order.
local function Collect()
    local log = ReadLog()
    local timers = QuestTimers()
    local byZone, groups = {}, {}
    for i = 1, C_QuestLog.GetNumQuestWatches() do
        local id = C_QuestLog.GetQuestIDForQuestWatchIndex(i)
        local entry = id and log[id]
        if entry then
            local complete = C_QuestLog.IsComplete(id) and true or false
            local q = {
                id = id, order = i, logIndex = entry.logIndex, onMap = entry.onMap, complete = complete,
                timerEnd = timers[id],
                title = TitlePrefix(id) .. (entry.title or C_QuestLog.GetTitleForQuestID(id) or ""),
                item = QuestItem(entry.logIndex, complete),
            }
            q.lines = QuestLines(q)
            local zone = entry.zone or Text("OTHER", "Other")
            local group = byZone[zone]
            if not group then
                group = { name = zone, quests = {} }
                byZone[zone] = group
                groups[#groups + 1] = group
            end
            group.quests[#group.quests + 1] = q
        end
    end
    for _, group in ipairs(groups) do
        group.current = IsCurrentZone(group.name, group.quests)
        table.sort(group.quests, SortQuests)
    end
    table.sort(groups, SortZones)
    return groups
end

---------------------------------------------------------------------------
-- Wowhead link box
---------------------------------------------------------------------------
local function ShowLink(id)
    if not linkBox then
        local box = CreateFrame("Frame", nil, UIParent, "ButtonFrameTemplate")
        ButtonFrameTemplate_HidePortrait(box)
        box:SetSize(420, 90)
        box:SetPoint("CENTER", 0, 160)
        box:SetFrameStrata("DIALOG")
        box:SetToplevel(true)
        box:EnableMouse(true)
        if box.SetTitle then box:SetTitle("Wowhead (Ctrl+C to copy, Esc to close)") end
        if box.Inset then
            box.Inset:ClearAllPoints()
            box.Inset:SetPoint("TOPLEFT", 8, -28)
            box.Inset:SetPoint("BOTTOMRIGHT", -6, 8)
        end
        local edit = CreateFrame("EditBox", nil, box, "InputBoxTemplate")
        edit:SetPoint("LEFT", box.Inset or box, "LEFT", 14, 0)
        edit:SetPoint("RIGHT", box.Inset or box, "RIGHT", -10, 0)
        edit:SetHeight(20)
        edit:SetAutoFocus(false)
        edit:SetScript("OnEscapePressed", function() box:Hide() end)
        edit:SetScript("OnEnterPressed", function() box:Hide() end)
        edit:SetScript("OnTextChanged", function(self, userInput)
            if userInput then
                self:SetText(box.url)
                self:HighlightText()
            end
        end)
        box.edit = edit
        linkBox = box
    end
    linkBox.url = WOWHEAD:format(WOWHEAD_LANG[GetLocale()] or "", id)
    linkBox.edit:SetText(linkBox.url)
    linkBox:Show()
    linkBox.edit:SetFocus()
    linkBox.edit:HighlightText()
end

---------------------------------------------------------------------------
-- Quest menu (right-click)
---------------------------------------------------------------------------
local function Abandon(id)
    C_QuestLog.SetSelectedQuest(id)
    C_QuestLog.SetAbandonQuest()
    C_QuestLog.AbandonQuest()
end

-- The focused (super-tracked) quest: the waypoint and the map follow it.
local function FocusedQuest()
    return C_SuperTrack and C_SuperTrack.GetSuperTrackedQuestID and C_SuperTrack.GetSuperTrackedQuestID()
end

local function OpenMenu(block)
    local q = block.quest
    if not (q and MenuUtil and MenuUtil.CreateContextMenu) then return end
    local id = q.id
    MenuUtil.CreateContextMenu(block, function(_, root)
        root:CreateTitle(q.title)
        if C_SuperTrack and C_SuperTrack.SetSuperTrackedQuestID then
            local focused = FocusedQuest() == id
            root:CreateButton(focused and Text("STOP_SUPER_TRACK_QUEST", "Stop Focusing") or Text("SUPER_TRACK_QUEST", "Focus"),
                function() C_SuperTrack.SetSuperTrackedQuestID(focused and 0 or id) end)
        end
        local untrack = root:CreateButton(Text("OBJECTIVES_STOP_TRACKING", "Untrack Quest"), function()
            if not InCombatLockdown() then C_QuestLog.RemoveQuestWatch(id) end
        end)
        untrack:SetEnabled(not InCombatLockdown())
        local share = root:CreateButton(Text("SHARE_QUEST", "Share Quest"), function()
            QuestLogPushQuest(C_QuestLog.GetLogIndexForQuestID(id))
        end)
        share:SetEnabled(IsInGroup() and C_QuestLog.IsPushableQuest(id) and not InCombatLockdown())
        local abandon = root:CreateButton(Text("ABANDON_QUEST", "Abandon Quest"))
        local confirm = PlainString(ABANDON_QUEST_CONFIRM)
        confirm = confirm and confirm:find("%%s") and confirm:format(q.title) or ('Abandon "%s"?'):format(q.title)
        abandon:CreateButton(confirm, function() Abandon(id) end)
        root:CreateButton("Wowhead link", function() ShowLink(id) end)
    end)
end

---------------------------------------------------------------------------
-- Rows
---------------------------------------------------------------------------
local function Paint(block, hot)
    local suffix = hot and "Highlight" or ""
    local q = block.quest
    local state = (FocusedQuest() == q.id and "Focused") or (q.complete and "Finished") or "Header"
    block.title:SetTextColor(Color(state .. suffix))
    for n, line in ipairs(block.quest.lines) do
        block.lines[n]:SetTextColor(Color(line.kind .. suffix))
    end
end

local function ShowTooltip(block)
    if not (IsInGroup() and GameTooltip.SetQuestPartyProgress) then return end
    GameTooltip:SetOwner(block, "ANCHOR_LEFT")
    local ok = pcall(GameTooltip.SetQuestPartyProgress, GameTooltip, block.quest.id)
    if ok and GameTooltip:NumLines() > 0 then GameTooltip:Show() else GameTooltip:Hide() end
end

-- Spoken's Play button (the quest's accept line), made and bound by Spoken's
-- own functions; any failure turns it off for the session.
local function SpokenChanged()
    wipe(voiced)
    M:Refresh()
end

local function SetupSpoken()
    spoken = false
    local env, api = _G.VoiceOver, _G.Spoken
    local ui = type(env) == "table" and rawget(env, "QuestOverlayUI")
    if type(ui) ~= "table" or type(api) ~= "table" then return end
    for _, name in ipairs({ "ShowsTrackerButton", "BindPlayButton", "SetPlayButtonState", "FollowQueue" }) do
        if type(ui[name]) ~= "function" then return end
    end
    if type(api.DressBoxButton) ~= "function" or type(api.RegisterCallback) ~= "function" then return end
    spoken = { ui = ui, api = api }
    api:RegisterCallback("VOICE_PACKS_LOADED", SpokenChanged)
    api:RegisterCallback("PART_SWITCHED", function(part)
        if part == "quests" then SpokenChanged() end
    end)
    if type(ui.UpdateTrackerButtons) == "function" then hooksecurefunc(ui, "UpdateTrackerButtons", SpokenChanged) end
end

local function DressPlay(block, q)
    local voice = voiced[q.id]
    if voice == nil then
        voice = spoken.ui:ShowsTrackerButton(q.id) and true or false
        voiced[q.id] = voice
    end
    if not voice then
        if block.play then block.play:Hide() end
        return false
    end
    local button = block.play
    if not button then
        button = CreateFrame("Button", nil, block)
        button:SetSize(PLAY_SIZE, PLAY_SIZE)
        button:SetHitRectInsets(1, 1, 1, 1)
        spoken.api:DressBoxButton(button)
        button:SetBox(PLAY_BOX, PLAY_SIZE, PLAY_SIZE)
        button.setPlayState = spoken.ui.FollowQueue -- its glyph follows Spoken's queue (play, stop, replay)
        local back = button:CreateTexture(nil, "BACKGROUND", nil, -1)
        back:SetPoint("TOPLEFT", 1, -1)
        back:SetPoint("BOTTOMRIGHT", -1, 1)
        back:SetColorTexture(0, 0, 0, 0.6)
        block.play = button
    end
    if button.questID ~= q.id then -- bound again only for another quest: binding sets new scripts
        button.soundData = nil
        spoken.ui:BindPlayButton(button, q.id, C_QuestLog.GetTitleForQuestID(q.id) or "", "KuroKit's quest tracker")
        spoken.ui:SetPlayButtonState(button)
    end
    button:Show()
    return true
end

-- Whether the block shows a Play button.
local function UpdatePlay(block, q)
    if not spoken then return false end
    local ok, shown = pcall(DressPlay, block, q)
    if ok then return shown end
    spoken = false
    for _, b in ipairs(blocks) do
        if b.play then b.play:Hide() end
    end
    return false
end

local function BlockLeave(block)
    if overlay and overlay:IsShown() and overlay.block == block and overlay:IsMouseOver() then return end
    if block.quest then Paint(block, false) end
    if GameTooltip:GetOwner() == block then GameTooltip:Hide() end
end

local function HideOverlay()
    if overlay and not InCombatLockdown() then
        overlay:Hide()
        overlay.block = nil
    end
end

-- The header button of Blizzard's (faded) block for the quest, if it has one.
local function BlizzardHeader(id)
    for _, name in ipairs(QUEST_MODULES) do
        local module = _G[name]
        local block = module and module.GetExistingBlock and module:GetExistingBlock(id)
        if block and block.HeaderButton then return block.HeaderButton end
    end
end

local function Overlay()
    if overlay then return overlay end
    overlay = CreateFrame("Button", nil, itemLayer, "SecureActionButtonTemplate")
    overlay:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    overlay:SetAttribute("useOnKeyDown", false)
    overlay:SetAttribute("*type1", "click") -- any modifier: Blizzard's header decides
    overlay:SetScript("PostClick", function(self, button)
        if button == "RightButton" and self.block then OpenMenu(self.block) end
    end)
    overlay:SetScript("OnEnter", function(self)
        if self.block and self.block.quest then
            Paint(self.block, true)
            ShowTooltip(self.block)
        end
    end)
    overlay:SetScript("OnLeave", function(self)
        local block = self.block
        HideOverlay()
        if block then BlockLeave(block) end
    end)
    return overlay
end

-- Puts the secure overlay over a quest, so a left-click reaches Blizzard's block.
-- Over the quest's text only: the quest icon and Play buttons stay clickable.
local function ShowOverlay(block)
    if InCombatLockdown() then return end
    local target = BlizzardHeader(block.quest.id)
    if not target then return end
    local right, top = block:GetRight(), block:GetTop()
    if not (right and top) then return end
    local o = Overlay()
    local scale = block:GetEffectiveScale() / o:GetEffectiveScale()
    o:ClearAllPoints()
    o:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", right * scale, top * scale)
    o:SetSize(block.textWidth * scale, block:GetHeight() * scale)
    o:SetAttribute("*clickbutton1", target)
    o.block = block
    o:Show()
end

local function BlockOnEnter(block)
    if not block.quest then return end
    Paint(block, true)
    ShowTooltip(block)
    ShowOverlay(block)
end

-- Clicks the overlay didn't take (no Blizzard block for the quest, or combat).
local function BlockOnClick(block, button)
    local q = block.quest
    if not q then return end
    if button == "RightButton" then
        OpenMenu(block)
    elseif IsModifiedClick("CHATLINK") and ChatFrameUtil and ChatFrameUtil.TryInsertQuestLinkForQuestID then
        ChatFrameUtil.TryInsertQuestLinkForQuestID(q.id)
    end
end

local function Block(i)
    local block = blocks[i]
    if block then return block end
    block = CreateFrame("Button", nil, tracker)
    block:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    block.title = block:CreateFontString(nil, "ARTWORK")
    block.title:SetFontObject(fonts.line)
    block.title:SetPoint("TOPRIGHT")
    block.title:SetJustifyH("RIGHT")
    block.title:SetWordWrap(true)
    block.lines = {}
    block:SetScript("OnEnter", BlockOnEnter)
    block:SetScript("OnLeave", BlockLeave)
    block:SetScript("OnClick", BlockOnClick)
    blocks[i] = block
    return block
end

local function Line(block, n)
    local line = block.lines[n]
    if line then return line end
    line = block:CreateFontString(nil, "ARTWORK")
    line:SetFontObject(fonts.line)
    line:SetJustifyH("RIGHT")
    line:SetWordWrap(true)
    block.lines[n] = line
    return line
end

-- Fills a quest block; returns its height. Text is right-aligned to the
-- screen edge; block.textWidth is the widest line, block.decoWidth how far
-- the title and its Play button reach from the block's right edge (the item
-- button goes left of that).
local function FillBlock(block, q, width)
    local textMax = width
    block.quest = q
    block:SetWidth(width)
    block.title:SetWidth(textMax)
    block.title:SetText(q.title)
    local titleWidth = math.min(block.title:GetStringWidth(), textMax)
    local widest = titleWidth
    local height = block.title:GetStringHeight()
    for n, data in ipairs(q.lines) do
        local line = Line(block, n)
        line:ClearAllPoints()
        line:SetPoint("TOPRIGHT", block, "TOPRIGHT", 0, -(height + LINE_GAP))
        line:SetWidth(textMax)
        line:SetText(data.text)
        line:Show()
        widest = math.max(widest, math.min(line:GetStringWidth(), textMax))
        height = height + LINE_GAP + line:GetStringHeight()
    end
    for n = #q.lines + 1, #block.lines do block.lines[n]:Hide() end
    block:SetHeight(height)
    block.textWidth = widest
    -- The Play button, centred on the title's first line.
    local _, fontSize = block.title:GetFont()
    fontSize = fontSize or 12
    block.decoWidth = titleWidth
    if UpdatePlay(block, q) then
        block.play:ClearAllPoints()
        block.play:SetPoint("TOPRIGHT", block, "TOPRIGHT", -(block.decoWidth + PLAY_GAP), (PLAY_SIZE - fontSize) / 2)
        block.decoWidth = block.decoWidth + PLAY_GAP + PLAY_SIZE
    end
    -- Only the text and its buttons take the mouse: empty space left of a
    -- short quest lets clicks through to the world.
    block:SetHitRectInsets(math.max(0, width - widest), 0, 0, 0)
    Paint(block, false)
    return height
end

-- Counts the timer lines down, once a second while any is shown.
local function TickTimers()
    local any = false
    for i = 1, shownBlocks do
        local block = blocks[i]
        local q = block.quest
        if q and q.timerEnd then
            any = true
            local data = q.lines[1]
            PaintTimerLine(data)
            block.lines[1]:SetText(data.text)
            block.lines[1]:SetTextColor(Color(data.kind))
            if data.timerEnd <= GetTime() then M:Refresh() end
        end
    end
    if not any and timerTicker then
        timerTicker:Cancel()
        timerTicker = nil
    end
end

local function UpdateTimerTicker()
    for i = 1, shownBlocks do
        local q = blocks[i].quest
        if q and q.timerEnd then
            if not timerTicker then timerTicker = C_Timer.NewTicker(1, TickTimers) end
            return
        end
    end
    if timerTicker then
        timerTicker:Cancel()
        timerTicker = nil
    end
end

local function ZoneOnClick(row)
    local folded = M.db.foldedZones
    folded[row.zone] = not folded[row.zone] or nil
    M:Refresh()
end

-- Zone headers look like Blizzard's tracker section headers (Forever's art):
-- its header font and bar, read from its faded quest section header. The bar
-- isn't stretched: only its right part shows, at Blizzard's own scale, as wide
-- as the zone name, and its left end fades out (a second piece of the same
-- art with an alpha gradient) where Blizzard's has its curl.
local function ZoneFont()
    local header = QuestObjectiveTracker and QuestObjectiveTracker.Header
    local text = header and header.Text
    return text and text.GetFontObject and text:GetFontObject() or fonts.header
end

-- The tracker's fonts: KuroKit's own copies of the game's (the game's own font objects are left alone, the rest
-- of the interface draws with them too), outlined as Polestar's texts are while its font outline is on
-- (Polestar.Theme.OutlineFlags, its setting ui.fontOutline), so that the tracker and Polestar's guide look alike.
-- Copied again only when the game's font or Polestar's outline has changed: every text on a font object is drawn
-- anew when it changes.
local function PolestarOutline()
    local polestar = rawget(_G, "Polestar")
    local theme = type(polestar) == "table" and polestar.Theme
    if not (type(theme) == "table" and type(theme.OutlineFlags) == "function") then return "" end
    local ok, flags = pcall(theme.OutlineFlags)
    return ok and type(flags) == "string" and flags or ""
end

local ownFonts = {}
local function Outlined(name, from)
    if not (from and from.GetFont and CreateFont) then return from end
    local file, size, flags = from:GetFont()
    if not (file and size) then return from end
    local outline = PolestarOutline()
    if outline ~= "" then flags = outline end
    local own = ownFonts[name]
    if not own then
        own = CreateFont(name)
        ownFonts[name] = own
    end
    local hasFile, hasSize, hasFlags = own:GetFont()
    if own.kkFrom ~= from or hasFile ~= file or hasSize ~= size or (hasFlags or "") ~= (flags or "") then
        own:CopyFontObject(from)
        own:SetFont(file, size, flags or "")
        own.kkFrom = from
    end
    return own
end

local function TrackerFonts()
    fonts.line = Outlined("KuroKitTrackerLineFont",
        FontObject("ObjectiveTrackerLineFont", "ObjectiveFont", "GameFontHighlightSmall"))
    fonts.zone = Outlined("KuroKitTrackerZoneFont", ZoneFont())
end

-- Blizzard's header can only be measured while it is laid out, which it isn't always (the tracker hidden
-- since login): what was read last is kept in the saved settings and stands in until it can be read again.
local function KeptZoneArt()
    local kept = M.db and M.db.zoneArt
    if type(kept) == "table" and kept.file then
        for key, value in pairs(kept) do zoneArt[key] = value end
    end
end

local function ReadZoneArt()
    zoneArt = { height = ZONE_HEIGHT, below = 0 }
    local header = QuestObjectiveTracker and QuestObjectiveTracker.Header
    if not header then return KeptZoneArt() end
    local height = PlainNumber(header:GetHeight())
    if height and height > 0 then zoneArt.height = height end
    local bg = header.Background
    local atlas = bg and bg.GetAtlas and PlainString(bg:GetAtlas())
    local info = atlas and C_Texture.GetAtlasInfo(atlas)
    local drawnWidth, drawnHeight = bg and PlainNumber(bg:GetWidth()), bg and PlainNumber(bg:GetHeight())
    if not (info and info.file and drawnWidth and drawnHeight and drawnWidth > 0 and drawnHeight > 0) then
        return KeptZoneArt()
    end
    zoneArt.file = info.file
    zoneArt.left, zoneArt.right = info.leftTexCoord, info.rightTexCoord
    zoneArt.top, zoneArt.bottom = info.topTexCoord, info.bottomTexCoord
    zoneArt.uPerPixel = (info.rightTexCoord - info.leftTexCoord) / drawnWidth
    zoneArt.barHeight = drawnHeight
    -- Its height against the header: centre offset, and how far it hangs below.
    zoneArt.offset = 0
    local _, barY = bg:GetCenter()
    local _, headerY = header:GetCenter()
    if PlainNumber(barY) and PlainNumber(headerY) then zoneArt.offset = barY - headerY end
    zoneArt.below = math.max(0, (drawnHeight / 2 - zoneArt.offset) - zoneArt.height / 2)
    if M.db then
        M.db.zoneArt = {}
        for key, value in pairs(zoneArt) do M.db.zoneArt[key] = value end
    end
end

-- The bar piece `width` px wide whose right end is `fromRight` px from the
-- art's right end.
local function BarPiece(texture, fromRight, width)
    local a = zoneArt
    local right = math.max(a.left, a.right - fromRight * a.uPerPixel)
    local left = math.max(a.left, right - width * a.uPerPixel)
    texture:SetTexCoord(left, right, a.top, a.bottom)
    texture:SetWidth(math.max(1, width))
end

-- For another module that draws in the tracker's look (the Polestar layout, Modules/PolestarSkin.lua): the
-- tracker's fonts ("line", "zone"), its colours, and a zone's bar on a frame of the other's: from the
-- frame's right edge (or `right` px from it) to just left of a name `nameWidth` wide, fading out, on a row
-- `width` wide. The bar comes back as a handle to hide it with, or nil where Blizzard's art isn't there to
-- read.
function ns.TrackerFont(kind)
    if kind == "zone" then return fonts.zone or ZoneFont() end
    return fonts.line or FontObject("ObjectiveTrackerLineFont", "ObjectiveFont", "GameFontHighlightSmall")
end

function ns.TrackerColor(key) return Color(key) end

-- (how large the tracker draws: a text elsewhere is as large on screen at this over its own frame's scale)
function ns.TrackerScale() return tracker and tracker:GetEffectiveScale() or nil end

-- (where the tracker's top right corner is, in screen pixels: for a window that is to stand in its place)
function ns.TrackerCorner()
    local right, top, scale = tracker and tracker:GetRight(), tracker and tracker:GetTop(),
        tracker and tracker:GetEffectiveScale()
    if right and top and scale then return right * scale, top * scale end
end

local borrowed = setmetatable({}, { __mode = "k" })
function ns.TrackerZoneBar(frame, nameWidth, width, right)
    if not (zoneArt and zoneArt.file) then ReadZoneArt() end
    if not zoneArt.file then return nil end
    local row = borrowed[frame]
    if not row then
        row = { bar = frame:CreateTexture(nil, "BACKGROUND"), fade = frame:CreateTexture(nil, "BACKGROUND") }
        row.bar:SetTexture(zoneArt.file)
        row.bar:SetHeight(zoneArt.barHeight)
        row.fade:SetTexture(zoneArt.file)
        row.fade:SetHeight(zoneArt.barHeight)
        row.fade:SetPoint("RIGHT", row.bar, "LEFT")
        if CreateColor then
            pcall(row.fade.SetGradient, row.fade, "HORIZONTAL", CreateColor(1, 1, 1, 0), CreateColor(1, 1, 1, 1))
        end
        function row:Hide()
            self.bar:Hide()
            self.fade:Hide()
        end
        borrowed[frame] = row
    end
    local solid = math.min(width, nameWidth + ZONE_BAR_PAD)
    row.bar:SetPoint("RIGHT", frame, "RIGHT", right or 0, zoneArt.offset)
    BarPiece(row.bar, ZONE_BAR_SKIP, solid)
    BarPiece(row.fade, ZONE_BAR_SKIP + solid, math.min(ZONE_BAR_FADE, math.max(0, width - solid)))
    row.bar:Show()
    row.fade:SetShown(solid < width)
    return row
end

-- For the Dungeon Card's boss list, which stands in the tracker's place inside a dungeon
-- (Modules/DungeonList.lua): a zone header's height, the room from its top to the first line under it, and a
-- redraw of the tracker (it steps aside while the list is up: ns.DungeonListUp).
function ns.TrackerZoneHeight()
    if not zoneArt then ReadZoneArt() end
    return zoneArt.height
end

function ns.TrackerZoneSpacing()
    if not zoneArt then ReadZoneArt() end
    return zoneArt.height + zoneArt.below + ZONE_SPACING
end

function ns.TrackerRefresh() M:Refresh() end

local function ZoneRow(i)
    local row = zoneRows[i]
    if row then return row end
    row = CreateFrame("Button", nil, tracker)
    row:SetHeight(zoneArt.height)
    if zoneArt.file then
        row.bar = row:CreateTexture(nil, "BACKGROUND")
        row.bar:SetTexture(zoneArt.file)
        row.bar:SetHeight(zoneArt.barHeight)
        row.bar:SetPoint("RIGHT", row, "RIGHT", 0, zoneArt.offset) -- moved to the screen edge when drawn
        row.fade = row:CreateTexture(nil, "BACKGROUND")
        row.fade:SetTexture(zoneArt.file)
        row.fade:SetHeight(zoneArt.barHeight)
        row.fade:SetPoint("RIGHT", row.bar, "LEFT")
        if CreateColor then
            pcall(row.fade.SetGradient, row.fade, "HORIZONTAL", CreateColor(1, 1, 1, 0), CreateColor(1, 1, 1, 1))
        end
    end
    row.text = row:CreateFontString(nil, "ARTWORK")
    row.text:SetFontObject(fonts.zone)
    row.text:SetPoint("RIGHT")
    row.text:SetPoint("LEFT")
    row.text:SetJustifyH("RIGHT")
    row.text:SetWordWrap(false)
    row:SetScript("OnClick", ZoneOnClick)
    -- Hover: the name lights up (no fold button: a folded zone shows its quest count).
    row:SetScript("OnEnter", function(self) self.text:SetTextColor(1, 1, 1) end)
    row:SetScript("OnLeave", function(self) self.text:SetTextColor(self.text:GetFontObject():GetTextColor()) end)
    zoneRows[i] = row
    return row
end

---------------------------------------------------------------------------
-- Quest item buttons (secure; placed by screen position, out of combat only)---------------------------------------------------------------------------
-- Quest item buttons (secure; placed by screen position, out of combat only)
---------------------------------------------------------------------------
local function UpdateCooldown(button)
    if not (button.logIndex and GetQuestLogSpecialItemCooldown and CooldownFrame_Set) then return end
    local start, duration, enable = GetQuestLogSpecialItemCooldown(button.logIndex)
    if PlainNumber(start) and PlainNumber(duration) then CooldownFrame_Set(button.cooldown, start, duration, enable) end
end

local function ItemButton(i)
    local button = itemButtons[i]
    if button then return button end
    button = CreateFrame("Button", nil, itemLayer, "SecureActionButtonTemplate")
    button:SetSize(ITEM_SIZE, ITEM_SIZE)
    button:RegisterForClicks("AnyUp")
    button:SetAttribute("useOnKeyDown", false)
    button:SetAttribute("type", "item")
    local back = button:CreateTexture(nil, "BACKGROUND")
    back:SetPoint("TOPLEFT", -1, 1)
    back:SetPoint("BOTTOMRIGHT", 1, -1)
    back:SetColorTexture(0, 0, 0, 0.8)
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetAllPoints()
    button.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    button.count = button:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    button.count:SetPoint("BOTTOMRIGHT", -1, 1)
    button.cooldown = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
    button.cooldown:SetAllPoints()
    button:SetPushedTexture("Interface\\Buttons\\UI-Quickslot-Depress")
    button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    button:SetScript("OnEnter", function(self)
        if not self.logIndex then return end
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetQuestLogSpecialItem(self.logIndex)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    itemButtons[i] = button
    return button
end

local PlaceItems
local function QueueItems()
    if itemsQueued then return end
    itemsQueued = true
    ns:OutOfCombat(function()
        itemsQueued = false
        PlaceItems()
    end)
end

function PlaceItems()
    if InCombatLockdown() then QueueItems() return end
    local n = 0
    if tracker:IsShown() and not editing then
        for i = 1, shownBlocks do
            local block = blocks[i]
            local item = block.quest and block.quest.item
            local right, top = block:GetRight(), block:GetTop()
            if item and right and top then
                n = n + 1
                local button = ItemButton(n)
                local scale = block:GetEffectiveScale() / button:GetEffectiveScale()
                button:ClearAllPoints()
                button:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", (right - block.decoWidth - ITEM_GAP) * scale, top * scale)
                button:SetAttribute("item", "item:" .. item.id)
                button.icon:SetTexture(item.texture)
                button.count:SetText(item.charges > 1 and item.charges or "")
                button.logIndex = block.quest.logIndex
                button:Show()
                UpdateCooldown(button)
            end
        end
    end
    for i = n + 1, #itemButtons do
        itemButtons[i]:Hide()
        itemButtons[i].logIndex = nil
    end
end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------
-- Blizzard's tracker hidden by another addon (we only ever fade it). Blizzard
-- hides it itself only when it has nothing to show, and then so do we.
function HiddenByAddon()
    return not editing and not ObjectiveTrackerFrame:IsShown()
end

local function MaxHeight()
    local height = PlainNumber(ObjectiveTrackerFrame:GetHeight())
    if not height or height < MIN_MAX_HEIGHT then return DEFAULT_MAX_HEIGHT end
    return height
end

local function Render()
    pending = false
    if not tracker or editing then return end
    HideOverlay()
    for i = 1, shownZones do zoneRows[i]:Hide() end
    for i = 1, shownBlocks do
        blocks[i]:Hide()
        blocks[i].quest = nil
    end
    shownZones, shownBlocks = 0, 0

    if not zoneArt then ReadZoneArt() end
    TrackerFonts()
    local groups = Collect()
    if #groups == 0 or M.db.collapsed or HiddenByAddon() or (ns.DungeonListUp and ns.DungeonListUp()) then
        tracker:Hide()
        UpdateTimerTicker()
        PlaceItems()
        return
    end
    tracker:Show()

    local width, maxHeight = tracker:GetWidth(), MaxHeight()
    local y = 0
    local full = false
    for gi, group in ipairs(groups) do
        local groupTop = y
        if gi > 1 then y = y + ZONE_GAP end
        if y + zoneArt.height > maxHeight then break end
        shownZones = shownZones + 1
        local row = ZoneRow(shownZones)
        local folded = M.db.foldedZones[group.name]
        row.zone = group.name
        row.text:SetText(folded and ("%s (%d)"):format(group.name, #group.quests) or group.name)
        local headerWidth = row.text:GetStringWidth()
        row:SetHitRectInsets(math.max(0, width - headerWidth), 0, 0, 0)
        if row.bar then
            -- From the screen edge (under the fold button too) to just left of the name.
            local edge = math.max(0, (UIParent:GetRight() or 0) - (tracker:GetRight() or 0))
            local solid = math.min(width, headerWidth + ZONE_BAR_PAD) + edge
            row.bar:ClearAllPoints()
            row.bar:SetPoint("RIGHT", row, "RIGHT", edge, zoneArt.offset)
            BarPiece(row.bar, ZONE_BAR_SKIP, solid)
            BarPiece(row.fade, ZONE_BAR_SKIP + solid, math.min(ZONE_BAR_FADE, math.max(0, width + edge - solid)))
            row.fade:SetShown(solid < width + edge)
        end
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", tracker, "TOPLEFT", 0, -y)
        row:SetPoint("TOPRIGHT", tracker, "TOPRIGHT", 0, -y)
        row:Show()
        y = y + zoneArt.height + zoneArt.below + ZONE_SPACING
        if not folded then
            local placed = 0
            for _, q in ipairs(group.quests) do
                local block = Block(shownBlocks + 1)
                local height = FillBlock(block, q, width)
                if y + height > maxHeight then
                    block:Hide()
                    block.quest = nil
                    full = true
                    break
                end
                shownBlocks = shownBlocks + 1
                placed = placed + 1
                block:ClearAllPoints()
                block:SetPoint("TOPLEFT", tracker, "TOPLEFT", 0, -y)
                block:Show()
                y = y + height + QUEST_GAP
            end
            if placed == 0 then -- no room for its first quest: no header without quests
                row:Hide()
                shownZones = shownZones - 1
                y = groupTop
            end
        end
        if full then break end
    end
    tracker:SetHeight(y)
    UpdateTimerTicker()
    PlaceItems()
end

function M:Refresh()
    if pending then return end
    pending = true
    C_Timer.After(0, function() ns.safecall(Render) end)
end

---------------------------------------------------------------------------
-- Blizzard's tracker: faded and click-through (shown again in Edit Mode)
---------------------------------------------------------------------------
local function MouseOff(frame)
    if type(frame) ~= "table" or not frame.EnableMouse or frame:IsForbidden() then return end
    if InCombatLockdown() and frame:IsProtected() then return end
    if frame:IsMouseEnabled() then frame:EnableMouse(false) end
end

local function MuteBlock(block)
    MouseOff(block)
    MouseOff(block.HeaderButton)
    MouseOff(block.ItemButton)
    MouseOff(block.poiButton)
    if type(block.usedLines) == "table" then
        for _, line in pairs(block.usedLines) do MouseOff(line) end
    end
    if type(block.addedRegions) == "table" then
        for region in pairs(block.addedRegions) do
            if type(region) == "table" then
                MouseOff(region)
                MouseOff(region.Bar)
            end
        end
    end
end

-- The scenario and widget sections share Blizzard's tooltip widget pool and
-- are never touched.
local function MuteModule(module)
    if type(module) ~= "table" or hookedModules[module] then return end
    if module == _G.ScenarioObjectiveTracker or module == _G.UIWidgetObjectiveTracker then return end
    hookedModules[module] = true
    if module.Header then MouseOff(module.Header.MinimizeButton) end
    if module.AddBlock then
        hooksecurefunc(module, "AddBlock", function(_, block)
            if block then MuteBlock(block) end
        end)
    end
    if type(module.usedBlocks) == "table" then
        for _, byTemplate in pairs(module.usedBlocks) do
            if type(byTemplate) == "table" then
                for _, block in pairs(byTemplate) do
                    if type(block) == "table" then MuteBlock(block) end
                end
            end
        end
    end
end

local function MuteBlizzard()
    local otf = ObjectiveTrackerFrame
    otf:SetAlpha(0)
    -- Edit Mode and the managed frame container set it back.
    hooksecurefunc(otf, "SetAlpha", function(self, alpha)
        if not editing and alpha ~= 0 then self:SetAlpha(0) end
    end)
    local master = otf.HeaderMenu or otf.Header
    if master then
        MouseOff(master.MinimizeButton)
        MouseOff(master.FilterButton)
    end
    for _, name in ipairs(MODULES) do MuteModule(_G[name]) end
    if type(otf.modules) == "table" then
        for _, module in ipairs(otf.modules) do MuteModule(module) end
    end
    if otf.AddModule then
        hooksecurefunc(otf, "AddModule", function(_, module)
            C_Timer.After(0, function() MuteModule(module) end)
        end)
    end
end

local function SetEditing(on)
    editing = on
    ObjectiveTrackerFrame:SetAlpha(on and 1 or 0)
    if on then
        tracker:Hide()
        PlaceItems()
    else
        M:Refresh()
    end
end

---------------------------------------------------------------------------
-- Building
---------------------------------------------------------------------------
-- The quest button: hides / shows the tracker. In the square minimap's hover
-- row (after the calendar) when that module is on; otherwise under Blizzard's
-- calendar button, shown while the mouse is over the minimap.
-- Polestar's guide, where the Polestar Skin module has it to offer (Modules/PolestarSkin.lua): shown (true /
-- false), or nil when it isn't there, and the button is the tracker's alone.
local function Guide()
    if ns.GuideShown then return ns.GuideShown() end
end

-- The guide's step: while the guide stands in for the tracker the waypoint in the world follows it, on every
-- step. Where Polestar's target (Polestar.Nav.API.Target, its public navigation API) is a quest that is in the
-- log, that quest has the focus: the game's own marker for it (on the route's last leg: before, a boat or a flight
-- ahead, the pin at the leg's end, as for any target). Else (a quest to take, things to buy, a place to
-- go) a pin of ours where the arrow leads: the end of the leg it is on while a route is followed (the flight
-- master, the dock), the target itself on the last leg. Polestar tells us when its target or route changes
-- (Follow; `pin`: its own "Blizzard waypoint" setting steps aside while we do this). Without Polestar's
-- navigation, the quest the guide's layout tells (ns.GuideQuest, Modules/PolestarSkin.lua) has the focus.
-- Moved from another quest, from nothing and from our own pin, never from a pin you set (one seen being set while
-- KuroKit runs that isn't ours, kept in db.playerPin; a pin of unknown origin, left from before, counts as the
-- guide's); and once for each
-- step: a quest is focused once for each quest the guide comes to, a pin placed once for each target, so a
-- quest you focus by hand, or a pin you take away, stays so until the guide's target moves on. Out of combat.
-- While the waypoint shows the way (the guide's quest focused, or our pin followed, and the Graphics module's
-- waypoint in the world drawn), Polestar's arrow steps aside: we follow with `shows`, and Polestar's own
-- setting for it ("Let a following addon show the way", nav.arrowToFollower) is on while the guide stands in,
-- put back as it was after (M.db.arrowLent). Where there is no waypoint (a pin the game won't take, one you
-- took away), the arrow is back.
local guideQuest, guideApplied
local guideWhy -- what the last pass did with the pin, for /kk questtracker waypoint
local guidePin, guideKey, guideDismissed -- our pin { map, x, y }; the target it stands for; a target whose pin went
local guideFollowing, guideShows = false, false
local NAV_OWNER = "KuroKit"
local function GuideMode()
    return M.db.collapsed and Guide() == true
end

local function NavAPI()
    local polestar = rawget(_G, "Polestar")
    local nav = type(polestar) == "table" and type(polestar.Nav) == "table" and polestar.Nav.API
    if type(nav) == "table" and (tonumber(nav.minor) or 0) >= 1 and type(nav.Target) == "function"
        and type(nav.Follow) == "function" then
        return nav
    end
end

local PIN_NEAR = 8 -- yards: the game's pin this close to ours is ours

-- A point of a map in the world: continent, x, y (nil where the game can't place it).
local function InWorld(map, x, y)
    if not (C_Map.GetWorldPosFromMapPos and CreateVector2D and map and x and y) then return nil end
    local ok, cont, pos = pcall(C_Map.GetWorldPosFromMapPos, map, CreateVector2D(x, y))
    if not (ok and cont and pos) then return nil end
    local wx, wy = pos:GetXY()
    return cont, wx, wy
end

-- The game's pin is the one put here: the same map and point, or (the game keeps a pin on another map than the one
-- it was set on now and then: a sub-zone's, a continent's) the same place in the world, within a few yards.
local function OurPin()
    local at, get = guidePin, C_Map.GetUserWaypoint
    if not (at and get) then return false end
    local p = get()
    if not (p and p.uiMapID and p.position) then return false end
    local x, y = p.position.x, p.position.y
    if p.position.GetXY then x, y = p.position:GetXY() end
    if x == nil or y == nil then return false end
    if p.uiMapID == at[1] and math.abs(x - at[2]) < 1e-4 and math.abs(y - at[3]) < 1e-4 then return true end
    local c1, x1, y1 = InWorld(p.uiMapID, x, y)
    local c2, x2, y2 = InWorld(at[1], at[2], at[3])
    return c1 ~= nil and c1 == c2 and (x1 - x2) ^ 2 + (y1 - y2) ^ 2 < PIN_NEAR * PIN_NEAR
end

local function Tracking()
    return C_SuperTrack.IsSuperTrackingUserWaypoint and C_SuperTrack.IsSuperTrackingUserWaypoint() or false
end

local function DropPin()
    if guidePin and OurPin() and C_Map.ClearUserWaypoint then C_Map.ClearUserWaypoint() end
    guidePin = nil
    M.db.guidePin = nil
end

-- The game's pin, if any: map, x, y.
local function GamePin()
    local p = C_Map.GetUserWaypoint and C_Map.GetUserWaypoint()
    if not (p and p.uiMapID and p.position) then return nil end
    local x, y = p.position.x, p.position.y
    if p.position.GetXY then x, y = p.position:GetXY() end
    if x == nil or y == nil then return nil end
    return p.uiMapID, x, y
end

-- Two points of maps at the same place in the world (within PIN_NEAR yards).
local function SamePlace(m1, x1, y1, m2, x2, y2)
    if m1 == m2 and math.abs(x1 - x2) < 1e-4 and math.abs(y1 - y2) < 1e-4 then return true end
    local c1, wx1, wy1 = InWorld(m1, x1, y1)
    local c2, wx2, wy2 = InWorld(m2, x2, y2)
    return c1 ~= nil and c1 == c2 and (wx1 - wx2) ^ 2 + (wy1 - wy2) ^ 2 < PIN_NEAR * PIN_NEAR
end

-- The game's pin is one the player set (seen being set while KuroKit ran, not by us).
local function PlayerPin()
    local mine, map, x, y = M.db.playerPin, GamePin()
    if not (type(mine) == "table" and map) then return false end
    return SamePlace(map, x, y, mine[1], mine[2], mine[3])
end

-- A pin set or cleared: one that isn't ours is the player's (or another addon's) and is left alone after.
local function PinChanged()
    local map, x, y = GamePin()
    if not map then
        M.db.playerPin = nil
    elseif not OurPin() then
        M.db.playerPin = { map, x, y }
    end
end
local pinWatched

-- What has the focus now is the guide's to move: a quest (the guide moves on from it), nothing, our own pin, or
-- a pin of unknown origin; not a pin the player set.
local function OursToMove()
    if (C_SuperTrack.GetSuperTrackedQuestID() or 0) ~= 0 then return true end
    if not C_SuperTrack.IsSuperTrackingAnything() then return true end
    return Tracking() and (OurPin() or not PlayerPin())
end

-- Polestar's own setting that lets a following addon show the way: on while the guide stands in, else put back.
local function LendArrow(on)
    local polestar = rawget(_G, "Polestar")
    if not (type(polestar) == "table" and type(polestar.Get) == "function" and type(polestar.Set) == "function") then
        return
    end
    if on and not M.db.arrowLent then
        local ok, was = pcall(polestar.Get, "nav.arrowToFollower")
        if ok and not was then
            M.db.arrowLent = true
            pcall(polestar.Set, "nav.arrowToFollower", true)
        end
    elseif not on and M.db.arrowLent then
        M.db.arrowLent = nil
        pcall(polestar.Set, "nav.arrowToFollower", false)
    end
end

-- Following Polestar's target; `shows`: the waypoint shows the way now, so the arrow steps aside.
local GuidePoint
local function Follow(on, shows)
    local nav = NavAPI()
    shows = on and shows and true or false
    if not nav or (on == guideFollowing and shows == guideShows) then return end
    guideFollowing, guideShows = on, shows
    if on then
        nav.Follow(NAV_OWNER, function() ns:OutOfCombat(GuidePoint) end, { pin = true, shows = shows })
    elseif nav.Unfollow then
        nav.Unfollow(NAV_OWNER)
    end
end

-- Whether the waypoint shows the guide's way now: the guide's quest has the focus, or our pin is followed.
local function Showing()
    if ns.WaypointShown and not ns.WaypointShown() then return false end
    local focused = C_SuperTrack.GetSuperTrackedQuestID() or 0
    if focused ~= 0 then return focused == guideApplied end
    return guidePin ~= nil and Tracking() and OurPin()
end

local function Point()
    if not (C_SuperTrack and C_SuperTrack.SetSuperTrackedQuestID and C_SuperTrack.IsSuperTrackingAnything) then
        return
    end
    -- (pins set from now on: the player's, unless ours)
    if not pinWatched then
        pinWatched = true
        ns:On("USER_WAYPOINT_UPDATED", function() PinChanged() end)
    end
    -- (after a /reload: our pin from before, as kept)
    if not guidePin and type(M.db.guidePin) == "table" and #M.db.guidePin == 3 then guidePin = M.db.guidePin end
    if not GuideMode() then
        guideWhy = "the guide isn't in the tracker's place: no pin"
        Follow(false)
        DropPin()
        LendArrow(false)
        return
    end
    Follow(true, guideShows)
    LendArrow(true)
    local nav = NavAPI()
    local ok, t = pcall(function() return nav and nav.Target() end)
    t = ok and type(t) == "table" and t or nil
    -- (Polestar has no target now: our pin for the one before goes, so the waypoint never stays on an old step)
    if nav and not t then
        guideWhy = "Polestar has no target: no pin"
        DropPin()
        guideKey = nil
        return
    end
    local quest = t and t.quest or (not nav and guideQuest) or nil
    -- (a route with legs still ahead, a boat or a flight: the pin at the leg's end first, even for a quest in the
    -- log, whose own marker would point straight across the sea; the quest once on the last leg)
    local leg = t and type(t.next) == "table" and type(t.next.map) == "number"
    if quest and not leg and C_QuestLog.GetLogIndexForQuestID(quest) then
        guideWhy = "the target's quest " .. quest .. " has the focus"
        if quest == guideApplied then return end
        local focused = C_SuperTrack.GetSuperTrackedQuestID() or 0
        if focused ~= quest and not OursToMove() then
            guideWhy = "left alone: something of the player's has the focus"
            return
        end
        guideApplied = quest
        if focused ~= quest then pcall(C_SuperTrack.SetSuperTrackedQuestID, quest) end
        DropPin()
        return
    end
    if not (t and type(t.map) == "number" and C_Map.SetUserWaypoint and UiMapPoint
        and UiMapPoint.CreateFromCoordinates and C_SuperTrack.SetSuperTrackedUserWaypoint) then
        guideWhy = "the target has no map: left as it is"
        return
    end
    local key = ("%d:%.4f:%.4f"):format(t.map, t.x or 0, t.y or 0)
    -- (our pin taken away, or no longer followed: that target's pin stays away)
    if guidePin and not (OurPin() and Tracking()) then
        guidePin = nil
        M.db.guidePin = nil
        guideDismissed = guideKey
    end
    if key == guideDismissed then
        guideWhy = "left alone: the pin for this target was taken away or unfollowed"
        return
    end
    if not OursToMove() then
        guideWhy = "left alone: a pin of the player's is followed (player's pin kept: "
            .. tostring(M.db.playerPin ~= nil) .. ")"
        return
    end
    local at = type(t.next) == "table" and type(t.next.map) == "number" and t.next or t
    guideKey = key
    guideWhy = (at == t and "on the target" or "on the end of the leg") .. (", looked at %s"):format(date("%H:%M:%S"))
    if guidePin and guidePin[1] == at.map and math.abs(guidePin[2] - at.x) < 1e-4
        and math.abs(guidePin[3] - at.y) < 1e-4 then
        return
    end
    if C_Map.CanSetUserWaypointOnMap and not C_Map.CanSetUserWaypointOnMap(at.map) then
        guideWhy = "the game takes no pin on map " .. at.map
        return
    end
    -- (known as ours before the game is told, so the pin's event doesn't take it for the player's; kept: the game
    -- keeps the pin over a /reload or a new log-in, and it must still be known as ours then)
    M.db.playerPin = nil
    guidePin, guideApplied = { at.map, at.x, at.y }, nil
    M.db.guidePin = { at.map, at.x, at.y }
    C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(at.map, at.x, at.y))
    pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true)
end

function GuidePoint()
    Point()
    if GuideMode() and C_SuperTrack and C_SuperTrack.GetSuperTrackedQuestID then Follow(true, Showing()) end
end

-- (a pass of the guide without a quest, a goal to walk somewhere, leaves the last one standing)
function ns.GuideQuest(id)
    if type(id) ~= "number" or id <= 0 then return end
    if id ~= guideQuest then guideApplied = nil end
    guideQuest = id
    ns:OutOfCombat(GuidePoint)
end

local function ListUp() return ns.DungeonListUp and ns.DungeonListUp() or false end

local function UpdateQuestButton()
    local list = ListUp()
    questButton.icon:SetAtlas((M.db.collapsed and not list) and "questlog-tab-icon-quest-inactive"
        or "questlog-tab-icon-quest")
    -- (the guide in the tracker's place: the dimmed glyph, in gold)
    local guide = M.db.collapsed and not list and Guide()
    questButton.icon:SetVertexColor(1, guide and 0.82 or 1, guide and 0 or 1)
end

-- For the module that puts the guide in the tracker's place: the tracker out of the way, or back.
function ns.SetTrackerHidden(hidden)
    M.db.collapsed = hidden and true or false
    if questButton then UpdateQuestButton() end
    M:Refresh()
end

local function QuestButtonTooltip(button)
    GameTooltip:SetOwner(button, "ANCHOR_LEFT")
    GameTooltip:SetText(Text("TRACKER_HEADER_QUESTS", "Quests"), 1, 1, 1)
    local guide = Guide()
    local line
    local here = ns.DungeonListHere and ns.DungeonListHere()
    if here and ListUp() then
        line = "The dungeon's bosses. Click: the quest tracker"
    elseif here and M.db.collapsed and not guide then
        line = "Neither. Click: the dungeon's bosses"
    elseif here and guide == nil then
        line = "Quest tracker. Click: neither"
    elseif guide == nil then
        line = M.db.collapsed and "Click: show the quest tracker" or "Click: hide the quest tracker"
    elseif not M.db.collapsed then
        line = "Quest tracker. Click: Polestar's guide instead"
    elseif guide then
        line = "Polestar's guide. Click: neither"
    else
        line = "Neither. Click: the quest tracker"
    end
    GameTooltip:AddLine(line, 0.8, 0.8, 0.8)
    if HiddenByAddon() then
        GameTooltip:AddLine("Another addon hides the game's quest tracker (e.g. Polestar's \"Hide the game's quest tracker\"), "
            .. "so this one stays hidden too.", 1, 0.5, 0.25, true)
    end
    GameTooltip:Show()
end

local function BuildQuestButton()
    local width = GameTimeFrame and PlainNumber(GameTimeFrame:GetWidth())
    local height = GameTimeFrame and PlainNumber(GameTimeFrame:GetHeight())
    if not (width and height and width > 0 and height > 0) then width, height = DEFAULT_BUTTON_SIZE, DEFAULT_BUTTON_SIZE end
    local button = CreateFrame("Button", "KuroKitQuestButton", Minimap)
    button:SetSize(width, height)
    ns.AddButtonPlate(button) -- the calendar button's plate, so the two match
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetPoint("TOPLEFT", BUTTON_INSET, -BUTTON_INSET)
    button.icon:SetPoint("BOTTOMRIGHT", -BUTTON_INSET, BUTTON_INSET)
    local glow = button:CreateTexture(nil, "HIGHLIGHT")
    glow:SetAllPoints(button.icon)
    glow:SetAtlas("questlog-tab-icon-quest")
    glow:SetBlendMode("ADD")
    glow:SetAlpha(0.4)
    button:SetScript("OnClick", function(self)
        -- Round three with Polestar's guide there: the tracker, the guide, neither. Inside a dungeon round four,
        -- the Dungeon Card's boss list first (Modules/DungeonList.lua): the list, the tracker, the guide, neither.
        local guide = Guide()
        local here = ns.DungeonListHere and ns.DungeonListHere()
        if here and ListUp() then
            ns.DungeonListSet(false)
            M.db.collapsed = false
            if guide ~= nil then ns.SetGuideShown(false) end
        elseif guide == nil then
            if here and M.db.collapsed then ns.DungeonListSet(true) else M.db.collapsed = not M.db.collapsed end
        elseif not M.db.collapsed then
            M.db.collapsed = true
            ns.SetGuideShown(true)
            guideApplied = nil
        elseif guide then
            ns.SetGuideShown(false)
        elseif here then
            ns.DungeonListSet(true)
        else
            M.db.collapsed = false
        end
        ns:OutOfCombat(GuidePoint)
        UpdateQuestButton()
        QuestButtonTooltip(self)
        M:Refresh()
    end)
    button:SetScript("OnEnter", QuestButtonTooltip)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    questButton = button
    UpdateQuestButton()

    local minimap = ns:GetModule("Minimap")
    if ns:IsModuleEnabled("Minimap") and minimap and minimap.AddHoverIcon and minimap.AddHoverIcon(button) then return end

    -- Blizzard's round minimap: under the addon menu button (itself under the
    -- calendar), or under the calendar without one.
    local above = (AddonCompartmentFrame and AddonCompartmentFrame:IsShown() and AddonCompartmentFrame) or GameTimeFrame
    if above then
        button:SetPoint("TOP", above, "BOTTOM", 0, -BUTTON_GAP)
    else
        button:SetPoint("TOPRIGHT", Minimap, "TOPRIGHT")
    end
    button:SetFrameLevel(Minimap:GetFrameLevel() + 10)
    button:SetAlpha(0)
    local function HideUnlessHovered()
        if not (Minimap:IsMouseOver() or button:IsMouseOver()) then button:SetAlpha(0) end
    end
    Minimap:HookScript("OnEnter", function() button:SetAlpha(1) end)
    Minimap:HookScript("OnLeave", HideUnlessHovered)
    button:HookScript("OnEnter", function() button:SetAlpha(1) end)
    button:HookScript("OnLeave", HideUnlessHovered)
end

local function Build()
    local otf = ObjectiveTrackerFrame
    fonts.header = FontObject("ObjectiveTrackerHeaderFont", "GameFontNormalMed2", "GameFontNormal")
    TrackerFonts()

    tracker = CreateFrame("Frame", "KuroKitQuestTracker", UIParent)
    tracker:SetPoint("TOPLEFT", otf, "TOPLEFT")
    tracker:SetPoint("TOPRIGHT", otf, "TOPRIGHT")
    tracker:SetHeight(1)
    tracker:SetFrameStrata("LOW")

    itemLayer = CreateFrame("Frame", nil, UIParent)
    itemLayer:SetAllPoints()
    itemLayer:SetFrameStrata("MEDIUM")
end

---------------------------------------------------------------------------
-- Focus by itself (the waypoint in the world)
---------------------------------------------------------------------------
-- The game draws retail's waypoint in the world for the focused quest: a marker where to go, with the
-- distance (Blizzard_QuestNavigation; the game's own setting "In Game Navigation", on unless switched off).
-- In retail a quest gets the focus by itself. The code that does that (Blizzard_QuestSuperTracking) isn't
-- loaded on this client, so nothing was focused unless picked by hand. Its rules, here: a quest you accept
-- or start tracking takes the focus when nothing has it (no other quest, no map pin, no waypoint of your
-- own or of another addon); a quest that is turned in, abandoned or untracked gives it up. Written out of
-- combat only. Where retail's own code is loaded, this stays out of it.
-- One thing more than retail does: with nothing focused when you log in, and when the focused quest is
-- handed in, abandoned or untracked, the tracked quest nearest by (as the game measures it) takes the
-- focus, so that there is a waypoint without a click. Not after "Stop Focusing": that stays off until a
-- quest is accepted, tracked or focused by hand. (While Polestar's guide stands in for the tracker, the
-- guide's step has it: see "The guide's step" above.)
local function TakeFocus(id)
    if type(id) ~= "number" or id <= 0 then return end
    ns:OutOfCombat(function()
        -- (the guide standing in: what has the focus is the guide's step's)
        if GuideMode() then return GuidePoint() end
        if C_SuperTrack.IsSuperTrackingAnything() or not C_QuestLog.GetLogIndexForQuestID(id) then return end
        if C_QuestLog.IsQuestTask and C_QuestLog.IsQuestTask(id) then return end
        pcall(C_SuperTrack.SetSuperTrackedQuestID, id)
    end)
end

-- The tracked quest nearest by, as the game measures it (none: nothing tracked that it has a place for).
local function NearestTracked(but)
    local best, least
    for i = 1, C_QuestLog.GetNumQuestWatches() or 0 do
        local id = C_QuestLog.GetQuestIDForQuestWatchIndex(i)
        if type(id) == "number" and id ~= but and not (C_QuestLog.IsQuestTask and C_QuestLog.IsQuestTask(id)) then
            local ok, far = pcall(C_QuestLog.GetDistanceSqToQuest, id)
            far = ok and tonumber(far)
            if far and far > 0 and (not least or far < least) then best, least = id, far end
        end
    end
    return best
end

-- `but`: a quest on its way out of the log, which may still be listed.
local function PickFocus(but)
    ns:OutOfCombat(function()
        -- (the guide standing in: what has the focus is the guide's step's)
        if GuideMode() then return GuidePoint() end
        if C_SuperTrack.IsSuperTrackingAnything() then return end
        local id = NearestTracked(but)
        if id then pcall(C_SuperTrack.SetSuperTrackedQuestID, id) end
    end)
end

local function DropFocus(id)
    if type(id) ~= "number" or id <= 0 then return end
    ns:OutOfCombat(function()
        if C_SuperTrack.GetSuperTrackedQuestID() ~= id then return end
        pcall(C_SuperTrack.SetSuperTrackedQuestID, 0)
        C_Timer.After(1, function() PickFocus(id) end)
    end)
end

-- The guide's waypoint: a first pass at login (Polestar tells a follower of changes only once it follows, and it
-- is followed from that pass on), then every few seconds while the guide stands in, should a change of Polestar's
-- target not have been told: nothing moves when nothing changed. Also where the game picks the focus itself.
local function WatchGuide()
    if not (C_SuperTrack and C_SuperTrack.SetSuperTrackedQuestID and C_SuperTrack.IsSuperTrackingAnything
        and C_SuperTrack.GetSuperTrackedQuestID) then
        return
    end
    C_Timer.After(4, function() ns:OutOfCombat(GuidePoint) end)
    C_Timer.NewTicker(3, function()
        if GuideMode() and not InCombatLockdown() then ns.safecall(GuidePoint) end
    end)
end

local function WatchFocus()
    if _G.QuestSuperTracking_Initialize then return end
    if not (C_SuperTrack and C_SuperTrack.SetSuperTrackedQuestID and C_SuperTrack.IsSuperTrackingAnything
        and C_SuperTrack.GetSuperTrackedQuestID) then
        return
    end
    ns:On("QUEST_ACCEPTED", function(_, id) TakeFocus(id) end)
    ns:On("QUEST_WATCH_LIST_CHANGED", function(_, id, added)
        if added == true then TakeFocus(id) elseif added == false then DropFocus(id) end
    end)
    ns:On("QUEST_TURNED_IN", function(_, id) DropFocus(id) end)
    ns:On("QUEST_REMOVED", function(_, id) DropFocus(id) end)
    -- (at login, once the quest log has been read)
    C_Timer.After(4, function() PickFocus() end)
end

-- /kk questtracker waypoint: what the game's waypoint in the world has to go on, link by link.
local function Told(call, ...)
    if type(call) ~= "function" then return "(no such function)" end
    local got = { pcall(call, ...) }
    if not got[1] then return "error: " .. tostring(got[2]) end
    local said = {}
    for i = 2, math.max(2, #got) do said[#said + 1] = tostring(got[i]) end
    return table.concat(said, ", ")
end

-- What the guide's waypoint sees: Polestar's target and the leg's end, our pin and the game's, what is followed.
local function GuideReport()
    local nav = NavAPI()
    ns:Print(("Guide waypoint: guide in the tracker's place %s; Polestar's navigation %s"):format(
        tostring(GuideMode()), nav and "there" or "missing"))
    local ok, t = pcall(function() return nav and nav.Target() end)
    t = ok and type(t) == "table" and t or nil
    local function Spot(s)
        return s and ("map %s at %.4f, %.4f%s"):format(tostring(s.map), s.x or 0, s.y or 0,
            s.title and (" (" .. tostring(s.title) .. ")") or "") or "none"
    end
    ns:Print("  Polestar's target: " .. Spot(t) .. (t and t.quest and (", quest " .. t.quest) or ""))
    ns:Print("  the end of the leg the arrow is on: " .. Spot(t and t.next))
    ns:Print(("  our pin: %s; the game's: %s"):format(
        guidePin and ("map %d at %.4f, %.4f"):format(guidePin[1], guidePin[2], guidePin[3]) or "none",
        (function()
            local p = C_Map.GetUserWaypoint and C_Map.GetUserWaypoint()
            if not (p and p.position) then return "none" end
            local x, y = p.position.x, p.position.y
            if p.position.GetXY then x, y = p.position:GetXY() end
            return ("map %s at %.4f, %.4f"):format(tostring(p.uiMapID), x or 0, y or 0)
        end)()))
    ns:Print(("  ours %s; followed %s; focused quest %s; showing the way %s; this target's pin taken away %s"):format(
        tostring(OurPin()), tostring(Tracking()), tostring(C_SuperTrack.GetSuperTrackedQuestID() or 0),
        tostring(Showing()), tostring(guideKey ~= nil and guideKey == guideDismissed)))
    ns:Print("  the last pass: " .. tostring(guideWhy or "none yet"))
end

local function WaypointReport()
    local track, nav = C_SuperTrack or {}, C_Navigation or {}
    ns:Print("Waypoint in the world:")
    ns:Print(("  the game's switch (showInGameNavigation): %s"):format(tostring(GetCVar("showInGameNavigation"))))
    local id = tonumber(Told(track.GetSuperTrackedQuestID)) or 0
    ns:Print(("  focused quest: %s; following anything: %s (kind %s)"):format(
        id > 0 and (id .. " " .. tostring(C_QuestLog.GetTitleForQuestID(id))) or "none",
        Told(track.IsSuperTrackingAnything), Told(track.GetHighestPrioritySuperTrackingType)))
    if id > 0 then
        ns:Print(("  its place: next waypoint (map, x, y) %s; on this map, with a spot %s; distance squared %s"):format(
            Told(C_QuestLog.GetNextWaypoint, id), Told(C_QuestLog.IsOnMap, id),
            Told(C_QuestLog.GetDistanceSqToQuest, id)))
    end
    local frame = _G.SuperTrackedFrame
    ns:Print(("  the game's marker: has a place on screen %s; state %s (0 none, 1 behind something, 2 in range, "
        .. "3 off); distance %s; its anchor %s"):format(Told(nav.HasValidScreenPosition), Told(nav.GetTargetState),
        Told(nav.GetDistance), Told(nav.GetFrame) ~= "nil" and "there" or "missing"))
    ns:Print(("  Blizzard's marker frame: %s"):format(type(frame) ~= "table" and "MISSING"
        or ("shown %s, alpha %.2f"):format(tostring(frame:IsShown()), frame:GetAlpha() or 0)))
    local nearest = NearestTracked()
    local named = nearest and (nearest .. " " .. tostring(C_QuestLog.GetTitleForQuestID(nearest))) or "none"
    ns:Print(("  tracked quests: %s; the nearest the game has a place for: %s"):format(
        Told(C_QuestLog.GetNumQuestWatches), named))
end

local function Start()
    if tracker or not ObjectiveTrackerFrame then return end
    Build()
    ns.safecall(BuildQuestButton) -- a failing minimap button mustn't stop the tracker
    ns.safecall(SetupSpoken)
    MuteBlizzard()
    if EditModeManagerFrame then
        EditModeManagerFrame:HookScript("OnShow", function() SetEditing(true) end)
        EditModeManagerFrame:HookScript("OnHide", function() SetEditing(false) end)
    end
    -- The managed container or Edit Mode moved Blizzard's tracker (and so this one).
    hooksecurefunc(ObjectiveTrackerFrame, "SetPoint", function() M:Refresh() end)
    -- Shown / hidden by another addon's setting (or by Blizzard when empty).
    ObjectiveTrackerFrame:HookScript("OnShow", function() M:Refresh() end)
    ObjectiveTrackerFrame:HookScript("OnHide", function() M:Refresh() end)
    local refresh = function() M:Refresh() end
    for _, event in ipairs({
        "QUEST_LOG_UPDATE", "QUEST_WATCH_LIST_CHANGED", "QUEST_ACCEPTED", "QUEST_REMOVED", "ZONE_CHANGED",
        "ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD", "EDIT_MODE_LAYOUTS_UPDATED", "UI_SCALE_CHANGED",
        "DISPLAY_SIZE_CHANGED", "SUPER_TRACKING_CHANGED",
    }) do
        ns:On(event, refresh)
    end
    ns:On("BAG_UPDATE_COOLDOWN", function()
        for _, button in ipairs(itemButtons) do
            if button:IsShown() then UpdateCooldown(button) end
        end
    end)
    ns:On("PLAYER_REGEN_DISABLED", HideOverlay)
    ns.safecall(WatchFocus)
    ns.safecall(WatchGuide)
    M:Refresh()
end

-- /kk questtracker art: size and textures of the minimap hover row's buttons.
local function DumpArt()
    local cluster = MinimapCluster
    local frames = {
        { "addon menu", AddonCompartmentFrame }, { "tracking", cluster and cluster.Tracking },
        { "tracking button", cluster and cluster.Tracking and cluster.Tracking.Button }, { "calendar", GameTimeFrame },
        { "quest", questButton },
    }
    for _, entry in ipairs(frames) do
        local name, frame = entry[1], entry[2]
        if frame then
            local w, h = frame:GetSize()
            ns:Print(("%s: %.1fx%.1f scale %.2f"):format(name, PlainNumber(w) or -1, PlainNumber(h) or -1, frame:GetScale()))
            for _, region in ipairs({ frame:GetRegions() }) do
                if region:IsObjectType("Texture") and region:IsShown() then
                    local tw, th = region:GetSize()
                    ns:Print(("   %s %s %.1fx%.1f"):format(region:GetDrawLayer(), tostring(region:GetAtlas() or region:GetTexture()),
                        PlainNumber(tw) or -1, PlainNumber(th) or -1))
                end
            end
        end
    end
end

function M:OnSlash(args)
    if (args or ""):lower():match("^art") then DumpArt() return end
    if (args or ""):lower():match("^way") then
        ns.safecall(GuideReport)
        ns.safecall(WaypointReport)
        return
    end
    if (args or ""):lower():match("^guide") then ns.safecall(GuideReport) return end
    local otf = ObjectiveTrackerFrame
    ns:Print(("started %s; Blizzard tracker %s (alpha %s, shown %s); ours shown %s"):format(
        tostring(tracker ~= nil), otf and "exists" or "MISSING", otf and tostring(otf:GetAlpha()) or "-",
        otf and tostring(otf:IsShown()) or "-", tracker and tostring(tracker:IsShown()) or "-"))
    if not tracker then return end
    ns:Print(("quest tracker: %d zone(s), %d quest(s) shown, %d item button(s)%s"):format(
        shownZones, shownBlocks, #itemButtons, M.db.collapsed and "; hidden (minimap quest button)" or ""))
    local linked = 0
    for i = 1, shownBlocks do
        if blocks[i].quest and BlizzardHeader(blocks[i].quest.id) then linked = linked + 1 end
    end
    ns:Print(("%d of %d shown quest(s) have a Blizzard block for left-clicks"):format(linked, shownBlocks))
end

function M:OnEnable()
    if ObjectiveTrackerFrame then
        Start()
    else
        ns:On("ADDON_LOADED", function(_, name)
            if name == "Blizzard_ObjectiveTracker" then Start() end
        end)
    end
end
