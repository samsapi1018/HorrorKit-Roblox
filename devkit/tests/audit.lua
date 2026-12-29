return function(import)
    import("helpers/scene").install()
    local Audit=import("plugin/Audit")
    local list={
        {label="Start",kind="Checkpoint",id="Start",from="Start",start=true},
        {label="Hidden",kind="Checkpoint",id="Hidden",from="Start",circuit="A"},
        {label="Fuse",kind="Fuse",circuit="A",from="Hidden"},
        {label="Circuit",kind="Circuit",circuit="A",required=1,from="Start"},
    }
    local errors={}
    Audit.graph(list,errors)
    assert(#errors>0)
    list[3].from="Start"
    errors={}
    Audit.graph(list,errors)
    assert(#errors==0)
    workspace=Instance.new("Workspace")
    local sled=Instance.new("VehicleSeat",workspace)
    sled.Anchored=true
    sled:AddTag("W13Sled")
    local p=Instance.new("Part",workspace)
    p:AddTag("W13LookZone")
    local count,flags,objects=Audit.scan(workspace,nil,{parts=1})
    assert(count.parts==2 and count.sleds==1 and #flags==3 and #objects==2)
    p:SetAttribute("Preset","Flood")
    sled.Anchored=false
    local _,ok=Audit.scan(workspace,nil,{parts=2})
    assert(#ok==0)
end
