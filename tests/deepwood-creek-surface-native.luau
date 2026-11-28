-- Exercise the authored incident entry point for every Deepwood creek.
local Content = require(game.ReplicatedStorage.Shared.CampaignContent)
local Scenes = require(game.ServerScriptService.Server.World.CampaignIncidentScenes)
local root = Instance.new('Folder')
local report = {creeks = 0, surfaceRipples = 0, bankRipples = 0, currents = 0}

local function near(a, b)
	return math.abs(a - b) < .001
end

local function checkCreek(scene, area)
	local creek = assert(scene:FindFirstChild('CreekScenery'))
	local anchor = assert(creek:FindFirstChild('CreekCurrentAnchor'))
	local surfaces, stones = 0, 0
	local floor = area.center[2]
	for _, part in creek:GetChildren() do
		assert(part.Anchored and not part.CanCollide and not part.CanQuery and not part.CanTouch, part.Name)
		assert(part.Name ~= 'RunnelCurrent' and part.Name ~= 'CrossingStoneWake', 'old foam is still visible')
		if part.Name == 'RunnelSurface' then
			assert(near(part.Position.Y + part.Size.Y / 2, floor + .156), 'creek surface height changed')
			surfaces += 1
		elseif part.Name == 'CreekCrossingStone' then
			assert(part.Position.Y + part.Size.Y / 2 > floor + .156, 'crossing stone submerged')
			stones += 1
		end
	end
	assert(surfaces == 6 and stones == 3 and anchor.Transparency == 1)

	local chain = {}
	local counts = {SurfaceRipples = 0, CreekCurrent = 0, BankRipple = 0}
	for _, beam in anchor:GetChildren() do
		if not beam:IsA('Beam') then continue end
		counts[beam.Name] += 1
		assert(beam:HasTag('TLTCreekCurrent') and beam.Texture ~= '')
		assert(not beam.FaceCamera and beam.TextureMode == Enum.TextureMode.Wrap)
		assert(beam.Attachment0.Parent == anchor and beam.Attachment1.Parent == anchor)
		local from, to = beam.Attachment0.WorldPosition, beam.Attachment1.WorldPosition
		assert(to.X > from.X and to.Z > from.Z and near(from.Y, to.Y), 'ripple does not flow downstream')
		assert(to.Y > floor + .156, 'ripple buried under the water surface')
		if beam.Name == 'SurfaceRipples' then
			assert(near(beam.TextureLength, 34) and near(beam.TextureSpeed, .21))
			chain[beam.Attachment0] = beam
		else
			assert(near(beam.TextureLength, 9) and near(beam.TextureSpeed, .53))
			assert(beam.Transparency.Keypoints[1].Value == 1)
			assert(beam.Transparency.Keypoints[4].Value == 1)
		end
	end
	assert(counts.SurfaceRipples == 6 and counts.CreekCurrent == 4 and counts.BankRipple == 3)

	local firstPoint = Vector3.new(area.center[1] - .43 * area.size[1],
		floor + .196, area.center[3] - .35 * area.size[2])
	local distance, links = 0, 0
	for joint, beam in chain do
		if (joint.WorldPosition - firstPoint).Magnitude > .001 then continue end
		while beam do
			assert(near(beam:GetAttribute('RiverTextureOffset'), (distance / 34) % 1))
			distance += (beam.Attachment1.WorldPosition - beam.Attachment0.WorldPosition).Magnitude
			local downstream = chain[beam.Attachment1]
			if downstream then assert(near(beam.Width1, downstream.Width0)) end
			links += 1
			beam = downstream
		end
		break
	end
	assert(links == surfaces, 'surface texture is disconnected at a bend')
	report.creeks += 1
	report.surfaceRipples += counts.SurfaceRipples
	report.currents += counts.CreekCurrent
	report.bankRipples += counts.BankRipple
end

for _, chapter in Content.chapters do
	if chapter.epic ~= 1 then continue end
	for _, goal in chapter.expansionGoals or {} do
		for _, area in Content.zones[chapter.zone].expansionAreas or {} do
			if area.id == goal.area and area.layout == 'creek' then
				local scene = Instance.new('Model')
				scene.Parent = root
				Scenes.create(scene, chapter, goal, area)
				checkCreek(scene, area)
			end
		end
	end
end
root:Destroy()
assert(report.creeks == 3, 'expected all three Deepwood creeks')
return report
