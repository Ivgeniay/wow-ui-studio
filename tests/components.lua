local combat, fault, now, cooldown = false, nil, 15, {10,10,1}
local frames, counts, log, overrides, game
UIParent, GameFontNormal = {}, {}
function InCombatLockdown() return combat end
function GetTime() return now end
function GetSpellInfo(id)
    if id == 3044 then return "Выстрел",nil,"Icon" end
    if id == 1130 then return "Метка",nil,"Mark" end
end
function GetSpellCooldown(name)
    assert(name=="Выстрел" or name=="Метка")
    return unpack(cooldown)
end
function GetBindingAction(key,check)
    if check and overrides[key] then return "CLICK "..overrides[key].button end
    return game[key] or ""
end
function SetOverrideBindingClick(owner,priority,key,button,mouse)
    assert(not combat and not priority and not overrides[key] and not game[key])
    overrides[key]={owner=owner,button=button,mouse=mouse}
    if fault=="binding" then error("binding failure") end
end
function ClearOverrideBindings(owner)
    assert(not combat)
    for k,v in pairs(overrides) do if v.owner==owner then overrides[k]=nil end end
end
DEFAULT_CHAT_FRAME={AddMessage=function(_,msg) table.insert(log,msg) end}
local methods = {}
for key in ("Parent FrameLevel Width Height Scale Point AllPoints Texture Text TextColor VertexColor " ..
    "DrawLayer FontObject JustifyH JustifyV Orientation StatusBarTexture StatusBarColor MinMaxValues Value"):gmatch("%w+") do
    methods["Set"..key]=function(self,v,...)
        assert(not combat)
        self[key]=v
        if key==fault then error("failure "..key) end
    end
end
function methods:GetName() return self.name end
function methods:GetFrameLevel() return self.FrameLevel or 1 end
function methods:ClearAllPoints() assert(not combat) self.AllPoints=nil end
function methods:EnableMouse(v) assert(not combat) self.mouse=v end
function methods:SetScript(k,v)
    assert(not combat and not (self.kind=="Secure" and k=="OnClick"))
    self.scripts[k]=v
end
function methods:RegisterEvent(k) assert(not combat) self.events[k]=true end
function methods:UnregisterAllEvents() assert(not combat) self.events={} end
function methods:SetCooldown(start,duration) self.start,self.duration=start,duration end
function methods:SetAttribute(k,v)
    assert(self.kind=="Secure" and not combat)
    self.attrs[k]=v
    if fault=="attribute" and v then error("bad attribute") end
end
function methods:RegisterForClicks(a,b) assert(not combat and a=="LeftButtonUp" and b=="RightButtonUp") end
function methods:Hide() assert(not combat) self.shown=false end
function methods:Show() assert(not combat) self.shown=true end
function CreateFrame(kind,name,parent,template)
    assert(not combat)
    if template then assert(template=="SecureActionButtonTemplate" and name) kind="Secure" end
    local f=setmetatable({name=name,Parent=parent,kind=kind,scripts={},events={},attrs={}},{__index=methods})
    counts[kind]=(counts[kind] or 0)+1
    table.insert(frames,f)
    return f
end
function methods:CreateTexture() return CreateFrame("Texture",nil,self) end
function methods:CreateFontString() return CreateFrame("FontString",nil,self) end
local function active(kind)
    for _,f in ipairs(frames) do if f.kind==kind and f.shown then return f end end
end
local function clean(disabled)
    assert(not next(overrides))
    for _,f in ipairs(frames) do
        assert(not f.shown and not f.mouse and not next(f.attrs) and not next(f.scripts) and not next(f.events))
        if f.kind=="Cooldown" then assert(f.duration==0) end
        if not disabled and f.kind=="FontString" then assert(f.Text=="") end
        if not disabled and f.kind=="Texture" and f.Parent.kind~="StatusBar" then assert(not f.Texture) end
    end
end
local function reject(ok,err) assert(ok==nil and type(err)=="string",tostring(err)) end
local P,R,C,cmd
local function boot()
    frames,counts,log,overrides,game={},{},{},{},{F9="MAP"}
    WoWUIStudio={}
    for line in io.lines("addon/WoWUIStudio/WoWUIStudio.toc") do
        if line:match("%.lua$") and line~="Core.lua" then dofile("addon/WoWUIStudio/"..line) end
    end
    local w=WoWUIStudio
    P,R,C=w.Project,w.Runtime,w.Components
    cmd=function(s) return w.Command("demo "..s) end
    local ok,err=w.Storage.Load()
    w.RestoreDemo()
    return ok,err
end
if ... == "editor" then
    return {boot=boot,methods=methods,frames=function() return frames end,
        combat=function(on) combat=on end, fault=function(value) fault=value end,
        overrides=function() return overrides end, game=function() return game end}
end
local function transform(id)
    return {id=id,type="Transform",enabled=true,properties={x=17,y=2,width=33,height=60,
        anchor="LEFT",relativeAnchor="RIGHT",scale=1}}
end
local old={schemaVersion=1,id="project-default",name="A",scenes={{id="scene-8",name="Old",enabled=false,
    objects={{id="object-9",name="One",enabled=true,components={transform("ui-39")}},
        {id="object-5",name="Two",enabled=true,parentId="object-9",components={transform("component-1")}}}}}}
WoWUIStudioDB={schemaVersion=1,x=7,y=90,size=40,project=old}
old.scenes[1].objects[2].parentId="bad"
reject(boot())
assert(WoWUIStudioDB.project==old and old.schemaVersion==1)
old.scenes[1].objects[2].parentId="object-9"
assert(boot() and boot())
local data=P.Get()
assert(data.schemaVersion==2 and data.nextId==40 and WoWUIStudioDB.x==7 and WoWUIStudioDB.size==40)
assert(data.scenes[1].objects[2].parentId=="object-9" and data.scenes[1].objects[1].components[1].properties.x==17)
data.nextId=39
reject(P.Validate(data))
local user=assert(P.CreateScene("BuiltInDemo"))
assert(user=="ui-40")
local o=assert(P.CreateObject(user,"test"))
local c=assert(P.AddComponent(o,"Button"))
assert(P.RemoveComponent(c) and P.RemoveObject(o) and boot())
local nextObj=assert(P.CreateObject(user,"next"))
assert(nextObj~=o and P.AddComponent(nextObj,"Button")~=c)
assert(#C.List()==8 and WoWUIStudio.Command("components"):find("SecureAction"))
for _,key in ipairs(C.List()) do
    local spec=assert(C.GetType(key))
    local props=spec.defaults()
    assert(spec.validate(props))
    for k in pairs(props) do
        assert(spec.fields[k].type and spec.fields[k].label and spec.fields[k].default~=nil)
        spec.fields[k].label="mutated"
        assert(C.GetType(key).fields[k].label~="mutated")
        local bad=spec.defaults()
        bad[k]=function() end
        assert(not spec.validate(bad))
    end
end

local function demo()
    local s=P.Get().scenes[3]
    local parts={}
    for _,obj in ipairs(s.objects) do
        for _,part in ipairs(obj.components) do parts[part.type]=part.id end
    end
    return s,parts
end
assert(cmd("create") and cmd("create") and #P.Get().scenes==3)
local scene,ids=demo()
local root=scene.objects[1].id
local invalid=P.Get()
local list=invalid.scenes[3].objects[4].components
list[3],list[5]=list[5],list[3]
reject(P.Validate(invalid))
reject(cmd("binding F9"))
reject(cmd("remove extra"))
local saved=WoWUIStudioDB.project
reject(P.AddComponent(root,"Texture"))
reject(P.MoveObject(root,scene.id,"root"))
reject(P.RemoveComponent(ids.SecureAction))
reject(P.SetComponentProperties(ids.Texture,{path="https://bad"}))
reject(P.SetComponentProperties(ids.Texture,{color={1,0,2,1}}))
reject(P.SetComponentProperties(ids.Text,{horizontal="bad"}))
reject(P.SetComponentProperties(ids.SecureAction,{left={type="spell",spellId=0}}))
reject(P.SetComponentProperties(ids.ProgressBar,{max=0}))
reject(P.SetComponentProperties(ids.Cooldown,{spellId=1.5}))
reject(P.SetComponentProperties(ids.Button,{bogus=true}))
reject(cmd("binding SHIFT--F1"))
reject(cmd("value -1"))
assert(saved==WoWUIStudioDB.project and #frames==0)
assert(cmd("load") and cmd("load") and cmd("status"):find("value=60"))
local secure=active("Secure")
assert(secure.attrs.type1=="spell" and secure.attrs.spell1=="Выстрел" and secure.attrs.spell2=="Метка")
assert(secure.attrs["shift-spell1"]=="Метка" and not next(overrides))
local click=active("Button")
local function checkClicks()
    local size=#log
    click.scripts.OnClick(click,"LeftButton")
    click.scripts.OnClick(click,"RightButton")
    assert(#log==size+2 and log[size+1]:find("LeftButton") and log[size+2]:find("RightButton"))
end
checkClicks()
assert(P.SetComponentProperties(ids.Texture,{spellId=999}))
local fallback, russian
for _,f in ipairs(frames) do
    if f.Texture and f.Texture:find("QuestionMark") then fallback=true end
    if f.Text=="Нажми ЛКМ / ПКМ" then russian=true end
end
assert(fallback and russian)
assert(P.SetComponentProperties(ids.Texture,{spellId=3044}))
assert(cmd("value 25") and active("StatusBar").Value==25)
assert(R.SetProgress(ids.ProgressBar,77) and active("StatusBar").Value==77 and cmd("status"):find("value=25"))
reject(R.SetProgress(ids.ProgressBar,101))
assert(cmd("item 6948") and secure.attrs.item1=="item:6948" and not secure.attrs.spell1)
assert(cmd("macro") and secure.attrs.macrotext1 and not secure.attrs.item1)
assert(P.SetComponentProperties(ids.SecureAction,{left={type="spell",spellId=999}}))
assert(not secure.attrs.type1 and not secure.attrs.macrotext1)
assert(P.SetComponentProperties(ids.SecureAction,{right={type="none"}}) and not secure.attrs.type2)
assert(cmd("spell") and secure.attrs.spell1)
assert(cmd("binding f8") and overrides.F8.button==secure.name)
reject(cmd("binding F9"))
assert(overrides.F8 and game.F9=="MAP")
local key=assert(P.AddComponent(nextObj,"KeyBinding",{key="F8"}))
local added=P.Get().scenes[2].objects[1].components
assert(added[3].type=="SecureAction" and added[4].id==key)
local outsider=added[3].id
reject(R.LoadScene(user))
assert(not R.IsSceneLoaded(user) and overrides.F8)
assert(P.SetComponentEnabled(ids.SecureAction,false) and not overrides.F8 and not R.GetComponent(ids.KeyBinding).active)
assert(not secure.mouse and not next(secure.attrs))
assert(P.SetComponentEnabled(ids.SecureAction,true) and overrides.F8)
assert(P.SetObjectEnabled(root,false))
clean(true)
assert(P.SetObjectEnabled(root,true) and overrides.F8)
local cd=active("Cooldown")
assert(cd.duration==10 and cd.events.SPELL_UPDATE_COOLDOWN)
combat=true
saved=WoWUIStudioDB.project
for _,command in ipairs({"create","load","unload","value 90","binding F7","remove","item 1","macro"}) do
    reject(cmd(command))
end
reject(R.SetProgress(ids.ProgressBar,50))
assert(saved==WoWUIStudioDB.project and cmd("status"):find("bound=true") and overrides.F8)
for _,info in ipairs({{}, {0,0,1},{1,2,1},{10,10,0}}) do
    cooldown=info
    cd.scripts.OnEvent(cd)
    assert(cd.duration==0)
end
cooldown={10,10,1}
cd.scripts.OnEvent(cd)
assert(cd.duration==10)
combat=false
assert(boot() and cmd("status"):find("value=25") and overrides.F8)
click=active("Button")
checkClicks()
assert(cmd("binding") and not overrides.F8)
assert(cmd("binding F8") and cmd("unload"))
clean()
for _,failure in ipairs({"Value","attribute","binding"}) do
    fault=failure
    reject(cmd("load"))
    assert(not R.IsSceneLoaded(scene.id))
    clean()
end
fault=nil
assert(cmd("load"))
local function measure()
    local s={}
    for k,n in pairs(counts) do table.insert(s,k.."="..n) end
    table.sort(s)
    return table.concat(s," ").." total="..#frames
end
local warm=measure()
for i=1,10 do
    assert(cmd("unload"))
    clean()
    assert(cmd("load"))
    click=active("Button")
    checkClicks()
    assert(cmd("value "..i) and cmd("item 6948") and cmd("spell") and overrides.F8)
    assert(cmd("remove") and cmd("remove"))
    clean()
    assert(cmd("create") and cmd("binding F8") and cmd("load"))
    local fresh=demo()
    assert(fresh.id~=scene.id and fresh.objects[1].id~=root and measure()==warm)
    scene=fresh
end
print("Warm and after 10 cycles: "..warm)
assert(cmd("remove") and boot() and cmd("create"))
local fresh,parts=demo()
assert(fresh.id~=scene.id and fresh.objects[1].id~=scene.objects[1].id and parts.Texture~=ids.Texture)
assert(cmd("remove") and #P.Get().scenes==2 and P.Get().scenes[2].id==user)

-- Button added before SecureAction shares one surface. Other components can coexist.
assert(R.LoadScene(user))
assert(active("Secure") and not active("Button") and overrides.F8)
local button=P.Get().scenes[2].objects[1].components[2].id
local called=0
local unsubscribe=assert(R.SubscribeClick(button,function(id,mouse)
    assert(id==nextObj and mouse=="LeftButton")
    called=called+1
end))
local surface=active("Secure")
surface.scripts.PostClick(surface,"LeftButton")
unsubscribe()
surface.scripts.PostClick(surface,"LeftButton")
assert(called==1)
assert(P.SetComponentEnabled(button,false) and not surface.scripts.PostClick and surface.mouse)
assert(P.SetComponentEnabled(button,true))
for _,kind in ipairs({"Cooldown","Text","ProgressBar","Texture"}) do
    local id=assert(P.AddComponent(nextObj,kind))
    assert(P.SetComponentEnabled(id,false) and P.SetComponentEnabled(id,true))
    assert(P.SetComponentProperties(id,C.GetType(kind).defaults()))
    assert(P.RemoveComponent(id))
end
assert(P.SetComponentEnabled(key,false) and not overrides.F8)
assert(P.SetComponentEnabled(key,true) and overrides.F8)
assert(P.SetComponentProperties(button,{left=false}))
assert(P.SetComponentProperties(key,{mouseButton="RightButton"}) and overrides.F8.mouse=="RightButton")
assert(P.RemoveComponent(key) and not overrides.F8)
assert(P.RemoveComponent(outsider) and active("Button") and not active("Secure"))
assert(P.RemoveComponent(button))
assert(P.AddComponent(nextObj,"SecureAction"))
assert(P.AddComponent(nextObj,"Button") and active("Secure") and not active("Button"))
assert(P.RemoveScene(user))
clean()
print("Components mocks OK")
