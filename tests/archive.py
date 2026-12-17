from pathlib import Path
from zipfile import ZipFile

with ZipFile("artifacts/WoWUIStudio-0.2.0.zip") as archive:
    assert archive.testzip() is None
    assert archive.namelist() == [
        "WoWUIStudio/" + f for f in
        ("WoWUIStudio.toc", "Core.lua", "Model.lua", "Transform.lua", "Runtime.lua", "Storage.lua", "Commands.lua", "HunterButton.lua")
    ]
    for name in archive.namelist():
        data = archive.read(name)
        assert data == (Path("addon") / name).read_bytes()
        assert "WebPolls.lua" not in name
        assert b"WebPolls.lua" not in data and b"117L" not in data
print("ZIP OK")
