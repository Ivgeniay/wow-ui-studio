-- Exercise the new general-purpose primitives without a demo document.
local mock,run,window,press,click,graph,play,object,roster=assert(loadfile("tests/dialogs.lua"))("helpers")
local w=WoWUIStudio
local P,A,S=w.Project,w.GraphRuntime,w.State
w.Editor.open=true
local scene=assert(P.CreateScene("Signals"))
local function variable(name) return assert(S.Edit("add",scene,nil,name,"Boolean")) end
local lost,available=variable("Lost"),variable("Available")
local g,n,l=graph("Signals")
local group=n("On.GroupAvailability")
local write=n("Variable.Set",{var=available})
l(group,"exec",write)
l(group,"value",write,"value")
l(write,"next",n("Chat.Cancel"))
local changed=n("On.QueueLoss")
local set=n("Variable.Set",{var=lost})
l(changed,"exec",set)
l(n("Boolean",{value=true}),"value",set,"value")
local show=n("Chat.Preview")
l(n("Click"),"exec",show)
l(n("String",{value="Snapshot"}),"value",show,"value")
object(scene,g)
play(scene)
click(1)
assert(window().shown)
roster("me")
assert(not window().shown and not S.Read(scene,available))
roster("abc")
assert(S.Read(scene,available))
for _,f in ipairs(mock.frames()) do
    if f.kind=="Button" and f.Parent~=window() and f.scripts.OnClick then
        for i=1,A.stream+2 do f.scripts.OnClick(f,"LeftButton") end
    end
end
run()
assert(S.Read(scene,lost) and A.Report():find("dropped=2"),A.Report())
print("Availability, preview cancellation and loss signal OK")
