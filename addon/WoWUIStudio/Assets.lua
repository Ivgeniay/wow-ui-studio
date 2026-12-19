local w=WoWUIStudio
local A={categories={"Заклинания","Иконки игры","UI","Цвет","Аддон • тест"}}
w.Assets=A
local fixed,byId={},{}
local function add(group,id,title,path)
    local item={id=id,title=title,path=path}
    byId[id]=item
    fixed[group]=fixed[group] or {}
    table.insert(fixed[group],item)
end
add(3,"ui:bar","Полоса статуса",[[Interface\TargetingFrame\UI-StatusBar]])
add(3,"ui:background","Фон подсказки",[[Interface\Tooltips\UI-Tooltip-Background]])
add(3,"ui:border","Край подсказки",[[Interface\Tooltips\UI-Tooltip-Border]])
add(3,"ui:frame","Рамка кнопки",[[Interface\Buttons\UI-ActionButton-Border]])
add(3,"ui:divider","Разделитель",[[Interface\DialogFrame\UI-DialogBox-Divider]])
add(4,"solid","Сплошной • RGBA в поле Цвет")
add(5,"addon:probe","Probe • L и ромб • эксперимент",[[Interface\AddOns\WoWUIStudio\Assets\TextureProbe]])
local icons,warning
local function indexIcons()
    local seen={}
    for i=1,GetNumMacroIcons() do
        local path=GetMacroIconInfo(i)
        if type(path)=="string" then
            local normal=path:gsub("/","\\"):lower()
            local name=normal:match("^interface\\icons\\([%w_%.%-]+)$") or normal:match("^([%w_%.%-]+)$")
            if name and not name:find("..",1,true) and not seen[name] then
                icons[#icons+1]={id="icon:"..name,title=name}
                seen[name]=true
            end
        end
    end
end
function A.Search(group,query)
    local rows,note=fixed[group]
    if group==1 then rows,note=w.SpellBook.List()
    elseif group==2 then
        if not icons then
            icons={}
            if not pcall(indexIcons) or #icons==0 then warning="Каталог макроиконок недоступен" end
        end
        rows,note=icons,warning
    end
    local result={}
    for _,item in ipairs(rows or {}) do
        if (item.title.." "..item.id):lower():find(query:lower(),1,true) then result[#result+1]=item end
    end
    return result,note
end
function A.Resolve(p)
    if p.sourceType=="path" then return p.path end
    local id=p.sourceType=="spell" and "spell:"..p.spellId or p.assetId or ""
    if byId[id] then return byId[id].path or true end
    local name=id:match("^icon:([%w_%.%-]+)$")
    if name and not name:find("..",1,true) then return "Interface\\Icons\\"..name end
    local spell=tonumber(id:match("^spell:(%d+)$"))
    if spell then
        local ok,_,_,icon=pcall(GetSpellInfo,spell)
        if ok and icon then return icon end
    end
end
function A.Paint(v,p,resolved)
    local path=resolved or A.Resolve(p)
    local ok,result
    if path==true then ok,result=pcall(v.SetTexture,v,1,1,1,1)
    elseif type(path)=="string" and path~="" then ok,result=pcall(v.SetTexture,v,path) end
    if ok and v.GetTexture and path~=true then
        local readable,actual=pcall(v.GetTexture,v)
        if readable and (not actual or actual=="") then ok=false end
    end
    if not ok or result==false then
        v:SetTexture([[Interface\Icons\INV_Misc_QuestionMark]])
        return "Текстура недоступна"
    end
    if p.sourceType=="asset" and p.assetId=="addon:probe" then return "Тест • проверьте L и ромб визуально" end
end
