-- Composition pass: organic terrain envelopes, enclosed vistas, coherent architecture.
-- Story anchors, combat leash space, and authoritative collision remain independent.
local Shared=game.ReplicatedStorage.Shared
local Content=require(Shared.CampaignContent)
local Access=require(Shared.CampaignAccess)
local Bounds=require(Shared.CampaignBounds)
local K=require(script.Parent.EpicEnvironmentKit)
local Env=require(script.Parent.DeepwoodEnvironment)
local Architecture=require(script.Parent.EpicArchitecture)
local Composition=require(script.Parent.EpicScenicComposition)
local Detail=require(script.Parent.EpicBiomeDetail)
local StoryComposition=require(script.Parent.CampaignStoryComposition)
local StoryLandmarks=require(script.Parent.EpicStoryLandmarks)
local DeepwoodConcept=require(script.Parent.DeepwoodConceptArt)
local Art={version=36}
local V=Vector3.new
local C=Color3.fromRGB
local roadsWithRaisedApproaches={
 ['FV-04']='FV-S2',
 ['EC-04']='EC-S2',
 ['HG-04']='HG-05',
}
local names={DW='Deepwood',FV='FrozenVale',EC='EmberCaldera',GW='Gloamwood',HG='HauntedGraveyard'}
local landmarkNames={DW={'Pilgrim Cloister','Convoy Watch','Elder Sanctuary','Lost Abbey','Occupied Keep','Root Cathedral','Seal Sanctuary'},FV={'Glacier Citadel','Hearth Refuge','Blue Ice Gorge','Relay Aqueduct','Frozen Procession','Sentinel Keep','Mirror Palace'},EC={'Freight Foundry','Workers Quarter','Braced Mine','Cooling Aqueduct','Engineers Archive','Heatworks','Great Furnace'},GW={'Lantern Monastery','Webbed Watch','Root Refuge','Hollowbark Grove','Venomcoil Burrow','Widow Cathedral','Hidden Cemetery Gate'},HG={'Mist Cathedral','Keepers Shelter','Garden of Names','Fallen Belfry','Royal Gate','Crownheart Bastion','Last Throne'}}
local obsolete={OccupiedRuins=true,RavineIceWall=true,IceCitadelPillar=true,IceCitadelLintel=true,CoolantPipe=true,EmergencyCoolantPipe=true,Snowbank=true,GlacierSpire=true,PineTrunk=true,SnowPineCrown=true,CalderaRim=true,DistantLavaFissure=true,AncientTrunk=true,Canopy=true,BoundaryPillar=true,Memorial=true,GatePillar=true,GateLintel=true,ForestBoundary=true,OptionalMarsh=true,Waterfall=true,WatchtowerPillar=true,WatchtowerCrown=true}
local function vec(p)return V(table.unpack(p))end
local function model(parent,name)
 local m=Instance.new('Model');m.Name=name;m.ModelStreamingMode=Enum.ModelStreamingMode.Atomic;m.Parent=parent;return m
end
local function range(root,limit)
 for _,p in ipairs(root:GetDescendants())do if p:IsA('BasePart')then p:SetAttribute('TLTSceneryDistance',limit)end end
end
local function distance(p,a,b)
 local dx,dz=b.X-a.X,b.Z-a.Z
 local t=math.clamp(((p.X-a.X)*dx+(p.Z-a.Z)*dz)/math.max(.001,dx*dx+dz*dz),0,1)
 return math.sqrt((p.X-a.X-t*dx)^2+(p.Z-a.Z-t*dz)^2)
end
local function reservation(world,id,returnTrails)
 local anchors={{p=world.spawns[id].Position,r=32}};local lanes={}
 local center=vec(Content.zones[id].center);local previous=world.spawns[id].Position
 -- Include every chapter using a shared optional area, not just the main ID.
 for _,chapter in ipairs(Content.chapters)do if chapter.zone==id then
  for _,g in ipairs(chapter.goals)do
   local p=vec(g.position);table.insert(anchors,{p=p,r=#g.enemies>0 and 74 or 20});table.insert(lanes,{previous,p});previous=p
   local stepPrevious=p
   local combatRoute=chapter.combatRoutes and chapter.combatRoutes[g.id]
   for _,at in ipairs(combatRoute and (combatRoute.worldPoints or combatRoute.points) or {})do
    local q=vec(at);table.insert(anchors,{p=q,r=44});table.insert(lanes,{stepPrevious,q});stepPrevious=q
   end
   for _,step in ipairs(g.activity and g.activity.steps or {})do if step.position then
    local at=vec(step.position);table.insert(anchors,{p=at,r=24});table.insert(lanes,{stepPrevious,at});stepPrevious=at
   end end
   table.insert(lanes,{stepPrevious,p})
  end
 end end
 for _,edge in ipairs(Access.edges)do if edge[1]==id or edge[2]==id then table.insert(lanes,{center,vec(Content.zones[edge[1]==id and edge[2] or edge[1]].center)})end end
 for _,trail in ipairs(returnTrails)do
  if math.abs(trail.Position.Y-center.Y)<24 then
   table.insert(lanes,{trail.Position-trail.CFrame.LookVector*trail.Size.Z/2,trail.Position+trail.CFrame.LookVector*trail.Size.Z/2})
  end
 end
 local actors=world.folder:FindFirstChild('NPCActors')
 if actors then for _,actor in ipairs(actors:GetChildren())do
  local root=actor:IsA('Model')and actor.PrimaryPart
  if root and math.abs(root.Position.Y-center.Y)<24 and math.abs(root.Position.X-center.X)<Content.zones[id].size[1]/2+20 and math.abs(root.Position.Z-center.Z)<Content.zones[id].size[2]/2+20 then
   table.insert(anchors,{p=root.Position,r=24})
  end
 end end
 return function(p,r)
  for _,a in ipairs(anchors)do if distance(p,a.p,a.p)<a.r+r then return false end end
  for _,line in ipairs(lanes)do if distance(p,line[1],line[2])<24+r then return false end end
  return true
 end
end
local function groundMaterial(theme)
 return theme=='FrozenVale' and Enum.Material.Snow or theme=='EmberCaldera' and Enum.Material.Basalt or theme=='HauntedGraveyard' and Enum.Material.Rock or Enum.Material.Grass
end
local function paletteKit(m,pal,theme)
 for _,p in ipairs(m:GetDescendants())do if p:IsA('MeshPart')then
  if p.Name:find('Meadow')or p.Name:find('Moss')then p.Material=groundMaterial(theme);p.Color=pal.ground
  elseif p.Name:find('Sandstone')then p.Color=pal.rock;p.Material=theme=='FrozenVale'and Enum.Material.Glacier or Enum.Material.Slate
  elseif theme=='Gloamwood'then p.Color=p.Color:Lerp(pal.leaf,.6)end
 end end
end
local function terrainSite(parent,c,size,pal,theme,safe,id)
 local m=model(parent,'OrganicTerrain');local terrain=workspace.Terrain;local mat=groundMaterial(theme)
 -- Raised shoulders occupy unused exploration space; encounter leashes and
 -- objective corridors remain flat. This replaces the old all-flat tile rule.
 local shoulders=0
 for x=-2,2 do for z=-2,2 do
  local p=c+V(x*size[1]/5,0,z*size[2]/5)
  if safe(p,48)then terrain:FillBall(p-V(0,32,0),48,mat);shoulders+=1 end
 end end
 m:SetAttribute('RaisedShoulders',shoulders)
 -- Ground now meets the clearing, replacing the exposed rectangular slab sides.
 terrain:FillBlock(CFrame.new(c-V(0,32,0)),V(size[1]+160,64,size[2]+160),mat)
 for _,s in ipairs({-1,1})do for i=0,5 do
  local p=c+V(s*(size[1]/2+74),-35,-size[2]/2+i*size[2]/5)
  terrain:FillBall(p,74,mat)
 end end
 -- One representative story replaces the generic cliff ring with connected,
 -- stratified glacial relief. Other epics retain their approved silhouettes.
 if id=='FV-03'then
  require(script.Parent.FrozenRavineLandforms).build(m,c,size,safe)
  range(m,900)
  return
 end
 if id=='EC-03'then
  require(script.Parent.CalderaMineLandforms).build(m,c,size)
  range(m,900)
  return
 end
 if id=='HG-03'then
  require(script.Parent.HauntedPassageLandforms).build(m,c,size,safe)
  range(m,900)
  return
 end
 if id=='GW-01'then
  require(script.Parent.GloamwoodSearchLandforms).build(m,c,size,safe)
  range(m,900)
  return
 end
 -- Fused TD meadow/cliff meshes span many disconnected islands. Terrain owns
 -- this envelope so carving a lower approach cannot leave an overhead mesh slab.
 for _,s in ipairs({-1,1})do for i=0,3 do
  local p=c+V(s*(size[1]/2+125+(i%2)*42),-5,-size[2]/2+i*size[2]/3)
  local h=80+(i%3)*28
  K.rock(m,p+V(0,h*.2,0),V(90,h,95),pal.rock,i+s)
  terrain:FillBall(p-V(0,60,0),80,mat)
  if theme=='FrozenVale'then K.rock(m,p+V(8,h*.4,0),V(70,h*.65,80),pal.ground,i+s)end
 end end
 for _,s in ipairs({-1,1})do for i=1,3 do
  local p=c+V(s*(size[1]/2+310),20,-size[2]/2+(i-.5)*size[2]/3)
  if not Bounds.region(p.X,p.Z,170)then
   local h=220+i%2*75;K.rock(m,p+V(0,h*.12,0),V(250,h,250),theme=='FrozenVale'and pal.ground or pal.rock,i+s)
  end
 end end
 range(m,900)
end
local terrainRay=RaycastParams.new();terrainRay.FilterType=Enum.RaycastFilterType.Include
local surfaceOverlap=OverlapParams.new();surfaceOverlap.FilterType=Enum.RaycastFilterType.Include;surfaceOverlap.RespectCanCollide=true;surfaceOverlap.MaxParts=1
local function ground(p)
 local hit=workspace:Raycast(p+V(0,180,0),V(0,-480,0),terrainRay)
 return hit and V(p.X,hit.Position.Y,p.Z) or p,hit~=nil
end
local function tree(parent,p,h,pal,theme,hero)
 p=ground(p)
 if theme=='HauntedGraveyard'then K.tree(parent,p,h,pal,true);return end
 if theme=='FrozenVale'then Env.asset(parent,'SnowTree',p,h*.72);return end
local copy=Env.asset(parent,hero and 'ForestLandmark'or 'ForestTree',p,h)
 if hero then for i=1,3 do
  local angle=i*2.1;Env.crown(parent,p+V(math.cos(angle)*h*.19,h*(.62+i*.025),math.sin(angle)*h*.19),h*.60,pal.leaf)
 end end
 for _,piece in ipairs(copy:GetDescendants())do if piece:IsA('MeshPart')then
  if piece.Name:find('foliage')or piece.Name:find('canopy')or piece.Name:find('leav')or piece.Name:find('crown')then
   if theme=='Gloamwood'then piece:SetAttribute('TDOriginalTexture',piece.TextureID);piece.TextureID='';piece.Material=Enum.Material.Grass;piece.Color=pal.leaf
   else piece.Color=C(124,162,98)end
  end
 end end
 return copy
end
local function vegetation(parent,c,size,pal,theme,safe,rng,id,world)
 local m=model(parent,'LayeredVegetation')
 if id=='FV-03'then
  require(script.Parent.FrozenRavineVegetation).build(m,c,size,safe,ground)
  range(m,650);return
 end
 -- Two broken depth bands frame a lower foreground and an open landmark sightline.
 local count=theme=='FrozenVale' and 7 or theme=='HauntedGraveyard' and 6 or theme=='EmberCaldera' and 6 or theme=='Gloamwood'and 14 or 12
 for _,side in ipairs({-1,1})do
  for band=0,1 do
   for i=1,count do
    local p=c+V(side*(size[1]/2-38+band*31+rng:NextNumber(-12,12)),0,-size[2]/2+(i-.5)*size[2]/count+rng:NextNumber(-12,12))
    if safe(p,18)and (i+band)%5~=0 then
     local h=theme=='Gloamwood' and rng:NextNumber(42,70)or rng:NextNumber(27,48)
     if theme=='EmberCaldera'then
      if id~='EC-03'then K.rock(m,p+V(0,8,0),V(14,h,18),pal.rock,i+band)end
     elseif id~='GW-01'then tree(m,p,h,pal,theme,false)end
    end
   end
   task.wait()
  end
 end
 if id=='EC-03'then
  require(script.Parent.CalderaMineSpoil).build(m,c,size,pal,safe,ground,world)
 end
 if id=='GW-01'then
  require(script.Parent.GloamwoodVergeVegetation).build(m,c,size,safe,ground,function(at,h)return tree(m,at,h,pal,theme,false)end)
 end
 -- BankVegetation is a material-fused scene, not an individual bush. Repeating
 -- it on one pivot left disconnected foliage over roads and cut terrain.
 if theme=='Gloamwood'then
  for _,side in ipairs({-1,1})do for i=1,2 do
   local q=c+V(side*(size[1]/2-35),0,100-i*100)
   if safe(q,18)then
    q=ground(q);tree(m,q,76,pal,theme,false)
    K.web(m,q+V(0,58,0),q+V(side*34,37,14),q+V(side*19,8,-13),pal)
   end
  end end
 end
 range(m,650)
end
local function hasTrailSupport(cf,width,length)
 -- One obstruction or unsupported sample is sufficient to reject a segment.
 if #workspace:GetPartBoundsInBox(cf+V(0,3.7,0),V(width+4,5,length+4),surfaceOverlap)>0 then return false end
 local nx,nz=math.max(1,math.ceil((width+2)/2)),math.max(1,math.ceil(length/2))
 for ix=0,nx do for iz=0,nz do
  local sample=cf:PointToWorldSpace(V((ix/nx-.5)*(width+2),0,(iz/nz-.5)*length));local floor=ground(sample)
  if math.abs(sample.Y-.04-floor.Y)>.4 then return false end
 end end
 return true
end
local function route(parent,a,b,width,pal,theme)
 local d=b-a;if d.Magnitude<.1 then return end
 local forward=V(d.X,0,d.Z).Unit;local normal=V(-forward.Z,0,forward.X);local prev=ground(a)
 local n=math.max(2,math.ceil(d.Magnitude/8))
 for i=1,n do
  local t=i/n;local q=ground(a:Lerp(b,t)+normal*math.sin(t*math.pi)*math.sin(i*.32)*6)
  local cf=CFrame.lookAt((prev+q)/2+V(0,.04,0),q+V(0,.04,0))
  local length=(q-prev).Magnitude
  -- Do not bridge carved cliffs with a paper-thin decorative ramp. The full
  -- width must follow real ground, including both verges and the segment ends.
  if math.abs(q.Y-prev.Y)<=length*.35 and hasTrailSupport(cf,width,length) then
   local p=K.part(parent,'WornCurvedRoute',V(width,.06,length),cf,pal.ground:Lerp(pal.trim,theme=='Deepwood'and .60 or (theme=='Gloamwood'or theme=='HauntedGraveyard')and .65 or .38),theme=='Deepwood'and Enum.Material.Sandstone or theme=='FrozenVale'and Enum.Material.Glacier or Enum.Material.Cobblestone)
   p.CastShadow=false
  end
  prev=q
 end
end
local function floorDetails(parent,c,size,pal,theme,safe,rng,chapter)
 local m=model(parent,'GroundAndPaths')
 local north=c+V(0,0,-size[2]/2+12);local middle=c+V(22,0,0);local south=c+V(-20,0,size[2]/2-16)
 route(m,south,middle,24,pal,theme);route(m,middle,north,24,pal,theme)
 if chapter then for _,g in ipairs(chapter.goals)do
  local p=vec(g.position)
  -- Return/report goals in other regions already have their own local paths.
  if math.abs(p.X-c.X)<=size[1]/2 and math.abs(p.Z-c.Z)<=size[2]/2 then
  p=ground(p);local onRoad=c+V(p.Z>c.Z and -10 or 14,0,p.Z-c.Z)
  route(m,onRoad,p,10,pal,theme)
  if #g.enemies>0 and theme~='Deepwood'and theme~='Gloamwood'then
   -- Worn court stonework has no emission or gameplay markings.
   for x=-2,2 do for z=-2,2 do
    local cf=CFrame.new(p+V(x*13,.025,z*12))*CFrame.Angles(0,math.sin(x*2+z)*.035,0)
    local col=pal.ground:Lerp(pal.trim,.12+((x+z)%3)*.025)
    local tile=K.part(m,'CourtFlagstone',V(12.6,.04,11.6),cf,col,theme=='FrozenVale'and Enum.Material.Glacier or Enum.Material.Cobblestone);tile.CastShadow=false
   end end
  end
 end end end
 -- Scale-aware paving around interaction positions; quiet center for attack warnings.
 for i=1,38 do
  local p=c+V(rng:NextNumber(-size[1]*.45,size[1]*.45),.08,rng:NextNumber(-size[2]*.45,size[2]*.45))
  if safe(p,6)then
   p=ground(p)
   if theme=='HauntedGraveyard'then
    if not(chapter and chapter.id=='HG-03')then Architecture.grave(m,p,pal,i%4==0 and 1 or 2)end
   elseif theme=='EmberCaldera'then
    K.part(m,'BasaltRubble',V(7,2,5),CFrame.new(p)*CFrame.Angles(.1,i,.1),pal.rock,Enum.Material.Basalt,'Wedge')
   else K.part(m,'WeatheredStone',V(5,1.2,4),CFrame.new(p)*CFrame.Angles(0,i,.04),pal.trim,Enum.Material.Slate,'Wedge')end
  end
 end
 if chapter and chapter.id=='HG-03'then
  require(script.Parent.HauntedBurialPlots).build(m,c,size,pal,safe,ground)
 elseif theme=='HauntedGraveyard'then
  for _,s in ipairs({-1,1})do for i=1,9 do
   local p=c+V(s*(size[1]/2-42),0,-size[2]/2+30+i*size[2]/11)
   if safe(p,9)then Architecture.grave(m,ground(p),pal,i%3==0 and 1 or 2)end
  end end
 end
 range(m,450)
end
local function vista(parent,c,size,pal,theme,index,id,safe)
 local m=model(parent,'AuthoredVista')
 local regional=require(script.Parent.RegionalConceptArt).profile(id)
 if not regional and theme~='Deepwood'and(index==1 or index==7)then Architecture.entry(m,c,size,pal)end
 if theme=='Deepwood'then
  -- Deepwood's trail/outpost/ruins are authored by its concept pass below,
  -- rather than repeating the other epics' cloisters, keep and graveyard belfry.
 elseif regional then
  -- Each story now receives its own concept landmark after the life scenes.
 elseif theme=='EmberCaldera'then
  if index==2 then Architecture.camp(m,c,size,pal,false,0,id=='EC-02'and 180 or 0)
  elseif index==3 then Architecture.mine(m,c,size,pal)
  elseif index==4 then Architecture.aqueduct(m,c,size,pal,theme)
  else Architecture.foundry(m,c,size,pal,index)end
 elseif theme=='FrozenVale'then
  if index==2 then Architecture.camp(m,c,size,pal,true)
  elseif index==4 then Architecture.aqueduct(m,c,size,pal,theme)
  elseif index>=6 then Architecture.citadel(m,c,size,pal,theme,index)end
 elseif theme=='HauntedGraveyard'then
  if index==2 then Architecture.camp(m,c,size,pal,false)
  elseif index==4 then Architecture.belfry(m,c,size,pal)
  elseif index>=5 then Architecture.citadel(m,c,size,pal,theme,index)end
  for _,side in ipairs({-1,1})do for i=1,(index==3 and 2 or 1)do
   local q=c+V(side*(size[1]/2-25),0,95-i*95)
   -- Raised burial terraces belong outside encounter leashes; retained ground has a deep plinth.
   Architecture.mausoleum(m,q,pal)
  end end
 elseif theme=='Gloamwood'then
  if index==3 then Architecture.camp(m,c,size,pal,false)
  elseif index==5 then Architecture.mine(m,c,size,pal)
  else Architecture.ruin(m,c,size,pal,index)end
 else
  if index==3 then Architecture.camp(m,c,size,pal,false,180,180)
  elseif index==5 then Architecture.citadel(m,c,size,pal,theme,index)
  elseif index==4 then Architecture.belfry(m,c,size,pal)
  elseif index>=6 then Architecture.cloister(m,c,size,pal,index)end
 end
 if id=='DW-S2' then
  require(script.Parent.ScenicWaterDetails).build(m,id,c,size,pal,safe,ground)
 end
 if theme=='EmberCaldera' and not require(script.Parent.CalderaLavaFlows).build(m,id,c,size,safe) then
  for _,s in ipairs({-1,1})do
   local lava=K.part(m,'LavaBelowCliff',V(26,.6,size[2]+40),c+V(s*(size[1]/2+68),-12,0),pal.accent,Enum.Material.Neon);lava.CastShadow=false
   for i=1,3 do
    local q=c+V(s*(size[1]/2+67),-43,-size[2]/2+i*size[2]/4)
    K.part(m,'LavaFall',V(5,62,3),q,pal.accent,Enum.Material.Neon)
   end
  end
 end
 Composition.build(parent,id,c,size,pal,theme,safe,ground)
 if theme~='Deepwood'and id~='FV-02'then for _,s in ipairs({-1,1})do Architecture.flame(m,c+V(s*108,0,124),pal,true)end end
 range(m,900)
end
local function pass(parent,edge,index)
 local aa,bb=Bounds.ends(edge);local a,b=vec(aa),vec(bb);local d=b-a
 if d.Magnitude<2 then return end
 local theme=names[edge[2]:sub(1,2)];local pal=K.palette[theme];local normal=V(-d.Z,0,d.X).Unit
 local m=model(parent,'ScenicPass_'..edge[1]..'_'..edge[2]);local count=math.ceil(d.Magnitude/58)
 for i=0,count do
  local t=i/count;local p=a:Lerp(b,t)
  for _,s in ipairs({-1,1})do
   local q=p+normal*s*(74+i%3*9)
   if not Bounds.region(q.X,q.Z,16)then
    if theme~='EmberCaldera'then tree(m,q,theme=='Gloamwood'and 67 or 43,pal,theme,false)
    else K.rock(m,q+V(0,8,0),V(22,47,25),pal.rock,i)end
    if i%3==0 then K.lantern(m,p+normal*s*34,pal)end
   end
  end
  if i%7==0 then task.wait()end
 end
 -- A continuous curving trail remains entirely within the 96-stud safe connector.
 route(m,a,b,23,pal,theme);range(m,700)
end
local function carve(world,Content,Access)
 local terrain=workspace.Terrain
 local original=RaycastParams.new();original.FilterType=Enum.RaycastFilterType.Include;original.RespectCanCollide=true
 original.FilterDescendantsInstances={world.terrain,world.folder:FindFirstChild('GroundedForest')or world.terrain}
 local function clear(p,r)
  -- Return-to-another-zone objectives can span different heights. Follow actual
  -- server-owned floor instead of carving an interpolated line above a lower path.
  local hit=workspace:Raycast(p+V(0,8,0),V(0,-180,0),original)
  local authority=Bounds.surface(p.X,p.Z)
  local y=math.min(p.Y,authority or p.Y,hit and hit.Position.Y or p.Y)
  p=V(p.X,y,p.Z)
  -- Two voxel-edge widths keep interpolated terrain from lifting a planted foot.
  terrain:FillCylinder(CFrame.new(p+V(0,192,0)),400,r+6,Enum.Material.Air)
 end
 -- The passage carve only covers the gap between zone mouths. Keep both
 -- approaches to these three roads level with the retained zone floors.
 for _,edge in ipairs(Access.edges)do
  if edge[2]==roadsWithRaisedApproaches[edge[1]] then
   local first,last=Bounds.ends(edge)
   for i,mouth in ipairs({first,last})do
    local center=vec(Content.zones[edge[i]].center)
    local finish=vec(mouth)
    local count=math.max(1,math.ceil((finish-center).Magnitude/12))
    for step=0,count do clear(center:Lerp(finish,step/count),24)end
   end
   task.wait()
  end
 end
 for id in pairs(Content.zones)do clear(world.spawns[id].Position-V(0,.1,0),40)end
 for _,chapter in ipairs(Content.chapters)do
  local prev=world.spawns[chapter.zone].Position
  for _,g in ipairs(chapter.goals)do
   local p=vec(g.position);clear(p,#g.enemies>0 and 80 or 24)
   local d=p-prev;local n=math.max(1,math.ceil(d.Magnitude/25))
   for i=0,n do clear(prev:Lerp(p,i/n),25)end
   local stepPrevious=p
   local combatRoute=chapter.combatRoutes and chapter.combatRoutes[g.id]
   for _,point in ipairs(combatRoute and (combatRoute.worldPoints or combatRoute.points) or {})do
    local at=vec(point);clear(at,46)
    local n=math.max(1,math.ceil((at-stepPrevious).Magnitude/15))
    for i=0,n do clear(stepPrevious:Lerp(at,i/n),34)end
    stepPrevious=at
   end
   for _,step in ipairs(g.activity and g.activity.steps or {})do if step.position then
    local at=vec(step.position);local count=math.max(1,math.ceil((at-stepPrevious).Magnitude/20))
    for i=0,count do clear(stepPrevious:Lerp(at,i/count),27)end
    stepPrevious=at
   end end
   local count=math.max(1,math.ceil((p-stepPrevious).Magnitude/20))
   for i=0,count do clear(stepPrevious:Lerp(p,i/count),27)end
   prev=p
  end
  task.wait()
 end
 -- The client now returns through regional corridors; clear its actual local
 -- approach legs as well as the combat objectives and incident ramps.
 for _,trail in ipairs(world.folder:GetDescendants())do
  if trail:IsA('BasePart')and trail.Name=='RegionalReturnTrail'then
   local a,b=trail.Position-trail.CFrame.LookVector*trail.Size.Z/2,trail.Position+trail.CFrame.LookVector*trail.Size.Z/2
   local n=math.max(1,math.ceil((b-a).Magnitude/16))
   for i=0,n do clear(a:Lerp(b,i/n),18)end
  end
 end
 -- Incident navigation bends through the connector mouth. Straight chords
 -- between story steps miss these elbows and can leave a Terrain voxel ridge
 -- above the real floor, disconnecting an otherwise clear-looking wing.
 for _,zone in pairs(Content.zones)do
  for _,area in ipairs(zone.expansionAreas or {})do
   local center=vec(area.center)
   terrain:FillBlock(CFrame.new(center+V(0,192,0)),V(area.size[1]+8,400,area.size[2]+8),Enum.Material.Air)
   local points={area.entry,area.connector.rampStart,area.connector.rampEnd,area.center}
   for i=2,#points do
    local a,b=vec(points[i-1]),vec(points[i]);local count=math.max(1,math.ceil((b-a).Magnitude/10))
    for n=0,count do clear(a:Lerp(b,n/count),22)end
   end
  end
  task.wait()
 end
 -- Existing optional terraces/ramps are part of the playable world too.
 local places=world.terrain:FindFirstChild('DeepwoodPlaces')
 if places then for _,part in ipairs(places:GetDescendants())do
  if part:IsA('BasePart')and ((part.CanCollide and (part.Name=='WalkableTerrace'or part.Name=='WalkableRamp'or part.Name=='TerraceLanding'))or part.Name=='ReturnLoop')then
   local low,high=V(math.huge,math.huge,math.huge),V(-math.huge,-math.huge,-math.huge)
   for _,x in ipairs({-1,1})do for _,y in ipairs({-1,1})do for _,z in ipairs({-1,1})do
    local p=part.CFrame:PointToWorldSpace(part.Size*V(x,y,z)/2)
    low=V(math.min(low.X,p.X),math.min(low.Y,p.Y),math.min(low.Z,p.Z));high=V(math.max(high.X,p.X),math.max(high.Y,p.Y),math.max(high.Z,p.Z))
   end end end
   local nx,nz=math.max(1,math.ceil((high.X-low.X)/18)),math.max(1,math.ceil((high.Z-low.Z)/18))
   for ix=0,nx do for iz=0,nz do clear(V(low.X+(high.X-low.X)*ix/nx,low.Y,low.Z+(high.Z-low.Z)*iz/nz),17)end end
  end
 end end
 local actors=world.folder:FindFirstChild('NPCActors')
 if actors then for _,actor in ipairs(actors:GetChildren())do
  local root=actor:IsA('Model')and actor.PrimaryPart
  if root then local y=Bounds.surface(root.Position.X,root.Position.Z);if y then clear(V(root.Position.X,y,root.Position.Z),26)end end
 end end
 for _,edge in ipairs(Access.edges)do
  -- A perpendicular slab only clears the center-line mouths. Their diagonal
  -- corners extend beyond those ends and used to retain voxel overhangs.
  local passage=require(Shared.CampaignPassage).create(Content.zones[edge[1]],Content.zones[edge[2]])
  local low,high=V(math.huge,math.huge,math.huge),V(-math.huge,-math.huge,-math.huge)
  for _,triangle in ipairs(passage.triangles)do for _,p in ipairs(triangle)do
   low=V(math.min(low.X,p[1]),math.min(low.Y,p[2]),math.min(low.Z,p[3]))
   high=V(math.max(high.X,p[1]),math.max(high.Y,p[2]),math.max(high.Z,p[3]))
  end end
  local center=V((low.X+high.X)/2,low.Y+192,(low.Z+high.Z)/2)
  terrain:FillBlock(CFrame.new(center),V(high.X-low.X+16,400,high.Z-low.Z+16),Enum.Material.Air)
  task.wait()
 end
end
local function connectGround(edge)
 local aa,bb=Bounds.ends(edge);local a,b=vec(aa),vec(bb);local d=b-a
 if d.Magnitude<2 then return end
 local theme=names[edge[2]:sub(1,2)];local n=math.ceil(d.Magnitude/58)
 for i=0,n do
  local p=a:Lerp(b,i/n)
  workspace.Terrain:FillBlock(CFrame.lookAt(p-V(0,25,0),p-V(0,25,0)+d),V(158,50,d.Magnitude/n+25),groundMaterial(theme))
  if i%10==0 then task.wait()end
 end
end
local function cutScenicWater(plans)
 -- Channels are beyond the playable floor: lava cannot read as the route.
 for _,p in ipairs(plans)do
  local c,size=p.c,p.z.size
  if p.theme=='EmberCaldera'then
   for _,side in ipairs({-1,1})do for i=0,math.ceil(size[2]/48)do
    local q=c+V(side*(size[1]/2+69),120,-size[2]/2+i*48)
    if not Bounds.region(q.X,q.Z,20)and not Bounds.connection(q.X,q.Z,10)then
     workspace.Terrain:FillBlock(CFrame.new(q),V(34,400,53),Enum.Material.Air)
    end
   end end
   task.wait()
  end
 end
end
function Art.create(world,scope)
 local Content=scope and scope.content or Content
 local Access=scope and scope.access or Access
 local artName=scope and ("EpicWorldArt_"..scope.epic) or "EpicWorldArt"
 local parent=world.folder
 if scope then
  parent=world.folder:FindFirstChild('EpicWorldArt')or Instance.new('Folder')
  parent.Name='EpicWorldArt';parent:SetAttribute('ArtVersion',Art.version);parent.Parent=world.folder
 end
 local previous=parent:FindFirstChild(artName)
 if previous and previous:GetAttribute('ArtVersion')==Art.version and previous:GetAttribute('BuildComplete')then
  require(script.Parent.CampaignRouteClearance).apply(world,previous)
  return world
 end
 if previous then previous:Destroy()end
 local root=Instance.new('Folder');root.Name=artName;root:SetAttribute('ArtVersion',Art.version);root.Parent=parent
 local ids={};for id in pairs(Content.zones)do table.insert(ids,id)end;table.sort(ids)
 local returnTrails={}
 for _,part in ipairs(world.folder:GetDescendants())do
  if part:IsA('BasePart')and part.Name=='RegionalReturnTrail'then table.insert(returnTrails,part)end
 end
 local plans={}
 -- Finish every overlapping height field before grounding a single tree/building.
 for order,id in ipairs(ids)do
  local z=Content.zones[id];local c=vec(z.center);local theme=names[id:sub(1,2)];local pal=K.palette[theme];local index=tonumber(id:sub(4))or 2
  local site=Instance.new('Folder');site.Name=id;site:SetAttribute('Theme',theme);site:SetAttribute('Landmark',landmarkNames[id:sub(1,2)][index]);site.Parent=root
  local rng=Random.new(22000+order*139);local safe=reservation(world,id,returnTrails)
  terrainSite(site,c,z.size,pal,theme,safe,id)
  table.insert(plans,{id=id,z=z,c=c,theme=theme,pal=pal,index=index,site=site,rng=rng,safe=safe})
  task.wait()
 end
 for _,edge in ipairs(Access.edges)do connectGround(edge);task.wait()end
 cutScenicWater(plans)
 carve(world,Content,Access)
 -- Ground against actual retained floors as well as carved Terrain, never scenery.
 local floors={workspace.Terrain};local raisedSurfaces={}
 for _,p in ipairs(world.folder:GetDescendants())do
  if p:IsA('BasePart')and p.CanCollide and (p.Name=='RavineIceWall'or p.Name=='TrailEarthSlope')then table.insert(raisedSurfaces,p)end
  if p:IsA('BasePart') and p.CanCollide and (p.Name=='JourneyGround' or p.Name=='JourneyPass' or p.Name=='ForestGround' or p.Name=='SnowGround' or p.Name=='BasaltGround' or p.Name=='Ground' or p.Name=='ForestBedrock' or p.Name=='TrailEmbankment' or p.Name=='WalkableTerrace' or p.Name=='WalkableRamp' or p.Name=='TerraceLanding' or p.Name:match('^Support_') or p.Name:match('^TrailSupport_') or p.Name:match('^ConnectedPath_') or p.Name:match('^SnowTrail_') or p.Name:match('^CalderaTrail_') or p.Name:match('^LateTrail_'))then
   table.insert(floors,p)
   if p.Name=='WalkableRamp' or p.Name=='WalkableTerrace' or p.Name=='TerraceLanding'then table.insert(raisedSurfaces,p)end
  end
 end
 surfaceOverlap.FilterDescendantsInstances=raisedSurfaces
 terrainRay.FilterDescendantsInstances=floors
 terrainRay.RespectCanCollide=true
 for _,p in ipairs(plans)do
  vegetation(p.site,p.c,p.z.size,p.pal,p.theme,p.safe,p.rng,p.id,world)
  floorDetails(p.site,p.c,p.z.size,p.pal,p.theme,p.safe,p.rng,Content.byId[p.id])
  vista(p.site,p.c,p.z.size,p.pal,p.theme,p.index,p.id,p.safe)
  Detail.build(p.site,p.id,p.c,p.z.size,p.pal,p.theme,p.safe,ground)
  StoryComposition.build(p.site,p.id,p.c,p.z.size,p.pal,p.theme,p.safe,ground,world)
  if p.theme~='Deepwood'then
   require(script.Parent.RegionalConceptArt).build(p.site,p.id,p.c,p.z.size,p.safe,ground,world)
   require(script.Parent.RegionalConceptArt).paths(p.site,ground,world)
  end
  if p.id=='GW-01'then
   local traceRay=RaycastParams.new();traceRay.FilterType=Enum.RaycastFilterType.Include
   traceRay.FilterDescendantsInstances={workspace.Terrain,world.terrain};traceRay.RespectCanCollide=true
   require(script.Parent.GloamwoodTrailEvidence).build(p.site,Content.byId[p.id],function(at)
    local hit=workspace:Raycast(at+V(0,180,0),V(0,-480,0),traceRay)
    return hit and hit.Position or at,hit~=nil
   end)
  end
  if p.theme=='Deepwood'then
   require(script.Parent.CampaignSceneryCollision).apply(p.site)
   DeepwoodConcept.build(p.site,p.id,p.c,p.z.size,p.safe,ground,world)
   DeepwoodConcept.paths(p.site,ground,world)
  end
  task.wait()
 end
 for i,edge in ipairs(Access.edges)do pass(root,edge,i);task.wait()end
 for _,p in ipairs(world.folder:GetDescendants())do if p:IsA('BasePart')and not p:IsDescendantOf(root)then
  if obsolete[p.Name]then p.Transparency=1;p.CastShadow=false end
  if p.Name=='InvestigationPath' or p.Name=='WornForestTrack' then p.Transparency=1;p.CastShadow=false end
 end end
 for _,id in ipairs(ids)do
  local region=world.terrain:FindFirstChild(id);local pal=K.palette[names[id:sub(1,2)]]
  if region then for _,p in ipairs(region:GetDescendants())do
   if p:IsA('MeshPart')and p.Name=='foliage_geom'and id:sub(1,2)=='DW'then p.Color=C(124,162,98)end
   if p:IsA('BasePart')and (p.Name=='ForestGround'or p.Name=='SnowGround'or p.Name=='Ground'or p.Name=='BasaltGround')then p.Color=pal.ground;p.Material=groundMaterial(names[id:sub(1,2)])end
  end end
 end
 require(script.Parent.CampaignRouteClearance).apply(world,root)
 for _,p in ipairs(plans)do
  local landmark=StoryLandmarks.build(p.site,p.id,p.c,p.z.size,p.pal,p.safe,ground,world)
  if p.id=='FV-03'then require(script.Parent.EpicApproachContours).buildRavine(p.site,landmark,ground)end
 end
 root:SetAttribute('BuildComplete',true);world.folder:SetAttribute('EpicWorldArtVersion',Art.version);return world
end
-- Joined only after both regions exist. No prompts, touch handlers or relocation.
function Art.connectOverland(world)
 local parent=world.folder:FindFirstChild('OverlandRoads')or Instance.new('Folder')
 parent.Name='OverlandRoads';parent.Parent=world.folder
 for index,edge in ipairs(Content.overlandLinks)do
  local name=edge[1]..'_'..edge[2]
  local unfinished=parent:FindFirstChild(name)
  if unfinished and unfinished:GetAttribute('BuildComplete')~=true then unfinished:Destroy()end
  if world.spawns[edge[1]]and world.spawns[edge[2]]and not parent:FindFirstChild(name)then
   local root=model(parent,name);root.ModelStreamingMode=Enum.ModelStreamingMode.Persistent
   local aa,bb=Bounds.ends(edge);local a,b=vec(aa),vec(bb)
   connectGround(edge)
   require(script.Parent.OverlandTransitionBanks).build(root,edge)
   -- Clear voxel overhangs through the full playable width, including mouths.
   local direction=(b-a).Unit;local start,finish=a-direction*28,b+direction*28
   local count=math.ceil((finish-start).Magnitude/24)
   for i=0,count do
    local at=start:Lerp(finish,i/count)
    workspace.Terrain:FillBlock(CFrame.lookAt(at+V(0,100,0),at+V(0,100,0)+direction),V(108,208,48),Enum.Material.Air)
   end
   local floor=Instance.new('Part');floor.Name='JourneyPass';floor.Anchored=true
   -- Overlap the carved voxel ends so neither approach has a four-stud lip.
   floor.Size=V(96,4,(finish-start).Magnitude+64)
   floor.CFrame=CFrame.lookAt((start+finish)/2,finish)-V(0,2,0)
   floor.Material=groundMaterial(names[edge[2]:sub(1,2)]);floor.Color=K.palette[names[edge[2]:sub(1,2)]].ground
   floor.CanTouch=false;floor.Parent=root
   require(script.Parent.OverlandRoadShoulders).build(floor,edge[1],a,b)
   require(script.Parent.OverlandApproachFixtures).build(floor,edge,a,b)
   pass(root,edge,index)
   require(script.Parent.CampaignRouteClearance).apply(world,root)
   root:SetAttribute('BuildComplete',true)
   task.wait()
  end
 end
end
return Art
