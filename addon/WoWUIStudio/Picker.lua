local w=WoWUIStudio
local E,G,B,A=w.Editor,w.GameData,w.Bindings,w.Assets
local button,line=E.button,E.line

local function picture(f,p)
    if not f.icon then
        f.icon=f:CreateTexture(nil,"ARTWORK")
        f.icon:SetAllPoints(f)
    end
    f.icon:Show()
    return A.Paint(f.icon,p)
end
function E.assetPreview(p,draft,open)
    local f=button(p,5,50,"",open)
    f:SetHeight(50)
    local note=picture(f,draft)
    button(p,60,261,"Выбрать текстуру",open,true)
    p.y=p.y+27
    button(p,60,261,note or (draft.sourceType=="path" and "Существующая текстура" or
        draft.sourceType=="spell" and "Spell #"..draft.spellId or draft.assetId))
    p.y=p.y+29
end
local function current(c,key)
    local status,v,err=B.Status(c.id,key)
    return status.." • "..(err or B.Describe(v or c.properties[key]))
end
function E.bindingRow(p,c,key,open)
    local bound=type(c.bindings)=="table" and c.bindings[key]~=nil
    local f=button(p,5,316,"+ Связь • "..key,open,bound)
    if bound then
        local function refresh()
            local title="Связь • "..key.." • "..current(c,key)
            if f.tip~=title then f.tip=title f.text:SetText(title) end
        end
        table.insert(E.live,refresh)
        refresh()
    end
    p.y=p.y+28
end
function E.liveUpdate()
    for _,refresh in ipairs(E.live) do refresh() end
    if E.tool and E.tool.refresh then E.tool.refresh() end
end
function E.closeTool()
    E.hideOptions()
    E.blur()
    E.tool=nil
    E.resetPanel(E.toolbox)
    E.windows.tool:Hide()
    E.resetting=true
    E.escape:Hide()
    E.resetting=false
end

local draw
local function redraw(t)
    for _,read in ipairs(t.readers) do read() end
    draw(t)
end
local function input(t,record,key,x,width)
    local box=E.box(E.toolbox,x,width,record[key])
    t.readers[#t.readers+1]=function()
        local value=box:GetText()
        if type(record[key])=="number" or key=="spellId" or key=="threshold" or key=="precision"
            or type(key)=="number" then value=tonumber(value) or value end
        record[key]=value
    end
    box:SetScript("OnEnterPressed",function() redraw(t) end)
    return box
end
local function search(t)
    local p=E.toolbox
    local function find()
        t.page,t.item=1,nil
        if t.key then t.menu="Источник" end
        redraw(t)
    end
    input(t,t,"query",5,222):SetScript("OnEnterPressed",find)
    button(p,231,90,"Поиск",find)
    p.y=p.y+28
end
local function dropdown(t,title,value,options,choose)
    local p=E.toolbox
    button(p,5,100,title)
    local items,b={},nil
    for _,v in ipairs(options) do items[#items+1]={v,tostring(v)} end
    local function show()
        E.dropdown(b,items,value,function(option)
            for _,read in ipairs(t.readers) do read() end
            choose(option)
            draw(t)
        end)
    end
    b=E.valueButton(p,109,212,tostring(value or "Выбрать"),show)
    p.y=p.y+28
    if t.menu==title then t.menu=nil t.show=show end
end
local function assets(t,p)
    dropdown(t,"Каталог",A.categories[t.group],A.categories,function(option)
        for i,k in ipairs(A.categories) do if k==option then t.group=i end end
        t.query,t.page,t.item="",1,nil
    end)
    search(t)
    local rows,note=A.Search(t.group,t.query)
    if note then line(p,note) end
    local pages=math.max(1,math.ceil(#rows/30))
    t.page=math.min(t.page,pages)
    button(p,5,70,"<",function() t.page=math.max(1,t.page-1) redraw(t) end)
    button(p,79,168,t.page.." / "..pages.." • "..#rows)
    button(p,251,70,">",function() t.page=math.min(pages,t.page+1) redraw(t) end)
    p.y=p.y+30
    local start=p.y
    for i=0,29 do
        local row=rows[(t.page-1)*30+i+1]
        if not row then break end
        p.y=start+math.floor(i/6)*52
        local f=button(p,7+i%6*53,48,"",function() t.item=row redraw(t) end)
        f:SetHeight(48)
        local warning=picture(f,{sourceType="asset",assetId=row.id})
        f.tip=row.title.." • "..(warning or row.id)
    end
    p.y=start+math.ceil(math.min(30,#rows-(t.page-1)*30)/6)*52
    if #rows==0 then line(p,"Нет результатов") end
    if t.item then
        local f=button(p,5,54,"")
        f:SetHeight(54)
        local patch={sourceType="asset",assetId=t.item.id}
        local warning=picture(f,patch)
        button(p,65,256,t.item.title)
        p.y=p.y+28
        button(p,65,256,warning or t.item.id)
        p.y=p.y+31
        line(p,"Применить текстуру",function()
            if t.choose then E.closeTool() return t.choose(patch.assetId) end
            E.change(w.Project.SetComponentProperties,false,t.c.id,patch)
        end,true)
    end
end

local function binding(t,p)
    local c,key,b=t.c,t.key,t.binding
    local field=w.Components.GetType(c.type).fields[key]
    line(p,c.type.." • "..key.." • "..field.type.." / Черновик")
    line(p,"Резерв • "..B.Describe(c.properties[key]))
    local state=button(p,5,316,"")
    p.y=p.y+28
    t.refresh=function()
        local title=current(c,key)
        if state.tip~=title then state.tip=title state.text:SetText(title) end
    end
    t.refresh()
    if type(c.bindings)=="table" and c.bindings[key]~=nil then
        line(p,"Снять связь",function() E.change(w.Project.SetBinding,false,c.id,key,nil) end)
    end
    local categories,seen,keys={"Все"},{},{}
    for _,d in ipairs(G.List()) do
        if not seen[d.category] then
            categories[#categories+1]=d.categoryLabel
            seen[d.category]=true
        end
        if (t.category=="Все" or d.categoryLabel==t.category) and
            d.description:lower():find(t.query:lower(),1,true) and #B.Options(d.type,field.type)>0 then
            keys[#keys+1]=d.key
        end
    end
    E.section(p,"Источник и параметры")
    dropdown(t,"Категория",t.category,categories,function(v) t.category=v t.menu="Источник" end)
    search(t)
    dropdown(t,"Источник",b.source,keys,function(v)
        local d=G.GetDefinition(v)
        b.source,b.params=v,{}
        for name,s in pairs(d.params) do b.params[name]=s.choices and s.choices[1] or "" end
        b.converter=B.Default(B.Options(d.type,field.type)[1])
    end)
    if #keys==0 then line(p,"Нет совместимых источников") end
    local d=G.GetDefinition(b.source)
    if not d then return end
    line(p,d.label.." • "..d.type)
    local names={}
    for name in pairs(d.params) do names[#names+1]=name end
    table.sort(names)
    for _,name in ipairs(names) do
        local s=d.params[name]
        if s.choices then
            dropdown(t,name,b.params[name],s.choices,function(v) b.params[name]=v end)
        else
            button(p,5,121,name)
            input(t,b.params,name,129,192)
            p.y=p.y+28
        end
    end
    E.section(p,"Преобразование • черновик")
    local conv=b.converter
    dropdown(t,"Формат",conv.type,B.Options(d.type,field.type),function(v)
        if v~=conv.type then b.converter=B.Default(v) end
    end)
    for _,name in ipairs({"precision","prefix","suffix","threshold","yes","no"}) do
        local v=conv[name]
        if type(v)=="table" then
            E.colorFields(p,name,function(i,x,width)
                local box=input(t,v,i,x,width)
                box:SetScript("OnTextChanged",function(field) field.previewColor() end)
                return box
            end)
        elseif v~=nil then
            button(p,5,121,name)
            input(t,conv,name,129,192)
            p.y=p.y+28
        end
    end
    line(p,"Применить связь",function()
        for _,read in ipairs(t.readers) do read() end
        local ok,err=B.Validate(c.type,key,b,true)
        if not ok then return E.note(err) end
        E.change(w.Project.SetBinding,false,c.id,key,b)
    end,true)
end
draw=function(t)
    E.blur()
    local p=E.toolbox
    local offset=p.scroll:GetVerticalScroll()
    E.resetPanel(p)
    t.readers={}
    line(p,"Отмена",E.closeTool)
    if t.key then binding(t,p) else assets(t,p) end
    if p.y>510 then line(p,"Отмена",E.closeTool) end
    p:SetHeight(p.y+6)
    p.scroll:UpdateScrollChildRect()
    p.scroll:SetVerticalScroll(math.min(offset,p.scroll:GetVerticalScrollRange()))
    E.escape:Show()
    if t.show then local show=t.show t.show=nil show() end
end
function E.openTool(c,key,choose)
    local t={c=c,choose=choose,key=key,query="",category="Все",group=1,page=1}
    if key then
        local b=type(c.bindings)=="table" and c.bindings[key]
        if B.Validate(c.type,key,b) then t.binding=w.Model.copy(b)
        else t.binding={} end
    end
    E.tool=t
    E.arrange()
    E.raise("tool")
    draw(t)
end
