local w=WoWUIStudio
local G,E,S=w.Graph,w.Editor,w.State
local button,keys=E.button,S.Keys
local colors={Invalid={1,.12,.08},Exec={1,.79,.34},Number={.35,.8,1},String={1,.48,.76},Boolean={.56,.95,.45},
    Color={.8,.58,1},SpellID={1,.54,.24},AssetID={.35,.95,.84},ObjectRef={.7,.76,.95}}

local function titleFor(v,n,d)
    local title=n.type
    if d and d.category=="Constants" then
        title=title.." • "..w.Bindings.Describe(n.config.value)
        if n.type=="SpellID" and GetSpellInfo then title=title.." "..(GetSpellInfo(n.config.value) or "") end
    end
    if d and d.variable then title=title.." • "..d.variable.name
    elseif d and d.fields.field and d.resolve and d.version==n.version then
        local _,t=S.Parts(n.config.kind)
        title=title.." • "..S.Record(v.data or E.data,t).fields[n.config.field].name
    end
    return title
end

-- Read-only cards share the editor's two columns. Expand the header and
-- individual port rows before computing pin centres, wires and the camera.
function E.measureExample(v)
    local H=w.Help
    local boxes,ordered={},{}
    v.boxes=boxes
    for _,n in ipairs(v.g.nodes) do
        local d=v.defs[n.id]
        local title=H.wrap(titleFor(v,n,d),n.type=="Color" and 166 or 188)
        local box={w=d.outputs.SourceGuid and 300 or 200,x=n.position.x,y=n.position.y,title=title,h=title.total+6,rows={}}
        boxes[n.id]=box
        ordered[#ordered+1]=box
        for _,fields in ipairs({d.inputs,d.outputs}) do
            for i,k in ipairs(keys(fields)) do
                local row=box.rows[i] or {h=24}
                box.single=not next(d.inputs) or not next(d.outputs)
                local lines=H.wrap(k,box.single and box.w-8 or 91)
                row[k]=lines
                row.h=math.max(row.h,lines.total+5)
                box.rows[i]=row
            end
        end
        for _,row in ipairs(box.rows) do row.y=box.h+2 box.h=box.h+row.h end
        box.h=box.h+5
    end
    table.sort(ordered,function(a,b) return a.y<b.y end)
    local l,t,r,b
    local function include(x,y)
        l,t=math.min(l or x,x),math.min(t or y,y)
        r,b=math.max(r or x,x),math.max(b or y,y)
    end
    for i,a in ipairs(ordered) do
        for j=1,i-1 do
            local prev=ordered[j]
            if math.abs(prev.x-a.x)<200 then a.y=math.max(a.y,prev.y+prev.h+10) end
        end
        include(a.x,a.y) include(a.x+a.w,a.y+a.h)
    end
    for _,group in ipairs(v.g.groups or {}) do
        for _,id in ipairs(group.members) do
            local a=boxes[id]
            include(a.x-10,a.y-40) include(a.x+210,a.y+a.h+10)
        end
    end
    -- Reverse links take an outside elbow. Reserve its fixed pixel
    -- clearance at the smallest supported zoom.
    for _,edge in ipairs(v.g.edges) do
        local a,c=boxes[edge.from],boxes[edge.to]
        if c.x-a.x<=a.w+30 then
            local function pinY(box,fields,key)
                for i,k in ipairs(keys(fields)) do
                    if k==key then
                        local row=box.rows[i]
                        return box.y+row.y+row.h/2-1
                    end
                end
            end
            local y=pinY(a,v.defs[edge.from].outputs,edge.out)
            local s=pinY(c,v.defs[edge.to].inputs,edge.input)
            include(a.x+a.w+17,y) include(c.x-17,s)
            if math.abs(y-s)<70 then include(a.x,math.max(y,s)+94) end
        end
    end
    v.left,v.top,v.wide,v.tall=l,t,r-l,b-t
end

-- Put the visible bands and labels directly on the same Frame as the
-- known-visible card background. Transparent buttons only handle input.
local function caption(f,button,lines,x,y,color,fill)
    local band=button.strip or f:CreateTexture(nil,"ARTWORK")
    button.strip=band
    band:ClearAllPoints()
    band:SetPoint("TOPLEFT",f,"TOPLEFT",x,-y)
    band:SetWidth(button:GetWidth()) band:SetHeight(button:GetHeight())
    band:SetTexture(unpack(fill)) band:Show()
    button.text:Hide() button.bg:Hide()
    button:SetFrameStrata("FULLSCREEN_DIALOG")
    button:SetFrameLevel(f:GetFrameLevel()+1)
    button.firstLine=(f.usedLines or 0)+1
    w.Help.drawLines(f,lines,x+4,y+2,color)
    button.label=f.lines[button.firstLine]
end

function E.graphRenderer(canvas,clip,nodes,segments,down,up)
    local frames={}
    local alpha=1
    -- The ScrollFrame clips node widgets. Orthogonal wires use reusable solid textures.
    local used=0
    local function segment(v,x,y,x2,y2,t)
        local left,top=math.max(0,math.min(x,x2)),math.max(0,math.min(y,y2))
        local right,bottom=math.min(v.width,math.max(x,x2)),math.min(v.height,math.max(y,y2))
        if right<left or bottom<top then return end
        used=used+1
        local f=segments[used] or canvas:CreateTexture(nil,"ARTWORK")
        segments[used]=f
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT",canvas,"TOPLEFT",left,-top)
        local size=t=="Exec" and 3 or 2
        f:SetWidth(math.max(size,right-left))
        f:SetHeight(math.max(size,bottom-top))
        local rgb=colors[t] or {.8,.8,.8}
        if v.readOnly and f.SetAlpha then f:SetAlpha(1) end
        f:SetTexture(rgb[1],rgb[2],rgb[3],alpha)
        f:Show()
    end
    local function wire(v,a,b)
        local x,y,r,s,t=a.x,a.y,b.x,b.y,a.kind
        local z=v.readOnly and v.view.zoom or 1
        if r>x+24*z then
            local mid=(x+r)/2
            segment(v,x,y,mid,y,t)
            segment(v,mid,y,mid,s,t)
            segment(v,mid,s,r,s,t)
        else
            local mid=(y+s)/2
            if math.abs(y-s)<60*z then mid=math.max(y,s)+80*z end
            segment(v,x,y,x+12*z,y,t)
            segment(v,x+12*z,y,x+12*z,mid,t)
            segment(v,x+12*z,mid,r-12*z,mid,t)
            segment(v,r-12*z,mid,r-12*z,s,t)
            segment(v,r-12*z,s,r,s,t)
        end
    end
    local function widget(f,n,port,v)
        f:SetScript("OnEnter",E.hover)
        f:SetScript("OnLeave",E.leave)
        if v.readOnly then
            f:EnableMouseWheel(true)
            f:SetScript("OnMouseWheel",v.wheel)
            f:SetScript("OnMouseDown",v.down)
            f:SetScript("OnMouseUp",v.up)
            f:SetScript("OnClick",function()
                if not v.moved then
                    if port then v.highlight(port) else v.follow(n.type) end
                end
            end)
            if port then
                f:SetScript("OnEnter",function() v.highlight(port) end)
                f:SetScript("OnLeave",function() v.highlight() end)
            end
            return
        end
        f.glow:Show()
        f.node,f.port=n,port
        f:SetScript("OnClick",nil)
        f:SetScript("OnMouseDown",down)
        f:SetScript("OnMouseUp",up)
    end
    local function card(v,n,x,y,z,index,inputs,outputs)
        local f=nodes[index]
        if not f then
            f=CreateFrame("Frame",nil,canvas)
            f.pools={}
            if not v.readOnly then f:SetFrameLevel(canvas:GetFrameLevel()+4) end
            f:SetWidth(200)
            nodes[index]=f
        end
        -- Keep the pressed widget alive until mouse-up, even when crossing the viewport.
        f:ClearAllPoints()
        f:SetScale(z)
        f:SetPoint("TOPLEFT",canvas,"TOPLEFT",x/z,-y/z)
        if v.drag and f.record==n and f:IsShown() then return end
        E.resetPanel(f)
        local box=v.boxes and v.boxes[n.id]
        if box then
            f:SetWidth(box.w)
            f:SetFrameStrata("FULLSCREEN_DIALOG")
            f:SetFrameLevel(canvas:GetFrameLevel()+(v.g.groups and 2 or 1))
            w.Help.clearLines(f)
            for _,b in ipairs(f.pools.Button or {}) do if b.strip then b.strip:Hide() end end
        end
        f.record=n
        f:SetHeight(box and box.h or 31+math.max(#inputs,#outputs)*24)
        E.tint(f,.07,.11,.17)
        f:Show()
        f.y=0
        local d=v.readOnly and v.defs[n.id] or E.signature(v.g,n)
        local title=titleFor(v,n,d)
        local group=v.members[n.id]
        if f.SetAlpha then f:SetAlpha(group and not group.enabled and .48 or 1) end
        local h=button(f,0,box and box.w or 200,title,nil,v.selected and v.selected[n.id] or n.id==v.selection)
        if box then
            h:SetHeight(box.title.total+6)
            caption(f,h,box.title,0,0,{1,.94,.78},n.id==v.main and {.16,.39,.61} or E.style.command)
        end
        if not v.readOnly then E.tint(h,unpack(v.selected[n.id] and E.style.selected or E.style.header)) end
        if h.swatch then h.swatch:Hide() end
        if n.type=="Color" then
            h.swatch=h.swatch or h:CreateTexture(nil,"OVERLAY")
            h.swatch:SetWidth(19) h.swatch:SetHeight(19)
            h.swatch:SetPoint("RIGHT",h,"RIGHT",-3,0)
            h.swatch:SetTexture(unpack(n.config.value)) h.swatch:Show()
        end
        h.tip=n.id.." • "..title.." • "..(G.defs[n.type] and G.defs[n.type].hint or "unsupported")
        if v.error and v.error:find(n.id.." ",1,true) then E.tint(h,.58,.13,.12) end
        widget(h,n,nil,v)
        for _,port in ipairs(v.ports[n.id]) do
            local row=box and box.rows[port.row]
            f.y=row and row.y or port.row*24+3
            local out=port.output
            local left=out and not (box and box.single) and 101 or 0
            local b=button(f,left,box and box.single and box.w or 99,(port.kind=="Exec" and "> " or "• ")..port.key)
            b:SetHeight(22)
            b.tip=port.key.." • "..S.Label(v.data or E.data,port.kind)
            local rgb=colors[port.kind] or {.8,.8,.8}
            E.tint(b,rgb[1]*.32,rgb[2]*.32,rgb[3]*.32)
            b.normal={rgb[1]*.32,rgb[2]*.32,rgb[3]*.32}
            b.text:SetTextColor(unpack(rgb))
            if row then
                b:SetHeight(row.h-2)
                caption(f,b,row[port.key],left,row.y,rgb,b.normal)
            end
            port.button=b
            widget(b,n,port,v)
        end
    end
    return function(v)
        local view=v.view
        local z=view.zoom
        v.members=G.Membership(v.g)
        for i,group in ipairs(v.g.groups or {}) do
            local ids={}
            for _,id in ipairs(group.members) do ids[id]=true end
            local l,t,r,b=E.bounds(v,ids)
            local f=frames[i]
            if not f then
                f=CreateFrame("Frame",nil,canvas)
                f.pools={}
                f:SetFrameLevel(canvas:GetFrameLevel()+1)
                frames[i]=f
            end
            E.resetPanel(f)
            f:ClearAllPoints()
            local scale=v.readOnly and z or 1
            f:SetScale(scale)
            f:SetPoint("TOPLEFT",canvas,"TOPLEFT",(l*z+view.x)/scale-8,(-t*z-view.y)/scale+35)
            f:SetWidth((r-l)*z/scale+16)
            f:SetHeight((b-t)*z/scale+43)
            E.tint(f,.2,.3,.39,.45)
            f.y=2
            local toggle
            if not v.readOnly then toggle=function() v.toggle(group.id) end end
            button(f,3,math.max(1,f:GetWidth()-6),(group.enabled and "[x] " or "Отключена • ")..group.name,toggle)
            f:Show()
        end
        for i=#(v.g.groups or {})+1,#frames do frames[i]:Hide() end
        clip:SetWidth(v.width)
        clip:SetHeight(v.height)
        canvas:SetWidth(v.width)
        canvas:SetHeight(v.height)
        clip:UpdateScrollChildRect()
        used=0
        local shown=0
        v.inputs,v.ports,v.allPins={},{},{}
        local pins={}
        v.pins=pins
        for _,n in ipairs(v.g.nodes) do
            local d=v.readOnly and v.defs[n.id] or E.signature(v.g,n) or {inputs={},outputs={}}
            local x,y=n.position.x*z+view.x,n.position.y*z+view.y
            local box=v.boxes and v.boxes[n.id]
            if box then x,y=box.x*z+view.x,box.y*z+view.y end
            local inputs,outputs=keys(d.inputs),keys(d.outputs)
            local list={}
            v.ports[n.id]=list
            for _,arr in ipairs({inputs,outputs}) do
                local out=arr==outputs
                for j,key in ipairs(arr) do
                    local port={id=n.id,key=key,row=j,output=out,x=x+(out and (box and box.w or 200)*z or 0),y=y+(j*24+14)*z,
                        kind=(out and d.outputs or d.inputs)[key]}
                    if box then
                        local row=box.rows[j]
                        port.y=y+(row.y+row.h/2-1)*z
                    end
                    list[#list+1]=port
                    v.allPins[#v.allPins+1]=port
                    pins[n.id..(out and ">" or "<")..key]=port
                    if not out then table.insert(v.inputs,port) end
                end
            end
            if v.drag and v.drag.node==n or
                x<v.width and y<v.height and x+(box and box.w or 200)*z>0 and y+(box and box.h or 31+math.max(#inputs,#outputs)*24)*z>0 then
                shown=shown+1
                card(v,n,x,y,z,shown,inputs,outputs)
            end
        end
        for i=shown+1,#nodes do nodes[i]:Hide() end
        for _,e in ipairs(v.g.edges) do
            local a,b=pins[e.from..">"..e.out],pins[e.to.."<"..e.input]
            if a and b then
                alpha=(v.members[a.id] and not v.members[a.id].enabled or v.members[b.id] and not v.members[b.id].enabled) and .28 or 1
                if v.readOnly then e.first=used+1 end
                wire(v,a,b)
                if v.readOnly then e.last=used end
                alpha=1
            end
        end
        if v.drag and v.drag.dest then
            local d=v.drag
            local a=d.link
            if d.hit and d.hit.kind~=a.kind then a={x=a.x,y=a.y,kind="Invalid"} end
            wire(v,a,d.dest)
        end
        for i=used+1,#segments do segments[i]:Hide() end
        v.lines=used
        v.wires=segments
    end
end
