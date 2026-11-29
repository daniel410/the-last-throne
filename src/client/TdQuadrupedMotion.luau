-- TD Blender curves drive the visible skin. RPG attack and stagger curves
-- still drive the torso and supply the visible hip rotations during combat.
local Motion = {}
local channelHips = { weapon = "HipFR", off = "HipFL", rightLeg = "HipBL", leftLeg = "HipBR" }

function Motion.bind(model, body, torso)
	local template = model:GetAttribute("TdMonsterTemplate")
	local module = template and script.Parent.TdQuadrupedClips:FindFirstChild(template)
	if not module then return nil end
	local data = require(module)
	local bones = {}
	for _, item in ipairs(body:GetDescendants()) do
		if item:IsA("Bone") then bones[item.Name] = item end
	end
	for _, name in ipairs(data.bones) do
		if not bones[name] then return nil end
	end

	local hipBasis = {}
	for channel, name in pairs(channelHips) do
		hipBasis[channel] = torso.CFrame:ToObjectSpace(bones[name].WorldCFrame).Rotation
	end
	local scale = model:GetAttribute("TdMonsterScale")
	return { bones = bones, data = data, scale = scale, stride = data.stride * scale, hipBasis = hipBasis, combatWeight = 0 }
end

local function sample(track, phase)
	local frame = phase * (#track - 1)
	local index = math.floor(frame) + 1
	return track[index]:Lerp(track[math.min(index + 1, #track)], frame % 1)
end

function Motion.step(skin, dt, idleTime, phase, move, combatHipRotations)
	local targetWeight = combatHipRotations and 1 or 0
	skin.combatWeight += math.clamp(targetWeight - skin.combatWeight, -dt * 12, dt * 12)
	if combatHipRotations then
		skin.combatPose = {}
		for channel, name in pairs(channelHips) do
			local basis = skin.hipBasis[channel]
			skin.combatPose[name] = basis:Inverse() * combatHipRotations[channel] * basis
		end
	end

	local idle, walk = skin.data.clips.Idle, skin.data.clips.Walk
	local idlePhase = (idleTime / idle.duration) % 1
	for _, name in ipairs(skin.data.bones) do
		local pose = sample(idle.tracks[name], idlePhase)
		if move > .001 then pose = pose:Lerp(sample(walk.tracks[name], phase), move) end
		pose = CFrame.new(pose.Position * skin.scale) * pose.Rotation
		if skin.combatWeight > 0 then
			pose = pose:Lerp(skin.combatPose[name] or CFrame.identity, skin.combatWeight)
		end
		skin.bones[name].Transform = pose
	end
end

function Motion.reset(skin)
	for _, bone in pairs(skin.bones) do
		if bone.Parent then bone.Transform = CFrame.identity end
	end
end

return Motion
