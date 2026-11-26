local _, ns = ...

-- Minimap button (D-25): a round button on the minimap edge, as in LegacySummoner. Left click opens
-- the options, right click locks or unlocks the bar, shift + left click shows sample icons, drag
-- moves it around the edge. Its tooltip says how the addon is doing. The angle (degrees,
-- counter-clockwise from the east) is saved in `saved.minimapAngle`. A plain, non-secure button.
-- Ports: api (CreateFrame, Minimap, GetCursorPosition, GameTooltip, IsShiftKeyDown; each checked).
-- deps: settings(), saved (LegacyInterruptsDB), icon (a texture), version, status() -> lines,
-- openOptions() -> ok, toggleLock(), test(), output(message).
local MinimapButton = {}
MinimapButton.__index = MinimapButton
ns.MinimapButton = MinimapButton

local DEFAULT_ANGLE = 205 -- lower left, beside where the stock minimap buttons start
local FALLBACK_RADIUS = 70 -- half of the default 140 pixel minimap
local EDGE_GAP = 5 -- the button centre sits this far outside the minimap's circle
local OPTIONS_HINT = "Open the options from the game menu: Options > AddOns > LegacyInterrupts."
local atan2 = math.atan2 or math.atan

-- A saved angle when it is a usable number, else the default.
function MinimapButton.ValidAngle(value)
    if type(value) == "number" and value == value and value > -math.huge and value < math.huge then
        return value
    end
    return DEFAULT_ANGLE
end

-- Offset of the button centre from the minimap centre for an angle in degrees.
function MinimapButton.Offset(angle, radius)
    local radians = math.rad(angle)
    return math.cos(radians) * radius, math.sin(radians) * radius
end

-- Angle in degrees, 0 up to 360, of the direction (dx, dy).
function MinimapButton.AngleOf(dx, dy)
    return math.deg(atan2(dy, dx)) % 360
end

local function has(object, method)
    return type(object) == "table" and type(object[method]) == "function"
end

function MinimapButton.New(api, deps)
    local self = setmetatable({ api = api, deps = deps }, MinimapButton)
    local saved = type(deps.saved) == "table" and deps.saved or {}
    self.saved = saved
    self.angle = MinimapButton.ValidAngle(saved.minimapAngle)
    if type(api.CreateFrame) == "function" and type(api.Minimap) == "table" then
        self:Build()
        self:Refresh()
    end
    return self
end

function MinimapButton:Radius()
    local minimap = self.api.Minimap
    local width = has(minimap, "GetWidth") and minimap:GetWidth()
    return (type(width) == "number" and width > 0 and width / 2 or FALLBACK_RADIUS) + EDGE_GAP
end

-- Puts the button on the minimap edge at the current angle.
function MinimapButton:Place()
    local x, y = MinimapButton.Offset(self.angle, self:Radius())
    self.button:ClearAllPoints()
    self.button:SetPoint("CENTER", self.api.Minimap, "CENTER", x, y)
end

-- While dragging: the angle from the minimap centre to the cursor.
function MinimapButton:Follow()
    local api, minimap = self.api, self.api.Minimap
    if type(api.GetCursorPosition) ~= "function" or not has(minimap, "GetCenter") then
        return
    end
    local centerX, centerY = minimap:GetCenter()
    local cursorX, cursorY = api.GetCursorPosition()
    if type(centerX) ~= "number" or type(centerY) ~= "number" then
        return
    end
    if type(cursorX) ~= "number" or type(cursorY) ~= "number" then
        return
    end
    local scale = has(minimap, "GetEffectiveScale") and minimap:GetEffectiveScale()
    if type(scale) ~= "number" or scale <= 0 then
        scale = 1
    end
    self.angle = MinimapButton.AngleOf(cursorX / scale - centerX, cursorY / scale - centerY)
    self:Place()
end

function MinimapButton:Click(mouseButton)
    local deps, api = self.deps, self.api
    if mouseButton == "RightButton" then
        deps.toggleLock()
    elseif type(api.IsShiftKeyDown) == "function" and api.IsShiftKeyDown() then
        deps.test()
    elseif not deps.openOptions() then
        deps.output(OPTIONS_HINT)
    end
    if self.hovered then
        self:ShowTooltip() -- the status lines may have changed
    end
end

function MinimapButton:ShowTooltip()
    local tooltip = self.api.GameTooltip
    if not (has(tooltip, "SetOwner") and has(tooltip, "SetText") and has(tooltip, "AddLine")) then
        return
    end
    tooltip:SetOwner(self.button, "ANCHOR_LEFT")
    tooltip:SetText("LegacyInterrupts " .. tostring(self.deps.version))
    for _, line in ipairs(self.deps.status()) do
        -- { text, good }: green when all is well, yellow when the player should know.
        tooltip:AddLine(line[1], line[2] and 0.4 or 1, line[2] and 1 or 0.82, line[2] and 0.4 or 0)
    end
    tooltip:AddLine(" ")
    tooltip:AddLine("Left-click: options", 1, 1, 1)
    tooltip:AddLine("Right-click: lock or unlock the bar", 1, 1, 1)
    tooltip:AddLine("Shift + left-click: sample icons", 1, 1, 1)
    tooltip:AddLine("Drag: move this button", 1, 1, 1)
    tooltip:Show()
end

function MinimapButton:HideTooltip()
    local tooltip = self.api.GameTooltip
    if has(tooltip, "Hide") then
        tooltip:Hide()
    end
end

function MinimapButton:Build()
    local button = self.api.CreateFrame("Button", "LegacyInterruptsMinimapButton", self.api.Minimap)
    self.button = button
    button:SetSize(31, 31)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(8)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:RegisterForDrag("LeftButton")
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local background = button:CreateTexture(nil, "BACKGROUND")
    background:SetSize(20, 20)
    background:SetPoint("TOPLEFT", button, "TOPLEFT", 7, -5)
    background:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetSize(20, 20)
    icon:SetPoint("TOPLEFT", button, "TOPLEFT", 7, -5)
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    icon:SetTexture(self.deps.icon)
    self.icon = icon
    local border = button:CreateTexture(nil, "OVERLAY")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT", button, "TOPLEFT", 0, 0)
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

    button:SetScript("OnClick", function(_, mouseButton)
        self:Click(mouseButton)
    end)
    button:SetScript("OnEnter", function()
        self.hovered = true
        self:ShowTooltip()
    end)
    button:SetScript("OnLeave", function()
        self.hovered = false
        self:HideTooltip()
    end)
    button:SetScript("OnDragStart", function()
        self:HideTooltip()
        button:SetScript("OnUpdate", function()
            self:Follow()
        end)
    end)
    button:SetScript("OnDragStop", function()
        button:SetScript("OnUpdate", nil)
        self.saved.minimapAngle = self.angle
    end)
    -- Hidden mid-drag (setting switched off), OnDragStop may never come: stop following the cursor.
    button:SetScript("OnHide", function()
        button:SetScript("OnUpdate", nil)
    end)
    self:Place()
end

-- Shows or hides the button as the settings say; does nothing when it could not be built.
function MinimapButton:Refresh()
    if self.button then
        self.button:SetShown(self.deps.settings().minimap ~= false)
    end
end
