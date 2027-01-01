-- In-session QA. Never required outside Studio. Targets the closest registered rig.
local Metrics=require(script.Parent.Metrics)
local Overlay=require(script.Parent.Overlay)
local Panel={}

function Panel.start(remote)
    local run=game:GetService("RunService")
    assert(run:IsStudio() and run:IsClient(),"Studio client required")
    local player=game:GetService("Players").LocalPlayer
    local input=game:GetService("UserInputService")
    local gui=Instance.new("ScreenGui")
    gui.ResetOnSpawn=false
    gui.Name="Ward13Inspector"
    gui.DisplayOrder=50
    local rgb=Color3.fromRGB
    local mint=rgb(110,233,197)
    local white=rgb(230,241,242)
    local function text(parent,class,copy,x,y,w,h)
        local b=Instance.new(class)
        b.Position=UDim2.fromOffset(x,y)
        b.Size=UDim2.fromOffset(w,h)
        b.TextWrapped=true
        b.BackgroundColor3=rgb(33,52,63)
        b.TextColor3=white
        b.Font=Enum.Font.SourceSansSemibold
        b.TextSize=15
        b.Text=copy
        b.BorderSizePixel=0
        if class=="TextLabel" then
            b.TextXAlignment=Enum.TextXAlignment.Left
            b.BackgroundTransparency=1
        else
            Instance.new("UICorner",b).CornerRadius=UDim.new(0,5)
        end
        b.Parent=parent
        return b
    end
    local menu=text(gui,"TextButton","F4   /   TEST",10,8,98,30)
    menu.TextColor3=mint
    local box=Instance.new("ScrollingFrame")
    box.BackgroundColor3=rgb(11,20,28)
    box.BackgroundTransparency=0.05
    box.BorderSizePixel=0
    box.Position=UDim2.fromOffset(10,44)
    box.Size=UDim2.new(1,-20,1,-56)
    box.CanvasSize=UDim2.fromOffset(0,552)
    box.ScrollBarThickness=4
    box.Visible=false
    box.Parent=gui
    Instance.new("UISizeConstraint",box).MaxSize=Vector2.new(306,505)
    local title=text(box,"TextLabel","WARD 13     /     STUDIO",12,6,280,23)
    title.TextColor3=mint
    local frames=text(box,"TextLabel","Sampling frames",12,30,280,38)
    local director=text(box,"TextLabel","Waiting for server",12,71,280,38)
    local enemy=text(box,"TextLabel","",12,112,280,56)
    local message=text(box,"TextLabel","Press a test action to see its result.",12,384,280,51)
    local avatar=text(box,"TextLabel","Waiting for character",12,440,280,57)
    avatar.TextColor3=mint
    message.TextColor3=mint
    local function action(copy,col,row,fn)
        local b=text(box,"TextButton",copy,12+142*col,177+row*34,136,29)
        b.Activated:Connect(fn)
        return b
    end
    local function send(name,value)
        return function() if box.Visible then remote:FireServer(name,value) end end
    end
    local function nextChapter()
        local list=string.split(workspace:GetAttribute("W13Checkpoints") or "",",")
        if list[1]=="" then message.Text="Add a start checkpoint first." return end
        local index=table.find(list,workspace:GetAttribute("W13Chapter")) or 0
        send("chapter",list[index%#list+1])()
    end
    local draw, recycle, lines = nil,nil,false
    local function clear()
        if recycle then recycle() draw,recycle=nil,nil end
    end
    local function toggle()
        box.Visible=not box.Visible
        menu.Modal=box.Visible -- release the first-person cursor while inspecting
        menu.Text=box.Visible and "F4   /   HIDE" or "F4   /   TEST"
        remote:FireServer("watch",box.Visible)
        if not box.Visible then clear() end
    end
    menu.Activated:Connect(toggle)
    action("F5   Cycle chapter",0,0,nextChapter)
    action("F6   Simulate loss",1,0,send("retry"))
    action("Add listener",0,1,send("spawn","Listener"))
    action("Add hunter",1,1,send("spawn","Hunter"))
    action("Emit footstep",0,2,send("noise"))
    action("Remove test rig",1,2,send("clear"))
    local guides
    guides=action("Show sight + path",0,3,function()
        lines=not lines
        guides.Text=lines and "Hide guides" or "Show sight + path"
        if not lines then clear() end
    end)
    action("Restart run",1,3,send("restart"))
    local meter=Metrics.new(240)
    action("Reset sample",0,4,function() meter=Metrics.new(240) end)
    action("Log to Output",1,4,function()
        print("[Ward 13]",workspace:GetAttribute("W13Chapter"),frames.Text,director.Text,enemy.Text,avatar.Text)
        message.Text="Logged this sample to client Output."
    end)
    text(box,"TextLabel","Blue sight    /    Gold hearing    /    Green path\nRed memory    /    Closest rig within 350 studs",12,345,280,39)
    action("Preview scare",0,10,send("previewCue"))
    action("Reset all cues",1,10,send("resetCues"))
    local function report(kind,p)
        if kind=="notice" then message.Text=tostring(p) return end
        if kind~="probe" or not box.Visible then return end
        local fps,tail,bad,n=meter:summary()
        avatar.Text=Metrics.avatar(player)
        frames.Text=("%.1f FPS   /   p95 %.1f ms\n%d of %d frames over 33.3 ms"):format(fps,tail,bad,n)
        director.Text=("%s   /   %.0f%% tension   /   %d rigs\n%s   /   %d noises"):format(
            p.active and p.phase or "Paused",p.tension*100,p.count,p.last.." / "..(p.cues or 0).." cues",p.sounds)
        local a=p.actor
        if not a then enemy.Text="No registered rig nearby" clear() return end
        enemy.Text=("%s   /   %s   /   %.0f studs\nTarget %s   /   Memory %s\n%d route failures   /   %d nodes"):format(
            a.name,a.state,a.distance,a.target or "none",a.age and ("%.1fs"):format(a.age) or "none",
            a.failures,#a.path)
        if lines then
            if not draw then draw,recycle=Overlay.new() end
            draw(a.rig,a.cf,a.settings,a.path,a.memory)
        end
    end
    local event=remote.OnClientEvent:Connect(report)
    local frame=run.RenderStepped:Connect(function(dt) meter:push(dt) end)
    local keys=input.InputBegan:Connect(function(key,processed)
        if processed or input:GetFocusedTextBox() then return end
        if key.KeyCode==Enum.KeyCode.F4 then toggle()
        elseif box.Visible and key.KeyCode==Enum.KeyCode.F5 then nextChapter()
        elseif box.Visible and key.KeyCode==Enum.KeyCode.F6 then send("retry")() end
    end)
    gui.Parent=player:WaitForChild("PlayerGui")
    return function()
        if remote.Parent then remote:FireServer("watch",false) end
        clear()
        gui:Destroy()
        keys:Disconnect()
        event:Disconnect()
        frame:Disconnect()
    end
end
return Panel
