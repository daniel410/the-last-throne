-- Run from the The Last Throne repository root with Lua. Local in-memory profiles only.
-- Adapted from docs/evidence/campaign-e2e-20261203/level-one.lua.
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
local Enhancement = shared("Enhancement")
local Support = shared("SupportPassRules")
local heroId = "hero"

local function fresh()
	local profile = assert(Rules.addHero(Rules.new(91074), heroId, "knight", Items))
	assert(profile.heroes[heroId].level == 1 and profile.wallet.gold == 0 and profile.wallet.diamonds == 0)
	return profile
end

local function quantity(profile, definitionId)
	return Rules.quantity(profile, heroId, definitionId)
end

local function buyPotion(profile, index, atLobby)
	return Rules.shop(profile, {
		action = "Buy", heroId = heroId, requestId = "buy-potion-" .. index,
		store = "items", offerId = "health_potion", revision = profile.revision,
	}, { atLobby = atLobby }, Items)
end

local function enhance(profile, roll)
	local weapon = assert(Rules.equipped(profile, heroId, "weapon"))
	local enhancementLevel = weapon.enhancementLevel or 0
	return Rules.shop(profile, {
		action = "Enhance", heroId = heroId, requestId = "enhance-" .. enhancementLevel .. "-" .. roll,
		store = "blacksmith", revision = profile.revision, instanceId = weapon.instanceId,
		itemVersion = weapon.version, expectedLevel = enhancementLevel, rulesVersion = Enhancement.version,
	}, { atLobby = true, enhancementRoll = roll }, Items)
end

local function equipFirstReward(profile, mode)
	local instanceId = heroId .. "-" .. mode .. "-DW-01-equipment"
	local item = assert(profile.items[instanceId])
	assert(item.definitionId == "knight_weapon_fine" and item.location.kind == "pending")
	local equipped = assert(Rules.apply(profile, {
		action = "Claim", heroId = heroId, requestId = "claim-weapon", instanceId = instanceId,
		itemVersion = item.version, revision = profile.revision, destination = "bag", quantity = 1,
	}, { atHub = true, safe = true }, Items))
	equipped = assert(Rules.apply(equipped, {
		action = "Equip", heroId = heroId, requestId = "equip-weapon", instanceId = instanceId,
		itemVersion = equipped.items[instanceId].version, revision = equipped.revision,
	}, { atHub = true, safe = true }, Items))
	assert(equipped.wallet.gold == profile.wallet.gold)
	assert(Rules.equipped(equipped, heroId, "weapon").definitionId == "knight_weapon_fine")
	print("FREE_WEAPON", mode, Items.items["knight_weapon_traveler"].stats.power, Items.items[item.definitionId].stats.power)
	return equipped
end

local function testSpending(profile, mode)
	local q = equipFirstReward(profile, mode)
	local no, reason = buyPotion(q, 1, false)
	assert(not no and reason == "ShopLobbyOnly")
	local enhanced = assert(enhance(q, 0))
	assert(enhanced.wallet.gold == q.wallet.gold - 50)
	assert(quantity(enhanced, "enhancement_gem") == quantity(q, "enhancement_gem") - 2)
	assert(enhanced.wallet.diamonds == q.wallet.diamonds)
	assert(Rules.equipped(enhanced, heroId, "weapon").enhancementLevel == 1)
	print("PLUS_ONE", mode, enhanced.wallet.gold, quantity(enhanced, "enhancement_gem"))

	local lucky = assert(enhance(enhanced, 0))
	local unlucky = assert(enhance(enhanced, 9999))
	assert(lucky.wallet.gold == unlucky.wallet.gold and lucky.wallet.gold == enhanced.wallet.gold - 50)
	assert(quantity(lucky, "enhancement_gem") == quantity(enhanced, "enhancement_gem") - 4)
	assert(quantity(unlucky, "enhancement_gem") == quantity(lucky, "enhancement_gem"))
	assert(Rules.equipped(lucky, heroId, "weapon").enhancementLevel == 2)
	assert(Rules.equipped(unlucky, heroId, "weapon").enhancementLevel == 1)
	print("PLUS_TWO_ATTEMPT", mode, lucky.wallet.gold, quantity(lucky, "enhancement_gem"))

	for _, withLogin in ipairs({false, true}) do
		local current = enhanced
		if withLogin then current = assert(Rules.claimDaily(current, 1760000000, "claim-day-one")) end
		for index = 1, 5 do
			local nextProfile, refusal = buyPotion(current, index, true)
			if not nextProfile then
				assert(refusal == "NotEnoughGold")
				print("PLUS_ONE_THEN_POTIONS", mode, withLogin, index, "DECLINED", current.wallet.gold)
				break
			end
			assert(nextProfile.wallet.gold == current.wallet.gold - 25)
			assert(quantity(nextProfile, "health_potion") == quantity(current, "health_potion") + 1)
			current = nextProfile
			print("PLUS_ONE_THEN_POTIONS", mode, withLogin, index, "SAVED", current.wallet.gold)
		end
	end
end

local function play(profile, mode, runId, chapterCount, replay)
	profile = assert(Adventure.begin(profile, heroId, "DW-01", mode, runId, profile.revision, Rules, Items))
	local sequence = 0
	local checkpoints = {}
	for index = 1, chapterCount do
		local chapter = Content.mainChapters[index]
		local active = assert(profile.heroes[heroId].expeditions.active)
		assert(active.balanceVersion == 19 and (not not active.replay) == (not not replay))
		assert(Adventure.projection(profile.heroes[heroId]).expeditionMission == chapter.id)
		local initialGold, killGold = profile.wallet.gold, 0
		for _, goal in ipairs(chapter.goals) do
			if Progress.required(Adventure.projection(profile.heroes[heroId]), goal) then
				for _, wave in ipairs(Balance.encounterWaves(chapter, goal, 1, mode, active.balanceVersion)) do
					for _, monster in ipairs(wave) do
						local xp, gold = Balance.rewards(monster, mode, active.balanceVersion, active.growthCycle)
						sequence = sequence + 1
						profile = assert(Rules.progress(profile, {
							action = "AwardXP", heroId = heroId, amount = xp, coins = gold,
							runId = runId, killId = Routes.killId(chapter, goal, "DW-01", monster),
							stream = runId, sequence = sequence, requestId = "kill_" .. sequence, rewardKind = "Defeat",
						}, {serverReward = true}, Items))
						killGold = killGold + gold
					end
				end
				if index == 1 and (goal.id == "trail_guards" or goal.id == "supply_guards") then
					print("ENCOUNTER", runId, goal.id, sequence, killGold)
				end
				local activity = goal.activity
				local steps = activity and (activity.finish and {activity.finish} or activity.steps) or {false}
				for _, step in ipairs(steps) do
					local choice = step and (step.solution or step.choices and step.choices[1].id)
						or (goal.choice and "sanctuary" or nil)
					local updated, reason = Adventure.event(profile, heroId, chapter.id, goal.id,
						choice, step and step.id or nil, Rules, Items, runId)
					assert(updated, chapter.id .. ":" .. goal.id .. " " .. tostring(reason))
					profile = updated
				end
			end
		end
		local hero = profile.heroes[heroId]
		assert(Rules.validate(profile, Items) and Adventure.projection(hero).clears[chapter.id], chapter.id)
		checkpoints[index] = profile
		print("CHAPTER", runId, chapter.id, hero.level, sequence, killGold,
			profile.wallet.gold - initialGold - killGold, profile.wallet.gold, profile.wallet.diamonds,
			quantity(profile, "enhancement_gem"), quantity(profile, "magic_stone"))
	end
	return checkpoints
end

local start = fresh()
local login = assert(Rules.claimDaily(start, 1760000000, "claim-day-one"))
local no, reason = buyPotion(start, 1, true)
assert(not no and reason == "NotEnoughGold")
no, reason = buyPotion(login, 1, true)
assert(not no and reason == "NotEnoughGold")
no, reason = enhance(start, 0)
assert(not no and reason == "NotEnoughGold")
print("START", start.wallet.gold, start.wallet.diamonds, start.heroes[heroId].level,
	quantity(start, "health_potion"), quantity(start, "health_potion_medium"),
	quantity(start, "health_potion_large"), quantity(start, "health_potion_xl"),
	quantity(start, "iron_ore"), quantity(start, "enhancement_gem"), login.wallet.gold)
print("CHAPTER_FIELDS", "run", "chapter", "level", "cumulative_kills", "chapter_kill_gold",
	"chapter_completion_gold", "wallet_gold", "wallet_diamonds", "gems", "stones")

local easy = play(start, "Easy", "easy-first", Content.mainCount, false)
local hard = play(fresh(), "Hard", "hard-first", 7, false)
assert(easy[1].wallet.gold == 123 and easy[2].wallet.gold == 307 and easy[3].wallet.gold == 377)
assert(hard[1].wallet.gold == 131 and hard[2].wallet.gold == 323 and hard[3].wallet.gold == 393)
assert(easy[7].wallet.gold == 1972 and hard[7].wallet.gold == 2182)
assert(easy[35].wallet.gold == 17685 and easy[35].wallet.diamonds == 105 and easy[35].heroes[heroId].level == 30)
assert(Support.view(easy[3], heroId).trialAvailable)
testSpending(easy[1], "Easy")
testSpending(hard[1], "Hard")
local replay = play(easy[1], "Easy", "easy-repeat", 1, true)[1]
assert(replay.wallet.gold - easy[1].wallet.gold == 36 and replay.wallet.diamonds == easy[1].wallet.diamonds)
print("PASS", "Rules 19", "In-memory treasury and shop checkpoints")
