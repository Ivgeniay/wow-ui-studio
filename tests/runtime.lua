local mark, shot = "Метка охотника", "Чародейский выстрел"
local book, auras, combat = {mark, shot}, {}, true
local spells = {[1130] = {mark, "", "M"}, [3044] = {shot, "", "S"}}
local chat, frames, button = {}, {}
SlashCmdList, UIParent, BOOKTYPE_SPELL = {}, {}, "spell"
function UIParent:GetWidth() return 1000 end
function UIParent:GetHeight() return 800 end
DEFAULT_CHAT_FRAME = {AddMessage = function(_, msg) table.insert(chat, msg) end}
function GetBuildInfo() return "3.3.5", "12340" end
function GetAddOnMetadata() return "0.11.0" end
function InCombatLockdown() return combat end
function GetSpellInfo(id) return unpack(spells[id] or {}) end
function GetSpellName(i, kind) assert(kind == "spell") return book[i] end
function UnitDebuff(unit, i) assert(unit == "target" and i <= 40) return auras[i] end

function CreateFrame(kind, name, parent, template)
    local f = {}
    function f:SetAllPoints() end
    function f:RegisterEvent(event) self[event] = true end
    function f:UnregisterEvent(event) self[event] = nil end
    function f:SetScript(key, fn) self[key] = fn end
    if kind == "Frame" then frames = f return f end
    assert(not combat and not button and template == "SecureActionButtonTemplate")
    function f:Show() self.visible=true end
    function f:Hide() self.visible=false end
    button = f
    function f:SetWidth(w) self.width = w end
    function f:SetHeight(h) self.height = h end
    function f:SetPoint(a, p, b, x, y)
        assert(a == "CENTER" and p == UIParent and b == a)
        self.x, self.y = x, y
    end
    function f:CreateTexture() return self end
    function f:SetAllPoints() end
    function f:SetTexture(t) self.texture = t end
    function f:RegisterForClicks(l,r) assert(l == "LeftButtonUp" and r == "RightButtonUp") end
    function f:SetAttribute(k,v) assert(not combat) self[k] = v end
    return f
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

-- Interpret only the condition sets emitted by this addon.
local function click(side, target)
    button:PreClick(side .. "Button")
    local id = side == "Left" and "1" or "2"
    assert(button["type"..id] == "macro")
    local macro = button["macrotext"..id]
    if not macro then return nil end
    assert(macro:match("^/cast "))
    for conditions, spell in macro:gmatch("%[([^%]]+)%] ([^;]+)") do
        local match = true
        for cond in conditions:gmatch("[^,]+") do
            local flags = {harm = target == "enemy" or target == "dead",
                nodead = target ~= "dead", combat = combat, nocombat = not combat}
            assert(flags[cond] ~= nil)
            match = match and flags[cond]
        end
        if match then return spell end
    end
    return nil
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
assert(WoWUIStudio.SetHunterExample(true))
assert(button.width == 64 and button.height == 64 and button.x == 0 and button.y == 200)
assert(button.texture == "M" and click("Left","enemy") == mark)
for i = 1,39 do auras[i] = "other" end
auras[40] = mark
fire("UNIT_AURA", "target")
assert(button.texture == "S" and click("Left","enemy") == shot)
assert(click("Right","enemy") == mark)
auras = {}
assert(click("Left","enemy") == mark)
for _, lock in ipairs({false,true}) do
    combat = lock
    fire(lock and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED")
    fire("PLAYER_TARGET_CHANGED")
    fire("SPELLS_CHANGED")
    assert(button.texture == (lock and "S" or "M"))
    assert(click("Left","enemy") == (lock and shot or mark))
    assert(click("Right","enemy") == mark)
    for _, side in ipairs({"Left","Right"}) do
        assert(not click(side) and not click(side,"friend") and not click(side,"dead"))
    end
end
assert(SLASH_WOWUISTUDIO1 == "/wuis")
SlashCmdList.WOWUISTUDIO()
assert(chat[2]:find("12340") and chat[2]:find("Combat Lockdown да"))
combat = false
book = {mark}
fire("PLAYER_REGEN_ENABLED")
auras = {mark}
assert(not click("Left","enemy"))
combat = true
assert(not click("Left","enemy"))
combat = false
book, auras = {shot}, {}
fire("SPELLS_CHANGED")
assert(not click("Right","enemy") and not click("Left","enemy"))
combat = true
assert(click("Left","enemy") == shot)
combat, spells = false, {}
fire("PLAYER_REGEN_ENABLED")
assert(not click("Left","enemy") and not click("Right","enemy"))
assert(button.texture == "Interface\\Icons\\INV_Misc_QuestionMark")
WoWUIStudioDB = {schemaVersion=1, x=9, y=-12, size=48}
login()
assert(not button and not frames.UNIT_AURA)
assert(WoWUIStudio.SetHunterExample(true))
combat=true
assert(not WoWUIStudio.SetHunterExample(false) and button.visible)
combat=false
assert(WoWUIStudio.SetHunterExample(false) and not button.visible and not button.PreClick and not frames.UNIT_AURA)
assert(WoWUIStudio.SetHunterExample(true) and button.visible)
assert(button.x == 9 and button.y == -12 and button.width == 48 and button.height == 48)
WoWUIStudioDB = {schemaVersion=1, x="bad", size=-2}
login()
assert(WoWUIStudio.SetHunterExample(true))
assert(button.x == 0 and button.y == 200 and button.width == 64)
assert(WoWUIStudioDB.x == "bad" and not WoWUIStudioDB.project)
local future = {schemaVersion=99}
WoWUIStudioDB = {schemaVersion=1, x=9, y=12, size=48, project=future}
login()
assert(WoWUIStudio.SetHunterExample(true))
assert(button.width == 48 and WoWUIStudioDB.project == future and not WoWUIStudio.Project.Get())
SlashCmdList.WOWUISTUDIO("core")
assert(chat[#chat]:find("unsupported project schema"))
WoWUIStudioDB = nil
login()
SlashCmdList.WOWUISTUDIO("core")
assert(chat[#chat]:find("0.11.0",1,true) and chat[#chat]:find("готов") and chat[#chat]:find("1/1"))
assert(chat[#chat]:find("схема 7"))
print("Runtime mocks OK")
