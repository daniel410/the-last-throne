local run = game:GetService("RunService")
assert(game.PlaceId == 0 and run:IsStudio(), "Use a local Studio build")
local server = game.ServerScriptService.Server
local assets = require(server.Story.StoryEnemyAssets)
local field = require(server.World.TrainingField)
local motion = require(game.StarterPlayer.StarterPlayerScripts.Client.K0EnemyMotion)
local shared = game.ReplicatedStorage.Shared
local patterns = require(shared.EnemyPatterns)
local profiles = require(shared.EnemyCombatProfiles)
local source = game.ServerStorage.TdDeathKnightModel
local rig = assets.template("DeathKnight"):Clone()
local root = rig.HumanoidRootPart
root.Anchored = true
rig:PivotTo(CFrame.new(0, root.Size.Y * 1.5, 0) * CFrame.Angles(0, 1.1, 0))
rig.Parent = workspace

local checks = 0
local function check(value, message)
	assert(value, message)
	checks += 1
end

local visual = rig.TdMonsterVisual
local base = field.makeEnemy(nil, "DeathKnight", 0, 0, 1, 1)
check(root.Size == base.HumanoidRootPart.Size, "story size preserves the combat root")
check(math.abs(rig:GetAttribute("TdMonsterTargetHeight") - 7.9528125) < .001, "story height matches the revised size")
for _, name in { "Skin", "RuneGreatsword" } do
	check((visual[name].Size - base.TdMonsterVisual[name].Size * 1.275).Magnitude < .001, name .. " matches the revised story scale")
end
base:Destroy()
local state = assert(motion.bind(rig))
local skin = assert(state.deathKnight)
local bones = skin.bones
local weapon = assert(state.weaponFX)
check(visual.PrimaryPart == visual.RigRoot and visual.RigRoot.TdVisualWeld.Part0 == rig.Torso, "anchored to the RPG torso")
check(visual.RigRoot.CFrame.LookVector:Dot(root.CFrame.LookVector) > .99, "rig faces the same way as combat root")
check((bones.RightToeBase.WorldPosition - bones.RightFoot.WorldPosition):Dot(root.CFrame.LookVector) > .1, "the toes face forward")
check(math.abs(visual.Skin.Position.Y - visual.Skin.Size.Y / 2) < .01, "unposed body ground plane")
check(rig.Torso:FindFirstChild("EnemyCastSocket") and not visual.CombatDetails:FindFirstChild("LayeredPauldron"), "RPG socket and original TD silhouette")
check(weapon.bladeBone == bones.RightHand and weapon.part == visual.RuneGreatsword, "right hand drives the sword edge")
for _, name in { "RigRoot", "Skin", "RuneGreatsword" } do
	local part = visual[name]
	check(not part.Anchored and part.Massless and not part.CanCollide and not part.CanQuery and not part.CanTouch, name .. " is presentation only")
	if part:IsA("MeshPart") then
		check(part.MeshId == source[name].MeshId and part.TextureID == source[name].TextureID, name .. " original mesh/texture IDs")
	end
end

local now = workspace:GetServerTimeNow()
rig:SetAttribute("K0EnemyState", "Idle")
motion.step(state, 1 / 30, now)
local idleArm, idleLeg = bones.RightArm.Transform, bones.RightUpLeg.Transform
local handForward = (bones.RightHand.TransformedWorldCFrame.Position - bones.RightForeArm.TransformedWorldCFrame.Position):Dot(root.CFrame.LookVector)
check(handForward > .65, "TD hand stays in front of the elbow in idle")
rig:SetAttribute("K0EnemyState", "Chase")
local fromPhase = state.phase
for frame = 1, 12 do
	rig:PivotTo(rig:GetPivot() + root.CFrame.LookVector * .2)
	motion.step(state, 1 / 30, now + frame / 30)
end
local expectedPhase = (fromPhase + 2.4 / skin.stride) % 1
check(state.move > .95 and math.abs(state.phase - expectedPhase) < .001, "TD stride advances by actual distance")
check(not bones.RightUpLeg.Transform:FuzzyEq(idleLeg, .01), "skinned leg follows the TD walk")

local fixed, health = root.CFrame, rig.Humanoid.Health
local contacts = {}
for sequence, pattern in ipairs(patterns.get("DeathKnight").attacks) do
	local definition = profiles.resolve("DeathKnight", pattern, "Easy", 1)
	local start = now + sequence * 10
	rig:SetAttribute("K0AttackSeq", sequence)
	rig:SetAttribute("K0PatternId", definition.id)
	rig:SetAttribute("K0PatternDefinition", game.HttpService:JSONEncode(definition))
	rig:SetAttribute("K0PatternOrigin", root.Position)
	rig:SetAttribute("K0PatternDirection", root.CFrame.LookVector)
	rig:SetAttribute("K0EnemyAttackClock", ("%d|%.8f|%.8f|%.8f|%.8f|0"):format(sequence, start, definition.windup, definition.active, definition.recovery))
	rig:SetAttribute("K0EnemyState", "Windup")
	motion.step(state, .1, start + definition.windup * .8)
	local ready = weapon.a.WorldPosition
	check(not weapon.trail.Enabled, "no edge trail during the tell")
	rig:SetAttribute("K0EnemyState", "Active")
	local release = start + definition.windup
	motion.step(state, .1, release + .005)
	local hit = weapon.a.WorldPosition
	local socket = (bones.RightHand.TransformedWorldCFrame * weapon.tipInBone).Position
	local travel, reach = (hit - ready).Magnitude, root.CFrame:PointToObjectSpace(hit).Z
	print("DEATH_KNIGHT_STRIKE", sequence, "tip travel", travel, "contact Z", reach)
	check(travel > 1 and reach < -1, "real blade travels toward the target at contact")
	check((hit - socket).Magnitude < .001 and weapon.trail.Enabled, "edge follows the transformed hand at contact")
	contacts[sequence] = hit
	if definition.id == "DeathKnight.2" then
		check(definition.pulses == 2, "Delayed Cleave resolves to two confirmed pulses")
		local firstDirection = state.joint.Transform.LookVector
		motion.step(state, .1, release + definition.interval * .8)
		check(not weapon.trail.Enabled, "no trail during the follow-up tell")
		motion.step(state, .1, release + definition.interval + .005)
		check(weapon.trail.Enabled and state.joint.Transform.LookVector:Dot(firstDirection) < -.5, "second pulse turns and releases the blade at the announced time")
	end
	rig:SetAttribute("K0EnemyState", "Recovery")
	motion.step(state, .1, release + definition.active + definition.recovery)
	check(not weapon.trail.Enabled, "edge clears after the hit")
end
check((contacts[1] - contacts[2]).Magnitude > .25, "distinct cuts for both story patterns")
rig:SetAttribute("K0EnemyState", "Exposed")
motion.step(state, .1, now + 26)
check(skin.combatWeight == 1 and not bones.RightArm.Transform:FuzzyEq(idleArm, .01), "stagger breaks the guard pose")
rig:SetAttribute("K0EnemyState", "Idle")
for i = 1, 8 do motion.step(state, 1 / 60, now + 26 + i / 60) end
check(skin.combatWeight == 0 and state.move < .001 and not weapon.trail.Enabled, "recovers from a stop to idle")
check(root.CFrame == fixed and rig.Humanoid.Health == health, "presentation leaves authority with the combat rig")

local statuses = {}
game:GetService("ContentProvider"):PreloadAsync({ visual.Skin, visual.RuneGreatsword }, function(id, status) statuses[id] = status.Name end)
for _, part in { visual.Skin, visual.RuneGreatsword } do
	check(statuses[part.MeshId] == "Success" and statuses[part.TextureID] == "Success", part.Name .. " mesh and texture load in Studio")
	print("DEATH_KNIGHT_ASSETS", part.Name, part.MeshId, part.TextureID, "Success")
end
motion.unbind(state)
check(not weapon.a.Parent and not weapon.trail.Parent, "unbind destroys blade FX")
for _, bone in pairs(bones) do check(bone.Transform == CFrame.identity, bone.Name .. " reset on unbind") end
rig:Destroy()

source.Name = "ParkedDeathKnightModel"
local fallback = field.makeEnemy(nil, "DeathKnight", 0, 0, 1, 1)
source.Name = "TdDeathKnightModel"
check(not fallback:GetAttribute("TdSkinnedDeathKnight") and fallback.TdMonsterVisual:FindFirstChild("ArmL"), "legacy appearance fallback when source is missing")
fallback:Destroy()
print("TD_DEATH_KNIGHT_NATIVE_PASS", checks)
