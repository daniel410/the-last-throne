-- League of Throne's Deepwood river ripples fitted to the existing creek channel.
local Kit = require(script.Parent.EpicEnvironmentKit)
local Current = {}
local V = Vector3.new
local silver = Color3.fromHex('277f99'):Lerp(Color3.fromRGB(224, 248, 255), .72)
local surfaceTileLength = 34
local surfaceFade = NumberSequence.new(.36)
local foamFade = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(.3, .32),
	NumberSequenceKeypoint.new(.72, .48),
	NumberSequenceKeypoint.new(1, 1),
})

local function attach(anchor, point, along, across)
	local node = Instance.new('Attachment')
	node.CFrame = anchor.CFrame:ToObjectSpace(CFrame.fromMatrix(point, along, across))
	node.Parent = anchor
	return node
end

local function ripple(anchor, name, first, last, width0, width1, length, speed, offset, fade)
	local beam = Instance.new('Beam')
	beam.Name = name
	beam.Attachment0, beam.Attachment1 = first, last
	beam.Width0, beam.Width1 = width0, width1
	beam.FaceCamera, beam.LightInfluence = false, .35
	beam.Color, beam.Transparency = ColorSequence.new(silver), fade
	beam.Texture = 'rbxasset://textures/particles/smoke_main.dds'
	beam.TextureMode, beam.TextureLength, beam.TextureSpeed = Enum.TextureMode.Wrap, length, speed
	beam.Segments = 3
	beam:SetAttribute('RiverTextureOffset', offset)
	beam:AddTag('TLTCreekCurrent')
	beam.Parent = anchor
end

function Current.build(parent, center, points, widths)
	local anchor = Kit.part(parent, 'CreekCurrentAnchor', V(1, 1, 1), center, silver)
	anchor.Transparency = 1
	local surface, surfaceWidths = {}, {}
	for i, point in ipairs(points) do
		local along = (points[math.min(i + 1, #points)] - points[math.max(i - 1, 1)]).Unit
		local across = V(-along.Z, 0, along.X)
		surface[i] = attach(anchor, point + V(0, .10, 0), along, across)
		-- Fit both sides of the shared joint inside the narrower adjoining water surface.
		surfaceWidths[i] = math.min(widths[i - 1] or widths[i], widths[i] or widths[i - 1]) - 1.1
	end

	local function foam(name, first, last, width, along, across)
		ripple(anchor, name, attach(anchor, first, along, across), attach(anchor, last, along, across),
			width, width * .66, 9, .53, 0, foamFade)
	end

	local random = Random.new(672)
	local distance = 0
	for i, width in ipairs(widths) do
		local first, last = points[i], points[i + 1]
		local delta = last - first
		local along = delta.Unit
		local across = V(-along.Z, 0, along.X)
		local middle = (first + last) / 2
		ripple(anchor, 'SurfaceRipples', surface[i], surface[i + 1], surfaceWidths[i], surfaceWidths[i + 1],
			surfaceTileLength, .21, (distance / surfaceTileLength) % 1, surfaceFade)
		distance += delta.Magnitude

		if i % 3 ~= 0 then
			local midstream = middle + across * (width * random:NextNumber(-.24, .24)) + V(0, .125, 0)
			foam('CreekCurrent', midstream - along * 3.5 + across * .32, midstream + along * 3.5, 2.5, along, across)
		end
		if i % 2 == 1 then
			local side = math.sin(i * .79) > 0 and -1 or 1
			local shallows = middle + across * (width / 2 - 1) * side + V(0, .155, 0)
			foam('BankRipple', shallows - along * 3, shallows + along * 3 - across * side * .6, 1.7, along, across)
		end
	end
end

return Current
