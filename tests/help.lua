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
local late=true
function m:GetStringWidth()
    if late then return 0 end
    local width=0
    for c in self.Text:gmatch("[^\128-\191][\128-\191]*") do
        width=width+(c==" " and 4 or c=="W" and 14 or 8)
    end
    return width
end
function m:GetStringHeight() return late and 0 or 16 end
function m:SetAlpha(a) self.alpha=a end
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
    assert(H.title.Text=="Справка WoW UI Studio" and H.title.Parent==r.move and r.move.mouse)
    visible(H.title)
    local function bounds(f)
        visible(f)
        assert(f.dx>=0 and f.dx+f.Width<=r.Width and f.dy<=0 and f.Height-f.dy<=r.Height)
    end
    bounds(H.search) bounds(r.divider) bounds(r.move)
    assert(H.search.scripts.OnEnterPressed and r.divider.mouse)
    assert(r.pools.Button.used==6)
    for _,b in ipairs(r.pools.Button) do
        bounds(b)
        assert(b.run and (b.scripts.OnClick or b.disabled and not b.mouse) and #b.text.Text>0)
    end
    for _,p in ipairs({H.tree,H.body}) do
        local s=p.scroll
        bounds(s)
        assert(s.child==p and s.scripts.OnMouseWheel and s.Width==p.Width and s.Width>0 and s.Height>0)
        assert(s.offset>=0 and s.offset<=s:GetVerticalScrollRange())
        assert(p.pools.Button.used>=1)
        local b=p.pools.Button[1]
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
        assert(H.tree.pools.Button.used>0 and H.body.usedLines>0 and self.Width and self.Height)
    end
    show(self)
end
local blocks=H.blocks
H.blocks=function() error("article fault") end
local ok,err=w.Command("help")
assert(not ok and err:find("article [home]",1,true) and messages[#messages]:find("article fault"))
assert(not root.shown and not root.scripts.OnUpdate and H.body.usedLines==0)
H.blocks=blocks
E.escape:Show()
click(bar,"Справка")
assert(H.root==root and not E.escape.shown)
check()
assert(root.back.disabled and root.forward.disabled and not H.search.scripts.OnMouseDown)
local early=H.body.usedLines
late=false
root.scripts.OnUpdate()
assert(H.body.usedLines<early)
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
local fallback=false
for _,f in ipairs(H.body.lines) do if f.shown and f.Text:find("Схема недоступна") then fallback=true end end
assert(fallback)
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
local function close(a,b) assert(math.abs(a-b)<.001,a.." ~= "..b) end
local function fits(f)
    visible(f)
    assert(f:GetStringWidth()<=f.Width and f:GetStringHeight()<=f.Height,f.Text)
end
local function lines(p)
    local t,last={},0
    for j=1,p.usedLines do
        local f=p.lines[j]
        fits(f)
        assert(f.dx>=0 and f.dx+f.Width<=p.Width and -f.dy>=last)
        last=f.Height-f.dy
        assert(last<=p.Height)
        t[j]=f.Text
    end
    return table.concat(t)
end
local function findButton(p,label)
    for _,b in ipairs(p.pools.Button) do
        if b.shown and b.tip:find(label,1,true) then return b end
    end
    error(label)
end
local function cards(r)
    local v=r.v
    local shown=0
    for _,f in ipairs(r.cards) do
        if f.shown then
            shown=shown+1
            visible(f)
            assert(f.Parent==r.canvas and f.Scale==v.view.zoom and f.alpha==1)
            assert(f.dx>=0 and -f.dy>=0 and (f.Width+f.dx)*f.Scale<=v.width+.01)
            assert((f.Height-f.dy)*f.Scale<=v.height+.01)
            local buttons=f.pools.Button
            for j=1,buttons.used do
                local b=buttons[j]
                visible(b) fits(b.label)
                assert(b.label.Parent==f and b.strip.Parent==f and b.strip.shown and b.label.TextColor)
                assert(b.scripts.OnClick and b.scripts.OnEnter and b.scripts.OnLeave)
                assert(b.Height-b.dy<=f.Height and b.Width+b.dx<=f.Width)
                if j==1 then assert(b.label.Text:find(f.record.type,1,true))
                else
                    local port=v.ports[f.record.id][j-1]
                    assert(b.label.Text==port.key and port.button==b)
                    close(port.y,(-f.dy-b.dy+b.Height/2)*f.Scale)
                    close(port.x,(f.dx+(port.output and f.Width or 0))*f.Scale)
                end
            end
        end
    end
    assert(shown==#v.g.nodes)
    close(v.view.x+(v.left+v.wide/2)*v.view.zoom,v.width/2)
    close(v.view.y+(v.top+v.tall/2)*v.view.zoom,v.height/2)
end
local body=H.body
local r=H.regions[1]
cards(r)
local before=r.v
drag(root.move,4,-4)
assert(r.v==before)
for _,id in ipairs({"Variable.Changed","Click","Variable.Changed"}) do
    assert(H.Open(id))
    local v=r.v
    assert(v.left>=5 and not v.movable)
    cards(r)
    if id=="Click" then
        assert(v.pins["demo-1>mouse"].kind=="String" and v.pins["demo-1>object"].kind=="ObjectRef")
        cards(H.regions[2])
    else
        assert(v.g.edges[2].out=="value" and v.g.edges[2].input=="value")
        assert(lines(body):find("Для коллекций читайте значение через Get.",1,true))
        local pin=v.pins["demo-1>value"].button
        pin.scripts.OnEnter(pin)
        assert(pin.strip.Texture==.22 and v.wires[1].alpha<1)
        pin.scripts.OnClick(pin)
        assert(H.current==id)
        pin.scripts.OnLeave(pin)
        body.scroll.scripts.OnMouseWheel(body.scroll,-100)
        click(body,findButton(body,"Выход • value").tip)
        local y=v.offset+v.pins["demo-1>value"].y-body.scroll.offset
        assert(y>=0 and y<body.scroll.Height)
        assert(w.Command("help debug") and messages[#messages]:find("pin text"))
    end
end
local function textTest()
    local key=string.rep("ЩWёж",60)
    local sample="  Русский текст  с пробелами"
    local a=H.wrap(sample.."\n\n"..key,body.Width-28)
    assert(a[1]==sample and a[2]=="" and table.concat(a,"",3)==key)
    for _,s in ipairs(a) do
        assert(not s:match("^[\128-\191]") and m.GetStringWidth({Text=s})<=a.width)
    end
    assert(a.total==#a*a.height)
    local text=lines(body)
    for i=1,3 do assert(text:find(H.pages.layout.blocks[i],1,true)) end
    local link=findButton(body,"Открыть Почему")
    assert(link.mouse and lines(link)==link.tip)
    body.scroll.scripts.OnMouseWheel(body.scroll,-500)
    assert(link.Height-link.dy-body.scroll.offset<=body.scroll.Height)
    return body.usedLines
end
assert(H.Open("layout"))
local wide=textTest()
drag(root.divider,400,0)
drag(root.resize,0,180)
assert(textTest()>wide)
local function selected(id)
    local b=findButton(H.tree,H.pages[id].title)
    local y=-b.dy-H.tree.scroll.offset
    assert(b.baseColor==E.style.selected and y>=0 and y+b.Height<=H.tree.scroll.Height)
end
selected("layout")
H.search:SetText("Transform")
click(root,"Поиск")
click(H.tree,H.pages.layout.title)
local offset=body.scroll.offset
click(body,"Открыть "..H.pages.alpha.title)
assert(H.current=="alpha" and H.search.Text=="" and body.scroll.offset==0)
assert(lines(body):find(H.pages.alpha.title,1,true))
selected("alpha")
click(root,"Назад")
assert(offset>0 and H.current=="layout" and H.search.Text=="Transform" and body.scroll.offset==offset)
selected("layout")
click(root,"Вперёд")
assert(H.current=="alpha" and root.forward.disabled)
click(root,"Назад")
click(root,"Очистить")
assert(H.Open("damage") and root.forward.disabled)
local first,second=r.v,H.regions[2].v
local z,x0,y0=first.view.zoom,first.view.x,first.view.y
local zx,xx,yy=second.view.zoom,second.view.x,second.view.y
local c=r.canvas
local function wheel(d) r.clip.scripts.OnMouseWheel(r.clip,d) end
local pin=first.allPins[1].button
local function point()
    local a=first.view
    local x,y=GetCursorPosition()
    return (x/r.clip:GetEffectiveScale()-r.clip:GetLeft()-a.x)/a.zoom,(r.clip:GetTop()-y/r.clip:GetEffectiveScale()-a.y)/a.zoom
end
cursor(120,120)
local px,py=point()
for i=1,10 do
    pin.scripts.OnMouseWheel(pin,1)
    local a,b=point()
    close(a,px) close(b,py)
    wheel(-1)
end
close(first.view.x,x0) close(first.view.y,y0)
wheel(1)
local title=r.cards[1].pools.Button[1]
cursor(0,0) title.scripts.OnMouseDown(title,"LeftButton")
cursor(45,-38) c.scripts.OnUpdate()
local x1,y1=first.view.x,first.view.y
cursor(-45,38) c.scripts.OnUpdate()
assert(first.view.x<x1 and first.view.y<y1)
title.scripts.OnMouseUp(title,"LeftButton")
title.scripts.OnClick(title)
assert(H.current=="damage")
c.scripts.OnMouseDown(c,"LeftButton")
IsMouseButtonDown=function() return false end
c.scripts.OnUpdate()
IsMouseButtonDown=nil
assert(not c.scripts.OnUpdate)
local clock=GetTime
GetTime=function() return 1 end
for i=1,2 do
    c.scripts.OnMouseDown(c,"LeftButton") c.scripts.OnMouseUp(c,"LeftButton")
end
GetTime=clock
close(first.view.zoom,z) close(first.view.x,x0) close(first.view.y,y0)
close(second.view.zoom,zx) close(second.view.x,xx) close(second.view.y,yy)
for _,id in ipairs({"On.AuraRemoved","On.Damage"}) do
    assert(H.Open(id))
    cards(r)
    assert(r.v.view.zoom<.9)
end
assert(H.Open("damage"))
body.scroll:SetVerticalScroll(body.starts[3]+7)
drag(root.divider,-80,0)
close(body.scroll.offset,body.starts[3]+7)
local savedOffset=body.scroll.offset
H.Close()
assert(H.Open())
root.scripts.OnUpdate()
close(body.scroll.offset,savedOffset)
click(root,"Сбросить окно")
assert(H.Open("Click"))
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
root.move.Parent.scripts.OnUpdate()
assert(root.uiScale==.65)
H.Resize()
assert(H.Open("layout"))
textTest()
assert(H.Open("On.Damage"))
wheel(1)
click(body,findButton(body,"Выход • CreditIsGroupMemberAvailable").tip)
local credit=r.v.pins["demo-1>CreditIsGroupMemberAvailable"]
local screenY=r.v.offset+credit.y-body.scroll.offset
assert(credit.x>=0 and credit.x<=r.v.width and screenY>0 and screenY<body.scroll.Height)
assert(H.Open("Variable.Changed"))
wheel(1)
click(body,findButton(body,"Выход • version").tip)
local port=r.v.pins["demo-1>version"]
local cy=r.v.offset+port.y-body.scroll.offset
assert(port.x>=0 and port.x<=r.v.width and cy>0 and cy<body.scroll.Height)
rendererFault=true
wheel(1)
assert(not r.v and lines(body):find("Log.Number.value",1,true))
assert(H.Open("Click"))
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
local beforeMessages=#messages
local diagrams=0
for _,page in ipairs(H.order) do
    assert(H.Open(page.id))
    assert(lines(body):find(page.title,1,true))
    for _,region in ipairs(H.regions) do
        if region.v then
            diagrams=diagrams+1
            for _,card in ipairs(region.cards) do
                if card.shown then
                    for j=1,card.usedLines do fits(card.lines[j]) end
                end
            end
        end
    end
    assert(#messages==beforeMessages,messages[#messages])
end
print("Reader pages and diagrams",#H.order,diagrams)
H.Close()
assert(db.project==project)
db.editorWorkspace=workspace
if workspace then workspace.help=nil end
if E.layout then E.layout.help=nil end
m.SetFrameStrata,m.SetScrollChild,m.GetVerticalScrollRange,m.Show=strata,child,range,show
DEFAULT_CHAT_FRAME.AddMessage=log
print("Help setup, article, diagram, geometry, retry OK")
