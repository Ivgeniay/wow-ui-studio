from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED

root = Path(__file__).resolve().parents[1]
addon = root / "addon" / "WoWUIStudio"
files = ["WoWUIStudio.toc", "Core.lua", "Model.lua", "Layout.lua", "SpellBook.lua", "GameData.lua", "Bindings.lua", "Assets.lua", "Runtime.lua", "Transform.lua", "Builtins.lua", "Visuals.lua", "ShapePlan.lua", "Shapes.lua", "Input.lua", "Storage.lua", "Delete.lua", "Graph.lua", "Nodes.lua", "State.lua", "Collections.lua", "Templates.lua", "Views.lua", "GameEvents.lua", "GraphRuntime.lua", "Dialogs.lua", "Chat.lua", "GraphDemo.lua", "ViewDemo.lua", "ShapeDemo.lua", "ReportDemo.lua", "StatisticsDemo.lua", "Demo.lua", "Editor.lua", "Workspace.lua", "Insertion.lua", "Hierarchy.lua", "Controls.lua", "Inspector.lua", "Picker.lua", "Canvas.lua", "StateEditor.lua", "GraphRender.lua", "GraphTools.lua", "GraphEditor.lua", "TemplateEditor.lua", "Catalog.lua", "HelpExamples.lua", "Almanac.lua", "Manual.lua", "Help.lua", "Transfer.lua", "Sharing.lua", "Commands.lua"]
toc = (addon / files[0]).read_text(encoding="utf-8").splitlines()
for line in ["## Interface: 30300", "## Version: 0.11.1b", "## SavedVariables: WoWUIStudioDB"]:
    if line not in toc:
        raise ValueError(f"Missing TOC entry {line}")
if [s for s in toc if s.strip() and not s.startswith("#")] != files[1:]:
    raise ValueError("Unexpected TOC load order")

output = root / "artifacts" / f"WoWUIStudio-0.11.1b.zip"
output.parent.mkdir(exist_ok=True)
with ZipFile(output, "w", ZIP_DEFLATED) as archive:
    for name in files + ["Assets/Disk.tga", "Assets/Ring.tga", "Assets/TextureProbe.tga"]:
        archive.write(addon / name, f"{addon.name}/{name}")
print(output)
