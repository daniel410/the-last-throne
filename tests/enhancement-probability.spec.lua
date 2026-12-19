local R=dofile('src/server/Inventory/InventoryRules.luau')
local C=dofile('src/shared/ItemCatalog.luau')
local E=dofile('src/shared/Enhancement.luau')
local F=dofile('src/shared/EquipmentTransactions.luau')
local Store=dofile('src/server/Inventory/AccountStore.luau')
local n=0
local function check(v,label)n=n+1;assert(v,label)end
local function eq(a,b,label)check(a==b,label..': '..tostring(a)..' ~= '..tostring(b))end
local function fixture()
 local p=assert(R.addHero(R.new(42),'hero','knight',C));p.wallet.gold=1000;p.wallet.diamonds=77
 F.grant(p,R,C,'hero','enhancement_gem',500,'test-gems');F.grant(p,R,C,'hero','magic_stone',500,'test-stones')
 local id;for k,item in pairs(p.items)do if item.definitionId=='knight_weapon_traveler'and (item.location.kind=='bag'or item.location.kind=='equipped')then id=k;break end end
 return p,id
end
local function command(p,id,request)
 local item=p.items[id]
 return {action='Enhance',store='blacksmith',heroId='hero',instanceId=id,itemVersion=item.version,revision=p.revision,requestId=request,rulesVersion=E.version,expectedLevel=item.enhancementLevel or 0}
end
local p,id=fixture()
local startingGems=R.quantity(p,'hero','enhancement_gem')
local startingStones=R.quantity(p,'hero','magic_stone')
local staleQuote=command(p,id,'old-quote');staleQuote.rulesVersion=6
local no,why=R.shop(p,staleQuote,{atLobby=true},C)
check(not no and why=='EnhancementChanged','previous probability quote needs confirmation')
for target=1,9 do
 local c=command(p,id,'level'..target)
 local result=assert(R.shop(p,c,{atLobby=true},C))
 eq(result.items[id].enhancementLevel,target,'guaranteed next level')
 eq(result.items[id].version,p.items[id].version+1,'item version advances once')
 local receipt=result.operations[c.requestId].enhancementOutcome
 check(receipt.success and receipt.level==target and receipt.roll==nil,'saved deterministic outcome')
 eq(result.schemaVersion,2,'existing storage schema')
 local replay,err,repeated=R.shop(result,c,{atLobby=false},C)
 check(replay and not err and repeated,'replay outside lobby')
 eq(replay.revision,result.revision,'no duplicate spend')
 local conflict=R.copy(c);conflict.expectedLevel=99
 no,why=R.shop(result,conflict,{atLobby=true},C)
 check(not no and why=='RequestConflict','reused ID with changed fingerprint')
 local concurrent=R.copy(c);concurrent.requestId='concurrent'
 no,why=R.shop(result,concurrent,{atLobby=true},C)
 check(not no and why=='Changed','stale revision refused')
 p=result
end
eq(p.wallet.gold,550,'nine fees');eq(p.wallet.diamonds,77,'no Diamonds fee')
eq(R.quantity(p,'hero','enhancement_gem'),startingGems-90,'nine gem costs')
eq(R.quantity(p,'hero','magic_stone'),startingStones-21,'nine stone costs')
no,why=R.shop(p,command(p,id,'maximum'),{atLobby=true},C)
check(not no and why=='EnhancementMax','no tenth upgrade')
local c=command(p,id,'recover');c.action='Recover'
p=assert(R.shop(p,c,{atLobby=true},C))
eq(R.quantity(p,'hero','enhancement_gem'),startingGems-90+72,'recover 80% of gems')
eq(R.quantity(p,'hero','magic_stone'),startingStones-21+16,'recover whole stones')
eq(p.items[id].enhancementLevel,0,'recovery resets level');eq(p.wallet.gold,550,'no fee refund')
-- The store may commit an upgrade and lose its reply, or rerun the callback.
local saved,lose
local adapter={UpdateAsync=function(_,_,fn)
 fn(R.copy(saved))
 local nextP=fn(R.copy(saved));if nextP then saved=R.copy(nextP)end
 if lose then error('lost reply')end;return R.copy(nextP)
end}
local store=Store.new(adapter,R,C,function()return 100 end,function()end,'upgrade-session')
assert(store:open(42));assert(store:transact(42,function(current)local copy=R.copy(p);copy.lease=current.lease;copy.epoch=current.epoch;return copy end))
c=command(p,id,'unknown');lose=true
local function upgrade(current)return R.shop(current,c,{atLobby=true},C)end
no,why=store:transact(42,upgrade)
check(not no and why=='SaveUnknown','lost reply reported as unknown')
lose=false;local result=assert(store:transact(42,upgrade))
eq(result.wallet.gold,p.wallet.gold-50,'one fee after lost reply')
eq(result.items[id].enhancementLevel,1,'one level after lost reply')
eq(R.quantity(result,'hero','enhancement_gem'),R.quantity(p,'hero','enhancement_gem')-2,'one gem debit after lost reply')
-- A historical +10 is preserved and cannot be enhanced further.
local high=R.copy(C);high.items.test80={id='test80',name='Legacy Sword',category='Equipment',slot='weapon',classId='knight',stats={power=24},level=80,maxStack=1}
p,id=fixture();p.items[id].location.kind='bag';p.items[id].definitionId='test80';p.items[id].enhancementLevel=10;p.items[id].enhancementPaid={ore=110,cores=28}
check(R.validate(p,high),'legacy +10 loads unchanged');check(math.abs(E.stats(high.items.test80,p.items[id]).power-31.2)<1e-9,'legacy +10 keeps original power')
no,why=R.shop(p,command(p,id,'legacy-cap'),{atLobby=true},high);check(not no and why=='EnhancementMax','legacy +10 cannot advance')
-- Material shortage and old evicted requests cannot spend.
p,id=fixture();for k,item in pairs(p.items)do if item.definitionId=='enhancement_gem'then p.items[k]=nil end end
no,why=R.shop(p,command(p,id,'short'),{atLobby=true},C);check(not no and why=='EnhancementMaterials','shortage refuses the upgrade')
p,id=fixture();c=command(p,id,'evicted');p=assert(R.shop(p,c,{atLobby=true},C));p.operations[c.requestId]=nil;p.operationOrder={}
no,why=R.shop(p,c,{atLobby=true},C);check(not no and why=='Changed','evicted old request remains stale')
check(R.validate(result,C),'final stored profile valid')
print('Guaranteed enhancement: '..n..' checks passed')
