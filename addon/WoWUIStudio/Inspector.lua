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

local function form(p,c)
    local fields=w.Components.GetType(c.type).fields
    local draft=E.draft or w.Model.copy(c.properties)
    E.draft=draft
    for k,f in pairs(fields) do if draft[k]==nil then draft[k]=f.default end end
    local readers,inputs={},{}
    local function collect()
        for _,read in ipairs(readers) do read() end
    end
    local function input(target,key,x,width,multi,numeric)
        local box=E.box(p,x,width,target[key],multi)
        inputs[#inputs+1]=box
        readers[#readers+1]=function()
            local value=box:GetText()
            target[key]=numeric and tonumber(value) or value
        end
    end
    local function choice(title,current,options,set)
        button(p,5,121,title)
        button(p,129,192,tostring(current).."  >",function()
            collect()
            for i,v in ipairs(options) do
                if current==v then set(options[i%#options+1]) break end
            end
            E.refresh()
        end,true)
        p.y=p.y+28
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
        line(p,"|cff76dcffФорма • результат на холсте|r")
        local labels={Circle="Circle · Fit",Ellipse="Ellipse · Stretch"}
        keys="mode"
        if not mask or round then keys=keys.." method" end
        if draft.mode~="Rectangle" then keys=keys.." quality" end
        if draft.mode=="Rounded Rectangle" then
            keys=keys.." separate "..(draft.separate and "TL TR BL BR" or "radius")
        end
        if not mask then keys=keys.." layer fillColor stroke strokeColor" end
        local function changed()
            for k,v in pairs(draft) do
                local old=c.properties[k]
                if type(v)=="table" then
                    for i=1,4 do if v[i]~=old[i] then return true end end
                elseif old~=v then return true end
            end
        end
        status=button(p,5,316,changed() and "|cffffbe76Черновик • Применить или Esc" or "Настройки применены")
        p.y=p.y+28
        if changed() then E.escape:Show() end
        for key in keys:gmatch("%w+") do
            local f=fields[key]
            if f.enum then
                local items={}
                for _,v in ipairs(f.enum) do items[#items+1]={v,labels[v] or v} end
                E.selectField(p,f.label,items,draft[key],function(value)
                    collect()
                    draft[key]=value
                    E.refresh()
                end)
            end
        end
    end
    for key in keys:gmatch("%w+") do
        local f,v=fields[key],draft[key]
        if shape and key=="separate" then line(p,"|cff76dcffРадиусы • локальные единицы|r") end
        if shape and key=="fillColor" then line(p,"|cff76dcffЗаливка и внутренняя обводка|r") end
        if shape and f.enum then
            -- All shape selectors share the floating template menu above.
        elseif c.type=="Transform" then
            local title=f.label
            if key=="sizeDeltaX" and draft.anchorMinX==draft.anchorMaxX then title="Width" end
            if key=="sizeDeltaY" and draft.anchorMinY==draft.anchorMaxY then title="Height" end
            button(p,5,121,title)
            input(draft,key,129,192,false,true)
            p.y=p.y+28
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
            line(p,(v and "[x] " or "[ ] ")..f.label,function()
                collect() draft[key]=not v E.refresh()
            end,v)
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
            button(p,5,250,f.label.." • R G B A")
            local sample=button(p,258,63,"")
            local function channel(i) return math.max(0,math.min(1,tonumber(v[i]) or 0)) end
            E.tint(sample,channel(1),channel(2),channel(3),channel(4))
            p.y=p.y+28
            for i=1,4 do input(v,i,5+(i-1)*80,76,false,true) end
            p.y=p.y+28
        elseif key=="text" then
            line(p,f.label)
            input(draft,key,5,316,true)
            p.y=p.y+88
        else
            button(p,5,121,f.label)
            input(draft,key,129,192,false,f.type=="number")
            p.y=p.y+28
            if key=="spellId" then preview(p,key,v) end
        end
        if f.bind and not E.template then
            E.bindingRow(p,c,key,function() collect() E.openTool(c,key) end)
        end
    end
    if c.type=="Transform" then
        local g=R.Geometry(E.id)
        if g then
            local size=button(p,5,316,"")
            p.y=p.y+28
            E.showSize=function(rect)
                size.tip=rect and ("Применено • %.3f × %.3f"):format(rect.logicalX,rect.logicalY)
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
    if shape then
        line(p,"|cff76dcffДиагностика • применено|r")
        if c.type=="Mask" then w.Shapes.preview(p,c.id) end
        line(p,w.Shapes.report(c.id))
        line(p,"Полосы экспериментальны • без сглаживания")
        line(p,"Выбор и клик прямоугольные, даже у Secure")
        for _,other in ipairs(E.object.components) do
            if other.type=="SecureAction" then
                line(p,"SecureAction • граф не меняет цвет здесь")
            end
        end
        if c.type=="Mask" then line(p,"Только Texture • дети не обрезаются") end
        for _,box in ipairs(inputs) do
            box:SetScript("OnTextChanged",function()
                status.text:SetText("|cffffbe76Черновик • Enter / Esc")
                E.escape:Show()
            end)
        end
    end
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
    if E.template or shape then for _,box in ipairs(inputs) do E.watchDraft(box,E.apply) end end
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
        button(p,5,175,(expanded and "- " or "+ ")..c.type,function()
            E.component=not expanded and c.type or nil
            E.draft=nil
            E.refresh()
        end,expanded)
        if c.type~="Transform" then
            button(p,183,65,c.enabled and "[x] Вкл" or "[ ] Выкл",function()
                E.change(P.SetComponentEnabled,false,c.id,not c.enabled)
            end)
            if mask and c.type=="Texture" then
                button(p,251,70,"Удалить",function() E.menu="maskDelete" E.refresh() end)
            elseif binding and c==secure then
                button(p,251,70,"Занято").tip="Сначала удалите KeyBinding"
            else
                button(p,251,70,"Удалить",function() E.change(P.RemoveComponent,false,c.id) end)
            end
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
