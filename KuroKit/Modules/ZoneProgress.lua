-- Zone progress: how many of a zone's quests you've done, beside its levels
-- on the Terrain Map ("20-30  [!] 12/131"), and its quests a click away:
-- a card in the map's corner with those in your log, those you can take
-- now and those for later (a level to reach, a quest before it), each with
-- its level; hover one for where it starts and what it waits on, click it
-- for Polestar's arrow to its giver.
--
-- Where it comes from: Polestar's Codex (every quest with its zone, its
-- giver, what comes before it) and Polestar's own say on whether a quest is
-- for you at all (your side, race, class, a profession): those that aren't
-- don't count. Nor do quests offered again and again, ones nobody has seen
-- on this client, and a breadcrumb that one you took instead closed.
-- Done is the game's own word (C_QuestLog.IsQuestFlaggedCompleted, through
-- Polestar). Without Polestar nothing shows.
-- How: the first time the map opens, Polestar's quest data is loaded (it
-- loads it for itself as well) and the quests sorted by zone, a few hundred
-- a frame; a zone's count is worked out when its name is written, and again
-- after a quest is handed in, taken or abandoned, or a level gained.
-- Cost: nothing until the map opens; then the sort once (a second or two of
-- frames), and a zone's count when it shows.
local _, ns = ...

local M = ns:NewModule("ZoneProgress", {
    title = "Zone Progress",
    group = "Map & Travel",
    desc = "On the Terrain Map: how many of each zone's quests you've done, beside its levels; click it for the "
        .. "zone's quests (in your log, open now, later). Needs Polestar for the quests' data.",
    defaults = {},
})

local A_FRAME = 300       -- quests sorted into zones a frame
local ROW = 15
local MOST = 60           -- rows a section lists at most
local ICON = "|TInterface\\GossipFrame\\AvailableQuestIcon:11:11:0:0|t"
local LEAVE_OUT = { faction = true, race = true, class = true, profession = true }

local zones               -- zone map -> { quest id, ... }, once sorted
local sorting             -- while sorting: { ids, at }
local counts = {}         -- zone map -> { done, total, log, open } this stamp
local card, content        -- the card (Modules/MapCard.lua) and what it scrolls
local rows, heads = {}, {}
local shownMap

---------------------------------------------------------------------------
-- Polestar's quests
---------------------------------------------------------------------------
local function Polestar()
    local p = _G.Polestar
    if type(p) == "table" and type(p.Codex) == "table" and type(p.Lookup) == "table"
        and type(p.Codex.Quest) == "function" and type(p.Lookup.QuestBlock) == "function" then
        return p
    end
end

local function Done(id)
    return C_QuestLog.IsQuestFlaggedCompleted and C_QuestLog.IsQuestFlaggedCompleted(id) or false
end

local function InLog(id)
    return C_QuestLog.GetLogIndexForQuestID and C_QuestLog.GetLogIndexForQuestID(id) ~= nil
end

-- The quests in each zone, a few hundred a frame. -> whether they are there yet
local function Sort()
    if zones then return true end
    local p = Polestar()
    if not p then return false end
    if not sorting then
        local loaded = p.Codex.IsLoaded and p.Codex.IsLoaded() or (p.Codex.Load and p.Codex.Load())
        if not loaded then return false end
        local ids = {}
        p.Codex.Each("quest", function(id) if type(id) == "number" then ids[#ids + 1] = id end end)
        sorting = { ids = ids, at = 1, into = {} }
        local ticker
        ticker = C_Timer.NewTicker(0, function()
            local s = sorting
            local last = math.min(#s.ids, s.at + A_FRAME - 1)
            for i = s.at, last do
                local rec = p.Codex.Quest(s.ids[i])
                if rec and type(rec.zone) == "number" and not rec.repeatable and not rec.unseen
                    and not rec.rotation then
                    local list = s.into[rec.zone]
                    if not list then
                        list = {}
                        s.into[rec.zone] = list
                    end
                    list[#list + 1] = s.ids[i]
                end
            end
            s.at = last + 1
            if s.at > #s.ids then
                ticker:Cancel()
                zones, sorting = s.into, nil
                if ns.TerrainNotesStale then ns.TerrainNotesStale() end
            end
        end)
    end
    return false
end

-- Whether a quest counts for you, and how it stands: "done", "log", "open", "later"; nil: it doesn't count.
local function Stand(p, rec, player)
    local block = p.Lookup.QuestBlock(rec, player)
    if LEAVE_OUT[block] then return nil end
    if block == "done" or Done(rec.id) then return "done" end
    -- (a breadcrumb closed by another you took)
    for _, other in ipairs(rec.closedBy or {}) do
        if Done(other) or InLog(other) then return nil end
    end
    if InLog(rec.id) then return "log" end
    if block == "level" then return "later" end
    for _, pre in ipairs(rec.pre or {}) do
        if not Done(pre) and p.Codex.Quest(pre) then return "later" end
    end
    if rec.preAny and #rec.preAny > 0 then
        local any = false
        for _, pre in ipairs(rec.preAny) do if Done(pre) then any = true break end end
        if not any then return "later" end
    end
    return "open"
end

local function Count(map)
    local got = counts[map]
    if got then return got end
    local p = zones and zones[map] and Polestar()
    if not p then return nil end
    local player = p.Lookup.PlayerInfo and p.Lookup.PlayerInfo() or {}
    got = { done = 0, total = 0, log = 0, open = 0, later = 0 }
    for _, id in ipairs(zones[map]) do
        local rec = p.Codex.Quest(id)
        local stand = rec and Stand(p, rec, player)
        if stand then
            got.total = got.total + 1
            got[stand] = got[stand] + 1
        end
    end
    counts[map] = got
    return got
end

local function Stale()
    for map in pairs(counts) do counts[map] = nil end
    if ns.TerrainNotesStale then ns.TerrainNotesStale() end
    if card and card:IsShown() and shownMap then M.Fill(shownMap) end
end

---------------------------------------------------------------------------
-- The card
---------------------------------------------------------------------------
local function LevelColor(level)
    local c = type(level) == "number" and level > 0 and GetQuestDifficultyColor and GetQuestDifficultyColor(level)
    return c and c.r or 1, c and c.g or 0.82, c and c.b or 0
end

-- Where a quest starts: its giver's (or object's) place in its zone if it has one there, else its first.
local function Start(p, rec, map)
    local starts = rec.start or {}
    for _, kind in ipairs({ "npc", "object" }) do
        for _, id in ipairs(starts[kind] or {}) do
            local who = kind == "npc" and p.Codex.Npc(id) or p.Codex.Object(id)
            local spawns = who and who.spawns or {}
            local pick
            for _, at in ipairs(spawns) do
                if at.map == map then pick = at break end
            end
            pick = pick or spawns[1]
            if pick then return who.name, pick end
        end
    end
    local item = starts.item and starts.item[1]
    return item and p.Codex.Item and p.Codex.Item(item) and p.Codex.Item(item).name, nil
end

local function RowTip(row)
    local p = Polestar()
    local rec = p and p.Codex.Quest(row.quest)
    if not rec then return end
    GameTooltip:SetOwner(row, "ANCHOR_LEFT")
    GameTooltip:AddLine(rec.title or "?", 1, 1, 1)
    if rec.level then GameTooltip:AddLine(("Level %d%s"):format(rec.level, rec.minLevel and rec.minLevel ~= rec.level
        and (", from level " .. rec.minLevel) or ""), LevelColor(rec.level)) end
    local who, at = Start(p, rec, row.map)
    if who then GameTooltip:AddLine("Starts: " .. who, 1, 0.82, 0) end
    for _, pre in ipairs(rec.pre or {}) do
        local before = not Done(pre) and p.Codex.Quest(pre)
        if before then GameTooltip:AddLine("After: " .. (before.title or "?"), 0.8, 0.8, 0.8) end
    end
    if at then GameTooltip:AddLine("Click: Polestar's arrow to it", 0.6, 0.6, 0.6) end
    GameTooltip:Show()
end

local function RowClick(row)
    local p = Polestar()
    local rec = p and p.Codex.Quest(row.quest)
    if not rec then return end
    local who, at = Start(p, rec, row.map)
    local guide = p.Dungeons and p.Dungeons.GuideToPoint
    if at and guide then
        guide({ map = at.map, x = at.x, y = at.y, f = at.f, z = at.z }, who or rec.title)
    end
end

local function Row(i)
    local row = rows[i]
    if not row then
        row = CreateFrame("Button", nil, content)
        row:SetHeight(ROW)
        row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.text:SetPoint("LEFT", row, "LEFT", 8, 0)
        row.text:SetJustifyH("LEFT")
        row.text:SetWordWrap(false)
        row.level = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        row.level:SetPoint("RIGHT", row, "RIGHT", 0, 0)
        row.text:SetPoint("RIGHT", row.level, "LEFT", -6, 0)
        local glow = row:CreateTexture(nil, "HIGHLIGHT")
        glow:SetAllPoints(row)
        glow:SetColorTexture(1, 1, 1, 0.06)
        row:SetScript("OnEnter", function(self) ns.safecall(RowTip, self) end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        row:SetScript("OnClick", function(self) ns.safecall(RowClick, self) end)
        rows[i] = row
    end
    row:ClearAllPoints()
    row:Show()
    return row
end

local function Heading(i)
    local fs = heads[i]
    if not fs then
        fs = content:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        fs:SetJustifyH("LEFT")
        heads[i] = fs
    end
    fs:ClearAllPoints()
    fs:Show()
    return fs
end

local function Build()
    if card then return end
    card = ns.NewMapCard("ZoneProgress")
    content = card.content
    card.OnClose = function() shownMap = nil end
end

-- The card for a zone: its quests by how they stand, each by level.
function M.Fill(map)
    local p = Polestar()
    if not (p and zones and zones[map]) then return end
    Build()
    shownMap = map
    local info = C_Map.GetMapInfo(map)
    local count = Count(map)
    card.title:SetText(info and info.name or "?")
    card.sub:SetText(("Quests: %d of %d done"):format(count.done, count.total))
    local player = p.Lookup.PlayerInfo and p.Lookup.PlayerInfo() or {}
    local groups = { log = {}, open = {}, later = {} }
    for _, id in ipairs(zones[map]) do
        local rec = p.Codex.Quest(id)
        local stand = rec and Stand(p, rec, player)
        if groups[stand] then table.insert(groups[stand], rec) end
    end
    local function ByLevel(a, b)
        local la, lb = a.minLevel or a.level or 0, b.minLevel or b.level or 0
        if la ~= lb then return la < lb end
        return (a.title or "") < (b.title or "")
    end
    local width = card.width
    local y, used, headsUsed = 0, 0, 0
    for _, part in ipairs({ { "log", "In your log" }, { "open", "Open now" }, { "later", "Later" } }) do
        local list = groups[part[1]]
        if #list > 0 then
            table.sort(list, ByLevel)
            headsUsed = headsUsed + 1
            local h = Heading(headsUsed)
            h:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
            h:SetText(("%s (%d)"):format(part[2], #list))
            y = y + ROW + 3
            for i, rec in ipairs(list) do
                if i > MOST then
                    used = used + 1
                    local row = Row(used)
                    row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
                    row:SetWidth(width)
                    row.quest, row.map = nil, map
                    row.text:SetText(("and %d more"):format(#list - MOST))
                    row.text:SetTextColor(0.6, 0.6, 0.6)
                    row.level:SetText("")
                    y = y + ROW
                    break
                end
                used = used + 1
                local row = Row(used)
                row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
                row:SetWidth(width)
                row.quest, row.map = rec.id, map
                row.text:SetText(rec.title or ("Quest " .. rec.id))
                row.text:SetTextColor(part[1] == "later" and 0.7 or 1, part[1] == "later" and 0.7 or 1,
                    part[1] == "later" and 0.7 or 1)
                local level = part[1] == "later" and rec.minLevel and rec.minLevel > (UnitLevel("player") or 1)
                    and rec.minLevel or rec.level
                row.level:SetText(level and level > 0 and tostring(level) or "")
                row.level:SetTextColor(LevelColor(level))
                y = y + ROW
            end
            y = y + 6
        end
    end
    if headsUsed == 0 then
        headsUsed = 1
        local h = Heading(1)
        h:SetPoint("TOPLEFT", content, "TOPLEFT", 0, 0)
        h:SetText(count.total > 0 and "All done here." or "No quests here for you.")
        y = ROW + 4
    end
    for i = used + 1, #rows do rows[i]:Hide() end
    for i = headsUsed + 1, #heads do heads[i]:Hide() end
    card:Fit(y)
end

---------------------------------------------------------------------------
-- On the Terrain Map's names
---------------------------------------------------------------------------
local extra = {}

function extra.Note(map)
    if not (M.db and ns:IsModuleEnabled("ZoneProgress")) then return nil end
    if not Sort() then return nil end
    local count = Count(map)
    if not (count and count.total > 0) then return nil end
    local color = count.done >= count.total and "ff7fdc7f" or "ffd0d0d0"
    return ("%s|c%s%d/%d|r"):format(ICON, color, count.done, count.total)
end

function extra.Click(map)
    if card and card:IsShown() and shownMap == map then
        card:Hide()
        shownMap = nil
    else
        M.Fill(map)
    end
end

function extra.Tip(map, owner)
    local count = Count(map)
    if not count then return end
    local info = C_Map.GetMapInfo(map)
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:AddLine(("%s: quests"):format(info and info.name or "?"), 1, 1, 1)
    GameTooltip:AddLine(("%d of %d done"):format(count.done, count.total), 1, 0.82, 0)
    if count.log > 0 then GameTooltip:AddLine(("%d in your log"):format(count.log), 0.8, 0.8, 0.8) end
    if count.open > 0 then GameTooltip:AddLine(("%d open now"):format(count.open), 0.8, 0.8, 0.8) end
    if count.later > 0 then GameTooltip:AddLine(("%d for later"):format(count.later), 0.8, 0.8, 0.8) end
    GameTooltip:AddLine("Click: the list", 0.6, 0.6, 0.6)
    GameTooltip:Show()
end

function M:OnSlash()
    local p = Polestar()
    if not p then ns:Print("Zone Progress: needs Polestar") return end
    if not zones then
        ns:Print(sorting and ("Zone Progress: sorting the quests (%d of %d)"):format(sorting.at - 1, #sorting.ids)
            or "Zone Progress: the quests aren't sorted yet (open the map)")
        return
    end
    local n, quests = 0, 0
    for _, list in pairs(zones) do n, quests = n + 1, quests + #list end
    ns:Print(("Zone Progress: %d quests in %d zones"):format(quests, n))
    local map = C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local count = map and Count(map)
    if count then
        ns:Print(("  here (%d): %d of %d done, %d in your log, %d open now, %d later"):format(map, count.done,
            count.total, count.log, count.open, count.later))
    end
end

function M:OnEnable()
    ns.TerrainZoneExtra = extra
    for _, event in ipairs({ "QUEST_TURNED_IN", "QUEST_ACCEPTED", "QUEST_REMOVED", "PLAYER_LEVEL_UP",
        "SKILL_LINES_CHANGED" }) do
        ns:On(event, function()
            if M.stale then return end
            M.stale = true
            C_Timer.After(1, function() M.stale = nil ns.safecall(Stale) end)
        end)
    end
end
