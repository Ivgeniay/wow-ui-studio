from pathlib import Path
from zipfile import ZipFile

with ZipFile("artifacts/WoWUIStudio-0.11.1b.zip") as archive:
    assert archive.testzip() is None
    assert archive.namelist() == [
        "WoWUIStudio/" + f for f in
        ("WoWUIStudio.toc", "Core.lua", "Model.lua", "Layout.lua", "SpellBook.lua", "GameData.lua", "Bindings.lua", "Assets.lua", "Runtime.lua", "Transform.lua", "Builtins.lua", "Visuals.lua", "ShapePlan.lua", "Shapes.lua", "Input.lua", "Storage.lua", "Delete.lua", "Graph.lua", "Nodes.lua", "State.lua", "Collections.lua", "Templates.lua", "Views.lua", "GameEvents.lua", "GraphRuntime.lua", "Dialogs.lua", "Chat.lua", "GraphDemo.lua", "ViewDemo.lua", "ShapeDemo.lua", "ReportDemo.lua", "StatisticsDemo.lua", "Demo.lua", "Editor.lua", "Workspace.lua", "Insertion.lua", "Hierarchy.lua", "Controls.lua", "Inspector.lua", "Picker.lua", "Canvas.lua", "StateEditor.lua", "GraphRender.lua", "GraphTools.lua", "GraphEditor.lua", "TemplateEditor.lua", "Catalog.lua", "HelpExamples.lua", "Almanac.lua", "Manual.lua", "Help.lua", "Transfer.lua", "Sharing.lua", "Commands.lua", "Assets/Disk.tga", "Assets/Ring.tga", "Assets/TextureProbe.tga")
    ]
    toc = archive.read("WoWUIStudio/WoWUIStudio.toc").decode().splitlines()
    assert "## Version: 0.11.1b" in toc and "## Interface: 30300" in toc
    assert [f"WoWUIStudio/{s}" for s in toc if s and not s.startswith("#")] == archive.namelist()[1:-3]
    from runpy import run_path
    assert archive.read(archive.namelist()[-1]) == run_path("scripts/probe.py")["probe"]()
    for name in archive.namelist():
        data = archive.read(name)
        assert data == (Path("addon") / name).read_bytes()
        assert b"NO-PROBE" not in data.upper() and b"HunterButton" not in data and b"hunterExample" not in data
        assert "WebPolls.lua" not in name
        assert b"WebPolls.lua" not in data and b"117L" not in data
print("Full ZIP OK")
with ZipFile("artifacts/WoWUIStudio-0.11.1b.zip") as archive:
    for name, r in [("Disk", 0), ("Ring", 51)]:
        data = archive.read("WoWUIStudio/Assets/" + name + ".tga")
        assert data == run_path("scripts/alpha.py")["disk"](r)
        assert data[17] == 40 and all(v == 255 for i,v in enumerate(data[18:]) if i%4 != 3)
        a = data[21::4]
        assert a[0] == 0 and a[64*129] == (0 if r else 255) and len(set(a)) > 10
        assert a[64*128+6] == 255
