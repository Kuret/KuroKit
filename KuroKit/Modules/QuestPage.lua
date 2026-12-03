-- Quest Dialogue's own view of the quest, gossip and book windows: no window
-- at all, two things floating over the world.
--   line     what is said, at the bottom of the screen in large type under
--            the speaker's portrait (in a bronze ring) and name, one passage
--            at a time: a paragraph, or a
--            few sentences of a long one. Tab steps on and Backspace back
--            (their key cap sits beside the diamonds that show where you
--            are), as do the mouse wheel and a click (right click back);
--            with Spoken reading the text aloud the line follows the voice
--            by itself, until you step away from it by hand (step back onto
--            the passage being read and it follows again).
--   column   everything you act on, always there, at the right: the quest's
--            title, level and kind, its objectives, required items with how
--            many you have, the rewards (the game's own reward block, larger:
--            tooltips, picking and the best-price coin work as ever), lists
--            with their key's number, and under it all the way forward and
--            the way out as one kind of prompt: a key cap and a word, which
--            can be clicked too. Nothing has to be read first: Space accepts
--            at once (the narration plays on).
--   books    a book's page is the line's text, its title and page number
--            the column; Space reads on, then turns the page, then closes
--            the book; Backspace goes back the same way. A page with a
--            picture, or one still being deciphered, keeps the game's window.
--   pad      with a controller in hand (the game's gamepad interface on or off):
--            D-pad up and down move over a list's rows or through the reward
--            choices, its first button picks the row you are on (else it is
--            Space), D-pad right and left step the line.
-- While the interface is out (Quest Dialogue's stage) the texts sit on soft
-- shade behind everything, the chat log included; with the interface in view
-- the column gets a dark plate and the line a dark band, and the line moves
-- up over the action bars. The line keeps clear of the chat log.
-- The column places itself: beside the middle of the screen by a share of
-- the screen's height, so it is as near to the scene on an ultrawide screen
-- as on a narrow one, and never off the screen's right; its shade runs on to
-- the screen's right edge. It takes no clicks but on its rows, rewards and
-- prompts.
--
-- How: the game's QuestFrame and GossipFrame stay as they are and keep doing
-- all the work (events, the interaction, their buttons' checks); while this
-- view shows they are at alpha 0 with a click-eating frame over them, and
-- this view shows what they show, read with the same calls. Its prompts and
-- rows press theirs (QuestDialogue.lua: Forward, Press, PickNumber, Leave).
-- The rewards are Blizzard's own QuestInfoRewardsFrame, borrowed into the
-- column after each of Blizzard's layouts (it takes it back by itself at its
-- next one, and sets its texts' colours again then) and scaled up meanwhile,
-- its texts light and its own heading out of sight under ours.
-- With the game's gamepad interface on, its windows' footer is under the view
-- with them, and its cursor is put out of sight (QuestDialogue.lua).
-- Cost: one layout per page shown or changed; nothing per frame.
local _, ns = ...
local D = ns.QuestDialogue
if not D then return end
local M, Secret = D.M, D.Secret

-- The column.
local W = 440
local PAD = 20
local TEXT_W = W - 2 * PAD - 8    -- its text (room for the scroll bar on the right)
local TITLE_SIZE, BODY_SIZE, HEAD_SIZE, PROMPT_SIZE, FACTS_SIZE = 26, 17, 12, 16, 14
local BODY_SPACING = 5            -- px between lines of text
local SECTION_GAP, GROUP_GAP, ROW_GAP = 24, 14, 4 -- before a heading's rule, between kinds of rows, between rows
local HEAD_GAP, LEAD_GAP = 10, 10 -- under a heading's rule, and between the heading and what it heads
local ROW_PAD, ROW_MIN, ROW_ICON = 12, 32, 20
local ROW_TEXT_X = 60             -- a row's text, after its key cap and icon
local CAP_SCALE = 1.15            -- the key caps, beside this larger type
local ITEM_H, ITEM_ICON, ITEM_GAP = 40, 32, 6
local REWARD_SCALE = 1.35         -- the game's reward block in the column (285 wide of its own)
local PROMPT_H, PROMPT_GAP, PROMPT_SPACE = 24, 22, 28
local MEDIA = "Interface\\AddOns\\KuroKit\\Media\\"
local COLUMN_TOP = 0.13           -- where it starts: this share of the screen's height down
local COLUMN_OUT = 0.55           -- ...and this share of that height right of the screen's middle
local COLUMN_MARGIN = 60          -- ...but at least this far from the screen's right
-- The line.
local LINE_SIZE, LINE_SPACING, NAME_SIZE = 18, 6, 12
local LINE_SHARE, LINE_MIN, LINE_MAX = 0.5, 520, 900 -- its width: a share of the screen's, within these
local LINE_Y, LINE_Y_UI = 0.075, 0.27 -- its foot: this share of the screen up; in view, above the bars, at most this
local BARS = { "MainActionBar", "MainMenuBar", "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBar5", "MultiBar6",
    "MultiBar7", "StanceBar", "PetActionBar" }
local BAR_GAP = 20                -- between the action bars under the line and its foot
local NAME_H, NAME_GAP, DOT_ROOM = 14, 8, 22
local FACE, FACE_GAP = 52, 10     -- the speaker's portrait, and the room under it
local BEAT_MAX = 240              -- a passage: about this many characters at most
local DOT, DOT_GAP, MAX_DOTS = 5, 14, 10
local CHAT_GAP = 24               -- between the chat log and the line
-- The shade.
local SCRIM, SCRIM_FADE = 0.5, 240 -- behind the column: how dark, and how wide it fades out
local FLOOR, FLOOR_RISE = 0.7, 70  -- under the line: how dark at the screen's edge, how far above the line it ends
local PLATE, BAND = 0.8, 0.6       -- with the interface in view: behind the column, behind the line
local CREAM = { 0.95, 0.92, 0.84 } -- text
local PALE = { 1, 0.95, 0.84 }     -- the title
local BRONZE = { 0.91, 0.72, 0.4 } -- headings, the speaker's name
local DIM = { 0.62, 0.6, 0.56 }    -- a trivial quest's row
local SHORT = { 1, 0.35, 0.3 }     -- a required item you don't have enough of
local SENTENCE = "[%.!%?][\"')]*%s+"

local root, shade, floor, page, plate, plateLine, scroll, child, blocker
local line, speaker, beat, count, stepCap
local face, ring          -- the speaker's portrait
local faceRoom = 0        -- the room it takes at the line's top
local band, dots = {}, {}
local title, facts, objectives, money
local headers, rows, items = {}, {}, {}
local primary, secondary, third
local focus               -- the list row the controller is on, if any
local bookRaw, bookPlain  -- a book page's text as the game gives it, and as the line shows it
local texts = {}          -- the column's texts a narration may be reading, in order
local beats, entries = {}, {} -- the line's passages, and each as the narration's lookup takes it
local ends = {}
local shownBeat, manual = 0, false -- the passage in view; you stepped to it by hand
local y                   -- the layout's pen, down the column
local shownAs             -- what the view last showed (a new one starts at its first passage)

local view = {}
D.view = view

function view.On()
    return root ~= nil and M.db.page and true or false
end

local function Pixel(frame)
    local px = PixelUtil and PixelUtil.GetNearestPixelSize(1, frame:GetEffectiveScale(), 1) or 1
    return (px and px > 0) and px or 1
end

-- A font string in a game font's face, at our size, shadowed (it sits over the world).
local function NewText(parent, object, size, spacing)
    local text = parent:CreateFontString(nil, "ARTWORK")
    text:SetFontObject(object)
    local file, _, flags = text:GetFont()
    if file then text:SetFont(file, size, flags or "") end
    if spacing then text:SetSpacing(spacing) end
    text:SetShadowColor(0, 0, 0, 1)
    text:SetShadowOffset(1, -1)
    text:SetJustifyH("LEFT")
    text:SetJustifyV("TOP")
    text:SetWidth(TEXT_W)
    text:Hide()
    return text
end

-- Forever's own title prefix (the quest's level), where the title comes without.
local function Titled(id, text)
    local overrides = QuestUtilsOverrides
    if type(text) ~= "string" or Secret(text) or text:find("^%[") or type(id) ~= "number"
        or not (overrides and overrides.GetQuestTitlePrefix) then
        return text
    end
    local level = C_QuestLog.GetQuestDifficultyLevel and C_QuestLog.GetQuestDifficultyLevel(id)
    if type(level) ~= "number" or Secret(level) or level <= 0 then return text end
    local ok, prefix = pcall(overrides.GetQuestTitlePrefix, { questID = id, difficultyLevel = level })
    return ok and type(prefix) == "string" and prefix .. text or text
end

---------------------------------------------------------------------------
-- The line: what is said, a passage at a time
---------------------------------------------------------------------------
local function AddBeat(words)
    words = words:match("^%s*(.-)%s*$")
    if words == "" then return end
    local n = #beats + 1
    beats[n] = words
    local entry = entries[n] or {}
    entry.beat, entry.line, entry.text = n, words, beat
    entries[n] = entry
end

-- A paragraph too long for one passage: cut at the ends of sentences into
-- parts of about the same length.
local function CutParagraph(para)
    local len = #para
    local parts = math.ceil(len / BEAT_MAX)
    if parts <= 1 then return AddBeat(para) end
    wipe(ends)
    local at = 1
    while at <= len do
        local _, last = para:find(SENTENCE, at)
        if not last then break end
        ends[#ends + 1] = last
        at = last + 1
    end
    if ends[#ends] ~= len then ends[#ends + 1] = len end
    local from, i = 1, 1
    while from <= len do
        local goal = from - 1 + (len - from + 1) / parts
        local best
        while i <= #ends and (not best or math.abs(ends[i] - goal) <= math.abs(best - goal)) do
            best = ends[i]
            i = i + 1
        end
        best = best or len
        AddBeat(para:sub(from, best))
        from = best + 1
        parts = math.max(1, parts - 1)
    end
end

local function Cut(words)
    wipe(beats)
    if Secret(words) then
        beats[1] = words -- (can't be cut; shown whole)
        return
    end
    for para in words:gmatch("[^\r\n]+") do CutParagraph(para) end
end

local function Dots()
    local n = #beats
    count:Hide()
    stepCap:Hide()
    for _, dot in ipairs(dots) do dot:Hide() end
    if n < 2 then return end
    -- The key that steps on, beside them, while there is more.
    if shownBeat < n and D.KeysOn() then
        local reach = n > MAX_DOTS and 34 or (n - 1) * DOT_GAP / 2 + DOT
        D.ShowTag(stepCap, D.KeyName("step"), "LEFT", line, "BOTTOM", reach + 8, DOT)
    end
    if n > MAX_DOTS then
        count:SetText(shownBeat .. " / " .. n)
        count:Show()
        return
    end
    local x = -(n - 1) * DOT_GAP / 2
    for i = 1, n do
        local dot = dots[i]
        if not dot then
            dot = line:CreateTexture(nil, "ARTWORK")
            dot:SetColorTexture(1, 1, 1, 1)
            dot:SetSize(DOT, DOT)
            dot:SetRotation(math.pi / 4)
            dots[i] = dot
        end
        dot:ClearAllPoints()
        dot:SetPoint("CENTER", line, "BOTTOM", x + (i - 1) * DOT_GAP, DOT)
        if i == shownBeat then
            dot:SetVertexColor(BRONZE[1], BRONZE[2], BRONZE[3], 1)
        elseif i < shownBeat then
            dot:SetVertexColor(BRONZE[1], BRONZE[2], BRONZE[3], 0.45)
        else
            dot:SetVertexColor(1, 1, 1, 0.3)
        end
        dot:Show()
    end
end

-- `quiet`: the same passage again (a redraw), nothing to see.
local function ShowBeat(n, quiet)
    n = math.max(1, math.min(#beats, n))
    shownBeat = n
    beat:SetText(beats[n] or "")
    if quiet then
        D.Remark() -- (the word being read lost its colour with that)
    else
        D.HideMark()
        D.FadeIn(beat)
        if primary then view.Hint() end -- (a book's prompts say what comes next)
    end
    Dots()
end

-- Tab, the wheel or a click: on, or back. Whether there was a passage to go to.
local function Step(direction)
    local n = shownBeat + direction
    if not (root and root:IsShown() and line:IsShown()) or n < 1 or n > #beats then return false end
    manual = true
    ShowBeat(n)
    return true
end
view.Step = Step

-- The narration reached passage `n`. Whether that is the one in view (it is
-- brought into view, unless you stepped elsewhere by hand).
function view.Follow(n)
    if n ~= shownBeat then
        if manual or n > #beats then return false end
        ShowBeat(n)
    end
    manual = false
    return true
end

local function There(unit)
    local ok, there = pcall(UnitExists, unit)
    return ok and not Secret(there) and there
end

-- A book page's text for the line: plain, a marked-up page with its marks
-- taken out; nil where the game's window has to show it (a picture in it,
-- nothing to read, not ready yet).
local function BookText()
    if not (ItemTextFrame:IsShown() and ItemTextScrollFrame:IsShown()) then return nil end
    local raw = ItemTextGetText()
    if Secret(raw) or type(raw) ~= "string" then return nil end
    if raw ~= bookRaw then
        bookRaw, bookPlain = raw, nil
        if not raw:find("<[Ii][Mm][Gg]") then
            local plain = raw
            if raw:find("<") then
                plain = raw:gsub("<[Bb][Rr]%s*/?>", "\n"):gsub("</[Pp]>", "\n"):gsub("</[Hh]%d>", "\n")
                plain = plain:gsub("<[^>]+>", "")
            end
            if plain:find("%S") then bookPlain = plain end
        end
    end
    return bookPlain
end

function view.BookFits()
    return BookText() ~= nil
end

-- Who speaks: their portrait in a bronze ring, their name under it (a book
-- has neither).
local function Name(kind)
    local unit = kind ~= "book" and (There("questnpc") and "questnpc" or There("npc") and "npc") or nil
    local name = unit and UnitName(unit)
    if Secret(name) then
        speaker:SetText(name)
    else
        speaker:SetText(type(name) == "string" and name:upper() or "")
    end
    local shown = unit and pcall(SetPortraitTexture, face, unit) and true or false
    face:SetShown(shown)
    ring:SetShown(shown)
    faceRoom = shown and FACE + FACE_GAP or 0
    speaker:ClearAllPoints()
    speaker:SetPoint("TOP", 0, -faceRoom)
    beat:ClearAllPoints()
    beat:SetPoint("TOP", 0, -(faceRoom + NAME_H + NAME_GAP))
end

-- `fresh`: another text than last time, from its first passage.
local function Speak(words, fresh)
    local secret = Secret(words)
    if not secret and (type(words) ~= "string" or words == "") then
        wipe(beats)
        line:Hide()
        return
    end
    Cut(words)
    if #beats == 0 then
        line:Hide()
        return
    end
    -- As tall as its tallest passage: the name stays where it is.
    local tall = 0
    for _, words in ipairs(beats) do
        beat:SetText(words)
        tall = math.max(tall, beat:GetStringHeight() or 0)
    end
    line:SetHeight(faceRoom + NAME_H + NAME_GAP + tall + DOT_ROOM)
    line:Show()
    if fresh or shownBeat < 1 then
        manual = false
        ShowBeat(1)
    else
        ShowBeat(shownBeat, true)
    end
end

-- The top of the action bars under the line (the interface in view): those
-- between `left` and `right` that end below `limit`. 0 without any.
local function BarsTop(left, right, limit)
    local top = 0
    local base = UIParent:GetEffectiveScale()
    for _, name in ipairs(BARS) do
        local bar = _G[name]
        if type(bar) == "table" and bar.IsVisible and bar:IsVisible() then
            local barLeft, barRight, barTop = bar:GetLeft(), bar:GetRight(), bar:GetTop()
            if type(barTop) == "number" and type(barLeft) == "number" and type(barRight) == "number"
                and not (Secret(barTop) or Secret(barLeft) or Secret(barRight)) then
                local rel = bar:GetEffectiveScale() / base
                if barRight * rel > left and barLeft * rel < right and barTop * rel < limit then
                    top = math.max(top, barTop * rel)
                end
            end
        end
    end
    return top
end

-- Where the line goes, and what the texts sit on: shade while the interface
-- is out, a plate and a band while it is in view.
local function Place()
    local out = D.Hidden()
    shade:SetShown(out)
    plate:SetShown(not out)
    plateLine:SetShown(not out)
    for _, tex in ipairs(band) do tex:SetShown(not out) end
    local wide, high, scale = UIParent:GetWidth(), UIParent:GetHeight(), page:GetScale()
    if not (wide and high and scale and scale > 0) then return end
    -- The column: beside the screen's middle by a share of its height (as
    -- near to the scene on a wide screen as on a narrow one), on the screen.
    local column = math.max(wide / 2, math.min(wide / 2 + high * COLUMN_OUT, wide - COLUMN_MARGIN - W))
    page:ClearAllPoints()
    page:SetPoint("TOPLEFT", UIParent, "TOPLEFT", math.floor(column), -math.floor(high * COLUMN_TOP))
    line:SetScale(scale)
    local width = math.max(LINE_MIN, math.min(LINE_MAX, wide * LINE_SHARE))
    local left = (wide - width) / 2
    -- Its foot: low on the screen, as with the interface out; in view, clear
    -- of the action bars there.
    local bottom = high * LINE_Y
    if not out then
        local bars = BarsTop(left, left + width, high * LINE_Y_UI)
        bottom = math.min(math.max(bottom, bars > 0 and bars + BAR_GAP or 0), high * LINE_Y_UI)
    end
    -- Clear of the chat log, where that is in its way from the left.
    local chat = ChatFrame1
    if chat and chat:IsVisible() then
        local rel = chat:GetEffectiveScale() / UIParent:GetEffectiveScale()
        local chatLeft, chatRight, chatTop = chat:GetLeft(), chat:GetRight(), chat:GetTop()
        if chatLeft and chatRight and chatTop and chatLeft * rel < left and chatRight * rel + CHAT_GAP > left
            and chatTop * rel > bottom then
            left = math.max(left, math.min(chatRight * rel + CHAT_GAP, wide - width - CHAT_GAP))
        end
    end
    line:ClearAllPoints()
    line:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left / scale, bottom / scale)
    line:SetWidth(width / scale)
    beat:SetWidth(width / scale)
    speaker:SetWidth(width / scale)
end

-- The shade under the line, up to a little above it.
local function Under()
    local top = line:IsShown() and line:GetTop()
    if top then
        floor:SetHeight(top * line:GetScale() + FLOOR_RISE)
        floor:Show()
    else
        floor:Hide()
    end
end

-- How tall the column's content may be: down to the screen's foot, or to the
-- line where that reaches under it.
local function Room()
    local scale = page:GetScale()
    local high = UIParent:GetHeight()
    local top, left, right = page:GetTop(), page:GetLeft(), page:GetRight()
    if not (top and left and right) then return high * 0.5 end
    local foot = high * 0.05
    local lineTop, lineLeft, lineRight = line:IsShown() and line:GetTop(), line:GetLeft(), line:GetRight()
    if lineTop and lineLeft and lineRight then
        local rel = line:GetScale()
        if left * scale < lineRight * rel + 16 and right * scale > lineLeft * rel - 16 then
            foot = lineTop * rel + 20
        end
    end
    return math.max(160, (top * scale - foot) / scale - (2 * PAD + PROMPT_GAP + PROMPT_H))
end

---------------------------------------------------------------------------
-- The column's layout: a pen going down
---------------------------------------------------------------------------
local function Put(region, gap, x)
    if y > 0 then y = y + (gap or 0) end
    region:ClearAllPoints()
    region:SetPoint("TOPLEFT", child, "TOPLEFT", x or 0, -y)
    region:Show()
end

-- A block of text. Whether there was any.
local function Write(text, words, gap, color, read)
    if type(words) ~= "string" or Secret(words) or words == "" then
        text:Hide()
        return false
    end
    text:SetText(words)
    text:SetTextColor(color[1], color[2], color[3])
    Put(text, gap)
    y = y + text:GetStringHeight()
    if read then texts[#texts + 1] = text end
    return true
end

local usedHeaders, usedRows, usedItems = 0, 0, 0

-- A thin line fading out to the right, a small heading under it.
local function Heading(words)
    usedHeaders = usedHeaders + 1
    local header = headers[usedHeaders]
    if not header then
        header = { text = NewText(child, GameFontNormalSmall, HEAD_SIZE), line = child:CreateTexture(nil, "ARTWORK") }
        header.line:SetColorTexture(1, 1, 1, 1)
        header.line:SetGradient("HORIZONTAL", CreateColor(BRONZE[1], BRONZE[2], BRONZE[3], 0.8),
            CreateColor(BRONZE[1], BRONZE[2], BRONZE[3], 0))
        header.line:SetSize(TEXT_W, Pixel(child))
        headers[usedHeaders] = header
    end
    if y > 0 then
        Put(header.line, SECTION_GAP)
        y = y + 1
    else
        header.line:Hide()
    end
    Write(header.text, type(words) == "string" and words:upper() or words, HEAD_GAP, BRONZE)
end

local function NewRow()
    local row = CreateFrame("Button", nil, child)
    row:SetWidth(TEXT_W)
    row.cap = D.NewTag(row, CAP_SCALE)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetPoint("LEFT", ROW_TEXT_X - ROW_ICON - 8, 0)
    row.text = NewText(row, QuestFont, BODY_SIZE, 4)
    row.text:SetWidth(TEXT_W - ROW_TEXT_X - 6)
    row.text:SetJustifyV("MIDDLE")
    row.text:SetPoint("LEFT", ROW_TEXT_X, 0)
    row.text:Show()
    local glow = row:CreateTexture(nil, "HIGHLIGHT")
    glow:SetAllPoints()
    glow:SetColorTexture(1, 1, 1, 1)
    glow:SetGradient("HORIZONTAL", CreateColor(1, 0.82, 0.45, 0.25), CreateColor(1, 0.82, 0.45, 0))
    row:SetScript("OnClick", function(self) ns.safecall(D.PickNumber, D.Page(), self.n) end)
    return row
end

-- A list row: entry `n` of the list (its key, up to 9), `words`, an icon set
-- by `paint(texture)`.
local function Row(n, words, paint, dim, gap)
    usedRows = usedRows + 1
    local row = rows[usedRows]
    if not row then
        row = NewRow()
        rows[usedRows] = row
    end
    row.n = n
    row.text:SetText(type(words) == "string" and words or "")
    local color = dim and DIM or CREAM
    row.text:SetTextColor(color[1], color[2], color[3])
    row.icon:SetTexCoord(0, 1, 0, 1)
    row.icon:SetVertexColor(1, 1, 1)
    row.icon:SetTexture(nil)
    if paint then pcall(paint, row.icon) end
    row.icon:SetSize(ROW_ICON, ROW_ICON)
    if dim then row.icon:SetVertexColor(0.6, 0.6, 0.6) end
    if n <= 9 and D.Numbered() then
        D.ShowTag(row.cap, tostring(n), "LEFT", row, "LEFT", 0, 0)
    else
        row.cap:Hide()
    end
    row:SetHeight(math.max(ROW_MIN, row.text:GetStringHeight() + ROW_PAD))
    Put(row, gap or ROW_GAP)
    row.y = y
    y = y + row:GetHeight()
end

-- The controller's place in a list: that row lit.
local function Focus()
    local pad = ns.PadActive()
    for i = 1, usedRows do
        if pad and i == focus then rows[i]:LockHighlight() else rows[i]:UnlockHighlight() end
    end
end

-- A row scrolled into view, in a list longer than the column.
local function Reveal(row)
    local range = scroll:GetVerticalScrollRange() or 0
    if range <= 0 or not row.y then return end
    local at, tall = scroll:GetVerticalScroll(), scroll:GetHeight()
    if row.y < at then
        scroll:SetVerticalScroll(row.y)
    elseif row.y + row:GetHeight() > at + tall then
        scroll:SetVerticalScroll(math.min(range, row.y + row:GetHeight() - tall))
    end
end

-- A controller button in the view. Whether it was used.
function view.Pad(key, kind)
    if key == "PADDRIGHT" then
        Step(1)
        return true
    elseif key == "PADDLEFT" then
        if kind == "book" then D.Back(kind) else Step(-1) end
        return true
    end
    local move = key == "PADDDOWN" and 1 or key == "PADDUP" and -1 or nil
    local list = kind == "gossip" or kind == "greeting"
    if move then
        if list and usedRows > 0 then
            focus = focus and ((focus - 1 + move) % usedRows + 1) or (move > 0 and 1 or usedRows)
            Focus()
            Reveal(rows[focus])
            view.Hint()
        elseif kind == "reward" then
            -- (through the reward choices: Blizzard's own buttons, pressed)
            local choices = GetNumQuestChoices() or 0
            if choices > 1 then
                local now = QuestInfoFrame and tonumber(QuestInfoFrame.itemChoice) or 0
                D.PickNumber(kind, now < 1 and (move > 0 and 1 or choices) or ((now - 1 + move) % choices + 1))
            end
        end
        return true
    end
    if key == "PAD1" and list and focus and focus <= usedRows then
        if not D.Guarded() then D.PickNumber(kind, rows[focus].n) end
        return true
    end
    return false
end

local function NewItem()
    local item = CreateFrame("Button", nil, child)
    item:SetSize(TEXT_W, ITEM_H)
    item.icon = item:CreateTexture(nil, "ARTWORK")
    item.icon:SetSize(ITEM_ICON, ITEM_ICON)
    item.icon:SetPoint("LEFT", 0, 0)
    item.count = NewText(item, QuestFont, BODY_SIZE)
    item.count:SetWidth(80)
    item.count:SetJustifyH("RIGHT")
    item.count:SetJustifyV("MIDDLE")
    item.count:SetPoint("RIGHT", -2, 0)
    item.count:Show()
    item.name = NewText(item, QuestFont, BODY_SIZE)
    item.name:SetWidth(TEXT_W - ITEM_ICON - 100)
    item.name:SetJustifyV("MIDDLE")
    item.name:SetPoint("LEFT", item.icon, "RIGHT", 10, 0)
    item.name:Show()
    item:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        if self.currency then
            GameTooltip:SetQuestCurrency("required", self.slot)
        else
            GameTooltip:SetQuestItem("required", self.slot)
        end
        GameTooltip:Show()
    end)
    item:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return item
end

local function Item(slot, currency, name, icon, need, have)
    usedItems = usedItems + 1
    local item = items[usedItems]
    if not item then
        item = NewItem()
        items[usedItems] = item
    end
    item.slot, item.currency = slot, currency
    item.icon:SetTexture(icon)
    item.name:SetText(type(name) == "string" and name or "")
    item.name:SetTextColor(CREAM[1], CREAM[2], CREAM[3])
    local counted = type(have) == "number" and type(need) == "number"
    if counted then
        item.count:SetText(have .. "/" .. need)
    else
        item.count:SetText(type(need) == "number" and need > 1 and need or "")
    end
    local color = counted and have < need and SHORT or CREAM
    item.count:SetTextColor(color[1], color[2], color[3])
    Put(item, usedItems == 1 and LEAD_GAP or ITEM_GAP)
    y = y + ITEM_H
end

---------------------------------------------------------------------------
-- The column's parts
---------------------------------------------------------------------------
local REWARD_TEXTS = { "ItemChooseText", "ItemReceiveText", "PlayerTitleText", "QuestSessionBonusReward" }

-- The game's reward block is its own again (Blizzard colours its texts
-- itself at its next layout).
local function Release()
    local block = QuestInfoRewardsFrame
    if not block then return end
    if block:GetScale() ~= 1 then block:SetScale(1) end
    if block.Header then block.Header:SetAlpha(1) end
end

-- The game's reward block, borrowed while Blizzard has it showing for this
-- page; out of sight on a page without rewards.
local function Rewards(wanted)
    local block = QuestInfoRewardsFrame
    if not block then return end
    if wanted and block:IsShown() then
        Heading(QUEST_REWARDS or "Rewards")
        block:SetParent(child)
        block:SetScale(REWARD_SCALE)
        -- (its own heading is out of sight, ours stands where it was)
        local skip = 0
        if block.Header then
            block.Header:SetAlpha(0)
            skip = (block.Header:GetHeight() or 0) * REWARD_SCALE
        end
        for _, key in ipairs(REWARD_TEXTS) do
            if block[key] and block[key].SetTextColor then block[key]:SetTextColor(CREAM[1], CREAM[2], CREAM[3]) end
        end
        local gained = block.XPFrame and block.XPFrame.ReceiveText
        if gained then gained:SetTextColor(CREAM[1], CREAM[2], CREAM[3]) end
        y = y + LEAD_GAP - 4 -- (Blizzard leaves a little room under its heading itself)
        block:ClearAllPoints()
        block:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -(y - skip) / REWARD_SCALE)
        y = y + math.max(0, (block:GetHeight() or 0) * REWARD_SCALE - skip)
    elseif block:GetParent() == child then
        Release()
        block:Hide() -- (Blizzard shows it again at its next layout)
    end
end

local function Required()
    local amount = GetQuestMoneyToGet() or 0
    local hiddenItems = C_QuestOffer and C_QuestOffer.GetHideRequiredItems and C_QuestOffer.GetHideRequiredItems()
    local wanted = hiddenItems and 0 or (GetNumQuestItems() or 0)
    local currencies = GetNumQuestCurrencies and GetNumQuestCurrencies() or 0
    local headed = false
    local function NeedsHeading()
        if not headed then
            headed = true
            Heading(TURN_IN_ITEMS or "Required items")
        end
    end
    if amount > 0 then
        NeedsHeading()
        local words = (REQUIRED_MONEY or "Required money:") .. " " .. (GetMoneyString and GetMoneyString(amount)
            or tostring(amount))
        Write(money, words, LEAD_GAP, (GetMoney() or 0) < amount and SHORT or CREAM)
    else
        money:Hide()
    end
    for slot = 1, wanted do
        local hidden = IsQuestItemHidden and IsQuestItemHidden(slot)
        if not hidden or hidden == 0 then
            NeedsHeading()
            local name, icon, need = GetQuestItemInfo("required", slot)
            local link = GetQuestItemLink("required", slot)
            local id = link and C_Item.GetItemInfoInstant(link)
            Item(slot, false, name, icon, need, id and C_Item.GetItemCount(id))
        end
    end
    for slot = 1, currencies do
        local info = C_QuestOffer and C_QuestOffer.GetQuestRequiredCurrencyInfo
            and C_QuestOffer.GetQuestRequiredCurrencyInfo(slot)
        if info then
            NeedsHeading()
            Item(slot, true, info.name, info.texture, info.requiredAmount)
        end
    end
end

local function GreetingLists()
    local active, offered = GetNumActiveQuests() or 0, GetNumAvailableQuests() or 0
    if active > 0 then
        Heading(CURRENT_QUESTS or "Current quests")
        for i = 1, active do
            local words, complete = GetActiveTitle(i)
            local id = GetActiveQuestID and GetActiveQuestID(i)
            Row(i, Titled(id, words), function(icon)
                QuestUtil.ApplyQuestIconActiveToTextureForQuestID(icon, id, complete)
            end, IsActiveQuestTrivial and IsActiveQuestTrivial(i), i == 1 and LEAD_GAP - 4 or nil)
        end
    end
    if offered > 0 then
        Heading(AVAILABLE_QUESTS or "Available quests")
        for i = 1, offered do
            local trivial, frequency, repeatable, legendary, id, important, meta, infoID = GetAvailableQuestInfo(i)
            Row(active + i, Titled(id, GetAvailableTitle(i)), function(icon)
                QuestUtil.ApplyQuestIconOfferToTextureForQuestID(icon, id, legendary, frequency, repeatable, important,
                    meta, infoID)
            end, trivial, i == 1 and LEAD_GAP - 4 or nil)
        end
    end
end

local function GossipRows()
    local last
    for n, entry in ipairs(D.GossipList(true)) do
        local info = entry.info or {}
        local gap = last ~= nil and last ~= entry.kind and GROUP_GAP or nil
        last = entry.kind
        if entry.kind == "option" then
            Row(n, entry.title, function(icon) icon:SetTexture(info.overrideIconID or info.icon) end, false, gap)
        elseif entry.kind == "available" then
            Row(n, Titled(entry.id, entry.title), function(icon)
                QuestUtil.ApplyQuestIconOfferToTextureForQuestID(icon, entry.id, info.isLegendary, info.frequency,
                    info.isRepeatable, info.isImportant, info.isMeta, info.questInfoID)
            end, info.isTrivial or info.isIgnored, gap)
        else
            Row(n, Titled(entry.id, entry.title), function(icon)
                QuestUtil.ApplyQuestIconActiveToTextureForQuestID(icon, entry.id, info.isComplete, info.isLegendary,
                    info.frequency, info.isRepeatable, info.isImportant, info.isMeta, info.questInfoID)
            end, info.isTrivial or info.isIgnored, gap)
        end
    end
end

---------------------------------------------------------------------------
-- The prompts: the way forward, the way out
---------------------------------------------------------------------------
local function NewPrompt(onClick)
    local prompt = CreateFrame("Button", nil, page)
    prompt:SetHeight(PROMPT_H)
    prompt.cap = D.NewTag(prompt, CAP_SCALE)
    prompt.label = prompt:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    local file, _, flags = prompt.label:GetFont()
    if file then prompt.label:SetFont(file, PROMPT_SIZE, flags or "") end
    prompt.label:SetShadowColor(0, 0, 0, 1)
    prompt.label:SetShadowOffset(1, -1)
    prompt.label:SetWordWrap(false)
    prompt.label:SetJustifyH("LEFT")
    prompt:SetScript("OnEnter", function(self) self.label:SetTextColor(1, 0.82, 0) end)
    prompt:SetScript("OnLeave", function(self) self.label:SetTextColor(CREAM[1], CREAM[2], CREAM[3]) end)
    prompt:SetScript("OnClick", function() ns.safecall(onClick) end)
    prompt:Hide()
    return prompt
end

-- A prompt `x` from the column's left: its key cap (none without `key`) and
-- its word. Where the next one starts.
local function SetPrompt(prompt, key, words, x, maxWidth)
    local lead = 0
    if key then
        D.ShowTag(prompt.cap, key, "LEFT", prompt, "LEFT", 0, 0)
        lead = prompt.cap:GetWidth() * CAP_SCALE + 8
    else
        prompt.cap:Hide()
    end
    local label = prompt.label
    label:ClearAllPoints()
    label:SetPoint("LEFT", lead, 0)
    label:SetWidth(0)
    label:SetText(words)
    local width = label:GetStringWidth()
    if maxWidth and width > maxWidth - lead then
        width = math.max(40, maxWidth - lead)
        label:SetWidth(width)
    end
    if not prompt:IsMouseOver() then label:SetTextColor(CREAM[1], CREAM[2], CREAM[3]) end
    prompt:SetWidth(lead + width)
    prompt:ClearAllPoints()
    prompt:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", x, PAD)
    prompt:Show()
    return x + lead + width + PROMPT_SPACE
end

local function OnPrimary()
    local kind = D.Page()
    if kind then D.Forward(kind) end
end

local function OnThird()
    local kind = D.Page()
    if kind then D.Back(kind) end
end

local function OnSecondary()
    local kind = D.Page()
    if kind == "detail" and QuestFrameDeclineButton:IsShown() then
        D.Press(QuestFrameDeclineButton)
    elseif kind == "progress" then
        D.Press(QuestFrameGoodbyeButton)
    elseif kind then
        D.Leave(kind)
    end
end

-- The prompts (the controller's Hint, for this view): what Space does and
-- what Escape does, each with its key while the keys are ours.
function view.Hint()
    if not primary then return end
    primary:Hide()
    secondary:Hide()
    third:Hide()
    local kind = D.Page()
    if not (kind and root:IsShown()) then return end
    Dots()
    Focus()
    local keysOn = D.KeysOn()
    local key = keysOn and D.KeyName() or nil
    local out = (keysOn or not ns.PadActive()) and D.KeyName("leave") or nil
    local forward, leave, previous
    if kind == "detail" then
        forward, leave = ACCEPT, DECLINE
    elseif kind == "progress" then
        if IsQuestCompletable() then forward, leave = CONTINUE, GOODBYE else forward = GOODBYE end
    elseif kind == "reward" then
        forward, leave = COMPLETE_QUEST, CANCEL
    elseif kind == "book" then
        local close = CLOSE or "Close"
        forward = shownBeat < #beats and "Read on" or ItemTextHasNextPage() and "Next page" or close
        if forward ~= close then leave = close end
        if shownBeat > 1 or (ItemTextGetPage() or 1) > 1 then previous = "Back" end
    else
        -- (the controller's first button picks the row it is on)
        local row = ns.PadActive() and focus and focus <= usedRows and rows[focus]
        local words = row and row.text:GetText()
        if not row then words = D.ListPick(kind) end
        if type(words) == "string" and not Secret(words) then forward = words end
        leave = GOODBYE
    end
    local x = PAD
    if forward then
        -- (room kept for the way out beside it)
        local room = leave and TEXT_W - 130 or TEXT_W
        x = SetPrompt(primary, key, forward, x, room)
    end
    if previous then x = SetPrompt(third, keysOn and D.KeyName("back") or nil, previous, x) end
    if leave then SetPrompt(secondary, out, leave, x) end
end

---------------------------------------------------------------------------
-- The view
---------------------------------------------------------------------------
function view.Render()
    if not (root and root:IsShown()) then return end
    local kind = D.Page()
    if not kind or (kind == "book" and not BookText()) then return end
    y = 0
    wipe(texts)
    usedHeaders, usedRows, usedItems = 0, 0, 0
    title:Hide()
    facts:Hide()
    objectives:Hide()
    money:Hide()

    local heading, words
    if kind == "detail" then
        heading, words = GetTitleText(), GetQuestText()
    elseif kind == "progress" then
        heading, words = GetTitleText(), GetProgressText()
    elseif kind == "reward" then
        heading, words = GetTitleText(), GetRewardText()
    elseif kind == "greeting" then
        words = GetGreetingText()
    elseif kind == "book" then
        heading, words = ItemTextGetItem(), BookText()
        local creator = ItemTextGetCreator()
        if type(creator) == "string" and not Secret(creator) and creator ~= "" then
            words = words .. "\n" .. (ITEM_TEXT_FROM or "From") .. " " .. creator
        end
    else
        words = C_GossipInfo.GetText()
    end
    local now = kind .. "|" .. tostring(not Secret(heading) and heading) .. "|"
        .. tostring(type(words) == "string" and not Secret(words) and #words)
        .. (kind == "book" and "|" .. tostring(ItemTextGetPage()) or "")
    local fresh = now ~= shownAs
    shownAs = now

    Place()
    Name(kind)
    Speak(words, fresh)
    Under()

    if Write(title, heading, 0, PALE) then
        local about = D.FactsText()
        if kind == "book" then
            local number = ItemTextGetPage() or 1
            about = (number > 1 or ItemTextHasNextPage()) and (PAGE_NUMBER or "Page %d"):format(number) or ""
        end
        Write(facts, about, 6, CREAM)
    end
    if kind == "detail" then
        local goal = GetObjectiveText()
        if type(goal) == "string" and not Secret(goal) and goal ~= "" then
            Heading(QUEST_OBJECTIVES or "Quest Objectives")
            Write(objectives, goal, LEAD_GAP, CREAM, true)
        end
        Rewards(true)
    elseif kind == "progress" then
        Rewards(false)
        Required()
    elseif kind == "reward" then
        Rewards(true)
    elseif kind == "greeting" then
        Rewards(false)
        GreetingLists()
    elseif kind == "gossip" then
        Rewards(false)
        GossipRows()
    else
        Rewards(false) -- (a book: its title and page number are all)
    end

    for i = usedHeaders + 1, #headers do
        headers[i].text:Hide()
        headers[i].line:Hide()
    end
    for i = usedRows + 1, #rows do rows[i]:Hide() end
    for i = usedItems + 1, #items do items[i]:Hide() end
    -- The controller starts on the row Space would pick.
    if kind == "gossip" or kind == "greeting" then
        if fresh then
            focus = ns.PadActive() and select(4, D.ListPick(kind)) or nil
        elseif focus and focus > usedRows then
            focus = nil
        end
    else
        focus = nil
    end
    local tall = math.max(1, y)
    child:SetHeight(tall)
    page:SetHeight(2 * PAD + math.min(tall, Room()) + PROMPT_GAP + PROMPT_H)
    if fresh then
        if scroll.ScrollBar and scroll.ScrollBar.ScrollToBegin then
            scroll.ScrollBar:ScrollToBegin()
        else
            scroll:SetVerticalScroll(0)
        end
    end
    D.Bar(scroll)
    D.Hint()
end

-- The interface went out or came back: what the texts sit on, where the
-- line is, and with that how much room the column has.
function view.Mode()
    view.Render()
end

-- For the narration's lookup: the line's passages (each a table: its number,
-- its words, the font string it shows in), then the column's texts.
function view.Texts(out)
    local n = 0
    for i, words in ipairs(beats) do
        if not Secret(words) then
            n = n + 1
            out[n] = entries[i]
        end
    end
    for _, text in ipairs(texts) do
        n = n + 1
        out[n] = text
    end
    return out
end

function view.Status()
    return ("passage %d of %d%s%s"):format(shownBeat, #beats, manual and ", stepped to by hand" or "",
        focus and ", controller on row " .. focus or "")
end

-- Blizzard laid its quest details out somewhere (the quest log too): its
-- reward block is its own there.
function view.Display()
    local block = QuestInfoRewardsFrame
    if block and block:GetParent() ~= child then Release() end
end

-- `own`: the view stands in for the game's windows; `staged`: one of them is
-- up with something the view can show (a book only while its page fits).
function view.Show(own, staged)
    if not root then return end
    local show = own and staged and true or false
    QuestFrame:SetAlpha(own and 0 or 1)
    GossipFrame:SetAlpha(own and 0 or 1)
    ItemTextFrame:SetAlpha(show and D.Page() == "book" and 0 or 1)
    if show then
        blocker:ClearAllPoints()
        blocker:SetAllPoints(QuestFrame:IsShown() and QuestFrame or GossipFrame:IsShown() and GossipFrame
            or ItemTextFrame)
    end
    blocker:SetShown(show)
    root:SetShown(show)
    if show then view.Render() end
end

local function Fade(parent, from, to)
    local tex = parent:CreateTexture(nil, "BACKGROUND", nil, -8)
    tex:SetColorTexture(1, 1, 1, 1)
    tex:SetGradient("HORIZONTAL", CreateColor(0, 0, 0, from), CreateColor(0, 0, 0, to))
    return tex
end

-- (Built in three parts: one function may not reach more than 60 of the
-- file's locals.)
local function BuildColumn()
    page = CreateFrame("Frame", nil, root)
    page:SetSize(W, 200)
    page:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -COLUMN_MARGIN, -100) -- (Place puts it where it belongs)
    page:SetFrameStrata("HIGH")
    view.frame = page
    plate = page:CreateTexture(nil, "BACKGROUND", nil, -8)
    plate:SetAllPoints()
    plate:SetColorTexture(0.05, 0.045, 0.04, PLATE)
    plateLine = page:CreateTexture(nil, "BACKGROUND", nil, -7)
    plateLine:SetColorTexture(1, 1, 1, 1)
    plateLine:SetGradient("HORIZONTAL", CreateColor(BRONZE[1], BRONZE[2], BRONZE[3], 1),
        CreateColor(BRONZE[1], BRONZE[2], BRONZE[3], 0.15))
    plateLine:SetHeight(2 * Pixel(page))
    plateLine:SetPoint("TOPLEFT")
    plateLine:SetPoint("TOPRIGHT")

    scroll = CreateFrame("ScrollFrame", nil, page, "ScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", PAD, -PAD)
    scroll:SetPoint("BOTTOMRIGHT", -(PAD + 8), PAD + PROMPT_H + PROMPT_GAP)
    child = CreateFrame("Frame", nil, scroll)
    child:SetSize(TEXT_W, 1)
    scroll:SetScrollChild(child)
    view.child = child
    scroll:HookScript("OnScrollRangeChanged", function(self) ns.safecall(D.Bar, self) end)
    title = NewText(child, QuestTitleFont, TITLE_SIZE)
    facts = NewText(child, GameFontHighlight, FACTS_SIZE)
    objectives = NewText(child, QuestFont, BODY_SIZE, BODY_SPACING)
    money = NewText(child, QuestFont, BODY_SIZE)
    primary = NewPrompt(OnPrimary)
    secondary = NewPrompt(OnSecondary)
    third = NewPrompt(OnThird)
end

local function BuildLine()
    line = CreateFrame("Button", nil, root)
    line:SetFrameStrata("HIGH")
    line:SetSize(LINE_MIN, 100)
    line:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    line:SetScript("OnClick", function(_, button) ns.safecall(Step, button == "RightButton" and -1 or 1) end)
    line:EnableMouseWheel(true)
    line:SetScript("OnMouseWheel", function(_, delta) ns.safecall(Step, delta < 0 and 1 or -1) end)
    line:Hide()
    view.line = line
    face = line:CreateTexture(nil, "ARTWORK")
    face:SetSize(FACE, FACE)
    face:SetPoint("TOP", 0, 0)
    ring = line:CreateTexture(nil, "OVERLAY")
    ring:SetTexture(MEDIA .. "ArcRing")
    ring:SetSize(FACE * 128 / 104, FACE * 128 / 104)
    ring:SetPoint("CENTER", face)
    speaker = NewText(line, GameFontNormal, NAME_SIZE)
    speaker:SetJustifyH("CENTER")
    speaker:SetWordWrap(false)
    speaker:SetTextColor(BRONZE[1], BRONZE[2], BRONZE[3])
    speaker:SetPoint("TOP")
    speaker:Show()
    beat = NewText(line, QuestFont, LINE_SIZE, LINE_SPACING)
    beat:SetJustifyH("CENTER")
    beat:SetTextColor(CREAM[1], CREAM[2], CREAM[3])
    beat:SetPoint("TOP", 0, -(NAME_H + NAME_GAP))
    beat:Show()
    count = NewText(line, GameFontNormalSmall, HEAD_SIZE)
    count:SetJustifyH("CENTER")
    count:SetWidth(120)
    count:SetTextColor(BRONZE[1], BRONZE[2], BRONZE[3])
    count:SetPoint("BOTTOM")
    stepCap = D.NewTag(line)
    -- (with the interface in view: a dark band behind it, fading out sideways)
    local middle = line:CreateTexture(nil, "BACKGROUND", nil, -8)
    middle:SetColorTexture(0, 0, 0, BAND)
    middle:SetPoint("TOPLEFT", 0, 12)
    middle:SetPoint("BOTTOMRIGHT", 0, -8)
    local before, after = Fade(line, 0, BAND), Fade(line, BAND, 0)
    before:SetPoint("TOPRIGHT", middle, "TOPLEFT")
    before:SetPoint("BOTTOMRIGHT", middle, "BOTTOMLEFT")
    before:SetWidth(90)
    after:SetPoint("TOPLEFT", middle, "TOPRIGHT")
    after:SetPoint("BOTTOMLEFT", middle, "BOTTOMRIGHT")
    after:SetWidth(90)
    band[1], band[2], band[3] = middle, before, after
end

-- The shade, behind everything (the chat log too): soft dark from our column
-- on to the screen's right edge, and the screen's foot under the line.
local function BuildShade()
    shade = CreateFrame("Frame", nil, root)
    shade:SetAllPoints(root)
    shade:SetFrameStrata("BACKGROUND")
    local behind = shade:CreateTexture(nil, "BACKGROUND", nil, -8)
    behind:SetColorTexture(0, 0, 0, SCRIM)
    behind:SetPoint("TOPLEFT", page, "TOPLEFT", -10, 4000)
    behind:SetPoint("BOTTOMRIGHT", root, "BOTTOMRIGHT", 0, 0)
    local toward = Fade(shade, 0, SCRIM)
    toward:SetPoint("TOPRIGHT", behind, "TOPLEFT")
    toward:SetPoint("BOTTOMRIGHT", behind, "BOTTOMLEFT")
    toward:SetWidth(SCRIM_FADE)
    floor = shade:CreateTexture(nil, "BACKGROUND", nil, -7)
    floor:SetColorTexture(1, 1, 1, 1)
    floor:SetGradient("VERTICAL", CreateColor(0, 0, 0, FLOOR), CreateColor(0, 0, 0, 0))
    floor:SetPoint("BOTTOMLEFT")
    floor:SetPoint("BOTTOMRIGHT")
    floor:SetHeight(200)
end

function view.Build()
    if root then return end
    root = CreateFrame("Frame", nil, UIParent)
    root:SetAllPoints(UIParent)
    root:SetIgnoreParentAlpha(true)
    root:Hide()
    view.root = root
    BuildColumn()
    BuildLine()
    BuildShade()

    -- Over the game's window while it is out of sight: clicks there go nowhere.
    blocker = CreateFrame("Frame", nil, UIParent)
    blocker:SetFrameStrata("MEDIUM")
    blocker:SetFrameLevel(9000)
    blocker:EnableMouse(true)
    blocker:Hide()

    root:SetScript("OnHide", function()
        local block = QuestInfoRewardsFrame
        if block and block:GetParent() == child then Release() end
        blocker:Hide()
        shownAs = nil
        D.HideMark()
    end)
end
