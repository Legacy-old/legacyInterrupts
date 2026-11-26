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

-- The bar and what it shows.
local function composeBar(api, settings)
    local barClient = ns.BarClient.New(api)
    ns.model = ns.BarModel.New({
        cooldowns = ns.Cooldowns.New(),
        catalog = ns.Interrupts.LIST,
        client = barClient,
        settings = settings,
    })
    ns.bar = ns.Bar.New(api, {
        model = ns.model,
        client = barClient,
        settings = settings,
        onRefresh = function()
            if ns.feedList then
                ns.feedList:Refresh()
            end
            if ns.minimap then
                ns.minimap:Refresh()
            end
        end,
    })
    return barClient
end

-- Enemy casts: the prototype window (D-11), the combat log feed (D-12, D-15) and its filter (D-13).
local function composeSealed(api, db, settings, barClient, output)
    local sealedClient = ns.SealedClient.New(api)
    db.widthLog = {} -- diagnosis of the width match: this session's last lines only
    -- Measures lines: the hidden ones from the client and our own candidates (D-16, D-18).
    ns.widthProbe = ns.SealedWidthMatch.Probe.New(api, api.UIParent, function(value)
        return sealedClient:IsSecret(value)
    end)
    -- Every font when the copies come from the client's own strings (D-27), else the first (D-26).
    ns.bar.fonts = ns.Candidates.Matched(ns.widthProbe:Fonts(), sealedClient:LogStrings())
    local spellNames = ns.ComposeSpellNames(barClient)
    ns.audit = ns.SealedAudit.New({
        client = barClient,
        spellName = function(id)
            return barClient:SpellName(id)
        end,
        spellNames = spellNames,
        measure = function(text)
            return ns.widthProbe:Measure(text)
        end,
        strings = function()
            return sealedClient:LogStrings()
        end,
        catalog = ns.Interrupts.LIST,
        store = db,
        output = output,
    })
    ns.laneWatch = ns.LaneWatch.New({
        client = sealedClient,
        settings = settings,
        catalog = ns.Interrupts.LIST,
        spellNames = spellNames,
        measure = function(text)
            return ns.widthProbe:Measure(text)
        end,
        bar = ns.bar,
        log = db.widthLog,
        noting = function()
            return db.notes == true
        end,
    })
    ns.prototype = ns.SealedPanel.New(api, {
        client = sealedClient,
        probe = ns.widthProbe,
        catalog = ns.Interrupts.LIST,
        texture = function(id)
            return barClient:Texture(id)
        end,
        actions = {
            test = function()
                ns.watch:Test()
            end,
            shown = function(open)
                if open then
                    sealedClient:KeepLines(true) -- the bar needs the lines too, so closing never stops them
                    ns.widthWatch:Rebuild()
                end
            end,
            mark = function(note)
                ns.probe:Mark(note)
            end,
        },
    })
    ns.feedList = ns.FeedList.New(api, {
        lines = ns.FeedLines.New(),
        client = sealedClient,
        settings = settings,
        anchor = ns.bar.frame,
        keepLines = function()
            sealedClient:KeepLines(true)
        end,
        health = function()
            return ns.logSetup:Health()
        end,
        fix = function()
            ns.logSetup:Fix()
        end,
    })
    ns.logFeed = ns.SealedLogFeed.New({
        client = sealedClient,
        displays = { ns.prototype, ns.feedList, ns.laneWatch },
        measure = function(text)
            return ns.widthProbe:Sealed(text)
        end,
    })
    -- Width matching (D-16): candidates follow the target and focus while the window is open.
    ns.widthWatch = ns.SealedWidthWatch.New({
        client = sealedClient,
        display = ns.prototype,
        catalog = ns.Interrupts.LIST,
        spellNames = spellNames,
    })
    ns.watch = ns.SealedWatch.New({
        client = sealedClient,
        display = ns.prototype,
        catalog = ns.Interrupts.LIST,
        onCast = function(now)
            ns.logFeed:CastSeen(now)
        end,
    })
    if type(db.logFilter) ~= "table" then
        db.logFilter = {}
    end
    ns.logSetup = ns.SealedLogSetup.New({
        client = sealedClient,
        state = db.logFilter,
        output = output,
        askReload = ns.ReloadPrompt.New(api, output),
        reload = function()
            return type(api.ReloadUI) == "function" and (api.ReloadUI() or true)
        end,
    })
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

    local barClient = composeBar(api, settings)
    composeSealed(api, db, settings, barClient, output)

    -- Each event goes to every use case that asked for it, in this order; the probe sees every event
    -- while it records.
    ns.handlers = {}
    local events = eventPort(api, frame, ns.handlers)
    for _, handler in ipairs({ ns.bar, ns.watch, ns.logFeed, ns.feedList, ns.logSetup, ns.widthWatch, ns.laneWatch }) do
        for _, event in ipairs(handler.Events()) do
            if not ns.handlers[event] then
                ns.handlers[event] = {}
                events:Register(event)
            end
            table.insert(ns.handlers[event], handler)
        end
    end

    ns.probe = ns.Probe.New({
        client = ns.ProbeClient.New(api),
        store = ns.ProbeStore.New(db),
        events = events,
        output = output,
        ids = ns.Interrupts.Ids(),
    })
    ns.options = ns.Options.New(api, {
        settings = settings,
        catalog = ns.Interrupts.LIST,
        client = barClient,
        actions = {
            changed = function()
                ns.laneWatch:Rebuild() -- redraws the bar too
            end,
            test = function(casters)
                ns.model:Test(casters)
                ns.feedList:Test()
                ns.bar:Refresh()
            end,
            clear = function()
                ns.model:Clear()
                ns.feedList:Clear()
                ns.bar:Refresh()
            end,
            resetPosition = function()
                ns.bar:ResetPosition()
            end,
        },
    })
    local version = metadata(api, "Version") or "?"
    ns.minimap = ns.ComposeMinimap(api, db, settings, barClient, version, output)
    ns.commands = ns.Commands.New({
        probe = ns.probe,
        model = ns.model,
        bar = ns.bar,
        options = ns.options,
        prototype = ns.prototype,
        watch = ns.watch,
        logSetup = ns.logSetup,
        feed = ns.feedList,
        lanes = ns.laneWatch,
        notes = function(on)
            db.notes = on or nil
        end,
        audit = ns.audit,
        settings = settings,
        version = version,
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
        -- One use case failing must not keep the event from the others (the filter is set up at
        -- login and written at logout by the last of them). The error still reaches the game.
        for _, handler in ipairs(ns.handlers[event] or {}) do
            local ok, problem = pcall(handler.OnEvent, handler, event, ...)
            if not ok and type(api.geterrorhandler) == "function" then
                api.geterrorhandler()(problem)
            end
        end
        ns.probe:OnEvent(event, ...)
    end)
    return frame
end

ns.frame = ns.Start(_G)
