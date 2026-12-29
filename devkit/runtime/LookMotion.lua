--!nonstrict
local Math = require(script.Parent.LookMath)
local Motion = {}

Motion.states = {"Idle", "Patrol", "Investigate", "Search", "Chase", "Attack", "Stunned"}

function Motion.host(rig)
    return rig:FindFirstChildOfClass("Humanoid") or rig:FindFirstChildOfClass("AnimationController")
end

-- One animation track per clip per rig. Restart attacks and crossfade movement.
function Motion.bind(rig, priorities)
    priorities = priorities or Enum.AnimationPriority
    local host = assert(Motion.host(rig), "Rig needs a Humanoid or AnimationController")
    local animator = assert(host:FindFirstChildOfClass("Animator"), "Rig needs an Animator")
    local clips = assert(rig:FindFirstChild("W13Animations"), "Add a clip first")
    local loaded, current, currentFade = {}, nil, 0.1
    local closed = false
    local function set(state)
        if closed then return end
        local clip = clips:FindFirstChild(state) or clips:FindFirstChild("Idle")
        if current and current == clip and loaded[current].IsPlaying then return end
        if current then loaded[current]:Stop(currentFade) end
        current = nil
        if not clip or not clip:IsA("Animation") then return end
        if not loaded[clip] then loaded[clip] = animator:LoadAnimation(clip) end
        local track = loaded[clip]
        currentFade = Math.limit(clip:GetAttribute("Fade"), 0, 1, 0.1)
        track.Looped = clip:GetAttribute("Loop") == true
        track.Priority = if clip.Name == "Attack" or clip.Name == "Stunned" then priorities.Action
            elseif clip.Name == "Idle" then priorities.Idle else priorities.Movement
        track:Play(currentFade, 1, Math.limit(clip:GetAttribute("Speed"), 0.1, 3, 1))
        current = clip
    end
    local function stop()
        closed = true
        for _, track in pairs(loaded) do
            track:Stop(0)
            track:Destroy()
        end
        loaded, current = {}, nil
    end
    return set, stop
end

return Motion
