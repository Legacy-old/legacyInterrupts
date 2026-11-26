local _, ns = ...

-- The bar: a handle that is dragged while unlocked, and the icon rows above or below it.
-- Ports: model (View), client (Now, Texture, After), settings() returning the settings table,
-- onRefresh() (optional): what else follows the bar when it redraws.
local Bar = {}
Bar.__index = Bar
ns.Bar = Bar

local Layout, Settings = ns.Layout, ns.Settings

local HANDLE_WIDTH, HANDLE_HEIGHT, GAP = 120, 18, 2

function Bar.New(api, deps)
    local self = setmetatable({
        api = api,
        model = deps.model,
        client = deps.client,
        settings = deps.settings,
        onRefresh = deps.onRefresh,
        icons = {},
        lanes = {},
        laneIcons = {},
        spareLanes = {},
        sinceTick = 0,
        generation = 0,
    }, Bar)
    local frame = api.CreateFrame("Frame", nil, api.UIParent)
    frame:SetSize(HANDLE_WIDTH, HANDLE_HEIGHT)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function()
        if not self.settings().locked then
            frame:StartMoving()
        end
    end)
    frame:SetScript("OnDragStop", function()
        frame:StopMovingOrSizing()
        self:SavePosition()
    end)
    -- Lanes empty themselves when their cooldown has passed; looked at twice a second while any runs.
    frame:SetScript("OnUpdate", function(_, elapsed)
        self.sinceTick = self.sinceTick + elapsed
        if self.lanesRunning and self.sinceTick >= 0.5 then
            self.sinceTick = 0
            self:ExpireLanes()
        end
    end)
    local back = frame:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints(frame)
    back:SetColorTexture(0, 0, 0, 0.5)
    local label = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    label:SetPoint("CENTER", frame, "CENTER", 0, 0)
    label:SetText("LegacyInterrupts")
    self.frame, self.back, self.label = frame, back, label
    self:Place()
    return self
end

function Bar.Events()
    return { "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA" }
end

function Bar:OnEvent()
    self:Refresh()
end

function Bar:Place()
    local position = self.settings().position
    self.frame:ClearAllPoints()
    if position then
        self.frame:SetPoint(position.point, self.api.UIParent, position.relativePoint, position.x, position.y)
    else
        self.frame:SetPoint("CENTER", self.api.UIParent, "CENTER", 0, -120)
    end
end

function Bar:SavePosition()
    local point, _, relativePoint, x, y = self.frame:GetPoint(1)
    if type(point) == "string" and type(x) == "number" and type(y) == "number" then
        self.settings().position = { point = point, relativePoint = relativePoint or point, x = x, y = y }
    end
end

function Bar:ResetPosition()
    self.settings().position = nil
    self:Place()
end

-- The lanes to show (D-18), each { key, interrupt, widths, label }. A lane that stays keeps its
-- icon and whatever it is showing; one that goes gives its icon back for the next new lane.
function Bar:SetLanes(lanes, tolerance)
    local keep = {}
    for _, lane in ipairs(lanes) do
        keep[lane.key] = true
    end
    for key, icon in pairs(self.laneIcons) do
        if not keep[key] then
            icon:Hide()
            table.insert(self.spareLanes, icon)
            self.laneIcons[key] = nil
        end
    end
    for _, lane in ipairs(lanes) do
        local icon = self.laneIcons[lane.key]
        if not icon then
            icon = table.remove(self.spareLanes) or ns.BarLane.New(self.api, self.frame, Settings.UNUSED_ALPHA)
            icon:Assign({
                texture = self.client:Texture(lane.interrupt.ids[1]),
                duration = lane.interrupt.cooldown,
                widths = lane.widths,
                tolerance = tolerance,
                name = lane.label,
            })
            self.laneIcons[lane.key] = icon
        else
            icon:SetName(lane.label)
        end
    end
    self.lanes = lanes
    self:Refresh()
end

-- An enemy cast line: its width goes to every lane, and the client lights the one it belongs to.
function Bar:FeedLanes(width, at)
    for _, lane in ipairs(self.lanes) do
        self.laneIcons[lane.key]:Feed(width, at)
    end
    self.lanesRunning = #self.lanes > 0
end

function Bar:ExpireLanes()
    local now, running = self.client:Now(), false
    for _, icon in pairs(self.laneIcons) do
        running = icon:Expire(now) or running
    end
    self.lanesRunning = running
end

function Bar:IconAt(index)
    if not self.icons[index] then
        self.icons[index] = ns.BarIcon.New(self.api, self.frame)
    end
    return self.icons[index]
end

-- Redraws from the model, and comes back by itself when the next cooldown ends.
function Bar:Refresh()
    local settings = self.settings()
    local view = self.model:View()
    local unlocked = not settings.locked
    self.frame:SetShown(view.visible)
    self.frame:EnableMouse(unlocked)
    self.back:SetShown(unlocked)
    self.label:SetShown(unlocked)

    -- Lanes first, in their fixed order, then what the model knows is on cooldown.
    local laneCount = view.visible and #self.lanes or 0
    local count = view.visible and #view.icons or 0
    local positions = Layout.Positions(laneCount + count, settings)
    local direction = settings.growUp and 1 or -1
    local firstRow = (HANDLE_HEIGHT / 2 + GAP + settings.size / 2) * direction
    for index = 1, laneCount do
        local position = positions[index]
        local dim = settings.showUnused and Settings.UNUSED_ALPHA or 0
        self.laneIcons[self.lanes[index].key]:Place(position.x, position.y + firstRow, settings.size, dim)
    end
    if not view.visible then
        for _, icon in pairs(self.laneIcons) do
            icon:Hide()
        end
    end
    for index = 1, count do
        local icon = view.icons[index]
        local position = positions[laneCount + index]
        self:IconAt(index):Draw({
            x = position.x,
            y = position.y + firstRow,
            size = settings.size,
            texture = self.client:Texture(icon.interrupt.ids[1]),
            alpha = icon.startedAt and 1 or Settings.UNUSED_ALPHA,
            name = icon.name,
            startedAt = icon.startedAt,
            duration = icon.duration,
        })
    end
    for index = count + 1, #self.icons do
        self.icons[index]:Hide()
    end

    if self.onRefresh then
        self.onRefresh()
    end
    self.generation = self.generation + 1
    if view.nextExpiry then
        local generation = self.generation
        self.client:After(math.max(0, view.nextExpiry - self.client:Now()) + 0.05, function()
            if generation == self.generation then
                self:Refresh()
            end
        end)
    end
end
