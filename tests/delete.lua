local mock=assert(loadfile("tests/components.lua"))("editor")
local m=mock.methods
dofile("tests/view_mock.lua")(mock)
local script=m.SetScript
function m:SetScript(k,v)
    if InCombatLockdown() then assert(k=="OnUpdate") self.scripts[k]=v else script(self,k,v) end
end
assert(mock.boot())
local w=WoWUIStudio
local P,R,S,V,A,E=w.Project,w.Runtime,w.State,w.Views,w.GraphRuntime,w.Editor
E.open=true
E.select=function() end
assert(w.Command("viewdemo create"))
local scene=P.Get().scenes[2]
assert(P.RemoveScene(scene.id))
assert(not next(P.Get().graphs))
local G=w.Graph
local function plan(id) return assert(P.PlanDelete(id)) end
local function object(s,n,parent) return assert(P.CreateObject(s,n,parent)) end
local function add(o,t,p) return assert(P.AddComponent(o,t,p)) end
assert(w.Command("viewdemo create"))
scene=P.Get().scenes[2]
local other=assert(P.CreateScene("View Lab"))
local outside=object(other,"Shared")
local view=scene.objects[1].components[2].properties
add(outside,"CollectionView",view)
local graph=scene.objects[1].components[3].properties.graphId
local behavior=add(outside,"Behavior",{graphId=graph})
assert(P.SetObjectEnabled(outside,false))
local unrelated=assert(G.Create("View Lab / Ranking"))
assert(G.Add(unrelated,"String",{value=scene.id},0,0))
assert(R.UnloadScene(scene.id))
local p=plan(scene.id)
assert(#p.conflicts>0 and p.conflicts[1].users[behavior])
assert(not P.CommitDelete(p))
p=assert(P.ResolveDelete(plan(scene.id),1,"detach"))
assert(#p.changes==1 and #p.conflicts==0 and P.CommitDelete(p))
local data=P.Get()
assert(data.templates[view.templateId] and data.records[scene.viewLab.record])
assert(data.graphs[unrelated] and not data.graphs[graph] and P.Validate(data))
assert(w.Model.index(data).components[behavior].properties.graphId=="")
local root=object(other,"Parent")
local child=object(other,"Child",root)
local label=add(child,"Text")
local replacement=add(outside,"Text")
local n=assert(G.Add(unrelated,"Set.Text.text",{target=label},10,0))
local saved,rev=WoWUIStudioDB.project,P.Revision()
p=plan(root)
local ref=p.conflicts[1]
assert(ref.node==n and ref.label:find("Parent / Child / Text") and ref.options[replacement])
assert(not P.RemoveObject(root) and P.Revision()==rev and saved==WoWUIStudioDB.project)
assert(P.Rename(root,"New") and not P.CommitDelete(p))
p=plan(root)
mock.combat(true)
assert(not P.CommitDelete(p))
mock.combat(false)
assert(not P.CommitDelete(p))
p=assert(P.ResolveDelete(plan(root),1,replacement))
assert(P.CommitDelete(p) and not P.CommitDelete(p))
assert(G.Find(P.Get().graphs[unrelated],n).config.target==replacement)
local variable=assert(S.Edit("add",other,nil,"Local","Number"))
local spare=assert(G.Create("No users"))
assert(G.Add(spare,"Variable.Get",{var=variable},0,0))
assert(G.Remove(unrelated,n))
assert(R.LoadScene(other))
local function ready() return assert(P.ResolveDelete(plan(other),1,"include")) end
saved,rev=WoWUIStudioDB.project,P.Revision()
local sync=A.Sync
A.Sync=function(idx) sync(idx) error("test synchronization") end
assert(not P.CommitDelete(ready()))
A.Sync=sync
assert(R.IsSceneLoaded(other) and P.Revision()==rev and saved==WoWUIStudioDB.project)
p=ready()
WoWUIStudioDB.project={}
assert(not P.CommitDelete(p) and P.Revision()==rev)
WoWUIStudioDB.project=saved
assert(P.CommitDelete(ready()))
assert(mock.boot() and #WoWUIStudio.Project.Get().scenes==1)
P,R=WoWUIStudio.Project,WoWUIStudio.Runtime
local function cycle()
    local s=assert(P.CreateScene("Cycle"))
    object(s,"child",object(s,"root"))
    assert(R.LoadScene(s) and P.RemoveScene(s))
    return #mock.frames()
end
local warm=cycle()
for i=1,10 do assert(cycle()==warm) end
print("Delete OK, frames warm/10",warm,#mock.frames())
local studio=WoWUIStudio
S=studio.State
studio.Editor.open=true
local demo=assert(P.CreateScene("Use"))
local item=object(demo,"Nested")
local target=add(item,"Text")
local row=assert(S.Edit("add",nil,nil,"Link"))
local field=assert(S.Edit("add",row,nil,"Object","ObjectRef",item))
local main="scene-main"
local nested=assert(S.Edit("add",main,nil,"Link",row))
local direct=assert(S.Edit("add",main,nil,"Target","ComponentRef",target))
local internal=assert(S.Edit("add",demo,nil,"Self","ComponentRef",target))
p=plan(demo)
assert(#p.conflicts==3 and not P.RemoveScene(demo))
for i=1,3 do p=assert(P.ResolveDelete(p,1,"self")) end
assert(P.CommitDelete(p))
data=P.Get()
assert(data.scenes[1].variables[nested].default[field]=="self")
assert(data.scenes[1].variables[direct].default=="self")
assert(data.records[row].fields[field].default=="self")
print("Nested typed references OK")
local failure=assert(P.CreateScene("Rollback"))
local owner=object(failure,"Probe")
local once=true
assert(studio.Components.Register("FailOnce",{
    defaults=function() return {} end,validate=function() return true end,
    create=function() return {OnDestroy=function()
        if once then once=false error("injected cleanup error") end
    end} end}))
add(owner,"FailOnce")
assert(R.LoadScene(failure))
rev,saved=P.Revision(),WoWUIStudioDB.project
p=plan(failure)
local original=P.Validate
P.Validate=function() return nil,"injected validation error" end
assert(not P.CommitDelete(p))
P.Validate=original
p=plan(failure)
saved.name="external"
assert(not P.CommitDelete(p))
saved.name=P.Get().name
assert(not P.RemoveScene(failure) and not once)
assert(saved==WoWUIStudioDB.project and P.Revision()==rev and R.GetObject(owner).active)
assert(P.RemoveScene(failure))
print("Rollback OK")
