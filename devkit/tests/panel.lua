-- Verify the Studio panel cannot issue commands when hidden or in a live game.
return function(import)
    import("helpers/scene").install()
    local function signal()
        local s={}
        function s:Connect(fn)
            local link={fn=fn}
            function link:Disconnect() self.fn=nil end
            table.insert(self,link)
            return link
        end
        function s:fire(...)
            for _,v in ipairs(self) do if v.fn then v.fn(...) end end
        end
        return s
    end
    local pack={new=function(...)return {...} end}
    pack.fromOffset=pack.new
    UDim,UDim2,Vector2=pack,pack,pack
    local create=Instance.new
    function Instance.new(kind,...)
        local obj=create(kind,...)
        if kind=="TextButton" then obj.Activated=signal() end
        return obj
    end
    local p=Instance.new("Player")
    local playerGui=Instance.new("PlayerGui",p)
    function p:WaitForChild(name) return assert(self:FindFirstChild(name)) end
    local keys={InputBegan=signal(),GetFocusedTextBox=function()return nil end}
    local run={studio=false,IsStudio=function(self)return self.studio end,
        IsClient=function()return true end,RenderStepped=signal()}
    local services={RunService=run,Players={LocalPlayer=p},UserInputService=keys}
    game={GetService=function(_,name) return assert(services[name],name) end}
    workspace=Instance.new("Workspace")
    workspace:SetAttribute("W13Checkpoints","Camp,Cells,Gate")
    workspace:SetAttribute("W13Chapter","Camp")
    local trace={}
    local remote={OnClientEvent=signal(),Parent=true}
    function remote:FireServer(...) table.insert(trace,{...}) end
    local Panel=import("runtime/PanelClient")
    assert(not pcall(Panel.start,remote) and #playerGui:GetChildren()==0)
    run.studio=true
    local close=Panel.start(remote)
    local gui=assert(playerGui.Ward13Inspector)
    local function button(name)
        for _,item in ipairs(gui:GetDescendants()) do
            if item:IsA("TextButton") and item.Text==name then return item end
        end
        error("Missing button "..name)
    end
    local function key(name,used) keys.InputBegan:fire({KeyCode=Enum.KeyCode[name]},used) end
    key("F6")
    key("F4",true)
    assert(#trace==0)
    local menu=button("F4   /   TEST")
    menu.Activated:fire()
    assert(menu.Modal and trace[1][1]=="watch" and trace[1][2]==true)
    for _=1,250 do run.RenderStepped:fire(1/60) end
    remote.OnClientEvent:fire("probe",{active=true,phase="Build",tension=0.4,count=0,last="none",sounds=7})
    local found=false
    for _,node in ipairs(gui:GetDescendants()) do
        if node.Text and node.Text:find("60.0 FPS") and node.Text:find("240 frames") then found=true end
    end
    assert(found)
    button("Add listener").Activated:fire()
    key("F5")
    key("F6")
    assert(trace[2][1]=="spawn" and trace[2][2]=="Listener")
    assert(trace[3][1]=="chapter" and trace[3][2]=="Cells" and trace[4][1]=="retry")
    key("F4")
    key("F6")
    assert(not menu.Modal and #trace==5 and trace[5][1]=="watch" and trace[5][2]==false)
    button("Preview scare").Activated:fire()
    assert(#trace==5)
    key("F4")
    button("Preview scare").Activated:fire()
    button("Reset all cues").Activated:fire()
    assert(trace[7][1]=="previewCue" and trace[8][1]=="resetCues")
    close()
    assert(not playerGui.Ward13Inspector and not keys.InputBegan[1].fn)
    assert(not remote.OnClientEvent[1].fn and not run.RenderStepped[1].fn)
end
