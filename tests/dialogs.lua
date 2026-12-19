local mock=assert(loadfile("tests/components.lua"))("editor")
local m=mock.methods
dofile("tests/view_mock.lua")(mock)
UISpecialFrames={}
function m:GetScript(k) return self.scripts[k] end
function m:IsVisible() return self.shown end
function m:SetFrameStrata(s) self.strata=s end
local script=m.SetScript
function m:SetScript(k,v)
    if InCombatLockdown() then assert(k=="OnUpdate") self.scripts[k]=v else script(self,k,v) end
end
local group={}
function GetNumPartyMembers() return #group end
function GetNumRaidMembers() return 0 end
function UnitGUID(u) return u=="player" and "me" or group[tonumber(u:match("%d+"))] end
function UnitName(u) return u end
assert(mock.boot())
local w=WoWUIStudio
local P,R,A,G,S,D,E=w.Project,w.Runtime,w.GraphRuntime,w.Graph,w.State,w.Dialogs,w.Editor
local function run()
    for j=1,20 do
        if A.Stats().pending==0 then return end
        for _,f in ipairs(mock.frames()) do if f.scripts.OnUpdate then f.scripts.OnUpdate(f,.02) end end
    end
    error("scheduler")
end
local function roster(...)
    group={...}
    for _,f in ipairs(mock.frames()) do
        if f.events.PARTY_MEMBERS_CHANGED then f.scripts.OnEvent(f,"PARTY_MEMBERS_CHANGED") end
    end
    run()
end
local function window()
    for _,f in ipairs(mock.frames()) do if f.name=="WUISRequest" then return f end end
end
local function press(i)
    local f=window().actions[i]
    assert(f.shown and window().shown)
    local fn=assert(f.scripts.OnClick)
    fn(f,"LeftButton")
    run()
    return function() fn(f,"LeftButton") run() end
end
local function click(i)
    for _,f in ipairs(mock.frames()) do
        if f.kind=="Button" and f.shown and f.scripts.OnClick and f.Parent~=window() then
            i=i-1
            if i==0 then f.scripts.OnClick(f,"LeftButton") run() return end
        end
    end
    error("Button")
end
local function graph(name)
    local id=assert(G.Create(name))
    local function node(key,c) return assert(G.Add(id,key,c,0,0)) end
    local function wire(a,out,b,input) return assert(G.Link(id,a,out,b,input or "enter")) end
    return id,node,wire
end
local function play(s)
    E.open=nil
    assert(R.LoadScene(s))
    run()
end
local function object(s,g)
    local o=assert(P.CreateObject(s,"Input"))
    assert(P.AddComponent(o,"Button"))
    return assert(P.AddComponent(o,"Behavior",{graphId=g}))
end
local function test()
    E.open=true
    local s=assert(P.CreateScene("Dialogs"))
    local map=assert(S.Edit("add",s,nil,"Statistics","Map<String,Number>"))
    local g,n,l=graph("Roster")
    local event=n("On.GroupChanged")
    local branch=n("Branch")
    l(event,"exec",branch)
    l(event,"countChanged",branch,"condition")
    l(branch,"yes",n("Dialog.Confirm"))
    local result=n("On.DialogResult")
    branch=n("Branch")
    l(result,"exec",branch)
    l(result,"confirmed",branch,"condition")
    l(branch,"yes",n("Map.Clear",{var=map}))
    local put=n("Map.Upsert",{var=map})
    l(n("Click"),"exec",put)
    l(n("String",{value="A"}),"value",put,"key")
    l(n("Number",{value=7}),"value",put,"value")
    local id=object(s,g)
    play(s)
    assert(A.Inspect(id),A.Report())
    assert(D.Stats()==0)
    roster("A") roster("B")
    local stale=window().actions[3].scripts.OnClick
    roster("B","C")
    stale(nil,"LeftButton")
    assert(D.Stats()==1 and not window().scripts.OnKeyDown)
    click(1)
    press(2)
    assert(S.Read(s,map).A==7)
    roster("D","C")
    assert(D.Stats()==0)
    roster()
    window().scripts.OnHide()
    run()
    assert(S.Read(s,map).A==7)
    mock.combat(true)
    roster("F")
    assert(select(2,D.Stats())==0)
    mock.combat(false)
    D.Event("PLAYER_REGEN_ENABLED")
    local again=press(3)
    click(1)
    again()
    assert(S.Read(s,map).A==7)
    roster()
    press(3)
    assert(not next((S.Read(s,map))))
    roster("Y")
    stale=window().actions[3].scripts.OnClick
    assert(R.UnloadScene(s) and D.Stats()==0)
    play(s)
    click(1)
    stale(nil,"LeftButton")
    run()
    assert(S.Read(s,map).A==7)
    assert(R.UnloadScene(s))
    E.open=true
    s=assert(P.CreateScene("Overflow"))
    g,n,l=graph("Burst")
    l(n("Start"),"exec",n("Dialog.Confirm"))
    for j=1,9 do object(s,g) end
    play(s)
    assert(D.Stats()==8 and D.overflow==1)
    press(1)
    assert(D.Stats()==7)
    A.Pause()
    assert(D.Stats()==0)
    local function cycle()
        assert(R.UnloadScene(s))
        play(s)
        assert(D.Stats()==8)
        assert(R.UnloadScene(s))
        local stats=A.Stats()
        assert(D.Stats()==0 and stats.subscriptions+stats.owners+stats.handlers+stats.pending==0)
        local scripts=0
        for _,f in ipairs(mock.frames()) do for _ in pairs(f.scripts) do scripts=scripts+1 end end
        return #mock.frames().."/"..scripts
    end
    local warm=cycle()
    for j=1,10 do assert(cycle()==warm) end
    print("Dialog frames/scripts warm/10",warm,D.Report())
end
if ...=="helpers" then return mock,run,window,press,click,graph,play,object,roster end
test()
