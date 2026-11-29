-- Fold server-observed map cells into the next fenced account transaction.
-- Snapshot before UpdateAsync: retries must not consume newly queued cells.
local Buffer={}
function Buffer.attach(state,rules)
 local store=state.store
 local function withReveals(write, self, userId, transform)
  local batch={}
  for index,job in ipairs(state.revealJobs or {})do
   if index>32 then break end
   table.insert(batch,job)
  end
  local profile,reason,repeated=write(self,userId,function(current)
   local nextProfile,errorCode,replayed=current,nil,nil
   if transform then nextProfile,errorCode,replayed=transform(current) end
   if not nextProfile then return nil,errorCode end
   for _,job in ipairs(batch)do
    -- A stale/invalid cell must not reject a valid purchase or story event.
    local revealed=rules.explore(nextProfile,job.heroId,job.zone,job.x,job.z)
    if revealed then nextProfile=revealed end
   end
   return nextProfile,nil,replayed
  end)
  if profile then
   for _,job in ipairs(batch)do
    assert(state.revealJobs[1]==job,'Exploration queue changed during save')
    table.remove(state.revealJobs,1)
    state.revealKeys[job.key]=nil
   end
   state.revealPending=nil
  end
  return profile,reason,repeated
 end
 local transact,renew=store.transact,store.renew
 function store:transact(userId,transform)
  return withReveals(transact,self,userId,transform)
 end
 return function(userId)
  local write=state.revealPending and renew or transact
  state.revealPending=state.revealJobs[1].key
  local profile,reason=withReveals(write,store,userId)
  if profile then
   state.profile,state.valid,state.errorCode=profile,true,nil
  elseif reason=='SaveUnknown' or reason=='AccountBusy' then
   state.valid,state.errorCode=false,reason
  else
   state.revealKeys[state.revealPending]=nil
   table.remove(state.revealJobs,1)
   state.revealPending=nil
  end
  return profile,reason
 end
end
return Buffer
