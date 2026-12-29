--!nonstrict
local Math = require(script.Parent.LookMath)
local Camera = {}

-- Call the returned function to abandon a take or release a frozen scrub.
-- Own only one camera at a time. Restore on finish, cancellation or replacement.
function Camera.play(track, speed, scrub, done, host)
    host = host or {
        world = workspace,
        heartbeat = game:GetService("RunService").Heartbeat,
        scriptable = Enum.CameraType.Scriptable,
        focusOffset = CFrame.new(0, 0, -24),
    }
    local keys, duration = Math.shots(track)
    assert(keys, duration)
    local camera = assert(host.world.CurrentCamera, "No active camera")
    local wasType, wasView = camera.CameraType, camera.CFrame
    local wasFocus, wasFov = camera.Focus, camera.FieldOfView
    local conn, stopped
    local function stop()
        if stopped then return end
        stopped = true
        if conn then conn:Disconnect() end
        if camera.Parent then
            camera.CFrame, camera.Focus, camera.FieldOfView = wasView, wasFocus, wasFov
            camera.CameraType = wasType
        end
        if done then done() end
    end
    local function render(t)
        local from, to, a = Math.phase(keys, t)
        local left, right = keys[from], keys[to]
        local view = left.value:Lerp(right.value, a)
        camera.CFrame, camera.Focus = view, view * host.focusOffset
        camera.FieldOfView = left.fov + a * (right.fov - left.fov)
    end
    local elapsed = scrub and duration * Math.limit(scrub, 0, 1, 0) or 0
    speed = Math.limit(speed, 0.1, 3, 1)
    local function step(dt)
        if stopped then return end
        if camera ~= host.world.CurrentCamera or not track.Parent then stop() return end
        if not scrub then elapsed = elapsed + dt * speed end
        if not scrub and elapsed >= duration then stop() return end
        render(elapsed)
    end
    local function tick(dt)
        local ok, err = pcall(step, dt)
        if not ok then stop() error(err, 0) end
    end
    -- Heartbeat works in Studio edit mode as well as in the client.
    assert(track.Parent, "Track was removed")
    camera.CameraType = host.scriptable
    tick(0)
    local ok, link = pcall(function() return host.heartbeat:Connect(tick) end)
    if not ok then stop() error(link, 0) end
    conn = link
    return stop
end

return Camera
