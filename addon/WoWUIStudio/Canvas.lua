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

local function markers(f,base,r,p)
    local function dot(i,x,y)
        local t=f.dots[i]
        t:ClearAllPoints()
        t:SetPoint("CENTER",UIParent,"BOTTOMLEFT",x,y)
        t:Show()
    end
    for i,k in ipairs({"anchorMin","anchorMax"}) do
        dot(i,base.startX+base.logicalX*base.worldScaleX*p[k.."X"],
              base.startY+base.logicalY*base.worldScaleY*p[k.."Y"])
    end
    dot(3,r.pivotX,r.pivotY)
end

function E.dimensions(r)
    local function brief(n) return (("%.3f"):format(n):gsub("0+$",""):gsub("%.$","")) end
    return brief(r.logicalX).." x "..brief(r.logicalY)
end
local function caption(f,r)
    local label=f.dimension
    local text=E.dimensions(r)
    label:SetText(text)
    local width=(label.GetStringWidth and label:GetStringWidth() or #text*7)+12
    local x=r.startX+(r.extentX-width)/2
    local y=r.startY-24
    local above=r.startY+r.extentY+5
    local function obstructed(top)
        if top<0 or top+19>UIParent:GetHeight() then return true end
        for _,item in ipairs(E.rectangles or {}) do
            local q=item.rect
            if item.id~=f.objectId and q.startX<x+width and q.startX+q.extentX>x and
                q.startY<top+19 and q.startY+q.extentY>top then
                local o=E.idx.objects[item.id]
                for _,c in ipairs(o.components) do
                    if c.type=="Button" or c.type=="SecureAction" then return true end
                end
            end
        end
    end
    if obstructed(y) then
        if not obstructed(above) then y=above
        elseif r.extentY>=24 then y=r.startY+3 end
    end
    local plate=f.plate
    plate:ClearAllPoints()
    plate:SetWidth(width)
    plate:SetPoint("BOTTOMLEFT",UIParent,"BOTTOMLEFT",
        math.max(0,math.min(UIParent:GetWidth()-width,x)),
        math.max(0,math.min(UIParent:GetHeight()-19,y)))
    plate:Show()
    label:Show()
end

function E.preview()
    local d=E.drag
    local x,y=GetCursorPosition()
    local g,p=d.g,d.props
    local now=R.Geometry(d.id)
    if not now or now.uiScale~=g.uiScale or now.x~=g.x or now.y~=g.y or
       now.width~=g.width or now.height~=g.height or E.rev~=P.Revision() or
       d.vw~=UIParent:GetWidth() or d.vh~=UIParent:GetHeight() then
        return E.cancel()
    end
    local u=g.uiScale
    local patch=w.Layout.drag(g.base,p,g.rect,(x-d.x)/u,(y-d.y)/u,d.resize)
    local candidate=w.Model.copy(p)
    for k,v in pairs(patch) do candidate[k]=v end
    local ok,r=w.Layout.validate(candidate)
    if ok then ok,r=pcall(w.Layout.solve,g.base,candidate) end
    if not ok then d.patch=nil E.note(r) return end
    d.patch=patch
    place(d.frame,{x=r.startX*u,y=r.startY*u,width=r.extentX*u,height=r.extentY*u})
    if E.outlines~=3 then markers(d.frame,g.base,r,p) caption(d.frame,r) end
    E.note(("X %.1f   Y %.1f   •   %s   •   Esc отменяет"):format(
        patch.anchoredPositionX,patch.anchoredPositionY,E.dimensions(r)))
end

local function down(f,mouse)
    if not E.open or E.treeDrag or E.drag or InCombatLockdown() then return end
    local target=f.target or f
    local id=target.objectId
    if E.rev~=P.Revision() then return E.cancel() end
    if mouse=="LeftButton" and E.pickObject(id,"Canvas") then return end
    if E.peek or E.moving then return end
    if E.id~=id then E.select(id) return end
    if not E.guardForm() then return end
    if E.managed(id) then return E.note("Положение задаёт Layout") end
    if E.locked or mouse~="LeftButton" or not E.object then return end
    local g=R.Geometry(id)
    if not g then return end
    local x,y=GetCursorPosition()
    local c=E.object.components[1]
    E.drag={vw=UIParent:GetWidth(),vh=UIParent:GetHeight(),id=id,frame=target,x=x,y=y,g=g,props=c.properties,cid=c.id,resize=f~=target}
    E.escape:Show()
end
local function up(_,mouse)
    if mouse~="LeftButton" or not E.drag or InCombatLockdown() then return end
    E.preview()
    local d=E.drag
    if not d then return end
    E.drag=nil
    local x,y=GetCursorPosition()
    if not d.patch or (x==d.x and y==d.y) then E.cancel() return end
    local changed=false
    for k,value in pairs(d.patch) do if value~=d.props[k] then changed=true end end
    if not changed then return E.cancel() end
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
        t:SetWidth(1)
        t:SetHeight(1)
        table.insert(f.edges,t)
    end
    f.dots={}
    for i=1,3 do
        local t=f:CreateTexture(nil,"OVERLAY")
        t:SetWidth(i==3 and 5 or 9)
        t:SetHeight(i==3 and 5 or 9)
        if i==3 then t:SetTexture(1,.75,.22,1) else t:SetTexture(.2,1,.65,.8) end
        f.dots[i]=t
    end
    local h=interactive(f)
    h.target,f.handle=f,h
    h:SetWidth(13)
    h:SetHeight(13)
    h:SetPoint("CENTER",f,"BOTTOMRIGHT")
    E.tint(h,unpack(E.style.focus))
    f.dimension=f:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    f.plate=f:CreateTexture(nil,"ARTWORK")
    f.plate:SetHeight(19)
    f.plate:SetTexture(.09,.1,.12,.92)
    f.dimension:SetPoint("CENTER",f.plate,"CENTER")
    f.dimension:SetTextColor(unpack(E.style.focus))
    return f
end
local grid={}
local gridW,gridH,visible
local function background()
    local layer=E.layer
    if not layer.dim then
        layer.dim=layer:CreateTexture(nil,"BACKGROUND")
        layer.dim:SetAllPoints(layer)
        layer.dim:SetTexture(.03,.04,.055,.38)
    end
    if E.dim then layer.dim:Show() else layer.dim:Hide() end
    local w,h=UIParent:GetWidth(),UIParent:GetHeight()
    if gridW==w and gridH==h and visible==E.grid then return end
    gridW,gridH,visible=w,h,E.grid
    local n=0
    if E.grid then
        for axis=1,2 do
            for i=0,(axis==1 and w or h),24 do
                n=n+1
                local t=grid[n] or layer:CreateTexture(nil,"BORDER")
                grid[n]=t
                t:ClearAllPoints()
                t:SetPoint("TOPLEFT",layer,"TOPLEFT",axis==1 and i or 0,axis==2 and -i or 0)
                t:SetWidth(axis==1 and 1 or w)
                t:SetHeight(axis==1 and h or 1)
                t:SetTexture(.76,.84,.96,i%120==0 and .17 or .08)
                t:Show()
            end
        end
    end
    for i=n+1,#grid do grid[i]:Hide() end
end
function E.canvas()
    background()
    local list={}
    for _,scene in ipairs(E.data.scenes) do
        for _,obj in ipairs(scene.objects) do
            local g=R.Geometry(obj.id)
            local ancestor=obj
            while E.solo and ancestor and ancestor.id~=E.solo do ancestor=E.idx.objects[ancestor.parentId] end
            if g and ancestor then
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
    E.rectangles=list
    for i,g in ipairs(list) do
        local f=E.targets[i] or make()
        E.targets[i],f.objectId=f,g.id
        local chosen=g.id==E.id
        f:SetFrameLevel(2*i)
        f.handle:SetFrameLevel(2*i+1)
        place(f,g)
        for _,edge in ipairs(f.edges) do
            if E.outlines~=3 and (chosen or E.outlines==2 or GetMouseFocus and GetMouseFocus()==f) then
                edge:SetTexture(.467,.718,1,chosen and 1 or .55)
                edge:Show()
            else edge:Hide() end
        end
        if chosen and E.outlines~=3 then
            caption(f,g.rect)
        else f.dimension:Hide() f.plate:Hide() end
        if E.outlines==3 then f.handle.bg:Hide() else f.handle.bg:Show() end
        if chosen and E.outlines~=3 then markers(f,g.base,g.rect,E.object.components[1].properties)
        else for _,t in ipairs(f.dots) do t:Hide() end end
        if chosen and not E.locked and not E.managed(g.id) then f.handle:Show() else f.handle:Hide() end
        f:Show()
    end
    for i=#list+1,#E.targets do E.targets[i]:Hide() end
end
