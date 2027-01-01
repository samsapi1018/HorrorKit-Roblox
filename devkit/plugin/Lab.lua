-- A self-contained three-bay Studio test. All geometry is local to the scene.
local Spec=require(script.Parent.Parent.runtime.Machine)
local Rig=require(script.Parent.Parent.runtime.TrainingRig)
local Profiles=require(script.Parent.Parent.runtime.Profiles)
local Lab={}
local V,C,H=Vector3.new,CFrame.new,Color3.fromHex

function Lab.make()
    local room=Instance.new("Model")
    room.Name="Ward13ScareLab"
    room:SetAttribute("W13Owned",true)
    local function block(name,x,y,z,w,h,d,color,material,decor)
        local p=Instance.new("Part")
        p.Name,p.Size,p.CFrame=name,V(w,h,d),C(x,y,z)
        p.Anchored,p.CanCollide,p.CanTouch=true,not decor,false
        p.Material=Enum.Material[material or "Metal"]
        p.Color=H(color)
        if decor then p.CanQuery=false end
        p.Parent=room
        return p
    end
    local function board(x,y,z,width,height,color,text)
        local panel=block("Lab sign",x,y,z,width,height,0.16,"111B23","SmoothPlastic",true)
        local face=Instance.new("SurfaceGui",panel)
        face.Face=Enum.NormalId.Back
        face.LightInfluence=0
        face.SizingMode=Enum.SurfaceGuiSizingMode.PixelsPerStud
        face.PixelsPerStud=40
        local label=Instance.new("TextLabel",face)
        label.Size=UDim2.fromScale(0.92,0.78)
        label.Position=UDim2.fromScale(0.04,0.11)
        label.Font=Enum.Font.GothamMedium
        label.TextColor3=H(color)
        label.TextScaled,label.TextWrapped,label.BackgroundTransparency=true,true,1
        label.Text=text
    end
    local function lamp(x,y,z,tint)
        local strip=block("Work light",x,y,z,7,0.22,0.55,tint,"Neon",true)
        local l=Instance.new("PointLight",strip)
        l.Enabled,l.Color,l.Brightness,l.Range=true,H(tint),2.2,21
        return l
    end
    local function machine(host,trigger,style,key,shared)
        local config=Spec.defaults()
        config.Trigger,config.Style,config.Channel=trigger,style,key
        config.Limit,config.Cooldown,config.Hold=0,6,4
        config.Audience=shared and "Party" or "Player"
        if trigger=="Dialogue" then
            config.Line="The window is cracked. Should we knock on the glass?"
            config.Risk,config.Safe,config.Reply="Knock twice","Stay quiet","Good. It hunts by sound."
        end
        Spec.bind(host,config)
    end
    -- The deck clears a standard Baseplate. Open sight lines from spawn make
    -- the three trials discoverable without a separate tutorial overlay.
    block("Deck",0,2.5,0,66,1,58,"394B54","Concrete")
    block("Ceiling",0,18.5,0,66,1,58,"152532","Metal")
    for _,side in ipairs({-1,1}) do
        block("Outer wall",side*32.5,10.5,0,1,15,58,"2A3642","Concrete")
        block("End wall",0,10.5,side*28.5,64,15,1,"25333E","Concrete")
        block("Fire wall",side*10.5,10.5,-14,1,15,28,"1F2A34","DiamondPlate")
        for z=-25,25,10 do
            block("Rib",side*31.85,10,z,0.6,14,0.65,"49545C")
        end
    end
    board(0,15,1,47,2.4,"D2EFE8","WARD   /   13      •      RESPONSE LAB")
    board(0,12.8,1,37,1.5,"AEC2CD","J   SCARE LEVEL      /      F4   TEST PANEL      /      6s   REARM")
    for i,x in ipairs({-21,0,21}) do
        local tint=({"FFB26B","86E4D2","B0B9FF"})[i]
        local title=({"01   /   WALK IN","02   /   INSPECT   ·   E","03   /   TALK   ·   E"})[i]
        board(x,10.4,0,17,2.2,tint,title)
        local l=lamp(x,16.8,-9,tint)
        if i==1 then Spec.link(l,"Bay1","Blackout") end
        lamp(x,16.8,14,"D0E9EF")
        for _,s in ipairs({-1,1}) do
            block("Trail",x+s*4,3.03,0,0.14,0.05,22,tint,"Neon",true)
            block("Portal",x+s*8,7,0,0.2,8,0.25,tint,"Neon",true)
        end
        for z=-8,6,3 do block("Distance mark",x,3.04,z,0.6,0.05,0.6,tint,"Neon",true) end
    end
    local entry=block("Trip line",-21,7,-5,21,8,6,"FFB26B","Metal",true)
    entry.Transparency=1
    entry:SetAttribute("W13Zone",true)
    machine(entry,"Enter","Watcher","Bay1",false)
    board(-21,9,-19,15,2.4,"FFB26B","01   /   CROSS THE LINE\nLight returns in four seconds")
    block("Threshold",-21,3.04,-2,20,0.06,0.25,"FFB26B","Neon",true)
    for _,x in ipairs({-27,-15}) do
        local eye=block("Eye",x,7.8,-15,0.8,0.16,0.2,"FF813B","Neon",true)
        eye.Transparency=1
        Spec.link(eye,"Bay1","Reveal")
    end
    local post=block("Pressure test",0,4.8,-7,2.2,3.6,1.8,"567174","DiamondPlate")
    block("Switch",0,6.65,-7,1.2,0.3,1.1,"83FFE3","Neon",true)
    machine(post,"Prompt","Lunge","Bay2",true)
    board(0,11,-18,15,2.4,"86E4D2","02   /   LOAD TEST\nPillars reset after four seconds")
    for _,x in ipairs({-4.5,4.5}) do
        Spec.link(block("Test pillar",x,7,-12,2.4,8,2.4,"90AFB0","Concrete"),"Bay2","Shatter")
    end
    Spec.link(block("Shutter",0,6.5,-14,6,7,0.7,"2B555B","DiamondPlate"),"Bay2","Open")
    board(0,7,-21,9,2.2,"86E4D2","CLEAR")
    local guide=Rig.new(C(21,6.1,-6)*CFrame.Angles(0,math.pi,0),"Hunter",Profiles.defaults("Hunter"),"")
    guide.Name="Orderly"
    guide:RemoveTag("W13Enemy")
    guide.HumanoidRootPart.Anchored=true
    guide.Parent=room
    machine(guide,"Dialogue","Blackout","Bay3",true)
    board(21,12.7,-13.5,17,2.4,"B0B9FF","03   /   SOUND IS BAIT\n1   Knock      2   Stay quiet")
    local glass=block("Observation glass",21,10.5,-14,21,15,0.45,"96AEBD","SmoothPlastic")
    glass.Transparency=0.78
    local lure=block("Rattle",15,4,-16,1,1,1,"FFC26C","Neon",true)
    Spec.link(lure,"Bay3","Decoy")
    local warning=lamp(18,13,-21,"FF764A")
    warning.Enabled=false
    Spec.link(warning,"Bay3","Illuminate")
    local profile=Profiles.defaults("Listener")
    profile.Damage,profile.HearingRange=0,26
    local listener=Rig.new(C(27,6.1,-23)*CFrame.Angles(0,math.pi,0),"Listener",profile,"Lab")
    listener.Name="Observation / Listener"
    listener.Parent=room
    return room
end

function Lab.insert()
    for _,name in ipairs({"Ward13ScareLab","Ward13Benchmark","WARD13"}) do
        assert(not workspace:FindFirstChild(name),"Open a fresh Baseplate for this lab.")
    end
    local spawn
    for _,obj in ipairs(workspace:GetDescendants()) do
        if obj:IsA("SpawnLocation") then
            assert(not spawn and obj.Parent==workspace and obj.Name=="SpawnLocation" and obj.Enabled and obj.Neutral,
                "Use an empty place with at most one default spawn.")
            spawn=obj
        end
        assert(not obj:HasTag("W13Action") and not obj:HasTag("W13Machine") and not obj:HasTag("W13Output"),
            "Choose a blank place without gameplay or machines.")
    end
    local room=Lab.make()
    if not spawn then
        spawn=Instance.new("SpawnLocation")
        spawn.Name,spawn.Anchored,spawn.Neutral,spawn.Duration="Lab entry",true,true,0
        spawn.Size,spawn.Transparency,spawn.CanCollide=V(6,0.2,4),1,false
        spawn.Parent=room
    end
    spawn.CFrame=C(0,3+spawn.Size.Y*0.5,21)
    workspace:SetAttribute("W13FieldControls",true)
    room.Parent=workspace
    return room
end
return Lab
