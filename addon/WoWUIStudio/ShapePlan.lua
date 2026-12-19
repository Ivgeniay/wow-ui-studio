-- All coordinates here are rendered UI units, measured from the top left.
local S={quality={Low=9,Normal=17,High=33},budget=576}
WoWUIStudio.Shapes=S
local min,max,sqrt,floor,ceil=math.min,math.max,math.sqrt,math.floor,math.ceil
local function number(n)
    assert(type(n)=="number" and n>=0 and n<math.huge,"invalid shape dimension")
    return n
end
local function inset(r,d)
    if d>=r then return 0 end
    return r-sqrt(max(0,d*(2*r-d)))
end
function S.uv(a,width,height,u0,u1,v0,v1)
    return u0+(u1-u0)*a.x/width,u0+(u1-u0)*a.right/width,
        v0+(v1-v0)*a.y/height,v0+(v1-v0)*a.bottom/height
end

function S.plan(width,height,p,scale,pixel,cap)
    number(width) number(height) number(scale)
    assert(number(pixel)>0 and number(cap)>=3 and cap%1==0 and cap<=33)
    local parts={}
    if width==0 or height==0 or scale==0 then return parts,false end
    local h,w=height,width
    local limit=min(w,h)/2
    local ellipse=p.mode=="Ellipse" or p.mode=="Circle"
    if p.mode=="Circle" then w,h=2*limit,2*limit end
    local dx,dy=(width-w)/2,(height-h)/2
    local function radius(key)
        if p.mode=="Rectangle" then return 0 end
        if ellipse then return h/2 end
        if p.mode=="Capsule" then return limit end
        return min(limit,number(p.separate and p[key] or p.radius)*scale)
    end
    local tl,tr,bl,br=radius("TL"),radius("TR"),radius("BL"),radius("BR")
    local top,lower=max(tl,tr),max(bl,br)
    local stroke=min(limit,number(p.stroke or 0)*scale)
    local nt,nb=ceil(top/pixel),ceil(lower/pixel)
    local center=top<h-lower and 1 or 0
    local reduced=nt+nb+center>cap
    if reduced then
        local n=cap-center
        local low,high=max(nt>0 and 1 or 0,n-nb),min(nt,n-(nb>0 and 1 or 0))
        nt=min(high,max(low,floor(.5+n*top/(top+lower))))
        nb=n-nt
    end
    local function emit(x,y,right,bottom,border)
        if x<right and y<bottom then
            parts[#parts+1]={x=x,y=y,right=right,bottom=bottom,border=border}
        end
    end
    local function band(y,b)
        local m=(y+b)/2
        local d=min(m,h-m)
        local function bounds(s)
            if ellipse then
                local rx,ry=w/2-s,h/2-s
                local span=rx*sqrt(max(0,1-((m-h/2)/ry)^2))
                return w/2-span,w/2+span
            end
            local l,r=tl,tr
            if m>h/2 then l,r=bl,br end
            return s+inset(l-s,d-s),w-s-inset(r-s,d-s)
        end
        local l,r=bounds(0)
        if stroke==0 or d<stroke or stroke>=limit then
            emit(l,y,r,b,stroke>0)
        else
            local a,z=bounds(stroke)
            a,z=min(r,max(l,a)),max(l,min(r,z))
            emit(l,y,a,b,true)
            emit(a,y,z,b,false)
            emit(z,y,r,b,true)
        end
    end
    -- Share one snapped cut across adjacent bands. Split at the two stroke edges.
    local cuts={0,h}
    for i=1,nt do cuts[#cuts+1]=top*i/nt end
    for i=1,nb do cuts[#cuts+1]=h-lower*i/nb end
    if stroke>0 then
        cuts[#cuts+1]=stroke
        cuts[#cuts+1]=h-stroke
    end
    table.sort(cuts)
    local prev=0
    for _,cut in ipairs(cuts) do
        local y=floor(cut/pixel+.5)*pixel
        if cut==h or h-y<pixel-1e-8 then y=h end
        if y>prev and (y==h or y-prev>=pixel-1e-8) then
            band(prev,y)
            prev=y
        end
    end
    if stroke==0 and #parts<nt+nb+center then reduced=true end
    return parts,reduced,dx,dy,w,h
end
