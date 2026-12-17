-- Authored, in-place melee motion. Time comes from the accepted server action;
-- no frame accumulator, root movement, asset download or local hit authority.
local Config = require(game:GetService("ReplicatedStorage").Shared.K0Config)
local Motion = {}
local actions = setmetatable({}, { __mode = "k" })

local function rotation(x, y, z)
	return CFrame.Angles(math.rad(x or 0), math.rad(y or 0), math.rad(z or 0))
end

local Clips = require(script.Parent.K0MeleeClips)
local DwarfMixamo = require(script.Parent.K0DwarfMixamoClips)
local KnightThrust = require(script.Parent.K0KnightSkillThrust)
local KnightReference = require(script.Parent.K0KnightReferenceCombo)
local KnightVariants = require(script.Parent.K0KnightMixamoVariants)
local channels = Clips.channels
local rest, guard = {}, {}
local function angles(x,y,z) return Vector3.new(x or 0,y or 0,z or 0) end
for classId, source in pairs(Clips.rest) do
 rest[classId], guard[classId] = {}, {}
 for _, channel in ipairs(channels) do
  rest[classId][channel] = angles(unpack(source[channel]))
  guard[classId][channel] = angles(unpack(Clips.guard[classId][channel]))
 end
end

-- Monotone cubic Hermite in authored angle space. Unlike per-segment ease-in/
-- ease-out, the blade retains velocity through contact. Slopes are shared by
-- adjacent segments; changing direction at a loaded pose remains intentional.
local function tangent(values, times, i, channel, axis)
 if i == 1 or i == #values then return 0 end
 local left, right = times[i]-times[i-1], times[i+1]-times[i]
 local a = (values[i][channel][axis]-values[i-1][channel][axis])/left
 local b = (values[i+1][channel][axis]-values[i][channel][axis])/right
 if a*b <= 0 then return 0 end
 local w1,w2=2*right+left,right+2*left
 return (w1+w2)/(w1/a+w2/b)
end
local function frame(values, times, age, entrySlope, exitSlope)
 local segment = 1
 for i=1,#times-1 do if age >= times[i] then segment=i end end
 local span=times[segment+1]-times[segment]
 local u=math.clamp((age-times[segment])/span,0,1)
 local u2,u3=u*u,u*u*u
 local result={angles={}}
 for _,channel in ipairs(channels) do
  local components={}
  for _,axis in ipairs({"X","Y","Z"}) do
   local a,b=values[segment][channel][axis],values[segment+1][channel][axis]
   local m0=segment==1 and entrySlope and entrySlope[channel][axis] or tangent(values,times,segment,channel,axis)
   local m1=segment==#values-1 and exitSlope and exitSlope[channel][axis] or tangent(values,times,segment+1,channel,axis)
   table.insert(components,(2*u3-3*u2+1)*a+(u3-2*u2+u)*span*m0+(-2*u3+3*u2)*b+(u3-u2)*span*m1)
  end
  result.angles[channel]=angles(unpack(components))
  result[channel]=rotation(unpack(components))
 end
 return result
end

local function definitionFor(classId,combo,skillId)
 if skillId then
  if classId=="knight" and skillId=="knight.skill.thrust" then
   return Config.BasicAttackProfiles.knight.attacks[3],KnightThrust
  end
  if classId=="knight" and skillId=="knight.common.whirlwind" then
   return Config.Skills.knight[2],KnightVariants["knight.mixamo.wide"]
  end
  if classId=="knight" and KnightVariants[skillId] then
   local variant=KnightVariants[skillId]
   return Config.BasicAttackProfiles.knight.attacks[variant.combo],variant
  end
  if classId=="dwarf" and DwarfMixamo.variants[skillId] then
   local variant=DwarfMixamo.variants[skillId]
   return Config.Skills.dwarf[variant.baseSkillIndex or 1],variant
  end
  local clip=classId=="dwarf" and DwarfMixamo.skills[skillId] or Clips.skills and Clips.skills[skillId]
  if not clip or clip.classId~=classId then return nil end
  for _,skill in ipairs(Config.Skills[classId] or {}) do
   if skill.id==skillId then return skill,clip end
  end
  return nil
 end
 local profile=Config.BasicAttackProfiles[classId]
 if not Clips.clips[classId] or not profile then return nil end
 local index=math.clamp(math.floor(tonumber(combo) or 1),1,#profile.attacks)
 return profile.attacks[index],classId=="dwarf" and DwarfMixamo.basics[index]
  or classId=="knight" and KnightReference[index] or Clips.clips[classId][index]
end

-- The exported Bezier handles have one-third interval lengths, so each
-- Blender segment is exactly a cubic Hermite segment in seconds/degrees.
local function sampleAxis(keys, age)
 local segment, last = 1, #keys-1
 while segment < last do
  local middle = math.ceil((segment+last)/2)
  if age >= keys[middle][1] then segment = middle else last = middle-1 end
 end
 local a,b=keys[segment],keys[segment+1]
 local span=b[1]-a[1]
 local u=math.clamp((age-a[1])/span,0,1)
 local u2,u3=u*u,u*u*u
 return (2*u3-3*u2+1)*a[2]+(u3-2*u2+u)*span*a[3]
  +(-2*u3+3*u2)*b[2]+(u3-u2)*span*b[3]
end
function Motion.sample(classId, combo, age, entry, entrySlope, skillId, rigType, entryTurn, entryAcceleration)
 local definition,clip=definitionFor(classId,combo,skillId)
 if not definition or type(age)~="number" or age~=age then return nil end
 local w,a,r=definition.windup,definition.active,definition.recovery
 local total,impact=w+a+r,w+(definition.hitDelay or 0)
 -- Retiming anchors preserve contact if combat timing is adjusted later.
 local opening=w*(clip.entryFraction or .45)
 local current={0,opening,impact,w+a+r*.15,total}
 local authored={0,clip.entryUntil,clip.windup+clip.hitDelay,clip.windup+clip.active+clip.recovery*.15,clip.duration}
 local section=1
 for i=1,4 do if age>=current[i] then section=i end end
 local ratio=math.clamp((age-current[section])/(current[section+1]-current[section]),0,1)
 local time=authored[section]+(authored[section+1]-authored[section])*ratio
 local result={angles={}}
 local u=math.clamp(age/opening,0,1);local u2,u3=u*u,u*u*u
 local curves=rigType==Enum.HumanoidRigType.R6 and (clip.r6Curves or clip.curves) or clip.curves
 for _,channel in ipairs(channels) do
  local v={}
  for axis,name in ipairs({"X","Y","Z"}) do
   local value=sampleAxis(curves[channel][axis],time)
   if channel=="torso" and axis==2 and clip.basicTurn then
    -- Aim the owned broad axe strokes through the server's forward cone.
    -- The correction settles with the stroke and never changes skill curves.
    local turn=rigType==Enum.HumanoidRigType.R6 and clip.basicR6Turn or clip.basicTurn
    local rise=math.clamp(time/clip.entryUntil,0,1)
    local settle=math.clamp((time-authored[4])/(clip.duration-authored[4]),0,1)
    value+=turn*rise*rise*(3-2*rise)*(1-settle*settle*(3-2*settle))
   end
   if entry and age<opening then
    value+=(2*u3-3*u2+1)*(entry[channel][name]-rest[classId][channel][name])
     +(u3-2*u2+u)*opening*(entrySlope and entrySlope[channel][name] or 0)
    if entryAcceleration then
     local keys=curves[channel][axis]
     local first,nextKey=keys[1],keys[2]
     local span=nextKey[1]-first[1]
     local baseAcceleration=6*(nextKey[2]-first[2])/(span*span)-(4*first[3]+2*nextKey[3])/span
     -- Curve derivatives are in authored seconds; convert to this action clock.
     baseAcceleration*=(clip.entryUntil/opening)^2
     local delta=entry[channel][name]-rest[classId][channel][name]
     local slope=entrySlope and entrySlope[channel][name] or 0
     local acceleration=baseAcceleration-6*delta/(opening*opening)-4*slope/opening
     -- Match outgoing acceleration as well as pose/velocity. The correction
     -- and its first two derivatives vanish at the end of anticipation.
     value+=.5*age*age*(1-u)^3*(entryAcceleration[channel][name]-acceleration)
    end
   end
   v[axis]=value
  end
  result.angles[channel]=angles(unpack(v));result[channel]=rotation(unpack(v))
 end
 result.cutting=not definition.ranged and age>=impact-math.min(.085,w*.34) and age<=w+a and age<total
 -- The forward-facing held axe turns into the previously authored strike
 -- orientation during anticipation, before the cutting interval begins.
 if classId=="dwarf" then
  -- Keep the grip orientation when chaining attacks. Resetting this separate
  -- yaw layer used to snap the axe by 110 degrees even though the arm joined.
  local from=entryTurn or 0
  result.axeStrikeTurn=from+(1-from)*u2*(3-2*u)
  if clip.returnToIdle then
   -- Unwind the socket with the arm during authored recovery, never later
   -- while the hand is already in its idle position.
   local settle=math.clamp((age-current[4])/(total-current[4]),0,1)
   result.axeStrikeTurn*=1-settle*settle*(3-2*settle)
  end
 end
 if classId=="dwarf" and not skillId and not clip.disableR6FollowAcross then
  -- R6 has no elbow/wrist segments, so its shorter rigid arm needs a
  -- little more cross-body follow-through after the contact interval.
  local across=math.clamp((age-impact-.005)/.065,0,1)
  local release=math.clamp((age-.29)/(total-.29),0,1)
  result.r6FollowAcross=across*across*(3-2*across)*(1-release*release*(3-2*release))
 end
 if clip.rootLift and rigType~=Enum.HumanoidRigType.R6 then
  result.root=CFrame.new(0,sampleAxis(clip.rootLift,time),0)
 end
 if classId=="knight" and skillId=="knight.common.whirlwind" then
  -- Ease into the turn during anticipation and coast into recovery.
  -- At 30 Hz a linear spin confined to Active skipped 67 degrees per frame.
  local lead,follow=w*.52,r*.4
  local u=math.clamp((age-w+lead)/(lead+a+follow),0,1)
  local turn=u*u*(3-2*u)
  result.root=CFrame.Angles(0,-2*math.pi*turn,0)
 end
 return result
end

-- Carry the follow-through into a compact ready pose. This is presentation
-- only: there is no advance to the next stroke until its server start arrives.
-- The sword stays low after the downcut, then opens out for the level sweep.
-- The axe takes longer to turn over and keeps its grip through both joins.
local carries = {
 knight = {
  {right=angles(-11,56,54), torso=angles(-12,21,1), elbow=angles(21), weapon=angles(-103)},
  {right=angles(61,6,-19), torso=angles(3,-24,-2), elbow=angles(51), weapon=angles(-109,0,-14)},
  {right=angles(55,9,3), torso=angles(3,-7,-2), elbow=angles(32), weapon=angles(-93)},
 },
 dwarf = {
  {right=angles(-22,38,35), torso=angles(-15,16,-3), elbow=angles(10), wrist=angles(5,-13,10), weapon=angles(-73,14,80)},
  {right=angles(61,47,37), torso=angles(3,42,3), elbow=angles(38), weapon=angles(-13,15,61)},
  {right=angles(20,-30,79), torso=angles(-8,16,-2), elbow=angles(40), weapon=angles(-111,14,18)},
 },
}

-- R6 has a single rigid arm. Its authored shoulder and grip basis differ
-- from the segmented R15 poses, particularly on the axe backhand.
local rigidCarries = {
 knight = {
  {right=angles(35,29,10), torso=angles(-10,22,3), weapon=angles(-102)},
  {right=angles(85,-14,-18), torso=angles(5,-26,-4), weapon=angles(-101,0,-27)},
  {right=angles(71,1,-9), torso=angles(3,-10,-2), weapon=angles(-90)},
 },
 dwarf = {
  {right=angles(83,16,-11), torso=angles(1,-5,-2), weapon=angles(-112)},
  {right=angles(79,20,-10), torso=angles(-1,2,1), weapon=angles(-122)},
  {right=angles(84,18,-10), torso=angles(-2,8,1), weapon=angles(-113)},
 },
}

-- Reach rest before the layer expires, even at 30 Hz and double speed.
local settleTime, releaseTime = .34, .42
local function recovery(record, d, total, age)
 local classId, combo = record.classId, record.combo
 local activeEnd = d.windup+d.active
 -- Brake the axe backhand before the source skill's shoulder winds around,
 -- and the sword sweep before its long baked hold at guard.
 local brake = activeEnd + .08*d.recovery
 if classId=="dwarf" and combo==2 and record.rigType~=Enum.HumanoidRigType.R6 then
  brake=activeEnd-.39*d.active
 end
 if classId=="knight" and combo==3 then brake=d.windup+.85*d.active end
 if age<brake then return nil end
 local span=math.min(.06,(total-brake)*.25)
 if age<brake+span then
  local t=age-brake
  local pose=Motion.sample(classId,combo,brake+t*(1-.5*t/span),nil,nil,nil,record.rigType)
  -- The source clip can already be unwinding the grip here. Hold its yaw
  -- through braking so the ready curve doesn't snap it back to full turn.
  if classId=="dwarf" then pose.axeStrikeTurn=1 end
  pose.cutting=age<=activeEnd
  return pose
 end
 if not record.recovery then
  local follow=Motion.sample(classId,combo,brake+.5*span,nil,nil,nil,record.rigType).angles
  local ready={}
  local carry=(record.rigType==Enum.HumanoidRigType.R6 and rigidCarries or carries)[classId][combo]
  for _,channel in ipairs(channels) do
   ready[channel]=carry[channel] or follow[channel]:Lerp(rest[classId][channel],.55)
  end
  record.recovery={follow,ready,rest[classId]}
 end
 local pose=frame(record.recovery,{brake+span,total,total+settleTime},age)
 pose.cutting=age<=activeEnd
 if classId=="dwarf" then
  local u=math.clamp((age-total)/settleTime,0,1)
  pose.axeStrikeTurn=1-u*u*(3-2*u)
 end
 return pose
end

-- Join the actual outgoing pose directly to the next loaded pose. Adding
-- the new clip's idle windup here would dip the hand twice between strokes.
local function join(record,d,clip,age)
 local opening=d.windup*(clip.entryFraction or .45)
 if age>=opening then return nil end
 if not record.loaded then
  local function at(t)
   return Motion.sample(record.classId,record.combo,t,nil,nil,nil,record.rigType).angles
  end
  record.loaded=at(opening)
  local after=at(opening+.0001)
  record.exitSlope={}
  for _,channel in ipairs(channels) do
   record.exitSlope[channel]=(after[channel]-record.loaded[channel])/.0001
  end
 end
 local pose=frame({record.entry,record.loaded},{0,opening},age,record.entrySlope,record.exitSlope)
 local u=math.clamp(age/opening,0,1)
 if record.classId=="dwarf" then
  pose.axeStrikeTurn=record.entryTurn+(1-record.entryTurn)*u*u*(3-2*u)
   +record.turnSlope*opening*u*(1-u)^2
 end
 pose.cutting=false
 return pose
end

-- The imported combo crosses behind the back after the first contact.
-- For the two single impacts keep the head in front through the low catch.
local function axePose(chest,arm,bend,grip,free,brace)
 local key=table.clone(rest.dwarf)
 key.torso=chest
 key.neck=chest*-.58
 key.right=arm
 key.elbow=angles(bend)
 key.weapon=angles(grip)
 key.left=free
 key.leftElbow=angles(brace)
 return key
end

local gather=axePose(angles(3,-9,3),angles(53,5,19),34,-66,angles(45,-23,-14),35)
local high=axePose(angles(10,-11,3),angles(122,19,8),28,-128,angles(90,-35,-9),28)
local drive=axePose(angles(-6,3,0),angles(93,0,-4),19,-128,angles(63,-19,-14),22)
local catch=axePose(angles(-25,15,-4),angles(69,0,-9),9,-128,angles(7,9,-24),19)
local land=axePose(angles(-30,10,-3),angles(68,0,-7),7,-128,angles(23,-18,-19),27)
local lift=axePose(angles(-9,7,-3),angles(42,-3,4),18,-81,angles(16,-8,-8),24)
local function dwarfStrike(record,d,age)
 local slam=record.skillId=="dwarf.common.ground"
 local contact=d.windup+d.hitDelay
 local ending=d.windup+d.active
 local total=ending+d.recovery
 if not record.strike then
  local loaded=contact*(slam and .55 or .68)
  record.strike={
   keys={record.entry,gather,high,drive,slam and land or catch,lift,rest.dwarf},
   times={0,loaded*.47,loaded,contact-(slam and .091 or .105),contact+.034,ending+d.recovery*.38,total},
   loaded=loaded,
  }
 end
 local track=record.strike
 local pose=frame(track.keys,track.times,age,record.entrySlope)
 local function blend(u)
  u=math.clamp(u,0,1)
  return u*u*(3-2*u)
 end
 local grip=82/110
 pose.axeStrikeTurn=(record.entryTurn+(grip-record.entryTurn)*blend(age/track.loaded))
  *(1-blend((age-ending)/d.recovery))
 pose.cutting=age>=contact-.11 and age<=ending
 if slam then
  -- Lift the rig only. One ballistic arc replaces the midair hold.
  local u=math.clamp(age/contact,0,1)
  pose.root=CFrame.new(0,4*1.16*u*(1-u),0)
 end
 return pose
end

-- Continue from the last accepted action's evaluated pose, including a new
-- attack accepted during recovery. A late observer needs no frame history to
-- reproduce an isolated strike, and playback never accumulates frame delta.
local function presentation(record, now)
 local d,clip=definitionFor(record.classId,record.combo,record.skillId)
 local total=d.windup+d.active+d.recovery
 local age=(now-record.started)*(record.rate or 1)
 if record.skillId=="dwarf.common.overhead" or record.skillId=="dwarf.common.ground" then
  return dwarfStrike(record,d,age)
 end
 if not record.skillId and carries[record.classId] and carries[record.classId][record.combo] then
  local pose=recovery(record,d,total,age) or (record.chained and join(record,d,clip,age))
  if pose then return pose end
 end
 if age<=total then return Motion.sample(record.classId,record.combo,age,record.entry,record.entrySlope,record.skillId,record.rigType,record.entryTurn,record.entryAcceleration) end
 local result=record.classId=="dwarf"
  and frame({rest.dwarf,rest.dwarf},{0,.42},age-total)
  or frame({guard[record.classId],guard[record.classId],rest[record.classId]}, {0,.10,.42}, age-total)
 result.cutting=false
 if record.classId=="dwarf" then
  result.axeStrikeTurn=0
 end
 return result
end

function Motion.forCharacter(character, now)
 local classId=character:GetAttribute("K0ClassId")
 local mode=character:GetAttribute("K0State")
 local skillId=character:GetAttribute("K0SkillId")
 if not Clips.clips[classId] or (mode~="Attack" and mode~="Idle")
  or (skillId and not definitionFor(classId,1,skillId)) or character:GetAttribute("TLTDeathFalling") then
  actions[character]=nil;return nil
 end
 local previous=actions[character]
 if mode=="Idle" then
  if not previous or previous.classId~=classId then return nil end
  local d=definitionFor(classId,previous.combo,previous.skillId)
  if (now-previous.started)*(previous.rate or 1)>d.windup+d.active+d.recovery+releaseTime then actions[character]=nil;return nil end
  return presentation(previous,now)
 end
 local started=character:GetAttribute("K0AttackStartedAt")
 local combo=character:GetAttribute("K0Combo")
 if type(started)~="number" then actions[character]=nil;return nil end
 if not previous or previous.started~=started or previous.classId~=classId or previous.combo~=combo or previous.skillId~=skillId then
  local rate=not skillId and (character:GetAttribute("K0BasicAttackRate") or 1) or 1
  local entry,entrySlope,entryTurn,entryAcceleration=rest[classId],nil,0,nil
  local chained,turnSlope=false,0
  if previous and previous.classId==classId and started>=previous.started then
   local prior=definitionFor(classId,previous.combo,previous.skillId)
   chained=not skillId and not previous.skillId and (started-previous.started)*previous.rate
    < prior.windup+prior.active+prior.recovery+settleTime
   local previousPose=presentation(previous,started)
   entry,entryTurn=previousPose.angles,previousPose.axeStrikeTurn or 0
   local before,after=presentation(previous,started-.0001),presentation(previous,started+.0001)
   if chained and entryTurn>0 and entryTurn<1 then
    turnSlope=(after.axeStrikeTurn-before.axeStrikeTurn)/(.0002*rate)
   end
   entrySlope,entryAcceleration={},classId=="dwarf" and not chained and {} or nil
   for _,channel in ipairs(channels) do
    entrySlope[channel]=(after.angles[channel]-before.angles[channel])/(.0002*rate)
    if entryAcceleration then entryAcceleration[channel]=(after.angles[channel]-2*entry[channel]+before.angles[channel])/(.0001*rate)^2 end
   end
  end
  local humanoid=character:FindFirstChildOfClass("Humanoid")
  previous={chained=chained,turnSlope=turnSlope,classId=classId,combo=combo,skillId=skillId,started=started,entry=entry,entrySlope=entrySlope,entryAcceleration=entryAcceleration,entryTurn=entryTurn,rigType=humanoid and humanoid.RigType,rate=rate}
  actions[character]=previous
 end
 return presentation(previous,now)
end

return Motion
