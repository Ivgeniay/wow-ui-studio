local w=WoWUIStudio
local M,S,L,T=w.Model,w.State,w.Layout,w.Templates
local V,active,dirty={limit=32},{},{}
w.Views=V

-- A slot consists exclusively of ordinary pooled Transform carriers and visuals.
local function destroy(v)
    for j=#v.slots,1,-1 do
        local slot=v.slots[j]
        for i=#slot.parts,1,-1 do
            local instance=slot.parts[i]
            if instance.OnDisable then instance:OnDisable() end
            if instance.OnDestroy then instance:OnDestroy() end
        end
    end
    v.slots={}
end
local function reserve(v,plan,count)
    for i=1,count do
        local slot={parts={},visuals={}}
        v.slots[i]=slot
        local objects={}
        for _,o in ipairs(plan.order) do
            local parent=objects[o.parentId]
            if o.enabled and (not o.parentId or parent) then
                local owner={groupAlpha=o.groupAlpha,slot=plan.managed[o.id],shapeCap=plan.shapeCap,viewId=v.owner.id}
                objects[o.id]=owner
                if not parent then
                    parent={frame=v.clip.content,rect=v.owner.rect}
                    owner.slot={layout=v.props,index=i}
                    slot.root=owner
                end
                for _,c in ipairs(o.components) do
                    if c.enabled and c.type~="Layout" then
                        local spec=w.Components.GetType(c.type)
                        local instance=spec.create({owner=owner,parent=parent,row=true},c)
                        table.insert(slot.parts,instance)
                        instance:OnInit()
                        instance:OnEnable()
                        if c.row then
                            table.insert(slot.visuals,{id=c.id,def=c,view=instance.view,apply=spec.apply})
                        end
                    end
                end
            end
        end
        if slot.root then slot.root.slotHidden=true w.UpdateAlpha(slot.root) end
    end
end
local function effective(c,context)
    local p=M.copy(c.properties)
    for key,b in pairs(c.row) do
        local source,id=b.source:match("^(%w+)%.(.+)$")
        local value=context[source or b.source]
        if id then value=value[id] end
        assert(value~=nil,"Нет поля "..b.source)
        if key=="text" then
            if type(value)=="number" then value=string.format("%."..(b.precision or 0).."f",value) end
            p.text=(b.prefix or "")..value..(b.suffix or "")
        elseif key=="color" or key=="fillColor" then
            if value==true or type(value)=="number" and value>=(b.threshold or 0) then
                p[key]=b.color or {1,.7,.1,1}
            end
        else p[key]=value end
    end
    if c.type=="ProgressBar" then
        if p.max<=p.min then p.min,p.max,p.value=0,1,0 end
        p.value=math.min(p.max,math.max(p.min,p.value))
    end
    return p
end
local function sameField(a,b)
    if type(a)~="table" or type(b)~="table" then return a==b end
    -- RGBA is the only compound row output. Avoid repainting every strip on scroll.
    for i=1,4 do if a[i]~=b[i] then return false end end
    return true
end
local function render(v)
    local list=v.list or {}
    local n,cap=#list,#v.slots
    v.offset=math.max(0,math.min(v.offset,n-cap))
    for j,slot in ipairs(v.slots) do
        local i=j+v.offset
        local ctx
        if i<=n then
            ctx={Item=list[i],Index=i,Count=n,Key=v.keys[i],FirstItem=list[1]}
        end
        slot.context=ctx
        for _,a in ipairs(slot.visuals) do
            local p=ctx and effective(a.def,ctx) or a.def.properties
            local changed={}
            for key in pairs(a.def.row) do
                if not a.last or not sameField(a.last[key],p[key]) then changed[key]=true end
            end
            if a.def.type=="ProgressBar" and (changed.min or changed.max or changed.value) then
                changed.min,changed.max,changed.value=true,true,true
            end
            if next(changed) then a.apply(a.view,p,changed) end
            a.last=ctx and p or nil
        end
        if slot.root then slot.root.slotHidden=not ctx w.UpdateAlpha(slot.root) end
    end
    v.clip.label:SetText(n>cap and (v.offset+1).."-"..(v.offset+cap).."/"..n or "")
    v.draws=v.draws+1
end
local function accept(v,list,version)
    local seen,keys={},{}
    local field=v.props.key
    for i,item in ipairs(list) do
        local key=i
        if field~="Index" then key=type(item)=="table" and item[field] end
        assert((type(key)=="string" and key:find("%S")) or w.Graph.types.Number.check(key),"Key ["..i.."]")
        assert(not seen[key],"Key "..tostring(key).." ["..tostring(seen[key])..", "..i.."]")
        seen[key],keys[i]=i,key
    end
    assert(S.Check(v.data,"List<"..v.kind..">",list),"List<"..v.kind.."> • неверный снимок")
    v.list,v.keys,v.version,v.error=list,keys,version,nil
    render(v)
end
local function safe(v,fn,...)
    local ok,err=pcall(fn,v,...)
    if not ok then v.error="STALE • "..tostring(err) end
    return ok,err
end
function V.Submit(id,list)
    local v=active[id]
    if not v or not v.ready or v.props.variable~="" or w.Editor.open then return end
    local ok,err=pcall(function()
        local snapshot={}
        for i,item in pairs(list) do snapshot[i]=M.copy(item) end
        dirty[v]=snapshot
    end)
    if not ok then dirty[v]=nil v.error="STALE • "..tostring(err) end
end
function V.Flush()
    for v,pending in pairs(dirty) do
        dirty[v]=nil
        if pending==true then safe(v,accept,S.Read(v.scene,v.props.variable))
        else safe(v,accept,pending,v.version+1) end
    end
end
function V.Scroll(id,delta)
    local v=active[id]
    if not v or not v.ready or v.props.overflow~="Scroll" or not v.list or #v.list<=#v.slots then return end
    v.offset=v.offset-delta
    safe(v,render)
end
local function reset(v)
    if v.stop then v.stop() v.stop,v.listener=nil,nil end
    dirty[v],v.list,v.keys,v.offset,v.version,v.error=nil,nil,nil,0,0,nil
    if v.ready then safe(v,render) end
end
function V.Release(id)
    local v=active[id]
    if v and v.props.variable=="" then reset(v) end
end
function V.Pause()
    for _,v in pairs(active) do reset(v) end
end
local function detach(v)
    reset(v)
    v.ready=nil
    destroy(v)
    if v.clip then
        v.clip:SetScript("OnMouseWheel",nil)
        v.clip:EnableMouseWheel(false)
        v.clip:Hide()
    end
end
function V.Create(ctx,c)
    local v={id=c.id,owner=ctx.owner,scene=ctx.sceneId,props=c.properties,slots={},offset=0,draws=0,version=0}
    function v:OnEnable() active[c.id]=self end
    function v:OnDisable()
        active[c.id]=nil
        detach(self)
        self.data=nil
    end
    return v
end
local function prepare(v,idx)
    local p,r=v.props,v.owner.rect
    local t=idx.project.templates[p.templateId]
    if not t then v.error="Выберите шаблон" return end
    if not v.ready or v.rect~=r or v.pixelScale~=UIParent:GetEffectiveScale() or v.generation~=t.generation then
        local old,version,offset=v.list,v.version,v.offset
        detach(v)
        local plan=T.plan(idx.project,t)
        local count=T.measure(plan,r,p)
        local f=v.owner.frame
        local clip=f.wuisClip
        if not clip then
            clip=CreateFrame("ScrollFrame",nil,f)
            f.wuisClip=clip
            clip:SetAllPoints(f)
            clip.content=CreateFrame("Frame",nil,clip)
            clip:SetScrollChild(clip.content)
            local badge=CreateFrame("Frame",nil,clip)
            badge:SetAllPoints(clip)
            badge:SetFrameLevel(clip:GetFrameLevel()+80)
            badge:EnableMouse(false)
            clip.label=badge:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
            clip.label:SetPoint("BOTTOMRIGHT",clip,"BOTTOMRIGHT",-2,2)
        end
        v.clip=clip
        clip:SetAlpha(v.owner.passAlpha or 1)
        clip.content:SetWidth(r.extentX/r.native)
        clip.content:SetHeight(r.extentY/r.native)
        reserve(v,plan,count)
        v.pixelScale=UIParent:GetEffectiveScale()
        clip:UpdateScrollChildRect()
        clip:EnableMouseWheel(p.overflow=="Scroll")
        clip:SetScript("OnMouseWheel",function(_,d) if active[v.id]==v and not w.Runtime.Hidden(v.owner.sceneId) then V.Scroll(v.id,d) end end)
        clip:Show()
        v.rect,v.generation,v.ready,v.kind,v.data=r,t.generation,true,t.itemType,{records=idx.project.records}
        v.offset=offset
        if old and not w.Editor.open and p.variable=="" then
            accept(v,old,version)
        end
    end
    if not w.Editor.open and p.variable~="" and not v.stop then
        local listener
        listener=function() if v.listener==listener then dirty[v]=true end end
        v.listener=listener
        v.stop=S.Listen(v.scene,p.variable,listener)
        dirty[v]=true
    end
end
function V.Sync(idx)
    if InCombatLockdown() then return end
    for _,v in pairs(active) do
        local ok,err=pcall(prepare,v,idx)
        if not ok then detach(v) v.error=tostring(err) end
    end
    V.Flush()
end
local function preview(v,n)
    if not w.Editor.open or not v or not v.ready then return nil,v and v.error or "Загрузите View" end
    local list={}
    for i=1,n do
        local function sample(kind)
            if kind=="Number" then return 100/i end
            if kind=="Boolean" then return i%2==1 end
            if kind=="String" then return ({"Лис","Длинное имя — пример","Мир"})[i] end
            local value=S.Default(v.data,kind)
            local r=S.Record(v.data,kind)
            if r then for k,f in pairs(r.fields) do value[k]=sample(f.type) end end
            return value
        end
        list[i]=sample(v.kind)
    end
    return safe(v,accept,list,0)
end
function V.Preview(id,n) return preview(active[id],n) end
function V.Inspect(id)
    local v=active[id]
    if not v then return end
    local rows={}
    for i,s in ipairs(v.slots) do
        if s.context then
            local values={}
            for _,a in ipairs(s.visuals) do values[a.id]=effective(a.def,s.context) end
            local context={}
            for k,value in pairs(s.context) do context[k]=M.copy(value) end
            rows[i]={context=context,values=values}
        end
    end
    return {rows=rows,capacity=#v.slots,offset=v.offset,draws=v.draws,version=v.version,count=v.list and #v.list,
        pending=dirty[v]~=nil,subscribed=v.stop~=nil,error=v.error}
end
function V.Stats()
    local stats={views=0,contexts=0,references=0,subscriptions=0,pending=0,slots=0}
    for _,v in pairs(active) do
        stats.views=stats.views+1
        stats.slots=stats.slots+#v.slots
        if dirty[v] then stats.pending=stats.pending+1 end
        if v.stop then stats.subscriptions=stats.subscriptions+1 end
        stats.references=stats.references+(v.list and #v.list or 0)
        for _,s in ipairs(v.slots) do if s.context then stats.contexts=stats.contexts+1 end end
    end
    return stats
end
function V.Report(object)
    local lines={}
    for id,v in pairs(active) do
        if object=="" or object==v.owner.id or object==id then
            local keys={}
            for _,s in ipairs(v.slots) do if s.context then table.insert(keys,tostring(s.context.Key)) end end
            local source=v.props.variable
            local _,writer=w.GraphRuntime.Free(id,"Items")
            table.insert(lines,("%s/%s template=%s type=%s source=%s owner=%s version=%d count=%s range=%d..%d keys=%s active/free=%d/%d subscriptions=%d draws=%d pending=%s geometry=%s %s"):format(
                v.owner.id,id,v.props.templateId,tostring(v.kind),source=="" and "Graph" or source,writer and writer:gsub("^owner ","") or (v.stop and "Scene" or "-"),
                v.version,v.list and #v.list or "unavailable",#keys>0 and v.offset+1 or 0,v.offset+#keys,table.concat(keys,","),
                #keys,#v.slots-#keys,v.stop and 1 or 0,v.draws,tostring(dirty[v]~=nil),InCombatLockdown() and "locked" or v.ready and "ready" or "unavailable",v.error or ""))
        end
    end
    return #lines>0 and table.concat(lines,"\n") or "Нет активных CollectionView"
end

-- The preview has no state cell, graph, event or persistent ID.
local sample
function V.StopSample()
    if sample then
        if not InCombatLockdown() then detach(sample) sample=nil end
    end
end
function V.Sample(t,data,frame,n)
    V.StopSample()
    local plan=T.plan(data,t)
    local r=L.solve(w.Viewport(),plan.root.components[1].properties)
    local p=M.component("preview","CollectionView",{templateId=t.id,size=r.extentY}).properties
    frame:SetWidth(r.extentX)
    frame:SetHeight(r.extentY*n)
    local owner={frame=frame,rect=L.viewport(r.extentX,r.extentY*n)}
    owner.rect.extentX,owner.rect.extentY=r.extentX,r.extentY*n
    sample={owner=owner,props=p,slots={},version=0,offset=0,draws=0}
    prepare(sample,{project={nextId=data.nextId,records=data.records,templates={[t.id]=t}}})
    local ok,err=preview(sample,n)
    assert(ok,err)
end

-- Both operations affect only prepared, active UI. Layout keeps the reserved rectangle.
function V.ScrollTo(id,index)
    local v=assert(active[id],"View inactive")
    assert(v.ready and v.props.overflow=="Scroll","View • нужен Scroll")
    if dirty[v] then V.Flush() end
    v.offset=math.max(0,math.floor(index)-1)
    assert(safe(v,render))
end
local function action(key,component,field,kind,default,apply)
    w.Graph.Register(key,{category="UI",inputs={enter="Exec",value=kind},outputs={next="Exec"},
        fields={target={type="ComponentRef",component=component},value={type=kind,default=default}},
        literal={value=true},writes={field},panel=true,
        run=function(_,get,p)
            apply(p.target,get("value"))
            return "next"
        end})
end
action("UI.Visible","Transform","Visible","Boolean",true,w.SetVisible)
action("UI.ScrollTo","CollectionView","Scroll","Number",1,V.ScrollTo)
