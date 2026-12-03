local function shared(name)
	return dofile("src/shared/" .. name .. ".luau")
end
local Rules = dofile("src/server/Inventory/InventoryRules.luau")
local Items = shared("ItemCatalog")
local Content = shared("CampaignContent")
local Progress = shared("DeepwoodProgress")
local Adventure = shared("AdventureRules")
local Difficulty = shared("Difficulty")
local Balance = shared("DeepwoodEncounterBalance")
local Routes = shared("CampaignCombatRoutes")
local runId = "level_one_qa"
local profile = assert(Rules.addHero(Rules.new(91074), "hero", "knight", Items))
assert(profile.heroes.hero.level == 1)
profile = assert(Adventure.begin(profile, "hero", "DW-01", "Easy", runId, profile.revision, Rules, Items))
local sequence = 0
for _, chapter in ipairs(Content.mainChapters) do
	local goals = 0
	local active = assert(profile.heroes.hero.expeditions.active)
	assert(Adventure.projection(profile.heroes.hero).expeditionMission == chapter.id)
	for _, goal in ipairs(chapter.goals) do
		if Progress.required(Adventure.projection(profile.heroes.hero), goal) then
			for _, wave in ipairs(Balance.encounterWaves(chapter, goal, 1, "Easy", Difficulty.version)) do
				for _, monster in ipairs(wave) do
					local xp, gold = Balance.rewards(monster, "Easy", Difficulty.version, active.growthCycle)
					sequence = sequence + 1
					local command = {
						action = "AwardXP", heroId = "hero", amount = xp, coins = gold or 0, runId = runId,
						killId = Routes.killId(chapter, goal, "DW-01", monster), stream = runId,
						sequence = sequence, requestId = "kill_" .. sequence, rewardKind = "Defeat",
					}
					profile = assert(Rules.progress(profile, command, {serverReward = true}, Items))
				end
			end
			local activity = goal.activity
			local steps = activity and (activity.finish and {activity.finish} or activity.steps) or {false}
			for _, step in ipairs(steps) do
				local choice = (step and (step.solution or step.choices and step.choices[1].id)) or (goal.choice and "sanctuary" or nil)
				local updated, reason = Adventure.event(profile, "hero", chapter.id, goal.id, choice, step and step.id or nil, Rules, Items, runId)
				assert(updated, chapter.id .. ":" .. goal.id .. " " .. tostring(reason))
				profile = updated
			end
			goals = goals + 1
		end
	end
	local hero = profile.heroes.hero
	assert(Rules.validate(profile, Items) and Adventure.projection(hero).clears[chapter.id], chapter.id)
	print(chapter.id, goals, hero.level, sequence)
end
local hero = assert(Rules.upgrade(Rules.copy(profile), Items)).heroes.hero
assert(Adventure.projection(hero).main == Content.mainCount)
assert(Adventure.projection(hero).flags["HG-07:portal"])
print("COMPLETE", Content.mainCount, hero.level, sequence, Difficulty.version)
