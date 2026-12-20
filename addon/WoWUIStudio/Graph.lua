local w=WoWUIStudio
local G={types={},defs={},events={},maxNodes=128,maxEdges=384}
w.Graph=G
local copy=w.Model.copy
local function number(v) return type(v)=="number" and math.abs(v)<math.huge end
local function stringValue(v) return type(v)=="string" and #v<=256 end
function G.Type(key,default,check)
    assert(not G.types[key])
    G.types[key]={default=default,check=check}
end
G.Type("Number",0,number)
G.Type("Boolean",false,function(v) return type(v)=="boolean" end)
G.Type("String","",stringValue)
G.Type("Color",{1,1,1,1},function(v)
    if type(v)~="table" then return false end
    for i=1,4 do if not number(v[i]) or v[i]<0 or v[i]>1 then return false end end
    for k in pairs(v) do if not number(k) or k%1~=0 or k<1 or k>4 then return false end end
    return true
end)
G.Type("SpellID",1,function(v) return number(v) and v%1==0 and v>0 and v<=2147483647 end)
for _,kind in ipairs({"ObjectRef","ComponentRef"}) do
    G.Type(kind,"self",function(v) return stringValue(v) and v~="" end)
end
G.Type("Exec",nil,function() return false end)
function G.Register(key,d)
    assert(not G.defs[key])
    d.key,d.version,d.inputs,d.outputs,d.fields=key,d.version or 1,d.inputs or {},d.outputs or {},d.fields or {}
    local modes=(d.subscribe and 1 or 0)+(d.run and 1 or 0)+(d.evaluate and 1 or 0)
    assert(modes==1 and (not d.writes or d.run),"invalid capability "..key)
    for _,ports in ipairs({d.inputs,d.outputs}) do
        for _,kind in pairs(ports) do assert(G.types[kind],"unknown port type "..kind) end
    end
    for k,f in pairs(d.fields) do
        assert(G.types[f.type] and f.type~="Exec","invalid config field "..k)
        if d.literal and d.literal[k] then assert(d.inputs[k]==f.type,"invalid literal "..k) end
    end
    d.hint=d.hint or d.category.." / "..key
    if d.subscribe then G.events[key]=d end
    G.defs[key]=d
end
function G.Find(g,id)
    for _,n in ipairs(g.nodes) do if n.id==id then return n end end
end
local function config(d,values)
    local c={}
    for k,f in pairs(d.fields) do
        local v=f.default
        if v==nil then v=G.types[f.type].default end
        c[k]=copy(v)
    end
    for k,v in pairs(values or {}) do c[k]=copy(v) end
    return c
end
G.Config=config
local function validate(d,c)
    for k in pairs(c) do assert(d.fields[k],"unknown "..k) end
    for k,f in pairs(d.fields) do
        assert(G.types[f.type].check(c[k]),k.." expected "..f.type)
        if f.choices then
            local found
            for _,v in ipairs(f.choices) do if v==c[k] then found=true end end
            assert(found,"invalid "..k)
        end
    end
    if d.check then d.check(c) end
end

G.ValidateConfig=validate
function G.Membership(g)
    local map={}
    for _,group in ipairs(g.groups or {}) do
        for _,id in ipairs(group.members) do map[id]=group end
    end
    return map
end
-- First validate the entire document. Then cut inactive paths, including
-- downstream effects whose only incoming execution was cut at the boundary.
local function active(g,full)
    local off,incoming={},{}
    for id,group in pairs(G.Membership(g)) do if not group.enabled then off[id]=true end end
    for _,e in ipairs(g.edges) do
        if full.byId[e.from].d.outputs[e.out]=="Exec" then
            incoming[e.to]=incoming[e.to] or {}
            table.insert(incoming[e.to],e.from)
        end
    end
    local function blocked(id)
        if off[id]~=nil then return off[id] end
        off[id]=incoming[id]~=nil
        for _,src in ipairs(incoming[id] or {}) do
            if not blocked(src) then off[id]=false break end
        end
        return off[id]
    end
    local doc={id=g.id,variables=g.variables,nodes={},edges={}}
    for id in pairs(off) do if full.byId[id].d.subscribe then doc.filtered=true end end
    for _,n in ipairs(g.nodes) do if not blocked(n.id) then table.insert(doc.nodes,n) end end
    for _,e in ipairs(g.edges) do
        if not off[e.from] and not off[e.to] then table.insert(doc.edges,e) end
    end
    return doc
end

-- Structural validation also runs for drafts. Reachability and required inputs are launch checks.
local function compile(g,draft,project)
    assert(#g.nodes<=G.maxNodes and #g.edges<=G.maxEdges,"graph size limit")
    if not draft and g.groups and #g.groups>0 then
        local full=compile(g,true,project)
        for _,p in ipairs(full.list) do assert(p.d,p.id.." unsupported") end
        g=active(g,full)
    end
    local plan={byId={},list={},events={}}
    local at="graph"
    local function check()
        for _,n in ipairs(g.nodes) do
            at=n.id
            local d=G.defs[n.type]
            if not d or n.version~=d.version then
                assert(draft,"unsupported "..tostring(n.type).." v"..tostring(n.version))
                d=nil
            end
            if d and d.resolve then
                project=project or w.Project.Get()
                d=w.State.Resolve(project,g,n)
            end
            if d and not draft then
                assert(n.enabled~=false,"disabled node")
                validate(d,n.config)
            end
            local p={id=n.id,d=d,c=n.config,data={},exec={},next={},roots={}}
            plan.byId[n.id]=p
            table.insert(plan.list,p)
            if d and d.subscribe then table.insert(plan.events,p) end
        end
        for _,e in ipairs(g.edges) do
            at=e.id
            local a,b=plan.byId[e.from],plan.byId[e.to]
            assert(a and b and a~=b,"dangling or self edge")
            if a.d and b.d then
                local t=a.d.outputs[e.out]
                assert(t and t==b.d.inputs[e.input],"incompatible "..a.id.."."..e.out.." → "..b.id.."."..e.input)
                if t=="Exec" then
                    assert(not a.exec[e.out],"occupied output")
                    a.exec[e.out]=b
                else
                    assert(not b.data[e.input],"occupied input")
                    b.data[e.input]={node=a,port=e.out}
                end
                table.insert(a.next,b)
            end
        end
        local sorted={}
        local function visit(p)
            at=p.id
            assert(not p.visiting,"cycle")
            if p.done then return end
            p.visiting=true
            for _,child in ipairs(p.next) do visit(child) end
            p.done,p.visiting=true,nil
            table.insert(sorted,p)
        end
        for _,p in ipairs(plan.list) do visit(p) end
        for i=#sorted,1,-1 do
            local p=sorted[i]
            if p.d and p.d.subscribe then p.roots[p.id]=true end
            for _,dest in pairs(p.exec) do
                for root in pairs(p.roots) do dest.roots[root]=true end
            end
        end
        -- Track loop context independently of event roots, including converging exec paths.
        local seen={}
        local function scope(p,loop)
            if not p then return end
            local key=p.id.."@"..(loop and loop.id or "")
            if seen[key] then return end
            seen[key]=true
            for _,edge in pairs(p.data) do
                if edge.node.d.loop then assert(edge.node==loop,"ForEach body scope")
                else scope(edge.node,loop) end
            end
            if p.d and p.d.loop then
                assert(not loop,"nested ForEach")
                scope(p.exec.body,p)
                scope(p.exec.done)
            elseif p.d and not p.d.subscribe then
                for _,child in pairs(p.exec) do scope(child,loop) end
            end
        end
        for _,p in ipairs(plan.list) do
            if p.d and p.d.loop then scope(p) end
        end
        for _,p in ipairs(plan.events) do scope(p.exec.exec) end
        -- Propagate all consuming event contexts backwards through pure dependencies.
        for _,p in ipairs(sorted) do
            at=p.id
            for k,link in pairs(p.data) do
                for root in pairs(p.roots) do
                    assert(not link.node.d.subscribe or root==link.node.id,"event scope "..k)
                    link.node.roots[root]=true
                end
            end
            if not draft then
                if p.d.clickOnly then
                    for root in pairs(p.roots) do
                        assert(plan.byId[root].d.key=="Click","Preview • только Click")
                    end
                end
                for k,t in pairs(p.d.inputs) do
                    if t=="Exec" then assert(next(p.roots),"disconnected Exec")
                    else assert(p.data[k] or p.d.literal and p.d.literal[k],"missing "..k) end
                end
            end
        end
        if not draft and not g.filtered then assert(#plan.events>0,"missing event") end
    end
    local ok,err=pcall(check)
    if not ok then error(at.." • "..tostring(err),0) end
    return plan
end
function G.ValidateDraft(g,project) compile(g,true,project) end
function G.Compile(g,project)
    local ok,p=pcall(compile,g,false,project)
    if ok then return p end
    return nil,tostring(p)
end
-- Storage supplies the atomic edit closure. The compiler above needs no active project.
local edit=w.Storage and w.Storage.EditGraph
if w.Storage then w.Storage.EditGraph=nil end
function G.Declare(fn)
    return edit(nil,function(_,alloc,_,idx)
        assert(w.Editor.open,"Только Edit")
        local data=idx.project
        local result=fn(data,alloc)
        w.State.Validate(data)
        return result
    end)
end
local function nameOf(name)
    assert(stringValue(name) and name:find("%S"),"Введите имя")
    return name
end
function G.Create(name)
    return edit(nil,function(_,allocate,graphs)
        local id=allocate()
        graphs[id]={id=id,name=nameOf(name),generation=1,variables={},nodes={},edges={}}
        return id
    end)
end
function G.Rename(id,name) return edit(id,function(g) g.name=nameOf(name) end,true) end
function G.Delete(id)
    return edit(id,function(_,_,graphs,idx)
        for _,c in pairs(idx.components) do
            assert(c.type~="Behavior" or c.properties.graphId~=id,"Использует "..c.id)
        end
        graphs[id]=nil
    end)
end
local function position(x,y)
    assert(number(x) and number(y) and math.abs(x)<=100000 and math.abs(y)<=100000,"position limit")
    return {x=x,y=y}
end
function G.Move(id,node,x,y)
    return edit(id,function(g) assert(G.Find(g,node)).position=position(x,y) end,true)
end
function G.View(id,x,y,z)
    return edit(id,function(g)
        assert(number(z) and z>=.005 and z<=1.5)
        g.view=position(x,y)
        g.view.zoom=z
    end,true)
end
local function connect(g,allocate,a,out,b,input,replace,project)
    local src,dst=assert(G.Find(g,a)),assert(G.Find(g,b))
    local def=assert(G.defs[src.type])
    if def.resolve then def=w.State.Resolve(project,g,src) end
    assert(def.version==src.version and assert(G.defs[dst.type]).version==dst.version,"unsupported")
    for i=#g.edges,1,-1 do
        local e=g.edges[i]
        if e.to==b and e.input==input then
            assert(e.from~=a or e.out~=out,"duplicate edge")
            if replace and def.outputs[out]~="Exec" then table.remove(g.edges,i) end
        end
    end
    local id=allocate()
    table.insert(g.edges,{id=id,from=a,out=out,to=b,input=input})
    compile(g,true,project)
    return id
end
function G.Link(id,a,out,b,input,replace)
    return edit(id,function(g,alloc,_,idx) return connect(g,alloc,a,out,b,input,replace,idx.project) end)
end
function G.Add(id,key,values,x,y,link)
    return edit(id,function(g,alloc,_,idx)
        local d=assert(G.defs[key],"unknown type")
        local c=config(d,values)
        validate(d,c)
        local n={id=alloc(),type=key,version=d.version,config=c,position=position(x or 0,y or 0)}
        assert(#g.nodes<G.maxNodes,"node limit")
        table.insert(g.nodes,n)
        if link and link.to then connect(g,alloc,n.id,link.out,link.to,link.input,true,idx.project)
        elseif link then connect(g,alloc,link.from,link.out,n.id,link.input,false,idx.project)
        elseif d.resolve then compile(g,true,idx.project) end
        return n.id
    end)
end
function G.Configure(id,node,patch)
    return edit(id,function(g,_,_,idx)
        local n=assert(G.Find(g,node))
        local d=assert(G.defs[n.type])
        assert(n.version==d.version,"unsupported version")
        for k,v in pairs(patch) do n.config[k]=copy(v) end
        validate(d,n.config)
        if d.resolve then compile(g,true,idx.project) end
    end)
end
local function exclude(g,ids)
    for i=#(g.groups or {}),1,-1 do
        local members=g.groups[i].members
        for j=#members,1,-1 do if ids[members[j]] then table.remove(members,j) end end
        if #members==0 then table.remove(g.groups,i) end
    end
end
function G.Batch(id,ids,dx,dy)
    return edit(id,function(g)
        assert(w.Editor.open and next(ids),"Выделите узлы в Edit")
        for key in pairs(ids) do
            local n=assert(G.Find(g,key))
            if dx then n.position=position(n.position.x+dx,n.position.y+dy) end
        end
        if dx then return end
        exclude(g,ids)
        for i=#g.nodes,1,-1 do if ids[g.nodes[i].id] then table.remove(g.nodes,i) end end
        for i=#g.edges,1,-1 do
            local e=g.edges[i]
            if ids[e.from] or ids[e.to] then table.remove(g.edges,i) end
        end
    end,dx~=nil)
end
function G.Group(id,action,key,value)
    return edit(id,function(g,alloc,_,idx)
        assert(w.Editor.open,"Только Edit")
        g.groups=g.groups or {}
        local group,index
        for i,item in ipairs(g.groups) do if item.id==key then group,index=item,i end end
        if action=="create" then
            group={id=alloc(),name=nameOf(key),members={},enabled=true}
            table.insert(g.groups,group)
        else assert(group,"Нет группы") end
        if action=="create" or action=="add" then
            for _,n in ipairs(g.nodes) do
                if value[n.id] then table.insert(group.members,n.id) end
            end
        elseif action=="exclude" then
            local ids={}
            for _,member in ipairs(group.members) do if value[member] then ids[member]=true end end
            exclude(g,ids)
        elseif action=="rename" then group.name=nameOf(value)
        elseif action=="ungroup" then table.remove(g.groups,index)
        elseif action=="toggle" then group.enabled=not group.enabled
        else error("Неизвестная операция") end
        if action=="toggle" and group.enabled or action=="ungroup" and not group.enabled or action=="exclude" and not group.enabled then
            assert(G.Compile(g,idx.project))
            w.GraphRuntime.CheckOwners(idx,id)
        end
        return group.id
    end,action=="rename" or action=="create")
end
function G.Remove(id,item)
    return edit(id,function(g)
        exclude(g,{[item]=true})
        local found
        for i,n in ipairs(g.nodes) do if n.id==item then table.remove(g.nodes,i) found=true break end end
        for i=#g.edges,1,-1 do
            local e=g.edges[i]
            if e.from==item or e.to==item or e.id==item then table.remove(g.edges,i) found=true end
        end
        assert(found,"unknown ID")
    end)
end

-- Import a document into an empty graph in one validated Project transaction.
function G.Populate(id,nodes,edges)
    return edit(id,function(g,alloc,_,idx)
        assert(#g.nodes==0 and #g.edges==0,"Graph must be empty")
        for i,n in ipairs(nodes) do
            local d=assert(G.defs[n.type],n.type)
            local c=config(d,n.config)
            validate(d,c)
            g.nodes[i]={id=alloc(),type=n.type,version=d.version,config=c,position=position(n.x,n.y)}
        end
        for i,e in ipairs(edges) do
            g.edges[i]={id=alloc(),from=g.nodes[e[1]].id,out=e[2],to=g.nodes[e[3]].id,input=e[4]}
        end
        assert(G.Compile(g,idx.project))
    end)
end
