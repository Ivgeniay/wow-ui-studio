local w=WoWUIStudio
local E,P,R=w.Editor,w.Project,w.Runtime

function E.setupCanvas()
    local layer=CreateFrame("Frame",nil,UIParent)
    layer:Hide()
    layer:SetAllPoints(UIParent)
    layer:SetFrameStrata("FULLSCREEN")
    E.layer=layer
end

local function place(f,g)
    local s=UIParent:GetEffectiveScale()
    f:ClearAllPoints()
    f:SetPoint("BOTTOMLEFT",UIParent,"BOTTOMLEFT",g.x/s,g.y/s)
    f:SetWidth(g.width/s)
    f:SetHeight(g.height/s)
end

local function fraction(anchor,lo,hi)
    if anchor:find(lo) then return 0 end
    if anchor:find(hi) then return 1 end
    return .5
end
function E.preview()
    local d=E.drag
    local x,y=GetCursorPosition()
    local g,p=d.g,d.props
    local now=R.Geometry(d.id)
    if not now or now.scale~=g.scale or now.x~=g.x or now.y~=g.y or
       now.width~=g.width or now.height~=g.height or E.rev~=P.Revision() then
        E.cancel()
        return
    end
    local dx,dy=(x-d.x)/g.scale,(y-d.y)/g.scale
    local patch={width=p.width,height=p.height}
    local box={x=g.x,y=g.y,width=g.width,height=g.height}
    if d.resize then
        patch.width,patch.height=math.max(1,p.width+dx),math.max(1,p.height-dy)
        dx,dy=patch.width-p.width,p.height-patch.height
        box.width,box.height=patch.width*g.scale,patch.height*g.scale
        box.y=g.y+dy*g.scale
        dx=dx*fraction(p.anchor,"LEFT","RIGHT")
        dy=dy*(1-fraction(p.anchor,"BOTTOM","TOP"))
    else
        box.x,box.y=g.x+x-d.x,g.y+y-d.y
    end
    patch.x,patch.y=p.x+dx,p.y+dy
    d.patch=patch
    place(d.frame,box)
    E.note(("X %.1f   Y %.1f   •   %.1f × %.1f   •   Esc отменяет"):format(patch.x,patch.y,patch.width,patch.height))
end

local function down(f,mouse)
    if not E.open or E.treeDrag or E.drag or InCombatLockdown() then return end
    local target=f.target or f
    local id=target.objectId
    if E.rev~=P.Revision() then return E.cancel() end
    if mouse=="LeftButton" and E.pickObject(id,"Canvas") then return end
    if E.peek or E.moving then return end
    if E.id~=id then E.select(id) return end
    if E.locked or mouse~="LeftButton" or not E.object then return end
    local g=R.Geometry(id)
    if not g then return end
    local x,y=GetCursorPosition()
    local c=E.object.components[1]
    E.drag={id=id,frame=target,x=x,y=y,g=g,props=c.properties,cid=c.id,resize=f~=target}
    E.escape:Show()
end
local function up(_,mouse)
    if mouse~="LeftButton" or not E.drag or InCombatLockdown() then return end
    E.preview()
    local d=E.drag
    if not d then return end
    E.drag=nil
    local x,y=GetCursorPosition()
    if x==d.x and y==d.y then E.cancel() return end
    E.canvas()
    E.change(P.SetComponentProperties,false,d.cid,d.patch)
end
local function interactive(parent)
    local f=CreateFrame("Frame",nil,parent)
    f:EnableMouse(true)
    f:SetScript("OnMouseDown",down)
    f:SetScript("OnMouseUp",up)
    return f
end
local function make()
    local f=interactive(E.layer)
    f.edges={}
    for _,pair in ipairs({{"TOPLEFT","TOPRIGHT"},{"BOTTOMLEFT","BOTTOMRIGHT"},
                          {"TOPLEFT","BOTTOMLEFT"},{"TOPRIGHT","BOTTOMRIGHT"}}) do
        local t=f:CreateTexture(nil,"OVERLAY")
        t:SetPoint(pair[1],f,pair[1])
        t:SetPoint(pair[2],f,pair[2])
        t:SetWidth(2)
        t:SetHeight(2)
        table.insert(f.edges,t)
    end
    local h=interactive(f)
    h.target,f.handle=f,h
    h:SetWidth(13)
    h:SetHeight(13)
    h:SetPoint("CENTER",f,"BOTTOMRIGHT")
    E.tint(h,1,.75,.22)
    return f
end
function E.canvas()
    local list={}
    for _,scene in ipairs(E.data.scenes) do
        for _,obj in ipairs(scene.objects) do
            local g=R.Geometry(obj.id)
            if g then
                g.id,g.order=obj.id,#list+1
                list[#list+1]=g
            end
        end
    end
    table.sort(list,function(a,b)
        if a.active~=b.active then return not a.active end
        if a.level~=b.level then return a.level<b.level end
        return a.order<b.order
    end)
    for i,g in ipairs(list) do
        local f=E.targets[i] or make()
        E.targets[i],f.objectId=f,g.id
        local chosen=g.id==E.id
        f:SetFrameLevel(2*i)
        f.handle:SetFrameLevel(2*i+1)
        place(f,g)
        for _,edge in ipairs(f.edges) do
            if chosen then edge:SetTexture(1,.75,.22,1)
            else edge:SetTexture(.23,.85,1,g.active and .8 or .32) end
        end
        if chosen and not E.locked then f.handle:Show() else f.handle:Hide() end
        f:Show()
    end
    for i=#list+1,#E.targets do E.targets[i]:Hide() end
end
