local mock,run,window,press,click,graph,play,object,roster=assert(loadfile("tests/dialogs.lua"))("helpers")
local w=WoWUIStudio
local P,R,G,X,E=w.Project,w.Runtime,w.Graph,w.Transfer,w.Editor
E.open=true E.select=function() end
assert(w.Command("statsdemo create"))
local scene=P.Get().scenes[2]
local original=assert(P.ExportScene(scene.id))
print("Original",#original,#X.Parts(original))
local gid=next(P.Get().graphs)
assert(G.View(gid,17,43,1.3))
assert(P.ExportScene(scene.id)==original)
local label="Заголовок\nui-875"
for id,g in pairs(P.Get().graphs) do
    if g.name:find("^View / ") then
        assert(G.Configure(id,g.nodes[13].id,{value=label}))
        break
    end
end
local n=assert(G.Add(gid,"String",{value=label},0,0))
local group=assert(G.Group(gid,"create","Запас",{[n]=true}))
assert(G.Group(gid,"toggle",group))
local obj=scene.objects[1]
assert(P.SetGroupAlpha(obj.id,.75))
local ref=assert(w.State.Edit("add",scene.id,nil,"Ссылка","ObjectRef",obj.id))
local text=assert(P.ExportScene(scene.id))
assert(P.ExportScene(scene.id)==text)
local parts=X.Parts(text)
print("Modified",#text,#parts)
local bag={}
local badParts=X.Parts(original)
assert(not pcall(X.Receive,{[1]="different"},badParts[1]))
local deep={}
local cursor=deep
for i=1,34 do cursor[1]={} cursor=cursor[1] end
assert(not pcall(X.Encode,deep))
assert(not pcall(X.Encode,{v=string.rep("x",4097)}))
assert(not X.Receive(bag,parts[2]) and not X.Receive(bag,parts[2]))
assert(not pcall(X.Receive,bag,X.Parts(original)[1]))
assert(not pcall(X.Receive,bag,parts[1].."x"))
for i=#parts,2,-1 do assert(not X.Receive(bag,parts[i])) end
assert(X.Receive(bag,parts[1])==text)
local before=P.Get().nextId
for _,bad in ipairs({text:sub(1,-2),text.."x",text:gsub("WUIS1","WUIS2"),string.rep("x",X.limit+1)}) do
    assert(not P.PlanImport(bad))
end
for _,mutate in ipairs({
    function(d) d.scene.marker="x" end,
    function(d) d.scene.objects[2].id=obj.id end,
    function(d) d.scene.variables[ref].default="ui-875" end,
    function(d) d.graphs[gid]=nil end,
    function(d) d.templates={} end,
    function(d) d.records={} end,
    function(d) d.graphs[gid].nodes[1].version=999 end,
    function(d) d.scene.objects[1].parentId=obj.id end
}) do
    local d=X.Decode(text)
    mutate(d)
    assert(not P.PlanImport(X.Encode(d)))
end
assert(not P.CommitImport(assert(P.PlanImport(text)),original))
mock.combat(true)
assert(not P.PlanImport(text))
mock.combat(false)
assert(P.Get().nextId==before)
local locked=assert(P.PlanImport(text))
mock.combat(true)
assert(not P.CommitImport(locked,text))
mock.combat(false)
assert(P.Get().nextId==before)
local stale=assert(P.PlanImport(text))
assert(P.Rename(scene.id,"Статистика боя"))
assert(not P.CommitImport(stale,text) and P.Get().nextId==before)
local plan=assert(P.PlanImport(text))
assert(plan.summary:find("Chat.PreviewList"))
local id=assert(P.CommitImport(plan,text))
assert(not P.CommitImport(plan,text))
local function verify(id)
    local idx=w.Model.index(P.Get())
    local copy=idx.scenes[id]
    assert(not copy.enabled and copy.pendingReview and not copy.marker and not copy.statsLab and not copy.alias)
    assert(not R.LoadScene(id))
    assert(copy.objects[1].id~=obj.id and copy.objects[1].groupAlpha==.75)
    for _,v in pairs(copy.variables) do
        if v.name=="Ссылка" then assert(v.default==copy.objects[1].id) end
    end
    local doc=X.Decode(assert(P.ExportScene(id)))
    assert(#w.State.Keys(doc.graphs)==5 and #w.State.Keys(doc.templates)==3 and #w.State.Keys(doc.records)==1)
    local found,total=0,0
    for _,g in pairs(doc.graphs) do
        total=total+#g.nodes
        for _,n in ipairs(g.nodes) do if n.config.value==label then found=found+1 end end
        for _,group in ipairs(g.groups or {}) do assert(not group.enabled and G.Find(g,group.members[1])) end
    end
    assert(found==2 and total==213)
end
verify(id)
assert(P.CommitImport(assert(P.PlanImport(text)),text)~=id)
assert(P.RemoveScene(scene.id))
assert(mock.boot())
w=WoWUIStudio
P,R,G,X,E=w.Project,w.Runtime,w.Graph,w.Transfer,w.Editor
verify(id)
WoWUIStudioDB=nil
assert(mock.boot())
w=WoWUIStudio
P,R,G,X,E=w.Project,w.Runtime,w.Graph,w.Transfer,w.Editor
E.open=true
id=assert(P.CommitImport(assert(P.PlanImport(text)),text))
verify(id)
assert(P.TrustScene(id,P.Revision()))
assert(R.LoadScene(id))
E.open=nil
w.GraphRuntime.Sync()
assert(w.GraphRuntime.Stats().instances==5,w.GraphRuntime.Report())
E.open=true
local custom=assert(P.CreateScene("Связи"))
local owner=assert(P.CreateObject(custom,"Владелец"))
local record=assert(w.State.Edit("add",nil,nil,"RecordA"))
local field=assert(w.State.Edit("add",record,nil,"Ref","ObjectRef",owner))
local parent=assert(w.State.Edit("add",nil,nil,"RecordB"))
local nested=assert(w.State.Edit("add",parent,nil,"Inner",record))
assert(w.State.Edit("add",custom,nil,"State",parent))
local second=assert(P.CreateObject(custom,"Второй"))
local shared=assert(G.Create("Общий"))
local start=assert(G.Add(shared,"Start"))
local log=assert(G.Add(shared,"Log.String"))
local val=assert(G.Add(shared,"String",{value="ui-875"}))
assert(G.Link(shared,start,"exec",log,"enter"))
assert(G.Link(shared,val,"value",log,"value"))
for _,id in ipairs({owner,second}) do assert(P.AddComponent(id,"Behavior",{graphId=shared})) end
local textId=assert(P.AddComponent(owner,"Text"))
assert(P.SetBinding(textId,"text",{source="Unit.Name",params={unit="player"},converter={type="Identity"}}))
local pack=assert(P.ExportScene(custom))
local new=assert(P.CommitImport(assert(P.PlanImport(pack)),pack))
local doc=X.Decode(assert(P.ExportScene(new)))
local sharedCopy=doc.scene.objects[1].components[2].properties.graphId
assert(sharedCopy~=shared and doc.scene.objects[2].components[2].properties.graphId==sharedCopy)
assert(#w.State.Keys(doc.graphs)==1 and doc.graphs[sharedCopy])
assert(doc.scene.objects[1].components[3].bindings.text.params.unit=="player")
local _,cell=next(doc.scene.variables)
local _,inner=next(cell.default)
local _,target=next(inner)
assert(target~=owner and target==doc.scene.objects[1].id)
print("Sharing, isolated dependencies, rejection and reload OK")
