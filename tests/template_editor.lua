local mock,click=...
local w=WoWUIStudio
local P,E=w.Project,w.Editor
function mock.methods:SetAlpha(value) self.alpha=value end
local function info(title) click(E.info,title) end
local function option(title)
    assert(E.optionsOpen)
    for _,f in ipairs(mock.frames()) do
        if f.shown and f.run and f.tip==title and f.Parent==E.menuPanel then return f.run() end
    end
    error("Нет варианта "..title)
end
local id=assert(P.CreateObject("scene-main","Sample"))
assert(P.AddComponent(id,"Text"))
E.select(id)
info("Создать шаблон из ветки")
info("Тип → создать • —  >")
option("String")
local t=assert(E.template,E.status.tip)
assert(t.objects[1].id~=id)
info("+ Text")
info("text • Статическое  >")
option("Item • String")
assert(E.template.objects[1].components[2].row.text.source=="Item")
info("Просмотр ×3")
assert(not E.status.tip:find("lua:"),E.status.tip)
info("Сохранить шаблон")
assert(not E.template and E.id==id and P.Get().templates[t.id].objects[1].components[2].row)
local view=assert(P.CreateObject("scene-main","List"))
E.select(view)
info("+ Компонент")
info("CollectionView")
info("Шаблон • —  >")
option("Sample / "..t.id)
local size=E.info.pools.EditBox[2]
size:SetText("0")
size.scripts.OnEnterPressed(size)
assert(E.object.components[2].properties.templateId=="")
size:SetText("30")
info("Применить")
info("Пример ×3")
local c=E.object.components[2]
assert(w.Views.Inspect(c.id).count==3)
local function cycle()
    E.select(view)
    info("+ CollectionView")
    info("Открыть шаблон")
    assert(E.template.id==t.id)
    click(E.status.Parent,"+ Объект")
    assert(#E.template.objects==2)
    info("К сцене без сохранения")
    assert(E.id==view and #P.Get().templates[t.id].objects==1)
    assert(E.close() and not w.Views.Inspect(c.id).count)
    assert(E.toggle())
    return #mock.frames()
end
cycle()
local warm=cycle()
for i=1,10 do assert(cycle()==warm) end
print("Template editor native warm/10",warm,#mock.frames())
assert(P.RemoveObject(view) and P.Template("delete",t.id) and P.RemoveObject(id))
E.select("scene-main")
