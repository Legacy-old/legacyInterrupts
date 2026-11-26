local addonName, ns, Fake = ...

-- The minimap button (D-25), through the whole addon.
local function load(prepare)
    local api = Fake.New()
    api.Minimap = api.CreateFrame("Frame")
    function api.Minimap.GetWidth()
        return 140
    end
    function api.Minimap.GetCenter()
        return 500, 400
    end
    function api.Minimap.GetEffectiveScale()
        return 1
    end
    api.tooltip = {}
    api.GameTooltip = {
        SetOwner = function() end,
        SetText = function(_, text)
            api.tooltip = { text }
        end,
        AddLine = function(_, text, r, g, b)
            api.tooltip[#api.tooltip + 1] = text
            api.tooltip.colours = api.tooltip.colours or {}
            api.tooltip.colours[text] = { r, g, b }
        end,
        Show = function() end,
        Hide = function()
            api.tooltip.hidden = true
        end,
    }
    if prepare then
        prepare(api)
    end
    local frame = ns.Start(api)
    frame:Fire("ADDON_LOADED", addonName)
    return api, ns.minimap.button, api.SlashCmdList.LEGACYINTERRUPTS, frame
end

local tests = {}

function tests.angles_and_offsets()
    local Button = ns.MinimapButton
    assert(Button.ValidAngle(90) == 90 and Button.ValidAngle("x") == 205 and Button.ValidAngle(0 / 0) == 205)
    local x, y = Button.Offset(90, 75)
    assert(math.abs(x) < 1e-9 and math.abs(y - 75) < 1e-9)
    assert(math.abs(Button.AngleOf(0, 10) - 90) < 1e-9 and math.abs(Button.AngleOf(-5, 0) - 180) < 1e-9)
end

function tests.it_sits_on_the_minimap_edge_with_the_first_interrupts_icon()
    local api, button = load()
    assert(button.shown and button.parent == api.Minimap)
    local point = button.calls.SetPoint
    local x, y = ns.MinimapButton.Offset(205, 75)
    assert(point[1] == "CENTER" and point[2] == api.Minimap and math.abs(point[4] - x) < 1e-9 and point[5] == y)
    assert(ns.minimap.icon.calls.SetTexture[1] == "Interface\\Icons\\INV_Misc_QuestionMark", "no C_Spell in the fake")
end

function tests.without_a_minimap_there_is_no_button()
    local api = Fake.New()
    local frame = ns.Start(api)
    frame:Fire("ADDON_LOADED", addonName)
    assert(ns.minimap.button == nil)
    ns.minimap:Refresh()
    api.SlashCmdList.LEGACYINTERRUPTS("minimap off")
end

function tests.left_click_opens_the_options()
    local api, button = load()
    button.scripts.OnClick(button, "LeftButton")
    assert(#api.opened == 1)
end

function tests.right_click_locks_and_unlocks_the_bar()
    local api, button = load()
    button.scripts.OnClick(button, "RightButton")
    assert(api.LegacyInterruptsDB.settings.locked == true and ns.options.checks.locked.checked == true)
    assert(Fake.Lines(api)[#api.messages] == "Locked.")
    button.scripts.OnClick(button, "RightButton")
    assert(api.LegacyInterruptsDB.settings.locked == false)
end

function tests.shift_click_shows_sample_icons()
    local api, button = load(function(fake)
        fake.IsShiftKeyDown = function()
            return true
        end
    end)
    button.scripts.OnClick(button, "LeftButton")
    assert(#api.opened == 0 and #ns.bar.model:View().icons == 8)
end

function tests.the_tooltip_says_how_the_addon_is_doing()
    local api, button = load()
    button.scripts.OnEnter(button)
    assert(api.tooltip[1] == "LegacyInterrupts 0.1.0")
    assert(api.tooltip[2] == "Combat log filter not set up yet: /reload")
    assert(api.tooltip.colours[api.tooltip[2]][3] == 0, "yellow: the player should know")
    assert(api.tooltip[3] == "Bar: unlocked, drag its handle" and api.tooltip.colours[api.tooltip[3]][1] == 0.4)
    assert(api.tooltip[5] == "Left-click: options")
    button.scripts.OnClick(button, "RightButton")
    assert(api.tooltip[3] == "Bar: locked", "a click while hovering redraws it")
    button.scripts.OnLeave(button)
    assert(api.tooltip.hidden == true)
end

function tests.the_tooltip_follows_the_combat_log_filter()
    local table_ =
        { currentFilter = 1, filters = { { name = "My actions", settings = {}, colors = {}, filters = {} } } }
    local api, button = load(function(fake)
        fake.Blizzard_CombatLog_Filters = table_
        fake.COMBATLOG_FILTER_HOSTILE_PLAYERS, fake.COMBATLOG_FILTER_MINE = 32078, 17681
    end)
    ns.LogFilter.Install(table_, { hostilePlayers = 32078, mine = 17681 })
    button.scripts.OnEnter(button)
    assert(api.tooltip[2] == "Combat log filter: ready")
    table_.currentFilter = 1
    button.scripts.OnEnter(button)
    assert(api.tooltip[2]:find("^Combat log is on another filter"))
end

function tests.the_tooltip_says_how_to_switch_the_filter_back_on()
    local api, button, slash = load()
    button.scripts.OnEnter(button)
    assert(api.tooltip[2] == "Combat log filter not set up yet: /reload")
    slash("log off")
    button.scripts.OnEnter(button)
    assert(api.tooltip[2] == "Combat log filter switched off: /li log on", "a reload would do nothing")
    slash("log on")
    button.scripts.OnEnter(button)
    assert(api.tooltip[2] == "Combat log filter not set up yet: /reload")
end

function tests.a_drag_follows_the_cursor_and_saves_the_angle()
    local api, button = load(function(fake)
        fake.GetCursorPosition = function()
            return 500, 500 -- straight above the minimap's centre
        end
    end)
    button.scripts.OnDragStart(button)
    button.scripts.OnUpdate(button)
    button.scripts.OnDragStop(button)
    assert(math.abs(api.LegacyInterruptsDB.minimapAngle - 90) < 1e-9 and button.scripts.OnUpdate == nil)
    assert(math.abs(button.calls.SetPoint[5] - 75) < 1e-9)
end

function tests.the_setting_and_the_options_check_hide_it()
    local api, button, slash = load()
    slash("minimap off")
    assert(not button.shown and api.LegacyInterruptsDB.settings.minimap == false)
    local check = ns.options.checks.minimap
    assert(check.checked == false)
    check:SetChecked(true)
    check.scripts.OnClick(check)
    assert(button.shown)
end

return tests
