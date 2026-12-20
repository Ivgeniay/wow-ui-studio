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
    window:UnregisterAllEvents()
    window:SetScript("OnEvent",nil)
    for _,button in ipairs(window.actions) do
        button:SetScript("OnClick",nil)
        button:SetScript("OnMouseUp",nil)
    end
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
    f:SetPoint("TOP",UIParent,"TOP",0,-24)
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
local lastAttempt=-math.huge
local function notice(text)
    DEFAULT_CHAT_FRAME:AddMessage("WUIS • "..text)
end
local function preview(q,action)
    local chat=w.Chat
    local page=q.page
    local text=q.pages[page]
    local audience=q.audience
    local function refresh()
        hide()
        render()
    end
    local current=q.channel=="CURRENT"
    local route=q.route
    local label=current and route and route.label or q.channel
    local function verify()
        if current then return chat.Verify(route,q.manual) end
        return audience and audience==chat.Audience(q.channel)
    end
    if audience and not verify() then q.invalid=true end
    local localOnly=q.channel=="LOCAL"
    local status=q.invalid and "Состав изменился • откройте заново"
        or not localOnly and not audience and "Канал недоступен • откройте заново"
    local confirm
    if current then
        local ok,reason,manual=verify()
        status,confirm=reason,manual
        if q.invalid then status,confirm="Обновите адрес",false end
        if ok and q.manual then label=label.." • вручную" end
    end
    window.title:SetText(label.." • "..page.."/"..math.max(1,#q.pages).." • "..(text and #text or 0).." байт"..
        (status and "\n"..status or ""))
    window.body:SetText(text or q.status)
    action(2,nil)
    action(3,nil)
    if not text then return end
    -- A clipped page must never be sendable, even with custom client fonts.
    if window.body.IsTruncated and window.body:IsTruncated() then
        window.title:SetText("Текст не помещается • сократите сообщение")
        return
    end
    if current then
        action(2,confirm and "Подтв. адрес" or "Обновить адрес",function()
            q.invalid=nil
            if confirm then
                q.manual=chat.Verify(route,true) and true or nil
            else
                q.route=chat.Capture()
                q.manual=nil
            end
            refresh()
        end)
        if status then
            action(3,"Только LOCAL",function() q.channel,q.route="LOCAL",nil refresh() end)
            return
        end
        if window.title.IsTruncated and window.title:IsTruncated() then
            window.title:SetText("Адрес не помещается • отправка закрыта")
            return
        end
    end
    if localOnly or status then
        if page<#q.pages then action(2,"Далее",function() q.page=page+1 refresh() end) end
        return
    end
    -- Deliberately separate from OnClick, graph execution and synthetic Button:Click().
    for _,event in ipairs({"PARTY_MEMBERS_CHANGED","RAID_ROSTER_UPDATE","PLAYER_ENTERING_WORLD"}) do
        window:RegisterEvent(event)
    end
    window:SetScript("OnEvent",function()
        if not verify() then
            q.invalid=true
            if not InCombatLockdown() then refresh() end
        end
    end)
    if type(MouseIsOver)~="function" then
        window.title:SetText(q.channel.." • недоступна проверка мыши")
        return
    end
    local send=window.actions[3]
    send.text:SetText("Отправить")
    send:Show()
    local function transmit(button,mouse)
        if send:GetScript("OnMouseUp")~=transmit then return end
        if mouse~="LeftButton" or button~=send or shown~=q or page~=q.page or q.invalid
            or InCombatLockdown() or w.Editor.open or not send:IsVisible() or not MouseIsOver(send) then return end
        if not verify() then
            q.invalid=not current or nil
            refresh()
            return notice("Адресаты изменились • нужен новый просмотр")
        end
        local now=GetTime()
        if now-lastAttempt<1 then return notice("Слишком быстро • повторите вручную позже") end
        lastAttempt=now
        q.page=page+1
        chat.attempts=chat.attempts+1
        local ok,result=pcall(SendChatMessage,text,current and route.channel or q.channel,nil,current and route.target or nil)
        if not ok or result==false then
            finish(q,"cancelled")
            return notice("Ошибка отправки • проверьте канал и права")
        end
        if q.page>#q.pages then finish(q,"sent") else refresh() end
        notice("Попытка отправки в "..q.channel.." • доставка не подтверждена")
    end
    send:SetScript("OnMouseUp",transmit)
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
        local function answer(_,mouse)
            if shown==q and b:GetScript("OnClick")==answer and b:IsVisible()
                and mouse=="LeftButton" and not InCombatLockdown() then callback() end
        end
        b:SetScript("OnClick",answer)
        b:Show()
    end
    action(1,"Закрыть",function() finish(q,"cancelled") end)
    if q.preview then
        preview(q,action)
        window:Show()
        return
    end
    window.title:SetText(q.title)
    window.body:SetText(q.message)
    action(2,q.no,function() finish(q,"declined") end)
    action(3,q.yes,function() finish(q,"confirmed") end)
    window:Show()
end
function D.Event(event)
    if event=="PLAYER_REGEN_DISABLED" then
        for _,q in ipairs(queue) do if q.channel=="CURRENT" then q.route,q.manual=nil,nil end end
        hide()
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
    return ("pending=%d open=%d overflow=%d cancelled=%d attempts=%d"):format(
        n,open,D.overflow,D.cancelled,w.Chat.attempts)
end
function D.HideScene(id)
    for i=#queue,1,-1 do
        if queue[i].scene==id then table.remove(queue,i) D.cancelled=D.cancelled+1 end
    end
    render()
end
local function request(q)
    q.scene=w.GraphRuntime.RequestScene(q.activation)
    if w.Runtime.Hidden(q.scene) then return end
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
w.RequestPreview=request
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

G.Register("Chat.Cancel",{category="Chat",inputs={enter="Exec"},outputs={next="Exec"},
    run=function(ctx)
        for i=#queue,1,-1 do
            if queue[i].preview and queue[i].activation==ctx.activation then
                table.remove(queue,i)
                D.cancelled=D.cancelled+1
            end
        end
        render()
        return "next"
    end})
