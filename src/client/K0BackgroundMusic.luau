-- Client music for the lobby, loading, regions and boss encounters.
local SoundService=game:GetService('SoundService')
local TweenService=game:GetService('TweenService')
local Policy=require(game.ReplicatedStorage.Shared.DeepwoodMusicPolicy)
local Music={}
local started=false
function Music.create(options)
 options=options or {}
 local tracks,tweens,current={},{},nil
 local function track(name,id)
  local s=SoundService:FindFirstChild(name)
  if s and not s:IsA('Sound') then return nil end
  if not s then s=Instance.new('Sound');s.Name=name;s.Volume=0;s.Parent=SoundService end
  local soundId='rbxassetid://'..id
  if s.SoundId~=soundId then s.SoundId=soundId end
  s.Looped=true;table.insert(tracks,s);return s
 end
 local normal=track('TLTBackgroundMusic',Policy.normalId)
 local loading=track('TLTLoadingMusic',Policy.loadingId)
 local bossTracks={track('TLTBossMusic',Policy.bossIds[1]),track('TLTBossMusicAlternate',Policy.bossIds[2])}
 local chosenBoss,lastBossKey,nextBoss={},{},1
 local epics={}
 for region,id in pairs(Policy.epicIds) do
  if id>0 and id~=Policy.normalId then epics[id]=epics[id] or track('TLTEpicMusic_'..region,id) end
 end
 local ready=options.isReady or function(sound) return sound.IsLoaded end
 local function bossTrack(key)
  local choice=chosenBoss[key]
  if not choice then
   local other=3-nextBoss
   if bossTracks[nextBoss] and ready(bossTracks[nextBoss]) then choice=nextBoss
   elseif bossTracks[other] and ready(bossTracks[other]) then choice=other end
   if not choice then return nil end
   chosenBoss[key],nextBoss=choice,3-choice
  end
  local sound=bossTracks[choice]
  return ready(sound) and sound or nil
 end
 local api={normal=normal,loading=loading,boss=bossTracks[1],bossAlternate=bossTracks[2],tracks=tracks}
 function api.observeBossEncounters(encounters)
  -- Keep an assignment while its attempt is still present in the server snapshot.
  local present={}
  for key,encounter in pairs(encounters or {}) do present[Policy.bossPlaybackKey(key,encounter)]=true end
  for key in pairs(chosenBoss) do if not present[key] then chosenBoss[key]=nil end end
  for sound,key in pairs(lastBossKey) do if not present[key] then lastBossKey[sound]=nil end end
 end
 function api.select(key,ambientId)
  local serverLoading=ambientId==Policy.loadingId
  local ambient=serverLoading and loading or epics[ambientId]
  local boss=not serverLoading and key and bossTrack(key) or nil
  local target=boss or ambient and ready(ambient) and ambient or normal
  local restart=boss and lastBossKey[boss]~=key
  if target==current and not restart then return current end
  current=target
  if boss then lastBossKey[boss]=key end
  for _,sound in ipairs(tracks) do
   if tweens[sound] then tweens[sound]:Cancel() end
   if sound==target then
    if restart then sound.TimePosition=0 end
    if not sound.IsPlaying then
     if boss and not restart then sound:Resume() else sound:Play() end
    end
   end
   local tween=TweenService:Create(sound,TweenInfo.new(Policy.fade),{Volume=sound==target and Policy.volume or 0});tweens[sound]=tween
   tween.Completed:Once(function(state) if state==Enum.PlaybackState.Completed and current~=sound then sound:Pause() end end)
   tween:Play()
  end
  return current
 end
 function api.destroy()
  for _,t in pairs(tweens) do t:Cancel() end
  for _,s in ipairs(tracks) do s:Destroy() end
 end
 api.select(nil,options.initialId);return api
end
function Music.start()
 if started then return end;started=true
 local Players=game:GetService('Players');local Run=game:GetService('RunService');local RS=game:GetService('ReplicatedStorage')
 local Biome=require(RS.Shared.CampaignBiome)
 local player=Players.LocalPlayer;local snapshot,received=nil,0
 local teleporting=false
 local function loadingState()
  local phase=player:GetAttribute('K0SessionPhase')
  local gui=player:FindFirstChild('PlayerGui')
  local cover=gui and gui:FindFirstChild('ArrivalLoadingScreen')
  return phase,teleporting or player:GetAttribute('TLTTravelLock')==true or Policy.loadingPhase(phase) or cover and cover.Enabled==true
 end
 local _,initialLoading=loadingState()
 local controller=Music.create({initialId=initialLoading and Policy.loadingId or nil})
 local function refresh()
  local c=player.Character;local h=c and c:FindFirstChildOfClass('Humanoid');local root=c and c:FindFirstChild('HumanoidRootPart')
  local phase,serverLoading=loadingState()
  local session={loading=serverLoading or player.GameplayPaused,serverLoading=serverLoading,region=root and Biome.at(root.Position.X,root.Position.Z),alive=h~=nil and h.Health>0,mode=phase,route=player:GetAttribute('TLTRoute'),heroId=c and c:GetAttribute('K0HeroId'),position=root and {root.Position.X,root.Position.Y,root.Position.Z}}
  controller.select(os.clock()-received<6 and Policy.bossKey(snapshot,session) or nil,Policy.normalFor(session))
 end
 player.OnTeleport:Connect(function(state)
  teleporting=state~=Enum.TeleportState.Failed
  refresh()
 end)
 player:GetAttributeChangedSignal('TLTTravelLock'):Connect(refresh)
 player.CharacterAdded:Connect(function() snapshot=nil;refresh() end)
 player:GetAttributeChangedSignal('K0SessionPhase'):Connect(refresh);player:GetAttributeChangedSignal('TLTRoute'):Connect(refresh)
 local elapsed=0;Run.Heartbeat:Connect(function(dt) elapsed+=dt;if elapsed>=.2 then elapsed=0;refresh() end end)
 -- Training has no story service; a campaign creates its remotes on admission.
 -- Observe replication without an infinite WaitForChild or blocking normal music.
 local folderConnection,eventConnection,boundFolder,boundEvent
 local function bindEvent(event)
  if boundEvent or event.Name~='DeepwoodState' or not event:IsA('RemoteEvent') then return end
  boundEvent=event
  event.OnClientEvent:Connect(function(value)
   snapshot=value;received=os.clock()
   controller.observeBossEncounters(value and value.encounters)
   refresh()
  end)
  if eventConnection then eventConnection:Disconnect();eventConnection=nil end
 end
 local function bindFolder(folder)
  if boundFolder or folder.Name~='Remotes' or not folder:IsA('Folder') then return end
  boundFolder=folder
  eventConnection=folder.ChildAdded:Connect(bindEvent)
  local event=folder:FindFirstChild('DeepwoodState');if event then bindEvent(event) end
  if folderConnection then folderConnection:Disconnect();folderConnection=nil end
 end
 folderConnection=RS.ChildAdded:Connect(bindFolder)
 local folder=RS:FindFirstChild('Remotes');if folder then bindFolder(folder) end
 -- Load independently so a denied asset cannot block other tracks or startup.
 task.spawn(function()
  for _,sound in ipairs(controller.tracks) do
   task.spawn(function() pcall(function() game:GetService('ContentProvider'):PreloadAsync({sound}) end);refresh() end)
  end
 end)
end
return Music
