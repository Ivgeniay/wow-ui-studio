from pathlib import Path
from zipfile import ZipFile

with ZipFile("artifacts/WoWUIStudio-0.1.0.zip") as archive:
    assert archive.testzip() is None
    assert archive.namelist() == [
        "WoWUIStudio/" + f for f in
        ("WoWUIStudio.toc", "Core.lua", "Storage.lua", "HunterButton.lua")
    ]
    for name in archive.namelist():
        assert archive.read(name) == (Path("addon") / name).read_bytes()
print("ZIP OK")
