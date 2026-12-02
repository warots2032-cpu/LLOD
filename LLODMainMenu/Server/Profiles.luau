local store = game:GetService("DataStoreService"):GetDataStore("LLOD_RoleProgression")
local Profiles = {changed=Instance.new("BindableEvent"), tracks={crew=true,pilot=true,assault=true,recon=true,tactics=true,special=true}}
local cache = {}
local function normalize(raw)
    local data = raw
    if data == nil then data = {} end
    assert(type(data)=="table" and (data.schema==nil or data.schema==1))
    data.schema = 1
    if data.exp==nil then data.exp={} end
    if data.rewards==nil then data.rewards={} end
    assert(type(data.exp)=="table" and type(data.rewards)=="table")
    for track in pairs(Profiles.tracks) do
        if data.exp[track]==nil then data.exp[track]=0 end
        local value=data.exp[track]
        assert(type(value)=="number" and value>=0 and value<2^53 and value%1==0)
    end
    return data
end
function Profiles.load(player)
    local ok,data=pcall(function() return normalize(store:GetAsync(tostring(player.UserId))) end)
    if player.Parent then
        cache[player]=ok and data or false
        Profiles.changed:Fire(player)
    end
end
function Profiles.get(player) return cache[player] end
function Profiles.remove(player) cache[player]=nil end
-- Trusted server producers use a monotonic sequence per producer per player.
function Profiles.reward(player, track, amount, producer, sequence)
    if not cache[player] or not Profiles.tracks[track] or type(amount)~="number" or amount<=0 or amount%1~=0
        or type(producer)~="string" or #producer==0 or type(sequence)~="number" or sequence%1~=0 or sequence<1 then return false end
    local ok,data=pcall(function()
        return store:UpdateAsync(tostring(player.UserId),function(raw)
            local d=normalize(raw)
            local previous=d.rewards[producer] or 0
            if sequence<=previous then return d end
            assert(sequence==previous+1 and d.exp[track]+amount<2^53)
            d.exp[track]+=amount
            d.rewards[producer]=sequence
            return d
        end)
    end)
    if ok and cache[player] then
        for key in pairs(Profiles.tracks) do cache[player].exp[key]=math.max(cache[player].exp[key],data.exp[key]) end
        Profiles.changed:Fire(player)
    end
    return ok
end
return Profiles
