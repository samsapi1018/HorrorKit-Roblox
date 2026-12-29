-- Exercise the actual run and vehicle calculations without rendering.
return function(import)
    local State, Drive = import("runtime/PlayState"), import("runtime/PlayDrive")
    local camp = { kind="Checkpoint", id="Camp", start=true }
    local ward = { kind="Checkpoint", id="Outpost" }
    local crash = { kind="Crash", id="Outpost" }
    local skip = { kind="Exit", circuit="", id="Outpost" }
    local fuse = { kind="Fuse", circuit="A" }
    local locker = { kind="Search", loot="Fuse", circuit="A" }
    local clue = { kind="Search", loot="Clue" }
    local gate = { kind="Door", circuit="A" }
    local breaker = { kind="Circuit", circuit="A", required=2 }
    local exit = { kind="Exit", circuit="A", id="" }
    local entries = { camp, ward, crash, skip, fuse, locker, clue, gate, breaker, exit }
    local s = State.new(entries)
    assert(s.chapter == "Camp" and s.lives == 5 and s:objectives() == "A  0/2")
    assert(not s:apply(gate) and not s:apply(breaker) and not s:apply(exit))
    assert(s:apply(crash) and s.chapter == "Outpost" and s.lives == 5)
    assert(s:apply(fuse) and not s:apply(fuse) and not s:apply(breaker))
    assert(s:apply(ward))
    assert(s:apply(locker) and s:apply(breaker))
    assert(s.fuses.A == 0 and s.powered.A and s:apply(gate))
    assert(s:apply(clue) and s.supplies.Clue == 1)
    -- Two callbacks before respawn must consume only one shared life.
    assert(s:fail() and not s:fail() and s.phase == "Retry" and s.lives == 4)
    assert(not s:apply(exit) and not s:save("Camp"))
    assert(s:resume() and not s:resume())
    assert(s.chapter == "Outpost" and not s.powered.A and not s.used[gate] and not s.supplies.Clue)
    assert(s.fuses.A == 1 and s.used[fuse] and not s.used[locker])
    for i = 3, 1, -1 do
        assert(s:apply(locker) and s:fail() and s:resume())
        assert(s.lives == i and s.fuses.A == 1 and not s.used[locker])
    end
    assert(s:fail() and s.phase == "Out" and s.lives == 0)
    assert(not s:resume() and not s:fail() and not s:apply(locker))
    s:restart()
    assert(s.lives == 5 and s.chapter == "Camp" and not s.used[fuse])
    assert(s:apply(skip) and s.chapter == "Outpost")
    assert(s:apply(fuse) and s:apply(locker) and s:apply(breaker) and s:apply(ward))
    assert(s:fail() and s:resume() and s.powered.A and not s:apply(breaker))
    assert(s:apply(exit) and s.phase == "Complete" and not s:fail())
    local function invalid(list) assert(not pcall(State.new, list)) end
    invalid({ ward })
    invalid({ camp, ward, ward })
    invalid({ camp, crash })
    invalid({ camp, breaker, fuse })
    invalid({ camp, fuse })
    invalid({ camp, gate })
    invalid({ camp, { kind="Checkpoint", id="Start2", start=true } })
    invalid({ camp, { kind="Search", loot="Key" } })
    invalid({ camp, { kind="Circuit", circuit="A", required=0/0 } })
    assert(not State.validName("a/b") and not State.validName(string.rep("z", 41)))
    assert(Drive.axis(0/0) == 0 and Drive.axis(math.huge) == 0 and Drive.axis({}) == 0)
    local t = Drive.tune(500, 0, -2)
    assert(t.speed == 110 and t.grip == 1 and t.spring == 45)
    t = Drive.tune()
    local forward, slip, vertical, turn = Drive.solve(t, 1, 1, 50, -5, 2.15, 0, 196)
    assert(forward > 0 and slip > 0 and vertical == 196 and turn < 0)
    local brake, _, compression, reverse = Drive.solve(t, -1, 1, -5, 0, 1.5, -1, 196)
    assert(brake < 0 and compression > 196 and reverse > 0)
    local speed, y, v = 0, 3.5, 0
    for _ = 1, 300 do
        local thrust, _, lift = Drive.solve(t, 1, 0, speed, 0, y, v, 196)
        speed = speed + thrust/60
        v = v + (lift-196)/60
        y = y + v/60
    end
    assert(math.abs(speed-t.speed) < 0.1 and math.abs(y-2.15) < 0.01)
end
