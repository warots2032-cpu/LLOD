local Players = game:GetService("Players")
local GuiService = game:GetService("GuiService")
local Input = game:GetService("UserInputService")
local Nav = require(script.Parent.Navigation)
local Layout = require(script.Parent.Layout)
local FactionLayout = require(script.Parent.FactionLayout)

local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
local page,bg,start = Layout.mount(playerGui,Nav.request)
local factions,back,reveal = FactionLayout.mount(playerGui,Nav.request)

local function selectGamepad(input)
    if not input.Name:match("^Gamepad") then return end
    local screen = page.Enabled and page or factions.Enabled and factions
    if not screen then return end
    local selected = GuiService.SelectedObject
    if not selected or not selected:IsDescendantOf(screen) then
        GuiService.SelectedObject = page.Enabled and start or back
    end
end
local function refresh()
    local route = Nav.getPage()
    local entering = route=="FactionSelection" and not factions.Enabled
    page.Enabled = route=="MainMenu"
    factions.Enabled = route=="FactionSelection"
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
