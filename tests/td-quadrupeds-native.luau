assert(game.PlaceId == 0 and game:GetService("RunService"):IsStudio(), "Run against a local Studio build")
local server = game.ServerScriptService.Server
local assets = require(server.Story.StoryEnemyAssets)
local appearance = require(server.World.TdMonsterAppearance)
local motion = require(game.StarterPlayer.StarterPlayerScripts.Client.K0EnemyMotion)
local storage = game.ServerStorage.TdQuadrupedModels
local content = game:GetService("ContentProvider")
local checks = 0

local function check(value, message)
	assert(value, message)
	checks += 1
end

for _, kind in ipairs({ "IceWolf", "IceBear", "KingIceBear", "Hellhound" }) do
	local spec = appearance.describe(kind)
	local source = storage[spec.template]
	local rig = assets.template(kind):Clone()
	local root = rig.HumanoidRootPart
	root.Anchored = true
	rig:PivotTo(CFrame.new(0, root.Size.Y * 1.5, 0) * CFrame.Angles(0, 1.1, 0))
	rig.Parent = workspace

	local state = assert(motion.bind(rig), kind .. " binds in the normal motion controller")
	local skin = assert(state.quadruped)
	local body = rig.TdMonsterVisual.Body
	check(#skin.data.bones == 13 and #rig.TdMonsterVisual:GetChildren() == 2, kind .. " intact skin with cast details")
	check(body.MeshId == source.Body.MeshId and body.TextureID == source.Body.TextureID, kind .. " original mesh and texture")
	check(not body.Anchored and body.Massless and not body.CanCollide and not body.CanQuery and not body.CanTouch, kind .. " visual only")
	check(body.TdVisualWeld.Part0 == rig.Torso and rig.Torso:FindFirstChild("EnemyCastSocket"), kind .. " combat joints and cast socket")
	check(not rig.TdMonsterVisual.CombatDetails:FindFirstChild("LayeredPauldron"), kind .. " TD silhouette")
	check(math.abs((body.Position.Y - body.Size.Y / 2)) < .04, kind .. " feet at the RPG ground plane")
	local front = skin.bones.HipFL.WorldPosition - skin.bones.HipBL.WorldPosition
	check(front:Dot(root.CFrame.LookVector) > .1, kind .. " authored front follows the combat root")
	for _, bone in ipairs(skin.data.bones) do
		for _, clip in ipairs({ "Idle", "Walk" }) do
			local track = skin.data.clips[clip].tracks[bone]
			check(#track == 41 and track[1]:FuzzyEq(track[41], .001), kind .. " loop " .. clip .. " " .. bone)
		end
	end

	local now = workspace:GetServerTimeNow()
	local health = rig.Humanoid.Health
	rig:SetAttribute("K0EnemyState", "Idle")
	motion.step(state, 1 / 30, now)
	local idle = skin.data.clips.Idle.tracks.Root[1]
	local idlePose = CFrame.new(idle.Position * skin.scale) * idle.Rotation
	check(skin.bones.Root.Transform:FuzzyEq(idlePose, .001), kind .. " TD idle pose")

	rig:SetAttribute("K0EnemyState", "Chase")
	for frame = 1, 12 do
		rig:PivotTo(rig:GetPivot() + root.CFrame.LookVector * .2)
		motion.step(state, 1 / 30, now + frame / 30)
	end
	check(state.move > .95 and state.phase ~= state.seed and skin.bones.HipFL.Transform ~= CFrame.identity, kind .. " distance drives the walk")

	rig:SetAttribute("K0EnemyState", "Windup")
	rig:SetAttribute("K0EnemyAttackClock", ("1|%.6f|1|0.3|0.5|0"):format(now + 1))
	local fixed = root.CFrame
	motion.step(state, .1, now + 1.55)
	local windup = state.joint.Transform
	rig:SetAttribute("K0EnemyState", "Active")
	motion.step(state, .1, now + 2.05)
	check(skin.combatWeight == 1 and not state.joint.Transform:FuzzyEq(windup, .001), kind .. " RPG attack clock drives the visible torso")
	check(root.CFrame == fixed and rig.Humanoid.Health == health, kind .. " combat root and health are untouched")
	rig:SetAttribute("K0EnemyState", "Exposed")
	motion.step(state, .1, now + 2.8)
	check(skin.combatWeight == 1, kind .. " exposed pose")
	local exposed = state.joint.Transform
	rig:SetAttribute("K0EnemyState", "Idle")
	motion.step(state, 1 / 60, now + 2.8 + 1 / 60)
	check(skin.combatWeight > 0 and skin.combatWeight < 1, kind .. " transitions over multiple frames")
	check(state.joint.Transform:FuzzyEq(CFrame.identity:Lerp(exposed, skin.combatWeight), .001), kind .. " torso and legs share the recovery blend")
	for i = 2, 7 do motion.step(state, 1 / 60, now + 2.8 + i / 60) end
	check(skin.combatWeight == 0 and state.joint.Transform == CFrame.identity, kind .. " recovers to TD idle")
	motion.unbind(state)
	for _, bone in pairs(skin.bones) do
		check(bone.Transform == CFrame.identity, kind .. " unbind resets " .. bone.Name)
	end

	local statuses = {}
	content:PreloadAsync({ body }, function(id, status) statuses[id] = status.Name end)
	check(statuses[body.MeshId] == "Success" and statuses[body.TextureID] == "Success", kind .. " asset preload")
	print("TD_QUADRUPED", kind, body.MeshId, body.TextureID, "mesh/texture Success")
	rig:Destroy()
end

print("TD_QUADRUPEDS_NATIVE_PASS", checks)
