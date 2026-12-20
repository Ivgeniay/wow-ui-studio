-- Optional integration check. Pass the extracted WoWUIStudio folder from 0.10.0.
local old=assert(...,"path to extracted 0.10.0 addon")
local mock=assert(loadfile("tests/components.lua"))("editor")
dofile("tests/view_mock.lua")(mock)
local open,load=io.lines,dofile
local function path(s) return (s:gsub("^addon/WoWUIStudio/",old.."/")) end
io.lines=function(s) return open(path(s)) end
dofile=function(s) return load(path(s)) end
assert(mock.boot())
io.lines,dofile=open,load
local w=WoWUIStudio
w.Editor.open=true
w.Editor.select=function() end
assert(w.Command("statsdemo create"))
local scene=w.Project.Get().scenes[2].id
local other=assert(w.Project.CreateScene("Авторская"))
assert(w.Project.CreateObject(other,"?Урон"))
assert(w.Command("smoke create"))
WoWUIStudioDB.hunterExample=true
local packet
if select(2,...)=="0.11.2" then
    local P,G=w.Project,w.Graph
    assert(P.SetAlias(scene,"mine"))
    assert(P.Rename(scene,"Моя таблица"))
    assert(P.SetComponentProperties(P.Get().scenes[2].objects[1].components[1].id,{anchoredPositionX=42}))
    for id,g in pairs(P.Get().graphs) do
        for _,n in ipairs(g.nodes) do
            if n.type=="List.Take" then assert(G.Configure(id,n.id,{count=3})) end
            if n.type=="Chat.PreviewList" then assert(G.Configure(id,n.id,{channel="CURRENT"})) end
            if n.type=="On.Damage" then
                assert(G.Rename(id,"Другой граф"))
                assert(G.Group(id,"create","Группа",{[n.id]=true}))
            end
        end
    end
    packet=assert(P.ExportScene(scene))
    assert(packet:find("WUIS1:7:30300:0.11.2:",1,true)==1)
end
local original=w.Project.Get()
local function same(a,b)
    if type(a)~="table" then return a==b end
    for k,v in pairs(a) do if not same(v,b[k]) then return false end end
    for k in pairs(b) do if a[k]==nil then return false end end
    return true
end
if packet then
    function GetNumPartyMembers() return 0 end
    function GetNumRaidMembers() return 0 end
    function UnitGUID(unit) return ({player="A",pet="P"})[unit] end
    function UnitName() return "Hero" end
end
assert(mock.boot())
w=WoWUIStudio
local P=w.Project
assert(same(original,P.Get()))
assert(not w.SetHunterExample and WoWUIStudioDB.hunterExample)
if packet then
    local doc=w.Model.index(original).scenes[scene]
    local rows,damage
    for id,v in pairs(doc.variables) do if v.name=="Rows1" then rows=id end end
    for id,f in pairs(original.records[doc.statsLab.record].fields) do if f.name=="Damage" then damage=id end end
    local function verifyHit(src,amount,expected)
        local delivered=0
        for _,f in ipairs(mock.frames()) do
            if f.events.COMBAT_LOG_EVENT_UNFILTERED then
                delivered=delivered+1
                f.scripts.OnEvent(f,"COMBAT_LOG_EVENT_UNFILTERED",1,"SWING_DAMAGE",src,
                    src=="A" and "Hero" or "Pet",0,"enemy","Target",0,amount,0)
            end
        end
        assert(delivered==1)
        for i=1,20 do
            if w.GraphRuntime.Stats().pending==0 then break end
            for _,f in ipairs(mock.frames()) do if f.scripts.OnUpdate then f.scripts.OnUpdate(f,.02) end end
        end
        local list=w.State.Read(scene,rows)
        assert(#list==1 and list[1][damage]==expected,w.GraphRuntime.Report())
    end
    verifyHit("A",100,100)
    verifyHit("P",40,100)
    w.Editor.open=true
    w.GraphRuntime.Pause()
    local function update(id)
        local before=P.Get()
        local plan=assert(P.StatisticsPets(before,id))
        assert(#plan.changes==8 and same(before,P.Get()))
        local rev=P.Revision()
        assert(not P.ApplyStatisticsPets(id,rev-1))
        mock.combat(true)
        assert(not P.ApplyStatisticsPets(id,rev))
        mock.combat(false)
        assert(same(before,P.Get()))
        assert(P.ApplyStatisticsPets(id,rev))
        for _,change in ipairs(plan.changes) do change.edge.out=change.out end
        local g=before.graphs[plan.graph]
        g.generation=g.generation+1
        assert(same(before,P.Get()) and w.Graph.Compile(g,before))
        assert(not P.ApplyStatisticsPets(id,P.Revision()) and same(before,P.Get()))
    end
    local plan=assert(P.StatisticsPets(original,scene))
    local obj=assert(P.CreateObject(other,"External"))
    local shared=assert(P.AddComponent(obj,"Behavior",{graphId=plan.graph}))
    assert(not P.ApplyStatisticsPets(scene,P.Revision()))
    assert(P.RemoveComponent(shared))
    update(scene)
    w.Editor.open=nil
    w.GraphRuntime.Sync()
    verifyHit("P",10,110)
    w.Editor.open=true
    w.GraphRuntime.Pause()
    assert(not P.PlanImport((packet:gsub("0%.11%.2:","0.11.3:",1))))
    assert(not P.PlanImport(packet.."!"))
    local function import(text)
        local id=assert(P.CommitImport(assert(P.PlanImport(text)),text))
        local s=w.Model.index(P.Get()).scenes[id]
        assert(s.pendingReview and not s.statsLab and not w.Runtime.IsSceneLoaded(id))
        return id
    end
    local copy=import(packet)
    update(copy)
    assert(not w.Runtime.LoadScene(copy))
    local fresh=assert(P.ExportScene(copy))
    assert(fresh:find("WUIS1:7:30300:0.12.0:",1,true)==1)
    local again=import(fresh)
    assert(not P.StatisticsPets(P.Get(),again))
    local manual=import(packet)
    local fix=assert(P.StatisticsPets(P.Get(),manual))
    for j,c in ipairs(fix.changes) do
        local e=c.edge
        assert(w.Graph.Link(fix.graph,e.from,c.out,e.to,e.input,true))
        if j==1 then assert(not P.ApplyStatisticsPets(manual,P.Revision())) end
    end
    local data=P.Get()
    assert(w.Graph.Compile(data.graphs[fix.graph],data))
    assert(mock.boot() and same(data,WoWUIStudio.Project.Get()))
    print("0.11.2 project, WUIS1, preview, isolation, trust, eight changes, manual repair and reload OK")
    return
end
if select(2,...)=="0.11.1b" then
    local preview=false
    for _,g in pairs(P.Get().graphs) do
        for _,n in ipairs(g.nodes) do
            if n.type=="Chat.PreviewList" then assert(n.config.channel=="LOCAL") preview=true end
        end
    end
    assert(preview and mock.boot() and same(original,WoWUIStudio.Project.Get()))
    print("0.11.1b explicit LOCAL, IDs and reload OK")
    return
end
if select(2,...)=="0.11.0" then
    assert(#P.StatisticsTitles(P.Get(),scene)==0 and mock.boot() and same(original,WoWUIStudio.Project.Get()))
    print("0.11.0 upgrade and reload OK")
    return
end
assert(#P.StatisticsTitles(P.Get(),scene)==3)
w.Editor.open=true
assert(P.RepairStatisticsTitles(scene,P.Revision()))
local fixed=P.Get()
for _,change in ipairs(P.StatisticsTitles(original,scene)) do
    local g=original.graphs[change.graph]
    g.generation=g.generation+1
    w.Graph.Find(g,change.node).config.value=change.title
end
assert(same(original,fixed))
assert(mock.boot() and same(fixed,WoWUIStudio.Project.Get()))
print("0.10.0 project, Smoke, custom scene, targeted repair and reload OK")
