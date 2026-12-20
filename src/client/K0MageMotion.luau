-- Original Blender MCP animation curves. Only accepted server action time is
-- sampled; this module never moves the root or authorizes hits/projectiles.
local Config=require(game.ReplicatedStorage.Shared.K0Config)
local Presentation=require(game.ReplicatedStorage.Shared.SkillPresentation)
local Gestures=require(script.Parent.RangedActionPoses)
local Clips=require(script.Parent.K0MageClips)
local Motion={}
local records=setmetatable({},{__mode="k"})
local function finite(v) return type(v)=="number" and v==v and math.abs(v)<math.huge end
local function axis(keys,t)
 local i=1
 for n=1,#keys-1 do if t>=keys[n][1] then i=n end end
 local a,b=keys[i],keys[i+1];local h=b[1]-a[1]
 local u=math.clamp((t-a[1])/h,0,1);local u2,u3=u*u,u*u*u
 return (2*u3-3*u2+1)*a[2]+(u3-2*u2+u)*h*a[3]+(-2*u3+3*u2)*b[2]+(u3-u2)*h*b[3]
end
function Motion.profile(d)
 if d.id=="mage.common.water_ball" or (d.element=="water" and d.form=="projectile") then return "water_orb" end
 if d.shield or d.form=="self" then return "ward" end
 if d.ultimate or (d.form=="ground" and d.windup>=.65) then return "elemental_heavy" end
 if d.id=="mage.common.gravity" or d.form=="ground" or d.form=="area" then return "ground_area" end
 return "arcane_bolt"
end
function Motion.definition(skillId,kind)
 if not skillId and kind~="Arcane" then return Config.BasicAttackProfiles.mage.attacks[1],"staff_strike" end
 for _,d in ipairs(Config.Skills.mage) do
  if d.id==skillId or not skillId and d.id=="mage.common.mana_bolt" then return d,Motion.profile(d) end
 end
end
function Motion.raw(profile,t)
 local clip=Clips.clips[profile];if not clip or not finite(t) then return nil end
 local pose={angles={},focus=math.clamp(axis(clip.curves.focus,t),0,1),profile=profile}
 for _,c in ipairs(Clips.channels) do
  local curves=clip.curves[c];local v=Vector3.new(axis(curves[1],t),axis(curves[2],t),axis(curves[3],t))
  pose.angles[c]=v;pose[c]=CFrame.Angles(math.rad(v.X),math.rad(v.Y),math.rad(v.Z))
 end
 return pose
end
local rest=Motion.raw("staff_strike",0)
-- The staff crown is almost three studs beyond the hand. Raising arm and
-- crown together used to send it behind the spine, followed by a whip
-- through the entire target in one frame. Start turning the grip as the
-- chest loads, then let the arm pass it. The impact keys retain the original
-- socket pose. Keys are clip seconds, XYZ degrees and degrees per second.
local v,zero=Vector3.new,Vector3.zero
local strike={
 torso={
  {0,zero,zero},{.16,v(6,-22,-4),zero},{.32,v(-6,15,3),v(-95,320,49)},
  {.425,v(-11,37,6),zero},{.84,zero,zero},
 },
 right={
  {0,rest.angles.right,zero},{.18,v(79,-21,26),v(0,60,0)},{.32,v(70,25,7),v(-200,330,-90)},
  {.44,v(46,50,10),v(-100,0,40)},{.84,rest.angles.right,zero},
 },
 weapon={
  {0,zero,zero},{.16,v(-88,-3,-9),v(-360,0,15)},{.32,v(-148,0,9),v(-300,0,28)},
  {.405,v(-156,0,6),zero},{.84,zero,zero},
 },
}

-- The original .72 key is the extended cast. Passing .82 on every pulse
-- was retracting the entire staff in 45 ms only to raise it again.
local function castRelease(d,age)
 local pulse,since=Presentation.beat(d,age)
 local channel=d.form=="ground" or d.form=="area"
 local more=pulse<(d.pulses or 1)
 local span=more and d.interval or d.active+d.recovery-(d.hitDelay or 0)-(pulse-1)*(d.interval or 0)
 local push=math.min(channel and .08 or .065,span*.4)
 if since<push then
  local u=since/push
  return .65+.07*u*(2-u)
 end
 local u=math.clamp((since-push)/(span-push),0,1)
 if not more then return .72+.28*u^1.4 end
 -- Between pulses keep the hand high, pull back and drive to .65 again.
 local reset=channel and .60 or .56
 local s=math.min(u,1-u)*2
 local from=u<.5 and .72 or .65
 return from+(reset-from)*s*s*(3-2*s)
end

function Motion.sample(d,profile,age,entry,entrySlope)
 if not d or not finite(age) then return nil end
 local w,a,r=d.windup,d.active,d.recovery
 local t
 if profile=="staff_strike" then
  t=age<w and .65*math.clamp(age/w,0,1)
   or age<w+a and .65+.17*math.clamp((age-w)/a,0,1)
   or .82+.18*math.clamp((age-w-a)/r,0,1)
 else
  local contact=w+(d.hitDelay or 0)
  if age<contact then
   local u=math.clamp(age/contact,0,1)
   local lead=(profile=="ground_area" or profile=="elemental_heavy") and .55 or .35
   t=.65*(u+lead*u*u*(1-u))
  else
   t=castRelease(d,age)
  end
 end
 local pose=Motion.raw(profile,t);if not pose then return nil end
 Gestures.mage(pose,d,profile,age)
 if profile=="staff_strike" then
  local time=age<w and .32*age/w or .32+.52*(age-w)/(a+r)
  for joint,keys in pairs(strike) do
   local angle=axis(keys,time)
   pose.angles[joint]=angle
   pose[joint]=CFrame.Angles(math.rad(angle.X),math.rad(angle.Y),math.rad(angle.Z))
  end
 end
 local opening=w*.3
 if entry and age<opening then
  local u=math.clamp(age/opening,0,1);local u2,u3=u*u,u*u*u
  for _,c in ipairs(Clips.channels) do
   local v=pose.angles[c]+(entry.angles[c]-rest.angles[c])*(2*u3-3*u2+1)
    +(entrySlope and entrySlope[c] or Vector3.zero)*opening*(u3-2*u2+u)
   pose.angles[c]=v;pose[c]=CFrame.Angles(math.rad(v.X),math.rad(v.Y),math.rad(v.Z))
  end
  pose.focus=math.clamp(pose.focus+entry.focus*(2*u3-3*u2+1),0,1)
 end
 pose.time=t;pose.element=d.element or (d.id=="mage.common.water_ball" and "water") or (d.id=="mage.common.gravity" and "gravity") or "arcane"
 pose.cutting=profile=="staff_strike" and age>=w*.55 and age<w+a
 return pose
end
local function presentation(record,now)
 return Motion.sample(record.d,record.profile,(now-record.started)*(record.rate or 1),record.entry,record.entrySlope)
end
function Motion.forCharacter(character,now)
 local mode=character:GetAttribute("K0State")
 if character:GetAttribute("K0ClassId")~="mage" or (mode~="Attack" and mode~="Idle")
  or character:GetAttribute("TLTDeathFalling") or not finite(now) then records[character]=nil;return nil end
 local previous=records[character]
 if mode=="Attack" then
  local started=character:GetAttribute("K0AttackStartedAt")
  local d,profile=Motion.definition(character:GetAttribute("K0SkillId"),character:GetAttribute("K0AttackKind"))
  if not d or not finite(started) then records[character]=nil;return nil end
  if not previous or previous.started~=started or previous.d~=d then
   local rate=not character:GetAttribute("K0SkillId") and (character:GetAttribute("K0BasicAttackRate") or 1) or 1
   local entry,entrySlope
   if previous and started>=previous.started then
    entry=presentation(previous,started);entrySlope={}
    local before,after=presentation(previous,started-.0001),presentation(previous,started+.0001)
    for _,c in ipairs(Clips.channels) do entrySlope[c]=(after.angles[c]-before.angles[c])/(.0002*rate) end
   end
   previous={d=d,profile=profile,started=started,entry=entry,entrySlope=entrySlope,rate=rate};records[character]=previous
  end
 end
 if not previous then return Motion.raw("staff_strike",0) end
 if mode=="Idle" and now-previous.started>previous.d.windup+previous.d.active+previous.d.recovery then
  records[character]=nil;return Motion.raw("staff_strike",0)
 end
 return presentation(previous,now)
end
return Motion
