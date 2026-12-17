-- Reproduce movement faults seen during lateral casts in Studio Play.
assert(game.PlaceId==0 and #game.Players:GetPlayers()==0)
local Client=game.StarterPlayer.StarterPlayerScripts.Client
local Visual=require(Client.K0SwordVisual)
local Motion=require(Client.K0MeleeMotion)
local Config=require(game.ReplicatedStorage.Shared.K0Config)
local Appearance=require(game.ServerScriptService.Server.Cosmetics.WeaponAppearance)
local report={checks=0,failures={},maxStep=0}
local function check(ok,label)
 report.checks+=1
 if not ok then table.insert(report.failures,label) end
end

local spin=Config.Skills.knight[2]
local previous=CFrame.identity
local travel=0
for i=0,30 do
 local pose=Motion.sample("knight",1,i/30,nil,nil,spin.id,Enum.HumanoidRigType.R15)
 local step=math.deg(math.atan2(pose.root.LookVector.X,-pose.root.LookVector.Z)
  -math.atan2(previous.LookVector.X,-previous.LookVector.Z))
 step=(step+180)%360-180
 travel+=step
 report.maxStep=math.max(report.maxStep,math.abs(step))
 check(step>=-.01 and step<40,"Whirlwind 30 Hz step "..i)
 previous=pose.root
end
check(math.abs(travel-360)<.01,"Whirlwind completes one turn")

local function start(c,d,t)
 c:SetAttribute("K0State","Attack")
 c:SetAttribute("K0AttackKind",c:GetAttribute("K0ClassId")=="mage" and "Arcane" or "Basic")
 c:SetAttribute("K0SkillId",d.id)
 c:SetAttribute("K0AttackStartedAt",t)
 c:SetAttribute("K0SkillStartedAt",t)
 c:SetAttribute("K0AttackPhase","Windup")
 c:SetAttribute("K0Combo",1)
end

for _,rig in {Enum.HumanoidRigType.R15,Enum.HumanoidRigType.R6} do
 local desc=Instance.new("HumanoidDescription")
 local c=game.Players:CreateHumanoidModelFromDescriptionAsync(desc,rig)
 desc:Destroy()
 c.Parent=workspace
 c:PivotTo(CFrame.new(0,500,0))
 local root=c.HumanoidRootPart
 local origin=root.CFrame
 c:SetAttribute("K0ClassId","dwarf")
 local model=Instance.new("Model")
 model.Parent=c
 local axe=assert(Appearance.attachInto(model,c,"dwarf"))
 local joints={}
 for _,j in c:GetDescendants() do
  if (j:IsA("Motor6D") or j:IsA("AnimationConstraint")) and j.Part0 and j.Part1 then joints[j.Part1]=j end
 end
 local function frame(part)
  local j=joints[part]
  return j and frame(j.Part0)*j.C0*j.Transform*j.C1:Inverse() or part.CFrame
 end
 for _,i in {1,3} do
  local d=Config.Skills.dwarf[i]
  local t=i*10
  start(c,d,t)
  local hit=d.windup+d.hitDelay
  if i==3 then
   local torso=c:FindFirstChild("LowerTorso") or c.Torso
   local function height(age)
    Visual.renderArms(c,1/60,t+age)
    return frame(torso).Y
   end
   local base,peak,down=height(0),height(hit*.5),height(hit*.8)
   check(peak>base+.95 and down<peak-.25,rig.Name.." descends before slam")
  end
  c:SetAttribute("K0AttackPhase","Active")
  for step=0,6 do
   local now=t+hit+(d.active-d.hitDelay)*step/6
   Visual.renderArms(c,1/60,now)
   Visual.render(model,"Active",1,1/60,"Basic",now)
   local tip=origin:ToObjectSpace(frame(axe.grip)):PointToWorldSpace(axe.tip.Position)
   check(tip.Z< -2.6 and tip.Y< -1,rig.Name.." "..d.id.." low catch "..step)
   check(root.CFrame==origin,"Slam leaves physics unchanged")
  end
 end
 model:Destroy()
 if rig==Enum.HumanoidRigType.R15 then
  for i,class in {"elf","mage"} do
   local t=50+i
   local sign=i==1 and 1 or -1
   c:SetAttribute("K0ClassId",class)
   c:SetAttribute("K0State","Idle")
   c:PivotTo(origin*CFrame.Angles(0,sign*math.pi/2,0))
   Visual.renderArms(c,1/60,t-.016)
   c:PivotTo(origin)
   local facing=root.CFrame
   start(c,Config.Skills[class][1],t)
   local last=91
   for k=0,10 do
    Visual.renderArms(c,1/60,t+k/60)
    local look=facing:ToObjectSpace(frame(c.LowerTorso)).LookVector
    local yaw=sign*math.deg(math.atan2(-look.X,-look.Z))
    check(yaw<=last+.01 and last-yaw<16 and yaw>=-.01,class.." turn "..k)
    check(root.CFrame==facing,class.." visual turn leaves aim unchanged")
    last=yaw
   end
   check(math.abs(last)<.01,class.." aligned before release")
   -- An observed cast facing back along the run can straddle +/-180 degrees
   -- while the replicated heading settles. The torso must keep turning.
   local reverse=t+.5
   c:SetAttribute("K0State","Idle")
   c:PivotTo(origin)
   Visual.renderArms(c,1/60,reverse-.016)
   start(c,Config.Skills[class][1],reverse)
   local function observed(degrees,age)
    c:PivotTo(origin*CFrame.Angles(0,math.rad(degrees),0))
    Visual.renderArms(c,1/120,reverse+age)
    return frame(c.LowerTorso).LookVector
   end
   local before=observed(179*sign,.076)
   local after=observed(-179*sign,.084)
   check(before:Dot(after)>.94,class.." reverse cast crosses yaw seam without a flip")
   local finish=observed(-179*sign,.17)
   check(finish:Dot(root.CFrame.LookVector)>.999,class.." reverse cast settles on aim")
  end
 end
 c:Destroy()
end
report.pass=#report.failures==0
print("SKILL_PLAY_NATIVE "..game.HttpService:JSONEncode(report))
assert(report.pass,"Skill play regression")
