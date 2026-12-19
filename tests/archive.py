from pathlib import Path
from zipfile import ZipFile

with ZipFile("artifacts/WoWUIStudio-0.9.1.zip") as archive:
    assert archive.testzip() is None
    assert archive.namelist() == [
        "WoWUIStudio/" + f for f in
        ("WoWUIStudio.toc", "Core.lua", "Model.lua", "Layout.lua", "SpellBook.lua", "GameData.lua", "Bindings.lua", "Assets.lua", "Runtime.lua", "Transform.lua", "Builtins.lua", "Visuals.lua", "ShapePlan.lua", "Shapes.lua", "Input.lua", "Storage.lua", "Delete.lua", "Graph.lua", "Nodes.lua", "State.lua", "Collections.lua", "Templates.lua", "Views.lua", "GameEvents.lua", "GraphRuntime.lua", "Dialogs.lua", "Chat.lua", "GraphDemo.lua", "ViewDemo.lua", "ShapeDemo.lua", "ReportDemo.lua", "Demo.lua", "Editor.lua", "Workspace.lua", "Insertion.lua", "Hierarchy.lua", "Inspector.lua", "Picker.lua", "Canvas.lua", "StateEditor.lua", "GraphEditor.lua", "TemplateEditor.lua", "Commands.lua", "HunterButton.lua", "Assets/TextureProbe.tga")
    ]
    toc = archive.read("WoWUIStudio/WoWUIStudio.toc").decode().splitlines()
    assert "## Version: 0.9.1" in toc and "## Interface: 30300" in toc
    assert [f"WoWUIStudio/{s}" for s in toc if s and not s.startswith("#")] == archive.namelist()[1:-1]
    from runpy import run_path
    assert archive.read(archive.namelist()[-1]) == run_path("scripts/probe.py")["probe"]()
    for name in archive.namelist():
        data = archive.read(name)
        assert data == (Path("addon") / name).read_bytes()
        assert "WebPolls.lua" not in name
        assert b"WebPolls.lua" not in data and b"117L" not in data
print("Full ZIP OK")
