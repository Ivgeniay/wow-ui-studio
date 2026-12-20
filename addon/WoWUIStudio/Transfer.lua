-- Portable ASCII data, no code, compression, or object construction.
local w=WoWUIStudio
local X={limit=1048576,chunk=6000}
w.Transfer=X
local prefix="WUIS1:7:30300:0.12.0:"
local previous="WUIS1:7:30300:0.11.2:"
local function checksum(s)
    local a,b=1,0
    for i=1,#s do a=(a+s:byte(i))%65521 b=(b+a)%65521 end
    return ("%04x%04x"):format(b,a)
end
local function quote(s)
    assert(#s<=4096,"Строка длиннее 4096 байт")
    w.Chat.CheckUTF8(s)
    return (s:gsub("[^%w_.%-]",function(c) return ("%%%02X"):format(c:byte()) end))
end
local function encode(root)
    local parts,size,count={},0,0
    local function put(v,depth)
        count=count+1
        assert(depth<=32 and count<=120000,"Лимит вложенности или записей")
        local k=type(v)
        local token
        if k=="table" then
            local keys={}
            for key in pairs(v) do keys[#keys+1]=key end
            table.sort(keys,function(a,b)
                if type(a)==type(b) then return a<b end
                return type(a)=="number"
            end)
            token="t"..#keys..":"
            parts[#parts+1]=token
            for _,key in ipairs(keys) do put(key,depth+1) put(v[key],depth+1) end
        else
            if k=="number" then token="n"..("%.17g"):format(v)..":"
            elseif k=="boolean" then token=v and "y" or "f"
            else
                local s=quote(v)
                token="s"..#s..":"..s
            end
            parts[#parts+1]=token
        end
        size=size+#token
        assert(size<=X.limit-40,"Лимит пакета 1 МиБ")
    end
    put(root,0)
    local payload=table.concat(parts)
    return prefix..checksum(payload)..":"..payload
end
local function decode(text)
    assert(#text<=X.limit,"Лимит пакета 1 МиБ")
    if text:sub(1,#previous)==previous then text=prefix..text:sub(#previous+1) end
    assert(text:sub(1,#prefix)==prefix,"Нужен формат "..prefix)
    local s=text:sub(#prefix+10)
    assert(text:sub(#prefix+1,#prefix+9)==checksum(s)..":","Вставка неполна или повреждена")
    local i,count=1,0
    local function get(depth)
        count=count+1
        assert(depth<=32 and count<=120000,"Лимит вложенности или записей")
        local t=s:sub(i,i)
        i=i+1
        if t=="y" then return true elseif t=="f" then return false end
        local stop=s:find(":",i,true)
        assert(stop and stop-i<=32,"Неверная длина")
        local n=tonumber(s:sub(i,stop-1))
        assert(n and math.abs(n)<math.huge,"Неверное число")
        i=stop+1
        if t=="n" then return n end
        assert(n>=0 and n%1==0,"Неверная длина")
        if t=="s" then
            assert(n<=12288 and i+n<=#s+1,"Неполная строка")
            i=i+n
            local v=s:sub(i-n,i-1):gsub("%%(%x%x)",function(h) return string.char(tonumber(h,16)) end)
            assert(#v<=4096,"Длина строки")
            return v
        end
        assert(t=="t" and n<=10000,"Лимит таблицы или неверный тип")
        local a={}
        for j=1,n do
            local key=get(depth+1)
            assert((type(key)=="string" or type(key)=="number" and key>=1 and key%1==0 and key<=10000)
                and a[key]==nil,"Повтор или тип ключа")
            a[key]=get(depth+1)
        end
        return a
    end
    local root=get(0)
    assert(i==#s+1 and encode(root)==text,"Лишние данные или неверный формат")
    return root
end
function X.Parts(text)
    local id,total=checksum(text),math.ceil(#text/X.chunk)
    local parts={}
    for i=1,total do
        local body=text:sub((i-1)*X.chunk+1,i*X.chunk)
        parts[i]=("WUIS-P:%s:%d:%d:%s:%s"):format(id,i,total,checksum(body),body)
    end
    return parts
end
function X.Receive(bag,text)
    assert(#text<=X.limit,"Лимит пакета 1 МиБ")
    if text:sub(1,7)~="WUIS-P:" then return text end
    local id,i,n,hash,s=text:match("^WUIS%-P:(%x+):(%d+):(%d+):(%x+):(.+)$")
    i,n=tonumber(i),tonumber(n)
    assert(id and #id==8 and i>=1 and i<=n and n<=math.ceil(X.limit/X.chunk)
        and #s<=X.chunk and (i==n or #s==X.chunk) and checksum(s)==hash,"Повреждена часть")
    assert(not bag.id or bag.id==id and bag.n==n,"Другой пакет")
    assert(not bag[i] or bag[i]==s,"Конфликт части")
    bag.id,bag.n,bag[i]=id,n,s
    local missing={}
    for j=1,n do if not bag[j] then missing[#missing+1]=j end end
    if #missing>0 then return nil,id.." • "..(n-#missing).."/"..n.." • нужны "..table.concat(missing,", ") end
    local full=table.concat(bag,"",1,n)
    assert(checksum(full)==id,"Повреждён пакет")
    return full
end
X.Encode,X.Decode=encode,decode
