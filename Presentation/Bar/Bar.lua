local _, ns = ...

-- The bar: a handle that is dragged while unlocked, and the icon rows above or below it.
-- Ports: model (View), client (Now, Texture, After: true when it will call back), settings() returning the settings table,
-- onRefresh() (optional): what else follows the bar when it redraws.
local Bar = {}
Bar.__index = Bar
ns.Bar = Bar

local Layout, Settings = ns.Layout, ns.Settings

local HANDLE_WIDTH, HANDLE_HEIGHT, GAP = 120, 18, 2
local FIRST, STEP = 2, 2 -- new lane icons made at once, and per frame after that (D-32)

function Bar.New(api, deps)
    local self = setmetatable({
        api = api,
        model = deps.model,
        client = deps.client,
        settings = deps.settings,
        onRefresh = deps.onRefresh,
        fonts = deps.fonts or 1,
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
    -- `onTick(now)` (optional, set after it is made) is called every frame the bar is shown.
    frame:SetScript("OnUpdate", function(_, elapsed)
        if self.onTick then
            self.onTick(self.client:Now())
        end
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
    -- A lane whose enemy is no longer targeted or focused stays while a cooldown may still be
    -- running on it (D-22): it "lingers" after the wanted lanes, gets no further lines, and goes
    -- when its last place has run out.
    local now, shown = self.client:Now(), {}
    for _, old in ipairs(self.lanes) do
        if not keep[old.key] then
            if self.laneIcons[old.key]:Expire(now) then
                shown[#shown + 1] = { key = old.key, lingering = true }
                self.lanesRunning = true
            else
                self:FreeLane(old.key)
            end
        end
    end
    self.wanted, self.tolerance = lanes, tolerance
    self:BuildLanes(shown, FIRST)
end

-- Gives the wanted lanes their icons, in order, and shows those that have one, then the lingering
-- lanes of `lingering` (other entries in it are ignored). A spare icon is used at once. Making a
-- new one costs a few hundred frames, so at most `budget` are made now and the rest a few per
-- frame (D-32): until then a lane is not on the bar and gets no line. A newer list simply replaces
-- the wanted one, so a step never builds a lane nobody wants. Without a timer all are made now.
function Bar:BuildLanes(lingering, budget)
    local shown, waiting = {}, false
    for _, lane in ipairs(self.wanted) do
        local icon = self.laneIcons[lane.key]
        if icon then
            icon:SetName(lane.label)
        else
            icon = table.remove(self.spareLanes)
            if not icon and budget > 0 then
                budget = budget - 1
                icon = ns.BarLane.New(self.api, self.frame, Settings.UNUSED_ALPHA, self.fonts)
            end
            if icon then
                icon:Assign({
                    texture = self.client:Texture(lane.interrupt.ids[1]),
                    duration = lane.interrupt.cooldown,
                    signatures = lane.signatures,
                    tolerance = self.tolerance,
                    name = lane.label,
                })
                self.laneIcons[lane.key] = icon
            end
        end
        if icon then
            shown[#shown + 1] = lane
        else
            waiting = true
        end
    end
    for _, lane in ipairs(lingering) do
        if lane.lingering then
            shown[#shown + 1] = lane
        end
    end
    self.lanes = shown
    if waiting and not self.building then
        self.building = self.client:After(0, function()
            self.building = false
            self:BuildLanes(self.lanes, STEP)
        end)
        if not self.building then
            return self:BuildLanes(self.lanes, math.huge)
        end
    end
    self:Refresh()
end

-- The fonts lines are measured in changed (D-34): every lane goes, with what it shows, since its
-- cells hold ranges and widths in the old fonts. `fonts` is how many each cell answers to now; an
-- icon made for another number is never used again. SetLanes then gives the lanes back.
function Bar:Reset(fonts)
    for key in pairs(self.laneIcons) do
        self:FreeLane(key)
    end
    if fonts ~= self.fonts then
        self.spareLanes, self.fonts = {}, fonts
    end
    self.lanes, self.wanted, self.lanesRunning = {}, {}, false
end

function Bar:FreeLane(key)
    local icon = self.laneIcons[key]
    icon:Hide()
    table.insert(self.spareLanes, icon)
    self.laneIcons[key] = nil
end

-- An enemy cast line: its width goes to every wanted lane, and the client lights the one it belongs
-- to. A lingering lane is left as it is, so nothing can push its running icon out.
function Bar:FeedLanes(widths, at)
    for _, lane in ipairs(self.lanes) do
        if not lane.lingering then
            self.laneIcons[lane.key]:Feed(widths, at)
            self.lanesRunning = true
        end
    end
end

function Bar:ExpireLanes()
    local now, running, gone = self.client:Now(), false, false
    for index = #self.lanes, 1, -1 do
        local lane = self.lanes[index]
        if self.laneIcons[lane.key]:Expire(now) then
            running = true
        elseif lane.lingering then
            self:FreeLane(lane.key)
            table.remove(self.lanes, index)
            gone = true
        end
    end
    self.lanesRunning = running
    if gone then
        self:Refresh()
    end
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
        local lane = self.lanes[index]
        local dim = settings.showUnused and not lane.lingering and Settings.UNUSED_ALPHA or 0
        self.laneIcons[lane.key]:Place(position.x, position.y + firstRow, settings.size, dim)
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
