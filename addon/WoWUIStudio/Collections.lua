local w=WoWUIStudio
local G,S=w.Graph,w.State
local X,N,B,T="Exec","Number","Boolean","String"
local function field() return {type=T} end
local function define(key,d)
    d.category=key:match("^[^.]+")
    G.Register(key,d)
end
define("String.Concat",{inputs={a=T,b=T},outputs={value=T},evaluate=function(get)
    return {value=get("a")..get("b")}
end})
local function variable(d,data,g,c)
    local v,owner=S.Variable(data,g,c.var)
    S.Default(data,v.type)
    assert(v.version==1 and S.Check(data,v.type,v.default),"variable default")
    d.project,d.variable,d.owner={records=data.records},v,owner
    d.scope=owner==g.id and "Instance" or "Scene"
    d.collection,d.element,d.keyType=S.Parts(v.type)
    return v.type
end
define("Variable.Get",{fields={var=field()},resolve=function(d,...)
    d.outputs.value=variable(d,...)
end,evaluate=function(_,_,_,p) return {value=p.cell.value} end})
define("Variable.Changed",{fields={var=field()},latest=true,resolve=function(d,...)
    local t=variable(d,...)
    d.outputs={exec=X,version=N,count=N,varId=T,scope=T,present=B}
    if not d.collection then d.outputs.previous,d.outputs.value=t,t end
end,subscribe=function(p,emit)
    local listeners=p.cell.listeners
    listeners[emit]=true
    return function() listeners[emit]=nil end
end})
for _,key in ipairs({"Variable.Set","Variable.Reset","Map.Upsert","Map.Remove","Map.Clear",
    "List.Append","List.Remove","List.Clear"}) do
    local category,op=key:match("^(%w+)%.(%w+)$")
    define(key,{fields={var=field()},stateWrite=true,resolve=function(d,...)
        local t=variable(d,...)
        assert(category=="Variable" or category==d.collection,"collection type")
        d.inputs.enter,d.outputs.next=X,X
        if op=="Set" then d.inputs.value=t end
        if op=="Upsert" or op=="Append" then d.inputs.value=d.element end
        if op=="Upsert" or op=="Remove" then d.inputs.key=d.keyType or N end
    end,run=function(ctx,get,p)
        local value=get("value")
        if op=="Set" and p.d.collection then
            local cost=0
            for _ in pairs(value) do cost=cost+1 end
            ctx.work(cost*4)
        end
        S.Write(p,op,get("key"),value)
        return "next"
    end})
end
for _,op in ipairs({"Create","GetField","WithField"}) do
    local fields={kind=field()}
    if op~="Create" then fields.field=field() end
    define("Record."..op,{fields=fields,resolve=function(d,data,g,c)
        local r=assert(S.Record(data,c.kind),"record")
        d.default=S.Default(data,c.kind)
        d.project={records=data.records}
        d.outputs.value=c.kind
        if op~="Create" then
            local t=assert(r.fields[c.field],"field").type
            d.inputs.record=c.kind
            if op=="GetField" then d.outputs.value=t else d.inputs.value=t end
        end
    end,evaluate=function(get,c,_,p)
        if op=="Create" then return {value=p.d.default} end
        if op=="GetField" then return {value=get("record")[c.field]} end
        return {value=S.With(p.d.project,c.kind,get("record"),c.field,get("value"))}
    end})
end
local function typed(d,data,g,c)
    d.default=S.Default(data,c.kind)
    d.collection,d.element,d.keyType=S.Parts(c.kind)
end
define("Flow.Select",{fields={kind=field()},resolve=function(d,data,g,c)
    typed(d,data,g,c)
    d.inputs={condition=B,yes=c.kind,no=c.kind}
    d.outputs.value=c.kind
end,evaluate=function(get) return {value=get(get("condition") and "yes" or "no")} end})
for _,key in ipairs({"Map.HasKey","Map.Get","Map.Count","Map.Values","Map.Keys",
    "List.Get","List.Count","List.IsEmpty","List.Sort","List.SortByField","List.FilterByField","List.ForEach"}) do
    local category,op=key:match("^(%w+)%.(%w+)$")
    local loop=op=="ForEach"
    local fields={kind=field()}
    if op:find("Field") then fields.field=field() end
    if op:find("Sort") then fields.descending={type=B} end
    if op=="FilterByField" then fields.op={type=T,default="=",choices={"=",">","<"}} end
    local function resolve(d,data,g,c)
        typed(d,data,g,c)
        assert(d.collection==category,"expected "..category)
        local t=d.element
        d.inputs.source=c.kind
        if loop then
            d.inputs.enter=X
            d.outputs={body=X,item=t,index=N,done=X}
        elseif op=="Get" or op=="HasKey" then
            d.inputs[d.keyType and "key" or "index"]=d.keyType or N
            d.outputs.found=B
            if op=="Get" then d.outputs.value=t d.fallback=S.Default(data,t) end
        elseif op=="Count" then d.outputs.value=N
        elseif op=="IsEmpty" then d.outputs.value=B
        elseif category=="Map" then
            d.outputs.value="List<"..(op=="Keys" and d.keyType or t)..">"
        else
            if fields.field then t=assert(S.Record(data,t).fields[c.field],"field").type end
            assert(t==N or t==T or t==B,"Number/String/Boolean")
            if fields.op then
                assert(c.op=="=" or t==N,"only = for String / Boolean")
                d.inputs.compare=t
            end
            d.outputs.value=c.kind
        end
    end
    local function evaluate(get,c,ctx,p)
        local a=get("source")
        if op=="Get" or op=="HasKey" then
            local k=get(p.d.keyType and "key" or "index")
            if not p.d.keyType then assert(k%1==0 and k>=1,"List index starts at 1") end
            if a[k]==nil then return {found=false,value=p.d.fallback} end
            return {found=true,value=a[k]}
        elseif op=="Count" then
            if category=="List" then return {value=#a} end
            local owner=p.data and p.data.source.node.cell
            if owner and owner.value==a then return {value=owner.count} end
            local n=0
            for _ in pairs(a) do n=n+1 end
            ctx.work(n)
            return {value=n}
        elseif op=="IsEmpty" then return {value=#a==0} end
        local out={}
        if category=="Map" then
            local keys=S.Keys(a)
            ctx.work(#keys*10)
            if op=="Keys" then return {value=keys} end
            for i,k in ipairs(keys) do out[i]=a[k] end
        elseif op=="FilterByField" then
            ctx.work(#a)
            local target=get("compare")
            for _,r in ipairs(a) do
                local v=r[c.field]
                if c.op=="=" and v==target or c.op==">" and v>target or c.op=="<" and v<target then
                    out[#out+1]=r
                end
            end
        else
            ctx.work(#a*10)
            local order={}
            for i=1,#a do order[i]=i end
            local function at(i)
                local v=a[i]
                if c.field then v=v[c.field] end
                if type(v)=="boolean" then return v and 1 or 0 end
                return v
            end
            table.sort(order,function(i,j)
                local x,y=at(i),at(j)
                if x==y then return i<j end
                if c.descending then return x>y end
                return x<y
            end)
            for i,index in ipairs(order) do out[i]=a[index] end
        end
        return {value=out}
    end
    local spec={fields=fields,resolve=resolve,loop=loop}
    if loop then
        spec.run=function(ctx,get,p)
            local a=get("source")
            assert(#a<=64,"ForEach limit 64")
            local snapshot={}
            for i,v in ipairs(a) do snapshot[i]=v end
            return "done",nil,snapshot
        end
    else spec.evaluate=evaluate end
    define(key,spec)
end
