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
-- The two vertical cuts have a slow crossing between fast shoulders.
-- Borrow time from the approach and exit, keeping both ends and the
-- contact on the original clock. The sweep starts rotating earlier.
local function swordTime(combo, age, opening, impact, active)
 if age <= opening then return age end
 local offset = age - impact
 local span = offset < 0 and impact - opening or active * .8
 local u = math.min(1, math.abs(offset) / span)
 if combo == 3 then
  return age + (offset < 0 and span * 2.25 * u^2 * (1-u)^2 or 0)
 end
 return age + offset * .82 * (1-u)^3
end

function Motion.sample(classId, combo, age, entry, entrySlope, skillId, rigType, entryTurn, entryAcceleration)
 local definition,clip=definitionFor(classId,combo,skillId)
 if not definition or type(age)~="number" or age~=age then return nil end
 local w,a,r=definition.windup,definition.active,definition.recovery
 local total,impact=w+a+r,w+(definition.hitDelay or 0)
 -- Retiming anchors preserve contact if combat timing is adjusted later.
 local actionAge=age
 local opening=w*(clip.entryFraction or .45)
 if classId=="knight" and not skillId then age=swordTime(combo,age,opening,impact,a) end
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
 result.cutting=not definition.ranged and actionAge>=impact-math.min(.085,w*.34) and actionAge<=w+a and actionAge<total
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
local carries = {
 knight = {
  {right=angles(-11,56,54), torso=angles(-12,21,1), elbow=angles(21), weapon=angles(-103)},
  {right=angles(61,6,-19), torso=angles(3,-24,-2), elbow=angles(51), weapon=angles(-109,0,-14)},
  {right=angles(55,9,3), torso=angles(3,-7,-2), elbow=angles(32), weapon=angles(-93)},
 },
}

-- R6 has a single rigid arm. Its authored shoulder and grip basis differ
-- from the segmented R15 poses, especially on the rising cut.
local rigidCarries = {
 knight = {
  {right=angles(35,29,10), torso=angles(-10,22,3), weapon=angles(-102)},
  {right=angles(85,-14,-18), torso=angles(5,-26,-4), weapon=angles(-101,0,-27)},
  {right=angles(71,1,-9), torso=angles(3,-10,-2), weapon=angles(-90)},
 },
}

-- Reach rest before the layer expires, even at 30 Hz and double speed.
local settleTime, releaseTime = .34, .42
local function recovery(record, d, total, age)
 local classId, combo = record.classId, record.combo
 local activeEnd = d.windup+d.active
 -- Brake the sword sweep before its long baked hold at guard.
 local brake = activeEnd + .08*d.recovery
 if classId=="knight" and combo==3 then brake=d.windup+.85*d.active end
 if age<brake then return nil end
 local span=math.min(.06,(total-brake)*.25)
 if age<brake+span then
  local t=age-brake
  local pose=Motion.sample(classId,combo,brake+t*(1-.5*t/span),nil,nil,nil,record.rigType)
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
 pose.cutting=false
 return pose
end

-- Keys fitted against the original TD AxeCuttingEdge and AxeCuttingDirection
-- attachments. The same cuts work with a hinged forearm and a rigid R6 arm.
-- Each row goes from the loaded side, through drive/contact, into catch
-- and carry. The free hand retreats before the axe crosses the chest.
local function axeKey(chest, shoulder, rigidArm, bend, wrist, free, brace)
 local key=table.clone(rest.dwarf)
 key.torso, key.neck=chest, chest*-.68
 key.right, key.elbow, key.wrist=shoulder, angles(bend), wrist
 key.rigidArm=rigidArm
 key.left, key.leftElbow=free, angles(brace)
 return key
end
-- Pitch the handle out of carry once. Undo the held socket's inward yaw
-- while pitching it, then restore it. Every basic cut shares this grip.
local axeGrip=rotation(0,-20,0)*rotation(-88)*rotation(0,20,0)
local axeCuts={
 {
  load=.55, drive=.090, follow=.062, catch=.135,
  axeKey(angles(16,-34,0),angles(71,-18,-22),angles(106,-48,-12),35,angles(-2,-18,-5),angles(55,-15,-16),32),
  axeKey(angles(7,-5.1,0.8),angles(74.7,-17.3,-11.2),angles(82.6,-35.3,-10.6),18.3,angles(-16,-17.1,-3.4),angles(42,-8,-15),29),
  axeKey(angles(-8.8,17.3,-0.6),angles(54.5,-17.3,-14),angles(57.3,-32.2,-15.4),13.9,angles(-5.1,-12,-2.2),angles(14,4,-22),25),
  axeKey(angles(-17.6,34.9,-8.2),angles(37.5,-18.8,-18.4),angles(40.9,-34.1,-17.3),18,angles(-4.7,-12.3,-2.2),angles(-9,8,-28),19),
  axeKey(angles(-22,43,-9),angles(20,-4,-29),angles(20,-26,-31),20,angles(-9,-19,-5),angles(-17,9,-26),15),
  axeKey(angles(-17,35,-10),angles(11,0,-52),angles(16,-41,-53),32,angles(10,-25,-4),angles(-9,9,-26),17),
 },
 {
  load=.54, drive=.082, follow=.075, catch=.14,
  axeKey(angles(1,34,0),angles(57,42,27),angles(79,72,10),33,angles(-12,21,-2),angles(-12,14,-34),26),
  axeKey(angles(4.3,13.9,6.1),angles(55.7,47.4,26.2),angles(44,61.1,32.7),19.3,angles(-12.7,18.1,0),angles(0,12,-28),25),
  axeKey(angles(-6.9,20.5,17.2),angles(44.2,32.3,36.3),angles(26.2,31.8,43.9),6,angles(-18.5,8.3,4.7),angles(22,5,-24),26),
  axeKey(angles(-19,7.5,11),angles(40.3,23,47.6),angles(25.3,24.4,54.1),14.9,angles(-20.9,15.7,9.1),angles(38,-8,-15),28),
  axeKey(angles(-11,-29,11),angles(22,2,50),angles(8,11,52),19,angles(-18,19,5),angles(46,-14,-12),33),
  axeKey(angles(0,-29,6),angles(31,-5,31),angles(33,20,35),26,angles(-2,23,1),angles(45,-10,-13),31),
 },
 {
  load=.59, drive=.106, follow=.084, catch=.175,
  axeKey(angles(11,-42,4),angles(50,-32,-28),angles(87,-71,-9),34,angles(-3,-25,-6),angles(56,-13,-18),33),
  axeKey(angles(1.4,-12.1,1.4),angles(59.7,-38.1,-26.8),angles(63,-63.7,-26.7),17.8,angles(-13.8,-24,-6.1),angles(38,-9,-15),31),
  axeKey(angles(-9.7,20,-4.7),angles(53.5,-29.9,-30.5),angles(50.7,-53.3,-34.7),11.2,angles(0.7,-21.9,-4.8),angles(13,4,-20),24),
  axeKey(angles(-15.3,43.7,-9),angles(41.7,-19.7,-35.9),angles(41.1,-41.4,-40.9),17.7,angles(0.7,-18.9,-7.5),angles(-9,9,-31),18),
  axeKey(angles(-17,59,-8),angles(22,10,-46),angles(17,-17,-51),23,angles(-4,-24,-6),angles(-18,11,-29),16),
  axeKey(angles(-8,22,-5),angles(14,8,-29),angles(33,-14,-32),30,angles(6,-9,-4),angles(14,4,-15),28),
 },
}
local function ease(x)
 x=math.clamp(x,0,1)
 return x*x*(3-2*x)
end
local function gripFrame(turn, v)
 return rotation(0,-110*turn,0)*rotation(v.X,v.Y,v.Z)
end

local function axeBasic(record,d,age,total)
 local cut=axeCuts[record.combo] or axeCuts[1]
 local contact=d.windup+(d.hitDelay or 0)
 local loaded=contact*cut.load
 if not record.track then
  local keys={record.entry}
  for _,key in ipairs(cut) do
   local pose=key
   if record.rigType==Enum.HumanoidRigType.R6 then
    pose=table.clone(key)
    pose.right=key.rigidArm
   end
   table.insert(keys,pose)
  end
  table.insert(keys,rest.dwarf)
  record.track={
   keys=keys, times={0,loaded,contact-cut.drive,contact,contact+cut.follow,contact+cut.catch,total,total+settleTime},
   startGrip=gripFrame(record.entryTurn,record.entry.weapon), grip=axeGrip,
  }
 end
 local track=record.track
 local pose=frame(track.keys,track.times,age,record.entrySlope)
 -- Roll the forearm into the return stroke, never the axe in the palm.
 -- Interpolate the composed socket only on entry and on release to idle.
 local load=ease(age/loaded)
 local settle=ease((age-total)/settleTime)
 local turn=(record.entryTurn+(1-record.entryTurn)*load)*(1-settle)
 local socket=track.startGrip:Lerp(track.grip,load):Lerp(CFrame.identity,settle)
 pose.axeStrikeTurn=turn
 pose.weapon=rotation(0,110*turn,0)*socket
 local x,y,z=pose.weapon:ToEulerAnglesXYZ()
 pose.angles.weapon=angles(math.deg(x),math.deg(y),math.deg(z))
 pose.cutting=age>=contact-cut.drive and age<=contact+cut.follow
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
local function actionPose(record, d, clip, age)
 local total=d.windup+d.active+d.recovery
 if record.classId=="dwarf" and not record.skillId then
  return axeBasic(record,d,age,total)
 end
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

local function presentation(record, now)
 local d,clip=definitionFor(record.classId,record.combo,record.skillId)
 local age=(now-record.started)*(record.rate or 1)
 local pose=actionPose(record,d,clip,age)
 if record.fromGrip then
  -- Choose one shortest arc at the handoff. Recalculating against a moving
  -- target every frame could flip direction halfway through the turn.
  local duration=math.min(.22,d.windup*.55)
  if age<duration then
   if not record.toGrip then
    local target=actionPose(record,d,clip,duration)
    record.toGrip=rotation(0,-110*target.axeStrikeTurn,0)*target.weapon
   end
   local u=age/duration
   local grip=record.fromGrip:Lerp(record.toGrip,ease(u))
   local current=rotation(0,-110*pose.axeStrikeTurn,0)*pose.weapon
   grip=grip:Lerp(current,ease((u-.72)/.28))
   pose.weapon=rotation(0,110*pose.axeStrikeTurn,0)*grip
   pose.blendingGrip=true
  end
 end
 return pose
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
  local chained,fromGrip=false,nil
  if previous and previous.classId==classId and started>=previous.started then
   local prior=definitionFor(classId,previous.combo,previous.skillId)
   chained=not skillId and not previous.skillId and (started-previous.started)*previous.rate
    < prior.windup+prior.active+prior.recovery+settleTime
   local previousPose=presentation(previous,started)
   entry,entryTurn=previousPose.angles,previousPose.axeStrikeTurn or 0
   local before,after=presentation(previous,started-.0001),presentation(previous,started+.0001)
   entrySlope,entryAcceleration={},classId=="dwarf" and not chained and {} or nil
   for _,channel in ipairs(channels) do
    if classId=="dwarf" and (not previous.skillId or previousPose.blendingGrip) and channel=="weapon" then
     -- Euler angles wrap during the second cut's return. Never differentiate
     -- those angles across ±180 degrees. A second skill can interrupt the
     -- first blend, in which case only the composed socket is authoritative.
     entrySlope.weapon=Vector3.zero
     if entryAcceleration then entryAcceleration.weapon=Vector3.zero end
     if skillId then
      fromGrip=rotation(0,-110*entryTurn,0)*previousPose.weapon
      entry.weapon,entryTurn=Vector3.zero,0
     end
     continue
    end
    entrySlope[channel]=(after.angles[channel]-before.angles[channel])/(.0002*rate)
    if entryAcceleration then entryAcceleration[channel]=(after.angles[channel]-2*entry[channel]+before.angles[channel])/(.0001*rate)^2 end
   end
  end
  local humanoid=character:FindFirstChildOfClass("Humanoid")
  previous={chained=chained,fromGrip=fromGrip,classId=classId,combo=combo,skillId=skillId,started=started,entry=entry,entrySlope=entrySlope,entryAcceleration=entryAcceleration,entryTurn=entryTurn,rigType=humanoid and humanoid.RigType,rate=rate}
  actions[character]=previous
 end
 return presentation(previous,now)
end

return Motion
