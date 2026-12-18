local pool, total = {}, 0
function WoWUIStudio.Runtime.Carriers() return total - #pool, #pool end
local anchors = {CENTER=true, TOP=true, BOTTOM=true, LEFT=true, RIGHT=true,
    TOPLEFT=true, TOPRIGHT=true, BOTTOMLEFT=true, BOTTOMRIGHT=true}

local function defaults()
    return {x=0, y=0, width=64, height=64, anchor="CENTER", relativeAnchor="CENTER", scale=1}
end

local function validate(p)
    local fields = defaults()
    for k in pairs(p) do
        if not fields[k] then return nil, "unknown Transform field " .. k end
    end
    for k, v in pairs(fields) do
        if type(p[k]) ~= type(v) or (type(v) == "number" and not (p[k] > -math.huge and p[k] < math.huge)) then return nil, "invalid Transform " .. k end
    end
    return anchors[p.anchor] and anchors[p.relativeAnchor] and
        p.width > 0 and p.height > 0 and p.scale > 0, "invalid Transform geometry"
end

local function create(ctx, def)
    local instance = {}
    function instance:OnInit()
        local p = def.properties
        local parent = ctx.parent and ctx.parent.frame or UIParent
        local f = table.remove(pool)
        if not f then
            f = CreateFrame("Frame", nil, UIParent)
            total = total + 1
        end
        self.frame, ctx.owner.frame = f, f
        f:Hide()
        f:SetParent(parent)
        f:SetScale(p.scale)
        f:SetWidth(p.width)
        f:SetHeight(p.height)
        f:SetPoint(p.anchor, parent, p.relativeAnchor, p.x, p.y)
    end
    function instance:OnEnable() self.frame:Show() end
    function instance:OnDisable() self.frame:Hide() end
    function instance:OnDestroy()
        local f = self.frame
        if not f then return end
        f:Hide()
        f:ClearAllPoints()
        f:SetParent(UIParent)
        self.frame, ctx.owner.frame = nil, nil
        pool[#pool+1] = f
    end
    return instance
end

-- Register during safe bootstrap before project validation.
WoWUIStudio.RegisterTransform = function()
    return WoWUIStudio.Components.Register("Transform", {
        singleton=true, fields=WoWUIStudio.TransformFields, defaults=defaults, validate=validate, create=create})
end
