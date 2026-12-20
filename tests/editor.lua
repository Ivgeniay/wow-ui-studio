local mock=assert(loadfile("tests/components.lua"))("editor")
local m=mock.methods
local x,y=0,0
UISpecialFrames={}
function GetCursorPosition() return x,y end
function m:GetLeft() return 100 end
function m:GetBottom() return 200 end
function m:GetWidth() return self.Width end
function m:GetHeight() return self.Height end
function m:GetEffectiveScale() return (self.Scale or 1)*self.Parent:GetEffectiveScale() end
local vw,vh,scale=1440,940,.8
function UIParent:GetWidth() return vw end
function UIParent:GetHeight() return vh end
function UIParent:GetEffectiveScale() return scale end
function m:GetText() return self.Text end
function m:IsShown() return self.shown end
function m:GetVerticalScrollRange() return 1000 end
function m:GetVerticalScroll() return self.offset or 0 end
function m:SetVerticalScroll(v) self.offset=v end
for name in ("SetFrameStrata SetAutoFocus SetTextInsets SetCursorPosition ClearFocus SetMultiLine "..
    "EnableMouseWheel SetScrollChild UpdateScrollChildRect"):gmatch("%w+") do m[name]=function() end end

local shift=false
function IsShiftKeyDown() return shift end
function m:IsVisible() return self.shown end
function m:GetTop() return 900 end
function m:HasFocus() return self.focus end
function m:ClearFocus()
    if self.focus then
        self.focus=nil
        self.scripts.OnEditFocusLost(self)
    end
end
function m:SetFocus() self.focus=true self.scripts.OnEditFocusGained(self) end
function m:SetCursorPosition(i) self.start,self.finish=i,nil end
function m:GetCursorPosition() return self.finish or self.start end
function m:HighlightText(i,j) self.start,self.finish=i,j end
function m:Insert(value)
    assert(self.focus)
    self.Text=self.Text:sub(1,self.start)..value..self.Text:sub((self.finish or self.start)+1)
    self.start,self.finish=self.start+#value,nil
end
local function focus(b,s,i,j)
    b:SetText(s)
    b.start,b.finish,b.focus=i,j,true
    b.scripts.OnEditFocusGained(b)
end
SpellBookFrame={bookType="spell",IsVisible=function() return true end}
SpellButton1={GetID=function() return 1 end,IsEnabled=function() return true end,
    IsVisible=function() return true end,GetLeft=m.GetLeft,GetBottom=m.GetBottom,
    GetEffectiveScale=function() return 1 end,GetWidth=function() return 32 end,GetHeight=function() return 32 end}
function SpellBook_GetSpellID(i) assert(i==1) return 17,13 end
local link="|cff71d5ff|Hspell:3044|h[Выстрел]|h|r"
function GetSpellLink(slot,book) assert(slot==17 and book=="spell") return link end
local function pad()
    for _,f in ipairs(mock.frames()) do if f.source==SpellButton1 then return f end end
end

-- Combat allows independent editor frames only.
local function editor(f)
    local e=WoWUIStudio.Editor
    while f do
        if f==e.root or f==e.layer or WoWUIStudio.Help and f==WoWUIStudio.Help.root then return true end
        f=f.Parent
    end
end
local combat=false
for _,name in ipairs({"SetScript","Hide","UnregisterAllEvents"}) do
    local old=m[name]
    m[name]=function(f,...)
        if combat then
            assert(editor(f))
            if name=="Hide" then f.shown=false
            elseif name=="UnregisterAllEvents" then f.events={}
            else f.scripts[...]=select(2,...) end
        else old(f,...) end
    end
end
assert(mock.boot())
local w=WoWUIStudio
local P,R,E=w.Project,w.Runtime,w.Editor
local function click(panel,title)
    if E.optionsOpen then panel=E.menuPanel end
    for _,b in ipairs(panel.pools.Button) do
        if b.shown and (b.text.Text==title or b.tip==title) and (b.run or b.scripts.OnMouseDown) then
            if b.scripts.OnClick then b.scripts.OnClick(b)
            else b.scripts.OnMouseDown(b,"LeftButton") b.scripts.OnMouseUp(b,"LeftButton") end
            return
        end
    end
    error("Нет кнопки "..title)
end
local function info(title) click(E.info,title) end
local function box(i,value) E.info.pools.EditBox[i]:SetText(value) end
assert(not E.root and not WoWUIStudioDB.editorWorkspace)
assert(w.Command("resetui") and w.Command("resetui") and not E.root)
WoWUIStudioDB.editorWorkspace=nil
assert(not E.open and w.Command("play") and w.Command("edit"))
local bar=E.status.Parent
do
    local function cancelImport()
        click(E.project,"Импорт сцены")
        local p=assert(E.transfer)
        local box=p.pools.Multi[1]
        box:SetText("bad")
        click(p,"Проверить")
        assert(box:GetText()=="bad")
        click(p,"Отмена")
        assert(not E.transfer)
        return #mock.frames()
    end
    local warm=cancelImport()
    for i=1,10 do assert(cancelImport()==warm) end
    print("Transfer UI warm/10",warm)
    local rev=P.Revision()
    local main=P.Get().scenes[1]
    E.openTransfer(main.id)
    local panel=E.transfer
    local text=panel.pools.Multi[1]:GetText()
    assert(text==P.ExportScene(main.id))
    click(panel,"Часть →")
    assert(panel.pools.Multi[1]:GetText()==w.Transfer.Parts(text)[1])
    click(panel,"Целиком")
    click(panel,"Выделить всё")
    click(panel,"Отмена")
    click(E.project,"Импорт сцены")
    panel.pools.Multi[1]:SetText(text)
    click(panel,"Проверить")
    assert(panel.pools.Multi[2]:GetText():find(main.name,1,true))
    panel.pools.Multi[1]:SetText(text.."x")
    click(panel,"Импортировать копию")
    click(panel,"Отмена")
    assert(P.Revision()==rev)
end
assert(loadfile("tests/help.lua"))(mock,click,bar,function(a,b) x,y=a,b end,
    function(a,b,c) vw,vh,scale=a,b,c end)
click(bar,"+ Сцена")
local scene=E.id
box(1,"Проба")
info("Имя • ОК")
assert(E.scene.name=="Проба" and not E.scene.enabled)
click(bar,"+ Объект")
local root=E.id
assert(not R.Geometry(root))
info("Загрузить")
assert(R.IsSceneLoaded("scene-main") and R.IsSceneLoaded(scene))
click(bar,"+ Объект")
local child=E.id
assert(E.object.parentId==root)
assert(not P.SetParent(root,child) and not P.SetParent(root,"missing"))
assert(P.SetParent(child,nil) and P.SetParent(child,root))
assert(P.SetObjectEnabled(root,false) and not R.GetObject(child).active)
assert(P.SetObjectEnabled(root,true))
E.select("unknown")
assert(not E.id)
click(E.tree,"Объект")
assert(E.id==root)
info("+ Transform")
local db=WoWUIStudioDB.project
box(4,"-1")
info("Применить")
assert(db==WoWUIStudioDB.project)
box(4,"90")
info("Применить")
assert(E.object.components[1].properties.sizeDeltaX==90)
local function add(key)
    info("+ Компонент")
    info(key)
    assert(E.object.components[#E.object.components].type==key)
    return E.object.components[#E.object.components].id
end
do
    local rev=P.Revision()
    local binding=add("KeyBinding")
    local secure=E.object.components[2]
    assert(P.Revision()==rev+1 and secure.type=="SecureAction" and #E.object.components==3)
    for _,key in ipairs({"left","right","shiftLeft"}) do assert(secure.properties[key].type=="none") end
    assert(not P.AddComponent(root,"KeyBinding") and not P.RemoveComponent(secure.id))
    local corrupt=P.Get()
    table.remove(w.Model.index(corrupt).objects[root].components,2)
    assert(not P.Validate(corrupt))
    assert(P.SetComponentEnabled(binding,false) and not P.RemoveComponent(secure.id))
    assert(P.RemoveComponent(binding) and P.SetComponentEnabled(secure.id,false))
    binding=assert(P.AddComponent(root,"KeyBinding"))
    assert(not R.GetComponent(binding).active and not R.GetComponent(secure.id).active)
    assert(P.RemoveComponent(binding) and P.RemoveComponent(secure.id))
    E.cancel()
end
local ids={}
for _,key in ipairs({"Texture","Text","Button","SecureAction","ProgressBar","Cooldown","KeyBinding"}) do
    ids[key]=add(key)
    if key=="Texture" then box(2,"3044") info("Spell ID →")
    elseif key=="Text" then E.info.pools.Multi[1]:SetText("Тест\nСтрока")
    elseif key=="Button" then info("[x] ЛКМ")
    elseif key=="SecureAction" then info("none  >") info("spell") box(2,"3044")
    elseif key=="ProgressBar" then box(2,"200") box(3,"300") box(4,"210")
    elseif key=="Cooldown" then box(2,"3044")
    else box(2,"F9") info("Применить") assert(E.draft) box(2,"F8") end
    local saved=WoWUIStudioDB.project
    info("Применить")
    assert(saved~=WoWUIStudioDB.project,key..E.status.tip)
    assert(P.SetComponentEnabled(ids[key],false) and P.SetComponentEnabled(ids[key],true))
    E.cancel()
end
local saved=w.Model.index(WoWUIStudioDB.project).components
assert(saved[ids.Text].properties.text=="Тест\nСтрока")
assert(saved[ids.Texture].properties.spellId==3044)
assert(saved[ids.Button].properties.left==false)
assert(saved[ids.SecureAction].properties.left.spellId==3044)
assert(saved[ids.ProgressBar].properties.min==200)
assert(saved[ids.Cooldown].properties.spellId==3044)
assert(saved[ids.KeyBinding].properties.key=="F8")
assert(not P.RemoveComponent(ids.SecureAction) and not P.AddComponent(root,"Text"))
assert(not P.SetComponentProperties(ids.Texture,{layer="wrong"}))
assert(not P.SetComponentProperties(ids.SecureAction,{left={type="spell"}}))
assert(not P.SetComponentProperties(ids.ProgressBar,{min=math.huge}))
assert(not next(mock.overrides()))
local other=assert(P.CreateObject("scene-main","Объект"))
local beforeConflict=WoWUIStudioDB.project
assert(not P.AddComponent(other,"KeyBinding",{key="bad"}))
assert(not P.AddComponent(other,"KeyBinding",{key="F8"}))
assert(beforeConflict==WoWUIStudioDB.project and #w.Model.index(P.Get()).objects[other].components==1)
assert(P.AddComponent(other,"SecureAction"))
assert(not P.AddComponent(other,"KeyBinding",{key="F8"}))
assert(P.RemoveObject(other))
local function target(id)
    for _,f in ipairs(E.targets) do if f.shown and f.objectId==id then return f end end
end
local function mouse(f,event,key) f.scripts["OnMouse"..event](f,key or "LeftButton") end
E.tree.scroll:Show()
E.tree.scroll:SetHeight(800)
local function row(id)
    for _,b in ipairs(E.tree.rows) do if b.entryId==id then return b end end
    error(id)
end
local function point(id,h)
    local b=row(id)
    x,y=240,(900-b.rowY-(h or 12)+E.tree.scroll:GetVerticalScroll())*.8
    return b
end
local function start(id,dest,h)
    local old=WoWUIStudioDB.project
    local source=point(id)
    mouse(source,"Down")
    point(dest,h)
    E.root.scripts.OnUpdate(nil,.02)
    assert(E.treeDrag.active and old==WoWUIStudioDB.project)
    return source
end
local function move(id,dest,h,delta)
    local rev=P.Revision()
    mouse(start(id,dest,h),"Up")
    assert(not E.treeDrag and P.Revision()==rev+delta and E.id==id,E.status.tip)
end
do
    local a=assert(P.CreateObject(scene,"Объект",nil,{scaleX=2,scaleY=2}))
    local b=assert(P.CreateObject(scene,"Объект"))
    local otherScene=assert(P.CreateScene("locked","demo"))
    local locked=assert(P.CreateObject(otherScene,"locked"))
    assert(not P.MoveObject(locked,otherScene,"root"))
    assert(not P.MoveObject(root,locked,"after"))
    assert(not P.MoveObject(root,"missing","child") and not P.MoveObject("missing",root,"child"))
    assert(not P.MoveObject(root,child,"before") and not P.MoveObject(root,root,"after"))
    E.cancel()
    local n=P.Get().nextId
    local function siblings(parent)
        local result={}
        for _,v in ipairs(E.scene.objects) do if v.parentId==parent then result[#result+1]=v.id end end
        return table.concat(result,",")
    end
    E.tree.scroll.scripts.OnMouseWheel(E.tree.scroll,-1)
    E.fold[a]=true
    move(root,a,nil,1)
    assert(not E.fold[a])
    E.tree.scroll:SetVerticalScroll(0)
    assert(E.object.parentId==a and R.Geometry(child).scale==1.6 and E.idx.objects[child].parentId==root)
    assert(E.object.components[1].properties.sizeDeltaX==90 and E.object.enabled)
    move(root,scene,nil,1)
    assert(not E.object.parentId and siblings()==a..","..b..","..root)
    move(root,a,3,1)
    move(root,a,3,0)
    assert(siblings()==root..","..a..","..b)
    assert(target(b):GetFrameLevel()>target(a):GetFrameLevel())
    move(root,b,22,1)
    assert(siblings()==a..","..b..","..root)
    move(b,child,3,1)
    assert(siblings(root)==b..","..child)
    E.select(root)
    move(root,child,nil,0)
    move(root,"scene-main",nil,0)
    assert(P.Get().nextId==n and E.idx.components[ids.Text].properties.text=="Тест\nСтрока")
    local initial=WoWUIStudioDB.project
    local f=start(root,a)
    x=0
    mouse(f,"Up")
    assert(initial==WoWUIStudioDB.project)
    f=start(root,a)
    assert(P.RemoveObject(a))
    mouse(f,"Up")
    assert(not E.treeDrag and not E.object.parentId)
    assert(R.UnloadScene(scene))
    E.cancel()
    move(b,scene,nil,1)
    assert(not R.Geometry(b))
    assert(not P.RemoveScene(otherScene))
    assert(WoWUIStudio.RemoveSystemScene(otherScene) and R.LoadScene(scene))
    E.select(root)
    local old=WoWUIStudioDB.project
    mock.fault("Scale")
    move(root,b,nil,1)
    mock.fault(nil)
    assert(not R.IsSceneLoaded(scene) and R.IsSceneLoaded("scene-main") and E.status.tip:find("Scale"))
    assert(old==WoWUIStudioDB.project and not E.object.parentId and not target(root))
    assert(R.LoadScene(scene) and P.RemoveObject(b))
    E.select(root)
end

local function insertion()
    E.select(root)
    info("+ Text")
    local field=E.info.pools.Multi[1]
    shift=true
    E.focusBox(E.status)
    assert(not E.focus)
    point(child)
    focus(field,"Я\nцель!",#"Я\n",#"Я\nцель")
    local old=WoWUIStudioDB.project
    mouse(row(child),"Down")
    mouse(row(child),"Up")
    assert(field.Text=="Я\n"..child.."!" and not E.treeDrag)
    mouse(target(child),"Down")
    assert(field.Text=="Я\n"..child..child.."!" and not E.drag)
    mouse(pad(),"Down")
    assert(field.Text=="Я\n"..child..child.."3044!" and E.focus.box==field and E.id==root)
    local original=link
    link=nil
    mouse(pad(),"Down")
    link=original
    assert(field.Text=="Я\n"..child..child.."3044!" and E.status.tip:find("Spell ID"))
    shift=false
    E.updatePicking()
    field.scripts.OnEscapePressed(field)
    assert(not E.focus and field.Text=="Тест\nСтрока" and not pad().shown)
    info("+ Cooldown")
    local num=E.info.pools.EditBox[2]
    shift=true
    focus(num,"",0)
    mouse(pad(),"Down")
    assert(num.Text=="3044")
    mouse(row(child),"Down")
    shift=false
    E.updatePicking()
    info("Применить")
    assert(E.draft and old==WoWUIStudioDB.project)
    E.select(child)
    local name=E.info.pools.EditBox[1]
    shift=true
    focus(name,"Имя",#"Имя")
    mouse(row(root),"Down")
    assert(name.Text=="Имя"..root)
    shift=false
    E.updatePicking()
    name.scripts.OnHide(name)
    assert(not E.insertID("object",root))
    mouse(target(root),"Down")
    assert(E.id==root)
    shift=false
    local f=start(root,child)
    E.escape.scripts.OnHide()
    mouse(f,"Up")
    assert(not E.treeDrag and not row(child).mark.shown and old==WoWUIStudioDB.project)
end

local function drag(id,resize,dx,dy)
    E.select(id)
    local f=target(id)
    if resize then f=f.handle end
    local before=P.Revision()
    mouse(f,"Down")
    x,y=x+dx,y+dy
    E.root.scripts.OnUpdate(nil,.2)
    assert(P.Revision()==before)
    mouse(f,"Up")
    assert(P.Revision()==before+1)
    return E.object.components[1].properties
end
do
    E.select(root)
    local cid=E.object.components[1].id
    local saved=E.object.components[1].properties
    assert(P.SetComponentProperties(cid,{sizeDeltaX=135,sizeDeltaY=79}))
    E.select(root)
    local f=target(root)
    local rev=P.Revision()
    for trial=1,2 do
        local sx,sy=x,y
        mouse(f.handle,"Down")
        for _,delta in ipairs({{3.5,4,"138.5 x 83"},{10,20,"145 x 99"},{16,39,"151 x 118"}}) do
            x,y=sx+scale*delta[1],sy-scale*delta[2]
            E.root.scripts.OnUpdate(nil,.01)
            assert(f.dimension.Text==delta[3] and P.Revision()==rev)
            assert(math.abs(f.Width-135-delta[1])<.001 and math.abs(f.Height-79-delta[2])<.001)
        end
        if trial==1 then E.cancel() assert(f.dimension.Text=="135 x 79" and P.Revision()==rev) end
        mouse(f.handle,"Up")
    end
    assert(P.Revision()==rev+1 and f.dimension.Text=="151 x 118")
    local w0,h0,s0=vw,vh,scale
    vw,vh,scale=520,320,.65
    assert(w.Help.Open("damage"))
    assert(w.Help.root.Width*w.Help.root.Scale<=vw and w.Help.root.Height*w.Help.root.Scale<=vh)
    w.Help.Close()
    vw,vh,scale=w0,h0,s0
    assert(P.SetComponentProperties(cid,saved))
    E.cycleOutlines() E.cycleOutlines() E.loadWorkspace() E.canvas()
    assert(E.outlines==3 and not f.dimension.shown and f.mouse)
    E.cycleOutlines()
end
assert(drag(root,false,16,8).anchoredPositionX==20)
assert(P.SetComponentProperties(E.object.components[1].id,{scaleX=2,scaleY=2}))
E.select(child)
assert(P.SetComponentProperties(E.object.components[1].id,{pivotX=1,pivotY=0,anchorMinX=0,anchorMaxX=0,anchorMinY=1,anchorMaxY=1,scaleX=.5,scaleY=.5}))
local props=drag(child,true,8,-16)
assert(props.sizeDeltaX==74 and props.sizeDeltaY==84 and props.anchoredPositionX==5 and props.anchoredPositionY==-10)
assert(drag(child,false,8,0).anchoredPositionX==10)
assert(drag(root,true,-500,0).sizeDeltaX==1)
local clicks=0
assert(R.SubscribeClick(ids.Button,function() clicks=clicks+1 end))
local overlay=target(root)
assert(overlay.Parent==E.layer and E.layer.Parent==UIParent and overlay.mouse)
mouse(overlay,"Down","RightButton")
mouse(overlay,"Up","RightButton")
assert(clicks==0 and not E.drag)
mouse(target(child),"Down","RightButton")
assert(E.id==child and not E.drag)
local function near(a,b) return math.abs(a-b)<.00001 end
local function workspace()
    local db=WoWUIStudioDB
    local project,rev,oldX,oldY,size=db.project,P.Revision(),db.x,db.y,db.size
    local windows=E.windows
    local function move(grip,dx,dy)
        local before=db.editorWorkspace
        mouse(grip,"Down")
        x,y=x+dx*scale,y-dy*scale
        E.root.scripts.OnUpdate(nil,.02)
        assert(E.moving and not E.drag and not E.treeDrag and before==db.editorWorkspace)
        mouse(grip,"Up")
        assert(not E.moving and before~=db.editorWorkspace)
    end
    E.select(root)
    move(windows.tree.resize,42,-200)
    move(windows.tree.grip,70,12)
    assert(near(E.layout.tree.width,286) and near(E.layout.tree.x,70) and near(E.layout.tree.y,52))
    assert(windows.tree:GetFrameLevel()>windows.bar:GetFrameLevel())
    move(windows.info.resize,60,-120)
    assert(near(E.info:GetWidth(),386) and near(E.layout.info.height,vh-168))
    move(windows.info.grip,-120,0)
    move(windows.bar.grip,-2000,3000)
    assert(E.layout.bar.x==0 and E.layout.bar.y==vh-34)
    click(bar,"Иерархия")
    assert(db.editorWorkspace.tree.hidden and not windows.tree.shown)
    assert(E.close() and E.toggle())
    assert(not windows.tree.shown and near(E.layout.tree.width,286))
    click(bar,"Иерархия")
    assert(windows.tree.shown and near(E.layout.tree.x,70))
    vw,vh,scale=360,320,.65
    E.workspaceUpdate()
    for key,v in pairs(windows) do
        assert(E.layout[key].x+v.Width*v.Scale<=vw and E.layout[key].y+v.Height*v.Scale<=vh)
    end
    assert(w.Command("resetui") and windows.bar.shown and windows.info.shown)
    vw,vh,scale=1440,940,.8
    E.workspaceUpdate()
    db.editorWorkspace={version=1,info={width=0/0,x=math.huge,y=-50,height="bad",hidden=2},
        bar=setmetatable({},{__index=function() error("metatable") end}),unknown=true}
    E.loadWorkspace()
    assert(E.layout.info.width==326 and not E.layout.info.hidden and not db.editorWorkspace.unknown)
    db.editorWorkspace={version=2,tree={hidden=true}}
    E.loadWorkspace()
    assert(windows.tree.shown)
    mouse(windows.info.resize,"Down")
    click(bar,"Вид  >")
    click(bar,"Сбросить расположение")
    assert(not E.moving and E.layout.info.width==326)
    start(root,child)
    assert(w.Command("resetui") and not E.treeDrag)
    mouse(target(root),"Down")
    assert(E.drag and w.Command("resetui") and not E.drag)
    assert(db.project==project and rev==P.Revision() and db.x==oldX and db.y==oldY and db.size==size)
end

local function native()
    E.select(root)
    local f=E.info.pools.EditBox[1]
    local db=WoWUIStudioDB
    local project,saved=db.project,db.editorWorkspace
    local function stock(level)
        return setmetatable({GetFrameStrata=function() return "HIGH" end,
            GetFrameLevel=function() return level end},{__index=SpellButton1})
    end
    local kind,id,item="spell",1130,"|Hitem:123:0:0|h[Предмет]|h"
    ActionButton1=stock(3)
    ActionButton1.action=73
    function GetActionInfo(slot) assert(slot==73) return kind,id end
    ContainerFrame1=stock(4)
    ContainerFrame1.GetID=function() return 2 end
    ContainerFrame1Item1=stock(5)
    ContainerFrame1Item1.GetParent=function() return ContainerFrame1 end
    function GetContainerItemLink(bag,slot) assert(bag==2 and slot==1) return item end
    local function region(source)
        for _,p in ipairs(mock.frames()) do if p.source==source and p.shown then return p end end
        error("missing source")
    end
    local function tick(value)
        shift=value
        E.root.scripts.OnUpdate(nil,.02)
    end
    tick(true)
    assert(not E.peek and E.windows.info.shown)
    tick(false)
    focus(f,"Привет мир!",#"Привет ",#"Привет мир")
    x,y=0,0
    tick(true)
    assert(E.peek and not f.focus and not E.windows.tree.shown and not E.windows.info.shown)
    assert(db.editorWorkspace==saved and not saved.info.hidden)
    point(child)
    tick(true)
    assert(not E.windows.tree.shown)
    tick(false)
    assert(f.focus and f.start==#"Привет " and f.finish==#"Привет мир")
    tick(true)
    assert(E.windows.tree.shown and not E.windows.bar.shown)
    x,y=0,0
    tick(true)
    assert(E.windows.tree.shown)
    local action,bag=region(ActionButton1),region(ContainerFrame1Item1)
    assert(bag:GetFrameLevel()>action:GetFrameLevel() and action:GetFrameLevel()>target(child):GetFrameLevel())
    mouse(bag,"Down")
    mouse(action,"Down")
    kind,id="item",999
    mouse(action,"Down")
    assert(f.Text=="Привет 1231130999!")
    kind,id="macro",3044
    mouse(action,"Down")
    kind,id=nil,nil
    mouse(action,"Down")
    item=nil
    mouse(bag,"Down")
    assert(f.Text=="Привет 1231130999!" and E.id==root and not E.drag)
    tick(false)
    assert(f.focus and f.start==#"Привет 1231130999" and not bag.shown and not action.shown)
    tick(true)
    mouse(target(child),"Down")
    E.escape.scripts.OnHide()
    tick(true)
    assert(not E.peek and f.focus and f.Text=="Привет 1231130999!")
    tick(false)
    tick(true)
    assert(E.peek and w.Command("resetui") and not E.peek and not E.focus and not bag.shown)
    tick(false)
    focus(f,"черновик",0)
    tick(true)
    E.select(child)
    assert(E.info.pools.EditBox[1]==f and not E.insertID("object",root) and f.Text==E.object.name)
    tick(false)
    assert(db.project==project)
    ActionButton1,ContainerFrame1,ContainerFrame1Item1=nil,nil,nil
end

local function geometryCycle()
    assert(E.toggle())
    E.select(root)
    info("+ Transform")
    for i,v in ipairs({0,0,200,100,2,.5,.5,.5,.5,.5,.5,.5}) do box(i+1,tostring(v)) end
    info("Применить")
    local g=R.Geometry(root)
    assert(g.rect.extentX==400 and g.rect.extentY==50)
    E.select(child)
    info("+ Transform")
    for i,v in ipairs({10,20,40,30,.75,2,.25,.8,0,0,0,0}) do box(i+1,tostring(v)) end
    info("Применить")
    local old=R.Geometry(child)
    assert(near(old.rect.pivotX-g.rect.startX,20) and near(old.rect.pivotY-g.rect.startY,10))
    local rev=P.Revision()
    info("Stretch XY")
    assert(P.Revision()==rev and E.draft.sizeDeltaX==-160 and E.draft.sizeDeltaY==-70)
    info("Применить")
    local stretched=R.Geometry(child)
    assert(near(stretched.x,old.x) and near(stretched.y,old.y))
    local moved=drag(child,false,16,-8)
    assert(near(moved.anchoredPositionX,-30) and near(moved.anchoredPositionY,-80))
    local before=R.Geometry(child)
    local changed=drag(child,true,12,-16)
    local after=R.Geometry(child)
    assert(near(after.x,before.x) and near(after.y+after.height,before.y+before.height))
    assert(near(changed.sizeDeltaX,-150) and near(changed.sizeDeltaY,-50))
    assert(near(target(child).Width,75) and near(target(child).Height,50))
    rev=P.Revision()
    mouse(target(child),"Down")
    vw=vw+20
    E.root.scripts.OnUpdate(nil,.02)
    mouse(target(child),"Up")
    assert(not E.drag and P.Revision()==rev)
    vw=vw-20
    E.root.scripts.OnUpdate(nil,.02)
    assert(P.SetParent(child,nil) and P.SetParent(child,root))
    assert(R.UnloadScene(scene) and R.LoadScene(scene))
    assert(E.close() and mock.overrides().F8)
end

local function cycle()
    geometryCycle()
    assert(w.Command("edit"))
    workspace()
    native()
    insertion()
    for _,id in ipairs({root,child,scene,root}) do E.select(id) end
    for _,c in ipairs(E.object.components) do
        E.component=c.type E.cancel()
    end
    assert(not next(mock.overrides()))
    assert(w.Command("play") and not E.root.scripts.OnUpdate and not E.layer.shown)
    assert(not next(E.root.events) and not E.root.scripts.OnEvent)
    assert(mock.overrides().F8 and not E.insertID("object",root))
end
local function resources()
    local n,callbacks=0,0
    for _,f in ipairs(mock.frames()) do
        if editor(f) then
            n=n+1
            for _ in pairs(f.scripts) do callbacks=callbacks+1 end
        end
    end
    return n,#mock.frames()-n,callbacks
end
assert(E.close())
cycle()
local a,b,callbacks=resources()
for i=1,10 do cycle() end
local c,d,after=resources()
print("Editor/runtime warm",a,b,"after 10",c,d)
print("Editor scripts",callbacks,after)
assert(a==c and b==d and callbacks==after)
assert(E.toggle())
E.select(root)
mouse(target(root),"Down")
x=x+20
E.preview()
local before=P.Revision()
E.escape.scripts.OnHide()
assert(not E.drag and P.Revision()==before)
mouse(target(root),"Down")
assert(w.Command("help"))
mock.combat(true)
combat=true
assert(not P.MoveObject(child,scene,"root"))
E.event("PLAYER_REGEN_DISABLED")
assert(not w.Help.root.shown and not w.Command("help"))
assert(not E.open and not E.drag and E.pending and not E.toggle() and not P.Rename(root,"bad"))
assert(not next(mock.overrides()))
mock.combat(false)
combat=false
E.event("PLAYER_REGEN_ENABLED")
assert(mock.overrides().F8)
assert(E.toggle())
E.select(root)
shift=true
focus(E.info.pools.EditBox[1],"draft",0)
shift=false
start(root,child)
mock.combat(true)
combat=true
E.event("PLAYER_REGEN_DISABLED")
assert(not E.focus and not E.treeDrag and not E.open and not pad().shown)
local pending=E.pending
assert(w.Command("resetui") and E.pending==pending and not E.open and not next(mock.overrides()))
mock.combat(false)
combat=false
E.event("PLAYER_REGEN_ENABLED")
assert(E.toggle())
E.select(root)
shift=true
focus(E.info.pools.EditBox[1],"draft",0)
assert(E.peek and not E.windows.info.shown)
mock.combat(true)
combat=true
E.event("PLAYER_REGEN_DISABLED")
assert(not E.open and not E.focus and not E.peek and not pad().shown and not next(mock.overrides()))
mock.combat(false)
combat=false
E.event("PLAYER_REGEN_ENABLED")
assert(mock.overrides().F8 and E.toggle())
E.select(root)
focus(E.info.pools.EditBox[1],"draft",0)
assert(E.peek and w.Command("play") and not E.peek and not E.focus and not pad().shown)
assert(E.toggle())
E.select(root)
focus(E.info.pools.EditBox[1],"draft",0)
assert(E.peek and P.SetComponentProperties(ids.KeyBinding,{key="F7"}))
assert(not E.insertID("object",child))
E.root.scripts.OnUpdate(nil,.02)
assert(not E.peek and not E.focus and E.windows.info.shown)
shift=false
assert(E.close() and mock.overrides().F7 and not mock.overrides().F8)
assert(E.toggle())
mock.game().F7="MAP"
assert(E.close() and not mock.overrides().F7 and mock.game().F7=="MAP")
mock.game().F7=nil
assert(E.toggle())
local function tools()
    function GetNumSpellTabs() return 1 end
    function GetSpellTabInfo() return "tab",nil,16,1 end
    function GetNumMacroIcons() return 1000 end
    function GetMacroIconInfo(i) return "INV_"..i end
    function GetSpellCooldown(slot,kind)
        if kind then assert(slot==17) end
        return 10,10,1
    end
    local p=E.toolbox
    local function tool(title) click(p,title) end
    local function cell(id)
        for _,f in ipairs(p.pools.Button) do
            if f.shown and f.tip:find(id,1,true) then f.run() return end
        end
        error(id)
    end
    E.select(root)
    info("+ ProgressBar")
    info("+ Связь • value")
    tool("Все  >")
    tool("Юнит")
    tool("Unit.Health.Current")
    local y,rev=p.y,P.Revision()
    tool("player  >")
    assert(E.optionsOpen and p.y==y)
    local clip=E.menuPanel.scroll
    assert(clip.Height<=232 and clip.Point=="TOPLEFT")
    clip.Parent.scripts.OnMouseDown(clip.Parent)
    assert(not E.optionsOpen and P.Revision()==rev)
    local top=m.GetTop
    function m:GetTop() return 35 end
    tool("player  >")
    assert(clip.Point=="BOTTOMLEFT" and p.y==y)
    m.GetTop=top
    tool("target")
    tool("Применить связь")
    assert(E.idx.components[ids.ProgressBar].bindings.value.params.unit=="target")
    assert(P.SetBinding(ids.ProgressBar,"value",nil))
    E.cancel()
    info("+ Text")
    local rev=P.Revision()
    info("+ Связь • text")
    tool("Выбрать  >")
    tool("Spell.Cooldown.Remaining")
    local id=p.pools.EditBox[2]
    focus(id,"x",0,1)
    shift=true E.updatePicking()
    assert(E.peek and not E.windows.tool.shown)
    mouse(pad(),"Down")
    shift=false E.updatePicking()
    assert(E.windows.tool.shown and id.Text=="3044" and id.start==4)
    tool("Применить связь")
    assert(P.Revision()==rev+1 and not E.tool and w.GameData.Stats().ticker)
    assert(w.Command("bindings "..root):find("Active"))
    local draft=E.info.pools.Multi[1]
    focus(draft,"draft",2,4)
    E.root.scripts.OnUpdate(nil,.2)
    assert(draft.focus and draft.start==2 and draft.finish==4 and draft.Text=="draft")
    for _,f in ipairs(E.info.pools.Button) do
        if f.shown and f.tip:find("Связь • text • Active",1,true) then f.run() break end
    end
    tool("Снять связь")
    assert(not w.GameData.Stats().ticker)
    info("+ Texture")
    local before=P.Revision()
    info("Выбрать текстуру")
    cell("spell:3044")
    tool("Отмена")
    assert(P.Revision()==before and not E.windows.tool.shown)
    local function cycle()
        info("Выбрать текстуру")
        tool("Заклинания  >")
        tool("Иконки игры")
        tool(">")
        p.pools.EditBox[1]:SetText("inv_97")
        tool("Поиск")
        cell("icon:inv_97")
        tool("Отмена")
        info("- Texture")
        info("+ Texture")
    end
    cycle()
    local total,runtime,scripts=resources()
    for i=1,10 do cycle() end
    local n,r,s=resources()
    print("Picker warm and after 10",total,runtime,scripts,n,r,s)
    assert(total==n and runtime==r and scripts==s and P.Revision()==before)
    info("Выбрать текстуру")
    mouse(E.windows.tool.grip,"Down")
    x=x+15 E.workspaceUpdate()
    mouse(E.windows.tool.grip,"Up")
    assert(E.layout.tool.x==WoWUIStudioDB.editorWorkspace.tool.x)
    tool("Заклинания  >")
    tool("Аддон • тест")
    cell("Probe")
    tool("Применить текстуру")
    assert(E.idx.components[ids.Texture].properties.assetId=="addon:probe")
    info("Выбрать текстуру")
    assert(w.Command("resetui") and not E.tool and not E.windows.tool.shown)
end
tools()

for _,key in ipairs({"KeyBinding","SecureAction","Button","Text","Texture","ProgressBar","Cooldown"}) do
    assert(P.RemoveComponent(ids[key]))
end
mock.fault("Value")
assert(not P.AddComponent(root,"ProgressBar"))
mock.fault(nil)
E.select(root)
assert(not R.IsSceneLoaded(scene) and E.scene.enabled)
info("Загрузить")
info("|cffffab96Удалить объект")
info("Отмена")
assert(E.object.id==root)
info("|cffffab96Удалить объект")
info("Да, удалить")
assert(not E.id and not R.GetObject(child))
E.select(scene)
info("|cffffab96Удалить сцену")
info("Да, удалить")
assert(not E.id and E.close())
for _,command in ipairs({false,true}) do
    assert(E.toggle())
    assert(WoWUIStudio.Command("viewdemo create"))
    local lab=E.id
    if command then
        assert(P.Rename(lab,"Edited") and R.UnloadScene(lab))
        E.refresh()
        assert(WoWUIStudio.Command("viewdemo remove"))
    else info("|cffffab96Удалить сцену") end
    assert(E.confirm and E.confirm.id==lab)
    local abandoned=E.confirm
    info("Отмена")
    assert(not P.CommitDelete(abandoned))
    if command then assert(w.Command("viewdemo remove")) else info("|cffffab96Удалить сцену") end
    info("Да, удалить")
    assert(not E.idx.scenes[lab] and E.close())
end
assert(E.toggle() and WoWUIStudio.Command("reportdemo create"))
local report=E.id
assert(WoWUIStudio.Command("reportdemo remove"))
assert(E.confirm.id==report)
info("Да, удалить")
assert(not E.idx.scenes[report] and E.close())
do
    assert(E.toggle())
    local lab=assert(P.CreateScene("Conflict"))
    local victim=assert(P.CreateObject(lab,"Victim"))
    local label=assert(P.AddComponent(victim,"Text"))
    local owner=assert(P.CreateObject(lab,"Survivor"))
    local target=assert(P.AddComponent(owner,"Text"))
    local g=assert(w.Graph.Create("External"))
    local node=assert(w.Graph.Add(g,"Set.Text.text",{target=label}))
    assert(P.AddComponent(owner,"Behavior",{graphId=g}))
    E.refresh()
    E.select(victim)
    box(1,"draft")
    info("|cffffab96Удалить объект")
    assert(not E.confirm)
    E.cancel()
    info("|cffffab96Удалить объект")
    info("+ Граф External • 1")
    info("Показать • target")
    assert(E.graph.selection==node)
    click(E.graphUI.side,"Закрыть")
    info("Пересчитать удаление")
    info("+ Граф External • 1")
    info("Выбрать замену…")
    info("Conflict / Survivor / Text • "..target)
    info("Да, удалить")
    assert(not E.idx.objects[victim] and w.Graph.Find(E.data.graphs[g],node).config.target==target)
    E.select(lab)
    info("|cffffab96Удалить сцену")
    info("+ Граф External • 1")
    info("Включить граф в удаление")
    info("Да, удалить")
    assert(not E.idx.scenes[lab] and E.close())
end
do
    local lab=assert(P.CreateScene("Old graph demo","WUIS.GraphDemo.1"))
    local owner=assert(P.CreateObject(lab,"Source"))
    local label=assert(P.AddComponent(owner,"Text"))
    local g=assert(w.Graph.Create("Old graph"))
    assert(w.Graph.Add(g,"Set.Text.text",{target=label}))
    assert(P.AddComponent(owner,"Behavior",{graphId=g}))
    assert(not w.Command("graphdemo remove"))
    assert(E.toggle())
    local _,notice=w.Command("graphdemo remove")
    assert(notice:find("Инспектор") and E.confirm.id==lab)
    info("+ Граф Old graph • 1")
    info("Включить граф в удаление")
    info("Да, удалить")
    assert(not E.idx.scenes[lab] and not E.data.graphs[g] and E.close())
end
local one=assert(P.CreateObject("scene-main","A"))
local two=assert(P.CreateObject("scene-main","B"))
local three=assert(P.CreateObject("scene-main","C"))
assert(P.MoveObject(two,one,"before") and P.MoveObject(three,two,"child"))
local key=assert(P.AddComponent(three,"KeyBinding"))
assert(E.toggle())
assert(loadfile("tests/graph_editor.lua"))(mock,click,focus,one,function(a,b) x,y=(100+a)*scale,(900-b)*scale end,
    function(on) shift=on E.updatePicking() end)
assert(loadfile("tests/template_editor.lua"))(mock,click)
do
    function m:SetTexCoord(l,r,t,b) self.uv={l,r,t,b} end
    local obj=assert(P.CreateObject("scene-main","Mask"))
    E.select(obj)
    local texture=add("Texture")
    local mask=add("Mask")
    assert(E.info.maskPreview.shown)
    info("Форма • Circle · Fit  >")
    assert(E.optionsOpen)
    for _,f in ipairs(mock.frames()) do
        if f.shown and f.run and f.tip=="Rounded Rectangle" then f.run() break end
    end
    assert(E.draft.mode=="Rounded Rectangle" and not E.optionsOpen)
    local radius=E.info.pools.EditBox[2]
    radius:SetText("12")
    radius.scripts.OnTextChanged(radius,true)
    radius.scripts.OnEnterPressed(radius)
    assert(E.idx.components[mask].properties.radius==12)
    radius:SetText("40")
    radius.scripts.OnEscapePressed(radius)
    assert(E.idx.components[mask].properties.radius==12)
    info("Ещё  >")
    info("Удалить")
    info("Удалить Texture вместе с Mask")
    assert(not E.idx.components[texture] and not E.idx.components[mask] and not E.info.maskPreview.shown)
    assert(P.RemoveObject(obj))
    E.select("scene-main")
    assert(w.Command("shapedemo create"))
    local lab=E.id
    assert(w.Command("shapedemo remove") and E.confirm.id==lab)
    info("Да, удалить")
    assert(not E.idx.scenes[lab])
    assert(w.Command("statsdemo create"))
    local stats=E.id
    assert(w.Command("statsdemo create") and E.id==stats)
    local data=P.Get()
    for id,g in pairs(data.graphs) do
        for _,edge in ipairs(g.edges) do
            if edge.out:match("^Credit") then
                assert(w.Graph.Link(id,edge.from,(edge.out:gsub("^Credit","Source")),edge.to,edge.input,true))
            end
        end
    end
    E.select(stats)
    local before=P.Revision()
    info("Учёт урона питомца")
    info("Отмена")
    assert(P.Revision()==before and P.StatisticsPets(P.Get(),stats))
    info("Учёт урона питомца")
    info("Применить 8 замен")
    assert(P.Revision()==before+1 and not P.StatisticsPets(P.Get(),stats))
    data=P.Get()
    local doc=w.Model.index(data).scenes[stats]
    local session,list
    for _,obj in ipairs(doc.objects) do
        if obj.name=="Session" then session=obj.id end
        if obj.name=="List" then list=obj.id end
    end
    E.select(session)
    local rev=P.Revision()
    local name=E.info.pools.EditBox[1]
    focus(name,"Other",5)
    name.scripts.OnEscapePressed(name)
    assert(P.Revision()==rev and name.Text=="Session")
    info("+ Transform")
    local axis=E.info.pools.EditBox[2]
    local old=axis.Text
    focus(axis,"32",2)
    axis:ClearFocus()
    assert(P.Revision()==rev+1 and axis.Text=="32")
    focus(axis,old,#old)
    axis.scripts.OnEnterPressed(axis)
    axis:ClearFocus()
    assert(P.Revision()==rev+2)
    rev=P.Revision()
    for _,key in ipairs({"Урон","Лечение","Предложения воскрешения"}) do
        click(E.project,key)
        assert(E.resource.kind=="templates" and E.id==session)
    end
    local tid=E.resource.id
    E.openTemplate(tid)
    info("К сцене без сохранения")
    assert(E.id==session and E.resource.id==tid)
    click(E.project,"Типы")
    click(E.project,"PlayerStatistics")
    assert(E.resource.kind=="records")
    click(E.project,"Графы")
    click(E.project,"View / Урон")
    info("Открыть граф")
    assert(E.graph and E.graph.behavior and not E.graph.error,E.graph.error)
    click(E.graphUI.side,"Закрыть")
    info("< К сцене")
    assert(E.id==session and E.component=="Transform" and rev==P.Revision())
    E.select(list)
    info("+ CollectionView")
    local top=E.info.y
    click(bar,"Вид  >")
    assert(E.optionsOpen and E.info.y==top)
    click(bar,"Изолировать ветку")
    assert(E.solo==list and target(list) and not target(session))
    click(bar,"Вид  >")
    click(bar,"Показать всё")
    assert(not E.solo and target(session) and rev==P.Revision())
    click(bar,"Подробнее")
    assert(E.optionsOpen)
    click(bar,"Закрыть")
    assert(not E.optionsOpen)
    for _,o in ipairs(doc.objects) do
        if o.components[2] and o.components[2].type=="Behavior" then
            E.select(o.id)
            info("+ Behavior") info("Открыть граф")
            assert(not E.graph.error,E.graph.error)
            click(E.graphUI.side,"Весь граф")
            local l,t,r,b=E.bounds(E.graph)
            local view=E.graph.view
            assert(l*view.zoom+view.x>=0 and r*view.zoom+view.x<=E.graph.width)
            assert(t*view.zoom+view.y>=0 and b*view.zoom+view.y<=E.graph.height)
            for _,n in ipairs(E.graph.g.nodes) do
                local sample=w.Help.Example(n.type,n.config,E.data,E.graph.g)
                assert(w.Graph.Compile(sample.g,sample.data))
                local matched=false
                E.options(E.graph.g,w.Graph.defs[n.type],function(c)
                    c=c or {}
                    if c.kind==n.config.kind and c.var==n.config.var and c.field==n.config.field then matched=true end
                end)
                assert(matched,n.type)
            end
            click(E.graphUI.side,"Закрыть")
        end
    end
    E.select(stats)
    assert(w.Command("statsdemo remove") and E.confirm.id==stats)
    info("Отмена")
    assert(E.idx.scenes[stats])
    assert(w.Command("statsdemo remove"))
    info("Да, удалить")
    assert(not E.idx.scenes[stats])
end
mouse(E.windows.tree.grip,"Down")
x=x+80
mouse(E.windows.tree.grip,"Up")
assert(E.close() and mock.boot())
assert(not WoWUIStudio.Editor.open and WoWUIStudio.Editor.toggle())
assert(near(WoWUIStudio.Editor.layout.tree.x,100) and WoWUIStudio.Editor.close())
local restored=WoWUIStudio.Project.Get().scenes[1].objects
assert(restored[1].id==two and restored[2].id==one and restored[3].parentId==two)
assert(restored[3].components[2].type=="SecureAction" and restored[3].components[3].id==key)
WoWUIStudioDB.project.schemaVersion=999
assert(not mock.boot() and not WoWUIStudio.Editor.toggle() and WoWUIStudioDB.project.schemaVersion==999)
local err=WoWUIStudio.Storage.LastError()
assert(WoWUIStudio.Command("resetui") and err==WoWUIStudio.Storage.LastError() and WoWUIStudioDB.project.schemaVersion==999)
print("Editor mocks OK")
