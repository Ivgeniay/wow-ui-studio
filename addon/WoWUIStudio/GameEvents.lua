local w=WoWUIStudio
local G,S=w.Graph,w.State
local E={parsed=0,rejected=0,scans=0,petScans=0,petHits=0,damage=0,refs=0,unknown=0}
w.GameEvents=E
local X,N,B,T="Exec","Number","Boolean","String"
local listeners,frame,current,baseline={},nil,nil,nil
local log="COMBAT_LOG_EVENT_UNFILTERED"
local kinds={SWING_DAMAGE="Damage",RANGE_DAMAGE="Damage",SPELL_DAMAGE="Damage",
    SPELL_PERIODIC_DAMAGE="Damage",SPELL_HEAL="Heal",SPELL_PERIODIC_HEAL="Heal",
    SPELL_RESURRECT="ResurrectionOffer",SPELL_CAST_SUCCESS="SpellCast",
    SPELL_AURA_APPLIED="AuraApplied",SPELL_AURA_REMOVED="AuraRemoved"}
local function emit(kind,payload)
    for _,send in ipairs(listeners[kind] or {}) do send(payload) end
end
local function stringOK(s) return G.types.String.check(s) and s~="" end
local function number(n) return G.types.Number.check(n) and n>=0 end
local member={version=1,name="GroupMember",fields={}}
S.builtins.GroupMember=member
for _,k in ipairs({"Guid","Name","Class","UnitToken"}) do member.fields[k]={version=1,name=k,type=T} end
local members="List<GroupMember>"
-- Optional unit tokens must never invalidate a snapshot of players.
local function guid(unit)
    local ok,id=pcall(UnitGUID,unit)
    if ok and stringOK(id) then return id end
end
local function indexPets(group)
    E.petScans=E.petScans+1
    group.pets={}
    for _,m in ipairs(group.list) do
        local token=m.UnitToken:gsub("(%d+)$","pet%1")
        if token=="player" then token="pet" end
        local id=guid(token)
        if id and not group.byId[id] then
            if group.pets[id]~=nil then group.pets[id]=false
            else group.pets[id]={owner=m,token=token} end
        end
    end
end
local function credit(p,put)
    local src=p.SourceGuid
    local known=p.SourceIsGroupMemberAvailable
    local direct=known and p.SourceIsGroupMember
    local owner=direct and current.byId[src]
    if known and not direct then
        local pair=current.pets[src]
        -- Always check the local pet, even if UNIT_PET was missed.
        local own=guid("pet")==src
        if own and pair~=false and (not pair or pair.token=="pet") then
            owner=current.byId[guid("player")]
            if owner and owner.UnitToken~="player" then owner=nil end
        elseif pair and pair.token~="pet" and not own and guid(pair.token)==src
            and guid(pair.owner.UnitToken)==pair.owner.Guid then
            owner=pair.owner
        end
    end
    local name
    if direct then name=p.SourceName
    elseif owner and owner.Name~=owner.Guid then name=owner.Name end
    put("CreditGuid",owner and owner.Guid,owner)
    put("CreditName",name,name)
    put("CreditIsGroupMember",not not owner,known)
    put("CreditFromPet",not direct,owner)
    E.damage=E.damage+1
    if p.CreditFromPet then E.petHits=E.petHits+1 end
    E.lastDamage=p
end
local function scan()
    E.scans=E.scans+1
    local raid=GetNumRaidMembers and GetNumRaidMembers() or 0
    local count=raid>0 and raid or GetNumPartyMembers()
    assert(number(count) and count%1==0 and count<=(raid>0 and 40 or 4))
    local nextGroup={byId={},list={}}
    local function add(unit)
        local id=UnitGUID(unit)
        assert(stringOK(id))
        if nextGroup.byId[id] then return end
        local name=UnitName(unit)
        if not stringOK(name) then name=id end
        local class=UnitClass and UnitClass(unit)
        local m={Guid=id,Name=name,Class=stringOK(class) and class or "",UnitToken=unit}
        nextGroup.byId[id]=m
        table.insert(nextGroup.list,m)
    end
    add("player")
    for i=1,count do add((raid>0 and "raid" or "party")..i) end
    assert(#nextGroup.list==(raid>0 and count or count+1))
    indexPets(nextGroup)
    return nextGroup
end
local function refresh()
    local ok,nextGroup=pcall(scan)
    if not ok then
        if current then emit("GroupAvailability",{value=false}) end
        current=nil
        return
    end
    if not current then emit("GroupAvailability",{value=true}) end
    local old=baseline
    current,baseline=nextGroup,nextGroup
    if not old then return end
    local a,b=#old.list,#current.list
    local changed=a~=b
    for id in pairs(old.byId) do if not current.byId[id] then changed=true end end
    if changed then
        emit("GroupChanged",{oldCount=a,newCount=b,countChanged=a~=b,previous=old.list,value=current.list})
    end
end
local common={Kind=T,Subevent=T,Timestamp=N,SourceGuid=T,SourceName=T,DestGuid=T,DestName=T,
    SourceIsGroupMember=B,SpellID="SpellID",SpellName=T}
local function parse(kind,stamp,sub,src,name,flags,dest,target,dflags,...)
    assert(number(stamp) and (flags==nil or number(flags)) and (dflags==nil or number(dflags)),"header")
    local p={Kind=kind,Subevent=sub,Timestamp=stamp}
    local function put(k,v,ok)
        p[k.."Available"]=not not ok
        if ok then p[k]=v end
    end
    put("SourceGuid",src,stringOK(src))
    put("SourceName",name,stringOK(name))
    put("DestGuid",dest,stringOK(dest))
    put("DestName",target,stringOK(target))
    put("SourceIsGroupMember",current and current.byId[src]~=nil,current and p.SourceGuidAvailable)
    if not p.SourceIsGroupMemberAvailable then E.unknown=E.unknown+1 end
    local swing=sub=="SWING_DAMAGE"
    local id,title=...
    put("SpellID",id,not swing and G.types.SpellID.check(id))
    put("SpellName",title,not swing and stringOK(title))
    if kind=="Damage" or kind=="Heal" then
        local offset=swing and 1 or 4
        local amount,extra=select(offset,...)
        assert(number(amount),"amount")
        p.Amount,p.AmountAvailable=amount,true
        local heal=kind=="Heal"
        local crit=select(offset+(heal and 3 or 6),...)
        put("Critical",crit, type(crit)=="boolean")
        if heal then
            local ok=number(extra) and extra<=amount
            put("Overhealing",extra,ok)
            put("EffectiveAmount",ok and amount-extra,ok)
        else
            credit(p,put)
            put("Overkill",extra==-1 and 0 or extra,number(extra) or extra==-1)
        end
    end
    return p
end
local function onEvent(_,event,stamp,sub,...)
    if event~=log then
        if event=="UNIT_PET" and current then indexPets(current) return end
        if event~="UNIT_NAME_UPDATE" or type(stamp)=="string" and
            (stamp=="player" or stamp:match("^party%d+$") or stamp:match("^raid%d+$")) then refresh() end
        return
    end
    local kind=kinds[sub]
    if type(sub)~="string" then
        E.rejected,E.last=E.rejected+1,"Unavailable subevent"
        return
    end
    if not listeners[kind] then return end
    local ok,p=pcall(parse,kind,stamp,sub,...)
    if not ok then
        E.rejected=E.rejected+1
        E.last=(tostring(sub).." "..tostring(p)):sub(1,128)
        return
    end
    E.parsed=E.parsed+1
    E.recent=p
    emit(kind,p)
end
local function register(event)
    local ok,result=pcall(frame.RegisterEvent,frame,event)
    if not ok or result==false then E.missing=event end
end
local combatRefs=0
function E.Acquire(combat)
    if not frame then frame=CreateFrame("Frame") end
    if E.refs==0 then
        frame:SetScript("OnEvent",onEvent)
        for _,e in ipairs({"PLAYER_ENTERING_WORLD","PARTY_MEMBERS_CHANGED","RAID_ROSTER_UPDATE","UNIT_NAME_UPDATE","UNIT_PET"}) do register(e) end
        refresh()
    end
    E.refs=E.refs+1
    if combat then
        if combatRefs==0 then register(log) end
        combatRefs=combatRefs+1
    end
    return function()
        E.refs=E.refs-1
        if combat then
            combatRefs=combatRefs-1
            if combatRefs==0 and frame.UnregisterEvent then frame:UnregisterEvent(log) end
        end
        if E.refs==0 then
            frame:UnregisterAllEvents()
            frame:SetScript("OnEvent",nil)
            current,baseline,E.recent,E.lastDamage=nil,nil,nil,nil
        end
    end
end
function E.Report()
    local p=E.recent
    local last=p and p.Subevent.." "..(p.SourceGuid or "?").." → "..(p.DestGuid or "?").." "..tostring(p.Amount or "") or ""
    local d=E.lastDamage
    local damage=("Damage=%d petMatched=%d pet=%s"):format(E.damage,E.petHits,current and guid("pet") or "?")
    if d then
        damage=damage.." "..d.Subevent.." "..(d.SourceGuid or "?").." → "..(d.CreditGuid or "-")
            .." +"..d.Amount.." "..(d.CreditFromPet and "pet" or d.CreditGuid and "direct"
            or d.CreditIsGroupMemberAvailable and "unmatched" or "unknown")
    end
    return ("Roster=%s CLEU=%s parsed=%d rejected=%d membership?=%d %s %s"):format(
        current and #current.list or "Unavailable",combatRefs>0 and "listening" or "off",E.parsed,E.rejected,E.unknown,
        E.missing and "Unavailable "..E.missing or "",E.last or "").."\n"..last.."\n"..damage
end
local function event(kind,ports)
    local outputs={exec=X}
    for k,t in pairs(ports) do
        outputs[k]=t
        if kind~="GroupAvailability" and kind~="GroupChanged" and not (k=="Kind" or k=="Subevent" or k=="Timestamp") then outputs[k.."Available"]=B end
    end
    local key="On."..kind
    -- Group snapshots use a registered generic descriptor at resolution time.
    G.Register(key,{category="Events",stream=true,resolve=function(d) d.outputs=outputs end,
        subscribe=function(_,send)
            local stop=E.Acquire(kind~="GroupChanged" and kind~="GroupAvailability")
            local list=listeners[kind] or {}
            listeners[kind]=list
            table.insert(list,send)
            return function()
                for j,v in ipairs(list) do if v==send then table.remove(list,j) break end end
                if #list==0 then listeners[kind]=nil end
                stop()
            end
        end})
end
event("GroupAvailability",{value=B})
event("GroupChanged",{oldCount=N,newCount=N,countChanged=B,previous=members,value=members})
for _,kind in ipairs({"Damage","Heal","ResurrectionOffer","SpellCast","AuraApplied","AuraRemoved"}) do
    local ports=w.Model.copy(common)
    if kind=="Damage" or kind=="Heal" then
        ports.Amount,ports.Critical=N,B
        if kind=="Damage" then
            ports.Overkill=N
            ports.CreditGuid,ports.CreditName=T,T
            ports.CreditIsGroupMember,ports.CreditFromPet=B,B
        else ports.Overhealing,ports.EffectiveAmount=N,N end
    end
    event(kind,ports)
end
for key,t in pairs({Count=N,Members=members,ContainsGuid=B}) do
    G.Register("Group."..key,{category="Group",roster=true,resolve=function(d)
        if key=="ContainsGuid" then d.inputs.guid=T end
        d.outputs={available=B,status=T,value=t}
    end,evaluate=function(get)
        if not current then return {available=false,status="Unavailable"} end
        local v
        if key=="Count" then v=#current.list
        elseif key=="Members" then v=current.list
        else v=current.byId[get("guid")]~=nil end
        return {available=true,status="Active",value=v}
    end})
end
for key,active in pairs({CombatStarted=true,CombatEnded=false}) do
    G.Register("On."..key,{category="Events",outputs={exec=X,value=B},subscribe=function(_,emit)
        local token=assert(w.GameData.Subscribe("Player.InCombat",{},function() end))
        token.transition=function(value) if value==active then emit({value=value}) end end
        return function() w.GameData.Unsubscribe(token) end
    end})
end
