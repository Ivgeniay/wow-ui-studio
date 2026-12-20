local mock=assert(loadfile("tests/components.lua"))("editor")
assert(mock.boot())
local w=WoWUIStudio
local H,E,S,G=w.Help,w.Editor,w.State,w.Graph
local fixture=H.document()
E.data=fixture.data
E.scene={id="fixture",variables={}}
E.data.scenes={E.scene}
E.idx={scenes={fixture=E.scene}}
local g=fixture.g
for i,t in ipairs(E.catalogTypes(true)) do fixture.var("Тип"..i,t) end
local examples,variants,keys=0,0,0
local function check(v)
    local plan,err=G.Compile(v.g,v.data)
    assert(plan,err)
    examples=examples+1
    return plan
end
local function blocks(entry,d)
    local ports={}
    local list=H.blocks(entry)
    if d then
        assert(list[1]==d.manual.description)
        local text={}
        for _,b in ipairs(list) do if type(b)=="string" then text[#text+1]=b end end
        local article=table.concat(text)
        for k in pairs(d.fields) do assert(article:find(k.." — ",1,true),entry.id.."."..k) end
        assert(article:find("Соедините порты",1,true) and article:find("/wuis graphs",1,true))
    end
    for _,b in ipairs(list) do
        if type(b)=="table" then
            if b.link then assert(H.pages[b.link],b.link) end
            if b.port then
                local dir,key=b.port:match("([<>])(.+)$")
                local t=(dir=="<" and d.inputs or d.outputs)[key]
                assert(t and b.label:find(S.Label(b.target.data,t),1,true),b.label)
                assert(b.label:find(" — ",1,true))
                ports[dir..key]=true
            end
            if b.diagram then
                local ids={}
                for _,n in ipairs(b.diagram.g.nodes) do ids[n.id]=assert(b.diagram.defs[n.id]) end
                for _,e in ipairs(b.diagram.g.edges) do
                    assert(ids[e.from].outputs[e.out] and ids[e.from].outputs[e.out]==ids[e.to].inputs[e.input])
                end
            end
        else assert(#b>0) end
    end
    if d then
        for k in pairs(d.inputs) do assert(ports["<"..k]) end
        for k in pairs(d.outputs) do assert(ports[">"..k]) end
    end
end
for _,key in ipairs(S.Keys(G.defs)) do
    keys=keys+1
    local d=G.defs[key]
    assert(H.pages[key] and #d.manual.description>15,key)
    local v=d.manual.example()
    assert(v.g.nodes[1].type==key)
    check(v)
    blocks({id=key},v.defs[v.main])
    local count=0
    E.options(g,d,function(c,label,signature)
        local doc=H.Example(key,c,E.data,g)
        local plan=check(doc)
        local actual=plan.byId[doc.main].d
        assert(E.portSummary(actual)==E.portSummary(signature),key)
        blocks({id=key,sample=doc},actual)
        count=count+1
        variants=variants+1
    end)
    assert(count>0,key)
end
for _,p in ipairs(H.order) do if not p.category then blocks({id=p.id}) end end
for q,id in pairs({Click="Click",mouse="Click",object="Click",["записать результат проверки"]="Log.Boolean",["снятие эффекта"]="On.AuraRemoved",["изменение счётчика"]="Variable.Changed",["мышь"]="Click",["Map.Upsert"]="Map.Upsert",
    ["УРОН"]="damage",["прозрачность"]="alpha"}) do assert(H.matches(H.pages[id],q),q) end
check(H.Click())
check(H.Alternatives())
local plan=check(H.Damage())
local write=plan.list[1]
assert(write.d.variable.name=="Rows1" and plan.events[1].exec.exec==write and plan.events[2].exec.exec==write)
local function evaluate(p)
    local values={}
    for key,link in pairs(p.data) do values[key]=evaluate(link.node)[link.port] end
    return p.d.evaluate(function(key) return values[key] end,p.c,{work=function() end},p)
end
plan.list[4].cell={value={A={Damage=100},B={Damage=150},C={Damage=0}}}
local out=evaluate(write.data.value.node).value
assert(#out==2 and out[1].Damage==150 and out[2].Damage==100)
print("Manual keys, catalog variants, compiled examples, missing",keys,variants,examples,0)
