local RS=game.ReplicatedStorage;local SSS=game.ServerScriptService;local Run=game:GetService('RunService')
assert(game.PlaceId==0 and #game.Players:GetPlayers()==0,'Use an isolated local RPG artifact')
local report={kind='LOBBY_LANDMARKS_NATIVE',checks=0,failures={},coverage='Native world, raycast approaches, original prompt dispatch/access with Player doubles; no real client or teleport acceptance'}
local function check(v,m) report.checks+=1;assert(v,m) end
local ok,err=xpcall(function()
 Run:Run();task.wait(3)
 local lobby=workspace.DawnspireLobbyPrototype
 local facilities={league=lobby.LeagueOfThroneGateway,training=lobby.DawnspireTrainingGround,forge=lobby.DawnspireWeaponMerchant,defense=lobby.ThroneDefenseGateway}
 check(not lobby:FindFirstChild('DawnspireExpeditionPortal'),'old expedition portal removed')
 for name,m in pairs(facilities) do
  local prompt=m:FindFirstChildWhichIsA('ProximityPrompt',true)
  check(prompt and prompt.Style==Enum.ProximityPromptStyle.Custom,name..' has cross-input entry')
  check(prompt.KeyboardKeyCode==Enum.KeyCode.F and prompt.GamepadKeyCode==Enum.KeyCode.ButtonX,name..' stable input')
  local signTitle=({training='TRAINING GROUNDS',forge='BLACKSMITH'})[name]
  if signTitle then check(m:FindFirstChild('FacilitySign',true).Title.Text==signTitle,name..' English sign') end
  for _,v in ipairs(m:GetDescendants()) do
   if v:IsA('BasePart') then check(v.Anchored,name..' no loose physics') end
   if v:IsA('LuaSourceContainer') then error('Executable source in facility scenery') end
  end
  local p=prompt.Parent.Position;local start=p+Vector3.new(0,2,7)
  local params=RaycastParams.new();params.FilterType=Enum.RaycastFilterType.Include;params.FilterDescendantsInstances={lobby};params.RespectCanCollide=true
  check(workspace:Raycast(start,Vector3.new(0,-12,0),params)~=nil,name..' grounded walk-up')
  check(workspace:Raycast(start,Vector3.new(0,0,-6),params)==nil,name..' approach has no solid obstruction')
 end
 local defenseVeil=facilities.defense.DefenseVeil
 check(defenseVeil.Shape==Enum.PartType.Cylinder and math.abs(defenseVeil.CFrame.RightVector.Z)>.99,'defense gateway has a vertical circular veil')
 check(facilities.defense:FindFirstChild('DefenseArchStone') and facilities.defense:FindFirstChild('DefenseRim'),'defense gateway has a stone arch and glowing rim')
 local veil=facilities.league.PortalVeil
 check(veil.Position.X==-60 and defenseVeil.Position.X==60,'League on the left and Throne Defense on the right')
 for _,expect in ipairs({
  {portal=veil,model=facilities.league,id=10778387851,title='LEAGUE OF THRONE',genre='5v5 Fantasy MOBA'},
  {portal=defenseVeil,model=facilities.defense,id=10770905829,title='THRONE DEFENSE',genre='Tower Defense'},
 }) do
  local banner=expect.portal:FindFirstChild('DestinationBanner')
  check(banner and banner:IsA('BillboardGui') and not banner.AlwaysOnTop and banner.MaxDistance==100,'nearby camera-facing banner respects world occlusion')
  local boundsFrame,bounds=expect.model:GetBoundingBox()
  check(expect.portal.Position.Y+banner.StudsOffsetWorldSpace.Y>boundsFrame.Position.Y+bounds.Y/2,'banner sits above the portal model')
  check(not expect.model:FindFirstChild('FacilitySign',true),'portal has one destination description')
  local icon,text=banner.DestinationIcon,banner.DestinationDescription
  check(icon.Image==('rbxthumb://type=GameIcon&id=%d&w=150&h=150'):format(expect.id),'official destination thumbnail')
  check(icon.Size.X.Offset==icon.Size.Y.Offset and icon.ScaleType==Enum.ScaleType.Fit,'square icon keeps its aspect ratio')
  check(icon.Position.X.Offset+icon.Size.X.Offset<text.Position.X.Offset,'description clears the icon')
  check(text.Text==expect.title..'\n'..expect.genre..' ·\nTravel alone\nRegroup on arrival.','banner names the destination, genre and solo travel')
 end
 check(math.abs(veil.CFrame.RightVector.Z)>.99,'portal disk stands vertically facing the courtyard')
 check(facilities.forge:FindFirstChild('TDWeaponDisplay1')~=nil,'shared TD weapons displayed at new forge')
 check(facilities.forge:FindFirstChild('AnvilTop') and facilities.forge:FindFirstChild('ForgeFire',true),'working forge silhouette and bounded fire')
 check(facilities.training:FindFirstChild('DummyBody') and facilities.training:FindFirstChild('ArcheryTarget'),'training visible before entering practice')
 local scratch=Instance.new('Folder');scratch.Name='FacilityAccessQA';scratch.Parent=workspace
 local function person(at,phase,attrs)
  local model=Instance.new('Model');local root=Instance.new('Part');root.Name='HumanoidRootPart';root.Anchored=true;root.Position=at;root.Parent=model
  local human=Instance.new('Humanoid');human.RequiresNeck=false;human.Parent=model;model:SetAttribute('K0SpawnReady',true);model.Parent=scratch
  local p={Character=model,attrs=attrs or {}};p.attrs.K0SessionPhase=phase or 'Lobby';function p:GetAttribute(k) return self.attrs[k] end
  return p
 end
 local Access=require(SSS.Server.Lobby.FacilityAccess);local prompt=facilities.league:FindFirstChildWhichIsA('ProximityPrompt',true)
 check(prompt.ObjectText=='LEAGUE OF THRONE' and prompt.ActionText=='Travel to League of Throne','prompt names its destination')
 check(Access.allowed(person(prompt.Parent.Position),prompt),'healthy lobby hero may interact')
 check(not Access.allowed(person(prompt.Parent.Position+Vector3.new(50,0,0)),prompt),'remote trigger is denied by server position')
 check(not Access.allowed(person(prompt.Parent.Position,'Tutorial'),prompt),'adventure cannot use lobby facility')
 check(not Access.allowed(person(prompt.Parent.Position,'Lobby',{TLTTravelLock=true}),prompt),'departing hero cannot enter facility')
 local dead=person(prompt.Parent.Position);dead.Character.Humanoid.Health=0;check(not Access.allowed(dead,prompt),'dead life denied')
 local unready=person(prompt.Parent.Position);unready.Character:SetAttribute('K0SpawnReady',false);check(not Access.allowed(unready,prompt),'unready spawn denied')
 local copy=SSS.Server.Lobby.FacilityService:Clone();copy.Name='FacilityServiceQA';copy.Source=copy.Source:gsub('remote:FireClient%(player,{error=errorCode}%)','S.qaNotice=errorCode');copy.Parent=SSS.Server.Lobby
 local bindings={};local function proxy(original)
  local e=Instance.new('BindableEvent');e.Parent=scratch;table.insert(bindings,e)
  local p={Triggered=e.Event,Enabled=true,Parent=original.Parent,MaxActivationDistance=original.MaxActivationDistance}
  function p:IsDescendantOf(root) return original:IsDescendantOf(root) end
  return {prompt=p},e
 end
 local league,le=proxy(prompt);local training,te=proxy(facilities.training:FindFirstChildWhichIsA('ProximityPrompt',true));local defense,de=proxy(facilities.defense:FindFirstChildWhichIsA('ProximityPrompt',true))
 local leagueTravel,defenseTravel,entered=0,0,0
 local service=require(copy)
 service.start({facilities={league=league,defense=defense,training=training},expedition={travelToLeague=function() leagueTravel+=1 end,travelToDefense=function() defenseTravel+=1 end},heroSession={startTraining=function() entered+=1;return 'SelectHeroFirst' end}})
 le:Fire(person(prompt.Parent.Position));task.wait();check(leagueTravel==1 and defenseTravel==0,'left portal dispatches League travel')
 le:Fire(person(prompt.Parent.Position+Vector3.new(50,0,0)));task.wait();check(leagueTravel==1,'spoofed prompt cannot dispatch')
 de:Fire(person(defense.prompt.Parent.Position));task.wait();check(defenseTravel==1 and leagueTravel==1,'right portal dispatches Throne Defense travel')
 -- BindableEvent copies tables across its boundary; record the outgoing notice
 -- in the QA service rather than inspecting the original Player double table.
 local trainee=person(training.prompt.Parent.Position);te:Fire(trainee);task.wait();check(entered==1 and service.qaNotice=='SelectHeroFirst','training dispatch preserves actionable hero error')
 copy:Destroy();scratch:Destroy()
end,debug.traceback)
if not ok then table.insert(report.failures,tostring(err)) end
if Run:IsRunning() then Run:Stop() end
report.pass=#report.failures==0
print('LOBBY_LANDMARKS_NATIVE '..game.HttpService:JSONEncode(report));assert(report.pass,'Lobby landmark fixture failed')
