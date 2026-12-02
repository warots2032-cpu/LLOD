local Theme = require(script.Parent.Theme)
local Motion = require(script.Parent.Motion)
local Factions = require(script.Parent.Factions)
local FactionLayout = {}

local function make(class, name, parent, props)
    local obj = Instance.new(class)
    obj.Name = name
    for key, value in pairs(props) do obj[key] = value end
    obj.Parent = parent
    return obj
end

local function text(parent, name, value, size, font)
    return make("TextLabel", name, parent, {
        Text = value, TextSize = size, Font = font, TextColor3 = Theme.white,
        BackgroundTransparency = 1, BorderSizePixel = 0,
    })
end

local function target(parent, name, action)
    local button = make("TextButton", name, parent, {
        Text = "", BorderSizePixel = 0, AutoButtonColor = false,
        BackgroundColor3 = Theme.secondary, Selectable = true,
    })
    local stroke = make("UIStroke", "Border", button, {
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = Theme.border, Thickness = 1,
    })
    local hover, focus = false, false
    local function paint()
        local active = hover or focus
        Motion.to(button, Theme.motion.hover, {BackgroundColor3 = active and Theme.secondaryHover or Theme.secondary})
        Motion.to(stroke, Theme.motion.hover, {Color = active and Theme.white or Theme.border,
            Thickness = active and 2 or 1})
    end
    button.MouseEnter:Connect(function() hover = true; paint() end)
    button.MouseLeave:Connect(function() hover = false; paint() end)
    button.SelectionGained:Connect(function() focus = true; paint() end)
    button.SelectionLost:Connect(function() focus = false; paint() end)
    button.Activated:Connect(action)
    return button
end

local function card(parent, faction, navigate)
    local b = target(parent, faction.id, function()
        navigate("RoleSelection", faction.id)
    end)
    make("ImageLabel", "Preview", b, {
        Size = UDim2.new(1,0,1,-98), BackgroundColor3 = faction.accent,
        Image = faction.image, ScaleType = Enum.ScaleType.Crop, BorderSizePixel = 0,
    })
    local name = text(b, "FactionName", faction.name, 26, Theme.titleFont)
    name.Position, name.Size = UDim2.new(0,16,1,-94), UDim2.new(1,-32,0,38)
    name.TextXAlignment = Enum.TextXAlignment.Left
    local selectLabel = text(b, "Select", "SELECT", 15, Theme.buttonFont)
    selectLabel.Position, selectLabel.Size = UDim2.new(0,16,1,-49), UDim2.new(1,-32,0,36)
    selectLabel.BackgroundTransparency, selectLabel.BackgroundColor3 = 0, faction.accent
    return b
end

function FactionLayout.mount(playerGui, navigate)
    local page = make("ScreenGui","LLOD_FactionSelection",playerGui,{
        DisplayOrder = 31, ResetOnSpawn = false, Enabled = false,
        ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    })
    local view = make("ScrollingFrame","SafeArea",page,{
        Size = UDim2.fromScale(1,1), ScrollingDirection = Enum.ScrollingDirection.Y,
        CanvasSize = UDim2.new(), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 3,
    })
    local content = make("CanvasGroup","Content",view,{BackgroundTransparency = 1})
    local back = target(content,"Back",function() navigate("MainMenu") end)
    text(back,"Label","BACK",15,Theme.buttonFont).Size = UDim2.fromScale(1,1)
    local heading = text(content,"Heading","SELECT FACTION",32,Theme.titleFont)
    heading.TextScaled = true
    make("UITextSizeConstraint","Limits",heading,{MinTextSize = 14, MaxTextSize = 36})
    local hint = text(content,"Instruction","Choose your faction to continue.",16,Theme.metaFont)
    hint.TextColor3, hint.TextWrapped = Theme.muted, true
    local left = card(content,Factions[1],navigate)
    local right = card(content,Factions[2],navigate)
    local footer = text(content,"Build","LLOD   /   "..Theme.stage.."   /   v"..Theme.version,13,Theme.metaFont)
    footer.TextColor3,footer.TextXAlignment = Theme.muted,Enum.TextXAlignment.Left

    local function resize()
        local w,h = view.AbsoluteSize.X,view.AbsoluteSize.Y
        if w<=0 or h<=0 then return end
        local pad = math.clamp(math.floor(w*.045),Theme.layout.minPad,48)
        local span = math.min(1000,math.max(1,w-2*pad))
        local x = math.floor((w-span)/2)
        local gap = Theme.layout.gap*2
        local stacked = span < 450
        local width = stacked and span or math.floor((span-gap)/2)
        local height = math.clamp(math.floor(width*.56)+98,186,380)
        local y = math.clamp(math.floor(h*.28),168,280)
        back.Position,back.Size = UDim2.fromOffset(pad,12),UDim2.fromOffset(88,48)
        heading.Position,heading.Size = UDim2.fromOffset(x,y-100),UDim2.fromOffset(span,42)
        hint.Position,hint.Size = UDim2.fromOffset(x,y-58),UDim2.fromOffset(span,46)
        left.Position,left.Size = UDim2.fromOffset(x,y),UDim2.fromOffset(width,height)
        local rightY = stacked and y+height+gap or y
        right.Position,right.Size = UDim2.fromOffset(stacked and x or x+width+gap,rightY),left.Size
        local bottom = math.max(rightY+height+24,h-38)
        footer.Position,footer.Size = UDim2.fromOffset(pad,bottom),UDim2.fromOffset(w-2*pad,22)
        content.Size = UDim2.new(1,0,0,bottom+38)
        view.CanvasSize = UDim2.fromOffset(0,bottom+38)
        back.NextSelectionDown = left
        left.NextSelectionRight,right.NextSelectionLeft = right,left
        left.NextSelectionDown = stacked and right or back
        right.NextSelectionUp = stacked and left or back
        left.NextSelectionUp,right.NextSelectionDown = back,back
    end
    view:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
    resize()
    local function reveal()
        resize()
        view.CanvasPosition = Vector2.zero
        Motion.reveal(content,0,Theme.motion.fade)
    end
    return page, back, reveal
end
return FactionLayout
