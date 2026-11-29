-- Level-free admission still requires progress in the selected difficulty.
local Inventory = dofile('src/server/Inventory/InventoryRules.luau')
local Items = dofile('src/shared/ItemCatalog.luau')
local Adventure = dofile('src/shared/AdventureRules.luau')
local Difficulty = dofile('src/shared/Difficulty.luau')
local Content = dofile('src/shared/CampaignContent.luau')
local Progress = dofile('src/shared/DeepwoodProgress.luau')
local GrowthBudget = dofile('src/shared/CampaignGrowthBudget.luau')
local higherModes = {'Hard', 'Insane', 'Hell'}
local previousMode = {Insane = 'Hard', Hell = 'Insane'}
local checks = 0

local function check(condition, label)
 checks = checks + 1
 assert(condition, label)
end

local function newProfile()
 return assert(Inventory.addHero(Inventory.new(42), 'hero', 'knight', Items))
end

-- Build valid saved journals through the same objective transitions used in play.
-- A higher main counter alone would leave the required clear and objective records missing.
local journals = {[0] = assert(Progress.enableExpansion(Progress.new()))}
for index, chapter in ipairs(Content.mainChapters) do
 local journal = journals[index - 1]
 for _, goal in ipairs(chapter.goals) do
  if Progress.required(journal, goal) then
   local activity = goal.activity
   local steps = activity and activity.finish and {activity.finish} or activity and activity.steps or {false}
   for _, step in ipairs(steps) do
    local choice = step and step.choices and (step.solution or step.choices[1].id) or goal.choice and 'shared' or nil
    journal = assert(Progress.apply(journal, chapter.id, goal.id, choice, step and step.id or nil))
   end
  end
 end
 check(journal.main == index and journal.clears[chapter.id], 'valid main-story checkpoint: ' .. chapter.id)
 journals[index] = journal
end

local noncombatChapters = 0
for _, chapter in ipairs(Content.chapters) do
 local required = Difficulty.requiredMain(chapter)
 if not chapter.side and not Difficulty.combat(chapter) then
  noncombatChapters = noncombatChapters + 1
 end
 for _, mode in ipairs(higherModes) do
  local profile = newProfile()
  local hero = profile.heroes.hero
  local expedition = hero.expeditions
  local prior = previousMode[mode]
  local label = mode .. ' ' .. chapter.id
  expedition.modeJournals[mode] = journals[required]
  if prior then
   expedition.clears[chapter.id] = {[prior] = true}
  end

  check(Inventory.validate(profile, Items), 'valid admission fixture: ' .. label)
  check(Difficulty.requiredLevel(chapter, mode) == 0, 'no hero-level floor: ' .. label)
  check(Difficulty.allowed(hero, chapter.id, mode), 'Lv1 qualifies with story and difficulty prerequisites: ' .. label)

  if required > 0 then
   expedition.modeJournals.Easy = journals[required]
   expedition.modeJournals[mode] = journals[required - 1]
   local allowed, reason = Difficulty.allowed(hero, chapter.id, mode)
   check(not allowed and reason == 'StoryLocked', 'Easy progress cannot supply the selected mode story prerequisite: ' .. label)
   expedition.modeJournals[mode] = journals[required]
   expedition.modeJournals.Easy = journals[0]
  end

  expedition.clears[chapter.id] = nil
  local unrelated = chapter.id == 'DW-01' and 'DW-02' or 'DW-01'
  expedition.clears[unrelated] = {Hard = true, Insane = true}
  local allowed, reason = Difficulty.allowed(hero, chapter.id, mode)
  if prior then
   check(not allowed and reason == 'PreviousDifficulty', 'previous difficulty must be cleared on the same mission: ' .. label)
  else
   check(allowed, 'Hard requires no previous difficulty clear: ' .. label)
  end
 end
 check(Difficulty.requiredLevel(chapter, 'Easy', 15) == Difficulty.entry(chapter, 15), 'legacy Easy level floor: ' .. chapter.id)
 check(Difficulty.requiredLevel(chapter, 'Easy') == GrowthBudget.entryLevel(chapter), 'current Easy level floor: ' .. chapter.id)
end
check(noncombatChapters > 0, 'upper-mode admission includes noncombat main chapters')

for _, mode in ipairs(higherModes) do
 local profile = newProfile()
 local prior = previousMode[mode]
 if prior then
  profile.heroes.hero.expeditions.clears['DW-01'] = {[prior] = true}
 end
 for version = 1, Difficulty.version do
  local admitted = assert(Adventure.begin(profile, 'hero', 'DW-01', mode, 'level_free', profile.revision, Inventory, Items, version))
  local hero = admitted.heroes.hero
  local run = {id = 'level_free', missionId = 'DW-01', difficultyId = mode, rulesVersion = version}
  check(Difficulty.verifyRun(hero, run), 'Lv1 can enter and rejoin: ' .. mode .. ' rule ' .. version)
  check(hero.level == 1, 'admission preserves hero level')
 end
end

local allowed, reason = Difficulty.allowed(newProfile().heroes.hero, 'DW-01', 'Nightmare')
check(not allowed and reason == 'InvalidMission', 'unsupported mode rejected')
print('Difficulty level-free admission: ' .. checks .. ' checks passed')
