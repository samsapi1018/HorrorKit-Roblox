-- Read-only checks. Counts are authoring budgets, not GPU timing estimates.
local State=require(script.Parent.Parent.runtime.PlayState)
local Math=require(script.Parent.Parent.runtime.LookMath)
local Profiles=require(script.Parent.Parent.runtime.Profiles)
local Actors=require(script.Parent.Actors)
local Spec=require(script.Parent.Parent.runtime.Machine)
local Audit={}

-- Optimistic reachability ignoring walls. Iterate until no new resource or
-- chapter is available. This catches locks like a fuse behind its own circuit.
function Audit.graph(list,errors)
    local invalid,checkpoints,_,start=State.validate(list)
    for _,issue in ipairs(invalid) do table.insert(errors,issue) end
    if #invalid>0 or not start then return end
    local chapters,available,powered,used={[start]=true},{},{},{}
    local changed=true
    while changed do
        changed=false
        for _,a in ipairs(list) do
            local source=a.from
            if a.kind=="Crash" and (not source or source=="") then source=start end
            if not used[a] and (not source or source=="" or chapters[source]) then
                local group=a.circuit
                local free=not group or group=="" or powered[group]
                if State.isFuse(a) then
                    available[group]=(available[group] or 0)+1
                elseif a.kind=="Circuit" then
                    if (available[group] or 0)<a.required then continue end
                    powered[group]=true
                elseif a.kind=="Door" or a.kind=="Exit" or a.kind=="Checkpoint" then
                    if not free then continue end
                end
                if a.kind=="Exit" or a.kind=="Checkpoint" or a.kind=="Crash" then
                    if checkpoints[a.id] then chapters[a.id]=true end
                end
                used[a]=true
                changed=true
            end
        end
    end
    for id in pairs(checkpoints) do
        if not chapters[id] then table.insert(errors,"Unreachable chapter / "..id) end
    end
    for _,a in ipairs(list) do
        if not used[a] then table.insert(errors,"Missing prerequisite / "..a.label) end
    end
end

function Audit.scan(root,shots,budgets)
    local counts={parts=0,moving=0,meshes=0,lights=0,shadows=0,emitters=0,rigs=0,sleds=0,actions=0,machines=0,outputs=0}
    local triggers,links={},{}
    local errors,actions,items={}, {}, {}
    local function warnAt(obj,message)
        if not table.find(items,obj) and #items<80 then table.insert(items,obj) end
        table.insert(errors,obj.Name.." / "..message)
    end
    local function inspect(o)
        if o:IsA("BasePart") then
            counts.parts+=1
            if not o.Anchored then counts.moving+=1 end
            if o:IsA("MeshPart") then counts.meshes+=1 end
        elseif o:IsA("Light") then
            counts.lights+=1
            if o.Enabled and o.Shadows then counts.shadows+=1 end
        elseif o:IsA("ParticleEmitter") and o.Enabled then counts.emitters+=1 end
        if o:HasTag("W13Machine") then
            counts.machines+=1
            local config,err=Spec.read(o)
            err=err or Spec.checkHost(o,config)
            if err then warnAt(o,err)
            elseif config.Enabled then
                if config.Channel~="" then triggers[config.Channel]=o
                elseif config.Style=="None" then warnAt(o,"No style or level channel") end
            end
        end
        if o:HasTag("W13Output") then
            counts.outputs+=1
            local group=o:GetAttribute("W13Channel")
            local err=Spec.checkOutput(o,group,o:GetAttribute("W13OutputMode"))
            if err then warnAt(o,err) else links[group]=o end
        end
        if o:HasTag("W13Enemy") then
            counts.rigs+=1
            local problem=Actors.check(o)
            if problem then warnAt(o,problem) end
            local _,fields=Profiles.read(o)
            if #fields>0 then warnAt(o,"Bad "..table.concat(fields,", ")) end
        end
        if o:HasTag("W13Sled") then
            counts.sleds+=1
            if not o:IsA("VehicleSeat") or o.Anchored then warnAt(o,"Need movable VehicleSeat") end
        end
        if o:HasTag("W13LookZone") and (not o:IsA("BasePart") or not Math.settings(o:GetAttribute("Preset"))) then
            warnAt(o,"Invalid look zone or preset")
        end
        if o:HasTag("W13Action") then
            counts.actions+=1
            if not o:IsA("BasePart") or not o.Anchored then warnAt(o,"Anchor action on a BasePart") end
            local a=State.read(o)
            table.insert(actions,a)
            if a.cue~=nil and a.cue~="" then
                local name=Math.trackName(a.cue)
                local track=name and shots and shots:FindFirstChild(name)
                if not (track and track:IsA("Folder") and track:GetAttribute("W13Owned") and Math.shots(track)) then
                    warnAt(o,"Unknown camera track")
                end
            end
        end
    end
    inspect(root)
    for _,o in ipairs(root:GetDescendants()) do inspect(o) end
    if root==workspace then
        if #actions>0 then Audit.graph(actions,errors) end
        for key,o in pairs(links) do
            if not triggers[key] then warnAt(o,"No enabled machine on "..key) end
        end
        for key,o in pairs(triggers) do
            if not links[key] then warnAt(o,"No outputs on "..key) end
        end
    end
    if counts.sleds>8 then table.insert(errors,"Only eight sleds can be controlled.") end
    for key,max in pairs(budgets) do
        if counts[key]>max then table.insert(errors,key.." budget exceeded by "..(counts[key]-max)) end
    end
    table.sort(errors)
    return counts,errors,items
end

local function listCheckpoints()
    local list={}
    for _,pt in ipairs(game:GetService("CollectionService"):GetTagged("W13Action")) do
        if pt:IsA("BasePart") and pt:IsDescendantOf(workspace) and pt:GetAttribute("W13Kind")=="Checkpoint" then
            table.insert(list,pt)
        end
    end
    table.sort(list,function(a,b) return tostring(a:GetAttribute("W13Id"))<tostring(b:GetAttribute("W13Id")) end)
    return list
end

function Audit.build(ui,ctx)
    local page=ui:page("Test")
    local selection=game:GetService("Selection")
    page:section("Preflight","Scan Workspace for objective locks, invalid rigs, camera links and budget overruns. A selection scan checks only that subtree and skips chapter reachability.")
    local summary=page:note("Choose advisory limits below. Inspect warnings in Output.")
    local parts=page:slider("Parts",100,20000,100,5000)
    local moving=page:slider("Unanchored parts",0,1000,10,130)
    local lights=page:slider("Shadow lights",0,120,1,12)
    local report,targets=""
    local function scan(root)
        ctx:assertEdit()
        local shots=game:GetService("ReplicatedStorage"):FindFirstChild("W13Shots")
        local c,errors,items=Audit.scan(root,shots,{parts=parts:get(),moving=moving:get(),shadows=lights:get()})
        targets=items
        report=("%s   /   %d findings\n%d parts, %d movable, %d mesh parts\n%d lights, %d shadow lights, %d active emitters\n%d rigs, %d sleds, %d actions\n%d machines, %d outputs"):format(
            root.Name,#errors,c.parts,c.moving,c.meshes,c.lights,c.shadows,c.emitters,c.rigs,c.sleds,c.actions,c.machines,c.outputs)
        summary(report..(#errors>0 and ("\n"..table.concat(errors,"\n",1,math.min(5,#errors))) or ""))
        print("[Ward 13] "..report)
        for _,issue in ipairs(errors) do warn("[Ward 13]",issue) end
        ctx:status(#errors==0 and "Checks passed in this scope. Test in Play." or #errors.." findings. See Output.",#errors>0)
    end
    page:row("Scan place",function() scan(workspace) end,"Scan selection",function()
        local picks=selection:Get()
        assert(#picks==1 and picks[1]:IsDescendantOf(workspace),"Select one object in Workspace.")
        scan(picks[1])
    end)
    page:button("Select flagged objects",function()
        local valid={}
        for _,item in ipairs(targets or {}) do if item.Parent then table.insert(valid,item) end end
        assert(#valid>0,"No object flags. Check Output for graph and budget warnings.")
        selection:Set(valid)
        ctx:status("Selected "..#valid.." objects (up to 80).")
    end)
    page:section("Studio playtest","Press Play. Click F4 / TEST to inspect the nearest agent, run a wipe, emit noise, jump chapters or log a rolling 240-frame sample.")
    page:note("The live console is Studio-only. For a controlled A/B comparison, close the guides, reset the sample and drive the same section each time.")

    local scenes=ui:page("Locations")
    scenes:section("Chapter scout","Jump the editor camera between checkpoints. This does not change spawn points. Use the in-play panel to jump with the team.")
    local idx=0
    local function step(delta)
        ctx:assertEdit()
        local list=listCheckpoints()
        assert(#list>0,"Add a checkpoint in Gameplay.")
        idx=((idx-1+delta)%#list)+1
        local item=list[idx]
        local camera=assert(workspace.CurrentCamera)
        local target=item.CFrame*CFrame.new(0,3,-3)
        camera.CFrame=CFrame.lookAt((item.CFrame*CFrame.new(0,5,5)).Position,target.Position)
        camera.Focus=target
        selection:Set({item})
        ctx:status(("%d / %d   %s"):format(idx,#list,tostring(item:GetAttribute("W13Id"))))
    end
    scenes:row("Previous",function() step(-1) end,"Next",function() step(1) end)
    scenes:section("Review positions","Remember exact view, focus and FOV for the current Studio session. Switch views while comparing saved grades.")
    local bookmarks={}
    local slot=scenes:choice("View",{"A","B","C","D","E","F"},"A")
    scenes:row("Store view",function()
        ctx:assertEdit()
        local cam=assert(workspace.CurrentCamera)
        bookmarks[slot:get()]={cam.CFrame,cam.Focus,cam.FieldOfView}
        ctx:status("Stored view "..slot:get())
    end,"Jump to view",function()
        ctx:assertEdit()
        local v=assert(bookmarks[slot:get()],"Store this view first.")
        local cam=assert(workspace.CurrentCamera)
        cam.CFrame,cam.Focus,cam.FieldOfView=v[1],v[2],v[3]
    end)
    scenes:section("Spacing","Select two parts to measure center distance, elevation difference and horizontal grade.")
    local result=scenes:note("No measurement yet")
    scenes:button("Measure selected pair",function()
        local picks=selection:Get()
        assert(#picks==2 and picks[1]:IsA("BasePart") and picks[2]:IsA("BasePart"),"Select two parts.")
        local d=picks[2].Position-picks[1].Position
        local run=(d*Vector3.new(1,0,1)).Magnitude
        result(("%.1f studs   /   %.1f vertical   /   %s"):format(d.Magnitude,math.abs(d.Y),
            run>0.01 and ("%.1f%% grade"):format(100*math.abs(d.Y)/run) or "vertical"))
    end)
end
return Audit
