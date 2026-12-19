local studio = WoWUIStudio
local markName, mark, shot, icon
local fallback = "Interface\\Icons\\INV_Misc_QuestionMark"

-- Check learned ranks by localized name. GetSpellInfo(id) can also describe unlearned spells.
local function readSpells()
    local _, markIcon
    markName, _, markIcon = GetSpellInfo(1130)
    local shotName, _, shotIcon = GetSpellInfo(3044)
    mark, shot = nil, nil
    local i = 1
    while true do
        local name = GetSpellName(i, BOOKTYPE_SPELL)
        if not name then break end
        if name == markName then mark = { name = name, texture = markIcon } end
        if name == shotName then shot = { name = name, texture = shotIcon } end
        if mark and shot then break end
        i = i + 1
    end
end

local function leftSpell()
    if not markName then return nil end
    for i = 1, 40 do
        local name = UnitDebuff("target", i)
        if not name then break end
        if name == markName then return shot end
    end
    return mark
end

function studio.UpdateIcon(combat)
    local spell
    if combat then spell = shot else spell = leftSpell() end
    icon:SetTexture(spell and spell.texture or fallback)
end

local function leftMacro()
    local spell = leftSpell()
    local combat = shot and "[combat,harm,nodead] " .. shot.name
    local idle = spell and "[nocombat,harm,nodead] " .. spell.name
    if combat and idle then return "/cast " .. combat .. "; " .. idle end
    if combat or idle then return "/cast " .. (combat or idle) end
    return nil
end

function studio.Refresh()
    if InCombatLockdown() then
        studio.UpdateIcon(true)
        return
    end
    readSpells()
    studio.button:SetAttribute("macrotext1", leftMacro())
    studio.button:SetAttribute("macrotext2", mark and "/cast [harm,nodead] " .. mark.name)
    studio.UpdateIcon(false)
end

function studio.CreateButton()
    local db = studio.ButtonSettings()
    local button = CreateFrame("Button", "WoWUIStudioHunterButton", UIParent, "SecureActionButtonTemplate")
    studio.button = button
    button:SetWidth(db.size)
    button:SetHeight(db.size)
    button:SetPoint("CENTER", UIParent, "CENTER", db.x, db.y)
    icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetAllPoints(button)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:SetAttribute("type1", "macro")
    button:SetAttribute("type2", "macro")
end

local function preClick(self, mouse)
    if mouse == "LeftButton" and not InCombatLockdown() then
        self:SetAttribute("macrotext1", leftMacro())
    end
end

local listener
function studio.SetHunterExample(enabled, bootstrap)
    if InCombatLockdown() then return nil,"Combat Lockdown" end
    listener=bootstrap or listener
    if not bootstrap then WoWUIStudioDB.hunterExample=enabled end
    if enabled then
        if not studio.button then studio.CreateButton() end
        studio.button:SetScript("PreClick",preClick)
        studio.button:Show()
        listener:RegisterEvent("PLAYER_TARGET_CHANGED")
        listener:RegisterEvent("UNIT_AURA")
        studio.Refresh()
    elseif studio.hunterEnabled then
        listener:UnregisterEvent("PLAYER_TARGET_CHANGED")
        listener:UnregisterEvent("UNIT_AURA")
        studio.button:Hide()
        studio.button:SetScript("PreClick",nil)
    end
    studio.hunterEnabled=enabled
    return true
end
