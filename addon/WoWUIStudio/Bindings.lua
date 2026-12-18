local w=WoWUIStudio
local G,copy=w.GameData,w.Model.copy
local B,live={},{}
w.Bindings=B

local function identity(v) return v end
local converters={
    Identity={run=identity},
    NumberText={from="number",to="string",precision=0,prefix="",suffix="",
        run=function(v,c) return c.prefix..string.format("%."..c.precision.."f",v)..c.suffix end},
    BooleanText={from="boolean",to="string",yes="Да",no="Нет",
        run=function(v,c) return v and c.yes or c.no end},
    BooleanColor={from="boolean",to="color",yes={1,1,1,1},no={.4,.4,.4,1},
        run=function(v,c) return v and c.yes or c.no end},
    NumberColor={from="number",to="color",threshold=50,yes={1,1,1,1},no={1,.2,.1,1},
        run=function(v,c) return v>=c.threshold and c.yes or c.no end}
}
function B.Options(from,to)
    local list={}
    for key,c in pairs(converters) do
        if key=="Identity" and from==to or c.from==from and c.to==to then list[#list+1]=key end
    end
    table.sort(list)
    return list
end
function B.Default(key)
    local t={type=key}
    for name,value in pairs(converters[key]) do
        if name~="run" and name~="from" and name~="to" then t[name]=copy(value) end
    end
    return t
end
local function shape(t,defaults)
    if type(t)~= "table" then return false end
    for k in pairs(t) do if defaults[k]==nil then return false end end
    for k,v in pairs(defaults) do
        local x=t[k]
        if type(v)~=type(x) then return false end
        if type(v)=="string" and #x>96 then return false end
        if type(v)=="number" and not (math.abs(x)<=1e12) then return false end
        if type(v)=="table" then
            if not shape(x,v) then return false end
            for _,n in ipairs(x) do if n<0 or n>1 then return false end end
        end
    end
    return true
end
function B.Validate(kind,key,b,strict)
    local spec=w.Components.GetType(kind)
    local target=spec and spec.fields[key]
    if not target or not target.bind then return nil,"Недоступное поле" end
    if type(b)~="table" then return nil,"Формат связи" end
    for k in pairs(b) do
        if k~="source" and k~="params" and k~="converter" then return nil,"Лишнее поле" end
    end
    local id,err=G.Normalize(b.source,b.params)
    if not id then return nil,err end
    if strict and b.params.spellId then
        local ok,name=pcall(GetSpellInfo,b.params.spellId)
        if not ok or not name then return nil,"Неизвестный Spell ID" end
    end
    local c=b.converter
    if type(c)=="table" then
        for _,name in ipairs(B.Options(G.GetDefinition(b.source).type,target.type)) do
            if c.type==name and shape(c,B.Default(name)) and
                (not c.precision or c.precision%1==0 and c.precision>=0 and c.precision<=3) then return true end
        end
    end
    return nil,"Проверьте тип и параметры преобразования"
end
function B.Convert(c,value)
    local spec=assert(converters[c.type])
    assert(shape(c,B.Default(c.type)) and type(value)==spec.from,"invalid converter")
    return spec.run(value,c)
end
local function same(a,b)
    if type(a)~="table" then return a==b end
    for i=1,4 do if a[i]~=b[i] then return false end end
    return true
end
local function render(s)
    if not live[s.id] or s.blocked then return end
    local p=s.props
    local nextValues=copy(p)
    for k,row in pairs(s.rows) do
        row.status=row.state
        if row.state=="Active" then nextValues[k]=row.value end
    end
    for k,v in pairs(s.overrides) do nextValues[k]=v end
    if s.kind=="ProgressBar" then
        if nextValues.min>=nextValues.max then
            for _,k in ipairs({"min","max","value"}) do
                nextValues[k]=p[k]
                if s.rows[k] then s.rows[k].status="Error" end
            end
        else
            nextValues.value=math.max(nextValues.min,math.min(nextValues.max,nextValues.value))
        end
    end
    local dirty=s.retry or {}
    s.retry=nil
    for k,v in pairs(nextValues) do if not same(v,s.last[k]) then dirty[k]=true end end
    if not next(dirty) then return end
    local ok,err=pcall(s.apply,s.view,nextValues,dirty)
    if ok then s.last=nextValues
    else s.blocked,s.retry=tostring(err),dirty end
end
function B.Restore()
    if InCombatLockdown() then return end
    for _,s in pairs(live) do
        if s.blocked then s.blocked=nil render(s) end
    end
end
function B.Attach(c,instance)
    local spec=w.Components.GetType(c.type)
    if not spec.apply then return end
    local s={id=c.id,kind=c.type,props=c.properties,last=c.properties,rows={},overrides={},view=instance.view,apply=spec.apply}
    live[c.id]=s
    local function flush() render(s) end
    for k,b in pairs(type(c.bindings)=="table" and c.bindings or {}) do
        local row={state="Error"}
        s.rows[k]=row
        if B.Validate(c.type,k,b) then
            local conv=b.converter
            row.token=G.Subscribe(b.source,b.params,function(v,state)
                row.state=state
                if state=="Active" then
                    local ok,value=pcall(converters[conv.type].run,v,conv)
                    if ok and (type(value)~="string" or #value<=256) then row.value=value
                    else row.state="Error" end
                end
            end,flush)
        end
    end
    flush()
end
function B.Detach(id)
    local s=live[id]
    if not s then return end
    live[id]=nil
    for _,row in pairs(s.rows) do if row.token then G.Unsubscribe(row.token) end end
    -- A disabled instance can be re-enabled without another OnInit.
    if s.apply then pcall(s.apply,s.view,s.props,s.props) end
end
function B.HasRange(id)
    local s=live[id]
    return s and (s.rows.min or s.rows.max or s.rows.value)
end
function B.Status(id,key)
    local s=live[id]
    if not s then return "Inactive" end
    local r=s.rows[key]
    local value=s.last[key]
    return s.blocked and "Error" or r and r.status or s.overrides[key]~=nil and "Graph" or "Static",
        type(value)=="table" and copy(value) or value,s.blocked
end
function B.Describe(v)
    if type(v)=="table" then return table.concat(v,",") end
    return tostring(v)
end

-- Both writers feed one renderer. Failed native calls retain the last good override.
function B.Override(id,values)
    local s=assert(live[id],"Unavailable "..id)
    assert(not s.blocked,s.blocked)
    local previous=copy(s.overrides)
    local candidate=copy(s.last)
    local spec=w.Components.GetType(s.kind)
    for k,v in pairs(values) do
        assert(spec.fields[k] and spec.fields[k].bind,"forbidden field")
        candidate[k]=v
    end
    assert(spec.validate(candidate))
    for k,v in pairs(values) do s.overrides[k]=v end
    render(s)
    if s.blocked then
        s.overrides=previous
        error(s.blocked)
    end
end
function B.Release(id,fields)
    local s=live[id]
    if not s then return end
    for k in pairs(fields) do s.overrides[k]=nil end
    render(s)
end
