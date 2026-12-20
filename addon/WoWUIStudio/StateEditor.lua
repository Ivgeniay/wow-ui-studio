local w=WoWUIStudio
local G,E,S=w.Graph,w.Editor,w.State
local line=E.line
local function types(collections)
    local list={}
    local function add(t)
        list[#list+1]=t
        if collections then
            list[#list+1]="List<"..t..">"
            for _,k in ipairs({"String","Number"}) do list[#list+1]="Map<"..k..","..t..">" end
        end
    end
    for _,t in ipairs(S.Keys(G.types)) do if t~="Exec" then add(t) end end
    for _,t in ipairs(S.Keys(E.data.records)) do add(t) end
    for _,t in ipairs(S.Keys(S.builtins)) do add(t) end
    return list
end
E.catalogTypes=types
local function display(value)
    if type(value)=="table" then return table.concat(value,", ") end
    return tostring(value)
end
local function parse(t,text)
    if t=="Number" or t=="SpellID" then return tonumber(text) or text end
    if t=="Boolean" then
        if text=="true" then return true end
        if text=="false" then return false end
    elseif t=="Color" then
        local v={}
        for x in text:gmatch("[^, ]+") do v[#v+1]=tonumber(x) or x end
        return v
    end
    return text
end

-- Shared form for the scene inspector and the graph sidebar.
function E.declarations(panel,form,g,refresh,notice)
    local data,scene=E.data,E.scene and E.idx.scenes[E.scene.id] or E.data.scenes[1] or {}
    local parent=form.parent
    local record=data.records[parent]
    local o=record or parent==scene.id and scene or parent and g
    local items=not parent and data.records or record and record.fields or o.variables
    local selected=items[form.id]
    local function page(id,item)
        form.id,form.parent,form.kind,form.pick,form.confirm,form.name=item,id,"Number",nil,nil,nil
        refresh()
    end
    local function apply(action,name,t,default)
        if E.rev~=w.Project.Revision() then return E.cancel() end
        local result,err=S.Edit(action,parent,form.id,name,t,default)
        if not result then return notice(err) end
        E.rev,E.data=w.Project.Revision(),w.Project.Get()
        E.idx=w.Model.index(E.data)
        if not parent and action=="add" then return page(result) end
        page(parent)
    end
    line(panel,"Types",function() page(nil) end,not parent or record~=nil)
    if scene.id and not E.resource then line(panel,"Scene Variables • "..scene.name,function() page(scene.id) end,parent==scene.id) end
    if g then line(panel,"Instance Variables",function() page(g.id) end,parent==g.id) end
    if record then line(panel,record.name.." • поля",function() page(parent) end,true) end
    panel.y=panel.y+8
    E.section(panel,selected and "Свойства" or "Создание • черновик")
    local name=E.box(panel,5,316,selected and selected.name or form.name or "")
    panel.y=panel.y+28
    if selected then
        local function rename() apply("rename",name:GetText()) end
        E.simple(name,rename)
        line(panel,"Переименовать",rename,true)
        if not parent then line(panel,"Поля",function() page(selected.id) end) end
        local refs=S.Usage(data,selected.id)
        line(panel,"Ссылки • "..#refs.."  "..table.concat(refs,", "))
        line(panel,form.confirm and "Подтвердить удаление" or "Удалить",function()
            if form.confirm then apply("delete") else form.confirm=true refresh() end
        end)
        line(panel,"Назад",function() page(parent) end)
        return
    end
    local t,box
    if parent then
        t=form.kind or "Number"
        local choices,b={},nil
        for _,kind in ipairs(types(not record)) do choices[#choices+1]={kind,S.Label(data,kind)} end
        b=E.button(panel,5,316,"Тип • "..S.Label(data,t),function()
            E.dropdown(b,choices,t,function(kind)
                form.name,form.kind=name:GetText(),kind
                refresh()
            end)
        end,true)
        panel.y=panel.y+28
        if G.types[t] then
            line(panel,"Default • "..(t=="Boolean" and "true / false" or t))
            box=E.box(panel,5,316,display(G.types[t].default))
            panel.y=panel.y+28
        else line(panel,S.Parts(t) and "Пустая коллекция • индексы List с 1" or "Default • по полям") end
    end
    local function create()
        local value
        if box then value=parse(t,box:GetText()) end
        apply("add",name:GetText(),t,value)
    end
    name:SetScript("OnEnterPressed",create)
    if box then box:SetScript("OnEnterPressed",create) end
    line(panel,not parent and "+ Record" or record and "+ Поле" or "+ Variable",create,true)
    panel.y=panel.y+8
    line(panel,"Ресурсы")
    for _,id in ipairs(S.Keys(items)) do
        local item=items[id]
        local title=item.name
        if parent then
            title=title.." • "..S.Label(data,item.type)
            if G.types[item.type] then title=title.." = "..display(item.default) end
        end
        line(panel,title,function() page(parent,id) end)
    end
end
function E.sceneVariables(panel)
    if E.menu=="variables" then
        line(panel,"Назад",E.cancel)
        E.declarations(panel,E.draft,nil,function() E.refresh(true) end,E.note)
        return true
    end
    line(panel,"Scene Variables",function()
        E.menu,E.draft="variables",{parent=E.scene.id}
        E.refresh(true)
    end)
end

function E.signature(g,n)
    local graph=E.graph
    if graph and graph.document~=g then
        graph.document,graph.signatures=g,{}
    end
    if graph and n.id and graph.signatures[n.id] then return graph.signatures[n.id] end
    local ok,d=pcall(S.Resolve,E.data,g,n)
    if ok then
        if graph and n.id then graph.signatures[n.id]=d end
        return d
    end
end
function E.options(g,d,offer)
    local scene=E.scene and E.idx.scenes[E.scene.id] or {variables={}}
    local function option(c,label)
        local n={type=d.key,version=d.version,config=c}
        local resolved=E.signature(g,n)
        if resolved then offer(c,label,resolved) end
    end
    if d.fields.var then
        for _,o in ipairs({scene,g}) do
            for id,v in pairs(o.variables) do
                option({var=id},(o==scene and "Scene" or "Instance").." • "..v.name.." • "..S.Label(E.data,v.type))
            end
        end
    elseif d.fields.kind then
        for _,t in ipairs(types(true)) do
            local kind,element=S.Parts(t)
            local category=d.category
            if category=="Components" and kind=="List" or category=="Flow" or category==kind or category=="Record" and not kind and S.Record(E.data,t) then
                local label=S.Label(E.data,t)
                if d.fields.field then
                    local r=S.Record(E.data,element)
                    for id,f in pairs(r and r.fields or {}) do
                        option({kind=t,field=id,op=d.fields.op and "=" or nil},label.." • "..f.name)
                    end
                else option({kind=t},label) end
            end
        end
    elseif d.resolve then option({},"")
    else offer(nil,"",d) end
end
