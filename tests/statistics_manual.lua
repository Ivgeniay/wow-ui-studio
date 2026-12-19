-- Print reproducible wiring tables from the saved model, without relying on generated IDs.
local data,scene=...
local S=WoWUIStudio.State
local names,paths={},{}
local function declarations(t)
    for id,v in pairs(t) do names[id]=v.name end
end
declarations(scene.variables)
declarations(data.records[scene.statsLab.record].fields)
for _,o in ipairs(scene.objects) do
    paths[o.id]=(paths[o.parentId] and paths[o.parentId].."/" or "")..o.name
    for _,c in ipairs(o.components) do names[c.id]=paths[o.id].."."..c.type end
end
local function describe(k,v)
    if k=="kind" then return "`"..S.Label(data,v).."`" end
    if type(v)=="table" then return table.concat(v,", ") end
    if k=="var" or k=="target" or k=="field" then return assert(names[v]) end
    if type(v)=="string" then return "«"..v.."»" end
    return tostring(v)
end
for _,id in ipairs(S.Keys(scene.statsLab.graphs)) do
    local g=data.graphs[id]
    declarations(g.variables)
    print("\n### "..g.name.."\n")
    print("| № | Узел | Параметры | Выход → вход |")
    print("|---|---|---|---|")
    local numbers={}
    for i,n in ipairs(g.nodes) do numbers[n.id]=i end
    for i,n in ipairs(g.nodes) do
        local params,wires={},{}
        for _,k in ipairs(S.Keys(n.config)) do
            params[#params+1]=k.." = "..describe(k,n.config[k])
        end
        for _,e in ipairs(g.edges) do
            if e.from==n.id then wires[#wires+1]=i.."."..e.out.." → "..numbers[e.to].."."..e.input end
        end
        print("| "..i.." | "..n.type.." | "..table.concat(params,"<br>").." | "..table.concat(wires,"<br>").." |")
    end
end
