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

-- The probe turns its events on and off itself. A name the client does not know, or one it refuses
-- to register, answers false and the rest still register.
local function eventPort(api, frame)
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
        if frame then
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
    ns.probe = ns.Probe.New({
        client = ns.ProbeClient.New(api),
        store = ns.ProbeStore.New(api.LegacyInterruptsDB),
        events = eventPort(api, frame),
        output = output,
        ids = ns.Interrupts.Ids(),
    })
    ns.commands = ns.Commands.New({ probe = ns.probe, version = metadata(api, "Version") or "?" }, output)

    api.SLASH_LEGACYINTERRUPTS1 = "/li"
    api.SLASH_LEGACYINTERRUPTS2 = "/legacyinterrupts"
    api.SlashCmdList.LEGACYINTERRUPTS = function(message)
        ns.commands:Handle(message)
    end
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
        elseif ns.probe then
            ns.probe:OnEvent(event, ...)
        end
    end)
    return frame
end

ns.frame = ns.Start(_G)
