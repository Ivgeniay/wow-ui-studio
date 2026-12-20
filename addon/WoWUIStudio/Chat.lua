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
local function prepare(ctx,get,p)
    assert(ctx.root=="Click","Preview • только Click")
    local channel=p.c.channel
    local ok,list=pcall(pages,get("value"))
    local message
    if not ok then message=tostring(list) list={}
    elseif #list==0 then message="Нет данных для публикации" end
    request({activation=ctx.activation,preview=true,key="preview",channel=channel,
        audience=C.Audience(channel),pages=list,page=1,status=message})
end
for _,kind in ipairs({"String","List<String>"}) do
    G.Register(kind=="String" and "Chat.Preview" or "Chat.PreviewList",{category="Chat",clickOnly=true,
        fields={channel={type="String",default="LOCAL",choices={"LOCAL","PARTY","RAID"}}},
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
