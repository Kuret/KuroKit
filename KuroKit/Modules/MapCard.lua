-- Map cards: the panel in the world map's top right corner that the Dungeon
-- Card (Modules/DungeonCard.lua) and Zone Progress (Modules/ZoneProgress.lua)
-- write in. One at a time: opening one closes the other.
--   local card = ns.NewMapCard(owner)   -- once, when the world map is there
--   card.title, card.sub                 -- its heading and the line under it
--   card.content                         -- what scrolls: put things on it
--   card:Fit(height, footer)             -- as tall as the content (and a footer), no taller than the map; shown
--   card.OnClose = fn                    -- after its close button was pressed
-- Closed with the map: it opens again on the plain map (inside a dungeon the
-- Dungeon Card comes back by itself).
-- Over the map's own names and marks (the Terrain Map's names sit on a high
-- frame level of the map's canvas), and below Blizzard's buttons at the
-- map's top right, which it leaves room for.
local _, ns = ...

local WIDTH = 310
local PAD = 10
local MARGIN = 8
local TOP = 34            -- room for Blizzard's buttons at the map's top right
local HEAD = 54           -- the heading and its line
local LEVEL = 8000        -- over the canvas's pins and the Terrain Map's names

local cards = {}

local function Fit(card, height, footer)
    footer = footer or PAD
    local sc = WorldMapFrame.ScrollContainer
    local most = math.max(120, (sc:GetHeight() or 400) - TOP - MARGIN)
    card.content:SetHeight(math.max(1, height))
    card:SetHeight(math.min(most, HEAD + height + footer))
    card.scroll:ClearAllPoints()
    card.scroll:SetPoint("TOPLEFT", card, "TOPLEFT", PAD, -HEAD)
    card.scroll:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -PAD, footer)
    card.scroll:UpdateScrollChildRect()
    card.range = math.max(0, height - (card:GetHeight() - HEAD - footer))
    if card.scroll:GetVerticalScroll() > card.range then card.scroll:SetVerticalScroll(card.range) end
    for owner, other in pairs(cards) do
        if other ~= card and other:IsShown() then
            other:Hide()
            if other.OnClose then ns.safecall(other.OnClose) end
        end
    end
    card:Show()
end

local hooked

-- The map closed: every card with it.
local function CloseAll()
    for _, card in pairs(cards) do
        if card:IsShown() then
            card:Hide()
            if card.OnClose then ns.safecall(card.OnClose) end
        end
    end
end

function ns.NewMapCard(owner)
    if cards[owner] then return cards[owner] end
    if not hooked then
        hooked = true
        WorldMapFrame:HookScript("OnHide", CloseAll)
    end
    local sc = WorldMapFrame.ScrollContainer
    local card = CreateFrame("Frame", nil, WorldMapFrame, "TooltipBackdropTemplate")
    card:SetWidth(WIDTH)
    card:SetPoint("TOPRIGHT", sc, "TOPRIGHT", -MARGIN, -TOP)
    card:SetFrameLevel(LEVEL)
    card:EnableMouse(true)
    card:EnableMouseWheel(true)
    card:Hide()
    -- (darker than a tooltip's own: the map's names under it stay out of the way)
    local shade = card:CreateTexture(nil, "BACKGROUND", nil, -1)
    shade:SetPoint("TOPLEFT", card, "TOPLEFT", 3, -3)
    shade:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -3, 3)
    shade:SetColorTexture(0.03, 0.03, 0.04, 0.9)

    card.title = card:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    card.title:SetPoint("TOPLEFT", card, "TOPLEFT", PAD, -PAD)
    card.title:SetPoint("RIGHT", card, "RIGHT", -30, 0)
    card.title:SetJustifyH("LEFT")
    card.title:SetWordWrap(false)
    card.sub = card:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    card.sub:SetPoint("TOPLEFT", card.title, "BOTTOMLEFT", 0, -4)
    card.sub:SetPoint("RIGHT", card, "RIGHT", -PAD, 0)
    card.sub:SetJustifyH("LEFT")
    card.sub:SetWordWrap(false)

    local close = CreateFrame("Button", nil, card, "UIPanelCloseButton")
    close:SetSize(24, 24)
    close:SetPoint("TOPRIGHT", card, "TOPRIGHT", -3, -3)
    close:SetFrameLevel(LEVEL + 20)
    close:SetScript("OnClick", function()
        card:Hide()
        if card.OnClose then ns.safecall(card.OnClose) end
    end)
    card.close = close

    card.scroll = CreateFrame("ScrollFrame", nil, card)
    card.content = CreateFrame("Frame", nil, card.scroll)
    card.content:SetSize(WIDTH - PAD * 2, 1)
    card.scroll:SetScrollChild(card.content)
    card:SetScript("OnMouseWheel", function(self, delta)
        local to = self.scroll:GetVerticalScroll() - delta * 40
        self.scroll:SetVerticalScroll(math.max(0, math.min(self.range or 0, to)))
    end)
    card.Fit = Fit
    card.width = WIDTH - PAD * 2
    card.pad = PAD
    cards[owner] = card
    return card
end
