-- Reuse the approved travel artwork for server-confirmed cold checkpoints.
local RunService = game:GetService('RunService')
local ContextActionService = game:GetService('ContextActionService')
local Cover = require(script.Parent.TravelLoadingScreen)

local LOADING_ACTION = 'TLTCheckpointLoading'
local REMOTE_TIMEOUT = 10
local READY_FRAMES = 3

local CheckpointLoading = {}

local function destinationReady(player, character, root, humanoid, arrival)
	if not arrival.streamed or not root or not humanoid then
		return false
	end

	local nearDestination = (root.Position - arrival.position).Magnitude < 12
	if not nearDestination
		or character:GetAttribute('K0SpawnReady') ~= true
		or character:GetAttribute('TLTLocalAppearanceReady') ~= true
		or player.GameplayPaused
	then
		return false
	end

	local camera = workspace.CurrentCamera
	local focused = camera and camera.CameraSubject == humanoid and camera.CameraType == Enum.CameraType.Custom
		and (camera.Focus.Position - root.Position).Magnitude < 16
	if not focused then
		return false
	end

	local ground = RaycastParams.new()
	ground.FilterType = Enum.RaycastFilterType.Exclude
	ground.FilterDescendantsInstances = {character}
	ground.RespectCanCollide = true
	return workspace:Raycast(root.Position, Vector3.new(0, -32, 0), ground) ~= nil
end

function CheckpointLoading.start(player)
	local activeCover
	local latestRequestId = 0

	local function closeCover()
		if not activeCover then
			return
		end
		activeCover.gui:Destroy()
		activeCover = nil
		ContextActionService:UnbindAction(LOADING_ACTION)
		player:SetAttribute(LOADING_ACTION, false)
	end

	local function showCover(requestId)
		closeCover()

		local gui = Cover.create(1)
		gui.Name = 'CheckpointLoadingScreen'
		gui.Parent = player:WaitForChild('PlayerGui')
		activeCover = {requestId = requestId, gui = gui, character = player.Character}
		player:SetAttribute(LOADING_ACTION, true)
		ContextActionService:BindActionAtPriority(LOADING_ACTION, function()
			return Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value, table.unpack(Enum.PlayerActions:GetEnumItems()))
	end

	local function streamArrival(cover, requestId, position)
		-- A newer warm checkpoint can take over a cover opened for a cold one.
		local arrival = {position = position, streamed = false, readyFrames = 0}
		cover.requestId = requestId
		cover.arrival = arrival

		task.spawn(function()
			while activeCover == cover and cover.arrival == arrival do
				local streamed = not workspace.StreamingEnabled
					or pcall(player.RequestStreamAroundAsync, player, position, 5)
				-- The stream request can yield while another destination takes over.
				if activeCover ~= cover or cover.arrival ~= arrival then
					return
				end
				arrival.streamed = streamed
				if streamed then
					return
				end
				task.wait(0.5)
			end
		end)
	end

	task.spawn(function()
		local remotes = game.ReplicatedStorage:WaitForChild('Remotes', REMOTE_TIMEOUT)
		local remote = remotes and remotes:WaitForChild('CheckpointTravelState', REMOTE_TIMEOUT)
		if not remote then
			return
		end
		remote.OnClientEvent:Connect(function(stage, requestId, position)
			if type(requestId) ~= 'number' or requestId < latestRequestId then
				return
			end

			if stage == 'Begin' and requestId ~= latestRequestId then
				latestRequestId = requestId
				showCover(requestId)
			elseif stage == 'Cancelled' and activeCover and activeCover.requestId == requestId then
				closeCover()
			elseif stage == 'Arrived' and typeof(position) == 'Vector3' then
				latestRequestId = requestId
				if activeCover then
					streamArrival(activeCover, requestId, position)
				end
			end
		end)
	end)

	RunService.RenderStepped:Connect(function()
		local cover = activeCover
		if not cover then
			return
		end

		local character = cover.character
		if player.Character ~= character or player:GetAttribute('K0SessionPhase') ~= 'Tutorial' then
			closeCover()
			return
		end
		local humanoid = character and character:FindFirstChildOfClass('Humanoid')
		if humanoid and humanoid.Health <= 0 then
			closeCover()
			return
		end

		local arrival = cover.arrival
		if arrival then
			local root = character and character:FindFirstChild('HumanoidRootPart')
			arrival.readyFrames = destinationReady(player, character, root, humanoid, arrival)
				and arrival.readyFrames + 1 or 0
			if arrival.readyFrames >= READY_FRAMES then
				closeCover()
			end
		end
	end)
end

return CheckpointLoading
