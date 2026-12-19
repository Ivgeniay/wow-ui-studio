local mock=assert(loadfile("tests/components.lua"))("editor")
dofile("tests/view_mock.lua")(mock)
local m=mock.methods
function m:SetTexCoord() end
function m:SetVertexColor(...) self.tint={...} end
-- Native model for tests only. Compare the client's own reading in Inspector.
function m:GetEffectiveAlpha()
    return (self.alpha or 1)*(self.Parent==UIParent and 1 or self.Parent:GetEffectiveAlpha())
end
assert(mock.boot())
local w=WoWUIStudio
local P,R=w.Project,w.Runtime
local main="scene-main"
local function create(parent,a)
    local id=assert(P.CreateObject(main,"Group",parent))
    local shape=assert(P.AddComponent(id,"Shape",{passAlpha=true,fillColor={.2,.3,.4,a}}))
    return id,shape
end
local root,parent=create(nil,.5)
local child,second=create(root,.5)
local leaf=create(child,.8)
local function check(x,y,z)
    assert(R.FrameAlpha(root)*.5==x)
    assert(R.FrameAlpha(child)*.5==y)
    assert(R.FrameAlpha(leaf)*.8==z)
end
check(.5,.25,.2)
assert(P.SetComponentProperties(parent,{passAlpha=false}))
check(.5,.5,.4)
assert(P.SetComponentProperties(parent,{passAlpha=true}))
local plans=select(3,w.Shapes.stats())
mock.combat(true)
w.Bindings.Override(parent,{fillColor={1,0,0,.25}})
assert(R.FrameAlpha(root)==1 and R.FrameAlpha(child)==.25 and R.FrameAlpha(leaf)==.125)
assert(not P.SetGroupAlpha(child,.1))
w.Bindings.Release(parent,{fillColor=true})
mock.combat(false)
assert(select(3,w.Shapes.stats())==plans)
check(.5,.25,.2)
assert(P.SetComponentEnabled(second,false) and R.FrameAlpha(leaf)==.5)
assert(P.SetComponentEnabled(second,true))
assert(P.SetParent(child,nil) and R.FrameAlpha(child)==1)
assert(P.SetParent(child,root))
assert(not P.SetGroupAlpha(root,-1))
assert(P.SetGroupAlpha(root,.5))
check(.25,.125,.1)
assert(P.RemoveComponent(parent))
check(.25,.25,.2)
assert(R.UnloadScene(main) and R.LoadScene(main))
check(.25,.25,.2)
assert(mock.boot())
assert(WoWUIStudio.Runtime.FrameAlpha(leaf)==.25)
print("Opacity inheritance, overrides, pooling and reload OK")
