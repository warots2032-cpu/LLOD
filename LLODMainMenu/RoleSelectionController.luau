local Nav=require(script.Parent.Navigation)
local Session=require(script.Parent.MenuSession)
local Layout=require(script.Parent.RoleSelectionLayout)
local Controller={}
function Controller.mount(parent)
    local view,request
    local active,busy,dirty=false,false,false
    local submitting=false
    local revision=0
    local function refresh()
        dirty=true
        if busy or not active or not request then return end
        busy=true
        repeat
            dirty=false
            local rev,f=revision,Session.getFaction()
            local ok,cards=pcall(request.InvokeServer,request,"list",f)
            if active and rev==revision then
                view.render(f,ok and cards or nil,if ok and cards then nil else "UNAVAILABLE")
            end
        until not dirty or not active
        busy=false
    end
    view=Layout.mount(parent,function()
        if active and not submitting then Nav.request("FactionSelection") end
    end,function(op,card)
        if busy or not request or not active then return end
        busy=true
        submitting=true
        local rev=revision
        local ok,accepted=pcall(request.InvokeServer,request,op,Session.getFaction(),card.id)
        busy=false
        submitting=false
        if active and rev==revision and op=="select" and ok and accepted then
            Session.role=accepted
            Nav.request("PreDeployment",accepted)
        end
        if active then refresh() end
    end)
    local connection
    task.spawn(function()
        local folder=game.ReplicatedStorage:WaitForChild("LLODRoles",15)
        if not view.gui.Parent then return end
        if not folder then
            if active then view.render(Session.getFaction(),nil,"UNAVAILABLE") end
            return
        end
        request=folder:WaitForChild("Request")
        connection=folder:WaitForChild("Changed").OnClientEvent:Connect(refresh)
        refresh()
    end)
    view.gui.Destroying:Connect(function()
        active=false
        if connection then connection:Disconnect() end
    end)
    function view.show(visible)
        active=visible
        revision+=1
        view.gui.Enabled=visible
        if visible then
            view.open()
            view.render(Session.getFaction(),nil,request and "LOADING" or "CONNECTING")
            task.spawn(refresh)
        end
    end
    return view
end
return Controller
