local mock,run,window,press,click,graph,play,object,roster=assert(loadfile("tests/dialogs.lua"))("helpers")
local w=WoWUIStudio
local P,E=w.Project,w.Editor
local box={draft="мой черновик"}
local focus,now,raid,guild,channel=true,0,0,"Guild","Trade"
local sent={}
function GetTime() return now end
function GetNumRaidMembers() return raid end
function IsInGuild() return guild~=nil end
function GetGuildInfo() return guild end
function GetChannelName(n) return n,channel,1 end
function MouseIsOver() return true end
function ChatEdit_GetActiveWindow() return focus and box or nil end
function box:HasFocus() return focus end
function box:IsVisible() return focus end
function box:GetText() error("draft") end
function box:GetAttribute(k) return self[k] end
function SendChatMessage(text,kind,language,target)
    assert(text=="Отчёт" and window().body.Text==text)
    sent[#sent+1]={kind,target}
end
E.open=true
local scene=assert(P.CreateScene("Маршрут"))
local g,n,l=graph("Report")
local preview=n("Chat.Preview",{channel="CURRENT"})
l(n("String",{value="Отчёт"}),"value",preview,"value")
l(n("Click"),"exec",preview)
object(scene,g)
play(scene)
local button
for _,f in ipairs(mock.frames()) do if f.kind=="Button" and f.scripts.OnClick then button=f end end
local function open(kind,close)
    focus,box.chatType=true,kind
    button.scripts.OnMouseDown(button,"LeftButton")
    if close then focus=false end
    button.scripts.OnClick(button,"LeftButton") run()
    assert(window().shown and window().body.Text=="Отчёт")
end
local function send()
    local b=window().actions[3]
    local cb=assert(b.scripts.OnMouseUp)
    now=now+2
    cb(b,"LeftButton") cb(b,"LeftButton")
end
local function blocked()
    assert(not window().actions[3].scripts.OnMouseUp)
end
open("OFFICER") blocked() press(3) blocked() press(1)
open("WHISPER") blocked() press(1)
open("PARTY") blocked() press(1)
open("SAY",true) blocked() press(1)
open("SAY")
focus=false
send() blocked() press(1)
box.tellTarget="Маша"
open("WHISPER")
box.tellTarget="Коля"
send() blocked() press(2)
assert(window().title.Text:find("Коля"))
press(1)
box.channelTarget="2"
open("CHANNEL")
channel="General"
send() blocked() press(1)
open("CHANNEL")
box.channelTarget="3"
send() blocked() press(1)
open("GUILD") guild=nil send() blocked() press(1)
guild="Guild"
roster("A")
open("PARTY")
roster("B") blocked() press(1)
assert(#sent==0)
for i,kind in ipairs({"SAY","WHISPER","CHANNEL","GUILD","PARTY","RAID"}) do
    if kind=="RAID" then
        raid=2
        function UnitGUID(u) return (u=="player" or u=="raid1") and "me" or "B" end
    end
    open(kind,kind=="WHISPER")
    if kind=="WHISPER" then blocked() press(2) end
    assert(window().title.Text:find(kind))
    send()
    assert(#sent==i and sent[i][1]==kind)
    assert(sent[i][2]==(kind=="WHISPER" and "Коля" or kind=="CHANNEL" and 3 or nil))
end
assert(box.draft=="мой черновик" and w.Chat.attempts==6)
print("CURRENT mock SAY WHISPER CHANNEL GUILD PARTY RAID OK")
