local w = WoWUIStudio
local P,R = w.Project,w.Runtime
local E = {fold={},targets={}}
w.Editor = E

local function tint(f,r,g,b,a)
    if not f.bg then
        f.bg=f:CreateTexture(nil,"BACKGROUND")
        f.bg:SetAllPoints(f)
    end
    f.bg:SetTexture(r,g,b,a or 1)
end
E.tint=tint

local function label(f)
    local text=f:CreateFontString(nil,"OVERLAY","GameFontHighlight")
    text:SetPoint("LEFT",f,"LEFT",5,0)
    text:SetPoint("RIGHT",f,"RIGHT",-5,0)
    text:SetHeight(20)
    text:SetJustifyH("LEFT")
    f.text=text
    return text
end

local function hover(f)
    if not E.treeDrag and f.tip and GameTooltip then
        GameTooltip:SetOwner(f,"ANCHOR_CURSOR")
        GameTooltip:SetText(f.tip,1,1,1,true)
        GameTooltip:Show()
    end
end
local function leave()
    if GameTooltip then GameTooltip:Hide() end
end
local function scroll(f,dy)
    f:SetVerticalScroll(math.max(0,math.min(f:GetVerticalScrollRange(),f:GetVerticalScroll()-dy*56)))
end
local function dispatch(f)
    leave()
    if f.run then f.run() end
end
local function escape() E.cancel() end

-- One pool per container and control kind. Coordinates start at the top left.
local function slot(panel,kind,x,width,height)
    local pool=panel.pools[kind]
    if not pool then pool={used=0} panel.pools[kind]=pool end
    pool.used=pool.used+1
    local f=pool[pool.used]
    if not f then
        if kind=="Multi" then
            local clip=CreateFrame("ScrollFrame",nil,panel)
            clip:EnableMouseWheel(true)
            clip:SetScript("OnMouseWheel",scroll)
            tint(clip,.035,.055,.09)
            f=CreateFrame("EditBox",nil,clip)
            f:SetWidth(width)
            f:SetHeight(height)
            clip:SetScrollChild(f)
            f.clip=clip
            f:SetScript("OnCursorChanged",function(_,_,y,_,h)
                local top=clip:GetVerticalScroll()
                if -y<top then clip:SetVerticalScroll(-y)
                elseif -y+h>top+height then clip:SetVerticalScroll(-y+h-height) end
            end)
        else
            f=CreateFrame(kind,nil,panel)
        end
        pool[pool.used]=f
        if kind~="Button" then
            f:SetAutoFocus(false)
            f:SetFontObject(GameFontHighlight)
            f:SetTextInsets(5,5,3,3)
            f:SetScript("OnEscapePressed",escape)
            f:SetScript("OnEditFocusGained",function(box) E.focusBox(box) tint(box,.12,.29,.36) end)
            f:SetScript("OnEditFocusLost",function(box) E.blur(box) tint(box,.035,.055,.09) end)
            f:SetScript("OnHide",E.blur)
        else
            label(f)
            f:SetScript("OnEnter",hover)
            f:SetScript("OnLeave",leave)
            local glow=f:CreateTexture(nil,"HIGHLIGHT")
            glow:SetAllPoints(f)
            glow:SetTexture(.45,.83,1,.18)
        end
    end
    local frame=f.clip or f
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT",panel,"TOPLEFT",x,-panel.y)
    if f.clip then
        frame:SetWidth(width)
        frame:SetHeight(height)
        frame:SetVerticalScroll(0)
        frame:Show()
    end
    f:SetWidth(width)
    f:SetHeight(height)
    f:Show()
    return f
end

function E.button(panel,x,width,title,run,selected)
    local f=slot(panel,"Button",x,width,25)
    f:SetScript("OnMouseDown",nil)
    f:SetScript("OnMouseUp",nil)
    f:SetScript("OnClick",dispatch)
    f.run,f.tip=run,title
    f.text:SetText(title)
    if selected then tint(f,.04,.39,.45)
    elseif run then tint(f,.16,.23,.32)
    else tint(f,.09,.13,.19) end
    return f
end
function E.box(panel,x,width,value,multi)
    local f=slot(panel,multi and "Multi" or "EditBox",x,width,multi and 84 or 25)
    tint(f,.035,.055,.09)
    f.editable=true
    f:SetMultiLine(multi or false)
    f:SetText(tostring(value))
    f:SetCursorPosition(0)
    f:SetScript("OnEnterPressed",multi and function(box) box:Insert("\n") end or function() E.apply() end)
    return f
end
local function reset(panel)
    for kind,pool in pairs(panel.pools) do
        for i=1,pool.used do
            local f=pool[i]
            if kind~="Button" then f.editable=nil f:ClearFocus() end
            if f.clip then f.clip:Hide() end
            f.run=nil
            f:Hide()
        end
        pool.used=0
    end
    panel.y=5
end
local function side(root,edge,width)
    local f=CreateFrame("ScrollFrame",nil,root)
    f:SetPoint("TOP"..edge,root,"TOP"..edge,0,-66)
    f:SetPoint("BOTTOM"..edge,root,"BOTTOM"..edge,0,8)
    f:SetWidth(width)
    f:EnableMouse(true)
    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel",scroll)
    tint(f,.055,.08,.12,.96)
    local panel=CreateFrame("Frame",nil,f)
    panel:SetWidth(width)
    panel:SetHeight(1)
    f:SetScrollChild(panel)
    panel.pools,panel.scroll={},f
    return panel
end

local function toggle(panel)
    local f=panel.scroll
    if f:IsShown() then f:Hide() else f:Show() end
end
local function setup()
    local root=CreateFrame("Frame",nil,UIParent)
    root:Hide()
    root:SetAllPoints(UIParent)
    root:SetFrameStrata("FULLSCREEN_DIALOG")
    E.tree=side(root,"LEFT",244)
    E.info=side(root,"RIGHT",326)
    local bar=CreateFrame("Frame",nil,root)
    bar:SetPoint("TOPLEFT",root,"TOPLEFT")
    bar:SetPoint("TOPRIGHT",root,"TOPRIGHT")
    bar:SetHeight(62)
    bar:EnableMouse(true)
    tint(bar,.04,.065,.1,.98)
    bar.pools,bar.y={},5
    E.button(bar,6,135,"WUIS • Иерархия",function() toggle(E.tree) end)
    E.button(bar,145,98,"+ Сцена",function() E.change(P.CreateScene,true,"Сцена") end)
    E.button(bar,247,110,"+ Объект",function()
        if not E.scene or E.locked then return E.note("Выберите пользовательскую сцену") end
        E.fold[E.id]=nil
        E.change(P.CreateObject,true,E.scene.id,"Объект",E.object and E.id)
    end)
    E.button(bar,361,115,"Инспектор",function() toggle(E.info) end)
    local exit=E.button(bar,0,134,"Выйти из Edit",function() E.close() end,true)
    exit:ClearAllPoints()
    exit:SetPoint("TOPRIGHT",bar,"TOPRIGHT",-6,-5)
    bar.y=33
    E.status=E.button(bar,6,600,"")
    E.status:SetPoint("RIGHT",bar,"RIGHT",-6,0)
    local cancel=CreateFrame("Frame","WUISCancelEdit",root)
    cancel:Hide()
    cancel:SetScript("OnHide",function() if E.open and not E.resetting then escape() end end)
    table.insert(UISpecialFrames,"WUISCancelEdit")
    E.escape,E.root=cancel,root
end
function E.note(text)
    E.status.text:SetText(text)
    E.status.tip=text
end

function E.refresh(first)
    E.blur()
    E.stopTree()
    E.drag,E.apply=nil,nil
    E.resetting=true
    E.escape:Hide()
    E.resetting=false
    E.rev=P.Revision()
    E.data=assert(P.Get())
    E.idx=w.Model.index(E.data)
    E.object=E.idx.objects[E.id]
    E.scene=E.idx.scenes[E.id] or (E.object and E.idx.owner[E.id])
    if not E.scene then E.id=nil end
    E.locked=E.scene and (E.scene.marker or E.scene.id=="wuis-smoke")
    for _,panel in ipairs({E.tree,E.info}) do
        if panel==E.info or E.treeRev~=E.rev or E.treeId~=E.id then
            local offset=panel.scroll:GetVerticalScroll()
            reset(panel)
            if panel==E.tree then E.hierarchy(panel) else E.inspect(panel) end
            panel:SetHeight(panel.y+6)
            panel.scroll:UpdateScrollChildRect()
            panel.scroll:SetVerticalScroll(first and panel==E.info and 0 or math.min(offset,panel.scroll:GetVerticalScrollRange()))
        end
    end
    if E.menu then E.escape:Show() end
    E.treeRev,E.treeId=E.rev,E.id
    E.canvas()
    E.note("Edit только для объектов WUIS • Остальные действия игры доступны • Колесо для прокрутки")
end
function E.cancel()
    E.menu,E.confirm,E.draft=nil,nil,nil
    E.refresh()
end
function E.select(id)
    E.id,E.component,E.menu,E.confirm,E.draft=id,nil,nil,nil,nil
    local obj=E.idx.objects[id]
    while obj do
        E.fold[obj.parentId or E.idx.owner[id].id]=nil
        obj=E.idx.objects[obj.parentId]
    end
    E.refresh(true)
end
function E.change(fn,selectResult,...)
    if not E.open or InCombatLockdown() then return end
    if E.rev~=P.Revision() then E.cancel() return E.note("Проект изменился. Повторите операцию") end
    local ok,err=fn(...)
    if not ok then
        if E.rev~=P.Revision() then E.cancel() end
        E.note("|cffffa080Ошибка • "..tostring(err).."|r")
        return
    end
    E.menu,E.confirm,E.draft=nil,nil,nil
    if selectResult then E.select(ok) else E.refresh() end
end

local function resume()
    E.pending=nil
    local ok,err=R.PauseBindings(false)
    if not ok then DEFAULT_CHAT_FRAME:AddMessage("WUIS • Не восстановлены клавиши: "..err) end
end
function E.close(combat)
    if not E.open then return "Play" end
    E.open,E.drag,E.menu,E.confirm,E.draft,E.apply=nil,nil,nil,nil,nil,nil
    E.blur()
    E.stopTree()
    E.root:UnregisterAllEvents()
    E.root:SetScript("OnEvent",nil)
    E.root:SetScript("OnUpdate",nil)
    E.root:Hide()
    E.escape:Hide()
    E.layer:Hide()
    reset(E.info)
    if combat or InCombatLockdown() then
        E.pending=true
        DEFAULT_CHAT_FRAME:AddMessage("WUIS • Play. Клавиши проекта отключены до выхода из боя")
    else resume() end
    return "Play"
end
function E.event(event)
    if event=="PLAYER_REGEN_DISABLED" then E.close(true)
    elseif event=="PLAYER_REGEN_ENABLED" and E.pending and not InCombatLockdown() then resume() end
end
local function update(_,dt)
    if InCombatLockdown() then E.close(true) return end
    if E.rev~=P.Revision() then E.cancel() return end
    if E.focus then E.updateBook() end
    E.elapsed=E.elapsed+dt
    if E.treeDrag then E.treePreview()
    elseif E.drag then E.preview()
    elseif E.elapsed>=.12 then E.elapsed=0 E.canvas() end
end
function E.toggle()
    if E.open then return E.close() end
    if InCombatLockdown() then return nil,"Combat Lockdown" end
    if not P.Get() then return nil,"Проект недоступен • "..(w.Storage.LastError() or "Runtime") end
    local ok,err=pcall(function()
        if not E.root then setup() end
        if not E.layer then E.setupCanvas() end
        assert(R.PauseBindings(true))
        E.open,E.elapsed=true,0
        E.root:Show()
        E.refresh()
        E.layer:Show()
        E.root:SetScript("OnEvent",E.updateBook)
        E.root:RegisterEvent("MODIFIER_STATE_CHANGED")
        E.root:SetScript("OnUpdate",update)
    end)
    if not ok then
        if E.open then E.close() else resume() end
        return nil,tostring(err)
    end
    return "Edit • только объекты WUIS, вне боя"
end
