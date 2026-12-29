-- A small rigid-transform and instance-tree double. No rendering, signals or physics.
local V = {}
function V.new(x, y, z)
    return setmetatable({X = x or 0, Y = y or 0, Z = z or 0}, V)
end
V.zero, V.one = V.new(), V.new(1,1,1)
V.xAxis, V.yAxis, V.zAxis = V.new(1), V.new(0,1), V.new(0,0,1)
function V:Dot(b) return self.X*b.X + self.Y*b.Y + self.Z*b.Z end
function V:Cross(b) return V.new(self.Y*b.Z-self.Z*b.Y, self.Z*b.X-self.X*b.Z, self.X*b.Y-self.Y*b.X) end
function V:Lerp(b, t) return self + (b-self)*t end
function V.__add(a,b) return V.new(a.X+b.X,a.Y+b.Y,a.Z+b.Z) end
function V.__sub(a,b) return V.new(a.X-b.X,a.Y-b.Y,a.Z-b.Z) end
function V.__unm(a) return V.new(-a.X,-a.Y,-a.Z) end
function V.__mul(a,b)
    if type(a) == "number" then return b*a end
    if type(b) == "number" then return V.new(a.X*b,a.Y*b,a.Z*b) end
    return V.new(a.X*b.X,a.Y*b.Y,a.Z*b.Z)
end
function V.__div(a,b) return a*(1/b) end
function V.__index(v, key)
    if key == "Magnitude" then return math.sqrt(v:Dot(v)) end
    if key == "Unit" then return v/v.Magnitude end
    return V[key]
end

local C = {}
C.__index = C
function C.fromMatrix(p,x,y,z)
    z = z or x:Cross(y)
    return setmetatable({Position=p, XVector=x, YVector=y, ZVector=z, RightVector=x, UpVector=y, LookVector=-z}, C)
end
function C.new(x,y,z)
    local p = if getmetatable(x)==V then x else V.new(x,y,z)
    return C.fromMatrix(p,V.xAxis,V.yAxis,V.zAxis)
end
C.identity = C.new()
function C:VectorToWorldSpace(v) return self.XVector*v.X + self.YVector*v.Y + self.ZVector*v.Z end
function C:VectorToObjectSpace(v) return V.new(v:Dot(self.XVector),v:Dot(self.YVector),v:Dot(self.ZVector)) end
function C:PointToObjectSpace(p) return self:VectorToObjectSpace(p-self.Position) end
function C:PointToWorldSpace(p) return self:VectorToWorldSpace(p)+self.Position end
function C:ToObjectSpace(b)
    return C.fromMatrix(self:PointToObjectSpace(b.Position), self:VectorToObjectSpace(b.XVector),
        self:VectorToObjectSpace(b.YVector), self:VectorToObjectSpace(b.ZVector))
end
function C:ToWorldSpace(b) return self*b end
function C:Inverse() return self:ToObjectSpace(C.identity) end
function C.__mul(a,b)
    if getmetatable(b) == V then return a:PointToWorldSpace(b) end
    return C.fromMatrix(a*b.Position, a:VectorToWorldSpace(b.XVector), a:VectorToWorldSpace(b.YVector), a:VectorToWorldSpace(b.ZVector))
end
function C.__add(a,b) return C.fromMatrix(a.Position+b,a.XVector,a.YVector,a.ZVector) end
function C.__sub(a,b) return a+(-b) end
function C.lookAt(p,target,up)
    local z = (p-target).Unit
    local x = (up or V.yAxis):Cross(z).Unit
    return C.fromMatrix(p,x,z:Cross(x),z)
end
function C.Angles(x,y,z)
    local c,s = math.cos,math.sin
    return C.fromMatrix(V.zero,V.xAxis,V.new(0,c(x),s(x)),V.new(0,-s(x),c(x)))
        * C.fromMatrix(V.zero,V.new(c(y),0,-s(y)),V.yAxis,V.new(s(y),0,c(y)))
        * C.fromMatrix(V.zero,V.new(c(z),s(z),0),V.new(-s(z),c(z),0),V.zAxis)
end

local I = {}
local base = {Part=true, WedgePart=true, CornerWedgePart=true, MeshPart=true, VehicleSeat=true, SpawnLocation=true}
function I.new(name,parent)
    local obj = setmetatable({ClassName=name, Name=name, _attrs={}, _children={}, _tags={}, Archivable=true}, I)
    if base[name] then obj.CFrame, obj.Size = C.new(), V.one end
    obj.Parent = parent
    return obj
end
function I.__index(o,k)
    if k == "Parent" then return rawget(o,"_parent") end
    if k == "Position" and base[o.ClassName] then return o.CFrame.Position end
    return I[k] or I.FindFirstChild(o,k)
end
function I.__newindex(o,k,v)
    if k == "Position" and base[o.ClassName] then o.CFrame = o.CFrame - o.Position + v return end
    if k ~= "Parent" then rawset(o,k,v) return end
    local prev = o.Parent
    if prev then table.remove(prev._children, table.find(prev._children,o)) end
    if v then table.insert(v._children,o) end
    rawset(o,"_parent",v)
end
function I:IsA(typeName)
    if typeName=="Light" then
        return self.ClassName=="PointLight" or self.ClassName=="SurfaceLight" or self.ClassName=="SpotLight"
    end
    return typeName == "Instance" or self.ClassName == typeName or typeName == "BasePart" and base[self.ClassName] == true
end
function I:FindFirstChildOfClass(name)
    for _, child in ipairs(self._children) do if child.ClassName==name then return child end end
end
function I:GetChildren() return table.clone(self._children) end
function I:GetDescendants()
    local out = {}
    local function visit(item)
        for _, child in ipairs(item._children) do table.insert(out, child) visit(child) end
    end
    visit(self)
    return out
end
function I:FindFirstChild(name, recursive)
    for _, c in ipairs(self._children) do if c.Name == name then return c end end
    if recursive then
        for _, c in ipairs(self._children) do
            local hit = c:FindFirstChild(name,true)
            if hit then return hit end
        end
    end
    return nil
end
function I:IsDescendantOf(ancestor)
    local o = self.Parent
    while o do if o == ancestor then return true end o = o.Parent end
    return false
end
function I:GetPivot() return self.CFrame or self.PrimaryPart.CFrame end
function I:GetAttribute(k) return self._attrs[k] end
function I:SetAttribute(k,v) self._attrs[k]=v end
function I:GetAttributes() return table.clone(self._attrs) end
function I:GetTags() return table.clone(self._tags) end
function I:HasTag(tag) return table.find(self._tags,tag) ~= nil end
function I:AddTag(tag) if not self:HasTag(tag) then table.insert(self._tags,tag) end end
function I:RemoveTag(tag) if self:HasTag(tag) then table.remove(self._tags,table.find(self._tags,tag)) end end
function I:Destroy() self.Parent=nil end

return {install=function()
    CFrame, Vector3, Instance = C,V,I
    Enum = setmetatable({}, {__index=function(t, category)
        t[category]=setmetatable({}, {__index=function(_,name) return category.."."..name end})
        return t[category]
    end})
    Color3 = {
        fromHex = function(s) assert(s:match("^%x%x%x%x%x%x$")) return s end,
        fromRGB = function(r,g,b) return {R=r/255,G=g/255,B=b/255} end,
        new = function(r,g,b) return {R=r,G=g,B=b} end,
    }
end}
