-- Upcoming spells: beside your spellbook, out in the world, what your class
-- trainer will teach you and when:
--     At your trainer now        3 spells   2g 10s
--     Level 48                   2 spells   1g 80s
--       Flash Heal (Rank 5), Renew (Rank 8)
--     Level 50                   ...
--     Up to level 60            21 spells  38g 40s
-- "At your trainer now" is red while you can't pay for all of it. A spell
-- drops off once you know it.
--
-- Where it comes from: the client knows your class's spells to come, and
-- what they cost, only from a trainer's own list. So each time your class
-- trainer's window is open, that list is kept (by class, so a second
-- character of that class shares it: the spells with their level, rank, cost
-- and spell ID; which you know is asked of the game), and the spellbook's
-- panel reads what was kept. Until a first visit it says so; the trainer's
-- "Unavailable" filter must be ticked for the levels ahead (when it isn't,
-- the levels ahead kept from before stay). A profession trainer's list is
-- not kept. Nothing is bought, filtered or changed at the trainer.
-- Cost: at a trainer, a read of its list when it changes; the panel only
-- while the spellbook is open.
local _, ns = ...

local M = ns:NewModule("Trainer", {
    title = "Upcoming Spells",
    group = "Gameplay",
    desc = "Beside your spellbook: the spells your class trainer will teach you at the next levels, with the cost, "
        .. "read from the trainer's list on your last visit.",
    defaults = {},
})

local WIDTH = 250
local AHEAD = 4          -- levels ahead listed one by one
local PAD = 12
local LINE = 14

local panel           -- the frame beside the spellbook
local lines = {}      -- its texts, pooled: { left, right, sub }

local function Money(copper) return GetMoneyString(math.floor((copper or 0) + 0.5), true) end

-- The list kept for your class (or nil); with a value, keeps that one.
local function Kept(value)
    local class = select(2, UnitClass("player")) or "?"
    M.db.kept = M.db.kept or {}
    if value ~= nil then M.db.kept[class] = value end
    return M.db.kept[class]
end

---------------------------------------------------------------------------
-- At the trainer: its list, kept
---------------------------------------------------------------------------
-- A service's spell ID, from its tooltip's data (the trainer's API gives none).
local function SpellOf(index)
    local info = C_TooltipInfo and C_TooltipInfo.GetTrainerService and C_TooltipInfo.GetTrainerService(index)
    return info and type(info.id) == "number" and info.id or nil
end

-- The class trainer's list, into this character's store: every spell not yet learned, with its level and cost.
local function Keep()
    if IsTradeskillTrainer and IsTradeskillTrainer() then return end
    local shown = not GetTrainerServiceTypeFilter or GetTrainerServiceTypeFilter("unavailable") and true or false
    local spells, levels = {}, {}
    for index = 1, GetNumTrainerServices() or 0 do
        local name, kind, _, level, sub = GetTrainerServiceInfo(index)
        if name and (kind == "available" or kind == "unavailable") then
            local cost, profession = GetTrainerServiceCost(index)
            if not profession then
                spells[#spells + 1] = { name = name, sub = sub ~= "" and sub or nil, level = tonumber(level) or 0,
                    cost = tonumber(cost) or 0, id = SpellOf(index) }
                levels[name .. (sub or "")] = true
            end
        end
    end
    if #spells == 0 then return end
    local kept = Kept()
    -- (the filter hiding the levels ahead: those kept from before stay)
    if not shown and kept then
        local mine = UnitLevel("player") or 1
        for _, old in ipairs(kept.spells or {}) do
            if old.level > mine and not levels[old.name .. (old.sub or "")] then spells[#spells + 1] = old end
        end
    end
    table.sort(spells, function(a, b)
        if a.level ~= b.level then return a.level < b.level end
        return a.name < b.name
    end)
    Kept({ at = time(), spells = spells, ahead = shown or (kept and kept.ahead) or false })
end

---------------------------------------------------------------------------
-- Beside the spellbook
---------------------------------------------------------------------------
local function Known(spell)
    if not spell.id then return false end
    return (IsPlayerSpell and IsPlayerSpell(spell.id)) or (IsSpellKnown and IsSpellKnown(spell.id)) or false
end

-- What was kept, by level: now (at or under your level), and { [level] = { count, cost, names } } ahead.
local function Read()
    local kept = Kept()
    local now, ahead, levels = { count = 0, cost = 0, names = {} }, {}, {}
    local mine = UnitLevel("player") or 1
    for _, spell in ipairs(kept and kept.spells or {}) do
        if not Known(spell) then
            local entry
            if spell.level <= mine then
                entry = now
            else
                entry = ahead[spell.level]
                if not entry then
                    entry = { count = 0, cost = 0, names = {} }
                    ahead[spell.level] = entry
                    levels[#levels + 1] = spell.level
                end
            end
            entry.count = entry.count + 1
            entry.cost = entry.cost + spell.cost
            entry.names[#entry.names + 1] = spell.sub and (spell.name .. " (" .. spell.sub .. ")") or spell.name
        end
    end
    table.sort(levels)
    return now, ahead, levels, kept
end

local function Line(i)
    local line = lines[i]
    if not line then
        line = {
            left = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal"),
            right = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"),
            sub = panel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall"),
        }
        line.left:SetJustifyH("LEFT")
        line.right:SetJustifyH("RIGHT")
        line.sub:SetJustifyH("LEFT")
        line.sub:SetWordWrap(true)
        line.sub:SetWidth(WIDTH - PAD * 2 - 10)
        lines[i] = line
    end
    return line
end

local function Spells(n) return n == 1 and "1 spell" or (n .. " spells") end

-- One line: a heading at the left, count and cost at the right, the names under it (small). -> the y under it
local function Put(i, y, heading, entry, red, names)
    local line = Line(i)
    line.left:ClearAllPoints()
    line.left:SetPoint("TOPLEFT", panel, "TOPLEFT", PAD, -y)
    line.left:SetText(heading)
    line.right:ClearAllPoints()
    line.right:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -PAD, -y - 1)
    line.right:SetText(entry and (Spells(entry.count) .. "   " .. Money(entry.cost)) or "")
    line.right:SetTextColor(1, red and 0.25 or 1, red and 0.25 or 1)
    line.left:Show()
    line.right:Show()
    -- (heading and count with cost too wide for one line, as with a long cost in gold, silver and copper: the
    -- count and cost on a line of their own under the heading)
    if (line.left:GetStringWidth() or 0) + (line.right:GetStringWidth() or 0) + 10 > WIDTH - PAD * 2 then
        y = y + LINE + 1
        line.right:ClearAllPoints()
        line.right:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -PAD, -y - 1)
    end
    y = y + LINE + 2
    if names and names ~= "" then
        line.sub:ClearAllPoints()
        line.sub:SetPoint("TOPLEFT", panel, "TOPLEFT", PAD + 10, -y)
        line.sub:SetText(names)
        line.sub:Show()
        y = y + math.max(LINE - 2, line.sub:GetStringHeight() or 0) + 4
    else
        line.sub:Hide()
    end
    return y + 2
end

local function Ago(at)
    local days = math.floor((time() - (at or time())) / 86400)
    return days <= 0 and "today" or days == 1 and "yesterday" or (days .. " days ago")
end

local function Update()
    local book = PlayerSpellsFrame and PlayerSpellsFrame.SpellBookFrame
    if not (panel and book and book:IsVisible()) then
        if panel then panel:Hide() end
        return
    end
    local now, ahead, levels, kept = Read()
    local used, y = 0, PAD + 34
    if not kept then
        panel.note:SetText("Open your class trainer's window once: its list fills this in.")
    else
        panel.note:SetText(("From your trainer's list, %s"):format(Ago(kept.at)))
        used = used + 1
        y = Put(used, y, "At your trainer now", now, now.cost > (GetMoney() or 0), table.concat(now.names, ", "))
        if now.count == 0 then Line(used).right:SetText("nothing new") end
        local total = { count = 0, cost = 0 }
        for i, level in ipairs(levels) do
            local entry = ahead[level]
            total.count, total.cost = total.count + entry.count, total.cost + entry.cost
            if i <= AHEAD then
                used = used + 1
                y = Put(used, y, ("Level %d"):format(level), entry, false, table.concat(entry.names, ", "))
            end
        end
        if #levels > AHEAD then
            used = used + 1
            y = Put(used, y, ("Up to level %d"):format(levels[#levels]), total, false, nil)
        end
        if not kept.ahead then
            used = used + 1
            y = Put(used, y, "|cff999999Levels ahead: tick \"Unavailable\" in the trainer's filter|r", nil, false, nil)
        elseif #levels == 0 and now.count == 0 then
            used = used + 1
            y = Put(used, y, "|cff999999Nothing more to learn for now|r", nil, false, nil)
        end
    end
    for i = used + 1, #lines do
        lines[i].left:Hide()
        lines[i].right:Hide()
        lines[i].sub:Hide()
    end
    panel:SetHeight(y + PAD - 4)
    panel:Show()
end

local function Build()
    local frame = PlayerSpellsFrame
    local book = frame and frame.SpellBookFrame
    if panel or not book then return end
    panel = CreateFrame("Frame", nil, frame, "InsetFrameTemplate")
    panel:SetWidth(WIDTH)
    panel:SetPoint("TOPLEFT", frame, "TOPRIGHT", 2, -24)
    panel:SetFrameStrata(frame:GetFrameStrata())
    local title = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    title:SetPoint("TOPLEFT", panel, "TOPLEFT", PAD, -PAD + 1)
    title:SetText("Coming up")
    panel.note = panel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    panel.note:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -3)
    panel.note:SetWidth(WIDTH - PAD * 2)
    panel.note:SetJustifyH("LEFT")
    panel:Hide()
    book:HookScript("OnShow", function() ns.safecall(Update) end)
    book:HookScript("OnHide", function() panel:Hide() end)
end

function M:OnSlash()
    local now, ahead, levels, kept = Read()
    if not kept then
        ns:Print("Upcoming Spells: nothing kept yet; open your class trainer's window once")
        return
    end
    ns:Print(("Upcoming Spells: kept %s, %d spells; now %d (%s); %d levels ahead%s"):format(Ago(kept.at),
        #kept.spells, now.count, Money(now.cost), #levels, kept.ahead and "" or " (the filter hid them)"))
    for _, level in ipairs(levels) do
        ns:Print(("  level %d: %d, %s"):format(level, ahead[level].count, Money(ahead[level].cost)))
    end
end

function M:OnEnable()
    local function Hook()
        ns.safecall(Build)
        ns.safecall(Update)
    end
    if C_AddOns.IsAddOnLoaded("Blizzard_PlayerSpells") then Hook() end
    ns:On("ADDON_LOADED", function(_, name)
        if name == "Blizzard_PlayerSpells" then Hook() end
    end)
    ns:On("TRAINER_UPDATE", function()
        ns.safecall(Keep)
        ns.safecall(Update)
    end)
    for _, event in ipairs({ "PLAYER_MONEY", "PLAYER_LEVEL_UP", "LEARNED_SPELL_IN_SKILL_LINE", "SPELLS_CHANGED" }) do
        ns:On(event, function() if panel and panel:IsShown() then ns.safecall(Update) end end)
    end
end
