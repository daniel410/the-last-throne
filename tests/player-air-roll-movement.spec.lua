-- Run: lua tests/player-air-roll-movement.spec.lua
local Rules = dofile("src/server/Combat/K0Rules.luau")
local Config = dofile("src/shared/K0Config.luau")
local verticalSpeed = Rules.verticalMovementSpeed(50, 43)
local checks = 0
local oldRejected = false
for _, fps in ipairs({30, 60, 120}) do
	for _, delay in ipairs({0.1, 0.2, 0.35, 0.45}) do
		for _, speed in ipairs({0, Config.WalkSpeed, Config.SprintSpeed}) do
			local limit = math.max(Config.WalkSpeed, speed)
			local hBudget, vBudget, oldBudget = Config.MovementBudget, Config.MovementBudget, Config.MovementBudget
			local y, velocity = 0, 53.8175
			local dt = 1 / fps
			for frame = 1, fps * 2 do
				if frame == math.floor(delay * fps) then velocity = math.max(velocity, 43) end
				local nextY = math.max(0, y + velocity * dt - 196.2 * dt * dt / 2)
				velocity = velocity - 196.2 * dt
				local horizontal, vertical = speed * dt, math.abs(nextY - y)
				local allowed
				allowed, hBudget, vBudget = Rules.movementAxes(hBudget, vBudget, dt, horizontal, vertical, limit, Config.MovementBudget, verticalSpeed)
				assert(allowed, string.format("legal double jump rejected: %d Hz, delay %.2f, speed %d, frame %d", fps, delay, speed, frame))
				local oldAllowed
				oldAllowed, oldBudget = Rules.movementBudget(oldBudget, dt, math.sqrt(horizontal^2 + vertical^2), limit, Config.MovementBudget)
				if not oldAllowed and speed == Config.WalkSpeed then oldRejected = true end
				y = nextY
				if y == 0 then break end
			end
			checks = checks + 1
		end
	end
end
assert(oldRejected, "fixture must reproduce the old walking/landing rejection")
for _, distance in ipairs({{30, 0}, {0, 30}, {30, 30}, {0/0, 0}, {0, math.huge}}) do
	assert(not Rules.movementAxes(8, 8, 1/60, distance[1], distance[2], 16, 8, verticalSpeed), "invalid displacement accepted")
	checks = checks + 1
end
for _, axis in ipairs({1, 2}) do
	local hBudget, vBudget = 8, 8
	local rejected = false
	for _ = 1, 120 do
		local allowed
		allowed, hBudget, vBudget = Rules.movementAxes(hBudget, vBudget, 1/60, axis == 1 and 1 or 0, axis == 2 and 2 or 0, 16, 8, verticalSpeed)
		if not allowed then rejected = true; break end
	end
	assert(rejected, "sustained overspeed must exhaust either axis")
	checks = checks + 1
end
print("Air roll movement: " .. checks .. " checks passed; old pre-landing rejection reproduced")

-- Preserve budgets across landings. The old walking-rate vertical refill
-- failed on the second consecutive jump even though the first jump passed.
local oldVerticalRejected = false
for _, fps in ipairs({15,30,60,120}) do
 for _, delay in ipairs({0.1,0.2,0.35,0.45}) do
  for _, walkSpeed in ipairs({3,16,24}) do
   local hb,vb,oldVb = 8,8,8
   for cycle=1,30 do
    local y, velocity, observedY, pendingHorizontal = 0,53.8175,0,0
    local burstFrames=math.max(1,math.floor(fps/10))
    for frame=1,fps*2 do
     local dt=1/fps
     if frame==math.max(1,math.floor(delay*fps)) then velocity=math.max(velocity,43) end
     local nextY=math.max(0,y+velocity*dt-196.2*dt*dt/2)
     velocity=velocity-196.2*dt
     pendingHorizontal=pendingHorizontal+walkSpeed*dt
     local hd,vd=0,0
     if frame%burstFrames==0 or nextY==0 then
      hd,vd=pendingHorizontal,math.abs(nextY-observedY)
      pendingHorizontal=0;observedY=nextY
     end
     local allowed
     allowed,hb,vb=Rules.movementAxes(hb,vb,dt,hd,vd,walkSpeed,8,verticalSpeed)
     assert(allowed,string.format('consecutive jump failed: fps=%d delay=%.2f speed=%d cycle=%d frame=%d',fps,delay,walkSpeed,cycle,frame))
     local oldAllowed
     oldAllowed,oldVb=Rules.movementBudget(oldVb,dt,vd,walkSpeed,8)
     if not oldAllowed then oldVerticalRejected=true end
     y=nextY
     if y==0 then break end
    end
   end
   checks=checks+1
  end
 end
end
assert(oldVerticalRejected,'must reproduce walking-rate vertical depletion')
for _,speed in ipairs({0,50,math.sqrt(2*196.2*7.2)}) do
 local result=Rules.verticalMovementSpeed(speed,43)
 assert(Rules.isFinite(result) and result>=43)
 checks=checks+1
end
for _,bad in ipairs({-1,math.huge,0/0}) do
 assert(Rules.verticalMovementSpeed(bad,43)==0)
 assert(not Rules.movementAxes(8,8,1/60,0,0,16,8,bad))
 checks=checks+1
end
assert(Rules.verticalMovementSpeed(1e308,43)==0)
checks=checks+1
print('Continuous air roll: '..checks..' total checks passed; 1,440 consecutive jumps and delayed samples')

-- Recorded delayed server sample: 18.369 studs horizontal, 9.421 vertical.
-- Identical heartbeat positions must retain the last movement sample time.
local allowed,hRemain,vRemain=Rules.movementAxes(8,8,.5,18.369140625,9.42095947265625,16,8,verticalSpeed)
assert(allowed and hRemain<=8 and vRemain<=8,'late valid position packet rejected')
assert(not Rules.movementAxes(8,8,1/60,18.369140625,9.42095947265625,16,8,verticalSpeed),'same displacement without elapsed travel time accepted')
assert(not Rules.movementAxes(8,8,100,30,0,16,8,verticalSpeed),'idle time must not grant unbounded horizontal warp')
assert(not Rules.movementAxes(8,8,100,0,100,16,8,verticalSpeed),'idle time must not grant unbounded vertical warp')
local hb,vb=8,8
local lastSample=0
for frame=1,600 do
 local t=frame/60
 if frame%24==0 then
  local ok
  ok,hb,vb=Rules.movementAxes(hb,vb,t-lastSample,16*.4,0,16,8,verticalSpeed)
  assert(ok,'400ms batched walk rejected')
  lastSample=t
 end
end
print('Late position packet: 5 checks passed; bounded observation interval and reserve')
