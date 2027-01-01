-- Studio fields, rig attributes and defaults stay in sync with TacticalBrain.
local Profiles = {}
Profiles.names = {"Listener", "Hunter", "Warden"}
-- Name, label, min, max, step, then values in preset order.
Profiles.fields = {
    {"VisionRange","Sight / studs",0,240,1,0,65,92},
    {"FOV","Field of view",0,360,5,0,110,125},
    {"HearingRange","Hearing / studs",0,150,1,65,46,85},
    {"MemorySeconds","Memory / seconds",0,60,0.25,9,12,20},
    {"SoundAttackSeconds","Sound window / seconds",0,5,0.05,1.25,1,1},
    {"WalkSpeed","Walk speed",0,40,0.5,6,8,9},
    {"ChaseSpeed","Chase speed",0,45,0.5,17,19,22},
    {"AttackRange","Reach / studs",0.5,12,0.25,4,4,5},
    {"Windup","Strike delay / seconds",0,4,0.05,0.4,0.45,0.75},
    {"Damage","Damage per hit",0,100,1,20,30,70},
    {"AttackCooldown","Recovery / seconds",0.2,10,0.1,2,2,3},
    {"SightPrioritySeconds","Sight priority / sec",0,12,0.25,0,1.25,2},
    {"SearchRadius","Search radius / studs",0,80,1,0,14,22},
}
Profiles.pacing = {
    {"BuildSeconds","Build / seconds",3,180,1,25},
    {"PeakSeconds","Peak / seconds",2,90,1,12},
    {"RecoverySeconds","Recovery / seconds",2,180,1,22},
    {"EventInterval","Minimum event gap",2,90,1,10},
    {"QuietSpeed","Quiet speed limit",0,16,0.5,6},
    {"Seed","Repeatable event seed",1,9999,1,42},
}

function Profiles.defaults(name)
    local index = assert(table.find(Profiles.names,name), "Unknown profile")
    local c = {Blind=index==1}
    for _,f in ipairs(Profiles.fields) do c[f[1]]=f[5+index] end
    return c
end

function Profiles.read(instance, isDirector)
    local profile = instance:GetAttribute("W13Profile")
    local c = if isDirector then {} else Profiles.defaults(table.find(Profiles.names,profile) and profile or "Hunter")
    local invalid = {}
    for _,f in ipairs(isDirector and Profiles.pacing or Profiles.fields) do
        local v = instance:GetAttribute("W13"..f[1])
        if type(v) == "number" and v >= f[3] and v <= f[4] then
            c[f[1]]=v
        else
            if isDirector then c[f[1]]=f[6] end
            if v~=nil then table.insert(invalid,f[1]) end
        end
    end
    if not isDirector and not table.find(Profiles.names,profile) then table.insert(invalid,"profile") end
    return c,invalid
end

function Profiles.write(instance, name, c, group)
    local fields = name and Profiles.fields or Profiles.pacing
    if name then
        assert(table.find(Profiles.names,name),"Invalid profile")
        assert(type(group)=="string" and #group<=32 and group:match("^[%w_%-]*$"),
            "Use up to 32 letters, digits, - or _ for the patrol group.")
    end
    for _, f in ipairs(fields) do
        local value=c[f[1]]
        assert(type(value)=="number" and value>=f[3] and value<=f[4], "Invalid "..f[2])
    end
    if name then
        instance:SetAttribute("W13Profile",name)
        instance:SetAttribute("W13Group",group)
    end
    for _,f in ipairs(fields) do instance:SetAttribute("W13"..f[1],c[f[1]]) end
end
return Profiles
