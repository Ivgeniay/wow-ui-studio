local studio = WoWUIStudio
local R, loaded, objects, components = {}, {}, {}, {}
studio.Runtime = R

local generation=0
function R.Generation(id)
    local e=components[id]
    return e and e.active and e.generation
end
function R.IsSceneLoaded(id) return loaded[id] ~= nil end

local function snapshot(item)
    if item then return {id=item.id, sceneId=item.sceneId, active=item.active} end
end
function R.GetObject(id) return snapshot(objects[id]) end
function R.GetComponent(id) return snapshot(components[id]) end

local function invoke(entry, method)
    local instance = entry.instance
    if instance[method] then instance[method](instance) end
end

-- Keep unchanged instances. Every cleanup is attempted even after a callback fails.
local function retire(scene, keep, active)
    local failure
    local function cleanup(entry, method)
        local ok, err = pcall(invoke, entry, method)
        if not ok then failure = failure or (method .. ": " .. tostring(err)) end
    end
    for i = #scene.list, 1, -1 do
        local e = scene.list[i]
        if e.active and (not keep[e.id] or not active[e.id]) then
            e.active = false
            if studio.Bindings then studio.Bindings.Detach(e.id) end
            cleanup(e, "OnDisable")
        end
        if not keep[e.id] and components[e.id] == e then
            components[e.id] = nil
            cleanup(e, "OnDestroy")
        end
    end
    for id in pairs(scene.objects) do
        if not keep[id] then objects[id] = nil end
    end
    return failure
end

local function populate(scene, order, active)
    local slots=studio.Layout.managed(order)
    for _, obj in ipairs(order) do
        local parent = objects[obj.parentId]
        local owner = objects[obj.id] or {id=obj.id, sceneId=scene.id}
        objects[obj.id], scene.objects[obj.id] = owner, owner
        local reposition=owner.slot or slots[obj.id] or parent and parent.reposition
        owner.slot,owner.reposition=slots[obj.id],reposition
        if owner.groupAlpha~=obj.groupAlpha then
            owner.groupAlpha=obj.groupAlpha
            if owner.frame then studio.UpdateAlpha(owner) end
        end
        owner.active = active[obj.id]
        local secure = false
        for _, c in ipairs(obj.components) do
            if c.type == "SecureAction" then secure = true end
        end
        for _, c in ipairs(obj.components) do
            local e = components[c.id]
            if not e then
                local spec = assert(studio.Components.GetType(c.type))
                local ctx = {secure=secure, owner=owner, parent=parent, sceneId=scene.id}
                if scene.id=="template-preview" and studio.Editor and studio.Editor.templateLayer then
                    ctx.preview=studio.Editor.templateLayer
                end
                local instance = spec.create(ctx, studio.Model.copy(c))
                assert(type(instance) == "table", "invalid instance " .. c.type)
                e = {id=c.id, sceneId=scene.id, instance=instance, active=false}
                components[c.id] = e
                scene.list[#scene.list+1] = e
                invoke(e, "OnInit")
            else
                if reposition and c.type=="Transform" then invoke(e,"Relayout") end
                scene.list[#scene.list+1] = e
            end
            if active[c.id] and not e.active then
                generation=generation+1
                e.generation=generation
                e.active = true
                invoke(e, "OnEnable")
                if studio.Bindings then studio.Bindings.Attach(c,e.instance) end
            end
        end
    end
end

-- Internal transition for one validated scene. On failure discard that scene only.
local failures={}
function R.StartError(id) return failures[id] end
local function applyScene(id, order, changed)
    local old = loaded[id]
    local keep, active, rebuild = {}, {}, {}
    for _, obj in ipairs(order or {}) do
        rebuild[obj.id] = changed == obj.id or changed == obj.components[1].id or rebuild[obj.parentId]
        keep[obj.id] = not rebuild[obj.id]
        active[obj.id] = obj.enabled and (not obj.parentId or active[obj.parentId])
        local secure
        for _, c in ipairs(obj.components) do
            if c.type == "SecureAction" then secure = c end
            keep[c.id] = keep[obj.id] and changed ~= c.id
            active[c.id] = c.enabled and active[obj.id]
            if c.type == "KeyBinding" then
                active[c.id] = active[c.id] and active[secure.id]
                keep[c.id] = keep[c.id] and keep[secure.id]
            end
        end
    end
    if order then
        local ok, err = studio.CheckBindings(order, active)
        if not ok then return nil, err end
    end
    if old then
        local err = retire(old, keep, active)
        loaded[id] = nil
        if err then
            retire(old, {}, {})
            return nil, err
        end
    end
    if not order then return true end
    local scene = {id=id, list={}, objects={}, order=order}
    local ok, err = pcall(populate, scene, order, active)
    if not ok then
        -- Retained entries beyond the failed factory still belong to the old list.
        retire(scene, {}, {})
        if old then retire(old, {}, {}) end
        return nil, tostring(err)
    end
    loaded[id] = scene
    return true
end

function studio.ApplyScene(id,order,changed)
    local ok,err=applyScene(id,order,changed)
    failures[id]=err
    return ok,err
end

function R.SubscribeClick(componentId, callback)
    local e = components[componentId]
    if not e or not e.instance.Subscribe or type(callback) ~= "function" then
        return nil, "expected loaded Button and function"
    end
    return e.instance:Subscribe(callback)
end

function R.SetProgress(componentId, value)
    if InCombatLockdown() then return nil, "Combat Lockdown" end
    local e = components[componentId]
    if not e or not e.instance.SetProgress then return nil, "expected loaded ProgressBar" end
    if studio.Bindings and studio.Bindings.HasRange(componentId) then return nil,"bound ProgressBar" end
    if studio.GraphRuntime then
        local ok,err=studio.GraphRuntime.Free(componentId,"value")
        if not ok then return nil,err end
    end
    return e.instance:SetProgress(value)
end

-- Only root dimensions depend on the viewport. Keep carriers and input alive.
local function resizeScene(scene,view)
    local dirty = {}
    local scale=UIParent:GetEffectiveScale()
    for _,obj in ipairs(scene.order) do
        local owner = scene.objects[obj.id]
        local base = owner.base
        if dirty[obj.parentId] or (not obj.parentId and
            (base.logicalX~=view.logicalX or base.logicalY~=view.logicalY)) then
            components[obj.components[1].id].instance:Relayout()
            dirty[obj.id] = true
        elseif studio.Shapes and owner.pixelScale~=scale then
            studio.Shapes.resize(owner)
        end
        owner.pixelScale=scale
    end
end

function R.Relayout()
    -- Regeneration always samples the latest viewport. No pending user edits.
    if InCombatLockdown() then return nil,"Combat Lockdown" end
    if not next(loaded) then return true end
    local valid,view = pcall(studio.Viewport)
    if not valid then return studio.CoreError(view) end
    local failure
    for id,scene in pairs(loaded) do
        local ok,err = pcall(resizeScene,scene,view)
        if not ok then
            retire(scene,{}, {})
            loaded[id] = nil
            failures[id]=tostring(err)
            failure = id..": "..tostring(err)
        end
    end
    if studio.Views then studio.Views.Sync(studio.Model.index(studio.Project.Get())) end
    if failure then
        if studio.GraphRuntime then studio.GraphRuntime.Sync() end
        return studio.CoreError(failure)
    end
    return true
end

-- Preserve ancestors for native inheritance, fade unrelated subtrees only.
function R.Isolate(id)
    local root=objects[id]
    local keep={}
    local function include(o)
        keep[o]=true
        for child in pairs(o.alphaChildren or {}) do include(child) end
    end
    if root then
        include(root)
        while root do keep[root]=true root=root.alphaParent end
    end
    for _,owner in pairs(objects) do
        local hidden=id and objects[id] and not keep[owner] or false
        if hidden~=(owner.isolatedOut or false) then
            owner.isolatedOut=hidden
            studio.UpdateAlpha(owner)
        end
    end
end

function R.FrameAlpha(id)
    local f=objects[id] and objects[id].frame
    if f and f.GetEffectiveAlpha then return f:GetEffectiveAlpha() end
end

function R.Geometry(id)
    local obj = objects[id]
    local f = obj and obj.frame
    if not f or not obj.rect then return end
    local r,u = obj.rect,UIParent:GetEffectiveScale()
    local surface = obj.surface or f
    local s = surface:GetEffectiveScale()
    local x,y,w,h = surface:GetLeft(),surface:GetBottom(),surface:GetWidth(),surface:GetHeight()
    local actual
    if x and y and w and h then actual={x=x*s/u,y=y*s/u,width=w*s/u,height=h*s/u} end
    return {x=r.startX*u,y=r.startY*u,width=r.extentX*u,height=r.extentY*u,scale=s,
        effectiveScaleX=r.worldScaleX*u,effectiveScaleY=r.worldScaleY*u,uiScale=u,
        rect=studio.Model.copy(r),base=studio.Model.copy(obj.base),actual=actual,
        level=surface:GetFrameLevel(),active=obj.active}
end

function studio.SetVisible(id,visible)
    local e=components[id]
    if not e or not e.active then return end
    e.localHidden=not visible
    if visible and not R.Hidden(e.sceneId) then e.instance.frame:Show() else e.instance.frame:Hide() end
end

function R.Hidden(id)
    return loaded[id] and loaded[id].hidden or false
end
-- Transform carriers parent every visual and input surface. Preserve graph
-- visibility separately so a hidden scene can still change tabs.
function R.ShowScene(id,visible)
    local scene=loaded[id]
    if not scene then return nil,"Сцена выгружена" end
    if R.Hidden(id)==not visible then return true end
    local protected=false
    for _,o in ipairs(scene.order) do
        local f=scene.objects[o.id].frame
        if InCombatLockdown() and f and f.IsProtected and f:IsProtected() then return nil,"Combat Lockdown" end
        for _,c in ipairs(o.components) do
            if c.type=="SecureAction" or c.type=="KeyBinding" then protected=true end
        end
    end
    if protected and InCombatLockdown() then return nil,"Combat Lockdown • защищённая сцена" end
    local function mask(show)
        scene.hidden=not show
        if protected then studio.SceneBindings(id,show) end
        for _,o in ipairs(scene.order) do
            local e=components[o.components[1].id]
            if e.active then
                if show and not e.localHidden then e.instance.frame:Show() else e.instance.frame:Hide() end
            end
        end
    end
    local ok,err=pcall(mask,visible)
    if not ok then pcall(mask,not visible) return nil,tostring(err) end
    if not visible then studio.Dialogs.HideScene(id) end
    return true
end
function R.ShowForEdit()
    for id in pairs(loaded) do if R.Hidden(id) then assert(R.ShowScene(id,true)) end end
end
