return function(import)
    local motion=import("runtime/TrainingMotion")
    local step,idle=motion.pose("Idle",0,math.pi/2,0)
    local stride,strike=motion.pose("Attack",19,math.pi/2,0)
    assert(step==0 and stride>0 and strike>idle+1)
    local P=import("runtime/Profiles")
    local attrs={}
    local rig={
        GetAttribute=function(_,key) return attrs[key] end,
        SetAttribute=function(_,key,value) attrs[key]=value end,
    }
    for _,name in ipairs(P.names) do
        local c=P.defaults(name)
        P.write(rig,name,c,"A")
        local read,errors=P.read(rig)
        assert(#errors==0 and (read.Blind==(name=="Listener")))
        for k,v in pairs(c) do assert(v==read[k]) end
    end
    local invalid=P.defaults("Hunter")
    invalid.Damage=0/0
    assert(not pcall(P.write,rig,"Hunter",invalid,""))
    assert(attrs.W13Profile=="Warden" and attrs.W13Damage==70)
    attrs.W13Damage=math.huge
    local got,issues=P.read(rig)
    assert(got.Damage==70 and #issues==1)
    assert(not pcall(P.write,rig,"Hunter",P.defaults("Hunter"),"../"))
    local pace=P.read(rig,true)
    assert(pace.BuildSeconds==25)
    pace.Seed=55
    P.write(rig,nil,pace)
    assert(P.read(rig,true).Seed==55)
    local Metrics=import("runtime/Metrics")
    local m=Metrics.new(20)
    assert(m:summary()==0)
    for i=1,18 do m:push(0.01) end
    m:push(0.04)
    m:push(0.07)
    m:push(0/0)
    local fps,tail,over,n=m:summary()
    assert(math.abs(fps-20/0.29)<0.001 and tail==40 and over==2 and n==20)
    for _=1,21 do m:push(0.025) end
    fps,tail,over,n=m:summary()
    assert(math.abs(fps-40)<0.001 and tail==25 and over==0 and n==20)
    assert(Metrics.avatar(rig)=="Waiting for character")
    import("helpers/scene").install()
    rig.Character=Instance.new("Model")
    local root=Instance.new("Part",rig.Character)
    root.Name="HumanoidRootPart"
    root.Position=Vector3.new(11.7,3.1,-6.9)
    root.AssemblyLinearVelocity=Vector3.new(3,0,-4)
    local h=Instance.new("Humanoid",rig.Character)
    h.Health=70
    rig:SetAttribute("W13Hidden",true)
    rig:SetAttribute("W13Powered",true)
    rig:SetAttribute("W13Reading",false)
    local status=Metrics.avatar(rig)
    assert(status:find("70") and status:find("5.0 studs/s") and status:find("12, 3, %-7"))
    assert(status:find("Hidden") and status:find("Powered") and not status:find("Reading"))
end
