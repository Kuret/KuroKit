-- Graphics: graphics settings Blizzard's menu doesn't offer. Every row reads
-- and writes the game's own setting (CVar), which the game saves itself, so
-- this module costs nothing at runtime.
--
-- HDR (replaces HDRTuner): an on/off checkbox and sliders for the monitor-
-- dependent tuning (peak brightness, brightness, highlight factor). The game
-- saves those values itself; KuroKit's defaults are applied once, and the
-- "override" switches that make the game use them stay on.
-- Switching HDR on or off can leave colours scrambled until the render format
-- changes, so after a toggle the format is briefly switched to 32-bit float
-- and back to 16-bit float (the trick HDRTuner uses).
--
-- Loot sparkles (what the ForeverLootSparkles addon does): the game can put
-- retail's sparkle on quest items lying in the world and on what else it
-- marks as lootable for a quest, through a setting of its own that isn't in
-- its menus (outlineModeShowLootEffectWhenDisabled; it shows while the
-- Outline Mode graphics setting is off: the game draws one or the other).
-- Picking a graphics preset switches it off again, so the choice is kept in
-- KuroKit's settings and the game's setting put back to it at login and a
-- moment after any game setting changed, out of combat. Which things
-- sparkle is the game's to say.
--
-- Waypoint in the world: retail's marker in the world for where to go (the
-- focused quest, or a pin put on the map), with the distance. The client has
-- Blizzard's frame for it (SuperTrackedFrame) and works out where the marker
-- stands and how far it is, but says its state is "none" (seen in game,
-- build 1.60.1.71139: a place on screen, a distance of 279, state 0), and
-- for that state the frame is clear. The game setting the guides name
-- (showInGameNavigation) doesn't exist on this client. The frame takes
-- another alpha for a state through a method of its own
-- (SetTargetAlphaForState): with the option on, "none" is drawn in full
-- wherever the game has a place on screen for it. The option is KuroKit's
-- own setting; where the game setting does exist it is set along.
-- Which quest is focused is the quest tracker's (Modules/QuestTracker.lua).
--
-- Interact with what's in front of you (the idea of the Lueur addon, MIT, without its own glow): the game's
-- own soft targeting, which the controller has, for the keyboard and mouse too. The Interact key ("Interact
-- with target" in the game's key bindings) then takes the nearest usable thing in front of you, an ore vein,
-- a herb, a chest, a quest object, an NPC, and the game puts its icon over it. Its settings are lent for the
-- session (temporary game settings, which the game never saves) and given back in a fight, in an instance and
-- with the game's gamepad interface, which lends its own; the fishing mode (Modules/Fishing.lua) holds them
-- while the line is out (ns.InteractHold) and lends its own.
local _, ns = ...
local M

local function CVarToggle(cvar)
    return function() return GetCVarBool(cvar) end,
        function(value) SetCVar(cvar, value and "1" or "0") end
end

local getSharpen, setSharpen = CVarToggle("ResampleAlwaysSharpen")
local WAYPOINT = "showInGameNavigation"

-- The world's brightest is HDRBrightness x HDRFactor, capped at
-- HDRPeakBrightness (nits). Defaults tuned in game for the current monitor.
local HDR_OVERRIDES = { useHDRPeakBrightness = "1", useHDRBrightness = "1" }
local HDR_DEFAULTS = { HDRPeakBrightness = 1400, HDRBrightness = 200, HDRFactor = 1.5 }
local FORMAT_REFRESH_DELAY = 0.25
local FORMAT_FLOAT16, FORMAT_FLOAT32 = "2", "3"

local function SetCVarIf(cvar, value)
    local current = GetCVar(cvar)
    if current ~= nil and current ~= value then SetCVar(cvar, value) end
end

local SPARKLE = "outlineModeShowLootEffectWhenDisabled"
local sparkleDue = false

local function Sparkle()
    sparkleDue = false
    if not (M and M.db and M.db.sparkles ~= nil) then return end
    SetCVarIf(SPARKLE, M.db.sparkles and "1" or "0")
end

-- (only held on: switched off, the game's setting is written once and then left alone)
local function SparkleSoon()
    if sparkleDue or not (M and M.db and M.db.sparkles) then return end
    sparkleDue = true
    C_Timer.After(1, function() ns:OutOfCombat(Sparkle) end)
end

local function GetSparkle() return M.db.sparkles and true or false end

local function SetSparkle(value)
    M.db.sparkles = value and true or false
    ns:OutOfCombat(Sparkle)
end

-- Polestar's "Show the way with the game's marker" raises the same alpha while it is on, and puts it to 0 when it
-- goes off: with ours on, it is raised again (the marker also shows quests focused without Polestar).
local waypointHooked
local function Waypoint()
    if not (M and M.db) then return end
    local on = M.db.waypoint ~= false
    if GetCVar(WAYPOINT) ~= nil then SetCVarIf(WAYPOINT, on and "1" or "0") end
    local frame = _G.SuperTrackedFrame
    local none = Enum.NavigationState and Enum.NavigationState.Invalid
    if type(frame) == "table" and type(frame.SetTargetAlphaForState) == "function" and none then
        frame:SetTargetAlphaForState(none, on and 1 or 0)
        if not waypointHooked then
            waypointHooked = true
            hooksecurefunc(frame, "SetTargetAlphaForState", function(self, state, alpha)
                if state == none and alpha == 0 and M.db.waypoint ~= false then self:SetTargetAlphaForState(none, 1) end
            end)
        end
    end
end

local function GetWaypoint() return M.db.waypoint ~= false end

local function SetWaypoint(value)
    M.db.waypoint = value and true or false
    ns:OutOfCombat(Waypoint)
end

local INTERACT = { SoftTargetInteract = "3", SoftTargetInteractArc = "1", SoftTargetInteractRange = "10",
    SoftTargetIconGameObject = "1", SoftTargetIconInteract = "1" }
local interactLent, interactHeld, interactFight = false, false, false

local function InteractWanted()
    if not (M and M.db) or M.db.interact == false or interactHeld or interactFight or InCombatLockdown() then
        return false
    end
    if ns.PadInterface and ns.PadInterface() then return false end
    local inside, kind = IsInInstance()
    return not (inside and kind ~= "none")
end

local function Interact()
    if not (C_CVar and C_CVar.SetTempCVar and C_CVar.RemoveTempCVar) then return end
    local want = InteractWanted()
    if want == interactLent then return end
    for cvar, value in pairs(INTERACT) do
        if GetCVar(cvar) ~= nil then
            if want then pcall(C_CVar.SetTempCVar, cvar, value) else pcall(C_CVar.RemoveTempCVar, cvar) end
        end
    end
    interactLent = want
end

-- For the fishing mode: while it holds (true), the game's own settings are back, for it to lend its own.
function ns.InteractHold(on)
    interactHeld = on and true or false
    Interact()
end

local function GetInteract() return M.db.interact ~= false end

local function SetInteract(value)
    M.db.interact = value and true or false
    Interact()
end

local function ApplyHDROverrides()
    for cvar, value in pairs(HDR_OVERRIDES) do SetCVarIf(cvar, value) end
end

-- Clear the colours an HDR toggle can scramble: 32-bit float, then 16-bit float.
local function RefreshRenderFormat()
    if GetCVar("RenderFormat") == nil then return end
    C_Timer.After(FORMAT_REFRESH_DELAY, function()
        SetCVar("RenderFormat", FORMAT_FLOAT32)
        C_Timer.After(FORMAT_REFRESH_DELAY, function() SetCVar("RenderFormat", FORMAT_FLOAT16) end)
    end)
end

local function GetHDR() return GetCVarBool("HDROutput") end

local function SetHDR(value)
    if GetCVarBool("HDROutput") == (value and true or false) then return end
    if value then ApplyHDROverrides() end
    SetCVar("HDROutput", value and "1" or "0")
    RefreshRenderFormat()
end

-- Slider rows over the game's own HDR values.
local function CVarNumber(cvar, decimals)
    return function() return tonumber(GetCVar(cvar)) or HDR_DEFAULTS[cvar] end,
        function(value)
            ApplyHDROverrides()
            SetCVarIf(cvar, ("%." .. decimals .. "f"):format(value))
        end
end
local getPeak, setPeak = CVarNumber("HDRPeakBrightness", 0)
local getBright, setBright = CVarNumber("HDRBrightness", 0)
local getFactor, setFactor = CVarNumber("HDRFactor", 1)
local function Nits(v) return ("%d nits"):format(v) end

local options = {
    { type = "header", name = "Image" },
    { type = "checkbox", name = "Always sharpen", default = true, get = getSharpen, set = setSharpen,
      tooltip = "Apply the sharpening filter even at 100% render scale (game setting ResampleAlwaysSharpen). "
          .. "Strength follows the Sharpness slider in Blizzard's graphics settings." },
}
options[#options + 1] = { type = "header", name = "World" }
options[#options + 1] = { type = "checkbox", name = "Waypoint in the world", default = true, get = GetWaypoint,
    set = SetWaypoint,
    tooltip = "Retail's marker in the world for where to go, with the distance: for the focused quest "
        .. "(right-click a quest in the tracker > Focus; the nearest tracked quest takes the focus by itself) or a "
        .. "pin you put on the map. The game works the marker out but keeps it clear: this draws it." }
if C_CVar and C_CVar.SetTempCVar and GetCVar("SoftTargetInteract") ~= nil then
    options[#options + 1] = { type = "checkbox", name = "Interact with what's in front of you", default = true,
        get = GetInteract, set = SetInteract,
        tooltip = "The Interact key takes the nearest usable thing in front of you, as with a controller: an ore "
            .. "vein, a herb, a chest, a quest object, an NPC, with the game's icon over it. Bind the key in the "
            .. "game's Key Bindings (Targeting > Interact with Target).\n\nNot in a fight or in an instance. For "
            .. "this session only: the game's own settings are left as they are." }
end
if GetCVar(SPARKLE) ~= nil then
    options[#options + 1] = { type = "checkbox", name = "Loot sparkles", default = true, get = GetSparkle,
        set = SetSparkle,
        tooltip = "Retail's sparkle on quest items lying in the world, and on what else the game marks as lootable "
            .. "for a quest. Kept on when a graphics preset switches it off.\n\nThe game shows either this or an "
            .. "outline: with Outline Mode on in Blizzard's graphics settings you get the outline. Switching it "
            .. "off may only show after restarting the game." }
end
if GetCVar("HDROutput") ~= nil then
    options[#options + 1] = { type = "header", name = "HDR" }
    options[#options + 1] = { type = "checkbox", name = "HDR output", default = true, get = GetHDR, set = SetHDR,
        tooltip = "Needs HDR switched on in Windows and a monitor that supports it.\n\n"
            .. "|cffff4040Switching it can briefly flash bright colours.|r" }
    options[#options + 1] = { type = "slider", name = "Peak brightness", min = 100, max = 2000, step = 10,
        default = HDR_DEFAULTS.HDRPeakBrightness, get = getPeak, set = setPeak, format = Nits,
        tooltip = "Your monitor's peak brightness (see its specs or Windows' HDR calibration). Caps the brightest highlights." }
    options[#options + 1] = { type = "slider", name = "Brightness", min = 50, max = 1000, step = 10,
        default = HDR_DEFAULTS.HDRBrightness, get = getBright, set = setBright, format = Nits,
        tooltip = "Brightness of the world and the interface. Raise it until the UI looks as bright as your desktop." }
    options[#options + 1] = { type = "slider", name = "Highlight factor", min = 1, max = 2, step = 0.1,
        default = HDR_DEFAULTS.HDRFactor, get = getFactor, set = setFactor,
        format = function(v) return ("%.1fx"):format(v) end,
        tooltip = "How far bright parts of the world can go above Brightness (up to the peak). Raise in small steps; "
            .. "stop when the ground loses colour or texture." }
end

M = ns:NewModule("Graphics", {
    title = "Graphics",
    group = "General",
    alwaysOn = true,
    desc = "Graphics settings Blizzard's menu doesn't offer: always-on sharpening, retail's waypoint in the world, the Interact key taking what is in front of you, its loot sparkles and HDR output with its tuning. Takes over EllesmereUI's UI scale once (into the game's UI Scale setting).",
    options = options,
})

-- Defaults applied once, the first time KuroKit runs; after that the
-- checkboxes and sliders (the game's own settings) decide.
function M:OnEnable()
    -- UI scale (replaces EllesmereUI's fixed scale, which it sets on the UI
    -- directly with the game's own setting off): taken over once, while
    -- EllesmereUI is still installed, into the game's UI Scale setting
    -- (Options > Graphics), which keeps it from then on.
    if not self.db.uiScaleTaken then
        local eui = rawget(_G, "EllesmereUIDB")
        local scale = type(eui) == "table" and tonumber(eui.ppUIScale)
        if scale and scale > 0 then
            self.db.uiScaleTaken = true
            SetCVar("useUiScale", "1")
            SetCVar("uiScale", tostring(scale))
        end
    end
    if GetCVar(SPARKLE) ~= nil then
        if self.db.sparkles == nil then self.db.sparkles = true end
        ns:OutOfCombat(Sparkle)
        C_Timer.After(5, function() ns:OutOfCombat(Sparkle) end)
        ns:On("CVAR_UPDATE", SparkleSoon)
    end
    -- The Interact key's soft targeting: out of a fight and an instance (PLAYER_REGEN_DISABLED comes while the
    -- game still takes the change: given back then, before the fight's lockdown).
    if C_CVar and C_CVar.SetTempCVar then
        ns:OutOfCombat(Interact)
        ns:On("PLAYER_REGEN_DISABLED", function()
            interactFight = true
            Interact()
        end)
        ns:On("PLAYER_REGEN_ENABLED", function()
            interactFight = false
            Interact()
        end)
        ns:On("PLAYER_ENTERING_WORLD", function() ns:OutOfCombat(Interact) end)
        ns:On("ZONE_CHANGED_NEW_AREA", function() ns:OutOfCombat(Interact) end)
    end
    -- (Blizzard's marker frame may come after us: once more a little later, and when its addon loads)
    ns:OutOfCombat(Waypoint)
    C_Timer.After(5, function() ns:OutOfCombat(Waypoint) end)
    ns:On("ADDON_LOADED", function(_, name)
        if name == "Blizzard_QuestNavigation" then ns:OutOfCombat(Waypoint) end
    end)
    if not self.db.sharpenSeeded then
        self.db.sharpenSeeded = true
        setSharpen(true)
    end
    if GetCVar("HDROutput") ~= nil then
        ApplyHDROverrides()
        if not self.db.hdrSeeded then
            self.db.hdrSeeded = true
            for cvar, value in pairs(HDR_DEFAULTS) do SetCVarIf(cvar, tostring(value)) end
            SetHDR(true)
        end
    end
end
