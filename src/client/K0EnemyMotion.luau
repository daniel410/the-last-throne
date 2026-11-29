-- Local presentation from Blender MCP curves. The server owns roots and hits.
local RunService=game:GetService('RunService')
local Workspace=game:GetService('Workspace')
local BaseClips=require(script.Parent.K0EnemyClips)
local Clips=table.clone(BaseClips);Clips.models=table.clone(BaseClips.models)
for kind,profile in pairs(require(script.Parent.FrozenValeClips).models)do Clips.models[kind]=profile end
for kind,profile in pairs(require(script.Parent.EmberCalderaClips).models)do Clips.models[kind]=profile end
-- Late-epic prototypes reuse reviewed movement curves until dedicated clips replace them.
local aliases={Webling='Slime',Silkweaver='Slime',Barkstalker='Ogre',Gloambat='Slime',VenomcoilCentipede='Slime',AncientHollowbark='KingOgre',HollowbarkSovereign='KingOgre',VenomcoilKing='Slime',WidowQueen='Slime'}
for kind,source in pairs(aliases)do Clips.models[kind]=Clips.models[source]end
local HauntedClips=require(script.Parent.HauntedGraveyardClips)
local function profileFor(kind)
 local profile=Clips.models[kind] or HauntedClips.get(kind)
 if profile then Clips.models[kind]=profile end
 return profile
end
local GloamMotion=require(script.Parent.GloamwoodMotion)
local HitReaction=require(script.Parent.K0EnemyHitReaction)
local WeaponMotion=require(script.Parent.K0EnemyWeaponMotion)
local CasterMotion=require(script.Parent.RegionalCasterMotion)
local QuadrupedMotion=require(script.Parent.TdQuadrupedMotion)
local DeathKnightMotion=require(script.Parent.TdDeathKnightMotion)
local PatternPose=require(script.Parent.EnemyPatternPose)
local BladeRigs=require(game.ReplicatedStorage.Shared.BladeMonsterRigs)
local BladeSwing=require(script.Parent.EnemyBladeSwing)
local VeyrSword=require(script.Parent.VeyrSwordMotion)
local Motion={}
local channels={'body','weapon','off','rightLeg','leftLeg'}
local names={weapon='Left Shoulder',off='Right Shoulder',rightLeg='Right Hip',leftLeg='Left Hip'}
local meshNames={weapon='ArmR',off='ArmL',rightLeg='LegL',leftLeg='LegR'}
local function clamp(x,a,b)return math.max(a,math.min(b,x))end
local function mix(a,b,t)
 local out={} for _,ch in ipairs(channels)do out[ch]={};for i,v in ipairs(a[ch])do out[ch][i]=v+(b[ch][i]-v)*t end end return out
end
function Motion.sample(kind,clip,phase)
 local profile=profileFor(kind) or Clips.models.Goblin
 local data=profile.clips[clip] or profile.clips.Attack;local count=Clips.samples-1;local f=clamp(phase,0,1)*count;local n=math.min(count,math.floor(f));local a=f-n;local out={}
 for _,ch in ipairs(channels)do
  out[ch]={};local x,y=data[ch][n+1],data[ch][math.min(n+2,Clips.samples)]
  for i,v in ipairs(x)do out[ch][i]=v+(y[i]-v)*a end
 end
 return out
end
function Motion.attackPhase(age,w,a,r)
 local times={0,w*.55,w*.8,w,w+a,w+a+r};local phases={0,.4,.5,.62,.78,1}
 for i=2,#times do if age<=times[i]then return phases[i-1]+(phases[i]-phases[i-1])*clamp((age-times[i-1])/math.max(.001,times[i]-times[i-1]),0,1)end end
 return 1
end
local function frame(v,offset)
 offset=offset or 1;return CFrame.Angles(math.rad(v[offset]),math.rad(v[offset+1]),math.rad(v[offset+2]))
end
local function corners(part,anchor)
 local cf=anchor.CFrame:ToObjectSpace(part.CFrame);local out={}
 for x=-1,1,2 do for y=-1,1,2 do for z=-1,1,2 do table.insert(out,cf:PointToWorldSpace(part.Size*Vector3.new(x,y,z)*.5))end end end
 return out
end
-- Fused HG bodies use bounded TD lower-surface samples instead of empty bbox corners.
local function groundPoints(part,anchor,profile)
 if not profile.groundPoints then return corners(part,anchor)end
 local points={}
 for _,v in ipairs(profile.groundPoints)do
  table.insert(points,anchor.CFrame:PointToObjectSpace(part.CFrame:PointToWorldSpace(part.Size*Vector3.new(table.unpack(v)))))
 end
 return points
end
local function lowest(cf,points,scale,center)
 local bottom=math.huge
 for _,v in ipairs(points)do bottom=math.min(bottom,cf:PointToWorldSpace(scale and center+(v-center)*scale or v).Y)end
 return bottom
end
function Motion.bind(model)
 local root=model:FindFirstChild('HumanoidRootPart');local torso=model:FindFirstChild('Torso');local visual=model:FindFirstChild('TdMonsterVisual')
 local deathKnight=model:GetAttribute('TdSkinnedDeathKnight')
 local joint=root and root:FindFirstChild('RootJoint');local body=visual and visual:FindFirstChild(deathKnight and 'Skin' or 'Body')
 if not root or not torso or not joint or not body then return nil end
 local kind=model:GetAttribute('EnemyKind');local profile=profileFor(kind);if not profile then return nil end
 local seed=model:GetAttribute('K0EnemyMotionSeed') or (math.abs(root.Position.X*.13+root.Position.Z*.17)%1)
 local s={model=model,root=root,torso=torso,joint=joint,kind=kind,profile=profile,basicGesture=PatternPose.basic(kind),height=model:GetAttribute('TdMonsterTargetHeight') or 5,
  phase=seed%1,seed=seed,position=root.Position,look=root.CFrame.LookVector,move=0,turn=0,joints={},legs={},body=body,bodySize=body.Size,
  pose=Motion.sample(kind,'Idle',seed%1)}
 if deathKnight then
  s.deathKnight=DeathKnightMotion.bind(model,visual,torso)
  if not s.deathKnight then return nil end
  s.weaponFX=WeaponMotion.bind(model,nil,s.deathKnight.blade)
  return s
 end
 s.bodyPoints=groundPoints(body,torso,BladeRigs[kind] or profile)
 s.bodyCenter=torso.CFrame:PointToObjectSpace(body.Position)
 if model:GetAttribute('TdSkinnedQuadruped') then
  s.quadruped=QuadrupedMotion.bind(model,body,torso)
  if not s.quadruped then return nil end
  return s
 end
 local rest=joint.C0*joint.C1:Inverse();s.bodyBottom=lowest(rest,s.bodyPoints)
 for ch,name in pairs(names)do
  local weaponArm=model:GetAttribute('TdWeaponArm') or 'ArmR'
  local swapped=weaponArm=='ArmL' and not profile.quadruped
  if swapped and ch=='weapon' then name='Right Shoulder' elseif swapped and ch=='off' then name='Left Shoulder' end
  local meshName=swapped and (ch=='weapon' and 'ArmL' or ch=='off' and 'ArmR') or meshNames[ch]
  local motor=torso:FindFirstChild(name);local part=visual:FindFirstChild(profile.quadruped and ({weapon='LegFR',off='LegFL',rightLeg='LegBL',leftLeg='LegBR'})[ch] or meshName)
  if motor and part then s.joints[ch]=motor
   if profile.quadruped or ch=='rightLeg' or ch=='leftLeg'then
    local points=corners(part,motor.Part1);s.legs[ch]={points=points,bottom=lowest(rest*motor.C0*motor.C1:Inverse(),points)}
   end
  end
 end
 s.gloam=GloamMotion.bind(model)
 if model:GetAttribute('GloamwoodMeshyVersion') and not s.gloam then return nil end
 s.caster=CasterMotion.bind(model,visual,s.height)
 if model:GetAttribute('TdSkinnedCaster') and not s.caster then return nil end
 if kind=='Veyr' then s.swordPose=VeyrSword.guard end
 s.weaponFX=WeaponMotion.bind(model,s.caster)
 return s
end
function Motion.step(s,dt,current)
 dt=clamp(dt,0,.25)
 if s.gloam and s.gloam.skinned then
  GloamMotion.stepSkinned(s.gloam,s,dt,current,Motion.attackPhase)
  return
 end
 if s.caster then
  local humanoid=s.model:FindFirstChildOfClass('Humanoid')
  if not humanoid or humanoid.Health<=0 or s.model:GetAttribute('K0EnemyState')=='Dead'then WeaponMotion.hide(s.weaponFX);return end
  local phase,active,heavy,clock,jumped=CasterMotion.step(s.caster,s,dt,current,Motion.attackPhase)
  s.caster.bones.Root.Transform=s.caster.pose.Root*HitReaction.sample(s.model,current)
  WeaponMotion.step(s.weaponFX,phase,active,heavy,clock,current,s.viewDistance or 0,jumped)
  return
 end
 local delta=s.root.Position-s.position;local distance=Vector3.new(delta.X,0,delta.Z).Magnitude;s.position=s.root.Position
 local state=s.model:GetAttribute('K0EnemyState');local alive=s.model:FindFirstChildOfClass('Humanoid')
 if state=='Dead' or not alive or alive.Health<=0 then WeaponMotion.hide(s.weaponFX);return end
 local stunned=(s.model:GetAttribute('K0EnemyStunUntil') or 0)>current
  or (s.model:GetAttribute('K0EnemyHitUntil') or 0)>current
 local moving=not stunned and state=='Chase' and distance<math.max(3,s.height*1.5)
 local speed=dt>0 and distance/dt or 0
 local travel=s.root.CFrame:VectorToObjectSpace(delta)
 local side=distance>.001 and clamp(travel.X/distance,-1,1)or 0
 local backwards=distance>.001 and travel.Z/distance>.35
 if moving then
  local skin=s.quadruped or s.deathKnight
  local stride=skin and skin.stride or s.height*s.profile.stride
  s.phase=(s.phase+distance/stride*(backwards and -1 or 1))%1
 end
 s.side=(s.side or 0)+(side-(s.side or 0))*(1-math.exp(-dt*10))
 local targetMove=moving and clamp(speed/2,0,1) or 0;s.move=s.move+(targetMove-s.move)*(1-math.exp(-dt*14))
 local target=Motion.sample(s.kind,'Idle',(current/s.profile.breathSeconds+s.seed)%1)
 if s.move>.001 and not (s.quadruped or s.deathKnight) then target=mix(target,Motion.sample(s.kind,'Walk',s.phase),s.move)end
 local clock=s.model:GetAttribute('K0EnemyAttackClock')
 if clock~=s.clock then
  s.clock=clock;s.attack=nil
  s.entryPose=s.pose
  s.swordEntry=s.swordPose
  if type(clock)=='string' then
   local v=string.split(clock,'|');local start,w,a,r=tonumber(v[2]),tonumber(v[3]),tonumber(v[4]),tonumber(v[5])
   if start and w and a and r and w>0 and a>0 and r>0 then
    local clip=v[6]=='1' and 'Heavy' or 'Attack'
    if (tonumber(v[1]) or 1)%2==0 then clip..='Alt'end
    s.attack={start=start,w=w,a=a,r=r,clip=clip,heavy=v[6]=='1'}
   end
  end
 end
 local attackActive=not stunned and state~='Exposed' and s.attack and (state=='Windup' or state=='Active' or state=='Recovery')
 local attackPhase=0
 if stunned or state=='Exposed' then target=Motion.sample(s.kind,'Stunned',(current*.65+s.seed)%1)
 elseif s.attack and (state=='Windup' or state=='Active' or state=='Recovery') then
  local a=s.attack;attackPhase=PatternPose.phase(s.model,current,a)or Motion.attackPhase(current-a.start,a.w,a.a,a.r);target=Motion.sample(s.kind,a.clip,attackPhase)
  -- A chase may end on either foot. Blend out of that stride before the tell peaks.
  local join=(current-a.start)/math.min(.14,a.w*.24)
  if s.entryPose and join<1 and s.model:GetAttribute('K0PatternId') then
   local u=clamp(join,0,1)
   target=mix(s.entryPose,target,u*u*(3-2*u))
  end
 end
 -- Attack timing is sampled directly; smoothing it would delay the impact.
 -- Reviewed gaits are already continuous distance samples. A second pose lerp
 -- shifts the feet behind their stance phase at running speed and causes skating.
 if attackActive or (s.profile.reviewedGait and moving and speed>.2) then s.pose=target
 else s.pose=mix(s.pose,target,1-math.exp(-dt*16))end
 local p=s.pose;local b=p.body;local look=s.root.CFrame.LookVector
 local cross=s.look:Cross(look).Y;s.look=look;s.turn=s.turn+(clamp(cross/math.max(dt,.001),-2,2)-s.turn)*(1-math.exp(-dt*9))
 local bodyRotation=frame(b,4)
 if attackActive and (s.kind=='Veyr' or s.deathKnight) then
  -- The visible shoulder supplies the cut. Keep only the torso's weight shift.
  bodyRotation=CFrame.identity:Lerp(bodyRotation,.28)
 end
 local rootFrame=CFrame.new(b[1]*s.height,b[2]*s.height,b[3]*s.height)*bodyRotation*CFrame.Angles(0,0,(-s.turn*.025-s.side*.045)*s.move)
 local reaction=HitReaction.sample(s.model,current)
 rootFrame=rootFrame*reaction
 local gesture,load,drive
 if attackActive then
  local accent
  accent,gesture,load,drive=PatternPose.accent(s.model,current,s.attack,s.height,s.basicGesture)
  if s.profile.armLimitRadians then
   -- These low-slung rigs have reviewed shoulder seams and millimetres of
   -- hand clearance. Move the entire pose along the ground plane.
   local _,yaw=accent:ToOrientation()
   rootFrame=CFrame.new(accent.Position)*CFrame.Angles(0,yaw,0)*rootFrame
   gesture=nil
  else
   rootFrame=rootFrame*accent
  end
 end
 if s.deathKnight then
  local staggered=stunned or state=='Exposed'
  local pattern=s.model:GetAttribute('K0PatternId')
  local alternate=pattern=='DeathKnight.2' or (not pattern and s.attack and s.attack.clip:sub(-3)=='Alt')
  local skin=s.deathKnight
  if attackActive or staggered then skin.bodyPose=rootFrame*reaction:Inverse() end
  DeathKnightMotion.step(skin,dt,current+s.seed,s.phase,s.move,attackActive and attackPhase or nil,alternate,staggered)
  s.joint.Transform=skin.combatWeight>0 and reaction:Lerp(skin.bodyPose*reaction,skin.combatWeight) or reaction
  WeaponMotion.step(s.weaponFX,attackPhase,attackActive,s.attack and s.attack.heavy,clock,current,s.viewDistance or 0,distance>math.max(3,s.height*1.5))
  return
 end
 if s.quadruped then
  local combatPose=attackActive or stunned or state=='Exposed'
  local rotations
  if combatPose then
   rotations={}
   for ch in pairs(names) do
    rotations[ch]=frame(p[ch])
    if gesture and (ch=='weapon' or ch=='off') then
     rotations[ch]=rotations[ch]*PatternPose.joint(s.model,ch,attackPhase,gesture,load,drive)
    end
   end
   s.quadrupedRootPose=rootFrame*reaction:Inverse()
  end
  QuadrupedMotion.step(s.quadruped,dt,current+s.seed,s.phase,s.move,rotations)
  local weight=s.quadruped.combatWeight
  if weight>0 then
   s.joint.Transform=reaction:Lerp(s.quadrupedRootPose*reaction,weight)
  else
   s.joint.Transform=reaction
  end
  return
 end
 local bodyInRoot=s.joint.C0*rootFrame*s.joint.C1:Inverse()
 if not s.profile.hasLegs then
  -- Robes/one-piece bodies keep their lower bound planted. Slime scales from
  -- its feet, with authored lift above that baseline; no collision resizing.
  local scale=(s.kind=='Slime' or s.profile.squash) and Vector3.new(b[7],b[8],b[9]) or nil
  local offset=s.bodyBottom-lowest(bodyInRoot,s.bodyPoints,scale,s.bodyCenter)+((s.kind=='Slime' or s.profile.squash or s.profile.lift) and b[2]*s.height or 0)
  rootFrame=CFrame.new(0,offset,0)*rootFrame
  bodyInRoot=s.joint.C0*rootFrame*s.joint.C1:Inverse()
  if scale then s.body.Size=s.bodySize*scale end
 end
 s.joint.Transform=rootFrame
 local swordEdge
 for ch,motor in pairs(s.joints)do
  local angles=p[ch]
  if moving and not attackActive and not s.profile.quadruped and (ch=='rightLeg'or ch=='leftLeg')then
   -- Sidesteps transfer the gait to the lateral hip axis while the body faces
   -- the target. Retreats run the authored foot cycle backwards.
   angles={angles[1]*(1-math.abs(s.side)*.65),angles[2],angles[3]+angles[1]*s.side*.5}
  end
  if ch=='weapon' and s.model:GetAttribute('TdWeaponSwingReversed') then angles={-angles[1],angles[2],-angles[3]} end
  local transform=frame(angles)
  if s.kind=='Veyr' and ch=='weapon' then
   if attackActive then
    transform,swordEdge=VeyrSword.sample(s.model,s.attack,current)
    local join=(current-s.attack.start)/math.min(.10,.18*s.attack.w)
    if join<1 and s.swordEntry then
     transform=s.swordEntry:Lerp(transform,clamp(join,0,1))
    end
   else
    local ready=(stunned or state=='Exposed') and transform or VeyrSword.guard*transform
    transform=s.swordPose:Lerp(ready,1-math.exp(-dt*18))
    swordEdge=false
   end
   s.swordPose=transform
  elseif attackActive and BladeRigs[s.kind] and (ch=='weapon' or ch=='off') then
   transform=BladeSwing.joint(s.model,ch,attackPhase)
  elseif gesture and (ch=='weapon' or ch=='off') then
   transform=transform*PatternPose.joint(s.model,ch,attackPhase,gesture,load,drive)
  end
  local leg=s.legs[ch]
  if leg then
   local cf=bodyInRoot*motor.C0*transform*motor.C1:Inverse()
   local swing=(ch=='rightLeg' or s.profile.quadruped and ch=='weapon') and math.max(0,math.sin(s.phase*math.pi*2)) or math.max(0,-math.sin(s.phase*math.pi*2))
   local lift=swing*swing*.025*s.height*s.move
   if s.profile.reviewedGait then
    -- Stance occupies 60% of each leg's cycle; only the returning foot lifts.
    -- A previous chase phase must never lift a foot during attacks or stuns.
    local opposite=ch=='leftLeg' or (s.profile.quadruped and ch=='off')
    local phase=(s.phase+(opposite and .5 or 0))%1
    local returning=phase>.6 and math.sin((phase-.6)/.4*math.pi) or 0
    lift=(moving and not attackActive and not stunned and state~='Exposed') and returning*returning*.025*s.height*s.move or 0
   end
   local correction=leg.bottom+lift-lowest(cf,leg.points)
   local localUp=(bodyInRoot*motor.C0).UpVector.Y
   transform=CFrame.new(0,correction/math.max(.5,localUp),0)*transform
  end
  motor.Transform=transform
 end
 WeaponMotion.step(s.weaponFX,attackPhase,attackActive,s.attack and s.attack.heavy,clock,current,s.viewDistance or 0,distance>math.max(3,s.height*1.5),swordEdge)
end
function Motion.unbind(s)
 if s.deathKnight then DeathKnightMotion.reset(s.deathKnight) end
 if s.quadruped then
  QuadrupedMotion.reset(s.quadruped)
  if s.joint.Parent then s.joint.Transform=CFrame.identity end
  return
 end
 GloamMotion.reset(s.gloam)
 CasterMotion.reset(s.caster)
 WeaponMotion.destroy(s.weaponFX);s.weaponFX=nil
 if s.body.Parent then s.body.Size=s.bodySize end
 if s.joint.Parent then s.joint.Transform=CFrame.identity end
 for _,motor in pairs(s.joints)do if motor.Parent then motor.Transform=CFrame.identity end end
end
function Motion.start(enemies)
 local rigs,pending={},{}
 local function queue(m)
  if rigs[m] or pending[m] or m.Parent~=enemies then return end;pending[m]=true
  task.defer(function()pending[m]=nil;if m.Parent==enemies and not rigs[m] then local s=Motion.bind(m);if s then rigs[m]=s end end end)
 end
 local added=enemies.ChildAdded:Connect(queue)
 local descendants=enemies.DescendantAdded:Connect(function(o)local m=o;while m.Parent and m.Parent~=enemies do m=m.Parent end;if m.Parent==enemies then queue(m)end end)
 local removed=enemies.ChildRemoved:Connect(function(m)if rigs[m]then Motion.unbind(rigs[m])end;rigs[m]=nil;pending[m]=nil end)
 for _,m in ipairs(enemies:GetChildren())do queue(m)end
 local frameConnection=RunService.PreSimulation:Connect(function(dt)
  local current=Workspace:GetServerTimeNow();local camera=Workspace.CurrentCamera
  for model,s in pairs(rigs)do
   if not model.Parent then Motion.unbind(s);rigs[model]=nil
   else
    s.viewDistance=camera and (camera.CFrame.Position-s.root.Position).Magnitude or 0
    if s.viewDistance<260 then Motion.step(s,dt,current)
    else s.position=s.root.Position;WeaponMotion.hide(s.weaponFX)end
   end
  end
 end)
 return function()added:Disconnect();descendants:Disconnect();removed:Disconnect();frameConnection:Disconnect();for _,s in pairs(rigs)do Motion.unbind(s)end;table.clear(rigs);table.clear(pending)end
end
return Motion
