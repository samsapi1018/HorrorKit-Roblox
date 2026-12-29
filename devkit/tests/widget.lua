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
    local plugin={Unloading=event()}
    local widget=Instance.new("DockWidgetPluginGui")
    widget.GetPropertyChangedSignal=nextSignal
    local ui,ctx=import("plugin/Workbench").new(plugin,widget)
    for _,name in ipairs({"Install","World","Play","Look","Actors","Audit"}) do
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
    assert(pages==9)
    assert(not pcall(function() ctx:edit("Fail",function() error("fixture") end) end))
    assert(history.log[1]==Enum.FinishRecordingOperation.Cancel)
    local apply=surface.Director:FindFirstChild("Apply pacing",true)
    apply.Activated:fire()
    assert(workspace:GetAttribute("W13Seed")==42)
    assert(history.log[2]==Enum.FinishRecordingOperation.Commit)
    run.editing=false
    assert(not pcall(function() ctx:edit("Play",function()end) end))
    assert(#history.log==2)
    plugin.Unloading:fire()
    assert(not run.Heartbeat[1].fn)
end
