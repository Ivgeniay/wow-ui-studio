local studio = WoWUIStudio
local P, R = studio.Project, studio.Runtime

local function status(data)
    local scenes, objects, components, activeObjects, activeComponents = 0, 0, 0, 0, 0
    local state = studio.ready and "ошибка" or "ожидание"
    if data then
        state = "готов"
        for _, s in ipairs(data.scenes) do
            if R.IsSceneLoaded(s.id) then scenes = scenes + 1
            elseif s.enabled then state = "сбой сцены" end
            for _, o in ipairs(s.objects) do
                objects = objects + 1
                local owner = R.GetObject(o.id)
                if owner and owner.active then activeObjects = activeObjects + 1 end
                for _, c in ipairs(o.components) do
                    components = components + 1
                    local instance = R.GetComponent(c.id)
                    if instance and instance.active then activeComponents = activeComponents + 1 end
                end
            end
        end
    end
    return string.format("Runtime %s, схема %s, активны/всего: сцены %d/%d, объекты %d/%d, компоненты %d/%d, бой %s, последняя ошибка: %s",
        state, data and data.schemaVersion or "-", scenes, data and #data.scenes or 0,
        activeObjects, objects, activeComponents, components, InCombatLockdown() and "да" or "нет",
        studio.Storage.LastError() or "нет")
end

function studio.Command(message)
    if message:match("^%s*resetui%s*$") then return studio.Editor.resetUI() end
    local debug=message:match("^%s*pick%s+debug%s+(%a+)%s*$")
    if debug=="on" or debug=="off" then
        studio.Editor.debugPick=debug=="on"
        return "Pick debug "..debug
    end
    if message:match("^%s*edit%s*$") then return studio.Editor.toggle() end
    if message:match("^%s*play%s*$") then return studio.Editor.close() end
    local data, err = P.Get()
    if message:match("^%s*components%s*$") then return table.concat(studio.Components.List(),", ") .. " | " .. status(data) end
    if message:match("^%s*demo%s") then return studio.DemoCommand(message) end
    if message:match("^%s*core%s*$") then return status(data) end
    if not data then return nil, err end
    local action = message:match("^%s*smoke%s+(%w+)%s*$")
    if not action then return "/wuis edit | play | resetui | pick debug on/off | core | smoke create/load/unload/status/remove" end
    if action ~= "status" and InCombatLockdown() then return studio.CoreError("Combat Lockdown") end
    local id = "wuis-smoke"
    local scene
    for _, s in ipairs(data.scenes) do
        if s.id == id then scene = s end
    end
    if not scene then
        if action == "create" then return studio.CreateSmokeScene() end
        return "Smoke отсутствует"
    end
    local o = scene.objects[1]
    if scene.name ~= "WUIS Smoke" or #scene.objects ~= 1 or o.id ~= "wuis-probe" or
       #o.components ~= 1 or o.components[1].id ~= "wuis-position" then
        return "Конфликт ID Smoke"
    end
    local operations = {load=R.LoadScene, unload=R.UnloadScene, remove=P.RemoveScene}
    if operations[action] then
        local ok, reason = operations[action](id)
        if not ok then return nil, reason end
        return "Smoke " .. action .. " OK"
    end
    local c = o.components[1]
    local instance = R.GetComponent(c.id)
    return id .. " " .. o.id .. " " .. c.id .. " x=" .. c.properties.x ..
        " enabled=" .. tostring(scene.enabled) .. " active=" .. tostring(instance and instance.active or false)
end
