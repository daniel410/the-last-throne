-- Run once in Edit on a disposable local copy. Never save the fixture.
-- In Play set the server workspace Review attribute to "all" to run all 128,
-- or to "knight", "knight2", "dwarf", "dwarf2", etc. for 16-cast clips.
assert(game.PlaceId==0 and not game:GetService("RunService"):IsRunning())
local server=game.ServerScriptService.Server
local client=game.StarterPlayer.StarterPlayerScripts.Client
for _,boot in {game.ReplicatedFirst.ArrivalLoading,server,client,server.PlayerAirRoll,client.PlayerAirRoll} do
 boot.Enabled=false
end
local function install(parent,kind,source)
 local s=Instance.new(kind)
 s.Name="PlayAllSkills"
 s.Source=source
 s.Parent=parent
end

install(game.ServerScriptService,"Script",[=[
assert(game.PlaceId==0 and game:GetService("RunService"):IsStudio())
local players=game.Players
local rs=game.ReplicatedStorage
local service=require(script.Parent.Server.Combat.CombatService)
local weapons=require(script.Parent.Server.Cosmetics.WeaponAppearance)
local config=require(rs.Shared.K0Config)
local growth=require(rs.Shared.HeroProgression)
local advanced=require(rs.Shared.AdvancedSkills)
local context
local enemies=Instance.new("Folder",workspace)
enemies.Name="SkillTargets"
local stage=Instance.new("Part")
stage.Anchored=true
stage.Size=Vector3.new(240,1,240)
stage.CFrame=CFrame.new(0,496.5,-12)
stage.Material=Enum.Material.Slate
stage.Color=Color3.fromRGB(78,95,103)
stage.Parent=workspace
local function rig(name,frame,color)
 local desc=Instance.new("HumanoidDescription")
 desc.HeadColor=Color3.fromRGB(226,181,137)
 desc.LeftArmColor=desc.HeadColor
 desc.RightArmColor=desc.HeadColor
 desc.TorsoColor=color
 desc.LeftLegColor=Color3.fromRGB(45,50,66)
 desc.RightLegColor=desc.LeftLegColor
 local c=players:CreateHumanoidModelFromDescriptionAsync(desc,Enum.HumanoidRigType.R15)
 c.Name=name
 c.HumanoidRootPart.Anchored=true
 c.Humanoid.DisplayDistanceType=Enum.HumanoidDisplayDistanceType.None
 c:PivotTo(frame)
 return c
end
local target=rig("Target",CFrame.new(0,500,-4)*CFrame.Angles(0,math.pi,0),Color3.fromRGB(162,55,39))
target:SetAttribute("EnemyKind","Goblin")
target.Parent=enemies
-- The stationary practice target cannot attack or die during a series.
config.Enemy.Goblin=table.clone(config.Enemy.Goblin)
config.Enemy.Goblin.health=1000000
config.Enemy.Goblin.aggroRange=0
service.start(enemies,function() return context end)
local p=players:GetPlayers()[1] or players.PlayerAdded:Wait()
local classes={"knight","dwarf","elf","mage"}
local colors={Color3.fromRGB(70,113,185),Color3.fromRGB(169,99,53),Color3.fromRGB(61,126,83),Color3.fromRGB(107,77,185)}
local ready=Instance.new("RemoteEvent")
ready.Name="SkillReview"
ready.Parent=rs
local connected=false
ready.OnServerEvent:Connect(function(sender) if sender==p then connected=true end end)
repeat task.wait() until connected
for i,class in classes do
 repeat task.wait() until workspace:GetAttribute("Review")==class or workspace:GetAttribute("Review")=="all"
 local g=growth.new(99)
 g.stage=4
 g.branch=advanced.order[class][class=="elf" and 2 or 1]
 g.stats.INT=380
 context={baseClassId=class,heroId=class,epoch=i,characterGeneration=i,growth=g,slotCount=5,skillSlots=g.skillSlots}
 local old=p.Character
 local c=rig(p.Name,CFrame.new(0,500,0),colors[i])
 local equipment=Instance.new("Model",c)
 assert(weapons.attachInto(equipment,c,class))
 if class=="knight" then assert(weapons.attachShieldInto(equipment,c)) end
 p.Character=c
 c.Parent=workspace
 c:SetAttribute("K0SpawnReady",true)
 if old then old:Destroy() end
 repeat task.wait() until c:GetAttribute("K0ClassId")==class
 task.wait(.7)
 for index,d in ipairs(config.Skills[class]) do
  if d.branch then g.branch=d.branch end
  if not d.ultimate then g.skillSlots[1]=index end
  if index==17 then
   print("HALF_END",class)
   repeat task.wait() until workspace:GetAttribute("Review")==class.."2" or workspace:GetAttribute("Review")=="all"
  end
  local distance=math.min(d.ranged and 10 or 3.9,d.range-.5)+math.max(0,d.move or 0)
  c:PivotTo(CFrame.new(0,500,0))
  target:PivotTo(CFrame.new(0,500,-distance)*CFrame.Angles(0,math.pi,0))
  task.wait(.12)
  local before=target.Humanoid.Health
  ready:FireClient(p,index,distance)
  local deadline=os.clock()+2
  repeat task.wait() until c:GetAttribute("K0SkillId")==d.id or os.clock()>deadline
  local accepted=c:GetAttribute("K0SkillId")==d.id
  local active=false
  repeat
   active=active or c:GetAttribute("K0AttackPhase")=="Active"
   task.wait()
  until c:GetAttribute("K0State")~="Attack" or os.clock()>deadline+5
  print("CAST_SERVER",d.id,accepted,active,before-target.Humanoid.Health)
  task.wait(.21)
 end
 print("SERIES_END",class)
end
]=])

install(game.StarterPlayer.StarterPlayerScripts,"LocalScript",[=[
assert(game.PlaceId==0 and game:GetService("RunService"):IsStudio())
local rs=game.ReplicatedStorage
local p=game.Players.LocalPlayer
local ready=rs:WaitForChild("SkillReview",30)
local client=script.Parent.Client
require(client.K0SwordVisual).start()
require(client.AdvancedSkillVisual).start()
require(client.K0HitEffects).start()
local config=require(rs.Shared.K0Config)
local camera=workspace.CurrentCamera
local gui=Instance.new("ScreenGui")
gui.ResetOnSpawn=false
gui.Parent=p.PlayerGui
local label=Instance.new("TextLabel")
label.Size=UDim2.new(1,0,0,40)
label.BackgroundTransparency=1
label.TextColor3=Color3.new(1,1,1)
label.TextSize=25
label.Font=Enum.Font.GothamMedium
label.Text=""
label.Position=UDim2.fromScale(0,.02)
label.Parent=gui
local current
local function trace()
 local c=p.Character
 if not current or not c or c:GetAttribute("K0SkillId")~=current.id then return end
 local cue=workspace:FindFirstChild("HeroSkillWindup")
 if cue and cue:GetAttribute("SkillId")==current.id then current.style=cue:GetAttribute("Style") end
 local wind=workspace:FindFirstChild("WindLanceVFX")
 if current.id=="mage_wind_lance" and wind and wind:GetAttribute("Stage")=="Charge" then current.style="Wind" end
 if c:GetAttribute("K0AttackPhase")=="Active" then current.active=true end
 current.frames+=1
end
game:GetService("RunService").PreRender:Connect(trace)
ready.OnClientEvent:Connect(function(index,distance)
 local class=p.Character:GetAttribute("K0ClassId")
 local d=config.Skills[class][index]
 local focus=Vector3.new(0,500,-distance*.46)
 camera.CameraType=Enum.CameraType.Scriptable
 camera.CFrame=CFrame.lookAt(focus+Vector3.new(11,5.4,6.5)*(distance>7 and 1.38 or 1),focus)
 camera.FieldOfView=42
 label.Text=string.upper(class).."   /   "..index.."   "..d.name
 current={id=d.id,frames=0,active=false,style="-"}
 local t=current
 print("CAST_INPUT",d.id,workspace:GetServerTimeNow())
 rs.Remotes.K0Action:FireServer(d.ultimate and "Ultimate" or "Skill1",nil,workspace.SkillTargets.Target)
 task.delay(d.windup+d.active+d.recovery+.16,function()
  print("CAST_CLIENT",d.id,t.frames,t.active,t.style)
 end)
end)
ready:FireServer()
]=])
return "Local review installed"
