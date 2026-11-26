local _, ns = ...

-- Experiment (D-16): keep the candidate lines up to date with who could be casting. Only the target
-- and the focus are candidates, when they are players, so the number of cells stays small.
-- Ports: client (PlayerName, LogStrings), display (IsOpen, Measure, SetCandidates), catalog, spellNames(interrupt).
local WidthWatch = {}
WidthWatch.__index = WidthWatch
ns.SealedWidthWatch = WidthWatch

local Candidates = ns.Candidates

function WidthWatch.New(deps)
    return setmetatable({
        client = deps.client,
        display = deps.display,
        catalog = deps.catalog,
        spellNames = deps.spellNames,
    }, WidthWatch)
end

function WidthWatch.Events()
    return { "PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED" }
end

function WidthWatch:OnEvent()
    self:Rebuild()
end

-- Also called when the window opens.
function WidthWatch:Rebuild()
    local display = self.display
    if not display:IsOpen() then
        return
    end
    local names, seen = {}, {}
    for _, unit in ipairs({ "target", "focus" }) do
        local name = self.client:PlayerName(unit)
        if name and not seen[name] then
            seen[name] = true
            names[#names + 1] = name
        end
    end
    local list, clashes = Candidates.Build(names, self.catalog, self.spellNames, function(text)
        return display:Measure(text)
    end, self.client:LogStrings())
    display:SetCandidates(list, clashes)
end
