return function(import)
    local P = import("plugin/WorldPlan")
    for _, seed in ipairs({1, 13, 999}) do
        for _, length in ipairs({400, 640, 960}) do
            local gates = P.gates(length, 104, seed)
            local course = P.segments(gates)
            assert(course[1].a.x == 0 and course[1].a.y == 0)
            assert(course[#course].b.d == length and course[#course].b.y == -104)
            local copy = P.segments(P.gates(length, 104, seed))
            for i, s in ipairs(course) do
                assert(s.a.x == copy[i].a.x)
                assert(s.b.d - s.a.d <= 20.001)
                assert(s.width >= 18 and s.width <= 42)
                if i > 1 then assert(course[i-1].b == s.a and s.width <= course[i-1].width) end
            end
        end
    end
    for _, point in ipairs({
        {x=0,y=0,d=0}, {x=0,y=-100,d=70}, {x=0,y=1,d=70}, {x=70,y=0,d=70},
        {x=0,y=-1,d=220}, {x=0/0,y=0,d=70},
    }) do
        local g = P.gates(640,104,13)
        g[3] = point
        assert(not pcall(P.segments,g))
    end
    local function filter(x) return x > 0 end
    local picks = P.scatter(13,80,60,12,filter)
    local again = P.scatter(13,80,60,12,filter)
    assert(#picks == #again and #picks > 10)
    for i,p in ipairs(picks) do
        assert(p.x > 0 and p.x^2 + p.z^2 <= 80^2 and p.yaw == again[i].yaw)
        for j = 1,i-1 do assert((p.x-picks[j].x)^2+(p.z-picks[j].z)^2 >= 12^2) end
    end
    assert(#P.scatter(13,80,5,10,function() return nil end) == 0)
end
