assert(game.PlaceId == 0 and game:GetService("RunService"):IsStudio(), "Use a local Studio build")

local shared = game.ReplicatedStorage.Shared
local server = game.ServerScriptService.Server
local client = game.StarterPlayer.StarterPlayerScripts.Client
local assets = require(server.Story.StoryEnemyAssets)
local campaign = require(shared.CampaignContent)
local balance = require(shared.DeepwoodEncounterBalance)
local profiles = require(shared.EnemyCombatProfiles)
local patterns = require(shared.EnemyPatterns)
local motion = require(client.K0EnemyMotion)

local checks = 0
local function check(value, label)
	assert(value, label)
	checks += 1
end

local tomb = campaign.byId["HG-06"]
local goal
for _, item in ipairs(tomb.goals) do
	if item.id == "sovereign" then goal = item end
end
check(goal and #goal.enemies == 1 and goal.enemies[1].kind == "DeathKnightBoss", "Royal Death Knight occupies the original tomb goal")
check(balance.isBoss("DeathKnightBoss") and not balance.isBoss("DeathKnight"), "boss classification applies to the royal knight only")
local formerGoal = table.clone(goal)
formerGoal.enemies = {table.clone(goal.enemies[1])}
formerGoal.enemies[1].kind = "LichSovereign"
local difficulty = require(shared.Difficulty)
for version = 1, difficulty.version do
	if difficulty.compatible(version) then
		for _, mode in ipairs(difficulty.order) do
			if difficulty.mode(mode, version) then
				for party = 1, 4 do
					local before = balance.encounterWaves(tomb, formerGoal, party, mode, version)
					local after = balance.encounterWaves(tomb, goal, party, mode, version)
					check(#after == #before, "tomb pack count survives the swap")
					for wave, batch in ipairs(after) do
						check(#before[wave] == #batch, "tomb wave sizes survive the swap")
						for index, spec in ipairs(batch) do
							local old = before[wave][index]
							local xp, gold = balance.rewards(spec, mode, version)
							local oldXP, oldGold = balance.rewards(old, mode, version)
							check(spec.killIndex == old.killIndex and xp == oldXP and gold == oldGold, "existing tomb kill receipts and rewards survive the swap")
							check(spec.kind == (old.kind == "LichSovereign" and "DeathKnightBoss" or old.kind), "original escorts survive the swap")
						end
					end
				end
			end
		end
	end
end

local veyr = assets.template("Veyr"):Clone()
local sovereign = assets.template("LichSovereign")
local commander = assets.template("DreadCommander")
local royal = assets.template("DeathKnightBoss"):Clone()
local guard = assets.template("DeathKnight")
check(veyr.Humanoid.DisplayName == "Veyr" and veyr:GetAttribute("TdMonsterTemplate") == "lich_sovereign", "Veyr uses the Lich Sovereign costume")
check(veyr.TdMonsterVisual.Body.MeshId == sovereign.TdMonsterVisual.Body.MeshId, "Veyr uses the pinned Lich Sovereign mesh")
check(veyr.TdMonsterVisual.Body.MeshId ~= commander.TdMonsterVisual.Body.MeshId, "Dread Commander retains a separate silhouette")
check(royal.Humanoid.DisplayName == "Royal Death Knight" and royal:GetAttribute("TdSkinnedDeathKnight"), "royal knight uses the skinned greatsword rig")
check(royal.HumanoidRootPart.Size == guard.HumanoidRootPart.Size and royal.TdMonsterVisual.Skin.Size.Y > guard.TdMonsterVisual.Skin.Size.Y, "royal scale leaves the combat root intact")
check(math.abs(royal.TdMonsterVisual.Skin.Position.Y - royal.TdMonsterVisual.Skin.Size.Y / 2) < .01, "royal knight stands at the ground plane")

local veyrMotion = assert(motion.bind(veyr))
check(veyrMotion.weaponFX.part == veyr.TdMonsterVisual.ArmL and #veyrMotion.weaponFX.shards == 3, "Veyr charge follows the real staff")
check((veyrMotion.weaponFX.a.WorldPosition - veyr.TdMonsterVisual.ArmL.EnemyCastSocket.WorldPosition).Magnitude < .001, "Veyr's replicated casting socket matches the animated staff's tip")
for _, health in ipairs({1, .6, .2}) do
	for _, attack in ipairs(patterns.get("Veyr").attacks) do
		local resolved = profiles.resolve("Veyr", attack, "Easy", health)
		check(resolved.motion == "cast" and resolved.motionStyle == "cast", "Veyr uses staff casting gestures in every phase")
	end
end
motion.unbind(veyrMotion)
check(assert(motion.bind(royal)).deathKnight ~= nil, "royal knight plays the skinned greatsword motion")
veyr:Destroy()
royal:Destroy()
print("HAUNTED_FINALE_BOSSES_NATIVE_PASS", checks)
