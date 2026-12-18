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
assert(mock.boot() and WoWUIStudioDB.project.schemaVersion==5)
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
for _,button in ipairs({"LeftButton","RightButton"}) do
    click(nil,button)
    tick()
    assert(value("Result","Text","text")==button)
    assert(table.concat(info("C").trace," "):find("Log "..button))
end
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
