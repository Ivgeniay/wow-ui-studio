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
function UIParent:GetEffectiveScale() return .8 end
function m:GetText() return self.Text end
function m:IsShown() return self.shown end
function m:GetVerticalScrollRange() return 1000 end
function m:GetVerticalScroll() return self.offset or 0 end
function m:SetVerticalScroll(v) self.offset=v end
for name in ("SetFrameStrata SetAutoFocus SetTextInsets SetCursorPosition ClearFocus SetMultiLine "..
    "EnableMouseWheel SetScrollChild UpdateScrollChildRect"):gmatch("%w+") do m[name]=function() end end

-- Combat allows independent editor frames only.
local function editor(f)
    local e=WoWUIStudio.Editor
    while f do
        if f==e.root or f==e.layer then return true end
        f=f.Parent
    end
end
local combat=false
for _,name in ipairs({"SetScript","Hide"}) do
    local old=m[name]
    m[name]=function(f,...)
        if combat then
            assert(editor(f))
            if name=="Hide" then f.shown=false else f.scripts[...]=select(2,...) end
        else old(f,...) end
    end
end
assert(mock.boot())
local w=WoWUIStudio
local P,R,E=w.Project,w.Runtime,w.Editor
local function click(panel,title)
    for _,b in ipairs(panel.pools.Button) do
        if b.shown and b.text.Text==title and b.run then b.scripts.OnClick(b) return end
    end
    error("Нет кнопки "..title)
end
local function info(title) click(E.info,title) end
local function box(i,value) E.info.pools.EditBox[i]:SetText(value) end
assert(not E.open and w.Command("play") and w.Command("edit"))
local bar=E.status.Parent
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
click(E.tree,"++  Объект")
assert(E.id==root)
info("+ Transform")
local db=WoWUIStudioDB.project
box(4,"-1")
info("Применить")
assert(db==WoWUIStudioDB.project)
box(4,"90")
info("Применить")
assert(E.object.components[1].properties.width==90)
local function add(key)
    info("+ Компонент")
    info(key)
    assert(E.object.components[#E.object.components].type==key)
    return E.object.components[#E.object.components].id
end
assert(not P.AddComponent(root,"KeyBinding"))
local ids={}
for _,key in ipairs({"Texture","Text","Button","SecureAction","ProgressBar","Cooldown","KeyBinding"}) do
    ids[key]=add(key)
    if key=="Texture" then info("path  >") box(3,"3044")
    elseif key=="Text" then E.info.pools.Multi[1]:SetText("Тест\nСтрока")
    elseif key=="Button" then info("[x] ЛКМ")
    elseif key=="SecureAction" then info("none  >") box(2,"3044")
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
assert(P.AddComponent(other,"SecureAction"))
assert(not P.AddComponent(other,"KeyBinding",{key="F8"}))
assert(P.RemoveObject(other))
local function target(id)
    for _,f in ipairs(E.targets) do if f.shown and f.objectId==id then return f end end
end
local function mouse(f,event,key) f.scripts["OnMouse"..event](f,key or "LeftButton") end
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
assert(drag(root,false,16,8).x==20)
assert(P.SetComponentProperties(E.object.components[1].id,{scale=2}))
E.select(child)
assert(P.SetComponentProperties(E.object.components[1].id,{anchor="BOTTOMRIGHT",relativeAnchor="TOPLEFT",scale=.5}))
local props=drag(child,true,8,-16)
assert(props.width==74 and props.height==84 and props.x==10 and props.y==-20)
assert(drag(child,false,8,0).x==20)
assert(drag(root,true,-500,0).width==1)
local clicks=0
assert(R.SubscribeClick(ids.Button,function() clicks=clicks+1 end))
local overlay=target(root)
assert(overlay.Parent==E.layer and E.layer.Parent==UIParent and overlay.mouse)
mouse(overlay,"Down","RightButton")
mouse(overlay,"Up","RightButton")
assert(clicks==0 and not E.drag)
mouse(target(child),"Down","RightButton")
assert(E.id==child and not E.drag)
local function cycle()
    assert(w.Command("edit"))
    for _,id in ipairs({root,child,scene,root}) do E.select(id) end
    for _,c in ipairs(E.object.components) do
        E.component=c.type E.cancel()
    end
    assert(not next(mock.overrides()))
    assert(w.Command("play") and not E.root.scripts.OnUpdate and not E.layer.shown)
    assert(mock.overrides().F8)
end
local function resources()
    local n=0
    for _,f in ipairs(mock.frames()) do if editor(f) then n=n+1 end end
    return n,#mock.frames()-n
end
assert(E.close())
cycle()
local a,b=resources()
for i=1,10 do cycle() end
local c,d=resources()
print("Editor/runtime warm",a,b,"after 10",c,d)
assert(a==c and b==d)
assert(E.toggle())
E.select(root)
mouse(target(root),"Down")
x=x+20
E.preview()
local before=P.Revision()
E.escape.scripts.OnHide()
assert(not E.drag and P.Revision()==before)
mouse(target(root),"Down")
mock.combat(true)
combat=true
E.event("PLAYER_REGEN_DISABLED")
assert(not E.open and not E.drag and E.pending and not E.toggle() and not P.Rename(root,"bad"))
assert(not next(mock.overrides()))
mock.combat(false)
combat=false
E.event("PLAYER_REGEN_ENABLED")
assert(mock.overrides().F8)
assert(E.toggle())
assert(P.SetComponentProperties(ids.KeyBinding,{key="F7"}))
assert(E.close() and mock.overrides().F7 and not mock.overrides().F8)
assert(E.toggle())
mock.game().F7="MAP"
assert(E.close() and not mock.overrides().F7 and mock.game().F7=="MAP")
mock.game().F7=nil
assert(E.toggle())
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
WoWUIStudioDB.project.schemaVersion=999
assert(not mock.boot() and not WoWUIStudio.Editor.toggle() and WoWUIStudioDB.project.schemaVersion==999)
print("Editor mocks OK")
