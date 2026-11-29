-- Loaded only by the isolated Studio playtest runner.
local Run = game:GetService("RunService")
assert(game.PlaceId == 0 and Run:IsStudio() and Run:IsServer(), "Local Studio server only")

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Test = game:GetService("StudioTestService")
local Shared = RS.Shared
local Server = game.ServerScriptService.Server
local Campaign = require(Shared.CampaignContent)
local Progress = require(Shared.DeepwoodProgress)
local Difficulty = require(Shared.Difficulty)
local Balance = require(Shared.DeepwoodEncounterBalance)
local Routes = require(Shared.CampaignCombatRoutes)
local Growth = require(Shared.HeroProgression)
local Combat = require(Server.Combat.CombatService)
local Story = require(Server.Story.DeepwoodService)
local World = require(Server.World.CampaignWorld)
local report = {}

local function waitUntil(predicate, timeout, message)
	local untilAt = os.clock() + timeout
	repeat
		local value = predicate()
		if value then return value end
		task.wait(.05)
	until os.clock() >= untilAt
	error(message, 2)
end

task.delay(175, function()
	Test:EndTest({ error = "Studio playtest timed out", cases = report })
end)

local function run()
	local player = Players:GetPlayers()[1] or Players.PlayerAdded:Wait()
	local session = { heroId = "studio-knight", baseClassId = "knight", epoch = 1, characterGeneration = 1, growth = Growth.new(58) }
	local journal, admission
	local field = Instance.new("Model")
	field.Name = "DeepwoodK0"
	field.Parent = workspace
	local enemies = Instance.new("Folder")
	enemies.Name = "Enemies"
	enemies.Parent = field
	local fixture = Instance.new("Folder")
	fixture.Name = "TDQuadrupedPlay"
	local selected = Instance.new("ObjectValue")
	selected.Name = "Target"
	selected.Parent = fixture
	local finish = Instance.new("RemoteEvent")
	finish.Name = "Finish"
	finish.Parent = fixture
	local clientReady, clientReport
	finish.OnServerEvent:Connect(function(owner, data)
		if owner ~= player then return end
		if data == "ready" then clientReady = true
		elseif type(data) == "table" and data.kind == fixture:GetAttribute("Kind") then clientReport = data end
	end)
	fixture.Parent = RS

	local world = World.create(5, World.create(3))
	local function context(owner, character)
		if owner == player and character and owner.Character == character then return session end
	end
	local inventory = {
		storyState = function() return journal end,
		expedition = function() return admission end,
		supportState = function() return { active = false, credits = 0 } end,
		awardXP = function() end,
		storyEvent = function() return "Busy" end,
	}
	Combat.start(enemies, context)
	Story.start({
		world = world, enemies = enemies, inventory = inventory, combat = Combat,
		heroSession = { getActiveHero = function(owner) if owner == player then return session end end, getCombatContext = context },
	})
	waitUntil(function() return clientReady end, 15, "Client did not start")

	local function seed(chapter, goal, lastClearedWave)
		journal = Progress.new()
		journal.main = chapter.side and chapter.minMain or chapter.number - 1
		journal.choice = "shared"
		journal.expeditionMission = chapter.id
		for n = 1, journal.main do
			local previous = Campaign.mainChapters[n]
			journal.clears[previous.id] = true
			journal.coins += previous.journalCoins or previous.reward.coins
			for _, g in ipairs(previous.goals) do
				if Progress.required(journal, g) then journal.flags[previous.id .. ":" .. g.id] = true end
			end
		end
		if chapter.side then journal.accepted[chapter.id] = true end
		for _, g in ipairs(chapter.goals) do
			if g == goal then break end
			if Progress.required(journal, g) then journal.flags[chapter.id .. ":" .. g.id] = true end
		end
		assert(Progress.validate(journal) and Progress.available(journal, chapter, goal), "Invalid seeded journal for " .. chapter.id)
		admission = { runId = chapter.id .. ":" .. goal.id, missionId = chapter.id, difficultyId = "Easy", balanceVersion = Difficulty.version, kills = {} }
		local waves = Balance.encounterWaves(chapter, goal, 1, admission.difficultyId, admission.balanceVersion)
		for index = 1, lastClearedWave do
			for _, spec in ipairs(waves[index]) do admission.kills[Routes.killId(chapter, goal, admission.missionId, spec)] = true end
		end
		return Vector3.new(table.unpack(assert(Routes.entry(chapter, goal, admission, 1))))
	end

	local function encounter(kind, chapterId, goalId, clearedWaves)
		clientReport = nil
		selected.Value = nil
		enemies:ClearAllChildren()
		player:SetAttribute("K0SessionPhase", nil)
		local chapter = Campaign.byId[chapterId]
		local at = seed(chapter, Progress.goal(chapter, goalId), clearedWaves)
		player:RequestStreamAroundAsync(at, 5)
		player:LoadCharacterAsync()
		local character = player.Character
		local human = character:WaitForChild("Humanoid")
		character:PivotTo(CFrame.new(at + Vector3.new(0, 3, 0)))
		character:SetAttribute("K0SpawnReady", true)
		waitUntil(function() return Combat.snapshotVitals(player) end, 8, "Hero combat did not initialize")
		Story.interact(player, chapterId, goalId)
		local target = waitUntil(function()
			for _, model in ipairs(enemies:GetChildren()) do
				if model:GetAttribute("EnemyKind") == kind then return model end
			end
		end, 8, "Story encounter did not spawn " .. kind)
		local spawn = target.HumanoidRootPart.Position
		local radial = Vector3.new(spawn.X - at.X, 0, spawn.Z - at.Z).Unit
		assert(Combat.relocateForStoryGate(player, CFrame.lookAt(at + radial * 34 + Vector3.new(0, 3, 0), spawn)), "Combat spawn relocation failed")
		fixture:SetAttribute("Kind", kind)
		selected.Value = target
		local result = waitUntil(function() return clientReport end, 27, "No client report for " .. kind)
		result.chapter = chapterId
		result.goal = goalId
		result.wave = target:GetAttribute("StoryWave")
		result.storyRules = target:GetAttribute("StoryRulesVersion")
		result.serverHeroHealth = human.Health
		table.insert(report, result)
	end

	for _, args in ipairs({
		{ "IceWolf", "FV-03", "wolves", 0 },
		{ "IceBear", "FV-03", "bear", 0 },
		{ "KingIceBear", "FV-Q3", "guardian", 1 },
		{ "Hellhound", "HG-05", "hellhounds", 0 },
	}) do
		local ok, err = pcall(encounter, table.unpack(args))
		if not ok then table.insert(report, { kind = args[1], error = tostring(err), pass = false }) end
	end
	return report
end

local ok, result = xpcall(run, debug.traceback)
Test:EndTest(if ok then { cases = result } else { error = tostring(result), cases = report })
