local Placement=require(script.Parent.Placement)
local Level={}
local materials={"Concrete","Metal","CorrodedMetal","DiamondPlate","Wood","WoodPlanks","Brick","Slate","Glass","Neon","Fabric","Marble","Rock","Snow","SmoothPlastic"}

local function scenery(o)
    assert(o:IsDescendantOf(workspace) and not o:IsA("Terrain") and not o:IsA("SpawnLocation"),"Select scenery in Workspace.")
    local parent=o
    while parent~=workspace do
        assert(not (parent:HasTag("W13Machine") or parent:HasTag("W13Action") or parent:HasTag("W13Patrol")
            or parent:HasTag("W13Sled") or parent:FindFirstChildOfClass("Humanoid")),"Keep rigs, triggers and objectives out of the selection.")
        parent=parent.Parent
    end
end
function Level.parts(selection)
    local list,seen={},{}
    local function add(p)
        if p:IsA("BasePart") and not seen[p] then
            scenery(p)
            seen[p]=true
            table.insert(list,p)
        end
    end
    for _,o in ipairs(selection) do
        assert(o:IsA("BasePart") or o:IsA("Model") or o:IsA("Folder"),"Select parts, models or folders.")
        add(o)
        for _,p in ipairs(o:GetDescendants()) do add(p) end
    end
    assert(#list>0 and #list<=500,"Select 1 to 500 scenery parts.")
    return list
end

-- Use the actual vertical extent even for tilted blocks or offset pivots.
function Level.bottom(parts)
    local low=math.huge
    for _,p in ipairs(parts) do
        local cf,s=p.CFrame,p.Size
        local height=math.abs(cf.XVector.Y)*s.X+math.abs(cf.YVector.Y)*s.Y+math.abs(cf.ZVector.Y)*s.Z
        low=math.min(low,cf.Position.Y-height*0.5)
    end
    return low
end
function Level.build(ui,ctx)
    Placement.attach(ctx)
    local place=ctx.place
    local page=ui:page("Level")
    local selection=game:GetService("Selection")
    page:section("Placement floor","Surface uses the first solid floor you click. Lock a story to click through ceilings. The lock carries into Scares and Enemies.")
    place:display(page:note(""))
    local name=page:input("Floor name","Ground")
    local height=page:input("Surface Y","0")
    local function story()
        local n=name:get()
        assert(n:match("^[%w_%-]+$") and #n<=32,"Use up to 32 letters, digits, - or _.")
        return "W13Floor_"..n
    end
    local function lock(y)
        assert(y and math.abs(y)<=50000,"Enter a valid surface height.")
        place:lock(y,name:get())
        height:set(y)
    end
    page:row("Use selected floor",function()
        local picks=selection:Get()
        local p=picks[1]
        assert(#picks==1 and p:IsA("BasePart") and p:IsDescendantOf(workspace)
            and math.abs(p.CFrame.UpVector.Y)>0.999,"Select one horizontal floor block.")
        lock(p.Position.Y+p.Size.Y*0.5)
    end,"Lock to Y",function() lock(tonumber(height:get())) end)
    page:row("Save floor",function()
        local id=story()
        lock(tonumber(height:get()))
        ctx:edit("Save floor",function() workspace:SetAttribute(id,place.y) end)
        ctx:status("Saved "..place:description())
    end,"Load by name",function()
        local y=workspace:GetAttribute(story())
        assert(type(y)=="number","No saved height under this name.")
        lock(y)
    end)
    local list=page:note("")
    local function floors()
        local all={}
        for key,y in pairs(workspace:GetAttributes()) do
            if key:match("^W13Floor_") then table.insert(all,key:sub(10).." ("..tostring(y)..")") end
        end
        table.sort(all)
        list(#all>0 and "Saved  /  "..table.concat(all,"   •   ") or "No named floors saved.")
    end
    page:row("Surface mode",function() place:lock(nil) end,"List floors",floors)
    floors()
    page:section("Arrange scenery","Select one prop or model. Click a floor to move it or stamp a copy. Rotation uses its pivot.")
    local function target()
        local picks=selection:Get()
        assert(#picks==1 and not picks[1]:IsA("Folder"),"Choose one part or model.")
        Level.parts(picks)
        return picks[1]
    end
    local function move(copy)
        local obj=target()
        place:start(copy and "Duplicate" or "Move",function(point)
            local base=Level.bottom(Level.parts({obj}))
            local pivot=obj:GetPivot()
            local frame=pivot+point-Vector3.new(pivot.Position.X,base,pivot.Position.Z)
            local nextObject=obj
            if copy then
                for _,o in ipairs(obj:GetDescendants()) do
                    assert(not o:IsA("LuaSourceContainer"),"Duplicate scenery without scripts.")
                end
                nextObject=assert(obj:Clone(),"Cannot duplicate this object.")
            end
            ctx:edit("Place scenery",function()
                nextObject:PivotTo(frame)
                if copy then nextObject.Parent=obj.Parent end
            end)
            selection:Set({nextObject})
            return "Placed "..nextObject.Name
        end,false,{obj})
    end
    page:row("Move to click",function() move(false) end,"Copy to click",function() move(true) end)
    page:row("Rotate 90°",function()
        local o=target()
        ctx:edit("Rotate prop",function() o:PivotTo(o:GetPivot()*CFrame.Angles(0,math.pi/2,0)) end)
    end,"Finish",function() place:finish() end)
    page:section("Batch edit","Select parts or models. Each button changes one property. Use Scares → Level outputs to make a pillar shatter.")
    local function edit(title,fn)
        local parts=Level.parts(selection:Get())
        ctx:edit(title,function() for _,p in ipairs(parts) do fn(p) end end)
        ctx:status(title.."  /  "..#parts.." parts")
    end
    local material=page:choice("Material",materials,"Concrete")
    local tint=page:input("Tint / hex","678088")
    page:row("Set material",function()
        edit("Set material",function(p) p.Material=Enum.Material[material:get()] end)
    end,"Set tint",function()
        local s=tint:get():gsub("^#","")
        assert(s:match("^%x%x%x%x%x%x$"),"Use six hex digits.")
        local color=Color3.fromHex(s)
        edit("Set tint",function(p) p.Color=color end)
    end)
    page:row("Collision on",function() edit("Collision on",function(p) p.CanCollide=true end) end,
        "Collision off",function() edit("Collision off",function(p) p.CanCollide=false end) end)
    page:button("Anchor selection",function() edit("Anchor",function(p) p.Anchored=true end) end)
end
return Level
