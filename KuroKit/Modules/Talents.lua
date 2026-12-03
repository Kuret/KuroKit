-- Talent planner: plan your talents ahead in the game's own talent window.
-- Click a talent you can't buy yet (no point left, or its requirements not
-- met by what you have): it joins your plan, shown as "+1" on the button
-- with the level it comes at. Ranks planned in stages show as such ("+3+2":
-- three, other talents, then two more) and the talent's tooltip says which
-- ranks come at which levels. Right-click takes a planned rank off again.
-- The talent that comes next in the plan is ringed in blue (a second ring
-- rippling out of it while you have a point to spend), and a level-up names
-- it in chat. Buying a talent the
-- usual way is the usual way: a plan only records what comes after.
-- (In place of the Talents Forever addon: its planned route and next-pick
-- mark, without its own window, build sharing, trainer and price features.)
--
-- A plan is a route: an ordered list of { node, rank } ("this talent to this
-- rank"). A pick is done once you have that rank, so buying talents moves
-- the route along by itself, and after a respec it starts over.
-- One route per character and talent spec (dual spec: the talent window's
-- two tabs each show and take their own; the second can be planned while
-- the first is active, its buttons are locked but still report clicks).
--
-- The rules a planned pick must meet come from the game's own data for the
-- tree (nothing about classes or tiers is written down here):
--   * the talent's maximum rank
--   * the talents it hangs under (the tree's edges): maxed first
--   * its gate: points spent in its own tree (its node group's condition,
--     "spentAmountRequired"), counted over what you have plus the plan
--   * the points a character gets in all
-- So a plan can always be bought in its order.
--
-- How: the talent window (Blizzard_PlayerSpells, loaded on demand) announces
-- every click on a talent button before it looks whether the rank can be
-- bought (EventRegistry "TalentButton.OnClick"): a left click the game won't
-- act on is a planning click. The marks are our own frames on Blizzard's
-- buttons (pooled: set again whenever the window rebuilds or updates them).
-- The tooltip line is added when the window says a talent's tooltip is built
-- ("TalentDisplay.TooltipCreated"); no method of a button is called for it.
-- Nothing of the window is replaced and it is never opened or closed here.
-- Cost: nothing while the talent window is closed.
local _, ns = ...

local M = ns:NewModule("Talents", {
    title = "Talent Planner",
    group = "Gameplay",
    desc = "Plan talents ahead in the talent window: click talents beyond your points and they join your plan "
        .. "(right-click removes one). The next one in the plan is ringed in blue, and named in chat when you level up. "
        .. "One plan per talent spec.",
})

local PLAN_COLOR = { 0.45, 0.8, 1 }   -- "+2": planned ranks to come ("+3+2": in two stages)
local LEVEL_COLOR = { 1, 0.82, 0 }    -- the level the talent's next planned rank comes at
local NEXT_COLOR = { 0.45, 0.8, 1 }   -- the ring round the next pick (the plan's blue: the game's borders are green)
local RIPPLE_TO, RIPPLE_TIME = 1.7, 1.1 -- with a point to spend: a second ring grows to this and fades, this often
local RING = "Interface\\Buttons\\UI-ActionButton-Border"
local RING_SCALE = 1.75               -- of the button (the texture's ring sits well inside it)
local RING_IDLE = 0.55                -- its alpha with no point to spend
local FIRST_LEVEL = 10                -- the level of the first talent point (for the levels /kk talents shows)
local REQUIRED = Enum.TraitEdgeType and Enum.TraitEdgeType.RequiredForAvailability or 3
local SUFFICIENT = Enum.TraitEdgeType and Enum.TraitEdgeType.SufficientForAvailability or 2

local mine            -- this character's routes: [spec group] = { { node, rank }, ... }
local frame           -- PlayerSpellsFrame.TalentsFrame, once loaded
local model           -- the class tree's rules (see BuildModel)
local marks = setmetatable({}, { __mode = "k" }) -- talent button -> our marks on it
local stages = {}     -- [node] = its runs of planned ranks (see Runs), as the window shows them now
local tip             -- the talent tooltip that is up: { button, line (ours in it, if any) }
local queued = false

---------------------------------------------------------------------------
-- Talent specs (dual spec)
---------------------------------------------------------------------------
local function ActiveGroup()
    local info = C_SpecializationInfo
    return info and info.GetActiveSpecGroup and info.GetActiveSpecGroup() == 2 and 2 or 1
end

local function GroupConfig(group)
    local info = C_SpecializationInfo
    local config = info and info.GetCombatConfigIDForSpecGroup and info.GetCombatConfigIDForSpecGroup(group)
    if not config and group == ActiveGroup() then config = C_ClassTalents.GetActiveConfigID() end
    return config
end

-- The spec the talent window shows, else the active one. By the talents it
-- has loaded, not by its tab: a spec switched from outside the window loads
-- the new spec's talents under the tab that was open.
local function ViewedGroup()
    if frame and frame:IsShown() then
        local config = frame:GetConfigID()
        if config then
            if config == GroupConfig(2) then return 2 end
            if config == GroupConfig(1) then return 1 end
        end
        if frame.GetTab and frame.secondarySpecTabID then
            return frame:GetTab() == frame.secondarySpecTabID and 2 or 1
        end
    end
    return ActiveGroup()
end

-- The spec and trait config a command or a click is about; nil while the
-- window shows a spec the character doesn't have yet.
local function Viewed()
    local group = ViewedGroup()
    if frame and frame:IsShown() then
        if group ~= ActiveGroup() and not GroupConfig(group) then return nil end
        return group, frame:GetConfigID()
    end
    return group, GroupConfig(group)
end

local function Route(group)
    mine[group] = mine[group] or {}
    return mine[group]
end

---------------------------------------------------------------------------
-- The tree's rules, from the game
---------------------------------------------------------------------------
-- model = { tree, nodes = { [node] = { max, group, gate, needs, any, y } }, groups = { [node group] = name } }
--   needs: nodes that must be maxed first; any: one of these maxed is enough;
--   gate: points to have spent in the node's own tree (its group).
local function BuildModel(config)
    local info = config and C_Traits.GetConfigInfo(config)
    local tree = info and info.treeIDs and info.treeIDs[1]
    if not tree then return nil end
    if model and model.tree == tree then return model end
    local m = { tree = tree, nodes = {}, groups = {} }
    for _, display in ipairs(C_Traits.GetGroupDisplayInfoByTreeID(tree) or {}) do
        m.groups[display.groupID] = display.displayName or ""
    end
    local edges = {}
    for _, id in ipairs(C_Traits.GetTreeNodes(tree) or {}) do
        local node = C_Traits.GetNodeInfo(config, id)
        if node and node.ID and node.ID ~= 0 and node.isVisible and (node.maxRanks or 0) > 0 then
            local entry = { max = node.maxRanks, gate = 0, needs = {}, any = {}, y = node.posY }
            for _, group in ipairs(node.groupIDs or {}) do
                if m.groups[group] then
                    entry.group = group
                    break
                end
            end
            for _, condition in ipairs(node.conditionIDs or {}) do
                local cond = C_Traits.GetConditionInfo(config, condition)
                local need = cond and cond.spentAmountRequired
                if need and need > entry.gate then entry.gate = need end
            end
            m.nodes[id] = entry
            edges[id] = node.visibleEdges
        end
    end
    for from, list in pairs(edges) do
        for _, edge in ipairs(list or {}) do
            local to = m.nodes[edge.targetNode]
            if to and edge.type == REQUIRED then
                to.needs[#to.needs + 1] = from
            elseif to and edge.type == SUFFICIENT then
                to.any[#to.any + 1] = from
            end
        end
    end
    -- Gates the tree lists by their top row: every talent of that tree from
    -- that row down.
    local treeInfo = C_Traits.GetTreeInfo(config, tree)
    for _, gate in ipairs(treeInfo and treeInfo.gates or {}) do
        local cond = gate.conditionID and C_Traits.GetConditionInfo(config, gate.conditionID)
        local need, top = cond and cond.spentAmountRequired, m.nodes[gate.topLeftNodeID]
        if need and top and top.y then
            for _, entry in pairs(m.nodes) do
                if entry.group == top.group and entry.y and entry.y >= top.y and need > entry.gate then entry.gate = need end
            end
        end
    end
    if not next(m.nodes) then return nil end -- (not loaded yet: again later)
    model = m
    return m
end

-- What you have: ranks bought per node.
local function Bought(config)
    local state = {}
    for id in pairs(model.nodes) do
        local node = C_Traits.GetNodeInfo(config, id)
        state[id] = node and node.ranksPurchased or 0
    end
    return state
end

local function Unspent(config)
    local info = C_Traits.GetTreeCurrencyInfo(config, model.tree, false)
    return info and info[1] and info[1].quantity or 0
end

-- The points a character gets in all.
local function MaxPoints()
    return (GetMaxPlayerLevel and GetMaxPlayerLevel() or 60) - FIRST_LEVEL + 1
end

local function Total(state)
    local total = 0
    for _, rank in pairs(state) do total = total + rank end
    return total
end

-- Whether node `id` may take one more rank in `state`.
local function Allowed(state, id)
    local node = model.nodes[id]
    if not node or (state[id] or 0) >= node.max then return false end
    for _, from in ipairs(node.needs) do
        if (state[from] or 0) < model.nodes[from].max then return false end
    end
    if #node.any > 0 then
        local one = false
        for _, from in ipairs(node.any) do
            if (state[from] or 0) >= model.nodes[from].max then one = true end
        end
        if not one then return false end
    end
    if node.gate > 0 then
        local spent = 0
        for other, rank in pairs(state) do
            if model.nodes[other].group == node.group then spent = spent + rank end
        end
        if spent < node.gate then return false end
    end
    return true
end

local function NodeSpell(config, id)
    local node = C_Traits.GetNodeInfo(config, id)
    local entry = node and ((node.activeEntry and node.activeEntry.entryID) or (node.entryIDs and node.entryIDs[1]))
    local info = entry and C_Traits.GetEntryInfo(config, entry)
    local definition = info and info.definitionID and C_Traits.GetDefinitionInfo(info.definitionID)
    return definition and (definition.spellID or definition.overriddenSpellID), definition and definition.overrideName
end

local function NodeName(config, id)
    local spell, name = NodeSpell(config, id)
    return name or (spell and C_Spell.GetSpellName(spell)) or ("talent " .. id)
end

---------------------------------------------------------------------------
-- The route
---------------------------------------------------------------------------
-- What you have with the whole route on top.
local function Planned(route, bought)
    local state = {}
    for id, rank in pairs(bought) do state[id] = rank end
    for _, pick in ipairs(route) do
        if state[pick[1]] and pick[2] > state[pick[1]] then state[pick[1]] = pick[2] end
    end
    return state
end

-- One more rank of `id` at the route's end. Returns whether it joined.
local function Plan(route, bought, id)
    local state = Planned(route, bought)
    if Total(state) >= MaxPoints() or not Allowed(state, id) then return false end
    route[#route + 1] = { id, state[id] + 1 }
    return true
end

-- The last planned rank of `id` off the route, and with it every later
-- pick that leaned on it. Returns how many picks went, or nil for none.
local function Unplan(route, bought, id)
    local last
    for index, pick in ipairs(route) do
        if pick[1] == id and pick[2] > (bought[id] or 0) then last = index end
    end
    if not last then return nil end
    table.remove(route, last)
    local state, gone = {}, 1
    for node, rank in pairs(bought) do state[node] = rank end
    for index = 1, #route do
        local pick = route[index]
        local node, rank = pick[1], pick[2]
        if not state[node] or rank <= state[node] then
            -- (done, or a talent the tree no longer has: left alone)
        elseif rank == state[node] + 1 and Allowed(state, node) then
            state[node] = rank
        else
            route[index] = false
            gone = gone + 1
        end
    end
    for index = #route, 1, -1 do
        if route[index] == false then table.remove(route, index) end
    end
    return gone
end

-- The pick that comes next: the first in the route's order you could buy
-- with what you have. Returns its place in the route.
local function Next(route, bought)
    for index, pick in ipairs(route) do
        if bought[pick[1]] and pick[2] == bought[pick[1]] + 1 and Allowed(bought, pick[1]) then return index end
    end
end

-- The picks to come as runs: ranks of one talent taken one after another.
-- { { id, from, to, first, last, now } }: ranks from..to, at levels
-- first..last (one point a level), `now` for points you already have.
local function Runs(route, bought, config)
    local unspent, level = Unspent(config), math.max(UnitLevel("player") or 1, FIRST_LEVEL - 1)
    local runs, count, done = {}, 0, 0
    for _, pick in ipairs(route) do
        local id, rank = pick[1], pick[2]
        if bought[id] and rank > bought[id] then
            count = count + 1
            local now = count <= unspent
            local at = now and level or level + count - unspent
            local run = runs[#runs]
            if run and run.id == id and run.to + 1 == rank and run.now == now then
                run.to, run.last = rank, at
            else
                runs[#runs + 1] = { id = id, from = rank, to = rank, first = at, last = at, now = now }
            end
        else
            done = done + 1
        end
    end
    return runs, count, done
end

local function Span(from, to)
    return from == to and tostring(from) or (from .. "-" .. to)
end

-- A talent's planned ranks in words, for its tooltip; nil for none.
local function StageText(id)
    local list = id and stages[id]
    if not list then return nil end
    local parts = {}
    for _, run in ipairs(list) do
        parts[#parts + 1] = ("%s %s %s"):format(run.from == run.to and "rank" or "ranks", Span(run.from, run.to),
            run.now and "now" or ("at level " .. Span(run.first, run.last)))
    end
    return "Planned: " .. table.concat(parts, ", then ")
end

---------------------------------------------------------------------------
-- The marks on the talent buttons
---------------------------------------------------------------------------
local function Mark(button)
    local mark = marks[button]
    if mark then return mark end
    local holder = CreateFrame("Frame", nil, button)
    holder:SetAllPoints()
    holder:SetFrameLevel(button:GetFrameLevel() + 6)
    mark = {}
    mark.plus = holder:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    ns.OutlineText(mark.plus)
    mark.plus:SetPoint("TOPRIGHT", 3, 3)
    mark.plus:SetTextColor(PLAN_COLOR[1], PLAN_COLOR[2], PLAN_COLOR[3])
    mark.level = holder:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    ns.OutlineText(mark.level)
    mark.level:SetPoint("TOPLEFT", -3, 3)
    mark.level:SetTextColor(LEVEL_COLOR[1], LEVEL_COLOR[2], LEVEL_COLOR[3])
    mark.ring = holder:CreateTexture(nil, "ARTWORK")
    mark.ring:SetTexture(RING)
    mark.ring:SetBlendMode("ADD")
    mark.ring:SetVertexColor(NEXT_COLOR[1], NEXT_COLOR[2], NEXT_COLOR[3])
    mark.ring:SetPoint("CENTER")
    mark.ring:Hide()
    -- With a point to spend: a second ring that grows out of it and fades,
    -- over and over.
    mark.ripple = holder:CreateTexture(nil, "ARTWORK", nil, 1)
    mark.ripple:SetTexture(RING)
    mark.ripple:SetBlendMode("ADD")
    mark.ripple:SetVertexColor(1, 1, 1)
    mark.ripple:SetPoint("CENTER")
    mark.ripple:Hide()
    mark.pulse = mark.ripple:CreateAnimationGroup()
    mark.pulse:SetLooping("REPEAT")
    local grow = mark.pulse:CreateAnimation("Scale")
    grow:SetScaleFrom(1, 1)
    grow:SetScaleTo(RIPPLE_TO, RIPPLE_TO)
    grow:SetDuration(RIPPLE_TIME)
    grow:SetSmoothing("OUT")
    local fade = mark.pulse:CreateAnimation("Alpha")
    fade:SetFromAlpha(1)
    fade:SetToAlpha(0)
    fade:SetDuration(RIPPLE_TIME)
    marks[button] = mark
    return mark
end

local function ClearMarks()
    stages = {}
    for _, mark in pairs(marks) do
        mark.plus:SetText("")
        mark.level:SetText("")
        mark.pulse:Stop()
        mark.ripple:Hide()
        mark.ring:Hide()
    end
end

-- Our line in the talent tooltip that is up, as the plan is now (a planning
-- click changes the plan under a tooltip the game has no reason to rebuild).
local function RefreshTip()
    if not (tip and GameTooltip:IsShown() and GameTooltip:IsOwned(tip.button)) then return end
    local text = StageText(tip.button.GetNodeID and tip.button:GetNodeID())
    local line = tip.line and tip.line <= GameTooltip:NumLines() and _G["GameTooltipTextLeft" .. tip.line]
    if line then
        line:SetText(text or "Planned: nothing")
    elseif text then
        GameTooltip:AddLine(text, PLAN_COLOR[1], PLAN_COLOR[2], PLAN_COLOR[3], true)
        tip.line = GameTooltip:NumLines()
    else
        return
    end
    GameTooltip:Show() -- (its size again)
end

-- The window built a talent's tooltip: its planned ranks under it.
local function OnTooltip(_, button, tooltip)
    tip = nil
    if tooltip ~= GameTooltip or not frame or not button or not button.GetNodeID or not button.GetTalentFrame
        or button:GetTalentFrame() ~= frame then
        return
    end
    tip = { button = button }
    RefreshTip()
end

local function Update()
    queued = false
    if not (frame and frame:IsShown()) then return end
    local group, config = Viewed()
    if not (group and config and BuildModel(config)) or (frame.IsInspecting and frame:IsInspecting()) then
        ClearMarks()
        return
    end
    local route, bought = Route(group), Bought(config)
    -- Per node: its planned ranks to come, stage by stage ("+3+2"), and the
    -- level the first of them comes at.
    local left, level, before = {}, {}, nil
    stages = {}
    for _, run in ipairs(Runs(route, bought, config)) do
        local id, ranks = run.id, run.to - run.from + 1
        local list = left[id]
        if not list then
            list = {}
            left[id], level[id], stages[id] = list, run.first, {}
        end
        if before == id then
            list[#list] = list[#list] + ranks -- (one stage, part of it with points you have)
        else
            list[#list + 1] = ranks
        end
        stages[id][#stages[id] + 1] = run
        before = id
    end
    local index = Next(route, bought)
    local nextNode = index and route[index][1]
    local spend = group == ActiveGroup() and Unspent(config) > 0
    for button in frame:EnumerateAllTalentButtons() do
        local id = button.GetNodeID and button:GetNodeID()
        if (id and left[id]) or marks[button] then
            local mark = Mark(button)
            mark.plus:SetText(left[id] and ("+" .. table.concat(left[id], "+")) or "")
            mark.level:SetText(left[id] and level[id] or "")
            -- (Many stages: no room for both along the button's top.)
            if left[id] and mark.plus:GetStringWidth() + mark.level:GetStringWidth() > (button:GetWidth() or 40) + 4 then
                mark.level:SetText("")
            end
            if id and id == nextNode then
                local size = (button:GetWidth() or 40) * RING_SCALE
                mark.ring:SetSize(size, size)
                mark.ring:SetAlpha(spend and 1 or RING_IDLE)
                mark.ring:Show()
                mark.ripple:SetSize(size, size)
                mark.ripple:SetShown(spend)
                if spend then
                    if not mark.pulse:IsPlaying() then mark.pulse:Play() end
                else
                    mark.pulse:Stop()
                end
            else
                mark.pulse:Stop()
                mark.ripple:Hide()
                mark.ring:Hide()
            end
        end
    end
    RefreshTip()
end

local function Queue()
    if queued or not (frame and frame:IsShown()) then return end
    queued = true
    C_Timer.After(0, function() ns.safecall(Update) end)
end

---------------------------------------------------------------------------
-- Clicks in the talent window
---------------------------------------------------------------------------
local function Sound(kit)
    if kit then PlaySound(kit) end
end

-- Every click on a talent button, before the game acts on it.
local function OnClick(_, button, mouse)
    if not frame or not button or button:GetTalentFrame() ~= frame or frame:IsInspecting() then return end
    local group, config = Viewed()
    if not (group and config and BuildModel(config)) then return end
    local id = button:GetNodeID()
    if not model.nodes[id] then return end
    local route, bought = Route(group), Bought(config)
    if mouse == "LeftButton" then
        -- (The game's own uses of the click: buying, repurchasing, linking.)
        if IsShiftKeyDown() or IsControlKeyDown() or IsModifiedClick("CHATLINK") or button:CanPurchaseRank() then return end
        if Plan(route, bought, id) then
            Sound(SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        elseif Planned(route, bought)[id] < model.nodes[id].max then
            local full = Total(Planned(route, bought)) >= MaxPoints()
            UIErrorsFrame:AddMessage(full and "Your plan already uses every talent point."
                or "Your plan doesn't meet that talent's requirements yet.", 1, 0.3, 0.3)
        end
    elseif mouse == "RightButton" then
        if IsControlKeyDown() or button:CanRefundRank() then return end
        local gone = Unplan(route, bought, id)
        if gone then
            Sound(SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
            if gone > 1 then ns:Print(("talent plan: %d later picks that needed it went too"):format(gone - 1)) end
        end
    end
    Queue()
end

local function Hook()
    if frame then return end
    frame = PlayerSpellsFrame and PlayerSpellsFrame.TalentsFrame
    if not (frame and frame.EnumerateAllTalentButtons and EventRegistry) then
        frame = nil
        return
    end
    EventRegistry:RegisterCallback("TalentButton.OnClick", OnClick, M)
    EventRegistry:RegisterCallback("TalentFrameBase.ButtonsUpdated", Queue, M)
    EventRegistry:RegisterCallback("TalentFrameBase.ConfigUpdated", Queue, M)
    EventRegistry:RegisterCallback("TalentDisplay.TooltipCreated", OnTooltip, M)
    frame:HookScript("OnShow", Queue)
    if frame.SetTab then hooksecurefunc(frame, "SetTab", Queue) end
    Queue()
end

---------------------------------------------------------------------------
-- Level-up, /kk talents
---------------------------------------------------------------------------
-- A point to spend and a plan: the next pick by name.
local function Nudge()
    local group = ActiveGroup()
    local config = GroupConfig(group)
    if not (config and BuildModel(config)) or Unspent(config) <= 0 then return end
    local route, bought = Route(group), Bought(config)
    local index = Next(route, bought)
    if not index then return end
    local pick = route[index]
    ns:Print(("talent point to spend. Next in your plan: %s (rank %d of %d)"):format(NodeName(config, pick[1]), pick[2],
        model.nodes[pick[1]].max))
end

local function PrintRoute()
    local group, config = Viewed()
    if not (group and config and BuildModel(config)) then
        ns:Print("talent plan: no talents to read yet")
        return
    end
    local route, bought = Route(group), Bought(config)
    -- The picks to come, runs of one talent on one line.
    local lines, count, done = Runs(route, bought, config)
    ns:Print(("talent plan, spec %d%s: %d picks to come, %d done%s"):format(group, group == ActiveGroup() and " (active)" or "",
        count, done, count == 0 and ". Click talents beyond your points in the talent window to plan." or ""))
    for _, line in ipairs(lines) do
        local when = line.now and "now" or ("level " .. Span(line.first, line.last))
        ns:Print(("  %s: %s %s/%d"):format(when, NodeName(config, line.id), Span(line.from, line.to), model.nodes[line.id].max))
    end
end

-- Plans kept by the Talents Forever addon for this character, while that
-- addon is loaded (its saved plans and its talent list, read as they are in
-- memory): { { name, plan } }, and its talent list for your class.
local function ForeignPlans()
    local db, data = _G.TalentsForeverBookDB, _G.TalentsForeverBookData
    if type(db) ~= "table" or type(data) ~= "table" then return nil end
    local _, class = UnitClass("player")
    local plans = {}
    local char = type(db.chars) == "table" and db.chars[UnitGUID("player")]
    if type(char) == "table" then
        local plan = char.plan
        if type(plan) == "table" and plan.cls == class and type(plan.order) == "table" and #plan.order > 0 then
            plans[#plans + 1] = { name = type(char.planNames) == "table" and char.planNames[class] or "current plan", plan = plan }
        end
        for _, kept in ipairs(type(char.shelf) == "table" and char.shelf[class] or {}) do
            if type(kept) == "table" and type(kept.plan) == "table" and type(kept.plan.order) == "table" and #kept.plan.order > 0 then
                plans[#plans + 1] = { name = kept.name or "plan", plan = kept.plan }
            end
        end
    end
    return plans, type(data.classes) == "table" and data.classes[class] or nil
end

-- /kk talents import: the plans found; with a number: that one becomes the
-- plan of the spec in view.
local function Import(which)
    local plans, classData = ForeignPlans()
    if not plans then
        ns:Print("talent plan: Talents Forever isn't loaded (enable it once more to import its plans)")
        return
    end
    if #plans == 0 or not classData then
        ns:Print("talent plan: Talents Forever has no plan with an order for this character")
        return
    end
    local chosen = plans[tonumber(which) or 0]
    if not chosen then
        ns:Print("talent plan: Talents Forever's plans for this character:")
        for index, entry in ipairs(plans) do
            ns:Print(("  %d. %s (%d picks)"):format(index, tostring(entry.name), #entry.plan.order))
        end
        ns:Print("  /kk talents import <number> makes one the plan of the spec the talent window shows (else your active spec)")
        return
    end
    local group, config = Viewed()
    if not (group and config and BuildModel(config)) then
        ns:Print("talent plan: no talents to read yet")
        return
    end
    -- Their talent (tree, place in it) -> our node: by its node, checked
    -- against its spell; else by the spell.
    local bySpell = {}
    for id in pairs(model.nodes) do
        local spell = NodeSpell(config, id)
        if spell then bySpell[spell] = id end
    end
    local route, ranks, skipped = {}, {}, 0
    for _, step in ipairs(chosen.plan.order) do
        local tree = type(step) == "table" and type(classData.trees) == "table" and classData.trees[step[1]]
        local talent = type(tree) == "table" and type(tree.talents) == "table" and tree.talents[step[2]]
        local id
        if type(talent) == "table" then
            id = talent.node
            if not model.nodes[id] or (talent.spell and NodeSpell(config, id) ~= talent.spell and bySpell[talent.spell]) then
                id = bySpell[talent.spell]
            end
        end
        if id and model.nodes[id] and (ranks[id] or 0) < model.nodes[id].max then
            ranks[id] = (ranks[id] or 0) + 1
            route[#route + 1] = { id, ranks[id] }
        else
            skipped = skipped + 1
        end
    end
    mine[group] = route
    local bought, done = Bought(config), 0
    for _, pick in ipairs(route) do
        if pick[2] <= (bought[pick[1]] or 0) then done = done + 1 end
    end
    ns:Print(("talent plan: \"%s\" is now the plan of spec %d: %d picks, %d of them done%s"):format(tostring(chosen.name), group,
        #route, done, skipped > 0 and (", " .. skipped .. " not found in the game's tree and left out") or ""))
    Queue()
end

-- /kk talents: the plan of the spec in view. clear: forget it. import: see above.
function M:OnSlash(args)
    if not mine then
        ns:Print("talent plan: this client's talents can't be read")
        return
    end
    local command, rest = (args or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
    if command == "clear" then
        local group = Viewed()
        if group then
            mine[group] = {}
            ns:Print(("talent plan: spec %d's plan cleared"):format(group))
            Queue()
        end
    elseif command == "import" then
        Import(rest)
    else
        PrintRoute()
    end
end

function M:OnEnable()
    if not (C_Traits and C_Traits.GetNodeInfo and C_ClassTalents and C_ClassTalents.GetActiveConfigID and EventRegistry) then return end
    local guid = UnitGUID("player")
    if not guid then return end
    self.db.routes = self.db.routes or {}
    self.db.routes[guid] = self.db.routes[guid] or {}
    mine = self.db.routes[guid]
    if PlayerSpellsFrame then
        Hook()
    else
        ns:On("ADDON_LOADED", function(_, name)
            if name == "Blizzard_PlayerSpells" then Hook() end
        end)
    end
    for _, event in ipairs({ "TRAIT_NODE_CHANGED", "TRAIT_TREE_CURRENCY_INFO_UPDATED", "TRAIT_CONFIG_UPDATED",
        "PLAYER_TALENT_UPDATE", "ACTIVE_COMBAT_CONFIG_CHANGED" }) do
        ns:On(event, Queue)
    end
    ns:On("PLAYER_LEVEL_UP", function()
        C_Timer.After(2, function() ns.safecall(Nudge) end)
    end)
end
