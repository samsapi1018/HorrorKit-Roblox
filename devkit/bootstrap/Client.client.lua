-- Loaded once in PlayerScripts. Replication order of sibling modules is unspecified.
local kit=game:GetService("ReplicatedStorage"):WaitForChild("Ward13Kit",30)
assert(kit,"Missing Ward13Kit in ReplicatedStorage")
local stop={}
script.Destroying:Connect(function()
    for i=#stop,1,-1 do pcall(stop[i]) end
end)
local function start(name,...)
    local module=assert(kit:WaitForChild(name,30),"Missing "..name)
    local ok,cleanup=pcall(function(...) return require(module).start(...) end,...)
    if not ok then warn("[Ward 13]",name,cleanup)
    elseif cleanup then table.insert(stop,cleanup) end
end
for _,name in ipairs({"LookMath","LookCamera","LookEnvironment","Metrics","Overlay","Flashlight","ScareEffect"}) do
    assert(kit:WaitForChild(name,30),"Missing "..name)
end
start("PlayClient")
start("LookClient")
start("TrainingMotion")
start("FieldClient")
start("MachinesClient")
if game:GetService("RunService"):IsStudio() then
    local probe=kit:WaitForChild("StudioProbe",30)
    if probe then start("PanelClient",probe) end
end
