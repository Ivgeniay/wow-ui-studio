-- All world distances here are in UIParent units. No native frames or pixels.
local L = {}
WoWUIStudio.Layout = L
local axes = {"X","Y"}
local defaults = {anchoredPosition=0, sizeDelta=64, scale=1, pivot=.5, anchorMin=.5, anchorMax=.5}

function L.defaults()
    local p = {}
    for key,v in pairs(defaults) do p[key.."X"],p[key.."Y"] = v,v end
    return p
end

local function within(n,lo,hi)
    return type(n)=="number" and n>=lo and n<=hi
end

function L.validate(p)
    local fields = L.defaults()
    for k in pairs(p) do
        if not fields[k] then return nil,"unknown Transform field "..tostring(k) end
    end
    for k in pairs(fields) do
        local lo,hi = 0,1
        if k:match("^scale") then lo,hi=.001,1000
        elseif k:match("^sizeDelta") or k:match("^anchored") then lo,hi=-1e6,1e6 end
        if not within(p[k],lo,hi) then return nil,"invalid Transform "..k end
    end
    for _,a in ipairs(axes) do
        local lo,hi = p["anchorMin"..a],p["anchorMax"..a]
        if lo>hi then return nil,"anchorMin > anchorMax "..a end
        if lo==hi and p["sizeDelta"..a]<=0 then return nil,"invalid fixed size "..a end
    end
    return true
end

L.points = {TOPLEFT={0,1}, TOP={.5,1}, TOPRIGHT={1,1}, LEFT={0,.5}, CENTER={.5,.5},
    RIGHT={1,.5}, BOTTOMLEFT={0,0}, BOTTOM={.5,0}, BOTTOMRIGHT={1,0}}

function L.migrate(old)
    local keys = {x=true,y=true,width=true,height=true,scale=true,anchor=true,relativeAnchor=true}
    for k in pairs(old) do assert(keys[k],"unknown legacy Transform property") end
    local pivot = assert(L.points[old.anchor],"invalid legacy anchor")
    local anchor = assert(L.points[old.relativeAnchor],"invalid legacy relativeAnchor")
    local s = old.scale
    assert(type(s)=="number" and type(old.x)=="number" and type(old.y)=="number","invalid legacy offset/scale")
    -- 0.4.2 passed offsets to SetPoint in the positioned region's units.
    return {anchoredPositionX=old.x*s,anchoredPositionY=old.y*s,sizeDeltaX=old.width,sizeDeltaY=old.height,
        scaleX=s,scaleY=s,pivotX=pivot[1],pivotY=pivot[2],
        anchorMinX=anchor[1],anchorMaxX=anchor[1],anchorMinY=anchor[2],anchorMaxY=anchor[2]}
end

function L.viewport(w,h)
    assert(within(w,1,1e6) and within(h,1,1e6),"invalid viewport")
    return {logicalX=w,logicalY=h,startX=0,startY=0,worldScaleX=1,worldScaleY=1,native=1}
end

local function reference(parent,p,a)
    local size = parent["logical"..a]
    local lo,hi = p["anchorMin"..a],p["anchorMax"..a]
    local span = size*(hi-lo)
    return size*lo + span*p["pivot"..a],span
end

-- Input properties already validated by the model.
function L.solve(parent,p)
    local r = {}
    for _,a in ipairs(axes) do
        local ref,span = reference(parent,p,a)
        local inherited = parent["worldScale"..a]
        local scale = inherited*p["scale"..a]
        local size = span + p["sizeDelta"..a]
        if span>0 then size=math.max(1,size) end
        local pivot = parent["start"..a] + inherited*(ref+p["anchoredPosition"..a])
        local extent = size*scale
        local start = pivot-p["pivot"..a]*extent
        assert(within(scale,1e-5,1e5) and within(extent,1e-6,1e8) and within(start,-1e8,1e8),
            "Transform world bounds exceeded "..a)
        r["logical"..a],r["worldScale"..a],r["pivot"..a] = size,scale,pivot
        r["start"..a],r["extent"..a] = start,extent
    end
    r.native = math.min(r.worldScaleX,r.worldScaleY)
    return r
end

function L.preset(parent,p,x,y)
    local r = L.solve(parent,p)
    local result = {}
    for k,v in pairs(p) do result[k]=v end
    for i,a in ipairs(axes) do
        local n = y
        if i==1 then n=x end
        result["anchorMin"..a],result["anchorMax"..a] = n or 0,n or 1
        local ref,span = reference(parent,result,a)
        local oldRef = reference(parent,p,a)
        result["anchoredPosition"..a] = p["anchoredPosition"..a]+(oldRef-ref)
        result["sizeDelta"..a] = r["logical"..a]-span
    end
    return result
end

function L.drag(parent,p,r,dx,dy,resize)
    local patch = {}
    for i,a in ipairs(axes) do
        local delta = i==1 and dx or dy
        local shift = delta/parent["worldScale"..a]
        if resize and delta~=0 then
            local old = r["logical"..a]
            local size = math.max(1,old+(i==1 and delta or -delta)/r["worldScale"..a])
            local _,span = reference(parent,p,a)
            patch["sizeDelta"..a] = size-span
            shift = (size-old)*p["scale"..a]*(p["pivot"..a]-(i==1 and 0 or 1))
        end
        patch["anchoredPosition"..a] = p["anchoredPosition"..a]+shift
    end
    return patch
end

-- Allocation is expressed in parent units, before applying inherited world scale.
function L.capacity(base,p)
    local horizontal=p.direction=="Horizontal"
    local x,y=base.logicalX-p.left-p.right,base.logicalY-p.top-p.bottom
    if math.min(x,y)<=0 then return 0 end
    return math.floor(((horizontal and x or y)+p.spacing)/(p.size+p.spacing))
end

function L.arrange(base,props,p,index)
    local t=WoWUIStudio.Model.copy(props)
    local h=p.direction=="Horizontal"
    local offset=(index-1)*(p.size+p.spacing)
    for _,a in ipairs(axes) do
        local x=a=="X"
        local main=x==h
        local scale=t["scale"..a]
        local length=base["logical"..a]
        local near,far=x and p.left or p.top,x and p.right or p.bottom
        local available=math.max(1,length-near-far)
        local span=length*(t["anchorMax"..a]-t["anchorMin"..a])
        local extent=math.max(1,span+t["sizeDelta"..a])*scale
        if main then extent=p.size
        elseif p.align=="Stretch" then extent=available end
        local shift=main and offset or (available-extent)*({Start=0,Center=.5,End=1,Stretch=0})[p.align]
        local start=x and near+shift or length-near-shift-extent
        t["anchorMin"..a],t["anchorMax"..a]=0,0
        t["sizeDelta"..a]=extent/scale
        t["anchoredPosition"..a]=start+extent*t["pivot"..a]
    end
    return t
end

function L.managed(order)
    local groups,slots={},{}
    for _,o in ipairs(order) do
        local g=groups[o.parentId]
        if g and o.enabled then
            g.count=g.count+1
            slots[o.id]={layout=g.props,index=g.count}
        end
        for _,c in ipairs(o.components) do
            if c.type=="Layout" and c.enabled then groups[o.id]={props=c.properties,count=0} end
        end
    end
    return slots
end
function L.localProps(base,props,slot)
    if slot then return L.arrange(base,props,slot.layout,slot.index) end
    return props
end
