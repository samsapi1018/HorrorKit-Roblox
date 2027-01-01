local Profiles=require(script.Parent.Parent.runtime.Profiles)
local Rig=require(script.Parent.Parent.runtime.TrainingRig)
local Overlay=require(script.Parent.Parent.runtime.Overlay)
local Actors={}

local function selectOne(class)
    local list=game:GetService("Selection"):Get()
    local item=list[1]
    assert(#list==1 and item:IsA(class) and item:IsDescendantOf(workspace),
        "Select one "..class.." in Workspace.")
    return item
end

function Actors.check(model)
    if not model:IsA("Model") then return "Expected a Model" end
    local root=model:FindFirstChild("HumanoidRootPart")
    if not root or not root:IsA("BasePart") then return "Missing HumanoidRootPart" end
    if not model:FindFirstChildOfClass("Humanoid") then return "Missing Humanoid" end
    if model:HasTag("HKEnemy") or model:HasTag("HK_Enemy") then return "Already controlled by another brain" end
    if model:HasTag("W13Machine") then return "Unbind this dialogue guide in Scares before using it as an enemy" end
    for _,p in ipairs(model:GetDescendants()) do
        if p:IsA("BasePart") and p.Anchored then return "Anchored part: "..p.Name end
    end
    return nil
end

local function rig()
    local model=selectOne("Model")
    local issue=Actors.check(model)
    assert(not issue,issue)
    return model
end

local function editor(page,spec,defaults)
    local sliders={}
    for _,f in ipairs(spec) do
        sliders[f[1]]=page:slider(f[2],f[3],f[4],f[5],defaults and defaults[f[1]] or f[6])
    end
    local function read()
        local config={}
        for k,v in pairs(sliders) do config[k]=v:get() end
        return config
    end
    local function write(values)
        for k,v in pairs(sliders) do v:set(values[k]) end
    end
    return read,write
end

local function oneTag(ctx,page,label,tag,kind)
    local function apply(adding)
        local p=selectOne(kind)
        ctx:edit("Change "..label,function()
            if adding then p:AddTag(tag) else p:RemoveTag(tag) end
        end)
        ctx:status((adding and "Marked " or "Unmarked ")..p.Name.." / "..tag)
    end
    page:row("+ "..label,function() apply(true) end,"− "..label,function() apply(false) end)
end

function Actors.build(ui,ctx)
    local page=ui:page("Enemies")
    local selection=game:GetService("Selection")
    page:section("Behavior profile","Select a movable Humanoid rig to read or apply. A listener uses sound alone. The warden has a longer windup and hits for 70.")
    local write
    local profile=page:choice("Preset",Profiles.names,"Listener",function(name) write(Profiles.defaults(name)) end)
    local group=page:input("Patrol group","")
    local name=page:input("Rig name","")
    local read
    local function readAll()
        local config=read()
        config.Blind=profile:get()=="Listener"
        return config
    end
    local function rename(model)
        local label=name:get()
        assert(#label<=60 and not label:find("%c"),"Use a short rig name.")
        if label:find("%S") then model.Name=label end
    end
    page:button("Place enemy",function()
        ctx.place:start(profile:get(),function(p)
            local model=Rig.new(CFrame.new(p+Vector3.yAxis*3.1),profile:get(),readAll(),group:get())
            rename(model)
            ctx:withRuntime("Place enemy",function() model.Parent=workspace end)
            selection:Set({model})
            return "Placed "..model.Name.." / "..ctx.place:description()
        end)
    end,"primary")
    page:row("Move spawn",function()
        local model=rig()
        assert(model:HasTag("W13Enemy"),"Select a DevKit enemy.")
        ctx.place:start("Move "..model.Name,function(p)
            assert(model:IsDescendantOf(workspace),"Select the rig again.")
            local box,extent=model:GetBoundingBox()
            local origin=box.Position-Vector3.yAxis*extent.Y*0.5
            ctx:edit("Move enemy",function() model:PivotTo(model:GetPivot()+(p-origin)+Vector3.yAxis*0.1) end)
            return "Spawn moved / "..model.Name
        end,false,{model})
    end,"Finish",function() ctx.place:finish() end)
    page:note("Click a floor in the scene. Level locks a specific story. Use a blank rig name for preset names. New enemies install the runtime if absent.")
    page:row("Read rig",function()
        local model=rig()
        assert(model:HasTag("W13Enemy"),"Select a DevKit enemy.")
        local c,errors=Profiles.read(model)
        profile:set(model:GetAttribute("W13Profile") or "Hunter")
        group:set(model:GetAttribute("W13Group") or "")
        name:set(model.Name)
        write(c)
        ctx:status(#errors>0 and "Defaults used for "..table.concat(errors,", ") or "Read "..model.Name,#errors>0)
    end,"Apply to rig",function()
        local model=rig()
        ctx:withRuntime("Configure enemy",function()
            Profiles.write(model,profile:get(),readAll(),group:get())
            rename(model)
            model:AddTag("W13Enemy")
        end)
        ctx:status("Applied "..profile:get().." to "..model.Name)
    end)
    page:button("Insert training rig",function()
        ctx:assertEdit()
        local marker=selectOne("BasePart")
        local pos=marker.Position+Vector3.new(0,marker.Size.Y/2+3.1,0)
        local look=marker.CFrame.LookVector*Vector3.new(1,0,1)
        assert(look.Magnitude>0.01,"Choose a level marker.")
        local model=Rig.new(CFrame.lookAt(pos,pos+look),profile:get(),readAll(),group:get())
        rename(model)
        ctx:withRuntime("Create training rig",function() model.Parent=workspace end)
        selection:Set({model})
        ctx:status("Rig placed above marker. Applied damage is live in Play.")
    end,"primary")
    page:note("Select a floor part to insert a rig at its center. Set damage to zero for a harmless drill.")
    local stopPreview
    local function stop()
        if stopPreview then stopPreview() stopPreview=nil end
    end
    ctx:onHide(stop)
    local function draw(model,path)
        stop()
        local plot,remove=Overlay.new()
        stopPreview=remove
        plot(model,model.HumanoidRootPart.CFrame,readAll(),path)
    end
    page:section("Perception lab","Preview current sliders. Amber shows hearing range. Blue samples sight against walls. Select a rig and a target part to probe a path.")
    page:row("See ranges",function()
        ctx:assertEdit()
        draw(rig())
        ctx:status("Static guide. Use F4 in Play for live data.")
    end,"Clear guides",stop)
    local version=0
    ctx:onHide(function() version+=1 end)
    page:button("Trace route to selected part",function()
        ctx:assertEdit()
        local picks=selection:Get()
        assert(#picks==2,"Select a rig and a destination part.")
        local model,goal=picks[1],picks[2]
        if goal:IsA("Model") then model,goal=goal,model end
        assert(model:IsDescendantOf(workspace) and goal:IsDescendantOf(workspace)
            and not Actors.check(model) and goal:IsA("BasePart"),"Choose a movable rig and a destination part.")
        local root=model.HumanoidRootPart
        local path=game:GetService("PathfindingService"):CreatePath({AgentRadius=2,AgentHeight=5,AgentCanJump=true})
        version+=1
        local ticket=version
        local ok,err=pcall(function() path:ComputeAsync(root.Position,goal.Position) end)
        local success=ok and path.Status==Enum.PathStatus.Success
        local points=success and path:GetWaypoints() or {}
        path:Destroy()
        if ticket~=version then return end
        ctx:assertEdit()
        assert(ok,tostring(err))
        assert(success,"No path found. Check navmesh and marker clearance in Studio.")
        local route={}
        for i=1,math.min(48,#points) do route[i]=points[i].Position+Vector3.yAxis*0.25 end
        draw(model,route)
        ctx:status(#points.." nodes. Showing first "..#route.." in green.")
    end)
    page:section("Tuning","Changing the preset resets these controls. Apply to rig to save.")
    read,write=editor(page,Profiles.fields,Profiles.defaults("Listener"))
    page:section("Patrol","Add a marker part per stop. Use the same patrol group as the rig. Number names 01, 02, 03 for route order.")
    page:note("Hunters and Wardens patrol. The Listener stays still until it hears something. Read a sighted rig to get its group, then draw stops.")
    page:row("Draw patrol",function()
        local route=group:get()
        assert(#route<=32 and route:match("^[%w_%-]+$"),"Set a patrol group first and apply it to your rig.")
        ctx.place:start("Patrol / "..route,function(point)
            local index=0
            for _,o in ipairs(game:GetService("CollectionService"):GetTagged("W13Patrol")) do
                if o:IsDescendantOf(workspace) and o:GetAttribute("W13Group")==route then
                    index=math.max(index,tonumber(o.Name:match("^(%d+)")) or 0)
                end
            end
            assert(index<999,"Use a separate patrol group.")
            local marker=Instance.new("Part")
            marker.Name=("%03d / %s"):format(index+1,route)
            marker.Anchored,marker.Transparency=true,1
            marker.CanCollide,marker.CanQuery,marker.CanTouch=false,false,false
            marker.Size,marker.Position=Vector3.new(1,0.2,1),point+Vector3.yAxis*0.1
            marker:SetAttribute("W13Group",route)
            marker:AddTag("W13Patrol")
            ctx:edit("Add patrol stop",function() marker.Parent=workspace end)
            selection:Set({marker})
            return marker.Name.."  /  Next click adds a stop. Finish to exit."
        end,true)
    end,"Finish route",function() ctx.place:finish() end)
    page:button("Mark selected patrol stop",function()
        local part=selectOne("BasePart")
        assert(part.Anchored,"Choose an anchored marker.")
        assert(#group:get()<=32 and group:get():match("^[%w_%-]*$"),"Invalid patrol group.")
        ctx:edit("Mark patrol stop",function()
            part:SetAttribute("W13Group",group:get())
            part:AddTag("W13Patrol")
        end)
        ctx:status("Added "..part.Name.." to patrol")
    end)
    page:row("Unmark stop",function()
        local part=selectOne("BasePart")
        ctx:edit("Unmark stop",function() part:RemoveTag("W13Patrol") end)
    end,"Unbind rig",function()
        local model=selectOne("Model")
        ctx:edit("Unbind rig",function() model:RemoveTag("W13Enemy") end)
    end)
    local p=ui:page("Director")
    p:section("Encounter pacing","Tune HorrorKit's Build, Peak and Recovery phases. High pressure suppresses events. Watch tension in the F4 panel.")
    local get,set=editor(p,Profiles.pacing)
    p:row("Read pacing",function()
        set(Profiles.read(workspace,true))
        ctx:status("Loaded pacing from Workspace.")
    end,"Apply pacing",function()
        ctx:edit("Save pacing",function() Profiles.write(workspace,nil,get()) end)
        ctx:status("Restart Play to use this pacing.")
    end)
    p:section("Light disturbance","Select a PointLight, SpotLight or SurfaceLight. Enabled lights dim together during a Build event.")
    oneTag(ctx,p,"Flicker","W13Flicker","Light")
    p:section("Audible decoy","Mark a part within 120 studs. A peak event draws listeners there. Author a Knock emitter in Cinematic to make it audible to players.")
    oneTag(ctx,p,"Decoy","W13Scare","BasePart")
    p:section("Field controls","Optional example inputs. F toggles the battery-powered light. Toggle Left Ctrl to walk at 5 studs/s. Leave off in places with their own controls.")
    local function controls(value)
        ctx:edit("Field input",function() workspace:SetAttribute("W13FieldControls",value) end)
        ctx:status("Field inputs "..(value and "enabled" or "disabled"))
    end
    p:row("Enable",function() controls(true) end,"Disable",function() controls(false) end)
end

return Actors
