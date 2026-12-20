local mock=assert(loadfile("tests/components.lua"))("editor")
local hp,maxhp,target=25,100
function UnitExists(u) return u=="player" or target~=nil end
function UnitName() return target end
function UnitHealth() return hp end
function UnitHealthMax() return maxhp end
local m=mock.methods
local script=m.SetScript
function m:SetScript(k,v)
    if InCombatLockdown() then assert(self.kind=="Frame" and k=="OnUpdate") self.scripts[k]=v
    else script(self,k,v) end
end
local blocked
for _,k in ipairs({"Text","TextColor","Value","MinMaxValues"}) do
    local old=m["Set"..k]
    m["Set"..k]=function(f,v,...)
        if InCombatLockdown() then assert(not blocked,"protected ancestor") f[k]=v else old(f,v,...) end
    end
end
local function tick()
    for _,f in ipairs(mock.frames()) do if f.scripts.OnUpdate then f.scripts.OnUpdate(f,.125) end end
end
local function event(key,unit)
    for _,f in ipairs(mock.frames()) do if f.events[key] then f.scripts.OnEvent(f,key,unit) end end
    tick() tick()
end
assert(mock.boot())
local old=WoWUIStudioDB.project
old.schemaVersion,old.graphs=4,nil
assert(mock.boot() and WoWUIStudioDB.project.schemaVersion==7)
local w=WoWUIStudio
local P,G,A,R,D=w.Project,w.Graph,w.GraphRuntime,w.Runtime,w.GameData
local function demo(action) return assert(w.Command("graphdemo "..action)) end
demo("create")
local scene=P.Get().scenes[2]
local ids={}
for _,o in ipairs(scene.objects) do
    local row={id=o.id}
    for _,c in ipairs(o.components) do row[c.type]=c.id row.g=c.properties.graphId or row.g end
    ids[o.name]=row
end
local function value(name,kind,k) return select(2,w.Bindings.Status(ids[name][kind],k)) end
local function info(name) return assert(A.Inspect(ids[name].Behavior)) end
local function check()
    tick()
    assert(A.Stats().instances==5,A.Report())
    assert(A.Stats().owners==7 and D.Stats().observations==4 and D.Stats().subscriptions==7)
    assert(info("A").calls==2 and info("E").activation~=info("A").activation)
end
demo("load")
check()
assert(value("A","Text","text")=="Нет цели")
assert(value("B","Text","color")[1]==1 and value("D","ProgressBar","value")==25)
local before=P.Revision()
local db=WoWUIStudioDB.project
target="Огр"
event("PLAYER_TARGET_CHANGED")
assert(value("E","Text","text")==target and value("A","Text","text")==target)
target=nil
event("PLAYER_TARGET_CHANGED")
assert(value("E","Text","text")=="Нет цели")
local click
for _,f in ipairs(mock.frames()) do if f.scripts.OnClick then click=f.scripts.OnClick end end
A.Watch(ids.C.Behavior)
for _,button in ipairs({"LeftButton","RightButton"}) do
    click(nil,button)
    tick()
    local watched=A.Observed(ids.C.Behavior)
    local found=false
    for _,n in ipairs(P.Get().graphs[ids.C.g].nodes) do
        if n.type=="Click" then
            local types=G.defs.Click.outputs
            assert(types.mouse=="String" and types.object=="ObjectRef" and types.exec=="Exec")
            local ports=watched.ports
            assert(ports[n.id..">mouse"]:find(button))
            assert(ports[n.id..">object"]:find(ids.C.id,1,true))
            assert(ports[n.id..">exec"]:find("Exec"))
            found=true
        end
    end
    assert(found)
    assert(value("Result","Text","text")==button)
    assert(table.concat(info("C").trace," "):find("Log "..button))
end
A.Watch(nil)
assert(info("C").calls==2)
mock.combat(true)
hp=75
event("UNIT_HEALTH","player")
assert(value("B","Text","color")[2]==1 and value("D","ProgressBar","value")==75)
assert(not G.Create("combat"))
blocked=true
hp=30
event("UNIT_HEALTH","player")
assert(info("B").errors==1 and value("B","Text","color")[2]==1)
blocked=false
mock.combat(false)
w.Bindings.Restore()
maxhp=0
event("UNIT_MAXHEALTH","player")
assert(info("D").errors>0 and value("D","ProgressBar","value")==75)
maxhp=120
event("UNIT_MAXHEALTH","player")
assert(value("D","ProgressBar","value")==30 and value("Binding","ProgressBar","max")==120)
assert(P.Revision()==before and db==WoWUIStudioDB.project)
assert(not P.SetBinding(ids.D.ProgressBar,"value",{}))
assert(not G.Delete(ids.A.g))
local activation=info("A").activation
assert(P.SetComponentEnabled(ids.E.Behavior,false))
assert(value("E","Text","text")=="Static E" and info("A").activation==activation)
assert(P.SetComponentEnabled(ids.E.Behavior,true))
tick()
local function counts()
    local s,d=A.Stats(),D.Stats()
    return table.concat({#mock.frames(),s.instances,s.pending,s.owners,s.subscriptions,d.subscriptions,d.observations,s.handlers},",")
end
demo("unload")
local empty=counts()
demo("load") check()
local warm=counts()
for i=1,10 do
    target="T"..i
    event("PLAYER_TARGET_CHANGED")
    demo("unload") assert(empty==counts())
    demo("load") check() assert(warm==counts())
end
print("Graph frames,instances,pending,owners,subs,gameSubs,watchers,handlers warm/10",warm,"unloaded",empty)
demo("remove")
assert(not next(P.Get().graphs))

-- Invalid documents remain editable. Failed link replacement must preserve the old edge and nextId.
local g
local function graph() return P.Get().graphs[g] end
local function node(key,c) return assert(G.Add(g,key,c)) end
local function link(a,k,b,input) return assert(G.Link(g,a,k,b,input or "enter")) end
local function reject(fn,...)
    local rev,data=P.Revision(),WoWUIStudioDB.project
    local ok,err=fn(...)
    assert(not ok and err and P.Revision()==rev and data==WoWUIStudioDB.project,tostring(err))
end
g=assert(G.Create("Draft"))
assert(not G.Compile(graph()))
for _,kind in ipairs({"Boolean","Number","Color","String","SpellID","AssetID","ComponentRef","ObjectRef","Exec"}) do
    assert(G.types[kind])
end
for _,pair in ipairs({{"Boolean",0},{"Number",0/0},{"Number",math.huge},{"SpellID",-1},{"Color",{0,1,1,2}},
    {"String",string.rep("x",257)},{"AssetID","unknown"}}) do reject(G.Add,g,pair[1],{value=pair[2]}) end
local a=node("Number")
local b=node("Add")
local c=node("Multiply")
local e=link(a,"value",b,"a")
link(a,"value",b,"b")
link(b,"value",c,"a")
reject(G.Link,g,b,"value",b,"a",true)
reject(G.Link,g,c,"value",b,"a",true)
reject(G.Link,g,a,"value",b,"a")
reject(G.Link,g,b,"value",c,"missing")
reject(G.Link,g,a,"value","deleted","a")
reject(G.Link,g,node("SpellID"),"value",b,"a",true)
reject(G.Link,g,node("Number"),"value",b,"a")
assert(graph().edges[1].id==e)
assert(G.Link(g,node("Number"),"value",b,"a",true) and #graph().edges==3)
assert(G.Remove(g,b) and #graph().edges==0)
local one,two=node("Sequence"),node("Sequence")
link(one,"first",two)
reject(G.Link,g,two,"second",one,"enter")
reject(G.Link,g,one,"first",node("Branch"),"enter")
local watch=node("Watch.Unit.Name",{unit="target"})
local log=node("Log.String")
link(watch,"value",log,"value")
reject(G.Link,g,node("Start"),"exec",log,"enter")
assert(not G.Compile(graph()))
assert(G.Delete(g))

local sc=assert(P.CreateScene("Test"))
local function object(n) return assert(P.CreateObject(sc,n)) end
local function add(o,t,props) return assert(P.AddComponent(o,t,props)) end
local function attach(o) return add(o,"Behavior",{graphId=g}) end
local owner,other=object("Owner"),object("Other")
local label=add(owner,"Text",{text="saved"})
local secondary=add(other,"Text")
local function writer(id)
    local out=node("Set.Text.text",{target=id})
    link(node("String",{value="override"}),"value",out,"value")
    return out
end
g=assert(G.Create("Owner"))
link(node("Start"),"exec",writer(label))
local first=attach(owner)
local firstGraph=g
g=assert(G.Create("Contender"))
local seq=node("Sequence")
link(node("Start"),"exec",seq)
link(seq,"first",writer(secondary))
link(seq,"second",writer(label))
local second=attach(other)
assert(R.LoadScene(sc))
tick()
assert(A.Inspect(first) and not A.Inspect(second) and A.Report(second):find(first,1,true))
assert(A.Stats().owners==1 and A.Free(secondary,"text"))
assert(select(2,w.Bindings.Status(label,"text"))=="override")
local binding={source="Unit.Name",params={unit="target"},converter={type="Identity"}}
reject(P.SetBinding,label,"text",binding)
assert(P.SetComponentEnabled(first,false))
tick()
assert(A.Inspect(second) and A.Stats().owners==2)
assert(P.SetComponentEnabled(second,false))
assert(select(2,w.Bindings.Status(label,"text"))=="saved")
assert(P.SetBinding(label,"text",binding))
assert(P.SetComponentEnabled(first,true))
assert(not A.Inspect(first) and A.Report(first):find("Binding"))
assert(P.SetBinding(label,"text",nil))
tick()
assert(A.Inspect(first))
assert(P.SetComponentEnabled(label,false))
assert(not A.Inspect(first) and A.Report(first):find("Unavailable"))
assert(P.SetComponentEnabled(label,true))
tick()
assert(A.Inspect(first))
local remote=assert(P.CreateObject("scene-main","outside"))
local rid=add(remote,"Text")
local write=P.Get().graphs[firstGraph].nodes[2]
assert(G.Configure(firstGraph,write.id,{target=rid}))
assert(not A.Inspect(first) and A.Report(first):find("scene"))
assert(G.Configure(firstGraph,write.id,{target=label}))
local act=A.Inspect(first).activation
assert(G.Move(firstGraph,write.id,50,40) and G.View(firstGraph,20,30,.8))
assert(A.Inspect(first).activation==act)
assert(P.RemoveComponent(label))
assert(not A.Inspect(first) and A.Report(first):find("Unavailable"))
assert(not P.RemoveScene(sc))
local plan=assert(P.PlanDelete(sc))
assert(plan.conflicts[1].owner==g)
assert(P.CommitDelete(assert(P.ResolveDelete(plan,1,"include"))))
assert(not P.Get().graphs[g] and G.Delete(firstGraph))

sc=assert(P.CreateScene("Stress"))
local button=object("Input")
local buttonId=add(button,"Button")
local function load()
    assert(R.LoadScene(sc))
    tick()
end
g=assert(G.Create("Many"))
local eventNode=node("Click")
local n=node("Number",{value=1})
for j=1,40 do
    local nextNode=node("Add")
    link(n,"value",nextNode,"a")
    link(n,"value",nextNode,"b")
    n=nextNode
end
local debugNode=node("Log.Number")
link(n,"value",debugNode,"value")
link(eventNode,"exec",debugNode)
local stress=attach(button)
load()
local function fire(n)
    for _,f in ipairs(mock.frames()) do
        if f.scripts.OnClick then
            for j=1,n do f.scripts.OnClick(f,"LeftButton") end
            return
        end
    end
    error("missing button")
end
A.Watch(stress)
fire(40)
assert(A.Stats().pending==32 and A.Inspect(stress).over==8)
tick()
assert(A.Stats().pending>0)
tick()
for j=1,100 do fire(10) tick() end
local stats=A.Inspect(stress)
assert(#A.Observed(stress).order<=128)
A.Watch(nil)
assert(stats.calls==1032 and stats.total==42*1032 and #stats.trace==32)
print("DAG nodes/clicks/ops/overflow/trace",#graph().nodes,stats.calls,stats.total,stats.over,#stats.trace)
assert(R.UnloadScene(sc))
local function program(name)
    g=assert(G.Create(name))
    assert(P.SetComponentProperties(stress,{graphId=g}))
end
program("budget")
local prior=node("Click")
for j=1,10 do
    local pair=node("Sequence")
    if j==1 then link(prior,"exec",pair)
    else link(prior,"first",pair) link(prior,"second",pair) end
    prior=pair
end
load()
fire(10)
for j=1,5 do tick() end
stats=A.Inspect(stress)
assert(stats.muted and stats.errors==8 and stats.over==8 and A.Stats().pending==0)
assert(R.UnloadScene(sc))
program("depth")
prior=node("Start")
for j=1,49 do
    local nextNode=node("Sequence")
    link(prior,j==1 and "exec" or "first",nextNode)
    prior=nextNode
end
load()
assert(A.Inspect(stress).over==1)
assert(R.UnloadScene(sc))
program("failure")
local div=node("Divide")
local zero=node("Number")
link(zero,"value",div,"a")
link(zero,"value",div,"b")
local dbg=node("Log.Number")
link(div,"value",dbg,"value")
link(node("Start"),"exec",dbg)
local mathGraph=g
g=assert(G.Create("healthy"))
link(node("Start"),"exec",node("Sequence"))
local healthy=attach(object("isolated"))
load()
assert(A.Inspect(stress).error:find("divide by zero") and A.Inspect(healthy).calls==1)
assert(R.UnloadScene(sc))
program("rollback")
local textId=add(button,"Text")
link(node("Watch.Unit.Name"),"exec",writer(textId))
node("Click") node("Click")
local subscribe=R.SubscribeClick
R.SubscribeClick=function() return nil,"occupied Button" end
load()
R.SubscribeClick=subscribe
assert(not A.Inspect(stress) and A.Stats().owners==0 and D.Stats().subscriptions==0 and A.Stats().pending==0)
assert(A.Inspect(healthy))
assert(R.LoadScene(sc))
tick()
assert(A.Inspect(stress).calls==1)
fire(1) tick()
assert(A.Inspect(stress).calls==3)
assert(add(button,"SecureAction"))
assert(A.Report(stress):find("SecureAction"))
local cleanup=assert(P.PlanDelete(sc))
while cleanup.conflicts[1] do cleanup=assert(P.ResolveDelete(cleanup,1,"include")) end
assert(P.CommitDelete(cleanup))
-- Exercise the registry independently of UI and compare strict booleans/converted values.
local function evaluate(key,values,c)
    return G.defs[key].evaluate(function(k) return values[k] end,c or {}).value
end
assert(evaluate("BooleanText",{value=false},{yes="Y",no="N"})=="N")
assert(evaluate("NumberText",{value=12.5},{precision=1,prefix="(",suffix=")"})=="(12.5)")
assert(evaluate("BooleanColor",{value=false},{yes={1,0,0,1},no={0,1,0,1}})[2]==1)
assert(evaluate("Select.Boolean",{condition=true,yes=false,no=true})==false)
assert(evaluate("NOT",{value=false}) and not evaluate("AND",{a=false,b=true}))
assert(evaluate("OR",{a=false,b=true}) and evaluate("Equal.Color",{a={1,1,0,1},b={1,1,0,1}}))
assert(not pcall(evaluate,"Clamp",{min=2,max=1,value=0}))
assert(not G.types.Number.check(evaluate("Multiply",{a=1e300,b=1e300})))
assert(G.defs.Branch.run(nil,function() return false end)=="no")
local huge={nodes={},edges={}}
for j=1,129 do huge.nodes[j]={id=tostring(j),type="Start",version=1,config={}} end
assert(not G.Compile(huge))
huge.nodes={huge.nodes[1]}
for j=1,385 do huge.edges[j]={id=tostring(j)} end
assert(select(2,G.Compile(huge)):find("size limit"))
-- Persistence of an unknown operation, a future version, and a bad endpoint.
local raw=WoWUIStudioDB.project.graphs[mathGraph]
raw.nodes[1].version=23
raw.nodes[2].type="Future"
raw.nodes[2].config.opaque={nested="keep"}
raw.edges[1].to="missing"
assert(mock.boot())
local restored=WoWUIStudio.Project.Get().graphs[mathGraph]
assert(restored.nodes[2].id==zero and restored.nodes[2].config.opaque.nested=="keep")
assert(not WoWUIStudio.Graph.Compile(restored))
restored.nodes[1].version=1
assert(not WoWUIStudio.Graph.Compile(restored))
restored.nodes[2].type,restored.nodes[2].config.opaque="Number",nil
assert(not WoWUIStudio.Graph.Compile(restored))
print("Graph model, lifecycle, budgets, references and ownership OK")
