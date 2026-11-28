-- Real client selection/startup with issued upload IDs and engine doubles; no playback claim.
local Policy=dofile('src/shared/DeepwoodMusicPolicy.luau')
local Biome=dofile('src/shared/CampaignBiome.luau')
local Content=dofile('src/shared/CampaignContent.luau')
local checks=0
local function check(v,m)checks=checks+1;assert(v,m)end
local regions={'Deepwood','FrozenVale','EmberCaldera','HauntedGraveyard','Gloamwood'}
local uploaded={108283995084441,98998936359568,105867638667764,119318314956950,96937496968160}
for i,region in ipairs(regions)do
 check(Policy.epicIds[region]==uploaded[i],'exact issued upload ID '..region)
end
local function signal()
 local callbacks={}
 return {Connect=function(_,fn)callbacks[#callbacks+1]=fn;return {Disconnect=function()end}end,
 Once=function(_,fn)callbacks[#callbacks+1]=fn end,
 fire=function(_,...)for _,fn in ipairs(callbacks)do fn(...)end end}
end
local sounds,tweens={},{}
local soundService={FindFirstChild=function(_,name)return sounds[name]end}
local function sound(name)
 local s={Name=name,IsLoaded=true,TimePosition=0,plays=0,pauses=0,resumes=0}
 function s:IsA(k)return k=='Sound'end
 function s:Play()self.IsPlaying=true;self.TimePosition=0;self.plays=self.plays+1 end
 function s:Pause()self.IsPlaying=false;self.pauses=self.pauses+1 end
 function s:Resume()self.IsPlaying=true;self.resumes=self.resumes+1 end
 function s:Destroy()self.destroyed=true end
 return s
end
-- A sound created during ReplicatedFirst must be adopted, without double playback.
sounds.TLTBackgroundMusic=sound('TLTBackgroundMusic');sounds.TLTBackgroundMusic:Play()
local root={Position={X=0,Y=0,Z=0}};local human={Health=100}
local attrs={K0SessionPhase='Tutorial',TLTRoute='Adventure'}
local char={FindFirstChild=function()return root end,FindFirstChildOfClass=function()return human end,GetAttribute=function()return 'knight'end}
local gui={};local cover
function gui:FindFirstChild()return cover end
local player={Character=char,CharacterAdded=signal(),OnTeleport=signal(),GameplayPaused=false}
function player:GetAttribute(key)return attrs[key]end
function player:GetAttributeChangedSignal()return signal()end
function player:FindFirstChild()return gui end
local beat=signal();local state=signal()
local event={Name='DeepwoodState',IsA=function(_,kind)return kind=='RemoteEvent'end,OnClientEvent=state}
local folder={Name='Remotes',IsA=function(_,kind)return kind=='Folder'end,ChildAdded=signal(),FindFirstChild=function()return event end}
local rs={Shared={DeepwoodMusicPolicy=Policy,CampaignBiome=Biome},ChildAdded=signal(),FindFirstChild=function()return folder end}
local services={SoundService=soundService,ReplicatedStorage=rs,Players={LocalPlayer=player},RunService={Heartbeat=beat},
 TweenService={Create=function(_,s,info,goal)
  check(info==1.5 and (goal.Volume==0 or goal.Volume==.2),'original fade and gain')
  local t={Completed=signal(),Cancel=function()end,Play=function()end};tweens[#tweens+1]=t;return t
 end},ContentProvider={PreloadAsync=function()end}}
local env=setmetatable({game={ReplicatedStorage=rs,GetService=function(_,name)return services[name]end},
 require=function(v)return v end,Instance={new=function()local s=sound();return setmetatable(s,{__newindex=function(t,k,v)rawset(t,k,v);if k=='Name'then sounds[v]=t end end})end},
 TweenInfo={new=function(v)return v end},Enum={PlaybackState={Completed='Completed'},TeleportState={Failed='Failed'}},
 task={spawn=function(fn)fn()end}},{__index=_G})
local source=assert(io.open('src/client/K0BackgroundMusic.luau')):read('*a'):gsub('elapsed%+=dt','elapsed=elapsed+dt')
local Music=assert(load(source,'music','t',env))()
local controller=Music.create()
check(controller.normal==sounds.TLTBackgroundMusic and controller.normal.plays==1,'adopt early lobby sound without restart')
check(controller.loading.SoundId=='rbxassetid://140441506293268' and controller.loading.Looped,'assigned looping loading SoundId')
check(controller.boss.SoundId=='rbxassetid://121793004717937' and controller.boss.Looped,'assigned looping boss SoundId')
check(controller.bossAlternate.SoundId=='rbxassetid://102337245019777' and controller.bossAlternate.Looped,'assigned looping alternate boss SoundId')
check(controller.select('boss',Policy.loadingId)==controller.loading,'loading suppresses boss selection')
controller.loading.IsLoaded=false
check(controller.select('boss',Policy.loadingId)==controller.normal,'unready loading sound falls back to Riftstorm')
controller.loading.IsLoaded=true
for i,region in ipairs(regions)do
 local id=uploaded[i];local expected=sounds['TLTEpicMusic_'..region]
 check(controller.select(nil,id)==expected,'epic theme '..region)
 check(expected.SoundId=='rbxassetid://'..id and expected.Looped,'assigned looping SoundId '..region)
 expected.TimePosition=23;local plays=expected.plays
 check(controller.select(nil,id)==expected and expected.TimePosition==23 and expected.plays==plays,'repeat observation preserves theme position')
 expected.IsLoaded=false
 check(controller.select(nil,id)==controller.normal,'denied regional audio retains Riftstorm')
 expected.IsLoaded=true
 check(controller.select(nil,id)==expected,'late audio load selects region')
end
local firstRegion=sounds.TLTEpicMusic_Deepwood
check(controller.select('boss-a',uploaded[1])==controller.boss,'first boss takes priority using primary track')
controller.boss.TimePosition=17
check(controller.select('boss-a',uploaded[1])==controller.boss and controller.boss.TimePosition==17,'same boss does not restart')
controller.bossAlternate.TimePosition=19
check(controller.select('boss-b',uploaded[1])==controller.bossAlternate and controller.bossAlternate.TimePosition==0,'new boss uses alternate track from start')
check(controller.select('boss-c',uploaded[1])==controller.boss and controller.boss.TimePosition==0,'third boss rotates back to primary and restarts it')
controller.bossAlternate.IsLoaded=false
check(controller.select('boss-d',uploaded[1])==controller.boss,'unready alternate uses the ready primary')
controller.bossAlternate.IsLoaded=true
check(controller.select('boss-d',uploaded[1])==controller.boss,'late load cannot replace assigned encounter track')
controller.boss.IsLoaded=false;controller.bossAlternate.IsLoaded=false
check(controller.select('boss-e',uploaded[1])==firstRegion,'both unready boss assets retain region music')
controller.bossAlternate.IsLoaded=true
check(controller.select('boss-e',uploaded[1])==controller.bossAlternate,'late ready boss can fill a previously unassigned encounter')
controller.boss.IsLoaded=true
check(controller.select(nil,0)==controller.normal,'missing ID fallback')
local selectedBoss=controller.select('boss',uploaded[1])
local delayed=tweens[#tweens]
controller.select(nil,uploaded[2]);controller.select('boss',uploaded[2])
delayed.Completed:fire('Completed')
check(selectedBoss.IsPlaying,'late completed tween cannot pause selected boss')
controller.destroy();for _,s in ipairs(controller.tracks)do check(s.destroyed,'destroy releases every track')end
-- Start the real polling/subscription path and move through all actual campaign zones.
sounds={};tweens={};cover={Enabled=true}
local earlyLoading=sound('TLTLoadingMusic');earlyLoading.SoundId='rbxassetid://140441506293268'
earlyLoading:Play();earlyLoading.TimePosition=12;sounds.TLTLoadingMusic=earlyLoading
Music.start()
local function selected()
 -- Complete current fades, as an engine would. Ignore canceled callbacks via current guard.
 for _,t in ipairs(tweens)do t.Completed:fire('Completed')end
 local found
 for name,s in pairs(sounds)do if s.IsPlaying then check(not found,'only selected track plays after fade');found=name end end
 return found
end
check(selected()=='TLTLoadingMusic' and sounds.TLTLoadingMusic==earlyLoading and earlyLoading.plays==1
 and earlyLoading.TimePosition==12,'controller adopts the arrival soundtrack without restart')
cover=nil
for id,zone in pairs(Content.zones)do
 root.Position={X=zone.center[1],Y=zone.center[2],Z=zone.center[3]};beat:fire(.3)
 local region=Biome.at(root.Position.X,root.Position.Z)
 check(selected()=='TLTEpicMusic_'..region,'actual zone selects spatial epic '..id)
end
root.Position={X=0,Y=0,Z=0};beat:fire(.3)
local function bossSnapshot(started,active)
 return {heroId='knight',encounters={boss={boss=true,musicStartedAt=started,active=active,remaining=1,position={0,0,0}}}}
end
state:fire(bossSnapshot(1,true))
check(selected()=='TLTBossMusic','real story subscription selects existing boss')
sounds.TLTBossMusic.TimePosition=18
cover={Enabled=true};beat:fire(.3);check(selected()=='TLTLoadingMusic','arrival cover suppresses epic and boss')
cover=nil;beat:fire(.3);check(selected()=='TLTBossMusic','reveal restores current boss')
check(sounds.TLTBossMusic.TimePosition==18 and sounds.TLTBossMusic.resumes==1,'same encounter resumes from its previous position')
player.OnTeleport:fire('Started');check(selected()=='TLTLoadingMusic','departure uses loading soundtrack')
player.OnTeleport:fire('Failed');check(selected()=='TLTBossMusic','failed teleport restores encounter')
attrs.TLTTravelLock=true;beat:fire(.3);check(selected()=='TLTLoadingMusic','travel lock selects loading soundtrack')
attrs.TLTTravelLock=false;beat:fire(.3);check(selected()=='TLTBossMusic','released travel lock restores encounter')
attrs.K0SessionPhase=nil;beat:fire(.3);check(selected()=='TLTLoadingMusic','initial server load uses loading soundtrack')
for _,phase in ipairs({'LoadingLobby','LoadingTutorial','ReturningLobby'})do
 attrs.K0SessionPhase=phase;beat:fire(.3);check(selected()=='TLTLoadingMusic','server loading phase '..phase)
end
for _,phase in ipairs({'Lobby','Respawning'})do
 attrs.K0SessionPhase=phase;beat:fire(.3);check(selected()=='TLTBackgroundMusic','lobby/death fallback '..phase)
end
attrs.K0SessionPhase='Tutorial';player.GameplayPaused=true;beat:fire(.3)
check(selected()=='TLTBackgroundMusic','ordinary streaming pause uses existing fallback')
player.GameplayPaused=false;beat:fire(.3);check(selected()=='TLTBossMusic','end of streaming pause restores boss')
state:fire({heroId='knight',encounters={}})
local region=Biome.at(root.Position.X,root.Position.Z)
check(selected()==(region and 'TLTEpicMusic_'..region or 'TLTBackgroundMusic'),'encounter end restores ambient theme')
state:fire(bossSnapshot(2,true))
check(selected()=='TLTBossMusicAlternate','a new attempt at the same boss uses the other theme')
state:fire(bossSnapshot(2,false))
check(selected()~='TLTBossMusicAlternate','moving out of range stops the current boss theme')
state:fire(bossSnapshot(2,true))
check(selected()=='TLTBossMusicAlternate','the same attempt keeps its theme on re-entry')
state:fire(bossSnapshot(3,true))
check(selected()=='TLTBossMusic','a later attempt rotates back even when no empty snapshot preceded it')
attrs.K0SessionPhase='Tutorial';attrs.TLTRoute='Training';beat:fire(.3)
check(selected()=='TLTBackgroundMusic','training keeps original fallback')
attrs.TLTRoute='Adventure';human.Health=0;beat:fire(.3);check(selected()=='TLTBackgroundMusic','dead character cannot retain epic or boss')
print('epic-background-music: '..checks..' checks PASS (issued IDs; no Roblox playback claim)')
