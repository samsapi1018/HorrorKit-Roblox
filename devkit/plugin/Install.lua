-- Clone audited templates. Never set Script.Source or replace an existing controller.
local Range=require(script.Parent.Range)
local Install={version="0.1.0"}
local function slots()
    local shared=game:GetService("ReplicatedStorage")
    local server=game:GetService("ServerScriptService")
    local player=game:GetService("StarterPlayer")
    local client=assert(player:FindFirstChildOfClass("StarterPlayerScripts"),"Missing StarterPlayerScripts.")
    return {
        {parent=shared,name="Ward13Kit",source="runtime",class="Folder"},
        {parent=server,name="Ward13ServerModules",class="Folder"},
        {parent=server,name="Ward13Server",class="Script"},
        {parent=client,name="Ward13Client",class="LocalScript"},
    }
end

function Install.inspect()
    local occupied=0
    for _,s in ipairs(slots()) do
        local obj=s.parent:FindFirstChild(s.name)
        if obj then
            local version=obj:GetAttribute("W13KitVersion")
            local marker=obj:FindFirstChild("W13KitVersion")
            if not version and marker and marker:IsA("StringValue") then version=marker.Value end
            if not obj:IsA(s.class) or version~=Install.version
                or (obj:IsA("BaseScript") and not obj.Enabled) then
                return "blocked","Review "..s.name.." in "..s.parent.Name..". Existing object left intact."
            end
            occupied+=1
        end
    end
    if occupied==0 then return "empty","No runtime installed." end
    if occupied==4 then return "ready","Runtime "..Install.version.." installed." end
    return "blocked","Incomplete installation. Undo the change or use a fresh copy."
end

function Install.prepare(root)
    local status,msg=Install.inspect()
    assert(status=="empty",msg)
    local staged=slots()
    for _,s in ipairs(staged) do
        local original=root:FindFirstChild(s.source or s.name)
        assert(original and original:IsA(s.class),"Missing package component "..s.name)
        local clone=assert(original:Clone(),"Unable to clone "..s.name)
        clone.Name=s.name
        clone:SetAttribute("W13KitVersion",Install.version)
        if clone:IsA("BaseScript") then clone.Enabled=true end
        s.clone=clone
    end
    return function()
        local current,why=Install.inspect()
        assert(current=="empty",why)
        for _,s in ipairs(staged) do s.clone.Parent=s.parent end
    end
end

function Install.build(ui,ctx,root)
    local page=ui:page("Start")
    page:section("First run","For an editable demo use a fresh Baseplate. Build the benchmark below, then press Play. The runtime is included.")
    local status=page:note("Checking runtime…")
    local function refresh()
        local _,result=Install.inspect()
        if workspace:FindFirstChild("WARD13") then
            result=result.." Existing ward found. Test on a copy. Keep older input, weather and AI controllers separate."
        end
        status(result)
    end
    refresh()
    page:button("Build playable benchmark",function()
        ctx:assertEdit()
        local state,reason=Install.inspect()
        assert(state~="blocked",reason)
        local install=state=="empty" and Install.prepare(root)
        ctx:edit("Build test range",function()
            Range.insert()
            if install then install() end
        end)
        refresh()
        local cam=workspace.CurrentCamera
        if cam then
            cam.Focus=CFrame.new(0,171,-10)
            cam.CFrame=CFrame.lookAt(Vector3.new(9,177,23),cam.Focus.Position)
        end
        ctx:status("Camp ready. Press Play, jump on a sled or walk to the orange skip post.")
    end,"primary")
    page:note("Adds an aurora grade, 640-stud descent, two sleds, a cell block, theatre, sump and four-fuse relay. It changes Lighting and adds example controls. One Undo removes this insertion.")
    page:section("Custom place","Install once. This copies scripts into ReplicatedStorage, ServerScriptService and StarterPlayerScripts. Use the other tabs to author your own scenes.")
    page:row("Install runtime",function()
        ctx:assertEdit()
        local commit=Install.prepare(root)
        ctx:edit("Install runtime",commit)
        refresh()
        ctx:status("Runtime added. Run Test → Scan place before Play.")
    end,"Check install",refresh)
    page:section("Workflow","World builds terrain and rooms. Visuals sets the look. Cinematic binds shots, sound and animation. Gameplay connects checkpoints and power puzzles.")
    page:note("Enemies and Director configure HorrorKit. Test scans the scene. Locations stores review angles and jumps to checkpoints.")
    page:section("During Play","F4 opens the Studio inspector. On the test course use F for light, Left Ctrl to sneak and E to interact. Check the Output window for errors.")
end
return Install
