-- The editor, runtime and preflight share one schema. Only designer-authored
-- attributes are used. No client chooses a position, recipient or asset.
local Machine = {}
Machine.triggers = {"Enter","Prompt","Dialogue","Fuse","Door","Search","Circuit","Checkpoint","Exit","Crash","Manual"}
Machine.styles = {"Lunge","Watcher","Blackout","None"}
Machine.audiences = {"Player","Nearby","Party"}
Machine.outputs = {"Blackout","Illuminate","Shatter","Open","Seal","Reveal","Decoy","Play sound"}
Machine.choices = {Trigger=Machine.triggers, Style=Machine.styles, Audience=Machine.audiences}
-- Key, display label, minimum, maximum, step, default
Machine.fields = {
    {"Chance","Chance / %",0,100,1,100},
    {"Delay","Lead-in / sec",0,15,0.1,0.2},
    {"Length","Scare / sec",0.3,4,0.05,0.95},
    {"Intensity","Intensity / %",0,100,1,75},
    {"Cooldown","Rearm / sec",1,180,1,12},
    {"Limit","Uses / 0 unlimited",0,100,1,1},
    {"Radius","Nearby / studs",2,150,1,32},
    {"Hold","Level hold / 0 latch",0,120,0.5,4},
    {"Wander","Guide roam / studs",0,45,1,0},
}
Machine.text = {
    {"Channel","Level channel","",32},
    {"Line","Conversation","Did you hear that behind the door?",130},
    {"Risk","Risky choice","Open the hatch",36},
    {"Safe","Safe choice","Leave it alone",36},
    {"Reply","Safe response","Keep your voice down.",100},
    {"Sound","Sound ID","",18},
    {"Image","Optional image ID","",18},
}
local function channel(s)
    return type(s)=="string" and #s<=32 and s:match("^[%w_%-]+$")~=nil
end
function Machine.defaults()
    local c={Enabled=true}
    for k,v in pairs(Machine.choices) do c[k]=v[1] end
    for _,f in ipairs(Machine.fields) do c[f[1]]=f[6] end
    for _,f in ipairs(Machine.text) do c[f[1]]=f[3] end
    return c
end

function Machine.validate(c)
    if type(c.Enabled)~="boolean" then return "Invalid enabled flag" end
    for key,values in pairs(Machine.choices) do
        if not table.find(values,c[key]) then return "Invalid "..key end
    end
    for _,f in ipairs(Machine.fields) do
        local x=c[f[1]]
        if type(x)~="number" or not (x>=f[3] and x<=f[4]) or (f[1]=="Limit" and x%1~=0) then
            return "Invalid "..f[2]
        end
    end
    for _,f in ipairs(Machine.text) do
        local s=c[f[1]]
        if type(s)~="string" or #s>f[4] or s:find("%c") then return "Check "..f[2].." (max "..f[4].." bytes)" end
    end
    if c.Channel~="" and not channel(c.Channel) then return "Channel needs letters, digits, - or _" end
    for _,key in ipairs({"Image","Sound"}) do
        if c[key]~="" and not c[key]:match("^[1-9]%d*$") then return key.." needs a numeric asset ID or a blank field" end
    end
    if c.Trigger=="Dialogue" and (not c.Line:find("%S") or not c.Risk:find("%S") or not c.Safe:find("%S")) then
        return "Enter a line and both choices"
    end
end

function Machine.read(obj)
    local c=Machine.defaults()
    for key in pairs(c) do
        local v=obj:GetAttribute("W13M"..key)
        if v~=nil then c[key]=v end
    end
    return c,Machine.validate(c)
end

function Machine.checkHost(host,c)
    if host:IsA("Model") then
        if c.Trigger~="Dialogue" then return "NPCs need the Dialogue trigger" end
        local root=host:FindFirstChild("HumanoidRootPart")
        if not root or not root:IsA("BasePart") or not host:FindFirstChildOfClass("Humanoid") then
            return "Select a character with a Humanoid and HumanoidRootPart"
        end
        if host:HasTag("W13Enemy") or host:HasTag("HKEnemy") or host:HasTag("HK_Enemy") then
            return "Choose a separate NPC without an enemy controller"
        end
        if c.Wander>0 and root.Anchored then return "Unanchor a roaming NPC or set roam to 0" end
    elseif not host:IsA("BasePart") or not host.Anchored or host:IsA("Terrain") then
        return "Choose an anchored part"
    elseif c.Trigger~="Enter" and c.Trigger~="Prompt" and c.Trigger~="Dialogue" and c.Trigger~="Manual" then
        if not host:HasTag("W13Action") or host:GetAttribute("W13Kind")~=c.Trigger then
            return "Bind this trigger directly to the matching Gameplay action"
        end
    elseif host:HasTag("W13Action") and (c.Trigger=="Prompt" or c.Trigger=="Dialogue") then
        return "Choose a part without another interaction prompt"
    end
    if host:HasTag("W13Output") then return "Use a separate level output" end
end

function Machine.bind(host,c)
    local err=Machine.validate(c) or Machine.checkHost(host,c)
    assert(not err,err)
    for key in pairs(Machine.defaults()) do host:SetAttribute("W13M"..key,c[key]) end
    host:AddTag("W13Machine")
end

function Machine.unbind(obj)
    obj:RemoveTag("W13Machine")
    for key in pairs(Machine.defaults()) do obj:SetAttribute("W13M"..key,nil) end
end

function Machine.checkOutput(o,group,mode)
    if not channel(group) then return "Enter a channel of up to 32 letters, digits, - or _" end
    if not table.find(Machine.outputs,mode) then return "Unknown level effect" end
    if o:HasTag("W13Machine") or o:HasTag("W13Action") then return "Keep objectives and machines separate from outputs" end
    if mode=="Blackout" or mode=="Illuminate" then
        if not o:IsA("Light") then return "Select lights or a model with lights" end
    elseif mode=="Play sound" then
        if not o:IsA("Sound") or o.Looped then return "Select a non-looping Sound" end
    elseif not o:IsA("BasePart") or o:IsA("Terrain") or not o.Anchored then
        return "Use anchored scenery for "..mode
    end
end

function Machine.link(o,group,mode)
    local err=Machine.checkOutput(o,group,mode)
    assert(not err,err)
    o:SetAttribute("W13Channel",group)
    o:SetAttribute("W13OutputMode",mode)
    o:AddTag("W13Output")
end

function Machine.inside(part,point)
    local localPoint=part.CFrame:PointToObjectSpace(point)
    local size=part.Size*0.5
    return math.abs(localPoint.X)<=size.X and math.abs(localPoint.Y)<=size.Y and math.abs(localPoint.Z)<=size.Z
end

-- A failed chance roll still consumes a cooldown. Walking in place cannot reroll.
function Machine.roll(c,gate,now,random)
    if not c.Enabled or now<(gate.ready or 0) or (c.Limit>0 and (gate.count or 0)>=c.Limit) then return false end
    gate.ready=now+c.Cooldown
    if c.Chance==0 or (c.Chance<100 and random:NextNumber(0,100)>=c.Chance) then return false end
    gate.ready=now+math.max(c.Cooldown,c.Delay+c.Length)
    gate.count=(gate.count or 0)+1
    return true
end

return Machine
