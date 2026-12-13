-- Run in Studio against a local Place with --task RunScript.
assert(game.PlaceId == 0 and #game.Players:GetPlayers() == 0, "Isolated local Place required")

local Content = require(game.ReplicatedStorage.Shared.CampaignContent)
local Access = require(game.ReplicatedStorage.Shared.CampaignAccess)
local Bounds = require(game.ReplicatedStorage.Shared.CampaignBounds)
local Route = require(game.ReplicatedStorage.Shared.CampaignNavigationRoute)
local World = require(game.ServerScriptService.Server.World.CampaignWorld)
local RegionAccess = require(game.ServerScriptService.Server.Story.DeepwoodRegionAccess)
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local world = World.create()

local function vector(point)
 return Vector3.new(table.unpack(point))
end

local function distance(a, b)
 return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

local description = Instance.new("HumanoidDescription")
local rig = game.Players:CreateHumanoidModelFromDescriptionAsync(description, Enum.HumanoidRigType.R15)
description:Destroy()
local human = rig.Humanoid
local root = rig.HumanoidRootPart
local clearingSpeed = 88
local passageSpeed = 32
human.WalkSpeed = clearingSpeed
human.AutoJumpEnabled = false
human.JumpPower = 0
human:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
rig.Name = "CampaignContinuousWalker"
rig.Parent = workspace
local first = Content.mainChapters[1].zone
rig:PivotTo(CFrame.new(vector(Content.zones[first].center) + Vector3.new(0, 6, 0)))

local report = {visited = {first}, corrections = 0, jumps = 0, clearingSpeed = clearingSpeed, passageSpeed = passageSpeed}
local story = {main = 0, expeditionMission = first, version = Content.orderVersion}
local player = {Character = rig, GetAttribute = function(_, key)
 return key == "K0SessionPhase" and "Tutorial" or nil
end}
local gate = RegionAccess.create({
 world = world,
 heroSession = {getActiveHero = function() return {heroId = "CampaignContinuousWalker"} end},
 inventory = {
  storyState = function() return story end,
  expedition = function() return {missionId = story.expeditionMission} end,
 },
 combat = {relocateForStoryGate = function()
  report.corrections += 1
 end},
 notice = function() end,
})

RunService:Run()
task.wait(1)
local started = os.clock()
local ok, failure = xpcall(function()
 for index = 2, Content.mainCount do
  local chapter = Content.mainChapters[index]
  local entry, exit = Bounds.ends(Content.edges[index - 1])
  local mouth, farMouth = vector(entry), vector(exit)
  local passageCenter = (mouth + farMouth) / 2
  local passageRadius = distance(mouth, farMouth) / 2 + 48
  local target = Content.zones[chapter.zone].center
  local destination = vector(target)
  story.main = index - 1
  story.expeditionMission = chapter.id
  report.target = chapter.zone
  local lastPosition = root.Position
  local lastMovement = os.clock()
  local deadline = lastMovement + 90
  while distance(root.Position, destination) >= 8 do
   local origin = root.Position
   -- Use the same steering speed as the map probe around passage mouths.
   -- Faster clearance walking can briefly leave the ground at a slope seam.
   human.WalkSpeed = distance(origin, passageCenter) <= passageRadius and passageSpeed or clearingSpeed
   local path = Route.route({origin.X, origin.Y, origin.Z}, target)
   assert(#path >= 2, "Missing route from " .. tostring(origin))
   local waypoint = 2
   while waypoint < #path and distance(origin, vector(path[waypoint])) < 3 do
    waypoint += 1
   end
   human:MoveTo(vector(path[waypoint]))
   gate.update(player)
   assert(report.corrections == 0, "Server movement correction requested at " .. tostring(origin))
   if human:GetState() == Enum.HumanoidStateType.Jumping then report.jumps += 1 end
   local now = os.clock()
   if distance(origin, lastPosition) > 1 then
    lastPosition = origin
    lastMovement = now
   end
   assert(now - lastMovement < 8 and now < deadline, "Walk stalled at " .. tostring(origin))
   task.wait(0.08)
  end
  assert(Access.region(root.Position.X, root.Position.Z) == chapter.zone, "Unexpected arrival region")
  table.insert(report.visited, chapter.zone)
  print("CONTINUOUS_WALK_VISIT " .. chapter.zone)
 end
 assert(report.jumps == 0, "Walking route required a jump")
end, debug.traceback)
report.ok = ok
report.error = not ok and failure or nil
report.elapsedSeconds = math.floor(os.clock() - started)
rig:Destroy()
RunService:Stop()
print("CONTINUOUS_WALK_RESULT " .. HttpService:JSONEncode(report))
assert(ok, failure)
