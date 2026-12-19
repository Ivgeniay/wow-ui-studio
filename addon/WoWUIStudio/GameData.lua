-- No project, view or editor dependencies. Sample once per logical batch.
local G,defs,observations={},{},{}
WoWUIStudio.GameData=G
local copy=WoWUIStudio.Model.copy
local units={type="enum",choices={"player","target","pet"},required=true}
local spell={type="number",integer=true,min=1,max=2147483647,required=true}
local function finite(n) return type(n)=="number" and n>-math.huge and n<math.huge end
local categories={Unit="Юнит",Player="Игрок",Target="Цель",Spell="Заклинание",Aura="Эффект"}
local function define(key,label,kind,params,events,read,period)
    local category=key:match("^%w+")
    local d={key=key,label=label,type=kind,category=category,categoryLabel=categories[category],params=params,events={},period=period,
        description=label.." • "..kind.." • "..key}
    for event in ("PLAYER_ENTERING_WORLD "..events):gmatch("%S+") do d.events[event]=true end
    defs[key]={metadata=d,read=read}
end
function G.GetDefinition(key) if defs[key] then return copy(defs[key].metadata) end end
function G.List()
    local list={}
    for key in pairs(defs) do list[#list+1]=G.GetDefinition(key) end
    table.sort(list,function(a,b) return a.key<b.key end)
    return list
end
function G.Normalize(key,params)
    local d=defs[key]
    if not d or type(params)~="table" then return nil,"Источник или параметры" end
    local schema=d.metadata.params
    local parts={}
    for name in pairs(params) do if not schema[name] then return nil,"Лишний параметр" end end
    for name,s in pairs(schema) do
        local v,ok=params[name]
        if s.choices then
            for _,choice in ipairs(s.choices) do if v==choice then ok=true end end
        else
            ok=finite(v) and v%1==0 and v>=s.min and v<=s.max
        end
        if not ok then return nil,"Проверьте "..name end
        parts[#parts+1]=name.."="..tostring(v)
    end
    table.sort(parts)
    return key.."|"..table.concat(parts,"&")
end

local function boolean(flag)
    return flag==true or flag==1
end
local function exists(u) return boolean(UnitExists(u)) end
define("Unit.Exists","Существует","boolean",{unit=units},"",function(p) return exists(p.unit) end)
define("Unit.Name","Имя","string",{unit=units},"UNIT_NAME_UPDATE",function(p) return UnitName(p.unit) end)
define("Player.InCombat","В бою","boolean",{},"PLAYER_REGEN_ENABLED PLAYER_REGEN_DISABLED",
    function() return boolean(UnitAffectingCombat("player")) end)
define("Target.IsHostile","Враждебная цель","boolean",{},"UNIT_FACTION",function()
    if exists("target") then return boolean(UnitIsEnemy("player","target")) end
end)

local powers="UNIT_DISPLAYPOWER"
for _,name in ipairs({"MANA","RAGE","ENERGY","FOCUS","HAPPINESS","RUNIC_POWER"}) do
    powers=powers.." UNIT_"..name.." UNIT_MAX"..name
end
local function resource(group,title,events)
    for field,label in pairs({Current="текущее",Maximum="максимум",Percent="процент"}) do
        define("Unit."..group.."."..field,title.." • "..label,"number",{unit=units},events,function(p,batch)
            local u=p.unit
            local k=u..group
            if not batch[k] then
                local n,m
                if group=="Health" then n,m=UnitHealth(u),UnitHealthMax(u)
                else
                    local t=group=="Mana" and 0 or UnitPowerType(u)
                    if not finite(t) or t<0 then return end
                    n,m=UnitPower(u,t),UnitPowerMax(u,t)
                end
                batch[k]={n,m}
            end
            local n,m=unpack(batch[k],1,2)
            if not finite(n) or not finite(m) or m<=0 or n<0 then return end
            if field=="Percent" then return math.min(100,n/m*100) end
            return field=="Current" and n or m
        end)
    end
end
resource("Health","Здоровье","UNIT_HEALTH UNIT_MAXHEALTH")
resource("Power","Ресурс",powers)
resource("Mana","Мана","UNIT_MANA UNIT_MAXMANA UNIT_DISPLAYPOWER")

for field,label in pairs({Present="Есть эффект",Stacks="Число стаков"}) do
    define("Aura."..field,label,field=="Present" and "boolean" or "number",
        {unit=units,spellId=spell,filter={type="enum",required=true,choices={"buff","debuff"}}},
        "UNIT_AURA SPELLS_CHANGED",function(p,batch)
            if not GetSpellInfo(p.spellId) then return end
            local k=p.unit..p.filter
            if not batch[k] then
                local list={}
                local api=UnitBuff
                if p.filter=="debuff" then api=UnitDebuff end
                for i=1,40 do
                    local name,_,_,count,_,_,_,_,_,_,id=api(p.unit,i)
                    if not name then break end
                    if finite(id) and id>0 then list[id]=count or 0 else list.incomplete=true end
                end
                batch[k]=list
            end
            local n=batch[k][p.spellId]
            if n==nil and batch[k].incomplete then return end
            if field=="Present" then return n~=nil end
            if n==nil then return 0 end
            if finite(n) and n>=0 then return n end
        end)
end
for field,label in pairs({Remaining="Осталось, с",Duration="Длительность, с",Ready="Откат завершён"}) do
    define("Spell.Cooldown."..field,label,field=="Ready" and "boolean" or "number",{spellId=spell},
        "SPELL_UPDATE_COOLDOWN SPELLS_CHANGED",function(p,batch)
            local id=p.spellId
            if not batch[id] then
                local slot=WoWUIStudio.SpellBook.Slot(id)
                if not slot or not GetSpellInfo(id) then return end
                local start,duration,on=GetSpellCooldown(slot,BOOKTYPE_SPELL or "spell")
                if on~=1 or not finite(start) or not finite(duration) or start<0 or duration<0 then return end
                local now=GetTime()
                if not finite(now) then return end
                local left=math.max(0,start+duration-now)
                batch[id]={Remaining=left,Duration=left>0 and duration or 0,Ready=left==0}
            end
            return batch[id][field],batch[id].Remaining>0
        end,.125)
end

local errors,updates,notifications=0,0,0
local function sample(key,p,batch)
    local d=defs[key]
    if p.unit and key~="Unit.Exists" and not exists(p.unit) then return end
    return d.read(p,batch)
end
local function read(key,p,batch)
    updates=updates+1
    local ok,v,timed=pcall(sample,key,p,batch)
    if ok and v=="" then v=nil end
    if ok and v==nil then return nil,"Unavailable" end
    if not ok or type(v)~=defs[key].metadata.type or type(v)=="number" and not finite(v) then
        errors=errors+1
        return nil,"Error"
    end
    return v,"Active",timed
end
function G.Read(key,p)
    if not G.Normalize(key,p) then return nil,"Error" end
    local v,s=read(key,p,{})
    return v,s
end

local frame,elapsed,ticking,dirty=nil,0,false,false
local function notify(token,o)
    notifications=notifications+1
    if not pcall(token.callback,o.value,o.state) then errors=errors+1 end
end
local function update(self,dt)
    elapsed=elapsed+dt
    local tick=elapsed>=.125
    if not tick and not dirty then return end
    dirty=false
    if tick then elapsed=0 end
    local batch,pending,finish={},{},{}
    ticking=false
    for _,o in pairs(observations) do
        if o.dirty or tick and o.timed then
            o.dirty=nil
            local v,s,t=read(o.key,o.params,batch)
            o.timed=t
            if s~=o.state or v~=o.value then
                o.value,o.state=v,s
                pending[#pending+1]=o
            end
        end
        if o.timed then ticking=true end
    end
    if not ticking then self:SetScript("OnUpdate",nil) end
    for _,o in ipairs(pending) do
        for token in pairs(o.listeners) do
            notify(token,o)
            if token.finish then finish[token.finish]=true end
        end
    end
    for fn in pairs(finish) do if not pcall(fn) then errors=errors+1 end end
end
local function invalidate(self,event,unit)
    if event=="SPELLS_CHANGED" then WoWUIStudio.SpellBook.Clear() end
    for _,o in pairs(observations) do
        if o.events[event] and (not unit or not event:match("^UNIT_") or event=="UNIT_PET"
            or unit==o.params.unit or o.key=="Target.IsHostile") then
            if o.key=="Player.InCombat" and (event=="PLAYER_REGEN_DISABLED" or event=="PLAYER_REGEN_ENABLED") then
                for token in pairs(o.listeners) do
                    if token.transition then token.transition(event=="PLAYER_REGEN_DISABLED") end
                end
            end
            o.dirty,dirty=true,true
            self:SetScript("OnUpdate",update)
        end
    end
end
local function sync()
    local events,run={},false
    ticking=false
    for _,o in pairs(observations) do
        for e in pairs(o.events) do events[e]=true end
        if o.timed then ticking=true end
        if o.dirty then run=true end
    end
    dirty=run
    frame:UnregisterAllEvents()
    for e in pairs(events) do if not pcall(frame.RegisterEvent,frame,e) then errors=errors+1 end end
    frame:SetScript("OnEvent",next(events) and invalidate or nil)
    frame:SetScript("OnUpdate",(run or ticking) and update or nil)
end
function G.Subscribe(key,p,callback,finish)
    local id,err=G.Normalize(key,p)
    if not id or type(callback)~="function" then return nil,err or "callback" end
    if not frame then
        if InCombatLockdown() then return nil,"Combat Lockdown" end
        frame=CreateFrame("Frame")
    end
    local o=observations[id]
    if not o then
        o={key=key,params=copy(p),listeners={},events=copy(defs[key].metadata.events)}
        if p.unit=="target" or key=="Target.IsHostile" then o.events.PLAYER_TARGET_CHANGED=true end
        if p.unit=="pet" then o.events.UNIT_PET=true end
        observations[id]=o
        o.value,o.state,o.timed=read(key,p,{})
        sync()
    end
    local token={callback=callback,finish=finish,id=id}
    o.listeners[token]=true
    notify(token,o)
    return token
end
function G.Unsubscribe(token)
    local o=observations[token.id]
    if not o then return end
    o.listeners[token]=nil
    if not next(o.listeners) then observations[token.id]=nil sync() end
end
function G.Stats()
    local n,m=0,0
    for _,o in pairs(observations) do
        n=n+1
        for _ in pairs(o.listeners) do m=m+1 end
    end
    return {subscriptions=m,observations=n,ticker=ticking,errors=errors,updates=updates,notifications=notifications}
end

function G.Snapshot(key,p)
    local o=observations[G.Normalize(key,p)]
    if o then return o.value,o.state end
    return G.Read(key,p)
end
