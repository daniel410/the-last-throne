-- This must run in ReplicatedFirst: StarterPlayerScripts starts too late to
-- conceal the arrival platform between teleport and expedition admission.
local Players = game:GetService('Players')
local Teleport = game:GetService('TeleportService')
local First = game:GetService('ReplicatedFirst')
local Run = game:GetService('RunService')
local player = Players.LocalPlayer
local role = require(script.Parent:WaitForChild('PlaceRole')).resolve(
 game.PlaceId, Run:IsStudio(), workspace:GetAttribute('TLTStudioRole'))
local ok, arriving = pcall(function() return Teleport:GetArrivingTeleportGui() end)
if not ok then arriving = nil end
local coverNeeded = role == 'Battle' or arriving ~= nil

-- Start the appropriate soundtrack before StarterPlayerScripts adopts the Sound.
local musicPolicy=require(script.Parent:WaitForChild('DeepwoodMusicPolicy'))
local loading=coverNeeded or musicPolicy.loadingPhase(player and player:GetAttribute('K0SessionPhase'))
pcall(function()
 local service=game:GetService('SoundService')
 local name=loading and 'TLTLoadingMusic' or 'TLTBackgroundMusic'
 local sound=service:FindFirstChild(name)
 if not sound then sound=Instance.new('Sound');sound.Name=name;sound.Parent=service end
 if not sound:IsA('Sound') then return end
 local id='rbxassetid://'..(loading and musicPolicy.loadingId or musicPolicy.normalId)
 if sound.SoundId~=id then sound.SoundId=id end
 sound.Looped=true;sound.Volume=musicPolicy.volume
 if not sound.IsPlaying then sound:Play() end
end)
if not coverNeeded then return end

local gui = arriving or require(script.Parent:WaitForChild('TravelLoadingScreen')).create(1)
gui.Name = 'ArrivalLoadingScreen'
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 10000
gui.Enabled = true
gui.Parent = player:WaitForChild('PlayerGui')
-- Install our opaque cover before removing Roblox's loading screen.
First:RemoveDefaultLoadingScreen()
-- Local cumulative timings from cover installation, not server/teleport latency.
local started=os.clock()
local milestones={}
local function mark(name)
 if milestones[name]then return end
 milestones[name]=true
 player:SetAttribute('TLTArrival'..name..'Seconds',os.clock()-started)
end

local function destination()
 local phase = player:GetAttribute('K0SessionPhase')
 if role == 'Battle' then
  if phase ~= 'Tutorial' or workspace:GetAttribute('TLTCombatReady') ~= true then return end
 elseif phase ~= 'Lobby' then return end
 local character = player.Character
 if not character or not character:IsDescendantOf(workspace)
  or character:GetAttribute('K0SpawnReady') ~= true then return end
 local root = character:FindFirstChild('HumanoidRootPart')
 local human = character:FindFirstChildOfClass('Humanoid')
 if not root or not human or human.Health <= 0 then return end
 return character, root, human
end

local function ready(character, root, human)
 if character:GetAttribute('TLTLocalAppearanceReady') ~= true then return end
 if role == 'Battle' and (player:GetAttribute('TLTBattleClientReady') ~= true
  or player:GetAttribute('TLTTravelLock') == true) then return end
 local camera = workspace.CurrentCamera
 if player.GameplayPaused
  or not camera or camera.CameraSubject ~= human
  or camera.CameraType ~= Enum.CameraType.Custom
  or (camera.Focus.Position - root.Position).Magnitude > 16 then return end
 -- A server-ready character does not mean its destination has streamed locally.
 local params = RaycastParams.new()
 params.FilterType = Enum.RaycastFilterType.Exclude
 local excluded = {character}
 for _, name in ipairs({'BattleArrival', 'Baseplate'}) do
  local instance = workspace:FindFirstChild(name)
  if instance then table.insert(excluded, instance) end
 end
 params.FilterDescendantsInstances = excluded
 params.RespectCanCollide = true
 if not workspace:Raycast(root.Position, Vector3.new(0, -32, 0), params) then return end
 return character, root
end

-- Request the final spawn before checking local ground, camera or streaming pause.
-- Those can depend on the request completing. Keep all reveal gates afterwards.
local streamingCharacter, streamingPosition, streamingComplete
local stableFrames = 0
while gui.Parent do
 Run.RenderStepped:Wait()
 local character, root, human = destination()
 local label=gui:FindFirstChild('Loading',true)
 if label then label.Text=character and character:GetAttribute('TLTLocalAppearanceError') and 'Equipment could not load. Retrying...' or 'LOADING...' end
 if character then
  mark('Destination')
  if character:GetAttribute('TLTLocalAppearanceReady')==true then mark('Appearance')end
  if character ~= streamingCharacter or (root.Position - streamingPosition).Magnitude > 16 then
   streamingCharacter, streamingPosition, streamingComplete = character, root.Position, false
   local position = streamingPosition
   task.spawn(function()
    local streamed = true
    if workspace.StreamingEnabled then
     streamed = pcall(function() player:RequestStreamAroundAsync(position, 5) end)
    end
    if streamingCharacter == character and streamingPosition == position then
     streamingComplete = streamed
     if streamed then mark('Streamed')end
     if not streamed then streamingCharacter = nil end
    end
   end)
   stableFrames = 0
  elseif streamingComplete and ready(character, root, human) then
   stableFrames = stableFrames + 1
   -- Allow camera and destination geometry to render behind the cover, and
   -- recheck every frame so death/replacement/late admission cannot reveal it.
   if stableFrames >= 3 then mark('Ready');gui:Destroy(); break end
  else
   stableFrames = 0
  end
 else
  stableFrames = 0
 end
end
