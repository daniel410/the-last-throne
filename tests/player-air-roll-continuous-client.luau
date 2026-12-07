-- Test-only live client driver. Requires AirRollTestInput bound to production tryJump.
local player = game.Players.LocalPlayer
local character = player.Character
local humanoid = character.Humanoid
local root = humanoid.RootPart
local RunService = game:GetService('RunService')
local controls = require(player.PlayerScripts.PlayerModule):GetControls()
local testInput = player.PlayerScripts:FindFirstChild('AirRollTestInput', true)
assert(testInput, 'Test-only entry point missing')
local initial = character:GetAttribute('AirRollDebugRewinds') or 0
local started = os.clock()
local report = {samples={}, jumps={}, initialRewinds=initial}
_G.ContinuousResult = report
local recording = RunService.Heartbeat:Connect(function(dt)
 table.insert(report.samples,{t=os.clock()-started,y=root.Position.Y,z=root.Position.Z,vy=root.AssemblyLinearVelocity.Y,vz=root.AssemblyLinearVelocity.Z,dt=dt,state=humanoid:GetState().Name,rewinds=(character:GetAttribute('AirRollDebugRewinds') or 0)-initial})
end)
controls:Disable()
RunService:BindToRenderStep('ContinuousAirRollTest', Enum.RenderPriority.Input.Value+1, function()
 humanoid:Move(Vector3.new(0,0,-1),false)
end)
local ok, err = xpcall(function()
 for cycle = 1, 12 do
  local deadline = os.clock()+4
  repeat RunService.Heartbeat:Wait() until humanoid.FloorMaterial ~= Enum.Material.Air or os.clock()>deadline
  assert(humanoid.FloorMaterial ~= Enum.Material.Air, 'Did not land')
  humanoid.Jump=false
  humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
  local jump={cycle=cycle,start=os.clock()-started}
  table.insert(report.jumps,jump)
  task.wait(0.2)
  jump.beforeBoost=root.AssemblyLinearVelocity.Y
  testInput:Fire()
  task.wait(0.05)
  jump.afterBoost=root.AssemblyLinearVelocity.Y
  jump.airRollAt=os.clock()-started
  repeat RunService.Heartbeat:Wait() until humanoid.FloorMaterial ~= Enum.Material.Air or os.clock()>deadline
  assert(humanoid.FloorMaterial ~= Enum.Material.Air, 'Did not land after double jump')
  jump.landed=os.clock()-started
  jump.rejection=character:GetAttribute('AirRollDebugReject')
  -- No idle recovery: immediately begin the next grounded double jump.
 end
 task.wait(1)
end, debug.traceback)
RunService:UnbindFromRenderStep('ContinuousAirRollTest')
humanoid:Move(Vector3.zero)
humanoid.Jump=false
controls:Enable()
recording:Disconnect()
report.ok=ok;report.error=not ok and err or nil
report.rewinds=(character:GetAttribute('AirRollDebugRewinds') or 0)-initial
return {ok=ok,error=report.error,rewinds=report.rewinds,jumps=report.jumps,samples=#report.samples}
