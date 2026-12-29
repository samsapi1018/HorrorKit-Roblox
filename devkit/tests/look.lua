-- Coverage for palette serialisation, oriented zones, timed cuts and UI state.
return function(import)
    local M = import("runtime/LookMath")
    local Environment = import("runtime/LookEnvironment")
    local Look = import("plugin/Look")
    local function approx(x, y)
        assert(math.abs(x - y) < 1e-5, string.format("%s ~= %s", x, y))
    end
    for _, name in ipairs(M.presets) do
        local p = M.settings(name)
        for _, d in ipairs(M.controls) do
            assert(p[d[1]] >= d[3] and p[d[1]] <= d[4], name .. " " .. d[1])
        end
        local other = M.settings(name, {Brightness=9, Snow=-4, Hour=0/0, Storm=true})
        assert(other.Brightness == 5 and other.Snow == 0 and other.Hour == p.Hour and other.Storm == p.Storm)
        assert(p.Brightness ~= other.Brightness)
    end
    assert(not M.settings("Unknown"))
    assert(M.lightning(-1)==0 and M.lightning(3)==0)
    approx(M.lightning(1), 1)
    for _, name in ipairs(M.presets) do assert(M.settings(name).Lightning == 0) end
    for _, name in ipairs({"_Gate", "Open Water", "Turn-9", string.rep("k", 40)}) do
        assert(M.trackName(name) == name and import("runtime/PlayState").validName(name))
    end
    assert(M.limit(math.huge, 0, 1, 0.6) == 0.6)
    local midnight = M.blend(M.settings("Ward", {Hour=23}), M.settings("Dawn", {Hour=1}), 0.5)
    approx(midnight.Hour, 0)
    approx(M.blend(M.settings("Ward"), M.settings("Whiteout"), 9).Snow, 0.95)
    assert(not Environment.read(nil))
    local folder = {
        IsA = function(_, kind) return kind == "Folder" end,
        GetAttributes = function() return {Snow=0.47} end,
        FindFirstChild = function(_, name)
            assert(name == "Preset")
            return {Value="Aurora", IsA=function(_, k) return k == "StringValue" end}
        end,
    }
    approx(Environment.read(folder).Snow, 0.47)
    local stolenName = {FindFirstChild=function() return {IsA=function() return false end} end}
    assert(not pcall(Environment.validate, stolenName))
    local part = {
        CFrame={PointToObjectSpace=function(_, p) return {X=p.Z, Y=p.Y, Z=-p.X} end},
        Size={X=4, Y=8, Z=16}
    }
    assert(M.depth(part, {X=5, Y=0, Z=1}) == 1)
    assert(M.depth(part, {X=1, Y=0, Z=5}) == -3)
    assert(M.zoneGain(-1, 0)==0 and M.zoneGain(0, 0)==1 and M.zoneGain(9, 2)==1)
    approx(M.zoneGain(1, 2), 0.5)
    assert(M.trackName("K13 - Descent ") == "K13 - Descent")
    assert(not M.trackName("../../") and not M.trackName(false) and not M.trackName(string.rep("x", 41)))
    assert(M.asset("rbxassetid://123") == M.asset(" 123 "))
    assert(M.asset("123456789012345678") == "rbxassetid://123456789012345678")
    assert(not M.asset("0") and not M.asset("https://example.test") and not M.asset("1e5"))

    local function key(name, seconds, ease)
        return {
            Name=name, IsA=function(_, k) return k=="CFrameValue" end,
            GetAttribute=function(_, k)
                return ({W13Key=true, Seconds=seconds, FOV=999, Ease=ease})[k]
            end
        }
    end
    local list = {key("003", 1), key("002", 2, "Cut"), key("001", 4)}
    local track = {GetChildren=function() return list end}
    local keys, duration = M.shots(track)
    assert(duration == 7 and keys[1].name == "001" and keys[1].fov == 100)
    local i, j, t = M.phase(keys, 1)
    assert(i == 1 and j == 2)
    approx(t, 0.15625)
    i, j, t = M.phase(keys, 5.99)
    assert(i == 2 and j == 3 and t == 0)
    i, j, t = M.phase(keys, 6)
    assert(i == 3 and j == 3)
    list[2].Name = "001"
    assert(M.shots(track) == nil)
    list = {}
    assert(M.shots(track) == nil)
    for n=1,129 do list[n] = key(tostring(n), 1) end
    assert(M.shots(track) == nil)

    -- No game globals should be touched while registering the two tool pages.
    local entries, actions, saved = {}, {}, {}
    local function input(_, label, value, callback)
        local field = {get=function() return value end, set=function(_, v) value=v end, change=callback}
        entries[label] = field
        return field
    end
    local ui = {page=function()
        return {
            section=function() end, input=input, toggle=input,
            choice=function(p, title, _, value, cb) return input(p, title, value, cb) end,
            slider=function(p, title, lo, hi, step, value, cb)
                assert(lo <= value and value <= hi and step > 0)
                return input(p, title, value, cb)
            end,
            row=function(_, a, fn, b, fn2) actions[a], actions[b] = fn, fn2 end,
            button=function(_, label, fn) actions[label] = fn end
        }
    end}
    local edits, applied, hooks = 0, nil, {}
    local actualApply = Look.apply
    Look.apply = function(name, values) applied = {name=name, values=values} end
    local ctx = {
        cleanup=function() end, onHide=function(_, fn) table.insert(hooks,fn) end, status=function() end,
        plugin={
            SetSetting=function(_, k, value) saved[k] = value end,
            GetSetting=function(_, k) return saved[k] end,
        },
        edit=function(_, _, fn) edits += 1 fn() end,
    }
    Look.build(ui, ctx)
    entries.Scene.change("Whiteout")
    actions["Save A"]()
    entries.Scene.change("Flood")
    actions["Save B"]()
    assert(saved.W13ColorA.Preset=="Whiteout" and saved.W13ColorB.Preset=="Flood")
    assert(saved.W13ColorA.Snow > saved.W13ColorB.Snow)
    assert(edits == 0)
    actions["Apply A"]()
    assert(edits == 1 and applied.name == "Whiteout" and entries.Snowfall:get() == saved.W13ColorA.Snow)
    entries["Apply on release"]:set(true)
    entries.Snowfall:set(0.89)
    entries.Snowfall.change(0.89, false)
    assert(edits == 1, "A slider drag should only commit on release")
    entries.Snowfall.change(0.89, true)
    assert(edits == 2 and applied.values.Snow == 0.89)
    assert(saved.W13ColorA.Snow ~= 0.89, "Saved preset aliased live controls")
    actions["Apply B"]()
    assert(edits == 3 and applied.name == "Flood" and applied.values.Snow == 0)
    entries.Scene.change("Dawn")
    assert(edits == 4 and applied.name == "Dawn" and applied.values.Hour == 6.6)
    Look.apply = actualApply
    assert(#hooks == 4)
    for _, stop in ipairs(hooks) do stop() stop() end
    assert(actions["Append current view"] and actions["Stop / restore"] and actions["Try state"])
end
