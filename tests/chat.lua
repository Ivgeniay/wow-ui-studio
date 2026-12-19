local mock,run,window,press,click,graph,play,object,roster=assert(loadfile("tests/dialogs.lua"))("helpers")
local w=WoWUIStudio
local P,A,G,E=w.Project,w.GraphRuntime,w.Graph,w.Editor
local now,sent,fail=10,{}
function GetTime() return now end
function mock.methods:IsVisible() return self.shown end
function MouseIsOver() return true end
function SendChatMessage(text,channel)
    assert(#text<=240 and text==window().body.Text)
    table.insert(sent,{text,channel})
    if fail then error("denied") end
end
local function send()
    local b=window().actions[3]
    assert(not b.scripts.OnClick and b.shown)
    local f=assert(b.scripts.OnMouseUp)
    local function fire() f(b,"LeftButton") end
    fire()
    return fire
end
E.open=true
local s=assert(P.CreateScene("Chat"))
local g,n,l=graph("Publish")
local value="/run |cffff0000\n"..string.rep("я",119)
local text=n("String",{value=value})
local out=n("Chat.Preview",{channel="PARTY"})
local start=n("Start")
l(text,"value",out,"value")
l(start,"exec",out)
local id=object(s,g)
play(s)
assert(not A.Inspect(id) and A.Report():find("только Click") and #sent==0)
assert(G.Remove(g,start))
local var=assert((function()
    E.open=true
    local v=assert(w.State.Edit("add",s,nil,"Trigger","Number"))
    E.open=nil
    return v
end)())
local changed=n("Variable.Changed",{var=var})
l(changed,"exec",out)
assert(not A.Inspect(id) and #sent==0)
assert(G.Remove(g,changed))
l(n("Click"),"exec",out)
assert(A.Inspect(id),A.Report())
click(1)
assert(not window().actions[3].shown)
roster("A")
click(1)
local first=window().body.Text
assert(first:find("/run",1,true) and not first:find("|",1,true) and #first<=240)
local b=window().actions[3]
local stale=b.scripts.OnMouseUp
w.Dialogs.Event("PLAYER_REGEN_DISABLED")
w.Dialogs.Event("PLAYER_REGEN_ENABLED")
stale(b,"LeftButton")
assert(#sent==0)
roster("B")
assert(#sent==0 and not window().actions[3].shown)
click(1)
local backup=UnitGUID
function UnitGUID() return nil end
send()
assert(#sent==0)
UnitGUID=backup
click(1)
local again=send()
assert(#sent==1 and sent[1][2]=="PARTY")
again()
send()
assert(#sent==1)
now=12
send()
again()
assert(#sent==2 and sent[1][1]..sent[2][1]==value:gsub("[|\n]"," "):gsub(" +"," "))
assert(w.Dialogs.Stats()==0)
click(1)
roster()
assert(#sent==2)
roster("R")
function GetNumRaidMembers() return 2 end
local guid=UnitGUID
function UnitGUID(u)
    if u=="raid1" then return "me" elseif u=="raid2" then return "R" end
    return guid(u)
end
assert(G.Configure(g,out,{channel="RAID"}))
now,fail=15,true
click(1)
send()()
assert(#sent==3 and sent[3][2]=="RAID" and w.Dialogs.Stats()==0)
assert(G.Configure(g,out,{channel="LOCAL"}))
click(1)
assert(not window().actions[3].shown)
press(2)
press(1)
assert(G.Configure(g,text,{value=""}))
click(1)
assert(window().body.Text:find("Нет данных") and #sent==3)
assert(G.Configure(g,text,{value="\255"}))
click(1)
assert(window().body.Text:find("UTF") and #sent==3 and w.Chat.attempts==3)
assert(G.Configure(g,text,{value="Preview"}))
assert(G.Configure(g,out,{channel="RAID"}))
local function cycle()
    click(1)
    local f=window()
    local old=b.scripts.OnMouseUp
    assert(f.events.RAID_ROSTER_UPDATE)
    press(1)
    old(b,"LeftButton")
    assert(not next(f.events) and not b.scripts.OnMouseUp and not b.scripts.OnClick)
    assert(#sent==3 and w.Dialogs.Stats()==0)
    return #mock.frames()
end
local warm=cycle()
for j=1,10 do assert(cycle()==warm) end
print("Chat warm/10",warm)
print("Mock chat PARTY 2 RAID 1 (error) LOCAL 0")
