-- Angles are additive in the existing bow/staff rig channels. Bow nock,
-- string length and the staff grip come from their original authored clips.
local Presentation = require(game.ReplicatedStorage.Shared.SkillPresentation)
local FinalBeat = require(script.Parent.SkillFinalBeat)
local Poses = {}
local v = Vector3.new

local function smooth(x)
    x = math.clamp(x,0,1)
    return x*x*(3-2*x)
end

local function add(pose, joint, offset)
    local value = (pose.angles[joint] or Vector3.zero) + offset
    pose.angles[joint] = value
    pose[joint] = CFrame.Angles(math.rad(value.X),math.rad(value.Y),math.rad(value.Z))
end

-- Shoulder line, bow cant, planted knee bend and draw-elbow follow-through.
local function stance(chest, cant, bend, elbow)
    return {chest=chest, cant=cant, bend=bend, elbow=elbow}
end
local bow = {
    field=stance(v(7,-15,-7), -12, 15, 22),
    sight=stance(v(9,-23,-10), -5, 24, 14),
    pin=stance(v(12,-16,3), 8, 27, 10),
    markBreaker=stance(v(12,-28,-5), -10, 30, 24),
    pierce=stance(v(14,-31,-3), -2, 28, 31),
    elementalPierce=stance(v(9,-25,13), 23, 24, 35),
    heavy=stance(v(15,-32,-13), -17, 31, 34),
    snap=stance(v(5,14,9), 20, 15, 23),
    spark=stance(v(6,16,-8), 21, 19, 30),
    echo=stance(v(2,22,-10), 27, 18, 28),
    crossfire=stance(v(9,-8,8), 12, 24, 26),
    fan=stance(v(10,-20,15), 39, 22, 32),
    fanBreak=stance(v(18,-28,12), 29, 28, 38),
    piercingVolley=stance(v(12,-33,-7), 8, 28, 26),
    rootingFan=stance(v(14,-12,18), 25, 28, 27),
    broadside=stance(v(16,-33,18), 47, 32, 39),
    retreat=stance(v(-15,20,9), 22, 29, 28),
    advance=stance(v(16,-12,-8), -20, 24, 19),
    glide=stance(v(14,-19,12), 32, 22, 25),
    sky=stance(v(-16,-12,-10), -23, 24, 32),
    arrowRain=stance(v(-22,-8,-6), -13, 26, 34),
    vineTrap=stance(v(11,17,-9), 19, 27, 19),
    vineBurst=stance(v(7,-24,12), 14, 29, 30),
    stormArrow=stance(v(-23,13,-8), -9, 26, 32),
    weave=stance(v(-6,24,-14), 25, 19, 28),
    bloom=stance(v(9,-12,16), 33, 25, 23),
    warden=stance(v(-3,16,-17), 18, 22, 24),
    canopy=stance(v(-24,20,-15), 34, 30, 38),
}
local function bowStance(d)
    if d.id=="elf.magic_archer.vine_trap" then return bow.vineTrap end
    if d.id=="elf.magic_archer.vine_burst" then return bow.vineBurst end
    if d.id=="elf.magic_archer.storm_arrow" then return bow.stormArrow end
    if d.id=="elf.marksman.arrow_rain" then return bow.arrowRain end
    if d.form=="ground" then return d.ultimate and bow.canopy or bow.sky end
    if d.ultimate and d.form=="cone" then return bow.broadside end
    if d.id=="elf.magic_archer.gliding_shot" then return bow.glide end
    local step = d.move or d.pulseMove
    if step then return step<0 and bow.retreat or bow.advance end
    if d.id=="elf.marksman.fan_break" then return bow.fanBreak end
    if d.id=="elf.marksman.piercing_volley" then return bow.piercingVolley end
    if d.id=="elf.magic_archer.rooting_fan" then return bow.rootingFan end
    if d.form=="cone" or d.effect=="multi" then return bow.fan end
    if d.crosscut then return bow.crossfire end
    if d.id=="elf.magic_archer.echo_arrows" then return bow.echo end
    if d.id=="elf.magic_archer.spark_volley" then return bow.spark end
    if d.effect=="rapid" or (d.pulses or 1)>1 then return bow.snap end
    if d.id=="elf.marksman.heavy_draw" then return bow.heavy end
    if d.id=="elf.marksman.mark_breaker" then return bow.markBreaker end
    if d.id=="elf_pinning_shot" then return bow.pin end
    if d.id=="elf.magic_archer.elemental_pierce" then return bow.elementalPierce end
    if d.id=="elf.magic_archer.warden_arrow" then return bow.warden end
    if d.id=="elf.magic_archer.bloom_shot" then return bow.bloom end
    if d.form=="line" then return bow.pierce end
    if d.branch=="magic_archer" then return bow.weave end
    return d.id and bow.sight or bow.field
end

-- Geometry takes precedence over a mark on high shots. Vines use their
-- own low planting and detonation gestures.
function Poses.isHighShot(d)
    return d.form=="ground" and d.id~="elf.magic_archer.vine_trap" and d.id~="elf.magic_archer.vine_burst"
end

-- The bow shoulder stays on the release line. The draw arm can now follow
-- a wide fan, a tight sighted shot, or a high lob past the first recoil.
local function bowFollow(pose,d,s,load,since,betweenShots,pulse,settle)
    if not d.id then return end
    local fan=d.form=="cone" or d.effect=="multi"
    local high=Poses.isHighShot(d)
    local steady=d.effect=="aimed" or s==bow.sight or s==bow.heavy or d.form=="line"
    if d.id=="elf.marksman.hunter_s_focus" then
        -- A guarded draw pulls the elbow in instead of leaning into the mark.
        add(pose,"torso",v(-9,16,6)*load)
        add(pose,"left",v(12,-9,-14)*load)
    elseif high then
        add(pose,"neck",v(-9,0,4)*load)
        add(pose,"left",v(12,-4,5)*load)
    elseif fan then
        add(pose,"torso",v(3,-8,7)*load)
    elseif steady then
        add(pose,"neck",v(6,8,-4)*load)
    end
    -- No post-shot gesture while the server is still holding the nock.
    if not since then return end
    local span=betweenShots and (d.interval or d.shotInterval) or math.min(.34,d.recovery)
    local u=since/span
    local catch=smooth((u-.10)/.26)*(1-smooth((u-.36)/.64))*settle
    local hand=betweenShots and .45*catch or catch
    local side=pulse and pulse%2==0 and -1 or 1
    if high then
        -- Keep the forward arm raised between arrows, drop only the empty hand.
        local sweep=d.branch=="magic_archer" and side*21 or 7
        add(pose,"right",v(-31,12,sweep)*hand)
        add(pose,"elbow",v(-19*hand,0,0))
        add(pose,"neck",v(-7,0,0)*catch)
    elseif fan then
        add(pose,"right",v(-9,23,21)*hand)
        add(pose,"torso",v(-4,10,-7)*hand)
        add(pose,"leftKnee",v(12*hand,0,0))
    elseif d.pulseMove or d.move then
        local back=(d.pulseMove or d.move)<0
        add(pose,"torso",v(back and -9 or 7,side*6,side*5)*catch)
        add(pose,back and "rightKnee" or "leftKnee",v(13*catch,0,0))
    elseif steady then
        add(pose,"right",v(4,-17,-14)*hand)
        add(pose,"elbow",v(16*hand,0,0))
    else
        local roll=d.branch=="magic_archer" and 19 or 8
        add(pose,"right",v(-17,9,roll)*hand)
        add(pose,"torso",v(3,side*7,-4)*catch)
    end
end

function Poses.bow(pose,d,age,since,betweenShots,pulse)
    local s = bowStance(d)
    local phase = age/d.windup
    -- LoT Archer reaches first, then rolls the shoulders into the draw.
    -- Leave the quiver pickup free and build the draw around its anchor.
    local reach = d.id and 0 or .26
    local peak = (s == bow.snap or s == bow.spark) and .44 or .64
    local load = smooth((phase-reach)/(peak-reach))*(1-smooth((phase-peak)/(1-peak)))
    if d.id=="elf.marksman.heavy_draw" then
        load = smooth(phase/.42)*(1-.6*smooth((phase-.48)/.52))
        load *= 1-smooth((age-d.windup)/.09)
    end
    local support = smooth(phase/.64)*(1-smooth((age-d.windup-d.active)/d.recovery))
    if s == bow.vineTrap and since then
        support *= 1-smooth(since/.32)
    end
    local recoil, redraw = 0,0
    if since then
        local recoilTime = s == bow.heavy and .29 or s == bow.sky and .26
            or (s == bow.snap or s == bow.spark) and .15 or s == bow.pin and .13 or .22
        local span = math.min(recoilTime, d.interval or d.shotInterval or recoilTime)
        recoil = smooth(since/(span*.23))*(1-smooth((since/span-.23)/.77))
        if betweenShots then
            local cycle = since/(d.interval or d.shotInterval)
            redraw = smooth((cycle-.24)/.32)*(1-smooth((cycle-.56)/.44))
        end
    end
    local settle = 1-smooth((age-d.windup-d.active)/d.recovery)
    local anchor = smooth((phase-.62)/.38) * settle
    local coil = load+.44*redraw
    recoil *= settle
    -- The bow hand stays on the sight line while the release elbow travels
    -- behind the cheek. Rotation about the arrow axis changes cant, not aim.
    local releaseLift = s == bow.sky and -9 or s == bow.canopy and -13 or s == bow.heavy and 5 or 0
    add(pose,"torso",s.chest*(coil-.36*recoil)+v(releaseLift*recoil,0,0))
    add(pose,"neck",s.chest*(-.58*coil+.18*recoil))
    add(pose,"left",v(-12*coil+4*recoil,4*coil,s.cant*.45*coil))
    add(pose,"right",v(13*coil-9*recoil,-15*coil+s.elbow*recoil,12*coil+9*recoil))
    add(pose,"elbow",v(-12*coil+18*recoil,0,0))
    add(pose,"weapon",v(0,0,s.cant*(.70*coil+.30*support-.20*recoil)))
    -- The rear leg sets the full draw. The bow-side leg takes the weight
    -- after a release, with only a small reset between volley arrows.
    local knees = s.bend*(.6*support+.4*coil)
    local rearBend = knees + s.bend*(.26*anchor+.18*redraw-.22*recoil)
    local frontBend = knees*.65 + s.bend*.65*recoil
    add(pose,"rightHip",v(-.65*rearBend,0,6*support))
    add(pose,"leftHip",v(-.56*frontBend,0,-7*support))
    add(pose,"rightKnee",v(rearBend,0,0))
    add(pose,"leftKnee",v(frontBend,0,0))
    if s == bow.heavy then
        -- Hold the rear heel under the draw, then let the elbow snap past it.
        add(pose,"rightHip",v(-12,0,8)*load)
        add(pose,"rightKnee",v(18,0,0)*load)
        add(pose,"right",v(-5,17,-12)*recoil)
        add(pose,"elbow",v(22,0,0)*recoil)
        add(pose,"leftKnee",v(16,0,0)*recoil)
    end
    if s == bow.crossfire and since then
        -- Transfer to the other foot as the confirmed aim changes lanes.
        local second = pulse == 2
        local plant = recoil*(second and 1 or .7)
        add(pose,"torso",v(4,d.crosscutAngle,8)*redraw+v(5,second and 11 or -8,second and -9 or 6)*plant)
        add(pose,"weapon",v(0,0,-22*redraw+(second and -19 or 8)*plant))
        add(pose,second and "rightKnee" or "leftKnee",v(19*plant+11*redraw,0,0))
        add(pose,"elbow",v(16*plant,0,0))
    end
    if s == bow.heavy and since then
        local settle = smooth(since/.08)*(1-smooth((since-.08)/.15))
        add(pose,"right",v(3,12,11)*settle)
        add(pose,"neck",v(-4,-6,2)*settle)
        add(pose,"leftKnee",v(10,0,0)*settle)
    end
    if d.id=="elf.marksman.piercing_line" then
        -- Track the line with the bow shoulder and recover the draw elbow straight back.
        local sight = smooth(phase/.5)*(1-smooth((phase-.9)/.1))
        local settleBow = since and smooth((since-.055)/.075)*(1-smooth((since-.13)/.17)) or 0
        add(pose,"neck",v(9,10,-7)*sight)
        add(pose,"right",v(-8,-24,-12)*recoil)
        add(pose,"elbow",v(27*recoil-18*settleBow,0,0))
        add(pose,"torso",v(-5,7,-4)*settleBow)
        add(pose,"leftHip",v(-12,0,-5)*recoil)
        add(pose,"leftKnee",v(24,0,0)*recoil)
    end
    if s == bow.fanBreak then
        -- Keep the bow on aim as the draw shoulder and elbow open into the fan.
        local plant = since and smooth(since/.052)*(1-smooth((since-.052)/.14)) or 0
        add(pose,"torso",v(4,-10,8)*load+v(-9,13,-12)*recoil)
        add(pose,"rightKnee",v(14*load,0,0))
        add(pose,"leftHip",v(-13,0,-7)*plant)
        add(pose,"leftKnee",v(25*plant,0,0))
        add(pose,"right",v(-10,23,22)*recoil)
        add(pose,"elbow",v(19*recoil,0,0))
    end
    if s == bow.piercingVolley then
        -- Keep the bow upright and draw back along the sight line.
        add(pose,"neck",v(6,8,-5)*coil)
        add(pose,"right",v(-7,-16,-10)*recoil)
        add(pose,"elbow",v(20,0,0)*recoil)
        add(pose,"rightKnee",v(11,0,0)*recoil)
    end
    if s == bow.rootingFan then
        -- Pull the nock close before opening the hand low over the roots.
        local settle = since and smooth((since-.03)/.065)*(1-smooth((since-.095)/.17)) or 0
        add(pose,"torso",v(10,-4,6)*coil+v(17,8,-8)*settle)
        add(pose,"right",v(-11,24,-33)*recoil+v(17,0,-13)*settle)
        add(pose,"elbow",v(32*recoil,0,0))
        add(pose,"rightKnee",v(15*coil,0,0))
        add(pose,"leftKnee",v(18*recoil+14*settle,0,0))
    end
    if s == bow.markBreaker then
        -- Set the eye behind the nock and draw the hand back along the cheek.
        add(pose,"neck",v(9,-13,-4)*coil)
        add(pose,"rightKnee",v(14,0,0)*coil)
        add(pose,"right",v(-13,29,-23)*recoil)
        add(pose,"elbow",v(29,0,0)*recoil)
        local settle = since and smooth((since-.025)/.065)*(1-smooth((since-.09)/.16)) or 0
        add(pose,"torso",v(6,8,-7)*settle)
        add(pose,"leftKnee",v(21*recoil+11*settle,0,0))
    end
    if d.id=="elf.marksman.weakpoint_shot" then
        -- Set the eye behind the arrow, then pull the draw hand straight back.
        add(pose,"neck",v(8,6,-5)*load)
        add(pose,"right",v(-3,-13,6)*recoil)
        add(pose,"elbow",v(18,0,0)*recoil)
        add(pose,"rightKnee",v(11,0,0)*load)
    end
    if s == bow.warden then
        -- Keep sight through release, then fold the draw hand back into guard.
        local close = since and smooth((since-.026)/.10)*(1-smooth((since-.126)/.19)) or 0
        add(pose,"right",v(-8,-16,18)*recoil+v(-18,-22,22)*close)
        add(pose,"elbow",v(-14*recoil-41*close,0,0))
        add(pose,"torso",v(-9,11,-7)*close)
        add(pose,"leftKnee",v(15*recoil+9*close,0,0))
    end
    if s == bow.bloom then
        -- The bow stays on aim as the empty draw hand opens above the shoulder.
        add(pose,"right",v(8,-12,16)*load+v(21,12,-26)*recoil)
        add(pose,"elbow",v(-19,0,0)*load+v(23,0,0)*recoil)
        add(pose,"torso",v(-6,5,9)*recoil)
        add(pose,"leftKnee",v(13*recoil,0,0))
    end
    if d.id=="elf_retreating_shot" then
        -- Leave the bow on the sight line while the rear leg takes the step.
        add(pose,"torso",v(-11,-4,8)*load+v(12,6,-4)*recoil)
        add(pose,"rightHip",v(-14,0,-5)*recoil)
        add(pose,"rightKnee",v(20,0,0)*recoil)
        add(pose,"right",v(-6,18,11)*recoil)
    end
    if d.id=="elf.marksman.retreating_fire" then
        -- Keep the bow shoulder on target while the rear heel checks the step.
        add(pose,"rightHip",v(21,0,8)*load+v(-16,0,-4)*recoil)
        add(pose,"rightKnee",v(-16,0,0)*load+v(27,0,0)*recoil)
        add(pose,"leftKnee",v(13,0,0)*load)
        add(pose,"right",v(-7,17,13)*recoil)
        add(pose,"elbow",v(17,0,0)*recoil)
    end
    if s == bow.glide then
        -- Extend the trailing leg during the draw and catch the release on the lead foot.
        add(pose,"rightHip",v(24,0,8)*load)
        add(pose,"rightKnee",v(-17,0,0)*load)
        local plant = since and smooth((since-.025)/.065)*(1-smooth((since-.09)/.15)) or 0
        add(pose,"torso",v(4,-7,9)*load+v(13,5,-10)*plant)
        add(pose,"leftHip",v(-18,0,-5)*recoil+v(-11,0,-4)*plant)
        add(pose,"leftKnee",v(23*recoil+16*plant,0,0))
        add(pose,"right",v(-7,13,-8)*recoil)
        add(pose,"elbow",v(15*recoil,0,0))
    end
    if s==bow.echo and since and pulse then
        -- Bank the draw arm on the first two shots and plant on the third.
        local extension = (.50+.25*pulse)*recoil
        local bank = (pulse-2)*recoil
        add(pose,"right",v(-7,14,-15)*extension+v(5,0,16)*bank)
        add(pose,"elbow",v(17,0,0)*extension)
        add(pose,"torso",v(5,0,-11)*bank)
        add(pose,"leftKnee",v(pulse==3 and 22 or 9,0,0)*extension)
    end
    if s==bow.spark then
        -- Keep the bow hand steady while the draw arm snaps back on each pulse.
        local last = pulse == d.pulses and recoil or 0
        add(pose,"right",v(-7,16,-12)*recoil+v(8,-9,6)*redraw)
        add(pose,"elbow",v(18*recoil-14*redraw,0,0))
        add(pose,"weapon",v(0,0,(pulse==2 and -9 or 7)*recoil))
        add(pose,"leftKnee",v(19*last,0,0))
    end
    if d.id=="elf.marksman.precision_volley" then
        -- Keep the eye on the target through three small draw-hand recoveries.
        local finalRecoil = pulse == d.pulses and recoil or 0
        add(pose,"neck",v(6,9,-5)*(load + .35*redraw))
        add(pose,"right",v(-8,-14,-8)*recoil + v(7,11,0)*redraw)
        add(pose,"elbow",v(15*recoil - 13*redraw,0,0))
        add(pose,"leftKnee",v(17*finalRecoil,0,0))
    end
    if s==bow.vineTrap then
        -- Place the trap with one low shot, then bring the bow down.
        add(pose,"neck",v(12,-9,3)*load)
        add(pose,"right",v(14,-11,-16)*recoil)
        add(pose,"left",v(-15,7,12)*recoil)
        add(pose,"elbow",v(-15,0,0)*recoil)
        add(pose,"leftKnee",v(16,0,0)*recoil)
    end
    if s==bow.vineBurst then
        -- Keep the nock on target and open the draw hand as the roots spring up.
        add(pose,"right",v(-12,17,-23)*recoil)
        add(pose,"elbow",v(24*recoil,0,0))
        add(pose,"torso",v(-10,8,-5)*recoil)
        add(pose,"leftKnee",v(20*recoil,0,0))
    end
    if s==bow.arrowRain then
        -- Look up through the bow and draw again between each descending volley.
        local lastShot=pulse==d.pulses and recoil or 0
        add(pose,"neck",v(-16,-7,3)*(load+.65*redraw))
        add(pose,"left",v(-15,-3,9)*(load+redraw)+v(16,3,-7)*lastShot)
        add(pose,"right",v(-18,13,-17)*recoil)
        add(pose,"elbow",v(22*redraw-22*lastShot,0,0))
        add(pose,"leftKnee",v(20*lastShot+7*redraw,0,0))
    end
    if s==bow.stormArrow then
        -- Look up through the raised bow, then drop the empty hand below the anchor.
        add(pose,"neck",v(-19,9,0)*load+v(14,-4,0)*recoil)
        add(pose,"right",v(-27,12,-13)*recoil)
        add(pose,"elbow",v(-17*recoil,0,0))
        add(pose,"rightKnee",v(14*recoil,0,0))
    end
    bowFollow(pose,d,s,load,since,betweenShots,pulse,settle)
    local finish = since and FinalBeat.weight(d,pulse,since) or 0
    if finish>0 then
        if d.form=="ground" then
            -- The last lob ends with the empty hand dropping away from the bow.
            add(pose,"right",v(-14,12,-18)*finish)
            add(pose,"torso",v(9,0,-4)*finish)
        else
            -- On the final volley the elbow opens and the lead knee takes the weight.
            add(pose,"right",v(-8,21,13)*finish)
            add(pose,"elbow",v(13,0,0)*finish)
            add(pose,"leftKnee",v(12,0,0)*finish)
        end
    end
end

-- The staff hand traces the preparation arc, the guiding palm shapes the
-- spell at release. These silhouettes also work on single-segment R6 arms.
local function gesture(staff, palm, chest, openPalm, bend)
    return {staff=staff,palm=palm,chest=chest,openPalm=openPalm,bend=bend}
end
local spells = {
    strike=gesture(v(22,-29,-14),v(33,11,24),v(12,-24,-9),v(-16,-8,21),22),
    bolt=gesture(v(-12,16,-10),v(22,-20,12),v(5,14,-5),v(21,5,-14),13),
    manaBolt=gesture(v(-27,16,-13),v(25,-25,21),v(9,17,-8),v(22,3,-19),21),
    lance=gesture(v(-25,-21,10),v(39,7,22),v(9,-21,7),v(37,-10,-17),22),
    magmaSpear=gesture(v(-31,-12,13),v(23,22,28),v(19,-15,8),v(41,-13,-7),29),
    dart=gesture(v(8,18,-22),v(-13,-18,10),v(-4,15,6),v(13,23,-6),12),
    shatter=gesture(v(14,19,-23),v(29,-26,10),v(-5,17,6),v(31,10,-9),16),
    orb=gesture(v(-19,22,16),v(38,-24,-20),v(12,19,-6),v(22,7,26),19),
    steam=gesture(v(-21,24,12),v(22,-17,-30),v(14,16,-7),v(27,6,-12),22),
    ring=gesture(v(-11,-33,-14),v(13,20,33),v(8,-29,-7),v(18,19,37),22),
    tidalRing=gesture(v(-9,-31,20),v(-16,25,32),v(13,-28,9),v(27,10,43),23),
    frost=gesture(v(17,19,-14),v(35,-19,-24),v(-8,16,-8),v(25,-15,3),16),
    iceShard=gesture(v(10,-17,26),v(24,29,-12),v(12,-18,8),v(15,-23,-20),19),
    glacialSpike=gesture(v(-26,24,-18),v(31,-28,-12),v(15,10,6),v(42,-16,-10),27),
    storm=gesture(v(29,-20,19),v(48,13,27),v(-14,-18,10),v(47,-18,-14),20),
    lightningLine=gesture(v(38,-17,27),v(19,34,-34),v(-9,-23,12),v(43,-12,-28),24),
    thunderSpear=gesture(v(-26,-15,17),v(39,26,-22),v(9,-22,9),v(40,-13,-16),23),
    chain=gesture(v(34,-21,26),v(26,23,-30),v(-9,17,-6),v(31,-37,-13),19),
    iceRing=gesture(v(14,27,-18),v(-20,-11,-20),v(-12,23,5),v(22,-32,-41),20),
    frostRing=gesture(v(25,18,-19),v(17,-17,-24),v(10,14,8),v(13,-23,-39),26),
    froststorm=gesture(v(26,-28,22),v(46,15,-28),v(-14,21,8),v(-17,-30,27),30),
    frostStep=gesture(v(-28,22,16),v(-9,18,-36),v(19,-17,12),v(-24,27,-32),26),
    emberStep=gesture(v(-23,-16,19),v(24,29,31),v(16,20,-12),v(-31,-29,26),23),
    moltenLine=gesture(v(-20,22,24),v(24,-16,-28),v(19,-12,-8),v(29,-18,-27),27),
    cinder=gesture(v(-27,-20,15),v(16,26,22),v(17,-18,-6),v(41,24,18),27),
    earth=gesture(v(-34,16,-14),v(-22,18,23),v(21,12,-11),v(47,-8,19),32),
    eruption=gesture(v(-38,13,-22),v(-30,18,20),v(25,9,-8),v(55,-11,25),34),
    stone=gesture(v(-32,-19,12),v(22,17,34),v(17,-19,-7),v(50,-14,5),26),
    ward=gesture(v(13,-24,17),v(47,-16,-28),v(11,14,-10),v(34,12,30),23),
    iceWard=gesture(v(15,12,-21),v(30,-27,19),v(5,-18,8),v(42,-19,-20),24),
    ashfall=gesture(v(37,-22,-24),v(43,25,25),v(-18,-20,12),v(-12,13,34),23),
    hailfall=gesture(v(28,17,-10),v(48,-13,10),v(-22,14,-5),v(12,-18,15),26),
    caldera=gesture(v(-40,-24,-17),v(-27,22,32),v(25,-24,-12),v(72,-17,20),35),
    tempest=gesture(v(46,19,16),v(57,-27,-22),v(-23,25,12),v(29,20,41),30),
}
local function spellGesture(d,profile)
    if profile=="staff_strike" then return spells.strike end
    if d.ultimate then return d.branch=="pyro" and spells.caldera or spells.tempest end
    if d.id=="mage.cryo.ice_ward" then return spells.iceWard end
    if d.id=="mage_tidal_ring" then return spells.tidalRing end
    if d.id=="mage.pyro.steam_burst" then return spells.steam end
    if d.id=="mage.pyro.lava_eruption" then return spells.eruption end
    if d.id=="mage.cryo.froststorm" then return spells.froststorm end
    if profile=="ward" then return spells.ward end
    local cue = Presentation.get(d)
    if not cue then return spells.bolt end
    if cue.motion=="rain" then return cue.effect=="hail" and spells.hailfall or spells.ashfall end
    if d.form=="chain" then return spells.chain end
    if d.id=="mage.common.mana_bolt" then return spells.manaBolt end
    if d.id=="mage.pyro.stone_lance" then return spells.stone end
    if d.id=="mage.pyro.molten_line" then return spells.moltenLine end
    if d.id=="mage.pyro.magma_spear" then return spells.magmaSpear end
    if d.id=="mage.cryo.thunder_spear" then return spells.thunderSpear end
    if d.id=="mage.cryo.lightning_line" then return spells.lightningLine end
    if cue.effect=="lightning" then return spells.storm end
    if cue.effect=="earth" or cue.effect=="lava" or d.effect=="gravity" then return spells.earth end
    if profile=="water_orb" or cue.effect=="steam" then return spells.orb end
    if d.form=="area" or d.form=="ground" then
        if d.id=="mage.cryo.frost_step" then return spells.frostStep end
        if d.id=="mage.pyro.ember_step" then return spells.emberStep end
        if d.id=="mage.cryo.frost_ring" then return spells.frostRing end
        if cue.effect=="frost" then return spells.iceRing end
        if cue.effect=="fire" then return spells.cinder end
        return spells.ring
    end
    if d.id=="mage.cryo.shatter_dart" then return spells.shatter end
    if d.id=="mage.cryo.ice_shard" then return spells.iceShard end
    if d.id=="mage.cryo.glacial_spike" then return spells.glacialSpike end
    if d.id:find("dart",1,true) then return spells.dart end
    if cue.effect=="frost" then return spells.frost end
    if d.form=="line" or d.branch=="pyro" then return spells.lance end
    return spells.bolt
end
-- The guiding palm finishes the spell after the staff has discharged.
-- Repeated casts return to the same release socket on each server pulse.
local function shapeSpell(pose,d,profile,age,contact,gather)
    if not d.id or profile=="staff_strike" then return end
    local pulse,since=Presentation.beat(d,age)
    local count=d.pulses or 1
    local span=pulse<count and d.interval or d.windup+d.active+d.recovery-contact-(count-1)*(d.interval or 0)
    local u=pulse>0 and since/span or 0
    local sweep=smooth((u-.12)/.26)*(1-smooth((u-.38)/.62))
    local lag=smooth((u-.23)/.28)*(1-smooth((u-.51)/.49))
    local side=pulse%2==0 and -1 or 1
    local palm,turn
    if d.effect=="gravity" then
        -- Open above the field, then draw both hands back to its center.
        palm=v(12,-18,23)*gather+v(-23,24,-28)*sweep
        add(pose,"leftElbow",v(-31*lag,0,0))
        turn=v(13,-8,0)*sweep
    elseif profile=="ward" then
        local outward=d.branch=="pyro"
        palm=v(15,20,-18)*gather+(outward and v(17,-13,29) or v(26,15,-24))*sweep
        turn=v(-8,0,outward and -6 or 7)*lag
    elseif d.id=="mage.common.water_ball" or d.id=="mage_tidal_ring" then
        palm=v(-17,23,16)*gather+v(21,-29,10)*sweep+v(-15,-8,-18)*lag
        turn=v(-5,-12,5)*sweep
    elseif d.form=="ground" or d.form=="area" then
        -- A rising eruption lifts from below. Hail and frost press down and
        -- close around the field, alternating shoulders between pulses.
        local fire=d.branch=="pyro"
        local lift=fire and 1 or -1
        local scale=d.ultimate and 1.25 or 1
        palm=v(-13*lift,0,12)*gather+v(23*lift,side*18,16*lift)*sweep*scale
        turn=v(-7*lift,side*9,side*5)*lag*scale
        add(pose,"rightKnee",v(10*lag*scale,0,0))
    elseif d.element=="lightning" then
        palm=v(-12,13,10)*gather+v(-15,-23,21)*sweep
        turn=v(6,11,-6)*lag
    else
        -- A narrow projectile retracts toward the sternum after extension.
        palm=v(6,11,-7)*gather+v(-14,15,-10)*sweep
        turn=v(-5,-6,0)*lag
        add(pose,"leftElbow",v(-18*lag,0,0))
    end
    add(pose,"left",palm)
    add(pose,"torso",turn)
    add(pose,"neck",turn*-.55)
end

function Poses.mage(pose,d,profile,age)
    local s = spellGesture(d,profile)
    local contact = d.windup+(d.hitDelay or 0)
    local phase = age/contact
    local ground = d.form=="area" or d.form=="ground" or profile=="ground_area"
    -- LoT Arcanist leads the cast with the staff, then opens the free hand.
    -- The heavier ground cast gathers lower and reaches its load later.
    local staffPeak = ground and .62 or profile=="ward" and .48 or .42
    local wind = smooth(phase/staffPeak)*(1-smooth((phase-staffPeak)/(1-staffPeak)))
    local gather = smooth((phase-.16)/.47)*(1-smooth((phase-.63)/.37))
    local guide = smooth((phase-.48)/.52)
    local follow, finish, beat = 0, 0, 0
    local recovery = 1-smooth((age-d.windup-d.active)/d.recovery)
    if age>=contact then
        local pulse,since = Presentation.beat(d,age)
        beat = pulse
        finish = FinalBeat.weight(d,pulse,since)
        local span = math.min(.22,d.interval or .22)
        follow = smooth(since/(span*.28))*(1-smooth((since/span-.28)/.72))
        if pulse<(d.pulses or 1) then
            local cycle = since/d.interval
            wind = .52*smooth((cycle-.25)/.34)*(1-smooth((cycle-.59)/.41))
            gather = .45*smooth((cycle-.38)/.31)*(1-smooth((cycle-.69)/.31))
        end
        local channel = (d.form=="area" or d.form=="ground") and (d.pulses or 1)>1
        guide = 1-(channel and .23 or .64)*wind
    end
    guide *= recovery
    follow *= recovery
    add(pose,"right",s.staff*(wind-.43*follow))
    local palmRelease = s == spells.iceRing and v(0,-9,-20)
        or s == spells.cinder and v(17,0,8)
        or s == spells.storm and v(-10,14,0)
        or s == spells.thunderSpear and v(-17,-19,23)
        or s == spells.chain and v(-22,-18,37)
        or (s == spells.earth or s == spells.caldera) and v(-16,0,7)
        or s == spells.stone and v(-24,-14,-8)
        or s == spells.ashfall and v(-8,14,12)
        or s == spells.hailfall and v(21,-6,-8)
        or s == spells.moltenLine and v(-25,-13,-15)
        or s == spells.shatter and v(-26,15,20)
        or s == spells.glacialSpike and v(23,-12,-13)
        or s == spells.iceWard and v(-22,14,-30)
        or s == spells.steam and v(43,-15,18)
        or Vector3.zero
    add(pose,"left",s.palm*gather+s.openPalm*guide+palmRelease*follow)
    add(pose,"torso",s.chest*(wind-.48*follow))
    add(pose,"neck",s.chest*(-.45*wind+.21*follow) + v((ground and 9 or 5)*gather,0,0))
    add(pose,"elbow",v(-16*wind+11*follow,0,0))
    add(pose,"leftElbow",v(-22*gather+14*guide,0,0))
    local rightBend = s.bend*(wind+.38*guide+.18*follow)
    local leftBend = s.bend*((ground and .93 or .58)*gather+.28*guide+.66*follow)
    add(pose,"rightHip",v(-.64*rightBend,0,-7*wind))
    add(pose,"leftHip",v(-.58*leftBend,0,7*gather))
    add(pose,"rightKnee",v(rightBend,0,0))
    add(pose,"leftKnee",v(leftBend,0,0))
    if profile=="staff_strike" then
        -- Catch a staff hit across the body before the free hand returns to guard.
        add(pose,"left",v(-16,9,-17)*follow)
        add(pose,"leftElbow",v(-19*follow,0,0))
        add(pose,"leftKnee",v(11*follow,0,0))
    end
    if s == spells.manaBolt then
        -- Gather the bolt beside the staff and drive the staff tip through the release.
        add(pose,"right",v(23,-8,9)*follow)
        add(pose,"elbow",v(26*wind-19*follow,0,0))
        add(pose,"leftElbow",v(-18*wind+16*follow,0,0))
        add(pose,"leftKnee",v(10*follow,0,0))
    end
    if d.id=="mage.pyro.searing_ward" then
        -- Draw the free palm low to the staff, then sweep it outward along the flame front.
        add(pose,"left",v(-30,19,-17)*wind+v(-21,9,28)*follow)
        add(pose,"leftElbow",v(-18*wind+23*follow,0,0))
        add(pose,"right",v(-18,3,-11)*follow)
        add(pose,"torso",v(14,-11,5)*wind+v(-13,10,-7)*follow)
        add(pose,"leftKnee",v(18*follow,0,0))
    end
    if d.id=="mage.pyro.ember_lance" then
        -- Gather the ember near the staff, then turn the open palm through the release.
        add(pose,"left",v(-14,22,11)*wind+v(20,-17,-18)*follow)
        add(pose,"leftElbow",v(-19,0,0)*wind+v(16,0,0)*follow)
        add(pose,"torso",v(-5,-7,4)*wind+v(9,8,-5)*follow)
    end
    if d.id=="mage.pyro.flame_dart" then
        -- Gather close to the staff, then snap the free palm up and open.
        add(pose,"left",v(14,15,-14)*wind + v(-24,9,22)*follow)
        add(pose,"leftElbow",v(-17*wind + 19*follow,0,0))
        add(pose,"neck",v(6,-7,3)*wind)
        add(pose,"leftKnee",v(12*follow,0,0))
    end
    if s == spells.steam then
        -- Press the free palm down, then lift it as the vapor rises.
        add(pose,"leftElbow",v(-18*wind+25*follow,0,0))
        add(pose,"right",v(11,5,-8)*follow)
        add(pose,"torso",v(-9,3,4)*follow)
    end
    if d.id=="mage.pyro.earth_rise" then
        -- Keep the staff low and lift the crags with a bent guiding arm.
        add(pose,"left",v(-18,10,-14)*wind+v(43,-9,20)*follow)
        add(pose,"leftElbow",v(-23*wind-9*follow,0,0))
        add(pose,"torso",v(12,-7,2)*wind+v(-13,6,-6)*follow)
        add(pose,"leftKnee",v(11*wind+19*follow,0,0))
    end
    if s == spells.eruption then
        -- The staff braces low while the free palm and chest lift off the crouch.
        add(pose,"left",v(42,-10,18)*follow)
        add(pose,"leftElbow",v(-19*wind+31*follow,0,0))
        add(pose,"torso",v(-19,4,0)*follow)
        add(pose,"rightKnee",v(-21*follow,0,0))
    end
    if s == spells.froststorm then
        -- Gather high with the free hand, then pull the storm down across the chest.
        add(pose,"left",v(-38,-19,15)*follow)
        add(pose,"leftElbow",v(-14*wind-25*follow,0,0))
        add(pose,"torso",v(19,-16,-9)*follow)
        add(pose,"leftKnee",v(19*follow,0,0))
    end
    if d.id=="mage.cryo.frost_lance" then
        add(pose,"leftElbow",v(24,0,0)*follow)
        add(pose,"left",v(-12,-8,-14)*follow)
        add(pose,"torso",v(-5,8,-3)*follow)
    end
    if s == spells.iceShard then
        -- Form one shard beside the staff and cast it low with the free hand.
        add(pose,"leftElbow",v(-18*wind+26*follow,0,0))
        add(pose,"left",v(13,16,-20)*wind+v(29,-17,-20)*follow)
        add(pose,"torso",v(10,9,-7)*follow)
        add(pose,"leftKnee",v(16*follow,0,0))
    end
    if s == spells.glacialSpike then
        -- Cradle the crystal by the staff, then lift the palm through the cast.
        add(pose,"left",v(-19,20,19)*wind+v(27,-5,-15)*follow)
        add(pose,"leftElbow",v(-23*wind+27*follow,0,0))
        add(pose,"right",v(-12,-8,11)*wind+v(10,0,-9)*follow)
        add(pose,"torso",v(11,-7,7)*wind+v(-12,8,-6)*follow)
        add(pose,"leftKnee",v(16*wind+19*follow,0,0))
    end
    if s == spells.shatter then
        -- Hold the staff back while the free forearm folds and snaps outward.
        add(pose,"leftElbow",v(-36*wind+24*follow,0,0))
        add(pose,"left",v(10,17,-14)*wind+v(-18,10,13)*follow)
        add(pose,"right",v(-10,-8,18)*guide)
        add(pose,"torso",v(9,-10,8)*wind+v(-5,13,-8)*follow)
    end
    if s == spells.frostStep then
        -- Sweep the guiding palm back as the front leg checks the slide.
        add(pose,"left",v(-30,29,-12)*follow)
        add(pose,"rightHip",v(20,0,-5)*wind)
        add(pose,"rightKnee",v(-18,0,0)*wind)
        add(pose,"leftKnee",v(21,0,0)*follow)
    end
    if s == spells.emberStep then
        -- Sweep the open palm back over the departure point while the front foot lands.
        add(pose,"left",v(-31,-34,20)*follow)
        add(pose,"leftElbow",v(-17,0,0)*wind+v(23,0,0)*follow)
        add(pose,"right",v(12,13,-16)*wind+v(-14,-7,8)*follow)
        add(pose,"torso",v(7,-10,-6)*wind+v(11,-17,9)*follow)
        add(pose,"neck",v(-5,13,-6)*follow)
        add(pose,"rightHip",v(22,0,6)*wind)
        add(pose,"leftKnee",v(26,0,0)*follow)
    end
    if s == spells.frostRing then
        -- Close the free arm over the chest, then drive it down and out.
        add(pose,"right",v(-33,4,12)*follow)
        add(pose,"left",v(9,12,17)*wind+v(-37,9,-27)*follow)
        add(pose,"leftElbow",v(-12*wind+26*follow,0,0))
        add(pose,"torso",v(18,0,-7)*follow)
        add(pose,"leftKnee",v(24,0,0)*follow)
    end
    if s == spells.tidalRing then
        -- Scoop toward the body, then open the free hand along the low wave.
        add(pose,"leftElbow",v(-14*wind+20*follow,0,0))
        add(pose,"left",v(22,-19,-29)*follow)
        add(pose,"right",v(-10,16,-12)*follow)
        add(pose,"torso",v(8,15,-8)*follow)
    end
    if s == spells.stone then
        -- Gather low with the free hand, then absorb the stone release in the lead leg.
        local settleStaff = smooth((age-d.windup-.055)/.085)*(1-smooth((age-d.windup-.14)/.18))
        add(pose,"left",v(-34,17,9)*wind+v(24,-18,-15)*follow+v(-12,6,5)*settleStaff)
        add(pose,"leftElbow",v(-28*wind+32*follow-18*settleStaff,0,0))
        add(pose,"right",v(-18,4,12)*follow)
        add(pose,"torso",v(-7,-11,4)*wind+v(16,8,5)*follow)
        add(pose,"leftKnee",v(26,0,0)*follow)
    end
    if s == spells.thunderSpear then
        add(pose,"right",v(21,7,-14)*follow)
        add(pose,"leftElbow",v(21,0,0)*follow)
    end
    if s == spells.chain then
        -- Draw the free palm beside the staff, then turn it across the first jump.
        add(pose,"left",v(-11,22,-9)*wind+v(-6,-14,22)*follow)
        add(pose,"leftElbow",v(-19*wind+25*follow,0,0))
        add(pose,"right",v(10,-4,12)*wind)
        add(pose,"torso",v(-4,-11,4)*wind+v(6,15,-7)*follow)
        add(pose,"leftKnee",v(18*follow,0,0))
    end
    if s == spells.lightningLine then
        -- Raise the staff, then drive the free palm down the corridor.
        add(pose,"right",v(15,-9,15)*wind+v(-35,14,-15)*follow)
        add(pose,"left",v(-16,18,9)*wind+v(-31,11,26)*follow)
        add(pose,"leftElbow",v(-9*wind+34*follow,0,0))
        add(pose,"torso",v(-8,-5,7)*wind+v(19,9,-8)*follow)
        add(pose,"leftHip",v(-12,0,-5)*follow)
        add(pose,"leftKnee",v(27,0,0)*follow)
    end
    if s==spells.moltenLine then
        -- Press the guiding palm toward the ground and let the front leg absorb each pulse.
        add(pose,"leftElbow",v(22,0,0)*follow)
        add(pose,"torso",v(16,0,6)*follow)
        add(pose,"leftKnee",v(17,0,0)*follow)
    end
    if s==spells.magmaSpear then
        -- Lift from the rear knee, then drive the spear past the guiding hand.
        add(pose,"leftElbow",v(-29*wind+23*follow,0,0))
        add(pose,"left",v(-24,14,-12)*wind+v(14,-18,20)*follow)
        add(pose,"right",v(18,-11,-9)*follow)
        add(pose,"torso",v(-11,-14,8)*wind+v(19,12,-7)*follow)
        add(pose,"rightKnee",v(22,0,0)*wind)
        add(pose,"leftKnee",v(27,0,0)*follow)
    end
    if d.id=="mage.pyro.cinder_ring" then
        -- Rake low, sweep across the chest, then lift from the planted foot.
        local lift = beat == d.pulses and follow or 0
        local sweep = beat == 2 and follow or 0
        add(pose,"left",v(-16,12,-14)*wind+v(18,-24,-11)*sweep+v(33,11,23)*lift)
        add(pose,"torso",v(11,-8,4)*wind+v(-17,9,-5)*lift)
        add(pose,"leftKnee",v(14*wind+19*lift,0,0))
    end
    shapeSpell(pose,d,profile,age,contact,gather)
    if finish>0 then
        if s == spells.caldera then
            -- Drive the staff down and push the other palm up with the eruption.
            add(pose,"right",v(-33,-8,-8)*finish)
            add(pose,"left",v(24,-6,9)*finish)
            add(pose,"torso",v(14,-8,-6)*finish)
            add(pose,"rightKnee",v(18*finish,0,0))
        elseif s == spells.tempest then
            -- Pull the guiding arm inward as the storm closes around its eye.
            add(pose,"left",v(-23,26,-32)*finish)
            add(pose,"leftElbow",v(-26*finish,0,0))
            add(pose,"torso",v(-7,18,8)*finish)
        else
            local ash = s == spells.ashfall
            add(pose,"left",(ash and v(-12,22,23) or v(26,-5,-10))*finish)
            add(pose,"torso",(ash and v(7,13,5) or v(16,0,-5))*finish)
            add(pose,"rightKnee",v((ash and 6 or 14)*finish,0,0))
        end
    end
end
return Poses
