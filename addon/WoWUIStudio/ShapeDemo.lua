local w=WoWUIStudio
local P,G=w.Project,w.Graph
function w.ShapeDemo(action)
    local E=w.Editor
    if action=="a" or action=="b" then return w.Shapes.compareLab(action=="a") end
    assert(E.open and not E.template and not InCombatLockdown(),"Нужен Edit сцены")
    for _,s in ipairs(P.Get().scenes) do
        if s.shapeLab then
            assert(action=="remove","Shape Lab уже существует")
            E.requestDelete(s.id)
            return "Проверьте удаление в Инспекторе"
        end
    end
    assert(action=="create","/wuis shapedemo create | remove")
    local scene=assert(P.CreateScene("Shape Lab"))
    local function object(title,x,y,width,height,parent)
        return assert(P.CreateObject(scene,title,parent,{sizeDeltaX=width,sizeDeltaY=height,
            anchoredPositionX=x,anchoredPositionY=y}))
    end
    local function add(o,key,p) return assert(P.AddComponent(o,key,p)) end
    local root=object("Фон",0,0,624,386)
    add(root,"Shape",{mode="Rectangle",fillColor={.05,.08,.14,1}})
    -- Contrast through every transparent corner. Put samples one level above the stripe.
    local stripe=object("Контраст",0,64,624,258,root)
    add(stripe,"Shape",{mode="Rectangle",fillColor={.12,.24,.31,1}})
    local path=[[Interface\Icons\Ability_Hunter_Quickshot]]
    local function icon(title,x,y,width,mask,probe)
        local o=object(title,x,y-64,width,88,stripe)
        add(o,"Texture",probe and {sourceType="asset",assetId="addon:probe",uMin=mask and .1 or 0} or {path=path})
        if mask then add(o,"Mask",mask) end
        add(object("Подпись",0,-55,width+14,20,o),"Text",{text=title})
    end
    icon("Исходник",-249,132,88)
    icon("Circle",-137,132,88,{})
    icon("Circle · Fit",10,132,176,{})
    icon("Ellipse · Stretch",206,132,176,{mode="Ellipse"})
    icon("Радиус 12",-249,8,88,{mode="Rounded Rectangle",radius=12,quality="Auto"})
    icon("4 угла",-137,8,88,{mode="Rounded Rectangle",separate=true,TL=40,TR=4,BL=0,BR=20})
    icon("Capsule",10,8,176,{mode="Capsule",quality="Auto"})
    icon("UV • L",151,8,88,nil,true)
    icon("UV • срез",250,8,88,{mode="Rounded Rectangle",radius=14},true)
    local panel=object("Панель",-156,-120,268,88,root)
    add(panel,"Shape",{radius=20,stroke=3,strokeColor={.5,1,.9,.8},fillColor={.09,.12,.19,.5}})
    add(object("Дочерний текст",0,0,248,30,panel),"Text",{text="Shape  •  alpha 0.5"})
    local row=object("Строка",0,0,268,28)
    add(row,"Shape",{mode="Capsule"})
    add(row,"Text")
    local tid=assert(P.Template("create",row,"Shape Lab / Capsule","String"))
    local t=P.Get().templates[tid]
    t.objects[1].components[2].row={fillColor={source="Index",threshold=2,color={.06,.16,.25,1}}}
    t.objects[1].components[3].row={text={source="Item"}}
    assert(P.Template("save",tid,t))
    assert(P.RemoveObject(row))
    local board=object("Строки",150,-121,268,94,root)
    local list=assert(w.State.Edit("add",scene,nil,"Labels","List<String>"))
    local view=add(board,"CollectionView",{templateId=tid,variable=list,size=28,spacing=4})
    local g=assert(G.Create("Shape Lab / Labels"))
    local function node(key,x,y,p) return assert(G.Add(g,key,p,10+x*240,10+y*164)) end
    local start=node("Start",0,0)
    local prev=node("List.Clear",1,0,{var=list})
    assert(G.Link(g,start,"exec",prev,"enter"))
    for i,title in ipairs({"Capsule","Shape Lab","CollectionView","Scroll"}) do
        local append=node("List.Append",i+1,0,{var=list})
        assert(G.Link(g,prev,"next",append,"enter"))
        assert(G.Link(g,node("String",i+1,1,{value=title}),"value",append,"value"))
        prev=append
    end
    add(board,"Behavior",{graphId=g})
    assert(P.ViewLab(scene,{graphs={[g]=true},templates={[tid]=true}},"shape"))
    assert(w.Runtime.LoadScene(scene))
    E.select(scene)
    assert(w.Views.Preview(view,3))
    return "Shape Lab • "..scene.." • Play для прокрутки"
end
