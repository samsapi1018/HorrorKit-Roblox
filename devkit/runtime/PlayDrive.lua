-- Scalar handling model shared by the Studio tuner and the server.
local Drive = {}

local function bound(value, low, high)
    return math.max(low, math.min(value, high))
end

function Drive.axis(n)
    return type(n) == "number" and n >= -1 and n <= 1 and n or 0
end

function Drive.tune(speed, grip, spring)
    return {
        speed = bound(tonumber(speed) or 68, 20, 110),
        grip = bound(tonumber(grip) or 5, 1, 12),
        spring = bound(tonumber(spring) or 90, 45, 145),
    }
end

function Drive.solve(tune, throttle, steer, forward, slip, height, climb, gravity)
    throttle, steer = Drive.axis(throttle), Drive.axis(steer)
    local goal = throttle * (throttle < 0 and 18 or tune.speed)
    local traction = tune.grip * (1 - math.abs(steer) * 0.38)
    local turn = -steer * bound(forward / 12, -1, 1) * 1.75
    local drive = bound((goal - forward) * 2.3, -65, 46)
    local lateral = bound(-slip * traction, -85, 85)
    local damping = math.sqrt(tune.spring) * 1.85
    local lift = bound(gravity + (2.15 - height) * tune.spring - climb * damping, 0, gravity * 2.5)
    return drive, lateral, lift, turn
end

return Drive
