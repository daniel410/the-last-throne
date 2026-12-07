-- Isolated Studio test of the production checkMovement entry point.
assert(game.PlaceId == 0, "Use an unpublished test place")
local production = game.ServerScriptService.Server.Combat.CombatService
local private = Instance.new("ModuleScript")
private.Name = "AirRollContinuousNative"
private.Source = production.Source:gsub("\nreturn CombatService%s*$", "\nreturn {checkMovement=checkMovement}")
private.Parent = production.Parent
local model = Instance.new("Model")
model.Name = "AirRollContinuousFixture"
local root = Instance.new("Part")
root.Name = "HumanoidRootPart"
root.Anchored = true
root.Parent = model
model.PrimaryPart = root
local human = Instance.new("Humanoid")
human.Parent = model
model.Parent = workspace
local count = 0
local function check(ok, message)
	assert(ok, message)
	count += 1
end
local ok, failure = xpcall(function()
	local api = require(private)
	local state = {character=model, root=root, humanoid=human, mode="Idle",
		lastMotionAt=100, lastMotionPosition=root.Position, lastSafePivot=model:GetPivot(),
		movementBudget=8, verticalMovementBudget=8}
	for i=1,29 do
		check(api.checkMovement(state,100+i/60), "Stationary heartbeat rejected")
		check(state.lastMotionAt==100, "Unchanged position consumed elapsed time")
	end
	root.CFrame += Vector3.new(18.369140625,9.42095947265625,0)
	check(api.checkMovement(state,100.5), "Recorded delayed packet rejected")
	check(state.lastMotionAt==100.5, "Accepted packet timestamp missing")
	check(state.movementBudget<=8 and state.verticalMovementBudget<=8, "Reserve exceeded cap")
	local accepted = root.Position
	root.CFrame += Vector3.new(2,0,0)
	check(not api.checkMovement(state,100.5), "Same timestamp reused elapsed travel allowance")
	check((root.Position-accepted).Magnitude<.001, "Same-time rejection did not restore position")
	root.CFrame += Vector3.new(30,0,0)
	check(not api.checkMovement(state,100.51), "Horizontal warp accepted")
	check((root.Position-accepted).Magnitude<.001, "Rejected position was not restored")
	check(state.movementBudget==0 and state.verticalMovementBudget==0, "Rejected budgets not cleared")
	root.CFrame += Vector3.new(0,100,0)
	check(not api.checkMovement(state,200), "Long idle granted unbounded vertical warp")
	state.movementBudget=8;state.verticalMovementBudget=8
	human.UseJumpPower=false;human.JumpHeight=7.2
	state.derived={moveRate=.2}
	root.CFrame += Vector3.new(0,4,0)
	check(api.checkMovement(state,200.07), "JumpHeight or slow movement reduced vertical allowance")
	local time=state.lastMotionAt
	root.CFrame *= CFrame.Angles(0,math.pi/2,0)
	check(api.checkMovement(state,200.08), "Turning in place rejected")
	check(state.lastMotionAt==time, "Turning in place consumed travel time")
end,debug.traceback)
model:Destroy()
private:Destroy()
assert(ok,failure)
return {pass=true,checks=count}
