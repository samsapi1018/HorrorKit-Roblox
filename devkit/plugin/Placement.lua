-- One studio tool owns the mouse at a time. A locked story is a mathematical
-- plane, so upper floors and ceilings never steal a click meant for the ground.
local Placement={}

function Placement.hit(ray,y,exclude)
    local d=ray.Direction
    if y~=nil then
        assert(math.abs(d.Y)>0.0001,"Aim toward the locked floor.")
        local t=(y-ray.Origin.Y)/d.Y
        assert(t>0 and t<=4096,"Aim toward the locked floor, within 4096 studs.")
        return ray.Origin+d*t
    end
    local params=RaycastParams.new()
    params.FilterType=Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances=exclude or {}
    params.RespectCanCollide=true
    local hit=workspace:Raycast(ray.Origin,d*4096,params)
    assert(hit and hit.Normal.Y>0.5,"Click a walkable surface, or lock the height in Level.")
    return hit.Position
end

function Placement.attach(ctx)
    local plugin=ctx.plugin
    local active,changed
    local tool={}
    function tool:description()
        if self.y==nil then return "Surface mode" end
        return ("%s  /  Y %.2f"):format(self.name,self.y)
    end
    function tool:lock(y,label)
        self:stop()
        assert(y==nil or math.abs(y)<=50000,"Use a height within 50,000 studs.")
        self.y,self.name=y,label
        if changed then changed(self:description()) end
        ctx:status(self:description())
    end
    function tool:display(set) changed=set set(self:description()) end
    function tool:stop(deactivated)
        if active then
            active:Disconnect()
            active=nil
            if not deactivated then plugin:Deactivate() end
        end
    end
    function tool:start(label,place,multiple,exclude)
        ctx:assertEdit()
        self:stop()
        plugin:Activate(true)
        local mouse=plugin:GetMouse()
        active=mouse.Button1Down:Connect(ctx:guard(function()
            ctx:assertEdit()
            local position=Placement.hit(mouse.UnitRay,self.y,exclude)
            local message=place(position)
            if not multiple then self:stop() end
            ctx:status(message or "Placed.")
        end))
        ctx:status(label.."  /  Click in scene  /  "..self:description())
    end
    function tool:finish() self:stop() ctx:status("Placement finished.") end
    local link=plugin.Deactivation:Connect(function() tool:stop(true) end)
    ctx:cleanup(function() link:Disconnect() end)
    ctx:onHide(function() tool:stop() end)
    ctx.place=tool
end
return Placement
