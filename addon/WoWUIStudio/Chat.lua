local w=WoWUIStudio
local G,request=w.Graph,w.RequestPreview
w.RequestPreview=nil
local C={attempts=0}
w.Chat=C

-- Reject malformed UTF-8 before calculating page boundaries.
local function width(text,i)
    local a,b=text:byte(i,i+1)
    if a<128 then return 1 end
    assert(a>=194 and a<=244 and b,"UTF-8")
    local n=a<224 and 2 or a<240 and 3 or 4
    for j=i+1,i+n-1 do
        local c=text:byte(j)
        assert(c and c>=128 and c<=191,"UTF-8")
    end
    assert(not (a==224 and b<160 or a==237 and b>=160 or a==240 and b<144 or a==244 and b>=144),"UTF-8")
    return n
end
function C.CheckUTF8(s)
    local i=1
    while i<=#s do i=i+width(s,i) end
end
local function pages(value)
    if type(value)=="table" then
        local items={}
        for _,line in ipairs(value) do
            if line:find("[^%s%c|{}]") then items[#items+1]=line end
        end
        value=table.concat(items," • ")
    end
    -- No escape sequences, link markup, raid icons or line breaks.
    value=value:gsub("[%z\1-\31\127|{}]"," "):gsub(" +"," "):match("^%s*(.-)%s*$")
    assert(#value<=240*16,"Больше 16 сообщений • сократите выборку")
    local list,start,i={},1,1
    while i<=#value do
        local n=width(value,i)
        if i+n-start>240 then
            list[#list+1]=value:sub(start,i-1)
            assert(#list<16,"Больше 16 сообщений • сократите выборку")
            start=i
        end
        i=i+n
    end
    if start<i then list[#list+1]=value:sub(start) end
    return list
end
local function membership(channel)
    assert(type(SendChatMessage)=="function" and GetNumRaidMembers and UnitGUID)
    local raid=GetNumRaidMembers()
    local count=channel=="RAID" and raid or GetNumPartyMembers()
    assert(count>0 and (channel=="RAID" and count<=40 or channel=="PARTY" and raid==0 and count<=4))
    local ids,seen={},{}
    local function add(unit)
        local id=assert(UnitGUID(unit))
        assert(id~="" and not seen[id])
        seen[id]=true
        table.insert(ids,id)
    end
    if channel=="PARTY" then add("player") end
    for i=1,count do add(channel:lower()..i) end
    assert(seen[UnitGUID("player")])
    table.sort(ids)
    return table.concat(ids,",")
end
function C.Audience(channel)
    if channel=="LOCAL" then return end
    local ok,result=pcall(membership,channel)
    if ok then return result end
end
-- Only destination metadata from the focused 3.3.5 edit box. Never fall
-- back to LAST_ACTIVE_CHAT_EDIT_BOX, stickyType, incoming chat or draft text.
local function clean(s)
    assert(type(s)=="string" and s:find("%S") and not s:find("[|%c]") and #s<=96)
    return s
end
local function resolve(channel,target)
    assert(type(SendChatMessage)=="function")
    local audience,label
    if channel=="PARTY" or channel=="RAID" then
        audience=membership(channel)
        label=channel.." • "..(select(2,audience:gsub(",",""))+1).." уч."
    elseif channel=="GUILD" then
        assert(IsInGuild())
        audience=clean(GetGuildInfo("player"))
        label=channel.." • "..audience
    elseif channel=="CHANNEL" then
        local number=tonumber(target)
        assert(number and number>0 and number%1==0)
        local id,name,instance=GetChannelName(number)
        assert(id==number)
        target=number
        label=channel.." "..number.." • "..clean(name)
        audience=label.."#"..tostring(instance)
    elseif channel=="WHISPER" then
        assert(not clean(target):find("%s"))
        audience=target
        label=channel.." • "..target
    elseif channel=="SAY" then
        audience="SAY"
        label="SAY • рядом"
    else error("Нет маршрута") end
    return {channel=channel,target=target,audience=audience,label=label}
end
local function active()
    local box=ChatEdit_GetActiveWindow()
    if not box then return nil,"closed" end
    if not box:IsVisible() or not box:HasFocus() then return nil,"closed" end
    local channel=box:GetAttribute("chatType")
    local target
    if channel=="CHANNEL" then target=box:GetAttribute("channelTarget")
    elseif channel=="WHISPER" then target=box:GetAttribute("tellTarget") end
    return resolve(channel,target)
end
function C.Capture()
    local ok,r,status=pcall(active)
    if ok then return r,status end
    return nil,"unknown"
end
function C.Verify(r,manual)
    if not r then return nil,"Нет адреса ввода" end
    local ok,latest=pcall(resolve,r.channel,r.target)
    if not ok or latest.audience~=r.audience then return nil,"Адресаты недоступны или изменились" end
    local current,status=C.Capture()
    if status=="closed" then
        if manual then return true end
        return nil,"Ввод закрыт • подтвердите адрес",true
    end
    if current and r.channel==current.channel and r.target==current.target and r.audience==current.audience then return true end
    return nil,"Адрес изменился или недоступен"
end
local function prepare(ctx,get,p)
    assert(ctx.root=="Click","Preview • только Click")
    local channel=p.c.channel
    local ok,list=pcall(pages,get("value"))
    local message
    if not ok then message=tostring(list) list={}
    elseif #list==0 then message="Нет данных для публикации" end
    request({activation=ctx.activation,preview=true,key="preview",channel=channel,
        route=channel=="CURRENT" and ctx.route or nil,audience=C.Audience(channel),pages=list,page=1,status=message})
end
for _,kind in ipairs({"String","List<String>"}) do
    G.Register(kind=="String" and "Chat.Preview" or "Chat.PreviewList",{category="Chat",clickOnly=true,
        fields={channel={type="String",default="LOCAL",choices={"LOCAL","PARTY","RAID","CURRENT"}}},
        resolve=function(d) d.inputs={enter="Exec",value=kind} end,run=prepare})
end
G.Register("List.Take",{category="List",fields={kind={type="String"},count={type="Number",default=3}},
    resolve=function(d,data,g,c)
        assert(w.State.Parts(c.kind)=="List","List")
        w.State.Default(data,c.kind)
        d.inputs.source,d.outputs.value=c.kind,c.kind
    end,
    evaluate=function(get,c,ctx)
        local list,out=get("source"),{}
        for i=1,math.min(#list,math.floor(c.count)) do out[i]=list[i] end
        ctx.work(#out)
        return {value=out}
    end})
