local w=WoWUIStudio
local E,P,S,T,V=w.Editor,w.Project,w.State,w.Templates,w.Views
local line,button=E.line,E.button
local menu,shade,sample
local function section(p,title)
    p.y=p.y+5
    line(p,"|cff76dcff"..title.."|r")
end
function E.managed(id)
    local obj=E.idx.objects[id]
    local parent=obj and E.idx.objects[obj.parentId]
    if parent then
        for _,c in ipairs(parent.components) do if c.type=="Layout" and c.enabled then return true end end
    end
end
function E.hideOptions()
    if shade then shade:Hide() E.resetPanel(menu) end
    E.optionsOpen=nil
end
local function options(anchor,items,current,choose)
    E.hideOptions()
    if not shade then
        shade=CreateFrame("Frame",nil,E.root)
        shade:SetAllPoints(UIParent)
        shade:SetFrameStrata("TOOLTIP")
        shade:EnableMouse(true)
        shade:SetScript("OnMouseDown",E.hideOptions)
        local clip=CreateFrame("ScrollFrame",nil,shade)
        clip:SetWidth(326)
        clip:EnableMouse(true)
        clip:EnableMouseWheel(true)
        clip:SetScript("OnMouseWheel",function(f,d)
            f:SetVerticalScroll(math.max(0,math.min(f:GetVerticalScrollRange(),f:GetVerticalScroll()-d*56)))
        end)
        menu=CreateFrame("Frame",nil,clip)
        menu:SetWidth(326)
        menu.pools,menu.y,menu.scroll,menu.window={},5,clip,"info"
        clip:SetScrollChild(menu)
        E.tint(menu,.025,.04,.08)
    end
    for _,pair in ipairs(items) do
        line(menu,pair[2],function()
            E.hideOptions()
            choose(pair[1])
        end,pair[1]==current)
    end
    local clip=menu.scroll
    menu:SetHeight(menu.y+4)
    clip:SetHeight(math.min(232,menu.y+4))
    clip:ClearAllPoints()
    clip:SetPoint("TOPLEFT",anchor,"BOTTOMLEFT",0,-1)
    if clip.SetClampedToScreen then clip:SetClampedToScreen(true) end
    shade:Show()
    clip:UpdateScrollChildRect()
    clip:SetVerticalScroll(0)
    E.optionsOpen=true
    E.escape:Show()
end
local function selectField(p,title,list,value,set)
    local label="—"
    for _,pair in ipairs(list) do if pair[1]==value then label=pair[2] end end
    local b
    b=button(p,5,316,title.." • "..label.."  >",function() options(b,list,value,set) end,true)
    b.layoutSelector=E.renderLayout
    p.y=p.y+28
end
E.selectField=selectField
local function input(p,title,value)
    button(p,5,121,title)
    local box=E.box(p,129,192,value)
    p.y=p.y+28
    return box
end
function E.execute(fn,...)
    if not E.template then return fn(...) end
    local result,err,t=w.Storage.EditDraft(E.template,fn,...)
    if t then E.template,E.treeRev=t,nil end
    return result,err
end
function E.stopSample()
    if sample then sample:Hide() end
    V.StopSample()
end
function E.leaveTemplate()
    E.stopSample()
    if not E.template then return end
    w.Storage.CloseDraft()
    E.template,E.id,E.treeRev,E.component,E.draft=nil,E.previous,nil,nil,nil
end
-- Keep complex forms atomic. A selector may refresh its own draft only.
local function watch(box,action)
    local before=box:GetText()
    E.pendingInputs=E.pendingInputs or {}
    table.insert(E.pendingInputs,{box=box,before=before,action=action})
end
E.watchDraft=watch
function E.guardForm(action)
    if action==E.cancel or E.optionsOpen or not E.open then return true end
    for _,entry in ipairs(E.pendingInputs or {}) do
        if entry.box:GetText()~=entry.before and action~=entry.action then
            E.note("Черновик • примените правку или нажмите Esc")
            return false
        end
    end
    if E.layoutDirty and action~=E.apply then
        E.note("Черновик размещения • Применить или Esc")
        return false
    end
    return true
end
local function open(id)
    local t=P.Get().templates[id]
    if not E.templateLayer then
        E.templateLayer=CreateFrame("Frame",nil,E.root)
        E.templateLayer:SetAllPoints(UIParent)
        E.templateLayer:SetFrameStrata("HIGH")
    end
    local ok,err=w.Storage.ShowDraft(t)
    if not ok then return E.note(err) end
    E.previous,E.template,E.treeRev=E.id,t,nil
    E.select(T.plan(E.data,t).root.id)
end
local function preview(n)
    if not sample then
        sample=CreateFrame("Frame",nil,E.layer)
        sample:SetPoint("CENTER",UIParent,"CENTER",0,115)
    end
    sample:Show()
    local ok,err=pcall(V.Sample,E.template,E.data,sample,n)
    if not ok then E.note(err) end
end
function E.templateHeader(p)
    if not E.template then return end
    section(p,"Шаблон / "..E.template.name.." • черновик")
    line(p,"Сохранить шаблон",function()
        local ok,err=P.Template("save",E.template.id,E.template)
        if not ok then return E.note(err) end
        E.leaveTemplate()
        E.cancel()
    end,true)
    line(p,"К сцене без сохранения",function() E.leaveTemplate() E.cancel() end)
    button(p,5,155,"Просмотр ×1",function() preview(1) end)
    button(p,164,157,"Просмотр ×3",function() preview(3) end)
    p.y=p.y+28
    if not E.object then return true end
end
function E.resources(p,o)
    section(p,"Шаблоны")
    if o then
        line(p,"Создать шаблон из ветки",function()
            E.menu="template"
            E.refresh()
            p.scroll:SetVerticalScroll(p.scroll:GetVerticalScrollRange())
        end)
        if E.menu=="template" then
            local items={}
            for _,kind in ipairs({"String","Number","Boolean"}) do items[#items+1]={kind,kind} end
            for _,records in ipairs({E.data.records,S.builtins}) do
                for _,id in ipairs(S.Keys(records)) do items[#items+1]={id,records[id].name} end
            end
            local name=input(p,"Имя",o.name)
            local function create(kind)
                local id,err=P.Template("create",o.id,name:GetText(),kind)
                if not id then return E.note(err) end
                open(id)
            end
            selectField(p,"Тип → создать",items,nil,create)
            name:SetScript("OnEnterPressed",function() E.note("Выберите тип элемента") end)
            line(p,"Отмена",E.cancel)
        end
    end
    for _,id in ipairs(S.Keys(E.data.templates)) do
        local t=E.data.templates[id]
        line(p,t.name.." • "..S.Label(E.data,t.itemType).." / "..id,function() open(id) end,true)
        local name=input(p,"Имя",t.name)
        local function rename() E.change(P.Template,false,"rename",id,name:GetText()) end
        name:SetScript("OnEnterPressed",rename)
        button(p,5,100,"Изменить",rename)
        button(p,109,104,"Копия",function() E.change(P.Template,false,"duplicate",id) end)
        button(p,217,104,"Удалить",function() E.change(P.Template,false,"delete",id) end)
        p.y=p.y+28
    end
end
function E.layoutForm(p,c)
    E.renderLayout=true
    local fields=w.Components.GetType(c.type).fields
    local d=E.draft or w.Model.copy(c.properties)
    E.draft=d
    local boxes={}
    local function collect()
        for k,box in pairs(boxes) do d[k]=tonumber(box:GetText()) or box:GetText() end
    end
    local function pick(key,items)
        selectField(p,fields[key].label,items,d[key],function(value)
            collect()
            d[key]=value
            if key=="templateId" then d.variable,d.key="","Index" end
            E.refresh()
        end)
    end
    if c.type=="CollectionView" then
        section(p,"Шаблон")
        local templates={}
        for _,id in ipairs(S.Keys(E.data.templates)) do
            local t=E.data.templates[id]
            table.insert(templates,{id,t.name.." / "..id})
        end
        pick("templateId",templates)
        local t=E.data.templates[d.templateId]
        if t then
            line(p,"Открыть шаблон",function() open(t.id) end)
            section(p,"Данные • List<"..S.Label(E.data,t.itemType)..">")
            local sources={{"","Граф"}}
            for id,v in pairs(E.scene.variables) do
                if v.type=="List<"..t.itemType..">" then table.insert(sources,{id,v.name}) end
            end
            pick("variable",sources)
            local keys={{"Index","Index"}}
            local r=S.Record(E.data,t.itemType)
            for id,f in pairs(r and r.fields or {}) do
                if f.type=="String" or f.type=="Number" then table.insert(keys,{id,f.name}) end
            end
            pick("key",keys)
        end
    end
    section(p,"Размещение • черновик")
    for key in ("direction align size spacing left right top bottom overflow"):gmatch("%w+") do
        local f=fields[key]
        if f and f.enum then
            local items={}
            for _,value in ipairs(f.enum) do table.insert(items,{value,value}) end
            pick(key,items)
        elseif f then boxes[key]=input(p,f.label,d[key]) end
    end
    E.renderLayout=nil
    E.apply=function() collect() E.change(P.SetComponentProperties,false,c.id,d) end
    for k,value in pairs(d) do if c.properties[k]~=value then E.layoutDirty=true end end
    for _,box in pairs(boxes) do watch(box,E.apply) end
    line(p,"Применить",E.apply,true)
    line(p,"Отмена",E.cancel)
    if c.type=="CollectionView" then
        section(p,"Просмотр • применённые настройки")
        for _,n in ipairs({0,1,3}) do
            line(p,"Пример ×"..n,function()
                local ok,err=V.Preview(c.id,n)
                if not ok then E.note(err) end
            end)
        end
    end
end
function E.rowForm(p,c)
    local sources=T.sources(E.data,E.template)
    for _,key in ipairs(S.Keys(w.Components.GetType(c.type).fields)) do
        if w.Components.GetType(c.type).fields[key].bind then
            local b=c.row and c.row[key] or {}
            local items={{"","Статическое"}}
            for _,source in ipairs(S.Keys(sources)) do
                local kind=sources[source]
                if T.accept(key,kind) then
                    local prefix,id=source:match("^(%w+)%.(.+)$")
                    local label=id and prefix.."."..S.Record(E.data,E.template.itemType).fields[id].name or source
                    table.insert(items,{source,label.." • "..kind})
                end
            end
            section(p,"Данные / "..key)
            selectField(p,key,items,b.source or "",function(source)
                E.change(P.SetRow,false,c.id,key,source~="" and {source=source} or nil)
            end)
            if b.source and (key=="text" or key=="color" or key=="fillColor") then
                local boxes={}
                if key=="text" then
                    if sources[b.source]~="String" then boxes.precision=input(p,"Точность",b.precision or 0) end
                    boxes.prefix=input(p,"Префикс",b.prefix or "")
                    boxes.suffix=input(p,"Суффикс",b.suffix or "")
                else
                    if sources[b.source]=="Number" then boxes.threshold=input(p,"Порог ≥",b.threshold or 0) end
                    boxes.color=input(p,"R G B A",table.concat(b.color or {1,.7,.1,1}," "))
                end
                local function apply()
                    local patch={source=b.source}
                    for k,box in pairs(boxes) do
                        local text=box:GetText()
                        if k=="color" then
                            patch.color={}
                            for v in text:gmatch("%S+") do table.insert(patch.color,tonumber(v) or v) end
                        elseif k=="threshold" or k=="precision" then patch[k]=tonumber(text) or text
                        else patch[k]=text end
                    end
                    E.change(P.SetRow,false,c.id,key,patch)
                end
                for _,box in pairs(boxes) do watch(box,apply) box:SetScript("OnEnterPressed",apply) end
                line(p,"Применить формат • "..key,apply,true)
            end
        end
    end
end
