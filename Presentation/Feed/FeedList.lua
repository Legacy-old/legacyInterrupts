local _, ns = ...

-- The text feed (D-15): under the bar's handle (above it when rows grow down), one row per enemy
-- instant: how long ago, then the combat log line as the client draws it. The line's text may be
-- secret, so it goes straight to the font string; the addon never learns who cast what.
-- It is also a display of the log feed (IsOpen, PushLine, DropLine).
-- Ports: lines (Add, Remove, Clear, Active), client (Now), settings(), keepLines(), anchor (the bar's
-- handle), health() ("other" when the combat log is on a filter that is not ours), fix() (picks ours
-- again, by a reload), notice (optional: Warning() -> text or nil, shown the same way, D-34).
local FeedList = {}
FeedList.__index = FeedList
ns.FeedList = FeedList

local ROW_HEIGHT, WIDTH, AGE_WIDTH, GAP = 14, 330, 30, 4
local TICK = 0.25
-- Shown instead of the feed while another combat log filter is picked: short enough for a row each,
-- with a button under them that puts it right.
local WARNING = { "Enemy casts are not seen: wrong combat log filter.", "Click Interrupts above the Combat Log, or:" }
local FIX_LABEL, FIX_WIDTH, FIX_HEIGHT = "Fix (reloads)", 110, 20

function FeedList.New(api, deps)
    local self = setmetatable({
        lines = deps.lines,
        client = deps.client,
        settings = deps.settings,
        keepLines = deps.keepLines,
        health = deps.health,
        fix = deps.fix,
        notice = deps.notice,
        anchor = deps.anchor,
        rows = {},
        sinceTick = 0,
    }, FeedList)
    local frame = api.CreateFrame("Frame", nil, deps.anchor)
    frame:SetSize(WIDTH, ROW_HEIGHT)
    frame:SetScript("OnUpdate", function(_, elapsed)
        self.sinceTick = self.sinceTick + elapsed
        if self.sinceTick >= TICK then
            self.sinceTick = 0
            self:Refresh()
        end
    end)
    frame:Hide()
    self.frame = frame
    -- The way out of the warning. A click is the player's own, so the reload is theirs.
    local button = api.CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    button:SetSize(FIX_WIDTH, FIX_HEIGHT)
    button:SetText(FIX_LABEL)
    button:SetScript("OnClick", function()
        if self.fix then
            self.fix()
        end
    end)
    button:Hide()
    self.fixButton = button
    return self
end

-- The game stops sending log lines when its own Combat Log tab is closed; these are the moments we
-- ask for them again.
function FeedList.Events()
    return { "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_DISABLED", "PLAYER_TARGET_CHANGED" }
end

-- The same moments are when we look whether the player has picked another combat log filter: then
-- nothing can come, and an empty feed would look like "no enemy cast anything".
function FeedList:OnEvent()
    self.keepLines()
    self.warn = self.health() == "other"
    self:Refresh()
end

function FeedList:IsOpen()
    return self.settings().feedText == true
end

function FeedList:PushLine(entry)
    if self:IsOpen() then
        self.lines:Add(entry)
        self:Refresh()
    end
end

function FeedList:DropLine(entry)
    if self.lines:Remove(entry) then
        self:Refresh()
    end
end

function FeedList:Clear()
    self.lines:Clear()
    self:Refresh()
end

-- Three made-up lines, to see where the feed sits and how it reads.
function FeedList:Test()
    local now = self.client:Now()
    self.lines:Add({ text = "[Test 1] cast Pummel.", at = now - 9 })
    self.lines:Add({ text = "[Test 2] cast Kick [You].", at = now - 4 })
    self.lines:Add({ text = "[Test 1] cast Counterspell [You].", at = now })
    self:Refresh()
end

function FeedList:RowAt(index)
    if not self.rows[index] then
        local age = self.frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        age:SetWidth(AGE_WIDTH)
        age:SetJustifyH("RIGHT")
        local text = self.frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        text:SetWidth(WIDTH - AGE_WIDTH - GAP)
        text:SetJustifyH("LEFT")
        text:SetWordWrap(false)
        text:SetPoint("LEFT", age, "RIGHT", GAP, 0)
        self.rows[index] = { age = age, text = text }
    end
    return self.rows[index]
end

function FeedList:Refresh()
    local settings = self.settings()
    local now = self.client:Now()
    local active = settings.feedText and self.lines:Active(now, settings.feedSeconds, settings.feedRows) or {}
    local frame = self.frame
    local notice = self.notice and self.notice:Warning()
    local warning = #active == 0 and (self.warn or notice ~= nil)
    if warning then
        active = {}
        if notice then
            active[1] = { text = notice, warning = true }
        end
        if self.warn then
            active[#active + 1] = { text = WARNING[1], warning = true }
            active[#active + 1] = { text = WARNING[2], warning = true }
        end
    end
    self.fixButton:SetShown(warning == true and self.warn == true)
    frame:SetShown(#active > 0)
    if #active == 0 then
        for _, row in ipairs(self.rows) do
            row.age:SetText("")
            row.text:SetText("")
        end
        return
    end
    -- Away from the icons: below the handle when rows grow up, above it when they grow down.
    local below = settings.growUp
    frame:ClearAllPoints()
    if below then
        frame:SetPoint("TOP", self.anchor, "BOTTOM", 0, -GAP)
    else
        frame:SetPoint("BOTTOM", self.anchor, "TOP", 0, GAP)
    end
    frame:SetSize(WIDTH, #active * ROW_HEIGHT)
    self.fixButton:ClearAllPoints()
    if below then
        self.fixButton:SetPoint("TOP", frame, "BOTTOM", 0, -GAP)
    else
        self.fixButton:SetPoint("BOTTOM", frame, "TOP", 0, GAP)
    end
    for index = 1, math.max(#active, #self.rows) do
        local row = self:RowAt(index)
        local entry = active[index]
        if entry then
            local offset = (index - 1) * ROW_HEIGHT
            row.age:ClearAllPoints()
            if below then
                row.age:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -offset)
            else
                row.age:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, offset)
            end
            row.age:SetText(entry.warning and "" or (math.floor(now - entry.at) .. "s"))
            row.text:SetTextColor(1, entry.warning and 0.82 or 1, entry.warning and 0 or 1)
            row.text:SetText(entry.text) -- possibly secret: straight to the widget
        else
            row.age:SetText("")
            row.text:SetText("")
        end
    end
end
