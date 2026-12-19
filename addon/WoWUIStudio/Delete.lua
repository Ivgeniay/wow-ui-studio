-- Plans expose descriptions only. The validated candidate is private and single use.
local w=WoWUIStudio
local P,M=w.Project,w.Model
local commit=w.Storage.ApplyDelete
w.Storage.ApplyDelete=nil
local plans=setmetatable({},{__mode="k"})
function P.CancelDeletes() plans=setmetatable({},{__mode="k"}) end

local function build(id,choices,system)
    assert(not InCombatLockdown(),"Combat Lockdown")
    local data=assert(P.Get())
    local idx=M.index(data)
    local whole=idx.scenes[id]
    local scene=assert(whole or idx.objects[id] and idx.owner[id],"Нет сцены или объекта")
    assert(system or not scene.marker and scene.id~="wuis-smoke","Служебная сцена")
    local plan={id=id,revision=P.Revision(),objects=0,variables=0,conflicts={},kept={},removed={},changes={}}
    local gone,owned,paths,users,refs,vars={},{},{},{},{},{}
    gone[id]=true
    local lab=whole and (whole.viewLab or whole.graphLab or whole.reportLab)
    if lab then
        for key in pairs(lab.graphs) do if data.graphs[key] then owned[key]=true end end
        for key in pairs(lab.templates) do if data.templates[key] then owned[key]=true end end
        if data.records[lab.record] then owned[lab.record]=true end
    end
    local function ref(owner,target,field,node,kind)
        if target and target~="" and target~="self" then
            table.insert(refs,{owner=owner,target=target,field=field,node=node,kind=kind})
        end
    end
    local function typeRef(owner,t,field)
        if type(t)=="string" then
            local _,key=w.State.Parts(t)
            if data.records[key] then ref(owner,key,field) end
        end
    end
    local function variables(o)
        for key,v in pairs(o.variables) do
            paths[key]=paths[o.id].." / "..v.name
            vars[key]={scope=o.id,type=v.type}
            if whole==o then gone[key]=true plan.variables=plan.variables+1 end
            typeRef(o.id,v.type,v.name)
        end
    end
    for _,s in ipairs(data.scenes) do
        paths[s.id]=s.name
        variables(s)
        for _,o in ipairs(idx.order[s.id]) do
            paths[o.id]=paths[o.parentId or s.id].." / "..o.name
            if gone[s.id] or gone[o.parentId] then gone[o.id]=true end
            if gone[o.id] then plan.objects=plan.objects+1 end
            for _,c in ipairs(o.components) do
                paths[c.id]=paths[o.id].." / "..c.type
                gone[c.id]=gone[o.id]
                local p=c.properties
                if c.type=="Behavior" and p.graphId~="" then
                    users[p.graphId]=users[p.graphId] or {}
                    if not gone[c.id] and choices[c.id]=="detach" then
                        table.insert(plan.changes,"Отвязать "..paths[c.id].." • "..c.id)
                        p.graphId=""
                    else
                        if not gone[c.id] then table.insert(users[p.graphId],c.id) end
                        ref(c.id,p.graphId,"graphId")
                    end
                elseif c.type=="CollectionView" then
                    ref(c.id,p.templateId,"templateId")
                    ref(c.id,p.variable,"variable")
                end
            end
        end
    end
    for key,t in pairs(data.templates) do
        paths[key]="Шаблон "..t.name
        typeRef(key,t.itemType,"itemType")
    end
    for key,r in pairs(data.records) do
        paths[key]="Record "..r.name
        for _,f in pairs(r.fields) do typeRef(key,f.type,f.name) end
    end
    for key,g in pairs(data.graphs) do
        paths[key]="Граф "..g.name
        variables(g)
        if choices[key]=="include" then
            assert(#(users[key] or {})==0,"Есть назначения")
            owned[key]=true
        end
        for _,n in ipairs(g.nodes) do
            local d=w.Graph.defs[n.type]
            typeRef(key,n.config.kind,n.type..".kind")
            for field,value in pairs(n.config) do
                local f=d and d.fields[field]
                if field=="var" or f and (f.type=="ComponentRef" or f.type=="ObjectRef") then
                    local choice=choices[n.id.."."..field]
                    if choice then
                        n.config[field]=choice
                        g.generation=g.generation+1
                        table.insert(plan.changes,g.name.." / "..n.type.."."..field.." → "..paths[choice])
                    end
                    ref(key,n.config[field],field,n,f and f.component)
                end
            end
        end
    end
    -- Start with the entire manifest, retain the transitive closure of outside users.
    for key in pairs(owned) do gone[key]=true end
    local changed
    repeat
        changed=false
        for _,r in ipairs(refs) do
            if not gone[r.owner] and owned[r.target] and gone[r.target] then
                gone[r.target]=nil
                table.insert(plan.kept,paths[r.target].." ← "..paths[r.owner].."."..r.field)
                changed=true
            end
        end
    until not changed
    for key in pairs(owned) do
        if gone[key] then
            table.insert(plan.removed,paths[key])
            data.graphs[key],data.templates[key],data.records[key]=nil,nil,nil
        end
    end
    table.sort(refs,function(a,b)
        return (a.node and a.node.id or a.owner).."."..a.field < (b.node and b.node.id or b.owner).."."..b.field
    end)
    for _,r in ipairs(refs) do
        if not gone[r.owner] and gone[r.target] then
            local n=r.node
            local item={owner=r.owner,title=paths[r.owner],field=r.field,node=n and n.id,
                label=(n and n.type.."." or "")..r.field.." → "..paths[r.target],
                target=r.target,options={},users={}}
            local function option(key)
                if gone[key] then return end
                for _,c in ipairs(users[r.owner] or {}) do
                    local scope=vars[key] and vars[key].scope or idx.owner[(idx.owner[key] or {}).id]
                    if scope~=r.owner and scope~=idx.owner[idx.owner[c].id] and scope~=idx.owner[idx.owner[c].id].id then return end
                end
                item.options[key]=paths[key]
            end
            if n then
                for _,c in ipairs(users[r.owner] or {}) do item.users[c]=paths[c] end
                item.include=whole and not next(item.users)
                if vars[r.target] then
                    for k,v in pairs(vars) do
                        if v.type==vars[r.target].type and (idx.scenes[v.scope] or v.scope==r.owner) then option(k) end
                    end
                elseif r.kind then
                    for k,c in pairs(idx.components) do
                        if c.type==r.kind then option(k) end
                    end
                end
            end
            table.insert(plan.conflicts,item)
        end
    end
    if whole then
        for i,s in ipairs(data.scenes) do if s==whole then table.remove(data.scenes,i) break end end
    else
        for i=#scene.objects,1,-1 do if gone[scene.objects[i].id] then table.remove(scene.objects,i) end end
    end
    if #plan.conflicts==0 then assert(P.Validate(data)) end
    plans[plan]={data=data,scene=scene.id,id=id,revision=plan.revision,choices=choices,
        blocked=plan.conflicts[1],system=system,edit=w.Editor and w.Editor.open}
    return plan
end
local function attempt(fn,...)
    local ok,result=pcall(fn,...)
    if ok then return result end
    return nil,tostring(result)
end
function P.PlanDelete(id) return attempt(build,id,{}) end
local function current(plan)
    local p=plans[plan]
    assert(p and p.revision==P.Revision() and p.edit==(w.Editor and w.Editor.open),"План устарел")
    if InCombatLockdown() then P.CancelDeletes() error("Combat Lockdown") end
    return p
end
function P.ResolveDelete(plan,index,action)
    return attempt(function()
        local p=current(plan)
        local choices=M.copy(p.choices)
        local r=assert(build(p.id,choices).conflicts[index])
        if action=="include" and r.include then choices[r.owner]="include"
        elseif action=="detach" and next(r.users) then
            for key in pairs(r.users) do choices[key]="detach" end
        else
            assert(r.options[action],"Недопустимая замена")
            choices[r.node.."."..r.field]=action
        end
        local result=build(p.id,choices)
        plans[plan]=nil
        return result
    end)
end
function P.CommitDelete(plan)
    return attempt(function()
        local p=current(plan)
        plans[plan]=nil
        local r=p.blocked
        if r then error(r.title.." / "..r.label,0) end
        return assert(commit(p.data,p.scene,p.revision))
    end)
end
function P.RemoveScene(id)
    local plan,err=P.PlanDelete(id)
    if not plan then return nil,err end
    if id~=plans[plan].scene then return nil,"Нет сцены" end
    return P.CommitDelete(plan)
end
function w.RemoveSystemScene(id)
    local s=M.index(P.Get()).scenes[id]
    if not s or not (s.marker or id=="wuis-smoke") then return nil,"Нет служебной сцены" end
    local plan,err=attempt(build,id,{},true)
    if not plan then return nil,err end
    return P.CommitDelete(plan)
end
