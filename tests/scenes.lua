local mock,run,window,press,click,graph,play,object,roster=assert(loadfile("tests/dialogs.lua"))("helpers")
local w=WoWUIStudio
local P,R,E=w.Project,w.Runtime,w.Editor
E.open=true
local one=assert(P.CreateScene("Счёт боя"))
local two=assert(P.CreateScene("Счёт боя"))
for _,a in ipairs({"help","edit","scene","demo","PLAY","a b","viewdemo"}) do assert(not P.SetAlias(one,a)) end
assert(P.SetAlias(one,"Stats"))
assert(not P.SetAlias(two,"STATS"))
local o=assert(P.CreateObject(one,"Secure"))
local macro="/say test\n/stopmacro"
assert(P.AddComponent(o,"SecureAction",{left={type="macro",text=macro}}))
local key=assert(P.AddComponent(o,"KeyBinding",{key="F7"}))
local packet=assert(P.ExportScene(one))
local plan=assert(P.PlanImport(packet))
assert(plan.summary:find(macro,1,true) and plan.summary:find("F7"))
local imported=assert(P.CommitImport(plan,packet))
assert(not w.Command("stats on") and w.Command("stats status"))
E.open=nil
assert(not w.Command("scene "..imported.." on"))
assert(w.Command("stats off") and not R.IsSceneLoaded(one))
local ok,why=w.Command('scene "счёт боя" toggle')
assert(not ok and why:find(one,1,true) and why:find(two,1,true))
assert(P.Rename(two,"Другой"))
assert(w.Command('"СЧЁТ боя" on') and R.IsBound(key,"F7"))
for _,bad in ipairs({'scene "Счёт боя off','"Счёт боя" off more','stats down','stats off off'}) do
    assert(not w.Command(bad) and R.IsBound(key,"F7"))
end
mock.combat(true)
assert(not w.Command("stats toggle") and R.IsBound(key,"F7") and not R.Hidden(one))
mock.combat(false)
local function cycle()
    assert(w.Command("scene "..one.." off") and w.Command("stats off"))
    assert(R.Hidden(one) and not R.IsBound(key,"F7"))
    assert(w.Command("STATS toggle") and w.Command("stats on") and R.IsBound(key,"F7"))
    return #mock.frames()
end
local warm=cycle()
for i=1,10 do assert(cycle()==warm) end
assert(w.Command("stats off") and mock.boot())
assert(WoWUIStudio.Command("stats status"):find("видна"))
print("Commands, combat, alias, secure binding warm/10",warm)
