-- Additive weight transfer in character space. The held weapon keeps its
-- authored hand socket. Locomotion owns the legs whenever the actor is moving.
local shared = game:GetService("ReplicatedStorage").Shared
local Config = require(shared.K0Config)
local Presentation = require(shared.SkillPresentation)
local WeightShift = {}

local function stroke(pitch, twist, roll, compression, step, counterArm)
    return {coil = Vector3.new(pitch, twist, roll), compression = compression,
        step = step, counterArm = counterArm or 0}
end

local basics = {
    knight = {stroke(6, -8, -6, 15, .14), stroke(-8, 7, 7, 24, -.16), stroke(4, -5, -9, 19, .22)},
    dwarf = {stroke(14, -10, -9, 25, .16, 27), stroke(-4, 19, 11, 20, -.22, -32),
        stroke(11, -23, -12, 28, .27, 38)},
}
local skills = {
    slash = stroke(8,-14,-7,16,.18), cross = stroke(4,-15,-9,19,.21),
    sweep = stroke(8,-22,-10,22,.24,25), spin = stroke(8,-18,-8,25,.18),
    counter = stroke(13,18,7,24,-.17), chop = stroke(17,-14,-10,26,.19,30),
    thrust = stroke(6,-14,-5,22,.22), shield = stroke(12,16,7,27,-.20),
    throw = stroke(-7,-24,-10,18,.24,35), slam = stroke(19,-9,-8,30,.18,32),
    shoot = stroke(4,8,3,13,-.10), mortar = stroke(12,10,5,26,-.16),
    lob = stroke(-6,-18,-8,20,.20,28), challenge = stroke(10,12,6,23,-.14),
}
-- LoT's sword/lance lead with the hips, its shield drives the arm first,
-- and its axe chop has a late, low load followed by a longer catch.
local loadPeaks = {
    [skills.thrust] = .39, [skills.shield] = .55, [skills.chop] = .60,
    [skills.throw] = .61, [skills.slam] = .62, [skills.challenge] = .60,
    [basics.knight[1]] = .40, [basics.knight[2]] = .46, [basics.knight[3]] = .51,
    [basics.dwarf[1]] = .46, [basics.dwarf[2]] = .58, [basics.dwarf[3]] = .62,
}
local catchPeaks = {
    [skills.thrust] = .22, [skills.shield] = .24, [skills.chop] = .40,
    [skills.throw] = .43, [skills.slam] = .45,
    [basics.knight[1]] = .24, [basics.knight[2]] = .30, [basics.knight[3]] = .36,
    [basics.dwarf[1]] = .30, [basics.dwarf[2]] = .39, [basics.dwarf[3]] = .46,
}
-- The weapon arm, shield/free arm and sternum have separate lead poses.
-- A shoulder charge stays low; a rally raises the weapon above the group.
local function lead(right, left, chest)
    return {right = right, left = left, chest = chest}
end
local v = Vector3.new
local highStandard = lead(v(46,12,-20), v(24,-16,25), v(-12,-10,-5))
local shieldWall = lead(v(-26,12,-14), v(34,-27,7), v(17,10,-12))
local shoulderDrive = lead(v(-16,18,-12), v(-12,-14,25), v(20,12,-14))
local lowBlade = lead(v(-28,17,-17), v(14,-9,20), v(10,-16,8))
local axeWedge = lead(v(28,15,-16), v(34,-28,21), v(-12,-11,6))
local lowAxe = lead(v(-24,-22,15), v(30,20,-21), v(18,13,-8))
local plantedGun = lead(v(12,-9,-7), v(27,-7,12), v(15,5,-8))
local sightLine = lead(v(-10,8,-7), v(18,-22,13), v(3,12,9))
local overheadAxe = lead(v(25,-8,-12), v(-12,19,19), v(-10,11,6))
local shieldBreaker = "knight.steel_knight.shield_breaker"
local shieldVerdict = "knight.paladin.shield_verdict"
local armorSplitter = "dwarf.iron_axe.armor_splitter"
local leads = {
    [shieldBreaker] = lead(v(-26,18,-15), v(32,-20,18), v(18,-8,-12)),
    [shieldVerdict] = lead(v(-12,7,-8), v(41,-10,8), v(5,-4,-3)),
    [armorSplitter] = lead(v(35,-5,-6), v(-16,18,19), v(-17,5,3)),
    ["dwarf.iron_axe.crag_cleave"] = axeWedge,
    ["dwarf.iron_axe.mountain_strike"] = overheadAxe,
    ["dwarf.iron_axe.stonebound_leap"] = axeWedge,
    ["knight.steel_knight.unyielding_front"] = shieldWall,
    ["knight.steel_knight.breaker_charge"] = shoulderDrive,
    ["knight.steel_knight.rallying_slash"] = highStandard,
    ["knight.steel_knight.sweeping_break"] = lowBlade,
    ["knight.steel_knight.guardian_counter"] = shieldWall,
    ["knight.paladin.oath_of_dawn"] = highStandard,
    ["knight.paladin.valiant_advance"] = shieldWall,
    ["knight.paladin.radiant_charge"] = shoulderDrive,
    ["knight.paladin.oath_challenge"] = highStandard,
    ["knight.paladin.dawn_spiral"] = lowBlade,
    ["dwarf.iron_axe.iron_shoulder"] = shoulderDrive,
    ["dwarf.iron_axe.mountain_collapse"] = axeWedge,
    ["dwarf.iron_axe.shatter_blow"] = axeWedge,
    ["dwarf.iron_axe.tremor_guard"] = lowAxe,
    ["dwarf.iron_axe.mountain_sweep"] = lowAxe,
    ["dwarf.gunner.siege_barrage"] = plantedGun,
    ["dwarf.gunner.field_mortar"] = plantedGun,
    ["dwarf.gunner.blast_step"] = shoulderDrive,
    ["dwarf.gunner.piercing_round"] = sightLine,
    ["dwarf.gunner.scatter_shot"] = lowAxe,
}
local byId = {}
for classId in basics do
    for _, skill in Config.Skills[classId] do
        local kind = skill.id == "knight.common.provoke" and "challenge" or Presentation.get(skill).motion
        byId[skill.id] = {definition = skill, stroke = assert(skills[kind]), classId = classId}
    end
end

local function smooth(x)
    x = math.clamp(x, 0, 1)
    return x*x*(3-2*x)
end

local function angles(x,y,z)
    return CFrame.Angles(math.rad(x),math.rad(y),math.rad(z))
end

local function accent(phase, peak, ending)
    return smooth(phase/peak) * (1-smooth((phase-peak)/(ending-peak)))
end

-- The support arm and trunk trail the striking side. These accents die
-- before the next contact and do not touch the weapon socket or physics root.
local function followThrough(pose, classId, d, style, phase, since, index)
    local side = index%2==0 and 1 or -1
    local pulses = d.pulses or 1
    local last = index==pulses
    local span = last and d.active-(d.hitDelay or 0)-(pulses-1)*(d.interval or 0)+d.recovery or d.interval
    local cycle = since/span
    local brace = accent(phase,.54,.94)
    local turn = accent(cycle-.04,.27,.91)
    local trail = accent(cycle-.14,.33,.85)
    local cover = d.partyShield or d.requiresShield or style==skills.counter or style==skills.shield
    local arm, bank, bend
    if classId=="knight" then
        if style==skills.challenge or d.taunt then
            -- Raise the shield like a standard, then lower it after the call.
            arm = Vector3.new(19*brace+16*trail,-7*brace,13*turn)
            bank = Vector3.new(-7*brace+6*turn,8*turn,0)
            bend = 7*turn
        elseif cover then
            -- Take the impact on the front leg. Bring cover back over the chest
            -- before the sword lowers, especially when guarding allies.
            local guard = d.partyShield and 30 or 19
            arm = Vector3.new(13*brace+guard*trail,-12*trail,-9*brace+10*turn)
            bank = Vector3.new(8*brace-7*turn,-8*brace+7*turn,4*turn)
            bend = (d.move and 17 or 11)*turn
            pose.leftElbow = (pose.leftElbow or CFrame.identity)*angles(17*trail,0,0)
        elseif style==skills.thrust then
            arm = Vector3.new(-14*brace+21*trail,9*turn,13*brace)
            bank = Vector3.new(-5*brace+9*turn,10*brace,-5*turn)
            bend = 13*turn
        else
            -- Open the shield opposite the stroke. Reverse that counterweight
            -- on a returning cut, while a sustained turn keeps the same bank.
            if style==skills.spin or style==skills.sweep then side=1 end
            local arc = style==skills.spin and 16 or 10
            arm = Vector3.new(9*brace+11*trail,side*14*turn,side*(17*brace-12*trail))
            bank = Vector3.new(5*turn,side*arc*(turn-brace),side*6*turn)
            bend = 9*turn
        end
    elseif style==skills.throw then
        -- Reach with the free hand before throwing. Leave the catch itself clear.
        arm = Vector3.new(18*brace-12*trail,-13*brace,15*turn)
        bank = Vector3.new(-5*brace+6*turn,-9*brace+8*turn,-4*turn)
        bend = 11*turn
    elseif style==skills.sweep then
        arm = Vector3.new(5*brace,19*turn,-17*brace+10*trail)
        bank = Vector3.new(9*brace,-11*brace+13*turn,7*trail)
        bend = 14*turn
    else
        -- A planted blow sinks lower than a shoulder check or short hook.
        local heavy = style==skills.slam or (d.posture or 0)>=30
        arm = Vector3.new(15*brace-10*trail,8*turn,-16*brace+14*trail)
        bank = Vector3.new(-6*brace+(heavy and 10 or 5)*turn,6*turn,5*brace)
        bend = (heavy and 17 or 9)*turn
    end
    pose.left = angles(arm.X,arm.Y,arm.Z)*(pose.left or CFrame.identity)
    pose.torso = pose.torso*angles(bank.X,bank.Y,bank.Z)
    if classId=="knight" and d.partyShield and phase<1 then
        -- Stacking counter, guard and torso rotations can put the shield
        -- behind the head. Keep cover facing forward as the chest turns.
        local ready = smooth(phase/.32)*(1-smooth((phase-.68)/.32))
        pose.torso = pose.torso:Lerp(CFrame.new(pose.torso.Position)*angles(9,-5,0),ready*.48)
        local front = pose.torso.Rotation:Inverse()*angles(0,-54,0)*angles(80,0,0)
        pose.left = pose.left:Lerp(front,ready)
        pose.leftElbow = (pose.leftElbow or CFrame.identity):Lerp(angles(13,0,0),ready)
    end
    pose.neck = pose.neck*angles(-bank.X*.55,-bank.Y*.65,-bank.Z*.45)
    pose.leftHip = pose.leftHip*angles(-bend*.65,0,0)
    pose.leftKnee = pose.leftKnee*angles(bend,0,0)
end

-- Only a stationary basic attack owns the feet. Step before the edge arrives,
-- hold the stance through contact and bring the lead foot back in recovery.
function WeightShift.plant(classId, combo, age)
    local profile = Config.BasicAttackProfiles[classId]
    local d = profile and profile.attacks[combo]
    if not d or classId == "elf" then return nil end
    local hit = d.windup + (d.hitDelay or 0)
    local lift = smooth((age/hit-.12)/.68)
    local recover = smooth((age-hit-d.active*.45)/(d.active*.55+d.recovery-(d.hitDelay or 0)))
    local plant = lift*(1-recover)
    local drive = smooth((age/hit-.52)/.56)
    local heavy = classId == "dwarf" or combo == 3
    return {
        stance = plant,
        lift = .1*(math.sin(math.pi*lift)+math.sin(math.pi*recover)),
        advance = (heavy and .18 or .14)*plant*drive,
        drop = (heavy and .165 or .135)*plant*plant,
        reach = (heavy and .59 or .5)*plant,
    }
end

-- Solve in the sagittal plane using the avatar's own thigh/shin lengths.
-- A negative knee pitch folds the shin back. Counter-rotate the ankle so
-- that the sole stays level while the pelvis shifts over the front foot.
function WeightShift.leg(plant, left, upper, lower)
    local lateral = (left and -.18 or .16)*plant.stance
    local forward = (left and plant.reach or -.12*plant.stance)-plant.advance
    local depth = upper+lower-plant.drop-(left and plant.lift or 0)
    local length = math.sqrt(depth*depth+lateral*lateral+forward*forward)
    local function angle(cosine)
        return math.acos(math.clamp(cosine,-1,1))
    end
    local bend = angle((length*length-upper*upper-lower*lower)/(2*upper*lower))
    local pitch = math.atan2(forward,math.sqrt(depth*depth+lateral*lateral))
        + math.atan2(lower*math.sin(bend),upper+lower*math.cos(bend))
    local hip = CFrame.Angles(0,0,math.atan2(lateral,depth))*CFrame.Angles(pitch,0,0)
    local knee = CFrame.Angles(-bend,0,0)
    return hip, knee, (hip*knee):Inverse()
end

function WeightShift.apply(pose, classId, skillId, combo, age)
    if not basics[classId] then return end
    local d, style
    if skillId then
        local row = byId[skillId]
        if not row or row.classId ~= classId then return end
        d, style = row.definition, row.stroke
    else
        combo = math.clamp(combo or 1, 1, 3)
        d, style = Config.BasicAttackProfiles[classId].attacks[combo], basics[classId][combo]
    end
    local contact = d.windup + (d.hitDelay or 0)
    -- The hips initiate the stroke. The chest catches up, the off hand
    -- balances the weapon, and the planted leg absorbs its momentum.
    local phase = age / contact
    local peak = loadPeaks[style] or .48
    local load = accent(phase,peak,.97)
    local shoulder = accent(phase,math.min(.76,peak+.13),1)
    local since = age-contact
    local pulses = d.pulses or 1
    local index = 0
    if pulses > 1 and since >= 0 then
        index = math.min(pulses-1, math.floor(since/d.interval))
        since -= index*d.interval
        if index < pulses-1 then
            local cycle = since/d.interval
            load = .56*accent(cycle-.28,.35,.72)
            shoulder = .56*accent(cycle-.28,.44,.72)
        end
    end
    local follow = d.active - (pulses-1)*(d.interval or 0)
    local brakeTime = math.min(follow + d.recovery*.35, d.interval or .32)
    local brake = accent(since/brakeTime,catchPeaks[style] or .32,1)
    -- Drive forward out of a ram, sit back into a shot, and compress
    -- downward on an axe landing. Each offset starts after contact.
    local drive = skillId and d.move and math.clamp(d.move / 6, -1, 1) or 0
    local landing = skillId and classId == "dwarf" and style == skills.slam and .12 or 0
    local transfer = load - .68*brake
    local coil = style.coil * (shoulder - .68*brake)
    local shift = style.step * transfer
    local crouch = style.compression * (load+.85*brake)
    local center = Vector3.new(shift, -.006*crouch, .09*load-(.14+.15*drive)*brake)
    center -= Vector3.yAxis * (landing*brake)
    if skillId == shieldBreaker then
        center -= Vector3.zAxis * (.14*brake)
    elseif skillId == armorSplitter then
        center -= Vector3.yAxis * (.13*brake)
    end
    local chest = coil
    if not skillId and combo == 1 then
        -- Both openers already accelerate rapidly out of the high guard.
        chest *= .48
        center *= .48
    elseif not skillId and classId == "knight" and combo == 3 then
        -- Keep the finishing edge level as the hips pivot under it.
        chest = Vector3.new(0,coil.Y*.24,0)
        center = Vector3.new(shift*.32,0,0)
    end
    if not skillId and classId == "knight" and combo ~= 3 then
        -- The source cuts pass through an identical contact pose. Lean
        -- over the falling blade and lift the shield on the rising cut.
        local cross = accent((age-contact*.62)/(contact*.38),1,2.1)
        local rising = combo == 2
        chest += Vector3.new(rising and 4 or -3, 2.5, rising and 4 or -3)*cross
        pose.left = angles((rising and 14 or -7)*cross,0,0)*pose.left
    end
    pose.torso = CFrame.new(center) * angles(chest.X,chest.Y,chest.Z) * (pose.torso or CFrame.identity)
    pose.neck = (pose.neck or CFrame.identity) * angles(-coil.X*.5,-coil.Y*.62,-coil.Z*.5)
    -- Meet the momentum on the other leg. The mirrored rising/backhand
    -- strokes start and finish on opposite feet from the opening strike.
    local plant = (style.step < 0 and -1 or 1) * (.50*load-.85*brake)
    local rightBend = crouch*.84 + style.compression*.32*plant
    local leftBend = crouch*.84 - style.compression*.32*plant
    pose.rightHip = (pose.rightHip or CFrame.identity) * angles(-rightBend*.73,0,-shift*32)
    pose.leftHip = (pose.leftHip or CFrame.identity) * angles(-leftBend*.73,0,shift*23)
    pose.rightKnee = (pose.rightKnee or CFrame.identity) * angles(rightBend,0,0)
    pose.leftKnee = (pose.leftKnee or CFrame.identity) * angles(leftBend,0,0)
    local leadPose = leads[skillId]
    if leadPose then
        -- Draw back a second time for a repeated strike, and let the weapon
        -- pull the shoulders through after contact. Keep the early, authored
        -- silhouette for skills that share the same shield or axe base clip.
        local armLoad = phase < 1 and accent(phase,.48,.97) or shoulder
        local armWeight = armLoad-.36*brake
        local r, l, c = leadPose.right*armWeight, leadPose.left*armWeight, leadPose.chest*transfer
        pose.right = angles(r.X,r.Y,r.Z) * pose.right
        pose.left = angles(l.X,l.Y,l.Z) * pose.left
        pose.torso = pose.torso * angles(c.X,c.Y,c.Z)
    end
    if classId == "knight" and not skillId then
        pose.left = (pose.left or CFrame.identity) * angles(14*shoulder,0,9*transfer)
        pose.leftElbow = (pose.leftElbow or CFrame.identity) * angles(16*load-6*brake,0,0)
    elseif classId == "dwarf" and style.counterArm ~= 0 then
        pose.left = (pose.left or CFrame.identity) * angles(9*shoulder,0,style.counterArm*transfer)
        pose.leftElbow = (pose.leftElbow or CFrame.identity) * angles(14*load-8*brake,0,0)
    end
    if skillId then followThrough(pose,classId,d,style,phase,since,index+1) end
end
return WeightShift
