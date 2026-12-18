local w = WoWUIStudio
local B, specs = {}, {}
w.Builtins = B

function B.field(label, default, options)
    local f = options or {}
    f.label, f.default = label, default
    f.type = f.type or type(default)
    return f
end

local function valid(f, v)
    if f.type == "color" then
        if type(v) ~= "table" then return false end
        local count = 0
        for k, n in pairs(v) do
            if type(k) ~= "number" or k < 1 or k > 4 or k%1 ~= 0 or
               type(n) ~= "number" or not (n >= 0 and n <= 1) then return false end
            count = count + 1
        end
        return count == 4
    end
    if f.type == "action" then return B.validAction(v) end
    if f.type ~= type(v) then return false end
    if f.enum then
        for _, choice in ipairs(f.enum) do if choice == v then return true end end
        return false
    end
    if f.type == "number" then
        return v > -math.huge and v < math.huge and (not f.integer or v%1 == 0)
            and (not f.min or v >= f.min) and (not f.max or v <= f.max)
    end
    return true
end

function B.define(key, fields, create, check)
    local function defaults()
        local result = {}
        for k, field in pairs(fields) do result[k] = field.default end
        return w.Model.copy(result)
    end
    local function validate(props)
        for k in pairs(props) do
            if not fields[k] then return nil, "unknown field " .. key .. "." .. k end
        end
        for k, field in pairs(fields) do
            if not valid(field, props[k]) then return nil, "invalid " .. key .. "." .. k end
        end
        if check then return check(props) end
        return true
    end
    specs[key] = {singleton=true, fields=fields, defaults=defaults, validate=validate, create=create}
end

local field = B.field
local function anchor(label)
    return field(label,"CENTER",{enum={"CENTER","TOP","BOTTOM","LEFT","RIGHT",
        "TOPLEFT","TOPRIGHT","BOTTOMLEFT","BOTTOMRIGHT"}})
end
w.TransformFields = {
    x=field("X",0), y=field("Y",0), width=field("Ширина",64,{exclusiveMin=0}),
    height=field("Высота",64,{exclusiveMin=0}), scale=field("Масштаб",1,{exclusiveMin=0}),
    anchor=anchor("Точка"), relativeAnchor=anchor("Относительно")
}

local registered
function w.RegisterBuiltins()
    if registered then return end
    assert(w.RegisterTransform())
    for _, key in ipairs({"Texture","Text","Button","SecureAction","ProgressBar","Cooldown","KeyBinding"}) do
        assert(w.Components.Register(key, specs[key]))
    end
    registered = true
end
