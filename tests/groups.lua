local mock=assert(loadfile("tests/components.lua"))("editor")
assert(mock.boot())
local w=WoWUIStudio
local P,G,A,E=w.Project,w.Graph,w.GraphRuntime,w.Editor
E.open=true
local object=assert(P.CreateObject("scene-main","A/B"))
local text=assert(P.AddComponent(object,"Text"))
local id=assert(G.Create("Версии"))
local behavior=assert(P.AddComponent(object,"Behavior",{graphId=id}))
local function branch(name,x)
    local start=assert(G.Add(id,"Start",nil,x,10))
    local set=assert(G.Add(id,"Set.Text.text",nil,x+240,10,{from=start,out="exec",input="enter"}))
    local value=assert(G.Add(id,"String",{value=name},x,140,{to=set,input="value",out="value"}))
    local ids={[start]=true,[set]=true,[value]=true}
    return assert(G.Group(id,"create",name,ids)),ids,value
end
local a,ids,value=branch("A",10)
local b=branch("B",600)
local function toggle(key) return G.Group(id,"toggle",key) end
assert(toggle(b))
local before=P.Revision()
local ok,err=toggle(b)
assert(not ok and err:find("Конфликт") and before==P.Revision(),err)
assert(not G.Group(id,"add",b,ids))
assert(not G.Batch(id,ids,100001,0))
assert(G.Batch(id,ids,12,15))
local function check(name)
    E.open=false
    A.Sync()
    for _,f in ipairs(mock.frames()) do if f.scripts.OnUpdate then f.scripts.OnUpdate(f,.01) end end
    assert(A.Inspect(behavior).calls==1 and A.Stats().owners==1)
    assert(select(2,w.Bindings.Status(text,"text"))==name)
    E.open=true
    A.Pause()
    local stats=A.Stats()
    assert(stats.owners+stats.handlers+stats.pending+stats.instances+stats.subscriptions==0)
    return #mock.frames()
end
local warm=check("A")
for i=1,10 do
    assert(toggle(a) and toggle(b) and check("B")==warm)
    assert(toggle(b) and toggle(a) and check("A")==warm)
end
local doc=P.Get().graphs[id]
assert(#doc.edges==4 and #doc.nodes==6 and G.Find(doc,value).position.x==22)
assert(G.Group(id,"exclude",a,{[value]=true}))
local data=assert(G.Group(id,"create","Вход",{[value]=true}))
assert(toggle(data))
local _,reason=G.Compile(P.Get().graphs[id])
assert(reason:find("missing value"),reason)
assert(toggle(data))
assert(G.Group(id,"ungroup",data))
assert(#P.Get().graphs[id].edges==4)
assert(mock.boot())
doc=WoWUIStudio.Project.Get().graphs[id]
assert(doc.groups[2].id==b and not doc.groups[2].enabled and #doc.edges==4)
print("Groups A/B/A x10, frames, reload",warm)

-- Both paths are structurally valid, the disabled branch consumes no
-- subscription. The remaining effect reads its explicit literal.
local G=WoWUIStudio.Graph
local nodes={{"Start"},{"String",{value="старое"}},{"Dialog.Confirm",{message="Резерв"}},{"Click"},{"Log.String"}}
local g={id="test",nodes={},groups={{id="a",members={"2","4"},enabled=false}},edges={}}
for i,s in ipairs(nodes) do
    g.nodes[i]={id=tostring(i),type=s[1],version=1,config=G.Config(G.defs[s[1]],s[2])}
end
local function wire(a,k,b,input)
    g.edges[#g.edges+1]={id="e"..#g.edges,from=tostring(a),out=k,to=tostring(b),input=input}
end
wire(1,"exec",3,"enter")
wire(2,"value",3,"message")
wire(4,"exec",5,"enter")
wire(4,"mouse",5,"value")
local plan=assert(G.Compile(g))
assert(#plan.events==1 and #plan.list==2 and not plan.byId["5"])
assert(not plan.byId["3"].data.message and plan.byId["3"].c.message=="Резерв")
for i=6,129 do
    g.nodes[i]={id=tostring(i),type="Number",version=1,config={value=1}}
    table.insert(g.groups[1].members,tostring(i))
end
assert(not G.Compile(g))
