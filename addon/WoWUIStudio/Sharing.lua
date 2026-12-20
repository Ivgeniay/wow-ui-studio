local w=WoWUIStudio
local P,M,G,S,X,E=w.Project,w.Model,w.Graph,w.State,w.Transfer,w.Editor
local function keys(t) return S.Keys(t) end
local function fields(t,list)
    assert(type(t)=="table","Ожидалась таблица")
    for k in pairs(t) do
        assert(type(k)=="string" and (" "..list.." "):find(" "..k.." ",1,true) and not k:find(" "),"Лишнее поле "..tostring(k))
    end
end
local function needed(t,k)
    return assert(t[k],"Нет зависимости "..tostring(k).." • исправьте ссылку у автора")
end
local function extract(data,id)
    local scene=assert(M.index(data).scenes[id],"Выберите сцену")
    local doc={scene={id=id,name=scene.name,objects=scene.objects,variables=scene.variables},graphs={},records={},templates={}}
    local function collect(t)
        local _,key=S.Parts(t)
        if data.records[key] and not doc.records[key] then
            local r=data.records[key]
            doc.records[key]=r
            for _,f in pairs(r.fields) do collect(f.type) end
        end
    end
    for _,v in pairs(scene.variables) do collect(v.type) end
    for _,o in ipairs(scene.objects) do
        for _,c in ipairs(o.components) do
            local p=c.properties
            if c.type=="Behavior" and p.graphId~="" and not doc.graphs[p.graphId] then
                local g=needed(data.graphs,p.graphId)
                doc.graphs[g.id]=M.copy(g)
                doc.graphs[g.id].view=nil
                for _,v in pairs(g.variables) do collect(v.type) end
                for _,n in ipairs(g.nodes) do if n.config.kind then collect(n.config.kind) end end
            elseif c.type=="CollectionView" and p.templateId~="" then
                local t=needed(data.templates,p.templateId)
                doc.templates[t.id]=t
                collect(t.itemType)
            end
        end
    end
    return doc
end
local function check(doc,notes)
    fields(doc,"scene graphs records templates")
    local s=doc.scene
    fields(s,"id name objects variables")
    assert(s.name:find("%S") and #s.objects<=512 and #keys(doc.graphs)<=64 and #keys(doc.templates)<=64,"Имя или лимит сцены")
    local data={id="transfer",name="",schemaVersion=7,nextId=1e12,scenes={M.copy(s)},
        graphs=doc.graphs,templates=doc.templates,records=doc.records}
    data.scenes[1].enabled=false
    local total=0
    for _,g in pairs(data.graphs) do
        assert(#g.nodes<=G.maxNodes and #g.edges<=G.maxEdges,"Лимит графа")
        total=total+#g.nodes
    end
    assert(total<=2048,"Лимит нод")
    local idx=M.index(data)
    for id in pairs(idx.ids) do
        assert(id~="self" and #id<=128 and id:match("^[%w_%-]+$"),"Недопустимый ID")
    end
    local function note(t) notes[#notes+1]=t end
    local function declarations(values)
        for _,v in pairs(values) do fields(v,"id name type version default") end
    end
    declarations(s.variables)
    for id,r in pairs(data.records) do
        fields(r,"id name fields version")
        assert(not G.types[id] and not S.builtins[id],"Встроенный тип")
        declarations(r.fields)
    end
    local assets={}
    local function resource(p)
        local id=p.sourceType=="path" and p.path or p.sourceType=="spell" and "spell:"..p.spellId or p.assetId
        if assets[id] then return end
        assets[id]=true
        if p.sourceType=="path" then note("Проверьте файл "..id)
        else assert(w.Assets.Resolve(p),"Недоступен ресурс "..id.." • замените у автора") end
    end
    local function objects(list,template)
        for _,o in ipairs(list) do
            fields(o,"id name enabled groupAlpha parentId components")
            for _,c in ipairs(o.components) do
                fields(c,"id enabled type properties bindings"..(template and " row" or ""))
                local p=c.properties
                if c.type=="SecureAction" then
                    for _,key in ipairs(keys(p)) do
                        local a=p[key]
                        note(o.name.." • SecureAction "..key.." "..a.type.." "..(a.text or a.spellId or a.itemId or ""))
                    end
                elseif c.type=="KeyBinding" then
                    note(o.name.." • KeyBinding "..p.key.." "..p.mouseButton)
                    local free,why=w.Runtime.CheckKey(p.key)
                    if not free then note("Конфликт клавиши • "..why) end
                elseif c.type=="Texture" then resource(p) end
            end
        end
    end
    objects(s.objects)
    for _,t in pairs(data.templates) do objects(t.objects,true) end
    local nodes,edges=0,0
    for _,g in pairs(data.graphs) do
        fields(g,"id name generation nodes edges groups variables")
        assert(g.generation>=1 and g.generation%1==0 and g.generation<1e12,"generation")
        declarations(g.variables)
        nodes,edges=nodes+#g.nodes,edges+#g.edges
        assert(nodes<=2048 and edges<=6144,"Лимит нод или связей")
        for _,group in ipairs(g.groups or {}) do fields(group,"id name enabled members") end
        for _,edge in ipairs(g.edges) do fields(edge,"id from out to input") end
        for _,n in ipairs(g.nodes) do
            fields(n,"id type version config position")
            fields(n.position,"x y")
            assert(type(n.position.x)=="number" and type(n.position.y)=="number" and math.abs(n.position.x)<=100000 and math.abs(n.position.y)<=100000,"position")
            local d=needed(G.defs,n.type)
            assert(d.version==n.version,"Версия ноды "..n.type)
            G.ValidateConfig(d,n.config)
            if n.type:match("^Chat%.") then note(g.name.." • "..n.type.." "..(n.config.channel or "")) end
            for key,f in pairs(d.fields) do
                local value=n.config[key]
                if f.type=="AssetID" then resource({sourceType="asset",assetId=value}) end
                if f.type=="ComponentRef" and value~="self" then
                    local c=needed(idx.components,value)
                    assert(not f.component or c.type==f.component,"Тип компонента "..value)
                elseif f.type=="ObjectRef" and value~="self" then needed(idx.objects,value) end
            end
        end
    end
    assert(P.Validate(data))
    for id,g in pairs(data.graphs) do assert(G.Compile(g,data)) w.GraphRuntime.CheckOwners(idx,id) end
    local subset=extract(data,s.id)
    for _,kind in ipairs({"graphs","records","templates"}) do
        for id in pairs(doc[kind]) do assert(subset[kind][id],"Посторонний ресурс "..id) end
    end
    note(("%d объектов • %d графов • %d нод • %d связей • %d шаблонов • %d типов"):format(
        #s.objects,#keys(doc.graphs),nodes,edges,#keys(doc.templates),#keys(doc.records)))
    return idx
end
local function unique(items,name,notes,limit)
    local used={}
    for _,item in pairs(items) do used[item.name]=true end
    local candidate,i=name,1
    while used[candidate] do
        i=i+1
        local base=name
        while #base>limit-8 do base=base:gsub("[^\128-\191][\128-\191]*$","") end
        candidate=base.." ("..i..")"
    end
    if candidate~=name then notes[#notes+1]=name.." → "..candidate end
    return candidate
end
-- Namespaces are disjoint. Only declared references pass through this mapping.
local function merge(data,doc,idx,notes)
    local ids={}
    for _,old in ipairs(keys(idx.ids)) do
        local id
        repeat
            id="ui-"..data.nextId
            data.nextId=data.nextId+1
        until not idx.ids[id]
        ids[old]=id
    end
    local function ref(id)
        if id=="" or id=="self" then return id end
        return needed(ids,id)
    end
    local function kind(t)
        local group,v,k=S.Parts(t)
        if not doc.records[v] then return t end
        return group and group.."<"..(k and k.."," or "")..ref(v)..">" or ref(v)
    end
    local function value(t,x)
        if t=="ObjectRef" or t=="ComponentRef" then
            if x~="self" then needed(t=="ObjectRef" and idx.objects or idx.components,x) end
            return ref(x)
        end
        if doc.records[t] and x then
            local out={}
            for id,f in pairs(doc.records[t].fields) do out[ref(id)]=value(f.type,x[id]) end
            return out
        end
        return x
    end
    local function declarations(vars)
        local out={}
        for id,v in pairs(vars) do
            local item=M.copy(v)
            item.id,item.type=ref(id),kind(v.type)
            if v.default~=nil then item.default=value(v.type,v.default) end
            out[item.id]=item
        end
        return out
    end
    local function objects(list,t)
        local localIds={}
        local function nextRow(id)
            localIds[id]="row-"..t.nextId
            t.nextId=t.nextId+1
        end
        if t then
            for _,o in ipairs(list) do
                nextRow(o.id)
                for _,c in ipairs(o.components) do nextRow(c.id) end
            end
        end
        local function object(id) return t and needed(localIds,id) or ref(id) end
        for _,o in ipairs(list) do
            o.id=object(o.id)
            if o.parentId then o.parentId=object(o.parentId) end
            for _,c in ipairs(o.components) do
                c.id=object(c.id)
                local p=c.properties
                if c.type=="Behavior" then p.graphId=ref(p.graphId)
                elseif c.type=="CollectionView" then
                    p.templateId,p.variable=ref(p.templateId),ref(p.variable)
                    if p.key~="Index" then p.key=ids[p.key] or p.key end
                end
                for _,b in pairs(c.row or {}) do
                    local prefix,id=b.source:match("^(%a+%.)(.+)$")
                    if ids[id] then b.source=prefix..ref(id) end
                end
            end
        end
    end
    for _,id in ipairs(keys(doc.records)) do
        local r=M.copy(doc.records[id])
        r.id,r.fields=ref(id),declarations(r.fields)
        r.name=unique(data.records,r.name,notes,64)
        data.records[r.id]=r
    end
    for _,id in ipairs(keys(doc.templates)) do
        local t=doc.templates[id]
        t.id,t.itemType=ref(id),kind(t.itemType)
        objects(t.objects,t)
        t.name=unique(data.templates,t.name,notes,256)
        data.templates[t.id]=t
    end
    for _,id in ipairs(keys(doc.graphs)) do
        local g=doc.graphs[id]
        g.id,g.variables=ref(id),declarations(g.variables)
        for _,n in ipairs(g.nodes) do
            n.id=ref(n.id)
            local c=n.config
            for key,f in pairs(G.defs[n.type].fields) do
                if key=="kind" then c[key]=kind(c[key])
                elseif key=="var" or f.type=="ObjectRef" or f.type=="ComponentRef" then c[key]=ref(c[key])
                elseif key=="field" and ids[c[key]] then c[key]=ref(c[key]) end
            end
        end
        for _,e in ipairs(g.edges) do e.id,e.from,e.to=ref(e.id),ref(e.from),ref(e.to) end
        for _,group in ipairs(g.groups or {}) do
            group.id=ref(group.id)
            for i,v in ipairs(group.members) do group.members[i]=ref(v) end
        end
        g.name=unique(data.graphs,g.name,notes,256)
        data.graphs[g.id]=g
    end
    local s=doc.scene
    s.id,s.variables,s.enabled,s.pendingReview=ref(s.id),declarations(s.variables),false,true
    s.name=unique(data.scenes,s.name,notes,256)
    objects(s.objects)
    data.scenes[#data.scenes+1]=s
    assert(P.Validate(data))
    for _,g in pairs(doc.graphs) do assert(G.Compile(g,data)) end
    return s
end
local function safe(fn,...)
    local ok,a,b=pcall(fn,...)
    if ok then return a,b end
    return nil,tostring(a)
end
local plans=setmetatable({},{__mode="k"})
local publish=w.Storage.PublishImport
w.Storage.PublishImport=nil
local function export(id)
    assert(not InCombatLockdown(),"Combat Lockdown")
    local doc=extract(P.Get(),id)
    local notes={}
    local idx=check(doc,notes)
    local text=X.Encode(doc)
    merge({schemaVersion=7,nextId=1,id="test",name="",scenes={},graphs={},records={},templates={}},doc,idx,{})
    return text,table.concat(notes,"\n")
end
function P.ExportScene(id) return safe(export,id) end
local function plan(text)
    assert(E.open and not E.template and not InCombatLockdown(),"Только Edit вне боя")
    local doc=X.Decode(text)
    local notes={}
    local idx=check(doc,notes)
    local before=P.Get()
    local data=M.copy(before)
    local scene=merge(data,doc,idx,notes)
    local result={id=scene.id,name=scene.name,summary=scene.name.." • выключена, без псевдонима\n"..table.concat(notes,"\n")}
    plans[result]={before=before,data=data,text=text,id=scene.id}
    return result
end
function P.PlanImport(text) return safe(plan,text) end
function P.CommitImport(token,text)
    local p=plans[token]
    if token then plans[token]=nil end
    if not p or text~=p.text then return nil,"Повторите проверку текста" end
    return publish(p.before,p.data,p.id)
end

-- Reuse a single pair of scrollable fields. A displayed plan is tied to both
-- the assembled packet and the exact paste that completed it.
local panel
function E.closeTransfer()
    if not panel or not panel.shade:IsShown() then return end
    panel.shade:Hide()
    E.transfer=nil
    for _,button in ipairs(panel.pools.Button) do button.run=nil end
    if not InCombatLockdown() then
        for _,box in ipairs(panel.pools.Multi) do box:SetText("") box.initial="" end
        E.resetPanel(panel)
    end
end
function E.openTransfer(id,review)
    if not E.open or E.template or InCombatLockdown() then return end
    if not panel then
        local shade=CreateFrame("Frame",nil,E.root)
        shade:SetAllPoints(UIParent)
        shade:SetFrameStrata("FULLSCREEN_DIALOG")
        shade:EnableMouse(true)
        E.tint(shade,0,0,0,.65)
        panel=CreateFrame("Frame",nil,shade)
        panel.shade,panel.pools,panel.window=shade,{},"info"
        panel:SetWidth(620) panel:SetHeight(310)
        panel:SetPoint("CENTER",shade,"CENTER",0,0)
        E.tint(panel,unpack(E.style.header))
    end
    E.resetPanel(panel)
    local p=panel
    p:SetScale(math.min(1,UIParent:GetWidth()/630,UIParent:GetHeight()/320))
    p.shade:Show()
    E.transfer=p
    E.escape:Show()
    local function button(x,width,title,fn) return E.button(p,x,width,title,fn) end
    local status=button(10,600,"Вставьте пакет или часть • Cmd+V / Ctrl+V")
    p.y=36
    local input=E.box(p,10,600,"",true)
    p.y=126
    local summary=E.box(p,10,600,"",true)
    for _,box in ipairs({input,summary}) do
        box.editable=nil
        if box.SetMaxLetters then box:SetMaxLetters(0) end
        box:SetScript("OnMouseDown",nil)
    end
    local function message(v)
        status.text:SetText(v)
        status.tip=v
    end
    local function show(text)
        summary:SetText((text:gsub("|","||")))
        summary:SetCursorPosition(0)
        summary.clip:SetVerticalScroll(0)
        summary.clip:UpdateScrollChildRect()
        return summary:GetText()==text:gsub("|","||")
    end
    p.y=220
    button(10,145,"Выделить всё",function() input:SetFocus() input:HighlightText() end)
    button(500,110,"Отмена",E.closeTransfer)
    local function finish(result,err)
        if not result then return show(err) end
        E.closeTransfer()
        E.select(result)
    end
    if id then
        local text,notes=P.ExportScene(id)
        if not text then message("Исправьте зависимости перед переносом") return show(notes) end
        local parts=X.Parts(text)
        local page=0
        local function display(i)
            page=i%(#parts+1)
            local value=parts[page] or text
            input:SetText(value)
            input:SetCursorPosition(0)
            input.clip:SetVerticalScroll(0)
            input.clip:UpdateScrollChildRect()
            message(input:GetText()==value and (#text.." байт • "..(page==0 and "целиком" or page.."/"..#parts).." • Cmd+C / Ctrl+C")
                or "Поле обрезано • используйте части или отмените перенос")
        end
        button(160,105,"← Часть",function() display(page-1) end)
        button(270,105,"Часть →",function() display(page+1) end)
        button(380,115,"Целиком",function() display(0) end)
        display(0)
        local complete=show(notes)
        if not complete then message("Обзор обрезан • доверие заблокировано") end
        if review and complete then
            local revision=P.Revision()
            p.y=260
            button(10,600,"Доверять действиям этой копии • загрузить отдельно",function()
                local current=P.ExportScene(id)
                if text~=current or summary:GetText()~=notes:gsub("|","||") then return E.openTransfer(id,true) end
                local ok,err=P.TrustScene(id,revision)
                finish(ok and id,err)
            end)
        end
    else
        local bag,token,full,paste,shown={}
        local function verify()
            token=nil
            message("Проверка вставки")
            paste=input:GetText()
            local ok,text,progress=pcall(X.Receive,bag,paste)
            if not ok then return show(tostring(text)) end
            if not text then
                message(bag.id.." • часть принята • вставьте следующую")
                input:SetFocus() input:HighlightText()
                return show(progress)
            end
            local plan,err=P.PlanImport(text)
            if not plan then return show(err) end
            if not show(plan.summary) then return message("Обзор обрезан • импорт заблокирован") end
            token,full,shown=plan,text,summary:GetText()
            message("Проверено • "..#text.." байт • прочитайте обзор ниже")
        end
        button(160,150,"Проверить",verify)
        button(315,180,"Сбросить части",function() bag,token={},nil show("") message("Вставьте пакет") end)
        p.y=260
        button(10,600,"Импортировать копию",function()
            if not token or paste~=input:GetText() or shown~=summary:GetText() then return verify() end
            local result,err=P.CommitImport(token,full)
            token=nil
            if not result then verify() return message(err) end
            finish(result)
        end)
        input:SetFocus()
    end
end
