local mock=assert(loadfile("tests/components.lua"))("editor")
local withView=...=="views"
if withView then dofile("tests/view_mock.lua")(mock) end
local party,raid={},{}
function GetNumPartyMembers() return #party end
function GetNumRaidMembers() return #raid end
function UnitGUID(u)
    if u=="player" then return "0x1" end
    return (u:match("raid") and raid or party)[tonumber(u:match("%d+"))]
end
function UnitName() return "Twin" end
function UnitClass() return "Class" end
local m=mock.methods
local script=m.SetScript
function m:SetScript(k,v)
    if InCombatLockdown() then assert(self.kind=="Frame" and k=="OnUpdate") self.scripts[k]=v
    else script(self,k,v) end
end
local function fire(key,...)
    local n=0
    for _,f in ipairs(mock.frames()) do
        if f.events[key] then n=n+1 f.scripts.OnEvent(f,key,...) end
    end
    return n
end
local function tick()
    for _,f in ipairs(mock.frames()) do if f.scripts.OnUpdate then f.scripts.OnUpdate(f,.01) end end
end
assert(mock.boot())
local initial=WoWUIStudio
local oldGraph=assert(initial.Graph.Create("Before migration"))
local oldNode=assert(initial.Graph.Add(oldGraph,"Start",{},12,34))
local oldObject=assert(initial.Project.CreateObject("scene-main","Before migration"))
local oldBehavior=assert(initial.Project.AddComponent(oldObject,"Behavior",{graphId=oldGraph}))
local old=WoWUIStudioDB.project
old.graphs[oldGraph].variables=nil
local oldNext=old.nextId
old.schemaVersion,old.records,old.scenes[1].variables=5,nil,nil
assert(mock.boot() and WoWUIStudioDB.project.schemaVersion==7)
local w=WoWUIStudio
local P,R,G,S,A,E=w.Project,w.Runtime,w.Graph,w.State,w.GraphRuntime,w.GameEvents
local migrated=P.Get()
assert(migrated.nextId==oldNext and migrated.graphs[oldGraph].variables)
assert(G.Find(migrated.graphs[oldGraph],oldNode).position.y==34)
assert(A.Inspect(oldBehavior).graph==oldGraph)
assert(P.RemoveObject(oldObject) and G.Delete(oldGraph))
local scene=assert(P.CreateScene("custom"))
local g=assert(G.Create("Collector"))
local function node(key,c) return assert(G.Add(g,key,c)) end
local function link(a,out,b,input) return assert(G.Link(g,a,out,b,input or "enter")) end
local function add(o,name,t,v) return assert(S.Edit("add",o,nil,name,t,v)) end
assert(not S.Edit("add",nil,nil,"Record"))
w.Editor.open=true
local r=add(nil,"Row")
local dmg=add(r,"Hits","Number")
local heal=add(r,"HP","Number")
local rez=add(r,"Offers","Number")
local name=add(r,"Name","String")
assert(not S.Edit("add",r,nil,"Name","Boolean"))
assert(not S.Edit("add",r,nil,"Bad",r))
local map="Map<String,"..r..">"
local stats=add(scene,"Totals",map)
local groups=add(scene,"Changes","Number")
local localCount=add(g,"Local","Number")
assert(not S.Edit("delete",nil,r))
assert(not S.Edit("delete",r,dmg))
assert(not S.Edit("add",scene,nil,"Bad","Map<Boolean,Number>"))
local function inc(event,out,id)
    local plus=node("Add")
    link(node("Variable.Get",{var=id}),"value",plus,"a")
    link(node("Number",{value=1}),"value",plus,"b")
    local set=node("Variable.Set",{var=id})
    link(plus,"value",set,"value")
    link(event,out,set)
    return set
end
inc(node("On.GroupChanged"),"exec",groups)
for _,spec in ipairs({{"Damage",dmg,"Amount"},{"Heal",heal,"EffectiveAmount"},{"ResurrectionOffer",rez}}) do
    local ev=node("On."..spec[1])
    local branch=node("Branch")
    link(ev,"exec",branch)
    local both=node("AND")
    link(ev,"SourceIsGroupMemberAvailable",both,"a")
    link(ev,"SourceIsGroupMember",both,"b")
    link(both,"value",branch,"condition")
    local get=node("Map.Get",{kind=map})
    link(node("Variable.Get",{var=stats}),"value",get,"source")
    link(ev,"SourceGuid",get,"key")
    local field=node("Record.GetField",{kind=r,field=spec[2]})
    link(get,"value",field,"record")
    local plus=node("Add")
    link(field,"value",plus,"a")
    if spec[3] then link(ev,spec[3],plus,"b") else link(node("Number",{value=1}),"value",plus,"b") end
    local set=node("Record.WithField",{kind=r,field=spec[2]})
    link(get,"value",set,"record")
    link(plus,"value",set,"value")
    local put=node("Map.Upsert",{var=stats})
    link(branch,"yes",put)
    link(ev,"SourceGuid",put,"key")
    link(set,"value",put,"value")
    inc(put,"next",localCount)
    assert(not G.Configure(g,put,{var=localCount}))
end
local function attach(label)
    local o=assert(P.CreateObject(scene,label))
    return assert(P.AddComponent(o,"Behavior",{graphId=g}))
end
local collector=attach("one")
local collector2=attach("two")
local outside=assert(P.CreateObject("scene-main","Foreign"))
local idx=w.Model.index(P.Get())
local ok,why=pcall(A.Check,idx,idx.objects[outside],idx.project.graphs[g])
assert(not ok and why:find("variable scene"))
assert(P.RemoveObject(outside))
assert(not P.RemoveScene(scene))
assert(S.Edit("rename",r,dmg,"Damage"))
assert(S.Edit("rename",nil,r,"TotalsRow"))
assert(S.Edit("rename",scene,stats,"Rows"))
assert(not S.Edit("delete",scene,stats))
assert(P.Validate(P.Get()))
local broken=P.Get()
broken.records[r].version=2
assert(not P.Validate(broken))
assert(not G.Compile(broken.graphs[g],broken))
broken=P.Get()
broken.scenes[2].variables[stats]=nil
assert(not P.Validate(broken) and not G.Compile(broken.graphs[g],broken))
assert(mock.boot())
w=WoWUIStudio
P,R,G,S,A,E=w.Project,w.Runtime,w.Graph,w.State,w.GraphRuntime,w.GameEvents
assert(P.Get().records[r].fields[dmg].name=="Damage")
local function drain()
    local n=0
    while A.Stats().pending>0 do tick() n=n+1 assert(n<100) end
    return n
end
local function read(id,scope) return S.Read(scope or scene,id) end
local function log(sub,src,...)
    assert(fire("COMBAT_LOG_EVENT_UNFILTERED",100,sub,src,"Twin",nil,"0xff","Target",nil,...)==1)
end
local function cycle()
    assert(R.LoadScene(scene))
    assert(A.Stats().instances==2,A.Report())
    assert(read(groups)==0)
    log("SWING_DAMAGE","0x1",1,-1)
    assert(A.Stats().pending==2)
    assert(R.UnloadScene(scene))
    assert(S.Stats()==0 and E.refs==0 and A.Stats().instances==0 and A.Stats().pending==0)
    assert(fire("COMBAT_LOG_EVENT_UNFILTERED")==0)
    local n=0
    for _,f in ipairs(mock.frames()) do for _ in pairs(f.scripts) do n=n+1 end end
    return #mock.frames().."/"..n
end
local warm=cycle()
for j=1,10 do assert(warm==cycle()) end
print("unloaded frames/handlers x10",warm)
assert(R.LoadScene(scene))
local attached
if withView then
    w.Editor.open=true A.Pause()
    local o=assert(P.CreateObject(scene,"Viewer",nil,{sizeDeltaY=150}))
    local sample=assert(P.CreateObject(scene,"Text"))
    assert(P.AddComponent(sample,"Text"))
    local id=assert(P.Template("create",sample,"Label",r))
    local t=P.Get().templates[id]
    t.objects[1].components[2].row={text={source="Item."..dmg}}
    assert(P.Template("save",id,t))
    assert(P.RemoveObject(sample))
    attached=assert(P.AddComponent(o,"CollectionView",{templateId=id}))
    g=assert(G.Create("Sorted"))
    local list="List<"..r..">"
    local vals=node("Map.Values",{kind=map})
    link(node("Variable.Get",{var=stats}),"value",vals,"source")
    local sort=node("List.SortByField",{kind=list,field=dmg,descending=true})
    link(vals,"value",sort,"source")
    local output=node("Set.CollectionView.Items",{kind=list})
    link(sort,"value",output,"value")
    link(node("Variable.Changed",{var=stats}),"exec",output)
    assert(P.AddComponent(o,"Behavior",{graphId=g}))
    w.Editor.open=nil A.Sync()
end
local rev,db=P.Revision(),WoWUIStudioDB.project
local hits,expected,maxDelay,start=E.parsed,{},0,os.clock()
local scans=E.scans
local copy,large,copiedRows=w.Model.copy,0,0
w.Model.copy=function(v,...)
    if type(v)=="table" and v["0x1"] then large=large+1 end
    if type(v)=="table" and v[dmg] then copiedRows=copiedRows+1 end
    return copy(v,...)
end
mock.combat(true)
for batch=1,30 do
    party={batch%2==0 and "0x2" or "0x3"}
    fire("PARTY_MEMBERS_CHANGED")
    fire("PARTY_MEMBERS_CHANGED")
    for j=1,200 do
        local id=({"0x1","0x2","0x3","NPC"})[j%4+1]
        local sub=({"SWING_DAMAGE","SPELL_DAMAGE","RANGE_DAMAGE","SPELL_PERIODIC_DAMAGE","SPELL_HEAL","SPELL_PERIODIC_HEAL","SPELL_RESURRECT"})[j%7+1]
        local key=sub:find("HEAL") and heal or sub:find("RESURRECT") and rez or dmg
        if sub=="SWING_DAMAGE" then log(sub,id,10,-1,1,nil,nil,nil,false)
        else log(sub,id,123,"Spell",1,10,3,nil,true) end
        if id=="0x1" or id==party[1] then
            local row=expected[id] or {[dmg]=0,[heal]=0,[rez]=0}
            expected[id]=row
            row[key]=row[key]+2*(key==dmg and 10 or key==heal and 7 or 1)
        end
        if batch<=15 and j%10==0 then maxDelay=math.max(maxDelay,drain()) end
    end
    if batch%2==0 then maxDelay=math.max(maxDelay,drain()) end
end
drain()
mock.combat(false)
w.Model.copy=copy
local elapsed=os.clock()-start
assert(E.parsed-hits==6000 and large==0 and E.scans-scans==60)
if attached then
    local v=w.Views.Inspect(attached)
    assert(v.count==3 and not v.error and v.rows[1].context.Item[dmg]==16800)
    for i=1,100 do tick() end
    assert(w.Views.Inspect(attached).draws==v.draws)
    print("Replay draws, idle delta, writes",v.draws,0,select(2,read(stats)))
else assert(copiedRows==12000,copiedRows) end
assert(P.Revision()==rev and db==WoWUIStudioDB.project)
local rows,version=read(stats)
assert(version==6000 and not rows.NPC and read(groups)==60,A.Report(collector))
for id,row in pairs(expected) do
    for key,v in pairs(row) do assert(rows[id][key]==v) end
    print(id,row[dmg],row[heal],row[rez])
end
rows["0x1"][dmg]=0
assert(read(stats)["0x1"][dmg]>0)
for _,id in ipairs({collector,collector2}) do
    local info=A.Inspect(id)
    assert(info.calls==6030 and info.over==0 and info.errors==0 and read(localCount,id)==3000)
end
print("6000 input / 12000 deliveries, max drain frames, CPU seconds, input/s",maxDelay,elapsed,math.floor(6000/elapsed))
log("SPELL_MISSED","0x1")
log("SWING_DAMAGE","0x1")
assert(E.rejected==1)
raid={"0x1","0x2","0x4"}
fire("RAID_ROSTER_UPDATE")
log("SWING_DAMAGE","0x4",1)
raid,party={},{}
fire("RAID_ROSTER_UPDATE")
log("SWING_DAMAGE","0x4",1)
drain()
assert(read(stats)["0x4"][dmg]==2)
local saved=UnitGUID
UnitGUID=nil
fire("PLAYER_ENTERING_WORLD")
log("SWING_DAMAGE","0x1",10)
drain()
assert(E.unknown>0 and E.Report():find("Unavailable"))
UnitGUID=saved
fire("PLAYER_ENTERING_WORLD")
for j=1,520 do log("SWING_DAMAGE","0x1",1,-1) end
assert(A.Inspect(collector).drops["On.Damage"]==8 and A.Report(collector):find("INCOMPLETE"))
assert(A.Stats().pending==1024)
print("Overload pending/dropped",A.Stats().pending,A.Inspect(collector).drops["On.Damage"]+A.Inspect(collector2).drops["On.Damage"])
w.Editor.open=true A.Pause()
w.Editor.open=nil A.Sync()
assert(A.Stats().pending==0 and read(stats)["0x4"][dmg]==2)
assert(P.SetComponentEnabled(collector,false))
log("SWING_DAMAGE","0x1",1)
drain()
assert(read(localCount,collector2)==read(localCount,collector)+1)
assert(P.SetComponentEnabled(collector,true))
assert(P.SetComponentProperties(collector,{graphId=""}))
assert(not read(localCount,collector))
assert(R.UnloadScene(scene) and S.Stats()==0)
print("Events, roster, scopes and overflow OK")

-- Exercise public registry contracts with the real mock native callback.
local stops,received={},{}
local function listen(kind)
    local stop=G.events["On."..kind].subscribe({},function(p) received[#received+1]=p end)
    stops[#stops+1]=stop
end
for _,kind in ipairs({"CombatStarted","CombatEnded","GroupChanged","SpellCast","AuraApplied","AuraRemoved","Damage","Heal"}) do listen(kind) end
fire("PLAYER_ENTERING_WORLD")
assert(#received==0)
fire("PLAYER_REGEN_DISABLED")
fire("PLAYER_REGEN_ENABLED")
assert(#received==2 and received[1].value and received[2].value==false)
assert(w.GameData.Stats().observations==1)
local function query(key,guid)
    return G.defs["Group."..key].evaluate(function() return guid end)
end
assert(query("Count").value==1 and query("ContainsGuid","0x1").value)
party={"0x2"} fire("PARTY_MEMBERS_CHANGED")
local before=received[3]
assert(before.countChanged and before.newCount==2 and before.previous[1].Guid=="0x1")
party={"0x3"} fire("PARTY_MEMBERS_CHANGED")
assert(not received[4].countChanged and before.value[2].Guid=="0x2" and query("Members").value[2].Guid=="0x3")
assert(not query("ContainsGuid","0x2").value)
log("SWING_DAMAGE","0x1",1,-1,1,nil,nil,nil,false)
log("SWING_DAMAGE","0x1",1,-1,1,nil,nil,nil,false)
assert(received[5]~=received[6] and not received[5].SpellIDAvailable and received[5].Overkill==0)
assert(received[6].CriticalAvailable and received[6].Critical==false)
log("SPELL_PERIODIC_HEAL",nil,123,"Heal",2,4,0,nil,true)
assert(received[7].Critical and received[7].EffectiveAmount==4 and not received[7].SourceIsGroupMemberAvailable)
log("SPELL_HEAL","0x1",123,"Heal",2,4)
assert(not received[8].EffectiveAmountAvailable and received[8].Amount==4)
for _,sub in ipairs({"SPELL_CAST_SUCCESS","SPELL_AURA_APPLIED","SPELL_AURA_REMOVED"}) do
    log(sub,"0x1",123,"Cast",1)
    assert(received[#received].Subevent==sub and received[#received].SpellID==123)
end
assert(#received==11)
for _,stop in ipairs(stops) do stop() end
assert(w.GameData.Stats().subscriptions==0 and E.refs==0)
print("Transition and availability contracts OK")
