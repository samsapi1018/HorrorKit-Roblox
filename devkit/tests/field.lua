return function(import)
    import("helpers/scene").install()
    local function event()
        local e={}
        function e:Connect(fn) self.fn=fn return {Disconnect=function()e.fn=nil end} end
        function e:fire(...)self.fn(...) end
        return e
    end
    local player={Character=Instance.new("Model"),CharacterRemoving=event(),battery=event()}
    function player:GetAttributeChangedSignal()return self.battery end
    local body=Instance.new("Humanoid",player.Character)
    body.WalkSpeed=17
    workspace=Instance.new("Workspace")
    workspace.CurrentCamera=Instance.new("Camera")
    workspace.CurrentCamera.CFrame=CFrame.identity
    local input={InputBegan=event(),WindowFocusReleased=event(),GetFocusedTextBox=function()return nil end}
    local run={RenderStepped=event()}
    local services={RunService=run,Players={LocalPlayer=player},UserInputService=input}
    Random={new=function()return {}end}
    game={GetService=function(_,s)return assert(services[s],s)end}
    local field=import("runtime/FieldClient")
    assert(not field.start() and not input.InputBegan.fn)
    workspace:SetAttribute("W13FieldControls",true)
    local close=field.start()
    local ctrl={KeyCode=Enum.KeyCode.LeftControl}
    input.InputBegan:fire(ctrl,true)
    assert(body.WalkSpeed==17)
    input.InputBegan:fire(ctrl,false)
    assert(body.WalkSpeed==5)
    input.InputBegan:fire(ctrl,false)
    assert(body.WalkSpeed==17)
    input.InputBegan:fire(ctrl,false)
    body.WalkSpeed=9
    input.WindowFocusReleased:fire()
    assert(body.WalkSpeed==9)
    input.InputBegan:fire(ctrl,false)
    input.InputBegan:fire({KeyCode=Enum.KeyCode.F},false)
    run.RenderStepped:fire(0.2)
    local light=workspace.HorrorKitFlashlight.SpotLight
    assert(light.Enabled and body.WalkSpeed==5)
    player.CharacterRemoving:fire()
    assert(not light.Enabled and body.WalkSpeed==9)
    close()
    assert(not workspace.HorrorKitFlashlight and not input.InputBegan.fn and not run.RenderStepped.fn)
end
