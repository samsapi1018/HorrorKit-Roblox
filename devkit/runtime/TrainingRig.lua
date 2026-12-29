-- Original jointed R6 stand-in. The game's final monster mesh is not needed to test AI.
local Profiles = require(script.Parent.Profiles)
local Rig = {}

function Rig.new(cf, name, config, group)
    local model = Instance.new("Model")
    model.Name = name .. " / Test"
    local dark = Color3.fromRGB(34,42,47)
    local cloth = Color3.fromRGB(66,80,81)
    local ivory = Color3.fromRGB(198,189,159)
    local function body(label, x,y,z, w,h,d, color)
        local part = Instance.new("Part")
        part.Name, part.Size = label, Vector3.new(w,h,d)
        part.CFrame, part.Color = cf * CFrame.new(x,y,z), color
        part.Material = Enum.Material.SmoothPlastic
        part.CanCollide = label=="Torso" or label=="Head"
        part.Parent = model
        return part
    end
    local function join(a,b,label,offset)
        local m=Instance.new("Motor6D")
        m.Name,m.Part0,m.Part1 = label,a,b
        m.C0=offset
        m.C1=b.CFrame:ToObjectSpace(a.CFrame*offset)
        m.Parent=a
    end
    local root=body("HumanoidRootPart",0,0,0,2,2,1,dark)
    root.Transparency=1
    model.PrimaryPart=root
    local torso=body("Torso",0,0,0,2,2,1,cloth)
    local head=body("Head",0,1.5,0,1.2,1.15,1.12,ivory)
    join(root,torso,"RootJoint",CFrame.new())
    join(torso,head,"Neck",CFrame.new(0,1,0))
    for _,s in ipairs({-1,1}) do
        local side=s==-1 and "Left" or "Right"
        join(torso,body(side.." Leg",s*0.5,-2,0,0.96,2,0.94,dark),
            side.." Hip",CFrame.new(s*0.5,-1,0))
        join(torso,body(side.." Arm",s*1.37,-0.23,0,0.68,2.5,0.8,cloth),
            side.." Shoulder",CFrame.new(s,0.7,0))
    end
    local band=body("Band",0,1.55,-0.02,1.28,0.38,1.17,dark)
    join(head,band,"Mask",CFrame.new())
    local signal=body("Signal",0,1.55,-0.63,0.84,0.09,0.06,
        config.Blind and Color3.fromRGB(255,170,64) or Color3.fromRGB(255,78,62))
    signal.Material=Enum.Material.Neon
    join(head,signal,"Lamp",CFrame.new())
    local h=Instance.new("Humanoid")
    h.DisplayDistanceType=Enum.HumanoidDisplayDistanceType.None
    h.BreakJointsOnDeath=false
    h.Parent=model
    Instance.new("Animator",h)
    Profiles.write(model,name,config,group or "")
    model:AddTag("W13Enemy")
    model:AddTag("W13Training")
    return model
end
return Rig
