-- Run: lua tests/player-air-roll-movement.spec.lua
local Rules = dofile("src/server/Combat/K0Rules.luau")
local Config = dofile("src/shared/K0Config.luau")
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
				allowed, hBudget, vBudget = Rules.movementAxes(hBudget, vBudget, dt, horizontal, vertical, limit, Config.MovementBudget)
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
	assert(not Rules.movementAxes(8, 8, 1/60, distance[1], distance[2], 16, 8), "invalid displacement accepted")
	checks = checks + 1
end
for _, axis in ipairs({1, 2}) do
	local hBudget, vBudget = 8, 8
	local rejected = false
	for _ = 1, 120 do
		local allowed
		allowed, hBudget, vBudget = Rules.movementAxes(hBudget, vBudget, 1/60, axis == 1 and 1 or 0, axis == 2 and 1 or 0, 16, 8)
		if not allowed then rejected = true; break end
	end
	assert(rejected, "sustained overspeed must exhaust either axis")
	checks = checks + 1
end
print("Air roll movement: " .. checks .. " checks passed; old pre-landing rejection reproduced")
