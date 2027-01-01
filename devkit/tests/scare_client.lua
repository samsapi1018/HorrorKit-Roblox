-- Execute the actual effect graph, GUI, input and lifetimes without a renderer.
return function(import)
    import("helpers/scene").install()
    local function event()
        local e={}
        function e:Connect(f)
            local slot={fn=f}
            function slot:Disconnect()self.fn=nil end
            table.insert(self,slot)
            return slot
        end
        function e:fire(...) for _,s in ipairs(self) do if s.fn then s.fn(...) end end end
        function e:live()
            for _,s in ipairs(self) do if s.fn then return true end end
            return false
        end
        return e
    end
    local pack={new=function(...)return {...}end}
    pack.fromScale,pack.fromOffset=pack.new,pack.new
    UDim2,UDim,Vector2=pack,pack,pack
    local queue={}
    task={delay=function(n,f)table.insert(queue,f)end}
    local new=Instance.new
    function Instance.new(kind,...)
        local o=new(kind,...)
        if kind=="TextButton" then o.Activated=event() end
        if kind=="Sound" then function o:Play()self.played=true end end
        return o
    end
    function Instance:WaitForChild(name)return assert(self:FindFirstChild(name),name)end
    workspace=Instance.new("Workspace")
    workspace.Gravity=196.2
    workspace.CurrentCamera=Instance.new("Camera")
    workspace.CurrentCamera.CFrame=CFrame.identity
    local player=Instance.new("Player")
    local parent=Instance.new("PlayerGui",player)
    player.CharacterRemoving=event()
    local input={InputBegan=event(),GetFocusedTextBox=function()return nil end}
    local run={Heartbeat=event()}
    local rs=Instance.new("ReplicatedStorage")
    local kit=Instance.new("Folder",rs)
    kit.Name="Ward13Kit"
    local remote=Instance.new("RemoteEvent",kit)
    remote.Name,remote.OnClientEvent,remote.changed="W13Machines",event(),event()
    function remote:GetAttributeChangedSignal() return self.changed end
    local responses={}
    function remote:FireServer(...)table.insert(responses,{...})end
    local services={RunService=run,ReplicatedStorage=rs,Players={LocalPlayer=player},UserInputService=input}
    game={GetService=function(_,s)return assert(services[s],s)end}
    local fx=import("runtime/ScareEffect")
    local container=Instance.new("Frame")
    for _,style in ipairs({"Lunge","Watcher","Blackout"}) do
        local stop=fx.play(container,{style=style,length=1,intensity=0.8,preview=true},false)
        local layer=assert(container["Machine effect"])
        assert(not layer.Sound)
        run.Heartbeat:fire(0.3)
        assert(layer.BackgroundTransparency<1)
        if style~="Blackout" then
            local v=layer.ViewportFrame
            assert(v.CurrentCamera and #v.Model:GetChildren()>40)
            local first=v.CurrentCamera.CFrame
            run.Heartbeat:fire(0.2)
            assert(first~=v.CurrentCamera.CFrame)
        end
        run.Heartbeat:fire(1.1)
        assert(not layer.Parent and not run.Heartbeat:live())
        stop()
    end
    local stop=import("runtime/MachinesClient").start()
    local gui=assert(parent.W13Cues)
    local mode=gui.TextButton
    assert(not mode.Visible)
    remote:SetAttribute("HasMachines",true)
    remote.changed:fire()
    assert(mode.Visible and mode.Text:find("Full"))
    local function send(...)remote.OnClientEvent:fire(...)end
    local function key(name,used)input.InputBegan:fire({KeyCode=Enum.KeyCode[name]},used)end
    local payload={style="Watcher",length=1,intensity=1,image="543",sound="123"}
    send("cue",payload)
    local layer=gui["Machine effect"]
    assert(layer.Sound.played and layer.Sound.SoundId=="rbxassetid://123" and layer.ImageLabel.Image=="rbxassetid://543")
    local parts=table.create(12,{size=Vector3.one,frame=CFrame.identity,color=Color3.new(1,1,1)})
    send("shards",parts)
    local debris=workspace.CurrentCamera.W13Fragments
    assert(#debris:GetChildren()==48 and not debris.Part.CanQuery and not debris.Part.CanCollide)
    run.Heartbeat:fire(0.45)
    assert(debris.Part.Position.Y<0)
    key("J",true)
    assert(mode.Text:find("Full"))
    key("J")
    assert(not layer.Parent and not debris.Parent and not run.Heartbeat:live())
    send("cue",payload)
    layer=gui["Machine effect"]
    assert(not layer.Sound and not layer.ImageLabel and not layer.ViewportFrame)
    mode.Activated:fire()
    assert(mode.Text:find("Off"))
    send("cue",payload) send("shards",parts)
    assert(not gui["Machine effect"] and not workspace.CurrentCamera.W13Fragments)
    send("talk",{id=3,risk="Knock",safe="Stay",line="Decide"})
    assert(gui.Frame.Visible)
    key("One") key("One")
    assert(#responses==1 and responses[1][1]==3 and responses[1][2]=="risk")
    send("talk",{id=4,risk="Knock",safe="Stay",line="Decide"})
    queue[1]()
    assert(gui.Frame.Visible)
    key("ButtonB")
    assert(#responses==2 and responses[2][2]=="safe")
    send("text","No movement")
    send("reset")
    assert(not gui.Frame.Visible)
    key("J")
    send("cue",payload)
    player.CharacterRemoving:fire()
    assert(not run.Heartbeat:live() and not gui["Machine effect"])
    stop()
    assert(not parent.W13Cues and not remote.OnClientEvent:live() and not input.InputBegan:live())
    assert(workspace.CurrentCamera.CFrame==CFrame.identity)
end
