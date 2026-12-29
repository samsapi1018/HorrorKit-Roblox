-- Drive the actual World page callbacks against a recording double.
return function(import)
    import("helpers/scene").install()
    local World=import("plugin/World")
    local selected, edits, nextValue = {}, 0, {}
    local selection={
        Get=function() return selected end,
        Set=function(_,v) selected=v end,
    }
    local callbacks={}
    local page={}
    function page:section() end
    function page:note() return function() end end
    function page:button(name,fn) callbacks[name]=fn end
    function page:row(a,fn,b,gn) callbacks[a]=fn callbacks[b]=gn end
    local function field(name,v)
        nextValue[name]=v
        return {get=function()return nextValue[name] end}
    end
    function page:slider(name,_,_,_,v) return field(name,v) end
    function page:toggle(name,v) return field(name,v) end
    function page:choice(name,_,v) return field(name,v) end
    local ctx={assertEdit=function() end, status=function() end}
    function ctx:edit(_, fn) fn() edits+=1 end

    workspace = Instance.new("Workspace")
    workspace.CurrentCamera={Focus=CFrame.new(2,3,4)}
    game={GetService=function(_,s) assert(s=="Selection") return selection end}
    World.build({page=function() return page end},ctx)
    callbacks["Draft route"]()
    local draft = selected[1]
    assert(draft.Gate03.Transparency < 1)
    draft.Gate03.Position += Vector3.new(4,0,0)
    callbacks["Check route"]()
    draft.Gate03.Position += Vector3.new(0,20,0)
    assert(not pcall(callbacks["Build from selected guides"]) and edits==1)
    draft.Gate03.Position -= Vector3.new(0,20,0)
    callbacks["Hide gates"]()
    assert(draft.Gate03.Transparency == 1)
    nextValue["Forest %"]=0
    callbacks["Build from selected guides"]()
    local pass = workspace.MountainPass
    assert(pass:GetAttribute("W13TreeCount") == 0)
    assert((pass.Guides.Gate03.Position-draft.Gate03.Position).Magnitude < 0.01)
    assert(selected[1]==pass.Landscape.SledStart)
    assert(not pcall(callbacks["Build from selected guides"]) and edits==3)
    nextValue["Copy 900 studs right"]=true
    callbacks["Build from selected guides"]()
    assert(math.abs((selected[1].Position-pass.Landscape.SledStart.Position).Magnitude-900)<0.01)
    selected={}
    callbacks["Attach room"]()
    local exit=selected[1]
    nextValue.Module="Sump"
    callbacks["Attach room"]()
    assert((selected[1].Position-exit.Position).Magnitude==40)
    assert(selected[1].Parent.Climate:GetAttribute("Preset")=="Flood")

    local art = Instance.new("Model",workspace)
    Instance.new("MeshPart",art)
    Instance.new("ModuleScript",art)
    selected = {art}
    local before = edits
    local pinned, why = pcall(callbacks["Pin selected fir"])
    assert(not pinned and tostring(why):find("static, archivable art only",1,true))
    nextValue["Use selected static art"]=true
    local stamped, brushError = pcall(callbacks["Scatter on ground"])
    assert(not stamped and tostring(brushError):find("static, archivable art only",1,true) and edits==before)
end
