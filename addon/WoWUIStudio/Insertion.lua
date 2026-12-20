local E,P=WoWUIStudio.Editor,WoWUIStudio.Project
local pads={}
local function trace(reason)
    if E.debugPick then
        DEFAULT_CHAT_FRAME:AddMessage(("WUIS pick • focus=%s shift=%s peek=%s • %s"):format(
            tostring(E.focus~=nil),tostring(IsShiftKeyDown()),tostring(E.peek~=nil),reason))
    end
end
local function valid(f)
    return f and E.open and not InCombatLockdown() and E.rev==P.Revision() and
        f.owner==E.id and f.component==E.component and f.box.editable and f==E.focus
end
local function stop(restore)
    local f=E.peek
    if not f then return end
    E.peek=nil
    for _,pad in ipairs(pads) do pad:Hide() end
    if not E.open or InCombatLockdown() then return end
    E.arrange()
    E.resetting=true
    E.escape:Hide()
    E.resetting=false
    if E.tool then E.escape:Show() end
    trace("конец выбора")
    if GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus() and GetCurrentKeyBoardFocus()~=f.box then
        E.focus=nil
        return
    end
    if restore and valid(f) and f.box:IsVisible() then
        local b=f.box
        b:SetFocus()
        b:SetCursorPosition(f.cursor)
        if f.last>f.first then b:HighlightText(f.first,f.last) end
    end
end
function E.cancelPicking()
    local f=E.peek
    if not valid(f) then return E.blur() end
    f.box:SetText(f.original)
    f.cursor,f.first,f.last=f.originalCursor,f.originalFirst,f.originalLast
    E.waitShift=true
    stop(true)
    E.note("Выбор ID отменён")
end
function E.blur(box)
    if not E.focus or box and box~=E.focus.box then return end
    if box and E.peek and (E.hiding or not box:IsVisible()) then return end
    E.focus=nil
    stop(false)
    trace("цель снята")
end

-- 3.3.5 has Insert but no selection getter. Probe only our own plain EditBox
-- (no OnTextChanged listener), then immediately put its draft back.
local function capture(f)
    local b=f.box
    if not b.GetCursorPosition or not b.HighlightText then return end
    local text=b:GetText()
    local cursor=b:GetCursorPosition()
    local marker="~"
    while text:find(marker,1,true) do marker=marker.."!" end
    b:Insert(marker)
    local probe=b:GetText()
    local pos=probe:find(marker,1,true)
    b:SetText(text)
    b:SetCursorPosition(cursor)
    if not pos then return end
    local first,last=pos-1,#text-(#probe-pos+1-#marker)
    if first>last or probe~=text:sub(1,first)..marker..text:sub(last+1) then return end
    f.original,f.originalCursor,f.originalFirst,f.originalLast=text,cursor,first,last
    f.text,f.cursor,f.first,f.last=text,cursor,first,last
    return true
end
function E.bookmark()
    local f=E.focus
    if f and not E.peek and f.box:HasFocus() and capture(f) then
        return {box=f.box,key=f.box.fieldKey,text=f.text,cursor=f.cursor,first=f.first,last=f.last}
    end
end
function E.restoreBookmark(mark,box)
    if not mark then return end
    box=box or mark.box
    if not box.editable or not box:IsVisible() then return end
    box:SetText(mark.text)
    box:SetFocus()
    box:SetCursorPosition(mark.cursor)
    if mark.last>mark.first then box:HighlightText(mark.first,mark.last) end
end
local function reject(message)
    E.note(message)
    DEFAULT_CHAT_FRAME:AddMessage("WUIS • "..message)
    trace("отказ • "..message)
    return true
end
function E.insertID(kind,id)
    if E.focus and (not E.peek or not IsShiftKeyDown()) then E.updatePicking() end
    local f=E.peek
    if not valid(f) or not IsShiftKeyDown() then return false end
    if kind=="object" then
        local scene=E.idx.owner[id]
        if not scene or scene.marker or scene.id=="wuis-smoke" then
            return reject("Выберите пользовательский объект")
        end
    elseif (kind~="spell" and kind~="item") or not id then
        return reject("Не удалось определить Spell ID или Item ID")
    end
    local value=tostring(id)
    local text=f.text:sub(1,f.first)..value..f.text:sub(f.last+1)
    f.box:SetText(text)
    if f.box:GetText()~=text then
        f.box:SetText(f.text)
        return reject("Вставка не помещается в поле")
    end
    f.text=text
    f.first=f.first+#value
    f.last,f.cursor=f.first,f.first
    trace(kind.." id="..value)
    E.note("Вставлено • "..value.." • изменение в черновике")
    return true
end

local function linkID(kind,link)
    if type(link)=="string" then return tonumber(link:match("|H"..kind..":(%d+)[|:]")) end
end
local function resolve(b,source)
    if source=="book" then
        local enabled=b:IsEnabled()
        if not enabled or enabled==0 then return end
        local slot=SpellBook_GetSpellID(b:GetID())
        trace("book index="..b:GetID().." slot="..tostring(slot))
        if slot and slot>0 then return "spell",linkID("spell",GetSpellLink(slot,SpellBookFrame.bookType)) end
    elseif source=="bag" then
        local bag,slot=b:GetParent():GetID(),b:GetID()
        trace("bag="..bag.." slot="..slot)
        return "item",linkID("item",GetContainerItemLink(bag,slot))
    else
        local slot=b.action or ActionButton_CalculateAction(b)
        local kind,id=GetActionInfo(slot)
        trace("action slot="..slot.." type="..tostring(kind))
        if kind=="spell" or kind=="item" then return kind,tonumber(id) end
    end
end
local strata={BACKGROUND=1,LOW=2,MEDIUM=3,HIGH=4,DIALOG=5,FULLSCREEN=6,FULLSCREEN_DIALOG=7}
local function priority(f)
    if not f.GetFrameStrata then return 0 end
    return (strata[f:GetFrameStrata()] or 0)*10000+f:GetFrameLevel()
end
-- Never pick through the background of an open book or bag.
local function coveredByWindow(source)
    if not MouseIsOver then return false end
    local rank=source and priority(source) or -1
    local function above(window)
        return window and window:IsVisible() and priority(window)>rank and MouseIsOver(window)
    end
    if above(SpellBookFrame) then return true end
    for i=1,NUM_CONTAINER_FRAMES or 13 do
        if above(_G["ContainerFrame"..i]) then return true end
    end
    return false
end
function E.pickObject(id,source)
    if E.peek and source=="Canvas" and coveredByWindow() then
        return reject("Выберите видимую иконку или объект")
    end
    if IsShiftKeyDown() then trace(source) end
    return E.insertID("object",id)
end
local function press(pad,key)
    if key~="LeftButton" or not valid(E.peek) or not IsShiftKeyDown() then return end
    local b=pad.source
    if not b:IsVisible() or coveredByWindow(b) or MouseIsOver and not MouseIsOver(b) then
        return reject("Источник закрыт или перекрыт")
    end
    trace(pad.kind.." "..(b.GetName and b:GetName() or ""))
    local ok,kind,id=pcall(resolve,b,pad.kind)
    if not ok then trace("API недоступен") end
    if not ok or not id or id<=0 or id%1~=0 then return reject("Нет Spell ID или Item ID в этом слоте") end
    E.insertID(kind,id)
end

-- Only visible stock slots get independent mouse regions. Sort by native
-- strata/level so a bag over an action bar wins, both above Canvas.
local used,dirty=0,false
local order={}
local function cover(b,kind)
    if not b or not b:IsVisible() or not b:GetLeft() or not b:GetBottom() then return end
    used=used+1
    local pad=pads[used]
    if not pad then
        pad=CreateFrame("Frame",nil,E.layer)
        pads[used]=pad
        pad:EnableMouse(true)
        pad:SetScript("OnMouseDown",press)
        E.tint(pad,.2,.9,1,.16)
    end
    local rank=priority(b)
    if pad.rank~=rank then dirty=true end
    pad.source,pad.kind,pad.rank=b,kind,rank
    local s=b:GetEffectiveScale()/UIParent:GetEffectiveScale()
    local x,y,width,height=b:GetLeft()*s,b:GetBottom()*s,b:GetWidth()*s,b:GetHeight()*s
    if pad.x~=x or pad.y~=y or pad.width~=width or pad.height~=height then
        pad.x,pad.y,pad.width,pad.height=x,y,width,height
        pad:ClearAllPoints()
        pad:SetPoint("BOTTOMLEFT",UIParent,"BOTTOMLEFT",x,y)
        pad:SetWidth(width)
        pad:SetHeight(height)
    end
    if not pad:IsShown() then pad:Show() end
end
local bars={"ActionButton","BonusActionButton","MultiBarBottomLeftButton","MultiBarBottomRightButton",
            "MultiBarRightButton","MultiBarLeftButton"}
local function sources()
    used=0
    for _,prefix in ipairs(bars) do
        for i=1,NUM_ACTIONBAR_BUTTONS or 12 do cover(_G[prefix..i],"action") end
    end
    if SpellBookFrame and SpellBookFrame:IsVisible() then
        for i=1,SPELLS_PER_PAGE or 12 do cover(_G["SpellButton"..i],"book") end
    end
    for i=1,NUM_CONTAINER_FRAMES or 13 do
        local name="ContainerFrame"..i
        local bag=_G[name]
        if bag and bag:IsVisible() and bag:GetID()>=0 and bag:GetID()<=(NUM_BAG_SLOTS or 4) then
            for j=1,MAX_CONTAINER_ITEMS or 36 do cover(_G[name.."Item"..j],"bag") end
        end
    end
    if not dirty and #order==used and order.targets==#E.targets then return end
    dirty=false
    order={targets=#E.targets}
    for i,pad in ipairs(pads) do
        if i<=used then pad.index=i order[i]=pad elseif pad:IsShown() then pad:Hide() end
    end
    table.sort(order,function(a,b) return a.rank<b.rank or a.rank==b.rank and a.index<b.index end)
    for i,pad in ipairs(order) do
        local level=2*#E.targets+4+i
        if pad:GetFrameLevel()~=level then pad:SetFrameLevel(level) end
    end
end
function E.updatePicking()
    if not IsShiftKeyDown() then E.waitShift=nil end
    if E.waitShift then return end
    local f=E.focus
    if not valid(f) then return E.blur() end
    if not IsShiftKeyDown() then return stop(true) end
    if not E.peek then
        local b=f.box
        if E.treeDrag or E.drag or E.moving or not b:IsVisible() or b.HasFocus and not b:HasFocus() then return end
        f.tree=E.overRow()
        if not capture(f) then
            E.blur()
            return reject("Не удалось сохранить выделение")
        end
        E.peek,E.hiding=f,true
        b:ClearFocus()
        E.arrange()
        E.hiding=nil
        E.escape:Show()
        trace("начало • дерево="..tostring(f.tree))
    end
    sources()
end
function E.focusBox(box)
    if not E.open or not box:IsVisible() or not box.editable then return end
    E.blur()
    E.focus={box=box,owner=E.id,component=E.component}
    trace("поле • "..tostring(E.id).." "..tostring(E.component or "name"))
    if not E.waitShift then E.updatePicking() end
end
