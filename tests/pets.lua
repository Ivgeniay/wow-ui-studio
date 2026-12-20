-- Run through tests/statistics.lua pets.
local mock,run,window,press,click,graph,roster,scene,views,fields,read,fire,log,hit,check,u=...
local w=WoWUIStudio
local P,R,A,E,V=w.Project,w.Runtime,w.GraphRuntime,w.GameEvents,w.Views
local function reset() click(5) press(3) check(1) end
local function swing(id,n)
    assert(fire("COMBAT_LOG_EVENT_UNFILTERED",10,"SWING_DAMAGE",id,"Twin",0,"enemy","Target",0,n,3)==1)
end
local function preview(s)
    click(4) assert(window().body.Text==s,window().body.Text) press(1)
end
swing("wolf",40) run() check(1,"me40")
local p=E.recent
assert(p.SourceGuid=="wolf" and p.SourceName=="Twin" and p.SourceIsGroupMember==false)
assert(p.CreditGuid=="me" and p.CreditName=="Hero" and p.CreditFromPet and p.CreditIsGroupMember)
assert(read("Statistics").me[fields.Name]=="Hero")
hit("me",100,"Hero")
assert(E.recent.CreditFromPet==false and E.recent.CreditFromPetAvailable)
log("SPELL_PERIODIC_DAMAGE","wolf",10,0,"Twin")
run() check(1,"me150") preview("Урон • 1. Hero 150")
assert(E.Report():find("petMatched=2"))
swing("wolf",0) log("SPELL_HEAL","wolf",30,0) log("SPELL_RESURRECT","wolf")
run() check(1,"me150") check(2) check(3)
u.pet=nil
swing("wolf",50) swing("cat",20) swing("npc",99)
assert(E.recent.CreditIsGroupMember==false and not E.recent.CreditGuidAvailable and not E.recent.CreditFromPetAvailable)
hit("me",1,"Hero") run() check(1,"me151")
assert(not read("Incomplete"))
u.pet="new"
swing("new",1) swing("wolf",99)
u.pet="wolf" fire("UNIT_PET","player") run()
assert(w.Dialogs.Stats()==0) check(1,"me152")
reset()
roster("B") press(2)
u.partypet1="wolf" fire("UNIT_PET","party1")
swing("wolf",99) run() check(1)
assert(not E.recent.CreditGuidAvailable and w.Dialogs.Stats()==0)
u.partypet1="cat" fire("UNIT_PET","party1")
hit("me",100,"Hero") hit("B",120,"Friend") run() check(1,"B120","me100")
assert(w.Command("mine off"))
swing("wolf",40) run()
assert(w.Command("mine on")) run()
check(1,"me140","B120")
local bars=0
for i,r in ipairs(V.Inspect(views[1]).rows) do
    for _,v in pairs(r.values) do
        if v.max then bars=bars+1 assert(v.max==140 and v.value==({140,120})[i]) end
    end
end
assert(bars==2)
preview("Урон • 1. Hero 140 • 2. Friend 120")
swing("cat",5) swing("cat",5)
assert(E.recent.CreditGuid=="B")
roster() press(2)
swing("cat",100) hit("B",100) run() check(1,"me140","B130")
reset()
u.fail=true fire("UNIT_PET","player")
hit("me",1,"Hero") swing("wolf",50) run() check(1,"me1")
u.fail=nil u.anonymous=true fire("PLAYER_ENTERING_WORLD")
swing("wolf",1) run() assert(read("Statistics").me[fields.Name]=="Hero")
reset() swing("wolf",1) run() assert(read("Statistics").me[fields.Name]=="me")
u.anonymous=nil
function GetNumRaidMembers() return 2 end
u.raid1,u.raid2,u.raidpet1="me","B","wolf"
fire("RAID_ROSTER_UPDATE") run() press(2)
reset()
swing("cat",2) swing("wolf",3)
u.raid1,u.raid2,u.raidpet1,u.raidpet2="B","me","cat","wolf"
swing("cat",99) -- stale pair must fail
fire("RAID_ROSTER_UPDATE") swing("cat",2) swing("wolf",3) run()
check(1,"me6","B4") assert(w.Dialogs.Stats()==0)
u.raid1=nil fire("RAID_ROSTER_UPDATE") swing("wolf",999)
assert(not E.recent.CreditIsGroupMemberAvailable and E.Report():find("unknown"))
run() check(1,"me6","B4") assert(read("Incomplete"))
u.raid1="B" fire("RAID_ROSTER_UPDATE") run() reset()

-- Legacy graph consumes the original source while the new collector credits its owner.
w.Editor.open=true A.Pause()
local g,node,wire=graph("Legacy")
local event,logger=node("On.Damage"),node("Log.String")
wire(event,"exec",logger) wire(event,"SourceGuid",logger,"value")
local observer=assert(P.AddComponent(assert(P.CreateObject(scene.id,"Old")),"Behavior",{graphId=g}))
w.Editor.open=nil A.Sync() run()
local function cycle()
    local scans,petScans,parsed=E.scans,E.petScans,E.parsed
    local damage,matches=E.damage,E.petHits
    local expected={me=0,B=0}
    local calls=A.Inspect(observer).calls
    for i=1,600 do
        local k=i%5+1
        local src=({"me","wolf","B","cat","npc"})[k]
        local owner=({"me","me","B","B"})[k]
        local n=i%7+1
        if owner then expected[owner]=expected[owner]+n end
        if i%3==0 then swing(src,n)
        else log(i%3==1 and "SPELL_PERIODIC_DAMAGE" or "RANGE_DAMAGE",src,n,0,"Twin") end
        if i%30==0 then run() end
    end
    for id,n in pairs(expected) do assert(read("Statistics")[id][fields.Damage]==n) end
    assert(E.scans==scans and E.petScans==petScans and E.parsed-parsed==600)
    assert(E.damage-damage==600 and E.petHits-matches==240)
    assert(A.Inspect(observer).calls-calls==600 and not A.Report():find("dropped="))
    assert(not read("Incomplete") and not A.Report():find("errors=[1-9]"))
    reset()
    assert(R.UnloadScene(scene.id) and E.refs==0 and V.Stats().references==0)
    assert(R.LoadScene(scene.id)) run() check(1)
    local s=A.Stats()
    local scripts,logs=0,0
    for _,f in ipairs(mock.frames()) do
        for _ in pairs(f.scripts) do scripts=scripts+1 end
        if f.events.COMBAT_LOG_EVENT_UNFILTERED then logs=logs+1 end
    end
    assert(logs==1 and s.pending==0)
    return table.concat({E.scans-scans,E.petScans-petScans,s.handlers,s.subscriptions,E.refs,#mock.frames(),V.Stats().references,scripts,logs},"/")
end
local warm=cycle()
for i=1,10 do assert(cycle()==warm) end
print("Pets OK, 11 x 600. scans/petScans/handlers/subscriptions/refs/frames/viewRefs/scripts/CLEU",warm)
