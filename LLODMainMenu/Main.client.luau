local Players = game:GetService("Players")
local GuiService = game:GetService("GuiService")
local Input = game:GetService("UserInputService")
local Nav = require(script.Parent.Navigation)
local Layout = require(script.Parent.Layout)
local FactionLayout = require(script.Parent.FactionLayout)

local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
local page,bg,start = Layout.mount(playerGui,Nav.request)
local factions,back,reveal = FactionLayout.mount(playerGui,Nav.request)

local roles=require(script.Parent.RoleSelectionController).mount(playerGui)
local placeholder=Instance.new("ScreenGui")
placeholder.Name="LLODPreDeployment"
placeholder.ResetOnSpawn=false
placeholder.Enabled=false
placeholder.Parent=playerGui
local done=Instance.new("TextButton")
done.Size=UDim2.fromScale(1,1)
local theme=require(script.Parent.Theme)
done.BackgroundColor3=theme.canvas
done.TextColor3=theme.white
done.Font=theme.buttonFont
done.TextWrapped=true
done.TextSize=22
done.Parent=placeholder
done.Activated:Connect(function() Nav.request("RoleSelection") end)

local function selectGamepad(input)
    if not input.Name:match("^Gamepad") then return end
    local screen = page.Enabled and page or factions.Enabled and factions or roles.gui.Enabled and roles.gui or placeholder.Enabled and placeholder
    if not screen then return end
    local selected = GuiService.SelectedObject
    if not selected or not selected:IsDescendantOf(screen) then
        GuiService.SelectedObject = page.Enabled and start or factions.Enabled and back or roles.gui.Enabled and roles.back or done
    end
end
local function refresh()
    local route = Nav.getPage()
    local entering = route=="FactionSelection" and not factions.Enabled
    page.Enabled = route=="MainMenu"
    factions.Enabled = route=="FactionSelection"
    roles.show(route=="RoleSelection")
    placeholder.Enabled=route=="PreDeployment"
    local role=require(script.Parent.MenuSession).role
    if placeholder.Enabled and role then done.Text="PRE-DEPLOYMENT  ·  "..role.title.."\nBACK TO ROLE SELECTION" end
    bg.Enabled = page.Enabled or factions.Enabled
    local selected = GuiService.SelectedObject
    if selected and ((not page.Enabled and selected:IsDescendantOf(page))
        or (not factions.Enabled and selected:IsDescendantOf(factions))) then
        GuiService.SelectedObject = nil
    end
    if entering then reveal() end
    selectGamepad(Input:GetLastInputType())
end
Nav.Changed:Connect(refresh)
Input.LastInputTypeChanged:Connect(selectGamepad)
refresh()
