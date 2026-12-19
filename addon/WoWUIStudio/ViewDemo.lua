local w=WoWUIStudio
local P,G,S=w.Project,w.Graph,w.State
function w.ViewDemo(action)
    assert(w.Editor.open and not w.Editor.template and not InCombatLockdown(),"Нужен Edit сцены")
    for _,s in ipairs(P.Get().scenes) do
        if s.viewLab then
            assert(action=="remove","View Lab уже существует")
            assert(P.ViewLab(s.id))
            w.Editor.select(nil)
            return "View Lab удалена"
        end
    end
    assert(action=="create","/wuis viewdemo create | remove")
    local scene=assert(P.CreateScene("View Lab"))
    local manifest={graphs={},templates={}}
    local function add(o,n,t) return assert(S.Edit("add",o,nil,n,t)) end
    local row=add(nil,"Entry "..scene)
    manifest.record=row
    local guid,name,amount=add(row,"Guid","String"),add(row,"Name","String"),add(row,"Damage","Number")
    local map,list="Map<String,"..row..">","List<"..row..">"
    local totals=add(scene,"Totals",map)
    local tags=add(scene,"Tags","List<String>")
    local function object(title,x,y,width,height,parent)
        return assert(P.CreateObject(scene,title,parent,{sizeDeltaX=width,sizeDeltaY=height,anchoredPositionX=x,anchoredPositionY=y}))
    end
    local function component(o,key,p) return assert(P.AddComponent(o,key,p)) end
    local function template(o,title,kind,bindings)
        local id=assert(P.Template("create",o,title,kind))
        manifest.templates[id]=true
        local t=P.Get().templates[id]
        for _,obj in ipairs(t.objects) do
            for _,c in ipairs(obj.components) do
                local b=bindings[obj.name]
                if b and c.type=="Text" then c.row={text={source=b,precision=0}} end
                if c.type=="ProgressBar" then c.row={max={source="FirstItem."..amount},value={source="Item."..amount}} end
            end
        end
        assert(P.Template("save",id,t))
        assert(P.RemoveObject(o))
        return id
    end
    local root=object("Bar",0,0,320,28)
    component(root,"ProgressBar")
    for _,a in ipairs({{"Place",-138,40},{"Name",-25,180},{"Amount",111,88}}) do
        component(object(a[1],a[2],0,a[3],28,root),"Text")
    end
    local id=template(root,"Ranking",row,{Place="Index",Name="Item."..name,Amount="Item."..amount})
    local label=object("Label",0,0,96,26)
    component(label,"Text")
    local tag=template(label,"Tag","String",{Label="Item"})
    local board=object("Ranking",0,100,320,148)
    component(board,"CollectionView",{templateId=id,key=guid,size=28,spacing=2})
    component(object("Tags",0,-115,400,26),"CollectionView",{templateId=tag,variable=tags,direction="Horizontal",size=96,spacing=4})
    local g
    local function graph(title)
        g=assert(G.Create("View Lab / "..title))
        manifest.graphs[g]=true
    end
    local function node(key,x,y,c) return assert(G.Add(g,key,c,10+x*240,10+y*164)) end
    local function link(a,k,b,input) assert(G.Link(g,a,k,b,input or "enter")) end
    local function from(a,b,input) link(a,"value",b,input or "value") end
    graph("Ranking")
    local values=node("Map.Values",1,2,{kind=map})
    from(node("Variable.Get",0,2,{var=totals}),values,"source")
    local filter=node("List.FilterByField",2,2,{kind=list,field=amount,op=">"})
    from(values,filter,"source")
    from(node("Number",1,3,{value=0}),filter,"compare")
    local sort=node("List.SortByField",3,2,{kind=list,field=amount,descending=true})
    from(filter,sort,"source")
    local output=node("Set.CollectionView.Items",4,1,{kind=list})
    from(sort,output)
    link(node("Start",2,0),"exec",output)
    link(node("Variable.Changed",2,1,{var=totals}),"exec",output)
    component(board,"Behavior",{graphId=g})
    local function button(i,title)
        graph(title)
        local o=object(title,((i-1)%4-1.5)*105,-2-math.floor((i-1)/4)*32,101,28)
        component(o,"Button")
        component(o,"Texture",{sourceType="asset",assetId="solid",color={.1,.3,.5,1}})
        component(o,"Text",{text=title})
        component(o,"Behavior",{graphId=g})
        return node("Click",0,0)
    end
    for i,op in ipairs({{"A +100","A","Лис",100},{"B +60","B","Мир",60},{"C +25","C","Лис",25},
        {"B +90","B","Мир",90},{"Убрать B","B"},{"C = 0","C","Лис",0},{"Очистить"},{"C +30","C","Лис",30}}) do
        local click=button(i,op[1])
        local put=node(op[4] and "Map.Upsert" or op[2] and "Map.Remove" or "Map.Clear",6,0,{var=totals})
        link(click,"exec",put)
        if op[2] then
            local key=node("String",0,2,{value=op[2]})
            from(key,put,"key")
            if op[4] then
                local rec=node("Record.Create",1,1,{kind=row})
                local value=node("Number",2,4,{value=op[4]})
                if op[4]~=0 then
                    local get=node("Map.Get",1,3,{kind=map})
                    from(node("Variable.Get",0,3,{var=totals}),get,"source")
                    from(key,get,"key")
                    local prev=node("Record.GetField",2,3,{kind=row,field=amount})
                    from(get,prev,"record")
                    local sum=node("Add",3,3)
                    from(prev,sum,"a") from(value,sum,"b")
                    value=sum
                end
                local title=node("String",2,2,{value=op[3]})
                for j,pair in ipairs({{guid,key},{name,title},{amount,value}}) do
                    local set=node("Record.WithField",1+j,1,{kind=row,field=pair[1]})
                    from(rec,set,"record") from(pair[2],set)
                    rec=set
                end
                from(rec,put)
            end
        end
    end
    for i,op in ipairs({"Append","Remove","Set","Clear"}) do
        local click=button(8+i,op)
        local effect=node(op=="Set" and "Variable.Set" or "List."..op,2,0,{var=tags})
        if op~="Set" then link(click,"exec",effect) end
        if op=="Append" then from(node("String",1,1,{value="Яблоко"}),effect)
        elseif op=="Remove" then from(node("Number",1,1,{value=1}),effect,"key")
        elseif op=="Set" then
            local preset=add(scene,"Preset","List<String>")
            local clear=node("List.Clear",0,2,{var=preset})
            local a=node("List.Append",1,2,{var=preset})
            from(node("String",2,1,{value="Груша"}),a)
            from(node("Variable.Get",1,1,{var=preset}),effect)
            link(click,"exec",clear)
            link(clear,"next",a)
            link(a,"next",effect)
        end
    end
    assert(P.ViewLab(scene,manifest))
    assert(w.Runtime.LoadScene(scene))
    w.Editor.select(scene)
    return "View Lab • "..scene.." • Play"
end
