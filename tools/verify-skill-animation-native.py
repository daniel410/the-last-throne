"""기존 로컬 고정 빌드의 네 직업 스킬 모션 검사 준비. 게임 소스를 주입하지 않는다."""
import json
from pathlib import Path
from tempfile import TemporaryDirectory
import subprocess

ROOT = Path(__file__).resolve().parents[1]
modules = (
    "AdvancedSkillMotion", "K0MeleeMotion", "MeleeWeightShift", "K0MageMotion",
    "K0BowMotion", "RangedActionPoses", "HeroVFX",
)
suites = (
    "element-vfx", "hero-weapon-releases", "hero-directional-releases",
    "hero-contact-weight", "hero-ultimate-finish", "frost-readability",
    "hero-crossed-releases", "hero-cast-shapes", "hero-weighted-releases",
    "skill-animation", "melee-action-beats", "dwarf-recovery",
    "hero-skill-sockets", "shield-bash-leading", "k0-melee-curves",
    "k0-elf-bow", "k0-mage-staff", "elf-late-shot-motion",
    "elf-confirmed-release", "ranged-action-poses", "hero-pulse-rhythm",
    "hero-skill-windup", "hero-guard-chain", "hero-final-beat",
    "hero-ground-beats", "hero-skills",
)

def prepare():
    yield "assert(game.PlaceId==0 and #game.Players:GetPlayers()==0)"
    yield "local client=game.StarterPlayer.StarterPlayerScripts.Client"
    for name in modules:
        source = (ROOT / f"src/client/{name}.luau").read_text()
        yield f'assert(client.{name}.Source=={json.dumps(source, ensure_ascii=False)},"{name} mismatch")'
    yield """for _,folder in {client,game.ReplicatedStorage.Shared,game.ServerScriptService.Server} do
 for _,node in folder:GetDescendants() do
  if node:IsA("LuaSourceContainer") then assert(loadstring(node.Source,node.Name)) end
 end
end
print("SKILL_COMPILE_PASS")"""
    for name in suites:
        golden = {"k0-mage-staff": ("Mage", "mage-staff"), "k0-elf-bow": ("Bow", "elf-bow")}.get(name)
        if golden:
            kind, asset = golden
            yield f"local {kind}Golden=(function()"
            yield (ROOT / f"tests/{asset}-golden.luau").read_text()
            yield "end)()"
        source = (ROOT / f"tests/{name}-native.luau").read_text()
        assert source.strip(), name
        yield "do local ok,err=xpcall(function()"
        yield source
        yield "end,debug.traceback)"
        yield f'if not ok then print("QA_FAIL {name}",err) else print("QA_END {name}") end end'

if __name__ == "__main__":
    version = (ROOT / "VERSION").read_text().strip()
    place = ROOT / f"builds/{version}/TheLastThrone-{version}.rbxlx"
    with TemporaryDirectory() as folder:
        script = Path(folder) / "review.luau"
        script.write_text(chr(10).join(prepare()))
        result = subprocess.run(["run-in-roblox", "--place", str(place), "--script", str(script)],
                                stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    print(result.stdout, end="")
    result.check_returncode()
    lines = result.stdout.splitlines()
    if "SKILL_COMPILE_PASS" not in lines or any(f"QA_END {name}" not in lines for name in suites):
        raise SystemExit("Incomplete Studio checks")
    if '"pass":false' in result.stdout:
        raise SystemExit("Failed Studio checks")
