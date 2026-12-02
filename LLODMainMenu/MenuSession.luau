local factions = require(script.Parent.Factions)
local selectedFaction
local Session = {}

function Session.getFaction()
    return selectedFaction
end

function Session.selectFaction(id)
    for _, faction in ipairs(factions) do
        if faction.id == id then
            Session.role = nil
            selectedFaction = id
            return true
        end
    end
    return false
end

return Session
