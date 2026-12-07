-- Dungeon list (part of the Dungeon Card): inside a dungeon, its bosses stand in the quest tracker's place, in
-- the tracker's look, right-aligned at its Edit Mode spot:
--                                   Zul'Farrak
--                                 [tick] 1. Antu'sul
--                            3. Sandfury Executioner
--        Drops the key to the cage: kill him first, then ...
--                                    Tank: ...
--                                      4. Gahz'rilla
--   * click the dungeon's name to fold the list to it (with the count killed: "Zul'Farrak (2/5)")
--   * click a boss for its notes (Data/DungeonTactics.lua: a few lines, then the tank's, the healer's and the
--     damage dealers', yours first); click again to fold them
--   * a fight with a boss unfolds the list and that boss's notes by themselves, in the tracker's focus colour,
--     and they stay up through the fight (folded again after it, unless you unfolded them by hand)
--   * a boss killed is ticked off and greyed; a new run of the dungeon (reset, another copy) starts over
--   * the quest button on the minimap (in its hover row) goes round four: the list, the quest tracker,
--     Polestar's guide (where there is one), neither; Polestar's guide steps aside while the list is up, and
--     comes back on leaving the dungeon if it was up on going in
--
-- How: a plain frame of ours, anchored to Blizzard's ObjectiveTrackerFrame as the quest tracker is
-- (Modules/QuestTracker.lua): Edit Mode places and sizes it; it isn't shown while Edit Mode is open. Nothing
-- in it is protected, so it shows, changes and folds in combat. Which boss is fought and which are dead comes
-- from the Dungeon Card (ns.DungeonRun: the game's encounter events, else the boss units and your target; the
-- deaths in the combat log; Modules/DungeonCard.lua).
-- Cost: nothing outside dungeons; inside, a redraw when a fight starts or ends, a boss dies, or you click.
local _, ns = ...

local ZONE_HEIGHT, ZONE_SPACING = 25, 9    -- the tracker's zone header, unless it says otherwise
local BOSS_GAP, LINE_GAP = 6, 2            -- px between bosses, and between a boss's lines
local TICK = "|TInterface\\RaidFrame\\ReadyCheck-Ready:12:12|t "
local DEFAULT_MAX_HEIGHT, MIN_MAX_HEIGHT = 600, 150

local frame, header
local rows, lines = {}, {}                 -- pools: boss rows, note lines
local opened = {}                          -- a boss's name -> true/false, as clicked this run
local runKey                               -- the run `opened` is for (its dungeon and copy)
local seenFight                            -- the fight last drawn (a new one: its boss's notes up, clicked or not)
local editing = false

local function Card() return ns:GetModule("DungeonCard") end
local function Secret(v) return issecretvalue and issecretvalue(v) end

local function Font(kind)
    local font = ns.TrackerFont and ns.TrackerFont(kind)
    return font or (kind == "zone" and GameFontNormal or GameFontHighlightSmall)
end

local function Color(key, r, g, b)
    if ns.TrackerColor then return ns.TrackerColor(key) end
    return r, g, b
end

---------------------------------------------------------------------------
-- When it is up
---------------------------------------------------------------------------
-- Up: inside a dungeon Polestar has bosses for, the Dungeon Card on, not swapped away with the quest button,
-- Edit Mode closed.
local function Up(run)
    run = run or ns.DungeonRun and ns.DungeonRun()
    return run ~= nil and #run.bosses > 0 and not run.state.aside and not editing and ObjectiveTrackerFrame ~= nil
end

-- For Modules/QuestTracker.lua: whether the list has the tracker's place now.
function ns.DungeonListUp() return Up() end

-- For the quest button on the minimap, which goes round four inside a dungeon (Modules/QuestTracker.lua): the
-- list, the quest tracker, Polestar's guide, neither. Here: whether there is a list to go round to (inside, or the
-- demo), and the list up or swapped away. Swapped away the list leaves the guide as the button sets it (the guide it
-- put aside isn't brought back then).
function ns.DungeonListHere()
    local run = ns.DungeonRun and ns.DungeonRun()
    return run ~= nil and #run.bosses > 0
end

function ns.DungeonListSet(up)
    local run = ns.DungeonRun and ns.DungeonRun()
    if not (run and #run.bosses > 0) then return end
    run.state.aside = not up or nil
    if not up then Card().db.guideAside = nil end
    if ns.DungeonRunChanged then ns.DungeonRunChanged() end
end

-- Polestar's guide window stands at the same place: aside while the list is up, back after (if it was up).
local function Guide(up)
    local db = Card().db
    if up and not db.guideAside and ns.GuideShown and ns.GuideShown() then
        db.guideAside = true
        ns:OutOfCombat(function() ns.SetGuideShown(false) end)
    elseif not up and db.guideAside then
        db.guideAside = nil
        if ns.SetGuideShown then ns:OutOfCombat(function() ns.SetGuideShown(true) end) end
    end
end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------
local function Row(i)
    local row = rows[i]
    if row then return row end
    row = CreateFrame("Button", nil, frame)
    row.text = row:CreateFontString(nil, "ARTWORK")
    row.text:SetPoint("TOPRIGHT")
    row.text:SetJustifyH("RIGHT")
    row.text:SetWordWrap(true)
    row:SetScript("OnEnter", function(self) self.text:SetTextColor(Color(self.state .. "Highlight", 1, 1, 1)) end)
    row:SetScript("OnLeave", function(self) self.text:SetTextColor(Color(self.state, 0.75, 0.61, 0)) end)
    row:SetScript("OnClick", function(self)
        if not self.notes then return end
        opened[self.boss] = not self.open
        ns.safecall(ns.DungeonRunChanged)
    end)
    rows[i] = row
    return row
end

local function Line(i)
    local line = lines[i]
    if line then return line end
    line = frame:CreateFontString(nil, "ARTWORK")
    line:SetJustifyH("RIGHT")
    line:SetWordWrap(true)
    lines[i] = line
    return line
end

local function MaxHeight()
    local height = ObjectiveTrackerFrame:GetHeight()
    if type(height) ~= "number" or Secret(height) or height < MIN_MAX_HEIGHT then return DEFAULT_MAX_HEIGHT end
    return height
end

local function Draw()
    local run = ns.DungeonRun and ns.DungeonRun()
    local up = Up(run)
    Guide(up)
    if ns.TrackerRefresh then ns.TrackerRefresh() end
    if not up then
        if frame then frame:Hide() end
        return
    end
    local db = Card().db
    -- (a new run, or another dungeon: the bosses' notes folded as at the start)
    local key = run.key .. "~" .. tostring(run.state)   -- (a new run, or the demo: a table of its own)
    if key ~= runKey then opened, runKey = {}, key end

    local width, most = frame:GetWidth(), MaxHeight()
    local fought = run.fight and run.fight.name
    -- (a fight just started: its boss's notes up, even where they were folded or unfolded by hand before)
    if run.fight ~= seenFight then
        seenFight = run.fight
        if fought then opened[fought] = nil end
    end
    local total, dead = 0, 0
    for _, boss in ipairs(run.bosses) do
        if not boss.role then
            total = total + 1
            if run.dead(boss) then dead = dead + 1 end
        end
    end
    -- (a fight: the list unfolded, for the notes)
    if run.fight and db.listFolded then db.listFolded = nil end

    -- The header: the dungeon's name on the tracker's zone bar; a click folds the list.
    header.text:SetFontObject(Font("zone"))
    header.text:SetText(db.listFolded and ("%s (%d/%d)"):format(run.name, dead, total) or run.name)
    local nameWidth = math.min(header.text:GetStringWidth(), width)
    header:SetHitRectInsets(math.max(0, width - nameWidth), 0, 0, 0)
    local spacing = ns.TrackerZoneSpacing and ns.TrackerZoneSpacing() or (ZONE_HEIGHT + ZONE_SPACING)
    header:SetHeight(ns.TrackerZoneHeight and ns.TrackerZoneHeight() or ZONE_HEIGHT)
    if ns.TrackerZoneBar then
        local edge = math.max(0, (UIParent:GetRight() or 0) - (frame:GetRight() or 0))
        header.bar = ns.TrackerZoneBar(header, nameWidth + edge, width + edge, edge)
    end
    local y = spacing

    local used, usedLines = 0, 0
    if not db.listFolded then
        local mine = UnitGroupRolesAssigned and UnitGroupRolesAssigned("player")
        local font = Font("line")
        for number, boss in ipairs(run.bosses) do
            local notes = ns.DungeonNotes(run.key, boss)
            local open = opened[boss.name]
            if open == nil then open = boss.name == fought end
            open = notes and open or false
            -- (no room for the boss: the rest left out, as the tracker leaves out quests)
            if y + 14 > most then break end
            used = used + 1
            local row = Row(used)
            local isDead = run.dead(boss)
            row.boss, row.notes, row.open = boss.name, notes, open
            row.state = (isDead and "Complete") or (boss.name == fought and "Focused") or (boss.role and "Normal")
                or "Header"
            row.text:SetFontObject(font)
            row.text:SetWidth(width)
            row.text:SetText((isDead and TICK or "") .. number .. ". " .. boss.name)
            row.text:SetTextColor(Color(row.state, 0.75, 0.61, 0))
            row:SetWidth(width)
            local height = row.text:GetStringHeight()
            row:SetHeight(height)
            row:SetHitRectInsets(math.max(0, width - math.min(row.text:GetStringWidth(), width)), 0, 0, 0)
            row:ClearAllPoints()
            row:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, -y)
            row:Show()
            y = y + height
            if open then
                local said = {}
                for _, text in ipairs(notes) do said[#said + 1] = { text = text } end
                local order = {}
                for _, r in ipairs(ns.DungeonRoles) do if r.role == mine then order[#order + 1] = r end end
                for _, r in ipairs(ns.DungeonRoles) do if r.role ~= mine then order[#order + 1] = r end end
                for _, r in ipairs(order) do
                    if notes[r.key] then
                        said[#said + 1] = { text = ("|c%s%s:|r %s"):format(r.color, r.label, notes[r.key]),
                            dim = mine and mine ~= "NONE" and r.role ~= mine }
                    end
                end
                for _, s in ipairs(said) do
                    usedLines = usedLines + 1
                    local line = Line(usedLines)
                    line:SetFontObject(font)
                    line:SetWidth(width)
                    line:SetText(s.text)
                    if s.dim then
                        line:SetTextColor(0.6, 0.6, 0.6)
                    else
                        line:SetTextColor(Color("Normal", 0.8, 0.8, 0.8))
                    end
                    line:ClearAllPoints()
                    line:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, -(y + LINE_GAP))
                    line:Show()
                    y = y + LINE_GAP + line:GetStringHeight()
                end
            end
            y = y + BOSS_GAP
        end
    end
    for i = used + 1, #rows do rows[i]:Hide() end
    for i = usedLines + 1, #lines do lines[i]:Hide() end
    frame:SetHeight(math.max(1, y))
    frame:Show()
end

local queued
local function Redraw()
    if queued then return end
    queued = true
    C_Timer.After(0, function()
        queued = nil
        ns.safecall(Draw)
    end)
end

local function Build()
    if frame or not ObjectiveTrackerFrame then return end
    frame = CreateFrame("Frame", "KuroKitDungeonList", UIParent)
    frame:SetPoint("TOPLEFT", ObjectiveTrackerFrame, "TOPLEFT")
    frame:SetPoint("TOPRIGHT", ObjectiveTrackerFrame, "TOPRIGHT")
    frame:SetHeight(1)
    frame:SetFrameStrata("LOW")
    frame:Hide()
    header = CreateFrame("Button", nil, frame)
    header:SetPoint("TOPLEFT")
    header:SetPoint("TOPRIGHT")
    header:SetHeight(ZONE_HEIGHT)
    header.text = header:CreateFontString(nil, "ARTWORK")
    header.text:SetPoint("RIGHT")
    header.text:SetJustifyH("RIGHT")
    header.text:SetWordWrap(false)
    header:SetScript("OnClick", function()
        local db = Card().db
        db.listFolded = not db.listFolded or nil
        Redraw()
    end)
    -- (Edit Mode's width for the tracker: the lines wrap anew; its own height, set here, isn't a reason)
    local wide
    frame:SetScript("OnSizeChanged", function(_, width)
        if width ~= wide then
            wide = width
            Redraw()
        end
    end)
end

-- (the Dungeon Card calls this when the run changes: a fight, a death, in or out of a dungeon)
function ns.DungeonRunChanged()
    Build()
    Redraw()
end

if EventRegistry then
    EventRegistry:RegisterCallback("EditMode.Enter", function()
        editing = true
        Redraw()
    end, "KuroKitDungeonList")
    EventRegistry:RegisterCallback("EditMode.Exit", function()
        editing = false
        Redraw()
    end, "KuroKitDungeonList")
end
