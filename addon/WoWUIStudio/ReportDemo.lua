-- Optional example. All effects, tab state and formatting live in editable graphs.
local w=WoWUIStudio
local P,S,G=w.Project,w.State,w.Graph
function w.ReportDemo(action)
    local E=w.Editor
    assert(E.open and not E.template and not InCombatLockdown(),"Нужен Edit сцены")
    for _,s in ipairs(P.Get().scenes) do
        if s.reportLab then
            assert(action=="remove","Report Lab уже существует")
            E.requestDelete(s.id)
            return "Проверьте удаление в Инспекторе"
        end
    end
    assert(action=="create","/wuis reportdemo create | remove")
    local scene=assert(P.CreateScene("Report Lab"))
    local manifest={graphs={},templates={}}
    local function add(o,n,t) return assert(S.Edit("add",o,nil,n,t)) end
    local row=add(nil,"Sample "..scene)
    manifest.record=row
    local name=add(row,"Name","String")
    local points=add(row,"Points","Number")
    local rounds=add(row,"Rounds","Number")
    local map,list="Map<String,"..row..">","List<"..row..">"
    local totals=add(scene,"Statistics",map)
    local tab=add(scene,"Rounds","Boolean")
    local function object(title,x,y,width,height,parent)
        return assert(P.CreateObject(scene,title,parent,{sizeDeltaX=width,sizeDeltaY=height,
            anchoredPositionX=x,anchoredPositionY=y}))
    end
    local function component(o,key,p) return assert(P.AddComponent(o,key,p)) end
    local function panel(title,metric)
        local root=object("Bar",0,0,320,28)
        component(root,"ProgressBar")
        component(object("Name",-70,0,160,28,root),"Text")
        component(object("Value",70,0,90,28,root),"Text")
        local id=assert(P.Template("create",root,title,row))
        manifest.templates[id]=true
        local t=P.Get().templates[id]
        for _,o in ipairs(t.objects) do
            local c=o.components[2]
            if c.type=="Text" then c.row={text={source="Item."..(o.name=="Name" and name or metric)}}
            else c.row={max={source="FirstItem."..metric},value={source="Item."..metric}} end
        end
        assert(P.Template("save",id,t))
        assert(P.RemoveObject(root))
        local parent=object(title,0,80,320,100)
        component(object("Title",0,40,320,26,parent),"Text",{text=title})
        local board=object("List",0,-10,320,60,parent)
        local view=component(board,"CollectionView",{templateId=id,key=name,size=28,spacing=2})
        local idx=w.Model.index(P.Get())
        return idx.objects[parent].components[1].id,view
    end
    local a,first=panel("Очки",points)
    local b,second=panel("Раунды",rounds)
    local graph=assert(G.Create("Report Lab / Control"))
    manifest.graphs[graph]=true
    local lines=add(graph,"Report","List<String>")
    local function node(key,x,y,c) return assert(G.Add(graph,key,c,10+x*250,10+y*200)) end
    local function link(u,port,v,input) assert(G.Link(graph,u,port,v,input or "enter")) end
    local function from(u,v,input) link(u,"value",v,input or "value") end
    local function button(i,title,x,y)
        local o=object(title,((i-1)%3-1)*142,12-math.floor((i-1)/3)*34,138,30)
        component(o,"Texture",{sourceType="asset",assetId="solid",color={.08,.24,.34,1}})
        component(o,"Text",{text=title})
        return node("Click",x,y,{target=component(o,"Button")})
    end
    local start=node("Start",0,0)
    local initial=node("Sequence",1,0)
    link(start,"exec",initial)
    local display=node("UI.Visible",4,1,{target=b})
    local selected=node("Variable.Get",2,2,{var=tab})
    link(initial,"first",display)
    from(selected,display)
    local invert=node("NOT",3,2)
    from(selected,invert)
    local other=node("UI.Visible",5,1,{target=a})
    from(invert,other)
    link(display,"next",other)
    link(node("Variable.Changed",1,1,{var=tab}),"exec",display)
    for i,title in ipairs({"Очки","Раунды"}) do
        local set=node("Variable.Set",1,2+i*2,{var=tab})
        link(button(i,title,0,2+i*2),"exec",set)
        from(node("Boolean",0,3+i*2,{value=i==2}),set)
        link(set,"next",node("UI.ScrollTo",2,2+i*2,{target=i==1 and first or second}))
    end
    local values=node("Map.Values",1,10,{kind=map})
    from(node("Variable.Get",0,10,{var=totals}),values,"source")
    local function ranking(id,metric,y)
        local order=node("List.SortByField",2,y,{kind=list,field=metric,descending=true})
        from(values,order,"source")
        local show=node("Set.CollectionView.Items",3,y,{kind=list,target=id})
        from(order,show)
        return show,order
    end
    local show,left=ranking(first,points,9)
    local nextView,right=ranking(second,rounds,11)
    link(initial,"second",show)
    link(node("Variable.Changed",1,8,{var=totals}),"exec",show)
    link(show,"next",nextView)
    local current=button(3,"Данные",0,14)
    for i,v in ipairs({{"Лис",100,2},{"Мир",60,5},{"Кит",35,1},{"Яр",20,4}}) do
        local y=13+i*3
        local key=node("String",0,y+1,{value=v[1]})
        local record=node("Record.Create",0,y,{kind=row})
        for j,k in ipairs({name,points,rounds}) do
            local set=node("Record.WithField",j,y,{kind=row,field=k})
            from(record,set,"record")
            from(j==1 and key or node("Number",j,y+1,{value=v[j]}),set)
            record=set
        end
        local put=node("Map.Upsert",4,y,{var=totals})
        link(current,i==1 and "exec" or "next",put)
        from(key,put,"key")
        from(record,put)
        current=put
    end
    local confirm=node("Dialog.Confirm",8,1,{title="Очистить статистику?",message="Будут удалены все записи.",
        yes="Очистить",no="Оставить"})
    link(button(4,"Очистить",7,0),"exec",confirm)
    local count=add(scene,"SampleCount","Number")
    local increment=node("Add",11,1)
    from(node("Variable.Get",10,1,{var=count}),increment,"a")
    from(node("Number",10,2,{value=1}),increment,"b")
    local setCount=node("Variable.Set",12,1,{var=count})
    from(increment,setCount)
    link(button(5,"Смена числа",11,0),"exec",setCount)
    local changed=node("Variable.Changed",12,3,{var=count})
    local updated=node("Dialog.Confirm",14,3,{title="Очистить статистику?",yes="Очистить"})
    local message=node("NumberText",13,4,{prefix="Размер тестовой группы • "})
    link(changed,"value",message,"value")
    from(message,updated,"message")
    link(changed,"exec",updated)
    local result=node("On.DialogResult",7,4)
    local branch=node("Branch",8,4)
    link(result,"exec",branch)
    link(result,"confirmed",branch,"condition")
    link(branch,"yes",node("Map.Clear",9,4,{var=totals}))

    local clear=node("List.Clear",7,7,{var=lines})
    link(button(6,"Отчёт",6,7),"exec",clear)
    local choose=node("Flow.Select",5,10,{kind=list})
    from(selected,choose,"condition")
    from(right,choose,"yes") from(left,choose,"no")
    local take=node("List.Take",6,10,{kind=list,count=3})
    from(choose,take,"source")
    local loop=node("List.ForEach",7,10,{kind=list})
    from(take,loop,"source") link(clear,"next",loop)
    local function field(k,y)
        local read=node("Record.GetField",8,y,{kind=row,field=k})
        link(loop,"item",read,"record")
        return read
    end
    local amount=node("Select.Number",9,12)
    from(selected,amount,"condition")
    from(field(rounds,12),amount,"yes") from(field(points,13),amount,"no")
    local number=node("NumberText",10,12,{precision=0})
    from(amount,number)
    local prefix=node("String.Concat",10,10)
    from(field(name,10),prefix,"a") from(node("String",9,11,{value=" "}),prefix,"b")
    local line=node("String.Concat",11,10)
    from(prefix,line,"a") from(number,line,"b")
    local append=node("List.Append",12,10,{var=lines})
    link(loop,"body",append) from(line,append)
    local preview=node("Chat.PreviewList",9,8)
    link(loop,"done",preview)
    from(node("Variable.Get",8,7,{var=lines}),preview)
    local controller=object("Control",0,-80,24,24)
    component(controller,"Behavior",{graphId=graph})
    assert(P.ViewLab(scene,manifest,true))
    assert(w.Runtime.LoadScene(scene))
    E.select(scene)
    return "Report Lab • Play → Данные"
end
