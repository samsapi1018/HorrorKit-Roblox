-- Machines are data on normal Roblox objects. Preview geometry lives only in the dock.
local Spec=require(script.Parent.Parent.runtime.Machine)
local Effect=require(script.Parent.Parent.runtime.ScareEffect)
local Rig=require(script.Parent.Parent.runtime.TrainingRig)
local Profiles=require(script.Parent.Parent.runtime.Profiles)
local Scares={}

function Scares.create(c,point,size,guide)
    local o
    if guide then
        o=Rig.new(CFrame.new(point+Vector3.yAxis*3.1),"Hunter",Profiles.defaults("Hunter"),"")
        o:RemoveTag("W13Enemy")
        o.Name="Orderly"
    else
        assert(c.Trigger=="Enter" or c.Trigger=="Prompt" or c.Trigger=="Dialogue",
            "Use Apply on an existing action or a Manual host.")
        o=Instance.new("Part")
        o.Name=c.Trigger.." / "..(c.Channel~="" and c.Channel or c.Style)
        o.Anchored=true
        o.CanCollide=false
        o.CanTouch=false
        if c.Trigger=="Enter" then
            o.Transparency,o.CanQuery,o.CastShadow=1,false,false
            o.Size=size
            o:SetAttribute("W13Zone",true)
        else
            o.Size=Vector3.new(1,3.2,1)
            o.Material=Enum.Material.Metal
            o.Color=Color3.fromRGB(130,90,66)
        end
        o.Position=point+Vector3.yAxis*(o.Size.Y*0.5)
    end
    Spec.bind(o,c)
    return o
end

function Scares.targets(objects,group,mode,remove)
    local picked,seen={},{}
    local function add(o)
        if seen[o] then return end
        if remove then
            if not o:HasTag("W13Output") then return end
        else
            local err=Spec.checkOutput(o,group,mode)
            assert(not err,err)
            if o:IsA("BasePart") then
                assert(not o:IsA("SpawnLocation") and not o:IsA("Seat") and not o:IsA("VehicleSeat"),"Choose scenery only.")
            end
        end
        seen[o]=true
        table.insert(picked,o)
    end
    for _,obj in ipairs(objects) do
        assert(obj:IsDescendantOf(workspace),"Select objects in Workspace.")
        local batch=obj:IsA("Model") or obj:IsA("Folder")
        local class=(mode=="Blackout" or mode=="Illuminate") and "Light" or (mode=="Play sound" and "Sound" or "BasePart")
        if not batch and not remove and not (obj:IsA("BasePart") and class~="BasePart") then
            add(obj)
        else
            if remove then add(obj) end
            local found=false
            for _,o in ipairs(obj:GetDescendants()) do
                if remove or o:IsA(class) then add(o) found=true end
            end
            assert(remove or found,"No "..class.." in "..obj.Name)
        end
    end
    assert(#picked>=1 and #picked<=100,"Choose 1 to 100 matching targets.")
    return picked
end

function Scares.build(ui,ctx)
    local page=ui:page("Scares")
    local select=game:GetService("Selection")
    local c=Spec.defaults()
    local fields={}
    local function read()
        local values={}
        for k,control in pairs(fields) do values[k]=control:get() end
        local err=Spec.validate(values)
        assert(not err,err)
        return values
    end
    local function single()
        local group=select:Get()
        assert(#group==1 and group[1]:IsDescendantOf(workspace),"Select one machine, part or NPC.")
        return group[1]
    end
    page:section("Jumpscare machine","Pick a trigger, click Place, then click a floor. Default is one scare per player. On a new place this installs the runtime.")
    for _,key in ipairs({"Trigger","Style","Audience"}) do fields[key]=page:choice(key,Spec.choices[key],c[key]) end
    fields.Channel=page:input("Level channel","")
    local width,height,depth
    local function size() return Vector3.new(width:get(),height:get(),depth:get()) end
    local function start(guide)
        if guide then fields.Trigger:set("Dialogue") end
        local config=read()
        assert(table.find({"Prompt","Enter","Dialogue"},config.Trigger),"Use Apply to bind this type to an existing host.")
        ctx.place:start(guide and "Guide NPC" or config.Trigger,function(p)
            local o=Scares.create(config,p,size(),guide)
            ctx:withRuntime("Create jumpscare",function() o.Parent=workspace end)
            select:Set({o})
            return "Added "..o.Name..". Press Play to test."
        end)
    end
    page:button("Place machine",function() start(false) end,"primary")
    page:row("Place guide NPC",function() start(true) end,"Cancel placement",function() ctx.place:finish() end)
    page:row("Read selected",function()
        local o=single()
        assert(o:HasTag("W13Machine"),"Select a machine.")
        local values,err=Spec.read(o)
        assert(not err,err)
        for k,control in pairs(fields) do control:set(values[k]) end
        if o:GetAttribute("W13Zone") then
            width:set(o.Size.X) height:set(o.Size.Y) depth:set(o.Size.Z)
        end
        ctx:status("Read "..o.Name)
    end,"Apply to selected",function()
        local o,values=single(),read()
        local err=Spec.checkHost(o,values)
        assert(not err,err)
        assert(not o:GetAttribute("W13Zone") or values.Trigger=="Enter","Use a visible part for other trigger types.")
        ctx:withRuntime("Configure machine",function()
            if o:GetAttribute("W13Zone") then
                o.CFrame=o.CFrame*CFrame.new(0,(size().Y-o.Size.Y)*0.5,0)
                o.Size=size()
            end
            Spec.bind(o,values)
        end)
        ctx:status("Saved "..values.Trigger.." / "..o.Name)
    end)
    local boxes={}
    local function clear()
        for _,box in ipairs(boxes) do box:Destroy() end
        table.clear(boxes)
    end
    ctx:onHide(clear)
    local function machines()
        local list={}
        for _,o in ipairs(game:GetService("CollectionService"):GetTagged("W13Machine")) do
            if o:IsDescendantOf(workspace) then table.insert(list,o) end
        end
        table.sort(list,function(a,b) return a:GetFullName()<b:GetFullName() end)
        return list
    end
    page:row("Show bounds",function()
        ctx:assertEdit()
        clear()
        for _,o in ipairs(machines()) do
            if #boxes==200 then break end
            local box=Instance.new("SelectionBox")
            box.Color3=Color3.fromRGB(117,229,201)
            box.SurfaceTransparency=0.9
            box.LineThickness=0.04
            box.Adornee=o
            box.Parent=game:GetService("CoreGui")
            table.insert(boxes,box)
        end
        ctx:status(#boxes.." outlines / first 200 machines")
    end,"Clear bounds",clear)
    page:row("Next machine",function()
        local list=machines()
        assert(#list>0,"No machines in Workspace.")
        local i=(table.find(list,select:Get()[1]) or 0)%#list+1
        select:Set({list[i]})
        ctx:status(i.." / "..#list.."  "..list[i].Name.."  •  Read selected to edit")
    end,"Unbind",function()
        local o=single()
        assert(o:HasTag("W13Machine"),"Select a machine.")
        ctx:edit("Unbind machine",function() Spec.unbind(o) end)
        clear()
        ctx:status("Removed trigger. Original object kept.")
    end)
    page:section("Dock preview","Silent. Does not spend a use or change the scene.")
    local canvas=page:_row(152,Color3.fromRGB(9,14,18))
    local stop
    local function clearPreview()
        if stop then stop() stop=nil end
    end
    local function preview(soft)
        clearPreview()
        local values=read()
        stop=Effect.play(canvas,{style=values.Style,length=values.Length,intensity=values.Intensity/100,
            image=values.Image,preview=true},soft)
        ctx:status("Preview / "..values.Style.." / "..values.Length.." s")
    end
    ctx:onHide(clearPreview)
    page:row("Full preview",function() preview(false) end,"Reduced preview",function() preview(true) end)
    page:section("Level outputs","Set the same channel on the machine and its targets. Select scenery, lights or Sound objects. World changes affect everyone.")
    local mode=page:choice("Effect",Spec.outputs,"Shatter")
    local function link(remove)
        local key,action=fields.Channel:get(),mode:get()
        local list=Scares.targets(select:Get(),key,action,remove)
        ctx:withRuntime("Edit level links",function()
            for _,o in ipairs(list) do
                if remove then
                    o:RemoveTag("W13Output")
                    o:SetAttribute("W13Channel",nil)
                    o:SetAttribute("W13OutputMode",nil)
                else Spec.link(o,key,action) end
            end
        end)
        ctx:status((remove and "Unlinked " or key.." / "..action.." / ")..#list.." targets")
    end
    page:row("Link selection",function() link(false) end,"Unlink",function() link(true) end)
    page:section("Timing & reach","A zero hold keeps changes until reset. Nearby and Party share one timer. Guide roam only applies to Dialogue NPCs.")
    fields.Enabled=page:toggle("Enabled",true)
    for _,f in ipairs(Spec.fields) do fields[f[1]]=page:slider(f[2],f[3],f[4],f[5],f[6]) end
    page:section("Entry volume","Applies only to Enter zones created here. The bottom stays on the floor.")
    width=page:slider("Width",1,160,1,10)
    height=page:slider("Height",1,80,1,8)
    depth=page:slider("Depth",1,160,1,6)
    page:section("Dialogue & assets","Use audio and art you have permission to use. Blank fields use the built-in effect. Apply to save.")
    for _,f in ipairs(Spec.text) do
        if f[1]~="Channel" then fields[f[1]]=page:input(f[2],f[3]) end
    end
end
return Scares
