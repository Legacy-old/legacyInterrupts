local _, ns = ...

-- Use case (D-34, LegacyECDC's D-22): get the lines measured in the addon's own fonts. The client
-- does not always take a font file at the first asking, so they are set again once a second for a
-- while. Until they are taken, and for good if they never are, lines are measured in the game's
-- fonts: that works as it did before, but a player who replaced the game's font files can get wrong
-- icons, so it is said, in chat once and by `Warning` for the text feed and the minimap button.
-- Ports: probe (Try, Own, Checks, Fonts), store (the saved width log), output(text),
-- changed(fonts) (the fonts were taken: every width so far is worth nothing), gaveUp().
local FontWatch = {}
FontWatch.__index = FontWatch
ns.SealedFontWatch = FontWatch

FontWatch.TRIES = 30
FontWatch.WARNING = "Own fonts not loaded, icons may be wrong: restart the game."

function FontWatch.New(deps)
    local self = setmetatable({
        probe = deps.probe,
        store = deps.store,
        output = deps.output,
        changed = deps.changed,
        gaveUp = deps.gaveUp,
        tried = 0,
    }, FontWatch)
    self.store.fonts = self.probe:Checks()
    return self
end

-- "own", "trying" or "game" (given up: the game's fonts for the rest of the session).
function FontWatch:Status()
    local _, tries = self.probe:Checks()
    if self.probe:Own() then
        return "own"
    end
    return tries >= FontWatch.TRIES and "game" or "trying"
end

-- What to tell the player, or nil while there is nothing to tell.
function FontWatch:Warning()
    return self:Status() == "game" and FontWatch.WARNING or nil
end

-- For `/li log`: which fonts lines are measured in.
function FontWatch:Describe()
    local status, fonts = self:Status(), self.probe:Fonts()
    local _, tries = self.probe:Checks()
    if status == "own" then
        return "Measuring in the addon's own " .. fonts .. " fonts."
    elseif status == "trying" then
        return "Measuring in " .. fonts .. " of the game's fonts while the addon's own load (try " .. tries .. ")."
    end
    local _, missing = self.probe:Own()
    return "Measuring in "
        .. fonts
        .. " of the game's fonts: the addon's own did not load ("
        .. table.concat(missing, ", ")
        .. "). Restart the game."
end

-- Called often (every frame the bar is drawn); acts at most once a second.
function FontWatch:Pulse(now)
    if self:Status() ~= "trying" or now - self.tried < 1 then
        return
    end
    self.tried = now
    local probe = self.probe
    if probe:Try() then
        self.changed(probe:Fonts())
    elseif self:Status() == "game" then
        local _, missing = probe:Own()
        self.output(
            "The addon's own fonts did not load (" .. table.concat(missing, ", ") .. "): measuring in the game's."
        )
        self.gaveUp()
    end
    self.store.fonts = probe:Checks()
end
