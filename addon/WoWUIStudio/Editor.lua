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
E.style={
    panel={.157,.169,.192,.99}, header={.133,.145,.165}, field={.098,.110,.129},
    edge={.275,.29,.329}, focus={.467,.718,1}, text={.875,.89,.914},
    muted={.627,.663,.71}, selected={.169,.322,.49}, command={.224,.243,.278}
}
local style=E.style
local function field(box,focused)
    if not box.border then
        local edge=box:CreateTexture(nil,"BACKGROUND")
        edge:SetPoint("TOPLEFT",box,"TOPLEFT",-1,1)
        edge:SetPoint("BOTTOMRIGHT",box,"BOTTOMRIGHT",1,-1)
        box.border=edge
        box.bg=box:CreateTexture(nil,"BORDER")
        box.bg:SetAllPoints(box)
    end
    tint(box,unpack(style.field))
    box.border:SetTexture(unpack(focused and style.focus or style.edge))
end

function E.simple(box,commit)
    local function accept()
        if box.editable and box:GetText()~=box.initial and E.open and not InCombatLockdown()
            and not E.peek and not E.hiding and not E.optionsOpen and not E.tool then
            local before=box.initial
            commit()
            if box.initial==before and box:GetText()~=before then
                box.border:SetTexture(.95,.3,.2,1)
                if E.graph and box.window=="graph" then
                    local v=E.graph
                    v.status.tip=(v.notice or "Ошибка ввода").." • было "..before
                    v.status.text:SetText(E.summary(v.status.tip,true))
                else E.note(E.status.tip.." • было "..before) end
            end
        end
    end
    box.commit=accept
    box:SetScript("OnEnterPressed",accept)
end

local function label(f)
    local text=f:CreateFontString(nil,"OVERLAY","GameFontHighlight")
    text:SetPoint("LEFT",f,"LEFT",5,0)
    text:SetPoint("RIGHT",f,"RIGHT",-5,0)
    text:SetHeight(20)
    text:SetJustifyH("LEFT")
    f.text=text
    return text
end

local hovered
local function leave()
    if hovered then hovered:SetScript("OnUpdate",nil) hovered=nil end
    if GameTooltip then GameTooltip:Hide() end
end
local function hover(f)
    leave()
    if E.treeDrag or not f.tip or not GameTooltip then return end
    local text=f.text
    if not f.explain and f.tip==text:GetText() and not (text.IsTruncated and text:IsTruncated()
        or text.GetStringWidth and text:GetStringWidth()>f:GetWidth()-10) then return end
    hovered=f
    local age=0
    f:SetScript("OnUpdate",function(_,dt)
        age=age+dt
        if age<.45 then return end
        f:SetScript("OnUpdate",nil)
        GameTooltip:SetOwner(f,f:GetLeft()>UIParent:GetWidth()/2 and "ANCHOR_LEFT" or "ANCHOR_RIGHT")
        GameTooltip:SetText(f.tip,1,1,1,true)
        GameTooltip:Show()
    end)
end
E.hover,E.leave=hover,leave
local function scroll(f,dy)
    f:SetVerticalScroll(math.max(0,math.min(f:GetVerticalScrollRange(),f:GetVerticalScroll()-dy*56)))
end
local function dispatch(f)
    leave()
    if f.run and not E.peek and (f.layoutSelector or E.guardForm(f.run)) then f.run() end
end
local function escape()
    if E.transfer then return E.closeTransfer() end
    if E.optionsOpen then return E.hideOptions() end
    if E.peek then return E.cancelPicking() end
    if E.focus and E.focus.box.commit then
        local box=E.focus.box
        box:SetText(box.initial) box:ClearFocus() return
    end
    if E.tool and not E.moving then return E.closeTool() end
    if E.graph and not E.moving then return E.cancelGraph() end
    if E.moving then
        E.moving=nil
        E.layoutRestore()
    else E.cancel() end
end
local function raise(f) E.raise(f.window) end
function E.fit(f,p)
    local extra=p.base and p:GetWidth()-p.base or 0
    local width=f.baseWidth+(f.stretch and extra or 0)
    f:SetWidth(width)
    if f.clip then f.clip:SetWidth(width) end
end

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
            tint(clip,unpack(style.field))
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
            f:SetScript("OnEditFocusGained",function(box) E.focusBox(box) field(box,true) end)
            f:SetScript("OnEditFocusLost",function(box) local real=E.focus and E.focus.box==box and box:IsVisible()
                E.blur(box)
                if E.open then field(box,false) end
                if real and box.commit then box.commit() end end)
            f:SetScript("OnHide",E.blur)
        else
            label(f)
            f:SetScript("OnEnter",hover)
            f:SetScript("OnLeave",leave)
            local glow=f:CreateTexture(nil,"HIGHLIGHT")
            f.glow=glow
            glow:SetAllPoints(f)
            glow:SetTexture(.45,.83,1,.18)
        end
    end
    f.window,f.baseWidth,f.homeX,f.homeY=panel.window,width,x,panel.y
    f.stretch=panel.base and x+width==panel.base-5
    local frame=f.clip or f
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT",panel,"TOPLEFT",x,-panel.y)
    if f.clip then
        frame:SetWidth(width)
        frame:SetHeight(height)
        frame:SetVerticalScroll(0)
        frame:Show()
    end
    E.fit(f,panel)
    f:SetHeight(height)
    f:Show()
    return f
end

function E.button(panel,x,width,title,run,selected)
    local f=slot(panel,"Button",x,width,25)
    f.explain=nil
    if f.band then f.band:Hide() end
    if run then f.glow:Show() else f.glow:Hide() end
    f:SetScript("OnMouseDown",run and function(b)
        if b.window then raise(b) end
        tint(b,.20,.32,.45)
    end or nil)
    f:SetScript("OnMouseUp",run and function(b) tint(b,unpack(b.baseColor)) end or nil)
    f:SetScript("OnClick",dispatch)
    if f.icon then f.icon:Hide() end
    f.run,f.tip,f.layoutSelector=run,title,nil
    f.text:SetText(title)
    local danger=title:find("Удалить объект") or title:find("Удалить сцену") or title:find("^Удалить") or title:find("^Подтвердить") or title=="Разорвать"
    f.baseColor=run and danger and {.38,.18,.18} or selected and style.selected or run and style.command or style.panel
    tint(f,unpack(f.baseColor))
    f.text:SetTextColor(unpack((selected or run) and style.text or style.muted))
    return f
end
function E.box(panel,x,width,value,multi)
    local f=slot(panel,multi and "Multi" or "EditBox",x,width,multi and 84 or 25)
    field(f,false)
    f.commit,f.previewColor,f.fieldKey=nil,nil,nil
    f.editable=true
    f:SetScript("OnMouseDown",raise)
    f:SetMultiLine(multi or false)
    f.initial=tostring(value)
    f:SetText(f.initial)
    f:SetCursorPosition(0)
    f:SetScript("OnEnterPressed",multi and function(box) box:Insert("\n") end or function() E.apply() end)
    return f
end
local function reset(panel)
    if panel.maskPreview then w.Shapes.hidePreview() end
    for kind,pool in pairs(panel.pools) do
        for i=1,pool.used do
            local f=pool[i]
            if kind~="Button" then f:SetScript("OnTextChanged",nil) f.editable=nil f:ClearFocus() end
            if f.clip then f.clip:Hide() end
            if hovered==f then leave() end
            f.run=nil
            f:Hide()
        end
        pool.used=0
    end
    panel.y=5
end
E.resetPanel=reset
local function side(root,key,title,width)
    local window=E.window(root,key,title)
    local f=CreateFrame("ScrollFrame",nil,window)
    f.window=key
    f:SetPoint("TOPLEFT",window,"TOPLEFT",0,-28)
    f:SetWidth(width)
    f:SetHeight(150)
    f:EnableMouse(true)
    f:SetScript("OnMouseDown",raise)
    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel",scroll)
    local panel=CreateFrame("Frame",nil,f)
    panel:SetWidth(width)
    panel:SetHeight(1)
    f:SetScrollChild(panel)
    panel.pools,panel.scroll,panel.window,panel.base={},f,key,width
    window.panel=panel
    return panel
end

local function setup()
    local root=CreateFrame("Frame",nil,UIParent)
    root:Hide()
    root:SetAllPoints(UIParent)
    root:SetFrameStrata("FULLSCREEN_DIALOG")
    E.windows={}
    E.tree=side(root,"tree","Иерархия",244)
    E.project=side(root,"project","Проект",244)
    E.info=side(root,"info","Инспектор",326)
    E.toolbox=side(root,"tool","• Текстуры и связи •",326)
    E.setupGraph(side(root,"graph","• NodeGraph •",326))
    local bar=E.window(root,"bar","WUIS   EDIT")
    bar.pools,bar.y={},3
    E.button(bar,104,94,"Иерархия",function() E.toggleWindow("tree") end)
    E.button(bar,201,98,"Инспектор",function() E.toggleWindow("info") end)
    E.button(bar,378,96,"Выйти из Edit",function() E.close() end,true)
    E.button(bar,302,73,"Проект",function() E.toggleWindow("project") end)
    bar.y=32
    E.button(bar,6,104,"+ Сцена",function() E.change(P.CreateScene,true,"Сцена") end)
    E.button(bar,114,124,"+ Объект",function()
        if not E.scene or E.locked then return E.note("Выберите пользовательскую сцену") end
        E.fold[E.id]=nil
        E.change(P.CreateObject,true,E.scene.id,"Объект",E.object and E.id)
    end)
    local view
    view=E.button(bar,242,112,"Вид  >",function()
        E.dropdown(view,{{1,"Контуры • "..({"Выбранное","Все","Скрыты"})[E.outlines]},
            {4,(E.grid and "[x] " or "[ ] ").."Сетка"},{5,(E.dim and "[x] " or "[ ] ").."Приглушить фон"},
            {6,E.solo and "Показать всё" or "Изолировать ветку"},{7,"Сбросить расположение"}},
            nil,function(i)
                if i==1 then E.cycleOutlines()
                elseif i==4 then E.grid=not E.grid
                elseif i==5 then E.dim=not E.dim
                elseif i==6 then
                    if not E.solo and not E.object then return E.note("Выберите объект") end
                    if E.solo then E.solo=nil else E.solo=E.id end
                    R.Isolate(E.solo)
                else return E.note(E.resetUI()) end
                E.canvas()
            end)
    end)
    local help=E.button(bar,358,116,"Справка",function() w.Help.Open() end)
    help.layoutSelector=true
    bar.y=61
    E.status=E.button(bar,6,354,"",function() E.details(E.status.tip) end)
    E.button(bar,364,110,"Подробнее",function() E.details(E.status.tip) end)
    local cancel=CreateFrame("Frame","WUISCancelEdit",root)
    cancel:Hide()
    cancel:SetScript("OnHide",function() if E.open and not E.resetting then escape() end end)
    table.insert(UISpecialFrames,"WUISCancelEdit")
    E.escape,E.root=cancel,root
end
function E.summary(text,err)
    local reason=text:gsub("^.-%.lua:%d+: ","")
    if reason~=text then return (reason:find("attempt to") and "Ошибка Lua • " or "Данные • ")..reason end
    if err then return "Граф • "..reason end
    return reason
end
function E.note(text)
    E.status.text:SetText(E.summary(tostring(text)))
    E.status.tip=text
end

function E.refresh(first)
    E.pendingInputs,E.layoutDirty=nil,nil
    E.hideOptions()
    E.stopSample()
    E.closeGraph()
    if E.tool then E.closeTool() end
    E.live={}
    E.blur()
    if E.moving then E.moving=nil E.layoutRestore() end
    E.stopTree()
    E.drag,E.apply,E.showSize=nil,nil,nil
    E.resetting=true
    E.escape:Hide()
    E.resetting=false
    E.rev=P.Revision()
    E.data=assert(P.Get())
    if E.template then E.data=w.Templates.document(E.template,E.data) end
    E.idx=w.Model.index(E.data)
    E.object=E.idx.objects[E.id]
    E.scene=E.idx.scenes[E.id] or (E.object and E.idx.owner[E.id])
    if not E.scene then E.id=nil end
    E.locked=E.scene and (E.scene.marker or E.scene.id=="wuis-smoke")
    local back=not E.template and E.back
    if back then E.component,E.resource,E.filter,E.back=back.component,back.resource,back.filter,nil end
    E.catalog()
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
    if back then
        E.info.scroll:SetVerticalScroll(back.scroll)
        E.tree.scroll:SetVerticalScroll(back.tree)
        E.project.scroll:SetVerticalScroll(back.project)
    end
    if E.menu or E.layoutDirty then E.escape:Show() end
    E.treeRev,E.treeId=E.rev,E.id
    if E.solo and not E.idx.objects[E.solo] then E.solo=nil end
    R.Isolate(E.solo)
    E.canvas()
    local path=E.scene and E.scene.name or "Готово"
    if E.object then path=path.." / "..E.object.name end
    if E.resource then path="Проект / "..E.data[E.resource.kind][E.resource.id].name end
    E.note(path..(E.solo and " • Изоляция" or "")..(E.layoutDirty and " • Черновик" or ""))
end
function E.cancel()
    if E.confirm then P.CancelDeletes() end
    E.menu,E.confirm,E.draft=nil,nil,nil
    E.refresh()
end
function E.select(id)
    if not E.guardForm() then return end
    if E.confirm then P.CancelDeletes() end
    if E.graphContext then E.closeGraph() end
    E.resource=nil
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
    local ok,err=E.execute(fn,...)
    if not ok then
        if E.rev~=P.Revision() then E.cancel() end
        E.note("|cffffa080Ошибка • "..tostring(err).."|r")
        return
    end
    local draft
    if E.tool and fn==P.SetBinding then draft=E.draft end
    E.pendingInputs,E.layoutDirty=nil,nil
    E.menu,E.confirm,E.draft=nil,nil,draft
    if selectResult then E.select(ok) else E.refresh() end
end

local function resume()
    if w.Shapes.compare then w.Shapes.compareLab(false) end
    w.Shapes.hidePreview()
    E.pending=nil
    w.Storage.CloseDraft()
    w.Views.StopSample()
    w.Views.Pause()
    w.GraphRuntime.Sync()
    local ok,err=R.PauseBindings(false)
    if not ok then DEFAULT_CHAT_FRAME:AddMessage("WUIS • Не восстановлены клавиши: "..err) end
end
function E.close(combat)
    E.closeTransfer()
    w.Help.Close(true)
    if not E.open then return "Play" end
    E.pendingInputs,E.layoutDirty=nil,nil
    E.hideOptions()
    E.solo,E.resource,E.back=nil,nil,nil
    R.Isolate(nil)
    E.leaveTemplate()
    E.closeGraph()
    E.moving,E.waitShift=nil,nil
    P.CancelDeletes()
    E.returnDelete=nil
    E.open,E.drag,E.menu,E.confirm,E.draft,E.apply=nil,nil,nil,nil,nil,nil
    E.blur()
    E.stopTree()
    E.tool=nil
    reset(E.toolbox)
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
    if event=="PLAYER_REGEN_DISABLED" then E.hideSnapshot() E.close(true)
    elseif event=="PLAYER_REGEN_ENABLED" and E.pending and not InCombatLockdown() then resume() end
end
local function update(_,dt)
    if InCombatLockdown() then E.close(true) return end
    if E.rev~=P.Revision() then E.cancel() return end
    E.workspaceUpdate()
    if E.graph then E.updateGraph() end
    if E.focus or E.waitShift then E.updatePicking() end
    E.elapsed=E.elapsed+dt
    if E.treeDrag then E.treePreview()
    elseif E.drag then E.preview()
    elseif E.elapsed>=.12 then E.elapsed=0 E.canvas() E.liveUpdate() end
end
function E.toggle()
    if E.open then return E.close() end
    if InCombatLockdown() then return nil,"Combat Lockdown" end
    if not P.Get() then return nil,"Проект недоступен • "..(w.Storage.LastError() or "Runtime") end
    local ok,err=pcall(function()
        E.hideSnapshot()
        if not E.root then setup() end
        if not E.layer then E.setupCanvas() end
        assert(R.PauseBindings(true))
        R.ShowForEdit()
        E.open,E.elapsed=true,0
        w.GraphRuntime.Pause()
        E.loadWorkspace()
        E.root:Show()
        E.refresh()
        E.layer:Show()
        E.root:SetScript("OnEvent",E.updatePicking)
        E.root:RegisterEvent("MODIFIER_STATE_CHANGED")
        E.root:SetScript("OnUpdate",update)
    end)
    if not ok then
        if E.open then E.close() else resume() end
        return nil,tostring(err)
    end
    return "Edit • только объекты WUIS, вне боя"
end
