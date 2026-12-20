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
    f.click=f.click or function(b) E.leave() if not b.disabled and b.run and not E.peek then b.run() end end
    f.disabled=false
    f:EnableMouse(true)
    f.text:Show()
    if f.lines then w.Help.clearLines(f) end
    return above(f,p)
end
local function row(p,label,fn,selected,indent)
    local x=indent or 5
    local f=command(p,x,p:GetWidth()-x-5,label,fn,selected)
    p.y=p.y+28
    return f
end
-- Measure without anchors competing for width. Each visible line gets its own
-- FontString, so a client that forces single-line labels cannot drop a paragraph.
local probes={}
local function measure(s,font)
    local f=probes[font]
    if not f then
        f=root:CreateFontString(nil,"OVERLAY",font)
        f:Hide()
        probes[font]=f
    end
    f:SetWidth(0)
    f:SetText(s)
    local width=f.GetStringWidth and f:GetStringWidth()
    local h=f.GetStringHeight and f:GetStringHeight() or 0
    if not width or width<=0 then
        local _,chars=s:gsub("[^\128-\191]","")
        width=chars*(font=="GameFontNormalLarge" and 16 or 12)
    end
    return width,math.ceil(h)+5
end
function H.wrap(text,width,font)
    font=font or "GameFontHighlight"
    local lines={font=font,width=width,height=font=="GameFontNormalLarge" and 24 or 19}
    local function fits(s)
        local w,h=measure(s,font)
        lines.height=math.max(lines.height,h)
        return w<=width-6
    end
    for part in (text.."\n"):gmatch("(.-)\n") do
        local line=part:match("^%s*")
        for word in part:gmatch("%S+%s*") do
            if line~="" and not fits(line..word) then
                table.insert(lines,line)
                line=""
            end
            if fits(word) then line=line..word
            else
                for c in word:gmatch("[^\128-\191][\128-\191]*") do
                    if line~="" and not fits(line..c) then
                        table.insert(lines,line)
                        line=""
                    end
                    line=line..c
                end
            end
        end
        table.insert(lines,line)
    end
    lines.total=lines.height*#lines
    return lines
end
function H.clearLines(parent)
    for _,f in ipairs(parent.lines or {}) do f:Hide() end
    parent.usedLines=0
end
function H.drawLines(parent,lines,x,y,color)
    parent.lines=parent.lines or {}
    for _,s in ipairs(lines) do
        local i=(parent.usedLines or 0)+1
        local f=parent.lines[i] or parent:CreateFontString(nil,"OVERLAY",lines.font)
        parent.lines[i],parent.usedLines=f,i
        f:SetFontObject(_G[lines.font] or lines.font)
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y)
        f:SetWidth(lines.width) f:SetHeight(lines.height)
        f:SetJustifyH("LEFT")
        f:SetTextColor(unpack(color or E.style.text))
        f:SetText(s) f:Show()
        y=y+lines.height
    end
end
local gold,blue={1,.8,.42},{.48,.84,1}
local function paragraph(text,color,font)
    local lines=H.wrap(text,body:GetWidth()-28,font)
    H.drawLines(body,lines,14,body.y,color)
    body.y=body.y+lines.total+11
    if not color and (not body.sample or #lines>#body.sample) then body.sample=lines end
end
local function action(label,fn)
    if not fn then return paragraph(label) end
    local b=command(body,10,body:GetWidth()-20,label,fn)
    b.text:Hide()
    local lines=H.wrap(label,b:GetWidth()-16)
    H.drawLines(b,lines,8,4,blue)
    b:SetHeight(lines.total+8)
    body.y=body.y+lines.total+13
end
local function enable(b,on)
    b.disabled=not on
    b:EnableMouse(on)
    b:SetScript("OnClick",on and b.click or nil)
    b.text:SetTextColor(unpack(on and E.style.text or E.style.muted))
    E.tint(b,unpack(on and b.baseColor or E.style.panel))
    if on then b.glow:Show() else b.glow:Hide() end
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
        local b=row(tree,p.title,function() navigate({id=p.id}) end,p.id==current.id,p.category and 24 or 14)
        b.explain=true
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
    if selected and (selected<offset or selected+28>offset+tree.scroll:GetHeight()) then offset=selected-40 end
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
            if p==port or linked[p] then p.button.strip:SetTexture(.22,.46,.64)
            else p.button.strip:SetTexture(unpack(p.button.normal)) end
        end
    end
end
local reflow
local function diagram(i,v)
    E.measureExample(v)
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
        canvas:EnableMouse(true)
        clip:EnableMouseWheel(true)
        clip:SetScript("OnMouseWheel",function(_,dy) scroll(body.scroll,dy) end)
        r={canvas=canvas,clip=clip,cards={},segments={}}
        r.render=E.graphRenderer(canvas,clip,r.cards,r.segments)
        regions[i]=r
    end
    r.v=v
    local clip,canvas=r.clip,r.canvas
    v.width=body:GetWidth()-42
    v.height=math.min(370,v.tall+24)
    local fit=math.min(1,(v.width-20)/v.wide,(v.height-20)/v.tall)
    current.cameras=current.cameras or {}
    local camera=current.cameras[i] or {step=0}
    current.cameras[i]=camera
    v.view={}
    v.follow=function(key) navigate({id=key}) end
    v.highlight=function(port) highlight(v,port) end
    local function axis(size,start,span,center,z)
        local middle=start+span/2
        local travel=span/2+math.max(0,size/2-36)/z
        local c=clamp(center or middle,middle-travel,middle+travel)
        return size/2-c*z,c
    end
    local function draw()
        local a=v.view
        a.zoom=clamp(camera.zoom or fit,fit,3)
        a.x,a.centerX=axis(v.width,v.left,v.wide,camera.x,a.zoom)
        a.y,a.centerY=axis(v.height,v.top,v.tall,camera.y,a.zoom)
        r.render(v)
    end
    local function update(fn)
        local ok,err=pcall(fn)
        if not ok then
            report("diagram "..i,err)
            current.failed=i
            guard(reflow)
            current.failed=nil
        end
    end
    v.offset=body.y
    clip:ClearAllPoints()
    clip:SetPoint("TOPLEFT",body,"TOPLEFT",6,-body.y)
    local press,last
    local function stopPan()
        canvas:SetScript("OnUpdate",nil)
        press=nil
    end
    local function move()
        if not press then return end
        local x,y=GetCursorPosition()
        local scale=canvas:GetEffectiveScale()
        local dx,dy=(x-press.x)/scale,(y-press.y)/scale
        if not v.moved and dx*dx+dy*dy<16 then return end
        if press.dx==dx and press.dy==dy then return end
        press.dx,press.dy=dx,dy
        v.moved=true
        camera.x,camera.y=press.cx-dx/v.view.zoom,press.cy+dy/v.view.zoom
        draw()
    end
    v.down=function(f,key)
        if key~="LeftButton" then return end
        local x,y=GetCursorPosition()
        press={x=x,y=y,cx=v.view.centerX,cy=v.view.centerY}
        v.moved=false
        canvas:SetScript("OnUpdate",function()
            if InCombatLockdown() or IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then return stopPan() end
            update(move)
        end)
    end
    v.up=function(f,key)
        if not press or key~="LeftButton" then return end
        update(move)
        stopPan()
        if f==canvas and not v.moved then
            local now=GetTime()
            if last and now-last<.4 then
                camera.zoom,camera.x,camera.y=nil,nil,nil
                update(draw)
                last=nil
            else last=now end
        else last=nil end
    end
    v.wheel=function(_,dy)
        stopPan()
        update(function()
            local x,y=GetCursorPosition()
            local scale=clip:GetEffectiveScale()
            local a=v.view
            local z=clamp(a.zoom*1.25^dy,fit,3)
            if z==a.zoom then return end
            local dx=x/scale-clip:GetLeft()-v.width/2
            local dy=clip:GetTop()-y/scale-v.height/2
            camera.x=a.centerX+dx*(1/a.zoom-1/z)
            camera.y=a.centerY+dy*(1/a.zoom-1/z)
            camera.zoom=z
            draw()
        end)
    end
    clip:SetScript("OnMouseWheel",v.wheel)
    canvas:SetScript("OnMouseDown",v.down)
    canvas:SetScript("OnMouseUp",v.up)
    canvas:SetScript("OnHide",stopPan)
    local function reveal(key)
        local p=v.pins[key]
        local a=v.view
        camera.zoom=math.max(1,a.zoom)
        camera.x,camera.y=(p.x-a.x)/a.zoom,(p.y-a.y)/a.zoom
        draw()
        p=v.pins[key]
        highlight(v,p)
        finish(body,v.offset+p.y-body.scroll:GetHeight()/2)
    end
    v.reveal=function(key) update(function() reveal(key) end) end
    draw()
    clip:Show()
    body.y=body.y+v.height+12
end
local function release(only)
    for i,r in pairs(regions) do
        if r.v and (not only or i==only) then
            r.clip:Hide()
            r.clip:SetScript("OnMouseWheel",nil)
            r.canvas:SetScript("OnMouseUp",nil)
            r.canvas:SetScript("OnUpdate",nil)
            r.canvas:SetScript("OnMouseDown",nil)
            r.v.reveal=nil
            for _,card in ipairs(r.cards) do
                card.record=nil
                for _,b in ipairs(card.pools.Button or {}) do
                    b:SetScript("OnMouseWheel",nil) b:SetScript("OnMouseDown",nil) b:SetScript("OnMouseUp",nil)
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
local function fallback(v)
    paragraph("Схема недоступна. Узлы и связи примера",gold)
    local names={}
    for i,n in ipairs(v.g.nodes) do
        local d=v.defs[n.id]
        local name=i..". "..n.type
        names[n.id]=name
        if d.variable then name=name.." • "..d.variable.name
        elseif d.category=="Constants" then name=name.." • "..w.Bindings.Describe(n.config.value) end
        paragraph(name)
    end
    for _,e in ipairs(v.g.edges) do
        paragraph(names[e.from].."."..e.out.." → "..names[e.to].."."..e.input)
    end
end
local function article()
    phase="article"
    release()
    E.resetPanel(body)
    H.clearLines(body)
    body.starts,body.sample={},nil
    local i,related=0,false
    local page=H.pages[current.id]
    paragraph(page.section..(page.category and "  /  "..page.category or ""),E.style.muted)
    paragraph(page.title,gold,"GameFontNormalLarge")
    for index,block in ipairs(H.blocks(current)) do
        body.starts[index]=body.y
        if type(block)=="string" then paragraph(block)
        elseif block.link then
            if not related then paragraph("См. также",gold) related=true end
            action("Открыть "..H.pages[block.link].title,function() navigate({id=block.link}) end)
        elseif block.diagram then
            paragraph("Тяните для перемещения · колесо меняет масштаб",gold)
            i=i+1
            local pool=body.pools.Button
            local used,y=pool and pool.used or 0,body.y
            local ok,err
            if current.failed~=i then ok,err=pcall(diagram,i,block.diagram) end
            if not ok then
                release(i)
                pool=body.pools.Button
                if pool then
                    for j=used+1,pool.used do
                        local b=pool[j]
                        if b then b.run=nil b:Hide() end
                    end
                    pool.used=used
                end
                body.y=y
                if err then report("diagram "..i,err) end
                fallback(block.diagram)
            end
        elseif block.port then
            action(block.label,block.target.reveal and function() block.target.reveal(block.port) end)
        elseif block.alpha then
            for _,a in ipairs({.5,.25}) do
                local f=row(body,(a==.5 and "Родитель • " or "Ребёнок • ")..a*100 .."%")
                E.tint(f,.15,.65,.95,a)
            end
        end
    end
    local y=current.offset
    local k=current.block
    if k and body.starts[k] then
        y=math.min(body.starts[k]+current.delta,(body.starts[k+1] or body.y)-1)
    end
    finish(body,y)
end
local function remember()
    if current and body.starts then
        local y=body.scroll:GetVerticalScroll()
        current.offset,current.block,current.query,current.tree=y,nil,query,tree.scroll:GetVerticalScroll()
        for k,start in ipairs(body.starts) do
            if start>y then break end
            current.block,current.delta=k,y-start
        end
    end
end
local function push(stack,entry)
    if #stack>=24 then table.remove(stack,1) end
    stack[#stack+1]=entry
end
local place
local function visit(entry,history)
    if not history and current and current.id==entry.id and not entry.sample then
        if root:IsShown() then return end
        entry,history=current,true
    end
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
    if history then
        query=entry.query or ""
        tree.scroll:SetVerticalScroll(entry.tree or 0)
    elseif query~="" and not H.matches(page,query) then query="" end
    search:SetText(query)
    enable(root.back,#past>0) enable(root.forward,#future>0)
    place()
    topics() article()
end
navigate=function(entry,history) return guard(visit,entry,history) end
local function history(from,to)
    if #from==0 then return end
    push(to,current)
    navigate(table.remove(from),true)
end
place=function()
    phase="place"
    local sw,sh=UIParent:GetWidth(),UIParent:GetHeight()
    assert(sw>0 and sh>0,"UIParent")
    local width=dimension("width",980,670,math.max(670,sw))
    local height=dimension("height",660,350,math.max(350,sh))
    local ratio=math.min(1,sw/width,sh/height)
    local left=dimension("left",242,180,width-390)
    local x=dimension("x",(sw-width*ratio)/2,0,sw-width*ratio)
    local y=dimension("y",(sh-height*ratio)/2,0,sh-height*ratio)
    root.uiScale=UIParent:GetEffectiveScale()
    root:SetScale(ratio)
    root:SetWidth(width) root:SetHeight(height)
    root:ClearAllPoints()
    root:SetPoint("TOPLEFT",UIParent,"TOPLEFT",x/ratio,-y/ratio)
    root.move:SetWidth(width-98)
    root.close:ClearAllPoints()
    root.close:SetPoint("TOPLEFT",root,"TOPLEFT",width-94,-4)
    if current and current.large then
        left=0
        tree.scroll:Hide() root.divider:Hide()
    else tree.scroll:Show() root.divider:Show() end
    root.divider:ClearAllPoints()
    root.divider:SetPoint("TOPLEFT",root,"TOPLEFT",left,-72)
    root.divider:SetHeight(height-94)
    for _,p in ipairs({tree,body}) do
        local size=p==tree and (left==0 and 180 or left-6) or width-left-16
        p:SetWidth(size)
        p.scroll:SetWidth(size) p.scroll:SetHeight(height-94)
        p.scroll:ClearAllPoints()
        p.scroll:SetPoint("TOPLEFT",root,"TOPLEFT",p==tree and 5 or left+10,-72)
    end
end
reflow=function()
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
    H.clearLines(body)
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
    f:SetScript("OnMouseDown",function(_,key)
        if key and key~="LeftButton" then return end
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
            if mode=="move" then guard(place) else guard(reflow) end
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
    root:SetFrameLevel(118)
    root:EnableMouse(true)
    if controls then controls:Hide() end
    controls=above(CreateFrame("Frame",nil,root),root)
    controls:SetAllPoints(root)
    controls.pools,controls.y={},39
    root.pools=controls.pools
    E.tint(root,unpack(E.style.panel))
    tree,body=panel(),panel()
    root.back=command(controls,7,70,"Назад",function() history(past,future) end)
    root.forward=command(controls,81,74,"Вперёд",function() history(future,past) end)
    search=above(E.box(controls,159,157,""),controls)
    search.editable=nil
    search:SetScript("OnMouseDown",nil)
    local function find()
        query=search:GetText()
        tree.scroll:SetVerticalScroll(0)
        if current.large then current.large=nil guard(reflow) else guard(topics) end
    end
    search:SetScript("OnEnterPressed",find)
    search:SetScript("OnEscapePressed",function() search:ClearFocus() H.Close() end)
    command(controls,320,72,"Поиск",find)
    command(controls,396,90,"Очистить",function() search:SetText("") find() end)
    command(controls,490,155,"Сбросить окно",function() layout={} current.large=nil guard(reflow) save() end)
    root.close=command(controls,476,87,"Закрыть",function() H.Close() end)
    root.divider=grip("split")
    root.divider:SetWidth(7)
    root.move=grip("move")
    root.move:SetPoint("TOPLEFT",root,"TOPLEFT",0,0)
    E.tint(root.move,unpack(E.style.header))
    root.move:SetHeight(33)
    local title=root.move:CreateFontString(nil,"OVERLAY","GameFontHighlight")
    H.title=title
    local band=controls:CreateTexture(nil,"BACKGROUND")
    band:SetPoint("TOPLEFT",controls,"TOPLEFT",0,0)
    band:SetPoint("TOPRIGHT",controls,"TOPRIGHT",0,0)
    band:SetHeight(33)
    band:SetTexture(unpack(E.style.header))
    title:SetPoint("LEFT",root.move,"LEFT",12,0)
    title:SetJustifyH("LEFT") title:SetText("Справка WoW UI Studio")
    root.resize=grip("resize")
    root.resize:SetPoint("BOTTOMRIGHT",root,"BOTTOMRIGHT",-4,4)
    root.resize:SetWidth(28) root.resize:SetHeight(14)
    root:SetScript("OnHide",cleanup)
    controls:SetScript("OnUpdate",function()
        if active and not InCombatLockdown() and root.uiScale~=UIParent:GetEffectiveScale() then H.Resize() end
    end)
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
    if active and body.sample then
        local a=body.sample
        DEFAULT_CHAT_FRAME:AddMessage(("WUIS • %s text %.1fx%.1f lines=%d scroll=%.1f"):format(
            current.id,a.width,a.total,#a,body.scroll:GetVerticalScroll()))
        local chosen
        for _,r in ipairs(regions) do
            local v=r.v
            if v then
                local y=v.offset-body.scroll:GetVerticalScroll()
                if not chosen or y<body.scroll:GetHeight() and y+v.height>0 then chosen=r end
            end
        end
        if chosen then
            local r=chosen
            local v=r.v
            DEFAULT_CHAT_FRAME:AddMessage(("WUIS • zoom %.2f bounds %.1f,%.1f %.1fx%.1f pan %.1f,%.1f"):format(
                v.view.zoom,v.left,v.top,v.wide,v.tall,v.view.x,v.view.y))
            local f=r.cards[1]
            local buttons=f and f:IsShown() and f.pools.Button
            local function show(name,frame)
                DEFAULT_CHAT_FRAME:AddMessage("WUIS • "..frameInfo(name,frame))
            end
            show("document",body) show("clip",r.clip) show("canvas",r.canvas)
            show("card",f)
            if buttons then
                show("title",buttons[1]) show("title text",buttons[1].label)
                if buttons.used>1 then show("pin",buttons[2]) show("pin text",buttons[2].label) end
            end
        end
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
    if body.scroll:GetVerticalScroll()>0 then remember() end
    article()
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
