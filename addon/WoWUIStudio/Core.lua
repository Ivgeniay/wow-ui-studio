WoWUIStudio = {}
local studio = WoWUIStudio
local events = CreateFrame("Frame")
local version = GetAddOnMetadata("WoWUIStudio", "Version")

local function log(message)
    DEFAULT_CHAT_FRAME:AddMessage("WoWUIStudio " .. version .. " — " .. message)
end

SLASH_WOWUISTUDIO1 = "/wuis"
SlashCmdList.WOWUISTUDIO = function(message)
    if message and message:match("%S") then
        local result, err = studio.Command(message)
        log(result or err)
        return
    end
    local client, build = GetBuildInfo()
    log("клиент " .. client .. " (" .. build .. ")" ..
        ", инициализация " .. (studio.ready and "завершена" or "ожидается") ..
        ", SavedVariables " .. (type(WoWUIStudioDB) == "table" and "есть" or "нет") ..
        ", Combat Lockdown " .. (InCombatLockdown() and "да" or "нет"))
end

events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:SetScript("OnEvent", function(self, event, unit)
    if event=="PLAYER_REGEN_DISABLED" then studio.Project.CancelDeletes() end
    if not studio.ready then
        if InCombatLockdown() then return end
        local ok, err = studio.Storage.Load()
        studio.RestoreDemo()
        studio.ready = true
        self:UnregisterEvent("PLAYER_LOGIN")
        self:RegisterEvent("DISPLAY_SIZE_CHANGED")
        self:SetAllPoints(UIParent)
        self:SetScript("OnSizeChanged",function()
            if studio.ready and not InCombatLockdown() then
                studio.Runtime.Relayout()
                studio.Help.Resize()
            end
        end)
        self:RegisterEvent("PLAYER_REGEN_DISABLED")
        self:RegisterEvent("SPELLS_CHANGED")
        self:RegisterEvent("PLAYER_ENTERING_WORLD")
        log(ok and "инициализация завершена. /wuis" or ("Runtime: " .. err))
    end
    if event=="DISPLAY_SIZE_CHANGED" or event=="PLAYER_REGEN_ENABLED" or event=="PLAYER_ENTERING_WORLD" then
        studio.Runtime.Relayout()
        if event=="DISPLAY_SIZE_CHANGED" then studio.Help.Resize() return end
    end
    if event=="SPELLS_CHANGED" then studio.SpellBook.Clear() end
    if event=="PLAYER_REGEN_ENABLED" then studio.Bindings.Restore() end
    studio.Dialogs.Event(event)
    if studio.Editor then studio.Editor.event(event) end
end)
