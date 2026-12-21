-- One render clock for confirmed hits. Only the render rig yields to an impact.
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")
local Motion = {}
local active = {}
local connection
local LIMIT = 24
local HOT, COOL, LIFE = .055, .135, .54
local IVORY = Color3.fromRGB(255, 240, 197)
local GOLD = Color3.fromRGB(255, 218, 96)
local lanes = {0, 52, -52}

local function flash(hit, age)
	local outline = hit.outline
	if not outline then return end
	if age >= COOL or not hit.target:IsDescendantOf(workspace) then
		outline:Destroy()
		hit.outline = nil
		return
	end
	-- Keep spell fills in their authored element, with the hot rim shared by weapons.
	local t = math.clamp((age - HOT) / (COOL - HOT), 0, 1)
	local fade = t * (2 - t)
	local mix = math.clamp((age - HOT) / .028, 0, 1)
	local color = hit.holder.Color
	local hot = IVORY:Lerp(color, .16)
	local opacity = hit.basic and (hit.heavy and .62 or .48) or .25
	outline.OutlineColor = hot:Lerp(color, mix)
	outline.OutlineTransparency = .08 + .92 * fade
	outline.FillColor = hit.basic and outline.OutlineColor or color
	outline.FillTransparency = 1 - opacity * (1 - fade)
end

local function fragments(hit, age)
	for i = #hit.sparks, 1, -1 do
		local spark = hit.sparks[i]
		local t = age / spark.life
		local part = spark.part
		if t >= 1 then
			part:Destroy()
			table.remove(hit.sparks, i)
		else
			-- Ease out along the cut. Gravity turns each fragment toward its
			-- instantaneous velocity as it sheds speed, without physics bodies.
			local drop = Vector3.yAxis * spark.drop
			local p = hit.holder.Position + spark.travel * (t * (1.8 - .8 * t)) - drop * (t * t)
			local velocity = spark.travel * (1.8 - 1.6 * t) - drop * (2 * t)
			if velocity.Magnitude > .001 then part.CFrame = CFrame.lookAt(p, p + velocity) end
			part.Size = spark.size * (1 - .78 * t * t)
			part.Transparency = t ^ 2
		end
	end
end

local function popup(hit, age)
	local t = age / LIFE
	local kick = math.min(1, age / .16)
	local label = hit.label
	local size = hit.compact and 17 or hit.heavy and 29 or 23
	local swell = hit.compact and 0 or math.sin(math.pi * kick) * (1 - kick) * .42
	label.TextSize = math.round(size * (1 + swell))
	label.TextTransparency = t ^ 3
	label.TextStrokeTransparency = .08 + .92 * label.TextTransparency
	local rise = 1 - (1 - t) ^ 2
	local lane = lanes[hit.lane]
	label.Position = UDim2.new(.5, lane + (lane < 0 and -1 or 1) * 12 * t, .5, -32 * rise)
end

function Motion.step(now)
	for i = #active, 1, -1 do
		local hit = active[i]
		local age = math.max(0, now - hit.at)
		if age >= LIFE or not hit.holder.Parent then
			hit.holder:Destroy()
			table.remove(active, i)
		else
			flash(hit, age)
			fragments(hit, age)
			popup(hit, age)
		end
	end
	if connection and #active == 0 then
		connection:Disconnect()
		connection = nil
	end
end

function Motion.show(hit, damage, offset)
	local lane, flashing
	local oldestAlly
	for i = #active, 1, -1 do
		local prev = active[i]
		if not prev.holder.Parent or hit.at - prev.at >= LIFE then
			prev.holder:Destroy()
			table.remove(active, i)
		elseif hit.target and prev.target == hit.target then
			local age = hit.at - prev.at
			if not lane and age < .24 then lane = prev.lane % #lanes + 1 end
			if prev.outline then
				if age < COOL then flashing = prev else flash(prev, age) end
			end
		end
	end
	if #active >= LIMIT then
		for i, prev in active do
			if prev.compact then oldestAlly = i; break end
		end
		if hit.compact and not oldestAlly then hit.holder:Destroy(); return end
		-- Keep the cluster's single live rim on its original clock.
		table.remove(active, oldestAlly or (active[1] == flashing and 2 or 1)).holder:Destroy()
	end

	if not hit.compact and not flashing and hit.target and hit.target:IsDescendantOf(workspace) then
		local outline = Instance.new("Highlight")
		outline.Name, outline.Adornee = "K0HitFlash", hit.target
		outline.DepthMode = Enum.HighlightDepthMode.Occluded
		hit.outline = outline
		flash(hit, 0)
		outline.Parent = hit.holder
	end
	local billboard = Instance.new("BillboardGui")
	billboard.Name, billboard.Size = "K0DamageNumber", UDim2.fromOffset(264, 112)
	billboard.StudsOffsetWorldSpace, billboard.MaxDistance, billboard.AlwaysOnTop = offset, 80, false
	billboard.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.Name, label.Size, label.BackgroundTransparency = "Amount", UDim2.fromOffset(172, 44), 1
	label.AnchorPoint = Vector2.new(.5, .5)
	label.Font = hit.compact and Enum.Font.GothamBold or Enum.Font.GothamBlack
	label.TextColor3 = hit.heavy and not hit.compact and GOLD or Color3.fromRGB(255, 247, 222)
	label.TextStrokeColor3, label.Text = Color3.fromRGB(49, 23, 43), tostring(math.floor(damage + .5))
	hit.label, hit.lane = label, lane or 1
	popup(hit, 0)
	label.Parent, billboard.Parent = billboard, hit.holder
	table.insert(active, hit)
	Debris:AddItem(hit.holder, 1.2)
	if not connection and RunService:IsClient() then
		connection = RunService.RenderStepped:Connect(function() Motion.step(workspace:GetServerTimeNow()) end)
	end
end

return Motion
