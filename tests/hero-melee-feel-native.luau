-- Studio only. Resolve the production hand chain before physics, including
-- the cutting edge (the end of the axe shaft is not the striking surface).
assert(game.PlaceId == 0 and #game.Players:GetPlayers() == 0)
local Client = game.StarterPlayer.StarterPlayerScripts.Client
local Config = require(game.ReplicatedStorage.Shared.K0Config)
local Visual = require(Client.K0SwordVisual)
local Motion = require(Client.K0MeleeMotion)
local Body = require(Client.MeleeWeightShift)
local Appearance = require(game.ServerScriptService.Server.Cosmetics.WeaponAppearance)
local report = {checks = 0, contacts = {}, worstHandoff = 0}
local function check(ok, message)
    report.checks += 1
    assert(ok, message)
end
local function rotation(a,b)
    local _, angle = a:ToObjectSpace(b):ToAxisAngle()
    return math.deg(math.abs(angle))
end
local directions = {
    knight = {Vector2.new(-.75,-.66), Vector2.new(.62,.78), Vector2.new(-1,0)},
    dwarf = {Vector2.new(-.57,-.82), Vector2.new(.96,-.26), Vector2.new(-.94,-.34)},
    mage = {Vector2.new(-.7,-.71)},
}

local function review(rig,class)
    local desc = Instance.new("HumanoidDescription")
    local c = game.Players:CreateHumanoidModelFromDescriptionAsync(desc,rig)
    desc:Destroy()
    c.Parent = workspace
    local root = c.HumanoidRootPart
    root.Anchored = true
    c:PivotTo(CFrame.new(0,400,0))
    local origin = root.CFrame
    local model = Instance.new("Model",c)
    local w = assert(Appearance.attachInto(model,c,class))
    local marker = w.grip:FindFirstChild("AxeCuttingEdge") or w.tip
    local joints = {}
    for _,j in c:GetDescendants() do
        if (j:IsA("Motor6D") or j:IsA("AnimationConstraint")) and j.Part1 and j.Part0 then
            joints[j.Part1] = j
        end
    end
    local function frame(part)
        local j = joints[part]
        return j and frame(j.Part0)*j.C0*j.Transform*j.C1:Inverse() or origin:ToObjectSpace(part.CFrame)
    end
    c:SetAttribute("K0ClassId",class)
    c:SetAttribute("K0AttackKind","Basic")
    local defs = Config.BasicAttackProfiles[class].attacks
    local clock = 100
    local blade = w.trailPart or w.grip
    for _,rate in {1,2} do
        c:SetAttribute("K0BasicAttackRate",rate)
        c:SetAttribute("K0State","Dodge")
        Visual.renderArms(c,1/60,clock)
        c:SetAttribute("K0State","Attack")
        for combo,d in defs do
            local hit = d.windup+(d.hitDelay or 0)
            local duration = d.windup+d.active+d.recovery
            local label = rig.Name.."/"..class.."/"..combo.."@"..rate
            c:SetAttribute("K0Combo",combo)
            c:SetAttribute("K0AttackStartedAt",clock)
            local function sample(age,dt)
                local phase = age<d.windup and "Windup" or age<d.windup+d.active and "Active" or "Recovery"
                local now = clock+age/rate
                c:SetAttribute("K0AttackPhase",phase)
                local pose = Visual.renderArms(c,dt,now)
                Visual.render(model,phase,combo,dt,"Basic",now,pose)
                return frame(w.grip)*marker.Position
            end
            sample(0,1/60)
            local before = sample(hit-.04,1/60)
            local point = sample(hit,1/30)
            local rim = assert(blade:FindFirstChild("K0EdgeTrail"),label)
            check(rim.Enabled and rim.Lifetime<=.105 and rim.Attachment1.Parent==blade,label.." cutting edge")
            check((point-sample(hit,1/144)).Magnitude<.0001,label.." same contact at 30/144 Hz")
            local after = sample(hit+.04,1/60)
            local axis = Vector2.new(after.X-before.X,after.Y-before.Y).Unit
            local agreement = axis:Dot(directions[class][combo].Unit)
            table.insert(report.contacts,{id=label,x=point.X,y=point.Y,z=point.Z,agreement=agreement,
                approach=(point-before).Magnitude,exit=(after-point).Magnitude})
            check(agreement>.84,label.." edge crosses in the direction of the flash "..agreement)
            check(math.abs(point.X)<.8 and point.Z < -3.9 and math.abs(point.Y)<1.4,label.." front contact")
            check((point-before).Magnitude<3.9 and (after-point).Magnitude<3.9,label.." bounded approach and follow")
            if class=="dwarf" then
                check((rim.Attachment1.Position-marker.Position).Magnitude<.001,label.." follows cutting edge")
            end
            local plant = Body.plant(class,combo,hit)
            check(plant.stance>.99 and plant.advance>.1,label.." weight reaches the front foot")
            for _,left in {true,false} do
                local hip,knee,ankle = Body.leg(plant,left,.92,1.01)
                local foot = Vector3.new(0,-plant.drop,-plant.advance)
                    + hip*Vector3.new(0,-.92,0) + (hip*knee)*Vector3.new(0,-1.01,0)
                check(math.abs(foot.Y+1.93)<.001 and math.abs(foot.Z+(left and plant.reach or -.12))<.001,
                    label.." planted sole")
                check(rotation(hip*knee*ankle,CFrame.identity)<.01 and knee.LookVector.Y<0,label.." knee folds back")
            end
            sample(duration,1/60)
            check(not rim.Enabled and root.CFrame==origin,label.." ends cleanly")
            clock+=duration/rate
        end
    end

    if class=="dwarf" then
        -- Interrupt the return and the 1->2 grip roll where Euler angles
        -- wrap at +/-180 degrees. Check the composed socket, not its axes.
        for _,rate in {1,2} do
            for _,offset in {.08845525,.68+.1006946} do
                for _,id in {"dwarf.common.throw","dwarf.common.overhead","dwarf.common.ground"} do
                    local function socket(now)
                        local p = assert(Motion.forCharacter(c,now))
                        return CFrame.Angles(0,math.rad(-110)*p.axeStrikeTurn,0)*p.weapon
                    end
                    c:SetAttribute("K0State","Dodge")
                    Motion.forCharacter(c,clock)
                    c:SetAttribute("K0State","Attack")
                    c:SetAttribute("K0BasicAttackRate",rate)
                    c:SetAttribute("K0SkillId",nil)
                    c:SetAttribute("K0Combo",1)
                    c:SetAttribute("K0AttackStartedAt",clock)
                    socket(clock)
                    clock+=.8/rate
                    c:SetAttribute("K0Combo",2)
                    c:SetAttribute("K0AttackStartedAt",clock)
                    clock+=offset/rate
                    local prev = socket(clock)
                    c:SetAttribute("K0SkillId",id)
                    c:SetAttribute("K0AttackStartedAt",clock)
                    for i=0,60 do
                        local now = socket(clock+i/240)
                        if id=="dwarf.common.overhead" and i==12 then
                            c:SetAttribute("K0SkillId","dwarf.common.ground")
                            c:SetAttribute("K0AttackStartedAt",clock+i/240)
                            local second = socket(clock+i/240)
                            check(rotation(now,second)<.01,"Second interrupt inherits the current socket")
                            now=second
                        end
                        local step = rotation(prev,now)
                        report.worstHandoff=math.max(report.worstHandoff,step)
                        check(step<(i==0 and .01 or 12),id.." grip handoff "..step)
                        prev=now
                    end
                    clock+=1
                end
            end
        end
    end
    c:SetAttribute("TLTEquippedWeapon","")
    Visual.render(model,"None",1,1/60,"Basic",clock)
    check(not blade:FindFirstChild("K0EdgeTrail") and not blade:FindFirstChild("K0Edge"),"Unequip clears rim")
    c:Destroy()
end
for _,rig in {Enum.HumanoidRigType.R6,Enum.HumanoidRigType.R15} do
    for _,class in {"knight","dwarf","mage"} do review(rig,class) end
end
report.pass=true
print("HERO_MELEE_FEEL_NATIVE "..game.HttpService:JSONEncode(report))
