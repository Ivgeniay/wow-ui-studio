local w=WoWUIStudio
local S,B=w.Shapes,w.Builtins
local field=B.field
local function fields(shape)
    local modes=shape and {"Rounded Rectangle","Rectangle","Capsule","Circle","Ellipse"}
        or {"Circle","Ellipse","Rounded Rectangle","Capsule"}
    local f={
        mode=field("Форма",modes[1],{enum=modes}),
        separate=field("Раздельные углы",false),
        quality=field("Детализация","Normal",{enum={"Low","Normal","High"}})
    }
    for _,k in ipairs({"radius","TL","TR","BL","BR"}) do
        f[k]=field(k=="radius" and "Радиус" or k,6,{min=0,max=1000000})
    end
    if shape then
        f.fillColor=field("Заливка",{.08,.32,.5,1},{type="color"})
        f.stroke=field("Толщина",0,{min=0,max=1000000})
        f.strokeColor=field("Обводка",{1,1,1,1},{type="color"})
        f.layer=field("Слой","BACKGROUND",{enum={"BACKGROUND","BORDER","ARTWORK","OVERLAY"}})
    else
        f.method=field("Метод","Auto",{enum={"Auto","Strips"}})
    end
    return f
end

-- Reserve for the fallback even when the portrait API is available.
function S.capacity(order,count)
    local weight,extra=0,0
    for _,o in ipairs(order) do
        for _,c in ipairs(o.components) do
            if c.enabled and (c.type=="Shape" or c.type=="Mask") then
                if (c.properties.stroke or 0)>0 then
                    weight,extra=weight+3,extra+6
                else weight=weight+1 end
            end
        end
    end
    if weight==0 then return 33 end
    local cap=math.floor((S.budget/count-extra)/weight)
    assert(cap>=3,"Shape/Mask • лимит 576 частей на View, уменьшите число строк или фигур")
    return math.min(33,cap)
end

local live={}
local allocated,plans=0,0
local function pool(frame,kind)
    local key="wuis"..kind.."Pool"
    if not frame[key] then frame[key]={used=0} end
    return frame[key]
end
local function clear(group)
    for i=1,group.used do
        local v=group[i]
        v:Hide()
        v:SetTexture(nil)
        v:SetVertexColor(1,1,1,1)
    end
    group.used=0
end
local function take(group,frame,layer)
    local i=group.used+1
    if not group[i] then
        group[i]=frame:CreateTexture(nil,layer)
        allocated=allocated+1
    end
    group.used=i
    local v=group[i]
    v:SetDrawLayer(layer)
    return v
end
local function position(v,f,x,y,width,height,n)
    v:ClearAllPoints()
    v:SetPoint("TOPLEFT",f,"TOPLEFT",x/n,-y/n)
    v:SetWidth(width/n)
    v:SetHeight(height/n)
end
local function tint(output,color)
    output.color=color
    local group=output.group
    if group then
        for i=1,group.used do
            if not group.parts or not group.parts[i].border then
                group[i]:SetVertexColor(unpack(color))
            end
        end
    end
end
local function stop(output)
    if output.group then clear(output.group) end
    output.group,output.method,output.reduced,output.note=nil,nil,nil,nil
end
local function draw(output)
    local owner,p=output.owner,output.props
    local f,r=owner.frame,owner.rect
    local texture=owner.image
    stop(output)
    if output.mask then
        if not texture or not texture.enabled then return end
        texture.view:Hide()
        output.color=texture.color
    end
    if not r or r.extentX<=0 or r.extentY<=0 then return end
    local width,height,n=r.extentX,r.extentY,r.native
    output.width,output.height,output.native=width,height,n
    output.uiScale=UIParent:GetEffectiveScale()
    local layer=output.mask and texture.props.layer or p.layer
    local round=p.mode=="Circle" or p.mode=="Ellipse"
    local path=output.mask and w.Assets.Resolve(texture.props)
    if output.mask then output.note=texture.warning end
    if output.mask and round and p.method=="Auto" then
        if type(SetPortraitToTexture)=="function" and type(path)=="string" and path~="" and not texture.warning then
            local group=pool(f,"Portrait")
            output.group=group
            local v=take(group,f,layer)
            local d=math.min(width,height)
            local a,b=width,height
            if p.mode=="Circle" then a,b=d,d end
            position(v,f,(width-a)/2,(height-b)/2,a,b,n)
            local ok,result=pcall(SetPortraitToTexture,v,path)
            if ok and result~=false then
                output.method="Portrait"
                v:SetVertexColor(unpack(output.color))
                v:Show()
                return
            end
            clear(group)
        end
        output.note="Нет портрета • полосы"
    end
    local group=pool(f,output.mask and "Mask" or "Shape")
    local cap=math.min(S.quality[p.quality],owner.shapeCap or 33)
    local scale=math.min(r.worldScaleX,r.worldScaleY)
    local pixel=1/output.uiScale
    local key=table.concat({width,height,n,scale,pixel,cap,p.mode,p.stroke or 0,
        p.separate and p.TL or p.radius,p.separate and p.TR or p.radius,
        p.separate and p.BL or p.radius,p.separate and p.BR or p.radius},"/")
    local changed=group.key~=key
    if changed then
        group.parts,group.reduced,group.dx,group.dy,group.w,group.h=S.plan(width,height,p,scale,pixel,cap)
        group.key=key
        plans=plans+1
    end
    output.reduced=group.reduced
    if output.mask and #group.parts==1 and p.mode=="Rounded Rectangle" and
        group.parts[1].x==0 and group.parts[1].right==width then
        output.method="Texture"
        texture.view:Show()
        return
    end
    output.group,output.method=group,"Strips"
    for i,a in ipairs(group.parts) do
        local v=take(group,f,layer)
        if changed or not v.wuisPlaced then
            position(v,f,a.x+group.dx,a.y+group.dy,a.right-a.x,a.bottom-a.y,n)
            v.wuisPlaced=true
        end
        if output.mask then
            output.note=w.Assets.Paint(v,texture.props,path) or output.note
            v:SetTexCoord(S.uv(a,group.w,group.h,0,1,0,1))
        else v:SetTexture(1,1,1,1) end
        v:SetVertexColor(unpack(a.border and p.strokeColor or output.color))
        v:Show()
    end
end

function S.image(instance,owner,p)
    local init,destroy=instance.OnInit,instance.OnDestroy
    instance.props,instance.color=p,p.color
    function instance:OnInit()
        init(self)
        self.view.wuisImage=self
        owner.image=self
    end
    function instance:OnEnable()
        self.enabled=true
        if owner.Mask then draw(owner.Mask) else self.view:Show() end
    end
    function instance:OnDisable()
        self.enabled=false
        if owner.Mask then stop(owner.Mask) end
        self.view:Hide()
    end
    function instance:OnDestroy()
        if self.view then self.view.wuisImage=nil end
        owner.image=nil
        destroy(self)
    end
    function instance:Tint(color)
        self.color=color
        self.view:SetVertexColor(unpack(color))
        if owner.Mask then tint(owner.Mask,color) end
    end
    return instance
end
local function create(ctx,c)
    local o,p=ctx.owner,c.properties
    local out={owner=o,props=p,mask=c.type=="Mask",color=p.fillColor,id=c.id}
    local instance={view=out}
    function instance:OnInit() end
    function instance:OnEnable()
        o[c.type],live[out]=out,true
        draw(out)
    end
    function instance:OnDisable()
        stop(out)
        o[c.type],live[out]=nil,nil
        if out.mask and o.image and o.image.enabled then o.image.view:Show() end
    end
    return instance
end
function S.resize(owner)
    local r=owner.rect
    local function resize(out)
        if out and (out.width~=r.extentX or out.height~=r.extentY or out.native~=r.native
            or out.uiScale~=UIParent:GetEffectiveScale()) then draw(out) end
    end
    resize(owner.Mask)
    resize(owner.Shape)
end
-- One independent, non-interactive inspector swatch. Use the applied geometry
-- (including pixel rounding), scaled only when positioning the native regions.
local preview
function S.hidePreview()
    if not preview then return end
    preview.frame:Hide()
    if InCombatLockdown() then return end
    stop(preview)
    preview.owner.image.view:SetTexture(nil)
    preview=nil
end
function S.preview(panel,id)
    local source
    for out in pairs(live) do
        if out.id==id and out.owner.id and out.method then source=out break end
    end
    if not source or not source.mask then return end
    local f=panel.maskPreview
    if not f then
        f=CreateFrame("Frame",nil,panel)
        panel.maskPreview=f
        f:EnableMouse(false)
        f.original=f:CreateTexture(nil,"ARTWORK")
        f.original:SetAllPoints(f)
    end
    local r=w.Model.copy(source.owner.rect)
    local factor=math.min(296/r.extentX,80/r.extentY)
    r.native=1/factor
    f:SetWidth(r.extentX*factor)
    f:SetHeight(r.extentY*factor)
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT",panel,"TOPLEFT",163-r.extentX*factor/2,-panel.y)
    panel.y=panel.y+r.extentY*factor+6
    local image=source.owner.image
    local target={view=f.original,enabled=true,color=image.color,props=image.props,warning=image.warning}
    w.Assets.Paint(f.original,image.props)
    f.original:SetVertexColor(unpack(image.color))
    preview={frame=f,mask=true,props=source.props,owner={frame=f,rect=r,image=target}}
    draw(preview)
    f:Show()
end

function S.stats()
    local used=0
    for out in pairs(live) do used=used+(out.group and out.group.used or 0) end
    if preview and preview.group then used=used+preview.group.used end
    return used,allocated-used,plans
end
function S.report(id)
    local lines,counts={},{}
    for out in pairs(live) do
        if id=="" or out.owner.id==id or out.owner.viewId==id or (out.owner.id and out.id==id) then
            local group=out.group
            local line=(out.owner.viewId and out.owner.viewId.." / " or "")..out.id.." • "..(out.method or "нет цели").." ×"..
                (group and group.used or out.method=="Texture" and 1 or 0)..
                (out.reduced and " • снижено" or "")..(out.note and " • "..out.note or "")
            counts[line]=(counts[line] or 0)+1
        end
    end
    for line,n in pairs(counts) do
        lines[#lines+1]=line..(n>1 and " • слотов "..n or "")
    end
    table.sort(lines)
    if id=="" then
        table.insert(lines,1,("Части %d • пул %d • расчёты %d"):format(S.stats()))
    end
    return #lines>0 and table.concat(lines,"\n") or "Нет активной формы"
end
B.define("Shape",fields(true),create)
B.define("Mask",fields(false),create)
B.bind("Shape","fillColor",function(out,p,d)
    if d.fillColor then tint(out,p.fillColor) end
end)
