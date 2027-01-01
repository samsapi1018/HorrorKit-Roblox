-- Ward 13 DevKit | local Roblox Studio plugin | MIT
if not plugin then return end
local toolbar=plugin:CreateToolbar("Ward 13")
local button=toolbar:CreateButton("W13DevKitDock","Show or hide the Ward 13 authoring tools","","DevKit")
local info=DockWidgetPluginGuiInfo.new(Enum.InitialDockState.Right,false,false,370,720,300,390)
local dock=plugin:CreateDockWidgetPluginGuiAsync("HorrorKit_Ward13_DevKit",info)
dock.Title="Ward 13  /  DevKit"
local modules=script:WaitForChild("plugin")
local ui,ctx=require(modules.Workbench).new(plugin,dock)
for _,name in ipairs({"Install","Level","Scares","Actors","World","Play","Look","Audit"}) do
    local ok,err=pcall(function() require(modules[name]).build(ui,ctx,script) end)
    if not ok then
        ctx:status("Failed to load "..name..". Check Output.",true)
        warn("[Ward 13]",name,err)
    end
end
ui:show("Start")
local function sync() button:SetActive(dock.Enabled) end
dock:GetPropertyChangedSignal("Enabled"):Connect(sync)
button.Click:Connect(function() dock.Enabled=not dock.Enabled end)
sync()
