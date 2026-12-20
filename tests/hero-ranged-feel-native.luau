-- Pose regression only. The actor supplies replicated attributes and rig type.
local Client = game.StarterPlayer.StarterPlayerScripts.Client
local Config = require(game.ReplicatedStorage.Shared.K0Config)
local Bow = require(Client.K0BowMotion)
local Mage = require(Client.K0MageMotion)
local report = {checks=0, spells=0, pulses=0, maxBowStep=0, maxStaffStep=0}
local function check(ok, label)
    report.checks += 1
    assert(ok, label)
end

local shot = Config.BasicAttackProfiles.elf.attacks[1]
for _, rig in {Enum.HumanoidRigType.R15, Enum.HumanoidRigType.R6} do
    for _, rate in {1, 2} do
        local archer = {
            K0ClassId="elf", K0State="Attack", K0AttackSeq=1, K0AttackStartedAt=0,
            K0BasicAttackRate=rate, K0ArrowReleaseProtocol=1,
        }
        function archer:GetAttribute(key) return self[key] end
        function archer:FindFirstChildOfClass() return {RigType=rig} end
        local function pose(age) return Bow.forCharacter(archer, age/rate) end
        if rig==Enum.HumanoidRigType.R15 then
            local previous = pose(.30)
            for i=31,70 do
                local p = pose(i/100)
                report.maxBowStep = math.max(report.maxBowStep, (p.angles.left-previous.angles.left).Magnitude)
                previous = p
            end
            check(report.maxBowStep<4, "Bow shoulder raises continuously through the nock at 10 ms intervals")
            local carry = pose(shot.windup*.46/.8)
            check(carry.quiverArrow and not carry.nocked and math.abs(carry.ikWeight-.5)<.001,
                "Draw hand follows the carried arrow to the string")
        end
        local anchor = pose(shot.windup+.001)
        check(anchor.nocked and anchor.ikWeight==1, "Wait for the server while aiming")
        archer.K0ArrowRelease = string.format("1|0|%.6f|1",shot.windup/rate)
        archer.K0ArrowVisual = "1|0|0|0|0|0|-20"
        local snap = pose(shot.windup+.04)
        check(not snap.nocked and snap.draw<.01, "String returns within the original release window")
        check(snap.angles.right.X>73 and snap.angles.left.X>93, "Hand stays up past release")
        check(snap.angles.leftKnee.X>anchor.angles.leftKnee.X+5, "Lead leg receives the weight")
        check(pose(shot.windup+shot.active+shot.recovery+.001).time==0, "Idle before the next shot")
    end
end

local strike = Config.BasicAttackProfiles.mage.attacks[1]
local function staff(age) return Mage.sample(strike,"staff_strike",age).angles end
local ready, hit, follow = staff(strike.windup-.04), staff(strike.windup), staff(strike.windup+.04)
check((hit.weapon-Mage.raw("staff_strike",.65).angles.weapon).Magnitude<.001, "Authored contact socket")
check((ready.weapon-hit.weapon).Magnitude<24, "Crown starts turning before the final 40 ms")
check(ready.torso.Y<hit.torso.Y and hit.torso.Y<follow.torso.Y and ready.right.X>hit.right.X
    and hit.right.X>follow.right.X, "Diagonal staff cut travels through contact")

for _, d in Config.Skills.mage do
    local profile = Mage.profile(d)
    local contact = d.windup+(d.hitDelay or 0)
    local total = d.windup+d.active+d.recovery
    local function sample(age) return Mage.sample(d,profile,age) end
    for i=1,d.pulses or 1 do
        local at = contact+(i-1)*(d.interval or 0)
        check(math.abs(sample(at).time-.65)<.001, d.id.." uses the authored release on each pulse")
        check(sample(at+.04).time<.73, d.id.." follows through before lowering the staff")
        report.pulses += 1
    end
    local previous = sample(contact)
    for i=1,math.ceil((total-contact)*120) do
        local current = sample(contact+i/120)
        report.maxStaffStep = math.max(report.maxStaffStep, (current.angles.weapon-previous.angles.weapon).Magnitude)
        previous = current
    end
    check(report.maxStaffStep<9, d.id.." avoids large shaft reversals at 120 Hz")
    check(previous.angles.weapon.Magnitude<.01 and previous.focus<.001, d.id.." returns to rest")
    report.spells += 1
end
report.pass=true
print("HERO_RANGED_FEEL_NATIVE "..game.HttpService:JSONEncode(report))
