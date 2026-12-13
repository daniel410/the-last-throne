-- RPG-only roster, items and hero growth share one account fence. Studio uses a session adapter.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local Catalog = require(ReplicatedStorage.Shared.ItemCatalog)
local Growth = require(ReplicatedStorage.Shared.HeroProgression)
local Rules = require(script.Parent.InventoryRules)
local Store = require(script.Parent.AccountStore)
local DiamondReceipts = require(script.Parent.Parent.Lobby.DiamondReceiptRules)
local Service = {}
local accounts, options, adapter, stateRemote, openRemote
accounts = {}
local sessionOnly = RunService:IsStudio()
if sessionOnly then
	Rules = require(script.Parent.StudioTestRules).wrap(Rules, Growth)
end
local started = false
-- A short, fixed window lets a finishing story pack commit its kill receipts
-- in the same write as the objective. A lone kill still flushes on its own.
local storyRewardBatchWindow = 0.65

local function deathNotice(player,id,status,lost)
 player:SetAttribute('TLTDeathXPLost',lost)
 player:SetAttribute('TLTDeathXPState',status)
 -- Commit the notification last so clients never combine an old amount with a new death.
 player:SetAttribute('TLTDeathXPNotice',id..':'..status)
end
local function commitStory(player,state,transform)
 state.busy=true
 local profile,reason=state.store:transact(player.UserId,transform)
 if profile then
  state.profile,state.valid,state.errorCode=profile,true,nil
  local pending=state.storyRewardTransaction
  if pending then for _=1,#pending.batch do table.remove(state.rewards,1)end end
 elseif reason=='SaveUnknown' or reason=='AccountBusy' then
  state.valid,state.errorCode=false,reason
 end
 if reason~='SaveUnknown' and reason~='AccountBusy' then
  state.storyPending,state.storyRewardTransaction=nil,nil
 end
 return profile,reason
end
local function publish(player, requestId, errorCode)
	if stateRemote and player.Parent == Players then stateRemote:FireClient(player, Service.snapshot(player), requestId, errorCode) end
end
function Service.ready(player)
	local state = accounts[player]
	return state ~= nil and state.valid and not state.vitalsPending and not state.busy
end
function Service.available(player)
	local state = accounts[player]
	return state ~= nil and state.valid and not state.vitalsPending and not state.closing
end
function Service.busy(player)
	local state = accounts[player]
	return state ~= nil and state.busy == true
end
function Service.open(player)
	local previous = accounts[player]
	if previous and (previous.busy or previous.closing or previous.vitalsPending) then return nil, "AccountBusy" end
	local state = previous or {
		store = Store.new(adapter, Rules, Catalog, os.time, task.wait, HttpService:GenerateGUID(false)),
		delivered = {}, tokens = 12, refillAt = os.clock(),
	}
 if not previous then state.flushReveals=require(script.Parent.ExplorationSaveBuffer).attach(state,Rules) end
	state.busy, state.valid = true, false
	accounts[player] = state
	local profile, errorCode = state.store:open(player.UserId)
	if accounts[player] ~= state or player.Parent ~= Players then
		state.busy = false
		if accounts[player] == state then accounts[player] = nil end
		state.store:close(player.UserId)
		return nil, "Unavailable"
	end
	state.busy = false
	state.profile, state.valid, state.errorCode = profile, profile ~= nil, errorCode
	player:SetAttribute("TLTInventoryMode", sessionOnly and "Studio session" or "RPG test save")
	return profile and Rules.copy(profile.heroes), errorCode, profile and profile.lastSelectedHeroId
end

local function snapshotVitals(player)
	if not options.combat.snapshotVitals then return end
	local heroId, vitals = options.combat.snapshotVitals(player)
	if heroId then return {heroId = heroId, vitals = Rules.copy(vitals)} end
end

local function savePendingVitals(player, state, recovering)
	local pending = state.vitalsPending
	local function save(current)
		return Rules.saveVitals(current, pending.heroId, pending.vitals)
	end
	-- Recovery can extend an expired lease only if it is still the same token and epoch.
	local profile, reason
	if recovering then
		profile, reason = state.store:renew(player.UserId, save)
	else
		profile, reason = state.store:transact(player.UserId, save)
	end
	if profile then
		state.profile, state.renewPending = profile, nil
	end
	if reason ~= "SaveUnknown" and (reason ~= "AccountBusy" or recovering) then
		state.vitalsPending = nil
	end
	state.valid, state.errorCode = profile ~= nil, reason
	return reason
end

function Service.close(player)
	local state = accounts[player]
	if not state or state.closeStarted then return end
 state.closeStarted = true
 if state.transferPrepared and not state.busy then accounts[player]=nil;return end
	state.closing = true
	-- Freeze combat eligibility before reading its final authoritative resources.
	local finalVitals = not state.vitalsPending and snapshotVitals(player)
	-- An in-flight committed mutation must settle before releasing its fence.
	task.spawn(function()
		while state.busy do task.wait(0.1) end
		if accounts[player] ~= state then return end
		if state.transferPrepared then accounts[player] = nil; return end
		local deadline=os.clock()+10
		while state.storyRewardTransaction and os.clock()<deadline do
			local _,reason=commitStory(player,state,state.storyRewardTransaction.transform)
			state.busy=false
			if reason~='SaveUnknown' then break end
			task.wait(.5)
		end
        while accounts[player]==state and state.revealJobs and #state.revealJobs>0 and os.clock()<deadline do
            state.busy=true
            local _,reason=state.flushReveals(player.UserId)
            state.busy=false
            if reason then task.wait(.5) end
        end
        state.busy=false
		while accounts[player]==state and state.rewards and #state.rewards>0 and os.clock()<deadline do
			local reason,count=Service.progress(player,state.rewards[1],true)
			if not reason then for _=1,count do table.remove(state.rewards,1)end
			elseif reason=="SaveUnknown" or reason=="Busy" then task.wait(.5) else break end
		end
		if accounts[player] ~= state then return end
		state.busy = true
		local recovering = state.vitalsPending ~= nil
		state.vitalsPending = state.vitalsPending or finalVitals or nil
		while state.vitalsPending do
			local reason = savePendingVitals(player, state, recovering)
			if not reason then break end
			if not state.vitalsPending or os.clock() >= deadline then accounts[player] = nil; return end
			recovering = true
			task.wait(0.5)
		end
		state.store:close(player.UserId)
		accounts[player] = nil
	end)
end
-- Keep the original lobby request and its server-generated ID until its
-- outcome is known. Only renew the same lease, never reopen a moved account.
local function saveRoster(player, state, transform)
	state.busy, state.rosterSaving = true, true
	local profile, reason = state.store:transact(player.UserId, transform)
	local delay = 1
	while reason == "SaveUnknown" do
		state.valid, state.errorCode = false, reason
		-- Let PlayerRemoving release the lease promptly even at maximum backoff.
		for _ = 1, delay do
			if accounts[player] ~= state or state.closing or player.Parent ~= Players then break end
			task.wait(1)
		end
		if accounts[player] ~= state or state.closing or player.Parent ~= Players then break end
		profile, reason = state.store:renew(player.UserId, transform)
		delay = math.min(delay * 2, 15)
	end
	state.busy, state.rosterSaving = false, nil
	if accounts[player] ~= state or state.closing or player.Parent ~= Players then return "Unavailable" end
	if not profile then
		if reason == "AccountBusy" then state.valid = false end
		state.errorCode = reason
		return reason
	end
	state.profile, state.valid, state.errorCode = profile, true, nil
	publish(player)
	return nil
end

function Service.createHero(player, heroId, classId)
	local state = accounts[player]
	if not Service.ready(player) or state.closing then return "Unavailable" end
	local attempted = false
	return saveRoster(player, state, function(current)
		local existing = current.heroes[heroId]
		if attempted and existing and existing.baseClassId == classId and current.lastSelectedHeroId == heroId then
			return current, nil, true
		end
		local nextProfile, reason = Rules.addHero(current, heroId, classId, Catalog)
		if nextProfile then attempted = true end
		return nextProfile, reason
	end)
end

function Service.selectHero(player, heroId)
	local state = accounts[player]
	if not Service.ready(player) or state.closing then return "Unavailable" end
	if type(heroId) ~= "string" or not state.profile.heroes[heroId] then return "HeroNotOwned" end
	if state.profile.lastSelectedHeroId == heroId then return nil end
	return saveRoster(player, state, function(current)
		return Rules.selectHero(current, heroId)
	end)
end
function Service.stats(player, heroId)
	local state = accounts[player]
	if not state or not state.valid or not state.profile.heroes[heroId] then return nil end
	return Rules.stats(state.profile, heroId, Catalog)
end
function Service.counts(player, heroId)
	local state = accounts[player]
	local hero = state and state.profile and state.profile.heroes[heroId]
	if not hero then return {0, 0}, {"health_potion", "mana_potion"} end
	local counts = {}
	for index = 1, 2 do counts[index] = Rules.quantity(state.profile, heroId, hero.quickSlots[index]) end
	return counts, Rules.copy(hero.quickSlots)
end
function Service.growth(player, heroId)
	local state=accounts[player]
	local hero=state and state.profile and state.profile.heroes[heroId]
	return hero and Growth.copy(hero.progression)
end
function Service.vitals(player,heroId)
 local s=accounts[player]
 local h=s and s.profile and s.profile.heroes[heroId]
 return h and Rules.copy(h.vitals)
end
-- Only the combat service can supply a checkpoint; no client payload is accepted.
function Service.captureVitals(player)
	local state = accounts[player]
	if not state or not state.valid or state.vitalsPending or state.busy then return "Unavailable" end
	state.vitalsPending = snapshotVitals(player)
	if not state.vitalsPending then return end
	state.busy = true
	local reason = savePendingVitals(player, state, false)
	state.busy = false
	return reason
end
-- One account fence serializes items, point investments and XP. Unknown writes
-- retry the exact command; no new reward sequence is issued during recovery.
function Service.progress(player, command, serverReward)
	local state=accounts[player]
	if not state or state.busy or state.closing and not serverReward then return "Busy" end
	if state.storyRewardTransaction then return "Busy" end
	local pending=state.growthPending
	if not state.valid and not (pending and pending.requestId==command.requestId) then return state.errorCode or "Unavailable" end
	if pending then
		if pending.requestId~=command.requestId then return "Busy" end
		local function same(a,b)
			if type(a)~=type(b) then return false end
			if type(a)~="table" then return a==b end
			for k,v in pairs(a) do if not same(v,b[k]) then return false end end
			for k in pairs(b) do if a[k]==nil then return false end end
			return true
		end
		if not same(command,pending) then return "RequestConflict" end
		command=Growth.copy(pending)
	end
	local initial=options.heroSession.getInventoryContext(player)
	local investment=command.action=="AllocateStats" or command.action=="TrainSkill" or command.action=="SetSkillSlot"
 if not serverReward then
  if not initial or initial.heroId~=command.heroId or options.heroSession.isBusy(player) then return "WaitForLobby" end
  if command.action~="Advance" and not initial.atHub and not (investment and options.combat.isSafeForEquipment(player)) then return investment and "UnsafeGrowth" or "WaitForLobby" end
 end
	state.busy=true
	state.growthPending=Growth.copy(command)
 local batch=state.growthBatch or {Growth.copy(command)}
 if not state.growthBatch and serverReward and command.action=='AwardXP' and state.rewards and state.rewards[1]==command then
  for index=2,math.min(#state.rewards,32)do
   local nextCommand=state.rewards[index]
   if nextCommand.action~='AwardXP' then break end
   table.insert(batch,Growth.copy(nextCommand))
  end
 end
 state.growthBatch=batch
	local profile,errorCode=state.store:transact(player.UserId,function(current)
		local context={serverReward=serverReward==true}
		if not serverReward then
			local latest=options.heroSession.getInventoryContext(player)
			local sameLife=latest and initial and latest.heroId==initial.heroId and latest.generation==initial.generation
   if command.action=="Advance" and not sameLife then return nil,"Changed" end
   context.atHub=sameLife and latest.atHub
   context.canInvest=sameLife and investment and options.combat.isSafeForEquipment(player)
		end
  for _,entry in ipairs(batch)do
   local nextProfile,reason=Rules.progress(current,entry,context,Catalog)
   if not nextProfile then return nil,reason end
   current=nextProfile
  end
  return current
	end)
	if profile then
		state.profile,state.valid,state.errorCode=profile,true,nil
		state.growthPending=nil;state.growthBatch=nil
  if command.action=='DeathPenalty' then
   local receipt=profile.operations[command.requestId]
   if receipt and state.latestDeathId==command.requestId then deathNotice(player,command.requestId,'Saved',receipt.xpLost or 0) end
  end
		Service.refreshCharacter(player)
		options.heroSession.refresh(player)
	elseif errorCode=="SaveUnknown" or errorCode=="AccountBusy" then
		state.valid,state.errorCode=false,errorCode
	else state.growthPending=nil;state.growthBatch=nil end
	state.busy=false
	publish(player,command.requestId,errorCode)
	return errorCode,#batch
end
local function runGrowthQueue(player,state)
	if state.rewardWorker then return end
	state.rewardWorker=true
	task.spawn(function()
  -- Coalesce kills from the same combat tick before taking the account fence.
  task.wait()
		while accounts[player]==state and #state.rewards>0 and not state.closing do
			local command=state.rewards[1]
			local reason,count=Service.progress(player,command,true)
			if not reason then
				for _=1,count do table.remove(state.rewards,1)end
				-- Let a waiting objective capture the next unsent rewards.
				if #state.rewards>0 and options.storyPending and options.storyPending(player) then task.wait(.15)end
			elseif reason=="Busy" or reason=="SaveUnknown" or state.pending and state.errorCode=="SaveUnknown" then task.wait(1)
			else
    if command.action=='DeathPenalty' then deathNotice(player,command.requestId,'Unavailable',nil) end
    break
   end
		end
		state.rewardWorker=false
	end)
end
function Service.awardXP(player,heroId,amount,defeat,coins,runId,killId)
	local state=accounts[player]
	if not state or not state.valid or state.closing or not state.profile.heroes[heroId] then return end
	state.rewards=state.rewards or {}
	state.rewardSequences=state.rewardSequences or {}
	local saved=state.profile.heroes[heroId].progression
	local sequence=(state.rewardSequences[heroId] or (saved.rewardStream==state.store.token and saved.rewardSequence or 0))+1
	state.rewardSequences[heroId]=sequence
	table.insert(state.rewards,{action="AwardXP",heroId=heroId,amount=amount,coins=coins or 0,runId=runId,killId=killId,rewardKind=defeat and "Defeat" or nil,stream=state.store.token,sequence=sequence,requestId="xp_"..heroId.."_"..sequence})
 if runId and killId and #state.rewards<32 then
  if not state.storyRewardFlushScheduled and not state.rewardWorker then
   state.storyRewardFlushScheduled=true
   task.delay(storyRewardBatchWindow,function()
    state.storyRewardFlushScheduled=nil
    if accounts[player]==state and not state.closing and #state.rewards>0 then runGrowthQueue(player,state)end
   end)
  end
 else runGrowthQueue(player,state)end
end
-- Called only by the server's validated death lifecycle, never a client remote.
function Service.penalizeDeath(player,heroId,deathId,training)
 if type(deathId)~='string' or #deathId<1 or #deathId>64 or not deathId:match('^[%w_-]+$') or type(training)~='boolean' then return end
 local state=accounts[player]
 if state then state.latestDeathId=deathId end
 if training then deathNotice(player,deathId,'Training',0);return end
 if not state or not state.profile or not state.profile.heroes[heroId] or state.closing then deathNotice(player,deathId,'Unavailable',nil);return end
 state.rewards=state.rewards or {}
 for _,job in ipairs(state.rewards) do if job.requestId==deathId then return end end
 if state.profile.operations[deathId] then
  deathNotice(player,deathId,'Saved',state.profile.operations[deathId].xpLost or 0);return
 end
 deathNotice(player,deathId,'Saving',nil)
 table.insert(state.rewards,{action='DeathPenalty',heroId=heroId,requestId=deathId,training=false})
 runGrowthQueue(player,state)
end
-- Server-only story command; never accepted by InventoryRequest/ProgressionRequest.
function Service.storyState(player,heroId)
 local state=accounts[player];local hero=state and state.profile and state.profile.heroes[heroId]
 local a=hero and hero.expeditions and hero.expeditions.active
 -- Death/loading must keep the admitted journal: falling back to the permanent
 -- journal loses expeditionMission and sends respawns to the launch story.
 local phase=player:GetAttribute('K0SessionPhase')
 if a and (phase=='Tutorial' or phase=='Respawning' or phase=='LoadingTutorial')then return require(ReplicatedStorage.Shared.AdventureRules).projection(hero)end
 return hero and require(ReplicatedStorage.Shared.CampaignModeProgress).journal(hero,a and a.difficultyId or 'Easy')
end
-- All support Gold and entitlement changes use the same account fence as items.
function Service.supportState(player,heroId)
 local s=accounts[player]
 if not s or not s.valid or not s.profile then return nil end
 return require(ReplicatedStorage.Shared.SupportPassRules).view(s.profile,heroId)
end
function Service.supportPass(player,command)
 local s=accounts[player];if not s or s.busy or s.closing then return 'Busy' end
 if s.supportPending and s.supportPending.requestId~=command.requestId then return 'Busy' end
 if not s.valid and not s.supportPending then return s.errorCode or 'Unavailable' end
 if s.supportPending then
  for _,k in ipairs({'action','heroId','offerId','revision','story','scope'})do if s.supportPending[k]~=command[k]then return 'RequestConflict' end end
 end
 s.busy=true;s.supportPending=Rules.copy(command)
 local p,e=s.store:transact(player.UserId,function(current)
  local inv=options.heroSession.getInventoryContext(player)
  local combat=options.heroSession.getCombatContext(player,player.Character)
  local ctx={atLobby=workspace:GetAttribute('TLTServerRole')~='Battle' and player:GetAttribute('K0SessionPhase')=='Lobby' and inv and inv.heroId==command.heroId and inv.atHub,
   inAdventure=combat and combat.heroId==command.heroId,hasCampAccess=false,serverEnd=command.action=='End',maxStories=require(ReplicatedStorage.Shared.CampaignContent).mainCount}
  if ctx.inAdventure and options.supportCampAccess then ctx.hasCampAccess=options.supportCampAccess(player,command.heroId) end
  return Rules.supportPass(current,command,ctx,Catalog)
 end)
 if p then s.profile,s.valid,s.errorCode,s.supportPending=p,true,nil,nil
 elseif e=='SaveUnknown' or e=='AccountBusy' then s.valid,s.errorCode=false,e
 else s.supportPending=nil end
 s.busy=false;publish(player,command.requestId,e)
 if (e=='SaveUnknown' or e=='AccountBusy') and command.action~='Buy' then
  task.delay(1,function()if accounts[player]==s and not s.closing and s.supportPending and s.supportPending.requestId==command.requestId then Service.supportPass(player,command)end end)
 end
 return e
end
function Service.prepareSupport(player,heroId)
 local s=accounts[player]
 local pending=s and s.supportPending
 local cmd=pending and pending.action=='Prepare' and pending or {action='Prepare',heroId=heroId,requestId=HttpService:GenerateGUID(false):gsub('%-','')}
 return Service.supportPass(player,cmd)
end
function Service.activateSupport(player,heroId)
 local s=accounts[player];local v=s and s.profile and require(ReplicatedStorage.Shared.SupportPassRules).view(s.profile,heroId)
 if not v then return 'Unavailable' end
 local pending=s.supportPending
 local cmd=pending and pending.action=='Activate' and pending or {action='Activate',heroId=heroId,story=v.story,scope=v.scope,requestId=HttpService:GenerateGUID(false):gsub('%-','')}
 return Service.supportPass(player,cmd)
end
function Service.endSupport(player,heroId)
 local s=accounts[player];local v=s and s.profile and require(ReplicatedStorage.Shared.SupportPassRules).view(s.profile,heroId)
 if not v or not v.active then return nil end
 return Service.supportPass(player,{action='End',heroId=heroId,requestId='end_'..v.contractId})
end
function Service.storyEvent(player,heroId,chapterId,goalId,choice,stepId,runId)
 local state=accounts[player]
 if not state or state.busy or state.closing then return 'Busy' end
 local key=heroId..':'..chapterId..':'..goalId..':'..tostring(choice)..':'..tostring(stepId)..':'..tostring(runId)
 if state.storyPending and state.storyPending~=key then return 'Busy' end
 if not state.valid and state.storyPending~=key then return state.errorCode or 'Unavailable' end
 local pending=state.storyRewardTransaction
 local batch
 if not state.storyPending and state.rewards and #state.rewards>0 then
  -- A submitted batch or death penalty must settle in its original order.
  if state.growthPending or goalId=='@selene' or goalId=='@accept' or #state.rewards>32 then return 'Busy' end
  for _,command in ipairs(state.rewards)do
   if command.action~='AwardXP' then return 'Busy' end
  end
  batch=Growth.copy(state.rewards)
 end
 local function transform(current)
  for _,command in ipairs(batch or {})do
   local nextProfile,errorCode=Rules.progress(current,command,{serverReward=true},Catalog)
   if not nextProfile then return nil,errorCode end
   current=nextProfile
  end
  if goalId=='@accept' then
   if runId then return require(ReplicatedStorage.Shared.AdventureRules).accept(current,heroId,chapterId,choice==true,Rules,Catalog,runId)end
   return Rules.acceptQuest(current,heroId,chapterId,choice==true)
  end
  if goalId=='@selene' then return Rules.selectSelene(current,heroId,choice) end
  if runId then return require(ReplicatedStorage.Shared.AdventureRules).event(current,heroId,chapterId,goalId,choice,stepId,Rules,Catalog,runId)end
  return Rules.story(current,heroId,chapterId,goalId,choice,Catalog,stepId)
 end
 if batch then
  pending={batch=batch,transform=transform}
  state.storyRewardTransaction=pending
 end
 state.storyPending=key
 local profile,reason=commitStory(player,state,pending and pending.transform or transform)
 if profile then
  Service.refreshCharacter(player);options.heroSession.refresh(player)
 end
 state.busy=false;publish(player,nil,reason);return reason
end
-- Monotonic fog discovery. Server positions enqueue cells; unknown writes retry
-- the same job and never replace a failed load with a new journal.
function Service.reveal(player,heroId,zone,x,z)
 local state=accounts[player]
 if not state or state.closing or not state.profile or not state.profile.heroes[heroId] then return end
 local story=state.profile.heroes[heroId].deepwood
 local cells=story and story.explored and story.explored[zone]
 if cells and (cells[tostring((z-1)*12+x)] or cells[(z-1)*12+x]) then return end
 local key=heroId..':'..zone..':'..x..':'..z
 state.revealJobs=state.revealJobs or {};state.revealKeys=state.revealKeys or {}
 if state.revealKeys[key] then return end
 state.revealKeys[key]=true;table.insert(state.revealJobs,{key=key,heroId=heroId,zone=zone,x=x,z=z})
 if state.revealRunning then return end;state.revealRunning=true
 task.spawn(function()
  -- Map discovery is monotonic and can ride the next gameplay save. Never
  -- drain one UpdateAsync per cell ahead of story events or kill rewards.
  task.wait(5)
  while accounts[player]==state and #state.revealJobs>0 and not state.closing do
   local job=state.revealJobs[1]
   local gameplayPending=state.rewards and #state.rewards>0 or options.storyPending and options.storyPending(player)
   if state.busy or not state.valid and state.revealPending~=job.key or state.valid and gameplayPending then task.wait(.25)
   else
    state.busy=true
    local profile,reason=state.flushReveals(player.UserId)
    state.busy=false
    if profile then publish(player) end
    task.wait(reason and 1 or 5)
   end
  end
  state.revealRunning=false
 end)
end
local function atStorage(player)
	local context = options.heroSession.getInventoryContext(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not context or not context.atHub or not root then return false end
 for _,chest in ipairs(options.chests or {options.chest}) do if (root.Position-chest.Position).Magnitude<=14 then return true end end
 return false
end
function Service.goldBalance(player)
 local state=accounts[player]
 return state and state.valid and state.profile and state.profile.wallet and state.profile.wallet.gold or nil
end
function Service.snapshot(player)
	local state = accounts[player]
	local context = options.heroSession.getInventoryContext(player)
	local heroId = context and context.heroId
	local snapshot = {revision = state and state.profile and state.profile.revision or 0, ready = state and state.valid or false,
		sessionOnly = sessionOnly, heroId = heroId, items = {}, heroes = {}, bagUsed = 0, storageUsed = 0, pending = 0,
		bagCapacity = Catalog.bagCapacity, storageCapacity = Catalog.storageCapacity, safe = false, atHub = context and context.atHub or false, atStorage = atStorage(player) == true}
	if not state or not state.profile then return snapshot end
 local money=Rules.copy(state.profile);require(ReplicatedStorage.Shared.EconomyRules).upgrade(money);snapshot.wallet=money.wallet
	snapshot.heroes = Rules.copy(state.profile.heroes)
	snapshot.safe = context and (context.atHub or options.combat.isSafeForEquipment(player)) or false
 snapshot.canInvest=snapshot.ready and snapshot.safe or false
	for _, item in pairs(state.profile.items) do
		local loc = item.location
		if loc.kind == "storage" or loc.kind == "pending" or loc.heroId == heroId then table.insert(snapshot.items, Rules.copy(item)) end
		if loc.kind == "pending" then snapshot.pending = snapshot.pending + 1 end
	end
	table.sort(snapshot.items, function(a,b) return a.instanceId < b.instanceId end)
	snapshot.storageUsed = Rules.count(state.profile, "storage")
	if heroId then snapshot.bagUsed = Rules.count(state.profile, "bag", heroId); snapshot.stats = Rules.stats(state.profile, heroId, Catalog) end
	return snapshot
end
function Service.refreshCharacter(player)
	local context = options.heroSession.getInventoryContext(player)
	if not context then return end
	local stats = Service.stats(player, context.heroId)
	if not stats then return end
	options.combat.refreshEquipment(player, stats)
	local character = player.Character
	if character then
		local counts, slots = Service.counts(player, context.heroId)
		for index = 1, 2 do
			character:SetAttribute("K0ItemCount" .. index, counts[index])
			character:SetAttribute("K0ItemDefinition" .. index, slots[index])
		end
	end
end
local function validCommand(command)
	if type(command) ~= "table" then return false end
	local allowed = {requestId=true, action=true, heroId=true, instanceId=true, itemVersion=true, revision=true, slot=true, quantity=true, destination=true}
	for key in pairs(command) do if not allowed[key] then return false end end
	if type(command.requestId) ~= "string" or #command.requestId < 1 or #command.requestId > 64 or not command.requestId:match("^[%w_-]+$") then return false end
	if command.action == "GetState" then return true end
	if type(command.action) ~= "string" or #command.action > 16 or type(command.heroId) ~= "string" or #command.heroId > 64
		or type(command.instanceId) ~= "string" or #command.instanceId > 100 then return false end
	if not Rules.integer(command.revision, 0, 1e12) or not Rules.integer(command.itemVersion, 1, 1e12) then return false end
	if command.slot ~= nil and type(command.slot) ~= "string" and type(command.slot) ~= "number" then return false end
	if type(command.slot) == "string" and #command.slot > 16 then return false end
	if command.quantity ~= nil and not Rules.integer(command.quantity, 1, 999) then return false end
	if command.destination ~= nil and command.destination ~= "bag" and command.destination ~= "storage" then return false end
	return true
end
local function handle(player, command, ...)
	local state = accounts[player]
	if not state or state.closing then return end
	local time = os.clock()
	state.tokens = math.min(12, state.tokens + (time - state.refillAt) * 3); state.refillAt = time
	if state.tokens < 1 then return end
	state.tokens = state.tokens - 1
	if select("#", ...) ~= 0 or not validCommand(command) then publish(player, nil, "InvalidRequest"); return end
	if command.action == "GetState" then
		local errorCode
		if not state.valid then errorCode = state.errorCode or "Unavailable" end
		publish(player, command.requestId, errorCode)
		return
	end
	if state.busy then publish(player, command.requestId, "Busy"); return end
	if not state.valid and not (state.pending and state.pending.requestId == command.requestId) then publish(player, command.requestId, state.errorCode or "Unavailable"); return end
	local heroContext = options.heroSession.getInventoryContext(player)
	if not heroContext or heroContext.heroId ~= command.heroId or options.heroSession.isBusy(player) then publish(player, command.requestId, "Changed"); return end
	if command.action == "Use" and heroContext.atHub then publish(player, command.requestId, "EnterTutorial"); return end
	local context = {safe = heroContext.atHub or options.combat.isSafeForEquipment(player), atHub = heroContext.atHub, atStorage = atStorage(player) == true,
		lifeToken = state.store.token .. ":" .. tostring(heroContext.generation)}
	local item = state.profile.items[command.instanceId]
	local definition = item and Catalog.items[item.definitionId]
	local life, human
	if command.action == "Use" and definition and definition.restore then
		local allowed, errorCode, character = options.combat.canUseInventoryItem(player, definition)
		context.canUse, context.useError, context.restore = allowed, errorCode, definition.restore
		life = character
		human = life and life:FindFirstChildOfClass("Humanoid")
	end
	if state.pending and state.pending.requestId == command.requestId and state.pendingLife then
		life = state.pendingLife
		human = life:FindFirstChildOfClass("Humanoid")
	end
	state.busy = true
	state.pending = Rules.copy(command)
	state.pendingLife = life
	local profile, errorCode = state.store:transact(player.UserId, function(current)
		-- A confirmed earlier result is reconciled even if this life has ended.
		-- Its saved life token prevents an old use from healing a new life.
		if current.operations[command.requestId] then return Rules.apply(current, command, context, Catalog) end
		-- Recheck server life and hub access after any datastore yield/retry.
		local latest = options.heroSession.getInventoryContext(player)
		if not latest or latest.heroId ~= command.heroId or latest.generation ~= heroContext.generation then return nil, "Changed" end
		if command.action == "Use" then
			if player.Character ~= life or not human or human.Health <= 0 then return nil, "Unavailable" end
			local usable, reason = options.combat.canUseInventoryItem(player, definition)
			context.canUse, context.useError = usable, reason
		end
		if command.action ~= "Use" and command.action ~= "Lock" then context.safe = latest.atHub or options.combat.isSafeForEquipment(player) end
		context.atStorage = atStorage(player) == true
		context.atHub = latest.atHub
		return Rules.apply(current, command, context, Catalog)
	end)
	if profile then
		state.profile, state.valid, state.errorCode = profile, true, nil
		local operation = profile.operations[command.requestId]
		if command.action == "Use" and definition and operation and operation.lifeToken == context.lifeToken and not state.delivered[command.requestId] then
			state.delivered[command.requestId] = true
			options.combat.applyInventoryItem(player, definition, life)
		end
		state.pending, state.pendingLife = nil, nil
		Service.refreshCharacter(player)
		-- Lobby characters have no combat state; publish their confirmed loadout too.
		if command.action == "Equip" or command.action == "Unequip" or command.action == "ResetPoints" then
			options.heroSession.refresh(player)
		end
	elseif errorCode == "SaveUnknown" or errorCode == "AccountBusy" then
		state.valid, state.errorCode = false, errorCode
	else state.pending, state.pendingLife = nil, nil end
	state.busy = false
	publish(player, command.requestId, errorCode)
end
function Service.addStorage(chest,prompt)
 options.chests=options.chests or {}
 table.insert(options.chests,chest)
 prompt.Triggered:Connect(function(player)
  if Service.ready(player) and atStorage(player) then openRemote:FireClient(player);publish(player) end
 end)
end
function Service.start(settings)
	assert(not started, "Inventory already started")
	started, options = true, settings
	if sessionOnly then
		local data = {}
		adapter = {UpdateAsync = function(_, key, callback)
			local result = callback(Rules.copy(data[key]))
			if result then data[key] = Rules.copy(result) end
			return result and Rules.copy(result)
		end}
	else
		assert(game.GameId == 10773575153, "RPG account storage is restricted to The Last Throne test Experience")
		adapter = game:GetService("DataStoreService"):GetDataStore("TLT_RPG_Accounts_v1_Test")
	end
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then remotes = Instance.new("Folder"); remotes.Name = "Remotes"; remotes.Parent = ReplicatedStorage end
	local function remote(name)
		local value = Instance.new("RemoteEvent"); value.Name = name; value.Parent = remotes; return value
	end
	stateRemote = remote("InventoryState")
	openRemote = remote("InventoryOpenStorage")
	remote("InventoryRequest").OnServerEvent:Connect(handle)
	remote("HeroProgressionRequest").OnServerEvent:Connect(function(player,command,...)
		local state=accounts[player]
		if not state or state.closing then return end
		local current=os.clock()
		state.tokens=math.min(12,state.tokens+(current-state.refillAt)*3); state.refillAt=current
		if state.tokens<1 then return end
		state.tokens=state.tokens-1
		local valid=select("#",...)==0 and type(command)=="table"
		if valid then
			local allowed={action=true,requestId=true,heroId=true,revision=true,stats=true,skill=true,slot=true,branch=true,stage=true}
			for key in pairs(command) do if not allowed[key] then valid=false end end
			valid=valid and type(command.requestId)=="string" and #command.requestId>0 and #command.requestId<=64 and command.requestId:match("^[%w_-]+$")
				and type(command.heroId)=="string" and #command.heroId<=64 and Growth.integer(command.revision,0,1e12)
				and (command.action=="AllocateStats" or command.action=="TrainSkill" or command.action=="SetSkillSlot" or command.action=="Advance")
		end
		if not valid then publish(player,nil,"InvalidRequest"); return end
		local reason=Service.progress(player,command,false)
		if reason then publish(player,command.requestId,reason) end
	end)
	for _,prompt in ipairs(options.prompts or {options.prompt}) do prompt.Triggered:Connect(function(player)
  if Service.ready(player) and atStorage(player) then openRemote:FireClient(player);publish(player) end
 end) end
	task.spawn(function()
		while true do
			task.wait(30)
			for player, state in pairs(accounts) do
				if state.transferRollback and not state.busy and not state.closeStarted then
					task.spawn(function()
						if accounts[player] == state and state.transferRollback then Service.resumeTransfer(player) end
					end)
				elseif (state.valid or state.renewPending or state.vitalsPending) and not state.busy and not state.closing then
					state.busy = true
					task.spawn(function()
						if state.vitalsPending then
							local reason = savePendingVitals(player, state, true)
							state.busy = false
							publish(player, nil, reason)
							if not reason and not state.closeStarted then options.heroSession.refresh(player) end
							return
						end
						local recovering = state.renewPending
						local profile, errorCode = state.store:renew(player.UserId)
						state.valid = profile ~= nil
						state.errorCode = errorCode
						state.renewPending = errorCode == "SaveUnknown"
						if profile then state.profile = profile end
						state.busy = false
						if recovering or errorCode then publish(player, nil, errorCode) end
					end)
				end
			end
		end
	end)
	game:BindToClose(function()
		for player in pairs(accounts) do Service.close(player) end
		local deadline = os.clock() + 20
		while next(accounts) and os.clock() < deadline do task.wait(0.1) end
	end)
end
-- Flush before releasing the account fence. Failure never starts a teleport.
function Service.prepareTransfer(player)
 -- A transfer must not cancel a roster request that can already be committed.
 local s=accounts[player];if not s or not s.valid or s.vitalsPending or s.rosterSaving or s.closing then return false end
 s.closing=true
 local deadline=os.clock()+15
 while s.busy and os.clock()<deadline do task.wait(.1) end
 if s.closeStarted then return false end
 if s.busy or s.pending or s.growthPending or s.storyPending or s.shopPending or s.expeditionPending or s.sideQuestPending or options.storyPending and options.storyPending(player) then s.closing=false;return false end
 while s.rewards and #s.rewards>0 and os.clock()<deadline do
  local reason,count=Service.progress(player,s.rewards[1],true)
  if not reason then for _=1,count do table.remove(s.rewards,1)end end
  if s.closeStarted then return false end
  if reason then s.closing=false;return false end
 end
 while s.revealJobs and #s.revealJobs>0 and os.clock()<deadline do
  s.busy=true
  local p=s.flushReveals(player.UserId);s.busy=false
  if s.closeStarted then return false end
  if not p then s.closing=false;return false end
 end
 if s.rewards and #s.rewards>0 or s.revealJobs and #s.revealJobs>0 or not s.valid then s.closing=false;return false end
 local vitalsError=Service.captureVitals(player)
 if s.closeStarted then return false end
 if vitalsError then s.closing=false;return false end
 s.busy=true;local p,e=s.store:close(player.UserId);s.busy=false
 s.valid=false;s.transferPrepared=true
 if not p then
  -- A release may have committed without acknowledgement. Reacquire only if
  -- the source still owns the lease or the saved release is ours.
  s.errorCode=e
  if not s.closeStarted then s.transferRollback=true;Service.resumeTransfer(player) end
  return false
 end
 s.profile=p;publish(player);return not s.closeStarted
end
function Service.resumeTransfer(player)
	local state = accounts[player]
	if not state or state.closeStarted then return false, "Unavailable" end
	if state.busy then return false, "Busy" end
	if not state.transferPrepared then return Service.available(player), state.errorCode end
	local rollback = state.transferRollback
	state.busy = true
	local profile, reason = state.store:open(player.UserId, state.profile.epoch)
	state.busy = false
	state.transferRollback = rollback and reason == "SaveUnknown"
	if not profile then
		state.errorCode = reason
		publish(player, nil, reason)
		return false, reason
	end
	state.profile, state.valid, state.errorCode = profile, true, nil
	state.closing, state.transferPrepared = state.closeStarted == true, nil
	publish(player)
	if rollback and not state.closeStarted then options.heroSession.refresh(player) end
	return not state.closeStarted
end
-- The claim is committed with the RPG account wallet and retried with the same server time.
function Service.dailyStatus(player)
 local s=accounts[player]
 if not s or not s.profile then return {status='Loading'} end
 if not s.valid then return {status=s.errorCode or 'Unavailable',retryPending=s.dailyPending~=nil} end
 local daily=require(ReplicatedStorage.Shared.DailyLogin)
 local day,canClaim=daily.compute(s.profile.dailyLogin,os.time())
 return {status=s.busy and 'Busy' or 'Ready',day=day,canClaim=canClaim and not s.busy,record=Rules.copy(s.profile.dailyLogin),rewards=daily.rewards}
end
function Service.claimDaily(player,requestId)
 local s=accounts[player]
 if not s or s.busy or s.closing then return 'Busy' end
 if workspace:GetAttribute('TLTServerRole')=='Battle' or player:GetAttribute('K0SessionPhase')~='Lobby' then return 'LobbyOnly' end
 if s.dailyPending and s.dailyPending.requestId~=requestId then return 'Busy' end
 if not s.valid and not (s.dailyPending and s.dailyPending.requestId==requestId) then return s.errorCode or 'Unavailable' end
 local pending=s.dailyPending or {requestId=requestId,claimAt=os.time()};s.dailyPending=pending;s.busy=true
 local profile,reason,replayed=s.store:transact(player.UserId,function(current) return Rules.claimDaily(current,pending.claimAt,pending.requestId) end)
 if profile then s.profile=profile;s.valid=true;s.errorCode=nil;s.dailyPending=nil
 elseif reason=='SaveUnknown' or reason=='AccountBusy' then s.valid=false;s.errorCode=reason
 else s.dailyPending=nil end
 s.busy=false;publish(player,requestId,reason)
 return reason,replayed
end
-- Reuse the account fence; never maintain a second wallet or overwrite an uncertain load.
local Delivery=require(script.Parent.Parent.Lobby.DeliveryRules)
local DeliveryCatalog=require(script.Parent.Parent.Lobby.DeliveryCatalog)
function Service.deliveryStatus(player)
 local s=accounts[player]
 if not s or not s.profile then return {status='Loading'}end
 if not s.valid then return {status=s.errorCode or 'Unavailable'}end
 local result=Delivery.project(s.profile,DeliveryCatalog,os.time(),Rules)
 if s.busy then result.status='Busy'end
 return result
end
function Service.claimDelivery(player,command)
 local s=accounts[player]
 if not s or s.busy or s.closing then return 'Busy'end
 if workspace:GetAttribute('TLTServerRole')=='Battle' or player:GetAttribute('K0SessionPhase')~='Lobby'then return 'LobbyOnly'end
 local pending=s.deliveryPending
 if pending and (pending.requestId~=command.requestId or pending.action~=command.action or pending.value~=command.value)then return 'RequestConflict'end
 if not s.valid and not pending then return s.errorCode or 'Unavailable'end
 pending=pending or {requestId=command.requestId,action=command.action,value=command.value,at=os.time()}
 s.deliveryPending=pending;s.busy=true
 local profile,reason,replayed=s.store:transact(player.UserId,function(current)
  return Delivery.claim(current,pending.action,pending.value,pending.at,DeliveryCatalog,Rules,Catalog,pending.requestId)
 end)
 if profile then s.profile=profile;s.valid=true;s.errorCode=nil;s.deliveryPending=nil
 elseif reason=='SaveUnknown'or reason=='AccountBusy'then s.valid=false;s.errorCode=reason
 else s.deliveryPending=nil end
 s.busy=false;publish(player,command.requestId,reason)
 return reason,replayed
end
function Service.shop(player,command)
 local s=accounts[player];if not s or s.busy or s.closing then return 'Busy' end
 if not s.valid and not (s.shopPending and s.shopPending.requestId==command.requestId) then return s.errorCode or 'Unavailable' end
 if s.shopPending and s.shopPending.requestId~=command.requestId then return 'Busy' end
 if s.shopPending then for _,k in ipairs({'store','action','heroId','offerId','instanceId','itemVersion','revision','rulesVersion','expectedLevel','exchangeVersion'}) do if s.shopPending[k]~=command[k] then return 'RequestConflict' end end end
 s.busy=true
 if not s.shopPending then
  s.shopPending=Rules.copy(command)
  s.shopPending.enhancementRoll=Random.new():NextInteger(0,9999)
 end
 local enhancementRoll=s.shopPending.enhancementRoll
 local p,e=s.store:transact(player.UserId,function(current)
  local ctx=options.heroSession.getInventoryContext(player)
  return Rules.shop(current,command,{enhancementRoll=enhancementRoll,atLobby=workspace:GetAttribute('TLTServerRole')~='Battle' and ctx and ctx.heroId==command.heroId and ctx.atHub and player:GetAttribute('K0SessionPhase')=='Lobby'},Catalog)
 end)
 if p then s.profile=p;s.valid=true;s.errorCode=nil;s.shopPending=nil;Service.refreshCharacter(player);options.heroSession.refresh(player)
 elseif e=='SaveUnknown' then s.valid=false;s.errorCode=e;s.renewPending=true
 else
  if e=='AccountBusy' then s.valid=false;s.errorCode=e end
  s.shopPending=nil
 end
 s.busy=false;publish(player,command.requestId,e);return e,p and p.operations[command.requestId] and p.operations[command.requestId].enhancementOutcome
end
function Service.grantDiamondReceipt(player,receipt)
 if sessionOnly then return 'StudioOnly'end
 local s=accounts[player]
 if not s or s.busy or s.closing then return 'Busy'end
 if not s.profile then return s.errorCode=='AccountBusy' and 'Busy' or 'Unavailable'end
 if not s.valid and not s.renewPending then return s.errorCode or 'Unavailable'end
 -- Every attempt reads the current fenced account and replays by PurchaseId.
 -- An unknown result for one receipt must not block a different paid receipt.
 s.busy=true
 local profile,reason=s.store:transact(player.UserId,function(current)
  return DiamondReceipts.grant(current,receipt,Rules)
 end)
 if profile then
  s.profile=profile;s.valid=true;s.errorCode=nil;s.renewPending=nil
 elseif reason=='SaveUnknown'or reason=='AccountBusy'then
  s.valid=false;s.errorCode=reason;s.renewPending=reason=='SaveUnknown'
 end
 s.busy=false
 if profile or reason=='SaveUnknown'or reason=='AccountBusy'then publish(player,nil,reason)end
 return reason
end
-- Server-only durable run binding. No client can choose or complete a run here.
function Service.expeditionHero(player)
 local s=accounts[player];local ctx=options.heroSession.getInventoryContext(player)
 return s and s.valid and ctx and Rules.copy(s.profile.heroes[ctx.heroId])or nil
end
function Service.expedition(player,heroId,identityOnly)
 local s=accounts[player];local h=s and s.profile and s.profile.heroes[heroId]
 local active=h and h.expeditions and h.expeditions.active
 if not active then return nil end
 if identityOnly then return {runId=active.runId} end
 return Rules.copy(active)
end
function Service.beginExpedition(player,heroId,missionId,difficultyId,runId,rulesVersion,party)
 local s=accounts[player];if not s or s.busy or s.closing then return 'Busy'end
 if not s.expeditionPending and s.rewards and #s.rewards>0 then return 'Busy'end
 local pending=s.expeditionPending
 if pending and (pending.runId~=runId or pending.heroId~=heroId)then return 'Busy'end
 if not s.valid and not pending then return s.errorCode or 'Unavailable'end
 local cmd=pending or {heroId=heroId,missionId=missionId,difficultyId=difficultyId,runId=runId,revision=s.profile.revision,party=party==true,rulesVersion=rulesVersion or require(ReplicatedStorage.Shared.Difficulty).version}
 s.expeditionPending=cmd;s.busy=true
 local p,e=s.store:transact(player.UserId,function(current)
  return require(ReplicatedStorage.Shared.AdventureRules).begin(current,cmd.heroId,cmd.missionId,cmd.difficultyId,cmd.runId,cmd.revision,Rules,Catalog,cmd.rulesVersion,cmd.party)
 end)
 if p then s.profile,s.valid,s.errorCode,s.expeditionPending=p,true,nil,nil
 elseif e=='SaveUnknown'or e=='AccountBusy'then s.valid,s.errorCode=false,e
 else s.expeditionPending=nil end
 s.busy=false;publish(player,nil,e)
 if s.expeditionPending then task.delay(1,function()if accounts[player]==s and not s.closing then Service.beginExpedition(player,cmd.heroId,cmd.missionId,cmd.difficultyId,cmd.runId,cmd.rulesVersion,cmd.party)end end)end
 return e
end
-- Lobby guide uses the same account fence and existing story/run reward receipts.
function Service.sideQuest(player,command)
 local s=accounts[player];local ctx=options.heroSession.getInventoryContext(player)
 if not s or s.busy or s.closing then return 'Busy'end
 local fingerprint=command.action..':'..command.heroId..':'..command.questId..':'..tostring(command.runId)..':'..tostring(command.noticeState)..':'..tostring(command.noticeKey)
 if s.sideQuestPending and s.sideQuestPending~=fingerprint then return 'Busy'end
 if not s.sideQuestPending and (not ctx or ctx.heroId~=command.heroId or player:GetAttribute('K0SessionPhase')~='Lobby' or workspace:GetAttribute('TLTServerRole')~='Lobby' or player:GetAttribute('TLTTravelLock'))then return 'Unavailable'end
 if not s.valid and not s.sideQuestPending then return s.errorCode or 'Unavailable'end
 s.busy=true;s.sideQuestPending=fingerprint
 local p,e=s.store:transact(player.UserId,function(current)
  return require(ReplicatedStorage.Shared.LobbySideQuests).apply(current,command,Rules,Catalog)
 end)
 if p then s.profile,s.valid,s.errorCode,s.sideQuestPending=p,true,nil,nil
 elseif e=='SaveUnknown'or e=='AccountBusy'then s.valid,s.errorCode=false,e
 else s.sideQuestPending=nil end
 s.busy=false
 if p and command.action=='Report'then Service.refreshCharacter(player);options.heroSession.refresh(player)end
 publish(player,nil,e)
 if s.sideQuestPending then local frozen=Rules.copy(command);task.delay(1,function()if accounts[player]==s and not s.closing and s.sideQuestPending==fingerprint then Service.sideQuest(player,frozen)end end)end
 return e
end
return Service
