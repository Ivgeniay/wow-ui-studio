local B = WoWUIStudio.Builtins
local field = B.field
local question = "Interface\\Icons\\INV_Misc_QuestionMark"
local white = "Interface\\Buttons\\WHITE8X8"
local function color(label, rgba)
    return field(label, rgba or {1,1,1,1}, {type="color",min=0,max=1})
end
local function spell()
    return field("ID заклинания",1,{integer=true,min=1,max=2147483647})
end

-- Cache each visual slot on its pooled carrier. Children never change owners.
local function visual(ctx, slot, make, setup, reset)
    local frame = ctx.owner.frame
    local instance = {}
    function instance:OnInit()
        local v = frame[slot] or make(frame)
        frame[slot], self.view = v, v
        v:Hide()
        v:ClearAllPoints()
        v:SetAllPoints(frame)
        setup(v, frame)
    end
    function instance:OnEnable() self.view:Show() end
    function instance:OnDisable() self.view:Hide() end
    function instance:OnDestroy()
        local v = self.view
        if not v then return end
        v:Hide()
        v:ClearAllPoints()
        reset(v)
    end
    return instance
end

B.define("Texture", {
    sourceType=field("Источник","path",{enum={"path","spell","asset"}}), path=field("Путь",question),
    assetId=field("Ресурс",nil,{type="string",optional=true}),
    spellId=spell(), color=color("Цвет"),
    uMin=field("uMin",0,{optional=true,min=0,max=1}),
    uMax=field("uMax",1,{optional=true,min=0,max=1}),
    vMin=field("vMin",0,{optional=true,min=0,max=1}),
    vMax=field("vMax",1,{optional=true,min=0,max=1}),

    layer=field("Слой","ARTWORK",{enum={"BACKGROUND","BORDER","ARTWORK","OVERLAY"}})
}, function(ctx, def)
    local p = def.properties
    local image
    image=visual(ctx, "wuisTexture", function(f) return f:CreateTexture(nil,p.layer) end,
        function(v)
            v:SetDrawLayer(p.layer)
            if v.SetTexCoord then v:SetTexCoord(p.uMin or 0,p.uMax or 1,p.vMin or 0,p.vMax or 1) end
            image.warning=WoWUIStudio.Assets.Paint(v,p)
            v:SetVertexColor(unpack(p.color))
        end, function(v)
            v:SetTexture(nil)
            v:SetVertexColor(1,1,1,1)
        end)
    return WoWUIStudio.Shapes.image(image,ctx.owner,p)
end, function(p)
    if (p.uMin or 0)>=(p.uMax or 1) or (p.vMin or 0)>=(p.vMax or 1) then return nil,"UV" end
    if p.sourceType=="asset" and (not p.assetId or #p.assetId>256) then return nil,"invalid assetId" end
    return p.path:match("^[%w_]+[\\/].+") and not p.path:find("[:%c]") and
        not p.path:find("..",1,true), "invalid WoW texture path"
end)

local function layer(parent, kind, level)
    local f = CreateFrame(kind, nil, parent)
    f:SetFrameLevel(parent:GetFrameLevel()+level)
    f:EnableMouse(false)
    return f
end

B.define("Text", {
    text=field("Текст",""), font=field("Шрифт","GameFontNormal",{enum={"GameFontNormal","GameFontHighlight","GameFontNormalLarge"}}),
    color=color("Цвет"), horizontal=field("По горизонтали","CENTER",{enum={"LEFT","CENTER","RIGHT"}}),
    vertical=field("По вертикали","MIDDLE",{enum={"TOP","MIDDLE","BOTTOM"}})
}, function(ctx, def)
    local p = def.properties
    return visual(ctx, "wuisText", function(f)
        local holder = layer(f,"Frame",3)
        holder.label = holder:CreateFontString(nil,"OVERLAY")
        holder.label:SetAllPoints(holder)
        return holder
    end, function(v, f)
        v:SetFrameLevel(f:GetFrameLevel()+3)
        local label = v.label
        label:SetFontObject(_G[p.font] or GameFontNormal)
        label:SetTextColor(unpack(p.color))
        label:SetJustifyH(p.horizontal)
        label:SetJustifyV(p.vertical)
        label:SetText(p.text)
    end, function(v)
        v.label:SetText("")
        v.label:SetTextColor(1,1,1,1)
    end)
end)

B.define("ProgressBar", {
    min=field("Минимум",0), max=field("Максимум",100), value=field("Значение",60),
    fillColor=color("Заливка",{0.12,0.68,0.56,1}), backgroundColor=color("Фон",{0.08,0.1,0.14,1}),
    orientation=field("Направление","HORIZONTAL",{enum={"HORIZONTAL","VERTICAL"}})
}, function(ctx, def)
    local p = def.properties
    local instance = visual(ctx, "wuisBar", function(f)
        local bar = layer(f,"StatusBar",1)
        bar.bg = bar:CreateTexture(nil,"BACKGROUND")
        bar.bg:SetAllPoints(bar)
        bar.bg:SetTexture(white)
        bar:SetStatusBarTexture(white)
        return bar
    end, function(bar, f)
        bar:SetFrameLevel(f:GetFrameLevel()+1)
        bar.bg:SetVertexColor(unpack(p.backgroundColor))
        bar:SetStatusBarColor(unpack(p.fillColor))
        bar:SetOrientation(p.orientation)
        bar:SetMinMaxValues(p.min,p.max)
        bar:SetValue(p.value)
    end, function(bar)
        bar:SetMinMaxValues(0,100)
        bar:SetValue(0)
        bar:SetStatusBarColor(1,1,1,1)
        bar.bg:SetVertexColor(1,1,1,1)
    end)
    function instance:SetProgress(value)
        if type(value) ~= "number" or not (value >= p.min and value <= p.max) then
            return nil, "value outside range"
        end
        self.view:SetValue(value)
        return true
    end
    return instance
end, function(p)
    return p.min < p.max and p.value >= p.min and p.value <= p.max, "value outside range"
end)

B.define("Cooldown", {spellId=spell()}, function(ctx, def)
    local function refresh(v)
        local name = GetSpellInfo(def.properties.spellId)
        if name then
            local start, duration, enabled = GetSpellCooldown(name)
            if enabled == 1 and start and start > 0 and duration and duration > 0
                and start + duration > GetTime() then
                v:SetCooldown(start,duration)
                return
            end
        end
        v:SetCooldown(0,0)
    end
    local function clear(v)
        v:UnregisterAllEvents()
        v:SetScript("OnEvent",nil)
        v:SetCooldown(0,0)
        v:Hide()
    end
    local instance = visual(ctx, "wuisCooldown", function(f) return layer(f,"Cooldown",2) end,
        function(v,f) v:SetFrameLevel(f:GetFrameLevel()+2) end, clear)
    function instance:OnEnable()
        local v = self.view
        v:RegisterEvent("SPELL_UPDATE_COOLDOWN")
        v:RegisterEvent("SPELLS_CHANGED")
        v:SetScript("OnEvent",refresh)
        v:Show()
        refresh(v)
    end
    function instance:OnDisable() clear(self.view) end
    return instance
end)

-- Only these presentation operations are reachable from live data.
B.bind("Text","text color",function(v,p,d)
    if d.text then v.label:SetText(p.text) end
    if d.color then v.label:SetTextColor(unpack(p.color)) end
end)
B.bind("Texture","color",function(v,p,d)
    if d.color then v.wuisImage:Tint(p.color) end
end)
B.bind("ProgressBar","min max value fillColor",function(v,p,d)
    if d.min or d.max then v:SetMinMaxValues(p.min,p.max) end
    if d.value or d.min or d.max then v:SetValue(p.value) end
    if d.fillColor then v:SetStatusBarColor(unpack(p.fillColor)) end
end)
