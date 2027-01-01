local run=game:GetService("RunService")
local modules=script.Parent:WaitForChild("Ward13ServerModules")
local cleanup={}
local sample=script:FindFirstChild("Sample")
local lab=script:FindFirstChild("LabSample")
if sample or lab then
    -- This branch exists in the disposable test place only.
    assert(run:IsStudio(),"Use the DevKit plugin to author a place before publishing.")
    local instructions=workspace:FindFirstChild("W13PlayInstructions")
    if instructions and instructions:FindFirstChild("StartHere") then instructions:Destroy() end
    if lab then require(lab.plugin.Lab).insert() else require(sample.plugin.Range).insert() end
end

local function start(name,...)
    local stop,state=require(modules[name]).start(...)
    if stop then table.insert(cleanup,stop) end
    return state
end
local function shutdown()
    for i=#cleanup,1,-1 do
        local ok,err=pcall(cleanup[i])
        if not ok then warn("[Ward 13] Cleanup",err) end
    end
    table.clear(cleanup)
end
script.Destroying:Connect(shutdown)
local ok,err=pcall(function()
    start("LookServer")
    start("PlayServer")
    local state=start("EncountersServer")
    start("MachinesServer",state)
    if run:IsStudio() then start("ConsoleServer",state) end
end)
if not ok then
    shutdown()
    error("[Ward 13] Startup stopped. "..tostring(err))
end
