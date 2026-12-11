-- Controller bar: the controller's own action bar, shown in place of the keyboard's bars while the controller
-- is in hand (Modules/Controller.lua binds the buttons and says when and what to show; this file knows the
-- slots, presses them and draws them).
-- The game keeps the actions of its gamepad bars in action slots of their own, past the keyboard bars' (181 on
-- in this build): plain action slots, kept with your character as the keyboard bars' are. On a handheld DS
-- Forever fills them (a trigger with a button is a place there). This bar presses and shows those same slots, so
-- a spell is on the same trigger and button on both devices with nothing to copy, and the keyboard's bars are
-- the keyboard's alone.
--   * a place: a layer (1 none, 2 the left trigger, 3 the right one, 4 both) and one of eight buttons (the D-pad
--     left, up, right, down, then X Y B A). The first layer's X Y B A have no slot of the game's: there they are
--     its interact, inspect, back and jump. X's and Y's of that layer, and a grip's, get a slot of ours: the
--     last bar of the game's last gamepad page (Own), which a handheld only shows after paging there.
--   * pressed by a secure action button of ours for each slot (made out of combat, bound by the Controller), on
--     the press, not the release.
--   * shown as the controller lies in your hands: the D-pad's four as a cross on the left, X Y B A as a diamond
--     on the right, the grips between. Each place is a large icon, what the button does now, with three small
--     ones on its edge: the left trigger's at the top left, the right trigger's at the top right, both triggers'
--     at the bottom. Hold a trigger and its layer takes the large spots; what you get on letting go waits in
--     that trigger's small spot.
--     Drawn as the game draws its own gamepad bar (Blizzard_GamepadActionBars: its art, by the same names): the
--     D-pad's places square, the face buttons' round, each with its drop shadow and border, the border pressed
--     while its button is down; an empty place shows the game's own picture of its button. A button's job has
--     the game's icon for it where the game has one: jump, back (our cancel), interact; the mount the game's
--     "random favorite mount", the buff the Buff Helper's offer (grey while there is none). Other jobs say
--     their word.
--     Drawn by us, not with the game's action button template: a button of that template made by an addon joins
--     the game's own lists of action buttons, and its taint then reaches the default bars. So each spot is a
--     plain frame (which may be shown, hidden and moved in a fight, as the swap needs): the icon, the cooldown
--     (the game's own duration object, which may be kept from addons in a fight and is only handed on), a count
--     for what is used up, grey / blue / red for not usable / no mana / out of range. A spot is no button to
--     cast with: the mouse on it is its tooltip.
--   * filled with the mouse: something on the cursor dropped or clicked on a spot is placed in its slot; dragged
--     off with the game's "pick up action" modifier (Shift) it is picked up; dragged with Alt the whole bar
--     moves (kept). While arranging (/kk controller arrange) the bar stays up on mouse and keyboard, a plain
--     drag picks up, and the empty small spots show. Never in a fight.
-- Cost: nothing while hidden; shown, a look at each filled spot's range and usability five times a second, and
-- the bars' own events.
local _, ns = ...

local Bar = {}
ns.ControllerBar = Bar

-- (a small spot hangs on its large one's corner a pixel out; the gap between the two at the top is the button's
-- picture's, Modules/Controller.lua's GLYPH: BIG - 2 * (SMALL - OUT) wide, so it fits between them)
local BIG, SMALL, OUT = 50, 28, 15      -- a large spot, a small one, and how far a small one sticks out of it
local PITCH = 66                        -- from a group's middle to each of its four places
local GROUP = 2 * PITCH + BIG + 2 * OUT -- a group's width and height
local GRIP, GRIP_GAP = 38, 10           -- a grip's spot, and the room between two
local MID, MID_BARE = 2 * GRIP + 3 * GRIP_GAP, 20   -- between the groups: with grips, without
local TICK = 0.2                        -- seconds between looks at range and usability
local PRESS = "KuroKitControllerSlot"   -- the secure buttons' names, the slot's number after
local WHERE = { "BOTTOM", "BOTTOM", 0, 36 }   -- where the bar stands until you move it
-- Where a place stands: its group (1 the D-pad's, 2 the face buttons'), then right and up from its middle.
local AT = { { 1, -1, 0 }, { 1, 0, 1 }, { 1, 1, 0 }, { 1, 0, -1 }, { 2, -1, 0 }, { 2, 0, 1 }, { 2, 1, 0 },
    { 2, 0, -1 } }
-- A place's small spots, by the layer each is for (2 the left trigger, 3 the right one, 4 both): the corner or
-- edge of the large spot it hangs on, and which way it sticks out (right, up).
local SPOTS = { [2] = { "TOPLEFT", -1, 1 }, [3] = { "TOPRIGHT", 1, 1 }, [4] = { "BOTTOM", 0, -1 } }
local EVENTS = { "ACTIONBAR_SLOT_CHANGED", "ACTIONBAR_PAGE_CHANGED", "UPDATE_BONUS_ACTIONBAR",
    "UPDATE_SHAPESHIFT_FORM", "UPDATE_MACROS", "SPELL_UPDATE_ICON", "PLAYER_ENTERING_WORLD",
    "ACTIVE_TALENT_GROUP_CHANGED", "CURSOR_CHANGED", "ACTIONBAR_UPDATE_COOLDOWN", "SPELL_UPDATE_COOLDOWN" }
local COOLDOWN_ONLY = { ACTIONBAR_UPDATE_COOLDOWN = true, SPELL_UPDATE_COOLDOWN = true }
local HINT = "Drop spells on the spots, or click one for a window, an emote or another action; drag one off to "
    .. "take it. Hold Shift or Ctrl for a trigger's layer. Alt-drag moves the bar. /kk controller arrange again "
    .. "when done."

-- The game's gamepad bar art (Blizzard_GamepadActionBars/ActionBarButton.lua), by a spot's shape: the mask its
-- pictures are cut to, the shadow under it, its border, pressed, and under the mouse.
local ART = {
    square = { mask = "SquareMask", shadow = "gamepad-actionbar-squareslot-dropshadow",
        normal = "gamepad-actionbar-squareslot-border-normal", pressed = "gamepad-actionbar-squareslot-border-pressed",
        hover = "gamepad-actionbar-squareslot-border-hover" },
    circle = { mask = "CircleMask", shadow = "gamepad-actionbar-circleslot-dropshadow",
        normal = "gamepad-actionbar-circleslot-border-normal", pressed = "gamepad-actionbar-circleslot-border-pressed",
        hover = "gamepad-actionbar-circleslot-border-hover",
        swipe = "Interface\\CharacterFrame\\TempPortraitAlphaMask" },
}
-- An empty place's picture, the game's own for its button: the D-pad's four by their way, the face buttons'
-- four (left, top, right, bottom) by how the controller labels them (its mapped state's labelStyle).
local DPAD = { "left", "up", "right", "down" }
local XBOX = { "xbox-x", "xbox-y", "xbox-b", "xbox-a" }
local FACES = { Generic = XBOX, Letters = XBOX, Reverse = { "xbox-y", "xbox-x", "xbox-a", "xbox-b" },
    Shapes = { "ps-square", "ps-triangle", "ps-circle", "ps-cross" } }
local EMPTY = "gamepad-actionbar-slot-bg-empty"   -- (a small spot's, a grip's)
-- A job's icon (a word not here is said): the game's atlas, or a picture (a spell's first, where it has one).
local JOB_ART = {
    jump = { atlas = "gamepad-ability-icon-jump" },
    cancel = { atlas = "128-redbutton-exit" },
    interact = { file = "Interface\\Cursor\\Interact" },
    -- (the game's "Summon Random Favorite Mount", as the mount journal shows it: what our mount button does)
    mount = { spell = 150544, file = "Interface\\Icons\\ACHIEVEMENT_GUILDPERK_MOUNTUP", crop = true },
    -- (what the Buff Helper offers now; while it offers nothing, a buff's picture in grey)
    buff = { offer = "KuroKitBuffButton", file = "Interface\\Icons\\Spell_Holy_WordFortitude", crop = true },
    -- (the game's gamepad interface's own: its inspect, and its menu wheel's bags and game menu)
    inspect = { atlas = "crosshair_inspect_32" },
    start = { atlas = "gamepad-radial-icon-bags" },
    menuwheel = { atlas = "gamepad-radial-icon-gamemenu" },
}

local function Secret(v) return issecretvalue and issecretvalue(v) end

-- A plain answer of the game's: nil where it has none, fails, or keeps it from addons.
local function Ask(fn, ...)
    if not fn then return nil end
    local ok, a, b = pcall(fn, ...)
    if not ok or Secret(a) or Secret(b) then return nil end
    return a, b
end

---------------------------------------------------------------------------
-- The slots
---------------------------------------------------------------------------
-- -> the first storage slot, the places a bar, how many of the first bar's are kept for the game's own jobs,
-- the pages, the places a page (nil: this game has no such storage)
local function Storage()
    local K = Constants and Constants.GamepadActionBarConstants
    local first = C_GamepadUI and Ask(C_GamepadUI.GetFirstGamepadActionStorageSlotIndex)
    if type(first) ~= "number" or not K then return nil end
    return first, K.NUM_SLOTS_PER_GAMEPAD_ACTION_BAR or 8, K.NUM_RESERVED_SLOTS_PER_GAMEPAD_ACTION_BAR_PAGE_UNIT or 4,
        K.NUM_STANDARD_PAGES_PER_GAMEPAD_ACTION_BAR_PAGE_UNIT or 3,
        K.NUM_PAGEABLE_SLOTS_PER_GAMEPAD_ACTION_BAR_PAGE_UNIT_STANDARD_PAGE or 32
end

local function Valid(slot)
    if Ask(C_GamepadUI.IsValidGamepadActionStorageSlotIndex, slot) == false then return nil end
    return slot
end

-- The action slot of a place on the first page (the game's own sum, Blizzard_GamepadActionBars/
-- ActionBindingUtil.lua: the bars one after the other, the first bar's kept places left out); nil for a place
-- that has none.
function Bar.Slot(layer, place)
    local first, perBar, kept = Storage()
    if not first or place < 1 or place > perBar or layer < 1 or layer > 4 then return nil end
    if layer == 1 and place > perBar - kept then return nil end
    return Valid(first + (layer - 1) * perBar + place - 1 - (layer > 1 and kept or 0))
end

-- A slot of our own, for a button that has no place of the game's (X and Y without a trigger, a grip): one of
-- the last bar of the last page, by its number there (1-8). The same storage, so kept with your character; a
-- handheld shows it only on its third page, with both triggers held.
function Bar.Own(index)
    local first, perBar, kept, pages, perPage = Storage()
    if not first or index < 1 or index > perBar then return nil end
    return Valid(first + pages * (perPage - kept) - perBar + index - 1)
end

-- The binding command that presses a slot: a click on the secure action button of ours for it.
function Bar.Command(slot) return "CLICK " .. PRESS .. slot .. ":LeftButton" end

local presses = {}
local bySlot = {}           -- [slot] = the spot that shows it now

-- The secure button for a slot (made here, out of combat) -> whether it is there.
function Bar.Press(slot)
    if presses[slot] then return true end
    if InCombatLockdown() then return false end
    local button = CreateFrame("Button", PRESS .. slot, UIParent, "SecureActionButtonTemplate")
    button:RegisterForClicks("AnyDown", "AnyUp")
    button:SetAttribute("useOnKeyDown", true)
    button:SetAttribute("type", "action")
    button:SetAttribute("action", slot)
    -- (after the game's own click: the spot that shows this slot is lit while its button is down)
    button:SetScript("PostClick", function(_, _, down)
        local spot = bySlot[slot]
        if spot then spot.push:SetShown(down and true or false) end
    end)
    presses[slot] = button
    return true
end

---------------------------------------------------------------------------
-- The spots
---------------------------------------------------------------------------
local frame, hint, db
local clusters, grips = {}, {}      -- [place] = { the large spot, [2] [3] [4] = the small ones }; the grips' spots
local shown                         -- what the Controller last gave to show
local held = 1                      -- the layer the triggers held now make
local notes = {}                    -- [place] = a word over its large spot while no trigger is held
local arranging, open = false, false   -- being filled; the empty small spots show (that, or a full cursor)
local mid                           -- the room between the groups as last laid out
local labels = "Generic"            -- how the controller labels its face buttons (see FACES)

-- How the controller in hand labels its face buttons, as the game's own bar asks it.
local function Labels()
    local id = C_GamePad and Ask(C_GamePad.GetActiveDeviceID)
    local state = id and Ask(C_GamePad.GetDeviceMappedState, id)
    local style = type(state) == "table" and state.labelStyle
    return FACES[style] and style or "Generic"
end

-- An empty spot's picture: a place's large spot the game's for its button, any other the plain empty slot.
local function EmptyArt(spot)
    local place = spot.large and spot.place
    if not place then return EMPTY end
    if place <= 4 then return "gamepad-actionbar-squareslot-generic-dpad" .. DPAD[place] .. "-normal" end
    return "gamepad-actionbar-circleslot-" .. FACES[labels][place - 4] .. "-normal"
end

-- A job's icon on a spot -> whether it has one (then shown in place of anything else).
local function JobArt(spot, job)
    local art = job and JOB_ART[job]
    local texture = spot.special
    if not art then
        texture:Hide()
        return false
    end
    local grey = false
    if art.atlas then
        texture:SetAtlas(art.atlas)
    else
        local file = art.spell and C_Spell and Ask(C_Spell.GetSpellTexture, art.spell) or art.file
        if art.offer then
            local offer = _G[art.offer]
            local shown = offer and offer:IsShown() and offer.icon and offer.icon:GetTexture()
            grey = not shown
            file = shown or file
        end
        texture:SetTexture(file)
        if art.crop then texture:SetTexCoord(0.08, 0.92, 0.08, 0.92) else texture:SetTexCoord(0, 1, 0, 1) end
    end
    texture:SetDesaturated(grey)
    texture:SetAlpha(grey and 0.6 or 1)
    texture:Show()
    return true
end

local function Has(slot)
    local ok, has = pcall(C_ActionBar.HasAction, slot)
    if not ok then return false end
    return Secret(has) or (has and true or false)
end

local function Cool(spot)
    local slot = spot.has and not spot.covered and spot.slot
    if not slot then return spot.cooldown:Clear() end
    local ok, duration = pcall(C_ActionBar.GetActionCooldownDuration, slot)
    if ok and duration then spot.cooldown:SetCooldownFromDurationObject(duration) end
end

-- What changes as you play: in range, usable, how many are left.
local function Live(spot)
    if spot.covered and spot.said == "buff" then JobArt(spot, "buff") end   -- (the offer changes as you go)
    local slot = spot.has and spot.slot
    if not slot then return end
    local usable, noMana = Ask(C_ActionBar.IsUsableAction, slot)
    if Ask(C_ActionBar.IsActionInRange, slot) == false then
        spot.icon:SetVertexColor(0.85, 0.2, 0.2)
    elseif usable then
        spot.icon:SetVertexColor(1, 1, 1)
    elseif noMana then
        spot.icon:SetVertexColor(0.5, 0.5, 1)
    elseif usable == false then
        spot.icon:SetVertexColor(0.4, 0.4, 0.4)
    end
    if spot.counts then
        -- (a number the game may keep from addons in a fight: only handed on to the text)
        local ok, text = pcall(C_ActionBar.GetActionDisplayCount, slot)
        if ok then spot.count:SetText(text) end
    end
end

local function Fill(spot)
    local slot, texture = spot.slot, nil
    if slot and Has(slot) then
        -- (a picture the game may keep from addons: only handed on to the texture)
        local ok, got = pcall(C_ActionBar.GetActionTexture, slot)
        if ok then texture = got end
    end
    spot.has = Secret(texture) or texture ~= nil
    -- (what it says: a note over its spell, or its job where it has no slot; an icon where there is one for it)
    spot.said = spot.note or (not spot.has and spot.job) or nil
    spot.covered = JobArt(spot, spot.said)
    spot.icon:SetTexture(texture)
    spot.icon:SetShown(spot.has and not spot.covered)
    spot.icon:SetVertexColor(1, 1, 1)
    spot.push:Hide()
    if spot.label then spot.label:SetText(not spot.covered and spot.said or "") end
    local bare = not spot.has and not spot.covered and not spot.said
    spot.empty:SetAtlas(EmptyArt(spot))
    spot.empty:SetShown(bare)
    spot.backdrop:SetAlpha(spot.covered and 1 or bare and 0.35 or 0.7)
    spot.counts = spot.count ~= nil and spot.has
        and (Ask(C_ActionBar.IsConsumableAction, slot) or Ask(C_ActionBar.IsStackableAction, slot)) and true or false
    if spot.count and not spot.counts then spot.count:SetText("") end
    -- (a large spot is always there; a small one where it holds something, or while there is something to drop)
    spot:SetShown(not spot.off and (spot.large or spot.has or (open and slot ~= nil)) and true or false)
    Cool(spot)
    Live(spot)
end

local function Each(fn)
    for _, cluster in pairs(clusters) do
        for _, spot in pairs(cluster) do
            if not spot.off then fn(spot) end
        end
    end
    for _, spot in ipairs(grips) do
        if not spot.off then fn(spot) end
    end
end

-- What each spot shows now: a place's large spot the layer held, the small spot of that layer what you get on
-- letting go (the first layer's), the other small spots their own layers.
local function Assign()
    wipe(bySlot)
    labels = Labels()
    open = arranging or (GetCursorInfo and GetCursorInfo() ~= nil) or false
    for place, cluster in pairs(clusters) do
        local spec = shown and shown.places[place]
        for k, spot in pairs(cluster) do
            local layer = k == 1 and held or (k ~= held and k or 1)
            spot.off = spec == nil
            spot.slot = spec and spec.slots[layer] or nil
            spot.job = spec and spec.jobs and spec.jobs[layer] or nil
            spot.note = k == 1 and layer == 1 and notes[place] or nil
            if spot.slot then bySlot[spot.slot] = spot end
            Fill(spot)
        end
    end
    for i, spot in ipairs(grips) do
        local spec = shown and shown.grips[i]
        spot.off = spec == nil
        spot.slot, spot.job = spec and spec.slot or nil, spec and spec.job or nil
        if spot.slot then bySlot[spot.slot] = spot end
        Fill(spot)
    end
end

local function Stand()
    local where = db and db.bar or WHERE
    frame:ClearAllPoints()
    frame:SetPoint(where[1], UIParent, where[2], where[3], where[4])
end

-- (while arranging, a click with nothing in hand) A window, an emote or another action for a spot: one of our
-- macros put there (what lay there let go of), or the spot emptied.
local function Choose(spot)
    local pad = ns.ControllerPad
    if not (pad and pad.Choose and pad.Macro) then return end
    pad.Choose(spot, "A window, an emote or another action", function(entry)
        if InCombatLockdown() or not spot.slot then return end
        if not entry then
            if spot.has then
                PickupAction(spot.slot)
                ClearCursor()
            end
            return Assign()
        end
        local name = pad.Macro(entry)
        if not name then return ns:Print("Controller: no room for another macro (the account's are full)") end
        PickupMacro(name)
        PlaceAction(spot.slot)
        ClearCursor()
        Assign()
    end, "bar")
end

local function Drop(spot)
    if not spot.slot or InCombatLockdown() then return end
    if GetCursorInfo() then
        PlaceAction(spot.slot)
        return Assign()
    end
    if arranging then Choose(spot) end
end

-- A spot: size, large (a place's own, or a grip's), shape ("square" or "circle"), the place it is of.
local function Spot(size, large, shape, place)
    local art = ART[shape]
    local spot = CreateFrame("Button", nil, frame)
    spot.large, spot.place = large, place
    spot:SetSize(size, size)
    -- (the pictures are cut to the shape, a little inside its border: the game's 3 of 40)
    local inset = math.max(2, math.floor(size * 3 / 40 + 0.5))
    local mask = spot:CreateMaskTexture()
    mask:SetAtlas(art.mask)
    mask:SetPoint("TOPLEFT", inset, -inset)
    mask:SetPoint("BOTTOMRIGHT", -inset, inset)
    local function Cut(texture)
        texture:SetAllPoints(mask)
        texture:AddMaskTexture(mask)
        return texture
    end
    local shadow = spot:CreateTexture(nil, "BACKGROUND", nil, -1)
    shadow:SetAllPoints(spot)
    shadow:SetAtlas(art.shadow)
    spot.backdrop = Cut(spot:CreateTexture(nil, "BACKGROUND", nil, 0))
    spot.backdrop:SetColorTexture(0, 0, 0, 1)
    spot.empty = spot:CreateTexture(nil, "BACKGROUND", nil, 1)
    spot.empty:SetAllPoints(spot)
    spot.special = Cut(spot:CreateTexture(nil, "BACKGROUND", nil, 2))
    spot.special:Hide()
    spot.icon = Cut(spot:CreateTexture(nil, "ARTWORK"))
    spot.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    spot.cooldown = CreateFrame("Cooldown", nil, spot, "CooldownFrameTemplate")
    spot.cooldown:SetAllPoints(mask)
    if art.swipe and spot.cooldown.SetSwipeTexture then spot.cooldown:SetSwipeTexture(art.swipe) end
    if not large and spot.cooldown.SetHideCountdownNumbers then spot.cooldown:SetHideCountdownNumbers(true) end
    -- (over the cooldown: the border, pressed while its button is down, lit under the mouse; the count, the
    -- button's picture, a word)
    local top = CreateFrame("Frame", nil, spot)
    top:SetAllPoints(spot)
    top:SetFrameLevel(spot.cooldown:GetFrameLevel() + 1)
    local border = top:CreateTexture(nil, "ARTWORK")
    border:SetAllPoints(spot)
    border:SetAtlas(art.normal)
    spot.push = top:CreateTexture(nil, "ARTWORK", nil, 1)
    spot.push:SetAllPoints(spot)
    spot.push:SetAtlas(art.pressed)
    spot.push:Hide()
    spot.hover = top:CreateTexture(nil, "ARTWORK", nil, 2)
    spot.hover:SetAllPoints(spot)
    spot.hover:SetAtlas(art.hover)
    spot.hover:Hide()
    if large then
        spot.label = top:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        spot.label:SetPoint("CENTER")
        spot.label:SetWidth(size + 12)
        spot.label:SetWordWrap(false)
        spot.count = top:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
        spot.count:SetPoint("BOTTOMRIGHT", -2, 2)
        spot.glyph = top:CreateFontString(nil, "OVERLAY", "GameFontHighlightMedium")
        spot.glyph:SetPoint("CENTER", spot, "TOP", 0, 0)
    end
    spot:RegisterForDrag("LeftButton")
    spot:SetScript("OnEnter", function(self)
        self.hover:Show()
        if not (self.has and self.slot) then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetAction(self.slot)
        GameTooltip:Show()
    end)
    spot:SetScript("OnLeave", function(self)
        self.hover:Hide()
        GameTooltip:Hide()
    end)
    spot:SetScript("OnClick", function(self) ns.safecall(Drop, self) end)
    spot:SetScript("OnReceiveDrag", function(self) ns.safecall(Drop, self) end)
    spot:SetScript("OnDragStart", function(self)
        if IsAltKeyDown() then
            frame.moving = true
            return frame:StartMoving()
        end
        if self.has and self.slot and (arranging or IsModifiedClick("PICKUPACTION")) and not InCombatLockdown() then
            PickupAction(self.slot)
            Assign()
        end
    end)
    spot:SetScript("OnDragStop", function()
        if not frame.moving then return end
        frame.moving = nil
        frame:StopMovingOrSizing()
        local point, _, relative, x, y = frame:GetPoint(1)
        if db and point then db.bar = { point, relative, x, y } end
    end)
    return spot
end

-- The room between the groups (wider with grips), and every place's stand beside it.
local function Lay(wide)
    if wide == mid then return end
    mid = wide
    frame:SetSize(2 * GROUP + wide, GROUP)
    for place, cluster in pairs(clusters) do
        local at = AT[place]
        local x = (at[1] == 1 and GROUP / 2 or GROUP + wide + GROUP / 2) + at[2] * PITCH
        cluster[1]:ClearAllPoints()
        cluster[1]:SetPoint("CENTER", frame, "LEFT", x, at[3] * PITCH)
    end
end

local function Build()
    frame = CreateFrame("Frame", "KuroKitControllerBar", UIParent)
    frame:SetFrameStrata("MEDIUM")
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:Hide()
    local step = OUT - SMALL / 2    -- a small spot's middle: this far out from the corner or edge it hangs on
    for place = 1, #AT do
        local shape = AT[place][1] == 1 and "square" or "circle"   -- (as the game's: the D-pad square)
        local large = Spot(BIG, true, shape, place)
        local cluster = { large }
        for layer, small in pairs(SPOTS) do
            local spot = Spot(SMALL, false, shape, place)
            spot:SetPoint("CENTER", large, small[1], small[2] * step, small[3] * step)
            -- (over the large spot's cooldown and words)
            spot:SetFrameLevel(large:GetFrameLevel() + 4)
            cluster[layer] = spot
        end
        clusters[place] = cluster
    end
    hint = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    hint:SetPoint("BOTTOM", frame, "TOP", 0, 8)
    hint:SetWidth(2 * GROUP + MID)
    hint:SetJustifyH("CENTER")
    hint:SetText(HINT)
    hint:Hide()
    Lay(MID_BARE)
    Stand()
    for _, event in ipairs(EVENTS) do
        if C_EventUtils and C_EventUtils.IsEventValid and C_EventUtils.IsEventValid(event) then
            frame:RegisterEvent(event)
        end
    end
    frame:SetScript("OnEvent", function(self, event)
        if not self:IsShown() then return end
        if COOLDOWN_ONLY[event] then return ns.safecall(Each, Cool) end
        ns.safecall(Assign)
    end)
    frame.since = 0
    frame:SetScript("OnUpdate", function(self, elapsed)
        self.since = self.since + elapsed
        if self.since < TICK then return end
        self.since = 0
        ns.safecall(Each, Live)
    end)
end

-- The layer the triggers held now make: its spells take the large spots.
function Bar.Held(layer)
    layer = layer or 1
    if layer == held then return end
    held = layer
    if frame and frame:IsShown() then Assign() end
end

-- A word over a place's large spot while no trigger is held (what X does now: "interact"); nil for none.
function Bar.Note(place, text)
    if not place or notes[place] == text then return end
    notes[place] = text
    if frame and frame:IsShown() then Assign() end
end

-- From Modules/Controller.lua: what to show, or nil for nothing.
-- data = { places = { [place 1-8] = { glyph = the button's picture, slots = { [layer] = an action slot },
--   jobs = { [layer] = a word, where the button has a job in place of a slot } } }, grips = { { name, at = { its
--   column (1 left, 2 right), its row (1 upper, 2 lower) }, slot or job } }, held = the layer held now,
--   arrange = the bar is being filled, db = the Controller's settings (the bar's stand is kept there) }
function Bar.Show(data)
    if not data then
        shown = nil
        if frame then frame:Hide() end
        return
    end
    shown, db, arranging, held = data, data.db, data.arrange and true or false, data.held or 1
    if not frame then Build() end
    local step = (GRIP + GRIP_GAP) / 2
    for i, spec in ipairs(data.grips) do
        if not grips[i] then grips[i] = Spot(GRIP, true, "square") end
        grips[i]:ClearAllPoints()
        grips[i]:SetPoint("CENTER", frame, "CENTER", (spec.at[1] == 1 and -1 or 1) * step,
            (spec.at[2] == 1 and 1 or -1) * step)
        grips[i].glyph:SetText(spec.name or "")
    end
    Lay(#data.grips > 0 and MID or MID_BARE)
    for place, cluster in pairs(clusters) do
        cluster[1].glyph:SetText(data.places[place] and data.places[place].glyph or "")
    end
    hint:SetShown(arranging)
    Assign()
    frame:Show()
end

function Bar.IsShown() return frame ~= nil and frame:IsShown() end

-- For tools/tests/controller_test.py: a place's spots ({ [1] = the large one, [2] [3] [4] = the small ones }),
-- or a grip's spot by its number.
function Bar.Look(place, grip)
    if grip then return grips[grip] end
    return clusters[place] or {}
end

-- /kk controller arrange reset: back where it stood before you moved it.
function Bar.Reset(settings)
    db = settings or db
    if db then db.bar = nil end
    if frame then Stand() end
end
