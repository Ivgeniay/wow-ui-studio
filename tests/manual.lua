local mock=assert(loadfile("tests/components.lua"))("editor")
assert(mock.boot())
local w=WoWUIStudio
local H,E,S,G=w.Help,w.Editor,w.State,w.Graph
local fixture=H.document()
E.data=fixture.data
E.scene={id="fixture",variables={}}
E.data.scenes={E.scene}
E.idx={scenes={fixture=E.scene}}
local g=fixture.g
for i,t in ipairs(E.catalogTypes(true)) do fixture.var("Тип"..i,t) end
local examples,variants,keys=0,0,0
local function check(v)
    local plan,err=G.Compile(v.g,v.data)
    assert(plan,err)
    examples=examples+1
    return plan
end
local function blocks(entry,d)
    local ports={}
    local list=H.blocks(entry)
    if d then
        assert(list[1]==d.manual.description)
        local text={}
        for _,b in ipairs(list) do if type(b)=="string" then text[#text+1]=b end end
        local article=table.concat(text)
        for k in pairs(d.fields) do assert(article:find(k.." — ",1,true),entry.id.."."..k) end
        assert(article:find("Соедините порты",1,true) and article:find("/wuis graphs",1,true))
    end
    for _,b in ipairs(list) do
        if type(b)=="table" then
            if b.link then assert(H.pages[b.link],b.link) end
            if b.port then
                local dir,key=b.port:match("([<>])(.+)$")
                local t=(dir=="<" and d.inputs or d.outputs)[key]
                assert(t and b.label:find(S.Label(b.target.data,t),1,true),b.label)
                assert(b.label:find(" — ",1,true))
                ports[dir..key]=true
            end
            if b.diagram then
                local ids={}
                for _,n in ipairs(b.diagram.g.nodes) do ids[n.id]=assert(b.diagram.defs[n.id]) end
                for _,e in ipairs(b.diagram.g.edges) do
                    assert(ids[e.from].outputs[e.out] and ids[e.from].outputs[e.out]==ids[e.to].inputs[e.input])
                end
            end
        else assert(#b>0) end
    end
    if d then
        for k in pairs(d.inputs) do assert(ports["<"..k]) end
        for k in pairs(d.outputs) do assert(ports[">"..k]) end
    end
end
for _,key in ipairs(S.Keys(G.defs)) do
    keys=keys+1
    local d=G.defs[key]
    assert(H.pages[key] and #d.manual.description>15,key)
    local v=d.manual.example()
    assert(v.g.nodes[1].type==key)
    check(v)
    blocks({id=key},v.defs[v.main])
    local count=0
    E.options(g,d,function(c,label,signature)
        local doc=H.Example(key,c,E.data,g)
        local plan=check(doc)
        local actual=plan.byId[doc.main].d
        assert(E.portSummary(actual)==E.portSummary(signature),key)
        blocks({id=key,sample=doc},actual)
        count=count+1
        variants=variants+1
    end)
    assert(count>0,key)
end
for _,p in ipairs(H.order) do if not p.category then blocks({id=p.id}) end end
for q,id in pairs({Click="Click",mouse="Click",object="Click",["записать результат проверки"]="Log.Boolean",["снятие эффекта"]="On.AuraRemoved",["изменение счётчика"]="Variable.Changed",["мышь"]="Click",["Map.Upsert"]="Map.Upsert",
    ["УРОН"]="damage",["прозрачность"]="alpha"}) do assert(H.matches(H.pages[id],q),q) end
for _,q in ipairs({"пет","питомец","владелец","урон"}) do
    assert(H.matches(H.pages.pets,q) and H.matches(H.pages["On.Damage"],q),q)
end
assert(H.matches(H.pages["On.Damage"],"CreditIsGroupMemberAvailable"))
local pet=check(H.blocks({id="pets"})[3].diagram)
local gate=pet.events[1].exec.exec
assert(gate.data.condition.port=="CreditGuidAvailable")
assert(gate.exec.yes.data.value.port=="SourceGuid" and gate.exec.yes.exec.next.data.value.port=="CreditGuid")
check(H.Click())
check(H.Alternatives())
local plan=check(H.Damage())
local write=plan.list[1]
assert(write.d.variable.name=="Rows1" and plan.events[1].exec.exec==write and plan.events[2].exec.exec==write)
local function evaluate(p)
    local values={}
    for key,link in pairs(p.data) do values[key]=evaluate(link.node)[link.port] end
    return p.d.evaluate(function(key) return values[key] end,p.c,{work=function() end},p)
end
plan.list[4].cell={value={A={Damage=100},B={Damage=150},C={Damage=0}}}
local out=evaluate(write.data.value.node).value
assert(#out==2 and out[1].Damage==150 and out[2].Damage==100)
print("Manual keys, catalog variants, compiled examples, missing",keys,variants,examples,0)

-- Rebuild the first two lessons from an empty project using public editor APIs.
function UnitExists(u) return u=="player" end
function UnitHealth() return 50 end
function UnitHealthMax() return 100 end
assert(mock.boot())
w=WoWUIStudio
local P,R,B=w.Project,w.Runtime,w.Bindings
w.Editor.open=true
local scene=assert(P.CreateScene("Здоровье"))
local root=assert(P.CreateObject(scene,"Панель",nil,{sizeDeltaX=240,sizeDeltaY=30}))
local bar=assert(P.AddComponent(root,"ProgressBar",{min=0,max=100}))
local label=assert(P.AddComponent(assert(P.CreateObject(scene,"Подпись",root)),"Text"))
local function bind(id,key,format)
    assert(P.SetBinding(id,key,{source="Unit.Health.Percent",params={unit="player"},converter=format}))
end
bind(bar,"value",B.Default("Identity"))
local fmt=B.Default("NumberText")
fmt.suffix="%"
bind(label,"text",fmt)
local obj=assert(P.CreateObject(scene,"Счёт"))
local text=assert(P.AddComponent(obj,"Text"))
assert(P.AddComponent(obj,"Button",{left=true}))
local graph=assert(w.Graph.Create("Счёт"))
local variable=assert(w.State.Edit("add",graph,nil,"Counter","Number",0))
local function node(key,config) return assert(w.Graph.Add(graph,key,config)) end
local function wire(a,out,b,input) assert(w.Graph.Link(graph,a,out,b,input)) end
local get=node("Variable.Get",{var=variable})
local sum=node("Add")
wire(get,"value",sum,"a")
wire(node("Number",{value=1}),"value",sum,"b")
local set=node("Variable.Set",{var=variable})
wire(sum,"value",set,"value")
wire(node("Click"),"exec",set,"enter")
local display=node("Set.Text.text")
wire(node("Start"),"exec",display,"enter")
wire(node("Variable.Changed",{var=variable}),"exec",display,"enter")
local format=node("NumberText",{precision=0})
wire(get,"value",format,"value")
wire(format,"value",display,"value")
local behavior=assert(P.AddComponent(obj,"Behavior",{graphId=graph}))
w.Editor.open=nil
assert(R.LoadScene(scene))
local function tick()
    for i=1,5 do
        for _,f in ipairs(mock.frames()) do if f.scripts.OnUpdate then f.scripts.OnUpdate(f,.02) end end
    end
end
tick()
assert(select(2,B.Status(bar,"value"))==50 and select(2,B.Status(label,"text"))=="50%")
assert(select(2,B.Status(text,"text"))=="0",w.GraphRuntime.Report(behavior))
for _,f in ipairs(mock.frames()) do
    if f.scripts.OnClick then for j=1,2 do f.scripts.OnClick(f,"LeftButton") tick() end end
end
assert(select(2,B.Status(text,"text"))=="2" and w.State.Read(behavior,variable)==2)
assert(w.GraphRuntime.Report(behavior):find("Counter Number v2 2",1,true))
assert(mock.boot())
tick()
assert(WoWUIStudio.Runtime.IsSceneLoaded(scene) and select(2,WoWUIStudio.Bindings.Status(label,"text"))=="50%")
assert(WoWUIStudio.State.Read(behavior,variable)==0)
print("Manual health 50%, counter 0 → 2, diagnostic snapshot and reload OK")
