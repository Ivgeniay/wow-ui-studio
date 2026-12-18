local w=WoWUIStudio
local E,P=w.Editor,w.Project
local pads={}
local visible=false

local function hidePads()
    if not visible then return end
    visible=false
    for _,pad in pairs(pads) do pad:Hide() end
end
function E.blur(box)
    if E.focus and (not box or box==E.focus.box) then
        E.focus=nil
        hidePads()
    end
end
local function destination()
    local f=E.focus
    if not f or not E.open or InCombatLockdown() or E.rev~=P.Revision() or
       f.owner~=E.id or not f.box:IsVisible() or (f.box.HasFocus and not f.box:HasFocus()) then return end
    return f.box
end

function E.insertID(kind,id)
    local box=destination()
    if not box or not IsShiftKeyDown() then return false end
    if kind=="object" then
        local scene=E.idx.owner[id]
        if not E.idx.objects[id] or scene.marker or scene.id=="wuis-smoke" then
            E.note("Выберите пользовательский объект")
            return true
        end
    elseif kind~="spell" or not id then
        E.note("Нет Spell ID в ссылке книги")
        return true
    end
    box:Insert(tostring(id))
    E.note("Вставлено • "..id.." • изменение в черновике")
    return true
end

-- 3.3.5 FrameXML resolves the page and ShowAllSpellRanks here. Slot is NOT a spell ID.
local function spellID(button)
    if not SpellBook_GetSpellID or not GetSpellLink then return end
    local enabled=button:IsEnabled()
    if not enabled or enabled==0 then return end
    local slot=SpellBook_GetSpellID(button:GetID())
    if not slot or slot<1 then return end
    local link=GetSpellLink(slot,SpellBookFrame.bookType)
    local id=type(link)=="string" and link:match("|Hspell:(%d+)[|:]")
    if id and tonumber(id)>0 then return id end
end
local function press(pad,key)
    if key~="LeftButton" or not destination() or not IsShiftKeyDown() then return end
    local b=pad.source
    if not b:IsVisible() then return end
    local ok,id=pcall(spellID,b)
    E.insertID("spell",ok and id)
end

-- Independent mouse regions below the editor panels. Never attach to a protected frame.
function E.updateBook()
    if not destination() or not IsShiftKeyDown() or not SpellBookFrame or
       not SpellBookFrame:IsVisible() then return hidePads() end
    visible=true
    for i=1,SPELLS_PER_PAGE or 12 do
        local b=_G["SpellButton"..i]
        local pad=pads[i]
        if b and b:IsVisible() and b:GetLeft() and b:GetBottom() then
            if not pad then
                pad=CreateFrame("Frame",nil,E.layer)
                pads[i]=pad
                pad:EnableMouse(true)
                pad:SetScript("OnMouseDown",press)
                E.tint(pad,.2,.9,1,.16)
            end
            pad.source=b
            local s=b:GetEffectiveScale()/UIParent:GetEffectiveScale()
            local x,y,width,height=b:GetLeft()*s,b:GetBottom()*s,b:GetWidth()*s,b:GetHeight()*s
            local level=2*#E.targets+4
            if pad:GetFrameLevel()~=level then pad:SetFrameLevel(level) end
            if pad.x~=x or pad.y~=y or pad.width~=width or pad.height~=height then
                pad.x,pad.y,pad.width,pad.height=x,y,width,height
                pad:ClearAllPoints()
                pad:SetPoint("BOTTOMLEFT",UIParent,"BOTTOMLEFT",x,y)
                pad:SetWidth(width)
                pad:SetHeight(height)
            end
            if not pad:IsShown() then pad:Show() end
        elseif pad then pad:Hide() end
    end
end
function E.focusBox(box)
    if not E.open or not box:IsVisible() or not box.editable then return end
    E.focus={box=box,owner=E.id}
    E.updateBook()
end
