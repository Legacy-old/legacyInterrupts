local _, ns = ...

-- The prototype window (`/li proto`, D-11, D-12): the last casts of the watched units, and below
-- them the last combat log lines, newest on top. Built on first use, since it holds a few hundred frames.
-- Ports: client (NameOf, TextureOf, Now, IsSecret), catalog, texture(id), actions { test(), shown(open), mark(note) }.
local Panel = {}
Panel.__index = Panel
ns.SealedPanel = Panel

local LogLines = ns.SealedLogLines

-- Button text and the note it writes: the three cases a duel has to show.
Panel.MARKS = {
    { "Landed on a cast", "interrupt landed on my cast" },
    { "Hit me, no cast", "interrupt used on me while I was not casting" },
    { "Used on nothing", "interrupt used with nothing to hit" },
}

local ROWS, ROW_HEIGHT = 6, 44
local WIDTH = 420
local TICK = 0.5

function Panel.New(api, deps)
    return setmetatable({
        api = api,
        deps = deps,
        probe = deps.probe,
        rows = {},
        entries = {},
        sinceTick = 0,
    }, Panel)
end

local function heading(frame, text, y)
    local label = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    label:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, y)
    label:SetText(text)
end

function Panel:Build()
    local api = self.api
    local logTop = -46 - ROWS * ROW_HEIGHT - 22
    local frame = api.CreateFrame("Frame", "LegacyInterruptsPrototype", api.UIParent)
    frame:SetSize(WIDTH, -logTop + LogLines.COUNT * LogLines.LINE_HEIGHT + 68)
    frame:SetPoint("CENTER", api.UIParent, "CENTER", 260, 0)
    frame:SetFrameStrata("MEDIUM")
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    local back = frame:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints(frame)
    back:SetColorTexture(0, 0, 0, 0.8)

    local title = frame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    title:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, -10)
    title:SetText("Sealed id prototype")
    heading(frame, "cast     interrupt?     target, focus and enemy nameplates", -28)
    for index = 1, ROWS do
        self.rows[index] = ns.SealedRow.New(api, frame, -46 - (index - 1) * ROW_HEIGHT, self.deps)
    end
    heading(frame, "Enemy instants from the combat log (/li log on sets it up)", logTop + 16)
    self.log = LogLines.New(frame, logTop, WIDTH - 24, api, self.deps.texture, self.probe:Fonts())
    self.matchNote = frame:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    self.matchNote:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 210, 14)

    local function button(text, width, x, onClick, y)
        local widget = api.CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
        widget:SetSize(width, 22)
        widget:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", x, y or 8)
        widget:SetText(text)
        widget:SetScript("OnClick", onClick)
        return widget
    end
    self.testButton = button("Test next", 100, 12, function()
        self.deps.actions.test()
    end)
    self.clearButton = button("Clear", 80, 120, function()
        self:Clear()
    end)
    -- Notes for the recording (`/li probe`), one click each, so nothing has to be typed mid-fight.
    self.markButtons = {}
    for index, note in ipairs(Panel.MARKS) do
        self.markButtons[index] = button(note[1], 126, 12 + (index - 1) * 132, function()
            self.deps.actions.mark(note[2])
        end, 36)
    end
    local close = api.CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -2, -2)

    -- Opening and closing by any route (command, close button) tells the addon, which keeps the
    -- game's combat log lines coming while the window is open.
    frame:SetScript("OnShow", function()
        self.deps.actions.shown(true)
    end)
    frame:SetScript("OnHide", function()
        self.deps.actions.shown(false)
    end)
    frame:SetScript("OnUpdate", function(_, elapsed)
        self:Elapsed(elapsed)
    end)
    frame:Hide()
    self.frame = frame
end

-- The ages under the log lines move on twice a second.
function Panel:Elapsed(elapsed)
    self.sinceTick = self.sinceTick + elapsed
    if self.sinceTick >= TICK then
        self.sinceTick = 0
        self.log:Tick(self.deps.client:Now())
    end
end

function Panel:IsOpen()
    return self.frame ~= nil and self.frame:IsShown()
end

function Panel:Toggle()
    if not self.frame then
        self:Build()
    end
    self.frame:SetShown(not self.frame:IsShown())
    return self:IsOpen()
end

-- Newest on top: every row is redrawn from the kept entries, so each row's cells are fed again.
function Panel:Draw()
    for index, row in ipairs(self.rows) do
        if self.entries[index] then
            row:Show(self.entries[index])
        else
            row:Clear()
        end
    end
end

function Panel:Push(entry)
    if not self.frame then
        return
    end
    table.insert(self.entries, 1, entry)
    self.entries[ROWS + 1] = nil
    self:Draw()
end

function Panel:PushLine(entry)
    if self.frame then
        self.log:Push(entry)
    end
end

-- Width matching (D-16).
function Panel:Measure(text)
    return self.probe:Measure(text)
end

function Panel:SetCandidates(candidates, clashes)
    if not self.frame then
        return
    end
    self.log:SetCandidates(candidates, ns.Candidates.TOLERANCE, self.deps.client:Now())
    local shown = math.min(#candidates, ns.SealedWidthMatch.POOL)
    self.matchNote:SetText("width match: " .. shown .. " candidates, " .. clashes .. " alike")
end

function Panel:DropLine(entry)
    if self.frame then
        self.log:Remove(entry, self.deps.client:Now())
    end
end

-- The fonts lines are measured in changed (D-34): the log lines on show go, and their squares are
-- made again when the number of fonts differs. The candidates come back with WidthWatch:Rebuild.
function Panel:Refonts(fonts)
    if self.frame then
        self.log:Refonts(fonts, self.deps.client:Now())
        self.matchNote:SetText("")
    end
end

function Panel:Clear()
    self.entries = {}
    self:Draw()
    self.log:Clear(self.deps.client:Now())
end
