local Players=game:GetService("Players")
local Market=game:GetService("MarketplaceService")
local Profiles=require(script.Parent.Profiles)
local Roles=require(script.Parent.RoleConfig)
local rank=require(script.Parent.Progression)
local Passes=require(script.Parent.Gamepasses)
local folder=Instance.new("Folder")
folder.Name="LLODRoles"
local request=Instance.new("RemoteFunction",folder)
request.Name="Request"
local changed=Instance.new("RemoteEvent",folder)
changed.Name="Changed"
local sessions,busy,prompts={},{},{}
local function resolve(player,faction,r)
    local data=Profiles.get(player)
    local card={id=r.id,title=r.names[faction],description=r.description,image=r.images[faction]}
    card.action=data==nil and "LOADING" or "UNAVAILABLE"
    if not data then return card end
    if r.track then card.rank=rank(r.ranks[faction=="CSG" and 1 or 2],data.exp[r.track]) end
    local earned=r.gate and data.exp[r.gate]>=r.minimum
    local pass=r.pass and not earned and Passes.lookup(player,r.pass) or {}
    if earned or pass.owned or (not r.gate and not r.pass) then
        card.action="PLAY"
        if not r.track then
            local count=0
            for other,s in pairs(sessions) do
                if other~=player and s.faction==faction and s.id==r.id then count+=1 end
            end
            if count>=Roles.capacity then card.action="SLOT OCCUPIED" end
        end
    else
        if r.gate then card.action=string.format("%d / %d EXP",data.exp[r.gate],r.minimum) end
        if pass.id then
            card.price=pass.price
            if not r.gate then card.action=tostring(pass.price).." R$" end
        end
    end
    return card
end
local function handle(player,op,faction,id)
    if faction~="CSG" and faction~="Bunker" then return end
    if op=="list" then
        local cards={}
        for _,r in ipairs(Roles.roles) do table.insert(cards,resolve(player,faction,r)) end
        return cards
    end
    for _,r in ipairs(Roles.roles) do
        if r.id~=id then continue end
        if op=="buy" and r.pass then Passes.invalidate(player,Roles.passes[r.pass].id) end
        local card=resolve(player,faction,r)
        if not player.Parent then return end
        if op=="select" and card.action=="PLAY" then
            sessions[player]={id=id,faction=faction,title=card.title,rank=card.rank}
            changed:FireAllClients()
            return sessions[player]
        elseif op=="buy" and card.price and not prompts[player] then
            local latest=Profiles.get(player)
            if not latest or r.gate and latest.exp[r.gate]>=r.minimum then return end
            local passId=Roles.passes[r.pass].id
            prompts[player]=passId
            local ok=pcall(Market.PromptGamePassPurchase,Market,player,passId)
            if not ok then prompts[player]=nil end
        end
        return
    end
end
request.OnServerInvoke=function(player,...)
    if busy[player] then return end
    busy[player]=true
    local ok,result=pcall(handle,player,...)
    busy[player]=nil
    if ok then return result end
    warn("LLOD role request failed",result)
end
Market.PromptGamePassPurchaseFinished:Connect(function(player,id)
    if prompts[player]==id then prompts[player]=nil end
    Passes.invalidate(player,id)
    changed:FireClient(player)
end)
Profiles.changed.Event:Connect(function(player) changed:FireClient(player) end)
Players.PlayerAdded:Connect(Profiles.load)
for _,player in ipairs(Players:GetPlayers()) do task.spawn(Profiles.load,player) end
Players.PlayerRemoving:Connect(function(player)
    sessions[player],busy[player],prompts[player]=nil,nil,nil
    Profiles.remove(player)
    Passes.clear(player)
    changed:FireAllClients()
end)
folder.Parent=game:GetService("ReplicatedStorage")
