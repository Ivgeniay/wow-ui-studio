-- Local, non-executable documents. No Project allocator, runtime or SavedVariables.
local w=WoWUIStudio
local G,S,E=w.Graph,w.State,w.Editor
local H={}
w.Help=H
local stats,rows="Map<String,SampleRow>","List<SampleRow>"
local row={version=1,name="Игрок",fields={
    Damage={version=1,name="Damage",type="Number",default=0},
    Name={version=1,name="Name",type="String",default="Аня"},
    Active={version=1,name="Active",type="Boolean",default=true}}}
local function document(source,context)
    local data={records=source and source.records or {SampleRow=row},scenes=source and source.scenes or {}}
    local g={id=context and context.id or "example",variables={},nodes={},edges={}}
    if context then for k,v in pairs(context.variables) do g.variables[k]=v end end
    local v={data=data,g=g,defs={},readOnly=true,wide=0,tall=0}
    function v.var(id,t)
        local k="example-"..id
        g.variables[k]={id=k,name=id,version=1,type=t,default=S.Default(data,t)}
        return {var=k}
    end
    function v.add(key,config,x,y)
        local def=assert(G.defs[key],key)
        local n={id="demo-"..(#g.nodes+1),type=key,version=def.version,config=G.Config(def,config),position={x=x,y=y}}
        table.insert(g.nodes,n)
        local d=S.Resolve(data,g,n)
        v.defs[n.id]=d
        v.wide=math.max(v.wide,x+200)
        v.tall=math.max(v.tall,y+31+math.max(#S.Keys(d.inputs),#S.Keys(d.outputs))*24)
        return n.id,d
    end
    function v.link(a,out,b,input)
        g.edges[#g.edges+1]={id="edge-"..(#g.edges+1),from=a,out=out,to=b,input=input}
    end
    return v
end
local function config(v,key)
    local d=G.defs[key]
    if key=="NumberText" then return {precision=1,suffix="%"}
    elseif key=="BooleanText" then return {yes="Готово",no="Ждите"}
    elseif key=="BooleanColor" then return {yes={0,1,0,1},no={1,0,0,1}}
    elseif key=="List.SortByField" then return {kind=rows,field="Damage",descending=true}
    elseif key=="List.FilterByField" then return {kind=rows,field="Damage",op=">"}
    elseif d.fields.spellId then return {spellId=3044}
    elseif d.fields.var then
        local t=d.category=="Map" and stats or d.category=="List" and rows or "Number"
        return v.var(key=="Variable.Changed" and "Счётчик" or "Данные",t)
    elseif d.fields.kind then
        if d.category=="Record" then return {kind="SampleRow",field=d.fields.field and "Damage" or nil} end
        return {kind=d.category=="Map" and stats or d.fields.field and rows or "List<Number>",
            field=d.fields.field and "Damage" or nil}
    elseif key=="SpellID" then return {value=3044}
    elseif key=="Number" then return {value=7}
    elseif key=="String" then return {value="Привет"}
    elseif key=="Color" then return {value={.2,.7,1,1}} end
end
local constants={Number=2,String="Лис",Boolean=true,Color={.25,.65,1,1},SpellID=3044,AssetID="solid"}
function H.Example(key,values,source,context)
    local v=document(source,context)
    local add,link=v.add,v.link
    local id,d=add(key,values or config(v,key),250,8)
    v.main=id
    local y=8
    for _,k in ipairs(S.Keys(d.inputs)) do
        local t=d.inputs[k]
        if t=="Exec" then
            link(add(d.clickOnly and "Click" or "Start",nil,4,y),"exec",id,k)
        elseif constants[t]~=nil then
            local value=constants[t]
            if t=="Number" then value=({a=6,b=2,min=0,max=10,index=1,key=1,compare=0})[k] or value end
            if key:find("Equal%.Number") then value=2 end
            link(add(t,{value=value},4,y),"value",id,k)
        else
            link(add("Variable.Get",v.var("Вход"..k,t),4,y),"value",id,k)
        end
        y=y+78
    end
    if key=="On.Damage" then
        -- CreditGuid is only available for a known source and confirmed member.
        local gate=add("Branch",nil,612,8)
        local sourceLog=add("Log.String",nil,860,135)
        local creditLog=add("Log.String",nil,1110,268)
        link(id,"exec",gate,"enter")
        link(id,"CreditGuidAvailable",gate,"condition")
        link(gate,"yes",sourceLog,"enter")
        link(id,"SourceGuid",sourceLog,"value")
        link(sourceLog,"next",creditLog,"enter")
        link(id,"CreditGuid",creditLog,"value")
    elseif key=="On.AuraRemoved" then
        local test=add("Equal.SpellID",nil,612,142)
        local gate=add("AND",nil,850,92)
        local known=add("AND",nil,1080,96)
        local branch=add("Branch",nil,1310,8)
        local log=add("Log.String",nil,1540,8)
        link(id,"SpellID",test,"a")
        link(add("SpellID",{value=21562},260,720),"value",test,"b")
        link(id,"SpellIDAvailable",gate,"a")
        link(test,"value",gate,"b")
        link(id,"exec",branch,"enter")
        link(gate,"value",known,"a")
        link(id,"DestGuidAvailable",known,"b")
        link(known,"value",branch,"condition")
        link(branch,"yes",log,"enter")
        link(id,"DestGuid",log,"value")
    elseif d.subscribe then
        local out=key=="Variable.Changed" and G.defs["Log."..tostring(d.outputs.value)] and "value" or nil
        if key=="On.Heal" then out="EffectiveAmount" end
        if key=="On.SpellCast" then out="SpellIDAvailable" end
        for _,k in ipairs(S.Keys(d.outputs)) do
            if not out and G.defs["Log."..d.outputs[k]] then out=k break end
        end
        local log=add("Log."..(out and d.outputs[out] or "String"),nil,d.outputs.SourceGuid and 612 or 502,8)
        if out and d.outputs[out.."Available"] then
            local gate=add("Branch",nil,612,8)
            G.Find(v.g,log).position.x=860
            link(id,"exec",gate,"enter")
            link(id,out.."Available",gate,"condition")
            link(gate,"yes",log,"enter")
        else link(id,"exec",log,"enter") end
        if out then link(id,out,log,"value")
        else link(add("String",{value="Событие"},250,104),"value",log,"value") end
    elseif key=="Chat.PreviewList" then
        local var=v.g.nodes[3].config.var
        local append=add("List.Append",{var=var},255,250)
        link(add("Start",nil,4,250),"exec",append,"enter")
        link(add("String",{value="Лис"},4,340),"value",append,"value")
    elseif key=="Sequence" or key=="Branch" then
        for j,k in ipairs(S.Keys(d.outputs)) do
            local log=add("Log.Number",nil,745,8+(j-1)*110)
            link(id,k,log,"enter")
            link(add("Number",{value=j},505,55+(j-1)*110),"value",log,"value")
        end
    elseif d.evaluate then
        local out=d.outputs.value and "value" or "found"
        local t=assert(d.outputs[out],key)
        local set=add("Variable.Set",v.var("Итог",t),502,8)
        link(add("Start",nil,250,v.tall+20),"exec",set,"enter")
        link(id,out,set,"value")
    end
    return v
end
function H.Click()
    local v=document()
    local add,link=v.add,v.link
    local click=add("Click",nil,4,8)
    v.main=click
    local test=add("Equal.String",nil,246,105)
    local branch=add("Branch",nil,494,8)
    local set=add("Variable.Set",v.var("Источник","ObjectRef"),494,207)
    link(click,"exec",branch,"enter")
    link(click,"mouse",test,"a")
    link(add("String",{value="LeftButton"},4,158),"value",test,"b")
    link(test,"value",branch,"condition")
    link(branch,"yes",set,"enter")
    link(click,"object",set,"value")
    return v
end
function H.Damage()
    local v=document()
    local add,link=v.add,v.link
    local map,list=v.var("Statistics",stats),v.var("Rows1",rows)
    local writer=add("Variable.Set",list,510,8)
    link(add("Start",nil,4,8),"exec",writer,"enter")
    link(add("Variable.Changed",map,4,90),"exec",writer,"enter")
    local source=add("Variable.Get",map,4,300)
    local values=add("Map.Values",{kind=stats},250,300)
    local filter=add("List.FilterByField",{kind=rows,field="Damage",op=">"},510,300)
    local sort=add("List.SortByField",{kind=rows,field="Damage",descending=true},760,300)
    link(source,"value",values,"source")
    link(values,"value",filter,"source")
    link(add("Number",{value=0},250,206),"value",filter,"compare")
    link(filter,"value",sort,"source")
    link(sort,"value",writer,"value")
    return v
end
-- Project two views of the same compiled declaration, retaining the shared writer ID.
function H.Fragment(full,first,last,positions)
    local v=document()
    v.data,v.defs,v.main=full.data,full.defs,full.main or full.g.nodes[first].id
    local ids={}
    for i=first,last do
        local original=full.g.nodes[i]
        local n=w.Model.copy(original)
        n.position={x=positions[i-first+1][1],y=positions[i-first+1][2]}
        ids[n.id]=true
        table.insert(v.g.nodes,n)
        local d=v.defs[n.id]
        v.wide=math.max(v.wide,n.position.x+200)
        v.tall=math.max(v.tall,n.position.y+31+24*math.max(#S.Keys(d.inputs),#S.Keys(d.outputs)))
    end
    for _,edge in ipairs(full.g.edges) do
        if ids[edge.from] and ids[edge.to] then table.insert(v.g.edges,edge) end
    end
    return v
end
H.document=document
function H.Alternatives()
    local v=document()
    v.g.groups={}
    for i,name in ipairs({"A","B"}) do
        local y=(i-1)*222+42
        local start=v.add("Start",nil,12,y)
        local text=v.add("String",{value=i==1 and "Первый" or "Второй"},12,y+78)
        local write=v.add("Set.Text.text",nil,272,y+22)
        v.link(start,"exec",write,"enter")
        v.link(text,"value",write,"value")
        v.g.groups[i]={id=name,name=name,enabled=i==2,members={start,text,write}}
    end
    v.wide,v.tall=v.wide+12,v.tall+12
    return v
end
