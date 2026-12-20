-- Presentation only: the server broadcasts confirmed hits. Effects
-- never decide hits or damage and stay bounded on busy multiplayer clients.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local HitReaction = require(script.Parent.K0EnemyHitReaction)
local PixelFX = require(script.Parent.PixelFX)
local CombatAudio = require(script.Parent.K0CombatAudio)
local AudioCatalog = require(ReplicatedStorage.Shared.CombatAudioCatalog)
local FinalBeat = require(script.Parent.SkillFinalBeat)
local HitStop = require(script.Parent.K0HitStop)
local HeroVFX = require(script.Parent.HeroVFX)
local Palette = require(ReplicatedStorage.Shared.CombatVFXPalette)
local Catalog = require(ReplicatedStorage.Shared.PixelFXCatalog)

local HitEffects = {}
local started = false
local active = {}
local MAX_ACTIVE = 24

-- Visual palettes; audio resolves independently from the shared skill catalog.
local profiles = {
	knight = { color = Color3.fromRGB(255, 232, 150), secondary = Color3.fromRGB(255, 255, 240) },
	dwarf = { color = Color3.fromRGB(255, 157, 65), secondary = Color3.fromRGB(255, 219, 132) },
	mage = { color = Color3.fromRGB(190, 127, 255), secondary = Color3.fromRGB(237, 192, 255) },
	elf = { color = Color3.fromRGB(173, 246, 161), secondary = Color3.fromRGB(247, 255, 224) },
}

-- Skill-specific palettes and impact silhouettes. IDs are supplied by the
-- server's confirmed damage event; unknown IDs use the class baseline.
local skillProfiles = {
	["knight.common.bash"] = { class = "knight", color = Color3.fromRGB(100, 208, 255), secondary = Color3.fromRGB(245, 253, 255), shape = "shield" },
	["knight.common.whirlwind"] = { class = "knight", color = Color3.fromRGB(255, 219, 122), secondary = Color3.fromRGB(244, 251, 255), shape = "sweep" },
	["dwarf.common.overhead"] = { class = "dwarf", color = Color3.fromRGB(255, 151, 63), secondary = Color3.fromRGB(255, 224, 157), shape = "chop" },
	["dwarf.common.throw"] = { class = "dwarf", color = Color3.fromRGB(255, 182, 76), secondary = Color3.fromRGB(237, 241, 255), shape = "axe" },
	["dwarf.common.ground"] = { class = "dwarf", color = Color3.fromRGB(223, 125, 55), secondary = Color3.fromRGB(255, 214, 128), shape = "shockwave" },
	["elf.common.aimed"] = { class = "elf", color = Color3.fromRGB(231, 248, 156), secondary = Color3.fromRGB(255, 255, 226), shape = "precision" },
	["elf.common.rapid"] = { class = "elf", color = Color3.fromRGB(134, 237, 165), secondary = Color3.fromRGB(224, 255, 210), shape = "rapid" },
	["elf.common.multi"] = { class = "elf", color = Color3.fromRGB(111, 209, 187), secondary = Color3.fromRGB(210, 255, 230), shape = "multi" },
	["mage.common.mana_bolt"] = { class = "mage", color = Color3.fromRGB(129, 212, 255), secondary = Color3.fromRGB(225, 251, 255), shape = "mana" },
	["mage.common.water_ball"] = { class = "mage", color = Color3.fromRGB(69, 155, 255), secondary = Color3.fromRGB(174, 232, 255), shape = "water" },
	["mage.common.gravity"] = { class = "mage", color = Color3.fromRGB(126, 65, 211), secondary = Color3.fromRGB(214, 169, 255), shape = "gravity" },
}
-- Resolve every authored Knight/Dwarf descendant, including common Lv5/10/15
-- skills. The confirmed server skill ID selects presentation, never damage.
local Config=require(ReplicatedStorage.Shared.K0Config)
for _,classId in ipairs({'knight','dwarf'})do
 local function add(d)
  if skillProfiles[d.id] then return end
  local shield=classId=='knight' and (d.root==1 or d.requiresShield)
  local shape=classId=='knight' and (shield and 'shield' or d.root==3 and 'weaken' or 'sweep')
   or (d.root==3 and 'shockwave' or d.root==2 and 'axe' or 'chop')
  if d.branch=='gunner' then shape=(d.element=='bomb' or d.element=='shell') and 'shockwave' or 'precision' end
  skillProfiles[d.id]={class=classId,shape=shape,color=d.element=='holy' and Color3.fromRGB(255,189,50) or shield and Color3.fromRGB(100,208,255) or profiles[classId].color,secondary=d.element=='holy' and Color3.fromRGB(255,226,128) or profiles[classId].secondary}
 end
 for index,d in ipairs(Config.Skills[classId])do local base=table.clone(d);base.root=base.root or index;add(base)end
end

-- Every class resolves its confirmed ID through the same presentation catalog.
-- Existing shape overrides remain; all authored spell colors share one source.
for classId,list in pairs(Config.Skills)do for _,d in ipairs(list)do
 local color,hot,key=Palette.resolve(classId,d.id)
 if not skillProfiles[d.id]then
  local shape=key=='water'and'water'or key=='gravity'and'gravity'or key=='frost'and'frost'or key=='lightning'and'lightning'or key=='earth'and'earth'or key=='fire'and'fire'or'precision'
  skillProfiles[d.id]={class=classId,shape=shape}
 end
 skillProfiles[d.id].color=color;skillProfiles[d.id].secondary=hot
end end

local function finite(value)
	return type(value) == "number" and value == value and math.abs(value) < 10000000
end

-- Blade travel in the attacker's right/up plane, relative contact size and
-- the enemy's render-only response. A bow shot travels straight through.
local basicHits = {
	knight = {
		{ tangent = Vector2.new(-.75, -.66), scale = .88, response = {.025, .18, .11, -.055, 5, -6, -.055} },
		{ tangent = Vector2.new(.62, .78), scale = .96, response = {.028, .19, .12, .07, 6, 7, .055} },
		{ tangent = Vector2.new(-1, 0), scale = 1.12, response = {.033, .23, .15, 0, 7, -12, -.11} },
	},
	dwarf = {
		{ tangent = Vector2.new(-.57, -.82), scale = .96, response = {.034, .215, .125, -.09, 7, -6, -.055} },
		{ tangent = Vector2.new(.96, -.26), scale = 1, response = {.036, .22, .13, -.04, 8, 8, .075} },
		{ tangent = Vector2.new(-.94, -.34), scale = 1.16, response = {.043, .26, .17, -.06, 9, -12, -.115} },
	},
	elf = {{ tangent = Vector2.zero, scale = .82, response = {.018, .14, .09, 0, 5, 0, 0} }},
	mage = {{ tangent = Vector2.new(-.7, -.71), scale = .89, response = {.029, .19, .12, -.045, 6, -5, -.045} }},
}

-- The hit event has no combo index. Never borrow one from a newer action
-- when the event and the replicated attributes arrive out of order.
local function basicHit(classId, attacker, impact)
	if typeof(attacker) ~= "Instance" or not attacker:IsA("Model") or not attacker.Parent
		or impact.classId ~= classId or impact.skillId or not finite(impact.seq)
		or type(impact.startedAt) ~= "number" or attacker:GetAttribute("K0ClassId") ~= classId
		or attacker:GetAttribute("K0State") ~= "Attack" or attacker:GetAttribute("K0AttackKind") ~= "Basic"
		or attacker:GetAttribute("K0AttackSeq") ~= impact.seq
		or attacker:GetAttribute("K0AttackStartedAt") ~= impact.startedAt then return nil end
	return basicHits[classId][attacker:GetAttribute("K0Combo")]
end

local function part(parent, name, position, size, color)
	local p = Instance.new("Part")
	p.Name, p.Size, p.Position, p.Color = name, size, position, color
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Material, p.Shape = Enum.Material.Neon, Enum.PartType.Ball
	p.Parent = parent
	return p
end

local function landingHeight(model)
	local root = model and model:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		local height = model:GetAttribute("TdMonsterTargetHeight")
		if finite(height) then return math.max(.45, height - root.Size.Y * 1.5) + .2 end
		local head = model:FindFirstChild("Head")
		if head and head:IsA("BasePart") then
			return math.max(1.1, head.Position.Y - root.Position.Y + head.Size.Y * .5 + .2)
		end
	end
	return 1.1
end

-- Public for isolated native fixture QA; live calls come only from OnClientEvent.
function HitEffects.show(model, position, damage, classId, enemyKind, direction, skillId, impact)
	local profile = profiles[classId]
	local postureBroken = type(impact) == "table" and impact.postureBroken == true
	if not profile or typeof(position) ~= "Vector3" or not finite(position.X) or not finite(position.Y) or not finite(position.Z)
		or not finite(damage) or damage < 0 or damage > 1000000 or (damage == 0 and not postureBroken)
		or type(enemyKind) ~= "string" then return false end
	if model ~= nil and (typeof(model) ~= "Instance" or not model:IsA("Model")) then return false end
	local skill = type(skillId) == "string" and skillProfiles[skillId] or nil
	if skill and skill.class == classId then
		profile = table.clone(profile)
		profile.color, profile.secondary = skill.color, skill.secondary
	else
		skill = nil
		local color,hot=Palette.resolve(classId,nil)
		profile=table.clone(profile);profile.color=color;profile.secondary=hot
	end
	local flat = typeof(direction) == "Vector3" and finite(direction.X) and finite(direction.Y) and finite(direction.Z)
		and Vector3.new(direction.X, 0, direction.Z) or Vector3.new(0, 0, -1)
	if flat.Magnitude < .001 then flat = Vector3.new(0, 0, -1) end
	flat = flat.Unit
	local row = Catalog.get(classId, skill and skillId or nil)
	local definition = row and row.definition
	local windupInterrupted = definition and type(impact) == "table" and impact.windupInterrupted == true
	local descending = definition and HeroVFX.groundLead(definition)
	local final = definition and type(impact) == "table" and FinalBeat.isFinal(definition, impact.pulse)
	local lift = descending and landingHeight(model) or .45
	local contactPosition = position + Vector3.yAxis * .45 - flat * .8
	-- Place a falling strike above the target. Other sparks sit on the incoming face.
	position += Vector3.yAxis * lift
	if not descending then position -= flat * .8 end
	local scale = enemyKind == "Ogre" and 1.3 or 1
	if model and model:GetAttribute("SlimeSplitGeneration") == 1 then scale = 0.7 end
	local impactScale = skill and skill.shape == "chop" and 1.5 or 1
	local attacker = type(impact) == "table" and impact.attacker or nil
	local compact = HeroVFX.isOtherHero(attacker)
	local basic = not skillId and not postureBroken and basicHit(classId, attacker, impact)
	local swing
	if basic then
		local right = Vector3.new(-flat.Z, 0, flat.X)
		swing = classId == "elf" and flat or (right * basic.tangent.X + Vector3.yAxis * basic.tangent.Y).Unit
		scale *= basic.scale
	end
	HitReaction.record(model, flat, nil, row, descending, final, postureBroken, basic and basic.response)
	local consumedMark = type(impact) == "table" and impact.consumedMark or nil
	local appliedMark = type(impact) == "table" and impact.appliedMark or nil
	local contact, distinctContact = HeroVFX.contact((postureBroken or windupInterrupted) and contactPosition or position,
		classId, skillId, flat, scale * (final and 1.2 or 1), compact, consumedMark, appliedMark, postureBroken, windupInterrupted, swing)
	if damage == 0 then return true end
	for i = #active, 1, -1 do if not active[i].Parent then table.remove(active, i) end end
	if #active >= MAX_ACTIVE then table.remove(active, 1):Destroy() end
	local holder = part(workspace, "K0HitEffect", position, Vector3.new(0.1, 0.1, 0.1), profile.color)
	holder.Transparency = 1
	if skill then holder:SetAttribute("K0SkillEffectId", skillId) end
	table.insert(active, holder)
	Debris:AddItem(holder, 1.2)
	local sharpContact = contact and contact:GetAttribute("ContactStyle") ~= nil
	local cleanContact = distinctContact or descending and sharpContact
	if not compact and not basic and not descending and not cleanContact and (not sharpContact or enemyKind == "Slime") then
		PixelFX.hit(position, classId, skillId, scale, flat)
	end
	if not compact and not distinctContact and not (basic and sharpContact) then
		local flash = part(holder, "K0ImpactFlash", position, Vector3.one * 0.20 * scale * impactScale, profile.secondary)
		TweenService:Create(flash, TweenInfo.new(0.09, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Size = Vector3.one * .8 * scale * impactScale, Transparency = 1 }):Play()
	end
	if not compact and model and model:IsDescendantOf(workspace) then
		local highlight = Instance.new("Highlight")
		highlight.Name, highlight.Adornee = "K0HitFlash", model
		highlight.FillColor, highlight.FillTransparency, highlight.OutlineTransparency = profile.color, 0.78, 0.55
		highlight.OutlineColor = profile.color
		highlight.DepthMode, highlight.Parent = Enum.HighlightDepthMode.Occluded, holder
		TweenService:Create(highlight, TweenInfo.new(0.12), { FillTransparency = 1, OutlineTransparency = 1 }):Play()
	end
	for index = 1, (compact or sharpContact or basic) and 0 or 2 do
		local ray = part(holder, "K0ContactRay", position, Vector3.new(.08, 1.5, .08) * scale, profile.secondary)
		ray.Size=Vector3.new(.045,skill and skill.shape=='chop'and 1.2 or .8,.045)*scale;ray.Transparency=.35
		ray.Shape = Enum.PartType.Block
		ray.CFrame = CFrame.lookAt(position, position + flat) * CFrame.Angles(0, 0, math.rad(index == 1 and 35 or -55))
		TweenService:Create(ray, TweenInfo.new(.17), {Size = ray.Size * 1.4, Transparency = 1}):Play()
	end
	if skill and not compact and not cleanContact then
		local accent = part(holder, "K0SkillImpact", position, Vector3.new(0.12, 0.45, 0.45) * scale, skill.color)
		accent.Transparency=.3
		accent:SetAttribute("Style", skill.shape)
		local isRing = skill.shape == "gravity" or skill.shape == "water"
		if isRing then
			accent.Shape = Enum.PartType.Cylinder
			accent.CFrame = CFrame.new(position) * CFrame.Angles(0, 0, math.rad(90))
			TweenService:Create(accent, TweenInfo.new(0.28), { Size = Vector3.new(0.12, skill.shape=="shield" and 4.5 or 2.5, skill.shape=="shield" and 4.5 or 2.5) * scale, Transparency = 1 }):Play()
		else
			accent.Shape = Enum.PartType.Block
			local flat = typeof(direction) == "Vector3" and finite(direction.X) and finite(direction.Z)
				and Vector3.new(direction.X, 0, direction.Z) or Vector3.new(0, 0, -1)
			if flat.Magnitude < 0.001 then flat = Vector3.new(0, 0, -1) end
			accent.Size = (skill.shape == "chop" and Vector3.new(0.2, 3.8, 0.2) or Vector3.new(0.12, 1.4, 0.12)) * scale
			accent.CFrame = CFrame.lookAt(position, position + flat) * CFrame.Angles(0, 0, math.rad(skill.shape == "chop" and 0 or 45))
			TweenService:Create(accent, TweenInfo.new(0.22), { Size = accent.Size * 1.35, Transparency = 1 }):Play()
		end
		if skill.shape == "water" then
			for index = 1, 6 do
				local angle = (index - 1) * math.pi / 3
				local splash = part(holder, "K0WaterSplash", position, Vector3.one * 0.22 * scale, Color3.fromRGB(128, 215, 255))
				splash.Material = Enum.Material.Glass
				local destination = position + Vector3.new(math.cos(angle) * 1.4, 0.8 + (index % 2) * 0.5, math.sin(angle) * 1.4) * scale
				TweenService:Create(splash, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = destination, Size = Vector3.one * 0.07 * scale, Transparency = 1 }):Play()
			end
		end
		if skill.shape == "rapid" or skill.shape == "multi" or skill.shape == "mana" or skill.shape == "water" or skill.shape == "gravity" or skill.shape == "shockwave" then
			for index = 1, 3 do
				local angle = (index - 1) * math.pi * 2 / 3
				local offset = Vector3.new(math.cos(angle), skill.shape == "water" and 0.8 or 0.2, math.sin(angle)) * scale
				local particle = part(holder, "K0SkillAccent", position + offset * 0.25, Vector3.one * 0.14 * scale, skill.secondary)
				if skill.shape ~= "water" and skill.shape ~= "gravity" then particle.Shape = Enum.PartType.Block end
				if skill.shape == "rapid" or skill.shape == "multi" then particle.Size = Vector3.new(0.07, 0.55, 0.07) * scale end
				if skill.shape == "gravity" then offset = -offset * 0.6 end
				TweenService:Create(particle, TweenInfo.new(0.26), { Position = position + offset, Size = particle.Size * 0.5, Transparency = 1 }):Play()
			end
		end
	end
	local slime = enemyKind == "Slime"
	local particleColor = slime and Color3.fromRGB(130, 224, 155) or profile.color
	if not compact and not basic and not sharpContact and not slime and (classId == "knight" or classId == "elf") then
		local flat = typeof(direction) == "Vector3" and finite(direction.X) and finite(direction.Z)
			and Vector3.new(direction.X, 0, direction.Z) or Vector3.new(0, 0, -1)
		if flat.Magnitude < 0.001 then flat = Vector3.new(0, 0, -1) end
		local streak = part(holder, "K0ImpactStreak", position, Vector3.new(0.08, 1.2, 0.08) * scale, profile.secondary)
		streak.Shape = Enum.PartType.Block
		streak.CFrame = CFrame.lookAt(position, position + flat) * CFrame.Angles(0, 0, math.rad(classId == "knight" and 45 or -35))
		TweenService:Create(streak, TweenInfo.new(0.18), { Transparency = 1, Size = streak.Size * 1.2 }):Play()
	end
	for index = 1, (compact or cleanContact) and 0 or 3 do
		local angle = (index - 1) * (math.pi * 2 / 5) + 0.35
		local offset = Vector3.new(math.cos(angle), 0.45 + (index % 2) * 0.4, math.sin(angle)) * scale
		local particle = part(holder, slime and "K0GelDroplet" or "K0ImpactSpark", position,
			Vector3.one * (slime and 0.24 or 0.15) * scale, particleColor)
		if not slime and classId ~= "mage" then
			particle.Shape = Enum.PartType.Block
			if classId == "elf" then particle.Size = Vector3.new(0.06, 0.22, 0.06) * scale end
		end
		local life = .26
		if swing and not slime then
			-- The first frame is the hot edge. Shorter, cooler fragments
			-- separate from it along the same cut as the weapon clears.
			local arrow = classId == "elf"
			local across = arrow and Vector3.new(-flat.Z, 0, flat.X) or flat:Cross(swing)
			local spread = (index - 2) * (arrow and .21 or .46)
			offset = (swing * (index == 2 and 1.8 or 1.12) + across * spread
				+ (arrow and Vector3.yAxis * (index == 2 and 0 or .23) or flat * .34)) * scale
			local width = classId == "dwarf" and .075 or arrow and .035 or .052
			particle.Shape = Enum.PartType.Block
			particle.Size = Vector3.new(width, width, index == 2 and .57 or .32) * scale
			particle.CFrame = CFrame.lookAt(position, position + offset)
			particle.Color = particleColor:Lerp(profile.secondary, index == 2 and .6 or .18)
			life = (arrow and .11 or classId == "dwarf" and .17 or .14) + .016 * index
		elseif sharpContact and not slime then
			-- Carry the confirmed attack direction past the contact, with a
			-- small fan instead of an unrelated omnidirectional sparkle cloud.
			local right = Vector3.new(-flat.Z, 0, flat.X)
			offset = (flat * (.7 + index * .3) + right * ((index - 2) * .45) + Vector3.yAxis * (.25 + index * .18)) * scale
			particle.Shape = Enum.PartType.Block
			particle.Size = Vector3.new(.055, .055, .45) * scale
			particle.CFrame = CFrame.lookAt(position, position + offset)
		end
		TweenService:Create(particle, TweenInfo.new(life, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Position = position + offset, Size = particle.Size * 0.5, Transparency = 1 }):Play()
	end
	local billboard = Instance.new("BillboardGui")
	billboard.Name, billboard.Size = "K0DamageNumber", UDim2.fromOffset(100, 32)
	local bar = model and model:FindFirstChild("EnemyHealthBar")
	local numberHeight = bar and bar:IsA("BillboardGui") and math.max(1.5, bar.StudsOffsetWorldSpace.Y + 0.9) or 1.5
	if descending then numberHeight = math.max(.9, numberHeight - lift + .45) end
	billboard.StudsOffsetWorldSpace, billboard.MaxDistance, billboard.AlwaysOnTop = Vector3.new(0, numberHeight, 0), 80, false
	billboard.Parent = holder
	local label = Instance.new("TextLabel")
	label.Name, label.Size, label.BackgroundTransparency = "Amount", UDim2.fromScale(1, 1), 1
	label.Font, label.TextSize, label.TextColor3 = Enum.Font.GothamBold, 18, Color3.fromRGB(255, 247, 222)
	label.TextStrokeTransparency, label.Text = 0.35, tostring(math.floor(damage + 0.5))
	label.Parent = billboard
	TweenService:Create(billboard, TweenInfo.new(0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ StudsOffsetWorldSpace = Vector3.new(0, numberHeight + 0.7, 0) }):Play()
	TweenService:Create(label, TweenInfo.new(0.65), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	if type(impact) == "table" then HitStop.record(impact.attacker, impact, workspace:GetServerTimeNow()) end
	if not AudioCatalog.usesGroundImpact(skillId) then
		CombatAudio.play("impact", position, classId, skillId, attacker,
			Players.LocalPlayer ~= nil and Players.LocalPlayer.Character == attacker)
	end
	return true
end

function HitEffects.start()
	if started then return end
	started = true
	task.spawn(function()
		local remotes = ReplicatedStorage:WaitForChild("Remotes")
		local hit = remotes:WaitForChild("K0HitEffect")
		if hit:IsA("RemoteEvent") then hit.OnClientEvent:Connect(HitEffects.show) end
	end)
end

return HitEffects
