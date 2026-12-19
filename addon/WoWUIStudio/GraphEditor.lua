local w=WoWUIStudio
local E,G,P=w.Editor,w.Graph,w.Project
local S=w.State
local line,button=E.line,E.button
local side,canvas,clip,redraw,paint
local nodes,segments={},{}
local colors={Invalid={1,.12,.08},Exec={1,.79,.34},Number={.35,.8,1},String={1,.48,.76},Boolean={.56,.95,.45},
    Color={.8,.58,1},SpellID={1,.54,.24},AssetID={.35,.95,.84},ObjectRef={.7,.76,.95}}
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
    E.graph={id=id,behavior=behavior,g=g,view=g.view or {x=0,y=0,zoom=1}}
    E.arrange()
    E.raise("graph")
    redraw()
end
E.openGraph=open
function E.closeGraph()
    if not E.graph then return end
    E.blur()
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
    if fn==G.Add then v.selection=result end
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
    local list={}
    for key,d in pairs(G.defs) do
        E.options(v.g,d,function(config,label,signature)
            local title=d.category.." / "..key..(label~="" and " • "..label or "")
            if not title:lower():find(v.query:lower(),1,true) then return end
            if not v.link then table.insert(list,{title=title,key=key,config=config})
            else
                for input,t in pairs(signature.inputs) do
                    if t==v.link.kind then
                        table.insert(list,{title=title.." → "..input,key=key,config=config,
                            link={from=v.link.id,out=v.link.key,input=input}})
                    end
                end
            end
        end)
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
        line(side,d.hint)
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
            local function change(x) mutate(G.Configure,n.id,{[k]=x}) end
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
                line(side,k.." • "..value.."  >",function()
                    for i,a in ipairs(f.choices) do if a==value then return change(f.choices[i%#f.choices+1]) end end
                end,true)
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
                        change(f.type=="String" and text or tonumber(text) or text)
                    end
                end
                local count=f.type=="Color" and 4 or 1
                for i=1,count do
                    boxes[i]=E.box(side,5+60*(i-1),count==4 and 57 or 237,count==4 and value[i] or value)
                    boxes[i]:SetScript("OnEnterPressed",apply)
                end
                button(side,246,75,"ОК",apply,true)
                side.y=side.y+28
            end
        end
    end
    confirm(v,"Удалить узел",function() mutate(G.Remove,n.id) end)
    for _,e in ipairs(v.g.edges) do
        if e.from==n.id or e.to==n.id then
            line(side,"× "..e.from.."."..e.out.." → "..e.to.."."..e.input,function() mutate(G.Remove,e.id) end)
        end
    end
end
redraw=function()
    local v=E.graph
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
    if v.menu=="catalog" then chooseNode(v)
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
                v.selection=item.id
                v.view={x=20-item.position.x,y=20-item.position.y,zoom=1}
                mutate(G.View,v.view.x,v.view.y,1)
            end)
        end
    end
    side:SetHeight(side.y+6)
    side.scroll:UpdateScrollChildRect()
    side.scroll:SetVerticalScroll(0)
    paint()
end

-- The ScrollFrame clips node widgets. Orthogonal wires use reusable solid textures.
local used=0
local function segment(v,x,y,x2,y2,t)
    local left,top=math.max(0,math.min(x,x2)),math.max(0,math.min(y,y2))
    local right,bottom=math.min(v.width,math.max(x,x2)),math.min(v.height,math.max(y,y2))
    if right<left or bottom<top then return end
    used=used+1
    local f=segments[used] or canvas:CreateTexture(nil,"ARTWORK")
    segments[used]=f
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT",canvas,"TOPLEFT",left,-top)
    local size=t=="Exec" and 3 or 2
    f:SetWidth(math.max(size,right-left))
    f:SetHeight(math.max(size,bottom-top))
    local rgb=colors[t] or {.8,.8,.8}
    f:SetTexture(rgb[1],rgb[2],rgb[3],1)
    f:Show()
end
local function wire(v,a,b)
    local x,y,r,s,t=a.x,a.y,b.x,b.y,a.kind
    if r>x+24 then
        local mid=(x+r)/2
        segment(v,x,y,mid,y,t)
        segment(v,mid,y,mid,s,t)
        segment(v,mid,s,r,s,t)
    else
        local mid=(y+s)/2
        if math.abs(y-s)<60 then mid=math.max(y,s)+80 end
        segment(v,x,y,x+12,y,t)
        segment(v,x+12,y,x+12,mid,t)
        segment(v,x+12,mid,r-12,mid,t)
        segment(v,r-12,mid,r-12,s,t)
        segment(v,r-12,s,r,s,t)
    end
end
local function down(f,key)
    local v=E.graph
    if not v or E.peek or InCombatLockdown() then return end
    E.raise("graph")
    local x,y=cursor()
    if key=="RightButton" and f==canvas then return catalog(x,y) end
    if key~="LeftButton" then return end
    local d={x=x,y=y,left=v.view.x,top=v.view.y}
    if f.node then
        d.node=f.node
        d.left,d.top=f.node.position.x,f.node.position.y
        v.selection,v.menu,v.confirm=f.node.id,nil,nil
        if f.port and f.port.output then d.link=f.port end
    end
    v.drag=d
end
local function move(v)
    local d=v.drag
    local x,y=cursor()
    local z=v.view.zoom
    if d.link then
        d.dest={x=x,y=y}
        d.hit=nil
        for _,port in ipairs(v.inputs) do
            if x>=port.x and x<=port.x+99*z and math.abs(port.y-y)<=11*z then d.hit=port end
        end
    elseif d.node then
        d.node.position={x=d.left+(x-d.x)/z,y=d.top+(y-d.y)/z}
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
        if b then return mutate(G.Link,a.id,a.key,b.id,b.key,true) end
        if x>0 and x<v.width and y>0 and y<v.height and math.abs(x-d.x)+math.abs(y-d.y)>5 then
            catalog(x,y,a)
        end
    elseif d.node then
        local p=d.node.position
        if p.x~=d.left or p.y~=d.top then
            local ok,err=G.Move(v.id,d.node.id,p.x,p.y)
            if not ok then p.x,p.y=d.left,d.top v.notice=err end
        end
        redraw()
    else
        local ok,err=G.View(v.id,v.view.x,v.view.y,v.view.zoom)
        if not ok then v.view.x,v.view.y=d.left,d.top message(err) end
        paint()
    end
end
local function zoom(_,delta)
    local v=E.graph
    if not v or v.drag or InCombatLockdown() then return end
    local x,y=cursor()
    local a,b=world(v.view,x,y)
    local z=math.max(.5,math.min(1.5,v.view.zoom+delta*.1))
    local ok,err=G.View(v.id,x-a*z,y-b*z,z)
    if not ok then return message(err) end
    v.view={x=x-a*z,y=y-b*z,zoom=z}
    paint()
end
local function widget(f,n,port)
    f.node,f.port=n,port
    f:SetScript("OnClick",nil)
    f:SetScript("OnMouseDown",down)
    f:SetScript("OnMouseUp",up)
end
local function card(v,n,x,y,z,index,inputs,outputs)
    local f=nodes[index]
    if not f then
        f=CreateFrame("Frame",nil,canvas)
        f.pools={}
        f:SetWidth(200)
        nodes[index]=f
    end
    -- Keep the pressed widget alive until mouse-up, even when crossing the viewport.
    f:ClearAllPoints()
    f:SetScale(z)
    f:SetPoint("TOPLEFT",canvas,"TOPLEFT",x/z,-y/z)
    if v.drag and f.record==n and f:IsShown() then return end
    E.resetPanel(f)
    f.record=n
    f:SetHeight(31+math.max(#inputs,#outputs)*24)
    E.tint(f,.07,.11,.17)
    f:Show()
    f.y=0
    local d=E.signature(v.g,n)
    local title=n.type
    if d and d.variable then title=title.." • "..d.variable.name
    elseif d and d.fields.field and d.resolve and d.version==n.version then
        local _,t=S.Parts(n.config.kind)
        title=title.." • "..S.Record(E.data,t).fields[n.config.field].name
    end
    local h=button(f,0,200,title,nil,n.id==v.selection)
    h.tip=n.id.." • "..title.." • "..(G.defs[n.type] and G.defs[n.type].hint or "unsupported")
    if v.error and v.error:find(n.id.." ",1,true) then E.tint(h,.58,.13,.12) end
    widget(h,n)
    for _,port in ipairs(v.ports[n.id]) do
        f.y=port.row*24+3
        local out=port.output
        local b=button(f,out and 101 or 0,99,(port.kind=="Exec" and "> " or "• ")..port.key)
        b:SetHeight(22)
        b.tip=port.key.." • "..S.Label(E.data,port.kind)
        local rgb=colors[port.kind] or {.8,.8,.8}
        E.tint(b,rgb[1]*.32,rgb[2]*.32,rgb[3]*.32)
        b.text:SetTextColor(unpack(rgb))
        widget(b,n,port)
    end
end
paint=function()
    local v=E.graph
    local view=v.view
    local z=view.zoom
    v.width,v.height=E.layout.graph.width-327,E.layout.graph.height-46
    clip:SetWidth(v.width)
    clip:SetHeight(v.height)
    canvas:SetWidth(v.width)
    canvas:SetHeight(v.height)
    clip:UpdateScrollChildRect()
    used=0
    local shown=0
    v.inputs,v.ports={},{}
    local pins={}
    for _,n in ipairs(v.g.nodes) do
        local d=E.signature(v.g,n) or {inputs={},outputs={}}
        local x,y=n.position.x*z+view.x,n.position.y*z+view.y
        local inputs,outputs=keys(d.inputs),keys(d.outputs)
        local list={}
        v.ports[n.id]=list
        for _,arr in ipairs({inputs,outputs}) do
            local out=arr==outputs
            for j,key in ipairs(arr) do
                local port={id=n.id,key=key,row=j,output=out,x=x+(out and 200*z or 0),y=y+(j*24+14)*z,
                    kind=(out and d.outputs or d.inputs)[key]}
                list[#list+1]=port
                pins[n.id..(out and ">" or "<")..key]=port
                if not out then table.insert(v.inputs,port) end
            end
        end
        if v.drag and v.drag.node==n or
            x<v.width and y<v.height and x+200*z>0 and y+(31+math.max(#inputs,#outputs)*24)*z>0 then
            shown=shown+1
            card(v,n,x,y,z,shown,inputs,outputs)
        end
    end
    for i=shown+1,#nodes do nodes[i]:Hide() end
    for _,e in ipairs(v.g.edges) do
        local a,b=pins[e.from..">"..e.out],pins[e.to.."<"..e.input]
        if a and b then wire(v,a,b) end
    end
    if v.drag and v.drag.dest then
        local d=v.drag
        local a=d.link
        if d.hit and d.hit.kind~=a.kind then a={x=a.x,y=a.y,kind="Invalid"} end
        wire(v,a,d.dest)
    end
    for i=used+1,#segments do segments[i]:Hide() end
    v.lines=used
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
        f.rows={}
        for i=1,14 do
            f.y=i*29+6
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
    v.selection=n.id
    v.view={x=20-n.position.x,y=20-n.position.y,zoom=1}
    redraw()
    message(r.label)
end
