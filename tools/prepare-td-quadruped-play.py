"""Generate a Studio command script for the isolated TD quadruped playtest."""
import argparse
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("--output", required=True, type=Path)
args = parser.parse_args()

code = """assert(game.PlaceId == 0 and game:GetService("RunService"):IsStudio(), "Local Studio only")
local test = game:GetService("StudioTestService")
assert(test.EditModeActive, "Studio is already testing")
for _, item in game:GetDescendants() do
	if item:IsA("BaseScript") then item.Enabled = false end
end
"""

for side, class_name, parent in (
    ("server", "Script", 'game:GetService("ServerScriptService")'),
    ("client", "LocalScript", 'game:GetService("StarterPlayer").StarterPlayerScripts'),
):
    source = (ROOT / "tests" / f"td-quadruped-encounters-play.{side}.luau").read_text()
    assert "]==]" not in source, "Unexpected closing delimiter in the probe"
    code += f'''do
	local probe = Instance.new("{class_name}")
	probe.Name = "TDQuadrupedEncounterPlay"
	probe.Source = [==[{source}]==]
	probe.Parent = {parent}
end
'''

code += '''
local result = test:ExecutePlayModeAsync("TD quadruped combat")
print("TD_QUADRUPED_PLAY " .. game:GetService("HttpService"):JSONEncode(result))
assert(result and not result.error and #result.cases == 4, result and result.error or "Incomplete playtest")
for _, case in result.cases do assert(case.pass, case.kind .. " failed") end
'''
args.output.write_text(code)
