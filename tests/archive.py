from pathlib import Path
from zipfile import ZipFile

with ZipFile("artifacts/WoWUIStudio-0.4.3.zip") as archive:
    assert archive.testzip() is None
    assert archive.namelist() == [
        "WoWUIStudio/" + f for f in
        ("WoWUIStudio.toc", "Core.lua", "Model.lua", "Layout.lua", "Runtime.lua", "Transform.lua", "Builtins.lua", "Visuals.lua", "Input.lua", "Storage.lua", "Demo.lua", "Editor.lua", "Workspace.lua", "Insertion.lua", "Hierarchy.lua", "Inspector.lua", "Canvas.lua", "Commands.lua", "HunterButton.lua")
    ]
    toc = archive.read("WoWUIStudio/WoWUIStudio.toc").decode().splitlines()
    assert "## Version: 0.4.3" in toc and "## Interface: 30300" in toc
    assert [f"WoWUIStudio/{s}" for s in toc if s and not s.startswith("#")] == archive.namelist()[1:]
    for name in archive.namelist():
        data = archive.read(name)
        assert data == (Path("addon") / name).read_bytes()
        assert "WebPolls.lua" not in name
        assert b"WebPolls.lua" not in data and b"117L" not in data
print("ZIP OK")
