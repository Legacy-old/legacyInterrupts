local addonName, ns = ...

-- Lifecycle and wiring. This is the only file that touches the client environment: `api` is _G in
-- game and a fake in tests. Everything else receives what it needs, so it can be tested offline.
local CHAT_PREFIX = "|cffffd100LegacyInterrupts|r: "

local function metadata(api, field)
    local addOns = api.C_AddOns
    if type(addOns) == "table" and type(addOns.GetAddOnMetadata) == "function" then
        return addOns.GetAddOnMetadata(addonName, field)
    end
    return nil
end

-- Registers events one by one: a name the client does not know, or one it refuses, answers false
-- and the rest still register. The probe turns its events on and off through this; an event a
-- use case holds for good (`keep`) stays registered when the probe lets go of it.
local function eventPort(api, frame, keep)
    local utils = api.C_EventUtils
    local known = type(utils) == "table" and utils.IsEventValid
    local port = {}
    function port.Register(_, event)
        if not frame then
            return false
        end
        if type(known) == "function" and known(event) == false then
            return false
        end
        return (pcall(frame.RegisterEvent, frame, event))
    end
    function port.Unregister(_, event)
        if frame and not keep[event] then
            pcall(frame.UnregisterEvent, frame, event)
        end
    end
    return port
end

function ns.OnLoad(api, frame)
    local function output(message)
        api.DEFAULT_CHAT_FRAME:AddMessage(CHAT_PREFIX .. message)
    end

    if type(api.LegacyInterruptsDB) ~= "table" then
        api.LegacyInterruptsDB = {}
    end
    local db = api.LegacyInterruptsDB
    db.settings = ns.Settings.Normalize(db.settings)
    local function settings()
        return db.settings
    end

    local barClient = ns.BarClient.New(api)
    ns.model = ns.BarModel.New({
        cooldowns = ns.Cooldowns.New(),
        catalog = ns.Interrupts.LIST,
        client = barClient,
        settings = settings,
    })
    ns.bar = ns.Bar.New(api, { model = ns.model, client = barClient, settings = settings })

    -- Each event goes to the use cases that asked for it; the probe sees every event while it records.
    ns.handlers = {}
    local events = eventPort(api, frame, ns.handlers)
    for _, handler in ipairs({ ns.bar }) do
        for _, event in ipairs(handler.Events()) do
            ns.handlers[event] = handler
            events:Register(event)
        end
    end

    ns.probe = ns.Probe.New({
        client = ns.ProbeClient.New(api),
        store = ns.ProbeStore.New(db),
        events = events,
        output = output,
        ids = ns.Interrupts.Ids(),
    })
    ns.commands = ns.Commands.New({
        probe = ns.probe,
        model = ns.model,
        bar = ns.bar,
        settings = settings,
        version = metadata(api, "Version") or "?",
    }, output)

    api.SLASH_LEGACYINTERRUPTS1 = "/li"
    api.SLASH_LEGACYINTERRUPTS2 = "/legacyinterrupts"
    api.SlashCmdList.LEGACYINTERRUPTS = function(message)
        ns.commands:Handle(message)
    end
    ns.bar:Refresh()
end

function ns.Start(api)
    if type(api.CreateFrame) ~= "function" then
        return nil -- not running in a WoW client (offline tests)
    end
    local frame = api.CreateFrame("Frame")
    local loaded = false
    frame:RegisterEvent("ADDON_LOADED")
    frame:SetScript("OnEvent", function(_, event, ...)
        if not loaded then
            if event == "ADDON_LOADED" and (...) == addonName then
                loaded = true
                frame:UnregisterEvent("ADDON_LOADED")
                ns.OnLoad(api, frame)
            end
            return
        end
        if ns.handlers[event] then
            ns.handlers[event]:OnEvent(event, ...)
        end
        ns.probe:OnEvent(event, ...)
    end)
    return frame
end

ns.frame = ns.Start(_G)
