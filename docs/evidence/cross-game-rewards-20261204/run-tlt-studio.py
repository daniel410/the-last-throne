#!/usr/bin/env python3
"""Run the TLT opening economy probe in an isolated Roblox Studio Solo copy."""

import argparse
import hashlib
from pathlib import Path
import re
import subprocess
import tempfile
from uuid import uuid4

EVIDENCE = Path(__file__).resolve().parent
ROOT = EVIDENCE.parents[2]
EXPECTED_BUILD = "eb969a0679549fea94f8408d53d3a88e9a92b516399b5a7e33bd0f7c101d8c51"
STUDIO = Path("/Applications/RobloxStudio.app/Contents/MacOS/RobloxStudio")
BASE_PROBE = EVIDENCE.parent / "campaign-e2e-20261203" / "campaign-play.luau"
EXPECTED_PROBE = "71b25994be54a3a0f248596d3a89822517b1083af086519cad66f78343c6ffad"
PROBE_PATCH = r"""
--- campaign-play.luau
+++ reward-check.luau
@@ -4,0 +5,5 @@
+local sentinel = game:GetService("ServerStorage"):FindFirstChild("RewardQASentinel")
+assert(sentinel and sentinel.Value == "__REWARD_QA_NONCE__", "Expected isolated QA Place")
+game:GetService("ServerScriptService").Server.Inventory.StudioTestRules.Source =
+    "return {wrap = function(base) return base end}"
+
@@ -17,0 +23,2 @@
+local ItemCatalog = require(RS.Shared.ItemCatalog)
+local Enhancement = require(RS.Shared.Enhancement)
@@ -91,0 +99,30 @@
+	local function count(snapshot, definition)
+		local total = 0
+		for _, item in snapshot.items do
+			if item.definitionId == definition and item.location.heroId == id then total += item.quantity end
+		end
+		return total
+	end
+	local function account()
+		local s = Inventory.snapshot(player)
+		return {
+			gold = s.wallet.gold, diamonds = s.wallet.diamonds, level = Inventory.growth(player, id).level,
+			potions = count(s, "health_potion"), gems = count(s, "enhancement_gem"), stones = count(s, "magic_stone")
+		}
+	end
+	local function buyPotion(requestId)
+		return Inventory.shop(player, {
+			action = "Buy", store = "items", heroId = id, offerId = "health_potion",
+			revision = Inventory.snapshot(player).revision, requestId = requestId
+		})
+	end
+	report.opening = account()
+	check(report.initialLevel == 1 and report.opening.gold == 0 and report.opening.diamonds == 0, "fresh live-like wallet and level")
+	check(report.opening.potions == 3, "starter HP potions")
+	await("lobby shop context", 20, function()
+		local s = Inventory.snapshot(player)
+		return s.ready and s.atHub and player:GetAttribute("K0SessionPhase") == "Lobby"
+	end)
+	report.zeroGoldPotion = buyPotion("reward-qa-before")
+	check(report.zeroGoldPotion == "NotEnoughGold", "0 Gold potion refused")
+
@@ -229 +266,3 @@
-		print("CAMPAIGN_QA_CHAPTER " .. Http:JSONEncode(row))
+		row.account = account()
+		print("REWARD_QA_CHAPTER " .. Http:JSONEncode(row))
+		if number == 3 then break end
@@ -234,3 +273 @@
-	check(last.clears["HG-07"] and last.flags["HG-07:crownheart"] and last.flags["HG-07:portal"], "Crownheart recovered and portal closed")
-	await("final completion remote/UI", 12, function() return player:GetAttribute("CampaignQAFinalClient") end)
-	report.completionUi = player:GetAttribute("CampaignQAFinalClient")
+	check(last.main == 3 and last.clears["DW-03"], "three main chapters")
@@ -242 +279 @@
-	check(journal().main == Content.mainCount and journal().clears["HG-07"], "Dawnspire shows saved final progress")
+	check(journal().main == 3 and journal().clears["DW-03"], "Dawnspire shows saved early progress")
@@ -243,0 +281,28 @@
+	report.beforeSpending = account()
+	for step = 1, 2 do
+		local reason = buyPotion("reward-qa-after-" .. tostring(step))
+		check(not reason, "successful potion: " .. tostring(reason))
+	end
+	report.afterPotions = account()
+	check(report.beforeSpending.gold - report.afterPotions.gold == 50, "two potions cost 50 Gold")
+	check(report.afterPotions.potions - report.beforeSpending.potions == 2, "two potions received")
+	local inventory = Inventory.snapshot(player)
+	local equipped
+	for _, item in inventory.items do
+		local definition = ItemCatalog.items[item.definitionId]
+		if item.location.kind == "equipped" and item.location.heroId == id and definition and definition.slot == "weapon" then
+			equipped = item
+			break
+		end
+	end
+	check(equipped, "equipped weapon")
+	local reason, result = Inventory.shop(player, {
+		action = "Enhance", store = "blacksmith", heroId = id,
+		instanceId = equipped.instanceId, itemVersion = equipped.version, revision = inventory.revision,
+		rulesVersion = Enhancement.version, expectedLevel = equipped.enhancementLevel or 0, requestId = "reward-qa-enhance"
+	})
+	report.enhancement = {reason = reason, result = result}
+	report.afterEnhancement = account()
+	check(not reason and result and result.level == 1 and result.gems == 2, "first enhancement")
+	check(report.afterPotions.gold - report.afterEnhancement.gold == 50, "first enhancement cost 50 Gold")
+	check(report.afterPotions.gems - report.afterEnhancement.gems == 2, "first enhancement consumed two gems")
@@ -250 +315 @@
-print("CAMPAIGN_QA_RESULT " .. Http:JSONEncode(report))
+print("REWARD_QA_RESULT " .. Http:JSONEncode(report))
@@ -332 +397 @@
-print("CAMPAIGN_E2E " .. game:GetService("HttpService"):JSONEncode(result))
+print("REWARD_QA_E2E " .. game:GetService("HttpService"):JSONEncode(result))
"""


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--build", type=Path, default=ROOT / "builds/0.117.26/TheLastThrone-0.117.26.rbxlx")
    parser.add_argument("--studio", type=Path, default=STUDIO)
    args = parser.parse_args()
    build = args.build.read_bytes()
    if hashlib.sha256(build).hexdigest() != EXPECTED_BUILD:
        parser.error("Expected the pinned TLT 0.117.26 build")
    if hashlib.sha256(BASE_PROBE.read_bytes()).hexdigest() != EXPECTED_PROBE:
        parser.error("Expected the pinned campaign QA probe")
    nonce = uuid4().hex
    marker = (
        f'<Item class="StringValue" referent="RewardQA{nonce}"><Properties>'
        '<string name="Name">RewardQASentinel</string>'
        f'<string name="Value">{nonce}</string></Properties></Item>'
    )
    server_storage = r'(<Item class="ServerStorage" referent="\d+">\s*<Properties>.*?</Properties>)'
    content, count = re.subn(server_storage, lambda match: match[1] + marker, build.decode(), count=1, flags=re.S)
    if count != 1:
        raise RuntimeError("ServerStorage was not found in the QA build")

    with tempfile.TemporaryDirectory(prefix="tlt-opening-rewards-") as directory:
        scratch = Path(directory)
        place = scratch / "RewardQA.rbxlx"
        script = scratch / "reward-check.luau"
        log = scratch / "reward-check.log"
        place.write_text(content)
        subprocess.run(
            ["patch", "-s", "-o", str(script), str(BASE_PROBE)],
            cwd=scratch, input=PROBE_PATCH.replace("__REWARD_QA_NONCE__", nonce), text=True, check=True,
        )
        with (scratch / "launcher.log").open("w") as launcher:
            process = subprocess.run(
                [str(args.studio), "--task", "RunScript", "--localPlaceFile", str(place),
                 "--runScriptFile", str(script), "--outputFile", str(log), "--quitAfterExecution"],
                stdout=launcher, stderr=subprocess.STDOUT, check=False, timeout=240,
            )
        lines = log.read_text().splitlines() if log.exists() else []
        for line in lines:
            if line.startswith(("REWARD_QA_CHAPTER {", "REWARD_QA_RESULT {", "REWARD_QA_E2E {")):
                print(line)
        return process.returncode or (0 if any(line.startswith('REWARD_QA_E2E {') for line in lines) else 1)


if __name__ == "__main__":
    raise SystemExit(main())
