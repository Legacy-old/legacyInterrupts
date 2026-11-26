local _, ns = ...

-- The controls of the options panel, built from the client's own templates so they look and behave
-- like the game's (mouse, keyboard and controller). Each takes `api` and the panel frame.
local Widgets = {}
ns.OptionWidgets = Widgets

function Widgets.Text(parent, template, text)
    local label = parent:CreateFontString(nil, "ARTWORK", template)
    label:SetJustifyH("LEFT")
    label:SetText(text)
    return label
end

-- A check box with its label to the right. onChange(checked).
function Widgets.Check(api, parent, text, onChange)
    local check = api.CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    Widgets.Text(parent, "GameFontHighlight", text):SetPoint("LEFT", check, "RIGHT", 4, 0)
    check:SetScript("OnClick", function(button)
        onChange(button:GetChecked() and true or false)
    end)
    return check
end

function Widgets.Button(api, parent, text, width, onClick)
    local button = api.CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    button:SetSize(width, 22)
    button:SetText(text)
    button:SetScript("OnClick", onClick)
    return button
end

local SLIDER_WIDTH = 180
local THUMB = "Interface\\Buttons\\UI-SliderBar-Button-Horizontal"

-- A number: a slider in whole steps, a box to type the number in (Enter saves, Escape or leaving the
-- box puts the value back), then the label. The slider is built without a template, as in the
-- maintainer's Absorb addon, where it is known to work on this client.
-- onChange(number) runs when the slider moves; onText(text) when a number is entered; onCancel() redraws.
-- Returns the slider (the row's anchor) and the box.
function Widgets.Slider(api, parent, text, min, max, onChange, onText, onCancel)
    local slider = api.CreateFrame("Slider", nil, parent)
    slider:SetSize(SLIDER_WIDTH, 16)
    slider:SetOrientation("HORIZONTAL")
    slider:SetMinMaxValues(min, max)
    slider:SetValueStep(1)
    if type(slider.SetObeyStepOnDrag) == "function" then
        slider:SetObeyStepOnDrag(true)
    end
    local track = slider:CreateTexture(nil, "BACKGROUND")
    track:SetPoint("LEFT", slider, "LEFT", 0, 0)
    track:SetPoint("RIGHT", slider, "RIGHT", 0, 0)
    track:SetHeight(4)
    track:SetColorTexture(1, 1, 1, 0.3)
    slider:SetThumbTexture(THUMB)
    slider:SetScript("OnValueChanged", function(_, number)
        onChange(math.floor(number + 0.5))
    end)

    local box = api.CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    box:SetSize(40, 22)
    box:SetPoint("LEFT", slider, "RIGHT", 16, 0)
    box:SetAutoFocus(false)
    box:SetScript("OnEnterPressed", function(edit)
        onText(edit:GetText())
        edit:ClearFocus()
    end)
    box:SetScript("OnEscapePressed", function(edit)
        onCancel()
        edit:ClearFocus()
    end)
    box:SetScript("OnEditFocusLost", onCancel)
    Widgets.Text(parent, "GameFontHighlight", text .. " (" .. min .. " to " .. max .. ")")
        :SetPoint("LEFT", box, "RIGHT", 10, 0)
    return slider, box
end

-- One of several choices. With the client's dropdown it is a menu of radio entries; without it, a
-- button that moves to the next choice. get() returns the current choice, set(choice) saves it.
-- Returns the widget and a function that redraws it.
function Widgets.Choice(api, parent, choices, labels, get, set)
    local created, dropdown = pcall(api.CreateFrame, "DropdownButton", nil, parent, "WowStyle1DropdownTemplate")
    if created and type(dropdown) == "table" and type(dropdown.SetupMenu) == "function" then
        dropdown:SetWidth(230)
        dropdown:SetupMenu(function(_, rootDescription)
            for _, choice in ipairs(choices) do
                rootDescription:CreateRadio(labels[choice], function()
                    return get() == choice
                end, function()
                    set(choice)
                end, choice)
            end
        end)
        return dropdown,
            function()
                if type(dropdown.GenerateMenu) == "function" then
                    dropdown:GenerateMenu()
                end
            end
    end
    local button
    button = Widgets.Button(api, parent, "", 230, function()
        local current = get()
        for index, choice in ipairs(choices) do
            if choice == current then
                set(choices[index % #choices + 1])
                return
            end
        end
    end)
    return button, function()
        button:SetText(labels[get()])
    end
end
