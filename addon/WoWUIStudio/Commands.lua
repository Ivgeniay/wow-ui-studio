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
    if message:match("^%s*help%s+debug%s*$") then return studio.Help.Debug() end
    if message:match("^%s*help%s+close%s*$") then studio.Help.Close() return "Справка закрыта" end
    if message:match("^%s*help%s*$") then return studio.Help.Open() end
    if message=="dialogs" then return studio.Dialogs.Report() end
    local view=message:match("^views%s*(%S*)$")
    if view then return studio.Views.Report(view) end
    local shapes=message:match("^shapes%s*(%S*)$")
    if shapes then return studio.Shapes.report(shapes) end
    local lab=message:match("^shapedemo%s+(%w+)$")
    if lab then
        local ok,result=pcall(studio.ShapeDemo,lab)
        if ok then return result end
        return nil,tostring(result)
    end
    local stats=message:match("^statsdemo%s+(%w+)$")
    local report=message:match("^reportdemo%s+(%w+)$")
    local action=stats or report or message:match("^viewdemo%s+(%w+)$")
    if action then
        local ok,result=pcall(stats and studio.StatisticsDemo or report and studio.ReportDemo or studio.ViewDemo,action)
        if ok then return result end
        return nil,tostring(result)
    end
    if message=="statedemo" then
        local ok,result=pcall(studio.StateDemo)
        if ok then return result end
        return nil,tostring(result)
    end
    local demo=message:match("^graphdemo%s+(%w+)$")
    if demo then
        local ok,result,err=pcall(studio.GraphDemo,demo)
        if ok then return result,err end
        return nil,tostring(result)
    end
    if message=="graphs" then return studio.Editor.graphSnapshot() end
    local behavior=message:match("^graphs%s+(%S+)$")
    if behavior then return studio.Editor.graphSnapshot(behavior) end
    if message:match("^%s*resetui%s*$") then return studio.Editor.resetUI() end
    local objectId=message:match("^%s*layout%s+(%S+)%s*$")
    if objectId then
        local g=R.Geometry(objectId)
        if not g then return "Нет загруженного объекта "..objectId end
        local r,u=g.rect,g.uiScale
        local actual=g.actual
        return ("%s logical %.3fx%.3f scale %.4f/%.4f native %.4f UI %.4f rect %.2f %.2f %.2f %.2f actual %s"):format(
            objectId,r.logicalX,r.logicalY,r.worldScaleX,r.worldScaleY,r.native,u,
            r.startX,r.startY,r.extentX,r.extentY,actual and ("%.2f %.2f %.2f %.2f"):format(
            actual.x,actual.y,actual.width,actual.height) or "?")
    end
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
    local id=message:match("^%s*bindings%s*(%S*)%s*$")
    if id then
        local stats=studio.GameData.Stats()
        local rows={("subscriptions=%d observations=%d updates=%d notifications=%d errors=%d ticker=%s"):format(
            stats.subscriptions,stats.observations,stats.updates,stats.notifications,stats.errors,tostring(stats.ticker))}
        if id~="" then
            local obj=studio.Model.index(data).objects[id]
            if not obj then return "Нет объекта "..id end
            for _,c in ipairs(obj.components) do
                if type(c.bindings)=="table" then
                    for k,b in pairs(c.bindings) do
                        local state,v,err=studio.Bindings.Status(c.id,k)
                        rows[#rows+1]=c.type.."."..k.." "..tostring(type(b)=="table" and b.source).." "..state..
                            " "..(err or studio.Bindings.Describe(v))
                    end
                end
            end
        end
        return table.concat(rows," / ")
    end
    local action = message:match("^%s*smoke%s+(%w+)%s*$")
    if not action and studio.SceneCommand then return studio.SceneCommand(message,data) end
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
    local operations = {load=R.LoadScene, unload=R.UnloadScene, remove=studio.RemoveSystemScene}
    if operations[action] then
        local ok, reason = operations[action](id)
        if not ok then return nil, reason end
        return "Smoke " .. action .. " OK"
    end
    local c = o.components[1]
    local instance = R.GetComponent(c.id)
    return id .. " " .. o.id .. " " .. c.id .. " x=" .. c.properties.anchoredPositionX ..
        " enabled=" .. tostring(scene.enabled) .. " active=" .. tostring(instance and instance.active or false)
end

function studio.SceneCommand(message,data)
    local text=message:match("^%s*(.-)%s*$"):gsub("^scene%s+","",1)
    local target,op=text:match('^"([^"]+)"%s+(%a+)$')
    local quoted=target~=nil
    if not quoted then target,op=text:match('^([^%s"]+)%s+(%a+)$') end
    if not target or not ({on=true,off=true,toggle=true,status=true})[op] then
        return nil,'/wuis scene "Имя" on|off|toggle|status'
    end
    local matches,scene={}
    for _,s in ipairs(data.scenes) do
        if quoted and studio.Editor.lower(s.name)==studio.Editor.lower(target)
            or not quoted and (s.id==target or s.alias==target:lower()) then
            matches[#matches+1]=s.name.." "..s.id
            scene=s
        end
    end
    if not scene then return nil,"Сцена не найдена" end
    if #matches>1 then return nil,"Уточните ID • "..table.concat(matches,", ") end
    local id=scene.id
    if op~="status" then
        if studio.Editor.open then return nil,"В Edit доступен status" end
        if not R.IsSceneLoaded(id) and op~="off" then
            if InCombatLockdown() then return nil,"Combat Lockdown" end
            if scene.pendingReview then return nil,"Не подтверждено доверие" end
            local ok,err=pcall(function()
                local idx=studio.Model.index(data)
                for _,obj in ipairs(scene.objects) do
                    for _,c in ipairs(obj.components) do
                        if c.enabled and c.type=="Behavior" and c.properties.graphId~="" then
                            local graph=assert(data.graphs[c.properties.graphId],"Нет графа")
                            studio.GraphRuntime.CheckOwners(idx,graph.id)
                        end
                    end
                end
            end)
            if not ok then return nil,tostring(err) end
            ok,err=R.LoadScene(id)
            if not ok then return nil,err end
        elseif R.IsSceneLoaded(id) then
            local ok,err=R.ShowScene(id,op=="on" or op=="toggle" and R.Hidden(id))
            if not ok then return nil,err end
        end
    end
    return matches[1].." • "..(not R.IsSceneLoaded(id) and "выгружена" or R.Hidden(id) and "загружена, скрыта" or "загружена, видна")
        ..(scene.pendingReview and " • требуется доверие" or "")..(studio.Editor.open and " • Edit" or "")
        ..(InCombatLockdown() and " • бой, загрузка и защищённые сцены заблокированы" or "")
end
