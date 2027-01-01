-- Run from the repository root with lua5.4 tests/run.lua.
package.path = "src/?.lua;" .. package.path
local world = require("tests.fakes")
local Brain = require("TacticalBrain")
local Legacy = require("EnemyBrain")
local Bus = require("NoiseBus")
local Navigator = require("Navigator")
local Runtime = require("EncounterRuntime")
local v, advance = Vector3.new, world.advance

local total, failed = 0, 0
local function test(name, run)
    world.reset()
    total = total + 1
    local ok, err = xpcall(run, debug.traceback)
    if not ok then
        failed = failed + 1
        print("FAIL " .. name .. "\n" .. err)
    end
end

local function eq(actual, expected)
    assert(actual == expected, ("expected %s, got %s"):format(tostring(expected), tostring(actual)))
end

local function encounter(config, x, controller)
    local p, bus = world.player(x or 2), Bus.new()
    local brain = (controller or Brain).new(world.rig(0), bus, config)
    return brain, p.Character.Humanoid, p, bus
end

local function tick(brain, dt)
    advance(dt or 0.25)
    brain:Step()
    eq(brain.model:GetAttribute("HorrorKitState"), brain.state)
end

test("a silent player cannot wake a listener", function()
    local b, h = encounter({ Blind = true })
    for _ = 1, 8 do tick(b) end
    eq(b.state, "Idle")
    eq(#world.paths, 0)
    eq(h.Health, 100)
end)

test("invalid tuning is rejected at registration", function()
    local npc, rt = world.rig(0), Runtime.new()
    for _, config in ipairs({ { Damage = -2 }, { SearchRadius = -1 }, { SightPrioritySeconds = math.huge },
        { WalkSpeed = math.huge }, { PatrolPoints = { 1 } } }) do
        assert(not pcall(rt.AddEnemy, rt, npc, config))
        eq(rt.enemies[npc], nil)
    end
end)

test("alternating footsteps cannot restart a valid swing every tick", function()
    local b, h, player, bus = encounter({ Blind = true })
    local other = world.player(-2)
    bus:Emit(v(2), 30, player)
    tick(b)
    bus:Emit(v(-2), 30, other)
    tick(b)
    bus:Emit(v(2), 30, player)
    tick(b)
    eq(h.Health, 75)
    eq(other.Character.Humanoid.Health, 100)
end)

test("a stun triggered by entering Attack takes effect before damage", function()
    local b, h = encounter({ Windup = 0 })
    local update = b.model.SetAttribute
    function b.model:SetAttribute(key, value)
        update(self, key, value)
        if value == "Attack" then b:Stun(1) end
    end
    tick(b)
    eq(b.state, "Stunned")
    eq(h.Health, 100)
end)

-- Both entry points, both supported sound sources, no vision required.
for _, name in ipairs({ "TacticalBrain", "EnemyBrain" }) do
    local controller = name == "TacticalBrain" and Brain or Legacy
    for _, source in ipairs({ "player", "character" }) do
        test(name .. " attacks the audible " .. source .. " after windup", function()
            local b, h, p, bus = encounter({ Blind = true }, -2, controller)
            bus:Emit(v(-2), 30, source == "player" and p or p.Character)
            tick(b, 0)
            tick(b, 0.25)
            eq(h.Health, 100)
            tick(b, 0.25)
            eq(h.Health, 75)
        end)
    end
end

test("environmental sounds lure without identifying nearby silent players", function()
    local b, h, _, bus = encounter({ Blind = true })
    bus:Emit(v(20), 40)
    tick(b)
    eq(b.state, "Investigate")
    bus:Emit(v(2), 40, world.rig(2))
    for _ = 1, 8 do tick(b) end
    eq(h.Health, 100)
end)

test("a floor marker directly below the listener already counts as reached", function()
    local b, _, _, bus = encounter({ Blind = true })
    bus:Emit(v(0, -3), 30)
    tick(b)
    eq(b.state, "Idle")
    eq(#world.paths, 0)
end)

test("a listener cannot transfer a strike to a silent bystander", function()
    local b, h, p, bus = encounter({ Blind = true })
    local other = world.player(1).Character.Humanoid
    bus:Emit(v(2), 40, p.Character)
    tick(b)
    tick(b, 0.5)
    eq(h.Health, 75)
    eq(other.Health, 100)
end)

test("a player sound stays tied to the emitting life across respawns", function()
    local b, h, p, bus = encounter({ Blind = true })
    bus:Emit(v(2), 30, p)
    p.Character = world.rig(2)
    tick(b)
    tick(b, 0.5)
    eq(h.Health, 100)
    eq(p.Character.Humanoid.Health, 100)
end)

test("a listener follows the last sound instead of tracking silent movement", function()
    local b, _, p, bus = encounter({ Blind = true }, 15)
    bus:Emit(v(15), 30, p.Character)
    tick(b)
    p.Character.HumanoidRootPart.Position = v(-15)
    tick(b, 0.6)
    eq(b.humanoid.destination.X, 15)
end)

test("stale sound cannot justify damage at impact", function()
    local b, h, p, bus = encounter({ Blind = true, SoundAttackSeconds = 1 })
    bus:Emit(v(2), 30, p.Character)
    tick(b, 0.75)
    tick(b, 0.5)
    eq(h.Health, 100)
end)

for _, blind in ipairs({ true, false }) do
    local mode = blind and "hearing" or "sight"
    test(mode .. " respects a wall raised during windup", function()
        local b, h, p, bus = encounter({ Blind = blind })
        bus:Emit(v(2), 30, p.Character)
        tick(b)
        world.wall = world.rig(1)
        tick(b, 0.5)
        eq(h.Health, 100)
    end)

    test(mode .. " cancels a strike when the player moves away", function()
        local b, h, p, bus = encounter({ Blind = blind })
        bus:Emit(v(2), 30, p.Character)
        tick(b)
        p.Character.HumanoidRootPart.Position = v(20)
        tick(b, 0.5)
        eq(h.Health, 100)
    end)
end

test("stun interrupts the attack and forces a fresh windup", function()
    local b, h = encounter({})
    tick(b)
    b:Stun(1)
    tick(b, 0.5)
    eq(b.state, "Stunned")
    tick(b, 0.6)
    eq(h.Health, 100)
    tick(b, 0.5)
    eq(h.Health, 75)
end)

test("a loud cue during stun cannot hide fresh footsteps after recovery", function()
    local b, h, p, bus = encounter({ Blind = true }, 3)
    b:Stun(1)
    advance(0.75)
    bus:Emit(v(0), 100)
    tick(b, 0.125)
    eq(b.state, "Stunned")
    advance(0.25)
    bus:Emit(v(3), 4, p.Character)
    tick(b, 0)
    tick(b, 0.5)
    eq(h.Health, 75)
end)

test("a path computed during stun cannot move the rig", function()
    local b = encounter({}, 15)
    world.delay = 0.5
    tick(b)
    b:Stun(2)
    tick(b, 0.75)
    eq(b.state, "Stunned")
    eq(world.paths[1].destroyed, true)
    local destination = b.humanoid.destination
    assert(not destination or destination.X == 0)
end)

test("destroy cancels pending damage and restores walking speed permanently", function()
    local b, h = encounter({ WalkSpeed = 8 })
    tick(b)
    eq(b.state, "Attack")
    b:Destroy()
    b:Destroy()
    tick(b, 1)
    tick(b, 1)
    eq(h.Health, 100)
    eq(b.humanoid.WalkSpeed, 16)
end)

test("a second target cannot steal an existing windup", function()
    local b, h = encounter({}, 3)
    tick(b)
    local other = world.player(1).Character.Humanoid
    other.Health = 5
    tick(b, 0.5)
    eq(h.Health, 75)
    eq(other.Health, 5)
end)

test("cooldown holds even after changing targets", function()
    local b, h, p = encounter({ AttackCooldown = 2 })
    tick(b)
    tick(b, 0.5)
    eq(h.Health, 75)
    p.Character = nil
    local other = world.player(2).Character.Humanoid
    for _ = 1, 7 do tick(b) end
    eq(other.Health, 100)
    for _ = 1, 4 do tick(b) end
    eq(other.Health, 75)
end)

test("spawn protection prevents attacks", function()
    local b, h, p = encounter({})
    p.Character.ForceField = true
    tick(b)
    tick(b, 0.5)
    eq(h.Health, 100)
end)

test("both visibility signatures support range and occlusion", function()
    local b, _, p = encounter({}, 20, Legacy)
    local ch = p.Character
    eq(b:Visible(ch, 10, 110), false)
    eq(b:Visible(ch, 25, 110), true)
    eq(b:Visible(ch.HumanoidRootPart, ch), true)
    world.wall = world.rig(10)
    eq(b:Visible(ch.HumanoidRootPart, ch), false)
end)

test("interception caps horizontal lead and retries a failed prediction directly", function()
    local b, _, p = encounter({}, 25)
    p.Character.HumanoidRootPart.AssemblyLinearVelocity = v(100, 10)
    world.noPath = true
    tick(b)
    eq(b.goal.X, 33)
    eq(b.goal.Y, 0)
    world.noPath = false
    tick(b, 0.5)
    eq(b.humanoid.destination.X, 25)
end)

test("vision respects facing, range and finite search memory", function()
    local b, _, p = encounter({ VisionRange = 40, MemorySeconds = 2, PatrolPoints = { v(10) } }, -10)
    local root = p.Character.HumanoidRootPart
    tick(b)
    eq(b.state, "Patrol")
    root.Position = v(50)
    tick(b)
    eq(b.state, "Patrol")
    root.Position = v(20)
    tick(b)
    eq(b.state, "Chase")
    world.wall = world.rig(10)
    tick(b)
    eq(b.state, "Search")
    tick(b, 2)
    eq(b.state, "Patrol")
end)

test("noise is bounded by listener range, radius, age and identity", function()
    local bus, owner = Bus.new(), world.rig(10)
    bus:Emit(v(10), 15, owner)
    eq(bus:Hear(v(0), 30, 2, owner), nil)
    eq(bus:Hear(v(0), 5, 2), nil)
    eq(bus:Hear(v(30), 30, 2), nil)
    eq(bus:Hear(v(0), 30, 2).source, owner)
    advance(3)
    eq(bus:Hear(v(0), 30, 2), nil)
    bus:Clear()
    eq(bus:Hear(v(0), 30, 10), nil)
end)

test("same-tick cues have independent listener cursors that survive Clear", function()
    local bus = Bus.new()
    bus:Emit(v(1), 30)
    local first = bus:Hear(v(0), 30, 3)
    bus:Emit(v(10), 30)
    local second = bus:Hear(v(0), 30, 3, nil, first.id)
    eq(second.position.X, 10)
    eq(bus:Hear(v(0), 30, 3, nil, second.id), nil)
    eq(bus:Hear(v(0), 30, 3).id, first.id)
    bus:Clear()
    bus:Emit(v(2), 30)
    assert(bus:Hear(v(0), 30, 3, nil, second.id))
end)

test("a full sound buffer evicts oldest events", function()
    local bus = Bus.new()
    bus:Emit(v(0), 20)
    for _ = 1, 128 do bus:Emit(v(100), 15) end
    eq(bus:Hear(v(0), 20, 3), nil)
    assert(bus:Hear(v(100), 20, 3))
end)

test("a visible head permits pursuit but never a strike through cover", function()
    local b, h, p = encounter({ Windup = 0 })
    local character = p.Character
    local head = world.rig(0).HumanoidRootPart
    head.Parent, head.Position = character, v(2, 2)
    character.Head = head
    local wall = world.rig(1)
    world.raycast = function(_, direction)
        if direction.Y < 1 then return { Instance = wall } end
    end
    tick(b)
    eq(b:Visible(character), true)
    eq(b.state, "Chase")
    eq(h.Health, 100)
    world.raycast = nil
    tick(b)
    eq(h.Health, 75)
end)

test("cover, range and facing still constrain the second sight ray", function()
    local b, _, p = encounter({ VisionRange = 12 }, 10)
    local ch = p.Character
    local head = world.rig(0).HumanoidRootPart
    head.Parent, ch.Head = ch, head
    world.wall = world.rig(1)
    head.Position = v(10, 2)
    eq(b:Visible(ch), false)
    eq(world.rays, 2)
    head.Position = v(10, 10)
    eq(b:Visible(ch), false)
    eq(world.rays, 3)
    ch.HumanoidRootPart.Position, head.Position = v(-5), v(-5, 2)
    eq(b:Visible(ch), false)
    eq(world.rays, 3)
end)

test("a fresh sighting wins over a decoy, then distractions work again", function()
    local b, _, p, bus = encounter({ SightPrioritySeconds = 1 }, 20)
    tick(b)
    world.wall = world.rig(5)
    bus:Emit(v(-5), 60)
    tick(b)
    eq(b.state, "Search")
    eq(b.goal.X, 20)
    tick(b, 0.8)
    eq(b.goal.X, 20) -- the rejected sound cannot replay
    bus:Emit(v(-12), 60)
    tick(b)
    eq(b.state, "Investigate")
    eq(b.goal.X, -12)
end)

test("filter by emitting life before scoring competing sounds", function()
    local b, _, p, bus = encounter({ SightPrioritySeconds = 2 }, 20)
    tick(b)
    world.wall = world.rig(5)
    bus:Emit(v(24), 40, p)
    bus:Emit(v(1), 100, world.player(1))
    tick(b)
    eq(b.state, "Investigate")
    eq(b.goal.X, 24)
    p.Character = world.rig(10)
    bus:Emit(v(10), 100, p)
    tick(b)
    eq(b.goal.X, 24)
end)

test("zero sight priority restores immediate diversion", function()
    local b, _, _, bus = encounter({ SightPrioritySeconds = 0 }, 20)
    tick(b)
    world.wall = world.rig(5)
    bus:Emit(v(-11), 60)
    tick(b)
    eq(b.goal.X, -11)
end)

test("check the last sighting then sweep along recorded motion, never hidden motion", function()
    local b, _, p = encounter({ SearchRadius = 10 }, 20)
    local root = p.Character.HumanoidRootPart
    root.AssemblyLinearVelocity = v(0, 6, 14)
    tick(b)
    world.wall = world.rig(10)
    root.Position, root.AssemblyLinearVelocity = v(50), v(-20)
    tick(b)
    eq(b.goal.X, 20)
    eq(b.goal.Z, 0)
    b.root.Position = v(20)
    tick(b)
    local first = b.goal
    assert(first.Z > 3 and first.Z <= 10)
    eq(first.Y, 0)
    assert(math.abs(first.X - 20) < 0.001)
    b.root.Position = first
    tick(b)
    assert((b.goal - first).Magnitude > 3)
    assert((b.goal - v(20)).Magnitude <= 10.001)
    b:Stun(0.5)
    tick(b, 0.75)
    eq(b.state, "Idle")
    eq(b.goal, nil)
end)

test("failed searches change sectors without refreshing the memory deadline", function()
    local b, _, _, bus = encounter({ MemorySeconds = 3, SearchRadius = 9 }, -15)
    world.noPath = true
    bus:Emit(v(0), 35)
    tick(b, 0)
    local first = b.goal
    tick(b, 0.5)
    tick(b, 0.5)
    assert((b.goal - first).Magnitude > 3)
    assert(b.goal.Magnitude <= 9.001)
    tick(b, 2)
    eq(b.state, "Idle")
    eq(b.goal, nil)
end)

test("a zero radius holds at the last clue without generating search paths", function()
    local b, _, _, bus = encounter({ SearchRadius = 0 }, -15)
    bus:Emit(v(0), 30)
    tick(b)
    eq(b.state, "Search")
    eq(b.goal, nil)
    eq(#world.paths, 0)
end)

test("memory expiry also ends a blind swing with a longer sound window", function()
    local b, h, p, bus = encounter({ Blind = true, MemorySeconds = 0.4, Windup = 0.5 })
    bus:Emit(v(2), 40, p)
    tick(b, 0)
    eq(b.state, "Attack")
    tick(b, 0.5)
    eq(h.Health, 100)
    eq(b.state, "Idle")
end)

test("a runtime tick lists players once for all hunters and listeners", function()
    local rt, p = Runtime.new(), world.player(2)
    for i = 1, 16 do rt:AddEnemy(world.rig(0), { Blind = i % 2 == 0 }) end
    rt.bus:Emit(v(2), 30, p)
    rt:Start()
    eq(world.playerLists, 1)
    advance(0.25)
    eq(world.playerLists, 2)
    rt:Destroy()
end)

test("weaker distant targets cost no extra rays after a clear top choice", function()
    local b = encounter({}, 2)
    for i = 1, 16 do world.player(10 + i) end
    tick(b)
    eq(b.state, "Attack")
    eq(world.rays, 1)
end)

test("a hunter cancels windup if only the head remains visible", function()
    local b, h, p = encounter({})
    local ch, wall = p.Character, world.rig(1)
    local head = world.rig(0).HumanoidRootPart
    head.Parent, head.Position, ch.Head = ch, v(2, 2), head
    tick(b)
    eq(b.state, "Attack")
    world.raycast = function(_, direction)
        if direction.Y == 0 then return { Instance = wall } end
    end
    tick(b, 0.5)
    eq(b.state, "Chase")
    world.raycast = nil
    tick(b)
    eq(h.Health, 100)
    tick(b, 0.5)
    eq(h.Health, 75)
end)

test("two footsteps from one hidden life give a direction without revealing its destination", function()
    local b, _, p, bus = encounter({ SearchRadius = 12 }, -15)
    bus:Emit(v(-13), 50, p.Character)
    tick(b)
    bus:Emit(v(-13, 0, -3), 50, p)
    tick(b)
    b.root.Position = v(-13, 0, -3)
    p.Character.HumanoidRootPart.Position = v(-50, 0, 90)
    tick(b)
    eq(b.state, "Search")
    eq(b.goal.X, -13)
    assert(b.goal.Z < -3 and b.goal.Z >= -15)
end)

test("reacquisition discards the previous direction and destination", function()
    local b, _, p = encounter({ SearchRadius = 10 }, 20)
    local root = p.Character.HumanoidRootPart
    root.AssemblyLinearVelocity = v(10)
    tick(b)
    world.wall = world.rig(25)
    root.Position = v(30)
    b.root.Position = v(20)
    tick(b)
    assert(b.goal.X > 20)
    world.wall = nil
    root.Position, root.AssemblyLinearVelocity = v(30), v(-10)
    tick(b)
    eq(b.state, "Chase")
    world.wall = world.rig(25)
    root.Position = v(20)
    b.root.Position = v(30)
    tick(b)
    assert(b.goal.X < 30 and b.goal.X > 20)
end)

test("leaving the server invalidates a player in a shared roster", function()
    local b, h, p = encounter({ Windup = 0 })
    p.Parent = nil
    b:Step({ p })
    eq(b.state, "Idle")
    eq(h.Health, 100)
end)

test("a nearer visible player can still beat a distant visible player", function()
    local b, h = encounter({ Windup = 0 }, 20)
    local near = world.player(2)
    tick(b)
    eq(h.Health, 100)
    eq(near.Character.Humanoid.Health, 75)
end)

local function navigator()
    local npc = world.rig(0)
    return Navigator.new(npc, npc.HumanoidRootPart, npc.Humanoid), npc.Humanoid
end

test("jump once, ignore blockage behind, replan ahead and release paths", function()
    local nav, h = navigator()
    world.action = Enum.PathWaypointAction.Jump
    nav:Move(v(12), os.clock())
    eq(h.Jump, true)
    h.Jump = false
    local first = world.paths[1]
    first.Blocked:Fire(1)
    advance(0.6)
    nav:Move(v(12), os.clock())
    eq(h.Jump, false)
    eq(#world.paths, 1)
    first.Blocked:Fire(2)
    nav:Move(v(12), os.clock())
    eq(#world.paths, 2)
    eq(first.destroyed, true)
    eq(first.Blocked.callback, nil)
    nav:Destroy()
    eq(world.paths[2].destroyed, true)
    eq(h.destination.X, 0)
end)

test("a failed path retries at a bounded rate and a stuck rig replans", function()
    local nav, h = navigator()
    world.noPath = true
    nav:Move(v(15), os.clock())
    advance(0.25)
    nav:Move(v(15), os.clock())
    eq(#world.paths, 1)
    assert(not h.destination or h.destination.X == 0)
    world.noPath = false
    advance(0.75)
    nav:Move(v(15), os.clock())
    eq(h.destination.X, 15)
    advance(2)
    nav:Move(v(15), os.clock())
    eq(#world.paths, 3)
end)

for _, action in ipairs({ "Stop", "Destroy", "Redirect" }) do
    test(action .. " invalidates pending navigation without overlapping requests", function()
        local nav, h = navigator()
        world.delay = 1
        nav:Move(v(20), os.clock())
        advance(0.6)
        if action ~= "Redirect" then nav[action](nav) end
        nav:Move(v(-20), os.clock())
        eq(#world.paths, 1)
        advance(0.5)
        eq(world.paths[1].destroyed, true)
        assert(not h.destination or h.destination.X == 0)
        world.delay = nil
        nav:Move(v(-20), os.clock())
        if action == "Destroy" then
            eq(#world.paths, 1)
        else
            eq(h.destination.X, -20)
        end
    end)
end

test("slower path computation still tracks a continuously moving target", function()
    local nav, h = navigator()
    world.delay = 0.75
    for step = 0, 6 do
        nav:Move(v(20 + 5 * step), os.clock())
        advance(0.25)
    end
    assert(h.destination.X > 20)
    eq(#world.paths, 3)
end)

test("a short reversal invalidates an old path", function()
    local nav, h = navigator()
    world.delay = 0.5
    nav:Move(v(4), os.clock())
    advance(0.25)
    nav:Move(v(-4), os.clock())
    advance(0.25)
    eq(world.paths[1].destroyed, true)
    assert(not h.destination or h.destination.X == 0)
end)

test("a delayed replacement path skips waypoints already passed", function()
    local nav, h = navigator()
    nav:Move(v(20), os.clock())
    advance(0.5)
    world.delay = 0.5
    world.waypoints = {
        { Position = v(0) }, { Position = v(3) }, { Position = v(6) }, { Position = v(25) },
    }
    nav:Move(v(25), os.clock())
    h.Parent.HumanoidRootPart.Position = v(9)
    advance(0.5)
    nav:Move(v(25), os.clock())
    eq(h.destination.X, 25)
end)

test("runtime footsteps can trigger blind attacks end to end", function()
    local rt = Runtime.new()
    local ch = world.player(-6).Character
    local listener = rt:AddEnemy(world.rig(0), { Blind = true })
    rt:Start()
    ch.HumanoidRootPart.Position = v(-5)
    advance(0.25)
    eq(listener.state, "Idle")
    ch.HumanoidRootPart.Position = v(-2)
    advance(0.25)
    eq(rt.bus:Hear(v(0), 30, 1).source, ch)
    advance(0.25)
    eq(ch.Humanoid.Health, 100)
    advance(0.25)
    eq(ch.Humanoid.Health, 75)
    rt:Destroy()
end)

test("air, landing, seating, teleports and respawn do not make footsteps", function()
    local rt, p = Runtime.new(), world.player(5)
    local h, root = p.Character.Humanoid, p.Character.HumanoidRootPart
    local function quiet(x, y)
        root.Position = v(x, y)
        eq(rt:Snapshot(0.25).Noise, 0)
    end
    quiet(5)
    quiet(5, 3)
    h.FloorMaterial = Enum.Material.Air
    quiet(8)
    h.FloorMaterial = Enum.Material.Ground
    quiet(11)
    quiet(100)
    h.Sit = true
    quiet(103)
    h.Sit = false
    quiet(106)
    p.Character = world.rig(109)
    eq(rt:Snapshot(0.25).Noise, 0)
    p.Character.Humanoid.Health = 0
    eq(rt:Snapshot(0.25).Alive, 0)
    eq(next(rt.samples), nil)
end)

test("pressure counts threatened players once, excluding idle enemies", function()
    local rt = Runtime.new()
    world.player(5)
    world.player(100)
    local a, b = rt:AddEnemy(world.rig(0)), rt:AddEnemy(world.rig(1))
    eq(rt:Snapshot(0.25).Pressure, 0)
    a:Step()
    b:Step()
    eq(rt:Snapshot(0.25).Pressure, 0.5)
end)

test("restarting leaves one active loop and no stale sound", function()
    local rt, npc = Runtime.new(), world.rig(0)
    local b = rt:AddEnemy(npc, { Blind = true })
    rt:Start()
    rt.bus:Emit(v(10), 20)
    advance(0.25)
    rt:Stop()
    rt:Stop()
    eq(rt.bus:Hear(v(0), 20, 3), nil)
    rt:Start()
    rt:Start()
    local last = rt.director.clock
    advance(0.25)
    eq(rt.director.clock, last + 0.25)
    eq(rt.enemies[npc], b)
    eq(b.state, "Idle")
    rt:Destroy()
    advance(0.25)
    eq(rt.director.clock, last + 0.25)
    eq(next(rt.enemies), nil)
end)

test("destroying a brain manually removes it on the next runtime tick", function()
    local rt, npc = Runtime.new(), world.rig(0)
    local brain = rt:AddEnemy(npc)
    rt:Start()
    brain:Destroy()
    advance(0.25)
    eq(rt.enemies[npc], nil)
    rt:Destroy()
end)

test("duplicate registration, removal, rig loss and permanent shutdown", function()
    local rt, npc = Runtime.new(), world.rig(0)
    rt:AddEnemy(npc)
    assert(not pcall(rt.AddEnemy, rt, npc))
    eq(rt:RemoveEnemy(npc), true)
    eq(rt:RemoveEnemy(npc), false)
    rt:AddEnemy(npc)
    rt:Start()
    npc.HumanoidRootPart.Parent = nil
    advance(0.25)
    eq(rt.enemies[npc], nil)
    rt:Destroy()
    rt:Destroy()
    assert(not pcall(rt.Start, rt))
end)

test("director gates events on population, pressure, cooldown and recovery", function()
    local rt = Runtime.new({ BuildSeconds = 5, PeakSeconds = 1, RecoverySeconds = 1, EventInterval = 0 })
    local calls = 0
    rt:RegisterEvent({
        Id = "Siren", Cooldown = 2, MaxPressure = 0.75,
        Run = function() calls = calls + 1 end,
    })
    local d = rt.director
    d:Step(1, { Alive = 0 })
    d:Step(1, { Alive = 1, Pressure = 0.8 })
    eq(calls, 0)
    d:Step(1, { Alive = 1 })
    d:Step(1, { Alive = 1 })
    eq(calls, 1)
    d:Step(1, { Alive = 1 })
    eq(calls, 2)
    eq(d.phase, "Peak")
    d:Step(1, { Alive = 1 })
    d:Step(1, { Alive = 1, Pressure = 0.6 })
    eq(calls, 2)
    eq(d.phase, "Recovery")
    d:Step(1, { Alive = 1 })
    eq(calls, 3)
    eq(d.phase, "Build")
end)

print(("%d/%d server simulations passed"):format(total - failed, total))
assert(failed == 0, "Server simulation failures")
