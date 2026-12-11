-- Map Marks: what stands on the Terrain Map that the land's picture doesn't
-- say. The flight masters (your side's), the ways into the dungeons and
-- raids, and the boats and zeppelins: their docks, with the time to the next
-- one, and the ships themselves, where they are now.
--
-- All of it comes from the game's own tables (Data/MapMarks.lua, made by
-- tools/make_map_marks.py): the taxi nodes, the spot a ghost leaves an
-- instance by, and the paths the transports sail.
--
-- Where a ship is: the game doesn't tell, but a transport sails the same
-- round for ever, so its place follows from the time alone:
--   a place in its round = (the server's time in milliseconds, wrapped at
--   2^32) modulo the round's length
-- with the round's length measured to a few hundredths of a millisecond
-- (the UnrealWorld addon's numbers, see the data file). The server's time
-- comes in whole seconds: the moment it ticks over is watched for, and the
-- time since is counted on from there. Nothing is asked of the server and
-- nothing watched in the world; a ship that the realm restarted out of step
-- would be off until the measured rounds are.
--
-- How: the Terrain Map (Modules/TerrainMap.lua) calls in each frame it is
-- up, with the view; each mark is a small frame over the view, so the
-- canvas's zoom doesn't size it. The icons are the game's own map icons
-- (its swirl for a dungeon's door and a raid's, its winged boot in a side's
-- colour for a flight master, its ferry for a dock); the ships' are from
-- its shipyard. A mark shows from the zoom at which there
-- is room for its kind (ships and docks always, doors from a continent's
-- view, flight masters a little closer). Marks only take the pointer's
-- hovering, for their tooltip: clicks and drags go through to the map. A
-- door takes a click too: its dungeon's card (Modules/DungeonCard.lua).
--
-- Polestar draws flight masters, dungeon doors and docks on the map too
-- (three settings of its own, off unless picked): while this module is on
-- those are switched off through Polestar's own settings, and what was on
-- is put back when it is off.
-- The client's new dungeons have no place in the game's tables: theirs is a
-- spot on a zone's map each (the data file says from where), which the game
-- turns into a place in the world when the marks are first made.
-- Not here: spirit healers (not in the client's tables at all) and arrows
-- where a zone ends (this map doesn't end at a zone).
-- Cost: nothing while the map is closed. Open: the ships each frame (a
-- dozen), the rest when the view moved.
local _, ns = ...

local M = ns:NewModule("MapMarks", {
    title = "Map Marks",
    group = "Map & Travel",
    desc = "On the Terrain Map: your flight masters, the ways into dungeons and raids, and the boats and zeppelins "
        .. "with their docks, where each ship is now and when the next one comes in. Turns Polestar's own flight "
        .. "master, dungeon and dock markers off while it is on.",
    defaults = {},
})

local WRAP = 4294967.296 -- 2^32 milliseconds, in seconds: the clock the transports' rounds are counted on
-- The game's own map icons (named pictures on its sheet of them): a flight point by whose it is, the door of
-- a dungeon and of a raid, and its ferry for a dock.
local FLIGHT = { A = "TaxiNode_Alliance", H = "TaxiNode_Horde", N = "TaxiNode_Neutral" }
local DUNGEON, RAID, DOCK = "Dungeon", "Raid", "FlightMasterFerry"
local SHIP = { ship = "Ships_GalleonA-Map", zeppelin = "Ships_GalleonH-Map" }
local WORD = { ship = "Boat", zeppelin = "Zeppelin" }
-- A kind of mark: its size, and from which zoom (px a yard) it comes up, and is all there.
local KINDS = {
    flight = { size = 18, from = 0.055, full = 0.075 },
    door = { size = 24, from = 0.028, full = 0.04 },
    dock = { size = 16, from = 0, full = 0 },
    ship = { size = 26, from = 0, full = 0 },
}
local TIMER_FROM = 0.09 -- the zoom from which a dock's time is written beside it
local JUMP = 45         -- yards a second no ship sails: two points of a round further apart are a jump
local TIMER_EVERY = 0.5 -- seconds between two looks at the docks' times
local POLESTAR = { "maps.dungeonPins", "maps.taxiPins", "maps.dockPins" }

local marks = {}        -- every mark: { kind, cont, x, y, name, ... }
local ships = {}        -- a route's ship: a mark that moves
local built = false
local side              -- "A" or "H": whose flight masters show
local seen = { stamp = -1 }
local offset            -- the server's time less GetTime(), once a tick was seen
local lastSecond
local timerDue = 0
local hovered

---------------------------------------------------------------------------
-- The clock
---------------------------------------------------------------------------
-- The server's time with its fraction: whole seconds are all the game gives,
-- so the fraction counts from the moment a second was seen to tick over
-- (till then: half a second in).
local function Now()
    local second = GetServerTime()
    if lastSecond and second ~= lastSecond then offset = second - GetTime() end
    lastSecond = second
    return offset and (GetTime() + offset) or (second + 0.5)
end

-- How far into its round a route's ship is, in seconds.
local function RoundTime(route, now)
    local since = now % WRAP
    local t = since % route.period
    if route.phase ~= 0 or route.drift ~= 0 then
        t = (t + route.phase + route.drift * math.floor(since / route.period)) % route.period
    end
    return t
end

-- Where the ship is at a time of its round: its continent and place (no sliding between two points that a
-- jump lies between).
local function Place(route, t)
    local count = #route.x
    local at = t / route.step
    local i = math.floor(at) % count + 1
    local j = i % count + 1
    local dx, dy = route.x[j] - route.x[i], route.y[j] - route.y[i]
    -- (a jump: to another continent, or far off on the same one)
    local reach = route.step * JUMP
    if route.cont[i] ~= route.cont[j] or dx * dx + dy * dy > reach * reach then
        return route.cont[i], route.x[i], route.y[i]
    end
    local f = at - math.floor(at)
    return route.cont[i], route.x[i] + dx * f, route.y[i] + dy * f
end

-- A stop as the ship stands to it at a time of its round: whether it lies there, and for how long still;
-- else how long until it comes in.
local function AtStop(route, stop, t)
    local wait = (stop[5] - stop[4]) % route.period
    local since = (t - stop[4]) % route.period
    if since < wait then return true, wait - since end
    return false, (stop[4] - t) % route.period
end

local function Clock(seconds)
    seconds = math.max(0, math.floor(seconds + 0.5))
    return ("%d:%02d"):format(math.floor(seconds / 60), seconds % 60)
end

-- "Boat to Booty Bay": where a route goes on to from one of its stops.
local function Onward(route, from)
    local names = {}
    for step = 1, #route.stops - 1 do
        names[#names + 1] = route.stops[(from + step - 1) % #route.stops + 1][6]
    end
    return ("%s to %s"):format(WORD[route.kind] or "Boat", table.concat(names, " and "))
end

---------------------------------------------------------------------------
-- The marks
---------------------------------------------------------------------------
local function Tooltip(mark)
    GameTooltip:SetOwner(mark.frame, "ANCHOR_RIGHT")
    if mark.kind == "flight" then
        GameTooltip:AddLine(mark.name, 1, 1, 1)
        GameTooltip:AddLine("Flight master", 1, 0.82, 0)
    elseif mark.kind == "door" then
        GameTooltip:AddLine(mark.name, 1, 1, 1)
        local kind = mark.raid and "Raid" or "Dungeon"
        if mark.low and mark.low > 0 then
            kind = mark.low == mark.high and ("%s, level %d"):format(kind, mark.low)
                or ("%s, levels %d-%d"):format(kind, mark.low, mark.high)
        end
        GameTooltip:AddLine(kind, 1, 0.82, 0)
        if ns.DungeonCardReady and ns.DungeonCardReady() then
            GameTooltip:AddLine("Click: bosses, loot and tactics", 0.6, 0.6, 0.6)
        end
    else
        local route, t = mark.route, RoundTime(mark.route, Now())
        if mark.kind == "dock" then
            GameTooltip:AddLine(mark.name, 1, 1, 1)
            local here, left = AtStop(route, route.stops[mark.stop], t)
            GameTooltip:AddLine(Onward(route, mark.stop), 1, 0.82, 0)
            if here then
                GameTooltip:AddLine(("Leaves in %s"):format(Clock(left)), 0.25, 0.9, 0.25)
            else
                GameTooltip:AddLine(("Arrives in %s"):format(Clock(left)), 0.8, 0.8, 0.8)
            end
        else
            local names = {}
            for _, stop in ipairs(route.stops) do names[#names + 1] = stop[6] end
            GameTooltip:AddLine(("%s: %s"):format(WORD[route.kind] or "Boat", table.concat(names, " - ")), 1, 1, 1)
            -- (lying at a dock, or the one it comes to next)
            local nextStop, least
            for _, stop in ipairs(route.stops) do
                local here, left = AtStop(route, stop, t)
                if here then
                    nextStop, least = nil, nil
                    GameTooltip:AddLine(("At %s, leaves in %s"):format(stop[6], Clock(left)), 0.25, 0.9, 0.25)
                    break
                elseif not least or left < least then
                    nextStop, least = stop, left
                end
            end
            if nextStop then
                GameTooltip:AddLine(("Arrives at %s in %s"):format(nextStop[6], Clock(least)), 0.8, 0.8, 0.8)
            end
        end
    end
    GameTooltip:Show()
end

local function NewFrame(parent, mark)
    local kind = KINDS[mark.kind]
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetSize(kind.size, kind.size)
    frame:SetFrameLevel(parent:GetFrameLevel() + (mark.kind == "ship" and 3 or 2))
    local icon = frame:CreateTexture(nil, "ARTWORK")
    icon:SetAllPoints(frame)
    if mark.kind == "flight" then
        icon:SetAtlas(FLIGHT[mark.side] or FLIGHT.N)
    elseif mark.kind == "door" then
        icon:SetAtlas(mark.raid and RAID or DUNGEON)
    elseif mark.kind == "dock" then
        icon:SetAtlas(DOCK)
        local timer = frame:CreateFontString(nil, "OVERLAY")
        timer:SetFont(GameFontNormalSmall:GetFont(), 10, "OUTLINE")
        timer:SetPoint("LEFT", frame, "RIGHT", 3, 0)
        timer:Hide()
        frame.timer = timer
    else
        icon:SetAtlas(SHIP[mark.route.kind] or SHIP.ship)
    end
    frame.icon = icon
    -- (hovering only: clicks and drags are the map's)
    frame:EnableMouse(true)
    if frame.SetMouseClickEnabled then frame:SetMouseClickEnabled(false) end
    if frame.SetMouseMotionEnabled then frame:SetMouseMotionEnabled(true) end
    frame:SetScript("OnEnter", function()
        hovered = mark
        ns.safecall(Tooltip, mark)
    end)
    frame:SetScript("OnLeave", function()
        if hovered == mark then hovered = nil end
        GameTooltip:Hide()
    end)
    -- (a door: its dungeon's card, when that is on)
    if mark.kind == "door" and ns.DungeonCardOpen then
        if frame.SetMouseClickEnabled then frame:SetMouseClickEnabled(true) end
        frame:SetScript("OnMouseUp", function(_, button)
            if button == "LeftButton" then ns.safecall(ns.DungeonCardOpen, mark.name) end
        end)
    end
    frame:Hide()
    return frame
end

local function Build()
    built = true
    local data = ns.MapMarks
    for _, at in ipairs(data.flights) do
        marks[#marks + 1] = { kind = "flight", cont = at[1], x = at[2], y = at[3], name = at[4], side = at[5] }
    end
    for _, at in ipairs(data.doors) do
        marks[#marks + 1] = { kind = "door", cont = at[1], x = at[2], y = at[3], name = at[4], raid = at[5],
            low = at[6], high = at[7] }
    end
    -- (the new dungeons: a spot on a zone's map, which the game places in the world)
    for _, at in ipairs(data.newDoors or {}) do
        local ok, cont, spot = pcall(C_Map.GetWorldPosFromMapPos, at[1], CreateVector2D(at[2], at[3]))
        if ok and cont and spot then
            local x, y = spot:GetXY()
            if type(x) == "number" and type(y) == "number" then
                marks[#marks + 1] = { kind = "door", cont = cont, x = x, y = y, name = at[4], raid = false,
                    low = at[5], high = at[6] }
            end
        end
    end
    for _, route in ipairs(data.routes) do
        for number, stop in ipairs(route.stops) do
            marks[#marks + 1] = { kind = "dock", cont = stop[1], x = stop[2], y = stop[3], name = stop[6],
                route = route, stop = number }
        end
        ships[#ships + 1] = { kind = "ship", route = route }
    end
end

local function Hide(mark)
    if mark.frame and mark.shown then
        mark.frame:Hide()
        mark.shown = false
    end
end

-- A mark at its place in the view, as strong as the zoom makes its kind; hidden when it has none.
local function Put(view, mark, cont, x, y)
    local kind = KINDS[mark.kind]
    local alpha = kind.full <= kind.from and 1 or math.min(1, (view.zoom - kind.from) / (kind.full - kind.from))
    local px, py
    if alpha > 0 then px, py = view.At(cont, x, y) end
    if not px or math.abs(px) > view.halfW + kind.size or math.abs(py) > view.halfH + kind.size then
        return Hide(mark)
    end
    local frame = mark.frame
    if not frame then
        frame = NewFrame(view.parent, mark)
        mark.frame = frame
    end
    frame:SetPoint("CENTER", view.parent, "CENTER", px, py)
    frame:SetAlpha(alpha)
    if not mark.shown then
        frame:Show()
        mark.shown = true
    end
end

local function Timers(view, now)
    for _, mark in ipairs(marks) do
        local timer = mark.kind == "dock" and mark.frame and mark.frame.timer
        if timer then
            if mark.shown and view.zoom >= TIMER_FROM then
                local here, left = AtStop(mark.route, mark.route.stops[mark.stop], RoundTime(mark.route, now))
                timer:SetText(Clock(left))
                if here then timer:SetTextColor(0.25, 0.9, 0.25) else timer:SetTextColor(0.85, 0.85, 0.85) end
                timer:Show()
            else
                timer:Hide()
            end
        end
    end
end

-- Each frame the Terrain Map is up (view), or once when it no longer is (nil).
local function Update(view)
    if not view then
        for _, mark in ipairs(marks) do Hide(mark) end
        for _, ship in ipairs(ships) do Hide(ship) end
        seen.stamp = -1
        return
    end
    if not built then Build() end
    side = side or (UnitFactionGroup("player") == "Horde" and "H" or "A")
    if seen.stamp ~= view.stamp or seen.top ~= view.top then
        seen.stamp, seen.top = view.stamp, view.top
        for _, mark in ipairs(marks) do
            if mark.kind == "flight" and mark.side ~= "N" and mark.side ~= side then
                Hide(mark)
            else
                Put(view, mark, mark.cont, mark.x, mark.y)
            end
        end
        timerDue = 0
    end
    local now = Now()
    for _, ship in ipairs(ships) do
        Put(view, ship, Place(ship.route, RoundTime(ship.route, now)))
    end
    local clock = GetTime()
    if clock >= timerDue then
        timerDue = clock + TIMER_EVERY
        Timers(view, now)
        if hovered and hovered.shown and GameTooltip:IsOwned(hovered.frame) then ns.safecall(Tooltip, hovered) end
    end
end

---------------------------------------------------------------------------
-- Polestar's own marks of these kinds
---------------------------------------------------------------------------
local function Polestar()
    local polestar = _G.Polestar
    if type(polestar) == "table" and type(polestar.Get) == "function" and type(polestar.Set) == "function" then
        return polestar
    end
end

-- Off, each that is on, and kept for putting back.
local function PolestarOff()
    local polestar = Polestar()
    if not polestar then return end
    for _, path in ipairs(POLESTAR) do
        local ok, on = pcall(polestar.Get, path)
        if ok and on then
            M.db.polestar = M.db.polestar or {}
            M.db.polestar[path] = true
            pcall(polestar.Set, path, false)
        end
    end
end

local function PolestarBack()
    local polestar, kept = Polestar(), M.db and M.db.polestar
    if not (polestar and kept) then return end
    for path in pairs(kept) do pcall(polestar.Set, path, true) end
    M.db.polestar = nil
end

-- (the module off, or the map it draws on: Polestar's marks back, once everything has loaded)
ns:On("PLAYER_LOGIN", function()
    if not (ns:IsModuleEnabled("MapMarks") and ns:IsModuleEnabled("TerrainMap")) then ns.safecall(PolestarBack) end
end)

function M:OnSlash()
    local data = ns.MapMarks
    if not data then ns:Print("Map Marks: no data") return end
    local up = 0
    for _, mark in ipairs(marks) do up = up + (mark.shown and 1 or 0) end
    ns:Print(("Map Marks: %d flight masters, %d doors, %d routes; %d marks up; the clock %s"):format(
        #data.flights, #data.doors, #data.routes, up, offset and "set to the server's second" or "not yet set"))
    local now = Now()
    for _, route in ipairs(data.routes) do
        local t = RoundTime(route, now)
        local words = {}
        for _, stop in ipairs(route.stops) do
            local here, left = AtStop(route, stop, t)
            words[#words + 1] = ("%s %s %s"):format(stop[6], here and "leaves in" or "in", Clock(left))
        end
        ns:Print(("  %s (%d): %s"):format(WORD[route.kind] or "Boat", route.path, table.concat(words, "; ")))
    end
end

function M:OnEnable()
    if not (ns.MapMarks and ns.WatchTerrainMap and ns:IsModuleEnabled("TerrainMap")) then return end
    ns.WatchTerrainMap(Update)
    ns.safecall(PolestarOff)
end
