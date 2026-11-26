local _, ns = ...

-- The text feed (D-15): under the bar's handle (above it when rows grow down), one row per enemy
-- instant: how long ago, then the combat log line as the client draws it. The line's text may be
-- secret, so it goes straight to the font string; the addon never learns who cast what.
-- It is also a display of the log feed (IsOpen, PushLine, DropLine).
-- Ports: lines (Add, Remove, Clear, Active), client (Now), settings(), keepLines(), anchor (the bar's handle).
local FeedList = {}
FeedList.__index = FeedList
ns.FeedList = FeedList

local ROW_HEIGHT, WIDTH, AGE_WIDTH, GAP = 14, 330, 30, 4
local TICK = 0.25

function FeedList.New(api, deps)
    local self = setmetatable({
        lines = deps.lines,
        client = deps.client,
        settings = deps.settings,
        keepLines = deps.keepLines,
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
    return self
end

-- The game stops sending log lines when its own Combat Log tab is closed; these are the moments we
-- ask for them again.
function FeedList.Events()
    return { "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_DISABLED", "PLAYER_TARGET_CHANGED" }
end

function FeedList:OnEvent()
    if self:IsOpen() then
        self.keepLines()
    end
end

function FeedList:IsOpen()
    return self.settings().feed == true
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
    local active = settings.feed and self.lines:Active(now, settings.feedSeconds, settings.feedRows) or {}
    local frame = self.frame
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
            row.age:SetText(math.floor(now - entry.at) .. "s")
            row.text:SetText(entry.text) -- possibly secret: straight to the widget
        else
            row.age:SetText("")
            row.text:SetText("")
        end
    end
end
