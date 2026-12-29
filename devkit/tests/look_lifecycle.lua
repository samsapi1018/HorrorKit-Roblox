-- Drive the shipped camera and animation controllers with stand-in engine objects.
return function(import)
    local Camera = import("runtime/LookCamera")
    local Motion = import("runtime/LookMotion")
    local function makePose(x)
        return {x=x, Lerp=function(a, b, t) return a.x + (b.x - a.x)*t end}
    end
    local function key(name, x, field)
        return {
            Name=name, Value=makePose(x), IsA=function(_, k) return k=="CFrameValue" end,
            GetAttribute=function(_, k)
                return ({W13Key=true, Seconds=2, FOV=field, Ease="Linear"})[k]
            end
        }
    end
    local camera = {CameraType="Custom", FieldOfView=75, Focus=-50, CFrame=15, Parent=true}
    local function restored()
        assert(camera.CameraType=="Custom" and camera.FieldOfView==75)
        assert(camera.Focus==-50 and camera.CFrame==15)
    end
    local take = {key("001", 10, 60), key("002", 20, 80)}
    local track = {Parent=true, GetChildren=function() return take end}
    local done, ticks = 0, nil
    local host = {
        world={CurrentCamera=camera}, scriptable="Locked", focusOffset=2,
        heartbeat={Connect=function(_, fn)
            assert(ticks == nil, "Previous take left a connection")
            ticks = fn
            return {Disconnect=function() ticks = nil end}
        end}
    }
    local function finish() done += 1 end
    local stop = Camera.play(track, 2, nil, finish, host)
    assert(camera.CameraType=="Locked" and camera.CFrame==10 and camera.FieldOfView==60)
    ticks(0.5)
    assert(camera.CFrame==15 and camera.Focus==30 and camera.FieldOfView==70)
    ticks(0.5)
    assert(camera.CFrame==20 and camera.FieldOfView==80)
    ticks(1)
    restored()
    stop()
    assert(done == 1 and not ticks)

    stop = Camera.play(track, 1, 0.25, finish, host)
    ticks(60)
    assert(camera.CFrame==15 and camera.CameraType=="Locked")
    stop()
    stop()
    assert(done == 2 and not ticks)
    restored()

    Camera.play(track, 1, nil, finish, host)
    host.world.CurrentCamera = {CameraType="Replacement"}
    ticks(0.1)
    assert(done == 3 and host.world.CurrentCamera.CameraType=="Replacement")
    restored()
    host.world.CurrentCamera = camera
    Camera.play(track, 1, nil, finish, host)
    track.Parent = nil
    ticks(0.1)
    assert(done == 4 and not ticks)
    restored()

    track.Parent = true
    take[1].Value = {}
    assert(not pcall(Camera.play, track, 1, nil, finish, host))
    assert(done == 5 and not ticks)
    restored()

    local function clip(name, loop, speed)
        return {
            Name=name, IsA=function(_, c) return c=="Animation" end,
            GetAttribute=function(_, keyName)
                return ({Speed=speed, Fade=0.15, Loop=loop})[keyName]
            end
        }
    end
    local clips = {Idle=clip("Idle",true,1), Chase=clip("Chase",true,1.4), Attack=clip("Attack",false,5)}
    function clips:FindFirstChild(name) return self[name] end
    local loaded, plays, destroyed = {}, 0, 0
    local animator = {}
    function animator:LoadAnimation(source)
        assert(not loaded[source.Name], "Clip loaded twice")
        local playback = {}
        function playback:Play(fade, weight, speed)
            assert(weight==1 and fade==0.15)
            self.IsPlaying, self.speed = true, speed
            plays += 1
        end
        function playback:Stop(fade)
            self.IsPlaying, self.fade = false, fade
        end
        function playback:Destroy()
            assert(not self.IsPlaying)
            destroyed += 1
        end
        loaded[source.Name] = playback
        return playback
    end
    local controller = {FindFirstChildOfClass=function(_, name) if name=="Animator" then return animator end end}
    local rig = {
        FindFirstChildOfClass=function(_, k) if k=="AnimationController" then return controller end end,
        FindFirstChild=function(_, label) if label=="W13Animations" then return clips end end,
    }
    local set, cancel = Motion.bind(rig, {Action=3, Movement=2, Idle=1})
    set("Stunned")
    assert(loaded.Idle.Priority==1 and loaded.Idle.Looped)
    set("Idle")
    assert(plays == 1)
    set("Chase")
    assert(not loaded.Idle.IsPlaying and loaded.Idle.fade == 0.15)
    assert(loaded.Chase.speed==1.4 and loaded.Chase.Priority==2)
    set("Attack")
    assert(not loaded.Attack.Looped and loaded.Attack.speed==3 and loaded.Attack.Priority==3)
    loaded.Attack.IsPlaying = false
    set("Attack")
    set("Idle")
    assert(loaded.Idle.IsPlaying and plays == 5)
    cancel()
    cancel()
    set("Chase") -- A delayed state signal must not recreate stopped tracks.
    assert(destroyed == 3 and plays == 5)
end
