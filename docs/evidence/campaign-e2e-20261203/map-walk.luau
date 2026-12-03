assert(game.PlaceId==0 and #game.Players:GetPlayers()==0,'isolated local scene required')
local C=require(game.ReplicatedStorage.Shared.CampaignContent)
local Nav=require(game.StarterPlayer.StarterPlayerScripts.Client.DeepwoodNavigation)
local World=require(game.ServerScriptService.Server.World.CampaignWorld)
local world=World.create();local V=Vector3.new
local function vec(p)return V(table.unpack(p))end
local function flat(a,b)return V(a.X-b.X,0,a.Z-b.Z).Magnitude end
assert(#world.folder.OverlandRoads:GetChildren()==#C.overlandLinks,'all overland roads built')
local physics=game:GetService('PhysicsService');pcall(function()physics:RegisterCollisionGroup('OverlandQA')end)
physics:CollisionGroupSetCollidable('OverlandQA','OverlandQA',false)
local cases={};local rows={};local finished=0
local function campaignTemplate()
 local description=Instance.new('HumanoidDescription')
 local template=game.Players:CreateHumanoidModelFromDescriptionAsync(description,Enum.HumanoidRigType.R15)
 description:Destroy()
 return template
end
local template=campaignTemplate()
for index,edge in ipairs(C.edges)do
 local from,to=C.zones[edge[1]],C.zones[edge[2]]
 local bothWays=from.epic~=to.epic or index>=C.mainCount or edge[1]=='HG-04' and edge[2]=='HG-05'
 for _,back in ipairs(bothWays and {false,true}or {false})do
  local a,b=vec(from.center),vec(to.center)
  local case={id=edge[1]..'_'..edge[2]..(back and '_back'or '_forward'),from=back and b or a,to=back and a or b,
   main=math.max(from.requiresMain,to.requiresMain),chapter=edge[2]}
  local rig=template:Clone()
  rig.Name='Overland_'..case.id
  for _,p in ipairs(rig:GetDescendants())do if p:IsA('BasePart')then p.CollisionGroup='OverlandQA'end end
  rig.Parent=workspace;rig:PivotTo(CFrame.new(case.from+V(0,6,0)));case.rig=rig;cases[#cases+1]=case
 end
end
template:Destroy()
local Run=game:GetService('RunService');Run:Run();task.wait(1)
for _,case in ipairs(cases)do task.spawn(function()
 local r={id=case.id,corrections=0,jumps=0,arrived=false};rows[case.id]=r
 local ok,why=xpcall(function()
  local rig=case.rig;local root=rig.HumanoidRootPart;local human=rig.Humanoid
  human.WalkSpeed=32;human.JumpPower=0;human.AutoJumpEnabled=false;human:SetStateEnabled(Enum.HumanoidStateType.Jumping,false)
  local player={Character=rig,GetAttribute=function(_,key)return key=='K0SessionPhase'and 'Tutorial'or nil end}
  local gate=require(game.ServerScriptService.Server.Story.DeepwoodRegionAccess).create({world=world,
   heroSession={getActiveHero=function()return {heroId=case.id}end},
   inventory={storyState=function()return {main=case.main,expeditionMission=case.chapter}end,expedition=function()return {missionId=case.chapter}end},
   combat={relocateForStoryGate=function(_,pivot)r.corrections+=1;rig:PivotTo(pivot)end},notice=function()end})
  local started=os.clock();local last=root.Position;local moved=started
  while os.clock()-started<120 do
   if flat(root.Position,case.to)<8 then r.arrived=true;break end
   local path=Nav.route(root.Position,case.to);assert(#path>=2,'missing route')
   local i=2;while i<#path and flat(root.Position,path[i])<3 do i+=1 end
   human:MoveTo(path[i]);gate.update(player)
   if human:GetState()==Enum.HumanoidStateType.Jumping then r.jumps+=1 end
   if flat(root.Position,last)>1 then last=root.Position;moved=os.clock()end
   if os.clock()-moved>8 then r.stalled=true;r.next=tostring(path[i]);r.contacts={}
    local params=RaycastParams.new();params.RespectCanCollide=true;params.FilterDescendantsInstances={rig}
    local direction=V(path[i].X-root.Position.X,0,path[i].Z-root.Position.Z)
    local hit=workspace:Blockcast(root.CFrame,V(2,2,1),direction.Unit*9,params)
    r.blocker=hit and hit.Instance:GetFullName()
    r.blockerPosition=hit and tostring(hit.Position)
    local overlap=OverlapParams.new();overlap.RespectCanCollide=true;overlap.FilterDescendantsInstances={rig}
    for _,part in ipairs(workspace:GetPartBoundsInBox(root.CFrame,V(10,8,10),overlap))do
     if part.Position.Y+part.Size.Y/2>root.Position.Y-2 then table.insert(r.contacts,part:GetFullName())end
    end
    break end
   task.wait(.12)
  end
  r.elapsed=os.clock()-started;r.position=tostring(root.Position);r.distance=flat(root.Position,case.to)
 end,debug.traceback)
 if not ok then r.error=why end
 case.rig:Destroy();finished+=1;print('MAP_WALK_CASE '..game.HttpService:JSONEncode(r))
end)end
while finished<#cases do task.wait(.5)end
Run:Stop()
print('MAP_WALK_RESULT '..game.HttpService:JSONEncode(rows))
for _,r in pairs(rows)do assert(not r.error and r.arrived and not r.stalled and r.corrections==0 and r.jumps==0,'campaign walk failed '..r.id)end
return world
