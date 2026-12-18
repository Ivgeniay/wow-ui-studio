from pathlib import Path
from zipfile import ZipFile

with ZipFile("artifacts/WoWUIStudio-0.4.0.zip") as archive:
    assert archive.testzip() is None
    assert archive.namelist() == [
        "WoWUIStudio/" + f for f in
        ("WoWUIStudio.toc", "Core.lua", "Model.lua", "Runtime.lua", "Transform.lua", "Builtins.lua", "Visuals.lua", "Input.lua", "Storage.lua", "Demo.lua", "Editor.lua", "Hierarchy.lua", "Inspector.lua", "Canvas.lua", "Commands.lua", "HunterButton.lua")
    ]
    for name in archive.namelist():
        data = archive.read(name)
        assert data == (Path("addon") / name).read_bytes()
        assert "WebPolls.lua" not in name
        assert b"WebPolls.lua" not in data and b"117L" not in data
print("ZIP OK")
