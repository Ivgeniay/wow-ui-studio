local mock,run,window,press,click,graph,play,object=assert(loadfile("tests/dialogs.lua"))("helpers")
local w=WoWUIStudio
local P,A,R=w.Project,w.GraphRuntime,w.Runtime
local s=assert(P.CreateScene("Panels"))
local panel=assert(P.CreateObject(s,"Panel"))
local child=assert(P.CreateObject(s,"Child",panel))
assert(P.AddComponent(child,"Button"))
local target=P.Get().scenes[2].objects[1].components[1].id
local g,n,l=graph("Visibility")
l(n("Start"),"exec",n("UI.Visible",{target=target,value=false}))
l(n("Click"),"exec",n("UI.Visible",{target=target,value=true}))
local one=object(s,g)
local two=object(s,g)
play(s)
assert(A.Inspect(one) and select(2,A.Inspect(two)):find("owner Behavior"))
local frame=mock.frames()[1]
assert(frame.kind=="Frame" and not frame.shown and R.GetObject(child).active)
local revision=P.Revision()
click(2)
assert(frame.shown and P.Revision()==revision)
assert(P.AddComponent(child,"SecureAction"))
assert(not A.Inspect(one) and A.Report():find("SecureAction") and frame.shown)
assert(R.UnloadScene(s) and A.Stats().owners==0)
print("Panel ownership OK")
