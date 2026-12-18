local studio = WoWUIStudio
local R, loaded, objects, components = {}, {}, {}, {}
studio.Runtime = R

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
    for _, obj in ipairs(order) do
        local parent = objects[obj.parentId]
        local owner = objects[obj.id] or {id=obj.id, sceneId=scene.id}
        objects[obj.id], scene.objects[obj.id] = owner, owner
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
                local instance = spec.create(ctx, studio.Model.copy(c))
                assert(type(instance) == "table", "invalid instance " .. c.type)
                e = {id=c.id, sceneId=scene.id, instance=instance, active=false}
                components[c.id] = e
                scene.list[#scene.list+1] = e
                invoke(e, "OnInit")
            else
                scene.list[#scene.list+1] = e
            end
            if active[c.id] and not e.active then
                e.active = true
                invoke(e, "OnEnable")
            end
        end
    end
end

-- Internal transition for one validated scene. On failure discard that scene only.
function studio.ApplyScene(id, order, changed)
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
    local scene = {id=id, list={}, objects={}}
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
    return e.instance:SetProgress(value)
end

-- Coordinates in physical pixels, independent of any overlay's parent.
function R.Geometry(id)
    local obj = objects[id]
    local f = obj and obj.frame
    if not f then return end
    local x,y,w,h = f:GetLeft(),f:GetBottom(),f:GetWidth(),f:GetHeight()
    if not x or not y or not w or not h then return end
    local s = f:GetEffectiveScale()
    return {x=x*s,y=y*s,width=w*s,height=h*s,scale=s,
        level=(obj.surface or f):GetFrameLevel(),active=obj.active}
end
