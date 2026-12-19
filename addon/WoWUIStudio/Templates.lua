local w=WoWUIStudio
local M,S,B,L=w.Model,w.State,w.Builtins,w.Layout
local field=B.field
local T={allowed={Transform=true,Text=true,Texture=true,Shape=true,Mask=true,ProgressBar=true,Layout=true}}
w.Templates=T
local function length(title,n)
    return field(title,n,{min=0,max=10000})
end
local layout={
    direction=field("Направление","Vertical",{enum={"Vertical","Horizontal"}}),
    align=field("Поперёк","Stretch",{enum={"Start","Center","End","Stretch"}}),
    size=field("Размер",30,{min=1,max=10000}),spacing=length("Интервал",0),
    left=length("Слева",0),right=length("Справа",0),top=length("Сверху",0),bottom=length("Снизу",0)
}
B.define("Layout",layout,function() return {} end)
local view=M.copy(layout)
view.templateId=field("Шаблон","")
view.variable=field("Scene List","")
view.key=field("Ключ","Index")
view.overflow=field("Переполнение","Scroll",{enum={"Scroll","Clip"}})
B.define("CollectionView",view,function(ctx,c) return w.Views.Create(ctx,c) end)

function T.sources(data,t)
    local list={Index="Number",Count="Number",Key="Key"}
    local r=S.Record(data,t.itemType)
    for _,prefix in ipairs({"Item","FirstItem"}) do
        if r then
            for id,f in pairs(r.fields) do list[prefix.."."..id]=f.type end
        else list[prefix]=t.itemType end
    end
    return list
end
function T.accept(target,kind)
    if target=="text" then return kind=="Number" or kind=="String" or kind=="Key" end
    if target=="color" or target=="fillColor" then return kind=="Number" or kind=="Boolean" end
    return kind=="Number"
end
local function fields(item,names)
    for k in pairs(item) do assert(names[k],"Unexpected template field "..tostring(k)) end
end
function T.plan(data,t)
    fields(t,{id=true,name=true,itemType=true,version=true,generation=true,objects=true,nextId=true})
    assert(type(t.nextId)=="number" and t.nextId%1==0 and t.nextId<=1e12,"Template nextId")
    assert(t.version==1 and t.generation>=1 and t.name:find("%S"),"Template version/name")
    local kind=t.itemType
    assert(S.Record(data,kind) or kind=="String" or kind=="Number" or kind=="Boolean","Template type "..tostring(kind))
    S.Default(data,kind)
    local sources=T.sources(data,t)
    local root,errors,ids=nil,{},{}
    local function localId(id)
        local n=tonumber(id:match("^row%-(%d+)$"))
        assert(n and n<t.nextId and not ids[id],"Invalid local ID "..id)
        ids[id]=true
    end
    assert(#t.objects>0 and #t.objects<=64,"Template requires 1..64 objects")
    for _,o in ipairs(t.objects) do
        fields(o,{id=true,name=true,parentId=true,groupAlpha=true,enabled=true,components=true})
        localId(o.id)
        if not o.parentId then assert(not root,"Нужен один корень") root=o end
        for _,c in ipairs(o.components) do
            localId(c.id)
            fields(c,{id=true,type=true,enabled=true,properties=true,bindings=true,row=true})
            if not T.allowed[c.type] or c.bindings then
                errors[#errors+1]=o.name.." / "..c.type..(c.bindings and " Binding" or "")
            end
            for key,b in pairs(c.row or {}) do
                fields(b,{source=true,precision=true,prefix=true,suffix=true,threshold=true,color=true})
                local f=w.Components.GetType(c.type).fields[key]
                assert(f and f.bind and T.accept(key,sources[b.source]),c.id.." / "..key.." incompatible "..tostring(b.source))
                local n=b.precision or 0
                assert(n%1==0 and n>=0 and n<=6 and w.Graph.types.Number.check(b.threshold or 0)
                    and w.Graph.types.String.check(b.prefix or "") and w.Graph.types.String.check(b.suffix or "")
                    and (not b.color or w.Graph.types.Color.check(b.color)),"Row format "..c.id)
            end
        end
    end
    assert(#errors==0,"Шаблон • "..table.concat(errors,", "))
    assert(root,"Нет корня")
    local idx=M.index(T.document(t,data),7)
    local order=idx.order["template-preview"]
    return {order=order,managed=L.managed(order),root=root}
end
function T.document(t,data)
    return {id="preview-project",name="",schemaVersion=7,nextId=data.nextId,graphs={},records=data.records,templates={},
        scenes={{id="template-preview",variables={},name="Шаблон / "..t.name,objects=t.objects,enabled=true}}}
end
function T.validate(idx)
    local data=idx.project
    for _,t in pairs(data.templates) do T.plan(data,t) end
    for _,order in pairs(idx.order) do
        local protected={}
        for _,o in ipairs(order) do
            local view,group
            protected[o.id]=protected[o.parentId]
            for _,c in ipairs(o.components) do
                if c.type=="SecureAction" then protected[o.id]=true end
                if c.type=="Layout" then group=c end
                if c.type=="CollectionView" then view=c end
            end
            if view then
                assert(not protected[o.id] and not group,"CollectionView "..o.id.." • уберите SecureAction предка или Layout")
                local p=view.properties
                if p.templateId~="" then
                    local t=assert(data.templates[p.templateId],"Шаблон используется "..view.id)
                    if p.variable~="" then
                        local v=idx.owner[o.id].variables[p.variable]
                        assert(v and v.type=="List<"..t.itemType..">","Scene List<T> "..view.id)
                    end
                    if p.key~="Index" then
                        local r=S.Record(data,t.itemType)
                        local f=r and r.fields[p.key]
                        assert(f and (f.type=="String" or f.type=="Number"),"Ключ "..view.id)
                    end
                else assert(p.variable=="" and p.key=="Index","Сначала назначьте шаблон") end
            end
        end
    end
end
function T.branch(idx,id,name,kind)
    local scene=assert(idx.owner[id],"Выберите объект")
    local t={version=1,generation=1,name=name,itemType=kind,objects={},nextId=1}
    local map={}
    local function alloc()
        t.nextId=t.nextId+1
        return "row-"..(t.nextId-1)
    end
    for _,o in ipairs(idx.order[scene.id]) do
        if o.id==id or map[o.parentId] then
            local obj=M.copy(o)
            obj.id,obj.parentId=alloc(),map[o.parentId]
            map[o.id]=obj.id
            for _,c in ipairs(obj.components) do c.id=alloc() end
            table.insert(t.objects,obj)
        end
    end
    return t
end

w.Graph.Register("Set.CollectionView.Items",{
    category="Components",fields={kind={type="String"},target={type="ComponentRef",component="CollectionView"}},
    writes={"Items"},resolve=function(d,data,g,c)
        assert(S.Parts(c.kind)=="List","List<T>")
        S.Default(data,c.kind)
        d.inputs={enter="Exec",value=c.kind}
        d.outputs={next="Exec"}
    end,run=function(ctx,get,p)
        local list=get("value")
        ctx.work(#list*4)
        w.Views.Submit(p.target,list)
        return "next"
    end
})

-- Validate the two extreme placements before touching any native slot.
function T.measure(plan,base,p)
    local count=L.capacity(base,p)
    local limit=w.Views.limit
    assert(count>=1 and count<=limit,"Viewport "..count.." • допустимо 1.."..limit)
    assert(count*#plan.order<=256,"Слишком много объектов • максимум 256 на View")
    plan.shapeCap=w.Shapes.capacity(plan.order,count)
    for _,i in ipairs({1,count}) do
        local rects={}
        for _,o in ipairs(plan.order) do
            local parent=rects[o.parentId] or base
            local slot=o.parentId and plan.managed[o.id]
            if not o.parentId then slot={layout=p,index=i} end
            rects[o.id]=L.solve(parent,L.localProps(parent,o.components[1].properties,slot))
        end
    end
    return count
end
function T.preflight(idx,t)
    local plan=T.plan(idx.project,t)
    for _,order in pairs(idx.order) do
        local rects,managed={},L.managed(order)
        for _,o in ipairs(order) do
            local base=rects[o.parentId] or w.Viewport()
            local r=L.solve(base,L.localProps(base,o.components[1].properties,managed[o.id]))
            rects[o.id]=r
            for _,c in ipairs(o.components) do
                if c.type=="CollectionView" and c.properties.templateId==t.id then
                    T.measure(plan,r,c.properties)
                end
            end
        end
    end
end
