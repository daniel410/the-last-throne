-- Isolated presentation fixture. No remotes, replicated players or damage authority.
assert(game.PlaceId == 0 and #game.Players:GetPlayers() == 0, "Isolated Studio place required")
local Client = game.StarterPlayer.StarterPlayerScripts.Client
local Hits = require(Client.K0HitEffects)
local Reaction = require(Client.K0EnemyHitReaction)
local FX = require(Client.HeroVFX)
local camera = workspace.CurrentCamera
local original, otherHero = camera.CFrame, FX.isOtherHero
local stage = Instance.new("Folder", workspace)
local at = Vector3.new(0, 302, 0)
local hero = Instance.new("Model", stage)
hero:SetAttribute("K0State", "Attack")
hero:SetAttribute("K0AttackKind", "Basic")
hero:SetAttribute("K0AttackStartedAt", 20)
hero:SetAttribute("K0AttackSeq", 10)
local meta = {attacker = hero, startedAt = 20, seq = 10, confirmedAt = 20.4}
local report = {checks = 0, failures = {}}
local function check(condition, label)
    report.checks += 1
    if not condition then table.insert(report.failures, label) end
end
local function stroke(classId, combo, side, lift)
    return {classId = classId, combo = combo, side = side, lift = lift}
end
local cases = {
    stroke("knight", 1, -1, -1), stroke("knight", 2, 1, 1), stroke("knight", 3, -1, 0),
    stroke("dwarf", 1, -1, -1), stroke("dwarf", 2, .96, -.26), stroke("dwarf", 3, -.94, -.34),
    stroke("mage", 1, -1, -1), stroke("elf", 1, 0, 0),
}
local function strike(classId, combo, heading)
    hero:SetAttribute("K0Combo", combo)
    hero:SetAttribute("K0ClassId", classId)
    meta.classId = classId
    local target = Instance.new("Model", stage)
    local root = Instance.new("Part", target)
    root.Name, root.Anchored = "HumanoidRootPart", true
    root.CFrame = CFrame.new(at) * CFrame.Angles(0, .71, 0)
    local before = root.CFrame
    check(Hits.show(target, at, 37, classId, "Goblin", heading, nil, meta), "Confirmed hit accepted")
    local now = workspace:GetServerTimeNow()
    local pose = Reaction.sample(target, now + .033)
    check(root.CFrame == before and Reaction.sample(target, now + .31) == CFrame.identity,
        classId .. " settles without moving the enemy root")
    local holder = assert(workspace:FindFirstChild("K0HitEffect"))
    check(holder.K0DamageNumber.Amount.Text == "37", "Confirmed amount retained")
    return assert(workspace:FindFirstChild("HeroVFX")), holder, before:VectorToWorldSpace(pose.Position), now
end
local function clear(holder)
    holder:Destroy()
    FX.clear()
end
for _, heading in {-Vector3.zAxis, Vector3.xAxis} do
    camera.CFrame = CFrame.lookAt(at - heading * 14 + Vector3.yAxis * 9, at)
    local right = heading:Cross(Vector3.yAxis)
    for _, case in cases do
        local classId, combo, side, lift = case.classId, case.combo, case.side, case.lift
        local label = classId .. combo
        local expected = classId == "elf" and heading or (right * side + Vector3.yAxis * lift).Unit
        local effect, holder, offset, now = strike(classId, combo, heading)
        local edge = assert(effect:FindFirstChild("BasicImpactEdge", true), label)
        local a, b = edge.Attachment0.WorldPosition, edge.Attachment1.WorldPosition
        check((b - a).Unit:Dot(expected) > .97 and edge.Width0 > edge.Width1, label .. " tapered edge follows the weapon")
        check(offset:Dot(heading) > .04 and (classId == "elf" or offset:Dot(expected) > .03),
            label .. " enemy yields to the hit and follows the swing in world space")
        local core = assert(effect:FindFirstChild("ArcadeImpactCore", true))
        check(not effect:FindFirstChild("ContactVolume", true) and not holder:FindFirstChild("K0ImpactFlash")
            and not holder:FindFirstChild("K0ContactRay"), label .. " one flash")
        local count = 0
        for _, part in holder:GetChildren() do
            if part.Name == "K0ImpactSpark" then
                count += 1
                check(part.CFrame.LookVector:Dot(expected) > .76 and part.Anchored
                    and not part.CanCollide and not part.CanTouch and not part.CanQuery, label .. " directed visual fragments")
            end
        end
        local _, beams, chips, glows, particles, faces = FX.count()
        check(count == 3 and beams == 1 and chips + glows + particles == 0 and faces <= 12, label .. " bounded layers")
        FX.step(now + .075)
        check(core.Transparency == 1 and (edge.Attachment1.WorldPosition - b):Dot(expected) > .25,
            label .. " edge travels past the extinguished core")
        FX.step(now + .166)
        check(edge.Transparency.Keypoints[1].Value == 1, label .. " edge clears before recovery ends")
        FX.step(now + .4)
        check(not effect.Parent and select(6, FX.count()) == 0, label .. " surfaces are released")
        clear(holder)
    end
end
for field, stale in {seq = 9, startedAt = 19} do
    local current = meta[field]
    meta[field] = stale
    local effect, holder = strike("knight", 3, -Vector3.zAxis)
    check(not effect:FindFirstChild("BasicImpactEdge", true), field .. " mismatch cannot borrow the finisher")
    clear(holder)
    meta[field] = current
end
meta.postureBroken = true
local broken, holder = strike("dwarf", 3, -Vector3.zAxis)
check(broken:GetAttribute("ContactStyle") == "PostureBreak" and not broken:FindFirstChild("BasicImpactEdge", true),
    "Posture break takes priority")
clear(holder)
meta.postureBroken = nil
FX.isOtherHero = function() return true end
local ally, number = strike("mage", 1, -Vector3.zAxis)
local _, beams, chips, glows, particles, faces = FX.count()
check(ally:FindFirstChild("AllyWeaponContact", true) and beams == 1 and chips + glows + particles + faces == 0
    and not number:FindFirstChild("K0HitFlash") and not number:FindFirstChild("K0ImpactSpark"), "Compact ally gets one stroke")
clear(number)
FX.isOtherHero, camera.CFrame = otherHero, original
stage:Destroy()
report.pass = #report.failures == 0
print("HERO_IMPACT_FEEL_NATIVE " .. game.HttpService:JSONEncode(report))
assert(report.pass, "Basic strike feedback regression")
