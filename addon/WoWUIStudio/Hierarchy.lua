local w=WoWUIStudio
local E,P,R=w.Editor,w.Project,w.Runtime
local button=E.button
local function nextRow(p) p.y=p.y+28 end
local function state(entry,active)
    return (entry.enabled and "+" or "-")..(active and "+" or "-").."  "
end
function E.hierarchy(p)
    button(p,5,234,"Флаги   •   локально / работает")
    nextRow(p)
    local children={}
    for _,scene in ipairs(E.data.scenes) do
        for _,o in ipairs(scene.objects) do
            local parent=o.parentId or scene.id
            children[parent]=children[parent] or {}
            table.insert(children[parent],o)
        end
    end
    E.children=children
    local function row(entry,depth)
        local id=entry.id
        local x=5+math.min(depth,6)*12
        if children[id] then
            button(p,x,23,E.fold[id] and "+" or "-",function()
                E.fold[id]=not E.fold[id]
                E.treeRev=nil
                E.cancel()
            end)
        end
        local obj=R.GetObject(id)
        local active=R.IsSceneLoaded(id) or (obj and obj.active)
        local name=(depth==0 and "|cff78dfff" or "")..entry.name
        local b=button(p,x+25,214-x,state(entry,active)..name,function() E.select(id) end,id==E.id)
        b.tip=entry.name.." • "..id
        nextRow(p)
        if not E.fold[id] then
            for _,child in ipairs(children[id] or {}) do row(child,depth+1) end
        end
    end
    for _,scene in ipairs(E.data.scenes) do row(scene,0) end
end
local function count(entry)
    local n=entry.objects and 0 or 1
    for _,child in ipairs(E.children[entry.id] or {}) do n=n+count(child) end
    return n
end
local function line(p,title,run,selected)
    button(p,5,316,title,run,selected)
    nextRow(p)
end
E.line=line
function E.inspect(p)
    local o,s,id=E.object,E.scene,E.id
    if not s then return line(p,"Выберите строку или нажмите + Сцена") end
    local entry=o or s
    local loaded=R.IsSceneLoaded(s.id)
    line(p,(o and "Объект" or "Сцена").." • "..id..(E.locked and " • служебная" or ""))
    if E.confirm then
        E.escape:Show()
        line(p,"Удалить "..entry.name.." ?")
        line(p,"Затронуто объектов • "..count(entry))
        line(p,"Да, удалить",function() E.change(o and P.RemoveObject or P.RemoveScene,false,id) end,true)
        return line(p,"Отмена",E.cancel)
    end
    if not loaded and s.enabled then
        line(p,"Снять загрузку",function() E.change(R.UnloadScene,false,s.id) end)
    end
    if not loaded then line(p,s.enabled and "Ошибка загрузки • нет просмотра" or "Нет просмотра • загрузите сцену") end
    if not o or not loaded then
        line(p,loaded and "Выгрузить" or "Загрузить",function()
            E.change(loaded and R.UnloadScene or R.LoadScene,false,s.id)
            if E.locked then w.RestoreDemo() end
        end)
    end
    if E.locked then
        line(p,entry.name)
        if o then for _,c in ipairs(o.components) do line(p,c.type) end end
        return
    end
    if E.menu=="parent" then
        line(p,"Отмена",E.cancel)
        line(p,"В корень",function() E.change(P.SetParent,false,id,nil) end)
        for _,obj in ipairs(s.objects) do
            local parent=obj.id
            if parent~=id then line(p,obj.name.." • "..parent,function() E.change(P.SetParent,false,id,parent) end) end
        end
        return
    end
    local name=E.box(p,5,206,entry.name)
    local function rename() E.change(P.Rename,false,id,name:GetText()) end
    name:SetScript("OnEnterPressed",rename)
    button(p,214,107,"Имя • ОК",rename)
    nextRow(p)
    if o then
        local active=R.GetObject(id)
        line(p,(o.enabled and "[x]" or "[ ]").." Включён • "..(active and active.active and "работает" or "неактивен"),
            function() E.change(P.SetObjectEnabled,false,id,not o.enabled) end)
        local parent=E.idx.objects[o.parentId]
        line(p,"Родитель • "..(parent and parent.name.." "..parent.id or "корень"),function()
            E.menu="parent" E.refresh(true) E.escape:Show()
        end)
    end
    line(p,"|cffffab96Удалить "..(o and "объект" or "сцену"),function() E.confirm=id E.refresh(true) end)
    if o then E.components(p,o) end
end
