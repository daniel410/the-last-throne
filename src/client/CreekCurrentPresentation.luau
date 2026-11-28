local AssetService = game:GetService("AssetService")
local CollectionService = game:GetService("CollectionService")

local Presentation = {}
local tag = "TLTCreekCurrent"
local started = false
local textureRequested = false
local texture

-- The sides feather into the shallows. The upstream and downstream edges tile,
-- so the ripples can scroll through each segment without restarting at bends.
local function ripplePixels(size)
	local columns, rows = 7, 8
	local random = Random.new(672)
	local sites = {}
	for row = -1, rows do
		local line = {}
		for column = 0, columns - 1 do
			line[column] = Vector2.new(random:NextNumber(.12,.88), random:NextNumber(.12,.88))
		end
		sites[row] = line
	end

	local pixels = buffer.create(size.X * size.Y * 4)
	for y = 0, size.Y - 1 do
		local v = (y + .5) / size.Y
		local feather = math.min(1, v * 10, (1 - v) * 10)
		for x = 0, size.X - 1 do
			local u = (x + .5) / size.X
			local phase = u * 2 * math.pi
			local sx = u * columns + .24 * math.sin(phase * 2 + v * 12)
			local sy = v * rows + .22 * math.sin(phase * 3 - v * 6)
			local nearest, second = math.huge, math.huge
			for row = math.floor(sy) - 1, math.floor(sy) + 1 do
				local line = sites[row]
				if line then
					for column = math.floor(sx) - 1, math.floor(sx) + 1 do
						local site = line[column % columns]
						local dx, dy = column + site.X - sx, row + site.Y - sy
						local distance = dx * dx + dy * dy
						if distance < nearest then
							nearest, second = distance, nearest
						elseif distance < second then
							second = distance
						end
					end
				end
			end
			local edge = math.sqrt(second) - math.sqrt(nearest)
			local crest = math.clamp(1 - edge * 7, 0, 1)
			local halo = math.clamp(1 - edge * 2.4, 0, 1)
			local shimmer = .62 + .38 * math.sin(phase * 4 + v * 27)^2
			local alpha = math.round((crest * 104 + halo * 29) * feather * shimmer)
			buffer.writeu32(pixels, (y * size.X + x) * 4, 0xffffff + alpha * 0x1000000)
		end
	end
	return pixels
end

local function makeTexture()
	local size = Vector2.new(192,80)
	local image = AssetService:CreateEditableImage({Size = size})
	if not image then return nil end
	image:WritePixelsBuffer(Vector2.zero, size, ripplePixels(size))
	-- Beams render opaque image content. Release the writable copy after baking.
	local ok, result, content = pcall(function()
		return AssetService:CreateDataModelContentAsync(Content.fromObject(image))
	end)
	image:Destroy()
	if ok and result == Enum.CreateContentResult.Success then return content end
	return nil
end

local function apply(beam)
	if not beam:IsA("Beam") then return end
	if texture then beam.TextureContent = texture end
	-- Align newly streamed beams with those already scrolling downstream.
	local offset = beam:GetAttribute("RiverTextureOffset") or 0
	beam:SetTextureOffset((offset - workspace:GetServerTimeNow() * beam.TextureSpeed) % 1)
end

local function add(beam)
	if not beam:IsA("Beam") then return end
	apply(beam)
	if textureRequested then return end
	textureRequested = true
	task.defer(function()
		local ok, content = pcall(makeTexture)
		if not ok or not content then return end
		texture = content
		for _, current in CollectionService:GetTagged(tag) do apply(current) end
	end)
end

function Presentation.start()
	if started then return end
	started = true
	CollectionService:GetInstanceAddedSignal(tag):Connect(add)
	for _, beam in CollectionService:GetTagged(tag) do add(beam) end
end

return Presentation
