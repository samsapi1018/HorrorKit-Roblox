return function(import)
    import("helpers/scene").install()
    local services={}
    local starter=Instance.new("StarterPlayerScripts")
    services.StarterPlayer={FindFirstChildOfClass=function(_,name)
        assert(name=="StarterPlayerScripts")
        return starter
    end}
    local server=Instance.new("ServerScriptService")
    local rs=Instance.new("ReplicatedStorage")
    services.ServerScriptService,services.ReplicatedStorage=server,rs
    game={GetService=function(_,name) return assert(services[name]) end}
    local original=Instance.IsA
    function Instance:IsA(name)
        if name=="BaseScript" then return self.ClassName=="Script" or self.ClassName=="LocalScript" end
        return original(self,name)
    end
    function Instance:Clone()
        local o=Instance.new(self.ClassName)
        o.Name,o.Enabled=self.Name,self.Enabled
        return o
    end
    services.ServerStorage=Instance.new("ServerStorage")
    local root=Instance.new("Script")
    local install=import("plugin/Install")
    assert(install.inspect()=="empty")
    assert(not pcall(install.prepare,root))
    for k,v in pairs({runtime="Folder",Ward13ServerModules="Folder",Ward13Server="Script",Ward13Client="LocalScript"}) do
        local entry=Instance.new(v,root)
        entry.Name,entry.Enabled=k,false
    end
    local commit=install.prepare(root)
    local existing=Instance.new("Script",server)
    existing.Name="Ward13Server"
    assert(install.inspect()=="blocked" and not pcall(commit))
    assert(#rs:GetChildren()==0 and server.Ward13Server==existing)
    existing:Destroy()
    commit()
    assert(install.inspect()=="ready" and not pcall(commit))
    assert(starter.Ward13Client.Enabled and server.Ward13Server.Enabled and not root.Ward13Server.Enabled)
    assert(not pcall(install.prepare,root))
    rs.Ward13Kit:SetAttribute("W13KitVersion",nil)
    local marker=Instance.new("StringValue",rs.Ward13Kit)
    marker.Name,marker.Value="W13KitVersion",install.version
    assert(install.inspect()=="ready")
    marker.Value="unknown"
    assert(install.inspect()=="blocked")
    assert(not pcall(install.prepare,root,true))
    marker.Value="0.1.0"
    for _,o in ipairs({server.Ward13Server,starter.Ward13Client,server.Ward13ServerModules}) do
        o:SetAttribute("W13KitVersion","0.1.0")
    end
    local old=server.Ward13Server
    local custom=Instance.new("ModuleScript",old)
    local upgrade=install.prepare(root,true)
    local duplicate=Instance.new("Folder",server)
    duplicate.Name="Ward13Server"
    assert(not pcall(upgrade) and old.Parent==server)
    duplicate:Destroy()
    upgrade()
    local backup=services.ServerStorage.Ward13Backup_0_1_0
    assert(install.inspect()=="ready" and #backup:GetChildren()==4)
    assert(backup.Ward13Server==old and custom.Parent==old and old~=server.Ward13Server)
    assert(not pcall(upgrade) and not pcall(install.prepare,root,true))
    rs.Ward13Kit:Destroy()
    assert(install.inspect()=="blocked")
end
