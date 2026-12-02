local T = require(script.Parent.Theme)
local M = require(script.Parent.Motion)
local Layout = {}
local function make(class, name, parent, props)
    local obj = Instance.new(class)
    obj.Name = name
    for key, value in pairs(props) do obj[key] = value end
    obj.Parent = parent
    return obj
end
local full = UDim2.fromScale(1, 1)
local function label(parent, name, text, font, color)
    return make("TextLabel",name,parent,{Text=text, Font=font, TextColor3=color,
        BackgroundTransparency=1, TextXAlignment=Enum.TextXAlignment.Left, BorderSizePixel=0})
end
local function layer(parent,name)
    return make("CanvasGroup",name,parent,{BackgroundTransparency=1,BorderSizePixel=0})
end
local function button(parent, title, primary, action)
    local normal = primary and T.primary or T.secondary
    local hover = primary and T.primaryHover or T.secondaryHover
    local b = make("TextButton",title,parent,{Text="", AutoButtonColor=false, Selectable=true,
        Active=true, BackgroundColor3=normal, BorderSizePixel=0})
    local outline = make("UIStroke","Outline",b,{ApplyStrokeMode=Enum.ApplyStrokeMode.Border,
        Color=T.border,Thickness=1})
    local scale = make("UIScale","PressScale",b,{Scale=1})
    local fg = primary and T.ink or T.white
    local text = label(b,"Label",title,T.buttonFont,fg)
    text.Position, text.Size, text.TextSize = UDim2.fromOffset(20,0), UDim2.new(1,-68,1,0), 17
    local arrow = label(b,"Arrow","→",T.buttonFont,fg)
    arrow.Position, arrow.Size, arrow.TextSize = UDim2.new(1,-40,0,0), UDim2.new(0,32,1,0), 22
    local over, focused = false,false
    local function paint()
        M.to(b,T.motion.hover,{BackgroundColor3=(over or focused) and hover or normal})
        outline.Thickness = focused and 3 or 1
        outline.Color = focused and T.white or T.border
    end
    b.MouseEnter:Connect(function() over=true; paint() end)
    b.MouseLeave:Connect(function() over=false; paint() end)
    b.SelectionGained:Connect(function() focused=true; paint() end)
    b.SelectionLost:Connect(function() focused=false; paint() end)
    b.Activated:Connect(function()
        if not action() then return end
        M.to(scale,T.motion.press,{Scale=.978})
        task.delay(T.motion.press,function()
            if b.Parent then M.to(scale,T.motion.hover,{Scale=1}) end
        end)
    end)
    return b
end
function Layout.mount(playerGui, navigate)
    local function screen(name,order,insets)
        return make("ScreenGui",name,playerGui,{ResetOnSpawn=false,DisplayOrder=order,
            ScreenInsets=insets,ZIndexBehavior=Enum.ZIndexBehavior.Sibling})
    end
    local bg = screen("LLOD_MenuBackground",30,Enum.ScreenInsets.None)
    bg.ClipToDeviceSafeArea = false
    local page = screen("LLOD_MainMenu",31,Enum.ScreenInsets.CoreUISafeInsets)
    local base = make("Frame","Base",bg,{Size=full,BackgroundColor3=T.canvas,BorderSizePixel=0})
    local scene = layer(base,"Background")
    scene.Size=full
    local host = make("Frame","EnvironmentPreview",scene,{Size=full,BackgroundTransparency=1})
    make("ImageLabel","Backdrop",host,{Size=full,Image=T.backgroundImage,ScaleType=Enum.ScaleType.Crop,
        BackgroundColor3=T.backdrop,BorderSizePixel=0})
    if T.mountPreview then T.mountPreview(host) end
    local shade = make("Frame","ReadabilityOverlay",scene,{Size=full,BackgroundColor3=T.shade,BorderSizePixel=0})
    make("UIGradient","SideFalloff",shade,{Transparency=NumberSequence.new({
        NumberSequenceKeypoint.new(0,.07),NumberSequenceKeypoint.new(.54,.28),NumberSequenceKeypoint.new(1,.66)})})
    local view = make("ScrollingFrame","SafeArea",page,{Size=full,CanvasSize=UDim2.new(),
        ScrollingDirection=Enum.ScrollingDirection.Y,BackgroundTransparency=1,BorderSizePixel=0,ScrollBarThickness=3})
    local heading,actions,footer = layer(view,"Heading"),layer(view,"Actions"),layer(view,"Footer")
    local meta=label(heading,"Identifier","LLOD   /   "..T.stage,T.metaFont,T.accent)
    local title=label(heading,"Title","LAST LINE\nOF DEFENSE",T.titleFont,T.white)
    title.TextScaled=true
    make("UITextSizeConstraint","TitleLimits",title,{MinTextSize=16,MaxTextSize=66})
    local start=button(actions,"START",true,function() return navigate("FactionSelection") end)
    local store=button(actions,"STORE",false,function() return navigate("Store") end)
    start.NextSelectionDown,store.NextSelectionUp=store,start
    start.NextSelectionUp,store.NextSelectionDown=store,start
    local caption=label(footer,"Build","LLOD   /   "..T.stage.."   /   v"..T.version,T.metaFont,T.muted)
    caption.Size,caption.TextSize=full,13
    local function resize()
        local w,h=view.AbsoluteSize.X,view.AbsoluteSize.Y
        if w<=0 or h<=0 then return end
        local cfg=T.layout
        local pad=math.clamp(math.floor(w*.07),cfg.minPad,cfg.maxPad)
        local width=math.max(1,math.min(w-2*pad,cfg.maxWidth))
        local top=math.clamp(math.floor(h*.14),14,110)
        local titleH=math.clamp(math.floor(math.min(width*.36,h*.23)),68,148)
        local btnH=math.clamp(math.floor(h*.079),cfg.buttonMin,cfg.buttonMax)
        local btnW=math.min(width,375)
        heading.Position,heading.Size=UDim2.fromOffset(pad,top),UDim2.fromOffset(width,titleH+26)
        meta.Size,meta.TextSize=UDim2.new(1,0,0,20),14
        title.Position,title.Size=UDim2.fromOffset(0,26),UDim2.new(1,0,0,titleH)
        local y=top+26+titleH+math.clamp(h*.05,14,44)
        local actionH=btnH*2+cfg.gap+6
        actions.Position,actions.Size=UDim2.fromOffset(pad-3,y),UDim2.fromOffset(btnW+6,actionH)
        for i,b in ipairs({start,store}) do
            b.Size=UDim2.fromOffset(btnW,btnH)
            b.Position=UDim2.fromOffset(3,3+(i-1)*(btnH+cfg.gap))
        end
        local footY=math.max(y+actionH+16,h-38)
        footer.Position,footer.Size=UDim2.fromOffset(pad,footY),UDim2.fromOffset(width,22)
        view.CanvasSize=UDim2.fromOffset(0,footY+38)
    end
    view:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
    resize()
    M.reveal(scene,0,T.motion.fade)
    M.reveal(heading,T.motion.title,T.motion.fade)
    M.reveal(actions,T.motion.buttons,T.motion.fade)
    M.reveal(footer,T.motion.footer,T.motion.fade)
    return page,bg,start,store
end
return Layout
