-- One clock for the motion and its weapon-local charge. Profiles are selected
-- once, never by target count or by whether a mark will actually be consumed.
local shared = game.ReplicatedStorage.Shared
local Config = require(shared.K0Config)
local Presentation = require(shared.SkillPresentation)
local Bomb = require(script.Parent.BombVisual)
local Preparation = {byId = {}, mortarFlight = .24}
local v = Vector3.new

-- Chest pitch, wind across the planted foot, bank, and support-arm gesture.
-- The pose eases out before the authored grip reaches its launch frame.
local function pose(chest, arm, peak)
    return {chest=chest, arm=arm, peak=peak or .57}
end
local brace = pose(v(6,-3,2),nil,.45)
local rally = pose(v(-9,5,-3),v(13,-5,9),.68)
local coil = pose(v(3,-13,5),v(-5,7,11))
local sweep = pose(v(5,10,-6),v(7,-5,9))
local drive = pose(v(-5,6,3),v(-8,4,-7),.64)
local heave = pose(v(-8,-4,5),v(12,9,-10),.66)
local ground = pose(v(8,6,-5),v(-9,-8,12),.46)
local aim = pose(v(4,-4,-3),nil,.4)
local volley = pose(v(2,7,8),nil,.63)
local snap = pose(v(-3,6,-4),nil,.38)
local sky = pose(v(-8,-4,-4),nil,.65)
local plant = pose(v(8,-4,5),nil,.62)
local ward = pose(v(-5,5,-4),v(10,15,-19),.52)
local drawIn = pose(v(7,-9,3),v(-15,-18,14),.68)
local kindle = pose(v(-5,6,4),v(14,-10,14),.6)
local freeze = pose(v(4,-6,-4),v(-12,10,-15),.56)
local surge = pose(v(-3,9,-6),v(3,19,12),.62)
local channel = pose(v(4,5,3),v(8,-12,-6),.44)

local function pattern(class,d,motion,effect)
    if class=="knight" then
        if d.id=="knight.paladin.oath_of_dawn" then return "DawnCrown",5,brace end
        if d.id=="knight.paladin.dawn_burst" then return "DawnCrown",5,brace end
        if motion=="spin" then return "TurningEdge",5,coil end
        if motion=="cross" then return "CrossGuard",4,sweep end
        if motion=="thrust" then return "SwordPoint",2,drive end
        if d.taunt or effect=="taunt" then return "Challenge",4,rally end
        if d.partyShield then return "Shelter",4,brace end
        if motion=="shield" then return d.move and "Ram" or "ShieldBrace",4,brace end
        if motion=="counter" then return "CrossGuard",4,brace end
        if motion=="chop" then return "Downstroke",3,heave end
        return "DrawnEdge",3,sweep
    elseif d.branch=="gunner" then
        if motion=="lob" then return d.detonate and "RollFuse" or "FuseCurl",3,d.detonate and plant or sky end
        if d.form=="cone" then return "FanDraw",5,volley end
        if motion=="mortar" then return "MortarBrace",3,plant end
        return "BoreBrackets",2,d.pulses>1 and snap or aim
    elseif class=="dwarf" then
        if motion=="throw" then return d.returning and "ReturnCoil" or "AxeCoil",4,coil end
        if motion=="shield" then return "Ram",4,brace end
        if motion=="sweep" then return "LowEdge",3,sweep end
        if motion=="slam" then return "RisingGrit",5,ground end
        return "Downstroke",3,heave
    elseif class=="elf" then
        if d.form=="cone" or d.effect=="multi" then return "FanDraw",5,volley end
        if effect=="vine" and d.form=="ground" then return "RootDraw",4,plant end
        if effect=="lightning" then return "GatheringFork",4,d.form=="ground" and sky or snap end
        if d.form=="ground" then return "HighDraw",3,sky end
        if d.crosscut then return "CrossGuard",4,volley end
        if (d.pulses or d.shotCount or 1)>1 then return "QuickDraw",3,snap end
        if d.shield then return "Shelter",4,aim end
        if d.form=="line" then return "PiercingDraw",3,aim end
        if d.branch=="magic_archer" then return "LeafDraw",4,d.move and snap or aim end
        return "SightDraw",2,d.move and snap or aim
    end
    if motion=="ward" then return "WardPetals",6,ward end
    if effect=="gravity" then return "GravityWell",6,drawIn end
    if effect=="arcane" then return "ArcaneSpindle",4,channel end
    if effect=="wind" then return "Wind",0,surge end -- WindLanceVisual owns its spiral.
    if effect=="lightning" then return "GatheringFork",4,channel end
    if effect=="hail" or effect=="ash" then return "FallingShards",5,sky end
    if effect=="earth" or effect=="lava" then return "RisingGrit",5,ground end
    if effect=="frost" then return "CrystalTips",6,d.form=="ground" and drawIn or freeze end
    if effect=="fire" then return "EmberCurl",6,d.form=="line" and channel or kindle end
    return "WaterCurl",6,surge
end

for class,list in Config.Skills do
    for _,d in list do
        local profile = Presentation.get(d)
        local style,count,gesture = pattern(class,d,profile.motion,profile.effect)
        local bomb = Bomb.get(d.id)
        local flight = bomb and bomb.flight or profile.motion=="mortar" and d.form=="ground" and Preparation.mortarFlight or 0
        local duration = d.windup+(d.hitDelay or 0)-flight
        local strength = d.ultimate and 1.35 or math.clamp(duration/.38,.42,1)
        Preparation.byId[d.id] = {
            style=style, count=count, motion=profile.motion,
            duration=duration, gesture=gesture, strength=strength,
            scale=d.ultimate and 1.38 or duration>=.55 and 1.16 or 1,
        }
    end
end

local function smooth(t)
    t=math.clamp(t,0,1)
    return t*t*(3-2*t)
end
local function turn(angles,amount)
    local a = angles * math.rad(amount)
    return CFrame.Angles(a.X,a.Y,a.Z)
end

function Preparation.pose(plan,age,torso,left)
    if age<=0 or age>=plan.duration then return torso,left end
    local u = age/plan.duration
    local g = plan.gesture
    local weight = plan.strength*smooth(u/g.peak)*(1-smooth((u-g.peak)/(1-g.peak)))
    if g.arm and left then left=turn(g.arm,weight)*left end
    return turn(g.chest,weight)*(torso or CFrame.identity),left
end

function Preparation.socket(character,motion,id)
    -- These two projectiles leave the guiding hand rather than the staff.
    if id=="mage.cryo.ice_shard" or id=="mage.pyro.stone_lance" then
        local hand=character:FindFirstChild("LeftHand") or character:FindFirstChild("Left Arm")
        if hand and hand:IsA("BasePart") then return hand end
    end
    if motion=="shield" or motion=="counter" then
        local shield=character:FindFirstChild("ShieldGrip",true)
        if shield and shield:IsA("BasePart") then return shield end
    elseif motion=="draw" or motion=="rain" then
        local arrow=character:FindFirstChild("NockedArrow",true)
        if arrow and arrow:IsA("BasePart") then return arrow end
    end
    local prop=character:FindFirstChild("BranchSkillProp")
    local tip=prop and (prop:FindFirstChild("BombFuseEmber") or prop:FindFirstChild("SkillMuzzle",true))
        or character:FindFirstChild("WeaponTip",true)
    return tip and (tip:IsA("Attachment") or tip:IsA("BasePart")) and tip or nil
end

return Preparation
