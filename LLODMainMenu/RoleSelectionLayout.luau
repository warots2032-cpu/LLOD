local Theme=require(script.Parent.Theme)
local Motion=require(script.Parent.Motion)
local Gui=game:GetService("GuiService")
local Layout={}
local function element(class,parent,props)
    local obj=Instance.new(class)
    for key,value in pairs(props) do obj[key]=value end
    obj.Parent=parent
    return obj
end
local function label(parent,value,size)
    return element("TextLabel",parent,{Text=value,TextSize=size,Font=Theme.buttonFont,TextColor3=Theme.white,
        BackgroundTransparency=1,TextWrapped=true})
end
local function button(parent,value)
    return element("TextButton",parent,{Text=value,TextSize=15,Font=Theme.buttonFont,TextColor3=Theme.ink,
        BackgroundColor3=Theme.primary,BorderSizePixel=0})
end
function Layout.mount(parent,goBack,act)
    local gui=element("ScreenGui",parent,{Name="LLODRoleSelection",Enabled=false,ResetOnSpawn=false,DisplayOrder=20})
    local page=element("Frame",gui,{Size=UDim2.fromScale(1,1),BackgroundColor3=Theme.canvas})
    local heading=label(page,"ROLE SELECTION",24)
    heading.Size=UDim2.new(1,0,0,34)
    local subtitle=label(page,"",16)
    subtitle.Position=UDim2.fromOffset(0,34)
    subtitle.Size=UDim2.new(1,0,0,22)
    local row=element("ScrollingFrame",page,{Position=UDim2.fromOffset(10,62),Size=UDim2.new(1,-20,1,-120),
        BackgroundTransparency=1,BorderSizePixel=0,ScrollingDirection=Enum.ScrollingDirection.X,
        AutomaticCanvasSize=Enum.AutomaticSize.X,CanvasSize=UDim2.new(),ScrollBarThickness=5})
    local flow=element("UIListLayout",row,{FillDirection=Enum.FillDirection.Horizontal,Padding=UDim.new(0,12),SortOrder=Enum.SortOrder.LayoutOrder})
    local back=button(page,"BACK")
    back.Size=UDim2.fromOffset(80,44)
    back.Position=UDim2.new(0,10,1,-50)
    back.Activated:Connect(goBack)
    local footer=label(page,Theme.stage.."  "..Theme.version,12)
    footer.AnchorPoint=Vector2.new(1,1)
    footer.Position=UDim2.new(1,-10,1,-8)
    footer.Size=UDim2.fromOffset(108,36)
    local indicator=label(page,"",14)
    indicator.Size=UDim2.fromOffset(76,44)
    indicator.Position=UDim2.new(.5,-38,1,-50)
    local cards={}
    local function resize()
        local width=math.clamp(row.AbsoluteSize.X-18,160,310)
        for _,c in ipairs(cards) do c.frame.Size=UDim2.new(0,width,1,-9) end
        indicator.Text=#cards>0 and string.format("%d / %d",math.clamp(math.floor(row.CanvasPosition.X/(width+12)+1.5),1,#cards),#cards) or ""
    end
    row:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
    row:GetPropertyChangedSignal("CanvasPosition"):Connect(resize)
    local function makeCard(index)
        local frame=element("ScrollingFrame",row,{LayoutOrder=index,CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y,
            ScrollingDirection=Enum.ScrollingDirection.Y,ScrollBarThickness=2,BackgroundColor3=Theme.secondary,BorderSizePixel=0})
        local list=element("UIListLayout",frame,{SortOrder=Enum.SortOrder.LayoutOrder,Padding=UDim.new(0,4),HorizontalAlignment=Enum.HorizontalAlignment.Center})
        local c={frame=frame}
        c.title=label(frame,"",19)
        c.image=element("ImageLabel",frame,{BackgroundColor3=Theme.backdrop,BorderSizePixel=0,ScaleType=Enum.ScaleType.Crop})
        c.desc=label(frame,"",15)
        c.rank=label(frame,"",14)
        c.primary=button(frame,"LOADING")
        c.buy=button(frame,"")
        local heights={50,96,0,30,44,44}
        c.desc.AutomaticSize=Enum.AutomaticSize.Y
        for i,o in ipairs({c.title,c.image,c.desc,c.rank,c.primary,c.buy}) do
            o.LayoutOrder=i
            o.Size=UDim2.new(1,-16,0,heights[i])
        end
        for _,b in ipairs({c.primary,c.buy}) do
            b.SelectionGained:Connect(function()
                row.CanvasPosition=Vector2.new(math.max(0,frame.AbsolutePosition.X-row.AbsolutePosition.X+row.CanvasPosition.X),0)
                frame.CanvasPosition=Vector2.new(0,math.max(0,b.AbsolutePosition.Y-frame.AbsolutePosition.Y+frame.CanvasPosition.Y+b.AbsoluteSize.Y-frame.AbsoluteSize.Y))
            end)
            b.Activated:Connect(function()
                if not c.data then return end
                if b==c.buy or c.data.price and not c.buy.Visible then act("buy",c.data)
                elseif c.data.action=="PLAY" then act("select",c.data) end
            end)
        end
        cards[index]=c
        return c
    end
    local function render(faction,data,status)
        subtitle.Text=status and faction.."  ·  "..status or faction
        for i,c in ipairs(cards) do c.frame.Visible=data~=nil and i<=#data end
        for i,d in ipairs(data or {}) do
            local c=cards[i] or makeCard(i)
            c.data=d
            c.title.Text=d.title
            c.desc.Text=d.description
            c.image.Image=d.image
            c.rank.Text=d.rank and (d.rank.name.." · "..d.rank.exp.." EXP") or ""
            c.primary.Text=d.action
            c.primary.Active=d.action=="PLAY" or (d.price~=nil and d.action:find("R$" ,1,true)~=nil)
            c.primary.Selectable=true
            c.buy.Visible=d.price~=nil and d.action:find("EXP",1,true)~=nil
            if c.buy.Visible then c.buy.Text="EARLY ACCESS · "..d.price.." R$" end
        end
        resize()
    end
    row.InputChanged:Connect(function(input)
        if input.UserInputType==Enum.UserInputType.MouseWheel then
            row.CanvasPosition=Vector2.new(math.max(0,row.CanvasPosition.X-input.Position.Z*76),0)
        end
    end)
    return {gui=gui,back=back,render=render,open=function()
        row.CanvasPosition=Vector2.zero
        heading.TextTransparency=1
        Motion.to(heading,Theme.motion.fade,{TextTransparency=0})
    end}
end
return Layout
