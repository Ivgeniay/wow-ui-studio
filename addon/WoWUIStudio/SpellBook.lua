-- Exact ranks only. The slot is valid until the next SPELLS_CHANGED.
local book={}
WoWUIStudio.SpellBook=book
local rows,slots,warning
function book.Clear() rows,slots,warning=nil,nil,nil end
local function scan()
    local kind=BOOKTYPE_SPELL or "spell"
    for tab=1,GetNumSpellTabs() do
        local _,_,offset,count=GetSpellTabInfo(tab)
        for i=offset+1,offset+count do
            local link=GetSpellLink(i,kind)
            local id=link and tonumber(link:match("|Hspell:(%d+)"))
            if id and not slots[id] then
                slots[id]=i
                local name,rank,icon=GetSpellInfo(id)
                if name and icon then
                    rows[#rows+1]={id="spell:"..id,path=icon,title=name.." "..(rank or "").." #"..id}
                else warning="Не все значки доступны" end
            elseif not id then warning="Не все ID книги доступны" end
        end
    end
end
function book.List()
    if not rows then
        rows,slots={},{}
        if not pcall(scan) then warning="API книги недоступен" end
    end
    return rows,warning
end
function book.Slot(id)
    book.List()
    return slots[id]
end
