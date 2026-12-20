assert(game.PlaceId==0)
local client=game.StarterPlayer.StarterPlayerScripts.Client
local config=require(game.ReplicatedStorage.Shared.K0Config)
local visual=require(client.K0SwordVisual)
local appearance=require(game.ServerScriptService.Server.Cosmetics.WeaponAppearance)
for _,rig in {Enum.HumanoidRigType.R15,Enum.HumanoidRigType.R6} do
 local char=game.Players:CreateHumanoidModelFromDescriptionAsync(Instance.new('HumanoidDescription'),rig)
 char.Parent=workspace; char:PivotTo(CFrame.new(0,20,0))
 local root=char.HumanoidRootPart
 root.Anchored=true
 local joints={}
 for _,j in char:GetDescendants() do
  if (j:IsA("Motor6D") or j:IsA('AnimationConstraint')) and j.Part1 and j.Part0 then joints[j.Part1]=j end
 end
 local function frame(part)
  local j=joints[part]
  return j and frame(j.Part0)*j.C0*j.Transform*j.C1:Inverse() or root.CFrame:ToObjectSpace(part.CFrame)
 end
 for _,class in {'knight','dwarf','mage'} do
  char:SetAttribute('K0State','Attack');char:SetAttribute('K0AttackKind','Basic'); char:SetAttribute('K0ClassId',class)
  local model=Instance.new('Model',char)
  local w=assert(appearance.attachInto(model,char,class))
  local tip=w.grip:FindFirstChild("AxeCuttingEdge") or w.tip
  joints[w.grip]=w.joint
  print("RIG",rig.Name,class,tip.Position,w.tip.Position)
  local clock=100
  for combo,d in config.BasicAttackProfiles[class].attacks do
   char:SetAttribute('K0Combo',combo);char:SetAttribute('K0AttackStartedAt',clock)
   local contact=d.windup+(d.hitDelay or 0)
   local total=d.windup+d.active+d.recovery
   local results={}
   for _,t in {0,contact*.25,contact*.5,contact*.7,contact-.04,contact,contact+.04,contact+.08,contact+.14,total-.05,total} do
    local phase=t<d.windup and 'Windup' or t<d.windup+d.active and 'Active' or 'Recovery'
    char:SetAttribute('K0AttackPhase',phase)
    local pose=visual.renderArms(char,1/60,clock+t); visual.render(model,phase,combo,1/60,'Basic',clock+t,pose)
    local p=frame(w.grip)*tip.Position
    table.insert(results,string.format('%.0f:(%.1f,%.1f,%.1f)',1000*(t-contact),p.X,p.Y,p.Z))
   end
   print("TIP",combo,table.concat(results,' '))
   clock+=total
  end
  model:Destroy()
 end
 char:Destroy()
end
