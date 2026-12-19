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
local data=P.Get()
assert(P.Validate(data))
local scene=data.scenes[2]
local view=scene.objects[1].components[2].id
local tag=scene.objects[2].components[2].id
local function run()
    if E.open then E.open=nil A.Sync() end
    local frames=0
    while A.Stats().pending>0 do
        frames=frames+1 assert(frames<50)
        for _,f in ipairs(mock.frames()) do if f.scripts.OnUpdate then f.scripts.OnUpdate(f,.01) end end
    end
end
run()
assert(V.Inspect(view).count==0,A.Report())
local buttons={}
for _,f in ipairs(mock.frames()) do
    if f.kind=="Button" and f.scripts.OnClick then table.insert(buttons,f) end
end
local function click(i)
    local f=assert(buttons[i])
    f.scripts.OnClick(f,"LeftButton")
    run()
end
local function expect(keys,values)
    local rows=V.Inspect(view).rows
    assert(#rows==#keys,V.Report(""))
    for i,r in ipairs(rows) do
        assert(r.context.Key==keys:sub(i,i) and r.context.Index==i)
        local found=false
        for _,p in pairs(r.values) do
            if p.max then assert(p.value==values[i] and p.max==values[1]) found=true end
        end
        assert(found)
    end
end
local rev=P.Revision()
mock.combat(true)
click(1) click(2) click(3)
expect("ABC",{100,60,25})
click(4) expect("BAC",{150,100,25})
click(5) expect("AC",{100,25})
click(6) expect("A",{100})
click(7) expect("",{})
click(8) expect("C",{30})
mock.combat(false)
assert(rev==P.Revision())
click(9) click(9) click(10)
assert(V.Inspect(tag).count==1)
click(11)
assert(V.Inspect(tag).rows[1].context.Item=="Груша")
click(12)
assert(V.Inspect(tag).count==0)
print("View Lab OK",V.Report(""))
local tId=scene.objects[1].components[2].properties.templateId
local t=data.templates[tId]
local root=scene.objects[1]
local p=root.components[2].properties
local key=p.key
local amount=t.objects[1].components[2].row.value.source:match("%.(.+)")
local function list(n)
    local result={}
    for i=1,n do
        local row=S.Default(data,t.itemType)
        row[key],row[amount]="k"..i,n-i+1
        result[i]=row
    end
    return result
end
local function send(items)
    V.Submit(view,items)
    V.Flush()
    return V.Inspect(view)
end
local function edit() E.open=true A.Pause() end
edit()
local input=assert(S.Edit("add",scene.id,nil,"Input","List<"..t.itemType..">"))
assert(P.SetComponentProperties(view,{variable=input}))
local idx=w.Model.index(P.Get())
local graph=idx.project.graphs[root.components[3].properties.graphId]
local valid,why=pcall(A.Check,idx,idx.objects[root.id],graph)
assert(not valid and why:find("Scene List"))
assert(not S.Edit("delete",scene.id,input))
assert(P.SetComponentProperties(view,{variable=""}))
assert(S.Edit("delete",scene.id,input))
assert(not P.Template("delete",tId))
assert(not S.Edit("delete",t.itemType,key))
assert(not P.AddComponent(root.id,"SecureAction"))
assert(not P.Template("create",root.id,"Forbidden","String"))
assert(not P.SetComponentProperties(view,{variable=scene.objects[2].components[2].properties.variable}))
local broken=w.Model.copy(t)
broken.objects[2].parentId=root.id
assert(not P.Template("save",tId,broken))
local dup=assert(P.Template("duplicate",tId))
assert(P.Template("rename",dup,"Copy"))
assert(P.Get().templates[tId].name=="Ranking")
assert(P.Template("delete",dup))
assert(S.Edit("rename",t.itemType,key,"Stable"))
local second=assert(P.CreateObject(scene.id,"Other",nil,{sizeDeltaY=148}))
local other=assert(P.AddComponent(second,"CollectionView",p))
local alt=w.Graph
local g=assert(alt.Create("Conflict"))
local src=assert(alt.Add(g,"Start"))
local var=assert(S.Edit("add",scene.id,nil,"OtherList","List<"..t.itemType..">"))
local get=assert(alt.Add(g,"Variable.Get",{var=var}))
local set=assert(alt.Add(g,"Set.CollectionView.Items",{target=view,kind="List<"..t.itemType..">"}))
assert(alt.Link(g,src,"exec",set,"enter") and alt.Link(g,get,"value",set,"value"))
local conflict=assert(P.AddComponent(second,"Behavior",{graphId=g}))
run()
assert(select(2,A.Inspect(conflict)):find("owner Behavior"))
edit()
assert(P.RemoveComponent(conflict) and alt.Delete(g) and S.Edit("delete",scene.id,var))
assert(V.Preview(view,3) and V.Inspect(view).count==3)
assert(V.Preview(view,0))
run()
mock.combat(true)
local count=#mock.frames()
for _,n in ipairs({0,1,5,6,40,65,512}) do
    local rows=list(n)
    local v=send(rows)
    assert(v.capacity==5 and #v.rows==math.min(5,n) and v.count==n)
    V.Scroll(view,-600)
    v=V.Inspect(view)
    if n>0 then
        local last=v.rows[#v.rows].context
        assert(last.Key=="k"..n and last.FirstItem[key]=="k1" and last.Index==n)
    end
    V.ScrollTo(view,-12)
    assert(V.Inspect(view).offset==0)
    V.ScrollTo(view,4.7)
    assert(V.Inspect(view).offset==math.max(0,math.min(3,n-5)))
    V.ScrollTo(view,9999)
    assert(#mock.frames()==count)
    print("items / visible / reserved",n,#v.rows,v.capacity)
end
local rows=list(512)
V.Submit(other,rows)
V.Submit(view,list(1))
V.Submit(view,rows)
rows[1][key]="mutated"
V.Flush()
assert(V.Inspect(other).offset==0 and V.Inspect(view).offset==507)
assert(V.Inspect(view).rows[1].context.FirstItem[key]=="k1")
rows[1][key]="k2"
assert(send(rows).error:find("1, 2") and V.Inspect(view).count==512)
rows[1][key]=""
assert(send(rows).error)
assert(send({}).offset==0)
rows=list(1)
rows[1][amount]=0
local bar=t.objects[1].components[2].id
local zero=send(rows).rows[1].values[bar]
assert(zero.max==1 and zero.value==0)
assert(send(list(3)).rows[1].values[bar].max==3)
assert(not P.RemoveObject(second) and not R.Relayout())
mock.combat(false)
assert(R.Relayout() and V.Inspect(view).count==3)
assert(P.SetComponentProperties(root.components[1].id,{sizeDeltaY=208}))
assert(V.Inspect(view).capacity==7)
assert(P.RemoveObject(second) and not V.Inspect(other))
local group=assert(P.CreateObject(scene.id,"Group"))
local a=assert(P.CreateObject(scene.id,"a",group))
local b=assert(P.CreateObject(scene.id,"b",group))
local layout=assert(P.AddComponent(group,"Layout",{size=20,spacing=2,top=3}))
assert(R.Geometry(a).y>R.Geometry(b).y)
assert(P.MoveObject(b,a,"before") and R.Geometry(a).y<R.Geometry(b).y)
assert(P.SetObjectEnabled(b,false) and R.Geometry(a).rect.startY==R.Geometry(group).rect.startY+41)
assert(P.SetComponentEnabled(layout,false) and R.Geometry(a).rect.logicalY==64)
local function counters()
    local c={Frame=0,ScrollFrame=0,FontString=0,Texture=0,StatusBar=0}
    local callbacks=0
    for _,f in ipairs(mock.frames()) do
        if c[f.kind] then c[f.kind]=c[f.kind]+1 end
        for _ in pairs(f.scripts) do callbacks=callbacks+1 end
    end
    local info=A.Stats()
    return table.concat({#mock.frames(),c.Frame,c.ScrollFrame,c.FontString,c.Texture,c.StatusBar,callbacks,info.pending,info.owners,info.subscriptions},"/")
end
local function cycle()
    edit()
    local d=P.Get().templates[tId]
    assert(P.Template("save",tId,d))
    assert(P.SetComponentEnabled(view,false) and P.SetComponentEnabled(view,true))
    run()
    send(list(65))
    local stats=V.Stats()
    assert(stats.references==65 and stats.contexts==7 and stats.subscriptions==1 and stats.pending==0)
    V.Scroll(view,-12)
    send({})
    assert(R.UnloadScene(scene.id))
    assert(not V.Inspect(view) and not V.Inspect(tag) and A.Stats().pending==0 and S.Stats()==0)
    for _,n in pairs(V.Stats()) do assert(n==0) end
    local off=counters()
    assert(R.LoadScene(scene.id))
    run()
    return off.." / loaded "..counters()
end
cycle()
local warm=cycle()
for i=1,10 do local current=cycle() assert(current==warm,current.." vs "..warm) end
print("unloaded/loaded total Frame ScrollFrame FontString Texture StatusBar scripts pending owners subscriptions",warm)
assert(w.Storage.Save())
local serialized=WoWUIStudioDB.project
assert(mock.boot())
w=WoWUIStudio
P,R,S,V,A,E=w.Project,w.Runtime,w.State,w.Views,w.GraphRuntime,w.Editor
E.select=function() end
run()
assert(V.Inspect(view).count==0 and V.Inspect(view).capacity==7)
assert(P.Get().templates[tId].objects[2].parentId==t.objects[1].id)
assert(P.Get().nextId==serialized.nextId)
edit()
assert(P.ViewLab(scene.id))
assert(#P.Get().scenes==1 and not next(P.Get().templates))
local db=WoWUIStudioDB
db.project.schemaVersion,db.project.templates=6,nil
local nextId=db.project.nextId
assert(mock.boot() and db.project.schemaVersion==7 and db.project.nextId==nextId and mock.boot())
print("Views OK")
