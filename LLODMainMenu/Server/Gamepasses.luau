local Market=game:GetService("MarketplaceService")
local config=require(script.Parent.RoleConfig)
local Passes={}
local users={}
function Passes.clear(player) users[player]=nil end
function Passes.invalidate(player,id)
    if users[player] then users[player][id]=nil end
end
function Passes.lookup(player,key)
    local id=config.passes[key].id
    if id<=0 then return {} end
    users[player]=users[player] or {}
    local cache=users[player]
    local old=cache[id]
    if old and old.expires>os.clock() then return old end
    local ok,owned=pcall(Market.UserOwnsGamePassAsync,Market,player.UserId,id)
    local result={owned=ok and owned, expires=os.clock()+10}
    if ok and not owned then
        local valid,info=pcall(Market.GetProductInfo,Market,id,Enum.InfoType.GamePass)
        if valid and info.IsForSale and type(info.PriceInRobux)=="number" then
            result.id=id
            result.price=info.PriceInRobux
        end
    end
    cache[id]=result
    return result
end
return Passes
