-- The only outgoing payload is a server-issued conversation number and choice.
local Effect=require(script.Parent.ScareEffect)
local Client={}
function Client.start()
    local player=game:GetService("Players").LocalPlayer
    local input=game:GetService("UserInputService")
    local kit=game:GetService("ReplicatedStorage"):WaitForChild("Ward13Kit")
    local remote=assert(kit:WaitForChild("W13Machines",30),"Missing machine service")
    local gui=Instance.new("ScreenGui")
    gui.Name,gui.ResetOnSpawn,gui.DisplayOrder="W13Cues",false,35
    gui.IgnoreGuiInset=true
    gui.Parent=player:WaitForChild("PlayerGui")
    local function create(kind,parent,x,y,width,height,label)
        local ui=Instance.new(kind)
        ui.Size,ui.Position=UDim2.new(width,-4,0,height),UDim2.new(x,2,0,y)
        ui.BorderSizePixel=0
        ui.BackgroundColor3=Color3.fromRGB(18,28,36)
        if label then
            ui.Text=label
            ui.Font,ui.TextSize=Enum.Font.GothamMedium,15
            ui.TextWrapped=true
            ui.TextColor3=Color3.fromRGB(222,240,235)
        end
        Instance.new("UICorner",ui).CornerRadius=UDim.new(0,6)
        ui.Parent=parent
        return ui
    end
    local box=create("Frame",gui,0,0,0.88,140)
    box.AnchorPoint=Vector2.new(0.5,1)
    box.Position=UDim2.fromScale(0.5,0.88)
    Instance.new("UISizeConstraint",box).MaxSize=Vector2.new(510,140)
    local line=create("TextLabel",box,0,0,1,74,"")
    local risk=create("TextButton",box,0,78,0.5,56,"")
    local safe=create("TextButton",box,0.5,78,0.5,56,"")
    risk.Modal=true
    risk.BackgroundColor3=Color3.fromRGB(105,47,42)
    safe.BackgroundColor3=Color3.fromRGB(34,79,74)
    box.Visible=false
    local mode=create("TextButton",gui,0,0,1,32,"")
    mode.Size=UDim2.fromOffset(152,32)
    mode.Position=UDim2.new(1,-164,0,56)
    mode.TextSize=13
    mode.BackgroundTransparency=0.22
    local modes={"Full","Reduced","Off"}
    local index=workspace:GetAttribute("W13SoftCues")==true and 2 or 1
    local scene,fragments,dialog
    local version=0
    local function close()
        version+=1
        dialog=nil
        box.Visible=false
    end
    local function clear()
        if scene then scene() scene=nil end
        if fragments then fragments() fragments=nil end
    end
    local function switch(nextMode)
        clear()
        index=nextMode
        mode.Text="Scares / "..modes[index]..(input.TouchEnabled and "" or "   [J]")
    end
    switch(index)
    mode.Visible=remote:GetAttribute("HasMachines")==true
    local visible=remote:GetAttributeChangedSignal("HasMachines"):Connect(function()
        mode.Visible=remote:GetAttribute("HasMachines")==true
    end)
    local function cycle() switch(index%3+1) end
    mode.Activated:Connect(cycle)
    local function answer(value)
        if dialog then remote:FireServer(dialog,value) end
        close()
    end
    risk.Activated:Connect(function()answer("risk")end)
    safe.Activated:Connect(function()answer("safe")end)
    local keys=input.InputBegan:Connect(function(key,used)
        if used or input:GetFocusedTextBox() then return end
        local k=key.KeyCode
        if k==Enum.KeyCode.J and mode.Visible then cycle()
        elseif dialog and (k==Enum.KeyCode.One or k==Enum.KeyCode.ButtonX) then answer("risk")
        elseif dialog and (k==Enum.KeyCode.Two or k==Enum.KeyCode.ButtonB) then answer("safe") end
    end)
    local messages=remote.OnClientEvent:Connect(function(kind,data)
        if kind=="reset" then clear() close()
        elseif kind=="close" then close()
        elseif kind=="cue" and index~=3 then
            if scene then scene() end
            scene=Effect.play(gui,data,index==2)
        elseif kind=="shards" and index==1 then
            if fragments then fragments() end
            fragments=Effect.shatter(data)
        elseif kind=="talk" or kind=="text" then
            close()
            local asking=kind=="talk"
            if asking then
                dialog=data.id
                risk.Text="1 / "..data.risk
                safe.Text="2 / "..data.safe
            end
            risk.Visible,safe.Visible=asking,asking
            line.Text=asking and data.line or data
            box.Size=UDim2.new(0.88,0,0,asking and 140 or 74)
            box.Visible=true
            local ticket=version
            task.delay(asking and 12 or 3,function() if ticket==version then close() end end)
        end
    end)
    local removing=player.CharacterRemoving:Connect(function() clear() close() end)
    return function()
        clear() close()
        removing:Disconnect() visible:Disconnect() keys:Disconnect() messages:Disconnect()
        gui:Destroy()
    end
end
return Client
