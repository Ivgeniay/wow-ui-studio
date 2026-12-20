local w=WoWUIStudio
local setVisible=w.SetVisible
w.SetVisible=nil
local G,R,B=w.Graph,w.Runtime,w.Bindings
local A={limit=256,depth=48,capacity=32,stream=512,budget=1024,history=32}
w.GraphRuntime=A
local live,owners,failed,ready={},{},{},{}
local frame,generation=nil,0
local cascade,delayed=nil,{}
local losses={}
-- Only one requested Behavior is sampled. Keep the last transfer, never
-- retain live records or recompute a source for the inspector.
local watch
function A.Watch(id)
    watch=id and {id=id,ports={},order={}} or nil
end
function A.Observed(id,version)
    if watch and watch.id==id then
        if version and watch.version~=version then return {id=id,ports={}} end
        return w.Model.copy(watch)
    end
end
local function sample(i,p,direction,key,value,status)
    local name=p.id..direction..key
    if not watch.ports[name] then
        if #watch.order>=128 then watch.ports[table.remove(watch.order,1)]=nil end
        table.insert(watch.order,name)
    end
    local text
    if value==nil then text=status or "нет данных"
    elseif type(value)=="table" then
        local kind=(direction==">" and p.d.outputs or p.d.inputs)[key]
        if G.types[kind] then text=B.Describe(value)
        else
            local fields={}
            for k,x in pairs(value) do
                if #fields==4 then fields[5]="…" break end
                fields[#fields+1]=tostring(k).."="..(type(x)=="table" and "{…}" or tostring(x))
            end
            text=kind.." {"..table.concat(fields,", ").."}"
        end
    else text=tostring(value) end
    watch.ports[name]="#"..i.calls.." "..text
end
local function trace(i,message)
    local t=i.trace
    if #t>=A.history then table.remove(t,1) end
    t[#t+1]=message
end
local function failure(i,message)
    i.errors=i.errors+1
    i.error=i.graph.."/"..i.id.."#"..i.activation.." "..tostring(message)
    if watch and watch.id==i.id then watch.error=i.error end
    trace(i,i.error)
end
local function invoke(i,event)
    local memo,snapshots={},{}
    local observing=watch and watch.id==i.id
    if observing then
        if watch.activation~=i.activation then
            watch.ports,watch.order,watch.activation,watch.error,watch.version={},{},i.activation,nil,i.version
        end
        for key,t in pairs(event.node.d.outputs) do
            if t=="Exec" then sample(i,event.node,">",key,"Exec")
            else sample(i,event.node,">",key,event.payload[key],event.payload.status) end
        end
    end
    local function charge(p,depth)
        i.node=p.id
        i.ops=i.ops+1
        if depth>A.depth or i.ops>A.limit then
            i.over=i.over+1
            error("budget / depth",0)
        end
    end
    local ctx={route=event.route,activation=i.activation,root=event.node.d.key,log=function(s) trace(i,i.node.." Log "..s) end}
    function ctx.work(units)
        i.work=i.work+units
        assert(i.work<=16384,"collection budget")
    end
    local items={}
    function ctx.read(key,params)
        local id=w.GameData.Normalize(key,params)
        if not snapshots[id] then snapshots[id]={w.GameData.Snapshot(key,params)} end
        return unpack(snapshots[id],1,2)
    end
    local function inputs(p,depth)
        return function(k)
            local link=p.data[k]
            if not link then
                if observing then sample(i,p,"<",k,p.c[k]) end
                return p.c[k]
            end
            local src=link.node
            if not memo[src] then
                charge(src,depth+1)
                if src.d.loop then memo[src]=assert(items[src],"ForEach scope")
                elseif src.d.subscribe then
                    assert(src==event.node,"event scope")
                    memo[src]=event.payload
                else
                    memo[src]=src.d.evaluate(inputs(src,depth+1),src.c,ctx,src)
                end
            end
            local data=memo[src]
            local v=data[link.port]
            if observing then
                sample(i,src,">",link.port,v,data.status)
                sample(i,p,"<",k,v,data.status)
            end
            local key=src.id.."."..link.port
            local scalar=G.types[p.d.inputs[k]]
            i.values[key]=v==nil and (data.status or "Unavailable") or (scalar and B.Describe(v) or p.d.inputs[k])
            i.node=src.id
            assert(scalar and scalar.check(v) or not scalar and type(v)=="table",key.." "..(data.status or "type error"))
            i.node=p.id
            return v
        end
    end
    local function execute(p,depth)
        if not p then return end
        charge(p,depth)
        if observing then sample(i,p,"<","enter","Exec") end
        local first,second,list=p.d.run(ctx,inputs(p,depth),p)
        if observing then
            if first then sample(i,p,">",first,"Exec") end
            if second then sample(i,p,">",second,"Exec") end
            if list and #list>0 then sample(i,p,">","body","Exec") end
        end
        trace(i,p.id.." "..p.d.key.." → "..tostring(first))
        if list then
            for index,item in ipairs(list) do
                memo={}
                items[p]={item=item,index=index}
                execute(p.exec.body,depth+1)
            end
            items[p]=nil
        end
        if list or p.d.writes or p.d.stateWrite then memo={} end
        execute(p.exec[first],depth+1)
        if second then execute(p.exec[second],depth+1) end
    end
    trace(i,event.node.id.." "..event.node.d.key)
    execute(event.node.exec.exec,1)
end
local function push(i,event)
    if i.size==0 and not i.running then ready[#ready+1]=i end
    i.queue[(i.head+i.size)%A.stream]=event
    i.size=i.size+1
end
-- One state transition when a bounded FIFO first loses an event.
G.Register("On.QueueLoss",{category="Events",outputs={exec="Exec"},
    queueLoss=true,subscribe=function() end})
local function drain()
    local batch=delayed
    delayed={}
    for _,e in ipairs(batch) do
        local i=e.instance
        i.latest[e.node]=nil
        i.waiting=i.waiting-1
        if not i.muted then push(i,e) end
    end
    local left=A.budget
    while #ready>0 and left>=A.limit do
        local i=table.remove(ready,1)
        local event=i.queue[i.head]
        i.queue[i.head]=nil
        i.head,i.size=(i.head+1)%A.stream,i.size-1
        if i.lossPending and i.lossNode then
            i.lossPending=nil
            push(i,{node=i.lossNode,payload={}})
        end
        i.work=0
        cascade=event.chain or {remaining=64}
        i.ops,i.calls=0,i.calls+1
        i.running=true
        local ok,err=pcall(invoke,i,event)
        cascade=nil
        i.running=nil
        left=left-math.max(8,i.ops+math.ceil(i.work/64))
        i.total=i.total+i.ops
        if ok then i.streak=0 else
            failure(i,event.node.id.." → "..tostring(i.node).." "..err)
            i.streak=i.streak+1
            if i.streak>=8 then
                for _,queued in pairs(i.queue) do
                    local key=queued.node.d.key
                    i.drops[key]=(i.drops[key] or 0)+1
                end
                i.muted,i.queue,i.size=true,{},0
                trace(i,"muted until reactivation")
            end
        end
        if i.size>0 then table.insert(ready,i) end
    end
    if w.Views then w.Views.Flush() end
    if #ready==0 and #delayed==0 then frame:SetScript("OnUpdate",nil) end
end
local function dropped(i,key)
    i.drops[key]=(i.drops[key] or 0)+1
end
local function enqueue(i,p,payload,route)
    if i.retired then return end
    if i.muted then return dropped(i,p.d.key) end
    local latest=p.d.latest
    if latest and i.latest[p] then
        i.latest[p].payload=payload
        return
    end
    if latest and cascade then
        if cascade.remaining<=0 then return failure(i,p.id.." state feedback limit") end
        cascade.remaining=cascade.remaining-1
    end
    if i.size+i.waiting>=(i.stream and A.stream or A.capacity) then
        dropped(i,p.d.key)
        i.lossPending=true
        i.over=i.over+1
        return failure(i,p.id.." queue overflow")
    end
    if #ready==0 and #delayed==0 and not i.running then frame:SetScript("OnUpdate",drain) end
    local e={node=p,payload=payload,route=route}
    if latest then
        e.instance,e.chain=i,cascade
        i.latest[p]=e
        i.waiting=i.waiting+1
        delayed[#delayed+1]=e
    else push(i,e) end
end
local function release(i)
    i.retired=true
    w.Dialogs.Release(i.activation)
    live[i.id]=nil
    for n=#delayed,1,-1 do if delayed[n].instance==i then table.remove(delayed,n) end end
    for _,stop in ipairs(i.cleanup) do stop() end
    for n=#ready,1,-1 do if ready[n]==i then table.remove(ready,n) end end
    if frame and #ready==0 and #delayed==0 then frame:SetScript("OnUpdate",nil) end
    for id,keys in pairs(i.claims) do
        if owners[id] then
            local removed={}
            for k in pairs(keys) do
                if owners[id][k]==i.id then owners[id][k],removed[k]=nil,true end
            end
            if not next(owners[id]) then owners[id]=nil end
            if removed.Visible then setVisible(id,true)
            elseif removed.Items then w.Views.Release(id)
            elseif not removed.Scroll then B.Release(id,removed) end
        end
    end
end
function A.Free(id,k)
    local owner=owners[id] and owners[id][k]
    if owner then return nil,"owner Behavior "..owner end
    return true
end
-- Anchors follow the parent tree. Check both directions even for disabled controls.
local function safePanel(idx,id)
    local obj=idx.owner[id]
    if not obj then return false end
    local function ancestor(a,b)
        while b do
            if a==b then return true end
            b=idx.objects[b.parentId]
        end
    end
    for _,other in ipairs(idx.owner[obj.id].objects) do
        for _,c in ipairs(other.components) do
            if c.type=="SecureAction" or c.type=="KeyBinding" then
                if ancestor(obj,other) or ancestor(other,obj) then return false end
            end
        end
    end
    return true
end
local function resolve(idx,obj,p)
    local kind=p.d.fields.target.component
    local ref=p.c.target
    local target=ref=="self" and obj or idx.owner[ref]
    assert(target and idx.owner[target.id]==idx.owner[obj.id],"Unavailable / scene "..ref)
    for _,c in ipairs(target.components) do
        if c.type==kind and (ref=="self" or ref==c.id) then p.target=c.id end
        assert(c.type~="SecureAction" or not (kind=="Button" or p.d.writes),"SecureAction "..target.id)
    end
    return assert(idx.components[p.target],"Unavailable "..kind.." "..ref)
end
local function checkWrite(idx,p,c,k)
    if p.d.panel then
        assert(safePanel(idx,c.id),"SecureAction • связанная ветвь")
        assert(k~="Scroll" or c.properties.overflow=="Scroll","View • нужен Scroll")
    elseif k=="Items" then
        local t=idx.project.templates[c.properties.templateId]
        assert(c.properties.variable=="","Items • владелец Scene List "..c.id)
        assert(t and p.c.kind=="List<"..t.itemType..">","Items • несовместимый шаблон "..c.id)
    else assert(w.Components.GetType(c.type).fields[k].bind,"forbidden field") end
    assert(type(c.bindings)~="table" or not c.bindings[k],"Binding "..c.id.."."..k)
end
function A.CanTarget(idx,node,id)
    local p={d=G.defs[node.type],c={target=id,kind=node.config.kind}}
    return pcall(function()
        local c=resolve(idx,idx.owner[id],p)
        for _,k in ipairs(p.d.writes or {}) do checkWrite(idx,p,c,k) end
    end)
end
function A.Check(idx,obj,g,instance)
    local plan=assert(G.Compile(g,idx.project))
    local writers,groups={},G.Membership(g)
    for _,p in ipairs(plan.list) do
        if p.d.variable then
            local scene=idx.owner[obj.id].id
            assert(p.d.owner==g.id or scene==p.d.owner,"variable scene "..p.c.var)
            if instance then
                w.State.Bind(p,p.d.owner==g.id and instance.id or scene)
            end
        end
        if p.d.fields.target then
            local ok,err=pcall(function()
                local c=resolve(idx,obj,p)
                if instance then instance.dependencies[c.id]=assert(R.Generation(c.id),"Unavailable "..c.id) end
                for _,k in ipairs(p.d.writes or {}) do
                    checkWrite(idx,p,c,k)
                    local address=c.id.."."..k
                    local prior=writers[address]
                    assert(not prior or groups[prior]==groups[p.id],"Конфликт записи "..address.." "..tostring(prior))
                    writers[address]=p.id
                    if instance then
                        assert(A.Free(c.id,k))
                        instance.claims[c.id]=instance.claims[c.id] or {}
                        instance.claims[c.id][k]=true
                    end
                end
            end)
            if not ok then error(p.id.." "..err,0) end
        end
    end
    return plan
end
function A.CheckOwners(idx,graphId)
    local claims={}
    for id,c in pairs(idx.components) do
        if c.type=="Behavior" and c.enabled then
            local g=idx.project.graphs[c.properties.graphId]
            if g then
                local ok,plan=pcall(A.Check,idx,idx.owner[id],g)
                if not ok and g.id==graphId then error(plan,0) end
                if ok then
                    for _,p in ipairs(plan.list) do
                        for _,key in ipairs(p.d.writes or {}) do
                            local address=p.target.."."..key
                            local prior=claims[address]
                            assert(not prior or prior.id==id or prior.graph~=graphId and g.id~=graphId,
                                p.id.." Конфликт Behavior "..address)
                            claims[address]={id=id,graph=g.id}
                        end
                    end
                end
            end
        end
    end
end
local function start(idx,obj,i)
    local g=assert(idx.project.graphs[i.graph],"missing graph "..i.graph)
    i.version=g.generation
    local plan=A.Check(idx,obj,g,i)
    for _,p in ipairs(plan.list) do
        if p.d.queueLoss then
            assert(not i.lossNode,"Only one On.QueueLoss per graph")
            i.lossNode=p
        end
        if p.d.stream then i.stream=true end
        if p.d.roster then table.insert(i.cleanup,w.GameEvents.Acquire()) end
    end
    if not frame then frame=CreateFrame("Frame") end
    for id,keys in pairs(i.claims) do
        owners[id]=owners[id] or {}
        for k in pairs(keys) do owners[id][k]=i.id end
    end
    for _,first in ipairs({true,false}) do
        for _,p in ipairs(plan.events) do
            if (not not p.d.initial)==first then
                local stop=p.d.subscribe(p,function(payload,route) enqueue(i,p,payload,route) end,i.activation)
                if stop then table.insert(i.cleanup,stop) end
            end
        end
    end
    live[i.id]=i
end
function A.Pause()
    w.Views.Pause()
    for _,i in pairs(live) do release(i) end
    failed={}
end
function A.Sync(idx)
    idx=idx or w.Model.index(w.Project.Get())
    w.State.Sync(idx)
    w.Views.Sync(idx)
    for id,record in pairs(losses) do
        local c=idx.components[id]
        if not c or record.graph~=c.properties.graphId or not R.IsSceneLoaded(record.scene) then losses[id]=nil end
    end
    if w.Editor and w.Editor.open then return end
    for _,i in pairs(live) do
        local g=idx.project.graphs[i.graph]
        local keep=g and idx.components[i.id] and idx.components[i.id].properties.graphId==i.graph and i.version==g.generation
        for id,gen in pairs(i.dependencies) do if R.Generation(id)~=gen then keep=false end end
        for target,fields in pairs(i.claims) do
            if (fields.Visible or fields.Scroll) and not safePanel(idx,target) then keep=false end
        end
        if not keep then release(i) end
    end
    failed={}
    for _,scene in ipairs(idx.project.scenes) do
        for _,obj in ipairs(idx.order[scene.id]) do
            for _,c in ipairs(obj.components) do
                if c.type=="Behavior" and R.Generation(c.id) and not live[c.id] and c.properties.graphId~="" then
                    generation=generation+1
                    local i={id=c.id,object=obj.id,scene=scene.id,graph=c.properties.graphId,activation=generation,
                        claims={},dependencies={[c.id]=R.Generation(c.id)},cleanup={},queue={},size=0,head=0,drops={},latest={},waiting=0,values={},trace={},
                        errors=0,streak=0,over=0,calls=0,total=0}
                    if losses[c.id] then i.drops=losses[c.id].drops end
                    losses[c.id]={scene=i.scene,graph=i.graph,drops=i.drops}
                    local ok,err=pcall(start,idx,obj,i)
                    if not ok then release(i) failed[c.id]=i.graph.." "..tostring(err) end
                end
            end
        end
    end
end
function A.RequestScene(activation)
    for _,i in pairs(live) do if i.activation==activation then return i.scene end end
end
function A.Stats()
    local s={instances=0,owners=0,pending=0,subscriptions=0,trace=0,handlers=(#ready>0 or #delayed>0) and 1 or 0}
    for _,i in pairs(live) do
        s.instances=s.instances+1
        s.pending=s.pending+i.size+i.waiting
        s.trace=s.trace+#i.trace
        s.subscriptions=s.subscriptions+#i.cleanup
    end
    for _,keys in pairs(owners) do for _ in pairs(keys) do s.owners=s.owners+1 end end
    return s
end
function A.Inspect(id)
    local i=live[id]
    if not i then return nil,failed[id] or "Inactive" end
    return w.Model.copy({activation=i.activation,graph=i.graph,object=i.object,scene=i.scene,errors=i.errors,
        error=i.error,over=i.over,values=i.values,trace=i.trace,calls=i.calls,total=i.total,claims=i.claims,
        drops=i.drops,pending=i.size+i.waiting,subscriptions=#i.cleanup,muted=i.muted})
end
function A.Report(id)
    local s,d=A.Stats(),w.GameData.Stats()
    local lines={("instances=%d pending=%d owners=%d subs=%d watchers=%d"):format(
        s.instances,s.pending,s.owners,s.subscriptions,d.observations)}
    local data=w.Project.Get()
    table.insert(lines,w.GameEvents.Report())
    if id then w.State.Report(lines,data,id) end
    for k,v in pairs(failed) do if not id or k==id then table.insert(lines,k.." Error "..v) end end
    for k,i in pairs(live) do
        if not id or k==id then
            table.insert(lines,("%s #%d graph=%s self=%s calls=%d ops=%d errors=%d overflow=%d subs=%d %s"):format(
                k,i.activation,i.graph,i.object,i.calls,i.total,i.errors,i.over,#i.cleanup,i.muted and "Error muted" or i.streak>0 and "Error" or "Running"))
            for key,n in pairs(i.drops) do table.insert(lines,"INCOMPLETE "..key.." dropped="..n) end
            if id then
                w.State.Report(lines,data,i.scene)
            end
            if i.error then table.insert(lines,i.error) end
            if id then
                for target,keys in pairs(i.claims) do
                    for field in pairs(keys) do table.insert(lines,"owns "..target.."."..field) end
                end
                if watch and watch.id==k then
                    for _,name in ipairs(watch.order) do table.insert(lines,name.." "..watch.ports[name]) end
                end
                for port,value in pairs(i.values) do table.insert(lines,port.." = "..value) end
                for _,v in ipairs(i.trace) do table.insert(lines,v) end
            end
        end
    end
    for _,scene in ipairs(data and data.scenes or {}) do
        for _,obj in ipairs(scene.objects) do
            for _,c in ipairs(obj.components) do
                if c.type=="Behavior" and not live[c.id] and not failed[c.id] and (not id or id==c.id) then
                    table.insert(lines,c.id.." Disabled • "..obj.name.." • "..c.properties.graphId)
                end
            end
        end
    end
    return table.concat(lines,"\n")
end
