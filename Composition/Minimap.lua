local _, ns = ...

-- The minimap button (D-25) with what it shows and does. Reads the other parts from `ns` when
-- clicked or hovered, so it can be built before them.
function ns.ComposeMinimap(api, db, settings, barClient, version, output)
    return ns.MinimapButton.New(api, {
        settings = settings,
        saved = db,
        icon = barClient:Texture(ns.Interrupts.LIST[1].ids[1]),
        version = version,
        -- What the tooltip says: { text, good }.
        status = function()
            local health = ns.logSetup:Health()
            local lines = {}
            if health == "ok" then
                lines[1] = { "Combat log filter: ready", true }
            elseif health == "other" then
                lines[1] = { "Combat log is on another filter: /li fix", false }
            elseif health == "copy" then
                lines[1] = { "Combat log is on a changed copy of the filter: /li fix", false }
            elseif ns.logSetup:OptedOut() then
                lines[1] = { "Combat log filter switched off: /li log on", false }
            else
                lines[1] = { "Combat log filter not set up yet: /reload", false }
            end
            lines[2] = { settings().locked and "Bar: locked" or "Bar: unlocked, drag its handle", true }
            if ns.fontWatch and ns.fontWatch:Warning() then
                lines[3] = { ns.fontWatch:Warning(), false } -- D-34
            end
            return lines
        end,
        openOptions = function()
            return ns.options:Open()
        end,
        toggleLock = function()
            settings().locked = not settings().locked
            ns.laneWatch:Rebuild() -- redraws the bar too
            ns.options:Refresh()
            output(settings().locked and "Locked." or "Unlocked: drag the handle.")
        end,
        test = function()
            ns.model:Test(1)
            ns.feedList:Test()
            ns.bar:Refresh()
        end,
        output = output,
    })
end
