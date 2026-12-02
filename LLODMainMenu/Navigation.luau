local Theme = require(script.Parent.Theme)
local Session = require(script.Parent.MenuSession)
local event = Instance.new("BindableEvent")
local changed = Instance.new("BindableEvent")
local current = 0
local busy, page = false, "MainMenu"
local Navigation = {Requested = event.Event, Changed = changed.Event}

local routes = {
    RoleSelection = {FactionSelection=true, PreDeployment=true},
    PreDeployment = {RoleSelection=true},
    MainMenu = {FactionSelection = true, Store = true},
    FactionSelection = {MainMenu = true, RoleSelection = true},
}

function Navigation.isVisible() return page == "MainMenu" end
function Navigation.getPage() return page end

local function show(destination)
    page = destination
    changed:Fire(Navigation.isVisible(), page)
end

function Navigation.request(route, factionId)
    if busy or not routes[page] or not routes[page][route] then return false end
    if route == "RoleSelection" and not Session.selectFaction(factionId or Session.getFaction()) then return false end
    current += 1
    local token = current
    busy = true
    local function finish(opened)
        if current ~= token or not busy then return end
        busy = false
        if opened then show(route) end
    end
    event:Fire(route, factionId)
    if current ~= token then return true end
    if routes[route] then
        -- Hold the lock through the incoming page's reveal.
        show(route)
        task.delay(Theme.motion.fade, function() finish(false) end)
    elseif Navigation.handler then
        local handler = Navigation.handler
        task.spawn(function()
            local ok, err = pcall(handler, route, finish, factionId)
            if not ok then warn(err); finish(false) end
        end)
    else
        task.delay(Theme.placeholderLock, function() finish(false) end)
    end
    return true
end

function Navigation.showMain()
    current += 1
    busy = false
    show("MainMenu")
end
return Navigation
