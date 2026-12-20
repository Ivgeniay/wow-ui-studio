local w = WoWUIStudio
local B, field = w.Builtins, w.Builtins.field
local ordinary, protected, serial = {}, {}, 0

local function acquire(owner, secure)
    local f = owner.surface
    if not f then
        local pool = secure and protected or ordinary
        f = table.remove(pool)
        if not f then
            if secure then
                serial = serial + 1
                f = CreateFrame("Button","WoWUIStudioAction"..serial,UIParent,"SecureActionButtonTemplate")
            else
                f = CreateFrame("Button",nil,UIParent)
            end
        end
        owner.surface = f
        f:Hide()
        f:SetParent(owner.frame)
        f:SetFrameLevel(owner.frame:GetFrameLevel()+4)
        f:SetAllPoints(owner.frame)
        f:RegisterForClicks("LeftButtonUp","RightButtonUp")
        f:EnableMouse(false)
        f.references, f.users = 0, 0
    end
    f.references = f.references + 1
    return f
end

local function surface(ctx)
    local instance = {}
    function instance:OnInit()
        self.frame = acquire(ctx.owner, ctx.secure)
    end
    function instance:OnEnable()
        local f = self.frame
        f.users = f.users + 1
        self.enabled = true
        if self.start then self:start(f) end
        f:EnableMouse(true)
        f:Show()
    end
    function instance:OnDisable()
        if not self.enabled then return end
        local f = self.frame
        if self.stop then self:stop(f) end
        self.enabled = nil
        f.users = f.users - 1
        if f.users == 0 then
            f:EnableMouse(false)
            f:Hide()
        end
    end
    function instance:OnDestroy()
        local f = self.frame
        if not f then return end
        self:OnDisable()
        self.callback, self.frame = nil, nil
        f.references = f.references - 1
        if f.references == 0 then
            ctx.owner.surface = nil
            f:ClearAllPoints()
            f:SetParent(UIParent)
            table.insert(ctx.secure and protected or ordinary, f)
        end
    end
    return instance
end

B.define("Button", {
    left=field("ЛКМ",true), right=field("ПКМ",true)
}, function(ctx, def)
    local button = surface(ctx)
    local p, script = def.properties, ctx.secure and "PostClick" or "OnClick"
    function button:Subscribe(callback)
        if self.callback then return nil, "Button already subscribed" end
        self.callback = callback
        return function()
            if self.callback == callback then self.callback = nil end
        end
    end
    local down
    function button:start(f)
        if not ctx.secure then
            f:SetScript("OnMouseDown",function(_,mouse)
                down={mouse=mouse,route=w.Chat.Capture()}
            end)
            f:SetScript("OnHide",function() down=nil end)
        end
        f:SetScript(script,function(_, mouse)
            local snapshot=down
            down=nil
            if not w.Runtime.Hidden(ctx.sceneId) and self.callback and ((mouse=="LeftButton" and p.left) or (mouse=="RightButton" and p.right)) then
                self.callback(ctx.owner.id, mouse,snapshot and snapshot.mouse==mouse and snapshot.route)
            end
        end)
    end
    function button:stop(f)
        down=nil
        if not ctx.secure then f:SetScript("OnMouseDown",nil) f:SetScript("OnHide",nil) end
        f:SetScript(script,nil)
    end
    return button
end)

local payload = {spell="spellId",item="itemId",macro="text"}
function B.validAction(a)
    if type(a) ~= "table" then return false end
    local key = payload[a.type]
    for k in pairs(a) do if k ~= "type" and k ~= key then return false end end
    if a.type == "none" then return true end
    if not key then return false end
    local v = a[key]
    if key == "text" then return type(v)=="string" and v:match("^/") and #v <= 255 end
    return type(v)=="number" and v%1==0 and v>0 and v<=2147483647
end
local function action(label)
    return field(label,{type="none"},{type="action",choices={"none","spell","item","macro"}})
end

B.define("SecureAction", {
    left=action("ЛКМ"), right=action("ПКМ"), shiftLeft=action("Shift + ЛКМ")
}, function(ctx, def)
    local button, attributes = surface(ctx), {}
    local p = def.properties
    local function configure(f, prefix, suffix, a)
        if a.type == "none" then return end
        local key, value = a.type
        if key == "spell" then value = GetSpellInfo(a.spellId)
        elseif key == "item" then value = "item:" .. a.itemId
        else key, value = "macrotext", a.text end
        if not value then return end
        local function set(name, v)
            local attr = prefix .. name .. suffix
            table.insert(attributes, attr)
            f:SetAttribute(attr,v)
        end
        set(key,value)
        set("type",a.type)
    end
    function button:start(f)
        for _, prefix in ipairs({"","ctrl-","alt-","shift-"}) do
            configure(f,prefix,"1",prefix=="shift-" and p.shiftLeft or p.left)
            configure(f,prefix,"2",p.right)
        end
    end
    function button:stop(f)
        for i=#attributes,1,-1 do
            f:SetAttribute(attributes[i],nil)
            attributes[i] = nil
        end
    end
    return button
end)

local bound, owners, live = {}, {}, {}
local paused = false
local function conflict(key, id)
    if type(GetBindingAction) ~= "function" or type(SetOverrideBindingClick) ~= "function"
        or type(ClearOverrideBindings) ~= "function" then return "override bindings unavailable" end
    for other, binding in pairs(live) do
        if other ~= id and binding.key == key then return "WUIS: " .. key .. " занята" end
    end
    if bound[key] and bound[key] ~= id then return "WUIS: " .. key .. " занята" end
    local action = GetBindingAction(key)
    if not bound[key] and (not action or action == "") then action = GetBindingAction(key,true) end
    if action and action ~= "" then return key .. " занята: " .. action end
end

function w.Runtime.CheckKey(key, id)
    local valid, reason = w.Components.GetType("KeyBinding").validate({key=key, mouseButton="LeftButton"})
    if not valid then return nil, reason end
    if key == "" then return true end
    local err = conflict(key,id)
    if err then return nil,err end
    return true
end

function w.CheckBindings(order, active)
    local pending = {}
    for _, obj in ipairs(order) do
        for _, c in ipairs(obj.components) do
            if c.type == "KeyBinding" and active[c.id] and c.properties.key ~= "" then
                local key = c.properties.key
                local err = conflict(key,c.id)
                if err then return nil, err end
                if pending[key] then return nil, "duplicate binding " .. key end
                pending[key] = true
            end
        end
    end
    return true
end

function w.Runtime.IsBound(id, key) return bound[key] == id and id ~= nil end

-- Keep logical reservations while native overrides are absent.
function w.Runtime.PauseBindings(value)
    if InCombatLockdown() then return nil, "Combat Lockdown" end
    paused = value
    local errors = {}
    for id, binding in pairs(live) do
        local ok, err = pcall(value and binding.release or binding.install, binding)
        if not ok then
            if not value then pcall(binding.release, binding) end
            errors[#errors+1] = id .. " " .. tostring(err)
        end
    end
    if #errors > 0 then return nil, table.concat(errors, ", ") end
    return true
end

function w.SceneBindings(scene,visible)
    for _,binding in pairs(live) do
        if binding.scene==scene then
            if visible then binding:install() else binding:release() end
        end
    end
end
B.define("KeyBinding", {
    key=field("Клавиша",""),
    mouseButton=field("Кнопка","LeftButton",{enum={"LeftButton","RightButton"}})
}, function(ctx, def)
    local p, binding = def.properties, {}
    binding.key,binding.scene = p.key,ctx.sceneId
    function binding:install()
        if self.owner or paused or w.Runtime.Hidden(ctx.sceneId) then return end
        local err = conflict(p.key, def.id)
        if err then error(err) end
        self.owner = table.remove(owners) or CreateFrame("Frame",nil,UIParent)
        local result = SetOverrideBindingClick(self.owner,false,p.key,ctx.owner.surface:GetName(),p.mouseButton)
        assert(result ~= false, "override binding rejected")
        bound[p.key] = def.id
    end
    function binding:release()
        if not self.owner then return end
        ClearOverrideBindings(self.owner)
        bound[p.key] = nil
        table.insert(owners,self.owner)
        self.owner = nil
    end
    function binding:OnEnable()
        if p.key == "" then return end
        live[def.id] = self
        if not paused then self:install() end
    end
    function binding:OnDisable()
        live[def.id] = nil
        self:release()
    end
    binding.OnDestroy = binding.OnDisable
    return binding
end, function(p)
    local key = p.key
    if key == "" then return true end
    local modifier, base = key:match("^(%u+)%-(.+)$")
    if modifier and modifier ~= "SHIFT" and modifier ~= "CTRL" and modifier ~= "ALT" then
        return nil, "invalid modifier"
    end
    base = base or key
    return base:match("^F[1-9]$") or base:match("^F1[0-2]$") or base:match("^[A-Z0-9]$"),
        "expected F1-F12 or A-Z/0-9 with optional SHIFT-, CTRL-, ALT-"
end)
