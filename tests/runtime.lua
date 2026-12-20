local combat=true
local chat, frames, button = {}, {}
SlashCmdList, UIParent, BOOKTYPE_SPELL = {}, {}, "spell"
function UIParent:GetWidth() return 1000 end
function UIParent:GetHeight() return 800 end
DEFAULT_CHAT_FRAME = {AddMessage = function(_, msg) table.insert(chat, msg) end}
function GetBuildInfo() return "3.3.5", "12340" end
function GetAddOnMetadata() return "0.11.1b" end
function InCombatLockdown() return combat end
function CreateFrame(kind, name, parent, template)
    local f = {}
    function f:SetAllPoints() end
    function f:RegisterEvent(event) self[event] = true end
    function f:UnregisterEvent(event) self[event] = nil end
    function f:SetScript(key, fn) self[key] = fn end
    if kind == "Frame" then frames = f return f end
    error("unexpected button")
end

local function fire(event, unit)
    assert(frames[event], event)
    frames:OnEvent(event, unit)
end
local function login()
    button = nil
    for line in io.lines("addon/WoWUIStudio/WoWUIStudio.toc") do
        if line:match("%.lua$") then dofile("addon/WoWUIStudio/" .. line) end
    end
    fire("PLAYER_LOGIN")
end


login()
assert(not button and not WoWUIStudioDB and not WoWUIStudio.Project.Get())
combat = false
fire("PLAYER_REGEN_ENABLED")
fire("PLAYER_ENTERING_WORLD")
fire("DISPLAY_SIZE_CHANGED")
frames:OnSizeChanged()
assert(#chat == 1 and WoWUIStudioDB.schemaVersion == 1)
assert(not button and not frames.UNIT_AURA and not frames.PLAYER_TARGET_CHANGED)
assert(not WoWUIStudio.SetHunterExample and not WoWUIStudioDB.size)
WoWUIStudioDB.hunterExample=true
WoWUIStudioDB.x="bad"
for i=1,2 do
    login()
    fire("SPELLS_CHANGED")
    assert(WoWUIStudio.Project.Get() and not button and not frames.UNIT_AURA and not frames.PLAYER_TARGET_CHANGED)
    assert(WoWUIStudioDB.x=="bad" and WoWUIStudioDB.hunterExample)
end
combat=true
fire("PLAYER_REGEN_DISABLED")
SlashCmdList.WOWUISTUDIO()
assert(chat[#chat]:find("12340") and chat[#chat]:find("Combat Lockdown да"))
combat=false
fire("PLAYER_REGEN_ENABLED")
local future = {schemaVersion=99}
WoWUIStudioDB = {schemaVersion=1, x=9, y=12, size=48, project=future}
login()
assert(not button and WoWUIStudioDB.project==future and not WoWUIStudio.Project.Get())
SlashCmdList.WOWUISTUDIO("core")
assert(chat[#chat]:find("unsupported project schema"))
WoWUIStudioDB = nil
login()
SlashCmdList.WOWUISTUDIO("core")
assert(chat[#chat]:find("0.11.1b",1,true) and chat[#chat]:find("готов") and chat[#chat]:find("1/1"))
assert(chat[#chat]:find("схема 7"))
print("Runtime mocks OK")
