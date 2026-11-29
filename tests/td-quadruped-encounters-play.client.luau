-- Sample the production client motion on actual replicated enemies.
local Run = game:GetService("RunService")
assert(game.PlaceId == 0 and Run:IsStudio() and Run:IsClient(), "Local Studio client only")
local player = game:GetService("Players").LocalPlayer
local RS = game:GetService("ReplicatedStorage")
local fixture = RS:WaitForChild("TDQuadrupedPlay")
local selected = fixture:WaitForChild("Target")
local finish = fixture:WaitForChild("Finish")
local remotes = RS:WaitForChild("Remotes")
local action = assert(remotes:WaitForChild("K0Action", 90), "Combat service did not start")

-- Start the same client presentation entry point as the game.
require(script.Parent.Client.K0EnemyVisual).start()
require(script.Parent.Client.K0HitEffects).start()

local function horizontal(a, b)
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end
local function changed(a, b)
	local diff = a:Inverse() * b
	local _, angle = diff:ToAxisAngle()
	return diff.Position.Magnitude > .003 or math.abs(angle) > .003
end

local function observe(model, kind)
	local character = player.Character
	local human = character:WaitForChild("Humanoid")
	local heroRoot = character:WaitForChild("HumanoidRootPart")
	local enemyRoot = model:WaitForChild("HumanoidRootPart", 5)
	local mesh = model:WaitForChild("TdMonsterVisual", 5):WaitForChild("Body", 5)
	local hip = mesh:WaitForChild("Root", 5):WaitForChild("HipFL", 5)
	local knee = hip:WaitForChild("KneeFL", 5)
	local joint = enemyRoot:WaitForChild("RootJoint", 5)

	local statuses = {}
	task.spawn(function()
		game:GetService("ContentProvider"):PreloadAsync({ mesh }, function(id, status) statuses[id] = status.Name end)
	end)

	local row = { kind = kind, walkStuds = 0, walkFrames = 0, attackFrames = 0, recoveryFrames = 0, attacks = 0, hitHero = 0, hitEnemy = 0, states = {} }
	local pattern = remotes.EnemyPatternEvent.OnClientEvent:Connect(function(event)
		if event.model == model and event.target == character and event.kind == "impact" and (event.damage or 0) > 0 then
			row.hitHero += event.damage
		end
	end)
	local struckAt, attacksAtHit
	local hit = remotes.K0HitEffect.OnClientEvent:Connect(function(target, _, amount)
		if target == model then
			row.hitEnemy += amount
			if not struckAt then struckAt, attacksAtHit = os.clock(), row.attacks end
		end
	end)

	local lastHip, lastKnee, lastJoint, lastPosition = hip.Transform, knee.Transform, joint.Transform, enemyRoot.Position
	local nextInput, deadline = 0, os.clock() + 19
	while os.clock() < deadline and model.Parent and human.Health > 0 and selected.Value == model do
		Run.RenderStepped:Wait()
		local state = model:GetAttribute("K0EnemyState") or "Uninitialized"
		row.states[state] = true
		row.attacks = math.max(row.attacks, model:GetAttribute("K0AttackSeq") or 0)
		local step = horizontal(enemyRoot.Position, lastPosition)
		local legsChanged = changed(hip.Transform, lastHip) or changed(knee.Transform, lastKnee)
		local torsoChanged = changed(joint.Transform, lastJoint)
		if state == "Chase" and step > .005 and step < 3 then
			row.walkStuds += step
			if legsChanged then row.walkFrames += 1 end
		elseif (state == "Windup" or state == "Active") and (legsChanged or torsoChanged) then
			row.attackFrames += 1
		elseif state == "Recovery" and (legsChanged or torsoChanged) then
			row.recoveryFrames += 1
		end
		lastHip, lastKnee, lastJoint, lastPosition = hip.Transform, knee.Transform, joint.Transform, enemyRoot.Position
		if struckAt and os.clock() - struckAt >= .25 and (state == "Idle" or state == "Chase" or row.attacks > attacksAtHit) then
			row.resumedAfterHit = true
		end

		-- Let the NPC execute a full attack before countering with normal player inputs.
		if row.states.Recovery and not struckAt and os.clock() >= nextInput then
			if horizontal(heroRoot.Position, enemyRoot.Position) > 4.3 then
				human:MoveTo(enemyRoot.Position)
			else
				human:MoveTo(heroRoot.Position)
				action:FireServer("Attack", nil, model)
			end
			nextInput = os.clock() + .22
		end
		local loaded = statuses[mesh.MeshId] == "Success" and statuses[mesh.TextureID] == "Success"
		row.assetReady = loaded
		row.pass = loaded and row.walkStuds >= 1 and row.walkFrames >= 3 and row.attackFrames >= 3 and row.recoveryFrames >= 2
			and row.states.Windup and row.states.Active and row.states.Recovery and row.attacks >= 1 and row.hitHero > 0 and row.hitEnemy > 0 and row.resumedAfterHit
		if row.pass then break end
	end
	pattern:Disconnect()
	hit:Disconnect()
	row.walkStuds = math.round(row.walkStuds * 100) / 100
	row.pass = row.pass == true
	return row
end

local function start()
	local target = selected.Value
	if not target then return end
	local kind = target:GetAttribute("EnemyKind")
	local ok, data = xpcall(observe, debug.traceback, target, kind)
	finish:FireServer(if ok then data else { kind = kind, error = tostring(data), pass = false })
end
selected:GetPropertyChangedSignal("Value"):Connect(start)
finish:FireServer("ready")
