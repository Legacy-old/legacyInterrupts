local _, ns = ...

-- Options panel. Registered in the game's Settings window (Options > AddOns > LegacyInterrupts) when
-- the client offers the canvas Settings API; otherwise it is a standalone movable window. Every edit
-- goes through ns.Settings and is saved at once, so the panel and `/li` behave the same.
-- Ports: settings() returning the settings table, catalog (the interrupts), client (SpellName),
-- actions { changed(), test(casters), clear(), resetPosition() }.
local Options = {}
Options.__index = Options
ns.Options = Options

local Settings, Widgets = ns.Settings, ns.OptionWidgets

local TITLE = "LegacyInterrupts"
local FRAME_NAME = "LegacyInterruptsOptionsPanel" -- named so Escape can close the standalone window
local WIDTH, HEIGHT = 560, 588
local LEFT, ROW = 16, 28
local NUMBERS = { "size", "columns", "padding" }
local BAR_SWITCHES = { "grow", "unused", "locked", "feed" }
local ZONE_SWITCHES = { "world", "bg" }

function Options.New(api, deps)
    local self = setmetatable({
        api = api,
        settings = deps.settings,
        catalog = deps.catalog,
        client = deps.client,
        actions = deps.actions,
        boxes = {},
        sliders = {},
        choices = {},
        checks = {},
        spells = {},
        buttons = {},
    }, Options)
    self:Build()
    self:Register()
    return self
end

-- A saved edit: the bar follows at once and the panel shows what is now stored.
function Options:Changed(ok, message)
    self.status:SetText(ok == false and message or "")
    self.actions.changed()
    self:Refresh()
end

function Options:Heading(text, y)
    Widgets.Text(self.frame, "GameFontNormal", text):SetPoint("TOPLEFT", LEFT, y)
    return y - 22
end

function Options:Switches(words, y)
    for _, word in ipairs(words) do
        local check = Widgets.Check(self.api, self.frame, Settings.Option(word).label, function(checked)
            local option = Settings.Option(word)
            self:Changed(Settings.Set(self.settings(), word, checked and option.on or option.off))
        end)
        check:SetPoint("TOPLEFT", LEFT, y)
        self.checks[word] = check
        y = y - ROW
    end
    return y
end

-- A setting with a few choices: its label, then a menu.
function Options:ChoiceRow(word, y)
    local option = Settings.Option(word)
    Widgets.Text(self.frame, "GameFontHighlight", option.label):SetPoint("TOPLEFT", LEFT + 4, y - 6)
    local widget, refresh = Widgets.Choice(self.api, self.frame, option.choices, option.choiceLabels, function()
        return self.settings()[option.key]
    end, function(choice)
        self:Changed(Settings.Set(self.settings(), word, choice))
    end)
    widget:SetPoint("TOPLEFT", 190, y)
    self.choices[word] = { widget = widget, refresh = refresh }
    return y - ROW
end

function Options:Build()
    local api = self.api
    local frame = api.CreateFrame("Frame", FRAME_NAME, api.UIParent)
    frame:Hide()
    frame:SetSize(WIDTH, HEIGHT)
    self.frame = frame

    Widgets.Text(frame, "GameFontNormalLarge", TITLE):SetPoint("TOPLEFT", LEFT, -16)
    self.status = Widgets.Text(frame, "GameFontRedSmall", "")
    self.status:SetPoint("TOPLEFT", 200, -20)

    local y = self:Heading("Bar", -48)
    for _, word in ipairs(NUMBERS) do
        local option = Settings.Option(word)
        local slider, box = Widgets.Slider(api, frame, option.label, option.min, option.max, function(number)
            -- Refresh moves the slider too; only a real change is an edit.
            if tostring(number) ~= Settings.Get(self.settings(), word) then
                self:Changed(Settings.Set(self.settings(), word, tostring(number)))
            end
        end, function(text)
            self:Changed(Settings.Set(self.settings(), word, text))
        end, function()
            self:Refresh()
        end)
        slider:SetPoint("TOPLEFT", LEFT + 8, y - 4)
        self.sliders[word], self.boxes[word] = slider, box
        y = y - ROW
    end
    local switchesTop = y
    y = self:Switches(BAR_SWITCHES, y)
    -- Beside "Lock the bar" (the third switch), so the panel does not grow.
    self:Switches({ "minimap" }, switchesTop)
    self.checks.minimap:SetPoint("TOPLEFT", LEFT + 300, switchesTop - 2 * ROW)
    y = self:ChoiceRow("names", y) - 12

    y = self:Heading("Show the bar", y)
    for index, word in ipairs(ZONE_SWITCHES) do
        self:Switches({ word }, y)
        self.checks[word]:SetPoint("TOPLEFT", LEFT + (index - 1) * 260, y)
    end
    y = y - ROW - 12

    y = self:Heading("Interrupts on the bar", y)
    y = self:ChoiceRow("track", y) - 4
    for index, interrupt in ipairs(self.catalog) do
        local label = self.client:SpellName(interrupt.ids[1]) or interrupt.name
        local check = Widgets.Check(api, frame, label, function(checked)
            Settings.SetTracked(self.settings(), interrupt.key, checked)
            self:Changed(true)
        end)
        local column, row = (index - 1) % 2, math.floor((index - 1) / 2)
        check:SetPoint("TOPLEFT", LEFT + column * 260, y - row * ROW)
        self.spells[interrupt.key] = check
    end
    y = y - math.ceil(#self.catalog / 2) * ROW - 16

    local x = LEFT
    for _, entry in ipairs({
        {
            "test",
            "Test",
            90,
            function()
                self.actions.test(1)
            end,
        },
        {
            "testTwo",
            "Test, two of each",
            150,
            function()
                self.actions.test(2)
            end,
        },
        {
            "clear",
            "Clear",
            90,
            function()
                self.actions.clear()
            end,
        },
        {
            "reset",
            "Reset position",
            130,
            function()
                self.actions.resetPosition()
            end,
        },
    }) do
        local button = Widgets.Button(api, frame, entry[2], entry[3], entry[4])
        button:SetPoint("TOPLEFT", x, y)
        self.buttons[entry[1]] = button
        x = x + entry[3] + 8
    end

    frame:SetScript("OnShow", function()
        self.status:SetText("")
        self:Refresh()
    end)
end

-- Shows the stored settings in the controls.
function Options:Refresh()
    local settings = self.settings()
    for word, box in pairs(self.boxes) do
        box:SetText(Settings.Get(settings, word))
    end
    for word, check in pairs(self.checks) do
        check:SetChecked(Settings.Get(settings, word) == Settings.Option(word).on)
    end
    for key, check in pairs(self.spells) do
        check:SetChecked(Settings.IsTracked(settings, key))
    end
    for word, slider in pairs(self.sliders) do
        slider:SetValue(tonumber(Settings.Get(settings, word)))
    end
    for _, choice in pairs(self.choices) do
        choice.refresh()
    end
end

function Options:Register()
    local api, frame = self.api, self.frame
    local settingsApi = api.Settings
    if
        type(settingsApi) == "table"
        and type(settingsApi.RegisterCanvasLayoutCategory) == "function"
        and type(settingsApi.RegisterAddOnCategory) == "function"
    then
        -- The canvas layout calls these on the panel frame; edits are already saved as they happen.
        frame.OnCommit = function() end
        frame.OnDefault = function() end
        frame.OnRefresh = function()
            self:Refresh()
        end
        self.category = settingsApi.RegisterCanvasLayoutCategory(frame, TITLE)
        settingsApi.RegisterAddOnCategory(self.category)
        return
    end

    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    local background = frame:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints()
    background:SetColorTexture(0, 0, 0, 0.85)
    local close = api.CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -2, -2)
    if type(api.UISpecialFrames) == "table" then
        table.insert(api.UISpecialFrames, FRAME_NAME)
    end
end

-- Returns false when the panel was registered but the client offers no way to open it directly.
function Options:Open()
    if not self.category then
        self.frame:Show()
        return true
    end
    local open = self.api.Settings.OpenToCategory
    if type(open) ~= "function" then
        return false
    end
    local category = self.category
    open(type(category.GetID) == "function" and category:GetID() or category.ID)
    return true
end
