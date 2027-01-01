-- Clone packaged templates. Only an explicit upgrade may archive a known older installation.
local Range=require(script.Parent.Range)
local Lab=require(script.Parent.Lab)
local Install={version="0.2.0"}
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

local function versionOf(obj)
    local version=obj:GetAttribute("W13KitVersion")
    local marker=obj:FindFirstChild("W13KitVersion")
    if not version and marker and marker:IsA("StringValue") then version=marker.Value end
    return version
end

local backupName="Ward13Backup_0_1_0"
local function prior()
    local archive=game:GetService("ServerStorage")
    assert(not archive:FindFirstChild(backupName),"An archive already exists. Keep it safe and use a fresh copy.")
    local previous={}
    for _,s in ipairs(slots()) do
        local obj=s.parent:FindFirstChild(s.name)
        assert(obj and obj:IsA(s.class) and versionOf(obj)=="0.1.0","Upgrade needs a complete 0.1.0 installation.")
        for _,item in ipairs(s.parent:GetChildren()) do
            assert(item==obj or item.Name~=s.name,"Duplicate "..s.name.." found. Resolve this manually.")
        end
        table.insert(previous,obj)
    end
    return previous,archive
end

function Install.inspect()
    local occupied=0
    for _,s in ipairs(slots()) do
        local obj=s.parent:FindFirstChild(s.name)
        if obj then
            local version=versionOf(obj)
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

function Install.prepare(root,upgrade)
    local previous
    if upgrade then previous=prior()
    else
        local status,msg=Install.inspect()
        assert(status=="empty",msg)
    end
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
        if upgrade then
            local live,archive=prior()
            for i,obj in ipairs(live) do assert(obj==previous[i],"Installation changed. Inspect before upgrading.") end
            local folder=Instance.new("Folder")
            folder.Name=backupName
            folder.Parent=archive
            for _,obj in ipairs(previous) do obj.Parent=folder end
        else
            local current,why=Install.inspect()
            assert(current=="empty",why)
        end
        for _,s in ipairs(staged) do s.clone.Parent=s.parent end
    end
end

function Install.build(ui,ctx,root)
    local page=ui:page("Start")
    page:section("First run","For an editable demo use a fresh Baseplate. Build one sample, then press Play. The runtime is included.")
    local status=page:note("Checking runtime…")
    local function refresh()
        local _,result=Install.inspect()
        if workspace:FindFirstChild("WARD13") then
            result=result.." Existing ward found. Test on a copy. Keep older input, weather and AI controllers separate."
        end
        status(result)
    end
    refresh()
    function ctx:withRuntime(title,fn)
        self:assertEdit()
        local state,reason=Install.inspect()
        assert(state~="blocked",reason)
        local install=state=="empty" and Install.prepare(root)
        self:edit(title,function()
            if install then install() end
            fn()
        end)
        refresh()
    end
    page:button("Build scare lab",function()
        ctx:withRuntime("Build scare lab",Lab.insert)
        local cam=workspace.CurrentCamera
        if cam then
            cam.Focus=CFrame.new(0,7,-4)
            cam.CFrame=CFrame.lookAt(Vector3.new(0,9,25),cam.Focus.Position)
        end
        ctx:status("Lab ready. Press Play. J adjusts scares. Use F4 to reset.")
    end,"primary")
    page:note("Three experiments with entry, inspection and dialogue. Moves a default spawn to the lab, adds field controls and installs the runtime. Use a blank place.")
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
    page:section("Upgrade from 0.1.0","Work on a copy. This moves all four old components to ServerStorage / Ward13Backup_0_1_0 and installs 0.2.0. Reapply custom script changes manually.")
    page:button("Archive 0.1.0 and install 0.2.0",function()
        ctx:assertEdit()
        local commit=Install.prepare(root,true)
        ctx:edit("Archive and upgrade runtime",commit)
        refresh()
        ctx:status("Runtime upgraded. Review the backup in ServerStorage.")
    end)
    page:section("Workflow","World builds terrain and rooms. Visuals sets the look. Cinematic binds shots, sound and animation. Gameplay connects checkpoints and power puzzles.")
    page:note("Level locks floor height and edits props. Scares places jumpscares and links level effects. Enemies and Director configure HorrorKit. Test scans the scene. Locations stores review angles and jumps to checkpoints.")
    page:section("During Play","F4 opens the Studio inspector. On the test course use F for light, Left Ctrl to sneak and E to interact. Check the Output window for errors.")
end
return Install
