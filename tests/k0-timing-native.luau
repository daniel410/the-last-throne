-- K0 R1/R2 deterministic native service-path regression.
-- run-in-roblox --place <fixed local build> --script tests/k0-timing-native.luau
-- The same script can run in an isolated local Play server with a real Player.
-- It clones production Source, changes only the final return, and automatically
-- captures the original RemoteEvent/Heartbeat callback expressions verbatim.
-- No production test hook, handwritten replacement combat logic or remote
-- transport simulation. Player0 uses an explicit identity mock with native rigs.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local HttpService = game:GetService("HttpService")

assert(game.PlaceId == 0, "Timing QA requires an isolated unpublished local place")
assert(not workspace:FindFirstChild("K0TimingQaFixture"), "Timing QA fixture already exists")
local production = assert(ServerScriptService:FindFirstChild("Server"), "K0 server missing")
production = assert(production:FindFirstChild("Combat"), "K0 Combat missing")
production = assert(production:FindFirstChild("CombatService"), "K0 CombatService missing")
local report = { kind = "K0_TIMING_NATIVE", checks = 0, cases = {}, failures = {},
	coverage = "Production service and verbatim callbacks with synthetic clock; no real RemoteEvent transport, input, historical rewind, latency or performance acceptance",
	limits = "Missed unsampled windows and eligible buffered commands have a 0.25-second experimental processing cap; current position/facing/defense is used",
	players = #Players:GetPlayers(), realCharacterCases = 0, identityMockCases = 0 }
local api, privateModule, fixture, enemyFolder, characters, startedRun
local contexts = {}
local realPlayer, realSnapshot
local origin = Vector3.new(10000, 1000, 10000)
local T = 0 -- exact boundary ages do not subtract a large synthetic epoch

local function equal(actual, expected, label)
	report.checks += 1
	assert(actual == expected, label .. ": expected " .. tostring(expected) .. ", actual " .. tostring(actual))
end
local function near(actual, expected, label, tolerance)
	report.checks += 1
	assert(math.abs(actual - expected) < (tolerance or 0.000001), label .. ": expected " .. tostring(expected) .. ", actual " .. tostring(actual))
end
local function restoreRealCharacter()
	if not realSnapshot or not realSnapshot.character.Parent then return end
	local saved = realSnapshot
	saved.character:PivotTo(saved.pivot)
	saved.humanoid.MaxHealth = saved.maxHealth
	saved.humanoid.Health = saved.health
	saved.humanoid.WalkSpeed = saved.walkSpeed
	saved.root.AssemblyLinearVelocity = saved.velocity
	saved.root.AssemblyAngularVelocity = saved.angularVelocity
	for key in pairs(saved.character:GetAttributes()) do
		if key:sub(1, 2) == "K0" then saved.character:SetAttribute(key, nil) end
	end
	for key, value in pairs(saved.attributes) do saved.character:SetAttribute(key, value) end
	pcall(function() saved.root:SetNetworkOwnershipAuto() end)
end
local function resetCase()
	if api then
		for _, state in pairs(api.playerStates) do api.clearAction(state) end
		table.clear(api.playerStates)
		table.clear(api.enemyStates)
		table.clear(contexts)
	end
	if enemyFolder then enemyFolder:ClearAllChildren() end
	if characters then characters:ClearAllChildren() end
	restoreRealCharacter()
end
local function case(id, callback)
	resetCase()
	local before = report.checks
	local ok, message = xpcall(callback, debug.traceback)
	table.insert(report.cases, { id = id, pass = ok, checks = report.checks - before, error = not ok and tostring(message) or nil })
	if not ok then table.insert(report.failures, id .. ": " .. tostring(message)) end
end
local function nativeRig(name, parent, position, facing)
	local model = Instance.new("Model")
	model.Name = name
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(2, 2, 1)
	root.CanCollide = false
	root.CanTouch = false
	root.CFrame = CFrame.lookAt(position, position + facing)
	root.Parent = model
	model.PrimaryPart = root
	local humanoid = Instance.new("Humanoid")
	humanoid.RequiresNeck = false
	humanoid.BreakJointsOnDeath = false
	humanoid.MaxHealth = 10000
	humanoid.Health = 10000
	humanoid.Parent = model
	model.Parent = parent
	return model, humanoid, root
end
local function playerState(preferReal)
	local model, humanoid, root, player
	if preferReal ~= false and realPlayer then
		model, humanoid, root, player = realSnapshot.character, realSnapshot.humanoid, realSnapshot.root, realPlayer
		model:PivotTo(CFrame.lookAt(origin, origin + Vector3.new(0, 0, -1)))
		humanoid.MaxHealth, humanoid.Health = 10000, 10000
		report.realCharacterCases += 1
	else
		model, humanoid, root = nativeRig("IdentityMockCharacter", characters, origin, Vector3.new(0, 0, -1))
		player = { Parent = Players, Character = model, UserId = -10001, GetAttribute = function() return nil end }
		report.identityMockCases += 1
	end
	local state = { player = player, character = model, humanoid = humanoid, root = root,
		baseClassId = "knight", attackProfile = api.Config.BasicAttackProfiles.knight, attackSeq = 0,
		heroId = "timing-hero", heroEpoch = 1, characterGeneration = 1,
		mode = "Idle", combo = 0, lastAttackFinished = -math.huge,
		lastDodgeStarted = -math.huge, lastGuardStarted = -math.huge,
		stunnedUntil = 0, feedbackSeq = 0, lastMotionPosition = root.Position,
		lastSafePivot = model:GetPivot(), lastMotionAt = T, movementBudget = api.Config.MovementBudget, verticalMovementBudget = api.Config.MovementBudget,
		tokens = api.Config.RemoteBurst, lastRefill = T }
	model:SetAttribute("K0SpawnReady", true)
	contexts[player] = { heroId = "timing-hero", baseClassId = "knight", epoch = 1, characterGeneration = 1, character = model }
	api.playerStates[player] = state
	return state
end
local function enemyState(kind, offset)
	local position = origin + (offset or Vector3.new(0, 0, -3))
	local model, humanoid, root = nativeRig(kind, enemyFolder, position, Vector3.new(0, 0, 1))
	local config = assert(api.Config.Enemy[kind])
	local enemy = { id = 1, model = model, humanoid = humanoid, root = root, kind = kind, config = config,
		mode = "Idle", posture = config.posture, postureImmuneUntil = 0, lastPostureDamage = T,
		lastPerfectResponse = -math.huge, pattern = 0, attackSeq = 0, pathToken = 0,
		pathPending = false, nextMoveAt = math.huge, nextPathAt = math.huge, reconsiderAt = math.huge,
		spawnPosition = root.Position, spawnPivot = model:GetPivot() }
	api.enemyStates[model] = enemy
	return enemy
end
local function frame(current, dt)
	api.setClock(current)
	api.heartbeat(dt or 1 / 60)
end
local function intent(state, action, current, direction)
	api.setClock(current)
	api.remote(state.player, action, direction)
end
local function beginSword(state, index)
	state.combo = index - 1
	state.lastAttackFinished = T
	api.startAttack(state, T)
	return state.attack.definition
end
local function beginEnemy(enemy, state, activeAt)
	api.beginEnemyAttack(enemy, state, activeAt - enemy.config.attacks[1].windup)
	return enemy.attack.definition
end
local function swordDamage(attack)
	return math.floor(attack.attackPower * attack.definition.damage + 0.5)
end
local function bufferAction(state, action, definition)
	local eligibleAt = T + api.Rules.nextAllowedInAttack(action, definition)
	intent(state, action, eligibleAt - api.Config.InputBuffer + 0.001)
	equal(state.queued and state.queued.action, action, "received input is buffered")
	return eligibleAt
end

local ok, fatal = xpcall(function()
	local original = production.Source
	-- Structural end markers avoid counting parentheses inside comments/strings.
	-- Fail explicitly if production changes this callback layout.
	local remoteExpression = assert(original:match("actionRemote%.OnServerEvent:Connect%((function.-\n\tend)%)\n\tRunService%.Heartbeat:Connect"), "production RemoteEvent callback boundary missing")
	local heartbeatExpression = assert(original:match("RunService%.Heartbeat:Connect%((function.-\n\tend)%)\nend%s+return CombatService%s*$"), "production Heartbeat callback boundary missing")
	local tail = "\nlocal qaRemote=" .. remoteExpression .. "\nlocal qaHeartbeat=" .. heartbeatExpression .. "\n" .. [[
return {
 Config=Config, Rules=Rules, playerStates=playerStates, enemyStates=enemyStates,
 setEnemyFolder=function(value) enemyFolder=value end,
 setClock=function(value) now=function() return value end end,
	setResolver=function(value) contextResolver=value end,
 startAttack=startAttack, beginEnemyAttack=beginEnemyAttack, acceptAction=acceptAction,
 stepPlayer=stepPlayer, stepEnemy=stepEnemy, processCombatSamples=processCombatSamples,
 clearAction=clearAction, markDead=markDead, resetEnemyAttack=resetEnemyAttack,
 remote=qaRemote, heartbeat=qaHeartbeat
}
]]
	local instrumented, replacements = original:gsub("\nreturn CombatService%s*$", function() return tail end)
	assert(replacements == 1, "only the final return may be replaced")
	privateModule = Instance.new("ModuleScript")
	privateModule.Name = "K0TimingQaPrivate"
	privateModule.Source = instrumented
	privateModule.Parent = production.Parent -- preserves script.Parent.K0Rules resolution
	api = require(privateModule)
	api.setResolver(function(player, character)
		local context = contexts[player]
		if context and context.character == character then return context end
		return nil
	end)
	report.originalSourceBytes = #original
	report.remoteCallbackBytes = #remoteExpression
	report.heartbeatCallbackBytes = #heartbeatExpression
	report.sourceTailOnly = true
	fixture = Instance.new("Folder")
	fixture.Name = "K0TimingQaFixture"
	fixture.Parent = workspace
	enemyFolder = Instance.new("Folder")
	enemyFolder.Name = "Enemies"
	enemyFolder.Parent = fixture
	characters = Instance.new("Folder")
	characters.Name = "Characters"
	characters.Parent = fixture
	local ground = Instance.new("Part")
	ground.Name = "TimingGround"
	ground.Anchored = true
	ground.Size = Vector3.new(200, 4, 200)
	ground.Position = origin + Vector3.new(0, -3, 0)
	ground.Parent = fixture
	api.setEnemyFolder(enemyFolder)
	if not RunService:IsRunning() then RunService:Run(); startedRun = true end
	local candidate = Players:GetPlayers()[1]
	local character = candidate and candidate.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if candidate and humanoid and root and humanoid.Health > 0 then
		realPlayer = candidate
		realSnapshot = { character = character, humanoid = humanoid, root = root,
			pivot = character:GetPivot(), maxHealth = humanoid.MaxHealth, health = humanoid.Health,
			walkSpeed = humanoid.WalkSpeed, attributes = character:GetAttributes(),
			velocity = root.AssemblyLinearVelocity, angularVelocity = root.AssemblyAngularVelocity }
	end
	report.context = realPlayer and "isolated Play: real Player/Character for nonfatal cases; native identity fixtures for death cases"
		or "isolated Run: zero real Player coverage; strict player identity mocks with native Model/Humanoid/physics APIs"
	near(api.Rules.MaxLateHit, 0.25, "late hit experimental cap")
	near(api.Rules.MaxLateBuffer, 0.25, "late buffer experimental cap")

	for index = 1, 3 do
		case("R1-sword-" .. index .. "-skip-active-and-deduplicate", function()
			local state, enemy = playerState(), enemyState("Ogre")
			local definition = beginSword(state, index)
			frame(T + definition.windup - 0.01)
			near(enemy.humanoid.Health, 10000, "no damage before active")
			frame(T + definition.windup + definition.active + 0.01, definition.active + 0.02)
			local expected = 10000 - swordDamage(state.attack)
			near(enemy.humanoid.Health, expected, "skipped active still hits once")
			frame(T + definition.windup + definition.active + 0.02)
			near(enemy.humanoid.Health, expected, "recovery cannot duplicate damage")
		end)
	end
	for _, kind in { "Goblin", "Orc", "Ogre" } do
		case("R1-enemy-" .. kind .. "-skip-active-and-deduplicate", function()
			local state, enemy = playerState(), enemyState(kind)
			local definition = beginEnemy(enemy, state, T + 0.2)
			frame(T + 0.19)
			near(state.humanoid.Health, 10000, "enemy windup cannot hit")
			frame(T + 0.2 + definition.active + 0.01, definition.active + 0.02)
			local afterHit = 10000 - definition.damage
			near(state.humanoid.Health, afterHit, "missed enemy active hits once", 0.002)
			frame(T + 0.2 + definition.active + 0.02)
			near(state.humanoid.Health, afterHit, "enemy cannot damage same target twice", 0.002)
		end)
	end
	case("R1-normal-active-cannot-hit-new-target-in-recovery", function()
		local state, enemy = playerState(), enemyState("Ogre", Vector3.new(0, 0, -20))
		local definition = beginSword(state, 1)
		frame(T + definition.windup + 0.01)
		near(enemy.humanoid.Health, 10000, "target outside active range")
		enemy.model:PivotTo(CFrame.new(origin + Vector3.new(0, 0, -3)))
		frame(T + definition.windup + definition.active + 0.01)
		near(enemy.humanoid.Health, 10000, "observed active cannot become a recovery hit")
	end)
	case("R1-normal-active-multiple-samples-still-one-hit", function()
		local state, enemy = playerState(), enemyState("Ogre")
		local definition = beginSword(state, 1)
		local expected = 10000 - swordDamage(state.attack)
		frame(T + definition.windup)
		frame(T + definition.windup + definition.active / 3)
		frame(T + definition.windup + definition.active * 2 / 3)
		near(enemy.humanoid.Health, expected, "three active samples have one damage event")
	end)
	for _, late in { 0.25, 0.2501, 3 } do
		case("R1-late-hit-cap-" .. late, function()
			local state, enemy = playerState(), enemyState("Ogre")
			local definition = beginSword(state, 1)
			local expected = late <= 0.25 and 10000 - swordDamage(state.attack) or 10000
			frame(T + definition.windup + definition.active + late, late)
			near(enemy.humanoid.Health, expected, "bounded late hit policy")
		end)
	end
	case("R1-current-position-rejects-missed-behind-target", function()
		local state, enemy = playerState(), enemyState("Ogre", Vector3.new(0, 0, 3))
		beginSword(state, 1)
		frame(T + 0.27, 0.2)
		near(enemy.humanoid.Health, 10000, "late processing cannot invent a rear sword hit")
	end)
	case("R1-current-block-state-is-not-historically-rewound", function()
		local state, enemy = playerState(), enemyState("Goblin")
		beginEnemy(enemy, state, T + 0.16)
		api.acceptAction(state, "BlockStart", nil, T - 0.2)
		frame(T + 0.27, 0.2)
		near(state.humanoid.Health, 9984, "current ordinary block reduces Goblin damage", 0.002)

	end)
	case("R1-cancel-before-active-and-dead-attacker", function()
		local state, enemy = playerState(false), enemyState("Ogre")
		beginSword(state, 1)
		api.clearAction(state)
		state.mode = "Idle"
		frame(T + 0.27)
		near(enemy.humanoid.Health, 10000, "cancelled attack cannot hit")
		beginSword(state, 1)
		state.humanoid.Health = 0
		frame(T + 0.27)
		near(enemy.humanoid.Health, 10000, "dead attacker cannot hit")
	end)
	case("R1-pending-earlier-player-kill-cancels-enemy", function()
		local state, enemy = playerState(), enemyState("Goblin")
		enemy.humanoid.Health = 50
		local sword = beginSword(state, 1)
		beginEnemy(enemy, state, T + sword.windup + 0.01)
		local sampleAt = T + sword.windup + sword.active + 0.01
		api.setClock(sampleAt)
		api.processCombatSamples(sampleAt)
		equal(enemy.humanoid.Health <= 0, true, "earlier sword kills enemy")
		near(state.humanoid.Health, 10000, "killed enemy loses later pending hit")
	end)
	case("R1-ground-slam-stun-cancels-later-queued-enemy-hit", function()
		local state, enemy = playerState(false), enemyState("Goblin")
		beginSword(state, 1)
		state.baseClassId = "dwarf"; contexts[state.player].baseClassId = "dwarf"
		state.attack.isSkill = true; state.attack.definition = api.Config.Skills.dwarf[3]
		local slam = state.attack.definition
		local contact = T + slam.windup + (slam.hitDelay or 0)
		beginEnemy(enemy, state, contact + 0.01)
		local sampleAt = T + slam.windup + slam.active + 0.01
		api.setClock(sampleAt)
		api.processCombatSamples(sampleAt)
		equal(enemy.mode, "Stunned", "earlier Ground Slam keeps stun state")
		near(enemy.stunUntil, sampleAt + 5, "five seconds from resolved server impact")
		near(state.humanoid.Health, 10000, "cancelled queued enemy attack cannot deal damage")
		equal(enemy.model:GetAttribute("K0EnemyAttackClock"), nil, "cancelled attack removes observer clock")
	end)
	case("R1-pending-earlier-enemy-stun-cancels-sword", function()
		local state, enemy = playerState(), enemyState("Goblin")
		local sword = beginSword(state, 1)
		beginEnemy(enemy, state, T + sword.windup - 0.01)
		api.processCombatSamples(T + sword.windup + 0.01)
		near(state.humanoid.Health, 9920, "earlier enemy hit is applied")
		near(enemy.humanoid.Health, 10000, "stun cancels later sword")
		equal(state.mode, "Stunned", "interrupted state preserved")
	end)
	case("R1-remote-resolves-old-window-before-new-action", function()
		local state, enemy = playerState(), enemyState("Ogre")
		local sword = beginSword(state, 1)
		local expected = 10000 - swordDamage(state.attack)
		intent(state, "Attack", T + api.Rules.nextAllowedInAttack("Attack", sword) + 0.01)
		near(enemy.humanoid.Health, expected, "remote entry resolves old active before replacing attack")
		equal(state.combo, 2, "new attack starts once after old hit")
	end)
	case("R1-remote-earlier-enemy-death-denies-new-input", function()
		local state, enemy = playerState(false), enemyState("Goblin")
		state.humanoid.Health = 50
		beginEnemy(enemy, state, T + 0.16)
		intent(state, "Attack", T + 0.27)
		equal(state.humanoid.Health <= 0, true, "pending enemy damage kills sender")
		equal(state.mode, "Dead", "sender marked dead")
		equal(state.attack, nil, "new remote intent cannot revive attack")
	end)
	local dodgeConfig = api.Config.Dodge
	for _, age in { dodgeConfig.invulnerableStart - 0.001, dodgeConfig.invulnerableEnd + 0.001 } do
		case("R1-dodge-position-before-enemy-hit-" .. age, function()
			local state = playerState()
			intent(state, "Dodge", T, Vector3.new(0, 0, -1))
			equal(state.mode, "Dodge", "native ownership allows dodge")
			local dodge = assert(state.dodge)
			-- The first tap backsteps away from the threat in front of the hero.
			local enemy = enemyState("Goblin", Vector3.new(0, 0, -3))
			beginEnemy(enemy, state, T + age - 0.001)
			frame(T + age, age)
			near(state.humanoid.Health, 10000, "already moved outside enemy range before non-invulnerable sample")
			local expectedDistance = api.Config.Dodge.distance * age / api.Config.Dodge.moveDuration
			-- Native Vector3 at the isolated 10,000-stud coordinate is quantized;
			-- only world position gets 0.002 stud tolerance, never costs or timing.
			near((state.root.Position - origin).Magnitude, expectedDistance, "dodge moves to current time before hit", 0.002)
			near(dodge.moved, expectedDistance, "cumulative dodge budget remains exact")
			local position, moved = state.root.Position, dodge.moved
			frame(T + age, 0)
			near((state.root.Position - position).Magnitude, 0, "same timestamp cannot move twice")
			near(dodge.moved, moved, "same timestamp preserves cumulative distance")

		end)
	end
	for _, age in { dodgeConfig.invulnerableStart, dodgeConfig.invulnerableEnd } do
		case("R1-dodge-invulnerability-boundary-" .. age, function()
			local state = playerState()
			intent(state, "Dodge", T, Vector3.new(0, 0, -1))
			-- Remain within melee reach and in front of this enemy after the backstep.
			local backstepDistance = dodgeConfig.distance * math.min(1, age / dodgeConfig.moveDuration)
			local enemy = enemyState("Goblin", Vector3.new(0, 0, backstepDistance + 2))
			local definition = beginEnemy(enemy, state, T + age - 0.001)
			frame(T + age, age)
			local expected = age == dodgeConfig.invulnerableStart and 10000 or 10000 - definition.damage
			near(state.humanoid.Health, expected, "invulnerability start included and end excluded within melee reach", 0.002)

		end)
	end
	case("R1-dodge-wall-and-same-time-idempotence", function()
		local state = playerState()
		local wall = Instance.new("Part")
		wall.Name = "TimingWall"
		wall.Anchored = true
		wall.Size = Vector3.new(20, 20, 1)
		wall.Position = origin + Vector3.new(0, 0, 2)
		wall.Parent = characters
		intent(state, "Dodge", T, Vector3.new(0, 0, -1))
		frame(T + 0.3, 0.3)
		equal(state.dodge.blocked, true, "native Blockcast stops dodge at wall")
		equal((state.root.Position - origin).Magnitude < 1.5, true, "dodge cannot cross wall")
		local position = state.root.Position
		frame(T + 0.3, 0)
		near((state.root.Position - position).Magnitude, 0, "blocked same-time observation cannot move twice")

	end)
	case("dodge-sequence-advances-only-on-accepted-dodges", function()
		local state = playerState()
		intent(state, "Dodge", T)
		equal(state.character:GetAttribute("K0DodgeSeq"), 1, "first accepted dodge increments the sequence")
		equal(state.dodge.kind, "Backstep", "first tap backsteps")

		local rollAt = T + dodgeConfig.doubleTapWindow / 2
		intent(state, "Dodge", rollAt, Vector3.new(-1, 0, 0))
		equal(state.character:GetAttribute("K0DodgeSeq"), 2, "valid second tap increments the sequence")
		equal(state.dodge.kind, "SideRoll", "second tap rolls")
		equal(state.dodge.side, -1, "the roll follows the selected side")
		local rollOrigin = state.root.Position
		intent(state, "Dodge", rollAt + 0.01)
		equal(state.character:GetAttribute("K0DodgeSeq"), 2, "a third quick tap cannot restart the roll")

		-- One late heartbeat consumes the remaining roll distance and exits Dodge.
		local resetAt = rollAt + dodgeConfig.duration + 0.01
		frame(resetAt, resetAt - rollAt)
		equal(state.mode, "Idle", "late heartbeat finishes the roll")
		local rollEnd = state.root.Position
		near((rollEnd - rollOrigin).Magnitude, dodgeConfig.sideRoll.distance, "late heartbeat completes the full server roll", 0.002)
		equal(state.lastSafePivot, state.character:GetPivot(), "late heartbeat records the roll endpoint for movement recovery")
		intent(state, "Dodge", resetAt + 0.01)
		equal(state.root.Position, rollEnd, "next input preserves the server-approved endpoint")
		equal(state.character:GetAttribute("K0DodgeSeq"), 3, "dodge becomes available again when the roll ends")
		equal(state.dodge.kind, "Backstep", "the new first tap starts a backstep")
	end)
	case("late-roll-finishes-before-basic-attack-input", function()
		local state = playerState()
		intent(state, "Dodge", T)
		local rollAt = T + dodgeConfig.doubleTapWindow / 2
		intent(state, "Dodge", rollAt, Vector3.new(-1, 0, 0))
		equal(state.dodge.kind, "SideRoll", "second tap rolls")
		local rollOrigin = state.root.Position
		local attackAt = rollAt + dodgeConfig.duration + 0.01
		intent(state, "Attack", attackAt)
		equal(state.mode, "Attack", "input finishes the late roll before starting the attack")
		local rollEnd = state.root.Position
		near((rollEnd - rollOrigin).Magnitude, dodgeConfig.sideRoll.distance, "input completes the full server roll", 0.002)
		equal(state.lastSafePivot, state.character:GetPivot(), "input records the roll endpoint for movement recovery")
		frame(attackAt + 0.01)
		equal(state.root.Position, rollEnd, "the following heartbeat preserves the server-approved endpoint")
	end)

	for _, action in { "Attack", "BlockStart", "Dodge" } do
		case("R2-60Hz-single-" .. action, function()
			local state = playerState()
			local definition = beginSword(state, 1)
			local eligible = api.Rules.nextAllowedInAttack(action, definition)
			local received = eligible - api.Config.InputBuffer + 0.001
			intent(state, action, T + received)
			equal(state.queued and state.queued.action, action, "single input accepted into queue")
			local expires = state.queued.expires
			local previousFrame = math.floor(eligible * 60) / 60
			if previousFrame == eligible then previousFrame -= 1 / 60 end
			frame(T + previousFrame)
			equal(state.queued ~= nil, true, "not consumed before eligible")
			local nextFrame = previousFrame + 1 / 60
			frame(T + nextFrame)
			equal(state.queued, nil, "consumed at next 60Hz observation")
			equal(state.mode, action == "BlockStart" and "Block" or action, "requested mode started")
			equal(T + nextFrame > expires, true, "reproduction crosses receive-time expiry")
			local feedback = state.feedbackSeq
			frame(T + nextFrame)
			equal(state.feedbackSeq, feedback, "same observation cannot consume twice")
			if action == "Attack" then equal(state.combo, 2, "single next combo") end
		end)
	end
	case("R2-repeated-input-cannot-extend-buffer", function()
		local state = playerState()
		local definition = beginSword(state, 1)
		local eligibleAt = bufferAction(state, "Attack", definition)
		local expires = state.queued.expires
		intent(state, "Attack", eligibleAt - api.Config.InputBuffer / 2)
		near(state.queued.expires, expires, "held repeat preserves first expiry")
		intent(state, "Attack", eligibleAt + 0.01)
		equal(state.combo, 2, "due queue consumed once before repeated remote input")
		equal(state.queued, nil, "repeat does not immediately queue a third attack")
	end)
	case("R2-release-cancels-buffered-guard", function()
		local state = playerState()
		local definition = beginSword(state, 1)
		local eligibleAt = bufferAction(state, "BlockStart", definition)
		intent(state, "BlockEnd", eligibleAt - api.Config.InputBuffer / 2)
		frame(eligibleAt + 0.01)
		equal(state.queued, nil, "release cancels guard queue")
		equal(state.mode, "Attack", "released guard does not start")

	end)
	for _, action in { "BlockStart", "Dodge" } do
		case("R2-no-resource-gate-" .. action, function()
			local state = playerState()
			local definition = beginSword(state, 1)
			local eligible = api.Rules.nextAllowedInAttack(action, definition)
			intent(state, action, T + eligible - 0.119)
			equal(state.queued and state.queued.action, action, "action queues")
			frame(T + eligible + 0.01)
			equal(state.mode, action == "BlockStart" and "Block" or "Dodge", "action starts without stamina")
		end)
	end
	case("R2-death-discards-buffer", function()
		local state = playerState(false)
		local definition = beginSword(state, 1)
		local eligibleAt = bufferAction(state, "Attack", definition)
		state.humanoid.Health = 0
		frame(eligibleAt + 0.01)
		equal(state.queued, nil, "death clears queue")
		equal(state.mode, "Dead", "dead state preserved")
		equal(state.attack, nil, "death cannot execute buffered attack")
	end)
	for _, late in { 0.25, 0.2501, 3 } do
		case("R2-late-buffer-cap-" .. late, function()
			local state = playerState()
			local definition = beginSword(state, 1)
			local eligibleAt = bufferAction(state, "Attack", definition)
			frame(eligibleAt + late, late)
			equal(state.queued, nil, "due or expired queue consumed exactly once")
			equal(state.attack ~= nil, late <= 0.25, "bounded late buffer policy")
		end)
	end
	case("R2-exact-expiry-is-not-accepted", function()
		local state = playerState()
		local definition = beginSword(state, 1)
		local eligibleAt = T + api.Rules.nextAllowedInAttack("Attack", definition)
		intent(state, "Attack", eligibleAt - api.Config.InputBuffer)
		equal(state.queued, nil, "eligible == expires is outside half-open lifetime")
		frame(eligibleAt + 0.01)
		equal(state.attack, nil, "expired single input never starts next attack")
	end)
	case("R2-higher-priority-dodge-replaces-due-attack", function()
		local state = playerState()
		local definition = beginSword(state, 1)
		local eligibleAt = bufferAction(state, "Attack", definition)
		intent(state, "Dodge", eligibleAt + 0.01)
		equal(state.mode, "Dodge", "higher-priority incoming dodge replaces due attack")
		equal(state.attack, nil, "buffered attack does not also execute")

	end)
	case("R2-due-dodge-precedes-lower-priority-remote", function()
		local state = playerState()
		local definition = beginSword(state, 1)
		local eligibleAt = bufferAction(state, "Dodge", definition)
		intent(state, "Attack", eligibleAt + 0.01)
		equal(state.mode, "Dodge", "due dodge is not overridden by fresh attack")
		equal(state.queued, nil, "lower-priority remote does not make a second action")

	end)
end, debug.traceback)
if not ok then table.insert(report.failures, "fixture: " .. tostring(fatal)) end
local cleanupOk, cleanupError = pcall(function()
	resetCase()
	if fixture then fixture:Destroy() end
	if privateModule then privateModule:Destroy() end
	if startedRun then RunService:Stop() end
end)
if not cleanupOk then table.insert(report.failures, "cleanup: " .. tostring(cleanupError)) end
report.pass = #report.failures == 0
print("K0_TIMING_NATIVE " .. HttpService:JSONEncode(report))
assert(report.pass, "K0 timing regression failed; see K0_TIMING_NATIVE")
