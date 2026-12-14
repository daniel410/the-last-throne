-- Synthetic accepted timestamps in an isolated local place. Resolve the hand
-- chain explicitly because Studio edit mode does not step the Animator.
assert(game.PlaceId==0 and #game.Players:GetPlayers()==0)
local Client=game.StarterPlayer.StarterPlayerScripts.Client
local Visual=require(Client.K0SwordVisual)
local Bow=require(Client.K0BowMotion)
local Melee=require(Client.AdvancedSkillMotion)
local Config=require(game.ReplicatedStorage.Shared.K0Config)
local Appearance=require(game.ServerScriptService.Server.Cosmetics.WeaponAppearance)
local report={checks=0,skills=0,guards=0,spins=0,draws=0,failures={}}
local function check(ok,label)
 report.checks+=1
 if not ok then table.insert(report.failures,label) end
end
local function distance(a,b)
 local _,angle=a:ToObjectSpace(b):ToAxisAngle()
 return math.deg(math.abs(angle))
end
local function checkSpin(d,rig)
 local function sample(at) return Melee.sample("knight",d,at,rig).root end
 for index=1,d.pulses do
  local time=d.windup+(index-1)*d.interval
  local center=sample(time)
  check(center.LookVector.Z<-.999,d.id.." faces forward at contact")
  if index<d.pulses then
   local left,right=sample(time-.001),sample(time+.001)
   local before,after=distance(left,center),distance(center,right)
   check(before>.65 and math.abs(before-after)<.05 and left.LookVector.X*right.LookVector.X<0,
    d.id.." continues turning through contact "..index)
  else
   check(distance(center,sample(time+.001))<.01,d.id.." stops on the last beat")
  end
 end
 report.spins+=1
end
local function review(c,classId,rig)
 local model=Instance.new("Model")
 model.Parent=c
 local weapon=assert(Appearance.attachInto(model,c,classId))
 local shield=classId=="knight" and assert(Appearance.attachShieldInto(model,c))
 local hand=shield and shield.joint.Part0
 local offset=hand and hand.CFrame:ToObjectSpace(shield.grip.CFrame)
 local joints={}
 for _,j in c:GetDescendants() do
  if (j:IsA("Motor6D") or j:IsA("AnimationConstraint")) and j.Part0 and j.Part1 then joints[j.Part1]=j end
 end
 local function frame(part)
  local j=joints[part]
  return j and frame(j.Part0)*j.C0*j.Transform*j.C1:Inverse() or part.CFrame
 end
 local root=c.HumanoidRootPart.CFrame
 c:SetAttribute("K0ClassId",classId)
 c:SetAttribute("K0Combo",1)
 for i,d in Config.Skills[classId] do
  if rig==Enum.HumanoidRigType.R6 and not d.partyShield then continue end
  local kind=classId=="mage" and "Arcane" or "Basic"
  c:SetAttribute("K0State","Dodge")
  Visual.renderArms(c,1/60,99)
  c:SetAttribute("K0State","Attack")
  c:SetAttribute("K0AttackStartedAt",100)
  c:SetAttribute("K0SkillStartedAt",100)
  c:SetAttribute("K0AttackSeq",i)
  c:SetAttribute("K0SkillId",d.id)
  c:SetAttribute("K0AttackKind",kind)
  local total=d.windup+d.active+d.recovery
  local hit=d.windup+(d.hitDelay or 0)
  if classId=="elf" and (d.form=="ground" or d.effect=="aimed" or d.id=="elf.marksman.mark_breaker") then
   -- Validate the actual sampled curve even when the high shot consumes a mark.
   local mid=Bow.forCharacter(c,100+d.windup*.5)
   local expected=.59
   if d.id=="elf.magic_archer.vine_trap" then expected=.5
   elseif d.form=="ground" and d.id~="elf.magic_archer.vine_burst" then expected=.4225 end
   check(math.abs(mid.time/.8-expected)<.001,d.id.." draw timing")
   check(mid.nocked,d.id.." held until release")
   report.draws+=1
   c:SetAttribute("K0State","Dodge")
   Bow.forCharacter(c,99)
   c:SetAttribute("K0State","Attack")
  end
  local previous,peak,time,last,arc=nil,0,0,0,0
  local count=0
  local guarded=false
  for f=0,math.ceil(total*120) do
   local age=math.min(total,f/120)
   local at=100+hit+count*(d.interval or d.shotInterval or .3)
   if classId=="elf" and count<(d.pulses or d.shotCount or 1) and 100+age>=at then
    count+=1
    if d.advanced then Bow.confirmPulse(c,d.id,count,i,at,100,at)
    else
     c:SetAttribute("K0RapidShotCount",count)
     c:SetAttribute("K0RapidShotAt",at)
    end
   end
   local phase=age<d.windup and "Windup" or age<d.windup+d.active and "Active" or "Recovery"
   c:SetAttribute("K0AttackPhase",phase)
   local pose=Visual.renderArms(c,1/120,100+age)
   Visual.render(model,phase,1,1/120,kind,100+age,pose)
   if d.partyShield and age>=hit*.4 and age<=hit*.6 then
    local guard=root:ToObjectSpace(frame(hand)*offset)
    check(guard.Z<-.8 and guard.Y<1.1 and guard.LookVector.Z<-.78,rig.Name.." "..d.id.." forward guard")
    guarded=true
   end
   local current=frame(weapon.grip)
   if previous then
    last=distance(previous,current)
    if last>peak then peak=last;time=age end
    arc+=last
   end
   previous=current
  end
  if guarded then report.guards+=1 end
  if rig==Enum.HumanoidRigType.R15 then
   report.skills+=1
   print(string.format("SK %05.1f %s peak=%.3f hit=%.3f end=%.3f arc=%.1f last=%.1f",peak,d.id,time,hit,total,arc,last))
   check(arc>0 and arc<math.huge and last<2 and peak<42,d.id.." bounded travel and recovery")
   if d.id=="dwarf.common.overhead" then check(peak<25,d.id.." direct return") end
   if d.id=="knight.steel_knight.blade_storm" or d.id=="knight.steel_knight.twin_cyclone"
    or d.id=="knight.paladin.dawn_spiral" then checkSpin(d,rig) end
  end
  check(root==c.HumanoidRootPart.CFrame,d.id.." stays in place")
 end
end
for _,rig in {Enum.HumanoidRigType.R6,Enum.HumanoidRigType.R15} do
 for _,classId in {"knight","dwarf","elf","mage"} do
  if rig==Enum.HumanoidRigType.R6 and classId~="knight" then continue end
  local desc=Instance.new("HumanoidDescription")
  local c=game.Players:CreateHumanoidModelFromDescriptionAsync(desc,rig)
  desc:Destroy()
  c.Parent=workspace
  c:PivotTo(CFrame.new(0,500,0))
  local ok,err=xpcall(review,debug.traceback,c,classId,rig)
  c:Destroy()
  check(ok,err)
 end
end
check(report.skills==128 and report.guards==12 and report.spins==3 and report.draws==9,"skill coverage")
report.pass=#report.failures==0
print("SKILL_ANIMATION_NATIVE "..game.HttpService:JSONEncode(report))
assert(report.pass,report.failures[1])
