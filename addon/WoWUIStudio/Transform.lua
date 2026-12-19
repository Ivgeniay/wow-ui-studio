local pool, rows, total = {}, {}, 0
function WoWUIStudio.Runtime.Carriers() return total - #pool - #rows, #pool+#rows end
local L = WoWUIStudio.Layout
function WoWUIStudio.Viewport()
    return L.viewport(UIParent:GetWidth(),UIParent:GetHeight())
end

local function place(ctx,p)
    local parent = ctx.parent
    local base = parent and parent.rect or WoWUIStudio.Viewport()
    local r = L.solve(base,L.localProps(base,p,ctx.owner.slot))
    local f = ctx.owner.frame
    f:ClearAllPoints()
    f:SetScale(r.native/base.native)
    f:SetWidth(r.extentX/r.native)
    f:SetHeight(r.extentY/r.native)
    f:SetPoint("BOTTOMLEFT",parent and parent.frame or ctx.preview or UIParent,"BOTTOMLEFT",
        (r.startX-base.startX)/r.native,(r.startY-base.startY)/r.native)
    ctx.owner.rect,ctx.owner.base = r,base
    if ctx.owner.Mask or ctx.owner.Shape then WoWUIStudio.Shapes.resize(ctx.owner) end
end

-- Native frame inheritance carries ancestors. Only the direct parent's fill
-- belongs on this carrier. Keep slot visibility separate from both factors.
function WoWUIStudio.UpdateAlpha(owner)
    local a=(owner.groupAlpha or 1)*(owner.alphaParent and owner.alphaParent.passAlpha or 1)
    if owner.frame.SetAlpha then owner.frame:SetAlpha((owner.slotHidden or owner.isolatedOut) and 0 or a) end
end
function WoWUIStudio.PassAlpha(owner,a)
    owner.passAlpha=a
    for child in pairs(owner.alphaChildren or {}) do WoWUIStudio.UpdateAlpha(child) end
    if owner.frame.wuisClip then owner.frame.wuisClip:SetAlpha(a) end
end

local function create(ctx, def)
    local instance = {}
    local carriers=ctx.row and rows or pool
    function instance:OnInit()
        local parent = ctx.parent and ctx.parent.frame or ctx.preview or UIParent
        local f = table.remove(carriers)
        if not f then
            f = CreateFrame("Frame", nil, UIParent)
            total = total + 1
        end
        self.frame, ctx.owner.frame = f, f
        f:Hide()
        local parentOwner=ctx.parent
        if parentOwner then
            parentOwner.alphaChildren=parentOwner.alphaChildren or {}
            parentOwner.alphaChildren[ctx.owner]=true
            ctx.owner.alphaParent=parentOwner
        end
        WoWUIStudio.UpdateAlpha(ctx.owner)
        f:SetParent(parent)
        self:Relayout()
    end
    function instance:Relayout() place(ctx,def.properties) end
    function instance:OnEnable() self.frame:Show() end
    function instance:OnDisable() self.frame:Hide() end
    function instance:OnDestroy()
        local f = self.frame
        if not f then return end
        f:Hide()
        if ctx.parent then ctx.parent.alphaChildren[ctx.owner]=nil end
        f:ClearAllPoints()
        f:SetParent(UIParent)
        self.frame, ctx.owner.frame = nil, nil
        carriers[#carriers+1] = f
    end
    return instance
end

-- Register during safe bootstrap before project validation.
WoWUIStudio.RegisterTransform = function()
    return WoWUIStudio.Components.Register("Transform", {
        singleton=true, fields=WoWUIStudio.TransformFields, defaults=L.defaults, validate=L.validate, create=create})
end
