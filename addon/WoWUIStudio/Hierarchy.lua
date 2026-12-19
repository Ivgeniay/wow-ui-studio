local w=WoWUIStudio
local E,P,R=w.Editor,w.Project,w.Runtime
local button=E.button
local function nextRow(p) p.y=p.y+28 end
local function state(entry,active)
    return (entry.enabled and "+" or "-")..(active and "+" or "-").."  "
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
        local b=button(p,x+25,214-x,state(entry,active)..name,down,id==E.id)
        b.entryId,b.rowX,b.rowY=id,x+25,p.y
        p.rows[#p.rows+1]=b
        b.run=nil
        b:SetScript("OnClick",nil)
        b:SetScript("OnMouseDown",down)
        b:SetScript("OnMouseUp",up)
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
    if E.templateHeader(p) then return end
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
    if not E.template then E.resources(p,o) end
end
