-- Local, non-archivable, non-queryable diagnostics. Reuse a bounded line pool.
local Overlay={}
local amber = Color3.fromRGB(244,181,75)
local sky = Color3.fromRGB(96,209,243)
local coral = Color3.fromRGB(253,106,100)
local mint = Color3.fromRGB(86,234,168)

function Overlay.new()
    local pool,used={},0
    local host=Instance.new("Folder")
    host.Name="W13_Inspection"
    host.Archivable=false
    local function line(a,b,tint,thick)
        local distance=(a-b).Magnitude
        if distance<0.02 or distance>2000 or used>=112 then return end
        used+=1
        local p=pool[used]
        if not p then
            p=Instance.new("Part")
            p.Name="Guide"
            p.Anchored=true
            p.CanCollide=false
            p.CanTouch=false
            p.CanQuery=false
            p.CastShadow=false
            p.Transparency=0.25
            p.Material=Enum.Material.Neon
            p.Parent=host
            pool[used]=p
        end
        p.Size=Vector3.new(thick,thick,distance)
        p.CFrame=CFrame.lookAt((a+b)*0.5,b)
        p.Color=tint
        p.Transparency=0.25
    end
    local function draw(model, cf, config, path, memory)
        if not workspace.CurrentCamera then return end
        host.Parent=workspace.CurrentCamera
        used=0
        local center=cf.Position
        local v=cf.LookVector*Vector3.new(1,0,1)
        local flat=if v.Magnitude>0.01 then CFrame.lookAt(center,center+v) else CFrame.new(center)
        local prev
        for i=0,32 do
            local p=(flat*CFrame.Angles(0,i*math.pi/16,0)*CFrame.new(0,-2,-config.HearingRange)).Position
            if prev then line(prev,p,amber,0.14) end
            prev=p
        end
        if not config.Blind and config.VisionRange>0 then
            local ray=RaycastParams.new()
            ray.FilterType=Enum.RaycastFilterType.Exclude
            ray.FilterDescendantsInstances=model and {model} or {}
            prev=nil
            for i=0,16 do
                local dir=(flat*CFrame.Angles(0,math.rad(config.FOV)*(i/16-0.5),0)).LookVector*config.VisionRange
                local hit=workspace:Raycast(center,dir,ray)
                local tip=hit and hit.Position or center+dir
                if prev then line(prev,tip,sky,0.12) end
                if i%4==0 then line(center,tip,sky,0.09) end
                prev=tip
            end
        end
        if memory then
            line(center,memory,coral,0.1)
            line(memory-Vector3.yAxis*2,memory+Vector3.yAxis*2,coral,0.55)
        end
        prev=center
        for _,point in ipairs(path or {}) do
            line(prev,point,mint,0.24)
            prev=point
        end
        for i=used+1,#pool do pool[i].Transparency=1 end
    end
    return draw,function() host:Destroy() end
end
return Overlay
