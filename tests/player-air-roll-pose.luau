local Pose = require("../src/shared/PlayerAirRollPose")
local Settings = require("../src/shared/PlayerAirRollSettings")

local function close(a, b)
	assert(math.abs(a - b) < 1e-8, tostring(a) .. " ~= " .. tostring(b))
end

local start, startTuck = Pose.sample(0)
local finish, finishTuck = Pose.sample(1)
close(start, 0)
close(startTuck, 0)
close(finish, -2 * math.pi)
close(finishTuck, 0)
close(Pose.sample(-1), start)
close(Pose.sample(2), finish)

-- At supported frame rates, keep rotating through the exit with no reversal,
-- and arrive close enough to the live Animator pose to avoid a final snap.
for _, fps in { 30, 60, 120 } do
	local previous = 0
	for frame = 1, math.ceil(Settings.DURATION * fps) do
		local angle, tuck = Pose.sample(frame / (fps * Settings.DURATION))
		assert(angle < previous)
		assert(tuck >= 0 and tuck <= 1)
		previous = angle
	end
	local lastAngle = Pose.sample((math.ceil(Settings.DURATION * fps) - 1) / (fps * Settings.DURATION))
	assert(math.abs(finish - lastAngle) < math.rad(16))
end

-- The last 15 degrees used to linger for ~47 ms. Limit that near-upright
-- interval to one 30 Hz frame, while keeping zero angular speed at the seam.
local nearUprightAt = 1
for i = 0, 10000 do
	local t = i / 10000
	local angle = Pose.sample(t)
	if math.abs(finish - angle) <= math.rad(15) then nearUprightAt = t; break end
end
local dwell = (1 - nearUprightAt) * Settings.DURATION
assert(dwell < 1 / 30)
local epsilon = 1e-6
assert(math.abs((Pose.sample(1) - Pose.sample(1 - epsilon)) / epsilon) < 0.001)
for _, seam in { 0.1, 0.9 } do
	local left = (Pose.sample(seam) - Pose.sample(seam - epsilon)) / epsilon
	local right = (Pose.sample(seam + epsilon) - Pose.sample(seam)) / epsilon
	assert(math.abs(left - right) < 0.001)
end
print(string.format("PASS: endpoints, 30/60/120 Hz, continuous seams; upright exit %.2f ms", dwell * 1000))
