-- Reversible level cues. Each target has exactly one baseline and one deadline.
local Stage={}
Stage.__index=Stage

function Stage.new(bus)
    return setmetatable({bus=bus,active={}},Stage)
end

local function restore(self,obj,save)
    self.active[obj]=nil
    if not obj.Parent then return end
    if obj:IsA("Light") then
        obj.Enabled=save.enabled
    elseif obj:IsA("Sound") then
        obj:Stop()
    else
        obj.Transparency=save.alpha
        obj.CanCollide=save.solid
        obj.CanQuery=save.query
        obj.CanTouch=save.touch
    end
end

function Stage:apply(obj,mode,now,hold)
    if mode=="Decoy" then
        self.bus:Emit(obj.Position,65,obj)
        return
    end
    local save=self.active[obj]
    if not save then
        save={}
        if obj:IsA("Light") then
            save.enabled=obj.Enabled
        elseif obj:IsA("Sound") then
            if obj.IsPlaying then return end
        else
            save.alpha,save.solid,save.query,save.touch=obj.Transparency,obj.CanCollide,obj.CanQuery,obj.CanTouch
        end
        self.active[obj]=save
    end
    save.untilTime=hold==0 and math.huge or now+hold
    if mode=="Play sound" then
        obj:Play()
    elseif obj:IsA("Light") then
        obj.Enabled=mode=="Illuminate"
    elseif mode=="Reveal" then
        obj.Transparency=0
    elseif mode=="Seal" then
        obj.CanQuery=true
        obj.CanCollide=true
        obj.Transparency=0
    else
        obj.CanCollide=false
        obj.CanQuery=false
        obj.CanTouch=false
        obj.Transparency=1
        if mode=="Shatter" then
            return {frame=obj.CFrame,size=obj.Size,color=obj.Color}
        end
    end
end
function Stage:release(obj)
    if self.active[obj] then restore(self,obj,self.active[obj]) end
end
function Stage:tick(now)
    for obj,save in pairs(self.active) do
        if now>=save.untilTime or not obj:IsDescendantOf(workspace) then restore(self,obj,save) end
    end
end
function Stage:reset()
    for obj,save in pairs(self.active) do restore(self,obj,save) end
end
return Stage
