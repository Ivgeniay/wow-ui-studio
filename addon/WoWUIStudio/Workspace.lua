local E=WoWUIStudio.Editor
local keys={"tree","info","bar","tool","graph"}
local minimum={tree=244,info=326,bar=480,tool=326,graph=720}
local function viewport()
    return UIParent:GetWidth(),UIParent:GetHeight(),UIParent:GetEffectiveScale()
end
local function clamp(n,a,b)
    return math.max(a,math.min(n,b))
end
local function plain(t)
    return type(t)=="table" and getmetatable(t)==nil
end
local function number(n)
    return type(n)=="number" and n>-math.huge and n<math.huge
end
-- Fixed TOPLEFT coordinates in UIParent units. Copy only known scalar values.
local function layout(saved)
    local w,h=viewport()
    local t={version=1}
    if not plain(saved) or saved.version~=1 then saved={} end
    for _,key in ipairs(keys) do
        local v=saved[key]
        local bar=key=="bar"
        if not plain(v) then v={} end
        local width=bar and 480 or clamp(number(v.width) and v.width or (key=="graph" and 1040 or minimum[key]),minimum[key],math.max(w,minimum[key]))
        local height=bar and 90 or clamp(number(v.height) and v.height or (key=="tool" and 580 or h-104),key=="graph" and 360 or 150,h)
        local scale=math.min(1,w/width,h/height)
        local x=key=="tree" and 0 or (bar or key=="tool") and (w-width)/2 or w-width
        local y=bar and 0 or 96
        t[key]={width=width,height=height,hidden=not bar and key~="tool" and key~="graph" and v.hidden==true,
            x=clamp(number(v.x) and v.x or x,0,w-width*scale),
            y=clamp(number(v.y) and v.y or y,0,h-height*scale)}
    end
    return t
end
local function save()
    WoWUIStudioDB.editorWorkspace=layout(E.layout)
end
function E.raise(key)
    if E.peek or E.front==key then return end
    E.front=key
    -- Keep levels bounded even after repeated focus changes.
    local others={}
    for _,name in ipairs(keys) do
        if name~=key then table.insert(others,E.windows[name]) end
    end
    table.sort(others,function(a,b) return a:GetFrameLevel()<b:GetFrameLevel() end)
    for i,f in ipairs(others) do f:SetFrameLevel(10+20*(i-1)) end
    E.windows[key]:SetFrameLevel(90)
end
local function place(key)
    local f,v=E.windows[key],E.layout[key]
    local scale=math.min(1,E.vw/v.width,E.vh/v.height)
    f:SetScale(scale)
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT",UIParent,"TOPLEFT",v.x/scale,-v.y/scale)
    f:SetWidth(v.width)
    f:SetHeight(v.height)
    if f.panel then
        local p=f.panel
        local width=key=="graph" and 326 or v.width
        p.scroll:SetWidth(width)
        p.scroll:SetHeight(v.height-44)
        p:SetWidth(width)
        for _,pool in pairs(p.pools) do
            for i=1,pool.used do E.fit(pool[i],p) end
        end
        p.scroll:UpdateScrollChildRect()
        p.scroll:SetVerticalScroll(math.min(p.scroll:GetVerticalScroll(),p.scroll:GetVerticalScrollRange()))
    end
    if key=="graph" and not E.graph or key=="tool" and not E.tool or v.hidden or E.peek and not (key=="tree" and E.peek.tree) then f:Hide() else f:Show() end
end
function E.arrange()
    for _,key in ipairs(keys) do place(key) end
end
function E.loadWorkspace()
    E.vw,E.vh,E.vs=viewport()
    E.layout=layout(WoWUIStudioDB.editorWorkspace)
    E.front=nil
    E.windows.tree:SetFrameLevel(10)
    E.windows.info:SetFrameLevel(30)
    E.raise("bar")
    E.arrange()
    save()
end
function E.workspaceUpdate()
    local w,h,s=viewport()
    local d=E.moving
    if w~=E.vw or h~=E.vh or s~=E.vs then
        WoWUIStudio.Runtime.Relayout()
        if E.showSize then
            local g=WoWUIStudio.Runtime.Geometry(E.id)
            E.showSize(g and g.rect)
        end
        E.moving=nil
        E.vw,E.vh,E.vs=w,h,s
        E.layout=layout(WoWUIStudioDB.editorWorkspace)
        E.arrange()
    elseif d then
        local x,y=GetCursorPosition()
        local v=E.layout[d.key]
        local dx,dy=(x-d.x)/s,(d.y-y)/s
        if d.resize then
            v.width,v.height=d.width+dx,d.height+dy
        else
            v.x,v.y=d.left+dx,d.top+dy
        end
        E.layout=layout(E.layout)
        place(d.key)
    end
end
local function start(f,key)
    if key~="LeftButton" or E.peek or E.drag or E.treeDrag or E.moving or InCombatLockdown() then return end
    E.raise(f.window)
    local v=E.layout[f.window]
    local x,y=GetCursorPosition()
    E.moving={key=f.window,resize=f.resize,x=x,y=y,left=v.x,top=v.y,width=v.width,height=v.height}
    E.escape:Show()
end
local function finish(_,key)
    if key~="LeftButton" or not E.moving or InCombatLockdown() then return end
    E.workspaceUpdate()
    E.moving=nil
    save()
    if not E.tool and not E.menu and not E.confirm then
        E.resetting=true
        E.escape:Hide()
        E.resetting=false
    end
end
local function grip(f,key,title,resize)
    local g=CreateFrame("Frame",nil,f)
    g.window,g.resize=key,resize
    g:EnableMouse(true)
    g:SetScript("OnMouseDown",start)
    g:SetScript("OnMouseUp",finish)
    g:SetHeight(resize and 16 or 28)
    if resize then
        g:SetPoint("BOTTOMRIGHT",f,"BOTTOMRIGHT")
        g:SetWidth(24)
    else
        g:SetPoint("TOPLEFT",f,"TOPLEFT")
        if key=="bar" then g:SetWidth(100) else g:SetPoint("TOPRIGHT",f,"TOPRIGHT") end
    end
    E.tint(g,.08,.28,.36)
    local label=g:CreateFontString(nil,"OVERLAY","GameFontHighlight")
    label:SetAllPoints(g)
    label:SetText(title)
    return g
end
function E.window(root,key,title)
    local f=CreateFrame("Frame",nil,root)
    E.windows[key]=f
    f.window=key
    f:EnableMouse(true)
    f:SetScript("OnMouseDown",function() E.raise(key) end)
    E.tint(f,.04,.065,.1,.98)
    f.grip=grip(f,key,title)
    if key~="bar" then f.resize=grip(f,key,"//",true) end
    return f
end
function E.toggleWindow(key)
    local v=E.layout[key]
    if key=="info" and E.confirm then E.cancel() end
    v.hidden=not v.hidden
    if not v.hidden then E.raise(key) elseif key=="info" then E.blur() end
    place(key)
    save()
end
function E.resetUI()
    if not plain(WoWUIStudioDB) then return "База WUIS недоступна" end
    WoWUIStudioDB.editorWorkspace=layout()
    local message="Компоновка редактора сброшена. Пользовательские сцены не затронуты."
    if E.open and not InCombatLockdown() then
        E.moving=nil
        E.leaveTemplate()
        E.cancel()
        E.loadWorkspace()
        message=message.." Черновики отменены."
    end
    return message
end
function E.layoutRestore()
    E.layout=layout(WoWUIStudioDB.editorWorkspace)
    E.arrange()
end
