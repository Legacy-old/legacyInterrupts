local _, ns = ...

-- One cast in the prototype window:
--   left square  "what was cast": icon and name drawn by the client from the (sealed) id, always shown;
--   right square "interrupt?": one cell per run of interrupt ids, all on the same square, each with
--                the interrupt's icon and a cooldown started when the cast arrived. Only a cell whose
--                ids match is visible, so a lit square with a running timer means: that interrupt.
--   text         the plain facts Lua has: number, unit, whether the id was sealed.
-- Ports: client (NameOf, TextureOf), textures(id) for the interrupt icons.
local Row = {}
Row.__index = Row
ns.SealedRow = Row

local SQUARE = 36
local UNKNOWN = "Interface\\Icons\\INV_Misc_QuestionMark"

local function square(api, parent, x, y)
    local frame = api.CreateFrame("Frame", nil, parent)
    frame:SetSize(SQUARE, SQUARE)
    frame:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    local back = frame:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints(frame)
    back:SetColorTexture(1, 1, 1, 0.08)
    return frame
end

function Row.New(api, parent, y, deps)
    local self = setmetatable({ client = deps.client, cells = {} }, Row)
    local cast = square(api, parent, 12, y)
    self.castIcon = cast:CreateTexture(nil, "ARTWORK")
    self.castIcon:SetAllPoints(cast)
    self.castIcon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

    local match = square(api, parent, 12 + SQUARE + 8, y)
    for _, interrupt in ipairs(deps.catalog) do
        for _, run in ipairs(ns.Runs.Of(interrupt.ids)) do
            local cell = ns.SealedCell.New(api, match, run[1], run[2])
            local icon = cell.content:CreateTexture(nil, "ARTWORK")
            icon:SetAllPoints(match)
            icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
            icon:SetTexture(deps.texture(interrupt.ids[1]))
            local cooldown = api.CreateFrame("Cooldown", nil, cell.content, "CooldownFrameTemplate")
            cooldown:SetAllPoints(match)
            cooldown:SetDrawEdge(false)
            self.cells[#self.cells + 1] = { cell = cell, cooldown = cooldown, duration = interrupt.cooldown }
        end
    end

    local textX = 12 + 2 * (SQUARE + 8)
    self.name = parent:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    self.name:SetPoint("TOPLEFT", parent, "TOPLEFT", textX, y - 2)
    self.name:SetJustifyH("LEFT")
    self.facts = parent:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    self.facts:SetPoint("TOPLEFT", parent, "TOPLEFT", textX, y - 20)
    self.facts:SetJustifyH("LEFT")
    return self
end

-- entry: value (the spell id, maybe secret), sealed, unit, now, number.
function Row:Show(entry)
    local name, hasName = self.client:NameOf(entry.value)
    local texture, hasTexture = self.client:TextureOf(entry.value)
    -- Possibly secret: handed to the widget as they are.
    if hasName then
        self.name:SetText(name)
    else
        self.name:SetText("?")
    end
    if hasTexture then
        self.castIcon:SetTexture(texture)
    else
        self.castIcon:SetTexture(UNKNOWN)
    end
    for _, item in ipairs(self.cells) do
        item.cell:Feed(entry.value)
        item.cooldown:SetCooldown(entry.now, item.duration)
    end
    local id = entry.sealed and "id sealed" or ("id " .. tostring(entry.value))
    self.facts:SetText("#" .. entry.number .. "  " .. entry.unit .. "  " .. id)
end

function Row:Clear()
    self.name:SetText("")
    self.facts:SetText("")
    self.castIcon:SetTexture(nil)
    for _, item in ipairs(self.cells) do
        item.cell:Feed(0)
        item.cooldown:Clear()
    end
end
