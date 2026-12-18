-- Optional scene. Programs are ordinary graph documents, with no custom executors.
local w=WoWUIStudio
local P,R,G=w.Project,w.Runtime,w.Graph
local marker="WUIS.GraphDemo.1"
local function build(scene)
    local g,row=nil,0
    local function graph(name) g=assert(G.Create(name)) end
    local function object(name)
        row=row+1
        return assert(P.CreateObject(scene,name,nil,{sizeDeltaX=210,sizeDeltaY=26,
            anchoredPositionX=-235,anchoredPositionY=165-row*32}))
    end
    local function add(o,k,c) return assert(P.AddComponent(o,k,c)) end
    local function assign(o) add(o,"Behavior",{graphId=g}) end
    local function node(key,x,y,c) return assert(G.Add(g,key,c,x*240+10,y*135+10)) end
    local function link(a,out,b,input) assert(G.Link(g,a,out,b,input or "enter")) end
    graph("A + E • Target")
    local start=node("Start",0,0)
    local initial=node("Set.Text.text",1,0)
    link(start,"exec",initial)
    link(node("String",0,1,{value="Граф запущен"}),"value",initial,"value")
    local watch=node("Watch.Unit.Name",0,2,{unit="target",useFallback=true,fallback="Нет цели"})
    local set=node("Set.Text.text",1,2)
    link(watch,"exec",set)
    link(watch,"value",set,"value")
    for _,name in ipairs({"A","E"}) do
        local o=object(name)
        add(o,"Text",{text="Static "..name})
        assign(o)
    end

    graph("B • Health")
    local b=object("B")
    add(b,"Text",{text="Health < 50%"})
    assign(b)
    local hp=node("Watch.Unit.Health.Percent",0,0)
    local less=node("Less",1,1)
    link(hp,"value",less,"a")
    link(node("Number",0,1,{value=50}),"value",less,"b")
    local select=node("Select.Color",2,1)
    link(less,"value",select,"condition")
    link(node("Color",1,2,{value={1,0,0,1}}),"value",select,"yes")
    link(node("Color",1,3,{value={0,1,0,1}}),"value",select,"no")
    local tint=node("Set.Text.color",3,0)
    link(hp,"exec",tint)
    link(select,"value",tint,"value")

    graph("C • Click")
    local button=object("C")
    add(button,"Text",{text="ЛКМ / ПКМ"})
    add(button,"Texture",{sourceType="asset",assetId="solid",color={.1,.3,.5,1},layer="BACKGROUND"})
    add(button,"Button")
    assign(button)
    local label=add(object("Result"),"Text",{text="..."})
    local event=node("Click",0,0)
    local branch=node("Branch",1,0)
    link(event,"exec",branch)
    link(node("Boolean",0,1,{value=true}),"value",branch,"condition")
    local seq=node("Sequence",2,0)
    link(branch,"yes",seq)
    local output=node("Set.Text.text",3,0,{target=label})
    link(seq,"first",output)
    link(event,"mouse",output,"value")
    local log=node("Log.String",3,1)
    link(seq,"second",log)
    link(node("Get.Text.text",2,1,{target=label}),"value",log,"value")

    graph("D • Progress")
    local bar=object("D")
    add(bar,"ProgressBar")
    assign(bar)
    local legacy=add(object("Binding"),"ProgressBar")
    local range=node("Set.Progress",1,1)
    link(node("Number",0,2),"value",range,"min")
    for i,source in ipairs({"Unit.Health.Current","Unit.Health.Maximum"}) do
        link(node("Watch."..source,0,i-1),"exec",range)
        local k=i==1 and "value" or "max"
        link(node("Read."..source,0,i+2),"value",range,k)
        assert(P.SetBinding(legacy,k,{source=source,params={unit="player"},converter=w.Bindings.Default("Identity")}))
    end
end
function w.GraphDemo(action)
    if InCombatLockdown() then return nil,"Combat Lockdown" end
    local data=assert(P.Get())
    for _,scene in ipairs(data.scenes) do
        if scene.marker==marker then
            if action=="load" then assert(R.LoadScene(scene.id))
            elseif action=="unload" then assert(R.UnloadScene(scene.id))
            elseif action=="remove" then
                local ids={}
                for _,obj in ipairs(scene.objects) do
                    for _,c in ipairs(obj.components) do
                        if c.type=="Behavior" then ids[c.properties.graphId]=true end
                    end
                end
                assert(P.RemoveScene(scene.id))
                local kept={}
                for id in pairs(ids) do if not G.Delete(id) then table.insert(kept,id) end end
                return "Demo удалена. Сохранены используемые графы "..table.concat(kept," ")
            end
            return scene.id.." loaded="..tostring(R.IsSceneLoaded(scene.id))
        end
    end
    if action~="create" then return "Нет GraphDemo" end
    local id=assert(P.CreateScene("GraphDemo",marker))
    build(id)
    return id.." • /wuis graphdemo load"
end
