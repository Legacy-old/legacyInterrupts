local _, ns = ...

-- Offers a reload of the interface in the game's own dialog (D-17). "Reload" reloads at once (the
-- click is what lets an addon do that); "Later" leaves it for the player's next reload or logout.
-- Without the dialog system the text goes to chat with the command to type.
local ReloadPrompt = {}
ns.ReloadPrompt = ReloadPrompt

local DIALOG = "LEGACYINTERRUPTS_RELOAD"

-- Returns the function to hand out as the `askReload(text)` port.
function ReloadPrompt.New(api, output)
    return function(text)
        local dialogs, show = api.StaticPopupDialogs, api.StaticPopup_Show
        if type(dialogs) ~= "table" or type(show) ~= "function" or type(api.ReloadUI) ~= "function" then
            output((text:gsub("\n", " ")))
            output("Type /reload to finish.")
            return
        end
        dialogs[DIALOG] = {
            text = text,
            button1 = "Reload",
            button2 = "Later",
            OnAccept = function()
                api.ReloadUI()
            end,
            OnCancel = function()
                output("The combat log filter is put right at your next /reload or logout.")
            end,
            timeout = 0,
            whileDead = true,
            hideOnEscape = true,
        }
        show(DIALOG)
    end
end
