"""Prepare the forge regression suite for run-in-roblox on a local game build."""
from pathlib import Path
import re

root = Path(__file__).resolve().parents[1]
inventory = "game.ServerScriptService.Server.Inventory"
shared = "game.ReplicatedStorage.Shared"


def mounted_module(match):
    path = Path(match[1])
    mount = shared if path.parent == Path("src/shared") else inventory
    return f"require({mount}.{path.stem})"


parts = ["assert(game.PlaceId == 0 and #game.Players:GetPlayers() == 0, 'local QA only')"]
for name in ("enhancement-probability", "material-exchange", "enhancement-current-equipment"):
    source = (root / "tests" / f"{name}.spec.lua").read_text()
    parts.append("do\n" + re.sub(r"dofile\('([^']+)'\)", mounted_module, source) + "\nend")

service = (root / "src/server/Inventory/InventoryService.luau").read_text()
start = service.index("function Service.shop(")
end = service.index("\nfunction Service.", start + 1)
shop = service[start:end]
template = (root / "tests/enhancement-menu-native.luau").read_text()
assert template.count("-- INSERT SHOP BODY") == 1
parts.append(template.replace("-- INSERT SHOP BODY", shop))

output = root / "builds/enhancement-native.luau"
output.parent.mkdir(exist_ok=True)
output.write_text("\n".join(parts) + "\n")
print(output)
