local Storage = game:GetService("ServerStorage")
local Appearance = {}

local sourceHeight = 1.9
local targetHeight = 6.2375
local parts = { "Skin", "RuneGreatsword" }

local function template()
	local source = Storage:FindFirstChild("TdDeathKnightModel")
	local root = source and source:IsA("Model") and source.PrimaryPart
	if not root or root.Name ~= "RigRoot" or not source.Archivable then return nil end
	local hips = root:FindFirstChild("Hips")
	local hand = hips and hips:FindFirstChild("RightHand", true)
	if not hips or not hips:IsA("Bone") or not hand or not hand:IsA("Bone") then return nil end
	for _, name in ipairs(parts) do
		local mesh = source:FindFirstChild(name)
		if not mesh or not mesh:IsA("MeshPart") or not mesh.Archivable or mesh.MeshId == "" or mesh.TextureID == "" then return nil end
		local joint = mesh:FindFirstChildOfClass("Motor6D")
		if not joint or joint.Part0 ~= root or joint.Part1 ~= mesh then return nil end
	end
	return source
end

function Appearance.describe()
	if not template() then return nil end
	return { template = "death_knight", targetHeight = targetHeight, sourceToStudScale = targetHeight / sourceHeight, parts = table.clone(parts) }
end

function Appearance.attach(rig, root, offset, multiplier)
	local source = template()
	if not source then return nil end
	local torso = assert(rig:FindFirstChild("Torso"))
	local scale = targetHeight * multiplier / sourceHeight
	local visual = source:Clone()
	visual.Name = "TdMonsterVisual"
	visual:ScaleTo(scale)
	-- The imported RigRoot already carries the source's half-turn. Its pivot
	-- faces the RPG root's -Z when mounted directly at the feet.
	visual:PivotTo(root.CFrame * CFrame.new(0, -offset, 0))
	local anchor = visual.PrimaryPart
	anchor.Anchored = false
	anchor.Massless = true
	local weld = Instance.new("WeldConstraint")
	weld.Name = "TdVisualWeld"
	weld.Part0 = torso
	weld.Part1 = anchor
	weld.Parent = anchor

	for _, part in ipairs(rig:GetChildren()) do
		if part:IsA("BasePart") then part.Transparency = 1 end
	end
	rig:SetAttribute("TdMonsterTemplate", "death_knight")
	rig:SetAttribute("TdMonsterSourceHeight", sourceHeight)
	rig:SetAttribute("TdMonsterTargetHeight", targetHeight * multiplier)
	rig:SetAttribute("TdMonsterVisualMultiplier", multiplier)
	rig:SetAttribute("TdMonsterScale", scale)
	rig:SetAttribute("TdWeaponPart", "RuneGreatsword")
	rig:SetAttribute("TdSkinnedDeathKnight", true)
	visual.Parent = rig
	return visual
end

return Appearance
