local _, ns = ...

-- The fonts lines are measured in (D-34, LegacyECDC's D-22): the probe, how many fonts the bar's
-- cells answer to, and the use case that tries the addon's own fonts again once a second. Run
-- after `db.widthLog` is made and the bar exists; reads the other parts from `ns` only when the
-- fonts change or it gives up.
function ns.ComposeFonts(api, db, sealedClient, output)
    -- Measures lines: the hidden ones from the client and our own candidates (D-16, D-18).
    ns.widthProbe = ns.SealedWidthMatch.Probe.New(api, api.UIParent, function(value)
        return sealedClient:IsSecret(value)
    end)
    -- Every font when the copies come from the client's own strings (D-27), else the first (D-26).
    ns.bar.fonts = ns.Candidates.Matched(ns.widthProbe:Fonts(), sealedClient:LogStrings())
    ns.fontWatch = ns.SealedFontWatch.New({
        probe = ns.widthProbe,
        store = db.widthLog,
        output = output,
        -- Taken late: nothing measured in the game's fonts may meet anything measured in ours.
        changed = function(fonts)
            local log = db.widthLog
            for index = #log, 1, -1 do
                log[index] = nil
            end
            log.sample = nil
            ns.bar:Reset(ns.Candidates.Matched(fonts, sealedClient:LogStrings()))
            ns.laneWatch:Rebuild() -- measures the lanes again, and gives them to the bar
            ns.prototype:Refonts(fonts)
            ns.widthWatch:Rebuild()
        end,
        gaveUp = function()
            ns.feedList:Refresh()
        end,
    })
    -- Tried while the bar is drawn: every frame, at most once a second.
    ns.bar.onTick = function(now)
        ns.fontWatch:Pulse(now)
    end
end
