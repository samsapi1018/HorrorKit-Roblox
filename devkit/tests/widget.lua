-- Mount the entire editor against in-memory widgets. Layout, drag focus and
-- Studio history side effects still need the real editor.
return function(import)
    import("helpers/scene").install()
    local function event()
        local ev={}
        function ev:Connect(f)
            local link={fn=f}
            function link:Disconnect() self.fn=nil end
            table.insert(self,link)
            return link
        end
        function ev:fire(...)
            for _,link in ipairs(self) do if link.fn then link.fn(...) end end
        end
        return ev
    end
    local function nextSignal(self,name)
        local key="signal_"..name
        self[key]=self[key] or event()
        return self[key]
    end
    local fakeNew=Instance.new
    function Instance.new(kind,...)
        local o=fakeNew(kind,...)
        if kind=="TextButton" then o.Activated=event() o.InputBegan=event() end
        if kind=="TextBox" then o.FocusLost=event() end
        return o
    end
    function Instance:FindFirstChildOfClass(class)
        for _,o in ipairs(self:GetChildren()) do if o.ClassName==class then return o end end
    end
    local pack=function(...) return {...} end
    UDim2={fromOffset=pack,fromScale=pack,new=pack}
    UDim={new=pack}
    local run={editing=true,Heartbeat=event(),GetPropertyChangedSignal=nextSignal}
    function run:IsEdit() return self.editing end
    local history={log={}}
    function history:TryBeginRecording(id)
        assert(self.active==nil)
        self.active=id
        return id
    end
    function history:FinishRecording(id,outcome)
        assert(self.active==id)
        self.active=nil
        table.insert(self.log,outcome)
    end
    local services={RunService=run,ChangeHistoryService=history,Selection={Get=function() return {} end},
        StarterPlayer=Instance.new("StarterPlayer"),ServerScriptService=Instance.new("ServerScriptService"),
        ReplicatedStorage=Instance.new("ReplicatedStorage"),CollectionService={GetTagged=function() return {} end}}
    Instance.new("StarterPlayerScripts",services.StarterPlayer)
    workspace=Instance.new("Workspace")
    game={GetService=function(_,key) return assert(services[key],key) end}
    local plugin={Unloading=event(),Deactivation=event()}
    local mouse={Button1Down=event(),UnitRay={Origin=Vector3.new(4,30,3),Direction=-Vector3.yAxis}}
    function plugin:GetMouse() return mouse end
    function plugin:Activate(on) self.active=on end
    function plugin:Deactivate() self.active=false self.Deactivation:fire() end
    local chosen={}
    function services.Selection:Get() return chosen end
    function services.Selection:Set(list) chosen=list end
    function services.CollectionService:GetTagged(tag)
        local list={}
        for _,o in ipairs(workspace:GetDescendants()) do if o:HasTag(tag) then table.insert(list,o) end end
        return list
    end
    local widget=Instance.new("DockWidgetPluginGui")
    widget.GetPropertyChangedSignal=nextSignal
    local ui,ctx=import("plugin/Workbench").new(plugin,widget)
    for _,name in ipairs({"Install","Level","Scares","Actors","World","Play","Look","Audit"}) do
        import("plugin/"..name).build(ui,ctx,widget)
    end
    ui:show("Start")
    local surface=widget.Ward13
    assert(surface.Start.Visible and not surface.Test.Visible)
    local pages=0
    for _,item in ipairs(surface:GetChildren()) do
        if item:IsA("ScrollingFrame") then
            pages+=1
            assert(#item:GetChildren()>=5)
            surface.Sections:FindFirstChild(item.Name).Activated:fire()
            assert(item.Visible)
        end
    end
    assert(pages==11)
    assert(not pcall(function() ctx:edit("Fail",function() error("fixture") end) end))
    assert(history.log[1]==Enum.FinishRecordingOperation.Cancel)
    local apply=surface.Director:FindFirstChild("Apply pacing",true)
    apply.Activated:fire()
    assert(workspace:GetAttribute("W13Seed")==42)
    assert(history.log[2]==Enum.FinishRecordingOperation.Commit)
    local function click(tab,text)
        ui:show(tab)
        local button=assert(surface[tab]:FindFirstChild(text,true),text)
        button.Activated:fire()
    end
    -- The plugin is already installed. Tests of the empty and blocked paths
    -- use the installer fixture separately.
    local version=import("plugin/Install").version
    local function slot(class,label,parent)
        local instance=Instance.new(class,parent)
        instance.Name=label
        instance:SetAttribute("W13KitVersion",version)
    end
    slot("Folder","Ward13Kit",services.ReplicatedStorage)
    slot("Folder","Ward13ServerModules",services.ServerScriptService)
    slot("Script","Ward13Server",services.ServerScriptService)
    slot("LocalScript","Ward13Client",services.StarterPlayer.StarterPlayerScripts)
    local floor=Instance.new("Part",workspace)
    floor.Size,floor.Position=Vector3.new(12,2,12),Vector3.new(0,-1,0)
    chosen={floor}
    click("Level","Use selected floor")
    click("Level","Save floor")
    assert(ctx.place.y==0 and workspace:GetAttribute("W13Floor_Ground")==0)
    click("Scares","Place machine")
    assert(plugin.active)
    mouse.Button1Down:fire()
    local trap=chosen[1]
    assert(not plugin.active and trap:HasTag("W13Machine") and trap:GetAttribute("W13Zone"))
    assert(trap.Position.Y==4 and trap.Position.X==4 and trap.Position.Z==3)
    click("Scares","Read selected")
    click("Scares","Apply to selected")
    local before=#workspace:GetChildren()
    click("Enemies","Place enemy")
    ui:show("Level")
    mouse.Button1Down:fire()
    assert(not plugin.active and #workspace:GetChildren()==before)
    click("Level","Surface mode")
    RaycastParams={new=function()return {}end}
    function workspace:Raycast(origin,direction,params)
        assert(params.RespectCanCollide and direction.Y<0)
        return {Position=Vector3.new(8,10,0),Normal=Vector3.yAxis}
    end
    click("Enemies","Place enemy")
    mouse.Button1Down:fire()
    local actor=chosen[1]
    assert(actor:HasTag("W13Enemy") and math.abs(actor.PrimaryPart.Position.Y-13.1)<0.001)
    actor:SetAttribute("W13Group","Alpha")
    click("Enemies","Read rig")
    click("Enemies","Draw patrol")
    mouse.Button1Down:fire()
    mouse.Button1Down:fire()
    assert(plugin.active and chosen[1].Name=="002 / Alpha" and chosen[1]:HasTag("W13Patrol"))
    click("Enemies","Finish route")
    assert(not plugin.active)
    click("Level","Load by name")
    assert(ctx.place.y==0)
    click("Scares","Place guide NPC")
    run.editing=false
    run.Heartbeat:fire()
    assert(not plugin.active)
    local count=#history.log
    assert(not pcall(function() ctx:edit("Play",function()end) end))
    assert(#history.log==count and count>6)
    plugin.Unloading:fire()
    assert(not run.Heartbeat[1].fn)
end
