local w=WoWUIStudio
local E,P,S,G=w.Editor,w.Project,w.State,w.Graph
local button,line=E.button,E.line
local tabs={{"templates","Шаблоны"},{"graphs","Графы"},{"records","Типы"}}
local tab,query,reverse="templates","",false

local function lower(s)
    return (s:lower():gsub("Ё","ё"):gsub("\208[\144-\175]",function(c)
        local b=c:byte(2)
        return b<160 and string.char(208,b+32) or string.char(209,b-32)
    end))
end
E.lower=lower
function E.catalog()
    local p=E.project
    local offset=p.scroll:GetVerticalScroll()
    E.resetPanel(p)
    if E.resource and not E.data[E.resource.kind][E.resource.id] then E.resource=nil end
    if E.template then
        button(p,5,234,"Открыт черновик шаблона")
        p.y=p.y+28
    else
        button(p,5,234,"Импорт сцены",function() E.openTransfer() end)
        p.y=p.y+28
        local x=5
        for i,pair in ipairs(tabs) do
            local key,width=pair[1],({94,73,61})[i]
            button(p,x,width,pair[2],function()
                tab,query=key,""
                p.scroll:SetVerticalScroll(0)
                E.catalog()
            end,tab==key)
            x=x+width+3
        end
        p.y=p.y+28
        local search=E.box(p,5,119,query)
        local function find()
            query=search:GetText()
            p.scroll:SetVerticalScroll(0)
            E.catalog()
        end
        search:SetScript("OnEnterPressed",find)
        button(p,128,63,"Поиск",find)
        button(p,194,45,reverse and "Я-А" or "А-Я",function() reverse=not reverse find() end)
        p.y=p.y+32
        local entries=E.data[tab]
        local keys=S.Keys(entries)
        table.sort(keys,function(a,b)
            local x,y=lower(entries[a].name)..a,lower(entries[b].name)..b
            if reverse then return x>y end
            return x<y
        end)
        for _,id in ipairs(keys) do
            local item=entries[id]
            if lower(item.name.." "..id):find(lower(query),1,true) then
                local b=button(p,5,234,item.name,function()
                    if not E.resource then E.beforeResource={component=E.component,offset=E.info.scroll:GetVerticalScroll()} end
                    E.resource={kind=tab,id=id,form={id=id}}
                    if E.layout.info.hidden then E.toggleWindow("info") end
                    E.raise("info")
                    E.cancel()
                    E.info.scroll:SetVerticalScroll(0)
                end,E.resource and E.resource.id==id)
                if not E.resource or E.resource.id~=id then E.tint(b,unpack(E.style.panel)) end
                b.tip=item.name.." / "..id
                p.y=p.y+28
            end
        end
        if p.y==65 then button(p,5,234,"Нет ресурсов") p.y=p.y+28 end
    end
    p:SetHeight(p.y+5)
    p.scroll:UpdateScrollChildRect()
    p.scroll:SetVerticalScroll(math.min(offset,p.scroll:GetVerticalScrollRange()))
end

function E.usage(p,kind,id)
    local refs=kind=="records" and S.Usage(E.data,id) or {}
    for _,scene in ipairs(E.data.scenes) do
        for _,o in ipairs(scene.objects) do
            for _,c in ipairs(o.components) do
                if kind=="templates" and c.type=="CollectionView" and c.properties.templateId==id
                    or kind=="graphs" and c.type=="Behavior" and c.properties.graphId==id then
                    refs[#refs+1]=scene.name.." / "..o.name.." / "..c.id
                end
            end
        end
    end
    table.sort(refs)
    line(p,"Где используется • "..#refs)
    for _,ref in ipairs(refs) do line(p,ref) end
end

function E.resourceInspector(p,r)
    local item=E.data[r.kind][r.id]
    local function back()
        E.resource=nil
        E.component=E.beforeResource.component
        E.cancel()
        E.info.scroll:SetVerticalScroll(E.beforeResource.offset)
    end
    line(p,"< К сцене",back)
    if not item then return line(p,"Ресурс удалён") end
    line(p,item.name.." / "..r.id,function() E.details(r.id) end,true)
    E.usage(p,r.kind,r.id)
    if r.kind=="templates" then E.templateProperties(p,r.id)
    elseif r.kind=="graphs" then
        line(p,"Открыть граф",function()
            local owner,behavior
            for _,s in ipairs(E.data.scenes) do
                for _,obj in ipairs(s.objects) do
                    for _,c in ipairs(obj.components) do
                        if c.type=="Behavior" and c.properties.graphId==r.id then owner,behavior=obj,c.id break end
                    end
                    if owner then break end
                end
                if owner then break end
            end
            E.graphContext={id=E.id}
            if owner then E.id,E.scene=owner.id,E.idx.owner[owner.id] end
            E.openGraph(r.id,behavior)
        end,true)
        local name=E.box(p,5,316,item.name)
        p.y=p.y+28
        local function rename() E.change(G.Rename,false,r.id,name:GetText()) end
        E.simple(name,rename)
        line(p,"Переименовать",rename)
        line(p,r.confirm and "Подтвердить удаление" or "Удалить граф",function()
            if r.confirm then E.change(G.Delete,false,r.id) else r.confirm=true E.refresh() end
        end)
    else
        E.declarations(p,r.form,nil,function() E.refresh() end,E.note)
    end
end
