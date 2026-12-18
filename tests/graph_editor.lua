local mock,click,focus,object,cursor,shift=...
local w=WoWUIStudio
local P,E,G,A=w.Project,w.Editor,w.Graph,w.GraphRuntime
local ui=E.graphUI
local side,canvas=ui.side,ui.canvas
local function press(t) click(side,t) end
local function info(t) click(E.info,t) end
local function box() return side.pools.EditBox[1] end
local function down(f,k,x,y)
    cursor(x,y)
    f.scripts.OnMouseDown(f,k or "LeftButton")
end
local function up(f,x,y)
    cursor(x,y)
    E.updateGraph()
    f.scripts.OnMouseUp(f,"LeftButton")
end
local function pin(id,key,out)
    for _,card in ipairs(ui.nodes) do
        if card.shown then
            for _,b in ipairs(card.pools.Button) do
                if b.shown and b.node.id==id and (not key and not b.port or
                    b.port and b.port.key==key and b.port.output==out) then return b end
            end
        end
    end
    error(id.." "..tostring(key))
end
local function drag(id,key,dest,input)
    local a,b=pin(id,key,true),pin(dest,input,false)
    down(a,nil,a.port.x-4,a.port.y)
    up(a,b.port.x+5,b.port.y)
end
local function choose(q,title)
    box():SetText(q)
    press("Поиск")
    press(title)
    return E.graph.selection
end
local function count()
    local t,s,h=0,0,0
    for _,f in ipairs(mock.frames()) do
        if f.kind=="Texture" then t=t+1 elseif f.kind=="FontString" then s=s+1 end
        for _ in pairs(f.scripts) do h=h+1 end
    end
    return table.concat({#mock.frames()-t-s,t,s,#ui.segments,h},",")
end
E.select(object)
info("+ Компонент") info("Text")
info("+ Компонент") info("Behavior")
info("Создать и назначить")
local id=E.graph.id
assert(E.graph.error)
down(canvas,"RightButton",10,10)
local start=choose("Start","Events / Start")
local port=pin(start,"exec",true)
down(port,nil,205,48)
up(port,350,10)
assert(E.graph.menu=="catalog" and E.graph.link)
local set=choose("Set.Text.text","Components / Set.Text.text → enter")
assert(#E.graph.g.edges==1 and E.graph.lines==3)
press("Цель • Text • self")
focus(box(),"",0)
shift(true)
assert(E.peek and not E.windows.graph.shown)
assert(E.insertID("object",object))
shift(false)
assert(box().Text==object and E.windows.graph.shown)
press("Object ID")
assert(G.Find(E.graph.g,set).config.target~="self")
down(canvas,"RightButton",10,165)
local s=choose("Constants / String","Constants / String")
box():SetText("Hello")
press("ОК")
drag(s,"value",set,"value")
assert(not E.graph.error and #E.graph.g.edges==2,E.graph.error)
local function cycle()
    down(canvas,"RightButton",290,220)
    local n=choose("Constants / SpellID","Constants / SpellID")
    focus(box(),"1",0,1)
    shift(true)
    assert(E.peek and E.insertID("spell",3044))
    shift(false)
    press("ОК")
    assert(G.Find(E.graph.g,n).config.value==3044)
    drag(n,"value",set,"value")
    assert(#E.graph.g.edges==2 and E.graph.notice:find("incompatible"))
    press("Удалить узел")
    press("Подтвердить • Удалить узел")
    local b=pin(s)
    down(b,nil,16,170)
    up(b,16,170)
    press("× "..s..".value → "..set..".value")
    assert(E.graph.error)
    drag(s,"value",set,"value")
    assert(not E.graph.error)
    press("Закрыть")
    assert(E.close() and A.Stats().instances==1)
    for _,f in ipairs(mock.frames()) do if f.scripts.OnUpdate then f.scripts.OnUpdate(f,.01) end end
    assert(A.Stats().pending==0)
    assert(w.Command("graphs"):find("NodeGraph") and A.Stats().instances==1)
    assert(E.toggle() and A.Stats().instances==0)
    E.select(object) info("+ Behavior") info("Открыть граф")
end
cycle()
local warm=count()
for i=1,10 do cycle() end
assert(count()==warm,warm.." to "..count())
print("Graph editor native,texture,font,segments,scripts warm/10",warm,count())
local rev=P.Revision()
local h=pin(s)
down(h,nil,16,170) up(h,26,180)
down(canvas,nil,500,310) up(canvas,530,320)
canvas.scripts.OnMouseWheel(canvas,1)
local saved=P.Get().graphs[id]
assert(G.Find(saved,s).position.x==20 and saved.view.zoom==1.1 and P.Revision()==rev)
down(E.windows.graph.resize,nil,400,400)
cursor(440,410)
E.workspaceUpdate()
E.windows.graph.resize.scripts.OnMouseUp(nil,"LeftButton")
assert(WoWUIStudioDB.editorWorkspace.graph.width==1080)
assert(w.Command("resetui") and not E.graph)
info("Открыть граф")
assert(E.graph.view.zoom==1.1)
press("Закрыть")
info("Снять граф")
assert(G.Delete(id))
E.select(object)
