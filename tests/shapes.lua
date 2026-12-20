local mock=assert(loadfile("tests/components.lua"))("editor")
local m=mock.methods
dofile("tests/view_mock.lua")(mock)
function m:SetTexCoord(l,r,t,b)
    assert(not InCombatLockdown() and l>=0 and l<r and r<=1 and t>=0 and t<b and b<=1)
    self.uv={l,r,t,b}
end
function m:SetVertexColor(...) self.tint={...} end
local function portrait(v,path)
    assert(type(path)=="string" and not InCombatLockdown())
    v.portrait=path
end
SetPortraitToTexture=portrait
assert(mock.boot())
local w=WoWUIStudio
local P,R,S,E,V=w.Project,w.Runtime,w.Shapes,w.Editor,w.Views
local p=w.Components.GetType("Mask").defaults()
p.mode="Rounded Rectangle"
assert(#S.plan(320,28,p,1,1,17)==13)
p.separate=true
p.BL,p.BR=0,0
assert(#S.plan(320,28,p,1,1,17)==7)
p.TL,p.TR=0,0
assert(#S.plan(320,28,p,1,1,17)==1)
p.radius,p.separate=64,false
local a,reduced=S.plan(128,128,p,1,1,17)
assert(#a==17 and reduced)
local l,r,t,b=S.uv({x=1,right=3,y=2,bottom=4},4,8,.25,.75,0,.5)
assert(l==.375 and r==.625 and t==.125 and b==.25)
for _,n in ipairs({-1,0/0,math.huge}) do
    assert(not pcall(S.plan,n,10,p,1,1,17))
end
assert(#S.plan(0,10,p,1,1,17)==0)
math.randomseed(91)
for i=1,48000 do
    local x,y=math.random(1,800)/3,math.random(1,500)/4
    local pixel=({1,.8,1.25,2})[i%4+1]
    local cap=i<=24000 and ({3,9,17,33})[i%4+1] or S.quality[({"Very High","Ultra","Auto"})[i%3+1]]
    p.separate=i%2==1
    p.TL,p.TR,p.BL,p.BR=i%17,0,i%9,i%31
    local list=S.plan(x,y,p,.75,pixel,cap)
    local prev=0
    assert(#list<=cap)
    for _,q in ipairs(list) do
        assert(q.x>=0 and q.right<=x and q.x<q.right and q.y==prev and q.bottom>prev)
        if y>=pixel then assert(q.bottom-prev>=pixel-1e-8) end
        if not p.separate then assert(math.abs(q.x+q.right-x)<1e-8) end
        local u,v,s,z=S.uv(q,x,y,0,1,0,1)
        assert(u>=0 and v<=1 and s>=0 and z<=1 and s<z and u<v)
        prev=q.bottom
    end
    assert(prev==y)
end
for _,cap in ipairs({9,17,33}) do
    p.separate=false
    assert(#S.plan(128,128,p,1,1,cap)==cap)
end
local narrow=S.plan(.001,128,p,1,1,9)
assert(#narrow>=1)
local small=S.plan(4,4,p,1,1,17)
assert(p.radius==64 and small[1].x<2 and a[1].x>2)
local border={mode="Rounded Rectangle",radius=20,stroke=3}
local many={}
for i=1,3 do many[i]={components={{type="Shape",enabled=true,properties=border}}} end
assert(not pcall(S.capacity,many,32))
print("48000 plans OK")
local scene="scene-main"
local parent=assert(P.CreateObject(scene,"Parent",nil,{scaleX=2}))
local o=assert(P.CreateObject(scene,"Image",parent,{sizeDeltaX=128,sizeDeltaY=128}))
assert(not P.AddComponent(o,"Mask",{quality="Normal"}))
local texture=assert(P.AddComponent(o,"Texture",{color={.1,.2,.3,.5}}))
local mask=assert(P.AddComponent(o,"Mask",{quality="Normal"}))
local shape=assert(P.AddComponent(o,"Shape",{stroke=3,fillColor={.2,.3,.4,.5}}))
local function frame()
    for _,f in ipairs(mock.frames()) do if f.wuisTexture and f.wuisTexture.wuisImage then return f end end
end
local f=frame()
local v=f.wuisPortraitPool[1]
assert(v.shown and v.Width==128 and v.Height==128 and v.dx==64 and v.tint[4]==.5)
assert(not f.wuisTexture.shown and not P.RemoveComponent(texture))
local function mode(name)
    assert(P.SetComponentProperties(mask,{mode=name}))
end
mode("Ellipse")
assert(v.Width==256 and v.dx==0)
assert(P.SetComponentProperties(texture,{uMin=.2,vMax=.75}))
assert(not v.shown and f.wuisMaskPool[1].uv[1]>=.2)
assert(P.SetComponentEnabled(mask,false) and f.wuisTexture.uv[1]==.2 and f.wuisTexture.uv[4]==.75)
assert(P.SetComponentEnabled(mask,true))
assert(P.SetComponentProperties(texture,{uMin=0,vMax=1}))
SetPortraitToTexture=nil
mode("Circle")
assert(not v.shown and S.report(o):find("Strips"))
SetPortraitToTexture=function() error("unsupported") end
mode("Ellipse")
assert(not v.shown and f.wuisMaskPool.used==17)
SetPortraitToTexture=portrait
mode("Rounded Rectangle")
local pool=f.wuisMaskPool
assert(pool[1].uv[3]==0 and pool[pool.used].uv[4]==1)
local count,_,plans=S.stats()
local warmed=#mock.frames()
for i=1,10 do
    assert(R.Relayout())
    for _,obj in ipairs(mock.frames()) do
        if obj.scripts.OnUpdate then obj.scripts.OnUpdate(obj,.01) end
    end
end
assert(#mock.frames()==warmed and select(3,S.stats())==plans)
mock.combat(true)
assert(not P.SetComponentProperties(mask,{radius=20}) and not R.Relayout())
for i=1,10 do
    w.Bindings.Override(texture,{color={i/10,.4,.6,.35}})
    w.Bindings.Override(shape,{fillColor={1,0,0,.2}})
end
assert(#mock.frames()==warmed and select(3,S.stats())==plans and S.stats()==count)
print("Idle and tint",warmed,count,plans)
for i=1,pool.used do assert(pool[i].tint[4]==.35) end
for i,a in ipairs(f.wuisShapePool.parts) do
    assert(f.wuisShapePool[i].tint[4]==(a.border and 1 or .2))
    for j=1,i-1 do
        local q=f.wuisShapePool.parts[j]
        assert(q.bottom<=a.y or q.right<=a.x)
    end
end
mock.combat(false)
assert(P.SetComponentEnabled(mask,false) and f.wuisTexture.shown and f.wuisTexture.tint[4]==.35)
assert(P.SetComponentEnabled(mask,true) and not f.wuisTexture.shown)
assert(P.SetComponentEnabled(texture,false) and pool.used==0)
assert(P.SetComponentEnabled(texture,true) and pool.used>0)
assert(P.SetComponentProperties(texture,{path=[[Interface\Icons\Ability_Hunter_Quickshot]]}))
assert(select(3,S.stats())==plans and pool[1].Texture:find("Quickshot"))
assert(P.SetComponentProperties(mask,{radius=0}) and f.wuisTexture.shown)
assert(not P.SetComponentProperties(shape,{stroke=-1}))
assert(not P.SetComponentProperties(mask,{radius=math.huge}))
assert(not P.SetComponentProperties(shape,{fillColor={1,1,1,1.1}}))
assert(P.SetComponentProperties(mask,{radius=12}))
local originalScale=UIParent.GetEffectiveScale
local planned=select(3,S.stats())
mock.combat(true)
function UIParent:GetEffectiveScale() return .6 end
assert(not R.Relayout())
function UIParent:GetEffectiveScale() return .9 end
assert(not R.Relayout() and select(3,S.stats())==planned)
mock.combat(false)
assert(R.Relayout() and select(3,S.stats())==planned+2)
UIParent.GetEffectiveScale=originalScale
assert(R.Relayout())
-- Static image changes, binding and graph ownership must all reach the
-- same regions, without transferring any native state into the project.
function UnitExists() return true end
local bind={source="Unit.Exists",params={unit="player"},converter=w.Bindings.Default("BooleanColor")}
bind.converter.yes={.1,.2,.3,.44}
assert(P.SetBinding(shape,"strokeColor",bind))
local borders=0
for i,q in ipairs(f.wuisShapePool.parts) do
    if q.border then assert(f.wuisShapePool[i].tint[4]==.44) borders=borders+1 end
end
assert(borders>0 and P.SetBinding(shape,"strokeColor",nil))
assert(P.SetBinding(texture,"color",bind))
assert(pool[1].tint[4]==.44 and P.SetComponentEnabled(mask,false))
assert(f.wuisTexture.tint[4]==.44 and P.SetComponentEnabled(mask,true))
local G=w.Graph
local g=assert(G.Create("Tint"))
local start=assert(G.Add(g,"Start"))
local color=assert(G.Add(g,"Color",{value={.1,.5,.7,.42}}))
local set=assert(G.Add(g,"Set.Shape.fillColor",{target=shape}))
assert(G.Link(g,start,"exec",set,"enter") and G.Link(g,color,"value",set,"value"))
local behavior=assert(P.AddComponent(o,"Behavior",{graphId=g}))
for _,obj in ipairs(mock.frames()) do if obj.scripts.OnUpdate then obj.scripts.OnUpdate(obj,.01) end end
assert(not P.SetBinding(shape,"fillColor",bind))
for i,q in ipairs(f.wuisShapePool.parts) do
    if not q.border then assert(f.wuisShapePool[i].tint[4]==.42) end
end
assert(P.RemoveComponent(behavior) and G.Delete(g))
assert(P.SetBinding(texture,"color",nil))
assert(P.SetComponentProperties(texture,{sourceType="asset",assetId="missing"}))
assert(S.report(o):find("недоступна"))
assert(P.SetComponentProperties(texture,{assetId="solid"}))
mode("Circle")
assert(S.report(o):find("Strips"))
assert(P.SetComponentProperties(mask,{method="Strips"}))
assert(P.SetComponentProperties(texture,{sourceType="path"}))
assert(S.report(o):find("Strips"))
assert(P.RemoveComponent(texture,true) and not R.GetComponent(mask))
assert(P.RemoveObject(parent) and S.stats()==0)
E.open=true
E.select=function() end
assert(w.Command("shapedemo create"))
local lab=P.Get().scenes[2]
assert(lab.shapeLab and P.Validate(P.Get()))
assert(w.Command("shapedemo a") and w.Command("shapedemo b"))
local warm=#mock.frames()
for i=1,10 do assert(w.Command("shapedemo a") and w.Command("shapedemo b")) end
assert(#mock.frames()==warm and S.report(""):find("Alpha"))
local paint=w.Assets.Paint
w.Assets.Paint=function(v,p,path) if path and tostring(path):find("Ring") then return "fail" end return paint(v,p,path) end
assert(w.Command("shapedemo b") and S.report(""):find("ошибка TGA"))
w.Assets.Paint=paint
assert(w.Command("shapedemo b"))
local board=lab.objects[#lab.objects]
local view=board.components[2].id
assert(V.Inspect(view).count==3)
E.open=nil
w.GraphRuntime.Sync()
for i=1,12 do
    for _,obj in ipairs(mock.frames()) do if obj.scripts.OnUpdate then obj.scripts.OnUpdate(obj,.01) end end
end
assert(V.Inspect(view).count==4,w.GraphRuntime.Report())
assert(mock.boot())
w=WoWUIStudio
P,R,S,E,V=w.Project,w.Runtime,w.Shapes,w.Editor,w.Views
assert(R.IsSceneLoaded(lab.id) and S.stats()>0)
E.open=true
w.GraphRuntime.Pause()
assert(P.RemoveScene(lab.id))
assert(not next(P.Get().templates) and not next(P.Get().graphs) and S.stats()==0)
print("Shape Lab OK")

local function metrics()
    local frames,textures,callbacks=0,0,0
    for _,obj in ipairs(mock.frames()) do
        if obj.kind=="Texture" then textures=textures+1
        elseif obj.kind~="FontString" then frames=frames+1 end
        for _ in pairs(obj.scripts) do callbacks=callbacks+1 end
    end
    local used,hidden,plans=S.stats()
    return table.concat({frames,textures,used,hidden,callbacks,plans},"/")
end
for _,n in ipairs({1,5,32}) do
    WoWUIStudioDB=nil
    assert(mock.boot())
    w=WoWUIStudio
    P,R,S,E,V=w.Project,w.Runtime,w.Shapes,w.Editor,w.Views
    E.open=true
    local row=assert(P.CreateObject(scene,"Row"))
    assert(P.AddComponent(row,"Shape",{mode="Rectangle"}))
    assert(P.AddComponent(row,"Texture"))
    assert(P.AddComponent(row,"Mask",{mode="Rounded Rectangle",radius=20,quality="High"}))
    local id=assert(P.Template("create",row,"Row","Number"))
    local model=P.Get().templates[id]
    model.objects[1].components[2].row={fillColor={source="Index",threshold=2,color={.2,.3,.4,.5}}}
    model.objects[1].components[3].row={color={source="Item",threshold=2,color={.4,.2,.3,.6}}}
    assert(P.Template("save",id,model))
    assert(P.RemoveObject(row))
    local host=assert(P.CreateObject(scene,"Host",nil,{sizeDeltaX=150,sizeDeltaY=48*n}))
    local idView=assert(P.AddComponent(host,"CollectionView",{templateId=id,size=48}))
    assert(V.Inspect(idView).capacity==n)
    assert(V.Preview(idView,1) and V.Preview(idView,3) and V.Preview(idView,0))
    E.open=nil
    local items={}
    for i=1,512 do items[i]=i end
    local function fill()
        mock.combat(true)
        V.Submit(idView,items)
        V.Flush()
        local result=V.Inspect(idView)
        assert(result.count==512 and #result.rows==n and not result.error)
        local cid=model.objects[1].components[3].id
        assert(result.rows[1].values[cid].color[4]==1)
        V.ScrollTo(idView,512)
        assert(V.Inspect(idView).rows[1].values[cid].color[4]==.6)
        V.ScrollTo(idView,1)
        mock.combat(false)
    end
    local before=metrics()
    fill()
    assert(metrics()==before and S.stats()<=576)
    assert(R.UnloadScene(scene))
    local off=metrics()
    assert(S.stats()==0 and V.Stats().references==0)
    for i=1,10 do
        assert(R.LoadScene(scene))
        fill()
        assert(before==metrics(),before.." vs "..metrics())
        assert(R.UnloadScene(scene) and off==metrics())
    end
    print(n,"loaded",before,"unloaded",off)
    E.open=true
    assert(R.LoadScene(scene))
    local other=assert(P.CreateObject(scene,"Other",nil,{sizeDeltaX=70,sizeDeltaY=25}))
    local alt=assert(P.AddComponent(other,"CollectionView",{templateId=id,size=25}))
    assert(V.Preview(alt,1) and V.Preview(idView,3))
    assert(V.Inspect(alt).capacity==1 and V.Inspect(idView).capacity==n)
    local sample=CreateFrame("Frame",nil,UIParent)
    V.Sample(model,P.Get(),sample,1)
    V.Sample(model,P.Get(),sample,3)
    V.StopSample()
    for _,obj in ipairs(mock.frames()) do
        if obj.wuisMaskPool and obj.wuisMaskPool.used>0 then
            local clip=obj.Parent.Parent
            assert(clip.kind=="ScrollFrame" and clip.child==obj.Parent)
            assert(obj.wuisMaskPool[1].Parent==obj)
        end
    end
end
print("Shape pools OK")
for _,width in ipairs({256,512}) do
    for _,cap in ipairs({33,65,129}) do
        local parts=S.plan(width,256,{mode="Capsule"},1,1,cap)
        local step,err=0,0
        for _,q in ipairs(parts) do
            step=math.max(step,q.bottom-q.y)
            for _,y in ipairs({q.y,q.bottom}) do
                err=math.max(err,math.abs(q.x-128+math.sqrt(y*(256-y))))
            end
        end
        assert(#parts==cap)
        print(width,cap,step,err)
    end
end
for _,h in ipairs({41,88.25,99}) do
    for _,stroke in ipairs({0,3,200}) do
        local parts=S.slices(201.25,h,{mode="Rounded Rectangle",radius=20,stroke=stroke},1)
        assert(#parts==(stroke==3 and 17 or 9))
        for _,a in ipairs(parts) do
            assert(a.x<a.right and a.y<a.bottom and a.bottom<=h)
        end
    end
end
