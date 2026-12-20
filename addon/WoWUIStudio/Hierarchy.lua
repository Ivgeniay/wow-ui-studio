local w=WoWUIStudio
local E,P,R=w.Editor,w.Project,w.Runtime
local button=E.button
local function nextRow(p) p.y=p.y+28 end
local function state(entry)
    local scene=E.idx.owner[entry.id] or entry
    if not R.IsSceneLoaded(scene.id) then
        if scene.enabled or R.StartError(scene.id) then return "Ошибка запуска",R.StartError(scene.id) or w.Storage.LastError() end
        return "Сцена выгружена"
    end
    if scene==entry then return "Загружена" end
    if not entry.enabled then return "Отключён" end
    local parent=E.idx.objects[entry.parentId]
    while parent do
        if not parent.enabled then return "Отключён родитель "..parent.name end
        parent=E.idx.objects[parent.parentId]
    end
    return "Активен"
end
local hints={root="В корень",child="Внутрь",before="Перед",after="После"}
local function clearMark(d)
    if d.mark then d.mark:Hide() d.mark=nil end
end
function E.stopTree()
    if E.treeDrag then clearMark(E.treeDrag) E.treeDrag=nil end
end

local function hit(x,y)
    local p=E.tree
    local view=p.scroll
    if not view:IsVisible() then return end
    local scale=view:GetEffectiveScale()
    local dx,dy=x/scale-view:GetLeft(),view:GetTop()-y/scale
    if dx<0 or dx>view:GetWidth() or dy<0 or dy>view:GetHeight() then return end
    local offset=dy+view:GetVerticalScroll()
    for _,b in ipairs(p.rows) do
        local h=offset-b.rowY
        if h>=0 and h<25 and dx>=b.rowX and dx<=b.rowX+b:GetWidth() then
            if E.idx.scenes[b.entryId] then return b,"root" end
            return b,h<7 and "before" or h>=18 and "after" or "child"
        end
    end
end

function E.overRow()
    local b=hit(GetCursorPosition())
    if not b or GetMouseFocus and GetMouseFocus()~=b then return false end
    local scene=E.idx.owner[b.entryId]
    return scene and not scene.marker and scene.id~="wuis-smoke"
end

function E.treePreview()
    local d=E.treeDrag
    local x,y=GetCursorPosition()
    if not d.active then
        if (x-d.x)^2+(y-d.y)^2<25 then return end
        d.active=true
        if GameTooltip then GameTooltip:Hide() end
    end
    local b,zone=hit(x,y)
    if d.previewed and d.row==b and d.zone==zone then return d.target,zone end
    clearMark(d)
    d.previewed,d.row,d.zone,d.target=true,b,zone,nil
    local title=d.id.." • "..E.idx.objects[d.id].name.." • "
    if not b then E.note(title.."Вне строки • Esc отменяет") return end
    local valid,reason=w.Model.moveTarget(E.idx,d.id,b.entryId,zone)
    local t=b.mark or b:CreateTexture(nil,"OVERLAY")
    b.mark,d.mark=t,t
    t:ClearAllPoints()
    if valid and (zone=="before" or zone=="after") then
        local edge=zone=="before" and "TOP" or "BOTTOM"
        t:SetPoint(edge.."LEFT",b,edge.."LEFT")
        t:SetPoint(edge.."RIGHT",b,edge.."RIGHT")
        t:SetHeight(3)
        t:SetTexture(1,.75,.22,1)
    else
        t:SetAllPoints(b)
        if valid then t:SetTexture(.1,1,.6,.45) else t:SetTexture(1,.12,.1,.6) end
    end
    t:Show()
    E.note(title..(valid and hints[zone] or reason))
    if valid then d.target=b.entryId return d.target,zone end
end

local function down(b,mouse)
    if mouse~="LeftButton" or not E.open or InCombatLockdown() or E.drag or E.treeDrag then return end
    if E.rev~=P.Revision() then return E.cancel() end
    E.raise("tree")
    local id=b.entryId
    if E.idx.objects[id] and E.pickObject(id,"Hierarchy") then return end
    if E.peek or E.moving then return end
    local scene=E.idx.owner[id]
    if not scene or scene.marker or scene.id=="wuis-smoke" then return E.select(id) end
    local x,y=GetCursorPosition()
    E.treeDrag={id=id,x=x,y=y}
    E.escape:Show()
end
local function up(_,mouse)
    local d=E.treeDrag
    if mouse~="LeftButton" or not d then return end
    if InCombatLockdown() then return E.close(true) end
    if E.rev~=P.Revision() then return E.cancel() end
    local target,zone=E.treePreview()
    E.stopTree()
    if not d.active then return E.select(d.id) end
    if not target then return E.cancel() end
    if not E.guardForm() then return end
    local ok,err=E.execute(P.MoveObject,d.id,target,zone)
    if ok then
        if zone=="child" or zone=="root" then E.fold[target]=nil end
        E.treeRev=nil
    end
    E.select(d.id)
    if not ok then E.note("Ошибка • "..tostring(err)) end
end

function E.hierarchy(p)
    p.rows={}
    local search=E.box(p,5,157,E.filter or "")
    local function find()
        E.filter=search:GetText()
        E.treeRev=nil
        E.refresh()
        p.scroll:SetVerticalScroll(0)
    end
    button(p,166,73,"Поиск",find)
    search:SetScript("OnEnterPressed",find)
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
    local matches={}
    local function match(entry)
        local found=E.lower(entry.name.." "..entry.id):find(E.lower(E.filter or ""),1,true)
        for _,child in ipairs(children[entry.id] or {}) do
            if match(child) then found=true end
        end
        matches[entry.id]=found
        return found
    end
    for _,scene in ipairs(E.data.scenes) do match(scene) end
    local function row(entry,depth)
        if not matches[entry.id] then return end
        local id=entry.id
        local x=5+math.min(depth,6)*12
        if children[id] then
            button(p,x,23,E.fold[id] and "+" or "-",function()
                E.fold[id]=not E.fold[id]
                E.treeRev=nil
                E.cancel()
            end)
        end
        local reason,detail=state(entry)
        local active=reason=="Активен" or reason=="Загружена"
        x=x+25
        if depth>0 then
            local check=button(p,x,31,entry.enabled and "[x]" or "[ ]",function()
                local scene=E.idx.owner[id]
                if not scene.marker and scene.id~="wuis-smoke" then E.change(P.SetObjectEnabled,false,id,not entry.enabled) end
            end)
            check.tip=reason
            x=x+34
        end
        local tag=depth==0 and (active and " • загр." or detail and " • ошибка" or " • выгруж.") or active and "" or " • выкл."
        local b=button(p,x,239-x,entry.name..tag,down,id==E.id)
        if id~=E.id then E.tint(b,unpack(depth==0 and E.style.header or E.style.panel)) end
        if not active and id~=E.id then b.text:SetTextColor(unpack(E.style.muted)) end
        b.entryId,b.rowX,b.rowY=id,x,p.y
        p.rows[#p.rows+1]=b
        b.run=nil
        b:SetScript("OnClick",nil)
        b:SetScript("OnMouseDown",down)
        b:SetScript("OnMouseUp",up)
        b.tip=entry.name.." • "..id.." / "..reason..(detail and " / "..detail or "")
        nextRow(p)
        if not E.fold[id] or (E.filter or "")~="" then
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
function E.requestDelete(id,systemPlan)
    assert(E.open and not E.template and not InCombatLockdown(),"Нужен Edit сцены")
    if E.graph or E.tool or not E.guardForm() then return E.note("Закройте инструмент или примените правку") end
    for kind,pool in pairs(E.info.pools) do
        if kind~="Button" then
            for i=1,pool.used do
                local box=pool[i]
                if box:GetText()~=box.initial then return E.note("Примените черновик или нажмите Esc") end
            end
        end
    end
    if E.id~=id and E.draft and E.menu~="variables" then return E.note("Закройте форму компонента") end
    local plan,err=systemPlan
    if not plan then plan,err=P.PlanDelete(id) end
    if not plan then return E.note(err) end
    if E.id~=id then E.draft,E.component,E.menu=nil,nil,nil end
    E.id,E.confirm,E.returnDelete=id,plan,nil
    if E.layout.info.hidden then E.toggleWindow("info") end
    E.raise("info")
    E.refresh(true)
end
local function review(p,entry,plan)
    line(p,"Удалить «"..entry.name.."»?")
    line(p,"Объекты • "..plan.objects.."   Переменные • "..plan.variables)
    line(p,"Отмена",E.cancel)
    if E.draft then line(p,"Черновик будет потерян при удалении") end
    local function expand(key,title)
        line(p,(plan.open==key and "− " or "+ ")..title,function()
            if plan.open==key then plan.open=nil else plan.open=key end
            E.refresh()
        end)
        return plan.open==key
    end
    if #plan.removed>0 and expand("removed","Удалить ресурсы • "..#plan.removed) then
        for _,name in ipairs(plan.removed) do line(p,name) end
    end
    for _,text in ipairs(plan.kept) do line(p,"Сохранится • "..text) end
    for _,text in ipairs(plan.changes) do line(p,text) end
    if #plan.conflicts==0 then
        return line(p,"Да, удалить",function()
            if E.confirm~=plan then return end
            E.change(P.CommitDelete,false,plan)
            if E.confirm==plan then
                local reason=E.status.tip
                E.cancel()
                E.note(reason)
            end
        end,true)
    end
    line(p,"Требуют решения • "..#plan.conflicts)
    local groups={}
    for i,r in ipairs(plan.conflicts) do
        groups[r.owner]=groups[r.owner] or {}
        table.insert(groups[r.owner],i)
    end
    for key,indices in pairs(groups) do
        local first=plan.conflicts[indices[1]]
        if expand(key,first.title.." • "..#indices) then
            line(p,key)
            local function resolve(i,action)
                local nextPlan,err=P.ResolveDelete(plan,i,action)
                if not nextPlan then return E.note(err) end
                E.confirm=nextPlan
                E.refresh(true)
            end
            if first.include then
                line(p,"Нет других назначений")
                line(p,"Включить граф в удаление",function() resolve(indices[1],"include") end)
            end
            for id,path in pairs(first.users) do line(p,path..".graphId • "..id) end
            if next(first.users) then
                line(p,"Отвязать эти Behavior • предпросмотр",function() resolve(indices[1],"detach") end)
            end
            for _,index in ipairs(indices) do
                local i=index
                local r=plan.conflicts[i]
                line(p,r.label)
                line(p,(r.node or r.decl).." → "..r.target)
                line(p,"Показать • "..r.field,function()
                    E.returnDelete,E.confirm=plan.id,nil
                    if r.decl and not E.data.graphs[r.owner] then
                        if E.idx.scenes[r.owner] then E.id=r.owner end
                        E.menu,E.draft="variables",{parent=r.owner,id=r.decl}
                        E.refresh(true)
                        E.note(r.label)
                    else
                        local user=next(r.users)
                        if user then E.id=E.idx.owner[user].id end
                        E.refresh()
                        E.showDependency(r)
                    end
                end)
                if next(r.options) then
                    line(p,"Выбрать замену…",function() plan.pick=i E.refresh() end)
                    if plan.pick==i then
                        for id,path in pairs(r.options) do
                            local replacement=id
                            line(p,path.." • "..id,function() resolve(i,replacement) end)
                        end
                    end
                else line(p,"Обязательное поле • нет замены") end
            end
        end
    end
end

function E.inspect(p)
    if E.resource then return E.resourceInspector(p,E.resource) end
    if E.returnDelete then
        local id=E.returnDelete
        line(p,"Пересчитать удаление",function()
            local scene=E.idx.scenes[id]
            if scene and (scene.marker or id=="wuis-smoke") then w.RemoveSystemScene(id,true)
            else E.requestDelete(id) end
        end)
    end
    local o,s,id=E.object,E.scene,E.id
    if E.templateHeader(p) then return end
    if not s then return line(p,"Выберите строку или нажмите + Сцена") end
    local entry=o or s
    local loaded=R.IsSceneLoaded(s.id)
    local reason,detail=state(entry)
    line(p,entry.name.." • "..reason,function() E.details(detail or id) end)
    if detail then line(p,"Подробнее • ошибка запуска",function() E.details(detail) end) end
    if E.confirm then
        E.escape:Show()
        if not E.template then return review(p,entry,E.confirm) end
        line(p,"Удалить "..entry.name.." ?")
        line(p,"Затронуто объектов • "..count(entry))
        line(p,"Да, удалить",function() E.change(o and P.RemoveObject or P.RemoveScene,false,id) end,true)
        return line(p,"Отмена",E.cancel)
    end
    if not o and not E.template then
        line(p,"Экспорт",function() E.openTransfer(id) end)
        if s.pendingReview then line(p,"Проверить действия и доверие",function() E.openTransfer(id,true) end,true) end
    end
    if not loaded and s.enabled then
        line(p,"Снять загрузку",function() E.change(R.UnloadScene,false,s.id) end)
    end
    if not loaded then line(p,s.enabled and "Ошибка загрузки • нет просмотра" or "Нет просмотра • загрузите сцену") end
    if not o or not loaded then
        if loaded then line(p,"Выгрузка сбросит данные сессии") end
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
    if not o and not E.template then
        line(p,"Учёт урона питомца",function() E.menu="pets" E.refresh() end)
        if E.menu=="pets" then
            local plan,reason=P.StatisticsPets(E.data,id)
            if plan then
                local revision=E.rev
                line(p,plan.graph.." • "..E.data.graphs[plan.graph].name)
                line(p,"On.Damage • "..plan.event)
                for _,patch in ipairs(plan.changes) do
                    local e=patch.edge
                    line(p,e.out.." →")
                    line(p,patch.out)
                    line(p,"   "..e.to.." • "..patch.target.."."..e.input)
                end
                line(p,"Применить 8 замен",function() E.change(P.ApplyStatisticsPets,false,id,revision) end)
            else
                line(p,reason)
                line(p,"Справка → поиск «питомец»")
            end
            line(p,"Отмена",E.cancel)
        end
    end
    if not o and s.statsLab then
        local changes=P.StatisticsTitles(E.data,id)
        if #changes>0 then
            line(p,"Заголовки • предварительный просмотр",function() E.menu="titles" E.refresh() end)
            if E.menu=="titles" then
                local revision=E.rev
                for _,patch in ipairs(changes) do line(p,patch.graph.." / убрать префикс • "..patch.title) end
                line(p,"Исправить заголовки",function() E.change(P.RepairStatisticsTitles,false,id,revision) end)
                line(p,"Отмена",E.cancel)
            end
        end
    end
    if not o and E.sceneVariables(p) then return end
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
    E.simple(name,rename)
    button(p,214,107,"Имя • ОК",rename)
    nextRow(p)
    if not o and not E.template then
        line(p,"ID сцены • "..id,function() E.details(id) end)
        local alias=E.box(p,5,170,s.alias or "")
        local function save() E.change(P.SetAlias,false,id,alias:GetText()) end
        E.simple(alias,save)
        button(p,180,141,"Псевдоним • ОК",save)
        nextRow(p)
        local macro="/wuis "..(s.alias or "scene "..id).." toggle"
        line(p,macro,function() E.details(macro) end)
    end
    if o then
        line(p,(o.enabled and "[x]" or "[ ]").." Включён • "..reason,
            function() E.change(P.SetObjectEnabled,false,id,not o.enabled) end)
        local parent=E.idx.objects[o.parentId]
        line(p,"Родитель • "..(parent and parent.name.." "..parent.id or "корень"),function()
            E.menu="parent" E.refresh(true) E.escape:Show()
        end)
    end
    if o then E.components(p,o) end
    if not E.template then E.resources(p,o) end
    p.y=p.y+12
    line(p,"|cffffab96Удалить "..(o and "объект" or "сцену"),function()
        if E.template then E.confirm=id E.refresh(true) else E.requestDelete(id) end
    end)
end
