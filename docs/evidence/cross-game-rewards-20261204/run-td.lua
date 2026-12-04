-- Run unmodified production Luau with deterministic Roblox service doubles.
local function read(path)
 local f=assert(io.open(path));local s=f:read('*a');f:close();return s
end
-- Run from a clean checkout or archive of the TD source commit under test.
-- Modes are base, gate and all. Requires Lua for the wrapper and Luau for the source.
local mode=arg[1] or 'all'
assert(mode=='base' or mode=='gate' or mode=='all','usage: lua td-reward-qa.lua [base|gate|all]')
local names={'PathSystem','EnemySystem','WaveSystem'}
local parts={'local sources={}\n',string.format('local mode=%q\n',mode)}
for _,name in ipairs(names)do
 parts[#parts+1]=string.format('sources[%q]=[====[%s]====]\n',name,read('src/Server/'..name..'.lua'))
end
parts[#parts+1]=string.format('sources.Config=[====[%s]====]\n',read('src/Shared/Config.lua'))
parts[#parts+1]=[====[
local V,vm={},{ }
function V.new(x,y,z)return setmetatable({X=x,Y=y,Z=z},vm)end
vm.__index=function(v,k)
 if k=='Magnitude'then return math.sqrt(v.X*v.X+v.Y*v.Y+v.Z*v.Z)end
 if k=='Unit'then return v/v.Magnitude end
 if k=='Dot'then return function(a,b)return a.X*b.X+a.Y*b.Y+a.Z*b.Z end end
end
vm.__add=function(a,b)return V.new(a.X+b.X,a.Y+b.Y,a.Z+b.Z)end
vm.__sub=function(a,b)return V.new(a.X-b.X,a.Y-b.Y,a.Z-b.Z)end
vm.__mul=function(a,b)if type(a)=='number'then a,b=b,a end;return V.new(a.X*b,a.Y*b,a.Z*b)end
vm.__div=function(a,b)return V.new(a.X/b,a.Y/b,a.Z/b)end
local cf=setmetatable({}, {__mul=function(left)return left end})
function cf:Inverse()return self end
local CFrame={new=function()return cf end,Angles=function()return cf end,lookAt=function()return cf end}
local function noop()end
local function node(name)
 return {name=name,WaitForChild=function(_,child)return node(child)end}
end
local objects=0
local function object()
 objects+=1
 local attributes={}
 return {SetAttribute=function(_,key,value)attributes[key]=value end,GetAttribute=function(_,key)return attributes[key]end,
  PivotTo=noop,GetPivot=function()return cf end,FindFirstChild=function()return nil end,
  ScaleTo=noop,GetScale=function()return 1 end,Destroy=noop,Destroying={Connect=noop}}
end
local modules={}
local Config
local env=setmetatable({warn=print,Vector3=V,CFrame=CFrame,Color3={fromRGB=function()return{}end},
 Instance={new=object},workspace={},TweenInfo={new=function()return{}end},
 Enum={PartType={Ball='Ball'},Material={Neon='Neon'},EasingStyle={Linear='Linear'},HighlightDepthMode={Occluded='Occluded'}},
 game={GetService=function(_,service)
  if service=='Debris'then return{AddItem=noop}end
  if service=='TweenService'then return{Create=function()return{Play=noop}end}end
  return node(service)
 end},script={Parent=node('server')},require=function(key)return assert(modules[key.name],key.name)end}, {__index=getfenv()})
local function loadModule(name)
 local f=assert(loadstring(sources[name],name));setfenv(f,env);local value=f();modules[name]=value;return value
end
Config=loadModule('Config')
modules.VisualFactory={createEnemy=object,getPivotOffset=function()return 1 end,applyBossVariant=function()return 1 end,addAura=noop}
modules.EffectsFactory=setmetatable({},{__index=function()return noop end})
modules.ImpactAudio={play=noop}
modules.EnemyHpBar={buildBar=function()return nil,nil end,destroyBar=noop}
modules.EnemyLocomotion={profileFor=noop,capture=noop,cycleDistance=function(_,_,_,fallback)return fallback end}
modules.NetServer={broadcastBossPhase=noop}
local path,enemy,wave
local instantKill=false
local gateDamage=0
local elapsedTicks, lives, clearedWaves, spawns, leaked, payout
local step=1/60
local origin=V.new(0,0,0)
local function eliminateAll()
 local loops=0
 while enemy.getAliveCount()>0 do
  loops+=1
  assert(loops<=8,'unexpected child generation')
  local enemies=enemy.getEnemiesInRange(origin,10000)
  for _,e in ipairs(enemies) do enemy.damageEnemy(e.id,e.maxHp*10000,'tower',true) end
 end
end
-- A shared synthetic defender, with one physical-radius targeting query per
-- 0.25 seconds of combat and one shot at the closest remaining route distance.
-- EnemySystem applies defense, aura, boss phases and child generation.
local function gateAttack(anchor)
 local choice,distance
 for _,e in ipairs(enemy.getEnemiesInRange(anchor,75)) do
  local d=path.getRemainingDistance(e.position,e.waypointIndex,e.routeId)
  if not choice or d<distance or (d==distance and e.id<choice.id) then
   choice,distance=e,d
  end
 end
 if choice then enemy.damageEnemy(choice.id,gateDamage,'tower',false) end
end
local function run(mapId, immediate, speed, damage)
 -- All three production modules are new for every run so that enemy IDs,
 -- combat time, invulnerability, wave callbacks and routes start clean.
 path=loadModule('PathSystem')
 enemy=loadModule('EnemySystem')
 wave=loadModule('WaveSystem')
 local startSpawn=enemy.spawnEnemy
 enemy.spawnEnemy=function(...)
  spawns+=1
  local id=startSpawn(...)
  if instantKill then eliminateAll() end
  return id
 end
 enemy.onEnemyReachedEnd(function(e)
  if lives>0 then
   leaked+=1
   lives-=e.livesLost
  end
 end)
 wave.onWaveClear(function(w) clearedWaves=w end)
 instantKill=immediate
 gateDamage=damage or 0
 elapsedTicks,lives,clearedWaves,spawns,leaked,payout=0,Config.STARTING_LIVES,0,0,0,0
 local map=assert(Config.getMap(mapId))
 enemy.clearAll()
 enemy.setCombatActive(true)
 path.init(map.waypoints,map.routes)
 enemy.setMapDifficulty(mapId)
 local gate=map.waypoints[#map.waypoints]
 wave.setMap(mapId)
 wave.onAllWavesClear(function()
  assert(payout==0,'duplicate completion')
  payout=assert(Config.mapClearReward(mapId)) -- Modeled amount, no wallet writes.
 end)
 wave.start(true)
 while payout==0 and lives>0 and elapsedTicks<360000 do
  elapsedTicks+=1
  wave.update(step,step/speed)
  if payout==0 then enemy.update(step,false) end
  if gateDamage>0 and lives>0 and payout==0 and elapsedTicks%15==0 then gateAttack(gate) end
 end
 assert(elapsedTicks<360000 and (payout==0 and lives<=0 or payout>0 and lives>0 and clearedWaves==50))
 local label=instantKill and 'instant-clear' or (gateDamage>0 and 'gate75-dmg'..gateDamage or 'no-defense')
 print(string.format('%s\t%s\t%.0fx\t%.3f\t%d\t%d\t%d\t%d\t%d\t%d',
  mapId,label,speed,elapsedTicks*step/speed,clearedWaves, wave.getCurrentWave(),spawns,leaked,lives,payout))
end
print('map\tscenario\tspeed\tsimulated_sec\twaves_cleared\tfinal_wave\tprimary_spawns\tthrone_arrivals\tlives_remaining\tconfigured_D')
if mode=='base' or mode=='all' then
 for _,theme in ipairs({'forest','snow','cemetery','volcano'}) do
  for _,mapId in ipairs({theme..'-4',theme..'-twingates-3'}) do
   run(mapId,true,1)
   run(mapId,false,1)
  end
 end
 run('forest-4',true,2)
 run('forest-twingates-3',true,2)
end
if mode=='gate' or mode=='all' then
 for _,damage in ipairs({500,1000,2000,3000,4000,6000,10000,20000}) do
  run('forest-4',false,1,damage)
  run('forest-twingates-3',false,1,damage)
 end
end
]====]
local function shellQuote(value)
 return "'"..value:gsub("'","'\\''").."'"
end
local temporary=os.getenv('TMPDIR') or '/tmp'
local directoryCommand='mktemp -d '..shellQuote(temporary:gsub('/$','')..'/td-reward-luau.XXXXXX')
local directoryPipe=assert(io.popen(directoryCommand,'r'))
local directory=assert(directoryPipe:read('*l'),'mktemp produced no directory')
assert(directoryPipe:close(),'could not create the native fixture directory')
local path=directory..'/scenarios.luau'
local f=assert(io.open(path,'w'));f:write(table.concat(parts));f:close()
local binary=os.getenv('TD_LUAU_BIN') or os.getenv('LUAU_BIN') or 'luau'
local ok,why,code=os.execute(shellQuote(binary)..' '..shellQuote(path))
assert(os.remove(path))
assert(os.remove(directory))
assert(ok and code==0,'production reward scenarios failed: '..tostring(why)..' '..tostring(code))
