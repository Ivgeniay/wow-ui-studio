WoWUIStudio={}
dofile("addon/WoWUIStudio/Layout.lua")
local L=WoWUIStudio.Layout
local function near(a,b)
    assert(math.abs(a-b)<1e-8,("%g ~= %g"):format(a,b))
end
local function props(patch)
    local p=L.defaults()
    for k,v in pairs(patch) do p[k]=v end
    return p
end
local view=L.viewport(200,100)
local wide=L.viewport(400,200)
local p=props{sizeDeltaX=40,anchoredPositionX=10}
for _,v in ipairs({view,wide}) do
    local r=L.solve(v,p)
    near(r.logicalX,40)
    near(r.startX,v.logicalX/2-10)
    local fixed=props{sizeDeltaX=40,anchorMinX=0,anchorMaxX=0,pivotX=0,anchoredPositionX=10}
    near(L.solve(v,fixed).startX,10)
    for _,axis in ipairs({"X","Y","XY"}) do
        local stretch=L.defaults()
        for a in axis:gmatch(".") do
            stretch["anchorMin"..a],stretch["anchorMax"..a],stretch["sizeDelta"..a]=0,1,-20
        end
        for a in axis:gmatch(".") do
            near(L.solve(v,stretch)["start"..a],10)
            near(L.solve(v,stretch)["logical"..a],v["logical"..a]-20)
            near(L.solve(L.viewport(5,5),stretch)["logical"..a],1)
            near(L.solve(v,stretch)["logical"..a],v["logical"..a]-20)
        end
    end
end
local a=props{scaleX=2,scaleY=.5,sizeDeltaX=200,sizeDeltaY=100}
local root=L.solve(wide,a)
local b=props{anchorMinX=0,anchorMaxX=0,anchorMinY=0,anchorMaxY=0,pivotX=0,pivotY=0,
    sizeDeltaX=40,sizeDeltaY=30,anchoredPositionX=10,anchoredPositionY=20}
local child=L.solve(root,b)
near(child.startX-root.startX,20)
near(child.startY-root.startY,10)
near(child.extentX,80)
near(child.extentY,15)
b.scaleX,b.scaleY=.5,2
local second=L.solve(root,b)
near(second.extentX,40)
near(second.extentY,30)
near(second.pivotX,child.pivotX)
near(second.pivotY,child.pivotY)
local c=props{anchorMinX=.2,anchorMaxX=.8,anchorMinY=.1,anchorMaxY=.6,pivotX=.25,pivotY=.8,
    scaleX=1.5,scaleY=.25,sizeDeltaX=-4,sizeDeltaY=5,anchoredPositionX=3,anchoredPositionY=-2}
local third=L.solve(second,c)
near(third.startX-second.startX,9.5)
near(third.startY-second.startY,9)
near(third.extentX,30)
near(third.extentY,5)
a.anchoredPositionX,a.anchoredPositionY=20,-20
local moved=L.solve(L.solve(L.solve(wide,a),b),c)
near(moved.startX-third.startX,20)
near(moved.startY-third.startY,-20)
for _,n in pairs(L.points) do
    local result=L.preset(second,c,n[1],n[2])
    for _,key in ipairs({"startX","startY","extentX","extentY","pivotX","pivotY"}) do
        near(L.solve(second,result)[key],third[key])
    end
end
-- Legacy SetPoint in child units. Derive fractions independently from names.
local function fraction(name,lo,hi)
    return name:find(lo) and 0 or name:find(hi) and 1 or .5
end
local count=0
for point in pairs(L.points) do
    for relative in pairs(L.points) do
        local base=L.viewport(1234,756)
        local x,y,w,h,s=0,0,1234,756,1
        for _,scale in ipairs({1.75,.4,2.1}) do
            local old={x=12,y=-7,width=94,height=23,anchor=point,relativeAnchor=relative,scale=scale}
            local new=L.migrate(old)
            assert(L.validate(new))
            base=L.solve(base,new)
            s=s*scale
            x=x+w*fraction(relative,"LEFT","RIGHT")+s*(12-94*fraction(point,"LEFT","RIGHT"))
            y=y+h*fraction(relative,"BOTTOM","TOP")+s*(-7-23*fraction(point,"BOTTOM","TOP"))
            w,h=94*s,23*s
            near(base.startX,x) near(base.startY,y) near(base.extentX,w) near(base.extentY,h)
            count=count+1
        end
    end
end
assert(count==243)
for _,bad in ipairs({{anchorMinY=.8},{anchorMaxX=1.1},{pivotY=-.1},{pivotX=0/0},{scaleX=0},
    {scaleY=-1},{sizeDeltaX=0},{sizeDeltaY=1e7},{anchoredPositionX=math.huge},{scale=1},{width=10}}) do
    assert(not L.validate(props(bad)))
end
local huge=props{scaleX=1000}
assert(not pcall(L.solve,L.solve(view,huge),huge))
print("Layout OK, legacy rectangles",count)
