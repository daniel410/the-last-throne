import argparse
import importlib.util
from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory


def load_simulation(repo):
    spec = importlib.util.spec_from_file_location("simulation", repo / "tools/simulate_matches.py")
    simulation = importlib.util.module_from_spec(spec)
    sys.dont_write_bytecode = True
    spec.loader.exec_module(simulation)
    return simulation


def add_career(repo, source):
    career = (repo / "game/server/Career.luau").read_text()
    career = career[career.index("local Career = {}"):]
    modules = (
        ("AccountRewards", "server"),
        ("LoginCalendar", "shared"),
        ("DiamondProducts", "shared"),
    )
    dependencies = []
    for name, location in modules:
        module = (repo / "game" / location / f"{name}.luau").read_text()
        dependencies.append(f"local {name} = (function()\n{module}\nend)()\n")
    marker = "local function runBundledServer()"
    if marker not in source:
        marker = "Players.CharacterAutoLoads"
    return source.replace(marker, f"Career = (function()\n{''.join(dependencies)}{career}\nend)()\n{marker}", 1)


def main():
    parser = argparse.ArgumentParser(description="Compare League of Throne PvP starting purchases and equipment slots offline.")
    parser.add_argument("repository", type=Path)
    parser.add_argument("luau")
    parser.add_argument("label")
    args = parser.parse_args()
    repo = args.repository.resolve()
    fixture = Path(__file__).with_name("OpeningReward.luau")
    simulation = load_simulation(repo)
    with TemporaryDirectory(prefix="lot-pvp-reward-replay-") as directory:
        workspace = Path(directory)
        (workspace / "Platform.luau").write_bytes((simulation.ADAPTER / "Platform.luau").read_bytes())
        (workspace / fixture.name).write_bytes(fixture.read_bytes())
        simulation.ADAPTER = workspace
        bundle = workspace / "bundle.luau"
        simulation.bundle(bundle, fixture.name)
        bundle.write_text(add_career(repo, bundle.read_text()))
        for route in ("quick", "room"):
            print(f"{args.label} {route}", flush=True)
            for scenario in ("physical", "mage", "slots"):
                subprocess.run(
                    [args.luau, "-O2", "--codegen", str(bundle), "-a", scenario, route], check=True
                )


if __name__ == "__main__":
    main()
