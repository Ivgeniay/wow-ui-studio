local w=WoWUIStudio
local E,G,P=w.Editor,w.Graph,w.Project
local S=w.State
local line,button=E.line,E.button
local side,canvas,clip,redraw,paint
local nodes,segments={},{}
local function keys(t)
    local list={}
    for k in pairs(t) do table.insert(list,k) end
    table.sort(list)
    return list
end
local function message(s)
    local v=E.graph
    v.notice=tostring(s)
    if v.status then
        v.status.tip=v.notice
        v.status.text:SetText(E.summary(v.notice,v.error))
    end
end
local function open(id,behavior)
    local g=E.data.graphs[id]
    if not g then return E.note("Нет графа") end
    E.blur()
    E.graph={selected={},mode=1,id=id,behavior=behavior,g=g,view=g.view or {x=0,y=0,zoom=1}}
    E.arrange()
    E.raise("graph")
    redraw()
end
E.openGraph=open
function E.closeGraph()
    if not E.graph then return end
    E.blur()
    if E.graph.marquee then E.graph.marquee:Hide() end
    E.graph=nil
    if E.graphContext then E.id,E.graphContext=E.graphContext.id,nil end
    for _,card in ipairs(nodes) do
        card.record=nil
        for _,b in ipairs(card.pools.Button) do b.node,b.port=nil,nil end
    end
    E.resetPanel(side)
    E.windows.graph:Hide()
end
local function mutate(fn,...)
    local v=E.graph
    if not v or InCombatLockdown() or E.rev~=P.Revision() then return end
    local result,err=fn(v.id,...)
    if not result then message(err) return end
    E.rev,E.data=P.Revision(),P.Get()
    E.idx=w.Model.index(E.data)
    v.g=E.data.graphs[v.id]
    v.menu,v.confirm,v.link,v.notice=nil,nil,nil,nil
    if fn==G.Add then v.selection,v.selected=result,{[result]=true} end
    for key in pairs(v.selected) do if not v.g or not G.Find(v.g,key) then v.selected[key]=nil end end
    if fn==G.Batch and v.g and not G.Find(v.g,v.selection) then v.selection=nil end
    if fn==G.Remove and not G.Find(v.g,v.selection) then v.selection=nil end
    if not v.g then E.refresh() return end
    redraw()
    return result
end
function E.behavior(p,c)
    local id=c.properties.graphId
    local g=E.data.graphs[id]
    line(p,"Behavior "..c.id.." • "..(g and g.name or "Без графа"))
    local function assign(key)
        E.change(P.SetComponentProperties,false,c.id,{graphId=key})
    end
    if g then E.usage(p,"graphs",id) line(p,"Открыть граф",function() open(id,c.id) end,true) end
    if id~="" then line(p,"Снять граф",function() assign("") end) end
    local name=E.box(p,5,316,"Graph")
    p.y=p.y+28
    local function create()
        if E.rev~=P.Revision() then return E.cancel() end
        local key,err=G.Create(name:GetText())
        if not key then return E.note(err) end
        E.rev=P.Revision()
        assign(key)
        if E.data.graphs[key] then open(key,c.id) end
    end
    name:SetScript("OnEnterPressed",create)
    line(p,"Создать и назначить",create,true)
    local items={}
    for _,key in ipairs(keys(E.data.graphs)) do
        items[#items+1]={key,E.data.graphs[key].name.." • "..key}
    end
    if #items>0 then E.selectField(p,"Назначить",items,id,assign) end
end
local function cursor()
    local x,y=GetCursorPosition()
    local s=clip:GetEffectiveScale()
    return x/s-clip:GetLeft(),clip:GetTop()-y/s
end
local function world(v,x,y)
    return (x-v.x)/v.zoom,(y-v.y)/v.zoom
end
local function catalog(x,y,link)
    local v=E.graph
    v.x,v.y=world(v.view,x,y)
    v.category,v.family=nil,nil
    E.escape:Show()
    v.menu,v.link,v.query,v.page="catalog",link,"",1
    redraw()
end
local function chooseNode(v)
    local box=E.box(side,5,215,v.query)
    local function search()
        v.query,v.page=box:GetText(),1
        redraw()
    end
    box:SetScript("OnEnterPressed",search)
    button(side,224,97,"Поиск",search)
    side.y=side.y+28
    local list,paths={},{}
    local function path(group,sub)
        v.category,v.family,v.page=group,sub,1
        redraw()
    end
    if v.category then line(side,"< Каталог / "..v.category.." / "..(v.family or ""),function() path() end) end
    for key,d in pairs(G.defs) do
        E.options(v.g,d,function(config,label,signature)
            local title=d.category.." / "..key..(label~="" and " • "..label or "")
            local family=key:match("^([^.]+)%.") or "Основные"
            local sig=E.portSummary(signature)
            if not E.lower(title.." "..sig.." "..(d.search or d.hint)):find(E.lower(v.query),1,true) then return end
            local function offer(link,caption)
                if v.query=="" then
                    if not v.category then paths[d.category]=true return end
                    if v.category~=d.category then return end
                    if not v.family then paths[family]=true return end
                    if v.family~=family then return end
                end
                list[#list+1]={title=caption,sig=d.section.." / "..family.." • "..d.localized.." • "..sig,key=key,config=config,link=link}
            end
            local a=v.link
            if not a then offer(nil,title)
            else
                for port,t in pairs(a.output and signature.inputs or signature.outputs) do
                    if t==a.kind then
                        offer(a.output and {from=a.id,out=a.key,input=port} or {to=a.id,input=a.key,out=port},title.." → "..port)
                    end
                end
            end
        end)
    end
    if next(paths) then
        for _,name in ipairs(keys(paths)) do
            line(side,name.."  >",function() if v.category then path(v.category,name) else path(name) end end)
        end
        return
    end
    if #list==0 then line(side,"Нет вариантов • проверьте Types / Variables") end
    table.sort(list,function(a,b) return a.title<b.title end)
    local pages=math.max(1,math.ceil(#list/16))
    button(side,5,55,"<",function() v.page=math.max(1,v.page-1) redraw() end)
    button(side,64,198,v.page.." / "..pages.." • "..#list)
    button(side,266,55,">",function() v.page=math.min(pages,v.page+1) redraw() end)
    side.y=side.y+28
    for i=v.page*16-15,math.min(v.page*16,#list) do
        local item=list[i]
        line(side,item.title,function() mutate(G.Add,item.key,item.config,v.x,v.y,item.link) end)
        line(side,item.sig)
    end
end
local function confirm(v,title,fn)
    line(side,v.confirm==title and "Подтвердить • "..title or title,function()
        if v.confirm==title then fn() else v.confirm=title redraw() end
    end)
end
local function inspect(v,n,d)
    line(side,n.type.." • "..n.id.." v"..tostring(n.version))
    if d and d.version==n.version then
        line(side,d.manual and d.manual.description or d.hint)
        E.section(side,"Параметры")
        if d.category=="List" then line(side,"Индексы с 1 • ForEach до 64") end
        if d.fields.var or d.fields.kind then
            local label=n.config.kind and S.Label(E.data,n.config.kind) or ""
            if d.variable then label=d.scope.." • "..d.variable.name.." • "..S.Label(E.data,d.variable.type) end
            if n.config.field then
                local _,element=S.Parts(n.config.kind)
                label=label.." • "..S.Record(E.data,element).fields[n.config.field].name
            end
            line(side,label.."  >",function() v.menu="signature" redraw() end,true)
            if v.menu=="signature" then
                E.options(v.g,d,function(config,title)
                    line(side,title,function() mutate(G.Configure,n.id,config) end)
                end)
            end
        end
        for _,k in ipairs(keys(d.fields)) do
            local f,value=d.fields[k],n.config[k]
            local function change(x)
                if type(x)~="table" and x==value then return true end
                return mutate(G.Configure,n.id,{[k]=x})
            end
            if k=="kind" or k=="var" or k=="field" then
                -- Stable references are edited as one signature above.
            elseif f.component then
                local function option(title,id) line(side,title,function() change(id) end,value==id) end
                line(side,"Цель • "..f.component.." • "..value,function()
                    if v.menu=="target" then v.menu=nil else v.menu="target" end
                    redraw()
                end,true)
                if v.menu=="target" then
                    option("self","self")
                    for _,obj in ipairs(E.scene and E.scene.objects or {}) do
                        for _,c in ipairs(obj.components) do
                            if c.type==f.component then option(obj.name.." • "..obj.id.." / "..c.id,c.id) end
                        end
                    end
                    local box=E.box(side,5,200,"")
                    local function pick()
                        local obj=E.idx.objects[box:GetText()]
                        if obj and E.scene and E.idx.owner[obj.id].id==E.scene.id then
                            for _,c in ipairs(obj.components) do if c.type==f.component then return change(c.id) end end
                        end
                        message("Нужен объект с "..f.component.." из этой сцены")
                    end
                    box:SetScript("OnEnterPressed",pick)
                    button(side,209,112,"Object ID",pick)
                    side.y=side.y+28
                end
            elseif f.type=="Boolean" then
                line(side,k.." • "..tostring(value),function() change(not value) end,value)
            elseif f.choices then
                local items={}
                for _,a in ipairs(f.choices) do table.insert(items,{a,tostring(a)}) end
                E.selectField(side,k,items,value,change)
            elseif f.type=="AssetID" then
                line(side,"Asset • "..value,function() E.openTool(nil,nil,change) end,true)
            else
                line(side,k.." • "..f.type)
                local boxes={}
                local function apply()
                    if f.type=="Color" then
                        local rgba={}
                        for i,b in ipairs(boxes) do rgba[i]=tonumber(b:GetText()) end
                        change(rgba)
                    else
                        local text=boxes[1]:GetText()
                        if not change((f.type=="Number" or f.type=="SpellID") and (tonumber(text) or text) or text) then
                            boxes[1].border:SetTexture(.95,.3,.2,1)
                        end
                    end
                end
                if f.type=="Color" then
                    E.colorFields(side,"Цвет",function(i,x,width)
                        local box=E.box(side,x,width,value[i])
                        boxes[i]=box
                        box:SetScript("OnEnterPressed",apply)
                        box:SetScript("OnTextChanged",function(field,user)
                            field.previewColor()
                            if user then message("Черновик цвета • ОК / Esc") end
                        end)
                        return box
                    end)
                else
                    boxes[1]=E.box(side,5,237,value)
                    E.simple(boxes[1],apply)
                    boxes[1]:SetScript("OnTextChanged",function(field,user)
                        if user then message("Черновик • было "..tostring(value).." • Enter / Esc") end
                    end)
                end
                button(side,246,75,"ОК",apply,true)
                side.y=side.y+28
            end
        end
    end
    confirm(v,"Удалить узел",function() mutate(G.Remove,n.id) end)
    E.connections(side,v,n,d,redraw,mutate)
end
redraw=function()
    local v=E.graph
    local offset=side.scroll:GetVerticalScroll()
    local same=v.lastSelection==v.selection and v.lastMenu==v.menu
    v.lastSelection,v.lastMenu=v.selection,v.menu
    E.blur()
    E.resetPanel(side)
    v.notice=nil
    button(side,5,110,"+ Узел",function() catalog(30,30) end,true)
    button(side,119,96,"Граф",function() v.selection,v.menu,v.confirm=nil,nil,nil redraw() end)
    button(side,219,102,"Закрыть",function() E.refresh() end)
    side.y=side.y+28
    local ok,err=pcall(w.GraphRuntime.Check,E.idx,E.idx.objects[E.id],v.g)
    v.error=not ok and tostring(err) or nil
    local function details() E.details(v.g.name.." / "..tostring(v.selection or v.id).."\n"..v.status.tip) end
    v.status=button(side,5,208,"",details)
    button(side,217,104,"Подробнее",details)
    side.y=side.y+28
    message(v.notice or v.error or "Ready • "..v.g.name)
    if v.error then E.tint(v.status,.5,.15,.13) end
    local n=G.Find(v.g,v.selection)
    if v.error then
        for _,item in ipairs(v.g.nodes) do
            if v.error:find(item.id.." ",1,true) then
                line(side,"К ошибке • "..item.type,function() E.jump(v,item.id,redraw) end)
                break
            end
        end
    end
    if E.graphTools(side,v,redraw,mutate,confirm) then
    elseif v.menu=="catalog" then chooseNode(v)
    elseif v.menu=="declarations" then
        E.declarations(side,v.form,v.g,function()
            v.g=E.data.graphs[v.id]
            redraw()
        end,message)
    elseif n then inspect(v,n,E.signature(v.g,n))
    else
        local box=E.box(side,5,212,v.g.name)
        local function rename() mutate(G.Rename,box:GetText()) end
        box:SetScript("OnEnterPressed",rename)
        button(side,221,100,"Имя • ОК",rename)
        side.y=side.y+28
        line(side,"Types / Variables",function()
            v.menu,v.form="declarations",{}
            redraw()
        end,true)
        line(side,v.id.." • "..#v.g.nodes.." узлов • "..#v.g.edges.." связей")
        line(side,"ПКМ • узлы    ЛКМ • сдвиг    Колесо • масштаб")
        line(side,"В начало • 100%",function()
            v.view={x=0,y=0,zoom=1}
            mutate(G.View,0,0,1)
        end)
        confirm(v,"Удалить граф",function() mutate(G.Delete) end)
        for _,item in ipairs(v.g.nodes) do
            line(side,item.id.." • "..item.type,function()
                E.jump(v,item.id,redraw)
            end)
        end
    end
    side:SetHeight(side.y+6)
    side.scroll:UpdateScrollChildRect()
    side.scroll:SetVerticalScroll(same and math.min(offset,side.scroll:GetVerticalScrollRange()) or 0)
    paint()
end

local function down(f,key)
    local v=E.graph
    if not v or E.peek or InCombatLockdown() then return end
    E.raise("graph")
    local x,y=cursor()
    if key=="RightButton" and f==canvas then return catalog(x,y) end
    if key=="RightButton" and f.node then
        local n=f.node
        return E.dropdown(f,{{1,"Справка • "..n.type},{2,"Добавить / убрать"},{3,"Группы"}},nil,function(i)
            if i==1 then return w.Help.Open(n.type,n,v.g) end
            if i==2 then v.selected[n.id]=not v.selected[n.id] or nil v.selection=next(v.selected)
            else v.menu="groups" end
            redraw()
        end)
    end
    if key~="LeftButton" then return end
    local d={x=x,y=y,left=v.view.x,top=v.view.y}
    if f.node then
        d.node=f.node
        d.left,d.top=f.node.position.x,f.node.position.y
        local id=f.node.id
        v.selection,v.menu,v.confirm=id,nil,nil
        if f.port then d.link=f.port
        elseif v.mode==3 or not E.focus and IsControlKeyDown and IsControlKeyDown() then
            v.selected[id]=not v.selected[id] or nil
            v.selection=next(v.selected)
            return redraw()
        else
            if not v.selected[id] then v.selected={[id]=true} end
            d.origin={}
            for k in pairs(v.selected) do d.origin[k]=G.Find(v.g,k).position end
        end
    elseif v.mode~=1 then d.rect=true end
    v.drag=d
    E.escape:Show()
end
local function move(v)
    local d=v.drag
    local x,y=cursor()
    local z=v.view.zoom
    if d.link then
        d.dest={x=x,y=y}
        d.hit=nil
        for _,port in ipairs(v.allPins) do
            local dist=port.output and port.x-x or x-port.x
            if port.output~=d.link.output and dist>=0 and dist<=99*z and math.abs(port.y-y)<=11*z then d.hit=port end
        end
    elseif d.rect then
        d.right,d.bottom=x,y
        local l,t=math.min(d.x,x),math.min(d.y,y)
        canvas.marquee=canvas.marquee or canvas:CreateTexture(nil,"OVERLAY")
        v.marquee=canvas.marquee
        local m=v.marquee
        m:ClearAllPoints()
        m:SetPoint("TOPLEFT",canvas,"TOPLEFT",l,-t)
        m:SetWidth(math.max(1,math.abs(x-d.x)))
        m:SetHeight(math.max(1,math.abs(y-d.y)))
        m:SetTexture(.28,.62,1,.28)
        m:Show()
    elseif d.node then
        d.dx,d.dy=(x-d.x)/z,(y-d.y)/z
        for id,origin in pairs(d.origin) do
            G.Find(v.g,id).position={x=origin.x+d.dx,y=origin.y+d.dy}
        end
    else
        v.view.x,v.view.y=d.left+x-d.x,d.top+y-d.y
    end
    paint()
end
local function up(_,key)
    local v=E.graph
    if key~="LeftButton" or not v or not v.drag or InCombatLockdown() then return end
    local d=v.drag
    move(v)
    v.drag=nil
    if d.link then
        local a,b=d.link,d.hit
        local x,y=d.dest.x,d.dest.y
        redraw()
        if b then
            if not a.output then a,b=b,a end
            return mutate(G.Link,a.id,a.key,b.id,b.key,true)
        end
        if x>0 and x<v.width and y>0 and y<v.height and math.abs(x-d.x)+math.abs(y-d.y)>5 then
            catalog(x,y,a)
        end
    elseif d.rect then
        v.marquee:Hide()
        if v.mode==2 then v.selected={} end
        local x,y=world(v.view,d.x,d.y)
        local r,b=world(v.view,d.right,d.bottom)
        for _,item in ipairs(v.g.nodes) do
            local l,t,u,h=E.bounds(v,{[item.id]=true})
            if l<=math.max(x,r) and u>=math.min(x,r) and t<=math.max(y,b) and h>=math.min(y,b) then
                v.selected[item.id]=not v.selected[item.id] or nil
            end
        end
        v.selection,v.menu=next(v.selected),nil
        redraw()
    elseif d.node then
        if d.dx~=0 or d.dy~=0 then
            local ok,err=G.Batch(v.id,v.selected,d.dx,d.dy)
            if not ok then
                for id,origin in pairs(d.origin) do G.Find(v.g,id).position=origin end
                redraw() return message(err)
            end
        end
        redraw()
    else
        local ok,err=G.View(v.id,v.view.x,v.view.y,v.view.zoom)
        if not ok then v.view.x,v.view.y=d.left,d.top message(err) end
        paint()
    end
end
function E.cancelGraph()
    local v=E.graph
    if not v then return end
    if v.marquee then v.marquee:Hide() end
    if v.drag then
        v.g=w.Project.Get().graphs[v.id]
        E.data.graphs[v.id]=v.g
        v.view=v.g.view or {x=0,y=0,zoom=1}
    end
    v.menu,v.link,v.drag,v.confirm=nil,nil,nil,nil
    redraw()
end
local function zoom(_,delta)
    local v=E.graph
    if not v or v.drag or InCombatLockdown() then return end
    local x,y=cursor()
    local a,b=world(v.view,x,y)
    local z=math.max(.005,math.min(1.5,v.view.zoom+delta*math.min(.1,v.view.zoom*.5)))
    local ok,err=G.View(v.id,x-a*z,y-b*z,z)
    if not ok then return message(err) end
    v.view={x=x-a*z,y=y-b*z,zoom=z}
    paint()
end
local render
paint=function()
    if not render then render=E.graphRenderer(canvas,clip,nodes,segments,down,up) end
    local v=E.graph
    v.width,v.height=E.layout.graph.width-327,E.layout.graph.height-46
    v.toggle=function(id) mutate(G.Group,"toggle",id) end
    render(v)
end
function E.updateGraph()
    local v=E.graph
    if v.drag then
        local x,y=cursor()
        if x~=v.drag.lastX or y~=v.drag.lastY then
            v.drag.lastX,v.drag.lastY=x,y
            move(v)
        end
    elseif v.width~=E.layout.graph.width-327 or v.height~=E.layout.graph.height-46 then paint() end
end
function E.setupGraph(panel)
    side=panel
    local window=E.windows.graph
    side.scroll:ClearAllPoints()
    side.scroll:SetPoint("TOPRIGHT",window,"TOPRIGHT",0,-28)
    clip=CreateFrame("ScrollFrame",nil,window)
    clip:SetPoint("TOPLEFT",window,"TOPLEFT",0,-28)
    canvas=CreateFrame("Frame",nil,clip)
    canvas:SetWidth(1)
    canvas:SetHeight(1)
    clip:SetScrollChild(canvas)
    canvas:EnableMouse(true)
    canvas:EnableMouseWheel(true)
    canvas:SetScript("OnMouseWheel",zoom)
    canvas:SetScript("OnMouseDown",down)
    canvas:SetScript("OnMouseUp",up)
    E.tint(canvas,.021,.036,.058)
    E.graphUI={canvas=canvas,side=side,nodes=nodes,segments=segments}
end

-- A requested Play snapshot is frozen until explicitly refreshed. No event-driven UI work.
local monitor
function E.graphSnapshot(id)
    local report=w.GraphRuntime.Report(id)
    if E.open or InCombatLockdown() then return report end
    if not monitor then
        local f=CreateFrame("Frame",nil,UIParent)
        monitor=f
        f:SetFrameStrata("FULLSCREEN_DIALOG")
        f:SetPoint("CENTER",UIParent,"CENTER",0,0)
        f:SetWidth(630)
        f:SetHeight(444)
        f:SetScale(math.min(1,UIParent:GetWidth()/630,UIParent:GetHeight()/444))
        f:EnableMouse(true)
        f:EnableMouseWheel(true)
        E.tint(f,.025,.055,.085,.99)
        f.pools,f.y={},5
        button(f,5,180,"Обновить",function() E.graphSnapshot(f.id) end,true)
        button(f,190,126,"Все",function() E.graphSnapshot() end)
        button(f,320,120,"Закрыть",function() f:Hide() end)
        f.page=button(f,444,180,"")
        f.y=411
        f.watch=button(f,5,620,"",function()
            if f.id then
                if w.GraphRuntime.Observed(f.id) then w.GraphRuntime.Watch(nil)
                else w.GraphRuntime.Watch(f.id) end
                E.graphSnapshot(f.id)
            end
        end)
        f.rows={}
        for i=1,14 do
            f.y=i*26+6
            f.rows[i]=button(f,5,620,"")
        end
        for _,b in ipairs(f.pools.Button) do b:SetScript("OnMouseDown",nil) end
        f:SetScript("OnMouseWheel",function(_,delta) f.showRows(f.offset-delta*5) end)
        function f.showRows(offset)
            f.offset=math.max(0,math.min(#f.lines-14,offset))
            f.page.text:SetText((f.offset+1).." / "..#f.lines.." • колесо")
            for j,b in ipairs(f.rows) do
                local text=f.lines[f.offset+j] or ""
                local ref=not f.id and text:match("^(ui%-%d+) ")
                b.tip=text
                b.text:SetText(text)
                b.run=ref and function() E.graphSnapshot(ref) end
            end
        end
    end
    monitor.id,monitor.lines=id,{}
    if id and w.GraphRuntime.Inspect(id) then
        monitor.watch.text:SetText(w.GraphRuntime.Observed(id) and "Остановить наблюдение" or "Наблюдать порты • затем Обновить")
        monitor.watch:Show()
    else monitor.watch:Hide() end
    for s in report:gmatch("[^\n]+") do table.insert(monitor.lines,s) end
    monitor.showRows(0)
    monitor:Show()
    return "NodeGraph • снимок "..(id or "всех Behavior")
end
function E.hideSnapshot()
    if monitor then monitor:Hide() end
end

function E.showDependency(r)
    local user=next(r.users)
    open(r.owner,user)
    local v=E.graph
    if r.decl then
        v.menu,v.form="declarations",{parent=r.owner,id=r.decl}
        redraw()
        return message(r.label)
    end
    local n=G.Find(v.g,r.node)
    v.selection,v.selected=n.id,{[n.id]=true}
    v.view={x=20-n.position.x,y=20-n.position.y,zoom=1}
    redraw()
    message(r.label)
end
