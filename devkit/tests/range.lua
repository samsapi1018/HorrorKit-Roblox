return function(import)
    import("helpers/scene").install()
    UDim2={fromScale=function(x,y) return {x,y} end}
    local Range=import("plugin/Range")
    local State=import("runtime/PlayState")
    local Math=import("runtime/LookMath")
    local Audit=import("plugin/Audit")
    local services={
        Lighting=Instance.new("Lighting"),ReplicatedStorage=Instance.new("ReplicatedStorage"),
        CollectionService={GetTagged=function() return {} end},
    }
    game={GetService=function(_,name) return assert(services[name],name) end}
    workspace=Instance.new("Workspace")
    local function color(r,g,b)
        return {R=r,G=g,B=b,Lerp=function(a,o,t)
            return color(a.R+(o.R-a.R)*t,a.G+(o.G-a.G)*t,a.B+(o.B-a.B)*t)
        end}
    end
    Color3.new=color
    Color3.fromRGB=function(r,g,b) return color(r/255,g/255,b/255) end
    local existing=Instance.new("Model",workspace)
    existing.Name="WARD13"
    assert(not pcall(Range.insert) and not services.ReplicatedStorage.W13Look)
    existing:Destroy()
    local sample=Range.insert()
    local shots=services.ReplicatedStorage.W13Shots
    local shot=shots.Descent
    assert(workspace:GetAttribute("W13FieldControls")==true)
    assert(services.ReplicatedStorage.W13Look.Preset.Value=="Aurora")
    assert(not pcall(Range.insert) and #workspace:GetChildren()==1)
    for _,item in ipairs(sample:GetDescendants()) do
        if item:IsA("Light") and item.Enabled==nil then item.Enabled=true end
    end
    local counts,flags=Audit.scan(workspace,shots,{parts=5000,moving=130,shadows=12})
    assert(#flags==0,table.concat(flags,", "))
    assert(counts.machines==2 and counts.outputs>1)
    assert(counts.actions==16 and counts.rigs==1 and counts.sleds==2 and counts.lights>0)
    local actions,sleds,rigs={},0,0
    local function find(name)
        local result=sample:FindFirstChild(name,true)
        assert(result,"Missing "..name)
        return result
    end
    for _,item in ipairs(sample:GetDescendants()) do
        if item:HasTag("W13Action") then
            assert(item.Anchored)
            table.insert(actions,State.read(item))
        end
        if item:HasTag("W13Sled") then sleds+=1 end
        if item:HasTag("W13Enemy") then rigs+=1 end
    end
    assert(sleds==2 and rigs==1)
    local keys,duration=Math.shots(shot)
    assert(#keys==3 and math.abs(duration-2.15)<0.001)
    assert(find("Whiteout"):GetAttribute("W13Cue")==shot.Name)
    local s=State.new(actions)
    assert(s.chapter=="Camp")
    assert(find("Cells").W13Spawn1 and find("Cells").W13Spawn2)
    local function use(name)
        for _,a in ipairs(actions) do
            if a.label==name and not s.used[a] then return s:apply(a) end
        end
        error("Missing action "..name)
    end
    assert(not use("Relay access"))
    assert(use("Whiteout") and s.chapter=="Cells" and s.lives==5)
    assert(not use("Skip the ride"))
    assert(use("Relay access") and s.chapter=="Outpost")
    assert(not use("Gate") and not use("Breaker") and not use("Evacuation"))
    assert(use("Supply case"))
    assert(s:fail() and not s:fail() and s:resume())
    assert(s.fuses.Relay==nil and s.lives==4 and s.chapter=="Outpost")
    for _=1,3 do assert(use("Relay fuse")) end
    assert(use("Supply case") and use("Breaker") and use("Service gate"))
    assert(use("Gate") and s:fail() and s:resume())
    assert(s.powered.Relay and use("Evacuation") and s.phase=="Complete")
    s:restart()
    assert(use("Skip the ride") and s.chapter=="Cells")
end
