local mock,run,window,press,click=assert(loadfile("tests/dialogs.lua"))("helpers")
local w=WoWUIStudio
local P,R,A,E,V=w.Project,w.Runtime,w.GraphRuntime,w.Editor,w.Views
E.open=true
E.select=function() end
assert(w.Command("reportdemo create"))
local scene=P.Get().scenes[2]
local views={}
for _,o in ipairs(scene.objects) do
    for _,c in ipairs(o.components) do
        if c.type=="CollectionView" then table.insert(views,c.id) end
    end
end
assert(P.Validate(P.Get()))
local revision=P.Revision()
E.open=nil
A.Sync()
run()
assert(A.Stats().instances==1,A.Report())
click(3)
local a,b=views[1],views[2]
assert(V.Inspect(a).count==4 and V.Inspect(a).capacity==2,A.Report())
local function expect(id,name,value)
    local first=V.Inspect(id).rows[1]
    assert(first.context.Key==name)
    for _,p in pairs(first.values) do if p.max then assert(p.max==value) return end end
    error("bar")
end
expect(a,"Лис",100)
expect(b,"Мир",5)
V.Scroll(a,-2)
click(6)
assert(window().body.Text=="Лис 100 • Мир 60 • Кит 35",window().body.Text)
click(2)
assert(window().body.Text:find("Лис 100"))
press(1)
click(6)
assert(window().body.Text=="Мир 5 • Яр 4 • Лис 2",window().body.Text)
press(1)
click(1)
assert(V.Inspect(a).offset==0)
click(5)
assert(window().body.Text:find("группы • 1"))
click(5)
assert(window().body.Text:find("группы • 2") and w.Dialogs.Stats()==1)
press(2)
assert(V.Inspect(a).count==4)
click(4)
press(3)
assert(V.Inspect(a).count==0 and V.Inspect(b).count==0)
click(6)
assert(window().body.Text:find("Нет данных") and w.Chat.attempts==0)
assert(P.Revision()==revision)
A.Pause()
E.open=true
assert(P.RemoveScene(scene.id))
assert(not next(P.Get().templates) and not next(P.Get().graphs) and not next(P.Get().records))
print("Report Lab OK")
