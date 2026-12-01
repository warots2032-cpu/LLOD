-- CarrierBridgeServer.server.lua (v2)
-- INSTALL: ServerScriptService > Script
-- Bridge commands/telemetry, not physics. CarrierDrive moves the carrier.
-- Tag helm and lee-helm parts/models "CarrierConsole", with Kind="helm"/"engine".
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local CONSOLE_TAG, MAX_DISTANCE = "CarrierConsole", 10
local ANALOG_INTERVAL, ENGINE_INTERVAL = 0.02, 0.08

local function getOrCreate(className, name)
 local item = ReplicatedStorage:FindFirstChild(name)
 if item and not item:IsA(className) then error(name .. " is not a " .. className) end
 if not item then
  item = Instance.new(className); item.Name = name; item.Parent = ReplicatedStorage
 end
 return item
end
local remote = getOrCreate("RemoteEvent", "CarrierBridgeCommand")
local openRemote = getOrCreate("RemoteEvent", "CarrierBridgeOpen")
local state = getOrCreate("Folder", "CarrierBridgeState")

local defaults = {
 Throttle = 0, RudderAngle = 0, -- Orders: -1..1 / -30..30
 ShaftRPM = 0, ActualRudder = 0, SpeedKnots = 0, HeadingDegrees = 0, -- Actual
}
for i = 1, 4 do
 defaults["Engine"..i.."Health"] = 100
 defaults["Engine"..i.."On"] = true
 defaults["Propeller"..i.."Health"] = 100
end
for i = 1, 2 do defaults["Rudder"..i.."Health"] = 100 end
for key, value in pairs(defaults) do
 if state:GetAttribute(key) == nil then state:SetAttribute(key, value) end
end

local function consolePart(console)
 if console:IsA("BasePart") then return console end
 if console:IsA("Model") then
  return console.PrimaryPart or console:FindFirstChildWhichIsA("BasePart", true)
 end
 return nil
end
local function validConsole(console)
 if not console:IsDescendantOf(workspace) then return false end
 local kind = console:GetAttribute("Kind")
 return (kind == "helm" or kind == "engine") and consolePart(console) ~= nil
end
local function authorized(player)
 if player.Parent ~= Players then return false end
 local character = player.Character
 local humanoid = character and character:FindFirstChildOfClass("Humanoid")
 local root = character and character:FindFirstChild("HumanoidRootPart")
 if not root or not humanoid or humanoid.Health <= 0 then return false end
 for _, console in ipairs(CollectionService:GetTagged(CONSOLE_TAG)) do
  if validConsole(console) and
   (consolePart(console).Position - root.Position).Magnitude <= MAX_DISTANCE then
   return true
  end
 end
 return false
end

-- Builder does not create the E prompts; add them for tagged consoles.
local bound = {}
local retrying = {}
local function bindConsole(console)
 if bound[console] then return end
 -- A builder can tag the object before setting Kind or parenting it to Workspace.
 if not validConsole(console) then
  if retrying[console] then return end
  retrying[console] = true
  task.spawn(function()
   for _ = 1, 120 do
    if not CollectionService:HasTag(console, CONSOLE_TAG) then break end
    if validConsole(console) then
     retrying[console] = nil
     bindConsole(console)
     return
    end
    task.wait(.25)
   end
   retrying[console] = nil
  end)
  return
 end
 local part = consolePart(console)
 local prompt = part:FindFirstChild("CarrierBridgeProximityPrompt")
 if prompt and not prompt:IsA("ProximityPrompt") then return end
 if not prompt then
  prompt = Instance.new("ProximityPrompt")
  prompt.Name = "CarrierBridgeProximityPrompt"
  prompt.Parent = part
 end
 prompt.ActionText = "Open Bridge Controls"
 prompt.ObjectText = console:GetAttribute("Kind") == "helm" and "Helm Console" or "Lee Helm Console"
 prompt.KeyboardKeyCode = Enum.KeyCode.E
 prompt.HoldDuration = 0
 prompt.MaxActivationDistance = MAX_DISTANCE
 prompt.RequiresLineOfSight = false
 prompt.Enabled = true
 bound[console] = prompt.Triggered:Connect(function(player)
  if authorized(player) then openRemote:FireClient(player) end
 end)
end
for _, console in ipairs(CollectionService:GetTagged(CONSOLE_TAG)) do bindConsole(console) end
CollectionService:GetInstanceAddedSignal(CONSOLE_TAG):Connect(bindConsole)
CollectionService:GetInstanceRemovedSignal(CONSOLE_TAG):Connect(function(console)
 retrying[console] = nil
 local connection = bound[console]
 if connection then connection:Disconnect() end
 bound[console] = nil
 local part = consolePart(console)
 local prompt = part and part:FindFirstChild("CarrierBridgeProximityPrompt")
 if prompt then prompt:Destroy() end
end)

local analogByPlayer, engineByPlayer = {}, {}
local function finite(value)
 return typeof(value) == "number" and value == value and math.abs(value) < math.huge
end
local function applyAnalog(action, value)
 if action == "SetThrottle" then
  state:SetAttribute("Throttle", math.round(math.clamp(value, -1, 1) * 100) / 100)
 elseif action == "SetRudder" then
  state:SetAttribute("RudderAngle", math.round(math.clamp(value, -30, 30)))
 end
end
local function queueAnalog(player, action, value)
 local entries = analogByPlayer[player]
 if not entries then entries = {}; analogByPlayer[player] = entries end
 local entry = entries[action]
 if not entry then
  entry = {nextAllowed = 0, pending = nil, scheduled = false}
  entries[action] = entry
 end
 local now = os.clock()
 if now >= entry.nextAllowed then
  entry.pending = nil
  entry.nextAllowed = now + ANALOG_INTERVAL
  applyAnalog(action, value)
  return
 end
 entry.pending = value -- Coalesce newest value; never silently lose a release.
 if entry.scheduled then return end
 entry.scheduled = true
 task.delay(math.max(0, entry.nextAllowed - now) + 0.001, function()
  entry.scheduled = false
  local newest = entry.pending
  entry.pending = nil
  if newest ~= nil and authorized(player) then
   entry.nextAllowed = os.clock() + ANALOG_INTERVAL
   applyAnalog(action, newest)
  end
 end)
end

remote.OnServerEvent:Connect(function(player, data)
 if not authorized(player) or typeof(data) ~= "table" then return end
 local action = data.action
 if action == "SetThrottle" or action == "SetRudder" then
  if not finite(data.value) then return end
  queueAnalog(player, action, data.value)
  return
 end
 if action ~= "SetEngine" and action ~= "SetAllEngines" then return end
 if typeof(data.enabled) ~= "boolean" then return end
 local index = data.index
 if action == "SetEngine" and
  (typeof(index) ~= "number" or index % 1 ~= 0 or index < 1 or index > 4) then
  return
 end
 local last = engineByPlayer[player]
 if not last then last = {}; engineByPlayer[player] = last end
 local key = action == "SetEngine" and ("E"..index) or "ALL"
 local now = os.clock()
 if now - (last[key] or -math.huge) < ENGINE_INTERVAL then return end
 last[key] = now
 if action == "SetEngine" then
  if data.enabled and (state:GetAttribute("Engine"..index.."Health") or 0) <= 0 then return end
  state:SetAttribute("Engine"..index.."On", data.enabled)
 else
  for i = 1, 4 do
   if not data.enabled or (state:GetAttribute("Engine"..i.."Health") or 0) > 0 then
    state:SetAttribute("Engine"..i.."On", data.enabled)
   end
  end
 end
end)
Players.PlayerRemoving:Connect(function(player)
 analogByPlayer[player] = nil
 engineByPlayer[player] = nil
end)

-- Integration: CarrierDrive reads Throttle/RudderAngle and sets ShaftRPM,
-- ActualRudder, SpeedKnots and HeadingDegrees. Damage system sets health.
-- Do not modify telemetry from the client. No ship movement occurs here.
