local Motion = {}

-- Mesh-local edge centres sampled from the TD greatsword's bound vertices.
local bladeTip = { .483, -.497, .348 }
local bladeBase = { .0625, -.0962, .0776 }

local function angles(pitch, yaw, roll)
	return CFrame.Angles(math.rad(pitch), math.rad(yaw), math.rad(roll))
end

-- Dread Cut draws the blade to the side. Delayed Cleave raises it higher.
-- The common attack clock puts contact at .62 and recovery after .78.
local strikes = {
	{ angles(27, -43, 14), angles(41, 34, -8), angles(17, 51, -13) },
	{ angles(70, -24, 21), angles(27, 25, -12), angles(-4, 37, -12) },
}
local strikePhases = { 0, .5, .62, .78, 1 }
local stagger = angles(-22, -12, 6)

function Motion.bind(model, visual, torso)
	local anchor = visual:FindFirstChild("RigRoot")
	if not anchor or not visual:FindFirstChild("RuneGreatsword") then return nil end
	local clips = require(script.Parent.TdDeathKnightClips)
	local bones = {}
	for _, item in ipairs(anchor:GetDescendants()) do
		if item:IsA("Bone") then bones[item.Name] = item end
	end
	for _, name in ipairs(clips.bones) do
		if not bones[name] then return nil end
	end
	local scale = model:GetAttribute("TdMonsterScale")
	if type(scale) ~= "number" or not (scale > 0 and scale < math.huge) then return nil end
	return {
		bones = bones,
		clips = clips,
		scale = scale,
		stride = clips.stride * scale,
		hipUp = bones.Hips.CFrame:VectorToObjectSpace(Vector3.yAxis),
		armBasis = torso.CFrame:ToObjectSpace(bones.RightArm.WorldCFrame).Rotation,
		armPose = CFrame.identity,
		combatWeight = 0,
		blade = { bone = bones.RightHand, tip = bladeTip, base = bladeBase },
	}
end

local function sample(track, phase)
	local frame = phase * (#track - 1)
	local index = math.floor(frame) + 1
	return track[index]:Lerp(track[math.min(index + 1, #track)], frame % 1)
end

local function footCorrection(grid, phase, weight)
	local row = phase * (#grid - 1)
	local column = weight * (#grid[1] - 1)
	local i, j = math.floor(row) + 1, math.floor(column) + 1
	local nextRow, nextColumn = math.min(i + 1, #grid), math.min(j + 1, #grid[1])
	return math.lerp(
		math.lerp(grid[i][j], grid[i][nextColumn], column % 1),
		math.lerp(grid[nextRow][j], grid[nextRow][nextColumn], column % 1),
		row % 1
	)
end

local function strikePose(strike, phase)
	for i = 2, #strikePhases do
		if phase <= strikePhases[i] then
			local alpha = (phase - strikePhases[i - 1]) / (strikePhases[i] - strikePhases[i - 1])
			local from = strike[i - 2] or CFrame.identity
			local to = strike[i - 1] or CFrame.identity
			return from:Lerp(to, alpha * alpha * (3 - 2 * alpha))
		end
	end
	return CFrame.identity
end

function Motion.step(skin, dt, idleTime, phase, move, attackPhase, alternate, staggered)
	local combat = attackPhase ~= nil or staggered
	local weight = combat and 1 or 0
	skin.combatWeight += math.clamp(weight - skin.combatWeight, -dt * 12, dt * 12)
	if staggered then
		skin.armPose = skin.armPose:Lerp(stagger, 1 - math.exp(-dt * 16))
	elseif attackPhase ~= nil then
		skin.armPose = strikePose(strikes[alternate and 2 or 1], attackPhase)
	end

	local clips = skin.clips
	local idlePhase = (idleTime / clips.idleDuration) % 1
	local hipOffset = skin.hipUp * footCorrection(clips.transitionFloor, phase, move)
	local swing = CFrame.identity:Lerp(skin.armPose, skin.combatWeight)
	local arm = skin.armBasis:Inverse() * swing * skin.armBasis
	for _, name in ipairs(clips.bones) do
		local pose = sample(clips.idle[name], idlePhase)
		if move > .001 then pose = pose:Lerp(sample(clips.walk[name], phase), move) end
		local position = if name == "Hips" then pose.Position + hipOffset else pose.Position
		local rotation = if name == "RightArm" then arm * pose.Rotation else pose.Rotation
		skin.bones[name].Transform = CFrame.new(position * skin.scale) * rotation
	end
end

function Motion.reset(skin)
	for _, bone in pairs(skin.bones) do
		if bone.Parent then bone.Transform = CFrame.identity end
	end
end

return Motion
