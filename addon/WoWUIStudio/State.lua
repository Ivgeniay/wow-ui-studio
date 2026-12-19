local w=WoWUIStudio
local G=w.Graph
local function copy(v) return w.Model.copy(v) end
local declare=G.Declare
G.Declare=nil
local S={limit=512,builtins={}}
w.State=S

-- Canonical descriptors contain stable IDs, never display names.
function S.Parts(t)
    local k,v=t:match("^Map<(%a+),([%w%-]+)>$")
    if k then return "Map",v,k end
    v=t:match("^List<([%w%-]+)>$")
    if v then return "List",v end
    return nil,t
end
function S.Record(data,id) return data.records[id] or S.builtins[id] end
function S.Label(data,t)
    local kind,v,k=S.Parts(t)
    local r=S.Record(data,v)
    local name=r and r.name or v
    if kind then return kind.."<"..(k and k..", " or "")..name..">" end
    return name
end
local function build(data,t,depth,budget)
    budget.n=budget.n+1
    assert(depth<=6 and budget.n<=128,"record depth / size")
    if G.types[t] and t~="Exec" then return copy(G.types[t].default) end
    local r=assert(S.Record(data,t),"unknown type "..t)
    assert(r.version==1,"unsupported record version")
    local value={}
    for id,f in pairs(r.fields) do
        assert(f.version==1,"unsupported field version")
        value[id]=build(data,f.type,depth+1,budget)
        if f.default~=nil then
            assert(G.types[f.type] and G.types[f.type].check(f.default),"invalid default "..f.name)
            value[id]=copy(f.default)
        end
    end
    return value
end
function S.Default(data,t)
    local kind,v,k=S.Parts(t)
    assert(not k or k=="String" or k=="Number","invalid Map key")
    local value=build(data,v,0,{n=0})
    if kind then return {} end
    return value
end
local function valid(data,t,v,depth)
    if G.types[t] then return not not G.types[t].check(v) end
    local r=S.Record(data,t)
    if not r or depth>6 or type(v)~="table" or getmetatable(v) then return false end
    for id in pairs(v) do if not r.fields[id] then return false end end
    for id,f in pairs(r.fields) do if not valid(data,f.type,v[id],depth+1) then return false end end
    return true
end
function S.Check(data,t,v)
    if not pcall(S.Default,data,t) then return false end
    local kind,element,key=S.Parts(t)
    if not kind then return valid(data,t,v,0) end
    if type(v)~="table" or getmetatable(v) then return false end
    local n=0
    for k,item in pairs(v) do
        n=n+1
        if n>S.limit or not valid(data,element,item,0) then return false end
        if key then
            if not G.types[key] or not G.types[key].check(k) then return false end
        elseif type(k)~="number" or k%1~=0 or k<1 or k>#v then return false end
    end
    return key~=nil or n==#v
end
function S.GetField(data,t,r,id)
    assert(S.Record(data,t).fields[id] and valid(data,t,r,0),"invalid field")
    return copy(r[id])
end
function S.With(data,t,r,id,value)
    local f=assert(S.Record(data,t).fields[id])
    assert(valid(data,t,r,0) and valid(data,f.type,value,0),"invalid field")
    local result=copy(r)
    result[id]=copy(value)
    return result
end
local function owner(data,id)
    for _,s in ipairs(data.scenes) do if s.id==id then return s end end
    return assert(data.graphs[id],"unknown scope")
end
function S.Variable(data,g,id)
    if g.variables[id] then return g.variables[id],g.id end
    for _,s in ipairs(data.scenes) do if s.variables[id] then return s.variables[id],s.id end end
    error("unknown variable "..tostring(id))
end
local function names(items)
    local seen,n={},0
    for _,item in pairs(items) do
        n=n+1
        assert(n<=64 and item.version==1,"declaration limit / version")
        assert(type(item.name)=="string" and item.name:find("%S") and #item.name<=64 and not seen[item.name],"Проверьте имя / дубликат")
        seen[item.name]=true
    end
end
function S.Resolve(data,g,n)
    local d=G.defs[n.type]
    if not d or not d.resolve or d.version~=n.version then return d end
    local result=setmetatable({inputs={},outputs={}}, {__index=d})
    d.resolve(result,data,g,n.config)
    return result
end
function S.Validate(data)
    names(data.records)
    for id,r in pairs(data.records) do
        assert(not G.types[r.name] and not S.builtins[r.name],"Имя встроенного типа")
        names(r.fields)
        S.Default(data,id)
    end
    local function variables(o)
        names(o.variables)
        for _,v in pairs(o.variables) do
            S.Default(data,v.type)
            assert(S.Check(data,v.type,v.default),"invalid default "..v.name)
            assert(not S.Parts(v.type) or not next(v.default),"empty collection default required")
        end
    end
    for _,s in ipairs(data.scenes) do variables(s) end
    for _,g in pairs(data.graphs) do
        variables(g)
        for _,n in ipairs(g.nodes) do S.Resolve(data,g,n) end
    end
end
function S.Usage(data,id)
    local refs={}
    local function use(t,ref)
        if type(t)~="string" then return end
        local _,v=S.Parts(t)
        if v==id then refs[#refs+1]=ref end
    end
    for _,r in pairs(data.records) do for _,f in pairs(r.fields) do use(f.type,f.id) end end
    local function vars(o) for _,v in pairs(o.variables) do use(v.type,v.id) end end
    for _,s in ipairs(data.scenes) do vars(s) end
    for _,g in pairs(data.graphs) do
        vars(g)
        for _,n in ipairs(g.nodes) do
            for _,k in ipairs({"var","kind","field"}) do use(n.config[k],n.id) end
        end
    end
    for _,t in pairs(data.templates) do use(t.itemType,t.id) end
    return refs
end
function S.Edit(action,parent,id,name,t,default)
    return declare(function(data,alloc)
        local r=data.records[parent]
        local items=not parent and data.records or r and r.fields or owner(data,parent).variables
        if action=="rename" then assert(items[id]).name=name return id end
        assert(action=="add" or action=="delete")
        local function unused(key)
            local refs=S.Usage(data,key)
            assert(#refs==0,"Использует "..table.concat(refs,", "))
        end
        if r then unused(parent) end
        if action=="delete" then
            unused(id)
            assert(items[id])
            items[id]=nil
            return true
        end
        id=alloc()
        local item={id=id,name=name,version=1,type=t}
        if not parent then item.fields={}
        elseif r then
            assert(not S.Parts(t),"nested collection")
            if default~=nil then assert(G.types[t],"nested default is derived") end
            if G.types[t] then
                if default==nil then default=S.Default(data,t) end
                item.default=copy(default)
            end
        else
            if default==nil then default=S.Default(data,t) end
            item.default=copy(default)
        end
        items[id]=item
        return id
    end)
end

-- Owned cells survive execution plan replacement. No frames or component instances.
local scopes={}
function S.Checkpoint()
    local before=scopes
    return function() scopes=before end
end
function S.Sync(idx)
    local keep={}
    local function ensure(id,o)
        if not next(o.variables) then return end
        local old=scopes[id]
        local cells={owner=o.id,vars={}}
        for key,v in pairs(o.variables) do
            local ok=pcall(function()
                S.Default(idx.project,v.type)
                assert(v.version==1 and S.Check(idx.project,v.type,v.default))
                assert(not S.Parts(v.type) or not next(v.default))
            end)
            if ok then
                local c=old and old.owner==o.id and old.vars[key]
                if not c or c.type~=v.type then
                    c={type=v.type,value=copy(v.default),version=0,listeners={},count=0}
                end
                cells.vars[key]=c
            end
        end
        keep[id]=cells
    end
    for _,s in ipairs(idx.project.scenes) do
        if w.Runtime.IsSceneLoaded(s.id) then
            ensure(s.id,s)
            for _,o in ipairs(s.objects) do
                for _,c in ipairs(o.components) do
                    local g=c.type=="Behavior" and idx.project.graphs[c.properties.graphId]
                    if g then ensure(c.id,g) end
                end
            end
        end
    end
    scopes=keep
end
local function cell(scope,id)
    return scopes[scope] and scopes[scope].vars[id]
end
function S.Bind(p,scope)
    p.cell=assert(cell(scope,p.c.var),"state unavailable")
end
function S.Listen(scope,id,fn)
    local c=assert(cell(scope,id),"Scene List unavailable")
    c.listeners[fn]=true
    return function() c.listeners[fn]=nil end
end
function S.Read(scope,id)
    local c=cell(scope,id)
    if not c then return end
    if S.Parts(c.type) then
        local snapshot={}
        for k,v in pairs(c.value) do snapshot[k]=copy(v) end
        return snapshot,c.version
    end
    return copy(c.value),c.version
end
function S.Stats()
    local n,c=0,0
    for _,o in pairs(scopes) do n=n+1 for _ in pairs(o.vars) do c=c+1 end end
    return n,c
end
local function equal(a,b)
    if a==b then return true end
    if type(a)~="table" or type(b)~="table" then return false end
    for k,v in pairs(a) do if not equal(v,b[k]) then return false end end
    for k in pairs(b) do if a[k]==nil then return false end end
    return true
end
function S.Write(p,op,key,value)
    local c,d=p.cell,p.d
    local old=c.value
    if op=="Set" or op=="Reset" or op=="Clear" then
        if op~="Set" then value=d.variable.default end
        assert(S.Check(d.project,c.type,value),"assignment type")
        if equal(old,value) then return end
        if d.collection then
            local new,n={},0
            for k,v in pairs(value) do new[k]=copy(v) n=n+1 end
            c.value,c.count=new,n
        else c.value=copy(value) end
    else
        if op=="Append" then key=c.count+1 end
        if d.collection=="List" then
            assert(G.types.Number.check(key) and key%1==0 and key>=1 and
                (op=="Append" or key<=c.count),"List index 1..Count")
        else assert(G.types[d.keyType].check(key),"Map key") end
        if op=="Remove" then
            if old[key]==nil then return end
            if d.collection=="List" then table.remove(old,key) else old[key]=nil end
            c.count=c.count-1
        else
            assert(valid(d.project,d.element,value,0),"element type")
            if equal(old[key],value) then return end
            local adding=old[key]==nil
            assert(not adding or c.count<S.limit,"collection limit")
            old[key]=copy(value)
            if adding then c.count=c.count+1 end
        end
    end
    c.version=c.version+1
    if next(c.listeners) then
        local payload={version=c.version,count=c.count,varId=p.c.var,scope=d.scope,present=true}
        if not d.collection then payload.previous,payload.value=old,c.value end
        for send in pairs(c.listeners) do send(payload) end
    end
end
function S.Keys(t)
    local keys={}
    for k in pairs(t) do keys[#keys+1]=k end
    table.sort(keys)
    return keys
end
function S.Report(lines,data,id)
    local o=scopes[id]
    if not o then return end
    local function show(t,v)
        local r=S.Record(data,t)
        if not r then return w.Bindings.Describe(v) end
        local a={}
        for k,f in pairs(r.fields) do a[#a+1]=f.name.."="..show(f.type,v[k]) end
        return "{"..table.concat(a,", "):sub(1,400).."}"
    end
    for k,c in pairs(o.vars) do
        local v=owner(data,o.owner).variables[k]
        local kind,t=S.Parts(c.type)
        lines[#lines+1]=id.." "..v.name.." "..S.Label(data,c.type).." v"..c.version.." "..(kind and "count="..c.count or show(t,c.value))
        if kind then
            for i,key in ipairs(S.Keys(c.value)) do
                if i>12 then lines[#lines+1]="…" break end
                lines[#lines+1]="  "..key.." = "..show(t,c.value[key])
            end
        end
    end
end
