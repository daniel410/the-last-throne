-- Unpublished real Studio geometry, TD MeshParts and server story APIs.
assert(game.PlaceId==0 and #game.Players:GetPlayers()==0,'Isolated local fixture only')
local Run=game:GetService('RunService');if not Run:IsRunning()then Run:Run();task.wait(4)end
local RS=game.ReplicatedStorage;local Server=game.ServerScriptService.Server;local Client=game.StarterPlayer.StarterPlayerScripts.Client
local report={kind='FROZEN_VALE_NATIVE',scope='motion-and-story',checks=0,failures={},weapons={}}
local function check(v,m)report.checks+=1;assert(v,m)end
local folder=Instance.new('Folder');folder.Name='FrozenValeNativeQA';folder.Parent=workspace
local ok,err=xpcall(function()
 local C=require(RS.Shared.CampaignContent);local P=require(RS.Shared.DeepwoodProgress);local Rigs=require(RS.Shared.FrozenValeRigs)
 local world=require(Server.World.CampaignWorld).create();check(world.folder:GetAttribute('FrozenValeReady'),'campaign bootstrap')
 local region=C.region('FV')
 local Bounds=require(RS.Shared.CampaignBounds)
 local params=RaycastParams.new();params.FilterType=Enum.RaycastFilterType.Include;params.FilterDescendantsInstances={world.terrain};params.RespectCanCollide=true
 for id,z in pairs(region.zones)do
  check(world.spawns[id]~=nil,'checkpoint '..id)
  local center=Vector3.new(table.unpack(z.center));local hit=workspace:Raycast(center+Vector3.new(0,2,0),Vector3.new(0,-6,0),params)
  local height,zone=Bounds.region(center.X,center.Z)
  check(zone==id and height==center.Y,'canonical clearing bounds '..id)
  check(hit and math.abs(hit.Position.Y-height)<.1,'actual snow surface '..id)
  if id=='FV-S1' then report.fvS1={center=z.center,hitY=hit.Position.Y,surface=hit.Instance.Name} end
 end
 for _,edge in ipairs(region.edges)do
  local a,b=Bounds.ends(edge);a,b=Vector3.new(table.unpack(a)),Vector3.new(table.unpack(b))
  for i=0,10 do local p=a:Lerp(b,i/10);local height=assert(Bounds.surface(p.X,p.Z));local hit=workspace:Raycast(Vector3.new(p.X,height+3,p.Z),Vector3.new(0,-8,0),params)
   check(hit~=nil,'continuous snow trail '..edge[1]..':'..i)
   check(hit and math.abs(hit.Position.Y-height)<.25,'snow trail and authority height agree')
  end
 end
 local Motion=require(Client.K0EnemyMotion);local Clips=require(Client.FrozenValeClips);local Field=require(Server.World.TrainingField)
 for kind,spec in pairs(Rigs)do
  local model=Field.makeEnemy(folder,kind,10000+report.checks,10000,1,1);model.HumanoidRootPart.Anchored=true
  local s=assert(Motion.bind(model));local health=model.Humanoid.Health;local root=model.HumanoidRootPart;local initial=root.CFrame
  check(model:GetAttribute('TdMonsterTemplate')==spec.template,kind..' TD source selected')
  check(s.profile.quadruped==(kind=='IceWolf' or kind=='IceBear' or kind=='KingIceBear'),kind..' anatomy')
  if s.profile.quadruped then
   check(s.quadruped and #s.quadruped.data.bones==13,kind..' independent skinned legs')
  else
   local count=0;for _ in pairs(s.legs)do count+=1 end
   check(count==(kind=='QueenIceElf' and 0 or 2),kind..' independent legs')
  end
  for _,clip in ipairs({'Idle','Walk','Stunned'})do
   for _,ch in ipairs(Clips.channels)do local a,b=Motion.sample(kind,clip,0)[ch],Motion.sample(kind,clip,1)[ch]
    for i,value in ipairs(a)do check(math.abs(value-b[i])<1e-5,kind..' seamless loop')end
   end
  end
  for _,hz in ipairs({30,60,144})do for sequence=1,4 do
   local heavy=sequence>=3;local clip=(heavy and 'Heavy' or 'Attack')..(sequence%2==0 and 'Alt' or '')
   model:SetAttribute('K0EnemyState','Windup');model:SetAttribute('K0EnemyAttackClock',sequence..'|500|1.2|.15|1.4|'..(heavy and '1' or '0'))
   Motion.step(s,1/hz,500.96)
   local before=s.caster and s.caster.bones.ForearmR.Transform or s.joints.weapon and s.joints.weapon.Transform
   Motion.step(s,1/hz,501.2)
   if s.caster then
    local pose=require(Client.RegionalCasterMotion).sample(kind,clip,.62,s.height)
    for name,cf in pose do local delta=cf:Inverse()*s.caster.bones[name].Transform;local _,angle=delta:ToAxisAngle();check(delta.Position.Magnitude<.0001 and math.abs(angle)<.002,kind..' imported Bone contact '..name)end
   else
    for _,ch in ipairs(Clips.channels)do for i,value in ipairs(Motion.sample(kind,clip,.62)[ch])do check(math.abs(s.pose[ch][i]-value)<.0001,kind..' exact server contact at '..hz..'Hz')end end
   end
   if spec.socket then
    check(s.weaponFX and s.weaponFX.trail.Enabled,kind..' actual moving weapon trail')
    local delta=(before:Inverse()*(s.caster and s.caster.bones.ForearmR.Transform or s.joints.weapon.Transform));local _,angle=delta:ToAxisAngle()
    if s.caster then check(math.abs(angle)>.01,kind..' skinned elbow advances at contact') else check(math.abs(angle)>.05,kind..' weapon advances at contact')end
    check(s.weaponFX.a.Position.Magnitude>0,kind..' authored tip follows original mesh')
   end
   Motion.step(s,1/hz,503)
   check(not s.weaponFX or not s.weaponFX.trail.Enabled,kind..' recovery clears trail')
   check(root.CFrame==initial and model.Humanoid.Health==health,kind..' visual motion cannot move server root or damage')
  end end
  if s.weaponFX then model:SetAttribute('K0EnemyStunUntil',600);Motion.step(s,1/60,550);check(not s.weaponFX.trail.Enabled,kind..' stun clears weapon')end
  Motion.unbind(s);check(not model.TdMonsterVisual:FindFirstChild('K0WeaponPresentation',true),kind..' presentation cleaned on unbind');model:Destroy()
 end
 -- Saved personal journal resumes at the current canonical Frozen Vale boundary.
 local firstChapter,lastChapter=C.byId['FV-01'].number,C.byId['FV-07'].number
 local journal=P.new()
 for n=1,firstChapter-1 do local c=C.mainChapters[n];for _,g in ipairs(c.goals)do if not g.optional then
  if g.activity and g.activity.steps then for _,step in ipairs(g.activity.steps)do journal=assert(P.apply(journal,c.id,g.id,step.choices and step.choices[1].id,step.id))end
  else journal=assert(P.apply(journal,c.id,g.id,g.choice and 'sanctuary' or nil))end
 end end end
 check(P.validate(journal) and journal.main==firstChapter-1,'saved journal before FV')
 local Rules=require(Server.Inventory.InventoryRules);local Catalog=require(RS.Shared.ItemCatalog)
 local profile=assert(Rules.addHero(Rules.new(911),'qa','knight',Catalog))
 profile.heroes.qa.deepwood=journal
 profile.heroes.qa.expeditions.modeJournals.Easy=P.copy(journal)
 local original=Server.Story.DeepwoodService;local copy=original:Clone();copy.Name='FrozenValeServiceQA'
 local source=copy.Source;local first=assert(source:find('local function publish',1,true));local last=assert(source:find('function Service.destination',first,true));copy.Source=source:sub(1,first-1)..'local function publish(player,message)player.message=message end\n'..source:sub(last);copy.Parent=original.Parent
 local story=require(copy);local combat=require(Server.Combat.CombatService);local xp,gold=0,0;local saveFaults={'SaveUnknown','Busy'};local firstEvent;local attempts=0;local expedition
 local enemies=Instance.new('Folder');enemies.Name='Enemies';enemies.Parent=folder
 local character=Instance.new('Model');character.Parent=folder
 local root=Instance.new('Part');root.Name='HumanoidRootPart';root.Anchored=true;root.Parent=character;character.PrimaryPart=root
 local h=Instance.new('Humanoid');h.Parent=character;h.MaxHealth=1000;h.Health=1000
 local player={UserId=911,Parent=game.Players,Character=character,GetAttribute=function()return 'Tutorial'end}
 local inventory={storyState=function()return P.copy(profile.heroes.qa.deepwood)end,
  expedition=function(owner,hero)check(owner==player and hero=='qa','expedition reads the active personal hero');return expedition end,
  storyEvent=function(_,hero,c,g,choice,step,runId)
   if not firstEvent then firstEvent={hero,c,g,choice=choice,step=step,runId=runId,coins=profile.heroes.qa.deepwood.coins,revision=profile.revision}end
   if c==firstEvent[2] and g==firstEvent[3] then
    attempts+=1
    check(hero==firstEvent[1] and choice==firstEvent.choice and step==firstEvent.step and runId==firstEvent.runId,'retry preserves personal event identity')
    check(profile.heroes.qa.deepwood.coins==firstEvent.coins and profile.revision==firstEvent.revision and not profile.heroes.qa.deepwood.flags[c..':'..g],'unconfirmed save cannot advance or award story rewards')
    local fault=table.remove(saveFaults,1);if fault then return fault end
   end
   local nextState,reason
   if g=='@selene' then nextState,reason=Rules.selectSelene(profile,hero,choice)
   elseif g=='@accept' then nextState,reason=Rules.acceptQuest(profile,hero,c,choice==true)
   else nextState,reason=Rules.story(profile,hero,c,g,choice,Catalog,step)end
   if nextState then profile=nextState end;return reason
  end,
  -- Support-pass ownership is pre-provisioned in this story fixture, not purchased here.
  supportState=function()return {active=true,credits=0}end,
  activateSupport=function(owner,hero)check(owner==player and hero=='qa','camp uses the fixture-owned active support pass')end,
  awardXP=function(_,_,amount,_,coins)xp+=amount;gold+=coins or 0 end}
 story.start({world=world,enemies=enemies,inventory=inventory,heroSession={getActiveHero=function()return {heroId='qa',training=false}end,getCombatContext=function()return {heroId='qa'}end},combat=combat})
 check(story.destination(player,'qa')==world.spawns['FV-01'],'campaign save resumes in Frozen Vale')
 expedition={missionId='FV-02',runId='qa-destination'}
 check(story.destination(player,'qa')==world.spawns['FV-02'],'active personal expedition selects its mission checkpoint')
 expedition=nil
 check(story.destination(player,'qa')==world.spawns['FV-01'],'cleared expedition falls back to saved campaign checkpoint')
 root.Position=world.refugeCompanionCamp.PrimaryPart.Position;check(not story.selectSelene(player,true),'locked refuge cannot select companion before entry')
 local function alive(key)local out={}for _,m in ipairs(enemies:GetChildren())do if m:GetAttribute('DeepwoodEncounter')==key..':legacy' and m.Humanoid.Health>0 and not m:GetAttribute('StoryPacified')then table.insert(out,m)end end;return out end
 local function drain(c,g)
  local key=c.id..':'..g.id
  for _=1,80 do local models=alive(key);if #models==0 then break end
   check(#models<=require(RS.Shared.DeepwoodEncounterBalance).packSize(c,g),'finite capped pack')
   for _,m in ipairs(models)do
    if m:GetAttribute('StoryBoss')then
     local human=m.Humanoid;local damage=story.bossDamage(m,human.Health*5);human:TakeDamage(damage);task.wait(.01)
     check(human.Health>0 and m:GetAttribute('StoryPacified'),'guardian survives lethal proposed damage')
     check(story.bossDamage(m,100000)==0,'pacified guardian rejects repeated damage')
     story.defeated(m);story.defeated(m)
    else m.Humanoid.Health=0;task.wait(.003);story.defeated(m);story.defeated(m)end
   end
   task.wait(.01)
  end
  check(#alive(key)==0,'finite encounter drains');task.wait(.1)
 end
 for n=firstChapter,lastChapter do local c=C.mainChapters[n]
  for _,g in ipairs(c.goals)do
   if not P.required(inventory.storyState(),g) then continue end
   local node=world.nodes[c.id..':'..g.id];check(node and node.prompt,'actual objective anchor')
   root.Position=node.part.Position
   if #g.enemies>0 then story.interact(player,c.id,g.id);drain(c,g)
   elseif g.activity and g.activity.mode=='travel' then story.interactStep(player,c.id,g.id,g.activity.steps[1].id)
   else story.interact(player,c.id,g.id)end
   if n==firstChapter and g==c.goals[1]then
    check(story.hasPendingEvents(player),'unconfirmed event stays queued')
    check(not inventory.storyState().flags[c.id..':'..g.id],'progress stays unconfirmed before retry')
    local deadline=os.clock()+5
    repeat task.wait(.05)until not story.hasPendingEvents(player)or os.clock()>deadline
    check(attempts==3 and #saveFaults==0 and not story.hasPendingEvents(player),'SaveUnknown and Busy retry the same event to confirmed completion')
   else task.wait(.1)end
   check(inventory.storyState().flags[c.id..':'..g.id],'service saves '..c.id..':'..g.id)
  end
  check(inventory.storyState().main==n,'correct checkpoint advancement')
  if c.id=='FV-02' then root.Position=world.refugeCompanionCamp.PrimaryPart.Position;check(story.selectSelene(player,true),'safe refuge companion selection');task.wait(.1);check(inventory.storyState().seleneFollowing,'companion preference saved at refuge')end
 end
 check(story.destination(player,'qa')==world.spawns['EC-01'],'completed Frozen Vale resumes at next epic')
 local expectedCoins=0
 for n=1,lastChapter do local c=C.mainChapters[n];expectedCoins+=c.journalCoins or c.reward.coins end
 check(inventory.storyState().coins==expectedCoins and P.validate(inventory.storyState()),'canonical story reward once, compatible journal')
 check(xp>0 and gold>0,'actual battle server rewards')
 -- Optional quest acceptance is personal and distinct from reports.
 for _,c in ipairs(C.chapters)do if c.epic==C.byId['FV-01'].epic and c.side then
  root.Position=world.nodes[c.id..':'..c.goals[1].id].part.Position;story.interact(player,c.id,c.goals[1].id);check(story.acceptQuest(player,c.id),'optional request acceptance');task.wait(.1)
  for _,g in ipairs(c.goals)do if P.required(inventory.storyState(),g) and not inventory.storyState().flags[c.id..':'..g.id]then
   root.Position=world.nodes[c.id..':'..g.id].part.Position;story.interact(player,c.id,g.id);if #g.enemies>0 then drain(c,g)end;task.wait(.1)
  end end
  check(inventory.storyState().clears[c.id],'optional report saved')
 end end
 check(inventory.storyState().coins==expectedCoins,'optional quests never invent fixed budgets')
 character:Destroy();copy:Destroy()
end,debug.traceback)
if not ok then table.insert(report.failures,tostring(err))end
folder:Destroy();report.pass=#report.failures==0
print('FROZEN_VALE_NATIVE '..game.HttpService:JSONEncode(report));assert(ok,err);return report
