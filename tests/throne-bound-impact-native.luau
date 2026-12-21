-- Isolated Studio fixture. Exercise the same confirmed-hit entry as the client.
assert(game.PlaceId == 0 and #game.Players:GetPlayers() == 0)
local Client = game.StarterPlayer.StarterPlayerScripts.Client
local World = game.ServerScriptService.Server.World
local Hits = require(Client.K0HitEffects)
local Motion = require(Client.K0HitMotion)
local Reaction = require(Client.K0EnemyHitReaction)
local FX = require(Client.HeroVFX)
local camera = workspace.CurrentCamera
local original, otherHero = camera.CFrame, FX.isOtherHero
local hero = Instance.new("Model", workspace)
local orc = require(World.TrainingField).makeEnemy(nil, "Orc", 0, 0, 1.04, 1.13)
orc.Parent = workspace
local root = orc.HumanoidRootPart
root.Anchored = true
orc:PivotTo(CFrame.new(0, 302, 0) * CFrame.Angles(0, math.pi, 0))
local bar = require(World.EnemyHealthBar).attach(orc, orc.Humanoid)
local at, health = root.CFrame, orc.Humanoid.Health
camera.CFrame = CFrame.lookAt(at.Position + Vector3.new(3, 7, 15), at.Position)
hero:SetAttribute("K0State", "Attack")
hero:SetAttribute("K0AttackKind", "Basic")
hero:SetAttribute("K0AttackSeq", 7)
hero:SetAttribute("K0AttackStartedAt", 11)
local meta = {attacker = hero, startedAt = 11, seq = 7, confirmedAt = 11.4}
local report = {checks = 0, failures = {}}
local function check(ok, reason)
	report.checks += 1
	if not ok then table.insert(report.failures, reason) end
end

-- Observe the exact entry time so slow Studio runs exercise the same samples.
local show, last = Motion.show, nil
Motion.show = function(hit, ...)
	last = hit
	show(hit, ...)
end
local function strike(classId, combo, amount)
	hero:SetAttribute("K0ClassId", classId)
	hero:SetAttribute("K0Combo", combo)
	meta.classId = classId
	assert(Hits.show(orc, at.Position, amount, classId, "Orc", -Vector3.zAxis, nil, meta))
	return last
end
local function clear()
	Motion.step(workspace:GetServerTimeNow() + 2)
	FX.clear()
	Reaction.sample(orc, workspace:GetServerTimeNow() + 2)
end
local function count(name)
	local n = 0
	for _, v in workspace:GetChildren() do
		if v.Name == "K0HitEffect" and (not name or v:FindFirstChild(name)) then n += 1 end
	end
	return n
end
local ok, err = xpcall(function()
	for classId, beats in {knight = 3, dwarf = 3, elf = 1, mage = 1} do
		local previous = 0
		for combo = 1, beats do
			local id = classId .. combo
			local hit = strike(classId, combo, 37)
			local holder, clock = hit.holder, hit.at
			local number, rim = holder.K0DamageNumber, holder.K0HitFlash
			local amount, spark = number.Amount, holder.K0ImpactSpark
			local base, size = spark.CFrame, amount.TextSize
			local warm = rim.FillColor
			check(rim.Adornee == orc and rim.DepthMode == Enum.HighlightDepthMode.Occluded
				and rim.FillTransparency < .55 and warm.R > .85, id .. " brief ivory silhouette")
			check(amount.Text == "37" and not number.AlwaysOnTop and number.StudsOffsetWorldSpace.Y
				+ holder.Position.Y - at.Y > bar.StudsOffsetWorldSpace.Y + .95, id .. " amount clears HP")
			check((amount.TextColor3 == Color3.fromRGB(255, 218, 96)) == (combo == 3), id .. " gold only on finisher")
			Motion.step(clock + .033)
			check(rim.FillColor == warm and amount.TextSize > size, id .. " visible for a full 30 Hz frame")
			Motion.step(clock + .054)
			check(rim.FillColor == warm, id .. " hot rim holds through 54 ms")
			Motion.step(clock + .085)
			local recoil = Reaction.sample(orc, clock + .067).Position.Magnitude
			check(recoil > previous and recoil > .08, id .. " increasing yield")
			previous = recoil
			check(rim.FillColor == holder.Color and rim.FillTransparency > .7, id .. " weapon afterglow")
			check((spark.Position - base.Position):Dot(base.LookVector) > .3 and spark.CFrame.LookVector.Y < base.LookVector.Y,
				id .. " spark follows cut and turns under gravity")
			Motion.step(clock + .14)
			check(not rim.Parent and spark.Parent == holder, id .. " fragments outlive silhouette")
			Motion.step(clock + .31)
			check(not spark.Parent and amount.TextTransparency < .25 and amount.Position.Y.Offset < 0,
				id .. " clear amount after sparks")
			check(Reaction.sample(orc, clock + .31) == CFrame.identity and root.CFrame == at
				and orc.Humanoid.Health == health, id .. " stationary, unharmed rig")
			Motion.step(clock + .55)
			check(not holder.Parent, id .. " clean release")
			clear()
		end
	end
	local a, b, c = strike("knight", 1, 9), strike("knight", 1, 8), strike("knight", 1, 7)
	check(count("K0HitFlash") == 1 and count("K0DamageNumber") == 3, "one flash for clustered hits, three values")
	check(a.label.Position ~= b.label.Position and b.label.Position ~= c.label.Position
		and a.label.Position ~= c.label.Position, "successive amounts occupy separate lanes")
	FX.isOtherHero = function() return true end
	for _ = 1, 30 do strike("dwarf", 3, 99) end
	check(count() == 24 and a.holder.Parent and c.holder.Parent and count("K0HitFlash") == 1,
		"compact overflow preserves local feedback")
	check(not last.holder:FindFirstChild("K0ImpactSpark") and last.label.TextSize < a.label.TextSize,
		"compact ally feedback")
	FX.isOtherHero = otherHero
	clear()
	local burst = strike("knight", 1, 8)
	local firstRim = burst.holder.K0HitFlash
	for i = 1, 24 do
		local holder = Instance.new("Part")
		holder.Name, holder.Anchored, holder.Transparency = "K0HitEffect", true, 1
		holder.Parent = workspace
		show({holder = holder, at = burst.at + .04, target = orc, sparks = {}}, i, Vector3.zero)
	end
	check(count() == 24 and firstRim.Parent == burst.holder and count("K0HitFlash") == 1,
		"local overflow preserves the original rim")
	Motion.step(burst.at + .136)
	check(count("K0HitFlash") == 0, "local burst does not extend the rim")
	clear()
	local victim = strike("knight", 3, 125)
	orc.Parent = nil
	Motion.step(victim.at + .01)
	check(not victim.holder:FindFirstChild("K0HitFlash") and victim.label.Text == "125", "despawn preserves final amount")
	clear()
	check(count() == 0, "no lingering holders")
end, debug.traceback)
if not ok then table.insert(report.failures, err) end
Motion.show, FX.isOtherHero, camera.CFrame = show, otherHero, original
clear()
orc:Destroy()
hero:Destroy()
report.pass = #report.failures == 0
print("THRONE_BOUND_IMPACT_NATIVE " .. game.HttpService:JSONEncode(report))
assert(report.pass, "Impact motion regression")
