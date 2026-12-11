-- Controller navigation (part of the Controller module): the D-pad walks the buttons of whatever window is
-- open, and the bar's bindings are back when the last one closes.
-- While a window is open (a vendor, the bags, the character, a trainer, the game menu ...):
--   * the D-pad moves a mark from button to button, to the nearest one in that direction; at a scrolling list's
--     first or last row shown (a trainer's spells) the list scrolls a row and the mark goes with it
--   * A clicks the marked button, X right-clicks it (sell, use, buy)
--   * Y takes what the marked button holds in hand, as a drag of it with the mouse does: a spell out of the
--     spellbook, a thing out of the bags, a macro. Modules/Controller.lua then lets a button of the
--     controller's bar, or a macro wheel's slice, take it
--   * B closes the window (Modules/Controller.lua's Escape) and with it this
-- The marked button shows its tooltip, as under the mouse. With a trigger held the D-pad and X are the bars'
-- as ever. Not in a fight, where no binding of ours may change: there the buttons are the bars'.
-- A pop-up question (buy this? bind this?) is walked too, but only beside an open window, and the mark starts
-- on its last button (the "no"): a question that comes up by itself (an invite, a duel) never takes A, which
-- you may be pressing to jump, and one that follows your own click isn't answered by the next press.
-- It stands aside for what has a controller view of its own: the Quest Dialogue (quests, gossip, books), the
-- Terrain Map, and the macro pad's grid or a macro wheel while one is up.
--
-- How: a look, a few times a second out of a fight (Modules/Controller.lua's, which looks for windows for B
-- anyway), at what is open: the game's panels, the game menu, the loot window, the bags, pop-up questions and
-- every window Escape closes (UISpecialFrames). With one open, override bindings of ours take the D-pad (a
-- plain button of ours, whose click moves the mark), A and X (a secure button of the game's "click" kind,
-- which passes the click on to the marked button: so the click is the game's own, and may buy, use or cast).
-- The buttons to walk are found when needed, by going through the open windows' children: shown, taking the
-- mouse, enabled, not cut off by a scrolling list's edge.
-- Cost: nothing while no window is open; with one, that look, and the children walked on each press.
local _, ns = ...

local Nav = {}
ns.ControllerNav = Nav

local OWNER, MOVE, CLICK = "KuroKitControllerNav", "KuroKitControllerNavMove", "KuroKitControllerNavClick"
local WAYS = { PADDUP = "up", PADDDOWN = "down", PADDLEFT = "left", PADDRIGHT = "right" }
local PANELS = { "left", "center", "right", "doublewide", "fullscreen" }
local DEPTH, MOST = 14, 600        -- how deep a window's children are walked, and how many buttons at most
local SMALL, LARGE = 8, 250000     -- a button's least side, and its largest area (a window-wide catch-all)
-- Windows with a controller view of their own, by the module that gives it.
local THEIRS = {
    QuestDialogue = { "GossipFrame", "QuestFrame", "ItemTextFrame" },
    TerrainMap = { "WorldMapFrame" },
}

local owner, mover, clicker, ring   -- our frames: the bindings' owner, the D-pad's button, A's, the mark
local on = false                    -- our bindings are set
local node                          -- the marked button
local lastX, lastY                  -- where the mark was last (for when its button is gone)
local known = {}                    -- [window] = true: open at the last look
local changed                       -- Modules/Controller.lua's "we took or gave back A"
local took                          -- and its "Y took something in hand"
local popups = {}                   -- [frame] = true: a pop-up question

local function Secret(v) return issecretvalue and issecretvalue(v) end

local function Shown(frame)
    return type(frame) == "table" and frame.IsShown and not (frame.IsForbidden and frame:IsForbidden())
        and frame:IsShown() and true or false
end

-- Another module's window is open: the controller is that module's.
local function Theirs()
    for module, names in pairs(THEIRS) do
        if ns:IsModuleEnabled(module) then
            for _, name in ipairs(names) do
                if Shown(_G[name]) then return true end
            end
        end
    end
    return false
end

-- The open windows.
local function Roots()
    local list, seen = {}, {}
    local function add(frame)
        if Shown(frame) and not seen[frame] then
            seen[frame] = true
            list[#list + 1] = frame
        end
    end
    if GetUIPanel then
        for _, key in ipairs(PANELS) do add(GetUIPanel(key)) end
    end
    add(GameMenuFrame)
    add(LootFrame)
    add(ContainerFrameCombinedBags)
    for i = 1, 13 do add(_G["ContainerFrame" .. i]) end
    for _, name in ipairs(UISpecialFrames or {}) do add(_G[name]) end
    -- (an open menu of the game's: the target's, from inspect, or one of ours; its lines are its buttons)
    if Menu and Menu.GetManager then
        local ok, opened = pcall(function() return Menu.GetManager():GetOpenMenu() end)
        if ok and type(opened) == "table" and opened.IsShown then add(opened) end
    end
    -- (pop-up questions: only beside a window)
    if #list > 0 then
        for i = 1, 4 do
            local question = _G["StaticPopup" .. i]
            if question then popups[question] = true end
            add(question)
        end
    end
    return list
end

-- A frame's middle and size on the screen (nil where the game keeps them to itself).
local function Place(frame)
    local x, y = frame:GetCenter()
    local w, h = frame:GetSize()
    local scale = frame:GetEffectiveScale()
    if not x or not y or not w or not h or not scale or Secret(x) or Secret(y) or Secret(w) or Secret(h)
        or Secret(scale) then
        return nil
    end
    return x * scale, y * scale, w * scale, h * scale
end

-- The buttons of a window to walk: out[#] = { frame, x, y }. clip: the scrolling list (or other cutting
-- frame) they are in, as { left, right, bottom, top }.
local function Walk(frame, depth, out, clip)
    if depth > DEPTH or #out >= MOST then return end
    for _, child in ipairs({ frame:GetChildren() }) do
        if not (child.IsForbidden and child:IsForbidden()) and child.IsShown and child:IsShown() then
            local x, y, w, h = Place(child)
            local inside = x and (not clip or (x >= clip[1] and x <= clip[2] and y >= clip[3] and y <= clip[4]))
            if inside and child:IsObjectType("Button") and child:IsMouseEnabled() and child:IsEnabled()
                and w >= SMALL and h >= SMALL and w * h <= LARGE and child ~= ring then
                out[#out + 1] = { frame = child, x = x, y = y }
            end
            local cuts = x and ((child.DoesClipChildren and child:DoesClipChildren())
                or child:IsObjectType("ScrollFrame"))
            Walk(child, depth + 1, out, cuts and { x - w / 2, x + w / 2, y - h / 2, y + h / 2 } or clip)
        end
    end
end

local function Buttons(roots)
    local out = {}
    for _, root in ipairs(roots) do Walk(root, 1, out) end
    return out
end

local function Good(frame)
    return frame ~= nil and not (frame.IsForbidden and frame:IsForbidden()) and frame:IsVisible() and true or false
end

-- A button's own script, run as the mouse would (its tooltip); what goes wrong in it stays there.
local function Run(frame, script)
    local fn = Good(frame) and frame:GetScript(script)
    if fn then pcall(fn, frame, false) end
end

-- The mark leaves a button: its own "mouse left", and its tooltip goes also where the button is hidden by
-- now (its window closed), which would otherwise leave the tooltip up until it fades by itself.
local function Leave(frame)
    Run(frame, "OnLeave")
    if frame.IsForbidden and frame:IsForbidden() then return end
    if GameTooltip and GameTooltip.IsOwned and GameTooltip:IsOwned(frame) then GameTooltip:Hide() end
end

-- The mark goes to a button (nil: nowhere).
local function Focus(to)
    if to == node then return end
    if node then Leave(node) end
    node = to
    clicker:SetAttribute("clickbutton", to)
    if not to then return ring:Hide() end
    local x, y = Place(to)
    if x then lastX, lastY = x, y end
    ring:ClearAllPoints()
    ring:SetPoint("TOPLEFT", to, "TOPLEFT", -3, 3)
    ring:SetPoint("BOTTOMRIGHT", to, "BOTTOMRIGHT", 3, -3)
    ring:Show()
    Run(to, "OnEnter")
end

-- The button nearest to a spot.
local function Nearest(buttons, x, y)
    local best, least
    for _, b in ipairs(buttons) do
        local far = (b.x - x) ^ 2 + (b.y - y) ^ 2
        if not least or far < least then best, least = b, far end
    end
    return best and best.frame
end

-- A window's first button: the one nearest its top left corner (a pop-up question's: its bottom right one).
local function First(root)
    local x, y, w, h = Place(root)
    if not x then return nil end
    if popups[root] then return Nearest(Buttons({ root }), x + w / 2, y - h / 2) end
    return Nearest(Buttons({ root }), x - w / 2, y + h / 2)
end

-- The scrolling list a button is in: the game's list of rows (a ScrollBox, which makes frames only for the rows
-- in sight, each row's frame telling its row) and that row's frame; else a plain scroll frame (every row a
-- frame of its own); nil for none.
local function ListOf(frame)
    local row, f = nil, frame
    for _ = 1, 8 do
        if not f or (f.IsForbidden and f:IsForbidden()) then return nil end
        if not row and f.GetElementData then row = f end
        if f.ScrollToElementDataIndex and f.FindElementDataIndex and f.FindElementData and f.FindFrame then
            return row and f or nil, row
        end
        if f ~= frame and f.IsObjectType and f:IsObjectType("ScrollFrame") and f.GetVerticalScrollRange then
            return f, nil
        end
        f = f.GetParent and f:GetParent() or nil
    end
end

-- A button that way still inside the list (by where the list stands on the screen).
local function Ahead(buttons, list, way, x, y)
    local lx, ly, lw, lh = Place(list)
    if not lx then return true end
    for _, b in ipairs(buttons) do
        local inside = math.abs(b.x - lx) <= lw / 2 and math.abs(b.y - ly) <= lh / 2
        local ahead = way == "down" and y - b.y or b.y - y
        if b.frame ~= node and inside and ahead > 4 then return true end
    end
    return false
end

local Move

-- The D-pad up or down at the list's first or last row in sight: the list scrolls a row (a row list: to the next
-- row, the mark onto its frame; a scroll frame: by the marked row's height, then the walk goes on as ever).
-- -> whether it scrolled. What goes wrong in the game's list stays there.
local function Scroll(way)
    local list, row = ListOf(node)
    if not list then return false end
    local buttons = Buttons(Roots())
    local x, y = Place(node)
    if not x or Ahead(buttons, list, way, x, y) then return false end
    local step = way == "down" and 1 or -1
    if row then
        local ok, frame = pcall(function()
            local at = list:FindElementDataIndex(row:GetElementData())
            local to = at and at + step
            local data = to and to >= 1 and list:FindElementData(to)
            if not data then return nil end
            list:ScrollToElementDataIndex(to, ScrollBoxConstants and ScrollBoxConstants.AlignNearest or -1, 0, true)
            return list:FindFrame(data) or false
        end)
        if not ok or frame == nil then return false end
        buttons = Buttons(Roots())
        for _, b in ipairs(buttons) do
            if b.frame == frame then
                Focus(frame)
                return true
            end
        end
        -- (the row is no button itself: the button nearest to it, or the nearest that way)
        local fx, fy = frame and Place(frame)
        if fx then Focus(Nearest(buttons, fx, fy)) else Move(way, true) end
        return true
    end
    local ok, moved = pcall(function()
        local now, range = list:GetVerticalScroll(), list:GetVerticalScrollRange()
        local to = math.max(0, math.min(range, now + step * (node:GetHeight() + 4)))
        if math.abs(to - now) < 1 then return false end
        list:SetVerticalScroll(to)
        return true
    end)
    if not (ok and moved) then return false end
    Move(way, true)
    return true
end

-- The D-pad: to the nearest button that way. One straight ahead beats a nearer one off to the side; with
-- none ahead within a quarter turn, the nearest one at all on that side. (again: a list has just scrolled)
function Move(way, again)
    if InCombatLockdown() or not on then return end
    local buttons = Buttons(Roots())
    if not Good(node) then return Focus(lastX and Nearest(buttons, lastX, lastY) or nil) end
    local x, y = Place(node)
    if not x then return end
    if not again and (way == "up" or way == "down") and Scroll(way) then return end
    local best, least, wide, wideLeast
    for _, b in ipairs(buttons) do
        if b.frame ~= node then
            local dx, dy = b.x - x, b.y - y
            local ahead, aside
            if way == "right" then ahead, aside = dx, dy
            elseif way == "left" then ahead, aside = -dx, dy
            elseif way == "up" then ahead, aside = dy, dx
            else ahead, aside = -dy, dx end
            aside = math.abs(aside)
            if ahead > 4 then
                if aside <= ahead then
                    local score = ahead + aside * 3
                    if not least or score < least then best, least = b.frame, score end
                else
                    local score = ahead + aside * 5
                    if not wideLeast or score < wideLeast then wide, wideLeast = b.frame, score end
                end
            end
        end
    end
    if best or wide then Focus(best or wide) end
end

-- Y: what the marked button holds, in hand. A spell of the spellbook is asked of the game directly (the
-- spellbook's own drag script also writes on its frames, which is its own code's to do); anything else by the
-- button's own drag script, as the mouse would run it.
local function Take()
    if InCombatLockdown() or not on or not Good(node) then return end
    local item = node:GetParent()
    local slot, bank = item and item.slotIndex, item and item.spellBank
    if type(slot) == "number" and bank ~= nil and item.OnIconDragStart and C_SpellBook
        and C_SpellBook.PickupSpellBookItem then
        pcall(C_SpellBook.PickupSpellBookItem, slot, bank)
    else
        local fn = node:GetScript("OnDragStart")
        if not fn then return end
        pcall(fn, node, "LeftButton")
    end
    if took then ns.safecall(took) end
end

-- The macro pad's grid or a macro wheel is up: the D-pad and A are theirs.
local function Busy()
    return (ns.ControllerPad and ns.ControllerPad.IsOpen()) or (ns.ControllerWheel and ns.ControllerWheel.IsOpen())
        or false
end

local function Build()
    if owner then return end
    owner = CreateFrame("Frame", OWNER, UIParent)
    mover = CreateFrame("Button", MOVE, UIParent)
    mover:RegisterForClicks("AnyDown")
    mover:SetScript("OnClick", function(_, way)
        if way == "take" then return ns.safecall(Take) end
        ns.safecall(Move, way)
    end)
    -- (the game's own "click" action: the press is passed on to the marked button, on the key's way up, as a
    -- mouse click is)
    clicker = CreateFrame("Button", CLICK, UIParent, "SecureActionButtonTemplate")
    clicker:RegisterForClicks("AnyDown", "AnyUp")
    clicker:SetAttribute("useOnKeyDown", false)
    clicker:SetAttribute("type", "click")
    ring = CreateFrame("Frame", nil, UIParent)
    ring:SetFrameStrata("TOOLTIP")
    ring:Hide()
    local fill = ring:CreateTexture(nil, "BACKGROUND")
    fill:SetAllPoints(ring)
    fill:SetColorTexture(1, 0.82, 0, 0.12)
    for _, edge in ipairs({ { "TOPLEFT", "TOPRIGHT", nil, 2 }, { "BOTTOMLEFT", "BOTTOMRIGHT", nil, 2 },
        { "TOPLEFT", "BOTTOMLEFT", 2, nil }, { "TOPRIGHT", "BOTTOMRIGHT", 2, nil } }) do
        local line = ring:CreateTexture(nil, "OVERLAY")
        line:SetColorTexture(1, 0.82, 0, 1)
        line:SetPoint(edge[1], ring, edge[1])
        line:SetPoint(edge[2], ring, edge[2])
        if edge[3] then line:SetWidth(edge[3]) else line:SetHeight(edge[4]) end
    end
    -- (the marked button gone, or the macro pad's grid up: seen at once, so that A is never a click on a
    -- button of a window that has closed)
    ring:SetScript("OnUpdate", function()
        if not on then return end
        if not Good(node) or Busy() then ns.safecall(Nav.Look, true) end
    end)
end

-- (keep: only aside for a moment; the windows stay known, so the mark comes back where it was)
local function Off(keep)
    if not on then return end
    on = false
    ClearOverrideBindings(owner)
    Focus(nil)
    ring:ClearAllPoints()
    if not keep then wipe(known) end
    if changed then ns.safecall(changed) end
end

local function On()
    if on then return end
    on = true
    for key, way in pairs(WAYS) do SetOverrideBindingClick(owner, true, key, MOVE, way) end
    SetOverrideBindingClick(owner, true, "PAD1", CLICK, "LeftButton")
    SetOverrideBindingClick(owner, true, "PAD3", CLICK, "RightButton")
    SetOverrideBindingClick(owner, true, "PAD4", MOVE, "take")
    if changed then ns.safecall(changed) end
end

-- From Modules/Controller.lua, out of a fight: what is open now. active: the controller is what you play with
-- and our bindings are on. aside: A is something else for a moment (it places what waits for a place, or the
-- buttons put what is in hand on the controller's bar).
function Nav.Look(active, aside)
    if InCombatLockdown() then return end
    if active and aside then
        if owner then Off(true) end
        return
    end
    local roots = active and not Busy() and not Theirs() and Roots()
    if not roots or #roots == 0 then
        if owner then Off() end
        return
    end
    Build()
    On()
    -- (a window that wasn't open before: the mark goes to it)
    local newest
    for _, root in ipairs(roots) do
        if not known[root] then newest = root end
    end
    wipe(known)
    for _, root in ipairs(roots) do known[root] = true end
    if newest then
        local first = First(newest)
        if first then return Focus(first) end
    end
    if not Good(node) then
        local buttons = Buttons(roots)
        Focus(lastX and Nearest(buttons, lastX, lastY) or First(roots[1]))
    end
end

-- A fight starts (bindings are still ours to change in this moment): the buttons are the bars' again.
function Nav.Stop()
    if owner and not InCombatLockdown() then Off() end
end

function Nav.IsOn() return on end
function Nav.Setup(fn, taken) changed, took = fn, taken end
