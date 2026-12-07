--!strict
local Pose = {}

-- Keep the turn moving until the short exit blend. A full-duration smoothstep
-- makes the upright pose linger before the falling animation takes over.
function Pose.sample(progress: number): (number, number)
	local t = math.clamp(progress, 0, 1)
	local ramp = 0.1
	local turn: number
	if t < ramp then
		turn = t * t / (2 * ramp * (1 - ramp))
	elseif t > 1 - ramp then
		turn = 1 - (1 - t) ^ 2 / (2 * ramp * (1 - ramp))
	else
		turn = (t - ramp / 2) / (1 - ramp)
	end
	return -2 * math.pi * turn, math.sin(math.pi * turn) ^ 2
end

return table.freeze(Pose)
