local w=WoWUIStudio
local H,E=w.Help,w.Editor
local root,tree,body,search
local past,future,expanded,regions={},{},{},{}
local current,mark,layout,drag,query=nil,nil,nil,nil,""
local navigate,controls,ready
local phase,lastError,target="idle","-","-"
local function report(stage,err)
    lastError=stage.." ["..target.."] "..tostring(err)
    DEFAULT_CHAT_FRAME:AddMessage("WUIS • "..lastError)
    return nil,lastError
end
local function guard(fn,...)
    local ok,result=pcall(fn,...)
    if ok then return result end
    H.Close()
    return report(phase,result)
end
-- Explicit ordering within the editor stratum, above the active window (110).
local function above(f,parent)
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetFrameLevel(parent:GetFrameLevel()+1)
    f:Show()
    return f
end
local function clamp(n,a,b) return math.max(a,math.min(b,n)) end
local function dimension(key,default,a,b)
    local n=layout[key]
    layout[key]=clamp(type(n)=="number" and n>-math.huge and n<math.huge and n or default,a,b)
    return layout[key]
end
local function scroll(p,dy)
    p:SetVerticalScroll(clamp(p:GetVerticalScroll()-dy*52,0,p:GetVerticalScrollRange()))
end
local function panel()
    local s=above(CreateFrame("ScrollFrame",nil,controls),controls)
    s:EnableMouseWheel(true)
    s:SetScript("OnMouseWheel",scroll)
    local p=CreateFrame("Frame",nil,s)
    p.pools,p.scroll,p.y={},s,5
    p:SetWidth(1) p:SetHeight(1)
    s:SetScrollChild(p)
    above(p,s)
    return p
end
local function command(p,x,width,label,fn,selected)
    local f=E.button(p,x,width,label,fn,selected)
    f.layoutSelector=true
    return above(f,p)
end
local function row(p,label,fn,selected,indent)
    local x=indent or 5
    local f=command(p,x,p:GetWidth()-x-5,label,fn,selected)
    p.y=p.y+28
    return f
end
local function paragraph(text)
    local f=row(body,text)
    local label=f.text
    label:SetHeight(0)
    local h=label.GetStringHeight and label:GetStringHeight() or math.ceil(#text*6/body:GetWidth())*16
    h=math.max(22,h+9)
    f:SetHeight(h) label:SetHeight(h)
    label:SetTextColor(unpack(E.style.text))
    body.y=body.y+h-20
    f.tip=nil
end
local function finish(p,y)
    p:SetHeight(p.y+14)
    p.requested=y or 0
    p.scroll:UpdateScrollChildRect()
    p.scroll:SetVerticalScroll(clamp(y or 0,0,p.scroll:GetVerticalScrollRange()))
end
local sections={"Начало работы","Сцены и проект","Верстка","Компоненты","Визуальное программирование",
    "Альманах нод","Рецепты","Отладка","Команды"}
local function topics()
    phase="topics"
    local offset=tree.scroll:GetVerticalScroll()
    E.resetPanel(tree)
    local selected
    local function topic(p)
        if p.id==current.id then selected=tree.y end
        row(tree,p.title,function() navigate({id=p.id}) end,p.id==current.id,p.category and 24 or 14)
    end
    for _,section in ipairs(sections) do
        local groups,items={},{}
        for _,p in ipairs(H.order) do
            if p.section==section and (query=="" or H.matches(p,query)) then
                if p.category then
                    groups[p.category]=groups[p.category] or {}
                    table.insert(groups[p.category],p)
                else table.insert(items,p) end
            end
        end
        if next(groups) or #items>0 then
            local open=expanded[section] or query~=""
            row(tree,(open and "- " or "+ ")..section,function()
                expanded[section]=not expanded[section] guard(topics)
            end)
            if open then
                for _,p in ipairs(items) do topic(p) end
                for _,category in ipairs(w.State.Keys(groups)) do
                    local visible=expanded[category] or query~=""
                    row(tree,(visible and "- " or "+ ")..category,function()
                        expanded[category]=not expanded[category] guard(topics)
                    end,false,14)
                    if visible then for _,p in ipairs(groups[category]) do topic(p) end end
                end
            end
        end
    end
    if tree.y==5 then row(tree,"Нет совпадений") end
    if selected and query=="" and (selected<offset or selected+28>offset+tree.scroll:GetHeight()) then offset=selected-40 end
    finish(tree,offset)
end
local function highlight(v,port)
    local linked={}
    for _,edge in ipairs(v.g.edges) do
        local a,b=v.pins[edge.from..">"..edge.out],v.pins[edge.to.."<"..edge.input]
        if port and (port==a or port==b) then linked[a],linked[b]=true,true end
        for i=edge.first or 1,edge.last or 0 do
            local f=v.wires[i]
            if f.SetAlpha then f:SetAlpha((not port or port==a or port==b) and 1 or .18) end
        end
    end
    for _,p in ipairs(v.allPins) do
        if p.button then
            if p==port or linked[p] then E.tint(p.button,.22,.46,.64)
            else E.tint(p.button,unpack(p.button.normal)) end
        end
    end
end
local function diagram(i,v)
    local r=regions[i]
    if not r then
        local clip=CreateFrame("ScrollFrame",nil,body)
        clip:Hide()
        clip:SetFrameStrata("FULLSCREEN_DIALOG")
        clip:SetFrameLevel(body:GetFrameLevel()+1)
        local canvas=CreateFrame("Frame",nil,clip)
        canvas:SetWidth(1) canvas:SetHeight(1)
        clip:SetScrollChild(canvas)
        above(canvas,clip)
        E.tint(canvas,.055,.074,.10)
        r={clip=clip,cards={},segments={}}
        r.render=E.graphRenderer(canvas,clip,r.cards,r.segments)
        regions[i]=r
    end
    r.v=v
    local clip=r.clip
    v.width=body:GetWidth()-12
    v.height=math.min(340,v.tall+18)
    local fit=math.min(1,(v.width-12)/v.wide,(v.height-12)/v.tall)
    v.view={x=6,y=6,zoom=fit}
    v.follow=function(key) navigate({id=key}) end
    v.highlight=function(port) highlight(v,port) end
    local function move(dx,dy,z)
        local a=v.view
        a.zoom=z or a.zoom
        a.x=clamp(a.x+dx,v.width-v.wide*a.zoom-6,6)
        a.y=clamp(a.y+dy,v.height-v.tall*a.zoom-6,6)
        r.render(v)
    end
    local function control(x,width,title,fn)
        command(body,x,width,title,function()
            local ok,err=pcall(fn)
            if not ok then report("diagram "..i,err) end
        end)
    end
    control(6,72,"Обзор",function() move(0,0,fit) end)
    control(82,40,"+",function() move(0,0,math.min(1.5,v.view.zoom+.25)) end)
    control(126,40,"-",function() move(0,0,math.max(fit,v.view.zoom-.25)) end)
    control(170,38,"<",function() move(95,0) end)
    control(212,38,">",function() move(-95,0) end)
    control(254,50,"Вверх",function() move(0,95) end)
    control(308,50,"Вниз",function() move(0,-95) end)
    body.y=body.y+30
    clip:ClearAllPoints()
    clip:SetPoint("TOPLEFT",body,"TOPLEFT",6,-body.y)
    r.render(v)
    clip:Show()
    body.y=body.y+v.height+12
end
local function release(only)
    for i,r in pairs(regions) do
        if r.v and (not only or i==only) then
            r.clip:Hide()
            for _,card in ipairs(r.cards) do
                card.record=nil
                for _,b in ipairs(card.pools.Button or {}) do
                    b:SetScript("OnEnter",nil) b:SetScript("OnLeave",nil) b:SetScript("OnClick",nil)
                end
            end
            -- Context history may retain the example document. Drop its UI references.
            local v=r.v
            v.follow,v.highlight,v.wires,v.pins,v.ports,v.allPins,v.inputs=nil,nil,nil,nil,nil,nil,nil
            r.v=nil
        end
    end
end
local function article()
    phase="article"
    release()
    E.resetPanel(body)
    local i=0
    row(body,H.pages[current.id].title,nil,true)
    for _,block in ipairs(H.blocks(current)) do
        if type(block)=="string" then paragraph(block)
        elseif block.link then row(body,"> "..H.pages[block.link].title,function() navigate({id=block.link}) end)
        elseif block.diagram then
            row(body,"Демонстрация • заголовок открывает статью")
            i=i+1
            local pool=body.pools.Button
            local used,y=pool.used,body.y
            local ok,err=pcall(diagram,i,block.diagram)
            if ok then
                block.diagram.offset=y
            else
                release(i)
                for j=used+1,pool.used do
                    local b=pool[j]
                    if b then b.run=nil b:Hide() end
                end
                pool.used,body.y=used,y
                block.diagram.highlight=nil
                report("diagram "..i,err)
                paragraph("Схема недоступна")
            end
        elseif block.port then
            row(body,block.label,block.target.highlight and function()
                local v=block.target
                v.highlight(v.pins[block.port])
                body.scroll:SetVerticalScroll(v.offset or 0)
            end)
        elseif block.alpha then
            for _,a in ipairs({.5,.25}) do
                local f=row(body,(a==.5 and "Родитель • " or "Ребёнок • ")..a*100 .."%")
                E.tint(f,.15,.65,.95,a)
            end
        end
    end
    finish(body,current.offset)
end
local function remember()
    if current then current.offset=body.scroll:GetVerticalScroll() end
end
local function push(stack,entry)
    if #stack>=24 then table.remove(stack,1) end
    stack[#stack+1]=entry
end
local function visit(entry,history)
    phase,target="navigate",entry.id
    remember()
    if not history then
        if current then push(past,current) end
        future={}
    end
    current=entry
    H.current=current.id
    local page=H.pages[entry.id]
    expanded[page.section]=true
    if page.category then expanded[page.category]=true end
    if query~="" and not H.matches(page,query) then query="" search:SetText("") end
    topics() article()
end
navigate=function(entry,history) return guard(visit,entry,history) end
local function history(from,to)
    if #from==0 then return end
    push(to,current)
    navigate(table.remove(from),true)
end
local function place()
    phase="place"
    local sw,sh=UIParent:GetWidth(),UIParent:GetHeight()
    assert(sw>0 and sh>0,"UIParent")
    local width=dimension("width",980,670,math.max(670,sw))
    local height=dimension("height",660,350,math.max(350,sh))
    local ratio=math.min(1,sw/width,sh/height)
    local left=dimension("left",242,180,width-390)
    local x=dimension("x",(sw-width*ratio)/2,0,sw-width*ratio)
    local y=dimension("y",(sh-height*ratio)/2,0,sh-height*ratio)
    root:SetScale(ratio)
    root:SetWidth(width) root:SetHeight(height)
    root:ClearAllPoints()
    root:SetPoint("TOPLEFT",UIParent,"TOPLEFT",x/ratio,-y/ratio)
    root.move:SetWidth(width-580)
    root.divider:ClearAllPoints()
    root.divider:SetPoint("TOPLEFT",root,"TOPLEFT",left,-42)
    root.divider:SetHeight(height-65)
    for _,p in ipairs({tree,body}) do
        local size=p==tree and left-6 or width-left-16
        p:SetWidth(size)
        p.scroll:SetWidth(size) p.scroll:SetHeight(height-65)
        p.scroll:ClearAllPoints()
        p.scroll:SetPoint("TOPLEFT",root,"TOPLEFT",p==tree and 5 or left+10,-42)
    end
end
local function reflow()
    remember()
    place()
    topics()
    article()
end
local function save()
    local db=WoWUIStudioDB
    if type(db)=="table" then
        db.editorWorkspace=db.editorWorkspace or {version=1}
        if type(db.editorWorkspace)=="table" then db.editorWorkspace.help=w.Model.copy(layout) end
        if E.layout then E.layout.help=layout end
    end
end
local function stop()
    drag=nil
    root:SetScript("OnUpdate",nil)
end
local active,restoreEscape
local function cleanup()
    if not active then return end
    active=false
    local saved=mark
    mark=nil
    stop()
    E.leave()
    if search:HasFocus() then search:ClearFocus() end
    remember()
    release()
    for _,p in ipairs({body,tree}) do
        -- A failed CreateFrame can interrupt slot() after it increments used.
        local pool=p.pools.Button
        if pool then pool.used=math.min(pool.used,#pool) end
        E.resetPanel(p)
    end
    if restoreEscape and E.open and not InCombatLockdown() then E.escape:Show() end
    restoreEscape=nil
    if saved and saved.graph==E.graph and saved.revision==E.rev and saved.owner==E.id
        and saved.component==E.component and saved.key==saved.box.fieldKey
        and E.open and not E.focus and not InCombatLockdown() and saved.box:GetText()==saved.text then
        E.restoreBookmark(saved)
    end
end
function H.Close(cancel)
    if cancel then mark=nil end
    if root and root:IsShown() then root:Hide() end
    cleanup()
end
function H.Resize()
    if active and not InCombatLockdown() then stop() guard(reflow) end
end
local function grip(mode)
    local f=above(CreateFrame("Frame",nil,controls),controls)
    f:EnableMouse(true)
    E.tint(f,unpack(E.style.edge))
    f:SetScript("OnMouseDown",function()
        remember()
        local x,y=GetCursorPosition()
        drag={x=x,y=y,before=w.Model.copy(layout)}
        root:SetScript("OnUpdate",function()
            local a,b=GetCursorPosition()
            if a==drag.a and b==drag.b then return end
            drag.a,drag.b=a,b
            local s=UIParent:GetEffectiveScale()
            local dx,dy=(a-x)/s,(y-b)/s
            local old=drag.before
            if mode=="move" then layout.x,layout.y=old.x+dx,old.y+dy
            elseif mode=="split" then layout.left=old.left+dx/root:GetEffectiveScale()*s
            else layout.width,layout.height=old.width+dx,old.height+dy end
            guard(reflow)
        end)
    end)
    f:SetScript("OnMouseUp",function() stop() save() end)
    return f
end
local function setup()
    root=root or CreateFrame("Frame","WUISManual",UIParent)
    H.root=root
    root:Hide()
    root:SetFrameStrata("FULLSCREEN_DIALOG")
    root:SetFrameLevel(120)
    root:EnableMouse(true)
    if controls then controls:Hide() end
    controls=above(CreateFrame("Frame",nil,root),root)
    controls:SetAllPoints(root)
    controls.pools,controls.y={},9
    root.pools=controls.pools
    E.tint(root,unpack(E.style.panel))
    tree,body=panel(),panel()
    command(controls,7,70,"Назад",function() history(past,future) end)
    command(controls,81,74,"Вперёд",function() history(future,past) end)
    search=above(E.box(controls,159,157,""),controls)
    search.editable=nil
    search:SetScript("OnMouseDown",nil)
    local function find() query=search:GetText() tree.scroll:SetVerticalScroll(0) guard(topics) end
    search:SetScript("OnEnterPressed",find)
    search:SetScript("OnEscapePressed",function() search:ClearFocus() H.Close() end)
    command(controls,320,72,"Поиск",find)
    command(controls,396,76,"Сброс",function() layout={} guard(reflow) save() end)
    command(controls,476,87,"Закрыть",function() H.Close() end)
    root.divider=grip("split")
    root.divider:SetWidth(7)
    root.move=grip("move")
    root.move:SetPoint("TOPLEFT",root,"TOPLEFT",572,-9)
    root.move:SetHeight(25)
    local title=root.move:CreateFontString(nil,"OVERLAY","GameFontHighlight")
    H.title=title
    title:SetAllPoints(root.move) title:SetText("Справка")
    root.resize=grip("resize")
    root.resize:SetPoint("BOTTOMRIGHT",root,"BOTTOMRIGHT",-4,4)
    root.resize:SetWidth(28) root.resize:SetHeight(14)
    root:SetScript("OnHide",cleanup)
    table.insert(UISpecialFrames,"WUISManual")
    H.body,H.tree,H.regions,H.search=body,tree,regions,search
    ready=true
end
local function frameInfo(label,f)
    local function get(method)
        if f and f[method] then
            local ok,value=pcall(f[method],f)
            if ok and value~=nil then return tostring(value) end
        end
        return "?"
    end
    return label.." "..get("IsShown").."/"..get("IsVisible").." "..get("GetLeft")..","..get("GetTop")
        .." "..get("GetWidth").."x"..get("GetHeight").." s="..get("GetEffectiveScale")
        .." a="..get("GetEffectiveAlpha").." "..get("GetFrameStrata").."/"..get("GetFrameLevel")
end
local initial,nextFrame
function H.Debug()
    local function rows(p)
        local pool=p and p.pools.Button
        return pool and pool.used.."/"..#pool or "0/0"
    end
    for _,line in ipairs({frameInfo("UIParent",UIParent),frameInfo("root",root),frameInfo("controls",controls),
        frameInfo("search",search),frameInfo("tree "..rows(tree),tree and tree.scroll),
        frameInfo("body "..rows(body),body and body.scroll),initial or "-",nextFrame or "-"}) do
        DEFAULT_CHAT_FRAME:AddMessage("WUIS • "..line)
    end
    return "Справка "..(GetAddOnMetadata and GetAddOnMetadata("WoWUIStudio","Version") or "?")
        .." "..phase.." ["..target.."] • "..lastError
end
local function snapshot(label)
    return frameInfo(label,root).." scroll="..tree.scroll:GetVerticalScrollRange().."/"..body.scroll:GetVerticalScrollRange()
end
local function settle()
    stop()
    if not active or InCombatLockdown() then return end
    phase="settle"
    for _,p in ipairs({tree,body}) do
        local y=p.scroll:GetVerticalScroll()
        finish(p,y==0 and p.requested or y)
    end
    nextFrame=snapshot("next")
    phase="ready"
end
local function open(id,n,g)
    if id and not H.pages[id] then id="debug" end
    target=id or (current and current.id) or "home"
    phase="setup"
    if not ready then setup() end
    local first=not active
    if first then
        phase="focus"
        active=true
        -- Esc can hide several UISpecialFrames in a single keypress.
        if E.open and E.escape:IsShown() then
            restoreEscape=true
            local resetting=E.resetting
            E.resetting=true
            E.escape:Hide()
            E.resetting=resetting
        end
        mark=E.bookmark()
        if mark then
            mark.revision,mark.graph,mark.owner,mark.component=E.rev,E.graph,E.id,E.component
            local hiding=E.hiding
            E.hiding=true
            local ok,err=pcall(mark.box.ClearFocus,mark.box)
            E.hiding=hiding
            if not ok then error(err) end
        end
        local saved=type(WoWUIStudioDB)=="table" and WoWUIStudioDB.editorWorkspace
        local h=type(saved)=="table" and saved.help
        layout=type(h)=="table" and getmetatable(h)==nil and
            {width=h.width,height=h.height,x=h.x,y=h.y,left=h.left} or {}
        place()
    end
    if id or not current then
        local entry={id=target}
        if n then
            local ok,sample=pcall(H.Example,id,n.config,E.data,g)
            if ok then entry.sample=sample else report("example",sample) end
        end
        visit(entry)
    elseif first then topics() article() end
    if first then
        phase="show"
        root:Show()
        initial,nextFrame=snapshot("show"),nil
        root:SetScript("OnUpdate",function() guard(settle) end)
    end
    phase="ready"
    return "Справка • "..H.pages[current.id].title
end
function H.Open(...)
    if InCombatLockdown() then return nil,"Combat Lockdown" end
    return guard(open,...)
end
