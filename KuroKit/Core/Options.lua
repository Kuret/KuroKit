-- Settings page: Settings > AddOns > KuroKit. One canvas page with tabs across
-- the top (one per group); each tab lists its modules as sections: title,
-- description and the module's options, with an on/off checkbox in front of the title. Built from Blizzard's
-- own templates (settings tabs/checkboxes, menu dropdowns, stepper sliders) so it
-- looks native. The page is built the first time it's opened, so it costs
-- nothing at login; values refresh every time it's shown.
--
-- A module declares (see Core.lua NewModule):
--   group = "Frames"             -- tab (one of GROUPS); default "General"
--   alwaysOn = true              -- no on/off checkbox (pure settings module)
--   options = {
--     { type = "header",   name = "Sub-section" },
--     { type = "checkbox", key = "repair", name = "Auto repair", tooltip = "...", reload = true },
--     { type = "slider",   key = "size", name = "Size", min = 1, max = 10, step = 1, format = fn(value) -> text },
--     { type = "dropdown", key = "mode", name = "Mode", values = { { value, "Label", "tooltip" }, ... } },
--     { type = "button",   name = "Row label", text = "Button text", onClick = fn },
--   }
-- Instead of `key` (a value in M.db), a row can pass get = fn(), set = fn(value),
-- default = v to control something stored elsewhere (a CVar, for example).
-- `reload = true`: changing it shows the "reload needed" bar.
-- After a change, M:OnOptionChanged(key, value) runs if the module is enabled.
--
-- Dependent options: prefer one dropdown for "on, and if so how" choices.
local ADDON, ns = ...

-- The tabs, grouped by what you are doing in the game; a module names its tab (group = ...).
local GROUPS = { "General", "Frames", "Combat", "Quests", "Map & Travel", "Items", "Controller", "Developer" }
-- The order of the modules within a tab; one not named here comes after these, in load order.
local ORDER = {
    General = { "Graphics", "AudioDevice", "Errors", "Windows", "MenuTray", "StatusBars", "Chat", "Tricks", "FirstPerson" },
    Frames = { "UnitFrames", "UnitFrameSkin", "FrameFade", "CastBars", "ActionBars", "Auras", "RaidFrames" },
    Combat = { "ArcHUD", "Nameplates", "KillMark", "LowHealth", "HealHints", "BuffHelper", "Uprank" },
    Quests = { "QuestTracker", "PolestarSkin", "QuestDialogue", "QuestReward", "Trainer", "Talents" },
    ["Map & Travel"] = { "Minimap", "TerrainMap", "MapMarks", "DungeonCard", "ZoneProgress", "FlightTimer" },
    Items = { "Bags", "AuctionPrices", "QuickLoot", "LootFeed", "Vendor", "Fishing", "Tooltip", "TooltipExtras" },
    Controller = { "Controller", "TargetTooltip" },
}

local HEADER_H = 94        -- title, the row of tabs under it, divider
local TABS_Y = -44         -- top of the row of tabs (under the title)
local DIVIDER_Y = -80      -- the divider the tabs stand on
local FOOTER_H = 36        -- reload bar
local PAD = 20             -- left padding of rows
local SECTION_GAP = 20

-- Whose work KuroKit leans on: shown on hover of "Credits" beside the version, and by /kk credits (Core/Slash.lua).
ns.credits = {
    { "Polestar", "github.com/fitzforge/polestar",
        "The leveling guide addon. Its dungeons, bosses, loot and quests are behind the Dungeon Card, Zone"
        .. " Progress, the guide waypoint and the quest marks on nameplates, bags and auctions. KuroKit calls"
        .. " Polestar's public API and ships none of its code: install Polestar itself to get these." },
    { "Santiago Reyes", "sreyesmaps.com",
        "The maps of Forever's own dungeons, from his Atlas de Azeroth: Forever, used whole with his permission"
        .. " for addons (Media/Dungeons/NOTICE.md)." },
    { "Naowh Forever", "github.com/naowh-gaming/NaowhForever",
        "Where the bosses stand in many dungeons (positions only)." },
    { "OpenMap", "github.com/openmap-world/openmap", "The terrain tiles' IDs for the Terrain Map (MIT)." },
    { "UnrealWorld", nil, "Boat and zeppelin timings, Forever's dungeon doors and level ranges (MIT; it credits"
        .. " Azeroth Tripview and Leatrix Maps)." },
    { "Lueur", nil, "The idea of interacting with what is in front of you (MIT)." },
}

local panel, category
local refreshers = {}      -- functions that reload widget values from their getters
local loginState = {}      -- module enabled state when the UI loaded
local reloadReasons = {}   -- [id] = true while a change needs /reload
local reloadBar

---------------------------------------------------------------------------
-- Reload bar
---------------------------------------------------------------------------
local function UpdateReloadBar()
    if not reloadBar then return end
    reloadBar:SetShown(next(reloadReasons) ~= nil)
end

local function SetNeedsReload(id, needed)
    reloadReasons[id] = needed or nil
    UpdateReloadBar()
end

---------------------------------------------------------------------------
-- Rows
---------------------------------------------------------------------------
-- Same tooltip as Blizzard's own settings rows.
local function ShowRowTooltip(owner, title, text)
    if not text or text == "" then return end
    SettingsTooltip:SetOwner(owner, "ANCHOR_RIGHT", -10, 0)
    Settings.InitTooltip(title, text)
    SettingsTooltip:Show()
end

local function HideRowTooltip()
    SettingsTooltip:Hide()
end

-- A row: label on the left, control from the middle; hovering shows the tooltip.
local function NewRow(parent, y, width, height, label, tooltip)
    local row = CreateFrame("Frame", nil, parent)
    row:SetPoint("TOPLEFT", 0, y)
    row:SetSize(width, height)
    row:EnableMouse(true)
    row.Label = row:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    row.Label:SetPoint("LEFT", PAD + 16, 0)
    row.Label:SetPoint("RIGHT", row, "CENTER", -90, 0)
    row.Label:SetJustifyH("LEFT")
    row.Label:SetWordWrap(false)
    row.Label:SetText(label or "")
    row:SetScript("OnEnter", function(self) ShowRowTooltip(self, label, tooltip) end)
    row:SetScript("OnLeave", HideRowTooltip)
    row.controlX = width / 2 - 80
    return row
end

local function HookTooltip(control, row, label, tooltip)
    control:HookScript("OnEnter", function() ShowRowTooltip(row, label, tooltip) end)
    control:HookScript("OnLeave", HideRowTooltip)
end

local function Accessors(m, row)
    if row.get then return row.get, row.set end
    return function() return m.db[row.key] end, function(value) m.db[row.key] = value end
end

local function AfterChange(m, row, value, id)
    if row.reload then
        SetNeedsReload(id, value ~= row._loginValue)
    end
    if m.OnOptionChanged and m.enabled then
        ns.safecall(m.OnOptionChanged, m, row.key or row.name, value)
    end
end

local function AddCheckbox(parent, y, width, label, tooltip, get, set)
    local row = NewRow(parent, y, width, 30, label, tooltip)
    local box = CreateFrame("CheckButton", nil, row, "SettingsCheckboxTemplate")
    box:SetPoint("LEFT", row, "LEFT", row.controlX, 0)
    box:SetChecked(get() and true or false)
    box:SetScript("OnClick", function(self)
        local on = self:GetChecked()
        PlaySound(on and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
        ns.safecall(set, on)
    end)
    if tooltip then -- the template shows SettingsTooltip on hover itself
        box:SetTooltipFunc(function() Settings.InitTooltip(label, tooltip) end)
    end
    refreshers[#refreshers + 1] = function() box:SetChecked(get() and true or false) end
    return 30
end

local function AddDropdown(parent, y, width, label, tooltip, values, get, set)
    local row = NewRow(parent, y, width, 32, label, tooltip)
    local dropdown = CreateFrame("DropdownButton", nil, row, "WowStyle1DropdownTemplate")
    dropdown:SetPoint("LEFT", row, "LEFT", row.controlX, 0)
    dropdown:SetWidth(220)
    dropdown:SetupMenu(function(_, root)
        for _, v in ipairs(values) do
            local value, text, tip = v[1], v[2], v[3]
            local radio = root:CreateRadio(text,
                function() return get() == value end,
                function() ns.safecall(set, value) end)
            if tip and radio.SetTooltip then
                radio:SetTooltip(function(tt)
                    GameTooltip_SetTitle(tt, text)
                    GameTooltip_AddNormalLine(tt, tip, true)
                end)
            end
        end
    end)
    HookTooltip(dropdown, row, label, tooltip)
    refreshers[#refreshers + 1] = function() dropdown:GenerateMenu() end
    return 32
end

local function AddSlider(parent, y, width, label, tooltip, row_, get, set)
    local row = NewRow(parent, y, width, 34, label, tooltip)
    local slider = CreateFrame("Frame", nil, row, "MinimalSliderWithSteppersTemplate")
    slider:SetPoint("LEFT", row, "LEFT", row.controlX, 0)
    slider:SetWidth(220)
    local min, max, step = row_.min, row_.max, row_.step or 1
    local format = row_.format or function(v) return tostring(v) end
    local function Snap(v) return min + math.floor((v - min) / step + 0.5) * step end
    slider:Init(get() or min, min, max, math.max(1, math.floor((max - min) / step + 0.5)),
        { [MinimalSliderWithSteppersMixin.Label.Right] = function(v) return format(Snap(v)) end })
    slider:RegisterCallback(MinimalSliderWithSteppersMixin.Event.OnValueChanged, function(_, v)
        v = Snap(v)
        if v ~= get() then ns.safecall(set, v) end
    end, slider)
    HookTooltip(slider.Slider, row, label, tooltip)
    refreshers[#refreshers + 1] = function() slider:SetValue(get() or min) end
    return 34
end

local function AddButton(parent, y, width, label, tooltip, text, onClick)
    local row = NewRow(parent, y, width, 30, label, tooltip)
    local button = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
    button:SetPoint("LEFT", row, "LEFT", row.controlX, 0)
    button:SetText(text)
    button:SetWidth(math.max(120, button:GetFontString():GetStringWidth() + 40))
    button:SetScript("OnClick", function() ns.safecall(onClick) end)
    HookTooltip(button, row, label, tooltip)
    return 30
end

local SUBSECTION_GAP = 14 -- space above a sub-section header that follows other rows

local function AddSubHeader(parent, y, text)
    local fs = parent:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    fs:SetPoint("TOPLEFT", PAD + 16, y - 8)
    fs:SetText(text)
    return 28
end

local function AddOptionRow(m, parent, y, width, row)
    if row.type == "header" then return AddSubHeader(parent, y, row.name) end
    if row.type == "button" then
        return AddButton(parent, y, width, row.name, row.tooltip, row.text, row.onClick)
    end

    local get, rawSet = Accessors(m, row)
    local id = m.name .. "." .. (row.key or row.name)
    row._loginValue = get()
    local function set(value)
        rawSet(value)
        AfterChange(m, row, value, id)
    end
    local tooltip = row.tooltip
    if row.reload then
        tooltip = (tooltip and tooltip .. "\n\n" or "") .. "Takes effect after reloading the UI."
    end

    if row.type == "checkbox" then
        return AddCheckbox(parent, y, width, row.name, tooltip, get, set)
    elseif row.type == "dropdown" then
        return AddDropdown(parent, y, width, row.name, tooltip, row.values, get, set)
    elseif row.type == "slider" then
        return AddSlider(parent, y, width, row.name, tooltip, row, get, set)
    end
    error("unknown option type " .. tostring(row.type) .. " in " .. m.name)
end

-- One module: title, description, Enabled checkbox, options.
local function AddSection(m, parent, y, width)
    local start = y
    local title = parent:CreateFontString(nil, "ARTWORK", "GameFontHighlightLarge")
    title:SetText(m.title)

    -- Frame spanning the whole section (height set at the end). The title
    -- checkbox's hover highlight covers its parent, so this makes it light up
    -- just this section. It ignores the mouse, so the controls inside still work.
    local section = CreateFrame("Frame", nil, parent)
    section:SetPoint("TOPLEFT", 0, y + 4)
    section:SetWidth(width)
    section:EnableMouse(false)

    if m.alwaysOn then
        title:SetPoint("TOPLEFT", PAD, y)
    else
        -- On/off checkbox in front of the title.
        local name = m.name
        local box = CreateFrame("CheckButton", nil, section, "SettingsCheckboxTemplate")
        box:SetPoint("LEFT", parent, "TOPLEFT", PAD - 6, y - title:GetStringHeight() / 2)
        title:SetPoint("LEFT", box, "RIGHT", 2, 0)
        box:SetChecked(ns:IsModuleEnabled(name))
        box:SetScript("OnClick", function(self)
            local on = self:GetChecked()
            PlaySound(on and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
            ns:SetModuleEnabled(name, on)
            SetNeedsReload("enable." .. name, on ~= loginState[name])
        end)
        box:SetTooltipFunc(function()
            Settings.InitTooltip(m.title, "Turn this feature on or off.\n\nTakes effect after reloading the UI.")
        end)
        refreshers[#refreshers + 1] = function() box:SetChecked(ns:IsModuleEnabled(name)) end
    end
    y = y - math.max(title:GetStringHeight(), 22) - 4

    if m.desc ~= "" then
        local desc = parent:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        desc:SetPoint("TOPLEFT", PAD, y)
        desc:SetWidth(width - PAD * 2)
        desc:SetJustifyH("LEFT")
        desc:SetTextColor(0.75, 0.75, 0.75)
        desc:SetText(m.desc)
        y = y - desc:GetStringHeight() - 6
    end

    for i, row in ipairs(m.options or {}) do
        -- A sub-section after other rows gets some air above its header.
        if row.type == "header" and i > 1 then y = y - SUBSECTION_GAP end
        y = y - AddOptionRow(m, parent, y, width, row)
    end
    section:SetHeight(start - y + 8)
    return start - y
end

---------------------------------------------------------------------------
-- Tabs
---------------------------------------------------------------------------
local tabContents = {} -- [index] = scroll frame (built on first view)

local function TabOf(m)
    local group = m.group or "General"
    for _, known in ipairs(GROUPS) do
        if known == group then return group end
    end
    return "General" -- a tab that no longer exists: show it rather than lose it
end

local function ModulesIn(group)
    local list, rank = {}, {}
    for i, name in ipairs(ORDER[group] or {}) do rank[name] = i end
    for i, name in ipairs(ns.moduleOrder) do
        local m = ns.modules[name]
        if TabOf(m) == group then
            list[#list + 1] = m
            rank[m] = (rank[name] or 1000) * 1000 + i
        end
    end
    table.sort(list, function(a, b) return rank[a] < rank[b] end)
    return list
end

local function BuildTab(group)
    local scroll = CreateFrame("ScrollFrame", nil, panel, "ScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 0, -HEADER_H)
    scroll:SetPoint("BOTTOMRIGHT", -28, FOOTER_H)
    local width = panel:GetWidth() - 28
    local child = CreateFrame("Frame", nil, scroll)
    child:SetWidth(width)
    scroll:SetScrollChild(child)

    local y = -8
    for _, m in ipairs(ModulesIn(group)) do
        y = y - AddSection(m, child, y, width) - SECTION_GAP
    end
    child:SetHeight(-y)
    return scroll
end

local function Build()
    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightHuge")
    title:SetPoint("TOPLEFT", 7, -22)
    title:SetText(ADDON)
    local version = panel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    version:SetPoint("BOTTOMLEFT", title, "BOTTOMRIGHT", 6, 2)
    version:SetText("v" .. ns.version)

    -- (the credits: whose work KuroKit leans on, on hover; in the footer's left corner, the reload bar beside it)
    local credits = CreateFrame("Button", nil, panel)
    local creditsText = credits:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    creditsText:SetPoint("LEFT")
    creditsText:SetText("Credits")
    credits:SetSize(creditsText:GetStringWidth() + 4, 28)
    credits:SetPoint("BOTTOMLEFT", PAD, 4)
    credits:SetScript("OnEnter", function(self)
        creditsText:SetTextColor(1, 1, 1)
        GameTooltip:SetOwner(self, "ANCHOR_TOPRIGHT")
        GameTooltip:AddLine("KuroKit leans on the work of", 1, 1, 1)
        for _, c in ipairs(ns.credits) do
            GameTooltip:AddLine(" ")
            GameTooltip:AddDoubleLine(c[1], c[2] or "", 1, 0.82, 0, 0.6, 0.6, 0.6)
            GameTooltip:AddLine(c[3], 0.9, 0.9, 0.9, true)
        end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("/kk credits prints this in chat.", 0.6, 0.6, 0.6)
        GameTooltip:SetMinimumWidth(380)
        GameTooltip:Show()
    end)
    credits:SetScript("OnLeave", function()
        creditsText:SetTextColor(1, 0.82, 0)
        GameTooltip:Hide()
    end)

    local divider = panel:CreateTexture(nil, "ARTWORK")
    divider:SetAtlas("Options_HorizontalDivider", true)
    divider:SetPoint("TOP", 0, DIVIDER_Y)

    -- Tabs, right-aligned like Blizzard's own settings tabs, in a row of their own under the title (eight
    -- don't fit beside it); empty groups hidden. The game's padding (40) where the row has room, less where not.
    local groups, tabs = {}, {}
    for _, group in ipairs(GROUPS) do
        if #ModulesIn(group) > 0 then groups[#groups + 1] = group end
    end
    local previous
    for i = #groups, 1, -1 do
        local tab = CreateFrame("Button", nil, panel, "MinimalTabTemplate")
        tab.Text:SetText(groups[i])
        if previous then
            tab:SetPoint("TOPRIGHT", previous, "TOPLEFT", 0, 0)
        else
            tab:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -30, TABS_Y)
        end
        previous = tab
        tabs[i] = tab
    end
    local words = 0
    for _, tab in ipairs(tabs) do words = words + tab.Text:GetStringWidth() end
    local room = (panel:GetWidth() or 0) - 30 - 7
    local padding = 40
    if room > 0 and #tabs > 0 then padding = math.max(20, math.min(40, math.floor((room - words) / #tabs))) end
    for _, tab in ipairs(tabs) do tab:SetWidth(tab.Text:GetStringWidth() + padding) end

    reloadBar = CreateFrame("Frame", nil, panel)
    reloadBar:SetPoint("BOTTOMLEFT", credits, "BOTTOMRIGHT", 24, 0)
    reloadBar:SetPoint("BOTTOMRIGHT", -PAD, 4)
    reloadBar:SetHeight(28)
    local note = reloadBar:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    note:SetPoint("LEFT")
    note:SetText("Some changes take effect after reloading the UI.")
    local reload = CreateFrame("Button", nil, reloadBar, "UIPanelButtonTemplate")
    reload:SetPoint("RIGHT")
    reload:SetText(RELOADUI or "Reload UI")
    reload:SetWidth(reload:GetFontString():GetStringWidth() + 40)
    reload:SetScript("OnClick", ReloadUI)
    UpdateReloadBar()

    local tabGroup = CreateRadioButtonGroup()
    tabGroup:AddButtons(tabs)
    tabGroup:RegisterCallback(ButtonGroupBaseMixin.Event.Selected, function(_, _, index)
        for i, content in pairs(tabContents) do content:SetShown(i == index) end
        if not tabContents[index] then
            ns.safecall(function() tabContents[index] = BuildTab(groups[index]) end)
        end
        PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB)
    end, panel)
    tabGroup:SelectAtIndex(1)
end

---------------------------------------------------------------------------
-- Registration
---------------------------------------------------------------------------
function ns:BuildOptions()
    for _, name in ipairs(self.moduleOrder) do
        loginState[name] = self:IsModuleEnabled(name)
    end
    panel = CreateFrame("Frame")
    panel:Hide()
    panel:SetScript("OnShow", function()
        if not panel.built then
            panel.built = true
            ns.safecall(Build)
        end
        for i = 1, #refreshers do ns.safecall(refreshers[i]) end
    end)
    category = Settings.RegisterCanvasLayoutCategory(panel, ADDON)
    Settings.RegisterAddOnCategory(category)
end

function ns:OpenOptions()
    if category then Settings.OpenToCategory(category:GetID()) end
end

-- Addon compartment (the minimap's addon menu) entry; see the TOC.
function KuroKit_OnAddonCompartmentClick()
    ns:OpenOptions()
end
