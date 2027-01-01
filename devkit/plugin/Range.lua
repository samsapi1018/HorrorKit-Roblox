-- One integrated, disposable sample. The plugin and the test place share this factory.
local World=require(script.Parent.World)
local Build=require(script.Parent.WorldBuild)
local Play=require(script.Parent.Play)
local Look=require(script.Parent.Look)
local Rig=require(script.Parent.Parent.runtime.TrainingRig)
local Profiles=require(script.Parent.Parent.runtime.Profiles)
local State=require(script.Parent.Parent.runtime.PlayState)
local Spec=require(script.Parent.Parent.runtime.Machine)
local Range={}

local function part(host,name,frame,size,hex,solid)
    local p=Instance.new("Part")
    p.Name,p.Size,p.CFrame=name,size,frame
    p.Anchored=true
    p.CanCollide,p.CanTouch,p.CanQuery=solid==true,false,solid==true
    if hex then
        p.Material=solid and Enum.Material.Metal or Enum.Material.Neon
        p.Color=Color3.fromHex(hex)
    else
        p.Transparency,p.CastShadow=1,false
    end
    p.Parent=host
    return p
end

local function sign(host,frame,w,message)
    local board=part(host,"Sign",frame,Vector3.new(w,2.6,0.18),"152733")
    board.Material=Enum.Material.SmoothPlastic
    local gui=Instance.new("SurfaceGui",board)
    gui.Face=Enum.NormalId.Back
    gui.LightInfluence=0
    gui.SizingMode=Enum.SurfaceGuiSizingMode.PixelsPerStud
    gui.PixelsPerStud=48
    local label=Instance.new("TextLabel",gui)
    label.Size=UDim2.fromScale(0.91,0.82)
    label.Position=UDim2.fromScale(0.045,0.09)
    label.TextColor3=Color3.fromHex("B8F1DE")
    label.Font=Enum.Font.GothamMedium
    label.TextScaled=true
    label.TextWrapped=true
    label.BackgroundTransparency=1
    label.Text=message
end

local function action(p,kind,id,from)
    p:SetAttribute("W13Kind",kind)
    p:SetAttribute("W13Id",id)
    p:SetAttribute("W13From",from)
    p:AddTag("W13Action")
    return p
end

local function spawnPair(check,one,two)
    for i,cf in ipairs({one,two}) do
        local a=Instance.new("Attachment")
        a.Name="W13Spawn"..i
        a.CFrame=check.CFrame:ToObjectSpace(cf*CFrame.new(0,3.5,0))
        a.Parent=check
    end
end

local function wakeTrack(hall)
    local track=Instance.new("Folder")
    track.Name="Descent"
    track:SetAttribute("W13Owned",true)
    for i,view in ipairs({
        {0,1,-3, 0,11,-9, 0.8,76},
        {0,3,-4, 0,5,-19, 1.1,66},
        {0,5,-9, 0,5,-24, 0.25,58},
    }) do
        local value=Instance.new("CFrameValue")
        value.Name=("%03d"):format(i)
        local position=Vector3.new(view[1],view[2],view[3])
        value.Value=hall*CFrame.lookAt(position,Vector3.new(view[4],view[5],view[6]))
        value:SetAttribute("W13Key",true)
        value:SetAttribute("FOV",view[8])
        value:SetAttribute("Seconds",view[7])
        value:SetAttribute("Ease","Smooth")
        value.Parent=track
    end
    return track
end

function Range.make()
    local C,V=CFrame.new,Vector3.new
    local sample=Instance.new("Model")
    sample.Name="Ward13Benchmark"
    sample:SetAttribute("W13Owned",true)
    local origin=C(0,168,0)
    local pass=World.benchmark(origin)
    pass.Parent=sample
    local land=pass.Landscape
    for i,mark in ipairs({land.SledStart,land.SledStart2}) do
        local ride=Play.sled(mark.CFrame)
        ride.Name="Kestrel "..i
        ride.Parent=sample
    end
    local at=origin*C(0,0.1,12)
    local camp=action(part(sample,"Camp",at,V(6,0.2,3),"304A58",true),"Checkpoint","Camp","Camp")
    camp:SetAttribute("W13Start",true)
    spawnPair(camp,land.CampSpawn.CFrame,land.CampSpawn2.CFrame)
    local spawn=Instance.new("SpawnLocation")
    spawn.Name,spawn.Anchored,spawn.Neutral,spawn.Duration="Camp landing",true,true,1
    spawn.Size,spawn.CFrame,spawn.Transparency=V(7,0.2,3),origin*C(0,-0.2,12),1
    spawn.CanCollide=false
    spawn.Parent=sample
    sign(sample,origin*C(0,4,-5),6.5,"01   /   DESCENT\nWASD   ·   DRIVE")
    part(sample,"Trailhead",origin*C(0,1.5,-5),V(0.3,3,0.3),"233941",true)
    local skip=action(part(sample,"Skip the ride",origin*C(15,1,9),V(3,2,2),"E69650"),"Exit","Cells","Camp")
    sign(sample,origin*C(15,3.6,9),6,"SKIP RIDE")
    local line=land.SledFinish.CFrame
    local crash=action(part(sample,"Whiteout",line*C(0,4,0),V(88,22,28)),"Crash","Cells","Camp")
    crash:SetAttribute("W13Cue","Descent")
    skip:SetAttribute("W13Cue","Descent")
    local storm=part(sample,"Snow squall",line*C(0,7,32),V(160,105,120))
    storm:SetAttribute("Preset","Whiteout")
    storm:AddTag("W13LookZone")
    for _,side in ipairs({-1,1}) do
        part(sample,"Beacon",line*C(side*11,4,0),V(0.5,8,0.5),"FB974F")
    end

    local hall=C(0,42,205)
    local cells=Build.room(hall,"Cell block")
    cells.Parent=sample
    local theatre=Build.room(hall*C(0,0,-40),"Theatre")
    theatre.Parent=sample
    local sump=Build.room(hall*C(0,0,-80),"Sump")
    sump.Parent=sample
    part(cells,"Block wall",hall,V(10,16,1),"35464B",true)
    part(sump,"Block wall",hall*C(0,0,-120),V(10,16,1),"35464B",true)
    local pad=action(part(cells,"Cells",hall*C(0,0.06,-7),V(5,0.12,3),"526F70",true),
        "Checkpoint","Cells","Cells")
    spawnPair(pad,cells.CellStart1.CFrame,cells.CellStart3.CFrame)
    sign(cells,hall*C(0,11,-38.93),9,"02   /   THEATRE")
    sign(theatre,hall*C(0,11,-78.93),9,"03   /   SUMP")
    local transfer=action(part(sump,"Relay access",hall*C(0,2,-117),V(3,2,1),"78ECCA"),"Exit","Outpost","Cells")
    sign(sump,transfer.CFrame*C(0,3,0),7,"RELAY   /   E")
    local pack=action(part(theatre,"Battery",hall*C(-10,1.2,-58),V(1,2,1),"91D8D0"),"Search",nil,"Cells")
    pack:SetAttribute("W13Loot","Battery")

    local threshold=part(theatre,"Stage fright",hall*C(0,4,-41),V(10,8,6))
    local entrance=Spec.defaults()
    entrance.Channel,entrance.Style,entrance.Hold="Theatre","Watcher",3
    Spec.bind(threshold,entrance)
    for _,o in ipairs(theatre:GetDescendants()) do
        if o:IsA("Light") then Spec.link(o,"Theatre","Blackout") end
    end
    local rattle=Spec.defaults()
    rattle.Trigger,rattle.Channel,rattle.Delay="Search","Rattle",0.5
    Spec.bind(pack,rattle)
    Spec.link(part(theatre,"Loose grille",hall*C(-11,3,-63),V(2,5,0.4),"914C3B",true),"Rattle","Shatter")

    local bay=C(95,42,140)
    local relay=Play.demo(bay)
    relay.Parent=sample
    relay.Outpost:SetAttribute("W13Start",false)
    part(relay,"Roof",bay*C(0,12.5,0),V(52,1,64),"31434B",true)
    local zone=part(relay,"Ward air",bay*C(0,6,0),V(54,16,66))
    zone:SetAttribute("Preset","Ward")
    zone:AddTag("W13LookZone")
    for _,obj in ipairs(relay:GetDescendants()) do
        if obj:IsA("PointLight") then obj:AddTag("W13Flicker") end
    end
    sign(relay,bay*C(0,8.5,-11.42),17,"04   /   RESTORE POWER\n3 FUSES   +   1 SUPPLY CASE")
    sign(relay,bay*C(0,6,-30.8),14,"SAVE AT GATE   /   EVACUATE")
    local baseline=Profiles.defaults("Listener")
    baseline.Damage,baseline.ChaseSpeed=10,14
    local listener=Rig.new(bay*C(16,3.1,-5),"Listener",baseline,"Relay")
    listener.Parent=relay
    part(relay,"Pipe knock",bay*C(-18,3,-6),V(1,1,1)):AddTag("W13Scare")
    local actions={}
    for _,obj in ipairs(sample:GetDescendants()) do
        if obj:HasTag("W13Action") then table.insert(actions,State.read(obj)) end
    end
    State.new(actions) -- reject an invalid generated graph before modifying the place
    return sample,wakeTrack(hall)
end

function Range.insert()
    local storage=game:GetService("ReplicatedStorage")
    assert(not workspace:FindFirstChild("Ward13Benchmark") and not workspace:FindFirstChild("Ward13ScareLab"),"Use a fresh place for each sample.")
    assert(not workspace:FindFirstChild("WARD13"),"Use a fresh file, not your existing ward.")
    assert(not storage:FindFirstChild("W13Shots") and not storage:FindFirstChild("W13Look"),
        "Choose a fresh Baseplate without existing looks or shots.")
    for _,p in ipairs(game:GetService("CollectionService"):GetTagged("W13Action")) do
        assert(not p:IsDescendantOf(workspace),"Choose an empty place without existing actions.")
    end
    local range,track=Range.make()
    local shots=Instance.new("Folder")
    shots.Name="W13Shots"
    shots:SetAttribute("W13Owned",true)
    track.Parent=shots
    Look.apply("Aurora")
    workspace:SetAttribute("W13FieldControls",true)
    shots.Parent=storage
    range.Parent=workspace
    return range
end
return Range
