-- Actual account store/reducers and InventoryService bodies, with an in-memory adapter.
local R=dofile('src/server/Inventory/InventoryRules.luau')
local C=dofile('src/shared/ItemCatalog.luau')
local Store=dofile('src/server/Inventory/AccountStore.luau')
local checks=0
local function check(v,m) checks=checks+1;assert(v,m) end
local data,fail,unknownAfterCommit,writes=nil,false,false,0
local beforeWrite,loseOneReply
local adapter={}
function adapter:UpdateAsync(_,fn)
 writes=writes+1
 if beforeWrite then beforeWrite() end
 if fail then error('offline') end
 local result=fn(R.copy(data))
 if result then data=R.copy(result) end
 if loseOneReply and result then loseOneReply=false;error('first reply lost') end
 if unknownAfterCommit then error('response lost after commit') end
 return result
end
local function store(token) return Store.new(adapter,R,C,function()return 100 end,function()end,token) end
local first=store('first')
local p=assert(first:open(42))
for _,class in ipairs({'elf','dwarf','knight','mage'}) do
 p=assert(first:transact(42,function(current)return R.addHero(current,'hero-'..class,class,C)end))
 check(p.lastSelectedHeroId=='hero-'..class,'creation atomically remembers new '..class)
end
local original=R.copy(p)
local selected=assert(R.selectHero(p,'hero-dwarf'))
check(p.lastSelectedHeroId==original.lastSelectedHeroId,'selection reducer preserves input')
check(selected.revision==p.revision+1 and R.validate(selected,C),'selection increments revision and remains valid')
check(R.selectHero(selected,'hero-dwarf').revision==selected.revision,'same selection replay is idempotent')
for _,bad in ipairs({'foreign',false,{}}) do
 local result,reason=R.selectHero(p,bad);check(result==nil and reason=='HeroNotOwned','invalid ownership cannot write')
end
local f=assert(io.open('src/server/Inventory/InventoryService.luau'));local source=f:read('*a');f:close()
local function body(a,b) local i=assert(source:find(a,1,true));return source:sub(i,assert(source:find(b,i+1,true))-1)end
local player={UserId=42};local players={};player.Parent=players
function player:SetAttribute()end
local accounts={}
local service={ready=function(person)local s=accounts[person];return s and s.valid and not s.busy end}
local currentStore=first
local env=setmetatable({Service=service,accounts=accounts,Store={new=function()return currentStore end},
 script={Parent={ExplorationSaveBuffer=dofile('src/server/Inventory/ExplorationSaveBuffer.luau')}},require=function(module)return module end,
 HttpService={GenerateGUID=function()return currentStore.token end},task={wait=coroutine.yield},Catalog=C,Rules=R,Players=players,sessionOnly=false,publish=function()end},{__index=_G})
assert(load(body('function Service.open(', 'function Service.close('),'open','t',env))()
assert(load(body('local function saveRoster(', 'function Service.stats('),'selectHero','t',env))()
assert(load(body('function Service.prepareTransfer(', 'function Service.resumeTransfer('),'prepareTransfer','t',env))()
service.open(player)
beforeWrite=function() coroutine.yield('writing') end
local saving=coroutine.create(function() return service.selectHero(player,'hero-elf') end)
local began,stage=coroutine.resume(saving)
check(began and stage=='writing','selection yields inside UpdateAsync')
local transfer=coroutine.create(function() return service.prepareTransfer(player) end)
local ran,prepared=coroutine.resume(transfer)
check(ran and prepared==false and not accounts[player].closing,'transfer cannot invalidate pending roster save')
beforeWrite=nil
local finished,reason=coroutine.resume(saving)
check(finished and not reason and accounts[player].profile.lastSelectedHeroId=='hero-elf','selection survives concurrent transfer')
check(service.selectHero(player,'hero-dwarf')==nil,'service saves owned dwarf')
local count=writes
check(service.selectHero(player,'hero-dwarf')==nil and writes==count,'unchanged selection avoids a datastore write')
local _,reason=R.selectHero(data,'foreign')
check(service.selectHero(player,'foreign')==reason and writes==count,'service rejects foreign hero before storage')
assert(first:close(42))
local second=store('second');currentStore=second;accounts[player]=nil
local roster,err,id=service.open(player)
check(roster['hero-dwarf'] and err==nil and id=='hero-dwarf','new server opens durable last hero')
check(data.wallet.gold==original.wallet.gold and data.heroes['hero-mage'].baseClassId=='mage','selection preserves wallet and roster')
local function startSave(fn)
 local job=coroutine.create(fn)
 local ok,delay=coroutine.resume(job)
 check(ok and delay==1 and accounts[player].busy and not accounts[player].valid,'unknown result waits under the account fence')
 return job
end
local function finishSave(job,expected)
 local ok,reason=coroutine.resume(job)
 check(ok and coroutine.status(job)=='dead' and reason==expected and not accounts[player].busy,'expected recovery outcome '..tostring(expected))
end
fail=true
local job=startSave(function()return service.selectHero(player,'hero-knight')end)
check(data.lastSelectedHeroId=='hero-dwarf','offline write never replaces stored profile')
check(service.selectHero(player,'hero-elf')=='Unavailable','another selection cannot overtake recovery')
fail=false
finishSave(job,nil)
check(service.ready(player) and data.lastSelectedHeroId=='hero-knight','selection recovers without reopening')
unknownAfterCommit=true
job=startSave(function()return service.selectHero(player,'hero-elf')end)
unknownAfterCommit=false
local revision=data.revision
finishSave(job,nil)
check(accounts[player].profile.lastSelectedHeroId=='hero-elf' and data.revision==revision,'lost selection reply recovered without extra revision')
check(service.selectHero(player,'hero-elf')==nil and data.revision==revision,'replay after recovery remains idempotent')
assert(second:close(42))
-- Old accounts have no historical preference; opening must not invent one or erase progress.
data.lastSelectedHeroId=nil
local third=store('third');currentStore=third;accounts[player]=nil
local legacy,legacyError,legacyId=service.open(player)
check(legacy and not legacyError and legacyId==nil,'legacy profile without preference opens intact')
assert(third:close(42))
data=nil;accounts[player]=nil;currentStore=store('new')
assert(service.open(player))
unknownAfterCommit=true
job=startSave(function()return service.createHero(player,'new-id','knight')end)
local saved=R.copy(data)
check(saved.heroes['new-id'] and not accounts[player].profile.heroes['new-id'],'unconfirmed creation stays hidden')
unknownAfterCommit=false
finishSave(job,nil)
local function same(a,b)
 if type(a)~='table' then return a==b end
 if type(b)~='table' then return false end
 for k,v in pairs(a)do if not same(v,b[k]) then return false end end
 for k in pairs(b)do if a[k]==nil then return false end end
 return true
end
check(same(saved,data) and same(data,accounts[player].profile),'roster, starter items, wallet and revision match a single grant')
check(service.createHero(player,'new-id','elf')=='RequestConflict','changed class cannot replace committed hero')
check(service.createHero(player,'new-id','knight')=='RequestConflict','separate duplicate is not an in-flight retry')
check(service.createHero(player,'other-id','knight')=='ClassAlreadyCreated','class remains unique')
local expected=assert(R.addHero(data,'single-retry','elf',C))
loseOneReply=true
local writesBefore=writes
check(service.createHero(player,'single-retry','elf')==nil and writes==writesBefore+2,'one lost creation reply succeeds on second attempt')
check(same(expected,data) and same(expected,accounts[player].profile),'single retry grants exactly once')
assert(currentStore:close(42))
accounts[player]=nil;currentStore=store('rejoin')
local joined,joinError,selection=service.open(player)
check(not joinError and selection=='single-retry' and same(joined,expected.heroes),'rejoin restores roster and selection')
check(same(data.items,expected.items) and same(data.wallet,expected.wallet),'rejoin preserves inventory and wallet')
fail=true
job=startSave(function()return service.createHero(player,'lost-id','mage')end)
fail=false
data.lease.token='replacement';data.epoch=data.epoch+1;data.lease.epoch=data.epoch
finishSave(job,'AccountBusy')
check(not service.ready(player) and not data.heroes['lost-id'] and data.lease.token=='replacement','new owner blocks recovery')
accounts[player]=nil;data=nil;currentStore=store('shutdown')
assert(service.open(player))
fail=true
job=startSave(function()return service.createHero(player,'aborted','mage')end)
for _=1,15 do
 local pending,seconds=coroutine.resume(job)
 check(pending and seconds==1,'shutdown checked every second during extended retry')
end
local attempts=writes
accounts[player].closing=true
fail=false
finishSave(job,'Unavailable')
check(writes==attempts and not data.heroes.aborted,'shutdown cancels delayed writes')
print('Last selected hero: '..checks..' checks PASS')
