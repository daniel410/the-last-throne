-- TD skinned presentation on the RPG's existing R6 combat rig.
local Storage = game:GetService("ServerStorage")
local Appearance = {}

local templates = {
	IceWolf = "ice_wolf",
	IceBear = "ice_bear",
	KingIceBear = "king_ice_bear",
	Hellhound = "hellhound",
}

function Appearance.supports(kind)
	return templates[kind] ~= nil
end

local function sourceFor(kind)
	local folder = Storage:FindFirstChild("TdQuadrupedModels")
	local source = folder and folder:FindFirstChild(templates[kind])
	assert(source and source:IsA("Model") and source:GetAttribute("IceQuadrupedSkinVersion") == 1,
		"Missing TD quadruped template: " .. kind)
	local height = source:FindFirstChild("TargetHeight")
	local scale = source:FindFirstChild("SourceToStudScale")
	local body = source:FindFirstChild("Body")
	assert(height and height:IsA("NumberValue") and height.Value > 0 and height.Value < math.huge
		and scale and scale:IsA("NumberValue") and scale.Value > 0 and scale.Value < math.huge
		and body and body:IsA("MeshPart") and body.MeshId ~= "" and body.TextureID ~= "",
		"Invalid TD quadruped template: " .. kind)
	return source, height.Value, scale.Value
end

function Appearance.describe(kind)
	local _, height, scale = sourceFor(kind)
	return { template = templates[kind], targetHeight = height, sourceToStudScale = scale, parts = { "Body" } }
end

function Appearance.attach(rig, kind, footOffset, multiplier)
	local source, height, scale = sourceFor(kind)
	local root = assert(rig:FindFirstChild("HumanoidRootPart"))
	local torso = assert(rig:FindFirstChild("Torso"))
	assert(type(multiplier) == "number" and multiplier > 0 and multiplier < math.huge, "Invalid quadruped scale")
	assert(type(footOffset) == "number" and footOffset >= 0 and footOffset < math.huge, "Invalid quadruped foot offset")

	local visual = source:Clone()
	visual.Name = "TdMonsterVisual"
	local body = visual.Body
	for _, child in ipairs(visual:GetChildren()) do
		if child ~= body then child:Destroy() end
	end
	-- TD authors the template around its feet with +Z forward. RPG rigs face -Z.
	visual.WorldPivot = CFrame.identity
	visual:ScaleTo(scale * multiplier)
	visual:PivotTo(root.CFrame * CFrame.new(0, -footOffset, 0) * CFrame.Angles(0, math.pi, 0))
	body.Anchored = false
	body.Massless = true
	body.CanCollide = false
	body.CanTouch = false
	body.CanQuery = false
	local weld = Instance.new("WeldConstraint")
	weld.Name = "TdVisualWeld"
	weld.Part0 = torso
	weld.Part1 = body
	weld.Parent = body

	for _, part in ipairs(rig:GetChildren()) do
		if part:IsA("BasePart") then part.Transparency = 1 end
	end
	rig:SetAttribute("TdMonsterTemplate", templates[kind])
	rig:SetAttribute("TdMonsterSourceHeight", height)
	rig:SetAttribute("TdMonsterTargetHeight", height * multiplier)
	rig:SetAttribute("TdMonsterVisualMultiplier", multiplier)
	rig:SetAttribute("TdMonsterScale", scale * multiplier)
	rig:SetAttribute("TdSkinnedQuadruped", true)
	visual.Parent = rig
	return visual
end

return Appearance
