local w=WoWUIStudio
local G,B,D=w.Graph,w.Bindings,w.GameData
local N,T,S,C,X="Number","Boolean","String","Color","Exec"
local register=G.Register
G.Type("AssetID","solid",function(v)
    return G.types.String.check(v) and w.Assets.Resolve({sourceType="asset",assetId=v})
end)
w.Builtins.define("Behavior",{graphId=w.Builtins.field("Graph","")},function() return {} end)

local function pure(key,category,inputs,kind,fn,fields)
    register(key,{category=category,inputs=inputs,outputs={value=kind},fields=fields,
        evaluate=function(get,c) return {value=fn(get,c)} end})
end
local function effect(key,d)
    d.inputs=d.inputs or {}
    d.inputs.enter=X
    d.outputs=d.outputs or {next=X}
    register(key,d)
end
local function equal(a,b)
    if type(a)~="table" then return a==b end
    for i=1,4 do if a[i]~=b[i] then return false end end
    return true
end
for _,kind in ipairs({N,T,S,C,"SpellID","AssetID"}) do
    pure(kind,"Constants",{},kind,function(_,c) return c.value end,{value={type=kind}})
    for _,op in ipairs({"Equal","NotEqual"}) do
        pure(op.."."..kind,"Comparison",{a=kind,b=kind},T,function(get)
            return equal(get("a"),get("b"))==(op=="Equal")
        end)
    end
    pure("Select."..kind,"Flow",{condition=T,yes=kind,no=kind},kind,function(get)
        return get(get("condition") and "yes" or "no")
    end)
    effect("Log."..kind,{category="Debug",inputs={value=kind},run=function(ctx,get)
        ctx.log(B.Describe(get("value")))
        return "next"
    end})
end
for op,fn in pairs({
    Add=function(a,b) return a+b end, Subtract=function(a,b) return a-b end,
    Multiply=function(a,b) return a*b end, Divide=function(a,b) assert(b~=0,"divide by zero") return a/b end,
    Min=math.min,Max=math.max,Greater=function(a,b) return a>b end,Less=function(a,b) return a<b end,
    GreaterOrEqual=function(a,b) return a>=b end,LessOrEqual=function(a,b) return a<=b end
}) do
    local compare=op:find("Greater") or op:find("Less")
    pure(op,compare and "Comparison" or "Math",{a=N,b=N},compare and T or N,function(get)
        return fn(get("a"),get("b"))
    end)
end
pure("Clamp","Math",{value=N,min=N,max=N},N,function(get)
    local lo,hi=get("min"),get("max")
    assert(lo<=hi,"invalid clamp")
    return math.max(lo,math.min(hi,get("value")))
end)
pure("AND","Logic",{a=T,b=T},T,function(get) return get("a") and get("b") end)
pure("OR","Logic",{a=T,b=T},T,function(get) return get("a") or get("b") end)
pure("NOT","Logic",{value=T},T,function(get) return not get("value") end)
for key,t in pairs({NumberText=S,BooleanText=S,BooleanColor=C}) do
    local from=key=="NumberText" and N or T
    local fields={}
    for k,v in pairs(B.Default(key)) do
        if k~="type" then
            fields[k]={type=k=="precision" and N or t,default=v,choices=k=="precision" and {0,1,2,3} or nil}
        end
    end
    local function convert(get,c)
        local params=w.Model.copy(c)
        params.type=key
        return B.Convert(params,get("value"))
    end
    pure(key,"Convert",{value=from},t,convert,fields)
    G.defs[key].check=function(c) convert(function() return G.types[from].default end,c) end
end
effect("Branch",{category="Flow",inputs={condition=T},outputs={yes=X,no=X},
    run=function(_,get) return get("condition") and "yes" or "no" end})
effect("Sequence",{category="Flow",outputs={first=X,second=X},
    run=function() return "first","second" end})
register("Start",{category="Events",outputs={exec=X},initial=true,subscribe=function(_,emit) emit({}) end})

local types={number=N,boolean=T,string=S,color=C}
for _,source in ipairs(D.List()) do
    local kind=types[source.type]
    local fields={fallback={type=kind},useFallback={type=T}}
    for k,f in pairs(source.params) do
        fields[k]={type=f.choices and S or "SpellID",choices=f.choices,default=f.choices and f.choices[1] or nil}
    end
    local function params(c)
        local p={}
        for k in pairs(source.params) do p[k]=c[k] end
        return p
    end
    local function sample(c,v,state)
        if state~="Active" and c.useFallback then v=c.fallback end
        return {value=v,available=state=="Active",status=state}
    end
    local function sourceDef(event)
        local d={fields=fields,category=event and "Events" or "Game Data",hint=source.description,
            outputs={value=kind,available=T,status=S},check=function(c) assert(D.Normalize(source.key,params(c))) end}
        if event then
            d.outputs.exec=X
            d.subscribe=function(p,emit)
                local token=assert(D.Subscribe(source.key,params(p.c),function(v,state) emit(sample(p.c,v,state)) end))
                return function() D.Unsubscribe(token) end
            end
        else
            d.evaluate=function(_,c,ctx) return sample(c,ctx.read(source.key,params(c))) end
        end
        register((event and "Watch." or "Read.")..source.key,d)
    end
    sourceDef(true)
    sourceDef(false)
end

local function target(kind)
    return {target={type="ComponentRef",component=kind}}
end
-- Button offers one ordinary listener. Share it across graph event adapters.
local hubs={}
local function subscribeClick(p,emit)
    local id=p.target
    local hub=hubs[id]
    if not hub then
        hub={}
        hub.stop=assert(w.Runtime.SubscribeClick(id,function(object,mouse,route)
            for _,send in ipairs(hub) do send({object=object,mouse=mouse},route) end
        end))
        hubs[id]=hub
    end
    table.insert(hub,emit)
    return function()
        for i,send in ipairs(hub) do if send==emit then table.remove(hub,i) break end end
        if #hub==0 then hub.stop() hubs[id]=nil end
    end
end
register("Click",{category="Events",fields=target("Button"),outputs={exec=X,mouse=S,object="ObjectRef"},
    subscribe=subscribeClick})
for kind,keys in pairs({Text={"text","color"},Texture={"color"},Shape={"fillColor"},ProgressBar={"min","max","value","fillColor"}}) do
    for _,k in ipairs(keys) do
        local t=k=="text" and S or (k=="color" or k=="fillColor") and C or N
        register("Get."..kind.."."..k,{category="Components",fields=target(kind),outputs={value=t},
            evaluate=function(_,_,_,p)
                local state,v=B.Status(p.target,k)
                assert(state~="Error" and state~="Inactive",state)
                return {value=v}
            end})
        effect("Set."..kind.."."..k,{category="Components",fields=target(kind),writes={k},inputs={value=t},
            run=function(_,get,p)
                B.Override(p.target,{[k]=get("value")})
                return "next"
            end})
    end
end
effect("Set.Progress",{category="Components",fields=target("ProgressBar"),writes={"min","max","value"},
    inputs={min=N,max=N,value=N},run=function(_,get,p)
        local values={min=get("min"),max=get("max"),value=get("value")}
        B.Override(p.target,values)
        return "next"
    end})
