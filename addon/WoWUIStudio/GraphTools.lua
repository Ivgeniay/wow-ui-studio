local w=WoWUIStudio
local G,E,A=w.Graph,w.Editor,w.GraphRuntime
local button,line=E.button,E.line

function E.nodeName(g,n)
    local d=E.signature(g,n)
    local t=n.type
    if d and d.variable then
        t=({["Variable.Get"]="Прочитать",["Variable.Set"]="Установить",["Variable.Changed"]="Изменение"})[t] or t
        t=t.." "..d.variable.name
    elseif d and d.category=="Constants" then t=t.." • "..w.Bindings.Describe(n.config.value) end
    return t
end
function E.bounds(v,filter)
    local l,t,r,b
    for _,n in ipairs(v.g.nodes) do
        if not filter or filter[n.id] then
            local x,y=n.position.x,n.position.y
            local d=v.readOnly and v.defs[n.id] or E.signature(v.g,n)
            local box=v.boxes and v.boxes[n.id]
            if box then x,y=box.x,box.y end
            local rows=d and math.max(#w.State.Keys(d.inputs),#w.State.Keys(d.outputs)) or 1
            l,t=math.min(l or x,x),math.min(t or y,y)
            r,b=math.max(r or x,x+200),math.max(b or y,y+(box and box.h or 31+24*rows))
        end
    end
    return l,t,r,b
end
function E.fitGraph(v,filter)
    local l,t,r,b=E.bounds(v,filter)
    if not l then return end
    local z=math.max(.005,math.min(1,(v.width-48)/(r-l),(v.height-72)/(b-t)))
    local x,y=(v.width-z*(r+l))/2,(v.height-z*(b+t))/2+10
    v.view={x=x,y=y,zoom=z}
    G.View(v.id,x,y,z)
end
function E.jump(v,id,redraw)
    v.selected,v.selection,v.menu,v.confirm={[id]=true},id,nil,nil
    E.fitGraph(v,v.selected)
    redraw()
end
function E.graphTools(p,v,redraw,mutate,confirm)
    local function fit(ids) E.fitGraph(v,ids) redraw() end
    button(p,5,96,"Весь граф",function() fit() end)
    button(p,105,116,"К выделению",function() fit(v.selected) end)
    local menu
    menu=button(p,225,96,"Режим  >",function()
        E.dropdown(menu,{{1,"Сдвиг камеры"},{2,"Рамка"},{3,"Добавить / убрать"},{4,"Группы"},{5,"Найти узел"}},
            v.mode,function(i)
                if i<=3 then v.mode=i else v.menu=i==4 and "groups" or "find" end
                redraw()
            end)
    end)
    p.y=p.y+28
    local n=#w.State.Keys(v.selected)
    line(p,({"Сдвиг","Рамка","Добавить / убрать"})[v.mode].." • Выбрано "..n.." • Группы",function() v.menu="groups" redraw() end)
    if v.menu=="find" then
        local box=E.box(p,5,208,v.search or "")
        local function find() v.search=box:GetText() redraw() end
        box:SetScript("OnEnterPressed",find)
        button(p,218,103,"Найти",find)
        p.y=p.y+28
        for _,item in ipairs(v.g.nodes) do
            local target=E.idx.owner[item.config.target]
            local name=E.nodeName(v.g,item).." • "..item.id.." "..(target and target.name or "")
            if E.lower(name.." "..item.type.." "..(item.config.target or "")):find(E.lower(v.search or ""),1,true) then
                line(p,name,function() E.jump(v,item.id,redraw) end)
            end
        end
        return true
    elseif v.menu~="groups" then return end
    local name=E.box(p,5,194,"Группа")
    p.y=p.y+28
    local function group(op,id,value) mutate(G.Group,op,id,value) end
    local function create() group("create",name:GetText(),v.selected) end
    name:SetScript("OnEnterPressed",create)
    line(p,"Объединить выделение",create)
    if n>0 then confirm(v,"Удалить выделение",function() mutate(G.Batch,v.selected) end) end
    for _,g in ipairs(v.g.groups or {}) do
        E.section(p,g.name.." • "..#g.members)
        local box=E.box(p,5,189,g.name)
        local function rename() group("rename",g.id,box:GetText()) end
        box:SetScript("OnEnterPressed",rename)
        button(p,198,123,"Переименовать",rename)
        p.y=p.y+28
        line(p,g.enabled and "[x] Включена" or "[ ] Отключена",function() group("toggle",g.id) end)
        line(p,"Выделить группу",function()
            v.selected,v.selection,v.mode={},g.members[1],1
            for _,id in ipairs(g.members) do v.selected[id]=true end
            v.menu=nil fit(v.selected)
        end)
        line(p,"Добавить выделение",function() group("add",g.id,v.selected) end)
        line(p,"Исключить выделение",function() group("exclude",g.id,v.selected) end)
        line(p,"Разгруппировать",function() group("ungroup",g.id) end)
    end
    return true
end
function E.connections(p,v,n,d,redraw,mutate)
    E.section(p,"Связи")
    local watch=A.Observed(v.behavior,v.g.generation)
    local function value(port) return watch and watch.ports[port] or "нет данных" end
    for _,edge in ipairs(v.g.edges) do
        if edge.from==n.id or edge.to==n.id then
            local a,b=G.Find(v.g,edge.from),G.Find(v.g,edge.to)
            local title=E.nodeName(v.g,a).."."..edge.out.." → "..E.nodeName(v.g,b).."."..edge.input
            line(p,title,function() E.jump(v,n==a and b.id or a.id,redraw) end)
            button(p,5,205,value(b.id.."<"..edge.input),function() E.details(title.."\n"..edge.id.." "..a.id.." → "..b.id.."\n"..value(b.id.."<"..edge.input)) end)
            button(p,214,107,"Разорвать",function() mutate(G.Remove,edge.id) end)
            p.y=p.y+28
        end
    end
    E.section(p,"Диагностика • "..(v.behavior or "нет Behavior"))
    if v.behavior then
        line(p,watch and "Остановить наблюдение" or "Наблюдать при следующем Play",function()
            if watch then A.Watch(nil) else A.Watch(v.behavior) end
            redraw()
        end)
    end
    if watch and watch.error then
        line(p,watch.error,function() E.details(watch.error) end)
        for _,item in ipairs(v.g.nodes) do
            if watch.error:find(" "..item.id.." ",1,true) then
                line(p,"К узлу • "..item.id,function() E.jump(v,item.id,redraw) end)
            end
        end
    end
    if d then
        line(p,"Справка • "..n.type,function() w.Help.Open(n.type,n,v.g) end)
        for _,dir in ipairs({"<",">"}) do
            local ports=dir=="<" and d.inputs or d.outputs
            for _,k in ipairs(w.State.Keys(ports)) do
                line(p,(dir=="<" and "Вход " or "Выход ")..k.." • "..w.State.Label(E.data,ports[k]).." • "..value(n.id..dir..k))
            end
        end
    end
end
function E.portSummary(d)
    local function list(t)
        local a={}
        for _,k in ipairs(w.State.Keys(t)) do a[#a+1]=k.." "..t[k] end
        return table.concat(a,", ")
    end
    return list(d.inputs).." → "..list(d.outputs)
end

-- Registry metadata is shared by the graph catalog and offline index.
local categories={Events="События",Constants="Константы",Components="Компоненты",Logic="Логика",
    Comparison="Сравнение",Math="Математика",Flow="Управление потоком",Debug="Диагностика",
    Variable="Переменные",Record="Записи",List="Списки",Map="Словари",UI="Интерфейс",
    Convert="Преобразования",["Game Data"]="Игровые данные",Group="Группа",Chat="Чат",String="Строки"}
local verbs={Add="Сложение плюс",Subtract="Вычитание",Multiply="Умножение",Divide="Деление",Min="Минимум",Max="Максимум",
    Clamp="Ограничение диапазона",AND="Логическое И",OR="Логическое ИЛИ",NOT="Отрицание",Branch="Ветвление если условие",
    Sequence="Последовательность",Number="Число",String="Строка",Boolean="Логическое значение",Color="Цвет прозрачность RGBA",
    SpellID="Заклинание",AssetID="Ресурс",Start="Запуск старт",Click="Клик мышь кнопка нажатие объект",
    Damage="Урон",Heal="Лечение",GroupChanged="Изменение состава",Upsert="Добавить или заменить запись",
    Get="Получить",Set="Установить запись",Changed="Изменение",Reset="Сброс",Clear="Очистить",Remove="Удалить",
    FilterByField="Фильтр по полю",SortByField="Сортировка по полю",Values="Значения",Keys="Ключи",Count="Количество",
    Select="Выбор",Log="Журнал",Equal="Равно",NotEqual="Не равно",Greater="Больше",Less="Меньше",ForEach="Перебор цикл",
    BooleanColor="Цвет по условию",NumberText="Число в текст",BooleanText="Условие в текст",Confirm="Подтверждение",
    GetField="Чтение поля",WithField="Изменить поле",Create="Создать запись",HasKey="Наличие ключа",Append="Дополнить список",
    Preview="Предпросмотр",PreviewList="Предпросмотр списка",Take="Первые строки",Visible="Видимость",ScrollTo="Прокрутка",
    QueueLoss="Потери очереди",Read="Читать",Watch="Наблюдать",IsEmpty="Пустой список",Sort="Сортировка",Concat="Соединить строки"}
for key,d in pairs(G.defs) do
    d.section=categories[d.category] or d.category
    local words={}
    for token in key:gmatch("[^.]+") do if verbs[token] then table.insert(words,verbs[token]) end end
    d.localized=table.concat(words," ")
    d.search=d.section.." "..d.localized.." "..d.hint
    if key=="On.Damage" then d.search=d.search.." питомец пет владелец" end
end
