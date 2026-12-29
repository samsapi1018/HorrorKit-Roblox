-- Optional example input scheme, disabled unless the author opts in.
local Field={}
function Field.start()
    if workspace:GetAttribute("W13FieldControls")~=true then return end
    local input=game:GetService("UserInputService")
    local player=game:GetService("Players").LocalPlayer
    local light=require(script.Parent.Flashlight).new({Capacity=120,Range=53,Angle=52})
    local h,original
    local function release()
        if h and h.Parent and h.WalkSpeed==5 then h.WalkSpeed=original end
        h=nil
    end
    local begin=input.InputBegan:Connect(function(key,consumed)
        if consumed or input:GetFocusedTextBox() then return end
        local rig=player.Character
        if not rig then return end
        if key.KeyCode==Enum.KeyCode.F then
            light:Toggle()
        elseif key.KeyCode==Enum.KeyCode.LeftControl and not h then
            local body=rig:FindFirstChildOfClass("Humanoid")
            if body and body.WalkSpeed>5 then
                h,original=body,body.WalkSpeed
                body.WalkSpeed=5
            end
        end
    end)
    local finish=input.InputEnded:Connect(function(key)
        if key.KeyCode==Enum.KeyCode.LeftControl then release() end
    end)
    local lost=input.WindowFocusReleased:Connect(release)
    local reset=player.CharacterRemoving:Connect(function()
        release()
        light:SetEnabled(false)
    end)
    local charge=player:GetAttributeChangedSignal("W13BatterySerial"):Connect(function()
        light:Recharge(30)
    end)
    return function()
        begin:Disconnect()
        finish:Disconnect()
        lost:Disconnect()
        reset:Disconnect()
        charge:Disconnect()
        release()
        light:Destroy()
    end
end
return Field
