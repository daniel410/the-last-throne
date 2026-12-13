-- Run the actual service handoff and respawn bodies with isolated world adapters.
local Content=dofile('src/shared/CampaignContent.luau')
local Text=dofile('src/shared/K0Text.luau')
local f=assert(io.open('src/server/Story/DeepwoodService.luau'));local source=f:read('*a');f:close()
local first=assert(source:find('    local transitionNotice',1,true))
local last=assert(source:find('    local run=options.inventory.expedition',first,true))
local transition=assert(load('return function(Checkpoints) return function(player,e,after,complete,Content,options,context,publish,Vector3,Text)\n'..source:sub(first,last-1)..'\nreturn transitionNotice,preparingChapter end end'))()(dofile('src/shared/CheckpointTravel.luau'))
local notifyStart=assert(source:find('local function notifyRegionReady',1,true))
local notifyEnd=assert(source:find('local function enqueuePersonal',notifyStart,true))
local makeNotify=assert(load('return function(Players,options,active,publish,Content,Text)\n'..source:sub(notifyStart,notifyEnd-1)..'return notifyRegionReady end'))()
local firstDestination=assert(source:find('function Service.destination',1,true))
local lastDestination=assert(source:find('local function enqueue',firstDestination,true))
local makeDestination=assert(load('return function(options,state,Content) local Service={} local encounters={}\n'..source:sub(firstDestination,lastDestination-1)..'return Service end'))()
local n=0;local function check(v,m)n=n+1;assert(v,m)end
local vectors={new=function(x,y,z)check(x==0 and y==4 and z==0,'arrival is above the safe spawn');return y end}
for _,number in ipairs({7,14,21,28})do
 local c,nextChapter=Content.mainChapters[number],Content.mainChapters[number+1]
 local players={};local player={Parent=players,GetAttribute=function()return "Tutorial" end};local after={main=number,expeditionMission=nextChapter.id}
 local e={c=c,heroId='hero',runId='campaign'}
 local prepared,moved,messages=0,0,{}
 local options={world={spawns={},readyEpics={}},inventory={expedition=function()return {runId='campaign',missionId='DW-01'}end}}
 options.prepareStory=function(id)
  check(id==nextChapter.id and after.main==number,'prepare only the saved next story')
  prepared=prepared+1;options.world.readyEpics[nextChapter.epic]=true;options.world.spawns[nextChapter.zone]={CFrame=100}
 end
 options.combat={relocateForStoryGate=function(who,pivot)check(who==player and pivot==104,'move the completing hero to the next region');moved=moved+1 end}
 local function ctx()return {heroId='hero'}end
 local function publish(_,_,message)messages[#messages+1]=message end
 local notify=makeNotify(players,options,ctx,publish,Content,Text)
 local notice,pending=transition(player,e,after,true,Content,options,ctx,publish,vectors,Text)
 check(prepared==0 and pending==nextChapter and notice==Text.StoryPreparingRegion,'report before deferred preparation')
 notify(player,'hero','campaign',pending)
 check(prepared==1 and moved==0 and messages[1]:find('on foot',1,true),'road opens without moving player')
 notice,pending=transition(player,e,after,true,Content,options,ctx,publish,vectors,Text)
 check(not pending and notice:find('on foot',1,true),'ready road needs no new preparation')
 options.world.spawns={};options.world.readyEpics={}
 notice,pending=transition(player,e,after,false,Content,options,ctx,publish,vectors,Text)
 check(not pending and moved==0,'unconfirmed save never starts a region transition')
 makeNotify(players,options,function()return {heroId='other'}end,publish,Content,Text)(player,'hero','campaign',nextChapter)
 options.inventory.expedition=function()return {runId='new_run',missionId='DW-01'}end
 notify(player,'hero','campaign',nextChapter)
 check(#messages==1 and moved==0,'stale hero and run receive no notice or relocation')
 options.inventory.expedition=function()return {runId='campaign',missionId='DW-01'}end
 options.world.spawns={};options.world.readyEpics={};options.prepareStory=function()error('injected region failure')end
 notify(player,'hero','campaign',nextChapter)
 check(messages[2]==Text.StoryRegionLoadFailed and moved==0,'failed region load explains recovery')
 options.prepareStory=function(id)
  check(id==nextChapter.id,'rejoin loads the current story')
  options.world.readyEpics[nextChapter.epic]=true
  options.world.spawns[nextChapter.zone]={CFrame=200}
 end
 local service=makeDestination(options,function()return after end,Content)
 check(service.destination(player,'hero').CFrame==200,'rejoin resolves the next epic even when only the launch epic is initially loaded')
end
print('Story region handoff: '..n..' checks passed')
