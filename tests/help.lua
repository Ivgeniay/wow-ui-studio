local mock,click,bar,cursor,viewport=...
local w,m=WoWUIStudio,mock.methods
local H,E=w.Help,w.Editor
local db=WoWUIStudioDB
local project,workspace=db.project,db.editorWorkspace
local messages={}
local log=DEFAULT_CHAT_FRAME.AddMessage
DEFAULT_CHAT_FRAME.AddMessage=function(_,msg) messages[#messages+1]=msg end
local strata,child,range=m.SetFrameStrata,m.SetScrollChild,m.GetVerticalScrollRange
function m:SetFrameStrata(v) self.strata=v end
function m:SetScrollChild(p) self.child=p end
function m:GetVerticalScrollRange() return math.max(0,self.child.Height-self.Height) end
-- Native regions start shown and inherit alpha. Do not infer input or clipping from IsShown alone.
local function visible(f)
    while f~=UIParent do
        assert(f and f.shown~=false and (f.alpha or 1)>0)
        if f~=H.root and f.kind~="FontString" then
            assert(f.strata=="FULLSCREEN_DIALOG" and f:GetFrameLevel()>f.Parent:GetFrameLevel())
        end
        f=f.Parent
    end
end
local function check()
    local r=H.root
    assert(r.shown and r.mouse and r:GetFrameLevel()>E.windows.info:GetFrameLevel())
    assert(r.dx>=0 and r.dy<=0 and (r.dx+r.Width)*r.Scale<=UIParent:GetWidth()+.001)
    assert((r.Height-r.dy)*r.Scale<=UIParent:GetHeight()+.001)
    assert(H.title.Text=="Справка" and H.title.AllPoints==r.move and r.move.mouse)
    visible(H.title)
    local function bounds(f)
        visible(f)
        assert(f.dx>=0 and f.dx+f.Width<=r.Width and f.dy<=0 and f.Height-f.dy<=r.Height)
    end
    bounds(H.search) bounds(r.divider) bounds(r.move)
    assert(H.search.scripts.OnEnterPressed and r.divider.mouse)
    assert(r.pools.Button.used==5)
    for _,b in ipairs(r.pools.Button) do
        bounds(b)
        assert(b.run and b.scripts.OnClick and #b.text.Text>0)
    end
    for _,p in ipairs({H.tree,H.body}) do
        local s=p.scroll
        bounds(s)
        assert(s.child==p and s.scripts.OnMouseWheel and s.Width==p.Width and s.Width>0 and s.Height>0)
        assert(s.offset>=0 and s.offset<=s:GetVerticalScrollRange())
        assert(p.pools.Button.used>=2)
        local b=p.pools.Button[2]
        visible(b)
        assert(b.dx+b.Width<=p.Width and b.Height-b.dy<=p.Height and #b.text.Text>0)
    end
    assert(H.tree.scroll.dx+H.tree.Width<=r.divider.dx and r.divider.dx+r.divider.Width<=H.body.scroll.dx)
end
assert(w.Command("help debug") and not H.root)
local box=E.box
E.box=function() error("setup fault") end
click(bar,"Справка")
assert(messages[#messages]:find("setup [home]",1,true) and messages[#messages]:find("setup fault"))
E.box=box
local root=H.root
assert(w.Command("help close") and not root.shown)
local show=m.Show
function m:Show()
    if self==root then
        assert(H.tree.pools.Button.used>0 and H.body.pools.Button.used>1 and self.Width and self.Height)
    end
    show(self)
end
local blocks=H.blocks
H.blocks=function() error("article fault") end
local ok,err=w.Command("help")
assert(not ok and err:find("article [home]",1,true) and messages[#messages]:find("article fault"))
assert(not root.shown and not root.scripts.OnUpdate and H.body.pools.Button.used==0)
H.blocks=blocks
E.escape:Show()
click(bar,"Справка")
assert(H.root==root and not E.escape.shown)
check()
root.scripts.OnUpdate()
assert(not root.scripts.OnUpdate)
check()
local n=0
for _,name in ipairs(UISpecialFrames) do if name=="WUISManual" then n=n+1 end end
assert(n==1)
local rendererFault
local renderer=E.graphRenderer
E.graphRenderer=function(...)
    local draw=renderer(...)
    return function(v)
        draw(v)
        if rendererFault then rendererFault=false error("diagram fault") end
    end
end
rendererFault=true
assert(H.Open("Click"))
assert(messages[#messages]:find("diagram 1 [Click]",1,true) and messages[#messages]:find("diagram fault"))
assert(not H.regions[1].v and H.regions[2].v)
check()
click(root,"Закрыть")
assert(E.escape.shown)
E.escape:Hide()
E.graphRenderer=renderer
assert(H.Open("Click") and H.regions[1].v)
local function drag(f,a,b)
    cursor(0,0) f.scripts.OnMouseDown()
    cursor(a,b) root.scripts.OnUpdate() f.scripts.OnMouseUp()
    assert(not root.scripts.OnUpdate)
    check()
end
drag(root.move,8,-8)
drag(root.divider,16,0)
drag(root.resize,40,-40)
local saved=db.editorWorkspace.help
assert(saved.left==262 and saved.width==1030 and saved.height==710)
H.search:SetFocus()
root:Hide() root.scripts.OnHide()
assert(not H.search.focus and not H.regions[1].v and not H.regions[2].v)
assert(H.Open() and H.current=="Click" and root.Width==saved.width and root.divider.dx==saved.left)
viewport(520,320,.65)
H.Resize()
check()
H.body.scroll.scripts.OnMouseWheel(H.body.scroll,-500)
assert(H.body.scroll.offset==H.body.scroll:GetVerticalScrollRange() and H.body.scroll.offset>0)
root.move.scripts.OnMouseDown()
assert(w.Command("help close") and not root.scripts.OnUpdate)
db.editorWorkspace.help={width=0/0,height=math.huge,left=-100,x={},y=9999}
assert(H.Open())
check()
w.Command("help close")
viewport(1440,940,.8)
assert(db.project==project)
db.editorWorkspace=workspace
if workspace then workspace.help=nil end
if E.layout then E.layout.help=nil end
m.SetFrameStrata,m.SetScrollChild,m.GetVerticalScrollRange,m.Show=strata,child,range,show
DEFAULT_CHAT_FRAME.AddMessage=log
print("Help setup, article, diagram, geometry, retry OK")
