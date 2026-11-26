local addonName, ns, Fake = ...

-- The options panel through the whole addon: clicks in, settings and bar out.
local function load(prepare)
    local api = Fake.New()
    if prepare then
        prepare(api)
    end
    local frame = ns.Start(api)
    frame:Fire("ADDON_LOADED", addonName)
    return api, ns.options, api.LegacyInterruptsDB.settings
end

local function click(check, checked)
    check:SetChecked(checked)
    check.scripts.OnClick(check)
end

local function shownIcons(api)
    local count = 0
    for _, cooldown in ipairs(Fake.Frames(api, "Cooldown")) do
        if cooldown.parent.shown then
            count = count + 1
        end
    end
    return count
end

local tests = {}

function tests.it_registers_in_the_games_settings_and_opens_there()
    local api, options = load()
    assert(api.category.title == "LegacyInterrupts" and api.category.frame == options.frame)
    assert(not options.frame.shown, "hidden until the game shows it")
    api.SlashCmdList.LEGACYINTERRUPTS("")
    api.SlashCmdList.LEGACYINTERRUPTS("config")
    assert(#api.opened == 2 and api.opened[1] == 7)
end

function tests.without_the_settings_api_it_is_its_own_window()
    local api, options = load(function(fake)
        fake.Settings = nil
        fake.UISpecialFrames = {}
    end)
    assert(api.UISpecialFrames[1] == "LegacyInterruptsOptionsPanel")
    api.SlashCmdList.LEGACYINTERRUPTS("options")
    assert(options.frame.shown)
end

function tests.showing_it_fills_in_the_stored_settings()
    local _, options, settings = load()
    settings.size, settings.growUp = 24, false
    ns.Settings.SetTracked(settings, "pummel", false)
    options.frame.scripts.OnShow()
    assert(options.boxes.size.text == "24" and options.boxes.columns.text == "8")
    assert(options.checks.grow.checked == false and options.checks.world.checked == true)
    assert(options.checks.locked.checked == false)
    assert(options.spells.pummel.checked == false and options.spells.kick.checked == true)
end

function tests.a_switch_saves_and_the_bar_follows()
    local api, options, settings = load()
    click(options.checks.unused, true)
    assert(settings.showUnused == true)
    assert(shownIcons(api) == 0, "no target, so nothing to dim")
    click(options.checks.locked, true)
    assert(settings.locked == true and api.frames[2].calls.EnableMouse[1] == false)
end

function tests.numbers_step_and_take_typed_values()
    local _, options, settings = load()
    local box = options.boxes.size
    box:SetText("64")
    box.scripts.OnEnterPressed(box)
    assert(settings.size == 64 and options.status.text == "")
    box:SetText("lots")
    box.scripts.OnEnterPressed(box)
    assert(settings.size == 64 and box.text == "64", "a wrong value is put back")
    assert(options.status.text == "size takes a number from 16 to 100")
    box:SetText("17")
    box.scripts.OnEscapePressed(box)
    assert(settings.size == 64 and box.text == "64")
end

function tests.a_slider_moves_the_setting_and_the_number_follows()
    local _, options, settings = load()
    options.frame.scripts.OnShow()
    local slider = options.sliders.size
    assert(slider.value == 40 and slider.calls.SetMinMaxValues[1] == 16 and slider.calls.SetMinMaxValues[2] == 100)
    slider:SetValue(52.4)
    assert(settings.size == 52 and options.boxes.size.text == "52")
    local box = options.boxes.columns
    box:SetText("5")
    box.scripts.OnEnterPressed(box)
    assert(settings.columns == 5 and options.sliders.columns.value == 5, "a typed number moves the slider")
end

function tests.whose_interrupts_is_a_menu_of_three()
    local _, options, settings = load()
    local radios = {}
    local root = {
        CreateRadio = function(_, text, isSelected, onSelect)
            radios[#radios + 1] = { text = text, isSelected = isSelected, onSelect = onSelect }
        end,
    }
    local menu = options.choices.track.widget
    menu.calls.SetupMenu[1](menu, root)
    assert(radios[1].text == "Players and creatures" and radios[2].text == "Players only")
    assert(radios[3].text == "Creatures only (not recognised yet)" and radios[1].isSelected())
    radios[2].onSelect()
    assert(settings.track == "players" and radios[2].isSelected())
end

function tests.without_dropdowns_a_choice_is_a_button_that_steps()
    local _, options, settings = load(function(fake)
        local create = fake.CreateFrame
        fake.CreateFrame = function(kind, ...)
            if kind == "DropdownButton" then
                error("unknown frame type")
            end
            return create(kind, ...)
        end
    end)
    settings.names = "auto"
    options.frame.scripts.OnShow()
    local button = options.choices.names.widget
    assert(button.text == "When an interrupt shows twice")
    button.scripts.OnClick()
    assert(settings.names == "on" and button.text == "Always (cut to the icon's width)")
end

function tests.the_names_menu_offers_the_three_choices()
    local _, options, settings = load()
    settings.names = "auto"
    local radios = {}
    local root = {
        CreateRadio = function(_, text, isSelected, onSelect, data)
            radios[#radios + 1] = { text = text, isSelected = isSelected, onSelect = onSelect, data = data }
        end,
    }
    options.choices.names.widget.calls.SetupMenu[1](options.choices.names.widget, root)
    assert(#radios == 3 and radios[1].text == "When an interrupt shows twice" and radios[1].isSelected())
    radios[3].onSelect()
    assert(settings.names == "off" and radios[3].isSelected() and not radios[1].isSelected())
end

function tests.an_interrupt_can_be_switched_off_the_bar()
    local api, options, settings = load()
    click(options.spells.silence, false)
    assert(settings.disabled.silence == true)
    options.buttons.test.scripts.OnClick()
    assert(shownIcons(api) == 7)
    click(options.spells.silence, true)
    options.buttons.testTwo.scripts.OnClick()
    assert(shownIcons(api) == 16)
    options.buttons.clear.scripts.OnClick()
    assert(shownIcons(api) == 0)
end

function tests.a_slash_edit_shows_in_the_open_panel()
    local api, options = load()
    options.frame.scripts.OnShow()
    api.SlashCmdList.LEGACYINTERRUPTS("columns 3")
    api.SlashCmdList.LEGACYINTERRUPTS("lock")
    assert(options.boxes.columns.text == "3" and options.checks.locked.checked == true)
end

function tests.reset_position_puts_the_bar_back()
    local api, options, settings = load()
    settings.position = { point = "TOP", relativePoint = "TOP", x = 1, y = 2 }
    options.buttons.reset.scripts.OnClick()
    assert(settings.position == nil and api.frames[2].calls.SetPoint[1] == "CENTER")
end

return tests
