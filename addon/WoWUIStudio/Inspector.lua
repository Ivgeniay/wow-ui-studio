local w=WoWUIStudio
local E,P,R=w.Editor,w.Project,w.Runtime
local button,line=E.button,E.line
local order={Behavior=true,Layout=true,CollectionView=true,
    Transform="anchoredPositionX anchoredPositionY sizeDeltaX sizeDeltaY scaleX scaleY pivotX pivotY anchorMinX anchorMinY anchorMaxX anchorMaxY",
    Texture="spellId layer color uMin uMax vMin vMax",Shape=true,Mask=true,
    Text="text font horizontal vertical color",
    SecureAction="left right shiftLeft", Button="left right",
    Cooldown="spellId", KeyBinding="key mouseButton",
    ProgressBar="min max value orientation fillColor backgroundColor"
}
local payload={spell="spellId",item="itemId",macro="text"}

local function preview(p,key,id)
    local name,icon
    local n=tonumber(id)
    if n and n>0 and n<=2147483647 and n%1==0 then
        if key=="spellId" then
            local title,_,texture=GetSpellInfo(n)
            name,icon=title,texture
        elseif GetItemInfo then
            name=GetItemInfo(n)
            icon=select(10,GetItemInfo(n))
        end
    end
    line(p,(icon and "|T"..icon..":18|t " or "")..(name or "Нет данных в клиенте"))
end

local details={}
local function form(p,c)
    local fields=w.Components.GetType(c.type).fields
    local draft=E.draft or w.Model.copy(c.properties)
    E.draft=draft
    for k,f in pairs(fields) do if draft[k]==nil then draft[k]=f.default end end
    local readers,inputs={},{}
    local function refresh()
        local mark=E.bookmark()
        E.refresh()
        if mark and mark.key then
            for _,kind in ipairs({"EditBox","Multi"}) do
                local pool=p.pools[kind] or {}
                for i=1,pool.used or 0 do
                    if pool[i].fieldKey==mark.key then return E.restoreBookmark(mark,pool[i]) end
                end
            end
        end
    end
    local function collect()
        for _,read in ipairs(readers) do read() end
    end
    local function input(target,key,x,width,multi,numeric)
        local box=E.box(p,x,width,target[key],multi)
        box.fieldKey=(target==draft and "" or target==draft.strokeColor and "stroke" or "sub")..key
        inputs[#inputs+1]=box
        readers[#readers+1]=function()
            local value=box:GetText()
            target[key]=numeric and tonumber(value) or value
        end
        return box
    end
    local function choice(title,current,options,set)
        local items={}
        for _,value in ipairs(options) do items[#items+1]={value,tostring(value)} end
        E.selectField(p,title,items,current,function(value)
            collect() set(value) refresh()
            E.note("Черновик • Применить или Esc")
        end)
    end
    if c.type=="Texture" then
        E.assetPreview(p,draft,function() collect() E.openTool(c) end)
    end
    local keys=order[c.type]
    local shape=c.type=="Shape" or c.type=="Mask"
    local status
    if shape then
        local mask=c.type=="Mask"
        local round=draft.mode=="Circle" or draft.mode=="Ellipse"
        keys="mode"
        if draft.mode=="Rounded Rectangle" then
            keys=keys.." separate "..(draft.separate and "TL TR BL BR" or "radius")
        end
        if not mask then keys=keys.." fillColor passAlpha stroke strokeColor layer" end
        if not mask or round then keys=keys.." method" end
        if draft.mode~="Rectangle" then keys=keys.." quality" end
        local function changed()
            for k,v in pairs(draft) do
                local old=c.properties[k]
                if type(v)=="table" then
                    for i=1,4 do if v[i]~=old[i] then return true end end
                elseif old~=v and not (old==nil and v==fields[k].default) then return true end
            end
        end
        status=button(p,5,316,changed() and "|cffffbe76Черновик • Применить или Esc" or "Применённые значения")
        p.y=p.y+28
        if changed() then E.escape:Show() end
    elseif c.type~="Transform" then E.section(p,"Параметры") end
    for key in keys:gmatch("%w+") do
        local f,v=fields[key],draft[key]
        if shape then
            local heading=({mode="Геометрия",fillColor="Заливка",stroke="Обводка",layer="Отрисовка"})[key]
            if c.type=="Mask" and (key=="method" or key=="quality" and not (draft.mode=="Circle" or draft.mode=="Ellipse")) then heading="Отрисовка" end
            if heading then E.section(p,heading) end
        end
        if shape and f.enum then
            local items={}
            for _,option in ipairs(f.enum) do
                items[#items+1]={option,({Circle="Circle · Fit",Ellipse="Ellipse · Stretch"})[option] or option}
            end
            E.selectField(p,f.label,items,v,function(value)
                collect() draft[key]=value refresh()
            end)
        elseif c.type=="Transform" then
            local x=key:sub(-1)=="X"
            if x then
                local title=f.label:sub(1,-3)
                if key=="sizeDeltaX" and draft.anchorMinX==draft.anchorMaxX and draft.anchorMinY==draft.anchorMaxY then title="Размер" end
                button(p,5,105,title)
            end
            button(p,x and 111 or 218,21,x and "|cffeb9a96X" or "|cff9fd5acY")
            input(draft,key,x and 133 or 240,81,false,true)
            if not x then p.y=p.y+28 end
        elseif c.type=="Texture" and key=="spellId" then
            button(p,5,121,"Spell ID →",function()
                collect()
                draft.sourceType="spell"
                E.refresh()
            end)
            input(draft,key,129,192,false,true)
            p.y=p.y+28
            if draft.sourceType=="spell" then preview(p,key,v) end
        elseif f.enum then
            choice(f.label,v,f.enum,function(option) draft[key]=option end)
        elseif f.type=="boolean" then
            local toggle=button(p,9,312,(v and "[x] " or "[ ] ")..f.label,function()
                collect() draft[key]=not v refresh()
            end,v)
            toggle.layoutSelector=true
            p.y=p.y+28
        elseif f.type=="action" then
            choice(f.label,v.type,f.choices,function(option)
                local a={type=option}
                if payload[option] then a[payload[option]]="" end
                draft[key]=a
            end)
            local prop=payload[v.type]
            if prop=="text" then
                input(v,prop,5,316,true)
                p.y=p.y+88
            elseif prop then
                button(p,5,121,prop)
                input(v,prop,129,192,false,true)
                p.y=p.y+28
                preview(p,prop,v[prop])
            end
        elseif f.type=="color" then
            E.colorFields(p,f.label,function(i,x,width) return input(v,i,x,width,false,true) end)
        elseif key=="text" then
            line(p,f.label)
            input(draft,key,5,316,true)
            p.y=p.y+88
        else
            local nested=shape and (key=="radius" or #key==2)
            button(p,nested and 20 or 9,nested and 106 or 117,f.label)
            input(draft,key,129,192,false,f.type=="number")
            p.y=p.y+28
            if key=="spellId" then preview(p,key,v) end
        end
        if f.bind and not E.template then
            E.bindingRow(p,c,key,function() collect() E.openTool(c,key) end)
        end
    end
    if c.type=="Transform" then
        local group=E.object.groupAlpha or 1
        button(p,5,170,"Группа • %")
        local opacity=E.box(p,179,142,group*100)
        p.y=p.y+28
        E.simple(opacity,function()
            local value=tonumber(opacity:GetText())
            if not value or value<0 or value>100 then return E.note("Введите 0–100 • было "..group*100) end
            E.change(P.SetGroupAlpha,false,E.id,value/100)
        end)
        local g=R.Geometry(E.id)
        if g then
            local size=button(p,5,316,"")
            p.y=p.y+28
            E.showSize=function(rect)
                size.tip=rect and ("Прямоугольник • "..E.dimensions(rect))
                    or "Без предпросмотра"
                size.text:SetText(size.tip)
            end
            E.showSize(g.rect)
            local function preset(title,x,y,column)
                button(p,5+106*column,104,title,function()
                    collect()
                    local ok,err=w.Layout.validate(draft)
                    if not ok then return E.note(err) end
                    local current=R.Geometry(E.id)
                    if not current then return E.note("Нет геометрии") end
                    local solved,result=pcall(w.Layout.preset,current.base,draft,x,y)
                    if not solved then return E.note(result) end
                    E.draft=result
                    E.refresh()
                    E.escape:Show()
                end)
            end
            for i,name in ipairs({"TOPLEFT","TOP","TOPRIGHT","LEFT","CENTER","RIGHT",
                                  "BOTTOMLEFT","BOTTOM","BOTTOMRIGHT"}) do
                local point=w.Layout.points[name]
                preset(name,point[1],point[2],(i-1)%3)
                if i%3==0 then p.y=p.y+28 end
            end
            preset("Stretch X",nil,.5,0)
            preset("Stretch Y",.5,nil,1)
            preset("Stretch XY",nil,nil,2)
            p.y=p.y+28
        else
            line(p,"Без предпросмотра • сцена выгружена")
        end
    end
    if shape or c.type=="Transform" then
        local method,count,note=w.Shapes.summary(c.id)
        if shape and note then line(p,"|cffffbe76"..note) end
        if c.type=="Mask" then w.Shapes.preview(p,c.id) end
        local header=(details[c.id] and "- " or "+ ").."Диагностика"
        if shape then header=header.." • "..method.." · "..count.." частей" end
        p.y=p.y+11
        local toggle=button(p,5,316,header,function()
            collect()
            details[c.id]=not details[c.id]
            refresh()
        end)
        toggle.layoutSelector=true
        p.y=p.y+28
        if details[c.id] then
            line(p,"Применённые значения • "..c.id)
            if shape then
                line(p,"Фактически • "..method.." · "..count.." частей")
                if note then line(p,"Причина • "..note) end
                if method=="Strips" then line(p,"Полосы экспериментальны • без сглаживания") end
                line(p,"Выбор и клик прямоугольные")
                if c.type=="Mask" then line(p,"Только Texture • дети не обрезаются") end
            end
        end
    end
    if shape then
        for _,box in ipairs(inputs) do
            box:SetScript("OnTextChanged",function(field)
                if field.previewColor then field.previewColor() end
                status.text:SetText("|cffffbe76Черновик • Enter / Esc")
                E.escape:Show()
            end)
        end
    end
    if details[c.id] and (c.type=="Shape" or c.type=="Transform") then
        local inherited,o=1,E.object
        local interactive=false
        while o do
            inherited=inherited*(o.groupAlpha or 1)
            for _,part in ipairs(o.components) do
                if o~=E.object and part.enabled and part.type=="Shape" and part.properties.passAlpha then
                    inherited=inherited*part.properties.fillColor[4]
                end
                if part.enabled and (part.type=="Button" or part.type=="SecureAction") then interactive=true end
            end
            o=E.idx.objects[o.parentId]
        end
        local a=c.properties.fillColor and c.properties.fillColor[4] or 1
        line(p,"Frame учитывает группы, цвет — ещё и заливку")
        line(p,("Группы и предки %.1f%% • локально %.1f%%"):format(100*inherited,100*a))
        line(p,("Итог по проекту %.1f%%"):format(100*a*inherited))
        local native=R.FrameAlpha(E.id)
        if native then line(p,("Frame • фактически %.1f%%"):format(100*native)) end
        if interactive and a*inherited<1 then line(p,"Прозрачность не отключает клики") end
    end
    E.section(p,"Действия формы")
    local errorRow=button(p,5,316,"")
    p.y=p.y+28
    local function fail(reason)
        errorRow.tip=tostring(reason)
        errorRow.text:SetText("|cffff9777"..errorRow.tip)
        E.note(errorRow.tip)
    end
    E.apply=function()
        collect()
        local ok,err=w.Components.GetType(c.type).validate(draft)
        if not ok then return fail(err) end
        if c.type=="KeyBinding" then
            ok,err=R.CheckKey(draft.key,c.id)
            if not ok then return fail(err) end
        end
        E.change(P.SetComponentProperties,false,c.id,draft)
    end
    for _,box in ipairs(inputs) do
        if E.template or shape then E.watchDraft(box,E.apply) end
        if not E.template and (c.type=="Transform" or c.type=="Cooldown") then
            E.simple(box,E.apply)
        elseif not shape then
            box:SetScript("OnTextChanged",function(field,user)
                if field.previewColor then field.previewColor() end
                if user and not E.peek then E.note("Черновик • Применить или Esc") end
            end)
        end
    end
    button(p,5,155,"Применить",E.apply,true)
    button(p,164,157,"Отмена",E.cancel)
    p.y=p.y+32
end

function E.components(p,o)
    line(p,"+ Компонент",function()
        E.menu=E.menu~="add" and "add" or nil
        E.draft=nil
        E.refresh()
        if E.menu then E.escape:Show() end
    end,true)
    if E.menu=="add" then
        for _,key in ipairs(w.Components.List()) do
            if order[key] and (not E.template or w.Templates.allowed[key]) and key~="Transform" then
                line(p,key,function()
                    E.component=key
                    E.change(P.AddComponent,false,o.id,key)
                end)
            end
        end
        return
    end
    local binding,secure,mask
    for _,c in ipairs(o.components) do
        if c.type=="Mask" then mask=c end
        if c.type=="KeyBinding" then binding=c end
        if c.type=="SecureAction" then secure=c end
    end
    for _,c in ipairs(o.components) do
        local expanded=E.component==c.type
        local head=button(p,5,c.type=="Transform" and 316 or 175,(expanded and "- " or "+ ")..c.type,function()
            E.component=not expanded and c.type or nil
            E.draft=nil
            E.refresh()
        end)
        head.baseColor=E.style.header
        E.tint(head,unpack(head.baseColor))
        head.band=head.band or head:CreateTexture(nil,"BACKGROUND")
        head.band:ClearAllPoints()
        head.band:SetPoint("TOPLEFT",head,"TOPLEFT")
        head.band:SetPoint("BOTTOMRIGHT",p,"TOPRIGHT",-5,-p.y-25)
        head.band:SetTexture(unpack(E.style.header))
        head.band:Show()
        if c.type~="Transform" then
            button(p,183,65,c.enabled and "[x] Вкл" or "[ ] Выкл",function()
                E.change(P.SetComponentEnabled,false,c.id,not c.enabled)
            end)
            local actions
            actions=button(p,251,70,"Ещё  >",function()
                local items={{1,"Копировать ID • "..c.id}}
                if binding and c==secure then items[2]={2,"Сначала удалите KeyBinding"}
                else items[2]={3,"Удалить"} end
                E.dropdown(actions,items,nil,function(key)
                    if key==1 then E.details(c.id)
                    elseif key==2 then E.note("Сначала удалите KeyBinding")
                    elseif mask and c.type=="Texture" then E.menu="maskDelete" E.refresh()
                    else E.change(P.RemoveComponent,false,c.id) end
                end)
            end)
        end
        p.y=p.y+28
        if c.type=="Texture" and E.menu=="maskDelete" then
            line(p,"Удалить Texture вместе с Mask",function() E.change(P.RemoveComponent,false,c.id,true) end)
            line(p,"Отмена",E.cancel)
        end
        if expanded and order[c.type] then
            if c.type=="KeyBinding" then
                if not secure.enabled then line(p,"Неактивно • SecureAction выключен") end
                local actual=R.GetComponent(c.id)
                local ok,reason=R.CheckKey(c.properties.key,c.id)
                line(p,reason or (c.properties.key=="" and "Пустая клавиша • снято" or
                    (actual and actual.active and "Приостановлено до Play" or "Проверьте сцену, объект и SecureAction")))
            end
            if c.type=="Behavior" then E.behavior(p,c)
            elseif c.type=="Layout" or c.type=="CollectionView" then E.layoutForm(p,c)
            else
                if c.type=="Transform" and E.managed(o.id) then line(p,"Layout управляет позицией и размером") end
                form(p,c)
                if E.template then E.rowForm(p,c) end
            end
        end
    end
end
