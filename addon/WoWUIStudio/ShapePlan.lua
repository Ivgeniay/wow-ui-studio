-- All coordinates here are rendered UI units, measured from the top left.
local S={quality={Low=9,Normal=17,High=33,["Very High"]=65,Ultra=129,Auto=129},budget=576}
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
    assert(number(pixel)>0 and number(cap)>=3 and cap%1==0 and cap<=129)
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
    local function cut(r,i,n)
        local f=i/n
        if cap<=33 or r<=n*pixel then return r*f end
        -- Reserve a pixel per band, concentrate remaining samples at the poles.
        return i*pixel+(r-n*pixel)*f*(.5+.5*f)
    end
    for i=1,nt do cuts[#cuts+1]=cut(top,i,nt) end
    for i=1,nb do cuts[#cuts+1]=h-cut(lower,i,nb) end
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

-- Nine slices share the same four cuts on each axis. A ring uses only
-- corner quadrants and four solid rails. Its inner disk is inset by s.
function S.slices(w,h,p,scale)
    local limit=min(w,h)/2
    local r=p.mode=="Capsule" and limit or min(limit,p.radius*scale)
    local s=min(limit,p.stroke*scale)
    if p.mode=="Rectangle" then r=0 end
    if p.mode=="Rounded Rectangle" and p.separate then
        if p.TL~=p.TR or p.BL~=p.BR or p.BL~=p.TL then return end
        r=min(limit,p.TL*scale)
    end
    local disk=p.mode=="Circle" or p.mode=="Ellipse"
    if disk then r=limit end
    if s>0 and s<limit and (disk or math.abs(s-r*.15)>1e-8) then return end
    local parts={}
    local function add(x,y,z,b,border,file,u,v,l,t)
        if z>x and b>y then
            parts[#parts+1]={x=x,y=y,right=z,bottom=b,border=border,file=file,
                u=u,v=v,l=l,t=t}
        end
    end
    local a,b=4/128,124/128
    if disk then
        local x,y=0,0
        if p.mode=="Circle" then x,y=w/2-r,h/2-r end
        add(x,y,w-x,h-y,s==limit,"Disk",a,b,a,b)
        return parts
    end
    local function grid(ring,d,border)
        local xs,ys={d,r,w-r,w-d},{d,r,h-r,h-d}
        local uv={a,.5,.5,b}
        for i=1,3 do
            for j=1,3 do
                local x,y,z,k=xs[j],ys[i],xs[j+1],ys[i+1]
                if i~=2 and j~=2 then
                    add(x,y,z,k,border,ring and "Ring" or "Disk",uv[j],uv[j+1],uv[i],uv[i+1])
                elseif not ring then add(x,y,z,k,border)
                elseif i==1 then add(x,0,z,s,true)
                elseif i==3 then add(x,h-s,z,h,true)
                elseif j==1 then add(0,y,s,k,true)
                elseif j==3 then add(w-s,y,w,k,true) end
            end
        end
    end
    if s>0 and s<limit then grid(true,0,true) else s=0 end
    grid(false,s,p.stroke*scale>=limit)
    return parts
end
