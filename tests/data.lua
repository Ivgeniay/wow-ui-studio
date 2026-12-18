local mock=assert(loadfile("tests/components.lua"))("editor")
local m=mock.methods
local hp,maxhp,target,pet,mana=80,200,nil,false,0
function UnitExists(u) return u=="player" or u=="target" and target~=nil or u=="pet" and pet end
function UnitName() return target end
function UnitHealth() return hp end
function UnitHealthMax() return maxhp end
function UnitPowerType() return 1 end
function UnitPower(_,t) return t==1 and 44 or 5 end
function UnitPowerMax(_,t) return t==1 and 100 or mana end
function UnitIsEnemy(a,b) assert(a=="player" and b=="target") return 1 end
function UnitAffectingCombat() return InCombatLockdown() end
local aura,stacks=1130,0
function UnitDebuff(u,i)
    assert(u=="target")
    if i==1 then return "Метка","",nil,stacks,nil,nil,nil,nil,nil,nil,aura end
end
function GetNumSpellTabs() return 1 end
function GetSpellTabInfo() return "tab",nil,16,2 end
function GetSpellLink(i,t) assert(t=="spell") return "|Hspell:3044|h" end
local now=10
function GetTime() return now end
function GetSpellCooldown(i,t) assert(i==17 and t=="spell") return 10,1.5,1 end
local names={"INV_A","Interface\\Icons\\INV_B","INV_A"}
function GetNumMacroIcons() return #names end
function GetMacroIconInfo(i) return names[i] end
assert(mock.boot())
local w=WoWUIStudio
local P,R,G,B,A=w.Project,w.Runtime,w.GameData,w.Bindings,w.Assets
local u={unit="player"}
assert(#G.List()==18 and G.GetDefinition("Unit.Name").type=="string")
assert(G.Read("Unit.Health.Percent",u)==40 and G.Read("Unit.Power.Current",u)==44)
assert(G.Read("Unit.Mana.Current",u)==nil)
mana=10
assert(G.Read("Unit.Mana.Percent",u)==50)
local t={unit="target"}
assert(G.Read("Unit.Exists",t)==false and G.Read("Unit.Name",t)==nil)
maxhp=0
assert(G.Read("Unit.Health.Percent",u)==nil)
maxhp=200
assert(select(2,G.Read("Unit.Name",{unit="bad"}))=="Error")
local a={unit="target",filter="debuff",spellId=1130}
target="Огр"
assert(G.Read("Target.IsHostile",{}) and G.Read("Aura.Present",a) and G.Read("Aura.Stacks",a)==0)
stacks=3
assert(G.Read("Aura.Stacks",a)==3)
aura=20
assert(G.Read("Aura.Present",a)==false)
aura=nil
assert(G.Read("Aura.Present",a)==nil)
aura=1130
assert(select(2,G.Read("Aura.Stacks",{unit="player",filter="buff",spellId=1130}))=="Error")
assert(G.Read("Spell.Cooldown.Ready",{spellId=1130})==nil)
assert(#A.Search(1,"3044")==1 and #A.Search(2,"inv_")==2 and #A.Search(3,"")>=4)
local texture=A.Search(2,"inv_b")[1].id
local scene=assert(P.CreateScene("data"))
local parent=assert(P.CreateObject(scene,"parent"))
assert(P.AddComponent(parent,"SecureAction"))
local child=assert(P.CreateObject(scene,"child",parent))
local bar=assert(P.AddComponent(child,"ProgressBar"))
local other=assert(P.AddComponent(parent,"ProgressBar"))
local text=assert(P.AddComponent(child,"Text",{text="Нет цели"}))
local tint=assert(P.AddComponent(child,"Texture",{sourceType="asset",assetId=texture}))
local function bind(id,key,source,p,conv)
    return P.SetBinding(id,key,{source=source,params=p,converter=conv or B.Default("Identity")})
end
assert(not bind(bar,"value","Unit.Name",t))
assert(not bind(text,"text","Spell.Cooldown.Ready",{spellId=66},B.Default("BooleanText")))
assert(not bind(tint,"path","Unit.Name",t))
assert(not bind(text,"text","Unit.Exists",t,{type="BooleanText",yes=string.rep("a",97),no=""}))
assert(bind(bar,"max","Unit.Health.Maximum",u))
for _,id in ipairs({bar,other}) do assert(bind(id,"value","Unit.Health.Current",u)) end
assert(bind(text,"text","Unit.Name",t))
assert(bind(tint,"color","Aura.Present",a,B.Default("BooleanColor")))
assert(bind(bar,"fillColor","Unit.Health.Percent",u,B.Default("NumberColor")))
local invalid=P.Get()
w.Model.index(invalid).components[bar].bindings.value.converter.type="BooleanText"
assert(not P.Validate(invalid) and P.Validate(P.Get()))
assert(R.LoadScene(scene))
assert(G.Stats().subscriptions==6 and G.Stats().observations==5)
local frame
for _,f in ipairs(mock.frames()) do if f.events.UNIT_HEALTH then frame=f end end
local function event(e,unit)
    assert(frame.events[e],e)
    frame.scripts.OnEvent(frame,e,unit)
end
local function tick()
    frame.scripts.OnUpdate(frame,.125)
end
local setters=0
for _,key in ipairs({"Value","MinMaxValues","Text","TextColor","VertexColor","StatusBarColor"}) do
    local old=m["Set"..key]
    m["Set"..key]=function(f,v,...)
        setters=setters+1
        if InCombatLockdown() then f[key]=v else old(f,v,...) end
    end
end
local set=m.SetScript
function m:SetScript(k,v)
    if self==frame and k=="OnUpdate" then self.scripts[k]=v else set(self,k,v) end
end
local revision,db=P.Revision(),WoWUIStudioDB.project
event("UNIT_HEALTH","player") tick()
assert(setters==0)
mock.combat(true)
assert(not P.SetBinding(bar,"max",nil))
hp,maxhp,target=300,400,nil
event("UNIT_HEALTH","player") event("UNIT_MAXHEALTH","player") event("PLAYER_TARGET_CHANGED")
tick()
assert(select(2,B.Status(bar,"value"))==300 and select(2,B.Status(other,"value"))==100)
assert(B.Status(text,"text")=="Unavailable" and select(2,B.Status(text,"text"))=="Нет цели")
assert(setters==5,setters)
assert(P.Revision()==revision and db==WoWUIStudioDB.project)
mock.combat(false)
target="Новая"
event("PLAYER_TARGET_CHANGED") tick()
assert(select(2,B.Status(text,"text"))==target)
assert(not R.SetProgress(bar,10))
local original,attempts=m.SetText,0
function m:SetText(...)
    if InCombatLockdown() then attempts=attempts+1 error("blocked mock") end
    original(self,...)
end
mock.combat(true)
for _,name in ipairs({"A","B"}) do
    target=name
    event("PLAYER_TARGET_CHANGED") tick()
end
assert(attempts==1 and B.Status(text,"text")=="Error")
mock.combat(false)
B.Restore()
assert(select(2,B.Status(text,"text"))=="B")
m.SetText=original
assert(bind(bar,"min","Unit.Health.Maximum",u))
assert(B.Status(bar,"value")=="Error" and select(2,B.Status(bar,"value"))==60)
assert(P.SetBinding(bar,"min",nil))
assert(P.SetBinding(other,"value",nil))
assert(w.Model.index(P.Get()).components[other].properties.value==60)
assert(bind(text,"text","Unit.Exists",{unit="pet"},B.Default("BooleanText")))
assert(select(2,B.Status(text,"text"))=="Нет")
pet=true
event("UNIT_PET","player") tick()
assert(select(2,B.Status(text,"text"))=="Да")
local fmt=B.Default("NumberText")
fmt.precision,fmt.suffix=1,"s"
assert(bind(text,"text","Spell.Cooldown.Remaining",{spellId=3044},fmt))
assert(G.Stats().ticker and select(2,B.Status(text,"text"))=="1.5s")
now=12 tick()
assert(not G.Stats().ticker and select(2,B.Status(text,"text"))=="0.0s")
assert(G.Read("Spell.Cooldown.Ready",{spellId=3044}))
now=10 event("SPELL_UPDATE_COOLDOWN") tick()
assert(G.Stats().ticker)
assert(P.SetObjectEnabled(parent,false) and G.Stats().subscriptions==0)
assert(P.SetObjectEnabled(parent,true))
local function measure()
    local counts={Frame=0,Texture=0,FontString=0,events=0}
    for _,f in ipairs(mock.frames()) do
        counts[f.kind]=(counts[f.kind] or 0)+1
        for _ in pairs(f.events) do counts.events=counts.events+1 end
    end
    local s=G.Stats()
    return table.concat({#mock.frames(),counts.Frame,counts.Texture,counts.FontString,counts.events,
        s.subscriptions,s.observations,tostring(s.ticker)},"/")
end
local function cycle()
    assert(R.UnloadScene(scene))
    assert(not frame.scripts.OnUpdate and not next(frame.events) and not G.Stats().ticker)
    assert(G.Stats().subscriptions==0 and G.Stats().observations==0)
    local cold=measure()
    local invalid=P.Get()
w.Model.index(invalid).components[bar].bindings.value.converter.type="BooleanText"
assert(not P.Validate(invalid) and P.Validate(P.Get()))
assert(R.LoadScene(scene))
    return measure().." unloaded "..cold
end
local warm=cycle()
for i=1,10 do assert(cycle()==warm) end
print("total/Frame/Texture/FontString/events/subs/cache/ticker warm and after 10",warm)
names={"INV_B","INV_A"}
assert(mock.boot())
w=WoWUIStudio
local saved=w.Model.index(w.Project.Get()).components
assert(saved[tint].properties.assetId==texture and w.Assets.Resolve(saved[tint].properties):find("inv_b"))
assert(w.Bindings.Status(text,"text")=="Active")
local old=WoWUIStudioDB.project
old.schemaVersion=3
local legacy=old.scenes[2].objects[2].components
for _,c in ipairs(legacy) do
    if c.id==text then c.bindings.text.params.spellId=-1 end
    if c.id==tint then c.properties.assetId="gone" end
end
assert(mock.boot())
w=WoWUIStudio
assert(w.Project.Get().schemaVersion==4 and w.Project.Get().nextId==old.nextId)
assert(w.Bindings.Status(text,"text")=="Error" and w.Project.SetBinding(text,"text",nil))
assert(w.Project.RemoveScene(scene) and w.GameData.Stats().observations==0)
GetNumMacroIcons,GetNumSpellTabs=nil,nil
assert(mock.boot())
assert(select(2,WoWUIStudio.Assets.Search(1,"")) and select(2,WoWUIStudio.Assets.Search(2,"")))
print("GameData, bindings and assets OK")
