-- Dock widget primitives. All input stays in the widget, including slider drags.
local Workbench = {}
local Page = {}
Page.__index = Page
local rgb = Color3.fromRGB
local ink, card, edge = rgb(14,22,28), rgb(28,41,50), rgb(51,72,83)
local white, muted, mint, red = rgb(236,245,247), rgb(173,197,208), rgb(112,225,198), rgb(255,157,142)

local function element(class, parent, props)
    local obj = Instance.new(class)
    for k, v in pairs(props) do obj[k] = v end
    obj.Parent = parent
    return obj
end

local function radius(gui, n)
    element("UICorner", gui, {CornerRadius=UDim.new(0,n or 5)})
    return gui
end

local function rect(parent, color, height, name)
    return element("Frame", parent, {
        Name=name or "Row", BorderSizePixel=0, BackgroundColor3=color or ink,
        BackgroundTransparency=color and 0 or 1, Size=UDim2.new(1,0,0,height),
    })
end

local function label(parent, text, color, size, bold)
    return element("TextLabel", parent, {
        BackgroundTransparency=1, TextColor3=color, TextSize=size or 14, Text=tostring(text),
        Font=bold and Enum.Font.SourceSansBold or Enum.Font.SourceSans,
        TextXAlignment=Enum.TextXAlignment.Left, TextWrapped=true, Size=UDim2.fromScale(1,1),
    })
end

local function button(parent, text, fn, variant)
    local primary = variant == "primary"
    local b = radius(element("TextButton", parent, {
        Name=text, Text=text, TextSize=15, Font=Enum.Font.SourceSansBold, TextWrapped=true,
        BackgroundColor3=primary and mint or card, TextColor3=primary and ink or white,
        Size=UDim2.fromScale(1,1), BorderSizePixel=0,
    }))
    b.Activated:Connect(fn)
    return b
end

function Page:_row(h, color)
    self.n += 1
    local r = rect(self.body, color, h)
    r.LayoutOrder = self.n
    return r
end

function Page:section(title, body)
    local r = self:_row(33)
    local l = label(r, title, mint, 17, true)
    l.Position, l.Size = UDim2.fromOffset(0,6), UDim2.new(1,0,1,-6)
    if body then self:note(body) end
end

function Page:note(text)
    self.n += 1
    local line = label(self.body, text, muted, 15)
    line.Size = UDim2.new(1,0,0,18)
    line.LayoutOrder = self.n
    line.AutomaticSize = Enum.AutomaticSize.Y
    return function(value) line.Text = tostring(value) end
end

function Page:button(text, fn, variant)
    return button(self:_row(36), text, self.ctx:guard(fn), variant)
end

function Page:row(left, fn1, right, fn2)
    local r = self:_row(34)
    local a = button(r, left, self.ctx:guard(fn1))
    local b = button(r, right, self.ctx:guard(fn2))
    a.Size = UDim2.new(0.5,-3,1,0)
    b.Size, b.Position = a.Size, UDim2.new(0.5,3,0,0)
end

local function split(page, text, frac)
    local r = page:_row(34)
    local l = label(r, text, white, 15)
    l.Size = UDim2.new(1-frac,-7,1,0)
    local side = rect(r,nil,34)
    side.Size, side.Position = UDim2.fromScale(frac,1), UDim2.fromScale(1-frac,0)
    return side
end

local function field(parent, value)
    return radius(element("TextBox",parent,{
        Size=UDim2.fromScale(1,1), BackgroundColor3=card, Text=tostring(value), TextSize=14,
        TextColor3=mint, Font=Enum.Font.Code, ClearTextOnFocus=false, BorderSizePixel=0,
        TextTruncate=Enum.TextTruncate.AtEnd,
    }))
end

function Page:input(text, initial, callback)
    local box = field(split(self,text,0.49),initial)
    if callback then box.FocusLost:Connect(self.ctx:guard(function() callback(box.Text) end)) end
    return {
        get=function() return box.Text end,
        set=function(_,value) box.Text=tostring(value) end,
    }
end

function Page:choice(text, options, initial, callback)
    local side = split(self,text,0.55)
    local index = table.find(options, initial) or 1
    local value = label(side, options[index], white, 14, true)
    value.TextXAlignment = Enum.TextXAlignment.Center
    value.Position, value.Size = UDim2.fromOffset(26,0), UDim2.new(1,-52,1,0)
    local function change(i, notify)
        index = ((i-1) % #options)+1
        value.Text = options[index]
        if notify and callback then callback(options[index]) end
    end
    local a = button(side, "<",self.ctx:guard(function() change(index-1,true) end))
    local b = button(side, ">",self.ctx:guard(function() change(index+1,true) end))
    a.Size = UDim2.new(0,25,1,0)
    b.Position, b.Size = UDim2.new(1,-25,0,0), a.Size
    return {
        get=function() return options[index] end,
        set=function(_,v) change(table.find(options,v) or index,false) end,
    }
end

function Page:toggle(text, initial, callback)
    local side, value, b = split(self,text,0.22)
    local function set(_,v)
        value = v == true
        b.Text = value and "ON" or "OFF"
        b.TextColor3, b.BackgroundColor3 = value and ink or muted, value and mint or card
    end
    b = button(side,"Switch",self.ctx:guard(function()
        set(nil,not value)
        if callback then callback(value) end
    end))
    set(nil,initial)
    return {get=function() return value end, set=set}
end

function Page:slider(text, lo, hi, step, initial, callback)
    assert(hi > lo and step > 0, "Invalid range: " .. text)
    local row = self:_row(48)
    local l = label(row,text,white,15)
    l.Size=UDim2.new(1,-79,0,25)
    local box=field(row,initial)
    box.Size, box.Position = UDim2.fromOffset(74,25),UDim2.new(1,-74,0,0)
    local hit = button(row,"",function() end)
    hit.BackgroundTransparency = 1
    hit.Size,hit.Position = UDim2.new(1,0,0,22), UDim2.fromOffset(0,26)
    local rail = radius(rect(hit,edge,4),2)
    rail.Position,rail.Size=UDim2.fromOffset(5,9),UDim2.new(1,-10,0,4)
    local fill=radius(rect(rail,mint,4),2)
    local dot=radius(rect(rail,mint,10),5)
    dot.Size=UDim2.fromOffset(10,10)
    local value
    local function set(_,num)
        num = tonumber(num)
        if not num or num ~= num then num = value or lo end
        local snapped = lo + math.round((math.clamp(num,lo,hi)-lo)/step)*step
        value = math.clamp(math.round(snapped*1e6)/1e6,lo,hi)
        local t=(value-lo)/(hi-lo)
        box.Text=tostring(value)
        fill.Size=UDim2.fromScale(t,1)
        dot.Position=UDim2.new(t,-5,0,-3)
    end
    local function drag(x, final)
        local old=value
        set(nil,lo+(hi-lo)*(x-rail.AbsolutePosition.X)/math.max(1,rail.AbsoluteSize.X))
        if callback and (final or old ~= value) then callback(value, final) end
    end
    hit.InputBegan:Connect(self.ctx:guard(function(input)
        if input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
        drag(self.ctx.widget:GetRelativeMousePosition().X,false)
        local connection
        connection = input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End or input.UserInputState == Enum.UserInputState.Cancel then
                connection:Disconnect()
                if self.ctx.drag == drag then
                    self.ctx.drag=nil
                    if callback then self.ctx:guard(callback)(value,true) end
                end
            end
        end)
        self.ctx.drag=drag
    end))
    box.FocusLost:Connect(self.ctx:guard(function()
        set(nil,box.Text)
        if callback then callback(value,true) end
    end))
    set(nil,initial)
    return {get=function() return value end, set=set}
end

function Workbench.new(plugin, widget)
    local surfaces, cleanup, hide = {}, {}, {}
    local ctx = {plugin=plugin,widget=widget}
    local panel = rect(widget,ink,0,"Ward13")
    panel.Size = UDim2.fromScale(1,1)
    local name=label(panel,"WARD 13    /    DEVKIT",white,19,true)
    name.Size,name.Position=UDim2.new(1,-90,0,42),UDim2.fromOffset(13,0)
    local badge=label(panel,"0.1   MIT",mint,13,true)
    badge.Size,badge.Position=UDim2.fromOffset(72,42),UDim2.new(1,-79,0,0)
    badge.TextXAlignment=Enum.TextXAlignment.Right
    local nav=rect(panel,nil,0,"Sections")
    nav.Position,nav.Size=UDim2.fromOffset(11,43),UDim2.new(1,-22,0,0)
    element("UIGridLayout",nav,{CellSize=UDim2.new(1/3,-3,0,28),CellPadding=UDim2.fromOffset(4,4),
        FillDirectionMaxCells=3,SortOrder=Enum.SortOrder.LayoutOrder})
    local foot=rect(panel,card,54,"Feedback")
    foot.Position=UDim2.new(0,0,1,-54)
    local message=label(foot,"Ready  /  Open a copy of your place to start.",mint,14)
    message.Position,message.Size=UDim2.fromOffset(11,0),UDim2.new(1,-22,1,0)
    message.TextTruncate=Enum.TextTruncate.AtEnd

    function ctx:status(s, bad)
        message.Text, message.TextColor3=tostring(s),bad and red or mint
        if bad then warn("[Ward 13] " .. tostring(s)) end
    end
    function ctx:guard(fn)
        return function(...)
            local ok, reason = pcall(fn,...)
            if not ok then
                self:status(tostring(reason):gsub("^.-:%d+:%s*",""),true)
            end
        end
    end
    local run = game:GetService("RunService")
    local history = game:GetService("ChangeHistoryService")
    function ctx:assertEdit()
        assert(run:IsEdit(),"Stop the playtest before editing.")
    end
    function ctx:edit(title, fn)
        self:assertEdit()
        local id = history:TryBeginRecording("Ward13_"..title, "Ward 13 / "..title)
        assert(id,"Finish the current Studio edit and try again.")
        local ok, result = pcall(fn)
        history:FinishRecording(id, ok and Enum.FinishRecordingOperation.Commit or Enum.FinishRecordingOperation.Cancel)
        if not ok then error(result,0) end
        return result
    end
    function ctx:cleanup(fn) table.insert(cleanup, fn) end
    function ctx:onHide(fn) table.insert(hide, fn) end
    local function fire(list)
        for i=#list,1,-1 do ctx:guard(list[i])() end
    end
    function ctx:hide()
        self.drag=nil
        fire(hide)
    end
    widget:GetPropertyChangedSignal("Enabled"):Connect(function()
        if not widget.Enabled then ctx:hide() end
    end)
    local runChanged=run:GetPropertyChangedSignal("RunState"):Connect(function()
        if not run:IsEdit() then ctx:hide() end
    end)
    ctx:cleanup(function() runChanged:Disconnect() end)
    plugin.Unloading:Connect(function() ctx:hide() fire(cleanup) end)
    -- Hover events in DockWidgetPluginGui can be distinct from UserInputService.
    local move=run.Heartbeat:Connect(function()
        if ctx.drag then
            local x=widget:GetRelativeMousePosition().X
            local ok,err=pcall(ctx.drag,x,false)
            if not ok then
                ctx.drag=nil
                ctx:status(err,true)
            end
        end
    end)
    ctx:cleanup(function() move:Disconnect() end)
    local ui = {}
    function ui:show(title)
        if self.current and self.current~=title then ctx:hide() end
        self.current=title
        for _,p in ipairs(surfaces) do
            local active = p.title == title
            p.body.Visible = active
            p.tab.BackgroundColor3 = active and mint or card
            p.tab.TextColor3 = active and ink or muted
        end
    end
    function ui:page(title)
        local body=element("ScrollingFrame",panel,{
            Name=title, Visible=false, AutomaticCanvasSize=Enum.AutomaticSize.Y, CanvasSize=UDim2.new(),
            ScrollingDirection=Enum.ScrollingDirection.Y, BackgroundTransparency=1,
            BorderSizePixel=0, ScrollBarThickness=5, ScrollBarImageColor3=muted,
        })
        element("UIPadding",body,{PaddingRight=UDim.new(0,11),PaddingBottom=UDim.new(0,20)})
        element("UIListLayout",body,{Padding=UDim.new(0,6),SortOrder=Enum.SortOrder.LayoutOrder})
        local tab=button(nav,title,function() self:show(title) end)
        local page=setmetatable({body=body,tab=tab,n=0,title=title,ctx=ctx},Page)
        table.insert(surfaces,page)
        tab.LayoutOrder=#surfaces
        local h=math.ceil(#surfaces/3)*32
        nav.Size=UDim2.new(1,-22,0,h)
        for _,p in ipairs(surfaces) do
            p.body.Position,p.body.Size=UDim2.fromOffset(12,47+h), UDim2.new(1,-16,1,-103-h)
        end
        return page
    end
    return ui,ctx
end

return Workbench
