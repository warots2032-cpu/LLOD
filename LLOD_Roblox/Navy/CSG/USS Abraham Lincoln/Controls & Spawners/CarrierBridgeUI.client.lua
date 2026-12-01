-- CarrierBridgeUI.client.lua (v2)
-- INSTALL: StarterPlayer > StarterPlayerScripts > LocalScript.
-- Shows bridge controls near tagged CarrierConsole helm / lee-helm consoles.
-- This UI sends ORDERS; CarrierDrive supplies actual speed, heading, RPM, rudder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local CollectionService = game:GetService("CollectionService")
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local MAX_DISTANCE = 10

-- Wait for the server to create these; never silently substitute a fake remote.
local remote = ReplicatedStorage:WaitForChild("CarrierBridgeCommand", 10)
local stateFolder = ReplicatedStorage:WaitForChild("CarrierBridgeState", 10)
local openRemote = ReplicatedStorage:WaitForChild("CarrierBridgeOpen", 10)
local connected = remote ~= nil and stateFolder ~= nil and openRemote ~= nil
if not connected then
 warn("[CarrierBridgeUI] Server bridge objects missing. Install CarrierBridgeServer.server.lua.")
end

local old = playerGui:FindFirstChild("CarrierBridgeUI")
if old then old:Destroy() end

local C = {
 bg = Color3.fromRGB(5,16,28), panel = Color3.fromRGB(9,28,45),
 panel2 = Color3.fromRGB(13,36,57), edge = Color3.fromRGB(54,144,202),
 faint = Color3.fromRGB(29,72,105), text = Color3.fromRGB(227,243,255),
 muted = Color3.fromRGB(142,185,214), green = Color3.fromRGB(61,237,124),
 red = Color3.fromRGB(255,103,122),
}
local function make(className, parent, props)
 local item = Instance.new(className)
 for key, value in pairs(props or {}) do item[key] = value end
 item.Parent = parent
 return item
end
local function corner(item, radius)
 make("UICorner", item, {CornerRadius = UDim.new(0, radius or 8)})
end
local function stroke(item, color, thickness)
 make("UIStroke", item, {Color = color or C.edge, Thickness = thickness or 1})
end
local function txt(parent, value, x, y, w, h, size, bold, color, alignment)
 return make("TextLabel", parent, {
  Text = value, Position = UDim2.fromOffset(x,y), Size = UDim2.fromOffset(w,h),
  BackgroundTransparency = 1, Font = bold and Enum.Font.GothamBold or Enum.Font.Gotham,
  TextSize = size or 15, TextColor3 = color or C.text,
  TextXAlignment = alignment or Enum.TextXAlignment.Left,
  TextYAlignment = Enum.TextYAlignment.Center,
 })
end
local function panel(parent,x,y,w,h,titleText)
 local item = make("Frame",parent,{
  Position=UDim2.fromOffset(x,y),Size=UDim2.fromOffset(w,h),BackgroundColor3=C.panel,
 })
 corner(item,9); stroke(item)
 if titleText then txt(item,titleText,14,7,w-28,25,16,true) end
 return item
end
local function btn(parent,value,x,y,w,h,callback)
 local item=make("TextButton",parent,{
  Text=value,Position=UDim2.fromOffset(x,y),Size=UDim2.fromOffset(w,h),
  BackgroundColor3=C.panel2,TextColor3=C.text,Font=Enum.Font.GothamBold,
  TextSize=13,AutoButtonColor=true,
 })
 corner(item,6);stroke(item,C.edge)
 item.Activated:Connect(callback)
 return item
end

local function consolePart(console)
 if console:IsA("BasePart") then return console end
 if console:IsA("Model") then
  return console.PrimaryPart or console:FindFirstChildWhichIsA("BasePart",true)
 end
 return nil
end
local function nearConsole()
 local character=player.Character
 local root=character and character:FindFirstChild("HumanoidRootPart")
 local human=character and character:FindFirstChildOfClass("Humanoid")
 if not root or not human or human.Health<=0 then return false end
 for _, console in ipairs(CollectionService:GetTagged("CarrierConsole")) do
  if console:IsDescendantOf(workspace) then
   local kind=console:GetAttribute("Kind")
   if kind=="helm" or kind=="engine" then
    local part=consolePart(console)
    if part and (part.Position-root.Position).Magnitude<=MAX_DISTANCE then return true end
   end
  end
 end
 return false
end

local gui=make("ScreenGui",playerGui,{
 Name="CarrierBridgeUI",ResetOnSpawn=false,IgnoreGuiInset=true,DisplayOrder=20,
})
local openButton=make("TextButton",gui,{
 Text="BRIDGE CONTROLS  [F6]",Size=UDim2.fromOffset(196,42),
 Position=UDim2.new(0,16,1,-58),BackgroundColor3=C.panel,TextColor3=C.text,
 Font=Enum.Font.GothamBold,TextSize=13,Visible=false,
})
corner(openButton,7);stroke(openButton)

local root=make("Frame",gui,{
 Name="BridgePanel",AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromScale(.5,.5),
 Size=UDim2.fromOffset(1120,660),BackgroundColor3=C.bg,Visible=false,
})
corner(root,12);stroke(root,C.edge,2)
local scaler=make("UIScale",root,{Scale=1})
local cameraConnection
local function rescale()
 local camera=workspace.CurrentCamera
 if not camera then return end
 local viewport=camera.ViewportSize
 scaler.Scale=math.min(1,math.max(.27,math.min((viewport.X-28)/1120,(viewport.Y-28)/660)))
end
local function bindCamera()
 if cameraConnection then cameraConnection:Disconnect() end
 local camera=workspace.CurrentCamera
 if camera then
  cameraConnection=camera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
 end
 rescale()
end
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(bindCamera)
bindCamera()

local function setOpen(value)
 root.Visible=value and connected and nearConsole() or false
 openButton.Visible=connected and nearConsole() and not root.Visible
end
openButton.Activated:Connect(function() setOpen(true) end)
UserInputService.InputBegan:Connect(function(input,processed)
 if not processed and input.KeyCode==Enum.KeyCode.F6 then
  setOpen(not root.Visible)
 end
end)
if openRemote then
 openRemote.OnClientEvent:Connect(function() setOpen(true) end)
end

txt(root,"USS ABRAHAM LINCOLN (CVN-72)",20,12,760,34,25,true)
txt(root,"BRIDGE CONTROL  —  NAVIGATION & PROPULSION",20,46,760,20,13,false,C.muted)
local clock=txt(root,"UTC --:--:--",836,22,160,24,13,true,C.muted,Enum.TextXAlignment.Right)
local exit=btn(root,"EXIT  ×",1007,18,94,40,function()setOpen(false)end)
exit.BackgroundColor3=Color3.fromRGB(100,31,46)

local map=panel(root,18,90,292,230,"NAVIGATION GRID")
txt(map,"MAP (PENDING)",154,9,125,20,11,false,C.muted,Enum.TextXAlignment.Right)
for i=1,8 do
 make("Frame",map,{Position=UDim2.fromOffset(10+i*30,38),
  Size=UDim2.fromOffset(1,180),BackgroundColor3=C.faint,BorderSizePixel=0})
end
for i=1,5 do
 make("Frame",map,{Position=UDim2.fromOffset(10,30+i*30),
  Size=UDim2.fromOffset(272,1),BackgroundColor3=C.faint,BorderSizePixel=0})
end
txt(map,"N",133,40,25,20,14,true,C.text,Enum.TextXAlignment.Center)
txt(map,"▲",130,61,30,18,15,true,C.muted,Enum.TextXAlignment.Center)
local ship=make("Frame",map,{
 Position=UDim2.fromOffset(139,102),Size=UDim2.fromOffset(14,79),BackgroundColor3=C.text,
})
corner(ship,4)
make("Frame",map,{
 Position=UDim2.fromOffset(151,124),Size=UDim2.fromOffset(5,20),BackgroundColor3=C.muted,
})

local speed=panel(root,325,90,228,105,"SPEED — ACTUAL")
local speedText=txt(speed,"0.0 kn",12,38,204,57,35,true,C.text,Enum.TextXAlignment.Center)
local heading=panel(root,566,90,228,105,"HEADING — ACTUAL")
local headingText=txt(heading,"000°",12,38,204,57,35,true,C.text,Enum.TextXAlignment.Center)
local shipPanel=panel(root,808,90,294,230,"SHIP ICON")
local hull=make("Frame",shipPanel,{
 Position=UDim2.fromOffset(30,84),Size=UDim2.fromOffset(232,39),
 BackgroundColor3=Color3.fromRGB(42,96,136),
})
corner(hull,13);stroke(hull,C.edge)
make("Frame",shipPanel,{
 Position=UDim2.fromOffset(160,71),Size=UDim2.fromOffset(50,13),
 BackgroundColor3=Color3.fromRGB(55,119,157),
})
local shipSummary=txt(shipPanel,"ENG (4)       PROP (4)       RUD (2)",
 16,174,260,22,12,true,C.green,Enum.TextXAlignment.Center)
local linkStatus=txt(shipPanel,connected and "BRIDGE ONLINE" or "BRIDGE OFFLINE",
 16,194,260,22,12,true,connected and C.muted or C.red,Enum.TextXAlignment.Center)

local function get(key, fallback)
 if stateFolder then
  local value=stateFolder:GetAttribute(key)
  if value~=nil then return value end
 end
 return fallback
end

local pending={}
local function command(action,data,force)
 if not connected then return end
 data=data or {}
 data.action=action
 if action=="SetThrottle" or action=="SetRudder" then
  if force then
   pending[action]=nil
   remote:FireServer(data) -- Final value must be sent on release.
  else
   pending[action]=data
  end
 elseif remote then
  remote:FireServer(data)
 end
end
task.spawn(function()
 while gui.Parent do
  task.wait(.10) -- At most 10 analog updates/sec per action while dragging.
  if connected and nearConsole() then
   for action,data in pairs(pending) do
    remote:FireServer(data)
    pending[action]=nil
   end
  else
   table.clear(pending)
  end
 end
end)

local power=panel(root,325,207,469,113,"ENGINE POWER (4)")
local engineButtons={}
local refresh
local function setEngine(i,on)
 command("SetEngine",{index=i,enabled=on},true)
end
btn(power,"ALL ON",12,45,86,44,function()
 command("SetAllEngines",{enabled=true},true)
end)
btn(power,"ALL OFF",108,45,86,44,function()
 command("SetAllEngines",{enabled=false},true)
end)
for i=1,4 do
 local index=i
 engineButtons[i]=btn(power,"E"..i.."\nON",202+(i-1)*64,45,58,44,function()
  setEngine(index,not (get("Engine"..index.."On",false)==true))
 end)
end

local controls=panel(root,18,340,523,297,"CONTROLS")
local function slider(parent,label,y,minVal,maxVal,initial,format,onChange,actualLabel)
 local area=panel(parent,13,y,497,117,label)
 local actual=txt(area,actualLabel,268,8,207,25,12,true,C.muted,Enum.TextXAlignment.Right)
 local track=make("Frame",area,{
  Position=UDim2.fromOffset(24,52),Size=UDim2.fromOffset(448,11),
  BackgroundColor3=C.faint,
 })
 corner(track,6);stroke(track,C.edge)
 local knob=make("TextButton",area,{
  Text="",Size=UDim2.fromOffset(26,36),Position=UDim2.fromOffset(24,40),
  BackgroundColor3=Color3.fromRGB(118,164,197),AutoButtonColor=false,ZIndex=4,
 })
 corner(knob,5);stroke(knob,C.text)
 txt(area,format(minVal),18,79,100,22,12,true,C.muted)
 local center=txt(area,format(0),175,79,148,22,12,true,C.text,Enum.TextXAlignment.Center)
 txt(area,format(maxVal),378,79,101,22,12,true,C.muted,Enum.TextXAlignment.Right)
 local dragging=false
 local dragTouch=nil
 local value=initial
 local function update(nextValue,send,force)
  value=math.clamp(nextValue,minVal,maxVal)
  local t=(value-minVal)/(maxVal-minVal)
  knob.Position=UDim2.fromOffset(math.floor(24+t*(448-26)),40)
  center.Text=format(value)
  if send then onChange(value,force==true) end
 end
 local function fromInput(input)
  local x=input.Position.X
  local leftX=track.AbsolutePosition.X
  -- Knob center travels from the left edge to the right edge of the track.
  local t=math.clamp((x-leftX)/math.max(1,track.AbsoluteSize.X),0,1)
  update(minVal+t*(maxVal-minVal),true,false)
 end
 local function begin(input)
  if input.UserInputType==Enum.UserInputType.MouseButton1 or
   input.UserInputType==Enum.UserInputType.Touch then
   dragging=true
   dragTouch=input.UserInputType==Enum.UserInputType.Touch and input or nil
   fromInput(input)
  end
 end
 knob.InputBegan:Connect(begin)
 track.InputBegan:Connect(begin)
 UserInputService.InputChanged:Connect(function(input)
  if not dragging then return end
  if dragTouch then
   if input==dragTouch then fromInput(input) end
  elseif input.UserInputType==Enum.UserInputType.MouseMovement then
   fromInput(input)
  end
 end)
 UserInputService.InputEnded:Connect(function(input)
  if not dragging then return end
  local released=dragTouch and input==dragTouch or
   (not dragTouch and input.UserInputType==Enum.UserInputType.MouseButton1)
  if released then
   fromInput(input)
   dragging=false
   dragTouch=nil
   onChange(value,true) -- Force the last value even if the last move was throttled.
  end
 end)
 update(initial,false,false)
 return update,function()return dragging end,actual
end

local setThrottle,throttleDragging,actualShaft=slider(
 controls,"THROTTLE ORDER",40,-1,1,0,function(v)
  if math.abs(v)<.025 then return "STOP" end
  return (v>0 and "AHEAD " or "ASTERN ")..math.floor(math.abs(v)*100+.5).."%"
 end,function(v,force)
  local normalized=math.abs(v)<.025 and 0 or math.floor(v*100+.5)/100
  command("SetThrottle",{value=normalized},force)
 end,"SHAFT 0 RPM"
)
local setRudder,rudderDragging,actualRudder=slider(
 controls,"RUDDER ORDER",168,-30,30,0,function(v)
  local degrees=math.floor(math.abs(v)+.5)
  return degrees==0 and "MIDSHIPS 0°" or
   ((v<0 and "PORT " or "STBD ")..degrees.."°")
 end,function(v,force)
  command("SetRudder",{value=math.floor(v+.5)},force)
 end,"ACTUAL MIDSHIPS 0°"
)

local status=panel(root,554,340,548,297,"SYSTEM STATUS")
local statusRows={}
local function statusRow(label,x,y)
 local stateLabel=txt(status,"ON",x+68,y,50,26,12,true,C.green)
 local hp=txt(status,"100%",x+118,y,52,26,12,false,C.muted,Enum.TextXAlignment.Right)
 txt(status,label,x,y,62,26,13,true)
 statusRows[label]={status=stateLabel,hp=hp}
end
for i=1,4 do statusRow("E"..i,18,48+(i-1)*48) end
for i=1,4 do statusRow("P"..i,199,48+(i-1)*48) end
for i=1,2 do statusRow("R"..i,383,71+(i-1)*78) end
make("Frame",status,{
 Position=UDim2.fromOffset(187,47),Size=UDim2.fromOffset(1,220),BackgroundColor3=C.faint,
})
make("Frame",status,{
 Position=UDim2.fromOffset(375,47),Size=UDim2.fromOffset(1,220),BackgroundColor3=C.faint,
})

refresh=function()
 speedText.Text=string.format("%.1f kn",tonumber(get("SpeedKnots",0)) or 0)
 headingText.Text=string.format("%03d°",
  math.floor(((tonumber(get("HeadingDegrees",0)) or 0)%360)+.5)%360)
 local rpm=tonumber(get("ShaftRPM",0)) or 0
 actualShaft.Text=string.format("SHAFT %.0f RPM",rpm)
 local rudder=tonumber(get("ActualRudder",0)) or 0
 local rudderDirection=rudder<-.5 and "PORT " or rudder>.5 and "STBD " or "MIDSHIPS "
 actualRudder.Text=string.format("ACTUAL %s%.0f°",rudderDirection,math.abs(rudder))
 local enginesOK,propsOK,ruddersOK=0,0,0
 for i=1,4 do
  local on=get("Engine"..i.."On",false)==true
  local health=math.clamp(tonumber(get("Engine"..i.."Health",0)) or 0,0,100)
  local working=on and health>0
  if working then enginesOK+=1 end
  local button=engineButtons[i]
  button.Text="E"..i.."\n"..(working and "ON" or "OFF")
  button.TextColor3=working and C.green or C.red
  button.BackgroundColor3=working and Color3.fromRGB(9,53,36) or Color3.fromRGB(67,27,39)
  local row=statusRows["E"..i]
  row.status.Text=working and "ON" or health<=0 and "FAIL" or "OFF"
  row.status.TextColor3=working and C.green or C.red
  row.hp.Text=string.format("%d%%",health)
  local ph=math.clamp(tonumber(get("Propeller"..i.."Health",0)) or 0,0,100)
  if ph>0 then propsOK+=1 end
  local prop=statusRows["P"..i]
  prop.status.Text=ph>0 and "READY" or "FAIL"
  prop.status.TextColor3=ph>0 and C.green or C.red
  prop.hp.Text=string.format("%d%%",ph)
 end
 for i=1,2 do
  local rh=math.clamp(tonumber(get("Rudder"..i.."Health",0)) or 0,0,100)
  if rh>0 then ruddersOK+=1 end
  local row=statusRows["R"..i]
  row.status.Text=rh>0 and "READY" or "FAIL"
  row.status.TextColor3=rh>0 and C.green or C.red
  row.hp.Text=string.format("%d%%",rh)
 end
 shipSummary.Text=string.format("ENG (%d/4)    PROP (%d/4)    RUD (%d/2)",
  enginesOK,propsOK,ruddersOK)
 shipSummary.TextColor3=enginesOK==4 and propsOK==4 and ruddersOK==2 and C.green or C.red
 if stateFolder then
  if not throttleDragging() then
   setThrottle(tonumber(get("Throttle",0)) or 0,false,false)
  end
  if not rudderDragging() then
   setRudder(tonumber(get("RudderAngle",0)) or 0,false,false)
  end
 end
end
refresh()
if stateFolder then stateFolder.AttributeChanged:Connect(refresh) end

task.spawn(function()
 while gui.Parent do
  clock.Text="UTC "..os.date("!%H:%M:%S")
  task.wait(1) -- Avoid updating a static clock on every Heartbeat.
 end
end)
task.spawn(function()
 while gui.Parent do
  task.wait(.25)
  local near=connected and nearConsole()
  if root.Visible and not near then setOpen(false) end
  openButton.Visible=near and not root.Visible
 end
end)
