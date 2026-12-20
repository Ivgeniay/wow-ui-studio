local studio = WoWUIStudio
local M, R, apply = studio.Model, studio.Runtime, studio.ApplyScene
local P, S = {}, {}
studio.Project, studio.Storage, studio.ApplyScene = P, S, nil
local project, database, busy, lastError, persisted

local function fail(err)
    lastError = tostring(err)
    return nil, lastError
end
studio.CoreError = fail
function S.LastError() return lastError end

local function guarded(fn)
    if InCombatLockdown() then return fail("Combat Lockdown") end
    if busy then return fail("Runtime busy") end
    busy = true
    local ok, result = pcall(fn)
    busy = false
    if not ok then return fail(result) end
    return result
end

function P.Get()
    if project then return M.copy(project) end
    return nil, "Runtime unavailable"
end
local function checkBounds(order)
    local rects,managed = {},studio.Layout.managed(order)
    for _,obj in ipairs(order) do
        local parent = rects[obj.parentId] or studio.Viewport()
        rects[obj.id] = studio.Layout.solve(parent,studio.Layout.localProps(parent,obj.components[1].properties,managed[obj.id]))
    end
end

function P.Validate(data)
    local ok, err = pcall(function()
        local index = M.index(M.copy(data))
        if studio.State then
            studio.State.Validate(index.project)
            for _,g in pairs(index.project.graphs) do studio.Graph.ValidateDraft(g,index.project) end
        end
        -- Explicit validation is strict. Loading keeps broken links repairable.
        for _,c in pairs(index.components) do
            if c.bindings~=nil then
                assert(type(c.bindings)=="table","invalid bindings")
                for key,b in pairs(c.bindings) do
                    assert(studio.Bindings.Validate(c.type,key,b))
                end
            end
        end
        for _,order in pairs(index.order) do checkBounds(order) end
    end)
    if not ok then return nil, tostring(err) end
    return true
end

local function save(data)
    persisted = M.copy(data)
    database.project = persisted
    project = data
    return true
end

function S.Load()
    return guarded(function()
        if project then return true end
        studio.RegisterBuiltins()
        local db = WoWUIStudioDB
        if db == nil then
            db = {schemaVersion=1}
        end
        assert(type(db) == "table" and getmetatable(db) == nil and db.schemaVersion == 1,
            "unsupported WoWUIStudioDB schema")
        local data = db.project
        if data == nil then
            data = {schemaVersion=1, id="project-default", name="Default",
                scenes={{id="scene-main", name="Main", enabled=true, objects={}}}}
        end
        data = M.copy(data)
        local legacy = type(data) == "table" and data.schemaVersion
        if legacy == 1 then
            local old = M.index(data, 1)
            local nextId = 1
            for id in pairs(old.ids) do
                local n = tonumber(id:match("^ui%-(%d+)$"))
                if n then nextId = math.max(nextId, n + 1) end
            end
            data.nextId = nextId
        elseif legacy == 2 then
            M.index(data, 2)
        end
        if legacy == 1 or legacy == 2 or legacy == 3 or legacy == 4 then
            data.schemaVersion,data.graphs = 5,{}
        end
        if data.schemaVersion==5 then
            data.schemaVersion,data.records=6,{}
            for _,g in pairs(data.graphs) do g.variables={} end
            for _,s in ipairs(data.scenes) do s.variables={} end
        end
        if data.schemaVersion==6 then data.schemaVersion,data.templates=7,{} end
        local index = M.index(data)
        -- Reject unsafe computed bounds before publishing migrated data.
        for _,order in pairs(index.order) do checkBounds(order) end
        database, WoWUIStudioDB = db, db
        -- Keep the original SavedVariables tree until legacy scenes start successfully.
        project,persisted = data,db.project
        if legacy == 7 then save(data) end
        local failure
        for _, scene in ipairs(data.scenes) do
            if scene.enabled and not scene.pendingReview then
                local ok, err = apply(scene.id, index.order[scene.id])
                if not ok then failure = scene.id .. ": " .. err end
            end
        end
        if failure then error(failure) end
        if legacy ~= 7 then save(data) end
        if studio.GraphRuntime then studio.GraphRuntime.Sync(index) end
        return true
    end)
end

local function checkStorage()
    assert(project and database == WoWUIStudioDB and database.schemaVersion == 1, "Runtime unavailable")
    assert(database.project == persisted, "SavedVariables project replaced")
end

function S.Save()
    return guarded(function()
        checkStorage()
        return save(project)
    end)
end

local draft,showingDraft
local function newId(index)
    if draft then draft.nextId=draft.nextId+1 return "row-"..(draft.nextId-1) end
    local data = index.project
    local id = "ui-" .. data.nextId
    data.nextId = data.nextId + 1
    return id
end

local function remove(list, id)
    for i, item in ipairs(list) do
        if item.id == id then table.remove(list, i) return end
    end
    error("unknown ID " .. tostring(id))
end

-- Edit an isolated candidate, validate it, apply one scene, then publish both copies.
local revision, unchanged = 0, {}
function P.Revision() return revision end
local function edit(change)
    return guarded(function()
        checkStorage()
        local data = draft and studio.Templates.document(draft,project) or M.copy(project)
        local id, result, changed = change(data, M.index(data))
        if id == unchanged then return true end
        if draft then
            assert(id=="template-preview" and #data.scenes==1,"Выйдите из шаблона")
            local plan=studio.Templates.plan(data,draft)
            checkBounds(plan.order)
            assert(apply(id,plan.order,changed))
            return result or true
        end
        local index = M.index(data)
        local scene = index.scenes[id]
        local order = scene and scene.enabled and index.order[id] or nil
        if scene and not order then checkBounds(index.order[id]) end
        revision = revision + 1
        local ok, err = apply(id, order, changed)
        if studio.GraphRuntime then studio.GraphRuntime.Sync(ok and index or M.index(project)) end
        if not ok then error(err) end
        save(data)
        return result or true
    end)
end

function P.Rename(id, name)
    return edit(function(_, idx)
        local entry = assert(idx.scenes[id] or idx.objects[id], "unknown scene/object")
        assert(type(name) == "string" and name:find("%S"), "Введите имя")
        entry.name = name
        return (idx.scenes[id] or idx.owner[id]).id
    end)
end

function P.CreateScene(name, marker)
    return edit(function(data, idx)
        local id = newId(idx)
        table.insert(data.scenes, {id=id, name=name, marker=marker, variables={}, enabled=false, objects={}})
        return id, id
    end)
end
-- SavedVariables is a separate plain tree. Detect unsupported in-place writes too.
local function same(a,b)
    if a==b then return true end
    if type(a)~="table" or type(b)~="table" or getmetatable(b) then return false end
    for k,v in pairs(a) do if not same(v,b[k]) then return false end end
    for k in pairs(b) do if a[k]==nil then return false end end
    return true
end
function S.ApplyDelete(data,id,expected)
    return guarded(function()
        checkStorage()
        assert(not draft and not showingDraft and revision==expected,"План устарел")
        assert(same(project,persisted),"SavedVariables изменены")
        assert(P.Validate(data))
        local idx,old=M.index(data),M.index(project)
        local before=R.IsSceneLoaded(id) and old.order[id] or nil
        local after=before and idx.order[id] or nil
        local restore=studio.State and studio.State.Checkpoint()
        local original,stored=project,persisted
        local ok,err=pcall(function()
            assert(apply(id,after))
            if studio.GraphRuntime then studio.GraphRuntime.Sync(idx) end
            checkStorage()
            save(data)
        end)
        if not ok then
            project,persisted=original,stored
            database.project=stored
            if restore then restore() end
            assert(apply(id,before))
            if studio.GraphRuntime then studio.GraphRuntime.Sync(old) end
            error(err)
        end
        revision=revision+1
        return true
    end)
end

function S.PublishImport(before,data,id)
    return guarded(function()
        checkStorage()
        assert(studio.Editor.open and not draft and not studio.Editor.template,"Только Edit")
        assert(same(before,project) and same(project,persisted),"Проект изменился • проверьте снова")
        save(data)
        revision=revision+1
        return id
    end)
end
function P.TrustScene(id,expected)
    return edit(function(_,idx)
        local s=assert(idx.scenes[id])
        assert(studio.Editor.open and not s.enabled and s.pendingReview and expected==revision,"Повторите проверку")
        s.pendingReview=nil
        return id
    end)
end
local function setLoaded(id, value)
    return edit(function(_, idx)
        local scene=assert(idx.scenes[id], "unknown scene")
        assert(not value or not scene.pendingReview,"Подтвердите доверие в свойствах сцены")
        scene.enabled=value
        return id
    end)
end
function R.LoadScene(id) return setLoaded(id, true) end
function R.UnloadScene(id) return setLoaded(id, false) end

function P.CreateObject(sceneId, name, parentId, props)
    return edit(function(_, idx)
        local scene = assert(idx.scenes[sceneId], "unknown scene")
        local id = newId(idx)
        local transform = M.component(newId(idx), "Transform", props)
        table.insert(scene.objects, {id=id, name=name, parentId=parentId,
            enabled=true, components={transform}})
        return sceneId, id
    end)
end

function P.RemoveObject(id)
    if not draft then
        if not project or not M.index(project).objects[id] then return fail("unknown object") end
        local plan,err=P.PlanDelete(id)
        if not plan then return fail(err) end
        return P.CommitDelete(plan)
    end
    return edit(function(_, idx)
        assert(idx.objects[id], "unknown object")
        local scene = idx.owner[id]
        local deleted = {[id]=true}
        for _, obj in ipairs(idx.order[scene.id]) do
            if deleted[obj.parentId] then deleted[obj.id] = true end
        end
        for i = #scene.objects, 1, -1 do
            if deleted[scene.objects[i].id] then table.remove(scene.objects, i) end
        end
        return scene.id
    end)
end

function P.SetParent(id, parent)
    return edit(function(_, idx)
        local obj = assert(idx.objects[id], "unknown object")
        local changed = obj.parentId ~= parent and id or nil
        obj.parentId = parent
        return idx.owner[id].id, true, changed
    end)
end
function P.MoveObject(id, target, zone)
    return edit(function(_, idx)
        local scene, parent = M.moveTarget(idx, id, target, zone)
        assert(scene, parent)
        local obj, list = idx.objects[id], scene.objects
        local changed = obj.parentId ~= parent and id or nil
        local relative = zone == "before" or zone == "after"
        if not changed then
            if not relative then return unchanged end
            local prev
            for _, item in ipairs(list) do
                if item.parentId == parent then
                    if (zone == "before" and prev == id and item.id == target) or
                       (zone == "after" and prev == target and item.id == id) then return unchanged end
                    prev = item.id
                end
            end
        end
        -- Descendants follow by ID. Leave all other records in their original order.
        remove(list, id)
        obj.parentId = parent
        local position = #list + 1
        if relative then
            for i, item in ipairs(list) do
                if item.id == target then position = i + (zone == "after" and 1 or 0) break end
            end
        end
        table.insert(list, position, obj)
        return scene.id, true, changed
    end)
end

function P.SetGroupAlpha(id,value)
    return edit(function(_,idx)
        assert(type(value)=="number" and value>=0 and value<=1,"Непрозрачность группы 0-100%")
        idx.objects[id].groupAlpha=value
        return idx.owner[id].id
    end)
end
function P.SetObjectEnabled(id, enabled)
    return edit(function(_, idx)
        assert(idx.objects[id], "unknown object").enabled = enabled
        return idx.owner[id].id
    end)
end
function P.AddComponent(id, key, props)
    return edit(function(_, idx)
        local obj = assert(idx.objects[id], "unknown object")
        local rebuild = key == "SecureAction"
        if key == "KeyBinding" then
            local secure
            for _, c in ipairs(obj.components) do
                if c.type == "SecureAction" then secure = c end
            end
            if not secure then
                table.insert(obj.components, M.component(newId(idx), "SecureAction"))
                rebuild = true
            end
        end
        local cid = newId(idx)
        table.insert(obj.components, M.component(cid, key, props))
        return idx.owner[id].id, cid, rebuild and id or nil
    end)
end

local function componentEdit(id, update)
    return edit(function(_, idx)
        local c = assert(idx.components[id], "unknown component")
        local owner = idx.owner[id]
        local changed = update(c, owner)
        return idx.owner[owner.id].id, true, changed
    end)
end
function P.RemoveComponent(id,withMask)
    return componentEdit(id, function(c, owner)
        if c.type=="Texture" then
            for _,other in ipairs(owner.components) do
                if other.type=="Mask" then
                    assert(withMask==true,"Удалите Texture вместе с Mask")
                    remove(owner.components,other.id)
                    break
                end
            end
        end
        remove(owner.components, id)
        if c.type == "SecureAction" then return owner.id end
    end)
end
function P.SetComponentEnabled(id, enabled)
    return componentEdit(id, function(c) c.enabled = enabled end)
end
function P.SetBinding(id,key,b)
    return componentEdit(id,function(c)
        assert(type(key)=="string","invalid binding target")
        if type(c.bindings)~="table" then c.bindings={} end
        if b~=nil then
            if studio.GraphRuntime then assert(studio.GraphRuntime.Free(id,key)) end
            local value=M.copy(b)
            assert(studio.Bindings.Validate(c.type,key,value,true))
            c.bindings[key]=value
        else c.bindings[key]=nil end
        if not next(c.bindings) then c.bindings=nil end
        return id
    end)
end
function P.SetComponentProperties(id, patch)
    return componentEdit(id, function(c)
        for k, v in pairs(M.copy(patch)) do c.properties[k] = v end
        return id
    end)
end

function studio.CreateSmokeScene()
    return edit(function(data)
        local scene = {id="wuis-smoke", name="WUIS Smoke", variables={}, enabled=false, objects={{
            id="wuis-probe", name="Probe", enabled=true,
            components={M.component("wuis-position", "Transform", {anchoredPositionX=137})}
        }}}
        table.insert(data.scenes, scene)
        return scene.id, scene.id
    end)
end

-- Graph edits never require a scene rebuild. Only executable changes bump generation.
function S.EditGraph(id, operation, metadata)
    return guarded(function()
        checkStorage()
        local data=M.copy(project)
        local idx=M.index(data)
        local g=id and assert(data.graphs[id],"Нет графа")
        local result=operation(g,function() return newId(idx) end,data.graphs,idx)
        if g and not metadata then g.generation=g.generation+1 end
        idx=M.index(data)
        save(data)
        if not metadata then
            revision=revision+1
            studio.GraphRuntime.Sync(idx)
        end
        return result or true
    end)
end

local templateEdit=S.EditGraph
function P.Template(action,id,name,kind)
    if not studio.Editor.open then return fail("Нужен Edit") end
    return templateEdit(nil,function(_,alloc,_,idx)
        local templates=idx.project.templates
        if action=="create" then
            local t=studio.Templates.branch(idx,id,name,kind)
            t.id=alloc()
            templates[t.id]=t
            return t.id
        end
        local t=assert(templates[id],"Нет шаблона")
        if action=="delete" then templates[id]=nil
        elseif action=="duplicate" then
            t=M.copy(t)
            t.name,t.id=name or t.name.." • копия",alloc()
            templates[t.id]=t
        elseif action=="rename" then t.name=name
        elseif action=="save" then
            assert(name.id==id and name.generation==t.generation,"Шаблон изменился")
            t=M.copy(name)
            t.generation=t.generation+1
            templates[id]=t
            studio.Templates.preflight(idx,t)
        else error("template action") end
        return t.id
    end)
end

-- Reuse the same object mutations on an isolated local document, never save its scene.
function S.EditDraft(t,fn,...)
    if InCombatLockdown() or busy or draft then return nil,"Edit unavailable" end
    local copy=M.copy(t)
    draft=copy
    local ok,result,err=pcall(fn,...)
    draft=nil
    if not ok then return nil,result end
    if not result then return nil,err end
    return result,nil,copy
end
function S.ShowDraft(t)
    return guarded(function()
        local index=M.index(project)
        assert(not index.ids["template-preview"],"ID template-preview занят")
        for id in pairs(index.ids) do assert(not id:match("^row%-%d+$"),"ID "..id.." занят") end
        local plan=studio.Templates.plan(project,t)
        assert(apply("template-preview",plan.order))
        showingDraft=true
        return true
    end)
end
function S.CloseDraft()
    if showingDraft and not InCombatLockdown() then
        apply("template-preview")
        showingDraft=nil
    end
end
function P.SetRow(id,key,b)
    if not draft then return fail("Откройте шаблон") end
    return componentEdit(id,function(c)
        c.row=c.row or {}
        c.row[key]=b and M.copy(b)
        if not next(c.row) then c.row=nil end
        return id
    end)
end

-- Only resources explicitly created with this optional example belong to it.
function P.GraphLab(id,manifest)
    return edit(function(_,idx)
        local scene=assert(idx.scenes[id])
        assert(scene.marker=="WUIS.GraphDemo.1")
        scene.graphLab=M.copy(manifest)
        return id
    end)
end
function P.ViewLab(id,manifest,report)
    local field=report=="stats" and "statsLab" or report=="shape" and "shapeLab" or report and "reportLab" or "viewLab"
    if not studio.Editor.open then return fail("Нужен Edit") end
    if not manifest then
        local scene=M.index(project).scenes[id]
        if not scene or not scene[field] then return fail("Нет демо") end
        return P.RemoveScene(id)
    end
    return edit(function(_,idx)
        assert(studio.Editor.open,"Нужен Edit")
        assert(idx.scenes[id])[field]=M.copy(manifest)
        return id
    end)
end

function P.ApplyStatisticsPets(id,revision)
    if not studio.Editor.open or studio.Editor.template or revision~=P.Revision() then return nil,"Обновите просмотр" end
    return templateEdit(nil,function(_,_,graphs,idx)
        local plan=assert(P.StatisticsPets(idx.project,id))
        local g=graphs[plan.graph]
        for _,patch in ipairs(plan.changes) do patch.edge.out=patch.out end
        g.generation=g.generation+1
        studio.Graph.ValidateDraft(g,idx.project)
        assert(studio.Graph.Compile(g,idx.project))
    end)
end

function P.RepairStatisticsTitles(id,revision)
    if not studio.Editor.open or studio.Editor.template or revision~=P.Revision() then return nil,"Обновите просмотр" end
    return templateEdit(nil,function(_,_,graphs,idx)
        local changes=P.StatisticsTitles(idx.project,id)
        assert(#changes>0,"Нет подтверждённых заголовков")
        for _,patch in ipairs(changes) do
            local graph=graphs[patch.graph]
            studio.Graph.Find(graph,patch.node).config.value=patch.title
            graph.generation=graph.generation+1
            studio.Graph.ValidateDraft(graph,idx.project)
        end
    end)
end

local reserved={}
for word in ("help edit play scene resetui core components graphs views shapes dialogs layout bindings pick demo smoke statsdemo reportdemo viewdemo shapedemo graphdemo statedemo"):gmatch("%w+") do
    reserved[word]=true
end
function P.SetAlias(id,alias)
    return guarded(function()
        checkStorage()
        assert(studio.Editor.open and not draft,"Только Edit")
        local data=M.copy(project)
        local idx=M.index(data)
        local scene=assert(idx.scenes[id])
        alias=alias:lower()
        if alias~="" then
            assert(#alias<=24 and alias:match("^[a-z][a-z0-9_]*$"),"1–24 знака a-z, 0-9, _ • сначала буква")
            assert(not reserved[alias] and not idx.ids[alias],"Зарезервировано • "..alias)
            for _,other in ipairs(data.scenes) do
                assert(other==scene or other.alias~=alias,"Псевдоним занят • "..other.name.." "..other.id)
            end
        end
        scene.alias=alias~="" and alias or nil
        save(data)
        revision=revision+1
        return true
    end)
end
