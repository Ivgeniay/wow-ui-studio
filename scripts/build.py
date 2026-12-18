from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED

root = Path(__file__).resolve().parents[1]
addon = root / "addon" / "WoWUIStudio"
files = ["WoWUIStudio.toc", "Core.lua", "Model.lua", "Layout.lua", "SpellBook.lua", "GameData.lua", "Bindings.lua", "Assets.lua", "Runtime.lua", "Transform.lua", "Builtins.lua", "Visuals.lua", "Input.lua", "Storage.lua", "Demo.lua", "Editor.lua", "Workspace.lua", "Insertion.lua", "Hierarchy.lua", "Inspector.lua", "Picker.lua", "Canvas.lua", "Commands.lua", "HunterButton.lua"]
toc = (addon / files[0]).read_text(encoding="utf-8").splitlines()
for line in ["## Interface: 30300", "## Version: 0.5.0", "## SavedVariables: WoWUIStudioDB"]:
    if line not in toc:
        raise ValueError(f"Missing TOC entry {line}")
if [s for s in toc if s.strip() and not s.startswith("#")] != files[1:]:
    raise ValueError("Unexpected TOC load order")

output = root / "artifacts" / "WoWUIStudio-0.5.0.zip"
output.parent.mkdir(exist_ok=True)
with ZipFile(output, "w", ZIP_DEFLATED) as archive:
    for name in files + ["Assets/TextureProbe.tga"]:
        archive.write(addon / name, f"{addon.name}/{name}")
print(output)
