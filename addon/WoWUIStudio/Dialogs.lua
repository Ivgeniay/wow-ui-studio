local w=WoWUIStudio
local G=w.Graph
local D={limit=8,overflow=0,cancelled=0}
w.Dialogs=D
local queue,listeners={},{}
local window,shown
local render
local function hide()
    if not shown then return end
    shown=nil
    window:Hide()
    for _,button in ipairs(window.actions) do button:SetScript("OnClick",nil) end
    window.body:SetText("")
    window.title:SetText("")
end
local function finish(q,answer)
    if not q or q~=shown or q~=queue[1] then return end
    table.remove(queue,1)
    hide()
    if answer=="cancelled" then D.cancelled=D.cancelled+1 end
    if not q.preview then
        for _,entry in ipairs(listeners[q.activation] or {}) do
            if entry.key==q.key then
                entry.emit({confirmed=answer=="confirmed",declined=answer=="declined",cancelled=answer=="cancelled"})
            end
        end
    end
    render()
end
local function setup()
    local f=CreateFrame("Frame","WUISRequest",UIParent)
    window=f
    f:Hide()
    f:SetFrameStrata("DIALOG")
    f:SetPoint("CENTER",UIParent,"CENTER",0,100)
    f:SetWidth(480)
    f:SetHeight(248)
    f:EnableMouse(true)
    w.Editor.tint(f,.035,.055,.09,.98)
    local function label(parent,y,width,height)
        local text=parent:CreateFontString(nil,"OVERLAY","GameFontHighlight")
        text:SetPoint("TOP",parent,"TOP",0,y)
        text:SetWidth(width)
        text:SetHeight(height)
        return text
    end
    f.title=label(f,-10,445,38)
    f.body=label(f,-50,445,146)
    f.actions={}
    for i=1,3 do
        local b=CreateFrame("Button",nil,f)
        b:SetPoint("BOTTOM",f,"BOTTOM",(i-2)*155,10)
        b:SetWidth(149)
        b:SetHeight(34)
        w.Editor.tint(b,.1,i==3 and .36 or .23,.32)
        b.text=label(b,-2,145,30)
        f.actions[i]=b
    end
    f:SetScript("OnHide",function() finish(shown,"cancelled") end)
    table.insert(UISpecialFrames,"WUISRequest")
end
render=function()
    local q=queue[1]
    if shown==q or InCombatLockdown() then return end
    hide()
    if not q then return end
    if not window then setup() end
    shown=q
    local function action(i,label,callback)
        local b=window.actions[i]
        if not label then b:Hide() return end
        b.text:SetText(label)
        b:SetScript("OnClick",function(_,mouse)
            if shown==q and mouse=="LeftButton" and not InCombatLockdown() then callback() end
        end)
        b:Show()
    end
    action(1,"Закрыть",function() finish(q,"cancelled") end)
    window.title:SetText(q.title)
    window.body:SetText(q.message)
    action(2,q.no,function() finish(q,"declined") end)
    action(3,q.yes,function() finish(q,"confirmed") end)
    window:Show()
end
function D.Event(event)
    if event=="PLAYER_REGEN_DISABLED" then hide()
    elseif event=="PLAYER_REGEN_ENABLED" then render() end
end
function D.Release(activation)
    listeners[activation]=nil
    for i=#queue,1,-1 do
        if queue[i].activation==activation then
            table.remove(queue,i)
            D.cancelled=D.cancelled+1
        end
    end
    render()
end
function D.Stats()
    return #queue,shown and 1 or 0
end
function D.Report()
    local n,open=D.Stats()
    return ("pending=%d open=%d overflow=%d cancelled=%d"):format(n,open,D.overflow,D.cancelled)
end
local function request(q)
    for i,old in ipairs(queue) do
        if old.activation==q.activation and old.key==q.key and old.preview==q.preview then
            queue[i]=q
            return render()
        end
    end
    if #queue>=D.limit then
        D.overflow=D.overflow+1
        error("Dialog • очередь заполнена")
    end
    table.insert(queue,q)
    render()
end
local function field(default) return {type="String",default=default} end
local function check(c)
    assert(#c.key<=64 and c.key:find("%S"),"Dialog key")
    for _,k in ipairs({"title","yes","no"}) do
        if c[k] then assert(c[k]:find("%S") and #c[k]<=(k=="title" and 96 or 28),"Dialog "..k) end
    end
end
local function plain(s) return (s:gsub("[|%c]"," ")) end
G.Register("Dialog.Confirm",{category="UI",inputs={enter="Exec",message="String"},literal={message=true},
    fields={key=field("confirm"),title=field("Подтверждение"),message=field("Продолжить?"),
        yes=field("Подтвердить"),no=field("Оставить")},check=check,
    run=function(ctx,get,p)
        local c=p.c
        request({activation=ctx.activation,key=c.key,title=plain(c.title),message=plain(get("message")),
            yes=plain(c.yes),no=plain(c.no)})
    end})
G.Register("On.DialogResult",{category="Events",fields={key=field("confirm")},check=check,
    outputs={exec="Exec",confirmed="Boolean",declined="Boolean",cancelled="Boolean"},
    subscribe=function(p,emit,activation)
        local list=listeners[activation] or {}
        listeners[activation]=list
        table.insert(list,{key=p.c.key,emit=emit})
    end})
