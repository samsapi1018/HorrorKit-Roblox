-- Optional patrol for a friendly dialogue rig. Never drives an enemy or a player.
local Navigator=require(script.Parent.HorrorKit.Navigator)
local Guide={}

function Guide.new(model,root,radius,random)
    local h=model:FindFirstChildOfClass("Humanoid")
    local home=model:GetPivot()
    local nav=Navigator.new(model,root,h,{RepathSeconds=1})
    local speed=h.WalkSpeed
    pcall(function() root:SetNetworkOwner(nil) end)
    local goal,nextPick,stopped=nil,0,false
    h.WalkSpeed=6
    local function pause()
        if not stopped then nav:Stop() end
        goal,stopped=nil,true
    end
    local function step(now,positions)
        if not root.Parent or not h.Parent or h.Health<=0 or root.Anchored then pause() return end
        for _,position in pairs(positions) do
            if (position-root.Position).Magnitude<=14 then
                pause()
                nextPick=now+2
                return
            end
        end
        if goal and (nav:Reached(goal,2) or nav.failures>=2 or now>=nextPick) then
            pause()
            nextPick=now+2
        end
        if not goal and now>=nextPick then
            local angle=random:NextNumber(0,math.pi*2)
            goal=home.Position+Vector3.new(math.cos(angle),0,math.sin(angle))*random:NextNumber(radius*0.35,radius)
            nextPick=now+8
        end
        if goal then stopped=false nav:Move(goal,now) end
    end
    local function reset()
        pause()
        if model.Parent and root.Parent then model:PivotTo(home) end
    end
    local function destroy()
        nav:Destroy()
        if h.Parent and h.WalkSpeed==6 then h.WalkSpeed=speed end
    end
    return {step=step,reset=reset,destroy=destroy}
end
return Guide
