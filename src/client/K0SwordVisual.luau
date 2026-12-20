-- Weapon presentation driven by server combat attributes. Thrown axes and
-- Elf arrows are local, non-colliding visual effects; Mage staves stay held.
-- this module never chooses a class or determines damage or hit geometry.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local EquipmentAssets = require(script.Parent.EquipmentAssetLoading)
local Workspace = game:GetService("Workspace")
local Config = require(game:GetService("ReplicatedStorage").Shared.K0Config)
local AttackFacing = require(script.Parent.AttackFacing)
local AdvancedMotion = require(script.Parent.AdvancedSkillMotion)
local WeightShift = require(script.Parent.MeleeWeightShift)
local MeleeMotion = require(script.Parent.K0MeleeMotion)
local ShieldBashMotion = require(script.Parent.K0ShieldBashMotion)
local BowMotion = require(script.Parent.K0BowMotion)
local MageMotion = require(script.Parent.K0MageMotion)
local MageFocus = require(script.Parent.K0MageFocus)
local BowGeometry = require(game.ReplicatedStorage.Shared.ElfBowGeometry)
local groundSlam, overheadSmash
local gravity = Config.Skills.mage[3]
for _, skill in ipairs(Config.Skills.dwarf) do
	if skill.id == "dwarf.common.ground" then groundSlam = skill
	elseif skill.id == "dwarf.common.overhead" then overheadSmash = skill end
end
assert(groundSlam and overheadSmash, "Dwarf skill configuration is missing")

local HitFeedback = require(script.Parent.K0PlayerHitFeedback)
local CombatAudio = require(script.Parent.K0CombatAudio)
local HitStop = require(script.Parent.K0HitStop)
local HeroVFX = require(script.Parent.HeroVFX)
local Geometry = require(script.Parent.SkillEffectGeometry)
local Preparation = require(script.Parent.SkillPreparation)
local seenPreparations = setmetatable({}, {__mode="k"})
local VFXStyle = require(script.Parent.CombatVFXStyle)
local VFXPalette = require(game.ReplicatedStorage.Shared.CombatVFXPalette)
local Visual = {}
local seenHeroEffects = setmetatable({}, {__mode="k"})
local castWindups = {}
for _, classId in {"elf","mage"} do
 for _, d in Config.Skills[classId] do castWindups[d.id]=d.windup end
end
local castTurns=setmetatable({}, {__mode="k"})
local commonDefinitions = {}
for _, list in pairs(Config.Skills) do for _, d in ipairs(list) do if not d.advanced then commonDefinitions[d.id] = d end end end
local SideDiveMotion = require(script.Parent.K0SideDiveMotion)
local shieldSkills={}
for _,d in ipairs(Config.Skills.knight) do if d.requiresShield or d.shield or d.counterPosture or d.name:find("SHIELD",1,true) then shieldSkills[d.id]=true end end
local started = false
local effects = {}
local seenShots = {}
local seenMultiShots = {}
local arrows = {}
local seenSpells = {}
local seenSkillEffects = {}
local seenGravityAreas = {}
local spells = {}
local armPoses = {}
local groundSlamJoints = {}
local weaponPoses = {}
local knightLoads = {}
local elfIK = setmetatable({},{__mode="k"})
local ElfQuiverVisual = require(script.Parent.ElfQuiverVisual)
local BlockMotion = require(script.Parent.K0BlockMotion)
local blockIK = setmetatable({}, {__mode="k"})
local MELEE = {
	knight = { grip = "SwordGrip", joint = "K0SwordJoint" },
	dwarf = { grip = "WeaponGrip", joint = "PlayerWeaponJoint" },
	mage = { grip = "WeaponGrip", joint = "PlayerWeaponJoint" },
	elf = { grip = "WeaponGrip", joint = "PlayerWeaponJoint", bow = true },
}


local function classFor(model)
	local classId = model:GetAttribute("WeaponClassId")
	-- The explicitly marked temporary Knight fallback predates class metadata.
	if classId == nil and model.Name == "TLT_K0_KnightAppearance" then classId = "knight" end
	return classId
end

local function clearEffect(model)
	local previous = effects[model]
	if previous then
		previous.trail:Destroy()
		if previous.rim then
			previous.rim:Destroy()
			previous.edge:Destroy()
			previous.inside:Destroy()
		end
		effects[model] = nil
	end
end

-- A translucent blade plane carries the arc. A much shorter bright filament
-- tracks the actual cutting edge without covering the target or the hilt.
local bladeFade = NumberSequence.new({
	NumberSequenceKeypoint.new(0, .44), NumberSequenceKeypoint.new(.22, .58),
	NumberSequenceKeypoint.new(.58, .85), NumberSequenceKeypoint.new(1, 1),
})
local bladeWidth = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(.28, .92),
	NumberSequenceKeypoint.new(.75, .54), NumberSequenceKeypoint.new(1, 0),
})
local edgeFade = NumberSequence.new({
	NumberSequenceKeypoint.new(0, .06), NumberSequenceKeypoint.new(.3, .22),
	NumberSequenceKeypoint.new(1, 1),
})
local function addEdge(effect, classId)
	local blade, trail = effect.blade, effect.trail
	local contact = classId == "dwarf" and blade:FindFirstChild("AxeCuttingEdge")
	local tip = contact and contact:IsA("Attachment") and contact.Position or trail.Attachment1.Position
	local edge = Instance.new("Attachment")
	edge.Name, edge.Position, edge.Parent = "K0Edge", tip, blade
	local inside = Instance.new("Attachment")
	inside.Name = "K0EdgeInside"
	inside.Position = tip:Lerp(trail.Attachment0.Position, classId == "dwarf" and .085 or .045)
	inside.Parent = blade
	local rim = Instance.new("Trail")
	rim.Name, rim.Enabled = "K0EdgeTrail", false
	rim.Attachment0, rim.Attachment1 = inside, edge
	rim.Color = ColorSequence.new(Color3.fromRGB(255, 251, 234), trail.Color.Keypoints[1].Value)
	rim.Transparency, rim.WidthScale = edgeFade, trail.WidthScale
	rim.LightEmission, rim.LightInfluence, rim.FaceCamera = .83, 0, true
	rim.MinLength, rim.Parent = .035, blade
	effect.rim, effect.edge, effect.inside = rim, edge, inside
end

local function strikeTrail(effect, character, classId, combo, basic, cutting)
	local trail = effect.trail
	local rate = basic and math.clamp(character:GetAttribute("K0BasicAttackRate") or 1, 1, 2) or 1
	local finish = basic and combo == 3
	if effect.basic ~= basic or effect.rate ~= rate or effect.finish ~= finish then
		effect.basic, effect.rate, effect.finish = basic, rate, finish
		trail:Clear()
		if effect.rim then effect.rim:Clear() end
		trail.FaceCamera = not basic
		trail.Transparency = basic and bladeFade or effect.baseFade
		trail.WidthScale = basic and bladeWidth or effect.baseWidth
		if basic then
			trail.Lifetime = math.max(.068, (finish and .155 or classId == "dwarf" and .13 or .105) / rate)
		end
	end
	trail.Enabled = cutting
	local edgeOn = basic and cutting and not HeroVFX.isOtherHero(character)
	if edgeOn and not effect.rim then addEdge(effect, classId) end
	if effect.rim then
		if edgeOn and not effect.rim.Enabled then
			effect.rim:Clear()
			effect.rim.Lifetime = math.max(.05, trail.Lifetime * .64)
		end
		effect.rim.Enabled = edgeOn
	end
end

local function meleeEffect(model, joint, classId)
	local blade = classId == "knight" and model:FindFirstChild("SwordBlade") or joint.Part1
	if not blade or not blade:IsA("BasePart") then clearEffect(model); return nil end
	local previous = effects[model]
	if previous and previous.joint == joint and previous.blade == blade and previous.trail.Parent == blade then return previous end
	clearEffect(model)
	local bottom = blade:FindFirstChild("K0TrailBottom")
	if not bottom or not bottom:IsA("Attachment") then
		bottom = Instance.new("Attachment")
		bottom.Name = "K0TrailBottom"
		bottom.Position = classId == "knight" and Vector3.new(0, -blade.Size.Y / 2, 0) or Vector3.zero
		bottom.Parent = blade
	end
	local top = blade:FindFirstChild("K0TrailTop")
	if not top or not top:IsA("Attachment") then
		top = Instance.new("Attachment")
		top.Name = "K0TrailTop"
		local tip = blade:FindFirstChild("WeaponTip")
		top.Position = classId == "knight" and Vector3.new(0, blade.Size.Y / 2, 0)
			or (tip and tip:IsA("Attachment") and tip.Position or Vector3.new(0, 2.3, 0))
		top.Parent = blade
	end
	local trail = Instance.new("Trail")
	trail.Name = classId == "knight" and "K0SwordTrail" or "K0WeaponTrail"
	trail.Attachment0, trail.Attachment1 = bottom, top
	trail.Lifetime = classId == "dwarf" and 0.11 or 0.14
	trail.MinLength = .035
	trail.LightEmission = 0.6
	local colors = {
		knight = { Color3.fromRGB(255, 235, 171), Color3.fromRGB(114, 183, 255) },
		dwarf = { Color3.fromRGB(255, 221, 123), Color3.fromRGB(236, 123, 53) },
		mage = { Color3.fromRGB(225, 168, 255), Color3.fromRGB(103, 172, 255) },
	}
	local pair = colors[classId]
	trail.Color = ColorSequence.new(pair[1], pair[2])
	VFXStyle.trail(trail,'weapon')
	trail.Enabled = false
	trail.Parent = blade
	local effect = { joint = joint, blade = blade, trail = trail, baseColor = trail.Color, baseLife = trail.Lifetime, baseFade = trail.Transparency, baseWidth = trail.WidthScale }
	effects[model] = effect
	return effect
end

-- Restricted assets may be present in the place but fail to load for a
-- particular client. Show a lightweight local substitute while fetching and
-- keep it on failure; the TD mesh returns as soon as its fetch succeeds.
function Visual.setKnightMeshReady(model, kind, ready)
	local sword = kind == "sword"
	local mesh = model:FindFirstChild(sword and "SwordBlade" or "Shield")
	local grip = model:FindFirstChild(sword and "SwordGrip" or "ShieldGrip")
	if not mesh or not mesh:IsA("MeshPart") or not grip or not grip:IsA("BasePart") then return false end
	local name = sword and "K0LocalSwordFallback" or "K0LocalShieldFallback"
	local old = model:FindFirstChild(name)
	if ready then
		if old then old:Destroy() end
		mesh.LocalTransparencyModifier = 0
		return true
	end
	mesh.LocalTransparencyModifier = 1
	if old then return true end
	local folder = Instance.new("Folder"); folder.Name = name; folder.Parent = model
	local function part(partName, size, offset, color, material)
		local p = Instance.new("Part")
		p.Name, p.Size, p.Color, p.Material = partName, size, color, material
		p.CanCollide, p.CanTouch, p.CanQuery, p.Massless, p.CastShadow = false, false, false, true, false
		p.CFrame = grip.CFrame * offset
		p.Parent = folder
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1, weld.Parent = grip, p, p
	end
	local silver, blue, gold = Color3.fromRGB(194, 205, 218), Color3.fromRGB(38, 85, 165), Color3.fromRGB(217, 174, 73)
	if sword then
		part("Handle", Vector3.new(.22, .72, .22), CFrame.new(0, 0, 0), Color3.fromRGB(64, 48, 46), Enum.Material.SmoothPlastic)
		part("Guard", Vector3.new(.78, .14, .3), CFrame.new(0, .38, 0), gold, Enum.Material.Metal)
		part("Blade", Vector3.new(.38, 2.95, .16), CFrame.new(0, 1.91, 0), silver, Enum.Material.Metal)
		part("Edge", Vector3.new(.07, 2.80, .17), CFrame.new(.205, 1.91, 0), Color3.fromRGB(231, 237, 243), Enum.Material.Metal)
	else
		part("Rim", Vector3.new(1.89, 1.88, .18), CFrame.new(0, 0, -.24), silver, Enum.Material.Metal)
		part("Face", Vector3.new(1.63, 1.62, .12), CFrame.new(0, 0, -.38), blue, Enum.Material.SmoothPlastic)
		part("Emblem", Vector3.new(.34, .34, .08), CFrame.new(0, 0, -.48) * CFrame.Angles(0, 0, math.rad(45)), gold, Enum.Material.Metal)
	end
	return true
end

local function monitorKnightMeshes(character)
	if character:GetAttribute("K0ClassId") ~= "knight" then return end
	for _, model in ipairs(character:GetChildren()) do
		if model:IsA("Model") and classFor(model) == "knight" then
			local tracked = knightLoads[model]
			if not tracked then tracked = {}; knightLoads[model] = tracked end
			for _, kind in ipairs({ "sword", "shield" }) do
				local mesh = model:FindFirstChild(kind == "sword" and "SwordBlade" or "Shield")
				if mesh and mesh:IsA("MeshPart") and tracked[kind] ~= mesh and Visual.setKnightMeshReady(model, kind, false) then
					tracked[kind] = mesh
					local meshKind, expectedMesh = kind, mesh
					task.spawn(function()
						for attempt = 1, 3 do
							if tracked[meshKind] ~= expectedMesh or not expectedMesh:IsDescendantOf(model)
								or not model:IsDescendantOf(character) then return end
							local status, allLoaded = nil, true
							local ok = pcall(function()
								EquipmentAssets.preload(expectedMesh, function(id, result)
									if id == expectedMesh.MeshId then status = result end
									if result ~= Enum.AssetFetchStatus.Success then allLoaded = false end
								end)
							end)
							if ok and allLoaded and status == Enum.AssetFetchStatus.Success and tracked[meshKind] == expectedMesh
								and expectedMesh:IsDescendantOf(model) and model:IsDescendantOf(character) then
								Visual.setKnightMeshReady(model, meshKind, true)
								return
							end
							if attempt < 3 then task.wait(2 ^ attempt) end
						end
					end)
				end
			end
		end
	end
end

function Visual.samplePose(classId, phase, combo, attackKind, skillId)
	local spec = MELEE[classId]
	if not spec then return nil end
	if spec.bow then
		-- Idle is lowered; the raised arm and this grip pose combine into an
		-- upright bow while drawing and releasing.
		if phase == "Windup" or phase == "Active" then
			return CFrame.Angles(math.rad(-95), 0, 0)
		elseif phase == "Recovery" then
			return CFrame.Angles(math.rad(-88), 0, math.rad(4))
		end
		return CFrame.Angles(math.rad(-105), 0, math.rad(8))
	end
	if classId == "mage" and attackKind == "Arcane" then
		if phase == "Windup" or phase == "Active" then return CFrame.Angles(math.rad(-145), 0, 0) end
		if phase == "Recovery" then return CFrame.Angles(math.rad(-90), 0, 0) end
		return CFrame.new()
	end
	if classId == "knight" then
		-- Keep the blade extended while the shoulder sweeps it across the front.
		if phase == "Windup" or phase == "Active" then return CFrame.Angles(math.rad(-120), 0, 0) end
		if phase == "Recovery" then return CFrame.Angles(math.rad(-55), 0, 0) end
		-- Tilt the blade forward while standing without changing the TD grip.
		return CFrame.Angles(math.rad(-25), 0, 0)
	end
	if classId == "dwarf" and (skillId == "dwarf.common.throw" or skillId=="dwarf_braced_throw") then
		if phase == "Windup" then return CFrame.Angles(math.rad(-95), 0, math.rad(20)) end
		if phase == "Active" then return CFrame.Angles(math.rad(-135), 0, 0) end
		if phase == "Recovery" then return CFrame.Angles(math.rad(-85), 0, 0) end
	end
	if classId == "dwarf" then
		-- Raise the axe head overhead, then keep it pointed forward as the arm
		-- extends through the downward stroke.
		if phase == "Windup" then return CFrame.Angles(math.rad(-125), 0, math.rad(30)) end
		if phase == "Active" then return CFrame.Angles(math.rad(-150), 0, 0) end
		if phase == "Recovery" then return CFrame.Angles(math.rad(-120), 0, 0) end
		return CFrame.new()
	end
	if classId == "mage" then
		if phase == "Windup" then return CFrame.Angles(math.rad(-135), 0, 0) end
		if phase == "Active" then return CFrame.Angles(math.rad(-160), 0, math.rad(-30)) end
		if phase == "Recovery" then return CFrame.Angles(math.rad(-8), 0, 0) end
	end
	return CFrame.new()
end

local function armJoint(character, side, name)
	local joint = character:FindFirstChild(side .. name, true)
		or character:FindFirstChild(side .. " " .. name, true)
	if joint and (joint:IsA("Motor6D") or joint:IsA("AnimationConstraint")) then return joint end
	return nil
end

-- R15's two-segment arm can actually reach the drawn nock. The target follows
-- the source arrow through its local draw transform; R6 retains the pose fallback.
local function updateElfIK(character, mode, phase, dt, bowPose)
	local state = elfIK[character]
	local isElf = character:GetAttribute("K0ClassId") == "elf"
 local quiver=character:FindFirstChild("ElfQuiver",true)
 local quiverRoot=quiver and quiver:FindFirstChild("QuiverRoot")
 local quiverTarget=quiverRoot and quiverRoot:FindFirstChild("QuiverDrawSocket")
 local reachWeight=bowPose and quiverTarget and bowPose.quiverReachWeight or 0
 local isDrawing = isElf and mode~="Dead" and not character:GetAttribute("TLTDeathFalling") and character:GetAttribute("TLTEquippedWeapon")~=""
  and (bowPose and (bowPose.ikWeight>0 or reachWeight>0) or mode == "Attack" and not bowPose and (phase == "Windup" or phase == "Active"))
	if not isDrawing then
		if state and state.control.Parent then
			if bowPose then state.weight=0;state.control.Weight=0;state.control.Enabled=false;return false end
			-- Block and Dodge must not inherit the previous bow draw IK.
   if mode == "Block" or mode == "Dodge" or mode=="Dead" or character:GetAttribute("TLTDeathFalling") or not isElf then state.weight = 0; state.control.Weight = 0; state.control.Enabled = false; return false end
			if isElf then
				state.weight = math.max(0, state.weight - dt * 3.5)
				state.control.Weight = state.weight
				if state.weight > 0 then return true end
			end
			state.control.Enabled = false
		end
		return false
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local upper, hand = character:FindFirstChild("RightUpperArm"), character:FindFirstChild("RightHand")
	local arrow = character:FindFirstChild("NockedArrow", true)
	local stringPart = character:FindFirstChild("String", true)
	local arrowJoint = arrow and arrow:FindFirstChild("NockedArrowVisualJoint")
	local stringJoint = stringPart and stringPart:FindFirstChild("StringVisualJoint")
	if not humanoid or humanoid.RigType ~= Enum.HumanoidRigType.R15 or not upper or not hand
		or not arrow or not arrow:IsA("BasePart") or not arrowJoint or not arrowJoint:IsA("Motor6D")
		or not stringJoint or not stringJoint:IsA("Motor6D") then return false end
	if not state or state.arrow ~= arrow or not state.control.Parent then
		if state then
			if state.pole and state.pole.Parent then state.pole:Destroy() end
			if state.control.Parent then state.control:Destroy() end
			if state.target.Parent then state.target:Destroy() end
		end
		local target = Instance.new("Attachment")
		target.Name = "K0BowNockTarget"
		-- Compensate for the R15 arm's joint constraints so the hand itself
		-- reaches the string's middle height during the draw.
		target.Position = Vector3.new(.06,-.06,arrow.Size.Z*.5-.08)
		target.Parent = arrow
		local control = Instance.new("IKControl")
		control.Name = "K0BowDrawIK"
		control.Type = Enum.IKControlType.Position
		control.ChainRoot, control.EndEffector, control.Target = upper, hand, target
		control.SmoothTime, control.Weight = 0.04, 1
		local upperTorso=character:FindFirstChild("UpperTorso")
		if upperTorso then
			local pole=Instance.new("Attachment");pole.Name="K0BowElbowPole";pole.Position=Vector3.new(1.5,.35,.8);pole.Parent=upperTorso
			control.Pole=pole
		end
		control.Parent = humanoid
		state = { control = control, target = target, arrow = arrow, pole=control.Pole, weight = 1 }
		elfIK[character] = state
	end
 state.control.Target=reachWeight>0 and quiverTarget or state.target
 state.control.Type=reachWeight>0 and Enum.IKControlType.Transform or Enum.IKControlType.Position
 state.weight = reachWeight>0 and reachWeight or bowPose and bowPose.ikWeight or 1
	state.control.Weight,state.control.Enabled=state.weight,true
	return true
end

-- Keep the held weapon on its original hand; explicitly guide the free arm
-- to a contact point on the weapon on both R6 and R15 rigs.
local function clearBlockTarget(state)
 if state and state.target then state.target:Destroy();state.target=nil end
end

local function updateBlockGuard(character, classId, mode, now)
 local state=blockIK[character]
 local eligible=classId=="elf"or classId=="dwarf"or classId=="mage"
 local blocking=eligible and mode=="Block"and not character:GetAttribute("TLTDeathFalling")
  and character:GetAttribute("TLTEquippedWeapon")~=""
 local model
 if blocking then for _,child in character:GetChildren()do
  if child:IsA("Model")and classFor(child)==classId and child:FindFirstChild("WeaponGrip")then model=child;break end
 end end
 if state and (state.classId~=classId or state.model.Parent~=character or (blocking and state.model~=model)
  or mode=="Dead"or character:GetAttribute("TLTDeathFalling"))then
  clearBlockTarget(state);blockIK[character]=nil;state=nil
 end
 if blocking and model then
  local solved=state and state.blocking and state.solution or BlockMotion.solve(character,classId,model)
  if solved then
   if not state or not state.blocking then
    clearBlockTarget(state)
    local entry={}
    for joint in solved.joints do entry[joint]=joint.Transform end
    state={classId=classId,model=model,began=now,entry=entry,entryWeapon=solved.weaponJoint.Transform}
    blockIK[character]=state
   end
   state.blocking=true;state.solution=solved;state.target=solved.target;state.now=now
   return state
  end
 end
 if state and state.blocking then
  clearBlockTarget(state);state.blocking=false;state.released=now
  state.from=state.last or state.entry;state.fromWeapon=state.lastWeapon or state.entryWeapon
 end
 if state and now-state.released>=.18 then blockIK[character]=nil;state=nil end
 return state
end

local function blockBlend(age)
 local u=math.clamp(age/.18,0,1)
 return u*u*u*(10+u*(-15+6*u))
end

local function applyBlockArms(state, now)
 if not state then return end
 local weight=blockBlend(now-(state.blocking and state.began or state.released))
 state.last={}
 for joint,target in state.solution.joints do
  if joint.Parent then
   local pose
   if state.blocking then pose=state.entry[joint]:Lerp(target,weight)
   else pose=state.from[joint]:Lerp(joint.Transform,weight)end
   joint.Transform=pose;state.last[joint]=pose
   armPoses[joint]={pose=pose,returning=0}
  end
 end
end

-- Rapid Fire redraws between server-confirmed shots. No local timer can
-- generate a projectile or damage; it only changes the bow/hand pose.
function Visual.bowPhase(character, phase, clockTime)
	if phase ~= "Active" or character:GetAttribute("K0SkillId") ~= "elf.common.rapid" then return phase end
	local count = character:GetAttribute("K0RapidShotCount") or 0
	local releasedAt = character:GetAttribute("K0RapidShotAt")
	if count >= 3 then return "Active" end
	if type(releasedAt) ~= "number" then return "Windup" end
	return clockTime - releasedAt < 0.07 and "Active" or "Windup"
end

-- The shared server start timestamp gives every observer one complete turn.
function Visual.overheadSpinAngle(startedAt, now)
	if type(startedAt) ~= "number" then return 0 end
	return 2 * math.pi * math.clamp((now - startedAt) / overheadSmash.windup, 0, 1)
end

-- AttackFacing locks the accepted direction immediately. Carry the previous
-- running heading on the visual joint for just the start of a ranged windup.
local function easeCastTurn(character,mode,skillId,motion,now)
 local root=character:FindFirstChild("HumanoidRootPart")
 if not root then return end
 local turn=castTurns[character]
 if mode=="Idle" then
  turn=turn or {}
  turn.active=false
  turn.yaw=nil
  turn.look=root.CFrame.LookVector
  turn.at=now
  castTurns[character]=turn
  return
 end
 local windup=castWindups[skillId]
 local started=character:GetAttribute("K0AttackStartedAt")
 if mode~="Attack" or not windup or not turn or not motion or type(started)~="number"
  or math.abs(started-turn.at)>.12 then
  castTurns[character]=nil
  return
 end
 local u=math.clamp((now-started)/math.min(.16,windup*.58),0,1)
 if u>=1 then
  castTurns[character]=nil
  if turn.active then motion.root=CFrame.identity end
  return
 end
 -- The local facing controller can run later in this same PreSimulation.
 -- Resolve both against its accepted heading on the very first frame.
 local player=Players.LocalPlayer
 local direction=player and character==player.Character and AttackFacing.direction(character)
 local facing=direction and CFrame.lookAt(Vector3.zero,direction) or root.CFrame
 local look=facing:VectorToObjectSpace(turn.look)
 local yaw=math.atan2(-look.X,-look.Z)
 -- A replicated heading can drift across the +/-pi seam during a reversal.
 -- Stay on the same arc before scaling the angle by the remaining windup.
 if turn.yaw then yaw=turn.yaw+(yaw-turn.yaw+math.pi)%(2*math.pi)-math.pi end
 turn.yaw=yaw
 if turn.active or math.abs(yaw)>.025 then
  turn.active=true
  motion.root=CFrame.Angles(0,yaw*(1-u*u*(3-2*u)),0)
 end
end

-- Avatar arms are presentation-only. PreSimulation runs after animation
-- evaluation for both classic Motor6D and modern AnimationConstraint rigs.
function Visual.renderArms(character, dt, now)
	now = HitStop.sample(character, now or Workspace:GetServerTimeNow())
	local classId = character:GetAttribute("K0ClassId")
	local mode = character:GetAttribute("K0State")
	local phase = character:GetAttribute("K0AttackPhase")
	local kind = character:GetAttribute("K0AttackKind")
	local skillId = character:GetAttribute("K0SkillId")
	local motion = AdvancedMotion.forCharacter(character, now or Workspace:GetServerTimeNow())
		or MeleeMotion.forCharacter(character, now or Workspace:GetServerTimeNow())
		or ShieldBashMotion.forCharacter(character, now or Workspace:GetServerTimeNow())
	local bowPose=BowMotion.forCharacter(character,now or Workspace:GetServerTimeNow())
	local magePose=character and MageMotion.forCharacter(character,now or Workspace:GetServerTimeNow())
	motion=motion or bowPose or magePose
 if classId=="elf" or classId=="mage" then easeCastTurn(character,mode,skillId,motion,now) end
 if classId == "elf" then phase = Visual.bowPhase(character, phase, now or Workspace:GetServerTimeNow()) end
	local plant, locomotion
	local right, left, rightElbow, torso, rightHipPose, rightKneePose, leftHipPose, leftKneePose
	local elapsed = type(dt) == "number" and dt == dt and dt > 0 and dt < math.huge and math.min(dt, 0.1) or 1 / 60
	local usesIK = updateElfIK(character, mode, phase, elapsed,bowPose)
	local blockState = updateBlockGuard(character, classId, mode, now)
 -- Release blends against this frame's authored action, never the previous
 -- guard frame. This keeps exit timing independent of observer frame rate.
 if blockState and not blockState.blocking then
  for joint in blockState.solution.joints do armPoses[joint]=nil;joint.Transform=CFrame.identity end
 end
	local rolling = mode == "Dodge" and character:GetAttribute("K0DodgeKind") == "SideRoll"
	local sideDive
	if rolling then
		local began = character:GetAttribute("K0DodgeStartedAt")
		sideDive = SideDiveMotion.sample(type(began) == "number" and (now or Workspace:GetServerTimeNow()) - began or 0,
			Config.Dodge.sideRoll.moveDuration, character:GetAttribute("K0DodgeSide"))
	end
	if mode == "Dead" or character:GetAttribute("TLTDeathFalling") then
		left=CFrame.Angles(math.rad(20),0,math.rad(12));right=CFrame.Angles(math.rad(15),0,math.rad(-12))
	elseif mode == "Dodge" then
		-- Alternate on accepted server dodges so observers see the same foot.
		local seq = character:GetAttribute("K0DodgeSeq")
		local leftStep = type(seq) == "number" and seq > 0 and seq % 2 == 0
		local hip, knee = CFrame.Angles(math.rad(-42), 0, 0), CFrame.Angles(math.rad(15), 0, 0)
		if leftStep then leftHipPose, leftKneePose = hip, knee else rightHipPose, rightKneePose = hip, knee end
		if sideDive then
			right, left, rightElbow, torso = sideDive.right, sideDive.left, sideDive.elbow, CFrame.identity
			rightHipPose, leftHipPose = sideDive.hip, sideDive.hip
			rightKneePose, leftKneePose = sideDive.knee, sideDive.knee
		end
	elseif classId == "knight" and mode == "Block" then
		left = CFrame.Angles(0, math.rad(-75), 0) * CFrame.Angles(math.rad(110), 0, 0)
	elseif mode == "Block" then
  -- Each held weapon supplies its own two-handed guard at the end of this
  -- frame, after the torso and ordinary animation layers have been evaluated.
	elseif mode == "Attack" and (phase == "Windup" or phase == "Active" or phase == "Recovery") then
		if classId == "elf" then
			if phase == "Windup" then
				left = CFrame.Angles(math.rad(95), 0, math.rad(10))
				right = CFrame.Angles(math.rad(65), math.rad(32), math.rad(-18))
				rightElbow = CFrame.Angles(math.rad(skillId == "elf.common.aimed" and -75 or skillId == "elf.common.rapid" and -50 or -65), 0, 0)
				if skillId == "elf.common.multi" then torso = CFrame.Angles(0, math.rad(-12), 0) end
			elseif phase == "Active" then
				left = CFrame.Angles(math.rad(95), 0, math.rad(10))
				right = CFrame.Angles(math.rad(60), math.rad(12), math.rad(-23))
				rightElbow = CFrame.Angles(math.rad(-20), 0, 0)
			else
				left = CFrame.Angles(math.rad(48), 0, math.rad(7))
			end
		elseif classId == "mage" and kind == "Arcane" then
			local windup = phase == "Windup"
			local active = phase == "Active"
			if skillId == "mage.common.water_ball" then
				right = CFrame.Angles(math.rad(windup and 45 or active and 85 or 45), math.rad(windup and -20 or 0), math.rad(-10))
				left = CFrame.Angles(math.rad(windup and 55 or active and 70 or 25), math.rad(15), math.rad(15))
			elseif skillId == "mage.common.gravity" or skillId=="mage_tidal_ring" or skillId=="mage_arcane_ward" then
				right = CFrame.Angles(math.rad(windup and 110 or active and 90 or 45), math.rad(-10), math.rad(-20))
				left = CFrame.Angles(math.rad(windup and 100 or active and 85 or 25), math.rad(15), math.rad(20))
				torso = CFrame.Angles(math.rad(active and -8 or 5), 0, 0)
			else
				right = CFrame.Angles(math.rad(windup and 40 or active and 85 or 35), 0, math.rad(-8))
			end
		elseif classId == "knight" and character:GetAttribute("K0SkillId") == "knight.common.whirlwind" then
			right = CFrame.Angles(math.rad(90), math.rad(phase == "Windup" and 80 or phase == "Active" and -80 or 0), 0)
			local startedAt = character:GetAttribute("K0SkillStartedAt")
			local progress = type(startedAt) == "number" and math.clamp((now - startedAt - 0.25) / 0.18, 0, 1) or 0.5
			torso = CFrame.Angles(0, phase == "Active" and -2 * math.pi * progress or math.rad(phase == "Windup" and 45 or 0), 0)
		elseif classId == "knight" and character:GetAttribute("K0SkillId") == "knight.common.provoke" then
			local pitch = phase == "Windup" and 95 or phase == "Active" and 150 or 75
			left = CFrame.Angles(0, math.rad(-75), 0) * CFrame.Angles(math.rad(pitch), 0, 0)
			right = CFrame.Angles(math.rad(phase == "Windup" and 50 or phase == "Active" and 85 or 35), 0, math.rad(-15))
  elseif classId=='knight' and shieldSkills[skillId] then
   local windup,active=phase=='Windup',phase=='Active'
   left=CFrame.new(-.12,active and .12 or .2,active and -1.35 or windup and .35 or -.35)
    *CFrame.Angles(0,math.rad(windup and -120 or active and -45 or -65),0)
    *CFrame.Angles(math.rad(windup and 65 or active and 150 or 100),0,math.rad(active and -10 or 8))
   right=CFrame.Angles(math.rad(active and 95 or 45),math.rad(windup and 35 or active and -45 or 0),math.rad(-20))
   torso=CFrame.new(0,0,active and -.45 or windup and .2 or -.12)
    *CFrame.Angles(math.rad(active and -25 or windup and 14 or -6),math.rad(windup and -35 or active and 28 or 6),0)
   leftHipPose=CFrame.Angles(math.rad(active and -32 or 12),0,0)
   rightHipPose=CFrame.Angles(math.rad(active and 18 or -12),0,0)
  elseif skillId=='knight_driving_thrust' then
   local windup,active=phase=='Windup',phase=='Active'
   right=CFrame.new(0,0,active and -.75 or 0)*CFrame.Angles(math.rad(active and 85 or 55),math.rad(windup and 30 or 0),0)
   torso=CFrame.Angles(math.rad(active and -12 or 5),0,0)
  elseif skillId=='knight_crescent_cut' or skillId=='dwarf_low_sweep' or skillId=='dwarf_hooking_chop' then
   local low=skillId=='dwarf_low_sweep'
   right=CFrame.Angles(math.rad(low and 35 or 70),math.rad(phase=='Windup' and 65 or phase=='Active' and -65 or 0),0)
   torso=CFrame.Angles(math.rad(low and -15 or 0),math.rad(phase=='Active' and -18 or 10),0)
		elseif classId == "knight" then
			local side = character:GetAttribute("K0Combo") == 2 and -1 or 1
			local pitch = phase == "Windup" and 60 or phase == "Active" and 60 or 20
			local yaw = phase == "Windup" and 60 * side or phase == "Active" and -60 * side or 0
			right = CFrame.Angles(0, math.rad(yaw), 0) * CFrame.Angles(math.rad(pitch), 0, 0)
		elseif classId == "dwarf" and (skillId == "dwarf.common.throw" or skillId=="dwarf_braced_throw") then
			local pitch = phase == "Windup" and 145 or phase == "Active" and 78 or 40
			right = CFrame.Angles(math.rad(pitch), math.rad(phase == "Windup" and -25 or 0), 0)
			rightElbow = CFrame.Angles(math.rad(phase == "Windup" and -45 or 0), 0, 0)
			left = CFrame.Angles(math.rad(phase == "Windup" and 35 or 50), 0, math.rad(15))
		elseif classId == "dwarf" and skillId == "dwarf.common.overhead" and phase == "Windup" then
			local angle = Visual.overheadSpinAngle(character:GetAttribute("K0SkillStartedAt"), now)
			right = CFrame.Angles(0, angle, 0) * CFrame.Angles(math.rad(135), 0, 0)
			rightElbow = CFrame.Angles(math.rad(-15), 0, 0)
			left = CFrame.Angles(math.rad(45), 0, math.rad(18))
		elseif classId == "dwarf" then
			local pitch = phase == "Windup" and 165 or phase == "Active" and 75 or 65
			if skillId == "dwarf.common.ground" then
				left = CFrame.Angles(math.rad(phase == "Windup" and 115 or phase == "Active" and 50 or 25), 0, math.rad(20))
				local hipAngle = phase == "Windup" and -30 or phase == "Active" and 20 or 10
				rightHipPose, leftHipPose = CFrame.Angles(math.rad(hipAngle), 0, 0), CFrame.Angles(math.rad(hipAngle), 0, 0)
				rightKneePose, leftKneePose = CFrame.Angles(math.rad(phase == "Windup" and 35 or 15), 0, 0), CFrame.Angles(math.rad(phase == "Windup" and 35 or 15), 0, 0)
			end
			right = CFrame.Angles(math.rad(pitch), 0, 0)
			-- The reference raises a bent arm, straightens it into the blow,
			-- and keeps the axe forward during the follow-through.
			rightElbow = CFrame.Angles(math.rad(phase == "Windup" and -25 or 0), 0, 0)
			torso = CFrame.Angles(math.rad(phase == "Windup" and 5 or phase == "Active" and -10 or -8), 0, 0)
		elseif classId == "mage" then
			local pitch = phase == "Windup" and 97 or phase == "Active" and 69 or 20
			local yaw = phase == "Windup" and -30 or phase == "Active" and 45 or 0
			right = CFrame.Angles(0, math.rad(yaw), 0) * CFrame.Angles(math.rad(pitch), 0, 0)
		end
	end
	if motion then
        local began = character:GetAttribute("K0AttackStartedAt")
        if mode == "Attack" and not motion.offhand and type(began) == "number" and (classId == "knight" or classId == "dwarf") then
            local rate = not skillId and character:GetAttribute("K0BasicAttackRate") or 1
            WeightShift.apply(motion, classId, skillId, character:GetAttribute("K0Combo"), (now-began)*rate)
        end
		right, left, rightElbow, torso = motion.right, motion.left, motion.elbow, motion.torso
        local plan = mode=="Attack" and Preparation.byId[skillId]
        if plan and type(began)=="number" then
            torso,left = Preparation.pose(plan,now-began,torso,left)
        end
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.RigType == Enum.HumanoidRigType.R6 and motion.r6FollowAcross then
			right = CFrame.Angles(0, math.rad(20) * motion.r6FollowAcross, 0) * right
		end
		-- Walking attacks keep the Animator's footfalls. The planted weight
		-- shift is only appropriate while standing on the ground.
		locomotion = humanoid and (humanoid.MoveDirection.Magnitude >= .1 or humanoid.FloorMaterial == Enum.Material.Air)
		if not locomotion then
			rightHipPose, leftHipPose = motion.rightHip, motion.leftHip
			rightKneePose, leftKneePose = motion.rightKnee, motion.leftKnee
			if mode == "Attack" and kind == "Basic" and not skillId and type(began) == "number" and not motion.root then
				local rate = character:GetAttribute("K0BasicAttackRate") or 1
				plant = WeightShift.plant(classId, character:GetAttribute("K0Combo"), (now-began)*rate)
				if plant and character:FindFirstChild("LowerTorso") then
					motion.root = CFrame.new(0, -plant.drop, -plant.advance)
				end
			end
		end
	end
 local hurtPose = HitFeedback.bodyPose(character, now or Workspace:GetServerTimeNow())
 if hurtPose then torso = (torso or CFrame.identity) * hurtPose end
	local function apply(joint, target)
		if not joint then return end
		local previous = armPoses[joint]
		if not target and not previous then return end
		local pose = previous and previous.pose or CFrame.new()
		local returning = target == nil and ((previous and previous.returning or 0) + elapsed) or 0
		local speed = classId == "elf" and (phase == "Active" and 30 or phase == "Recovery" and 9 or 12) or 24
		-- The authored curve already supplies acceleration/deceleration. A second
		-- frame-rate-dependent filter would delay the visible strike after the hit.
		pose = (motion or rolling) and target or pose:Lerp(target or CFrame.new(), math.clamp(elapsed * speed, 0, 1))
		if not target and returning >= 0.25 then
			joint.Transform = CFrame.identity
			armPoses[joint] = nil
			return
		end
		joint.Transform = pose
		-- Motor6D and AnimationConstraint can normalize the assigned rotation.
		-- Track the actual stored value so releaseLeg recognizes our own pose.
		armPoses[joint] = { pose = joint.Transform, returning = returning }
	end
	local leftShoulder = armJoint(character, "Left", "Shoulder")
	if left and leftShoulder and (motion or rolling or (mode == "Block" and classId ~= "knight")) then
		local basis = leftShoulder.C0.Rotation
		left = basis:Inverse() * left * basis
	end
	apply(leftShoulder, left)
	-- Animate the root joint, not the physics root: every observer sees the hop
	-- while the authoritative hit position and collision remain on the ground.
	local lowerTorso = character:FindFirstChild("LowerTorso")
	local rootPart = character:FindFirstChild("HumanoidRootPart")
	local rootJoint = lowerTorso and lowerTorso:FindFirstChild("Root") or (rootPart and rootPart:FindFirstChild("RootJoint"))
	if rootJoint and (rootJoint:IsA("Motor6D") or rootJoint:IsA("AnimationConstraint")) then
		if motion and motion.root and lowerTorso then
			local basis = rootJoint.C0.Rotation
			rootJoint.Transform = basis:Inverse() * motion.root * basis
			armPoses[rootJoint] = { pose = rootJoint.Transform, returning = 0 }
			groundSlamJoints[rootJoint] = true
		elseif rolling then
			-- Roll the visual rig, leaving the authoritative physics root upright.
			local basis = rootJoint.C0.Rotation
			local pose = basis:Inverse() * sideDive.root * basis
			rootJoint.Transform = pose
			armPoses[rootJoint] = { pose = pose, returning = 0 }
			groundSlamJoints[rootJoint] = true
		elseif groundSlamJoints[rootJoint] then
			apply(rootJoint, nil)
			if not armPoses[rootJoint] then groundSlamJoints[rootJoint] = nil end
		end
	end
	local waist = character:FindFirstChild("Waist", true)
	if waist and (waist:IsA("Motor6D") or waist:IsA("AnimationConstraint")) then
		apply(waist, torso)
	else
		local root = character:FindFirstChild("HumanoidRootPart")
		local rootJoint = root and root:FindFirstChild("RootJoint")
		if rootJoint and rootJoint:IsA("Motor6D") then
			local rootPose = hurtPose and torso or motion and torso or classId == "knight" and (skillId == "knight.common.whirlwind" or skillId == "knight.common.bash") and torso or nil
			if motion and motion.root and rootPose then rootPose=motion.root*rootPose end
			if (motion or hurtPose) and rootPose then
				local basis = rootJoint.C0.Rotation
				rootPose = basis:Inverse() * rootPose * basis
			end
			if not rolling then apply(rootJoint, rootPose) end
		end
	end
	local function releaseLeg(joint)
		local previous = armPoses[joint]
		if not previous then return end
		-- The Animator may already have written a stride this frame. Remove
		-- only an untouched procedural pose when locomotion takes over.
		if joint.Transform == previous.pose then joint.Transform = CFrame.identity end
		armPoses[joint] = nil
	end
	local function applyLeg(side, pose, kneePose)
		local hip, knee = armJoint(character, side, "Hip"), armJoint(character, side, "Knee")
		local ankle = knee and armJoint(character, side, "Ankle")
		if locomotion and not pose then
			releaseLeg(hip)
			releaseLeg(knee)
			releaseLeg(ankle)
			return
		end
		local anklePose
		if plant and hip then
			local left = side == "Left"
			if knee and ankle then
				local upper = (knee.C0.Position - hip.C1.Position).Magnitude
				local lower = (ankle.C0.Position - knee.C1.Position).Magnitude
				if upper > .01 and lower > .01 then
					pose, kneePose, anklePose = WeightShift.leg(plant, left, upper, lower)
				end
			elseif not lowerTorso and torso then
				-- R6 has no waist. Keep the legs upright under a twisting chest.
				local step = left and plant.reach or -.16*plant.stance
				pose = CFrame.identity:Lerp(torso.Rotation:Inverse(), plant.stance) * CFrame.Angles(step*.5, 0, (left and -.1 or .1)*plant.stance)
			end
		end
		if hip and pose then
			local basis = hip.C0.Rotation
			pose = basis:Inverse() * pose * basis
		end
		apply(hip, pose)
		apply(knee, kneePose)
		apply(ankle, anklePose)
	end
	applyLeg("Right", rightHipPose, rightKneePose)
	applyLeg("Left", leftHipPose, leftKneePose)
	local rightShoulder, elbow = armJoint(character, "Right", "Shoulder"), armJoint(character, "Right", "Elbow")
	apply(armJoint(character, "Right", "Wrist"), motion and motion.wrist)
	apply(armJoint(character, "Left", "Elbow"), sideDive and sideDive.elbow or motion and motion.leftElbow)
	local neck = character:FindFirstChild("Neck", true)
	if neck and (neck:IsA("Motor6D") or neck:IsA("AnimationConstraint")) then
		local neckPose = sideDive and sideDive.neck or motion and motion.neck
		if neckPose then
			local basis = neck.C0.Rotation
			neckPose = basis:Inverse() * neckPose * basis
		end
		apply(neck, neckPose)
	end
	if right and rightShoulder and (motion or rolling or classId == "knight" or classId == "dwarf" or (classId == "mage" and kind ~= "Arcane") or (mode == "Block" and classId ~= "knight")) then
		-- Classic R6 shoulders use a different joint basis from R15. Express
		-- these strokes in torso axes so both rigs travel the same way.
		local basis = rightShoulder.C0.Rotation
		right = basis:Inverse() * right * basis
	end
	if usesIK then
		if rightShoulder then armPoses[rightShoulder] = nil end
		if elbow then armPoses[elbow] = nil end
	else
		apply(rightShoulder, right)
		apply(elbow, rightElbow)
	end
 if blockState and blockState.blocking then
  -- Use this frame's torso, including any accepted hit reaction.
  local solved=BlockMotion.solve(character,classId,blockState.model)
  if solved then blockState.solution=solved;blockState.target=solved.target end
 end
 applyBlockArms(blockState,now)
 return bowPose or magePose or motion
end

local function finite(value)
	return type(value) == "number" and value == value and math.abs(value) < 10000000
end

-- The entire shot is one server-published string to prevent combining two
-- replicated attribute updates. Nothing here sends targets or damage upstream.
local function decodeShot(payload)
	if type(payload) ~= "string" or #payload > 256 then return nil end
	local fields = string.split(payload, "|")
	if #fields ~= 7 then return nil end
	local values = {}
	for index, field in ipairs(fields) do
		values[index] = tonumber(field)
		if not finite(values[index]) then return nil end
	end
	if values[1] < 1 or values[1] % 1 ~= 0 then return nil end
	local first = Vector3.new(values[2], values[3], values[4])
	local last = Vector3.new(values[5], values[6], values[7])
	local length = (last - first).Magnitude
	if length < 0.05 or length > 55.1 then return nil end
	return first, last
end

local function arrowPart(model, name, size, color, material)
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = material
	part.Transparency = 0
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Parent = model
	return part
end

local function emitArrow(character, first, last, payload, showImpact)
	-- Keep presentation bounded even if a spectator observes many characters.
	if #arrows >= 32 then
		table.remove(arrows, 1).model:Destroy()
	end
	local model = Instance.new("Model")
	model.Name = "K0VisualArrow"
	local shaft = arrowPart(model, "Shaft", Vector3.new(0.10, 0.10, 1.6), Color3.fromRGB(133, 86, 46), Enum.Material.Wood)
	local tip = arrowPart(model, "Arrowhead", Vector3.new(0.20, 0.20, 0.35), Color3.fromRGB(220, 226, 232), Enum.Material.Metal)
	local feather = arrowPart(model, "Fletching", Vector3.new(0.27, 0.06, 0.35), Color3.fromRGB(234, 234, 213), Enum.Material.SmoothPlastic)
	local source=character:FindFirstChild("NockedArrow",true)
	local sourceLength=0
	if source and source:IsA("MeshPart") then
		shaft:Destroy();shaft=source:Clone();shaft.Name="Shaft"
		for _,child in ipairs(shaft:GetChildren()) do if not child:IsA("SurfaceAppearance") then child:Destroy() end end
		shaft.Anchored=true;shaft.CanCollide=false;shaft.CanTouch=false;shaft.CanQuery=false
		shaft.Transparency=0;shaft.LocalTransparencyModifier=0;shaft.Parent=model
		tip.Transparency,feather.Transparency=1,1;sourceLength=shaft.Size.Z
	end
	local skillId=character:GetAttribute("K0SkillId")
 local width=skillId=="elf.common.aimed" and .17 or skillId=="elf.common.rapid" and .085 or .12
 local tipTrail = Instance.new("Attachment"); tipTrail.Position = Vector3.new(-width, 0, 0); tipTrail.Parent = shaft
 local tailTrail = Instance.new("Attachment"); tailTrail.Position = Vector3.new(width, 0, 0); tailTrail.Parent = shaft
	local trail = Instance.new("Trail")
	trail.Name = "ArrowFlightWake"
	trail.Attachment0, trail.Attachment1 = tipTrail, tailTrail
	trail.Color = ColorSequence.new(skillId=="elf.common.aimed" and Color3.fromRGB(242,246,177)
  or skillId=="elf.common.multi" and Color3.fromRGB(115,220,204) or Color3.fromRGB(170,255,178), VFXPalette.colors.arrow)
	VFXStyle.trail(trail,"arrow")
	trail.Lifetime, trail.LightEmission = skillId=="elf.common.aimed" and .14 or .09, .45
	trail.Parent = shaft
	local pose = CFrame.lookAt(first, last)
	shaft.CFrame = pose*CFrame.new(0,0,sourceLength*.5)
	tip.CFrame = pose * CFrame.new(0, 0, -0.93)
	feather.CFrame = pose * CFrame.new(0, 0, 0.70)
	model.Parent = workspace
	local distance = (last - first).Magnitude
	local arrow = { model = model, shaft = shaft, tip = tip, feather = feather, character = character,
		owner = Players:GetPlayerFromCharacter(character), payload = payload, showImpact = showImpact ~= false,
		first = first, direction = (last - first).Unit, distance = distance, elapsed = 0,
		duration = math.clamp(distance / 100, 0.12, 0.55) }
	arrow.sourceLength=sourceLength
	table.insert(arrows, arrow)
	return arrow
end

local function impact(position, color)
	local part = arrowPart(workspace, "K0VisualImpact", Vector3.one * .32, color, Enum.Material.Neon)
	part.Shape, part.Position = Enum.PartType.Ball, position
	local tween = TweenService:Create(part, TweenInfo.new(.12), { Size = Vector3.one * .86, Transparency = 1 })
	tween:Play()
	task.delay(.15, function() part:Destroy() end)
end

local function areaPulse(character, position, color, radius)
	local part = arrowPart(workspace, "K0SkillArea", Vector3.new(0.15, 0.5, 0.5), color, Enum.Material.Neon)
	part.Shape = Enum.PartType.Cylinder
	-- HeroVFX draws the edge and impact. Keep only a faint wash underfoot.
	part.CFrame = CFrame.new(Geometry.floor(position,character,.07)) * CFrame.Angles(0, 0, math.rad(90))
	part.Transparency = HeroVFX.isOtherHero(character) and .97 or .91
	TweenService:Create(part, TweenInfo.new(0.35), { Size = Vector3.new(0.15, radius * 2, radius * 2), Transparency = 1 }):Play()
	task.delay(0.4, function() part:Destroy() end)
end

local bashEffects={}
local function shieldBashPulse(root)
	for i=#bashEffects,1,-1 do if not bashEffects[i].Parent then table.remove(bashEffects,i) end end
	if #bashEffects>=12 then table.remove(bashEffects,1):Destroy() end
	local holder=Instance.new("Folder");holder.Name="K0ShieldBashPulse";holder.Parent=workspace
	table.insert(bashEffects,holder)
	local center=root.CFrame*CFrame.new(-.5,.2,-2.6)
	for layer=1,2 do
		for i=1,12 do
			local angle=i*math.pi/6
			local p=arrowPart(holder,"ShieldShockwave",Vector3.new(.1,.5,.12),layer==1 and Color3.fromRGB(100,208,255) or Color3.fromRGB(255,238,176),Enum.Material.Neon)
			local x,y=math.cos(angle),math.sin(angle)
			p.CFrame=center*CFrame.new(x*.8,y*.8,0)*CFrame.Angles(0,0,angle-math.pi/2)
			p.Transparency=.22+layer*.12
			TweenService:Create(p,TweenInfo.new(.32+layer*.06,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),{CFrame=center*CFrame.new(x*(2.4+layer*.3),y*(2.4+layer*.3),-layer*.45)*CFrame.Angles(0,0,angle-math.pi/2),Size=Vector3.new(.08,1.3,.1),Transparency=1}):Play()
		end
	end
	for i=1,6 do
		local p=arrowPart(holder,"ShieldSpark",Vector3.new(.09,.09,.7),Color3.fromRGB(227,250,255),Enum.Material.Neon)
		p.CFrame=center*CFrame.new((i-3.5)*.23,(i%2)*.4,0)
		TweenService:Create(p,TweenInfo.new(.28),{CFrame=p.CFrame*CFrame.new((i-3.5)*.3,.2,-1.4),Transparency=1}):Play()
	end
	task.delay(.55,function() holder:Destroy() end)
end

local function advanceArrows(dt)
	local elapsed = type(dt) == "number" and dt == dt and dt > 0 and dt < math.huge and math.min(dt, 0.1) or 1 / 60
	for index = #arrows, 1, -1 do
		local arrow = arrows[index]
		if not arrow.character:IsDescendantOf(workspace) or not arrow.model.Parent
			or arrow.character:GetAttribute("K0ClassId") ~= "elf"
			or (arrow.owner and arrow.owner.Character ~= arrow.character) then
			arrow.model:Destroy()
			table.remove(arrows, index)
		else
			arrow.elapsed = arrow.elapsed + elapsed
			local progress = math.min(1, arrow.elapsed / arrow.duration)
			local position = arrow.first + arrow.direction * arrow.distance * progress
			local pose = CFrame.lookAt(position, position + arrow.direction)
			arrow.shaft.CFrame = pose*CFrame.new(0,0,(arrow.sourceLength or 0)*.5)
			arrow.tip.CFrame = pose * CFrame.new(0, 0, -0.93)
			arrow.feather.CFrame = pose * CFrame.new(0, 0, 0.70)
			if arrow.elapsed >= arrow.duration then
				if arrow.showImpact then impact(arrow.first + arrow.direction * arrow.distance, Color3.fromRGB(196, 255, 178)) end
				arrow.model:Destroy()
				table.remove(arrows, index)
			end
		end
	end
end

local function weaponOrigin(character, snapshotOrigin, endpoint, wantedClass)
	for _, model in ipairs(character:GetChildren()) do
		if model:IsA("Model") and classFor(model) == wantedClass then
			local grip = model:FindFirstChild("WeaponGrip")
			local tip = grip and grip:FindFirstChild("WeaponTip")
			local nocked = model:FindFirstChild("NockedArrow")
			local position
			if tip and tip:IsA("Attachment") and grip:IsA("BasePart") then
				position = tip.WorldPosition
			elseif nocked and nocked:IsA("BasePart") then
				position = nocked.Position
			elseif grip and grip:IsA("BasePart") then
				position = grip.Position
			end
			if position and finite(position.X) and finite(position.Y) and finite(position.Z)
				and (position - snapshotOrigin).Magnitude <= 8 and (position - endpoint).Magnitude >= 0.05
				and (endpoint - snapshotOrigin):Dot(endpoint - position) > 0 then
    -- All ranged visuals share the server's horizontal ray, including small
    -- socket offsets. Keep launch height so arrows/spells still leave at the
    -- weapon's height without acquiring a sideways flight component.
    if wantedClass=="elf" or wantedClass=="mage" then
     local shot=endpoint-snapshotOrigin;local flat=Vector3.new(shot.X,0,shot.Z)
     if flat.Magnitude>.05 then
      local direction=flat.Unit
      local onRay=snapshotOrigin+direction*math.clamp((position-snapshotOrigin):Dot(direction),0,math.max(0,flat.Magnitude-.05))
      return Vector3.new(onRay.X,position.Y,onRay.Z)
     end
    end
				return position
			end
		end
	end
	-- Missing or late weapon replication never changes the server shot.
	return snapshotOrigin
end

local function consumeArrow(character)
	local payload = character:GetAttribute("K0ArrowVisual")
	if payload == nil or seenShots[character] == payload then return end
	seenShots[character] = payload
	local first, last = decodeShot(payload)
	if first then
  local muzzle=weaponOrigin(character,first,last,"elf")
  emitArrow(character,muzzle,last,payload)
  local id=character:GetAttribute("K0SkillId")
  if commonDefinitions[id]then HeroVFX.skill(character,id,muzzle,last,1,id=="elf.common.multi"and{last}or nil)end
 end
end

local function consumeMultiShot(character)
	local payload = character:GetAttribute("K0MultiShotVisual")
	if type(payload) ~= "string" or #payload > 256 or seenMultiShots[character] == payload then return end
	seenMultiShots[character] = payload
	local fields = string.split(payload, "|")
	if #fields < 7 or #fields > 16 or (#fields - 4) % 3 ~= 0 then return end
	local values = {}
	for index, field in ipairs(fields) do
		values[index] = tonumber(field)
		if not finite(values[index]) then return end
	end
	if values[1] < 1 or values[1] % 1 ~= 0 then return end
	local origin = Vector3.new(values[2], values[3], values[4])
 local endpoints={}
	for index = 5, #values, 3 do
		local endpoint = Vector3.new(values[index], values[index + 1], values[index + 2])
		local length = (endpoint - origin).Magnitude
		if length >= 0.05 and length <= 55.1 then
			-- Spread comes from the server endpoints. Each released arrow keeps
			-- that straight ray rather than bending sideways during flight.
			emitArrow(character, weaponOrigin(character, origin, endpoint, "elf"), endpoint, payload, false)
   table.insert(endpoints,endpoint)
		end
	end
 if #endpoints>0 then HeroVFX.skill(character,"elf.common.multi",origin,endpoints[1],1,endpoints)end
end

local function destroySpell(spell)
	if spell.heldWeapon and spell.heldWeapon.Parent then
		spell.heldWeapon.LocalTransparencyModifier = spell.heldTransparency
	end
	spell.part:Destroy()
end

local spellFlight = {
	bolt = {size = Vector3.new(.46, .46, .95), width = .27, wake = .105, emission = .65},
	mana = {size = Vector3.new(.42, .42, 1.20), width = .23, wake = .085, emission = .68},
	water = {size = Vector3.one * 1.35, width = .46, wake = .14, emission = .32},
	gravity = {size = Vector3.new(.88, .88, .88), width = .30, wake = .095, emission = .38},
}

local function poseWaterDroplet(droplet, pose, index, age)
	local angle = age * 15 + index * 2.39996
	local radius = .48 + index * .055
	local offset = Vector3.new(math.cos(angle)*radius, math.sin(angle)*radius, .19 + .19*index)
	droplet.CFrame = pose * CFrame.new(offset)
end

local function consumeSpell(character)
	local payload = character:GetAttribute("K0SpellVisual")
	if payload == nil or seenSpells[character] == payload then return end
	seenSpells[character] = payload
	local first, last = decodeShot(payload)
	if not first then return end
	local classId = character:GetAttribute("K0ClassId")
	first = weaponOrigin(character, first, last, classId)
	if classId == "mage" then
		for _, model in ipairs(character:GetChildren()) do
			if model:IsA("Model") and classFor(model)=="mage" then MageFocus.flash(model) end
		end
	end
	-- Restore a superseded throw before hiding the next release's weapon.
	for index = #spells, 1, -1 do
		if spells[index].character == character then destroySpell(table.remove(spells, index)) end
	end
	if #spells >= 32 then destroySpell(table.remove(spells, 1)) end
	local skillId = character:GetAttribute("K0SkillId")
	local manaBolt = classId == "mage" and skillId == "mage.common.mana_bolt"
	local water = classId == "mage" and skillId == "mage.common.water_ball"
	local gravityShot = classId == "mage" and skillId == "mage.common.gravity"
	local flight = manaBolt and spellFlight.mana or water and spellFlight.water or gravityShot and spellFlight.gravity or spellFlight.bolt
	local color, hot = VFXPalette.get(water and "water" or gravityShot and "gravity" or "arcane", classId)
	local pose = CFrame.lookAt(first, last)
	local orb, launchRotation, heldWeapon, heldTransparency
	if classId == "dwarf" then
		for _, model in ipairs(character:GetChildren()) do
			if model:IsA("Model") and classFor(model) == "dwarf" then
				local weapon = model:FindFirstChild("Weapon")
				if weapon and weapon:IsA("BasePart") then
					launchRotation = weapon.CFrame.Rotation
					heldWeapon, heldTransparency = weapon, weapon.LocalTransparencyModifier
					-- Release the mesh centre from the actual hand-held pose,
					-- rather than teleporting its centre to the axe's tip.
					if (weapon.Position - first).Magnitude <= 8 and (last - weapon.Position).Magnitude >= 0.05
						and (last - first):Dot(last - weapon.Position) > 0 then first = weapon.Position end
					orb = weapon:Clone(); break
				end
			end
		end
		-- Late weapon replication must never turn an axe into a glowing orb.
		if not orb then return end
	end
	if orb then
		-- A cloned WeldConstraint can retain a Part0 reference to the live hand.
		-- Keep only appearance, before parenting or moving the anchored clone.
		for _, child in ipairs(orb:GetChildren()) do
			if not child:IsA("SurfaceAppearance") and not child:IsA("SpecialMesh") then child:Destroy() end
		end
		orb.Name, orb.Anchored, orb.CanCollide, orb.CanTouch, orb.CanQuery = "K0VisualThrownAxe", true, false, false, false
		orb.LocalTransparencyModifier = 0
		orb.Parent, orb.Position = workspace, first
		heldWeapon.LocalTransparencyModifier = 1
	else
		local bodyColor = gravityShot and color:Lerp(Color3.new(), .32) or color:Lerp(hot, .28)
		orb = arrowPart(workspace, "K0VisualSpell", flight.size, bodyColor, gravityShot and Enum.Material.Neon or Enum.Material.SmoothPlastic)
		orb.Shape, orb.CFrame = Enum.PartType.Ball, pose
		if manaBolt then
			orb.Shape, orb.Material = Enum.PartType.Block, Enum.Material.Neon
			orb.CFrame = pose * CFrame.new(0, 0, orb.Size.Z*.5) * CFrame.Angles(0, 0, math.pi*.25)
		end
	end
	local waterDroplets
	if water then
		orb.Name, orb.Material, orb.Transparency = "K0WaterBall", Enum.Material.Glass, .19
		orb.Color, orb.Reflectance = color:Lerp(Color3.fromRGB(23, 97, 147), .36), .12
		waterDroplets = {}
		for index = 1, 5 do
			local droplet = arrowPart(orb, "K0WaterDroplet", Vector3.new(.21, .21, .41) * (1.1 - index * .1),
				color:Lerp(hot, .56), Enum.Material.SmoothPlastic)
			droplet.Shape, droplet.Transparency = Enum.PartType.Ball, .08
			poseWaterDroplet(droplet, pose, index, 0)
			table.insert(waterDroplets, droplet)
		end
	end
	if not heldWeapon and not manaBolt and not HeroVFX.isOtherHero(character) then
		local light = Instance.new("PointLight"); light.Color = color; light.Brightness = 1.2; light.Range = 6; light.Parent = orb
	end
	local front = Instance.new("Attachment"); front.Position = Vector3.new(-flight.width, 0, 0); front.Parent = orb
	local back = Instance.new("Attachment"); back.Position = Vector3.new(flight.width, 0, 0); back.Parent = orb
	local trail = Instance.new("Trail"); trail.Attachment0, trail.Attachment1 = front, back
	if not heldWeapon then
		trail.Name = "SpellFlightWake"
		trail.Color = ColorSequence.new(color:Lerp(hot, .32), color)
		trail.Lifetime, trail.LightEmission = flight.wake, flight.emission
		VFXStyle.trail(trail,"spell")
	else
		-- A short, pale blade-tip sweep leaves the rotating silhouette readable.
		front.Position = Vector3.new(-0.12, orb.Size.Y * 0.35, 0)
		back.Position = Vector3.new(0.12, orb.Size.Y * 0.35, 0)
		trail.Color = ColorSequence.new(Color3.fromRGB(205, 215, 222))
		trail.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.72), NumberSequenceKeypoint.new(1, 1) })
		trail.Lifetime, trail.LightEmission = 0.065, 0
	end
	trail.Parent = orb
	local distance = (last - first).Magnitude
	table.insert(spells, { part = orb, character = character, owner = Players:GetPlayerFromCharacter(character),
		payload = payload, first = first, direction = (last - first).Unit, distance = distance, elapsed = 0, waterDroplets = waterDroplets, skillId = skillId, manaBolt = manaBolt,
		launchRotation = launchRotation,
		heldWeapon = heldWeapon, heldTransparency = heldTransparency,
		arcHeight = heldWeapon and math.clamp(distance * 0.06, 0.45, 1.8) or 0,
		duration = heldWeapon and math.clamp(distance / 42, 0.28, 0.85) or math.clamp(distance / 75, 0.15, 0.60) })
end

local function advanceSpells(dt)
	local elapsed = type(dt) == "number" and dt == dt and dt > 0 and dt < math.huge and math.min(dt, 0.1) or 1 / 60
	for index = #spells, 1, -1 do
		local spell = spells[index]
		if not spell.part.Parent or not spell.character:IsDescendantOf(workspace)
			or (spell.character:GetAttribute("K0ClassId") ~= "mage" and spell.character:GetAttribute("K0ClassId") ~= "dwarf")
			or spell.character:GetAttribute("K0SpellVisual") ~= spell.payload
			or spell.character:GetAttribute("K0State") == "Dead" or spell.character:GetAttribute("TLTDeathFalling")
			or (spell.heldWeapon and (not spell.heldWeapon:IsDescendantOf(spell.character) or spell.character:GetAttribute("TLTEquippedWeapon") == ""))
			or (spell.owner and spell.owner.Character ~= spell.character) then
			destroySpell(spell); table.remove(spells, index)
		else
			spell.elapsed = spell.elapsed + elapsed
			local progress = math.min(1, spell.elapsed / spell.duration)
			local position = spell.first + spell.direction * spell.distance * progress
				+ Vector3.yAxis * (spell.arcHeight * 4 * progress * (1 - progress))
			if spell.launchRotation then
				-- Keep the release pose, then tumble around the flight frame's lateral axis.
				local flightFrame = CFrame.lookAt(position, position + spell.direction)
				spell.part.CFrame = CFrame.new(position) * CFrame.fromAxisAngle(flightFrame.RightVector, spell.elapsed * math.pi * 8) * spell.launchRotation
			elseif spell.manaBolt then
				local frame = CFrame.lookAt(position, position + spell.direction)
				spell.part.CFrame = frame * CFrame.new(0, 0, spell.part.Size.Z*.5)
					* CFrame.Angles(0, 0, math.pi*.25 + spell.elapsed*9)
			else
				spell.part.CFrame = CFrame.lookAt(position, position + spell.direction)
			end
			for i, droplet in ipairs(spell.waterDroplets or {}) do
				poseWaterDroplet(droplet, spell.part.CFrame, i, spell.elapsed)
			end
			if spell.elapsed >= spell.duration then
				if not spell.heldWeapon then
					-- Arrival draws only at the endpoint. Fall back to the small impact if the effect budget is full.
					local terminal
					if commonDefinitions[spell.skillId] and spell.skillId ~= "mage.common.gravity" then
						terminal = HeroVFX.skill(spell.character, spell.skillId, position, position, 1, nil, nil, spell.direction)
					end
					if not spell.manaBolt or not terminal then impact(position, spell.part.Color) end
				end
				destroySpell(spell); table.remove(spells, index)
			end
		end
	end
end

local function drawBow(model, phase, elapsed, skillId, pose)
	local stringPart, arrow = model:FindFirstChild("String"), model:FindFirstChild("NockedArrow")
	local stringJoint = stringPart and stringPart:FindFirstChild("StringVisualJoint")
	local arrowJoint = arrow and arrow:FindFirstChild("NockedArrowVisualJoint")
	if not stringPart or not stringPart:IsA("BasePart") or not stringJoint or not stringJoint:IsA("Motor6D")
		or not arrow or not arrow:IsA("BasePart") or not arrowJoint or not arrowJoint:IsA("Motor6D") then return end
	local attacking=model.Parent and model.Parent:GetAttribute("K0State")=="Attack"
	local amount=pose and pose.draw or (attacking and phase=="Windup" and .85 or 0)
	local unequipped = model.Parent and model.Parent:GetAttribute("TLTEquippedWeapon") == ""
	local dead=model.Parent and (model.Parent:GetAttribute("K0State")=="Dead" or model.Parent:GetAttribute("TLTDeathFalling"))
	local nocked=pose and pose.nocked or (not pose and phase~="Active" and phase~="Recovery")
 if model.Parent and (model.Parent:GetAttribute("K0State")=="Block"or blockIK[model.Parent])then nocked=false end
	arrow.Transparency = (unequipped or dead or not nocked) and 1 or (arrow:GetAttribute("TLTEquipmentRestTransparency") or arrow:GetAttribute("ElfArrowRestTransparency") or 0)
	BowGeometry.pose(model,amount,not unequipped and not dead)
end

-- Native fixtures may call this directly without installing a class-selection
-- flow or making a preview character a persistent RPG character.
function Visual.render(model, phase, combo, dt, attackKind, now, sampledPose)
	local classId = classFor(model)
	local spec = MELEE[classId]
	if not spec then clearEffect(model); MageFocus.clear(model); return false end
	local grip = model:FindFirstChild(spec.grip)
	local joint = grip and grip:FindFirstChild(spec.joint)
	if not grip or not grip:IsA("BasePart") or not joint or not joint:IsA("Motor6D") or joint.Part1 ~= grip then
  if classId=="elf" then ElfQuiverVisual.render(model,nil) end
		clearEffect(model)
		MageFocus.clear(model)
		return false
	end
	local elapsed = type(dt) == "number" and dt == dt and dt > 0 and dt < math.huge and dt or 1 / 60
	local character = model.Parent
	now = HitStop.sample(character, now or Workspace:GetServerTimeNow())
	local skillId = character and character:GetAttribute("K0SkillId")
	if classId == "elf" and character then phase = Visual.bowPhase(character, phase, now or Workspace:GetServerTimeNow()) end
	local target = Visual.samplePose(classId, phase, combo, attackKind, skillId)
	local motion = sampledPose or character and (AdvancedMotion.forCharacter(character, now or Workspace:GetServerTimeNow())
		or MeleeMotion.forCharacter(character, now or Workspace:GetServerTimeNow())
		or ShieldBashMotion.forCharacter(character, now or Workspace:GetServerTimeNow()))
	local bowPose=classId=="elf" and (sampledPose or character and BowMotion.forCharacter(character,now))
	local magePose=classId=="mage" and (sampledPose or character and MageMotion.forCharacter(character,now))
	motion=motion or bowPose or magePose
	if motion then target = motion.weapon end
	if classId == "dwarf" and motion and motion.axeStrikeTurn then
		-- C0 now holds the axe 90 degrees forward; preserve the reviewed
		-- cutting path once the anticipation has turned it into the swing.
		target = CFrame.Angles(0, math.rad(-110) * motion.axeStrikeTurn, 0) * target
	end
 if motion and motion.aimWeapon and joint.Part0 then
  local root=character:FindFirstChild("HumanoidRootPart")
  if root then
   local basis=(joint.Part0.CFrame*joint.C0).Rotation
   local from=(basis*target).UpVector
   local to=root.CFrame.LookVector
   local axis=from:Cross(to)
   if axis.Magnitude>.0001 then
    local correction=CFrame.fromAxisAngle(axis.Unit,math.acos(math.clamp(from:Dot(to),-1,1)))
    target=target:Lerp(basis:Inverse()*correction*basis*target,motion.aimWeapon)
   end
  end
 end
	if bowPose and joint.Part0 then
		local root=character:FindFirstChild("HumanoidRootPart")
		if root then
			local basis=(joint.Part0.CFrame*joint.C0).Rotation
			local heading=bowPose.aimDirection and CFrame.lookAt(Vector3.zero,bowPose.aimDirection) or root.CFrame.Rotation
			target=basis:Inverse()*heading*CFrame.Angles(math.rad(bowPose.aimPitch or 0),0,math.rad(bowPose.angles.weapon.Z))
		end
	end
 local blockState=character and blockIK[character]
 if character and character:GetAttribute("K0State")=="Block" and (not blockState or blockState.now~=now)then
  blockState=updateBlockGuard(character,classId,"Block",now)
 end
 local pose
 if blockState and blockState.solution.weaponJoint==joint then
  local weight=blockBlend(now-(blockState.blocking and blockState.began or blockState.released))
  if blockState.blocking then pose=blockState.entryWeapon:Lerp(blockState.solution.weapon,weight)
  else pose=blockState.fromWeapon:Lerp(target,weight)end
  blockState.lastWeapon=pose
 else pose=motion and target or (weaponPoses[joint]or CFrame.new()):Lerp(target,math.clamp(elapsed*22,0,1))end
	weaponPoses[joint] = pose
	joint.Transform = pose
	if classId == "mage" then MageFocus.render(model,motion,not character or character:GetAttribute("TLTEquippedWeapon")=="") end
	if classId == "elf" then
		drawBow(model, phase, elapsed, skillId,bowPose)
  ElfQuiverVisual.render(model,bowPose)
		clearEffect(model)
	else
		if character and character:GetAttribute("TLTEquippedWeapon") == "" then
			clearEffect(model)
			return true
		end
		local effect = meleeEffect(model, joint, classId)
		if effect then
			if effect.skillId ~= skillId then
				local plan = Preparation.byId[skillId]
				local trail = effect.trail
				effect.skillId = skillId
				trail:Clear()
				if plan then
					local color,hot = VFXPalette.resolve(classId,skillId)
					trail.Color = ColorSequence.new(hot,color)
					-- Keep fast turns legible without painting a solid disc.
					local motionType = plan.motion
					trail.Lifetime = motionType=="spin" and .076 or motionType=="thrust" and .065
						or (motionType=="chop" or motionType=="slam") and .15 or .11
				else
					trail.Color,trail.Lifetime = effect.baseColor,effect.baseLife
				end
			end
			local cutting = motion and motion.cutting or not motion and attackKind ~= "Arcane"
				and (phase == "Active" or (classId == "dwarf" and skillId == "dwarf.common.overhead" and phase == "Windup"))
			strikeTrail(effect, character, classId, combo, not skillId and attackKind == "Basic", cutting == true)
		end
	end
	return true
end

function Visual.renderCharacter(character, dt, now, sampledPose)
	CombatAudio.renderCharacter(character, now or Workspace:GetServerTimeNow())
	local classId = character:GetAttribute("K0ClassId") or "knight"
 local id=character:GetAttribute("K0SkillId")
 local d=commonDefinitions[id]
 local seq=character:GetAttribute("K0AttackSeq")
 local root=character:FindFirstChild("HumanoidRootPart")
 local start=character:GetAttribute("K0SkillStartedAt")
 if d and root and seq and type(start)=="number" and character:GetAttribute("K0State")=="Attack" then
  local age=(now or Workspace:GetServerTimeNow())-start-d.windup-(d.hitDelay or 0)
  -- Starter skills have no K0AdvancedEffect opening packet.
  if age<0 and character:GetAttribute("K0AttackPhase")=="Windup" and seenPreparations[character]~=seq then
   HeroVFX.endWindup(character,seq)
   seenPreparations[character]=seq
   HeroVFX.windup(character,d,root.Position,seq,start)
  end
  if age>=0 and age<=.15 and seenHeroEffects[character]~=seq then
   if seenPreparations[character]==seq then HeroVFX.endWindup(character,seq) end
   seenHeroEffects[character]=seq
   if not d.ranged then HeroVFX.skill(character,id,root.Position,root.Position+root.CFrame.LookVector*(d.range or 5),1) end
  end
 end
	-- Advanced shield strikes use the confirmed release renderer.
	if classId == "knight" and d and character:GetAttribute("K0AttackPhase") == "Active" then
		local skillId, seq = character:GetAttribute("K0SkillId"), character:GetAttribute("K0AttackSeq")
		local root = character:FindFirstChild("HumanoidRootPart")
		if root and seq and seenSkillEffects[character] ~= seq and (skillId == "knight.common.whirlwind" or skillId == "knight.common.provoke" or shieldSkills[skillId]) then
			seenSkillEffects[character] = seq
			if shieldSkills[skillId] then shieldBashPulse(root)
			else areaPulse(character, root.Position, skillId == "knight.common.whirlwind" and Color3.fromRGB(255, 222, 151) or Color3.fromRGB(255, 147, 75), d.range) end
		end
	end
	if classId == "dwarf" and character:GetAttribute("K0AttackPhase") == "Active"
		and character:GetAttribute("K0SkillId") == "dwarf.common.ground" then
		local seq, root = character:GetAttribute("K0AttackSeq"), character:FindFirstChild("HumanoidRootPart")
		local startedAt = character:GetAttribute("K0SkillStartedAt")
		local landed = type(startedAt) ~= "number" or Workspace:GetServerTimeNow() - startedAt >= groundSlam.windup + (groundSlam.hitDelay or 0)
		if root and seq and landed and seenSkillEffects[character] ~= seq then
			seenSkillEffects[character] = seq
			areaPulse(character, root.Position, Color3.fromRGB(255, 168, 64), d.range)
		end
	end
	if classId == "mage" then
		local payload = character:GetAttribute("K0GravityAreaVisual")
		if type(payload) == "string" and #payload <= 100 and seenGravityAreas[character] ~= payload then
			seenGravityAreas[character] = payload
			local seq, x, y, z = payload:match("^(%d+)|([%d%.%-]+)|([%d%.%-]+)|([%d%.%-]+)$")
			x, y, z = tonumber(x), tonumber(y), tonumber(z)
			if seq and finite(x) and finite(y) and finite(z) then
    local at=Vector3.new(x,y,z)
    areaPulse(character, at, Color3.fromRGB(126, 65, 211), gravity.areaRadius)
    HeroVFX.skill(character,"mage.common.gravity",at,at,1)
   end
		end
	end
	if classId == "dwarf" then consumeSpell(character) end
	local rendered = 0
	for _, model in ipairs(character:GetChildren()) do
		if model:IsA("Model") and classFor(model) == classId then
			if Visual.render(model, character:GetAttribute("K0AttackPhase"), character:GetAttribute("K0Combo"), dt, character:GetAttribute("K0AttackKind"), now, sampledPose) then
				rendered = rendered + 1
			end
			for _, name in ipairs({"K0LocalSwordFallback", "K0LocalShieldFallback"}) do
				local fallback = model:FindFirstChild(name)
				local hidden = character:GetAttribute(name == "K0LocalShieldFallback" and "TLTEquippedOffhand" or "TLTEquippedWeapon") == ""
				if fallback then
					for _, part in ipairs(fallback:GetDescendants()) do if part:IsA("BasePart") then part.LocalTransparencyModifier = hidden and 1 or 0 end end
				end
			end
		elseif model:IsA("Model") then
			MageFocus.clear(model)
			if effects[model] then clearEffect(model) end
		end
	end
	-- The staff joint must be current before resolving the server-approved muzzle.
	if classId == "mage" then consumeSpell(character) end
	if classId == "elf" then consumeArrow(character); consumeMultiShot(character) end
	return rendered
end

function Visual.start()
	if started then return end
	started = true
	RunService.PreSimulation:Connect(function(dt)
		local now = Workspace:GetServerTimeNow()
		for _, player in ipairs(Players:GetPlayers()) do
			if player.Character then
				monitorKnightMeshes(player.Character)
				local sampledPose = Visual.renderArms(player.Character, dt, now)
				Visual.renderCharacter(player.Character, dt, now, sampledPose)
			end
		end
	end)
	RunService.RenderStepped:Connect(function(dt)
		advanceArrows(dt)
		advanceSpells(dt)
		for model in pairs(effects) do
			if not model:IsDescendantOf(game) then clearEffect(model) end
		end
		for _, cache in ipairs({ seenShots, seenMultiShots, seenSkillEffects, seenGravityAreas }) do
			for character in pairs(cache) do if not character:IsDescendantOf(game) then cache[character] = nil end end
		end
		for character in pairs(seenSpells) do
			if not character:IsDescendantOf(game) then seenSpells[character] = nil end
		end
		-- Keep animation baselines alive while the engine instance exists, and
		-- explicitly release them once a model, joint or character is removed.
		for model in pairs(knightLoads) do if not model:IsDescendantOf(game) then knightLoads[model] = nil end end
		for joint in pairs(armPoses) do if not joint:IsDescendantOf(game) then armPoses[joint] = nil; groundSlamJoints[joint] = nil end end
		for joint in pairs(weaponPoses) do if not joint:IsDescendantOf(game) then weaponPoses[joint] = nil end end
		for character, state in pairs(blockIK) do
			if not character:IsDescendantOf(game) then
				clearBlockTarget(state); blockIK[character] = nil
			end
		end
		for character, state in pairs(elfIK) do
			if not character:IsDescendantOf(game) then
				state.control:Destroy(); state.target:Destroy(); elfIK[character] = nil
			end
		end
	end)
end

return Visual
