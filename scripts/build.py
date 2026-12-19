from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED

root = Path(__file__).resolve().parents[1]
addon = root / "addon" / "WoWUIStudio"
files = ["WoWUIStudio.toc", "Core.lua", "Model.lua", "Layout.lua", "SpellBook.lua", "GameData.lua", "Bindings.lua", "Assets.lua", "Runtime.lua", "Transform.lua", "Builtins.lua", "Visuals.lua", "Input.lua", "Storage.lua", "Graph.lua", "Nodes.lua", "State.lua", "Collections.lua", "GameEvents.lua", "GraphRuntime.lua", "GraphDemo.lua", "Demo.lua", "Editor.lua", "Workspace.lua", "Insertion.lua", "Hierarchy.lua", "Inspector.lua", "Picker.lua", "Canvas.lua", "StateEditor.lua", "GraphEditor.lua", "Commands.lua", "HunterButton.lua"]
toc = (addon / files[0]).read_text(encoding="utf-8").splitlines()
for line in ["## Interface: 30300", "## Version: 0.7.0", "## SavedVariables: WoWUIStudioDB"]:
    if line not in toc:
        raise ValueError(f"Missing TOC entry {line}")
if [s for s in toc if s.strip() and not s.startswith("#")] != files[1:]:
    raise ValueError("Unexpected TOC load order")

for suffix, extra in [("", ["Assets/TextureProbe.tga"]), ("-no-probe", [])]:
    output = root / "artifacts" / f"WoWUIStudio-0.7.0{suffix}.zip"
    output.parent.mkdir(exist_ok=True)
    with ZipFile(output, "w", ZIP_DEFLATED) as archive:
        for name in files + extra:
            archive.write(addon / name, f"{addon.name}/{name}")
    print(output)
