-- Entry point of the local Studio plugin. Only button clicks edit a place.
if not plugin then return end
local Selection = game:GetService("Selection")
local Settings = require(script.HorrorKit.EnemySettings)
local Actions = require(script.StudioActions)

local toolbar = plugin:CreateToolbar("HorrorKit")
local toggle = toolbar:CreateButton("HorrorKitEnemies", "Install and configure enemy AI", "", "Enemy setup")
toggle.ClickableWhenViewportHidden = true
local info = DockWidgetPluginGuiInfo.new(Enum.InitialDockState.Right, false, false, 350, 660, 290, 320)
local widget = plugin:CreateDockWidgetPluginGuiAsync("HorrorKitEnemySetup", info)
widget.Title = "HorrorKit  /  Enemy setup"

local rgb = Color3.fromRGB
local bg, panel, edge = rgb(22, 25, 31), rgb(36, 42, 51), rgb(55, 64, 77)
local ink, muted, mint, amber = rgb(240, 244, 247), rgb(181, 194, 207), rgb(108, 227, 194), rgb(255, 196, 116)
local function create(class, parent, properties)
    local obj = Instance.new(class)
    for key, value in pairs(properties) do obj[key] = value end
    obj.Parent = parent
    return obj
end
local function rounded(obj)
    create("UICorner", obj, { CornerRadius = UDim.new(0, 6) })
    return obj
end

local body = create("Frame", widget, {
    Size = UDim2.fromScale(1, 1), BackgroundColor3 = bg, BorderSizePixel = 0,
})
local scroll = create("ScrollingFrame", body, {
    Position = UDim2.fromOffset(12, 8), Size = UDim2.new(1, -16, 1, -116),
    AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.fromOffset(0, 0),
    ScrollingDirection = Enum.ScrollingDirection.Y, ScrollBarThickness = 4,
    BackgroundTransparency = 1, BorderSizePixel = 0,
})
create("UIListLayout", scroll, { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 6) })
local order = 0
local function row(height)
    order = order + 1
    return create("Frame", scroll, {
        Size = UDim2.new(1, -9, 0, height), BackgroundTransparency = 1, LayoutOrder = order,
    })
end
local function label(parent, text, color, size, bold)
    return create("TextLabel", parent, {
        Text = text, TextColor3 = color, TextSize = size, BackgroundTransparency = 1,
        Font = bold and Enum.Font.GothamBold or Enum.Font.Gotham, TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd, Size = UDim2.fromScale(1, 1),
    })
end
local function button(parent, text, primary)
    return rounded(create("TextButton", parent, {
        Text = text, Font = Enum.Font.GothamBold, TextSize = 14, BorderSizePixel = 0,
        BackgroundColor3 = primary and mint or panel, TextColor3 = primary and bg or ink,
        Size = UDim2.fromScale(1, 1),
    }))
end

label(row(24), "01   /   PLACE", mint, 12, true)
local install = button(row(34), "Install runtime", true)
local arena = button(row(32), "Add arena to blank Baseplate")
label(row(26), "02   /   SELECTED ENEMY", mint, 12, true)
local name = label(row(24), "", ink, 17, true)
local presets = row(34)
local hunter, listener = button(presets, "Hunter"), button(presets, "Listener")
hunter.Size, listener.Size = UDim2.new(0.5, -3, 1, 0), UDim2.new(0.5, -3, 1, 0)
listener.Position = UDim2.new(0.5, 3, 0, 0)
label(row(22), "Presets reset the form. Apply to save.", muted, 12)
local rows, boxes = {}, {}
for _, field in ipairs(Settings.fields) do
    local line = row(31)
    rows[field.key] = line
    label(line, field.label, ink, 13).Size = UDim2.new(1, -86, 1, 0)
    boxes[field.key] = rounded(create("TextBox", line, {
        Name = field.key, Size = UDim2.new(0, 80, 1, 0), Position = UDim2.new(1, -80, 0, 0),
        Text = "", Font = Enum.Font.Code, TextSize = 15, ClearTextOnFocus = false,
        TextColor3 = ink, BackgroundColor3 = panel, BorderSizePixel = 0, ClipsDescendants = true,
    }))
end
local apply = button(body, "Apply to rig", true)
apply.Position, apply.Size = UDim2.new(0, 12, 1, -96), UDim2.new(1, -24, 0, 36)
local status = label(body, "", muted, 13)
status.Position, status.Size = UDim2.new(0, 12, 1, -56), UDim2.new(1, -24, 0, 52)
status.TextTruncate, status.TextWrapped = Enum.TextTruncate.None, true

local current, blind
local function report(ok, message)
    status.Text, status.TextColor3 = message, ok and muted or amber
    install.Text = Actions.installed() and "Runtime installed" or "Install runtime"
end
local function show(options)
    blind = options.Blind
    hunter.BackgroundColor3, listener.BackgroundColor3 = blind and panel or edge, blind and edge or panel
    hunter.TextColor3, listener.TextColor3 = blind and muted or mint, blind and mint or muted
    for _, field in ipairs(Settings.fields) do
        rows[field.key].Visible = not ((field.sight and blind) or (field.hearingOnly and not blind))
        boxes[field.key].Text = tostring(options[field.key])
    end
end
local function refresh()
    local model, reason = Actions.rig(Selection:Get())
    current = model
    name.Text = model and model.Name or "No NPC selected"
    if not model then
        show(Settings.defaults(false))
        report(false, reason)
        return
    end
    local options, invalid = Settings.read(model)
    show(options)
    if #invalid > 0 then
        report(false, "Using defaults for " .. table.concat(invalid, ", "))
    else
        report(true, "Apply adds the HKEnemy tag and saves these settings.")
    end
end

toggle.Click:Connect(function() widget.Enabled = not widget.Enabled end)
widget:GetPropertyChangedSignal("Enabled"):Connect(function()
    toggle:SetActive(widget.Enabled)
    if widget.Enabled then refresh() end
end)
local selectionChanged = Selection.SelectionChanged:Connect(function()
    if widget.Enabled then refresh() end
end)
plugin.Unloading:Connect(function() selectionChanged:Disconnect() end)
install.Activated:Connect(function() report(Actions.install()) end)
arena.Activated:Connect(function() report(Actions.arena()) end)
hunter.Activated:Connect(function() show(Settings.defaults(false)) end)
listener.Activated:Connect(function() show(Settings.defaults(true)) end)
apply.Activated:Connect(function()
    local inputs = {}
    for key, box in pairs(boxes) do inputs[key] = box.Text end
    report(Actions.apply(Selection:Get(), current, blind, inputs))
end)
toggle:SetActive(widget.Enabled)
refresh()
