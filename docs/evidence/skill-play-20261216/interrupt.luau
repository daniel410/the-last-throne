-- Studio Edit mode, unmodified local build. Exercise the actual visual joint.
assert(game.PlaceId==0 and #game.Players:GetPlayers()==0)
local Client=game.StarterPlayer.StarterPlayerScripts.Client
local Visual=require(Client.K0SwordVisual)
local Config=require(game.ReplicatedStorage.Shared.K0Config)
local Roll=require(Client.K0SideDiveMotion)
local checks=0
local function check(ok,label)
 checks+=1
 assert(ok,label)
end
for _,class in {"elf","mage"} do
 for _,mode in {"Dodge","Stunned","Dead","Idle","SideRoll"} do
  local desc=Instance.new("HumanoidDescription")
  local c=game.Players:CreateHumanoidModelFromDescriptionAsync(desc,Enum.HumanoidRigType.R15)
  desc:Destroy()
  c.Parent=workspace
  local j=c.LowerTorso.Root
  local basis=j.C0.Rotation
  c:SetAttribute("K0ClassId",class)
  c:SetAttribute("K0State","Idle")
  c:PivotTo(CFrame.new(0,500,0)*CFrame.Angles(0,math.pi*.5,0))
  Visual.renderArms(c,1/60,9.99)
  c:PivotTo(CFrame.new(0,500,0))
  local face=c.HumanoidRootPart.CFrame
  c:SetAttribute("K0State","Attack")
  c:SetAttribute("K0AttackPhase","Windup")
  c:SetAttribute("K0AttackKind",class=="elf" and "Basic" or "Arcane")
  c:SetAttribute("K0SkillId",Config.Skills[class][1].id)
  c:SetAttribute("K0AttackStartedAt",10)
  Visual.renderArms(c,1/60,10.04)
  local _,angle=j.Transform:ToAxisAngle()
  check(angle>1,"Windup is turning")
  c:SetAttribute("K0State",mode=="SideRoll" and "Dodge" or mode)
  c:SetAttribute("K0SkillId",nil)
  if mode=="SideRoll" then
   c:SetAttribute("K0DodgeKind","SideRoll")
   c:SetAttribute("K0DodgeStartedAt",10.04)
   c:SetAttribute("K0DodgeSide",-1)
  end
  for n=1,18 do
   Visual.renderArms(c,1/60,10.04+n/60)
   if mode=="SideRoll" then
    local target=Roll.sample(n/60,Config.Dodge.sideRoll.moveDuration,-1).root
    check(j.Transform:FuzzyEq(basis:Inverse()*target*basis,.001),"Roll takes over")
   else
    local _,remaining=j.Transform:ToAxisAngle()
    check(remaining<=angle+.001,"Turn decays after "..mode)
    angle=remaining
   end
   check(c.HumanoidRootPart.CFrame==face,"Physics unchanged")
  end
  if mode~="SideRoll" then check(angle<.001,"Returns to neutral") end
  c:Destroy()
 end
end
print("CAST_INTERRUPT_PASS",checks)
