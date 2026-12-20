-- Document builder only. All event handling lives in the resulting graph documents.
local w=WoWUIStudio
local P,S,G=w.Project,w.State,w.Graph
function w.StatisticsDemo(action)
    local E=w.Editor
    assert(E.open and not E.template and not InCombatLockdown(),"Нужен Edit сцены")
    for _,s in ipairs(P.Get().scenes) do
        if s.statsLab then
            if action=="create" then E.select(s.id) return "Сцена уже существует • "..s.id end
            assert(action=="remove","statsdemo create | remove")
            E.requestDelete(s.id)
            return "Проверьте план удаления"
        end
    end
    assert(action=="create","statsdemo create | remove")
    for _,record in pairs(P.Get().records) do
        assert(record.name~="PlayerStatistics","Имя PlayerStatistics занято. Переименуйте существующий тип.")
    end
    local scene=assert(P.CreateScene("Combat Statistics"))
    local manifest={graphs={},templates={}}
    local function add(o,n,t) return assert(S.Edit("add",o,nil,n,t)) end
    local row=add(nil,"PlayerStatistics")
    manifest.record=row
    local guid,name=add(row,"Guid","String"),add(row,"Name","String")
    local labels={"Урон","Лечение","Предложения воскрешения"}
    local metrics={}
    for i,k in ipairs({"Damage","Healing","ResurrectionOffers"}) do metrics[i]=add(row,k,"Number") end
    local map,list="Map<String,"..row..">","List<"..row..">"
    local totals=add(scene,"Statistics",map)
    local tab=add(scene,"Tab","Number")
    local lost=add(scene,"Incomplete","Boolean")
    local unavailable=add(scene,"MissingHeal","Boolean")
    local function object(title,x,y,width,height,parent)
        return assert(P.CreateObject(scene,title,parent,{sizeDeltaX=width,sizeDeltaY=height,
            anchoredPositionX=x,anchoredPositionY=y}))
    end
    local function component(o,key,p) return assert(P.AddComponent(o,key,p)) end
    local function transform(o) return w.Model.index(P.Get()).objects[o].components[1].id end
    local root=object("Session",0,0,410,336)
    component(root,"Shape",{radius=20,stroke=3,strokeColor={.25,.65,.76,1},fillColor={.025,.055,.1,.96}})
    local function text(parent,title,x,y,width,align)
        return component(object(title,x,y,width,24,parent),"Text",{text=title,horizontal=align or "CENTER"})
    end
    text(root,"Статистика сессии",0,146,370)
    local accents={}
    local function button(title,x,y,width)
        local o=object(title,x,y,width,26,root)
        accents[#accents+1]=component(o,"Shape",{radius=6,fillColor={.08,.24,.34,1}})
        component(o,"Text",{text=title})
        return component(o,"Button")
    end

    local graph,nodes,edges,col,base,cache
    local function begin(title)
        graph=assert(G.Create(title))
        manifest.graphs[graph]=true
        nodes,edges,col,base,cache={},{},0,0,{}
    end
    local function section() base,col=base+1,0 end
    local function node(key,c)
        nodes[#nodes+1]={type=key,config=c,x=10+(col%8)*270,y=10+base*1600+math.floor(col/8)*230+(col>=8 and 580 or 0)}
        col=col+1
        return #nodes
    end
    local function link(a,out,b,input)
        edges[#edges+1]={a,out,b,input or "enter"}
        return b
    end
    local function from(a,b,input) return link(a,"value",b,input or "value") end
    local function constant(t,v)
        local key=t..tostring(v)
        cache[key]=cache[key] or node(t,{value=v})
        return cache[key]
    end
    local function get(id)
        cache[id]=cache[id] or node("Variable.Get",{var=id})
        return cache[id]
    end
    local function binary(key,a,b)
        local n=node(key)
        from(a,n,"a") from(b,n,"b")
        return n
    end
    local function choose(t,test,a,b)
        local n=t==list and node("Flow.Select",{kind=t}) or node("Select."..t)
        from(test,n,"condition") from(a,n,"yes") from(b,n,"no")
        return n
    end
    local function set(id,value) return from(value,node("Variable.Set",{var=id})) end
    local function visible(o,value) return from(value,node("UI.Visible",{target=transform(o)})) end
    local function refresh(id,dest)
        link(node("Start"),"exec",dest)
        link(node("Variable.Changed",{var=id}),"exec",dest)
    end
    local function finish(title)
        assert(G.Populate(graph,nodes,edges))
        component(object(title,0,0,8,8,root),"Behavior",{graphId=graph})
    end
    local function field(record,k)
        return from(record,node("Record.GetField",{kind=row,field=k}),"record")
    end
    local function sorted(k)
        cache.values=cache.values or from(get(totals),node("Map.Values",{kind=map}),"source")
        local positive=from(cache.values,node("List.FilterByField",{kind=list,field=k,op=">"}),"source")
        from(constant("Number",0),positive,"compare")
        return from(positive,node("List.SortByField",{kind=list,field=k,descending=true}),"source")
    end
    local tabs={}
    for i,title in ipairs(labels) do
        tabs[i]=button(i==3 and "Воскрешения" or title,(i-2)*130,116,124)
    end
    local report=button("Отчёт",-98,-141,184)
    local clear=button("Очистить",98,-141,184)
    for i,k in ipairs(metrics) do
        local title=labels[i]
        local bar=object("Bar",0,0,380,26)
        component(bar,"ProgressBar",{fillColor={.08,.43,.58,.9}})
        text(bar,"Rank",-166,0,40,"RIGHT")
        text(bar,"Name",-46,0,182,"LEFT")
        text(bar,"Value",117,0,130,"RIGHT")
        local tid=assert(P.Template("create",bar,title,row))
        manifest.templates[tid]=true
        local t=P.Get().templates[tid]
        for _,o in ipairs(t.objects) do
            local c=o.components[2]
            if o.name=="Bar" then c.row={max={source="FirstItem."..k},value={source="Item."..k}}
            else c.row={text={source=o.name=="Rank" and "Index" or "Item."..(o.name=="Name" and name or k)}} end
        end
        assert(P.Template("save",tid,t))
        assert(P.RemoveObject(bar))
        local parent=object("Panel "..i,0,4,380,180,root)
        local heading=component(object("Heading",0,84,375,24,parent),"Text")
        local empty=object("Пусто",0,0,360,26,parent)
        component(empty,"Text",{text="По этой метрике ещё нет событий"})
        local rows=add(scene,"Rows"..i,list)
        local view=component(object("List",0,-9,380,154,parent),"CollectionView",
            {templateId=tid,variable=rows,key=guid,size=26,spacing=2,bottom=16})
        begin("View / "..title)
        local select=set(tab,constant("Number",i-1))
        link(node("Click",{target=tabs[i]}),"exec",select)
        link(select,"next",node("UI.ScrollTo",{target=view}))
        local active=binary("Equal.Number",get(tab),constant("Number",i-1))
        local show=visible(parent,active)
        refresh(tab,show)
        local color=from(active,node("BooleanColor",{yes={.04,.52,.56,1},no={.08,.24,.34,1}}))
        link(show,"next",from(color,node("Set.Shape.fillColor",{target=accents[i]})))
        link(node("Start"),"exec",from(constant("String",title),node("Set.Text.text",{target=heading})))
        section()
        local write=set(rows,sorted(k))
        refresh(totals,write)
        link(write,"next",visible(empty,from(get(rows),node("List.IsEmpty",{kind=list}),"source")))
        finish("View "..i)
    end
    begin("Session / Status")
    local status=text(root,"Edit • сбор приостановлен",0,-105,380)
    local count=node("Group.Count")
    local known=node("Select.String")
    link(count,"available",known,"condition")
    from(constant("String",""),known,"yes")
    from(constant("String","Состав? "),known,"no")
    local warning=choose("String",get(lost),constant("String","Неполные данные"),constant("String",""))
    local missing=choose("String",get(unavailable),constant("String"," • лечение недоступно"),constant("String",""))
    local change=from(binary("String.Concat",known,binary("String.Concat",warning,missing)),node("Set.Text.text",{target=status}))
    refresh(lost,change)
    link(node("Variable.Changed",{var=unavailable}),"exec",change)
    link(node("On.GroupAvailability"),"exec",change)
    finish("Status")

    begin("Session / Events + Report")
    local lines=add(graph,"Report","List<String>")
    local loss=set(lost,constant("Boolean",true))
    local missingHeal=set(unavailable,constant("Boolean",true))
    link(missingHeal,"next",loss)
    link(node("On.QueueLoss"),"exec",loss)
    for i,kind in ipairs({"Damage","Heal","ResurrectionOffer"}) do
        section()
        local e=node("On."..kind)
        local function guard(source,port,test)
            local b=link(source,port,node("Branch"))
            from(test,b,"condition")
            return b
        end
        local valid=link(e,"exec",node("Branch"))
        link(e,"SourceIsGroupMemberAvailable",valid,"condition")
        link(valid,"no",loss)
        local pass=link(valid,"yes",node("Branch"))
        link(e,"SourceIsGroupMember",pass,"condition")
        local amount=({"Amount","EffectiveAmount"})[i]
        if amount then
            local available=link(pass,"yes",node("Branch"))
            link(e,amount.."Available",available,"condition")
            link(available,"no",i==2 and missingHeal or loss)
            local positive=node("Greater")
            link(e,amount,positive,"a") from(constant("Number",0),positive,"b")
            pass=guard(available,"yes",positive)
        end
        local source=get(totals)
        local old=from(source,node("Map.Get",{kind=map}),"source")
        link(e,"SourceGuid",old,"key")
        cache.room=cache.room or binary("Less",from(source,node("Map.Count",{kind=map}),"source"),constant("Number",512))
        local allowed=node("OR")
        link(old,"found",allowed,"a") from(cache.room,allowed,"b")
        pass=guard(pass,"yes",allowed)
        link(pass,"no",loss)
        local display=node("Select.String")
        link(e,"SourceNameAvailable",display,"condition")
        link(e,"SourceName",display,"yes")
        local previous=node("Select.String")
        link(old,"found",previous,"condition")
        from(field(old,name),previous,"yes") link(e,"SourceGuid",previous,"no")
        from(previous,display,"no")
        local sum=node("Add")
        from(field(old,metrics[i]),sum,"a")
        if amount then link(e,amount,sum,"b") else from(constant("Number",1),sum,"b") end
        local record=old
        for j,key in ipairs({guid,name,metrics[i]}) do
            record=from(record,node("Record.WithField",{kind=row,field=key}),"record")
            if j==1 then link(e,"SourceGuid",record,"value") else from(j==2 and display or sum,record) end
        end
        local upsert=from(record,node("Map.Upsert",{var=totals}))
        link(e,"SourceGuid",upsert,"key") link(pass,"yes",upsert)
    end
    section()
    local group=node("On.GroupChanged")
    local cancel=link(group,"exec",node("Chat.Cancel"))
    link(node("On.GroupAvailability"),"exec",node("Chat.Cancel"))
    local ask=link(cancel,"next",node("Branch"))
    link(group,"countChanged",ask,"condition")
    local prompt=node("Dialog.Confirm",{title="Очистить статистику?",yes="Очистить",
        message="Число участников изменилось. Очистить статистику?"})
    link(ask,"yes",prompt)
    link(node("Click",{target=clear}),"exec",node("Dialog.Confirm",{title="Очистить статистику?",
        message="Все три показателя будут сброшены.",yes="Очистить"}))
    local answer=node("On.DialogResult")
    local yes=link(answer,"exec",node("Branch"))
    link(answer,"confirmed",yes,"condition")
    local reset=link(yes,"yes",node("Chat.Cancel"))
    reset=link(reset,"next",node("List.Clear",{var=lines}))
    reset=link(reset,"next",node("Map.Clear",{var=totals}))
    reset=link(reset,"next",node("Variable.Reset",{var=lost}))
    link(reset,"next",node("Variable.Reset",{var=unavailable}))

    section()
    local tests={}
    for j=1,2 do tests[j]=binary("Equal.Number",get(tab),constant("Number",j-1)) end
    local function active(t,items)
        local result=items[3]
        for j=2,1,-1 do
            result=choose(t,tests[j],items[j],result)
        end
        return result
    end
    local titles,orders={},{}
    for i,k in ipairs(metrics) do titles[i]=constant("String",labels[i]) orders[i]=sorted(k) end
    local header=binary("String.Concat",active("String",titles),
        choose("String",get(lost),constant("String"," (неполные данные)"),constant("String","")))
    local start=link(node("Click",{target=report}),"exec",node("List.Clear",{var=lines}))
    local append=link(start,"next",from(header,node("List.Append",{var=lines})))
    section()
    local take=from(active(list,orders),node("List.Take",{kind=list,count=5}),"source")
    local loop=link(append,"next",from(take,node("List.ForEach",{kind=list}),"source"))
    local function item(k) return link(loop,"item",node("Record.GetField",{kind=row,field=k}),"record") end
    local rank=link(loop,"index",node("NumberText",{suffix=". "}),"value")
    local amounts={}
    for i,k in ipairs(metrics) do amounts[i]=item(k) end
    local value=from(active("Number",amounts),node("NumberText",{prefix=" "}))
    local line=binary("String.Concat",binary("String.Concat",rank,item(name)),value)
    link(loop,"body",from(line,node("List.Append",{var=lines})))
    local nonempty=link(loop,"done",node("Branch"))
    from(binary("Greater",from(get(lines),node("List.Count",{kind="List<String>"}),"source"),constant("Number",1)),nonempty,"condition")
    link(nonempty,"yes",from(get(lines),node("Chat.PreviewList",{channel="CURRENT"})))
    link(nonempty,"no",from(constant("String","Нет данных"),node("Chat.Preview")))
    finish("Events")
    assert(P.ViewLab(scene,manifest,"stats"))
    assert(w.Runtime.LoadScene(scene))
    E.select(scene)
    return "Combat Statistics • /wuis play"
end

-- Match the original private heading path only. An edited graph or another
-- consumer of the string is not a safe candidate for a bulk replacement.
function P.StatisticsTitles(data,id)
    local idx=w.Model.index(data)
    local scene=idx.scenes[id]
    local lab=scene and scene.statsLab
    local changes={}
    if type(lab)~="table" or type(lab.graphs)~="table" or not data.records[lab.record] then return changes end
    for i,title in ipairs({"Урон","Лечение","Предложения воскрешения"}) do
        for key,owned in pairs(lab.graphs) do
            local g=data.graphs[key]
            if owned==true and g and g.name=="View / "..title then
                local start,n,set=g.nodes[12],g.nodes[13],g.nodes[14]
                local target=set and idx.components[set.config.target]
                local heading=target and idx.owner[target.id]
                local panel=heading and idx.objects[heading.parentId]
                local uses,valid,linked,trigger=0,true,false,false
                for _,c in pairs(idx.components) do
                    if c.type=="Behavior" and c.properties.graphId==key then
                        uses=uses+1
                        if idx.owner[idx.owner[c.id].id]~=scene then valid=false end
                    end
                end
                if n and set and start and start.type=="Start" and n.type=="String" and n.config.value=="◆ "..title
                    and set.type=="Set.Text.text" and target and target.type=="Text" and heading.name=="Heading"
                    and panel and panel.name=="Panel "..i and idx.owner[panel.id]==scene then
                    for _,edge in ipairs(g.edges) do
                        if edge.from==n.id then
                            if edge.to==set.id and edge.input=="value" and edge.out=="value" then linked=true
                            else valid=false end
                        end
                        if edge.from==start.id and edge.to==set.id and edge.input=="enter" and edge.out=="exec" then trigger=true end
                    end
                    if valid and uses==1 and linked and trigger then
                        changes[#changes+1]={graph=key,node=n.id,title=title}
                    end
                end
            end
        end
    end
    return changes
end
