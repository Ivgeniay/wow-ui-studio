local studio = WoWUIStudio
local M, C, types = {}, {}, {}
studio.Model, studio.Components = M, C

-- Copy only plain trees. Reject aliases too, since SavedVariables cannot preserve them.
function M.copy(value, seen)
    local kind = type(value)
    if kind == "string" or kind == "boolean" then return value end
    if kind == "number" then
        assert(value > -math.huge and value < math.huge, "non-finite number")
        return value
    end
    assert(kind == "table" and getmetatable(value) == nil, "expected plain data")
    seen = seen or {}
    assert(not seen[value], "cycle or shared table")
    seen[value] = true
    local result = {}
    for key, item in pairs(value) do
        assert(type(key) == "string" or
            (type(key) == "number" and key >= 1 and key % 1 == 0), "invalid key")
        result[key] = M.copy(item, seen)
    end
    return result
end

function C.List()
    local keys = {}
    for key in pairs(types) do table.insert(keys, key) end
    table.sort(keys)
    return keys
end

function C.GetType(key)
    local t = types[key]
    if not t then return nil, "unknown component " .. tostring(key) end
    return {defaults=t.defaults, validate=t.validate, create=t.create, apply=t.apply, singleton=t.singleton, fields=M.copy(t.fields)}
end

function C.Register(key, spec)
    if InCombatLockdown() then return nil, "Combat Lockdown" end
    if type(key) ~= "string" or key == "" or type(spec) ~= "table" or
       type(spec.defaults) ~= "function" or type(spec.validate) ~= "function" or
       type(spec.create) ~= "function" then return nil, "invalid component contract" end
    if types[key] then return nil, "duplicate type " .. key end
    local ok, fields = pcall(M.copy, spec.fields or {})
    if not ok or type(fields) ~= "table" then return nil, "invalid field metadata" end
    types[key] = {defaults=spec.defaults, validate=spec.validate, create=spec.create, apply=spec.apply,
        singleton=spec.singleton == true, fields=fields}
    return true
end

local function array(list)
    assert(type(list) == "table", "expected array")
    local count = 0
    for k in pairs(list) do
        assert(type(k) == "number" and k >= 1 and k <= #list and k % 1 == 0, "invalid array")
        count = count + 1
    end
    assert(count == #list, "sparse array")
    return ipairs(list)
end

function M.index(project, legacyVersion)
    local migrating = legacyVersion == 1
    assert(type(project) == "table" and project.schemaVersion == (legacyVersion or 7), "unsupported project schema")
    if not migrating then
        local n = project.nextId
        assert(type(n) == "number" and n % 1 == 0 and n >= 1 and n <= 1e12, "invalid nextId")
    end
    local index = {project=project, ids={}, scenes={}, objects={}, components={}, owner={}, order={}}
    local function record(item, group)
        assert(type(item) == "table" and type(item.id) == "string" and item.id ~= "", "invalid ID")
        assert(not index.ids[item.id], "duplicate ID " .. item.id)
        local n = tonumber(item.id:match("^ui%-(%d+)$"))
        if n and not migrating then assert(n < project.nextId, "stale nextId") end
        index.ids[item.id] = true
        if group then
            assert(type(item.enabled) == "boolean", "invalid enabled")
            group[item.id] = item
        end
        if group ~= index.components then assert(type(item.name) == "string", "invalid name") end
    end
    record(project)
    if not legacyVersion then
        local function declarations(items)
            for id,item in pairs(items) do
                record(item)
                assert(id==item.id,"declaration key")
            end
        end
        declarations(project.templates)
        declarations(project.records)
        for _,t in pairs(project.records) do declarations(t.fields) end
        for _,s in ipairs(project.scenes) do declarations(s.variables) end
        for _,g in pairs(project.graphs) do declarations(g.variables) end
        for id,g in pairs(project.graphs) do
            record(g)
            assert(id==g.id,"graph key")
            for _,n in array(g.nodes) do record({id=n.id,name=""}) end
            if g.groups~=nil then
                local members={}
                for _,n in array(g.nodes) do members[n.id]=true end
                for _,group in array(g.groups) do
                    record(group)
                    assert(#group.name<=256 and group.name:find("%S") and type(group.enabled)=="boolean","invalid group")
                    for _,member in array(group.members) do
                        assert(members[member],"invalid or repeated group member")
                        members[member]=nil
                    end
                    assert(#group.members>0,"empty group")
                end
            end
            for _,e in array(g.edges) do record({id=e.id,name=""}) end
        end
    end
    for _, scene in array(project.scenes) do
        record(scene, index.scenes)
        for _,o in ipairs(scene.objects) do
            local a=o.groupAlpha
            assert(a==nil or type(a)=="number" and a>=0 and a<=1,"Непрозрачность группы 0-100%")
        end
        assert(scene.marker == nil or type(scene.marker) == "string", "invalid marker")
        local order, visiting, done = {}, {}, {}
        index.order[scene.id] = order
        for _, obj in array(scene.objects) do
            record(obj, index.objects)
            index.owner[obj.id] = scene
            local seen = {}
            for i, c in array(obj.components) do
                record(c, index.components)
                index.owner[c.id] = obj
                assert((i == 1) == (c.type == "Transform"), "exactly one Transform required first")
                assert(i ~= 1 or c.enabled, "Transform must be enabled")
                local spec = assert(C.GetType(c.type))
                if spec.singleton then assert(not seen[c.type], "duplicate " .. c.type) end
                if c.type=="Mask" then assert(seen.Texture,"Mask • сначала добавьте Texture") end
                if c.type == "KeyBinding" then
                    assert(seen.SecureAction, "KeyBinding requires preceding SecureAction")
                end
                seen[c.type] = true
                assert(type(c.properties) == "table", "invalid properties")
                if (legacyVersion==1 or legacyVersion==2) and i == 1 then
                    c.properties = studio.Layout.migrate(c.properties)
                end
                local ok, err = spec.validate(M.copy(c.properties))
                assert(ok, err or ("invalid properties for " .. c.type))
            end
            assert(obj.components[1], "missing Transform")
        end
        local function visit(obj)
            if done[obj] then return end
            assert(not visiting[obj], "parent cycle")
            visiting[obj] = true
            if obj.parentId ~= nil then
                local parent = index.objects[obj.parentId]
                assert(parent and index.owner[parent.id] == scene, "invalid parent")
                visit(parent)
            end
            order[#order+1], done[obj] = obj, true
        end
        for _, obj in ipairs(scene.objects) do visit(obj) end
    end
    if not legacyVersion and studio.Templates then studio.Templates.validate(index) end
    return index
end

-- Shared by the read-only hover preview and the isolated storage candidate.
function M.moveTarget(idx, id, target, zone)
    local obj = idx.objects[id]
    if not obj then return nil, "Объект не найден" end
    local scene = idx.owner[id]
    if scene.marker or scene.id == "wuis-smoke" then return nil, "Служебная сцена" end
    if zone == "root" and target == scene.id then return scene end
    local dest = idx.objects[target]
    if not dest or idx.owner[target] ~= scene then return nil, "Нужна цель в своей сцене" end
    local ancestor = dest
    while ancestor do
        if ancestor == obj then return nil, "Нельзя перенести в свою ветвь" end
        ancestor = idx.objects[ancestor.parentId]
    end
    if zone == "child" then return scene, target end
    if zone == "before" or zone == "after" then return scene, dest.parentId end
    return nil, "Неизвестная зона"
end

function M.component(id, key, patch)
    local spec = assert(C.GetType(key))
    local props = M.copy(spec.defaults())
    if patch ~= nil then
        for k, v in pairs(M.copy(patch)) do props[k] = v end
    end
    return {id=id, type=key, enabled=true, properties=props}
end
