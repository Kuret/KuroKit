-- Polestar skin and layout: Polestar's guide window made to read like the
-- quest tracker next to it. No frame and no ground; right-aligned; the
-- guide's title as a zone heading (the tracker's gold heading font over the
-- same bar); who to see as a quest title; the goals as plain "- ..." lines in
-- the tracker's own line font and colours, all to one right edge. The step
-- counter, its arrows, the menu and the other buttons are a small row at the
-- bottom of the window.
--
-- How: through Polestar's own Skin API (version 2), nothing of Polestar's
-- files is touched. Two things are registered, both named "kurokit":
--   * a skin (Theme.RegisterSkin): the colours, drawn from Polestar's
--     frameless look ("halo"), the game's font at the tracker's sizes
--   * a layout (Theme.RegisterLayout): the structure. Polestar has nothing
--     for right-aligned text, so the layout re-anchors what Polestar lays
--     out, in the hooks Polestar gives a layout, after Polestar's own pass:
--       guideRow     a goal row as it is painted: the tracker's line font
--                    and colour, "- " before its text, its glyph and tick
--                    box hidden (Polestar then gives the text that room)
--       guidePerson  who to see: its name to the right edge, the lines
--                    under it right-aligned, its glyph hidden
--       guideLayout  after Polestar measured the rows: where the right
--                    edge is (the rows' own, where Polestar leaves a row
--                    no room for buttons), each row's text and sub line to
--                    it; the heading (below); the name, the tip, the next
--                    step, the folded lines, the pace lines and a notice
--                    (its text, its glyph, its "Skip it / Do it") to it;
--                    the controls at the bottom, in room it asks Polestar
--                    for
--       guideRender  the heading and the controls again (a full render
--                    re-anchors them)
--     What stands beside the guide's own step reads as a section of its
--     own, as a zone does in the tracker: "While you're here", a notice (its
--     first line), the class card and the other guide's card each get their
--     heading in the tracker's zone font, gold, over the bar.
--     Three things Polestar lays out outside the window's layout pass:
--     "While you're here" (when a distance changes), the Journey (a leg
--     done, a new route) and its pop-up card (a dungeon or a class quest is
--     open to you: a frame of its own on the window's edge). Polestar says
--     so through three more hooks, which the layout takes where the
--     installed Polestar has them (Theme.HasCapability; one it doesn't know
--     makes it refuse the whole layout):
--       guideHere    after it laid "While you're here" out: mirrored again
--       guideJourney after it wrote the Journey's rows: mirrored again
--                    (and looked at once a second: Polestar now and then
--                    lays it out by a way neither hook follows)
--       cardLayout   after it laid the pop-up card out: laid out again as
--                    a section, its title the heading, its lines and
--                    buttons right-aligned to the edge
--     On a Polestar from before those hooks (before 0.4.5), "While you're
--     here" is only right until Polestar next lays it out by itself, and
--     the Journey and the pop-up card keep Polestar's own layout.
--       guidePlace   asked for every card Polestar is about to stack in the
--                    window, right after Polestar laid that card out: the
--                    class card and the "another guide's step is close by"
--                    card (neither is one of the window's parts) are
--                    mirrored there; Polestar still stacks them itself
--       guideTitle   the house's band and title bar off
--       guideShows   no progress line under the window
--     The heading: Polestar's title at the right edge in the tracker's
--     zone font over the tracker's bar (Modules/QuestTracker.lua draws it),
--     alone on its row. With several guides open the
--     title is Polestar's menu of them (a button it draws where the title's
--     first anchor is, after the layout's hooks, as wide as the title's
--     room): the title is anchored to a helper frame of ours so that the
--     button's name ends at the right edge, and the button's glyph, count
--     and arrow are made clear, which leaves the name. Texts are sized so
--     they are as large on screen as the tracker's (the two windows can
--     have different scales). Everything changed is put back
--     when the layout leaves (onLeave). Polestar sets a layout aside for the
--     session when one of its hooks errors, and then never calls onLeave,
--     which leaves a window half changed: so each part of a hook runs
--     guarded here, and one that fails is said once in chat and left out
--     while the rest goes on. The tabs' strip is left to Polestar's own
--     "the title is the menu" style (a default the layout brings).
-- Polestar's pop-up card (a class quest, something to train) sits on the
-- window's top edge by Polestar's own setting, which under a minimap means
-- over the minimap: while the layout is in use that setting is "below", and
-- what it was is kept to put back.
-- The guide stands in the quest tracker's place: when the two are first picked its window is moved so that
-- its text ends where the tracker's does, from the same top (`/kk polestarskin place` does it again; the
-- window keeps a margin right of its text, so it may hang past the screen's edge by that much), and the
-- tracker steps aside; the quest button on the minimap then goes round the tracker, the guide and neither
-- (Modules/QuestTracker.lua asks ns.GuideShown / ns.SetGuideShown here).
-- Polestar finds both by the TOC's `X-Polestar-Skin` / `X-Polestar-Layout`
-- lines. They are picked once by themselves, the first time this module is on
-- and Polestar is there at login (a fresh install needs nothing done; a line
-- in chat says so). After that the choice is the player's: `/kk polestarskin
-- off` goes back to what was picked before and it is never picked unasked
-- again; `/kk polestarskin` picks both and says what Polestar draws with. Polestar's own
-- settings still count on top (its outline, text size, what the header
-- shows). KuroKit loads before Polestar (see Modules/Bags.lua), so both
-- register when Polestar has loaded.
-- Cost: none unless Polestar is installed; then a few anchors per layout
-- pass of its window.
local _, ns = ...

local M = ns:NewModule("PolestarSkin", {
    title = "Polestar Skin",
    group = "Quests",
    desc = "For the Polestar addon: its guide window made to read like the quest tracker (no frame, right-aligned, "
        .. "the title as a zone heading, goals as plain lines). Picked by itself the first time; "
        .. "/kk polestarskin off goes back, /kk polestarskin picks it again.",
})

local ID = "kurokit"
local API = 2 -- the version of Polestar's Skin API this is written for
local EDGE = 12 -- px from the window's right edge to the text's, until the rows have said where theirs is
local CONTROL_GAP = 2
local FOOT = 24 -- px of room at the bottom of the window for the controls' row
local BLEED = 6 -- px the heading's bar runs on past its name
local NEAR = 90 -- px: a heading whose name ends this close to the screen's right edge has its bar run out to it
local HERE_GAP = 14 -- px from the "While you're here" heading's text down to its first row's
local PLACED = 2 -- which placing of the window in the tracker's place this is (a later one is done once more)
local SWITCH_LEAD = 29 -- px from the left of Polestar's menu-of-guides button to its name (its own number)
local SWITCH_TAIL = 18 -- px after the name: its arrow (and before that the count's badge and 6 more)
local GOLD = { 1, 0.82, 0 }

-- Polestar's colour names, over its frameless look's own.
local TOKENS = {
    -- No ground under the guide's text: the tracker has none.
    veil = "#00000000",
    -- The tracker's white for reading text (its lines), light grey for what Polestar calls secondary text
    -- (the tip, the next step, the pace), grey for the rest. The layout colours the heading and the name.
    text = "#ffffff", textDim = "#cccccc", textMuted = "#b3b3b3", textOff = "#808080",
    rowLabel = "#ffffff", buttonText = "#ffffff", icon = "#cccccc", iconHover = "#ffffff",
    tabRest = "#b3b3b3", navRest = "#cccccc",
    -- Titles, the name of who to see and the accent: the tracker's header gold.
    accent = "#ffd100", title = "#ffd100", cardTitle = "#ffd100", todo = "#ffd100", quest = "#ffd100",
    personName = "#ffd100",
    -- Finished: the tracker's green.
    success = "#40e640", arrive = "#40e640",
}

local registered, refusal   -- the skin
local laidOut, layoutRefusal -- the layout
local problem               -- the first error a part of the layout ran into
local changed = setmetatable({}, { __mode = "k" }) -- a frame of Polestar's -> what was changed on it
local cards = setmetatable({}, { __mode = "k" })   -- a card of Polestar's that isn't a part of the window: seen
local bars = setmetatable({}, { __mode = "k" })    -- a heading's text -> the frame its bar is on, and the bar

-- Whether a part of Polestar's is a region that can be shown and hidden, and is shown.
local function Showing(region)
    return type(region) == "table" and type(region.IsShown) == "function" and type(region.Hide) == "function"
        and region:IsShown()
end

local function Own(frame)
    local own = changed[frame]
    if not own then
        own = {}
        changed[frame] = own
    end
    return own
end

-- A tracker font's size (the first of these font objects there is), for Polestar's text of the same job.
local function Size(fallback, ...)
    for i = 1, select("#", ...) do
        local font = _G[(select(i, ...))]
        local _, size = font and font.GetFont and font:GetFont()
        if type(size) == "number" and size >= 6 and size <= 40 then return math.floor(size + 0.5) end
    end
    return fallback
end

local function Theme()
    local polestar = _G.Polestar
    local theme = type(polestar) == "table" and polestar.Theme
    if type(theme) == "table" and type(theme.RegisterSkin) == "function" and (theme.API_VERSION or 0) >= API then
        return theme, polestar
    end
end

-- Whether the installed Polestar's Skin API has something that came after version 2's first release, by the
-- name Polestar gives it (a capability): "guideParts.journey" (the Journey among a window's parts, and the hooks
-- guideJourney and guideHere), "surfaces.cardLayout" (the hook for the pop-up card).
local function Offers(name)
    local theme = Theme()
    return theme ~= nil and type(theme.HasCapability) == "function" and theme.HasCapability(name) == true
end

---------------------------------------------------------------------------
-- The layout's hooks
---------------------------------------------------------------------------
-- A part of a hook, run so that an error in it stays here (see the top).
local function Guarded(what, part)
    return function(...)
        local ok, result = pcall(part, ...)
        if ok then return result end
        if not problem then
            problem = what .. ": " .. tostring(result)
            ns:Print("Polestar Skin: a part of the layout failed and is left out (" .. problem .. ")")
        end
    end
end

-- A text in one of the tracker's fonts ("line", "zone"), where the tracker is there to ask: as large on
-- screen as the tracker's own (`frame`: what the text is on, for its scale). Outlined as Polestar's own texts
-- are when its font outline is on (Polestar.Theme.OutlineFlags, its setting ui.fontOutline), so that the
-- window's texts are drawn alike.
local function TrackerFont(text, kind, frame)
    local font = ns.TrackerFont and ns.TrackerFont(kind)
    if not (font and font.GetFont) then return end
    local file, size, flags = font:GetFont()
    if not (file and size) then return end
    local theme = Theme()
    local outline = theme and type(theme.OutlineFlags) == "function" and theme.OutlineFlags()
    if type(outline) == "string" and outline ~= "" then flags = outline end
    local theirs = ns.TrackerScale and ns.TrackerScale()
    local ours = type(frame) == "table" and frame.GetEffectiveScale and frame:GetEffectiveScale()
    local by = theirs and ours and ours > 0 and theirs / ours or 1
    text:SetFont(file, math.max(6, size * by), flags or "")
    -- (the font's own shadow: Polestar gives its texts another)
    if font.GetShadowOffset and text.SetShadowOffset then
        local x, y = font:GetShadowOffset()
        text:SetShadowOffset((x or 0) * by, (y or 0) * by)
    end
    if font.GetShadowColor and text.SetShadowColor then text:SetShadowColor(font:GetShadowColor()) end
end

-- How far past a name's right end a heading's bar runs: out to the screen's right edge when that is close
-- (as the tracker's do, which stands by it), else a little. `right`: where the name ends, in `frame`'s
-- coordinates.
local function Reach(frame, right)
    local scale = type(frame) == "table" and frame.GetEffectiveScale and frame:GetEffectiveScale()
    local screen = UIParent and UIParent:GetRight()
    if right and scale and scale > 0 and screen then
        local gap = screen * UIParent:GetEffectiveScale() / scale - right
        if gap >= 0 and gap <= NEAR then return gap end
    end
    return BLEED
end

local function TrackerColor(text, key, r, g, b)
    if ns.TrackerColor then r, g, b = ns.TrackerColor(key) end
    text:SetTextColor(r, g, b)
end

-- The offsets of a region's own top-left anchor (Polestar's), kept for when it has been replaced by ours.
local function TopLeft(region, own)
    for i = 1, region:GetNumPoints() do
        local point, _, _, x, y = region:GetPoint(i)
        if point == "TOPLEFT" then own.x, own.y = x or 0, y or 0 end
    end
    return own.x, own.y
end

-- A goal row as Polestar has just painted it (it measures the row after this).
local function Row(row, _, info)
    local text = type(row) == "table" and row.Text
    if not (text and text.SetFont) then return end
    local own = Own(row)
    own.row = true
    TrackerFont(text, "line", row)
    local done = info and (info.done or info.skipped)
    TrackerColor(text, done and "Complete" or "Normal", done and 0.6 or 0.8, done and 0.6 or 0.8, done and 0.6 or 0.8)
    local words = text:GetText()
    if type(words) == "string" and words ~= "" and words:sub(1, 2) ~= "- " then text:SetText("- " .. words) end
    if Showing(row.Icon) then
        own.icon = true
        row.Icon:Hide()
    end
    if Showing(row.Check) then
        own.check = true
        row.Check:Hide()
    end
end

-- A text moved by less than a pixel, so that its top and its right end fall on whole pixels of the screen: a small
-- outlined font drawn across two pixel rows looks heavier than the same font on one (Polestar's lines under a goal
-- are some 13 pixels tall on a 1440 high screen).
local function OnPixels(text)
    local factor = PixelUtil and PixelUtil.GetPixelToUIUnitFactor and PixelUtil.GetPixelToUIUnitFactor()
    local scale = text.GetEffectiveScale and text:GetEffectiveScale()
    local top, right = text:GetTop(), text:GetRight()
    if not (factor and factor > 0 and scale and scale > 0 and top and right) then return end
    local pixel = factor / scale
    local function By(at)
        local n = at / pixel
        return (math.floor(n + 0.5) - n) * pixel
    end
    local dx, dy = By(right), By(top)
    if math.abs(dx) < 0.001 and math.abs(dy) < 0.001 then return end
    local points = {}
    for i = 1, text:GetNumPoints() do points[i] = { text:GetPoint(i) } end
    for _, p in ipairs(points) do text:SetPoint(p[1], p[2], p[3], (p[4] or 0) + dx, (p[5] or 0) + dy) end
end

-- A text right-aligned. The game draws a text whose alignment alone changed where it was, until its words, font
-- or width change: the words are written again, so it is drawn at the right.
local function RightAligned(text)
    text:SetJustifyH("RIGHT")
    local words = text.GetText and text:GetText()
    if type(words) == "string" and words ~= "" and text.SetText then
        text:SetText("")
        text:SetText(words)
    end
end

-- Who to see, after Polestar laid its header out: the name to the right edge (the lines under it hang on
-- the name and are as wide, so they only need to be right-aligned). `edge`: where the right edge is, when
-- that is known (the layout's own pass, after the rows); else a guess that pass corrects.
local function Person(person, width, edge)
    local name = type(person) == "table" and person.Name
    if not (name and name.GetNumPoints) then return end
    local own = Own(person)
    own.person = true
    local _, y = TopLeft(name, own)
    if not y then return end
    local right = edge and person:GetRight()
    local inset = right and (right - edge) or own.inset
        or math.max(0, ((person:GetWidth() or 0) - (width or person:GetWidth() or 0)) / 2)
    own.inset = inset
    TrackerFont(name, "line", person)
    TrackerColor(name, "Header", 0.75, 0.61, 0)
    -- (a mark Polestar puts after the name, "a group is advised": before it, the name itself at the edge)
    local said = name.GetText and name:GetText()
    local words, mark
    if type(said) == "string" then words, mark = said:match("^(.-) (|T[^|]+|t)$") end
    if words and words ~= "" then
        name:SetText(mark .. " " .. words)
        own.mark = true
    end
    name:ClearAllPoints()
    name:SetPoint("TOPRIGHT", person, "TOPRIGHT", -inset, y)
    name:SetJustifyH("RIGHT")
    -- (the lines under it, where the place is and why: each under the one before, ending where the name ends,
    -- whatever room Polestar left them)
    local above = name
    for _, key in ipairs({ "Where", "Why" }) do
        local line = person[key]
        if type(line) == "table" and line.SetJustifyH then
            RightAligned(line)
            if Showing(line) and line.ClearAllPoints then
                own.lines = true
                line:ClearAllPoints()
                line:SetPoint("TOPRIGHT", above, "BOTTOMRIGHT", 0, -3)
                above = line
            end
        end
    end
    -- (on whole pixels, each after the one it hangs from)
    OnPixels(name)
    for _, key in ipairs({ "Where", "Why" }) do
        if Showing(person[key]) and person[key].GetNumPoints then OnPixels(person[key]) end
    end
    if Showing(person.Icon) then
        own.icon = true
        person.Icon:Hide()
    end
end

-- A region's anchors, to put back later.
local function Points(region)
    local points = {}
    for i = 1, region:GetNumPoints() do points[i] = { region:GetPoint(i) } end
    return points
end

local function Restore(region, points)
    if not (points and region and region.ClearAllPoints) then return end
    region:ClearAllPoints()
    for _, p in ipairs(points) do region:SetPoint(p[1], p[2], p[3], p[4] or 0, p[5] or 0) end
end

-- The offsets of the anchor of a region that is named `name` ("LEFT", "TOPLEFT").
local function Offsets(region, name)
    for i = 1, region:GetNumPoints() do
        local point, _, _, x, y = region:GetPoint(i)
        if point == name then return x or 0, y or 0 end
    end
end

-- A text moved sideways so that its right end is at the edge (every anchor it has by as much, so it keeps
-- its width); `own` keeps where Polestar had it.
local function ToEdge(region, edge, own)
    local right = edge and region.GetRight and region:GetRight()
    if not right then return end
    local points = Points(region)
    if own and not own.home then own.home = points end
    local by = edge - right
    if math.abs(by) < 0.5 then return end
    for _, p in ipairs(points) do region:SetPoint(p[1], p[2], p[3], (p[4] or 0) + by, p[5] or 0) end
end

local function Home(region, own)
    if not (own and own.home) then return end
    Restore(region, own.home)
    own.home = nil
end

-- How wide a text's words are as it stands (its longest line when it is wrapped).
local function Wide(text)
    local wide = text.GetWrappedWidth and text:GetWrappedWidth()
    if not wide or wide <= 0 then wide = math.min(text:GetStringWidth() or 0, text:GetWidth() or 0) end
    return wide
end

-- How far in from a frame's left a mark goes that stands just before a text `wide` px wide ending at the
-- edge (Polestar keeps its marks at a frame's left: the mark keeps its anchor's name, only its place changes,
-- so that Polestar setting that anchor again moves it and never stretches it).
local function Before(frame, edge, wide, mark, gap)
    local right, width = frame:GetRight(), frame:GetWidth() or 0
    if not (edge and right) then return nil end
    return width - (right - edge) - wide - gap - (mark:GetWidth() or 0)
end

-- What a row keeps at its right for its own buttons and count, as Polestar measures it (its numbers): the
-- group finder's button and the "other way" button (4 past their width), "Share", an optional goal's "Skip",
-- and the count's column.
-- It comes back as all of it, and the buttons' share.
local function Kept(row)
    local buttons, column = 0, 0
    for _, key in ipairs({ "psFinder", "Alt" }) do
        if Showing(row[key]) and row[key].GetWidth then buttons = buttons + (row[key]:GetWidth() or 0) + 4 end
    end
    for _, key in ipairs({ "Share", "Skip" }) do
        if Showing(row[key]) and row[key].GetWidth then buttons = buttons + (row[key]:GetWidth() or 0) + 2 end
    end
    local count = row.psCountCol
    if Showing(count) and count.GetUnboundedStringWidth then
        column = math.ceil(count:GetUnboundedStringWidth() or 0) + 8
    end
    return buttons + column, buttons
end

-- After Polestar measured and stacked the rows: where the right edge is, and each row's text and the line
-- under it to it. Polestar leaves a row room at its right: a margin, and more for what it puts there (a
-- count, a button). The margin is that room less what the row keeps for its own (so a step whose every row
-- has a button doesn't move the edge in), the least over the rows; the edge is that far in from a row's
-- right. It comes back in the window's own coordinates, and is kept for a pass that has no rows.
-- Polestar's reward pick under a turn-in ("Take <item> - best vendor value", "^ <item> +12%", "Reward: ..."):
-- its words end at the line's right end, the gain after them at the very end, the chevron just before them;
-- all at the top of the line, which Polestar makes taller than its words (returned: the words' height).
-- Polestar sets the words' anchor on every paint and the line's own on every measure; the chevron's only once.
-- (it stands this much further from the line above and the line under than Polestar puts it, so that the turn-in's
-- lines don't read as one block)
local PICK_GAP = 2
local function GearPick(pick)
    local text, gain, chevron = pick.Text, pick.Gain, pick.Chevron
    if not (type(text) == "table" and text.SetJustifyH and text.ClearAllPoints) then return end
    local high = text.GetStringHeight and text:GetStringHeight() or 0
    local after = 0
    if Showing(gain) and gain.ClearAllPoints then
        gain:ClearAllPoints()
        gain:SetPoint("TOPRIGHT", pick, "TOPRIGHT", 0, 0)
        after = Wide(gain) + 8
    end
    text:ClearAllPoints()
    text:SetPoint("TOPRIGHT", pick, "TOPRIGHT", -after, 0)
    RightAligned(text)
    if Showing(chevron) and chevron.ClearAllPoints then
        chevron:ClearAllPoints()
        chevron:SetPoint("RIGHT", pick, "TOPRIGHT", -(after + Wide(text) + 4), -high / 2)
    end
    return high
end

-- A row's own buttons go before its text (Polestar puts them back at the right each time it measures the
-- row), so that the text ends at the edge, or at its count.
local function Rows(parts)
    local window = type(parts) == "table" and parts.window
    local seen, margin, rowRight = {}, nil, nil
    for _, row in ipairs(type(parts) == "table" and parts.rows or {}) do
        local text = row.Text
        local own = changed[row]
        if own and own.row and text and row:IsShown() then
            local x, y = TopLeft(text, own)
            local width = row:GetWidth() or 0
            if x and width > 0 then
                -- (Polestar made the text as wide as the row less its left and right room)
                local right = math.max(0, width - x - (text:GetWidth() or 0))
                local kept, buttons = Kept(row)
                local bare = math.max(0, right - kept)
                seen[#seen + 1] = { row = row, own = own, right = right - buttons, y = y, bare = bare,
                    buttons = buttons }
                if not margin or bare < margin then margin = bare end
                rowRight = rowRight or row:GetRight()
            end
        end
    end
    for _, at in ipairs(seen) do
        local row, text, sub = at.row, at.row.Text, at.row.Sub
        text:ClearAllPoints()
        text:SetPoint("TOPRIGHT", row, "TOPRIGHT", -at.right, at.y)
        text:SetJustifyH("RIGHT")
        if at.buttons > 0 then
            local count = row.psCountCol
            if Showing(count) and count.SetPoint then count:SetPoint("RIGHT", row, "RIGHT", -(at.bare - 4), 0) end
            local before = at.right + Wide(text) + 4
            for _, key in ipairs({ "psFinder", "Alt", "Share", "Skip" }) do
                local button = row[key]
                local across, down
                if Showing(button) and button.GetNumPoints then across, down = Offsets(button, "TOPRIGHT") end
                if down then
                    button:SetPoint("TOPRIGHT", row, "TOPRIGHT", -before, down)
                    before = before + (button:GetWidth() or 0) + ((key == "psFinder" or key == "Alt") and 4 or 2)
                end
            end
        end
        if sub and sub:IsShown() and sub:GetNumPoints() > 0 then
            local point, under, _, _, down = sub:GetPoint(1)
            if point == "TOPLEFT" and under then
                at.own.subUnder, at.own.subDown = under, down or 0
            end
            -- (under the text, but out to the edge: the text may end short of it, before a count)
            if at.own.subUnder then
                sub:ClearAllPoints()
                sub:SetPoint("TOPRIGHT", at.own.subUnder, "BOTTOMRIGHT",
                    at.own.subUnder == text and (at.right - margin) or 0, at.own.subDown)
            end
            sub:SetJustifyH("RIGHT")
            at.own.sub = true
        end
        -- (the reward pick, under the lines above it: out to the edge as they are; Polestar hangs it from the
        -- left end of the line above on every measure)
        local pick = row.psGearPick
        if Showing(pick) and pick.GetNumPoints and pick:GetNumPoints() > 0 then
            local point, above, _, _, down = pick:GetPoint(1)
            if point == "TOPLEFT" and above then
                pick:ClearAllPoints()
                pick:SetPoint("TOPRIGHT", above, "BOTTOMRIGHT", above == text and (at.right - margin) or 0,
                    (down or 0) - PICK_GAP)
            end
            local high = GearPick(pick)
            at.own.pick = true
            -- (Polestar's line is taller than its words: the line under hangs from the words, so the room
            -- left over goes under the step, before the next one)
            local tall = pick:GetHeight() or 0
            local grow = PICK_GAP
            if Showing(sub) and at.own.subUnder == pick then
                local spare = high and math.max(0, tall - high) or 0
                sub:ClearAllPoints()
                sub:SetPoint("TOPRIGHT", pick, "TOPRIGHT", 0,
                    (at.own.subDown or 0) - PICK_GAP - (spare > 0.5 and high or tall))
                grow = grow + PICK_GAP
            end
            -- (the row grows by those gaps; Polestar sizes it anew on every measure, and a row folding shut is
            -- left to Polestar)
            local rowTall, grown = row:GetHeight() or 0, at.own.grown
            local folding = row.psK and row.psK < 1
            if not folding and not (grown and math.abs(rowTall - grown.to) < 0.01) then
                at.own.grown = { from = rowTall, to = rowTall + grow }
                row:SetHeight(rowTall + grow)
            end
        end
        -- (its lines on whole pixels, each after the one it hangs from; the rows above are already sized)
        OnPixels(text)
        if Showing(pick) then
            OnPixels(pick.Text)
            if Showing(pick.Gain) then OnPixels(pick.Gain) end
        end
        if Showing(sub) then OnPixels(sub) end
    end
    local own = type(window) == "table" and Own(window)
    if own and rowRight and margin then own.edge = rowRight - margin end
    if own and not own.edge and window.GetRight and window:GetRight() then own.edge = window:GetRight() - EDGE end
    -- (the window is kept on screen by the game: its margin right of the text may hang past the screen's
    -- edge, so that the text itself can go as far out as the tracker's)
    local right = own and own.edge and window.GetRight and window:GetRight()
    if right and window.SetClampRectInsets then
        own.clamp = true
        window:SetClampRectInsets(0, -math.max(0, right - own.edge), 0, 0)
    end
    return own and own.edge
end

-- The heading: the title alone on its row, at the right edge, as the tracker's zone headings are.
local function Heading(parts, edge)
    local nav = type(parts) == "table" and parts.nav
    if not (nav and nav.Title and nav.Title.SetJustifyH) then return end
    local own = Own(nav)
    own.nav = true
    nav.psFitTitle = true -- (Polestar leaves the title's width to the layout)
    local title = nav.Title
    TrackerFont(title, "zone", nav)
    title:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    title:SetJustifyH("RIGHT")
    title:SetWordWrap(false)
    -- (where Polestar had it, for leaving: its numbers follow the look)
    own.homes = own.homes or {}
    own.homes[title] = own.homes[title] or Points(title)
    title:ClearAllPoints()
    local width = nav:GetWidth() or 0
    local navRight = edge and nav:GetRight()
    local inset = navRight and (navRight - edge) or own.inset or EDGE
    own.inset = inset
    local room = math.max(40, width - inset - 8)
    local switch, name = parts.tabSwitch, nil
    if Showing(switch) and type(switch.Label) == "table" and switch.Label.SetTextColor then
        -- The menu of the guides open is the heading (see the top): its name ends at the right edge.
        local label = switch.Label
        name = label.GetUnboundedStringWidth and label:GetUnboundedStringWidth() or label:GetStringWidth()
        name = math.min(math.ceil(name or 0), room)
        local tail = SWITCH_TAIL + (Showing(switch.Badge) and (switch.Badge:GetWidth() or 0) + 6 or 0)
        local helper = own.helper
        if not helper then
            helper = CreateFrame("Frame", nil, nav)
            helper:SetSize(1, 1)
            own.helper = helper
        end
        helper:ClearAllPoints()
        helper:SetPoint("LEFT", nav, "RIGHT", -(inset + name + SWITCH_LEAD), 0)
        -- (the title, out of sight now, lends the button its place and its room: Polestar puts the button
        -- 7 left of the title's first anchor and gives the name the title's width less the button's parts)
        title:SetPoint("LEFT", helper, "LEFT", 7, 0)
        title:SetPoint("RIGHT", nav, "RIGHT", tail + 22 - inset, 0)
        switch:ClearAllPoints()
        switch:SetPoint("LEFT", helper, "LEFT", 0, 0)
        -- (clear, and for the two pictures no size either: Polestar paints them again when it draws)
        own.sizes = own.sizes or {}
        for _, key in ipairs({ "Icon", "Badge", "Chevron" }) do
            local piece = switch[key]
            if type(piece) == "table" and piece.SetAlpha then
                piece:SetAlpha(0)
                if key ~= "Badge" and piece.SetSize and piece.GetWidth then
                    own.sizes[key] = own.sizes[key] or piece:GetWidth()
                    piece:SetSize(0.001, 0.001)
                end
            end
        end
        label:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
        if not own.switch then
            -- (Polestar colours the name again when the pointer leaves it)
            switch:HookScript("OnLeave", function(self)
                local mine = changed[nav]
                if mine and mine.switch == self and type(self.Label) == "table" then
                    self.Label:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
                end
            end)
        end
        own.switch = switch
    else
        title:SetPoint("RIGHT", nav, "RIGHT", -inset, 0)
        title:SetWidth(room)
        name = Showing(title) and math.min(title:GetStringWidth() or 0, room) or nil
    end
    if ns.TrackerZoneBar and name then
        local right = nav:GetRight()
        local reach = Reach(nav, right and (right - inset))
        own.bar = ns.TrackerZoneBar(nav, name + reach, width + reach, reach - inset)
    elseif own.bar then
        own.bar:Hide()
    end
end

-- The controls (the step counter with its arrows, the menu, the buttons, Skip): a row at the bottom of the
-- window, ending at the edge, each anchored to the window itself (Polestar chains them to one another, and
-- a chain of our own through those could close a ring).
local function Controls(parts, edge)
    local nav, window = type(parts) == "table" and parts.nav, type(parts) == "table" and parts.window
    if not (type(nav) == "table" and type(window) == "table" and window.GetRight) then return end
    local own = Own(nav)
    own.controls = true
    own.homes = own.homes or {}
    local list, seen, total = {}, {}, 0
    local function Add(control)
        if type(control) ~= "table" or seen[control] or not control.ClearAllPoints then return end
        seen[control] = true
        -- (the step counter and the menu stay where they are when the layout leaves, so where Polestar had them
        -- is kept; its buttons and Skip it chains to the menu again when it next draws)
        if (control == nav.Steps or control == nav.Menu) and not own.homes[control] then
            own.homes[control] = Points(control)
        end
        if not control:IsShown() then return end
        list[#list + 1] = control
        total = total + (control:GetWidth() or 0) + (#list > 1 and CONTROL_GAP or 0)
    end
    Add(nav.Steps)
    Add(nav.Menu)
    for _, button in ipairs(nav.psButtons or {}) do Add(button) end
    Add(nav.Skip)
    local right = window:GetRight()
    local at = (edge and right and (edge - right) or -EDGE) - total
    for _, control in ipairs(list) do
        control:ClearAllPoints()
        control:SetPoint("LEFT", window, "BOTTOMRIGHT", at, FOOT / 2)
        at = at + (control:GetWidth() or 0) + CONTROL_GAP
    end
end

-- The tip under the goals and the line after them ("Then: ..."): right-aligned, to the edge (the line after
-- them only while the count Polestar keeps right of it is empty).
local function Tip(parts, edge)
    for _, key in ipairs({ "tip", "after" }) do
        local part = type(parts) == "table" and parts[key]
        local text = type(part) == "table" and part.Text
        if text and text.SetJustifyH and Showing(part) then
            local own = Own(part)
            own.justified = true
            RightAligned(text)
            local count = part.Count
            local counted = Showing(count) and count.GetText and (count:GetText() or "") ~= ""
            if not counted then ToEdge(text, edge, own) end
            -- The tip's arrow: just before its text.
            local toggle = part.Toggle
            if type(toggle) == "table" and toggle.GetNumPoints then
                local x, y = Offsets(toggle, "TOPLEFT")
                local at = y and Before(part, edge, Wide(text), toggle, 4)
                if at then
                    own.toggle = own.toggle or x
                    toggle:SetPoint("TOPLEFT", part, "TOPLEFT", at, y)
                end
            end
        end
    end
end

-- "While you're here": no box round it. The pace lines under the goals (not one of the parts Polestar hands
-- over: found among the body's frames by what it holds) and the folded lines among the goals ("3 done",
-- found the same way): right-aligned, to the edge.
local function Extras(parts, edge)
    local here = type(parts) == "table" and parts.here
    if type(here) == "table" then
        for _, key in ipairs({ "Panel", "Edge" }) do
            if type(here[key]) == "table" and here[key].SetAlpha then
                here[key]:SetAlpha(0)
                Own(here).cleared = true
            end
        end
    end
    local body = type(parts) == "table" and parts.body
    if type(body) == "table" and body.GetChildren then
        local own = Own(body)
        if own.pace == nil then
            own.pace = false
            for _, child in ipairs({ body:GetChildren() }) do
                if type(child.Text) == "table" and type(child.Rest) == "table" and type(child.Icon) == "table"
                    and child.Text.SetJustifyH and child.Rest.SetJustifyH then
                    own.pace = child
                end
            end
        end
        local pace = own.pace
        if pace and Showing(pace) and edge and pace:GetRight() then
            -- (the first line runs from its glyph to the frame's right: its right end to the edge, and the
            -- glyph just before its words; the second line under it, to the edge)
            local text, rest, glyph = pace.Text, pace.Rest, pace.Icon
            own.paceText, own.paceRest = own.paceText or Points(text), own.paceRest or Points(rest)
            text:SetJustifyH("RIGHT")
            text:SetPoint("RIGHT", pace, "RIGHT", edge - pace:GetRight(), 0)
            local x, y = Offsets(glyph, "LEFT")
            local wide = math.min(text:GetStringWidth() or 0, math.max(0, (pace:GetWidth() or 0) - 60))
            local at = y and Before(pace, edge, wide, glyph, 7)
            if at then
                own.paceGlyph = own.paceGlyph or x
                glyph:SetPoint("LEFT", pace, "LEFT", at, y)
            end
            local _, _, _, _, down = rest:GetPoint(1)
            rest:ClearAllPoints()
            rest:SetPoint("TOPRIGHT", text, "BOTTOMRIGHT", 0, down or 0)
            rest:SetJustifyH("RIGHT")
        end
    end
    -- The folded lines: a tick, a text, an arrow at the right. The text right-aligned up to the arrow, the
    -- tick just before the text.
    local list = type(parts) == "table" and type(parts.goals) == "table" and parts.goals.Child
    if type(list) ~= "table" or not list.GetChildren then return end
    for _, line in ipairs({ list:GetChildren() }) do
        local text, tick = line.Text, line.Icon
        if type(text) == "table" and type(tick) == "table" and type(line.Chevron) == "table" and not line.Sub
            and text.SetJustifyH and tick.ClearAllPoints and Showing(line) then
            local own = Own(line)
            if not own.tick then own.tick = { tick:GetPoint(1) } end
            text:SetJustifyH("RIGHT")
            -- (before the first line of the words, where they wrap: as wide as their widest line, half a line
            -- down from their top)
            local _, size = text:GetFont()
            tick:ClearAllPoints()
            tick:SetPoint("RIGHT", text, "TOPRIGHT", -(Wide(text) + 6), -((size or 12) / 2 + 1))
        end
    end
end

local function Justify(region, how)
    if type(region) == "table" and region.SetJustifyH then region:SetJustifyH(how) end
end

local function Fade(region, alpha)
    if type(region) == "table" and region.SetAlpha then region:SetAlpha(alpha) end
end

-- A heading as a zone's in the tracker: the text in the zone font, gold, with the bar under it running a
-- little past its right end. `frame`: what the text is on.
-- `hold`: Polestar colours this text again by itself (a card it repaints when a distance changes): its colour
-- is put back whenever that happens, while the layout dresses the card.
-- `title`: not a zone's heading but a quest's title (the tracker's line font and title colour, no bar): for
-- what stands right under the guide's own heading, where a second heading would read as two in a row.
local function Headed(words, frame, hold, title)
    local at = bars[words]
    if not at then
        at = { holder = CreateFrame("Frame", nil, frame) }
        bars[words] = at
    end
    at.on = true
    local r, g, b = GOLD[1], GOLD[2], GOLD[3]
    if title then
        r, g, b = 0.75, 0.61, 0
        if ns.TrackerColor then r, g, b = ns.TrackerColor("Header") end
    end
    at.r, at.g, at.b = r, g, b
    TrackerFont(words, title and "line" or "zone", frame)
    words:SetTextColor(r, g, b)
    if hold and not at.held then
        at.held = true
        hooksecurefunc(words, "SetTextColor", function(self, nr, ng, nb)
            if at.on and not (nr == at.r and ng == at.g and nb == at.b) then self:SetTextColor(at.r, at.g, at.b) end
        end)
    end
    if title then
        at.holder:Hide()
        if at.bar then at.bar:Hide() end
        return
    end
    if not (ns.TrackerZoneBar and frame.GetWidth) then return end
    at.holder:ClearAllPoints()
    -- (under the heading's text, as the main heading's bar is: the frame the text is on draws over it)
    if at.holder.SetFrameLevel and frame.GetFrameLevel then
        at.holder:SetFrameLevel(math.max(0, (frame:GetFrameLevel() or 1) - 1))
    end
    at.holder:SetPoint("TOPLEFT", words, "TOPLEFT", 0, 0)
    at.holder:SetPoint("BOTTOMRIGHT", words, "BOTTOMRIGHT", 0, 0)
    at.holder:Show()
    local reach = Reach(frame, words.GetRight and words:GetRight())
    at.bar = ns.TrackerZoneBar(at.holder, Wide(words) + reach, (frame:GetWidth() or 0) + reach, reach)
end

-- "While you're here" (a heading; rows of a glyph, a text with a line under it, a distance and a close button
-- at the right): the heading as a section's, at the edge; a row's text right-aligned up to the distance, as a
-- "- ..." line without its glyph. Polestar anchors all of it anew whenever it lays the block out.
local function Here(parts, edge)
    local here = type(parts) == "table" and parts.here
    if type(here) ~= "table" or type(here.Rows) ~= "table" then return end
    local own = Own(here)
    own.rows = true
    local label = here.Label
    if type(label) == "table" and label.GetNumPoints and Showing(label) then
        Headed(label, here)
        ToEdge(label, edge)
    else
        label = nil
    end
    -- (the rows as far under the heading as the tracker's lines are under a zone's: measured where they stand,
    -- so it holds whatever room Polestar itself left, and nothing moves a second time)
    local drop
    for _, row in ipairs(here.Rows) do
        local words, glyph = row.Text, row.Icon
        if type(words) == "table" and words.SetJustifyH and Showing(row) then
            if drop == nil then
                local under, top = label and label.GetBottom and label:GetBottom(), words.GetTop and words:GetTop()
                drop = under and top and (under - HERE_GAP - top) or 0
            end
            if drop ~= 0 and row.GetPoint then
                local point, onto, at, x, y = row:GetPoint(1)
                if point == "TOPLEFT" and y then row:SetPoint("TOPLEFT", onto, at, x or 0, y + drop) end
            end
            words:SetJustifyH("RIGHT")
            Justify(row.Sub, "RIGHT")
            local said = words:GetText()
            if type(said) == "string" and said ~= "" and said:sub(1, 2) ~= "- " then words:SetText("- " .. said) end
            local mine = Own(row)
            if Showing(glyph) then
                mine.glyph = true
                glyph:Hide()
            end
            -- The distance: at the end of the line under the text, where there is one, instead of in a column
            -- of its own right of the text; the close button with it gone (a right-click on the row does the
            -- same): the text then runs out to the edge. Polestar writes the line under the text anew when it
            -- fills the row: what stands there that isn't ours is its.
            local sub, away = row.Sub, row.Dist
            if Showing(sub) and sub.GetText and type(away) == "table" and away.GetText then
                local now, yards = sub:GetText(), away:GetText()
                if now ~= mine.subShown then mine.subBase = now end
                if type(yards) == "string" and yards ~= "" and type(mine.subBase) == "string" then
                    mine.subShown = mine.subBase .. "  \194\183  " .. yards
                    sub:SetText(mine.subShown)
                end
                if Showing(away) then
                    mine.away = true
                    away:Hide()
                end
                if Showing(row.Close) then
                    mine.close = true
                    row.Close:Hide()
                end
                ToEdge(words, edge)
            end
        end
    end
end

-- The Journey (Polestar's list of the way there, under the step: a heading with the whole time and distance and
-- an arrow at its right; "To ..."; rows of a number, a glyph, a text, and a time at the right): the arrow to the
-- edge with the time and distance before it and the name before those; "To ..." to the edge; a row's time at
-- the edge, its text right-aligned up to the time, its glyph and number just before the text; the bar at the
-- far left of the step being walked gone (that step is always the first). Polestar anchors a row's pieces
-- once, when it makes the row: where they were is kept, for leaving. It writes the rows anew by itself (a leg
-- done, a new route): the glyphs are put before the new words then.
-- Its pieces: from the window's parts, where Polestar hands them over (the part "journey", with Head, Dest, More
-- and Rows on it; none before it is built, and none from a Polestar before 0.4.5).
local function JourneyPieces(parts)
    local frame = type(parts) == "table" and parts.journey
    if type(frame) == "table" and type(frame.Rows) == "table" then
        return frame, frame.Head, frame.Rows, frame.Dest, frame.More
    end
end

-- DIAGNOSTIC (temporary, local only: comes out once the cause is known). Now and then the Journey is found
-- back at Polestar's own layout ("To ..." and the rows left-aligned, the heading still dressed) and the cause
-- isn't known. Kept: the last things that happened to the Journey (the hooks, the dressing and where it
-- stopped, its errors, leaving, and every write to "To ..." or a row's words that wasn't the dressing, with
-- who wrote it), and when the watch below finds it astray, how it stood then. In M.db.journeyLog (the last
-- three times), shown by /kk polestarskin journey.
local trail = {}
local dressing = false      -- (the layout itself moving the Journey's pieces)
local via = "?"             -- (what asked for the dressing: guideLayout, guideJourney, the watch)
local watched = setmetatable({}, { __mode = "k" })
local function Note(what)
    trail[#trail + 1] = ("%.1f %s"):format(GetTime and GetTime() or 0, what)
    if #trail > 80 then table.remove(trail, 1) end
end
-- Who called: the first lines of the stack outside this file, shortened to the addon's folder.
local function Caller()
    if not debugstack then return "?" end
    local out = {}
    for line in (debugstack(3, 6, 0) or ""):gmatch("[^\n]+") do
        if not line:find("PolestarSkin", 1, true) then
            out[#out + 1] = (line:gsub("^.-AddOns[/\\]", ""):gsub("^%s+", ""))
            if #out == 3 then break end
        end
    end
    return table.concat(out, " < ")
end
-- What a region is to the Journey, for the notes.
local function Named(region, parts)
    if region == nil then return "nil" end
    local frame, head, rows, dest = JourneyPieces(parts)
    if region == frame then return "journey" end
    if region == dest then return "dest" end
    if type(frame) == "table" and region == frame.List then return "list" end
    if type(head) == "table" then
        for key, piece in pairs(head) do if piece == region then return "head." .. tostring(key) end end
    end
    for i, row in ipairs(rows or {}) do
        if region == row then return "row" .. i end
        for _, key in ipairs({ "Text", "Time", "Icon", "Num", "Sub" }) do
            if region == row[key] then return "row" .. i .. "." .. key end
        end
    end
    return tostring(region)
end
local function Where(region, parts)
    if not (type(region) == "table" and region.GetNumPoints) then return "?" end
    local out = {}
    for i = 1, region:GetNumPoints() do
        local point, rel, relPoint, x, y = region:GetPoint(i)
        out[#out + 1] = ("%s>%s.%s(%d,%d)"):format(tostring(point), Named(rel, parts), tostring(relPoint),
            math.floor((x or 0) + 0.5), math.floor((y or 0) + 0.5))
    end
    local right = region.GetRight and region:GetRight()
    return table.concat(out, " ") .. (right and (" right " .. math.floor(right + 0.5)) or " right nil")
        .. (region.GetJustifyH and (" " .. tostring(region:GetJustifyH())) or "")
        .. (region.IsShown and (region:IsShown() and "" or " hidden") or "")
end
-- Writes to "To ..." and a row's words that weren't the dressing, with who wrote them.
local function Follow(region, label)
    if watched[region] or not hooksecurefunc or type(region) ~= "table" then return end
    watched[region] = true
    hooksecurefunc(region, "SetJustifyH", function(_, how)
        if not dressing then Note(label .. " justify " .. tostring(how) .. " by " .. Caller()) end
    end)
    hooksecurefunc(region, "SetPoint", function(_, point)
        if not dressing then Note(label .. " SetPoint " .. tostring(point) .. " by " .. Caller()) end
    end)
end
local function Snapshot(parts, edge)
    local frame, head, rows, dest = JourneyPieces(parts)
    local lines = { "edge " .. tostring(edge and math.floor(edge + 0.5)) .. ", journey " .. tostring(frame)
        .. (type(frame) == "table" and frame.GetParent and (frame:GetParent() == parts.body and "" or " NOT on body")
        or "") .. (type(frame) == "table" and frame.IsVisible and (frame:IsVisible() and "" or " not visible") or "") }
    if type(head) == "table" then lines[#lines + 1] = "head.Label " .. Where(head.Label, parts) end
    lines[#lines + 1] = "dest " .. Where(dest, parts)
    for i, row in ipairs(rows or {}) do
        if Showing(row) then
            lines[#lines + 1] = ("row%d %s dressed %s text %s | time %s"):format(i, tostring(row.Text),
                tostring(changed[row] and changed[row].journey and true or false), Where(row.Text, parts),
                Where(row.Time, parts))
        end
    end
    return lines
end
local lastIncident
local function Incident(parts, edge)
    local now = GetTime and GetTime() or 0
    if lastIncident and now - lastIncident < 10 then return end
    lastIncident = now
    Note("ASTRAY: found by the watch")
    local copy = {}
    for i, line in ipairs(trail) do copy[i] = line end
    M.db.journeyLog = M.db.journeyLog or {}
    table.insert(M.db.journeyLog, 1, { when = date and date("%Y-%m-%d %H:%M:%S") or "?",
        polestar = C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata("Polestar", "Version"),
        state = Snapshot(parts, edge), trail = copy })
    while #M.db.journeyLog > 3 do table.remove(M.db.journeyLog) end
    ns:Print("Polestar Skin: the Journey was found left-aligned again and put right; what happened is kept "
        .. "(/kk polestarskin journey)")
end
-- (end of the diagnostic's helpers)

local function Journey(parts, edge)
    local frame, head, rows, dest, more = JourneyPieces(parts)
    if not rows then return "no rows" end
    if type(frame) ~= "table" or type(head) ~= "table" or not (edge and Showing(frame)) then
        return "skipped (edge " .. tostring(edge) .. ", shown " .. tostring(Showing(frame)) .. ")"
    end
    -- (the live window's: a copy of the window, as the settings show one, has a panel of its own)
    if type(parts) ~= "table" or not frame.GetParent or frame:GetParent() ~= parts.body then
        return "skipped (not on the live window's body)"
    end
    Follow(dest, "dest")
    for i, row in ipairs(rows) do Follow(row.Text, "row" .. i .. ".Text") end
    local own = Own(frame)
    own.journey = true
    own.closeAt, own.arrowAt = own.closeAt or {}, own.arrowAt or {}
    -- (the x that stands at the very right while the way leads to a point of your own: the arrow hangs on it)
    if Showing(head.Close) then
        ToEdge(head.Close, edge, own.closeAt)
    elseif type(head.Icon) == "table" and head.Icon.GetNumPoints then
        ToEdge(head.Icon, edge, own.arrowAt)
    end
    local label, whole = head.Label, head.Time
    if type(label) == "table" and label.ClearAllPoints and type(whole) == "table" then
        own.label = own.label or Points(label)
        Headed(label, head, true, true)
        label:ClearAllPoints()
        label:SetPoint("RIGHT", whole, "LEFT", -10, 0)
    end
    for index = 1, 2 do
        local line = index == 1 and dest or more
        if type(line) == "table" and line.SetJustifyH and line.GetNumPoints and Showing(line) then
            line:SetJustifyH("RIGHT")
            ToEdge(line, edge)
        end
    end
    for _, row in ipairs(rows) do
        local text, time, glyph, number, sub = row.Text, row.Time, row.Icon, row.Num, row.Sub
        if Showing(row) and type(text) == "table" and text.ClearAllPoints and type(time) == "table"
            and time.GetNumPoints then
            local mine = Own(row)
            if not mine.journey then
                mine.journey = { text = Points(text), time = {} }
                for name, piece in pairs({ glyph = glyph, number = number, sub = sub }) do
                    if type(piece) == "table" and piece.ClearAllPoints then mine.journey[name] = Points(piece) end
                end
            end
            local kept = mine.journey
            ToEdge(time, edge, kept.time)
            text:ClearAllPoints()
            text:SetPoint("RIGHT", time, "LEFT", -8, 0)
            text:SetJustifyH("RIGHT")
            if kept.glyph then
                glyph:ClearAllPoints()
                glyph:SetPoint("RIGHT", text, "RIGHT", -(Wide(text) + 7), 0)
                if kept.number then
                    number:ClearAllPoints()
                    number:SetPoint("RIGHT", glyph, "LEFT", -6, 0)
                end
            end
            if kept.sub then
                sub:ClearAllPoints()
                sub:SetPoint("TOPRIGHT", text, "BOTTOMRIGHT", (time:GetWidth() or 0) + 8, -2)
                sub:SetJustifyH("RIGHT")
            end
            Fade(row.Bar, 0)
        end
    end
end

-- "Along the way" (a heading over rows of a glyph and a text, which Polestar lays out at the window's layout and
-- writes anew at every render): the heading as a section's, at the edge, just over the first row; the rows as
-- "- ..." lines right-aligned to the edge, without their glyphs; its rule gone. Rows: Polestar's own list of
-- them where it hands that over (along.Rows), else the frame's children that are rows.
local function AlongRows(along)
    local rows = {}
    local list = type(along.Rows) == "table" and along.Rows or { along:GetChildren() }
    for _, row in ipairs(list) do
        if type(row) == "table" and type(row.Text) == "table" and type(row.Icon) == "table" and row.Text.SetJustifyH
            and Showing(row) then
            rows[#rows + 1] = row
        end
    end
    table.sort(rows, function(a, b) return (a:GetTop() or 0) > (b:GetTop() or 0) end)
    return rows
end

local function Along(parts, edge)
    local along = type(parts) == "table" and parts.along
    if type(along) ~= "table" or not along.GetChildren or not (edge and Showing(along)) then return end
    local own = Own(along)
    own.along = true
    Fade(along.Rule, 0)
    local rows = AlongRows(along)
    for _, row in ipairs(rows) do
        local words = row.Text
        Own(row).along = true
        words:SetJustifyH("RIGHT")
        local said = words:GetText()
        if type(said) == "string" and said ~= "" and said:sub(1, 2) ~= "- " then words:SetText("- " .. said) end
        if Showing(row.Icon) then row.Icon:Hide() end
        ToEdge(words, edge)
    end
    -- (the heading as far over the first row's words as the tracker's lines are under a zone's, ending where
    -- they end: at the edge)
    local label, first = along.Label, rows[1]
    if type(label) == "table" and label.ClearAllPoints and first then
        own.label = own.label or Points(label)
        label:SetJustifyH("RIGHT")
        label:ClearAllPoints()
        label:SetPoint("BOTTOMRIGHT", first.Text, "TOPRIGHT", 0, HERE_GAP)
        Headed(label, along, true)
    end
end

-- The card "another guide's step is close by", as Polestar has just laid it out (a heading, under it a glyph
-- and a title, an arrow at the right): no ground, the heading as a section's, the title right-aligned under
-- it, the glyph just before the title.
local function OtherTab(card)
    if type(card) ~= "table" then return end
    cards[card] = true
    -- (Polestar draws the card without its ground, stripe and border while it is marked so, and marks it
    -- its own again each time it lays it out: marked, and painted again through its own pointer-left script)
    card.psPlain = true
    local repaint = card.GetScript and card:GetScript("OnLeave")
    if type(repaint) == "function" then repaint(card) end
    local head, title, glyph = card.Head, card.Title, card.Icon
    if not (type(head) == "table" and type(title) == "table" and head.SetJustifyH and title.ClearAllPoints) then
        return
    end
    head:SetJustifyH("RIGHT")
    Headed(head, card, true, true)
    title:SetJustifyH("RIGHT")
    -- (the title hangs on the glyph as Polestar has it: turned round, so the glyph can follow the words. Under
    -- the heading's words, which stand in the middle of a box still as tall as Polestar's small font made it)
    local drop = ((head:GetHeight() or 0) + (head:GetStringHeight() or 0)) / 2 + 4
    title:ClearAllPoints()
    title:SetPoint("TOPRIGHT", head, "TOPRIGHT", 0, -drop)
    if type(glyph) == "table" and glyph.ClearAllPoints then
        glyph:ClearAllPoints()
        glyph:SetPoint("TOPRIGHT", title, "TOPRIGHT", -(Wide(title) + 6), 1)
    end
end

-- The class card, as Polestar has just laid it out (a medallion at the left, its lines beside it, a badge at
-- the top right, an "accept" line with a tick box): the medallion at the right, the lines right-aligned
-- beside it, the first of them as a section's heading (the lines under it that much lower), the badge at
-- the top left, no ground.
local function ClassCard(card)
    if type(card) ~= "table" then return end
    cards[card] = true
    Fade(card.Glow, 0)
    Fade(card.Stripe, 0)
    local accept = card.Accept
    if card.psSlim then
        if type(accept) == "table" then Justify(accept.Text, "RIGHT") end
        return
    end
    local ring, title = card.Ring, card.Title
    if not (type(ring) == "table" and type(title) == "table" and ring.GetNumPoints and title.GetWidth) then return end
    local x, y = Offsets(ring, "TOPLEFT")
    if not y then return end -- (not laid out by Polestar since we last turned it round)
    local lead = x + (ring:GetWidth() or 0) + 12 -- where Polestar starts the lines; their room ends 10 short
    ring:ClearAllPoints()
    ring:SetPoint("TOPRIGHT", card, "TOPRIGHT", -x, y)
    local room = title:GetWidth() or 0
    local badge = card.Badge
    if Showing(badge) and badge.ClearAllPoints then
        badge:ClearAllPoints()
        badge:SetPoint("TOPLEFT", card, "TOPLEFT", 10, -10)
    end
    -- (the heading in its larger font is taller than Polestar measured it: what is under it goes down by that)
    local head, lower = card.Head, 0
    if type(head) == "table" and head.GetStringHeight then
        local was = head:GetStringHeight() or 0
        head:SetJustifyH("RIGHT")
        Headed(head, card, true, true)
        lower = math.max(0, (head:GetStringHeight() or 0) - was)
    end
    for _, key in ipairs({ "Head", "Title", "Learn" }) do
        local line = card[key]
        if type(line) == "table" and line.GetNumPoints then
            local _, down = Offsets(line, "TOPLEFT")
            if down then
                -- (a line Polestar made narrower, beside the badge, keeps to the far side of it)
                line:SetPoint("TOPLEFT", card, "TOPLEFT", 10 + math.max(0, room - (line:GetWidth() or room)),
                    down - (key ~= "Head" and lower or 0))
                line:SetJustifyH("RIGHT")
            end
        end
    end
    local hit = card.LearnHit
    if type(hit) == "table" and hit.ClearAllPoints and type(card.Learn) == "table" then
        hit:ClearAllPoints()
        hit:SetPoint("TOPRIGHT", card.Learn, "TOPRIGHT", 0, 0)
    end
    if type(accept) == "table" and accept.GetNumPoints then
        local _, down = Offsets(accept, "TOPLEFT")
        if down then
            accept:SetPoint("TOPLEFT", card, "TOPLEFT", 10, down - lower)
            accept:SetPoint("RIGHT", card, "RIGHT", -lead, 0)
        end
        Justify(accept.Text, "RIGHT")
    end
    for _, key in ipairs({ "Trip", "Only" }) do
        local line = card[key]
        if type(line) == "table" and line.GetNumPoints then
            local left, down = Offsets(line, "TOPLEFT")
            if down then line:SetPoint("TOPLEFT", card, "TOPLEFT", left, down - lower) end
            Justify(line, "RIGHT")
        end
    end
end

-- Polestar's pop-up card (a class quest is open, a dungeon is: a frame of its own that sits on the window's
-- edge; a stripe, a medallion with a small header, a title and lines beside it, a badge and a close button at
-- the top right, a row or two of buttons): a section of its own. The title is its heading, at the edge over
-- the bar; the header (the badge before it) and the lines are right-aligned under it to the edge, the
-- medallion just before them; the buttons stand in rows that end at the edge; no stripe, no rule and no close
-- button ("Later" does the same). All of it is placed from the top by us, whatever Polestar's own pass left,
-- so going over it twice changes nothing. `window`: the guide's, for where the edge is.
local TOAST_PAD, TOAST_LEAD = 14, 12 -- px round the card (Polestar's own), and from the medallion to the lines
local function Toast(card, window)
    if type(card) ~= "table" or not Showing(card) then return end
    local title, head = card.Title, card.Head
    if not (type(title) == "table" and title.ClearAllPoints and type(head) == "table" and head.ClearAllPoints) then
        return
    end
    local own = Own(card)
    local close = card.Close
    -- (Polestar's one-line card, a setting of its own: left as it is, its close button with it)
    if not Showing(head) then
        if own.close and type(close) == "table" and close.Show then close:Show() end
        own.close = nil
        return
    end
    cards[card] = true
    own.toast = true
    for _, key in ipairs({ "Stripe", "Rule" }) do
        if Showing(card[key]) then card[key]:Hide() end
    end
    if Showing(close) then
        own.close = true
        close:Hide()
    end
    -- How far in from the card's right the edge is: as far as in the window, which the card is as wide as.
    local inset = EDGE
    local mine = type(window) == "table" and changed[window]
    local right = mine and mine.edge and window.GetRight and window:GetRight()
    local scale, theirs = card:GetEffectiveScale(), right and window:GetEffectiveScale()
    if right and theirs and scale and scale > 0 then inset = math.max(0, (right - mine.edge) * theirs / scale) end
    local room = (card:GetWidth() or 0) - inset - TOAST_PAD
    if room < 60 then return end
    local function At(region, y, x)
        region:ClearAllPoints()
        region:SetPoint("TOPRIGHT", card, "TOPRIGHT", -(inset + (x or 0)), -y)
    end

    title:SetWidth(room)
    At(title, TOAST_PAD)
    title:SetJustifyH("RIGHT")
    Headed(title, card, true)
    local y = TOAST_PAD + (title:GetStringHeight() or 0) + HERE_GAP
    local top = y

    -- The lines: the small header with the badge before it, then what else the card says.
    local ring = card.Ring
    local ringWide = Showing(ring) and ring.GetWidth and ring:GetWidth() or 0
    local lines = room - (ringWide > 0 and ringWide + TOAST_LEAD or 0)
    local badge = Showing(card.Badge) and card.Badge.ClearAllPoints and card.Badge or nil
    local badgeWide = badge and (badge:GetWidth() or 0) + 8 or 0
    head:SetWidth(math.max(40, lines - badgeWide))
    At(head, y)
    head:SetJustifyH("RIGHT")
    local tall = head:GetStringHeight() or 0
    if badge then
        badge:ClearAllPoints()
        badge:SetPoint("RIGHT", card, "TOPRIGHT", -(inset + Wide(head) + 8), -(y + tall / 2))
        tall = math.max(tall, (tall + (badge:GetHeight() or 0)) / 2)
    end
    local widest = Wide(head) + badgeWide
    y = y + tall + 4
    for _, key in ipairs({ "Giver", "Route" }) do
        local line = card[key]
        if Showing(line) and line.ClearAllPoints then
            line:SetWidth(lines)
            At(line, y)
            line:SetJustifyH("RIGHT")
            widest = math.max(widest, Wide(line))
            y = y + (line:GetStringHeight() or 0) + 3
        end
    end
    -- (a row of spell or item icons, "+N more" after them)
    local icons = {}
    for _, icon in ipairs(type(card.SpellRow) == "table" and card.SpellRow or {}) do
        if Showing(icon) and icon.ClearAllPoints then icons[#icons + 1] = icon end
    end
    if #icons > 0 then
        local used, more = 0, card.SpellMore
        if Showing(more) and more.ClearAllPoints then
            more:ClearAllPoints()
            more:SetPoint("RIGHT", card, "TOPRIGHT", -inset, -(y + (icons[1]:GetHeight() or 0) / 2))
            used = (more:GetStringWidth() or 0) + 6
        end
        for i = #icons, 1, -1 do
            At(icons[i], y, used)
            used = used + (icons[i]:GetWidth() or 0) + 4
        end
        widest = math.max(widest, used - 4)
        y = y + (icons[1]:GetHeight() or 0) + 4
    end
    if ringWide > 0 and ring.ClearAllPoints then
        At(ring, top, widest + TOAST_LEAD)
        y = math.max(y, top + (ring:GetHeight() or 0))
    end
    y = y + 8

    -- The buttons, in Polestar's order: as many to a row as fit, "Later" starting a row of its own when they
    -- don't all fit in one (as Polestar does it), each row ending at the edge.
    local lead = (Showing(card.Act) and card.Act) or (Showing(card.Open) and card.Open)
        or (Showing(card.ShowMe) and card.ShowMe) or nil
    local buttons = { lead }
    for _, key in ipairs({ "More", "Later", "Off" }) do
        if Showing(card[key]) and card[key].ClearAllPoints then buttons[#buttons + 1] = card[key] end
    end
    local function Gap(before) return before == lead and 8 or 4 end
    local total = 0
    for i, button in ipairs(buttons) do
        total = total + (button:GetWidth() or 0) + (i > 1 and Gap(buttons[i - 1]) or 0)
    end
    local rows, row, used = {}, nil, 0
    for _, button in ipairs(buttons) do
        local wide = button:GetWidth() or 0
        local gap = row and Gap(row[#row]) or 0
        if not row or used + gap + wide > room or (button == card.Later and total > room) then
            row = {}
            rows[#rows + 1] = row
            used, gap = 0, 0
        end
        row[#row + 1] = button
        used = used + gap + wide
    end
    for _, line in ipairs(rows) do
        -- (a button without a box ends with its words at the edge, not with the room round them)
        local last, over = line[#line], 0
        local label = last ~= lead and last.Label
        if type(label) == "table" and label.GetStringWidth then
            over = math.min(inset, math.max(0, ((last:GetWidth() or 0) - (label:GetStringWidth() or 0)) / 2))
        end
        local at, high = -over, 0
        for i = #line, 1, -1 do
            At(line[i], y, at)
            at = at + (line[i]:GetWidth() or 0) + (i > 1 and Gap(line[i - 1]) or 0)
            high = math.max(high, line[i]:GetHeight() or 0)
        end
        y = y + high + 4
    end
    y = y + TOAST_PAD - (#rows > 0 and 4 or 8)
    if card.SetHeight and math.abs((card:GetHeight() or 0) - y) > 0.5 then card:SetHeight(y) end
end

-- A notice over the goals (an offer, a reminder): no ground under it, its text right-aligned to the edge, its
-- glyph just before the text and its close button before that, and its links ("Skip it", "Do it") under the
-- text's right end, a link's arrow before its words. Polestar places the links under the text's left end on
-- every pass, so they are moved along from where it has just put them.
local function Notice(parts, edge)
    local banner = type(parts) == "table" and parts.banner
    local text = type(banner) == "table" and banner.Text
    if not (text and text.SetJustifyH and Showing(banner)) then return end
    local own = Own(banner)
    own.notice = true
    for _, key in ipairs({ "Fill", "Rule" }) do
        if type(banner[key]) == "table" and banner[key].SetAlpha then banner[key]:SetAlpha(0) end
    end
    local to = edge
    text:SetJustifyH("RIGHT")
    ToEdge(text, to, own)
    -- Its first line as the section's heading (a text of ours, in the place of that line), the rest under it.
    -- Polestar writes the whole text again when it lays the notice out; between those the rest stands.
    local home = own.home and own.home[1]
    local said = text:GetText()
    local first, rest
    if type(said) == "string" then first, rest = said:match("^([^\n]+)\n(.+)$") end
    local head = own.head
    if home and first then
        if not head then
            head = banner:CreateFontString(nil, "ARTWORK")
            head:SetJustifyH("RIGHT")
            head:SetWordWrap(false)
            own.head = head
        end
        Headed(head, banner, false, true)
        head:SetText(first)
        text:SetText(rest)
        own.rest = rest
    elseif head and said ~= own.rest then
        head:Hide()
        if bars[head] and bars[head].bar then bars[head].bar:Hide() end
        own.rest = nil
    end
    local headed = head and own.rest ~= nil
    if home and headed then
        local x = Offsets(text, "TOPLEFT")
        local right = banner:GetRight()
        head:ClearAllPoints()
        head:SetPoint("TOPRIGHT", banner, "TOPRIGHT", to and right and (to - right) or -EDGE, (home[5] or 0) + 2)
        head:Show()
        Headed(head, banner, false, true)
        text:SetPoint("TOPLEFT", banner, "TOPLEFT", x or home[4] or 0,
            (home[5] or 0) - math.ceil(head:GetStringHeight() or 0) - 4)
    elseif home then
        local x = Offsets(text, "TOPLEFT")
        text:SetPoint("TOPLEFT", banner, "TOPLEFT", x or home[4] or 0, home[5] or 0)
    end
    local glyph = banner.Icon
    if type(glyph) == "table" and glyph.GetNumPoints then
        local x, y = Offsets(glyph, "TOPLEFT")
        local at = y and Before(banner, to, Wide(headed and head or text), glyph, 8)
        if at then
            own.glyph = own.glyph or x
            glyph:SetPoint("TOPLEFT", banner, "TOPLEFT", at, y)
        end
    end
    -- (Polestar anchors the close button once, at the top right)
    local close = banner.Close
    if Showing(close) and close.ClearAllPoints and close:GetNumPoints() > 0 then
        own.close = own.close or Points(close)
        local lead = Showing(glyph) and (glyph:GetWidth() or 0) + 8 or 0
        local at = Before(banner, to, Wide(headed and head or text) + lead, close, 2)
        if at then
            close:ClearAllPoints()
            close:SetPoint("TOPLEFT", banner, "TOPLEFT", at, own.close[1][5] or -3)
        end
    end
    -- (and a link's words at its left, the arrow after them: the words to its right end, the arrow before)
    for _, key in ipairs({ "Jump", "Later" }) do
        local link = banner[key]
        local label = type(link) == "table" and link.Label
        if type(label) == "table" and label.ClearAllPoints and not changed[link] then
            Own(link).link = true
            label:ClearAllPoints()
            label:SetPoint("RIGHT", link, "RIGHT", 0, 0)
            local arrow = link.Arrow
            if type(arrow) == "table" and arrow.ClearAllPoints then
                arrow:ClearAllPoints()
                arrow:SetPoint("RIGHT", label, "LEFT", -3, 0)
            end
        end
    end
    local links, ends = {}, 0
    for _, key in ipairs({ "Jump", "Later" }) do
        local link = banner[key]
        if Showing(link) and link.GetPoint then
            local point, under, onto, x, y = link:GetPoint(1)
            if point == "TOPLEFT" and under == text and onto == "BOTTOMLEFT" then
                links[#links + 1] = { link = link, x = x or 0, y = y or 0 }
                ends = math.max(ends, (x or 0) + (link:GetWidth() or 0))
            end
        end
    end
    own.moved = own.moved or {}
    local by = (text:GetWidth() or 0) - ends
    for _, at in ipairs(links) do
        -- (not twice: only from where Polestar put it)
        if own.moved[at.link] ~= at.x and by > 0.5 then
            at.link:SetPoint("TOPLEFT", text, "BOTTOMLEFT", at.x + by, at.y)
            own.moved[at.link] = at.x + by
        end
    end
end

local GuardedRow, GuardedPerson = Guarded("a goal row", Row), Guarded("who to see", Person)
local GuardedHeading, GuardedRows = Guarded("the heading", Heading), Guarded("the rows' places", Rows)
local GuardedTip, GuardedExtras = Guarded("the tip", Tip), Guarded("the lines round the goals", Extras)
local GuardedControls, GuardedNotice = Guarded("the controls", Controls), Guarded("a notice", Notice)
local GuardedHere = Guarded("While you're here", Here)
local GuardedJourney = Guarded("the journey", function(parts, edge)
    dressing = true
    local ok, result = pcall(Journey, parts, edge)
    dressing = false
    if not ok then
        Note(via .. ": ERROR " .. tostring(result))
        error(result, 0)
    end
    Note(via .. ": " .. (result or "dressed"))
end)
local GuardedAlong = Guarded("Along the way", Along)
local GuardedOther, GuardedClass = Guarded("the other guide's card", OtherTab), Guarded("the class card", ClassCard)
local GuardedToast = Guarded("the pop-up card", Toast)

-- The quest the guide is on, for the quest tracker (which gives it the focus while the guide stands in for
-- it, so the game's waypoint in the world follows the guide): the quest of the goal the guide marks as the
-- current one, else of the first goal still open. Polestar keeps a row's goal and state on the row.
local GuardedQuest = Guarded("the guide's quest", function(parts)
    if not ns.GuideQuest then return end
    local first
    for _, row in ipairs(type(parts) == "table" and parts.rows or {}) do
        local goal, state = row.psGoal, row.psRowInfo
        if Showing(row) and type(goal) == "table" and type(goal.quest) == "number" and type(state) == "table"
            and not state.done and not state.skipped then
            if state.current then
                first = goal.quest
                break
            end
            first = first or goal.quest
        end
    end
    if first then ns.GuideQuest(first) end
end)

-- Polestar's own table for the pop-up card, when it is as this was written for (only for placing the card
-- again on leaving: Polestar has no call for that in its Skin API).
local function Toasts()
    local theme, polestar = Theme()
    local toasts = theme and type(polestar.UI) == "table" and polestar.UI.ClassToast
    if type(toasts) == "table" and type(toasts.Place) == "function" then return toasts end
end

-- The live window's parts, its edge and the window, while the layout dresses that window.
local function Live()
    local theme = Theme()
    local live = theme and type(theme.GuideParts) == "function" and theme.GuideParts()
    local window = type(live) == "table" and live.window
    local own = type(window) == "table" and changed[window]
    if own then return live, own.edge, window end
end

-- What Polestar lays out between two layouts of the window, where it says so itself (see the top): the hooks
-- guideJourney(journey), guideHere(here, width) and cardLayout(frame, kind, width). A copy of the window (the
-- settings show one) is dressed in its own layout pass.
local function JourneyWritten()
    local live, edge = Live()
    via = "guideJourney"
    if not live then Note("guideJourney: no live window") end
    if live then GuardedJourney(live, edge) end
end
-- The Journey looked at once a second while the live window shows: "To ..." or a row found left-aligned again
-- (or away from the edge) is dressed again. Now and then Polestar lays it out by a way neither guideJourney nor
-- guideLayout follows (the way isn't known: seen in game, the heading still dressed, the rest as Polestar has it).
local function Away(region, edge)
    local right = Showing(region) and region.GetRight and region:GetRight()
    return right and math.abs(edge - right) >= 0.5 or false
end
local function Astray(text, edge)
    return Showing(text) and text.GetJustifyH and (text:GetJustifyH() ~= "RIGHT" or Away(text, edge)) or false
end
local GuardedJourneyWatch = Guarded("the journey's watch", function()
    local live, edge, window = Live()
    if not (live and edge and Showing(window)) or (window.IsVisible and not window:IsVisible()) then return end
    local frame, _, rows, dest = JourneyPieces(live)
    if not (rows and Showing(frame)) then return end
    local astray = Astray(dest, edge)
    for _, row in ipairs(rows) do
        if astray then break end
        if Showing(row) and type(row.Text) == "table" then
            local on = row.Text.GetPoint and select(2, row.Text:GetPoint(1))
            astray = not (changed[row] and changed[row].journey) or row.Text.GetJustifyH
                and row.Text:GetJustifyH() ~= "RIGHT" or Away(row.Time, edge) or on ~= row.Time
        end
    end
    if astray then
        Incident(live, edge)
        via = "watch"
        GuardedJourney(live, edge)
    end
end)
local journeyWatch

local function HereLaidOut(here)
    local live, edge = Live()
    if live and live.here == here then GuardedHere(live, edge) end
end
local function CardLaidOut(card, kind)
    if kind ~= "headsup" then return end
    local _, _, window = Live()
    if window then GuardedToast(card, window) end
end

-- The pop-up card again at the live window's pass, for an edge that moved (Polestar says when it laid a card
-- out, above: these are the cards it handed over then).
local function DressToast(parts)
    local _, _, window = Live()
    if not window or type(parts) ~= "table" or parts.window ~= window then return end
    for card in pairs(cards) do
        if changed[card] and changed[card].toast then GuardedToast(card, window) end
    end
end

-- The edge as last found for a window.
local function EdgeOf(parts)
    local own = type(parts) == "table" and type(parts.window) == "table" and changed[parts.window]
    return own and own.edge or nil
end

local HOOKS = {
    guideRow = function(row, goal, info) GuardedRow(row, goal, info) end,
    guidePerson = function(person, width) GuardedPerson(person, width) end,
    guideLayout = function(parts)
        via = "guideLayout"
        local edge = GuardedRows(parts) or EdgeOf(parts)
        GuardedHeading(parts, edge)
        if type(parts) == "table" then GuardedPerson(parts.person, nil, edge) end
        GuardedTip(parts, edge)
        GuardedExtras(parts, edge)
        GuardedNotice(parts, edge)
        GuardedHere(parts, edge)
        GuardedJourney(parts, edge)
        GuardedAlong(parts, edge)
        GuardedControls(parts, edge)
        DressToast(parts)
        GuardedQuest(parts)
        return FOOT -- (room at the bottom of the window, for the controls)
    end,
    guideRender = function(_, parts)
        GuardedHeading(parts, EdgeOf(parts))
        -- (who to see and the line after the goals are written anew for each step)
        if type(parts) == "table" then GuardedPerson(parts.person, nil, EdgeOf(parts)) end
        GuardedTip(parts, EdgeOf(parts))
        GuardedAlong(parts, EdgeOf(parts))
        GuardedControls(parts, EdgeOf(parts))
    end,
    -- (nothing is answered: Polestar stacks the card itself)
    guidePlace = function(name, frame)
        if name == "otherTab" then GuardedOther(frame) elseif name == "classCard" then GuardedClass(frame) end
    end,
    guideTitle = Guarded("the title bar", function(_, title)
        if type(title) ~= "table" then return end
        if title.band and title.band.Hide then title.band:Hide() end
        if title.bar and title.bar.Hide then title.bar:Hide() end
    end),
    guideShows = function(name)
        if name == "progressFoot" then return false end
    end,
}

-- The layout leaves a window: what it changed there, back as Polestar had it (Polestar then draws it again).
local function Back(_, parts)
    if type(parts) ~= "table" then return end
    Note("leave (Back)")
    for _, row in ipairs(parts.rows or {}) do
        local own = changed[row]
        if own and own.row then
            if row.Text and own.x then
                row.Text:ClearAllPoints()
                row.Text:SetPoint("TOPLEFT", row, "TOPLEFT", own.x, own.y)
                row.Text:SetJustifyH("LEFT")
            end
            if own.sub and row.Sub then
                row.Sub:SetJustifyH("LEFT")
                if own.subUnder then
                    row.Sub:ClearAllPoints()
                    row.Sub:SetPoint("TOPLEFT", own.subUnder, "BOTTOMLEFT", 0, own.subDown or 0)
                end
            end
            local grown = own.grown
            if grown and math.abs((row:GetHeight() or 0) - grown.to) < 0.01 then row:SetHeight(grown.from) end
            local pick = row.psGearPick
            if own.pick and type(pick) == "table" then
                -- (the line and the words are anchored anew by Polestar's next pass; the chevron is set back here)
                Justify(pick.Text, "LEFT")
                if type(pick.Chevron) == "table" and pick.Chevron.ClearAllPoints then
                    pick.Chevron:ClearAllPoints()
                    pick.Chevron:SetPoint("LEFT", pick, "LEFT", 0, 0)
                end
            end
            if own.icon and row.Icon then row.Icon:Show() end
            if own.check and row.Check then row.Check:Show() end
            changed[row] = nil
        end
    end
    local person = parts.person
    local own = person and changed[person]
    if own then
        if person.Name and own.x then
            person.Name:ClearAllPoints()
            person.Name:SetPoint("TOPLEFT", person, "TOPLEFT", own.x, own.y)
            person.Name:SetJustifyH("LEFT")
        end
        for _, key in ipairs({ "Where", "Why" }) do
            if person[key] and person[key].SetJustifyH then person[key]:SetJustifyH("LEFT") end
        end
        -- (Polestar anchors the place once, when it makes it, and why it is there on every pass)
        local where = person.Where
        if own.lines and person.Name and type(where) == "table" and where.ClearAllPoints then
            where:ClearAllPoints()
            where:SetPoint("TOPLEFT", person.Name, "BOTTOMLEFT", 0, -3)
        end
        if own.icon and person.Icon then person.Icon:Show() end
        local said = own.mark and person.Name and person.Name.GetText and person.Name:GetText()
        if type(said) == "string" then
            local mark, words = said:match("^(|T[^|]+|t) (.+)$")
            if mark then person.Name:SetText(words .. " " .. mark) end
        end
        changed[person] = nil
    end
    local nav = parts.nav
    own = nav and changed[nav]
    if own then
        nav.psFitTitle = nil
        if own.bar then own.bar:Hide() end
        if own.switch then
            for _, key in ipairs({ "Icon", "Badge", "Chevron" }) do
                local piece = own.switch[key]
                if type(piece) == "table" and piece.SetAlpha then
                    piece:SetAlpha(1)
                    local size = own.sizes and own.sizes[key]
                    if size and piece.SetSize then piece:SetSize(size, size) end
                end
            end
        end
        -- (back where Polestar had them; Polestar chains its buttons and Skip to the menu again when it next draws)
        local homes = own.homes or {}
        for _, key in ipairs({ "Steps", "Menu", "Title" }) do
            local piece = nav[key]
            if type(piece) == "table" and homes[piece] then Restore(piece, homes[piece]) end
        end
        if nav.Title then nav.Title:SetJustifyH("LEFT") end
        changed[nav] = nil
    end
    for _, key in ipairs({ "tip", "after" }) do
        local part = parts[key]
        if part and changed[part] then
            if part.Text and part.Text.SetJustifyH then
                part.Text:SetJustifyH("LEFT")
                Home(part.Text, changed[part])
            end
            local toggle, x = part.Toggle, changed[part].toggle
            if x and type(toggle) == "table" then
                local _, y = Offsets(toggle, "TOPLEFT")
                toggle:SetPoint("TOPLEFT", part, "TOPLEFT", x, y or 0)
            end
            changed[part] = nil
        end
    end
    if type(parts.window) == "table" then
        local mine = changed[parts.window]
        if mine and mine.clamp and parts.window.SetClampRectInsets then parts.window:SetClampRectInsets(0, 0, 0, 0) end
        changed[parts.window] = nil
    end
    -- (the cards and the rows of "While you're here": Polestar anchors them anew when it next draws)
    for _, at in pairs(bars) do
        at.on = false
        if at.bar then at.bar:Hide() end
        at.holder:Hide()
    end
    local toasts = Toasts()
    for card in pairs(cards) do
        card.psPlain = nil
        for _, key in ipairs({ "Wash", "Stripe", "Glow" }) do Fade(card[key], 1) end
        for _, key in ipairs({ "Head", "Title", "Learn", "Trip", "Only", "Giver", "Route" }) do
            Justify(card[key], "LEFT")
        end
        if type(card.Accept) == "table" then Justify(card.Accept.Text, "LEFT") end
        -- (the pop-up card: its close button back, and Polestar lays it out its own way again; the window is
        -- no longer ours by now, so the hook cardLayout leaves that alone)
        local mine = changed[card]
        if mine and mine.toast then
            if mine.close and type(card.Close) == "table" and card.Close.Show then card.Close:Show() end
            changed[card] = nil
            if toasts and toasts.frame == card and Showing(card) then pcall(toasts.Place, false) end
        end
        cards[card] = nil
    end
    local here = parts.here
    if here and changed[here] and type(here.Rows) == "table" then
        for _, row in ipairs(here.Rows) do
            Justify(row.Text, "LEFT")
            Justify(row.Sub, "LEFT")
            local mine = changed[row]
            if mine then
                if mine.glyph and type(row.Icon) == "table" and row.Icon.Show then row.Icon:Show() end
                if mine.away and type(row.Dist) == "table" and row.Dist.Show then row.Dist:Show() end
                if mine.close and type(row.Close) == "table" and row.Close.Show then row.Close:Show() end
                if mine.subBase and type(row.Sub) == "table" and row.Sub.SetText then row.Sub:SetText(mine.subBase) end
            end
            changed[row] = nil
        end
    end
    local banner = parts.banner
    own = banner and changed[banner]
    if own then
        for _, key in ipairs({ "Fill", "Rule" }) do
            if type(banner[key]) == "table" and banner[key].SetAlpha then banner[key]:SetAlpha(1) end
        end
        if banner.Text then
            banner.Text:SetJustifyH("LEFT")
            Home(banner.Text, own)
        end
        if own.head then own.head:Hide() end
        if own.close and type(banner.Close) == "table" then Restore(banner.Close, own.close) end
        for _, key in ipairs({ "Jump", "Later" }) do
            local link = banner[key]
            if type(link) == "table" and changed[link] and changed[link].link then
                link.Label:ClearAllPoints()
                link.Label:SetPoint("LEFT", link, "LEFT", 0, 0)
                if type(link.Arrow) == "table" and link.Arrow.ClearAllPoints then
                    link.Arrow:ClearAllPoints()
                    link.Arrow:SetPoint("LEFT", link.Label, "RIGHT", 3, 0)
                end
                changed[link] = nil
            end
        end
        if own.glyph and type(banner.Icon) == "table" then
            local _, y = Offsets(banner.Icon, "TOPLEFT")
            banner.Icon:SetPoint("TOPLEFT", banner, "TOPLEFT", own.glyph, y or 0)
        end
        changed[banner] = nil
    end
    local list = type(parts.goals) == "table" and parts.goals.Child
    if type(list) == "table" and list.GetChildren then
        for _, line in ipairs({ list:GetChildren() }) do
            local mine = changed[line]
            if mine and mine.tick and line.Icon and line.Text then
                line.Text:SetJustifyH("LEFT")
                line.Icon:ClearAllPoints()
                line.Icon:SetPoint(mine.tick[1], mine.tick[2], mine.tick[3], mine.tick[4] or 0, mine.tick[5] or 0)
                changed[line] = nil
            end
        end
    end
    if here and changed[here] then
        for _, key in ipairs({ "Panel", "Edge" }) do
            if type(here[key]) == "table" and here[key].SetAlpha then here[key]:SetAlpha(1) end
        end
        changed[here] = nil
    end
    local journey, head, legs, dest, more = JourneyPieces(parts)
    own = type(journey) == "table" and changed[journey]
    if own and own.journey then
        if type(head) == "table" then
            if own.label and head.Label then Restore(head.Label, own.label) end
            if head.Close then Home(head.Close, own.closeAt) end
            -- (the arrow: where Polestar had it by the heading's end; beside the x it was never moved)
            if head.Icon and not Showing(head.Close) then Home(head.Icon, own.arrowAt) end
        end
        Justify(dest, "LEFT")
        Justify(more, "LEFT")
        for _, row in ipairs(legs) do
            local kept = changed[row] and changed[row].journey
            if kept then
                -- (in the order they hang on each other: the glyph on the row, the text on the glyph)
                Restore(row.Icon, kept.glyph)
                Restore(row.Text, kept.text)
                Restore(row.Num, kept.number)
                Restore(row.Sub, kept.sub)
                Home(row.Time, kept.time)
                Justify(row.Text, "LEFT")
                Justify(row.Sub, "LEFT")
                Fade(row.Bar, 1)
                changed[row] = nil
            end
        end
        changed[journey] = nil
    end
    local along = parts.along
    own = type(along) == "table" and changed[along]
    if own and own.along then
        Fade(along.Rule, 1)
        if own.label and along.Label then
            Restore(along.Label, own.label)
            Justify(along.Label, "LEFT")
        end
        for _, row in ipairs(along.GetChildren and { along:GetChildren() } or {}) do
            local mine = changed[row]
            if mine and mine.along then
                Justify(row.Text, "LEFT")
                if type(row.Icon) == "table" and row.Icon.Show then row.Icon:Show() end
                changed[row] = nil
            end
        end
        changed[along] = nil
    end
    local body = parts.body
    own = body and changed[body]
    if own then
        local pace = own.pace
        if pace and own.paceText then
            pace.Text:SetJustifyH("LEFT")
            pace.Rest:SetJustifyH("LEFT")
            Restore(pace.Text, own.paceText)
            Restore(pace.Rest, own.paceRest)
            if own.paceGlyph then
                local _, y = Offsets(pace.Icon, "LEFT")
                pace.Icon:SetPoint("LEFT", pace, "LEFT", own.paceGlyph, y or 0)
            end
        end
        changed[body] = nil
    end
end
local Leave = Guarded("leaving", Back)

-- Polestar's pop-up card under the window while the layout is in use (see the top); what the setting was
-- is kept in our saved settings.
local CARD = "toasts.headsup.place"
local function CardBelow()
    local _, polestar = Theme()
    if not (polestar and type(polestar.Get) == "function" and type(polestar.Set) == "function") then return end
    local place = polestar.Get(CARD)
    if place == "below" or place == "free" then return end
    if M.db then M.db.card = place or "above" end
    polestar.Set(CARD, "below")
end

local function CardBack()
    local _, polestar = Theme()
    if not (polestar and type(polestar.Set) == "function" and M.db and M.db.card) then return end
    polestar.Set(CARD, M.db.card)
    M.db.card = nil
end

---------------------------------------------------------------------------
-- Registering
---------------------------------------------------------------------------
local function Register()
    local theme = Theme()
    if not theme then return false end
    if not registered and not refusal then
        local line = Size(12, "ObjectiveTrackerLineFont", "ObjectiveFont", "GameFontHighlightSmall")
        local head = Size(14, "ObjectiveTrackerHeaderFont", "GameFontNormalMed2", "GameFontNormal")
        local ok, message = theme.RegisterSkin(ID, {
            api = API,
            name = "KuroKit",
            addon = "KuroKit",
            desc = "The quest tracker's look: no frame, the game's font, tracker gold and white.",
            base = "halo",
            tokens = TOKENS,
            font = "game",
            fontSizes = { goal = line, body = line, label = line, note = line - 1, small = line - 1,
                caption = line - 1, number = line, name = head, title = head, heading = head, display = head + 2 },
            textShadow = { 1, -1, 1 },
            shadow = false,
        })
        registered, refusal = ok and true or false, not ok and tostring(message) or nil
    end
    if not laidOut and not layoutRefusal and type(theme.RegisterLayout) == "function" then
        -- (the hooks that came later, each where this Polestar has it: see the top)
        if Offers("guideParts.journey") then
            HOOKS.guideJourney, HOOKS.guideHere = JourneyWritten, HereLaidOut
            if not journeyWatch and C_Timer and C_Timer.NewTicker then
                journeyWatch = C_Timer.NewTicker(1, GuardedJourneyWatch)
            end
        end
        if Offers("surfaces.cardLayout") then HOOKS.cardLayout = CardLaidOut end
        local ok, message = theme.RegisterLayout(ID, {
            api = API,
            name = "KuroKit",
            addon = "KuroKit",
            desc = "The guide as a quest tracker: right-aligned, its title as a zone heading, goals as plain lines.",
            hooks = HOOKS,
            onApply = Guarded("the pop-up card's place", CardBelow),
            onLeave = Leave,
            -- (under the player's own settings: no dividers, no bar marking the row the arrow points at, no
            -- border round the window, and no strip of tabs: the title is their menu)
            defaults = { ["guideWindow.rules"] = false, ["guideWindow.targetBar"] = false,
                ["guideWindow.border"] = false, ["guideWindow.tabStyle"] = "switcher",
                -- (rows closer together, as the tracker's lines: Polestar still keeps a row at least as
                -- tall as its look says; and the gaps round the name of who to see as the tracker's round a
                -- quest's title)
                ["guideWindow.rowSpacing"] = -3, ["guideWindow.stepSpace"] = 9, ["guideWindow.titleSpace"] = 2 },
            preset = { label = "KuroKit", help = "The guide window as a quest tracker, for the KuroKit skin.",
                set = { ["ui.skin"] = ID } },
        })
        laidOut, layoutRefusal = ok and true or false, not ok and tostring(message) or nil
    end
    return registered
end

-- KuroKit loads before Polestar: both register once Polestar has loaded, which is before Polestar reads its
-- saved choices at login.
if not Register() then
    ns:On("ADDON_LOADED", function(_, name)
        if name == "Polestar" then Register() end
    end)
end

-- Polestar's guide for the quest button on the minimap: whether it is shown (nil: Polestar or this module
-- isn't there), and shown or hidden through Polestar's own setting for it.
function ns.GuideShown()
    local theme, polestar = Theme()
    if not (theme and type(polestar.Get) == "function" and ns:IsModuleEnabled("PolestarSkin")) then return nil end
    return polestar.Get("ui.shown") ~= false
end

function ns.SetGuideShown(shown)
    local theme, polestar = Theme()
    if theme and type(polestar.Set) == "function" then polestar.Set("ui.shown", shown and true or false) end
end

-- The guide's window to the quest tracker's place: its text ending where the tracker's does, from the same
-- top. Polestar keeps a window's place as its top left corner in the window's own units. False while the
-- window or the tracker isn't there yet, or the window grows upwards (its place is its bottom then).
local function Place()
    local theme, polestar = Theme()
    local parts = theme and theme.GuideParts and theme.GuideParts()
    local window = type(parts) == "table" and parts.window
    local right, top
    if ns.TrackerCorner then right, top = ns.TrackerCorner() end
    if not (type(window) == "table" and right and top and type(polestar.Set) == "function") then return false end
    if polestar.Get("ui.growUp") then return false end
    local scale, width, edge = window:GetEffectiveScale(), window:GetWidth(), window:GetRight()
    if not (scale and scale > 0 and width and width > 0) then return false end
    local own = changed[window]
    local inset = own and own.edge and edge and (edge - own.edge) or EDGE
    polestar.Set("ui.pos", { right / scale + inset - width, top / scale })
    return true
end

-- Placed once, a little after the first pick (the window and the tracker have to be drawn): then the tracker
-- steps aside for the guide, which is in its place now.
local function PlaceSoon(tries)
    C_Timer.After(2, function()
        if M.db.placed == PLACED then return end
        if ns.safecall(Place) then
            M.db.placed = PLACED
            if ns.GuideShown() and ns.SetTrackerHidden then ns.SetTrackerHidden(true) end
        elseif (tries or 0) < 5 then
            PlaceSoon((tries or 0) + 1)
        end
    end)
end

-- The skin and the layout picked in Polestar's settings; what was picked before is kept to go back to (the
-- first time only). False, and why, when Polestar or the skin isn't there to pick.
local function Pick()
    local theme, polestar = Theme()
    if not theme then return false, "Polestar isn't loaded, or is older than its Skin API " .. API end
    Register()
    if not registered then return false, "Polestar refused the skin: " .. tostring(refusal) end
    if type(polestar.Set) ~= "function" or type(polestar.Get) ~= "function" then
        return false, "pick KuroKit in Polestar's settings (Theme, and the guide window's presets)"
    end
    if not M.db.before then
        local skin, layout = polestar.Get("ui.skin"), polestar.Get("ui.layout")
        M.db.before = { skin = skin ~= ID and skin or nil, layout = layout ~= ID and layout or nil }
    end
    polestar.Set("ui.skin", ID)
    if laidOut and theme.SetLayout then
        local ok, why = theme.SetLayout(ID)
        if not ok then ns:Print("Polestar Skin: Polestar didn't take the layout: " .. tostring(why)) end
    elseif layoutRefusal then
        ns:Print("Polestar Skin: Polestar refused the layout: " .. layoutRefusal)
    end
    if laidOut then CardBelow() end
    M.db.picked = true
    if M.db.placed ~= PLACED then PlaceSoon() end
    return true
end

-- The first time this module is on with Polestar there: picked without being asked, once.
function M:OnEnable()
    -- (a newer placing of the window, for one placed before it: while the guide still stands there by us)
    if M.db.picked and M.db.placed and M.db.placed ~= PLACED and Theme() and M.db.before then PlaceSoon() end
    if M.db.picked or not Theme() then return end
    if Pick() then
        ns:Print("Polestar Skin: Polestar's guide window now wears the quest tracker's look and stands in its "
            .. "place; the quest button on the minimap goes round the tracker, the guide and neither "
            .. "(/kk polestarskin off goes back to how it was)")
    end
end

-- /kk polestarskin parts: how the lines under the step's person and the line after the goals stand now (shown,
-- alignment, width of the box and of the words, anchors), and the edge the layout goes by: to see why one isn't
-- at the edge.
local function Report()
    local theme = Theme()
    local parts = theme and theme.GuideParts and theme.GuideParts()
    if type(parts) ~= "table" then return ns:Print("Polestar Skin: no guide window to look at") end
    local function Say(label, region)
        if type(region) ~= "table" or not region.GetNumPoints then return ns:Print("  " .. label .. ": none") end
        local points = {}
        for i = 1, region:GetNumPoints() do
            local point, onto, at, x, y = region:GetPoint(i)
            local name = type(onto) == "table" and onto.GetName and onto:GetName()
            points[#points + 1] = ("%s>%s %s %.0f,%.0f"):format(point, at or "?", name or (onto and "frame" or "-"),
                x or 0, y or 0)
        end
        ns:Print(("  %s: %s, %s, box %.0f words %.0f, right %.0f, %s"):format(label,
            region:IsShown() and "shown" or "hidden", region.GetJustifyH and region:GetJustifyH() or "-",
            region:GetWidth() or 0, region.GetStringWidth and region:GetStringWidth() or 0, region:GetRight() or 0,
            table.concat(points, "; ")))
    end
    -- (a text's font as drawn: the file's name, its size, flags, the scale it is drawn at, and where its top
    -- falls on the screen's pixels)
    local function Font(label, text)
        if type(text) ~= "table" or not text.GetFont then return ns:Print("  " .. label .. ": none") end
        local file, size, flags = text:GetFont()
        local scale = text.GetEffectiveScale and text:GetEffectiveScale() or 1
        local top = text:GetTop()
        -- (in the screen's own pixels where the game says how large one is)
        local factor = PixelUtil and PixelUtil.GetPixelToUIUnitFactor and PixelUtil.GetPixelToUIUnitFactor()
        if top and factor and factor > 0 then top = top / factor end
        local shadowX, shadowY = 0, 0
        if text.GetShadowOffset then shadowX, shadowY = text:GetShadowOffset() end
        ns:Print(("  %s font: %s %.2f %s, scale %.3f (%.2f px), high %.2f, top at pixel %s, shadow %.1f,%.1f"):format(
            label, tostring(file and file:match("([^\\/]+)$") or file), size or 0,
            flags ~= "" and flags or "plain", scale, (size or 0) * scale,
            text.GetStringHeight and text:GetStringHeight() or 0,
            top and ("%.2f"):format(top * scale) or "?", shadowX or 0, shadowY or 0))
    end
    local person, after = parts.person, parts.after
    ns:Print(("Polestar Skin: edge %.0f, layout dresses the window: %s"):format(EdgeOf(parts) or 0,
        tostring(type(parts.window) == "table" and changed[parts.window] ~= nil)))
    if type(person) == "table" then
        Say("name", person.Name)
        Say("place", person.Where)
        Say("why", person.Why)
    end
    if type(person) == "table" then
        Font("name", person.Name)
        Font("place", person.Where)
    end
    -- (the first goal with a reward pick, else the first goal)
    local goal
    for _, row in ipairs(type(parts.rows) == "table" and parts.rows or {}) do
        if type(row) == "table" and row.IsShown and row:IsShown() then
            goal = goal or row
            if Showing(row.psGearPick) then
                goal = row
                break
            end
        end
    end
    if goal then
        Font("goal", goal.Text)
        if Showing(goal.psGearPick) then Font("reward pick", goal.psGearPick.Text) end
        if Showing(goal.Sub) then Font("line under", goal.Sub) end
    end
    if type(after) == "table" then
        Say("next step", after.Text)
        Say("its count", after.Count)
    end
    if problem then ns:Print("  a part of the layout failed and is left out: " .. problem) end
end

function M:OnSlash(args)
    local theme, polestar = Theme()
    if type(args) == "string" and args:match("^%s*parts%s*$") then return Report() end
    if type(args) == "string" and args:match("^%s*journey%s*$") then
        local log = M.db.journeyLog
        if not (log and log[1]) then return ns:Print("Polestar Skin: the Journey wasn't found astray yet") end
        for n, incident in ipairs(log) do
            ns:Print(("Journey astray #%d at %s (Polestar %s):"):format(n, incident.when, tostring(incident.polestar)))
            for _, line in ipairs(incident.state) do print("  " .. line) end
            print("  what happened before, oldest first:")
            for _, line in ipairs(incident.trail) do print("    " .. line) end
        end
        return
    end
    if type(args) == "string" and args:match("^%s*place%s*$") then
        ns:Print(ns.safecall(Place) and "Polestar Skin: the guide stands in the quest tracker's place"
            or "Polestar Skin: the guide's window or the quest tracker isn't there to go by (or the window "
                .. "grows upwards)")
        return
    end
    if type(args) == "string" and args:match("^%s*off%s*$") then
        if not (theme and type(polestar.Set) == "function") then
            ns:Print("Polestar Skin: Polestar isn't loaded")
            return
        end
        local before = M.db.before
        polestar.Set("ui.skin", before and before.skin or "polestar")
        if theme.SetLayout then theme.SetLayout(before and before.layout or nil) end
        CardBack()
        -- (and not picked unasked again)
        M.db.before, M.db.picked = nil, true
        ns:Print("Polestar Skin: back to the skin and layout picked before")
    else
        local ok, why = Pick()
        if not ok then
            ns:Print("Polestar Skin: " .. tostring(why))
            return
        end
        ns:Print("Polestar Skin: on (/kk polestarskin off goes back)")
    end
    -- What Polestar says it draws with now (a skin or layout whose code failed is set aside for the session).
    local skin = theme.SkinInfo and theme.SkinInfo(ID)
    local layout = theme.LayoutInfo and theme.LayoutInfo(ID)
    ns:Print(("  Polestar draws with skin %s, layout %s%s%s"):format(tostring(theme.SkinId and theme.SkinId()),
        tostring(theme.LayoutId and theme.LayoutId() or "its own"),
        skin and skin.failed and ("; it set the KuroKit skin aside: " .. tostring(skin.failed)) or "",
        layout and layout.failed and ("; it set the KuroKit layout aside: " .. tostring(layout.failed)) or ""))
    if problem then ns:Print("  a part of the layout failed and is left out: " .. problem) end
end
