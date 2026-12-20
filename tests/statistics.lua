local mock,run,window,press,click,graph,play,object,roster=assert(loadfile("tests/dialogs.lua"))("helpers")
local w=WoWUIStudio
local P,R,A,E,V,S=w.Project,w.Runtime,w.GraphRuntime,w.Editor,w.Views,w.State
E.open=true
E.select=function() end
assert(w.Command("statsdemo create"))
local scene=P.Get().scenes[2]
if ...=="manual" then return assert(loadfile("tests/statistics_manual.lua"))(P.Get(),scene) end
for id,g in pairs(P.Get().graphs) do
    print(g.name,#g.nodes)
    if ...=="groups" and g.name=="Session / Events + Report" then
        local ids={}
        assert(#g.nodes==121)
        for _,n in ipairs(g.nodes) do if n.type=="Add" then ids[n.id]=true end end
        assert(next(ids))
        assert(w.Graph.Group(id,"create","Расчёт",ids))
        local after=P.Get().graphs[id]
        for i,n in ipairs(g.nodes) do assert(n.id==after.nodes[i].id) end
        for i,e in ipairs(g.edges) do assert(e.id==after.edges[i].id) end
    end
end
do
    assert(#P.StatisticsTitles(P.Get(),scene.id)==0)
    local before=P.Get()
    for id,g in pairs(before.graphs) do
        if g.name:find("^View / ") then
            local title=g.name:sub(8)
            assert(g.nodes[13].config.value==title)
            assert(w.Graph.Configure(id,g.nodes[13].id,{value="◆ "..title}))
        end
    end
    local old=P.Get()
    local changes=P.StatisticsTitles(old,scene.id)
    assert(#changes==3 and old.nextId==before.nextId)
    local one=changes[1]
    local changed=w.Model.copy(old)
    changed.graphs[one.graph].nodes[13].config.value="?Урон"
    assert(#P.StatisticsTitles(changed,scene.id)==2)
    changed.scenes[2].statsLab=nil
    assert(#P.StatisticsTitles(changed,scene.id)==0)
    local rev=P.Revision()
    assert(not P.RepairStatisticsTitles(scene.id,rev-1))
    assert(P.RepairStatisticsTitles(scene.id,rev))
    assert(not P.RepairStatisticsTitles(scene.id,P.Revision()))
    assert(P.Get().nextId==before.nextId and #P.StatisticsTitles(P.Get(),scene.id)==0)
end
local copyTest=...=="copy"
local pets=...=="pets"
local units={player="me",pet="wolf",partypet1="cat",raidpet2="cat"}
local oldGuid=UnitGUID
if pets then
    function UnitGUID(u)
        if u:find("pet") and units.fail then error("unsupported") end
        return units[u] or (not u:find("pet") and oldGuid(u) or nil)
    end
    function UnitName(u) if not units.anonymous then return u=="player" and "Hero" or "Friend" end end
    assert(P.SetAlias(scene.id,"mine"))
else roster("B","C") end
if copyTest then
    local text=assert(P.ExportScene(scene.id))
    local id=assert(P.CommitImport(assert(P.PlanImport(text)),text))
    assert(P.RemoveScene(scene.id))
    assert(P.SetAlias(id,"stats"))
    assert(P.TrustScene(id,P.Revision()))
    scene=w.Model.index(P.Get()).scenes[id]
    E.open=nil
    assert(w.Command("stats on"))
end
E.open=nil
A.Sync()
run()
local fields,vars,views={},{},{}
for id,f in pairs(P.Get().records[copyTest and next(P.Get().records) or scene.statsLab.record].fields) do fields[f.name]=id end
for id,v in pairs(scene.variables) do vars[v.name]=id end
for _,o in ipairs(scene.objects) do
    for _,c in ipairs(o.components) do
        if c.type=="CollectionView" then views[#views+1]=c.id end
    end
end
local function read(k) return S.Read(scene.id,vars[k]) end
local function fire(event,...)
    local n=0
    for _,f in ipairs(mock.frames()) do
        if f.events[event] then n=n+1 f.scripts.OnEvent(f,event,...) end
    end
    return n
end
local function log(kind,id,amount,extra,name)
    name=name or id
    if name=="-" then name=nil end
    assert(fire("COMBAT_LOG_EVENT_UNFILTERED",10,kind,id,name,0,"target","Target",0,123,"Spell",1,amount,extra)==1)
end
local function hit(id,n,name) log("SPELL_DAMAGE",id,n,0,name) end
local function check(i,...)
    local rows=read("Rows"..i)
    local key=fields[({"Damage","Healing","ResurrectionOffers"})[i]]
    assert(#rows==select("#",...),A.Report())
    for j,r in ipairs(rows) do assert(r[fields.Guid]..r[key]==select(j,...),A.Report()) end
end
assert(A.Stats().instances==5 and w.Dialogs.Stats()==0)
assert(V.Inspect(views[1]).capacity==5)
local m=mock.methods
local show,hide=m.Show,m.Hide
function m:Show() if InCombatLockdown() then assert(self.kind=="Frame") self.shown=true else show(self) end end
function m:Hide() if InCombatLockdown() then assert(self.kind=="Frame") self.shown=false else hide(self) end end
if pets then
    return assert(loadfile("tests/pets.lua"))(mock,run,window,press,click,graph,roster,scene,views,fields,
        read,fire,log,hit,check,units)
end
if copyTest then
    run()
    hit("me",100) run()
    check(1,"me100")
    click(2) assert(read("Tab")==1)
    click(4)
    assert(w.Command("stats off") and w.Dialogs.Stats()==0)
    click(1) click(4)
    assert(read("Tab")==1 and w.Dialogs.Stats()==0)
    hit("me",50) run()
    assert(w.Command("stats on") and read("Tab")==1)
    check(1,"me150")
    click(1) click(4)
    assert(window().body.Text:find("150"))
    press(1)
    mock.combat(true)
    assert(w.Command("stats off") and w.Command("stats on"))
    mock.combat(false)
    local packet=assert(P.ExportScene(scene.id))
    E.open=true
    local nextId=P.Get().nextId
    local other=assert(P.CommitImport(assert(P.PlanImport(packet)),packet))
    assert(P.Get().nextId>nextId and not R.IsSceneLoaded(other))
    E.open=nil
    check(1,"me150")
    click(5) press(3) check(1)
    print("Independent copy 100 + hidden 50, tab, preview, reset OK")
    return
end
mock.combat(true)
hit("me",100) hit("B",60) hit("C",25) hit("B",90)
log("SPELL_PERIODIC_HEAL","C",60,20)
log("SPELL_HEAL","me",70,0)
log("SPELL_HEAL","B",20,20)
log("SPELL_RESURRECT","B")
run()
check(1,"B150","me100","C25") check(2,"me70","C40") check(3,"B1")
for i,r in ipairs(V.Inspect(views[1]).rows) do
    for _,p in pairs(r.values) do if p.max then assert(p.max==150 and p.value==({150,100,25})[i]) end end
end
click(2) assert(read("Tab")==1) click(1) assert(read("Tab")==0)
mock.combat(false)
click(4)
assert(window().body.Text=="Урон • 1. B 150 • 2. me 100 • 3. C 25")
press(1)
roster("C")
hit("me",20) hit("B",200)
press(2)
check(1,"B150","me120","C25")
roster("B","C") press(2)
hit("B",10) run()
check(1,"B160","me120","C25")
roster("B","D") assert(w.Dialogs.Stats()==0)
roster("B") hit("B",20)
local stale=press(3)
check(1) check(2) check(3)
hit("me",7) run() stale() check(1,"me7")
click(5) window().scripts.OnHide() run() check(1,"me7")
log("SPELL_HEAL","me",10,nil) run()
assert(read("Incomplete") and read("MissingHeal")) check(2)
click(5) press(3)
local raid={"me","B","C","D","E","F","G","H"}
function GetNumRaidMembers() return #raid end
function UnitGUID(u) return u=="player" and "me" or raid[tonumber(u:match("%d+"))] end
fire("RAID_ROSTER_UPDATE") run() press(2)
local function edit()
    E.open=true
    A.Pause()
end
local function resume()
    E.open=nil
    A.Sync()
    run()
end
edit()
local idx=w.Model.index(P.Get())
assert(P.SetComponentProperties(idx.owner[views[1]].components[1].id,{sizeDeltaY=98}))
resume()
for i,k in ipairs(raid) do hit(k,100-i) end
run()
assert(V.Inspect(views[1]).capacity==3)
V.Scroll(views[1],-20)
local last=V.Inspect(views[1]).rows[3].context
assert(last.Key=="H" and last.Index==8 and last.FirstItem[fields.Damage]==99)
click(4)
local snapshot=window().body.Text
assert(snapshot=="Урон • 1. me 99 • 2. B 98 • 3. C 97 • 4. D 96 • 5. E 95",snapshot)
hit("me",1) run()
assert(V.Inspect(views[1]).offset==5)
click(2)
assert(window().body.Text==snapshot and read("Tab")==1)
press(1)
click(1) assert(V.Inspect(views[1]).offset==0)
click(4)
raid[8]="I" fire("RAID_ROSTER_UPDATE") run()
assert(w.Dialogs.Stats()==0 and w.Chat.attempts==0)
raid[8]="B" fire("RAID_ROSTER_UPDATE") hit("B",999) run()
assert(read("Statistics").B[fields.Damage]==98)
raid[8]="H" fire("RAID_ROSTER_UPDATE") run()
click(5) press(3)
hit("B",1,"-") run() assert(read("Statistics").B[fields.Name]=="B")
hit("C",1,"Близнец") hit("C",1,"Близнец") hit("B",1,"Близнец")
run() check(1,"B2","C2") assert(read("Statistics").B[fields.Name]=="Близнец")
edit() resume() check(1,"B2","C2")
click(5) press(3)

local function tick()
    for _,f in ipairs(mock.frames()) do if f.scripts.OnUpdate then f.scripts.OnUpdate(f,.02) end end
end
local function draws()
    local n=0
    for _,v in ipairs(views) do n=n+V.Inspect(v).draws end
    return n
end
local ref,accepted,depth,frames,first={},0,0,0,draws()
local collector,deferred=nil,0
for _,o in ipairs(scene.objects) do if o.name=="Events" then collector=o.components[2].id end end
for j=1,6000 do
    local id=j%10==0 and "outside" or raid[1+j%8]
    local m=1+j%3
    local amount=j%13+1
    log(({"SPELL_DAMAGE","SPELL_PERIODIC_HEAL","SPELL_RESURRECT"})[m],id,amount,1)
    local gain=m==1 and amount or m==2 and amount-1 or 1
    if id~="outside" and gain>0 then
        ref[id]=ref[id] or {0,0,0}
        ref[id][m]=ref[id][m]+gain
        accepted=accepted+1
    end
    if j%200==0 then
        depth=math.max(depth,A.Stats().pending)
        tick()
        frames=frames+1
        deferred=deferred+A.Inspect(collector).pending
        while A.Stats().pending>0 do tick() frames=frames+1 assert(frames<1000) end
    end
end
local rows=read("Statistics")
for i,k in ipairs({"Damage","Healing","ResurrectionOffers"}) do
    local order={}
    for id,r in pairs(ref) do
        assert(rows[id][fields[k]]==r[i])
        order[#order+1]=id
    end
    table.sort(order,function(a,b)
        if ref[a][i]==ref[b][i] then return a<b end
        return ref[a][i]>ref[b][i]
    end)
    local actual=read("Rows"..i)
    assert(#actual==#order)
    for j,id in ipairs(order) do assert(actual[j][fields.Guid]==id) end
end
assert(not read("Incomplete") and not A.Report():find("INCOMPLETE") and not A.Report():find("errors=[1-9]"),A.Report())
local after=draws()
for i=1,30 do tick() end
assert(draws()==after)
print("deferred past first drain",deferred)
print("input accepted excluded depth frames draws idle",6000,accepted,6000-accepted,depth,frames,after-first,draws()-after)
for j=1,520 do hit("B",1) end
while A.Stats().pending>0 do tick() end
assert(read("Incomplete") and A.Report():find("dropped=8"),A.Report())
click(4) assert(window().body.Text:find("неполные")) press(1)
click(5) press(3)
for j=1,513 do
    raid[8]="guest"..j
    fire("RAID_ROSTER_UPDATE")
    hit(raid[8],1)
    if j%48==0 then run() end
end
run()
assert(#read("Rows1")==512 and not read("Statistics").guest513 and read("Incomplete"))
click(4) assert(window().body.Text:find("guest1")) press(1)
click(5) press(3)
raid[8]="H" fire("RAID_ROSTER_UPDATE") run()
local function cycle()
    edit() resume()
    hit("B",1) run()
    click(5) press(3)
    click(5)
    local abandoned=window().actions[3].scripts.OnClick
    assert(R.UnloadScene(scene.id))
    assert(w.GameEvents.refs==0 and A.Stats().owners==0 and V.Stats().references==0 and w.Dialogs.Stats()==0)
    assert(R.LoadScene(scene.id)) run()
    hit("B",2) run()
    abandoned(window().actions[3],"LeftButton") run()
    check(1,"B2")
    return #mock.frames()
end
local warm=cycle()
for j=1,10 do assert(cycle()==warm) end
print("warm and after 10",warm,#mock.frames())
edit()
assert(P.Rename(scene.id,"Other"))
for id,g in pairs(P.Get().graphs) do
    assert(w.Graph.Rename(id,"New "..id))
    for _,n in ipairs(g.nodes) do
        if n.type=="List.Take" then assert(w.Graph.Configure(id,n.id,{count=3})) end
        if n.type=="Chat.PreviewList" then assert(w.Graph.Configure(id,n.id,{channel="RAID"})) end
    end
end
assert(w.Storage.Save() and mock.boot())
w=WoWUIStudio
P,R,A,E,V,S=w.Project,w.Runtime,w.GraphRuntime,w.Editor,w.Views,w.State
w.StatisticsDemo=nil
local sent=0
function MouseIsOver() return true end
function SendChatMessage(text,channel)
    assert(channel=="RAID" and text==window().body.Text and #text<=240)
    sent=sent+1
end
local function drain() for i=1,25 do tick() end end
drain()
check(1)
for i,id in ipairs(raid) do hit(id,i) end
drain()
click(4) drain()
assert(window().body.Text=="Урон • 1. H 8 • 2. G 7 • 3. F 6",window().body.Text)
assert(sent==0)
local send=window().actions[3]
send.scripts.OnMouseUp(send,"LeftButton")
assert(sent==1)
edit()
local other=assert(P.CreateObject("scene-main","External"))
local shared=assert(P.AddComponent(other,"Behavior",{graphId=next(scene.statsLab.graphs)}))
local plan=assert(P.PlanDelete(scene.id))
assert(#plan.conflicts>0 and not P.CommitDelete(plan))
P.CancelDeletes()
assert(P.RemoveComponent(shared) and P.RemoveScene(scene.id))
assert(not next(P.Get().graphs) and not next(P.Get().records) and not next(P.Get().templates))
print("Combat Statistics OK")
