-- One bounded popup shared by all editor forms. No project mutation here.
local E=WoWUIStudio.Editor
local line,button=E.line,E.button
local menu,shade
function E.hideOptions()
    if shade then shade:Hide() E.resetPanel(menu) end
    if E.anchor and not InCombatLockdown() then E.tint(E.anchor,unpack(E.anchor.baseColor)) end
    E.anchor,E.optionsOpen=nil,nil
end
local function options(anchor,items,current,choose)
    E.hideOptions()
    if #items==0 then return E.note("Нет доступных вариантов") end
    if not shade then
        shade=CreateFrame("Frame",nil,E.root)
        shade:SetAllPoints(UIParent)
        shade:SetFrameStrata("TOOLTIP")
        shade:EnableMouse(true)
        shade:SetScript("OnMouseDown",E.hideOptions)
        local clip=CreateFrame("ScrollFrame",nil,shade)
        clip:SetWidth(326)
        clip:EnableMouse(true)
        clip:EnableMouseWheel(true)
        clip:SetScript("OnMouseWheel",function(f,d)
            f:SetVerticalScroll(math.max(0,math.min(f:GetVerticalScrollRange(),f:GetVerticalScroll()-d*56)))
        end)
        menu=CreateFrame("Frame",nil,clip)
        menu:SetWidth(326)
        menu.pools,menu.y,menu.scroll,menu.window={},5,clip,"info"
        clip:SetScrollChild(menu)
        E.tint(menu,unpack(E.style.header))
        E.menuPanel=menu
    end
    local currentY=0
    for _,pair in ipairs(items) do
        if pair[1]==current then currentY=menu.y end
        line(menu,pair[2],function()
            E.hideOptions()
            choose(pair[1])
        end,pair[1]==current)
    end
    local clip=menu.scroll
    menu:SetHeight(menu.y+4)
    local scale=anchor:GetEffectiveScale()/UIParent:GetEffectiveScale()
    local w,h=UIParent:GetWidth(),UIParent:GetHeight()
    local ratio=math.min(1,w/326)
    clip:SetScale(ratio)
    w,h,scale=w/ratio,h/ratio,scale/ratio
    local x,y=(anchor:GetLeft() or 0)*scale,(anchor:GetTop() or 0)*scale
    local below,above=y-anchor:GetHeight()*scale,h-y
    local height=math.min(232,menu.y+4)
    local up=below<height and above>below
    clip:SetHeight(math.min(height,math.max(28,up and above or below)))
    clip:ClearAllPoints()
    clip:SetPoint(up and "BOTTOMLEFT" or "TOPLEFT",UIParent,"BOTTOMLEFT",
        math.max(0,math.min(w-326,x)),up and y+1 or below-1)
    E.anchor=anchor
    E.tint(anchor,.24,.43,.65)
    if clip.SetClampedToScreen then clip:SetClampedToScreen(true) end
    shade:Show()
    clip:UpdateScrollChildRect()
    clip:SetVerticalScroll(math.max(0,math.min(clip:GetVerticalScrollRange(),currentY-clip:GetHeight()/2)))
    E.optionsOpen=true
    E.escape:Show()
end
E.dropdown=options
function E.details(text)
    options(E.status,{{1,"Закрыть"}},nil,function() end)
    local box=E.box(menu,5,316,text,true)
    box.editable=nil
    box:SetHeight(180)
    box.clip:SetHeight(180)
    menu:SetHeight(220)
    menu.scroll:SetHeight(220)
    menu.scroll:ClearAllPoints()
    menu.scroll:SetPoint("CENTER",UIParent,"CENTER")
    menu.scroll:UpdateScrollChildRect()
    box:SetScript("OnEnterPressed",function() E.hideOptions() end)
    box:SetFocus()
    box:HighlightText()
end
function E.section(p,title)
    p.y=p.y+11
    local f=button(p,9,312,title)
    E.tint(f,unpack(E.style.header))
    f.text:SetTextColor(unpack(E.style.text))
    p.y=p.y+28
end
function E.valueButton(p,x,width,label,run)
    local f=button(p,x,width,label.."  >",run)
    f.baseColor=E.style.field
    E.tint(f,unpack(f.baseColor))
    return f
end
local function selectField(p,title,list,value,set)
    local label="—"
    for _,pair in ipairs(list) do if pair[1]==value then label=pair[2] end end
    local b
    local wrap=#title>22 or #label>30
    button(p,9,wrap and 312 or 116,title)
    if wrap then p.y=p.y+26 end
    b=E.valueButton(p,wrap and 9 or 129,wrap and 312 or 192,label,function() options(b,list,value,set) end)
    b.tip=title.." • "..label.."  >"
    b.layoutSelector=E.renderLayout or E.component=="Shape" or E.component=="Mask"
    p.y=p.y+28
end
E.selectField=selectField

-- The host form owns parsing and commit. Invalid channels only affect the swatch.
function E.colorFields(p,title,create)
    local label=button(p,5,246,title)
    local sample=button(p,255,66,"")
    local boxes={}
    local function preview()
        local function channel(i)
            return math.max(0,math.min(1,tonumber(boxes[i]:GetText()) or 0))
        end
        label.text:SetText(("%s • %.1f%%"):format(title,channel(4)*100))
        E.tint(sample,channel(1),channel(2),channel(3),channel(4))
    end
    p.y=p.y+28
    for i=1,4 do
        local x=5+(i-1)*80
        button(p,x,20,("RGBA"):sub(i,i))
        boxes[i]=create(i,x+21,55)
        boxes[i].previewColor=preview
    end
    preview()
    p.y=p.y+28
end
