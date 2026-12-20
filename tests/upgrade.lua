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
local original=w.Project.Get()
local function same(a,b)
    if type(a)~="table" then return a==b end
    for k,v in pairs(a) do if not same(v,b[k]) then return false end end
    for k in pairs(b) do if a[k]==nil then return false end end
    return true
end
assert(mock.boot())
w=WoWUIStudio
local P=w.Project
assert(same(original,P.Get()))
assert(not w.SetHunterExample and WoWUIStudioDB.hunterExample)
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
