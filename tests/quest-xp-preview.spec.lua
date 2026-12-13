-- Compare quest text against first-clear account transitions and pinned rewards.
local function shared(name) return dofile('src/shared/'..name..'.luau') end
local Log, Budget, Content = shared('DeepwoodQuestLog'), shared('CampaignGrowthBudget'), shared('CampaignContent')
local Adventure, Progress, Growth = shared('AdventureRules'), shared('DeepwoodProgress'), shared('HeroProgression')
local Rules, Items = dofile('src/server/Inventory/InventoryRules.luau'), shared('ItemCatalog')
local checks = 0
local function check(value, label)
 checks = checks + 1
 assert(value, label)
end
local function shown(chapter, version, mode, cycle)
 return tonumber(Log.reward(chapter, version, mode, cycle):match('(%d+) XP'))
end
for _,mode in ipairs({'Easy','Hard','Insane','Hell'}) do
 for _,version in ipairs({15,16,18,19}) do
  for _,chapter in ipairs(Content.chapters) do
   local expected = Budget.questXP(chapter.id, mode, version, 1) or chapter.reward.xp
   check(shown(chapter,version,mode,1)==expected, chapter.id..' '..mode..' '..version)
  end
 end
end
local first = Content.byId['DW-01']
check(shown(first)==98,'new Easy lobby preview')
check(shown(first,19,'Hell',6)==450,'repeat Hell preview')
local function earned(p)
 local g = p.heroes.hero.progression
 return Growth.xpAtLevel(g.level) + g.xp
end
local profile = assert(Rules.addHero(Rules.new(42),'hero','knight',Items))
for _,mode in ipairs({'Easy','Hard','Insane','Hell'}) do
 local run = 'preview-'..mode
 profile = assert(Adventure.begin(profile,'hero',first.id,mode,run,profile.revision,Rules,Items,19))
 local before = earned(profile)
 local view = Adventure.projection(profile.heroes.hero)
 check(view.expeditionDifficultyId==mode and view.expeditionGrowthCycle==1 and view.expeditionBalanceVersion==19,'pinned projection')
 local preview = tonumber(Log.fieldReward(first,view):match('(%d+) XP'))
 check(view.expeditionHeroLevel==profile.heroes.hero.level,'current level in projection')
 for _,goal in ipairs(first.goals) do
  if Progress.required(Adventure.projection(profile.heroes.hero),goal) then
   for _,step in ipairs(goal.activity and goal.activity.steps or {false}) do
    local choice = step and step.choices and step.choices[1].id or goal.choice and 'shared' or nil
    profile = assert(Adventure.event(profile,'hero',first.id,goal.id,choice,step and step.id or nil,Rules,Items,run))
   end
  end
 end
 check(earned(profile)-before==preview, mode..' XP paid matches preview')
end
local view = {expeditionMission='DW-Q1', expeditionFirstClear=false, expeditionDifficultyId='Easy', expeditionBalanceVersion=19, expeditionHeroLevel=50}
local side=Content.byId['DW-Q1']
check(Log.fieldReward(side,view):find('15 XP · 12 Gold',1,true),'repeat side quest')
check(Log.fieldReward(first,view):find('98 XP · 105 Gold',1,true),'other cards retain first-clear preview')
view.expeditionHeroLevel=99
check(Log.fieldReward(side,view):find('0 XP · 12 Gold',1,true),'repeat at cap')
check(Log.fieldReward(first,view):find('0 XP · 105 Gold',1,true),'first at cap')
view.expeditionMission='DW-01'
check(Log.fieldReward(first,view):find('0 XP · 18 Gold',1,true),'main repeat at cap')
print('Quest XP preview: '..checks..' checks passed')
