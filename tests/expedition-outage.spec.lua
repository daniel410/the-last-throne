-- Exercise the production heartbeat handlers with independently failing MemoryStore calls.
local f=assert(io.open('src/server/Network/ExpeditionService.luau'))
local source=f:read('*a');f:close()
local first=assert(source:find('local function verifyBattleArrival',1,true))
local last=assert(source:find('function Service.start(options)',first,true))
local env=setmetatable({Service={}},{__index=_G})
local kickStart=assert(source:find('local function wasKicked',1,true))
local kickEnd=assert(source:find('local function publish',kickStart,true))
local verify,maintain,gather=assert(load(source:sub(kickStart,kickEnd-1)..source:sub(first,last-1)..'return verifyBattleArrival,maintainParty,confirmGatherArrival','heartbeat','t',env))()
local kicked,entered,begun,promoted,verified=0,0,0,false,false
local p={UserId=1,Kick=function()kicked=kicked+1 end}
local m={heroId='knight',ticket='t'}
local mine={id='party',token='fence'}
local reason='NetworkUnavailable'
local released,advertised=0,0
env.store={
 departure=function()return reason==nil,reason end,
 offer=function()return promoted end,
 claimMembership=function()return true end,
 touch=function()return reason==nil,reason end,
 releaseMembership=function()released=released+1 end,
 readParty=function()return {members={['1']=m}} end,
 membership=function()return mine end,
 arrive=function()return reason==nil,reason end,
}
env.runHealthy=true;env.battleRun={id='run'}
env.admitted={[p]=m};env.travel={}
env.hasBattleLease=function()return env.runHealthy end
env.Adventure={projection=function()end}
local prepared={ready=true}
env.prepareBattleArrival=function()return prepared end
env.Backend={isCurrent=function()return true end}
env.Difficulty={verifyRun=function()return verified end}
env.o={inventory={expeditionHero=function()return {}end,beginExpedition=function()begun=begun+1;verified=true end,ready=function()return true end},
 heroSession={enterAdventure=function()entered=entered+1 end,selectForArrival=function()end}}
env.member=function()return m end
env.advertise=function()advertised=advertised+1 end
env.publish=function()error('unexpected confirmed party loss')end
env.parties={[p]=mine}
local arrival={partyId=mine.id,token=mine.token};env.arrivals={[p]=arrival}
verify(p,m);assert(kicked==0 and begun==0 and entered==0,'outage keeps the destination locked')
maintain(p,mine);assert(env.parties[p]==mine and released==0,'touch outage retains membership')
gather(p,arrival);assert(env.arrivals[p]==arrival,'arrival write can be retried')
reason=nil
verify(p,m);assert(kicked==0 and begun==1 and entered==0,'failed promotion does not enter the battle')
promoted=true;verify(p,m);assert(entered==1 and begun==1,'confirmed promotion enters once without rewriting the journal')
maintain(p,mine);assert(advertised==1 and released==0,'next heartbeat renews the existing party')
gather(p,arrival);assert(not env.arrivals[p] and env.parties[p].id==mine.id,'gather resumes the original party')
mine=env.parties[p];reason='PartyChanged';maintain(p,mine);assert(not env.parties[p] and released==1,'confirmed seat loss releases ownership')
verified=false;reason='RejoinExpired';verify(p,m);assert(kicked==1 and begun==1,'expired ticket never stages a journal')
-- Rejoin should use the manifest already returned by offer and propagate
-- an unavailable result without mistaking it for an expired ticket.
local rejoinFirst=assert(source:find("elseif c.action=='Rejoin' then",1,true))+#"elseif c.action=='Rejoin' then"
local rejoinLast=assert(source:find("else return 'InvalidRequest' end",rejoinFirst,true))
local rejoin=assert(load(source:sub(rejoinFirst,rejoinLast-1),'rejoin request','t',env))
local sent
env.p=p
env.offer=function()return nil,'NetworkUnavailable'end
env.send=function(_,data)sent=data;return true end
assert(rejoin()=='NetworkUnavailable' and not sent,'unavailable run store is reported as an outage')
local run={id='existing',placeId=123,reservedId='reserved',members={}}
env.offer=function()return {runId='existing',ticket='original'},nil,run end
assert(rejoin()=='RejoinExpired' and not sent,'absent member cannot rejoin')
run.members['1']=m
assert(rejoin()==nil and sent.placeId==123 and sent.reservedId=='reserved' and sent.data.ticket=='original'
 and sent.data.runId=='existing','rejoin uses the validated manifest without reading it again')
-- Exercise recovery with the real ticket store and a failed first restore.
local recoverFirst=assert(source:find('local function recoverTravel',1,true))
local recoverLast=assert(source:find('local function cancelTransfer',recoverFirst,true))
local recover=assert(load(source:sub(recoverFirst,recoverLast-1)..'return recoverTravel','return recovery','t',env))()
local Store=dofile('src/server/Network/ExpeditionStore.luau')
local Config=dofile('src/shared/ExpeditionConfig.luau')
local copy=dofile('src/server/Inventory/InventoryRules.luau').copy
local rows,outage={},false
local store=Store.new({GetAsync=function(_,key)return copy(rows[key])end,
 UpdateAsync=function(_,key,transform)
  if outage then error('store unavailable before write')end
  local row=transform(copy(rows[key]));if row then rows[key]=copy(row)end;return row
 end},function()return 100 end,Config)
local returning={kind='return'}
local member={heroId='hero',ticket='current-ticket'}
local battle={id='battle'}
assert(store.offer(p.UserId,battle,member.heroId,member.ticket,true))
assert(store.finish(p.UserId,battle.id,member.ticket))
p.Parent={};p.SetAttribute=function()end
local retry,notice
env.Players=p.Parent;env.travel={[p]=returning};env.leaving={[p]=true}
env.admitted={[p]=member};env.battleRun=battle;env.store=store
env.task={delay=function(_,fn)retry=fn end};env.publish=function(_,code)notice=code end
env.o={inventory={resumeTransfer=function()return true end},heroSession={refresh=function()end}}
env.updateBattleLock=function()end;env.parties={}
outage=true;recover(p,returning)
assert(retry and env.travel[p]==returning and env.leaving[p] and not notice,'restore outage retains the return recovery')
outage=false;retry()
assert(not env.travel[p] and not env.leaving[p] and notice=='TravelFailed','confirmed restoration finishes recovery')
assert(store.rejoin(p.UserId).ticket==member.ticket,'failed Lobby return remains rejoinable')
assert(store.stageOffer(p.UserId,{id='next'},member.heroId,'pending-ticket'))
assert(store.restoreRejoin(p.UserId,battle.id,member.ticket).pending.ticket=='pending-ticket','idempotent restore preserves a pending departure')
assert(store.offer(p.UserId,{id='next'},member.heroId,'new-ticket',true))
assert(not store.restoreRejoin(p.UserId,battle.id,member.ticket) and store.rejoin(p.UserId).ticket=='new-ticket','stale restore cannot overwrite a promoted ticket')
print('Expedition outage: 17 checks passed')
