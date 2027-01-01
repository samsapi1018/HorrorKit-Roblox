-- A private viewport keeps the encounter out of the gameplay camera stack.
-- The miniature and its camera are also used for dock previews in edit mode.
local Effect={}
local rgb,cf,angles,v=Color3.fromRGB,CFrame.new,CFrame.Angles,Vector3.new

local function mask(view,watcher)
    local chalk,ash,soot=rgb(195,179,146),rgb(95,84,75),rgb(12,13,16)
    local bone,scar=rgb(225,213,182),rgb(87,25,20)
    local face=Instance.new("Model",view)
    local function piece(color,x,y,z,w,h,d,roll,box)
        local p=Instance.new("Part")
        p.Anchored=true
        p.CanCollide=false
        if not box then p.Shape=Enum.PartType.Ball end
        p.Material=Enum.Material.SmoothPlastic
        p.Size=v(w,h,d)
        p.CFrame=cf(x,y,z)*angles(0,0,roll or 0)
        p.Color=color
        p.Parent=face
        return p
    end
    face.PrimaryPart=piece(soot,0,0,-0.35,3.75,5,2.5)
    piece(soot,0,-4,-1,7.5,5,3.5)
    piece(ash,0,0.7,0.3,3.05,3.45,1.7)
    piece(chalk,0,1.18,0.62,2.9,2.6,1.46)
    piece(soot,0,-1.28,0.65,1.62,2.15,0.83)
    piece(soot,0,-0.26,1.38,0.34,0.6,0.35)
    local jaw={}
    local function hinge(p) table.insert(jaw,{part=p,origin=p.CFrame}) end
    hinge(piece(ash,0,-1.96,0.92,1.36,0.56,0.72))
    for _,s in ipairs({-1,1}) do
        piece(chalk,s*1.08,-0.09,0.89,0.63,1.8,0.62,-s*0.4)
        piece(bone,s*0.76,0.93,1.16,1.42,0.42,0.51,s*0.23)
        piece(soot,s*0.67,0.46,1.25,1.14,0.96,0.46,s*0.18)
        local light=piece(watcher and rgb(255,169,49) or rgb(255,72,50),
            s*0.62,0.44,1.495,0.135,watcher and 0.5 or 0.17,0.09)
        light.Material=Enum.Material.Neon
        piece(ash,s*0.78,-0.25,1.12,0.14,1.27,0.12,-0.15*s,true)
        piece(scar,s*0.58,-0.31,1.18,0.055,1.03,0.075,s*0.08,true)
        piece(chalk,s*0.22,0.12,1.29,0.25,1.07,0.4,s*0.21)
        hinge(piece(ash,s*0.8,-1.46,0.83,0.38,1.57,0.45,-s*0.35))
        for i=1,4 do
            local x=s*(i-0.5)*0.19
            local len=0.34+0.12*((i+1)%3)
            piece(bone,x,-0.75+0.055*i,1.09,0.13,len,0.19,-s*0.14)
            hinge(piece(bone,x*0.87,-1.76+0.05*i,1.17,0.125,len*0.81,0.15,s*0.13))
        end
        for i=1,4 do
            local x=s*(1.7+i*0.26)
            piece(ash,x,-1.38+i*0.18,0.6,0.21,2.85,0.29,s*0.24)
            piece(chalk,x-s*0.48,0.22+i*0.17,0.67,0.18,0.69,0.23,s*0.83)
        end
    end
    return function(open)
        for _,entry in ipairs(jaw) do
            entry.part.CFrame=cf(0,-open*0.56,-open*0.14)*entry.origin*angles(-open*0.28,0,0)
        end
    end
end

-- Smooth, single attack and fade. Deliberately no repeating white flashes.
function Effect.sample(t)
    local attack=math.clamp(t/0.29,0,1)
    local release=math.clamp((1-t)/0.28,0,1)
    return 1-(1-attack)^3,math.min(1,t*12,release)
end

function Effect.play(parent,data,soft)
    local style=data.style
    if style=="None" or data.intensity==0 then return function()end end
    local layer=Instance.new("Frame")
    layer.Name="Machine effect"
    layer.Size=UDim2.fromScale(1,1)
    layer.BorderSizePixel=0
    layer.BackgroundColor3=rgb(5,7,10)
    layer.BackgroundTransparency=1
    layer.ClipsDescendants=true
    layer.Parent=parent
    local watcher=style=="Watcher"
    local picture,view,camera,hinge
    if not soft and style~="Blackout" then
        if data.image and data.image~="" then
            picture=Instance.new("ImageLabel")
            picture.Image="rbxassetid://"..data.image
            picture.ScaleType=Enum.ScaleType.Fit
        else
            view=Instance.new("ViewportFrame")
            view.Ambient=watcher and rgb(39,54,64) or rgb(77,54,50)
            view.LightColor=watcher and rgb(166,209,231) or rgb(255,219,176)
            view.LightDirection=v(1,-0.5,-0.65)
            camera=Instance.new("Camera",view)
            camera.FieldOfView=53
            view.CurrentCamera=camera
            hinge=mask(view,watcher)
            picture=view
        end
        picture.AnchorPoint=Vector2.new(0.5,0.5)
        picture.BackgroundTransparency=1
        picture.ImageTransparency=1
        picture.Parent=layer
    end
    local sound
    if not soft and not data.preview then
        sound=Instance.new("Sound")
        local custom=data.sound and data.sound~=""
        sound.SoundId=custom and "rbxassetid://"..data.sound or "rbxasset://sounds/impact_water.mp3"
        sound.PlaybackSpeed=custom and 1 or (watcher and 0.48 or 0.69)
        sound.Volume=0.4*data.intensity
        sound.Parent=layer
        sound:Play()
    end
    local elapsed,link=0,nil
    local function clear()
        if link then link:Disconnect() link=nil end
        layer:Destroy()
    end
    local function render(dt)
        elapsed+=dt
        if elapsed>=data.length or not layer.Parent then clear() return end
        local t=elapsed/data.length
        local attack,opacity=Effect.sample(t)
        local a=data.intensity
        layer.BackgroundTransparency=1-opacity*(soft and 0.22 or 0.95)*a
        if sound then sound.Volume=0.4*a*math.min(1,(1-t)*5) end
        if picture then
            local jolt=a*math.sin(t*33)*math.exp(-7*t)
            local x=watcher and (0.94-0.39*attack+0.22*t) or 0.5+0.026*jolt
            local scale=view and 1 or (0.6+attack*0.55)
            picture.Position=UDim2.fromScale(x,0.5+0.025*jolt)
            picture.Size=UDim2.fromScale(scale,scale)
            picture.ImageTransparency=1-opacity*a
            if view then
                local depth=watcher and (10-4*attack+1.4*t) or (13-8.8*attack+0.65*t)
                camera.CFrame=cf(jolt*0.18,0.4-0.7*attack,depth)*angles(0,0,
                    watcher and (0.41-0.35*t) or (-0.17+0.24*attack+jolt*0.12))
                hinge(watcher and 0.1 or attack)
            end
        end
    end
    render(0)
    link=game:GetService("RunService").Heartbeat:Connect(render)
    return clear
end

-- Visual fragments are local, non-queryable and non-colliding. Approximate
-- ballistic trajectories analytically without allocating physics assemblies.
function Effect.shatter(bits)
    local debris=Instance.new("Folder")
    debris.Name="W13Fragments"
    debris.Parent=workspace.CurrentCamera
    local pieces={}
    for index,source in ipairs(bits) do
        if index>6 then break end
        local size=source.size
        for i=1,8 do
            local dx,dy,dz=(i%2)-0.5,(math.floor(i/2)%2)-0.5,(math.floor(i/4)%2)-0.5
            local obj=Instance.new("Part")
            obj.Anchored=true
            obj.CanCollide=false
            obj.CanQuery=false
            obj.CanTouch=false
            obj.CastShadow=false
            obj.Size=size*0.43
            obj.Color=source.color
            obj.CFrame=source.frame*cf(dx*size.X*0.5,dy*size.Y*0.5,dz*size.Z*0.5)
            obj.Parent=debris
            table.insert(pieces,{obj,obj.CFrame,v(dx*12,6+dy*10,dz*14)})
        end
    end
    local t,link=0,nil
    local function clear()
        if link then link:Disconnect() link=nil end
        debris:Destroy()
    end
    link=game:GetService("RunService").Heartbeat:Connect(function(dt)
        t+=dt
        if t>=0.85 or not debris.Parent then clear() return end
        for i,p in ipairs(pieces) do
            p[1].CFrame=p[2]*angles(t*i,t*3,t*5)+p[3]*t-v(0,workspace.Gravity*t*t*0.5,0)
            p[1].Transparency=math.clamp((t-0.3)/0.55,0,1)
        end
    end)
    return clear
end
return Effect
