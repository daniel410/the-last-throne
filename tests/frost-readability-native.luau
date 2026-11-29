-- Real engine geometry for Mage Cryo and the Frozen Vale ice casters.
assert(game.PlaceId==0 and #game.Players:GetPlayers()==0,'Local fixture only')
local Client=game.StarterPlayer.StarterPlayerScripts.Client
local Hero=require(Client.HeroVFX)
local Enemy=require(Client.EnemySpellVFX)
local Catalog=require(game.ReplicatedStorage.Shared.PixelFXCatalog)
local Patterns=require(game.ReplicatedStorage.Shared.EnemyPatterns)
local checks=0
local function check(value,message)
 checks+=1
 assert(value,message)
end
local camera=workspace.CurrentCamera
local oldCamera=camera.CFrame
local first=Vector3.new(0,731,0)
local last=first-Vector3.zAxis*8
camera.CFrame=CFrame.lookAt(first+Vector3.new(0,8,12),last)
local floor=Instance.new('Part',workspace)
floor.Size,floor.Position,floor.Anchored=Vector3.new(100,.5,100),first-Vector3.yAxis*3.25,true
local function cast(id)
 Hero.clear()
 return assert(Hero.skill(nil,id,first,last,1,{last}))
end
local ok,err=xpcall(function()
 local coldShapes={
  frost_lance='FrostLanceWake',ice_shard='IceShardFacet',frost_ring='GroundRime',shatter_dart='IceLanceFacet',
  frost_step='GroundRime',ice_ward='IceWardPanelFacet',froststorm='FroststormFallingCrystal',glacial_spike='GlacialSideCrystal',
  hailfall='IceShatterChip',eternal_tempest='TempestSuspendedCrystal',
 }
 local iceCount=0
 for id,row in pairs(Catalog.byId)do
  if row.classId=='mage' and row.key=='frost'then
   local suffix=id:match('[^.]+$')
   local model=cast(id)
   check(model:FindFirstChild(coldShapes[suffix],true)~=nil,id..' keeps a recognizable ice shape')
   iceCount+=1
  end
 end
 check(iceCount==10,'all mage frost skills represented')
 local ring=cast('mage.cryo.frost_ring')
 local rime=assert(ring:FindFirstChild('GroundRime',true))
 local seed=rime.Size.Z
 Hero.step(workspace:GetServerTimeNow()+.1)
 check(rime.Size.Z>seed and rime.Position.Y-(floor.Position.Y+floor.Size.Y*.5)<.12 and not rime.CanQuery,'rime spreads along the visible floor')
 local contact=assert(Hero.contact(last,'mage','mage.cryo.ice_shard',-Vector3.zAxis,1))
 local shard=assert(contact:FindFirstChild('IceShatterChip',true))
 local before=shard.Position
 Hero.step(workspace:GetServerTimeNow()+.09)
 check(shard.Material==Enum.Material.Ice and (shard.Position-before).Magnitude>.15,'confirmed contact scatters hard ice chips')
 for _,name in ipairs({'IceElf','QueenIceElf'})do
  local d=Patterns.get(name).attacks[1]
  local now=workspace:GetServerTimeNow()
  local bolt=assert(Enemy.projectile(d,nil,nil,first,-Vector3.zAxis,now))
  local facet=assert(bolt.model:FindFirstChild('IceElfCrystalFacet',true))
  check(facet.Material==Enum.Material.Ice and facet.Size.Z>1,name..' fires a faceted ice crystal')
  local impact=assert(Enemy.impact(d,last,now))
  local chip=assert(impact.model:FindFirstChild('IceElfShatterCrystal',true))
  before=chip.Position
  Enemy.step(now+.18)
  check(chip.Material==Enum.Material.Ice and (chip.Position-before).Magnitude>.5,name..' projectile shatters outward on impact')
  Enemy.clear()
 end
 local queen=Patterns.get('QueenIceElf')
 for _,d in ipairs(queen.attacks) do
  if d.shape=='circle' or d.shape=='line' or d.shape=='ring' or d.shape=='trail'then
   local pulse=assert(Enemy.pulse(d,last,-Vector3.zAxis,workspace:GetServerTimeNow()))
   check(pulse.model:FindFirstChild('IceSpire',true).Material==Enum.Material.Ice,'queen area has opaque faceted ice on the original pattern')
   Enemy.clear()
  end
 end
 local bolt=cast('mage.cryo.lightning_line')
 check(bolt:FindFirstChild('LightningLineFork',true) and not bolt:FindFirstChild('GroundRime',true),'the lightning branch keeps its own silhouette')
 local water=cast('mage.common.water_ball')
 check(water:FindFirstChild('WaterVolume',true) and not water:FindFirstChild('IceShatterChip',true),'water stays distinct from ice')
end,debug.traceback)
Hero.clear();Enemy.clear();floor:Destroy();camera.CFrame=oldCamera
print('FROST_READABILITY_NATIVE '..game.HttpService:JSONEncode({checks=checks,pass=ok,error=err}))
assert(ok,err)
