local combat, calls, frames = false, 0, {}
UIParent = {}
function UIParent:GetWidth() return 1000 end
function UIParent:GetHeight() return 800 end
function UIParent:GetEffectiveScale() return .8 end

function InCombatLockdown() return combat end
local function touch()
    calls = calls + 1
    assert(not combat)
end
function CreateFrame(kind, name, parent, template)
    touch()
    assert(kind == "Frame" and not name and parent == UIParent and not template)
    local f = {}
    frames[#frames+1] = f
    function f:Hide() touch() self.visible = false end
    function f:Show() touch() self.visible = true end
    function f:SetWidth(v) touch() self.width = v end
    function f:SetHeight(v) touch() self.height = v end
    function f:SetScale(v) touch() self.scale = v end
    function f:SetParent(p) touch() self.parent = p end
    function f:ClearAllPoints() touch() self.anchor = nil end
    function f:SetPoint(a, p, b, x, y)
        touch()
        assert(not self.anchor and p == self.parent)
        self.anchor, self.relative, self.x, self.y = a, b, x, y
    end
    return f
end

local P, R, S, C, command
local function boot()
    WoWUIStudio = {}
    frames = {}
    for _, name in ipairs({"Model","Layout","Runtime","Transform","Builtins","Assets","Visuals","ShapePlan","Shapes","Input","Storage","Delete","Demo","Commands"}) do
        dofile("addon/WoWUIStudio/" .. name .. ".lua")
    end
    local w = WoWUIStudio
    P, R, S, C, command = w.Project, w.Runtime, w.Storage, w.Components, w.Command
    return S.Load()
end
local function reject(ok, err)
    assert(ok == nil and type(err) == "string", tostring(err))
end
WoWUIStudioDB = {schemaVersion=1, x=89, y=-22, size=47}
assert(boot())
local db = WoWUIStudioDB
assert(db.schemaVersion == 1 and db.project.schemaVersion == 7 and db.project.nextId == 1)
assert(db.x == 89 and db.y == -22 and db.size == 47 and #frames == 0)
assert(R.IsSceneLoaded("scene-main") and #P.Get().scenes == 1)
assert(command("smoke create"))
assert(command("smoke create"))
assert(command("smoke load"))
assert(command("core"):find("2/2") and #frames == 1)
assert(command("smoke status"):find("x=137 enabled=true active=true"))
assert(S.Save() and boot())
assert(command("smoke status"):find("wuis%-probe wuis%-position x=137 enabled=true active=true"))
assert(command("smoke unload") and boot())
assert(command("smoke status"):find("enabled=false active=false"))
assert(command("smoke remove") and boot() and #P.Get().scenes == 1)

local main = "scene-main"
local scene = assert(P.CreateScene("Main"))
local root = assert(P.CreateObject(scene, "same"))
local child = assert(P.CreateObject(scene, "same", root))
local other = assert(P.CreateObject(main, "same"))
local otherFrame = frames[1]
local tid = P.Get().scenes[2].objects[1].components[1].id
local copy = P.Get()
copy.scenes[2].id = main
reject(P.Validate(copy))
assert(P.Get().scenes[2].id == scene)
copy = P.Get()
copy.scenes[2].objects[2].components[1].id = tid
reject(P.Validate(copy))
copy = P.Get()
copy.scenes[3] = copy.scenes[2]
copy.scenes[2] = nil
reject(P.Validate(copy))
assert(R.LoadScene(scene))
assert(frames[2].parent == UIParent and frames[3].parent == frames[2])
assert(frames[3].visible and frames[2].width == 64)
assert(P.SetComponentProperties(tid, {anchoredPositionX=14,anchoredPositionY=-16,sizeDeltaX=33,sizeDeltaY=44,scaleX=2,scaleY=2,pivotY=1,anchorMinX=0,anchorMaxX=0}))
local f = frames[2]
assert(f.x == -9.5 and f.y == 148 and f.scale == 2 and f.width == 33 and f.height == 44)
assert(f.anchor == "BOTTOMLEFT" and f.relative == "BOTTOMLEFT" and frames[3].parent == f)
assert(P.SetParent(child, nil) and frames[3].parent == UIParent)
assert(P.SetParent(child, root) and frames[3].parent == f)
assert(boot() and R.GetObject(child).active and R.GetComponent(tid).active)
assert(frames[2].x == -9.5 and frames[3].parent == frames[2])
otherFrame = frames[1]
local extra = assert(P.CreateObject(main, "extra"))
assert(extra ~= root and extra ~= child and extra ~= other)
assert(P.RemoveObject(extra))

local before, saved = calls, db.project
reject(P.SetParent(root, child))
reject(P.SetParent(root, root))
reject(P.SetParent(child, other))
reject(P.SetParent(child, "missing"))
reject(P.RemoveComponent(tid))
reject(P.SetComponentEnabled(tid, false))
reject(P.AddComponent(root, "Transform"))
reject(P.AddComponent(root, "missing"))
local cycle = {}
cycle.self = cycle
for _, bad in ipairs({0/0, math.huge, function() end, io.stdout, cycle,
    setmetatable({}, {}), frames[1], "oops"}) do
    reject(P.SetComponentProperties(tid, {anchoredPositionX=bad}))
end
reject(P.SetComponentProperties(tid, {sizeDeltaX=0}))
reject(P.SetComponentProperties(tid, {anchor="bad"}))
combat = true
reject(P.CreateScene("bad"))
reject(P.RemoveObject(root))
reject(P.SetComponentProperties(tid, {anchoredPositionX=13}))
reject(R.UnloadScene(scene))
reject(S.Save())
reject(command("smoke create"))
assert(command("core"):find("бой да") and R.GetObject(child).active)
assert(calls == before and saved == db.project and P.Get().scenes[2].objects[2].parentId == root)
combat = false

local trace, defaults, previous = {}, {nested={}}, {}
local function expect(s)
    assert(table.concat(trace, " ") == s, table.concat(trace, " "))
    trace = {}
end
local fault
local spec = {
    defaults=function() return defaults end,
    validate=function(p) return type(p.nested)=="table" end,
    create=function(ctx, def)
        local id = ctx.owner.id
        assert(ctx.sceneId == scene and ctx.owner.frame)
        if fault == "factory" and id == child then error("factory") end
        local instance = {}
        local function event(key)
            trace[#trace+1] = key .. (id == root and "R" or "C")
            if id == child and fault == key then error("fault " .. key) end
        end
        function instance:OnInit()
            assert(not def.properties.nested.used and not previous[self])
            def.properties.nested.used, previous[self] = true, true
            event("i")
        end
        function instance:OnEnable() assert(ctx.owner.frame.visible) event("+") end
        function instance:OnDisable() assert(ctx.owner.frame.visible) event("-") end
        function instance:OnDestroy() event("d") end
        return instance
    end
}
assert(C.Register("Probe", spec))
reject(C.Register("Probe", spec))
reject(C.Register("Bad", {}))
local a = assert(P.AddComponent(root, "Probe"))
local b = assert(P.AddComponent(child, "Probe"))
assert(not defaults.nested.used and P.Validate(P.Get()))
assert(R.LoadScene(scene))
expect("iR +R iC +C")
assert(P.SetObjectEnabled(root,false) and P.SetObjectEnabled(root,false))
assert(not R.GetObject(child).active and not frames[3].visible)
assert(P.SetObjectEnabled(child,false) and P.SetObjectEnabled(root,true))
assert(not R.GetObject(child).active)
assert(P.SetComponentEnabled(b,false) and P.SetObjectEnabled(child,true))
assert(not R.GetComponent(b).active and R.GetObject(child).active)
assert(P.SetComponentEnabled(b,true))
expect("-C -R +R +C")
assert(R.UnloadScene(scene) and R.UnloadScene(scene))
expect("-C dC -R dR")
assert(not R.GetObject(root) and R.GetObject(other).active and otherFrame.visible)
local count = #frames
for _, key in ipairs({"i", "factory", "+"}) do
    fault = key
    reject(R.LoadScene(scene))
    assert(not R.IsSceneLoaded(scene) and not R.GetComponent(a) and not R.GetObject(child))
    assert(not P.Get().scenes[2].enabled and otherFrame.visible)
    expect(key == "i" and "iR +R iC dC -R dR" or
           key == "+" and "iR +R iC +C -C dC -R dR" or "iR +R -R dR")
end
fault = nil
assert(R.LoadScene(scene))
fault = "d"
reject(R.UnloadScene(scene))
expect("iR +R iC +C -C dC -R dR")
assert(P.Get().scenes[2].enabled and not R.IsSceneLoaded(scene) and not R.GetComponent(a))
fault = nil
for i=1,10 do
    assert(R.LoadScene(scene) and R.UnloadScene(scene))
    assert(not frames[2].visible and not frames[3].visible and frames[3].parent == UIParent)
end
assert(#frames == count and R.LoadScene(scene))
assert(P.RemoveComponent(b) and not R.GetComponent(b))
assert(P.RemoveObject(root) and not R.GetObject(child) and #P.Get().scenes[2].objects == 0)
assert(P.RemoveScene(scene) and R.IsSceneLoaded(main))

local valid = P.Get()
for _, corrupt in ipairs({{schemaVersion=3}, {schemaVersion=2}, {schemaVersion=1}, false}) do
    db.project = corrupt
    reject(boot())
    assert(db.project == corrupt and not P.Get() and #frames == 0)
end
table.insert(valid.scenes[1].objects[1].components,
    {id="unknown",type="Future",enabled=true,properties={}})
db.project = valid
reject(boot())
assert(db.project == valid and #frames == 0)
db.schemaVersion = 2
reject(boot())
assert(db.schemaVersion == 2 and db.project == valid)
print("Core mocks OK")
