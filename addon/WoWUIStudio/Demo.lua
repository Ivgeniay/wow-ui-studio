local w = WoWUIStudio
local P, R = w.Project, w.Runtime
local marker = "WoWUIStudio.BuiltInDemo.v1"
local white = "Interface\\Buttons\\WHITE8X8"
local shot = {type="spell",spellId=3044}
local mark = {type="spell",spellId=1130}
local layout = {
    {"Root","Transform","Texture","Text"},
    {"Progress","Transform","ProgressBar","Text"},
    {"Click","Transform","Texture","Text","Button"},
    {"Action","Transform","Texture","SecureAction","Cooldown","KeyBinding"}
}

local function find()
    local data, err = P.Get()
    if not data then return nil,err end
    local scene
    for _, s in ipairs(data.scenes) do
        if s.marker == marker then
            if scene then return nil,"duplicate demo marker" end
            scene = s
        end
    end
    if not scene then return end
    local mismatch = "BuiltInDemo изменена, команда отменена"
    if scene.name ~= "BuiltInDemo" or #scene.objects ~= #layout then return nil,mismatch end
    local parts = {}
    for i, row in ipairs(layout) do
        local o = scene.objects[i]
        if o.name ~= row[1] or #o.components ~= #row-1 or
            (i>1 and o.parentId ~= scene.objects[1].id) then return nil,mismatch end
        for j,c in ipairs(o.components) do
            if c.type ~= row[j+1] then return nil,mismatch end
            parts[c.type] = c
        end
    end
    return scene,nil,parts
end

local function build(id)
    local function object(name,parent,x,y,width,height)
        return assert(P.CreateObject(id,name,parent,{anchoredPositionX=x,anchoredPositionY=y,sizeDeltaX=width,sizeDeltaY=height}))
    end
    local function add(o,key,props) assert(P.AddComponent(o,key,props)) end
    local root = object("Root",nil,245,80,288,184)
    add(root,"Texture",{path=white,color={0.04,0.07,0.12,0.95},layer="BACKGROUND"})
    add(root,"Text",{text="WoW UI Studio — Demo",vertical="TOP",font="GameFontNormalLarge"})
    local bar = object("Progress",root,0,33,252,25)
    add(bar,"ProgressBar")
    add(bar,"Text",{text="Прогресс"})
    local click = object("Click",root,-40,-32,172,56)
    add(click,"Texture",{path=white,color={0.14,0.32,0.5,1}})
    add(click,"Text",{text="Нажми ЛКМ / ПКМ"})
    add(click,"Button")
    local action = object("Action",root,94,-32,56,56)
    add(action,"Texture",{sourceType="spell",spellId=3044})
    add(action,"SecureAction",{left=shot,right=mark,shiftLeft={type="spell",spellId=1130}})
    add(action,"Cooldown",{spellId=3044})
    add(action,"KeyBinding")
end

local unsubscribe
function w.RestoreDemo()
    if unsubscribe then unsubscribe() unsubscribe = nil end
    local scene, _, parts = find()
    if scene and R.IsSceneLoaded(scene.id) then
        unsubscribe = R.SubscribeClick(parts.Button.id,function(id,mouse)
            DEFAULT_CHAT_FRAME:AddMessage("WUIS " .. id .. " " .. mouse)
        end)
    end
end

local function status(scene,parts)
    local function entry(record, state)
        return record.id .. (state and state.active and "+" or "-")
    end
    for _, o in ipairs(scene.objects) do
        local line = o.name .. " " .. entry(o,R.GetObject(o.id))
        for _, c in ipairs(o.components) do
            line = line .. " " .. c.type .. "=" .. entry(c,R.GetComponent(c.id))
        end
        DEFAULT_CHAT_FRAME:AddMessage(line)
    end
    local key = parts.KeyBinding.properties.key
    local used, free = R.Carriers()
    local p = scene.objects[1].components[1].properties
    return string.format("%s enabled=%s loaded=%s x=%g y=%g value=%g/100 key=%s bound=%s frames=%d pool=%d left=%s",
        scene.id,tostring(scene.enabled),tostring(R.IsSceneLoaded(scene.id)),p.anchoredPositionX,p.anchoredPositionY,
        parts.ProgressBar.properties.value,key~="" and key or "-",tostring(R.IsBound(parts.KeyBinding.id,key)),
        used,free,parts.SecureAction.properties.left.type)
end

function w.DemoCommand(message)
    local action, arg = message:match("^%s*demo%s+(%w+)%s*(.-)%s*$")
    if arg ~= "" and action ~= "binding" and action ~= "value" and action ~= "item" then
        return nil,"Лишний аргумент"
    end
    if action ~= "status" and InCombatLockdown() then return w.CoreError("Combat Lockdown") end
    local scene, err, parts = find()
    if err then return nil,err end
    if action == "create" and not scene then
        local id, reason = P.CreateScene("BuiltInDemo",marker)
        if not id then return nil,reason end
        local ok, failure = pcall(build,id)
        if not ok then
            w.RemoveSystemScene(id)
            return nil,tostring(failure)
        end
        return "BuiltInDemo " .. id
    end
    if not scene then return "BuiltInDemo отсутствует" end
    if action=="status" then return status(scene,parts) end
    if action=="create" then return "BuiltInDemo " .. scene.id end
    local operations = {load=R.LoadScene,unload=R.UnloadScene,remove=w.RemoveSystemScene}
    local ok, reason
    if operations[action] then
        ok, reason = operations[action](scene.id)
        if ok then w.RestoreDemo() end
    elseif action=="value" then
        local value = tonumber(arg)
        if not value then return nil,"value 0..100" end
        ok, reason = P.SetComponentProperties(parts.ProgressBar.id,{value=value})
    elseif action=="binding" then
        local key = arg:upper()
        local free, conflict = R.CheckKey(key,parts.KeyBinding.id)
        if not free then return nil,conflict end
        ok, reason = P.SetComponentProperties(parts.KeyBinding.id,{key=key})
    elseif action=="macro" or action=="item" or action=="spell" then
        local left = shot
        if action=="macro" then left={type="macro",text='/run print("WUIS macro OK")'} end
        if action=="item" then left={type="item",itemId=tonumber(arg)} end
        ok, reason = P.SetComponentProperties(parts.SecureAction.id,{left=left})
    else
        return "demo create/load/unload/remove/status/value/binding/item/macro/spell"
    end
    if not ok then return nil,reason end
    return "BuiltInDemo " .. action .. " OK"
end
