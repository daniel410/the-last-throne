-- Isolated Studio. Measure the rendered axe relative to the palm, including
-- the mount's separate yaw. Continuous Euler channels can still roll a full turn.
assert(game.PlaceId == 0 and #game.Players:GetPlayers() == 0)
local Client = game.StarterPlayer.StarterPlayerScripts.Client
local Visual = require(Client.K0SwordVisual)
local Motion = require(Client.K0MeleeMotion)
local Attacks = require(game.ReplicatedStorage.Shared.K0Config).BasicAttackProfiles.dwarf.attacks
local Appearance = require(game.ServerScriptService.Server.Cosmetics.WeaponAppearance)
local report = {checks=0, failures={}, profiles={}}
local function check(ok, label)
    report.checks += 1
    if not ok and #report.failures < 8 then table.insert(report.failures, label) end
end
local function degrees(a, b)
    local _, angle = a:ToObjectSpace(b):ToAxisAngle()
    return math.deg(math.abs(angle))
end
local function review(c, rig, item)
    local root = c.HumanoidRootPart
    local origin = root.CFrame
    local model = Instance.new("Model", c)
    c:SetAttribute("TLTEquippedWeapon", item)
    local weapon = assert(Appearance.attachInto(model, c, "dwarf"))
    local grip = weapon.grip
    local edge = grip.AxeCuttingEdge.Position
    local direction = grip.AxeCuttingDirection.Position.Unit
    local face = grip.AxeFaceNormal.Position.Unit
    local joints = {}
    for _, j in c:GetDescendants() do
        if (j:IsA("Motor6D") or j:IsA("AnimationConstraint")) and j.Part0 and j.Part1 then
            joints[j.Part1] = j
        end
    end
    local function frame(part)
        local j = joints[part]
        return j and frame(j.Part0)*j.C0*j.Transform*j.C1:Inverse() or origin:ToObjectSpace(part.CFrame)
    end
    local label = rig.Name.."/"..(item or "Embercleaver")
    check(model:GetAttribute("WeaponDefinitionId") == item, label.." equipped")
    local stats = {id=label, maxGripDegrees=0, maxEntryDegrees=0, minLead=1, minWindow=1, maxFace=0, contacts={}}
    for _, rate in {1,2} do
        c:SetAttribute("K0State","Dodge")
        Motion.forCharacter(c, 99)
        c:SetAttribute("K0State","Attack")
        c:SetAttribute("K0BasicAttackRate",rate)
        local start, fixed = 100, nil
        for _, combo in {1,2,3,1} do
            local d = Attacks[combo]
            local hit = d.windup + (d.hitDelay or 0)
            local total = d.windup + d.active + d.recovery
            c:SetAttribute("K0AttackStartedAt",start)
            c:SetAttribute("K0Combo",combo)
            local function sample(age)
                local phase = age < d.windup and "Windup" or age < d.windup + d.active and "Active" or "Recovery"
                c:SetAttribute("K0AttackPhase",phase)
                local now = start + age/rate
                local pose = Visual.renderArms(c,1/60,now)
                Visual.render(model,phase,combo,1/60,"Basic",now,pose)
                return frame(grip), weapon.joint.Transform
            end
            -- Include both sides of every boundary and the complete next windup.
            for i=0,60 do
                local age = total*i/60
                local cf, socket = sample(age)
                if not fixed and age >= hit then fixed = socket end
                if fixed then
                    stats.maxGripDegrees = math.max(stats.maxGripDegrees, degrees(fixed,socket))
                end
                stats.maxEntryDegrees = math.max(stats.maxEntryDegrees, degrees(CFrame.identity,socket))
                check((cf.Position-(frame(weapon.joint.Part0)*weapon.joint.C0).Position).Magnitude<.001,
                    label.." handle stays in the palm")
            end
            for _, delta in {-.02,-.005,0,.005,.02} do
                local at = hit+delta
                local velocity = (sample(at+.001)*edge - sample(at-.001)*edge).Unit
                local cf = sample(at)
                local lead = velocity:Dot(cf:VectorToWorldSpace(direction))
                local flat = math.abs(velocity:Dot(cf:VectorToWorldSpace(face)))
                stats.minWindow = math.min(stats.minWindow,lead)
                stats.maxFace = math.max(stats.maxFace,flat)
                if delta==0 then
                    stats.minLead = math.min(stats.minLead,lead)
                    if rate==1 and not stats.contacts[combo] then stats.contacts[combo]=lead end
                end
                check(lead > (delta==0 and .9 or .82) and flat < .35, label.." leading edge "..combo.."@"..delta)
            end
            start += total/rate
        end
    end
    check(stats.maxGripDegrees < .02, label.." cuts share a single grip")
    check(stats.maxEntryDegrees < 90, label.." no inverted entry from carry")
    check(root.CFrame == origin, label.." physics root unchanged")
    table.insert(report.profiles,stats)
    model:Destroy()
end
for _,rig in {Enum.HumanoidRigType.R6,Enum.HumanoidRigType.R15} do
    local desc = Instance.new("HumanoidDescription")
    local c = game.Players:CreateHumanoidModelFromDescriptionAsync(desc,rig)
    desc:Destroy()
    c.Parent = workspace
    c.HumanoidRootPart.Anchored = true
    c:PivotTo(CFrame.new(0,500,0))
    c:SetAttribute("K0ClassId","dwarf")
    c:SetAttribute("K0AttackKind","Basic")
    review(c,rig,nil)
    for _,tier in {"traveler","fine","veteran","sentinel"} do
        review(c,rig,"dwarf_weapon_"..tier)
    end
    c:Destroy()
end
report.pass = #report.failures == 0
print("DWARF_AXE_GRIP_NATIVE "..game.HttpService:JSONEncode(report))
assert(report.pass,"Dwarf axe grip regression")
