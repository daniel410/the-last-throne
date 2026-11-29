-- Execute the production attack-start function on native Roblox rigs.
assert(game.PlaceId == 0 and game:GetService("RunService"):IsStudio(), "Isolated local Studio only")
local production = game.ServerScriptService.Server.Combat.CombatService
local fixture = Instance.new("Folder")
fixture.Name = "K0EnemyAttackStartQA"
local checks = 0

local function equal(actual, expected, message)
	assert(actual == expected, message)
	checks += 1
end

local function near(actual, expected, message)
	assert(math.abs(actual - expected) < .00001, message)
	checks += 1
end

local function enemyState(api, kind)
	local model = Instance.new("Model")
	model.Name = kind
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Position = Vector3.new(0, 0, -3)
	root.Anchored = true
	root.Parent = model
	local humanoid = Instance.new("Humanoid")
	humanoid.Parent = model
	model.Parent = fixture
	return {
		kind = kind, config = api.config.Enemy[kind], model = model, root = root, humanoid = humanoid,
		pattern = 0, attackSeq = 0, pathToken = 0, mode = "Idle",
	}
end

local function verify(api)
	local target = { root = { Position = Vector3.zero } }
	local orc = enemyState(api, "Orc")
	api.beginEnemyAttack(orc, target, 10)
	equal(api.goblinTimestamp(), -math.huge, "Orc does not start the Goblin spacing clock")
	equal(orc.attack.definition, orc.config.attacks[1], "Orc uses its own attack")
	equal(orc.mode, "Windup", "Orc enters windup")
	equal(orc.model:GetAttribute("K0AttackRange"), 5, "Orc telegraph publishes its own range")

	local goblin, ogre = enemyState(api, "Goblin"), enemyState(api, "Ogre")
	api.beginEnemyAttack(goblin, target, 10.1)
	near(api.goblinTimestamp(), 10.1, "Goblin starts the spacing clock")
	api.beginEnemyAttack(orc, target, 10.2)
	near(api.goblinTimestamp(), 10.1, "later Orc attack preserves the spacing clock")
	for index, expected in ipairs({ 1, 1, 2 }) do
		api.beginEnemyAttack(ogre, target, 11 + index)
		equal(ogre.attack.definition, ogre.config.attacks[expected], "Ogre attack order " .. index)
	end
	near(api.goblinTimestamp(), 10.1, "Ogre attacks preserve the spacing clock")
end

local copy = production:Clone()
copy.Name = "K0EnemyAttackStartQaPrivate"
local tail = [[
return {
	config = Config,
	beginEnemyAttack = beginEnemyAttack,
	goblinTimestamp = function() return lastGoblinStart end,
}
]]
local source, replaced = copy.Source:gsub("\nreturn CombatService%s*$", function() return tail end)
assert(replaced == 1, "Cannot access the production attack-start function")
copy.Source = source
copy.Parent = production.Parent
fixture.Parent = workspace
local ok, message = xpcall(function() verify(require(copy)) end, debug.traceback)
fixture:Destroy()
copy:Destroy()
assert(ok, message)
print("K0_ENEMY_ATTACK_START_NATIVE_PASS", checks)
