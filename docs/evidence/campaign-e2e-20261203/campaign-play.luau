-- Run through Roblox Studio --task RunScript against a copied local place.
assert(game.PlaceId == 0 and game:GetService("RunService"):IsStudio(), "Local Studio only")
local test = game:GetService("StudioTestService")
assert(test.EditModeActive, "Start from edit mode")

local server = [==[
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Server = game:GetService("ServerScriptService").Server
local Test = game:GetService("StudioTestService")
local Http = game:GetService("HttpService")
local Content = require(RS.Shared.CampaignContent)
local Progress = require(RS.Shared.DeepwoodProgress)
local Routes = require(RS.Shared.CampaignCombatRoutes)
local Access = require(RS.Shared.CampaignAccess)
local Story = require(Server.Story.DeepwoodService)
local Inventory = require(Server.Inventory.InventoryService)
local Session = require(Server.Lobby.HeroSessionService)
local Combat = require(Server.Combat.CombatService)
local Bounds = require(RS.Shared.CampaignBounds)
local report = {chapters = {}, mapVisits = {}, bossPhases = {}, checks = 0}
local started = os.clock()
local player
local done = RS:WaitForChild("CampaignQAFinalClient")
done.OnServerEvent:Connect(function(sender, text)
	if sender == player then player:SetAttribute("CampaignQAFinalClient", text) end
end)

local function check(value, label)
	report.checks += 1
	assert(value, label)
	return value
end

local function await(label, seconds, predicate)
	local deadline = os.clock() + seconds
	repeat
		local value = predicate()
		if value then return value end
		task.wait(0.05)
	until os.clock() > deadline
	error("Timed out: " .. label, 2)
end

local function newVector(position)
	return Vector3.new(table.unpack(position))
end

local function relocate(position)
	local character = check(player.Character, "character")
	local root = character:FindFirstChild("HumanoidRootPart")
	check(root and character.Humanoid.Health > 0, "living hero")
	if root:CanSetNetworkOwnership() then root:SetNetworkOwner(nil) end
	assert(Combat.relocateForStoryGate(player, CFrame.new(position)), "QA placement requires a live combat session")
end

local function at(position)
	local x, y, z = table.unpack(position)
	local root = player.Character.HumanoidRootPart
	local human = player.Character.Humanoid
	local leg = human.RigType == Enum.HumanoidRigType.R6 and player.Character:FindFirstChild("Left Leg")
	local height = human.HipHeight + root.Size.Y / 2 + (leg and leg.Size.Y or 0)
	relocate(Vector3.new(x, math.max(y, Bounds.surface(x, z) or y) + height + 0.15, z))
end

local function questKey(chapter, goal)
	return chapter.id .. ":" .. goal.id
end

local function enemiesFor(folder, key, runId)
	local result = {}
	for _, enemy in folder:GetChildren() do
		local human = enemy:FindFirstChildOfClass("Humanoid")
		if human and human.Health > 0 and enemy:GetAttribute("DeepwoodEncounter") == key .. ":" .. runId
			and not enemy:GetAttribute("StoryPacified") then
			table.insert(result, enemy)
		end
	end
	return result
end

local function run()
	player = await("Studio player", 20, function() return Players:GetPlayers()[1] end)
	check(game.PlaceId == 0 and game:GetService("RunService"):IsStudio(), "Studio only")
	local hero = await("new hero", 90, function() return Session.getActiveHero(player) end)
	local id = hero.heroId
	local function journal() return Inventory.storyState(player, id) end
	local function currentRun() return Inventory.expedition(player, id) end
	local initial = check(journal(), "new hero journal")
	check(initial.main == 0 and not next(initial.clears), "fresh story progress")
	report.initialLevel = Inventory.growth(player, id).level
	player:SetAttribute("CampaignQAReady", true)
	await("Solo admission", 90, function()
		return player:GetAttribute("K0SessionPhase") == "Tutorial"
			and player.Character and player.Character:GetAttribute("K0SpawnReady") and Combat.snapshotVitals(player) and currentRun()
	end)
	check(player:GetAttribute("TLTInventoryMode") == "Studio session", "session-only inventory adapter")
	local admission = currentRun()
	check(admission.missionId == "DW-01" and admission.difficultyId == "Easy", "first Easy expedition")
	check(journal().expansionVersion == 1 and journal().combatPacingVersion == 1, "current required story and combat")
	report.ruleVersion = admission.balanceVersion
	local enemies = workspace.DeepwoodK0.Enemies

	for number, chapter in Content.mainChapters do
		local row = {id = chapter.id, goals = 0, waves = 0, defeats = 0, steps = 0}
		report.chapters[number] = row
		report.current = chapter.id
		check(journal().expeditionMission == chapter.id, "automatic handoff to " .. chapter.id)
		if number == 1 then
			check(Access.region(player.Character.HumanoidRootPart.Position.X, player.Character.HumanoidRootPart.Position.Z) == chapter.zone, "spawned at first map")
		end
		-- Confirm server admission at each chapter after its predecessor was saved.
		-- This controlled placement is separate from the physical walking run.
		await("epic loaded for " .. chapter.id, 60, function()
			return workspace.DeepwoodCampaign:GetAttribute("Epic" .. chapter.epic .. "Ready")
		end)
		at(Content.zones[chapter.zone].center)
		local region = await("region " .. chapter.zone, 45, function()
			return player:GetAttribute("TLTStoryRegion") == chapter.zone and chapter.zone
		end)
		table.insert(report.mapVisits, region)

		while not journal().clears[chapter.id] do
			local state = journal()
			local goal
			for _, candidate in chapter.goals do
				if Progress.required(state, candidate) and Progress.available(state, chapter, candidate) then
					goal = candidate
					break
				end
			end
			check(goal, "available mandatory objective in " .. chapter.id)
			local key = questKey(chapter, goal)
			report.current = key
			print("CAMPAIGN_QA_GOAL " .. key)
			if #goal.enemies > 0 then
				local encounter = function() return Story.encounterState(player, id)[key] end
				local routeEntry = Routes.entry(chapter, goal, currentRun(), 1)
				at(routeEntry or goal.position)
				if not encounter() then Story.interact(player, chapter.id, goal.id) end
				local battle = await("start " .. key, 12, encounter)
				local killed = {}
				for wave = 1, battle.waves do
					if journal().flags[key] then break end
					battle = await(key .. " wave " .. wave, 15, function()
						local info = encounter()
						return info and (info.waiting or info.wave == wave) and info
					end)
					at(battle.position)
					Story.stepEncounters()
					local models = await("spawn wave " .. key .. ":" .. wave, 12, function()
						local active = {}
						for _, enemy in enemiesFor(enemies, key, admission.runId) do
							if enemy:GetAttribute("StoryWave") == wave and not killed[enemy] then table.insert(active, enemy) end
						end
						return #active > 0 and active
					end)
					row.waves += 1
					for _, enemy in models do
						killed[enemy] = true
						local human = enemy:FindFirstChildOfClass("Humanoid")
						local kind = enemy:GetAttribute("EnemyKind")
						for _ = 1, 5 do
							if human.Health <= 0 or enemy:GetAttribute("StoryPacified") then break end
							local damage = Story.bossDamage(enemy, human.MaxHealth * 2)
							human:TakeDamage(damage)
							if enemy:GetAttribute("StoryShield") == true then
								check(Story.bossDamage(enemy, human.MaxHealth) == 0, "boss shield protects " .. kind)
								for index, offset in {-22, 22} do
									relocate(newVector(battle.position) + Vector3.new(offset, 3, 0))
									check(Story.breakPillar(player, key .. ":" .. admission.runId, index), "boss shield link " .. kind)
								end
								report.bossPhases[kind] = true
							end
						end
						check(human.Health <= 0 or enemy:GetAttribute("StoryPacified") == true, "engine processed defeat " .. kind)
						row.defeats += 1
					end
					task.wait(0.16)
				end
			elseif goal.choice and not goal.activity then
				at(goal.position)
				Story.interact(player, chapter.id, goal.id)
				player:SetAttribute("CampaignQAChoice", "sanctuary")
			elseif goal.activity and goal.activity.steps then
				local activity = goal.activity
				local function nextStep() return Progress.nextStep(journal(), chapter, goal) end
				if activity.mode == "escort" and not activity.finish then
					at(goal.position)
					Story.interact(player, chapter.id, goal.id)
					local actor = await("escort actor " .. key, 10, function()
						for _, model in workspace.DeepwoodCampaign:GetChildren() do
							if model:IsA("Model") and model:GetAttribute("NPCPrivateOwnerUserId") == player.UserId
								and model.Name == activity.actor and model.PrimaryPart then return model end
						end
					end)
					await("escort " .. key, 25, function()
						if journal().flags[key] then return true end
						relocate(actor.PrimaryPart.Position + Vector3.new(0, 3.5, 2))
						Story.stepActivities(0.25)
					end)
				else
					while nextStep() do
						local step = nextStep()
						at(step.position)
						local needsPrompt = activity.finish and step.prompt
							or not activity.finish and activity.mode ~= "trail" and activity.mode ~= "travel"
						if needsPrompt then
							Story.interactStep(player, chapter.id, goal.id, step.id)
							if step.choices then
								player:SetAttribute("CampaignQAAnswer", key .. ":" .. step.id .. ":" .. (step.solution or step.choices[1].id))
							end
						end
						await("saved step " .. key .. ":" .. step.id, 10, function() return nextStep() ~= step end)
						row.steps += 1
					end
				end
			else
				at(goal.position)
				Story.interact(player, chapter.id, goal.id)
			end
			await("saved objective " .. key, 15, function() return journal().flags[key] end)
			row.goals += 1
		end
		local state = journal()
		check(state.main == number and Progress.validate(state), "valid checkpoint after " .. chapter.id)
		row.complete = true
		row.next = state.expeditionMission
		print("CAMPAIGN_QA_CHAPTER " .. Http:JSONEncode(row))
	end
	local last = journal()
	report.finalMain = last.main
	report.finalLevel = Inventory.growth(player, id).level
	check(last.clears["HG-07"] and last.flags["HG-07:crownheart"] and last.flags["HG-07:portal"], "Crownheart recovered and portal closed")
	await("final completion remote/UI", 12, function() return player:GetAttribute("CampaignQAFinalClient") end)
	report.completionUi = player:GetAttribute("CampaignQAFinalClient")
	player:SetAttribute("CampaignQAReturn", true)
	await("return to Dawnspire", 35, function()
		return player:GetAttribute("K0SessionPhase") == "Lobby"
			and player.Character and player.Character:GetAttribute("K0SpawnReady")
	end)
	check(journal().main == Content.mainCount and journal().clears["HG-07"], "Dawnspire shows saved final progress")
	report.returnedToLobby = true
end

local ok, failure = xpcall(run, debug.traceback)
report.ok = ok
report.seconds = math.floor(os.clock() - started)
report.error = not ok and tostring(failure) or nil
print("CAMPAIGN_QA_RESULT " .. Http:JSONEncode(report))
Test:EndTest(report)
]==]

local client = [==[
local player = game:GetService("Players").LocalPlayer
local RS = game:GetService("ReplicatedStorage")
local remotes = RS:WaitForChild("Remotes")
local hero = remotes:WaitForChild("K0HeroRequest")
local expedition = remotes:WaitForChild("ExpeditionRequest")
local ready, selected, configured
remotes:WaitForChild("K0HeroState").OnClientEvent:Connect(function(state, request, failure)
	if request == "campaign-create" then
		assert(not failure, tostring(failure))
		selected = state.selectedHeroId
	elseif request == "campaign-state" then
		ready = state.canManage and #state.heroes == 0
	end
end)
remotes:WaitForChild("ExpeditionState").OnClientEvent:Connect(function(state)
	if state.requestId == "campaign-configure" then configured = state.selection and state.selection.missionId == "DW-01" and not state.error end
	if state.requestId == "campaign-solo" and state.error then warn("CAMPAIGN_QA_SOLO " .. state.error) end
end)
while not ready do
	hero:FireServer("GetState", "campaign-state")
	task.wait(0.5)
end
hero:FireServer("CreateHero", "campaign-create", "knight")
while not selected or not player:GetAttribute("CampaignQAReady") do task.wait(0.1) end
expedition:FireServer({action = "Configure", missionId = "DW-01", difficultyId = "Easy", requestId = "campaign-configure"})
while not configured do task.wait(0.1) end
task.wait(0.5)
expedition:FireServer({action = "Solo", requestId = "campaign-solo"})

local request = remotes:WaitForChild("DeepwoodRequest", 90)
local done = RS:WaitForChild("CampaignQAFinalClient")
local function storyRequest(action, attribute)
	local value = player:GetAttribute(attribute)
	-- Production DeepwoodRequest uses a shared 0.4-second request gap.
	task.wait(0.5)
	request:FireServer(action, value)
end
player:GetAttributeChangedSignal("CampaignQAAnswer"):Connect(function()
	storyRequest("Answer", "CampaignQAAnswer")
end)
player:GetAttributeChangedSignal("CampaignQAChoice"):Connect(function()
	storyRequest("Choose", "CampaignQAChoice")
end)
player:GetAttributeChangedSignal("CampaignQAReturn"):Connect(function()
	hero:FireServer("ReturnLobby", "campaign-return")
end)
remotes:WaitForChild("DeepwoodState").OnClientEvent:Connect(function(state)
	if state.completion and state.completion.id == "HG-07" then
		task.wait(0.8)
		local ui = "completion event received"
		for _, item in player.PlayerGui:GetDescendants() do
			if item:IsA("TextLabel") and item.Text == "THE CROWNHEART IS HOME" and item.Visible then
				ui = "campaign completion heading rendered"
				break
			end
		end
		done:FireServer(ui)
	end
end)
]==]

local remote = Instance.new("RemoteEvent")
remote.Name = "CampaignQAFinalClient"
remote.Parent = game:GetService("ReplicatedStorage")
for _, item in {
	{"Script", server, game:GetService("ServerScriptService")},
	{"LocalScript", client, game:GetService("StarterPlayer").StarterPlayerScripts},
} do
	local probe = Instance.new(item[1])
	probe.Name = "CampaignEndToEndQA"
	probe.Source = item[2]
	probe.Parent = item[3]
end

-- Let Studio finish opening the Place before starting Solo.
task.wait(4)
local result = test:ExecutePlayModeAsync("Campaign end-to-end QA")
print("CAMPAIGN_E2E " .. game:GetService("HttpService"):JSONEncode(result))
assert(result and result.ok, result and result.error or "Incomplete campaign test")
