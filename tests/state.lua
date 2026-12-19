local mock=assert(loadfile("tests/components.lua"))("editor")
assert(mock.boot())
local w=WoWUIStudio
local P,R,G,S,A=w.Project,w.Runtime,w.Graph,w.State,w.GraphRuntime
local scene="scene-main"
local function edit() A.Pause() w.Editor.open=true end
local function run()
    w.Editor.open=nil A.Sync()
    local frames=0
    while A.Stats().pending>0 do
        frames=frames+1 assert(frames<80)
        for _,f in ipairs(mock.frames()) do if f.scripts.OnUpdate then f.scripts.OnUpdate(f,.01) end end
    end
    return frames
end
edit()
local function add(o,n,t,value) return assert(S.Edit("add",o,nil,n,t,value)) end
local row=add(nil,"Data")
local n=add(row,"Score","Number",3)
local b=add(row,"Flag","Boolean",false)
local t=add(row,"Title","String","")
local child=add(nil,"Outer")
local nested=add(child,"Nested",row)
local data=P.Get()
local a=S.Default(data,child)
assert(a[nested][b]==false and a[nested][n]==3)
local value=S.With(data,row,a[nested],n,0)
assert(value[n]==0 and a[nested][n]==3)
assert(S.GetField(data,row,value,b)==false)
assert(not S.Check(data,row,{[n]=1,[t]=""}))
assert(not S.Check(data,"List<Number>",{0/0}))
assert(not S.Check(data,"Map<String,Number>",{1}))
assert(not S.Check(data,"List<String>",{string.rep("a",257)}))
local prev=child
for i=1,5 do
    local x=add(nil,"D"..i)
    local f=S.Edit("add",x,nil,"next",prev)
    assert((f~=nil)==(i<=4))
    prev=x
end
local g
local function graph(name)
    g=assert(G.Create(name))
    local obj=assert(P.CreateObject(scene,name))
    return assert(P.AddComponent(obj,"Behavior",{graphId=g}))
end
local function node(key,c) return assert(G.Add(g,key,c)) end
local function link(a,out,z,input) return assert(G.Link(g,a,out,z,input or "enter")) end
local function var(key,id) return node(key,{var=id}) end
local function constant(num) return node("Number",{value=num}) end
local list="List<Number>"
local values=add(scene,"List",list)
local sum=add(scene,"Sum","Number")
local behavior=graph("Loop")
local start=node("Start")
local last,out=start,"exec"
for i=1,3 do
    local append=var("List.Append",values)
    link(last,out,append)
    link(constant(i),"value",append,"value")
    last,out=append,"next"
end
local each=node("List.ForEach",{kind=list})
link(last,out,each)
link(var("Variable.Get",values),"value",each,"source")
local clear=var("List.Clear",values)
link(each,"body",clear)
local set=var("Variable.Set",sum)
link(clear,"next",set)
local plus=node("Add")
link(var("Variable.Get",sum),"value",plus,"a")
link(each,"item",plus,"b")
link(plus,"value",set,"value")
local log=node("Log.Number")
link(set,"next",log)
link(each,"index",log,"value")
local done=node("Log.Number")
link(each,"done",done)
assert(not G.Link(g,each,"item",done,"value"))
link(var("Variable.Get",sum),"value",done,"value")
local changed=var("Variable.Changed",sum)
local watch=node("Log.Number")
link(changed,"exec",watch)
link(changed,"value",watch,"value")
assert(run()==2,A.Report(behavior))
local info=A.Inspect(behavior)
assert(info.calls==2 and info.errors==0 and S.Read(scene,sum)==6 and #S.Read(scene,values)==0,A.Report(behavior))
assert(table.concat(info.trace," "):match("Log 1.*Log 2.*Log 3.*Log 6"))
edit()
assert(P.SetComponentEnabled(behavior,false))
local bad=graph("Feedback")
local flag=add(g,"flag","Boolean")
local toggle=var("Variable.Set",flag)
link(node("Start"),"exec",toggle)
link(var("Variable.Changed",flag),"exec",toggle)
local invert=node("NOT")
link(var("Variable.Get",flag),"value",invert,"value")
link(invert,"value",toggle,"value")
assert(run()==65)
assert(A.Inspect(bad).error:find("feedback"))
edit()
assert(P.SetComponentEnabled(bad,false))
local stable=graph("No-op")
assert(not G.Add(g,"Variable.Reset",{var=flag}))
-- A graph cannot use a different instance declaration.
local reset=var("Variable.Reset",sum)
link(node("Start"),"exec",reset)
link(var("Variable.Changed",sum),"exec",reset)
assert(run()==2 and A.Inspect(stable).calls==2)
assert(S.Read(scene,sum)==0)
local function evaluate(key,c,args)
    local fn=G.defs[key]
    local d=S.Resolve(data,{}, {type=key,version=fn.version,config=c})
    return d.evaluate(function(k) return args[k] end,c,{work=function() end},{d=d})
end
local map="Map<String,"..row..">"
local rows={z=value,a=S.With(data,row,value,t,"first"),b=a[nested]}
local ordered=evaluate("Map.Values",{kind=map},{source=rows}).value
local cfg={kind="List<"..row..">",field=n,descending=true}
local sorted=evaluate("List.SortByField",cfg,{source=ordered}).value
assert(ordered[1][t]=="first" and sorted[1][n]==3 and sorted[2][t]=="first")
cfg.op=">"
assert(#evaluate("List.FilterByField",cfg,{source=sorted,compare=0}).value==1)
local bools={kind="Map<Number,Boolean>"}
local found=evaluate("Map.Get",bools,{source={[-1]=false},key=-1})
assert(found.found and found.value==false)
assert(not evaluate("Map.Get",bools,{source={},key=-1}).found)
assert(not pcall(evaluate,"List.Get",{kind=list},{source={1},index=0}))
local loop=G.defs["List.ForEach"]
local oversized={}
for i=1,65 do oversized[i]=i end
assert(not pcall(loop.run,nil,function() return oversized end))
local _,_,empty=loop.run(nil,function() return {} end)
assert(#empty==0)
local dict={cell={value={},type=bools.kind,count=0,version=0,listeners={}},
    d={collection="Map",element="Boolean",keyType="Number",project=data,variable={default={}}}}
S.Write(dict,"Upsert",-1,false)
S.Write(dict,"Upsert",-1,false)
assert(dict.cell.version==1)
assert(not pcall(S.Write,dict,"Upsert",0/0,false))
assert(not pcall(S.Write,dict,"Upsert",1,1))
assert(dict.cell.count==1 and dict.cell.value[-1]==false)
S.Write(dict,"Remove",-1)
S.Write(dict,"Remove",-1)
assert(dict.cell.count==0 and dict.cell.version==2)
for i=1,S.limit do S.Write(dict,"Upsert",i,false) end
assert(not pcall(S.Write,dict,"Upsert",S.limit+1,true))
S.Write(dict,"Clear")
assert(dict.cell.count==0)
local seq={cell={value={},type=list,count=0,version=0,listeners={}},
    d={collection="List",element="Number",project=data,variable={default={}}}}
local source={3,2,1}
S.Write(seq,"Set",nil,source)
source[1]=100
assert(seq.cell.value[1]==3)
assert(not pcall(S.Write,seq,"Remove",4))
S.Write(seq,"Remove",2)
assert(seq.cell.value[2]==1 and seq.cell.count==2)
local asc=evaluate("List.Sort",{kind=list},{source=seq.cell.value}).value
assert(asc[1]==1 and seq.cell.value[1]==3)
print("Defaults, records, collections, ForEach, no-op and feedback OK")

-- Run the optional editable example on a fresh project.
WoWUIStudioDB=nil
assert(mock.boot())
w=WoWUIStudio
w.Editor.open=true
w.Editor.select=function() end
assert(w.Command("statedemo"))
assert(not w.Command("statedemo"))
w.Editor.open=nil
A=w.GraphRuntime
run()
assert(A.Stats().instances==4,A.Report())
local buttons={}
for _,f in ipairs(mock.frames()) do if f.scripts.OnClick then buttons[#buttons+1]=f.scripts.OnClick end end
assert(#buttons==3)
local lab=w.Project.Get().scenes[2]
local function result()
    return select(2,w.Bindings.Status(lab.objects[4].components[2].id,"text"))
end
assert(result()=="—")
buttons[1](nil,"LeftButton")
buttons[1](nil,"LeftButton")
buttons[2](nil,"RightButton")
run()
assert(result()=="LeftButton • 2",result())
buttons[3](nil,"LeftButton")
run()
assert(result()=="—",result())
print("Click Lab OK")
