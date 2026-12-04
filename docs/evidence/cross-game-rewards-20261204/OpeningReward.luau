local scenario=parameters[1]
local useRoom=parameters[2]=="room"
local hero=if scenario=="mage" or scenario=="slots" then "pyromancer" else "swordsman"
local feedback,roomState={},{}
Events.Feedback.FireClient=function(_,player,message,kind)
    if kind=="RoomState" then roomState[player]=message else feedback[player]=message end
end
local send=Events.Action.OnServerEvent.f
local function pilot(id)
    local p=Instance.new("Player")
    p.Name,p.DisplayName,p.UserId,p.Parent="Pilot"..id,"Pilot "..id,id,Players
    table.insert(pilots,p)
    join(p)
    for stage=1,5 do Career.practice(p,stage) end
    assert(p:GetAttribute("Diamonds")==50)
    return p
end
local control, comparison=pilot(1),pilot(2)
send(control,"Faction","Alliance")
send(comparison,"Faction","Cult")
send(control,"Position","Mid")
send(comparison,"Position","Mid")
assert(byPlayer[control].team=="Alliance" and byPlayer[comparison].team=="Cult")
assert(byPlayer[control].position=="Mid" and byPlayer[comparison].position=="Mid")
if scenario=="slots" then
    for index=1,19 do Career.award(comparison,"seed-"..index,true,"Hell") end
    assert(comparison:GetAttribute("Diamonds")==830)
    send(comparison,"BuyEquipmentSlot",hero,7)
    send(comparison,"BuyEquipmentSlot",hero,8)
    assert(comparison:GetAttribute("EquipmentSlots_"..hero)==8)
    assert(comparison:GetAttribute("Diamonds")==30)
end
if useRoom then
    local roster={control,comparison}
    for index=3,10 do table.insert(roster,pilot(index)) end
    send(control,"RoomCreate",{name="QA",mode="PvP",public=true,map="deepwood",difficulty="Easy"})
    local room=assert(roomState[control])
    for index=2,10 do send(roster[index],"RoomJoin",room.id) end
    assert(roomState[control].count==10)
    assert(control:GetAttribute("TeamSide")~=comparison:GetAttribute("TeamSide"))
    send(control,"RoomPosition","Mid")
    send(comparison,"RoomPosition","Mid")
    local alternatives={}
    for _,id in Economy.HeroDisplayOrder do
        if id~=hero and Economy.Tiers[id]=="Free" then table.insert(alternatives,id) end
    end
    local counts={Alliance=0,Cult=0}
    for _,p in roster do
        local id=hero
        if p~=control and p~=comparison then
            local side=p:GetAttribute("TeamSide")
            counts[side]+=1
            id=alternatives[counts[side]]
        end
        send(p,"RoomReady",id)
    end
    send(control,"RoomStart")
    assert(phase()=="Battle" and activeRoom and activeRoom.mode=="PvP")
    assert(workspace:GetAttribute("BattleRoomMode")=="PvP")
    assert(byPlayer[control].position=="Mid" and byPlayer[comparison].position=="Mid")
    for _,p in roster do assert(p.Character and not p.Character:GetAttribute("Bot")) end
else
    send(control,"Select",hero)
    send(comparison,"Select",hero)
    if phase()~="Battle" then
        time=2
        workspace:SetAttribute("DraftDeadline",1)
        updateQueueDraft()
    end
    assert(phase()=="Battle" and workspace:GetAttribute("MatchMode")=="Multiplayer")
end
assert(not world.format)
assert(world.wave==0 and world.nextWave==30)
local startedAt=workspace:GetAttribute("StartedAt")
local a,b=control.Character,comparison.Character
assert(a:GetAttribute("HeroId")==hero and b:GetAttribute("HeroId")==hero)
assert(a:GetAttribute("Level")==1 and b:GetAttribute("Level")==1)
assert(a:GetAttribute("Gold")==500 and b:GetAttribute("Gold")==500)
assert(combat.config.atShop(a) and combat.config.atShop(b))
local function gold(m) return m:GetAttribute("Gold") end
local function buy(p,id)
    feedback[p]=nil
    send(p,"Buy",id)
    return feedback[p]
end
if scenario=="slots" then
    assert(a:GetAttribute("EquipmentCapacity")==6 and b:GetAttribute("EquipmentCapacity")==8)
    local plan=Equipment.build(Roster.Heroes[hero],8)
    local budget=0
    for _,id in plan do budget+=Equipment.ById[id].Cost end
    combat:_reward(combat.units[a],budget-gold(a),0)
    combat:_reward(combat.units[b],budget-gold(b),0)
    for slot,id in plan do
        local expected=Equipment.ById[id].Name .. " equipped."
        assert(buy(comparison,id)==expected,feedback[comparison])
        if slot<=6 then
            assert(buy(control,id)==expected,feedback[control])
        else
            assert(buy(control,id)=="All 6 equipment slots are full.",feedback[control])
        end
    end
    local mageA,mageB=combat.units[a],combat.units[b]
    assert(mageB.ap-mageA.ap==79 and mageB.maxHp-mageA.maxHp==100)
    assert(mageA.magicPenetration==0 and mageB.magicPenetration==.25)
    assert(mageA.healingCut==nil and mageB.healingCut=="Skill")
    print("SLOTS",budget,a:GetAttribute("EquipmentCapacity"),b:GetAttribute("EquipmentCapacity"),
        gold(a),gold(b),mageA.ap,mageB.ap,mageA.maxHp,mageB.maxHp,
        mageA.magicPenetration,mageB.magicPenetration,tostring(mageA.healingCut),mageB.healingCut)
else
    send(comparison,"ExchangeGold")
    assert(comparison:GetAttribute("Diamonds")==40 and gold(b)==1000)
    send(comparison,"ExchangeGold")
    assert(comparison:GetAttribute("Diamonds")==40 and gold(b)==1000)
    assert(control:GetAttribute("Diamonds")==50 and gold(a)==500)
    if scenario=="mage" then
        assert(buy(control,"sigil")=="You need 500 more gold.",feedback[control])
        assert(buy(control,"spark")=="Arcane Spark equipped.",feedback[control])
        assert(buy(comparison,"sigil")=="Sage's Codex equipped.",feedback[comparison])
        local mageA,mageB=combat.units[a],combat.units[b]
        assert(mageA.ap==14 and mageB.ap==28 and mageB.maxEnergy-mageA.maxEnergy==28)
        assert(gold(a)==100 and gold(b)==0)
        print("OPENING_MAGE",time-startedAt,world.wave,gold(a),gold(b),mageA.ap,mageB.ap,mageA.maxEnergy,mageB.maxEnergy)
    else
        assert(buy(control,"whetstone")=="Forge Whetstone equipped.",feedback[control])
        assert(buy(comparison,"whetstone")=="Forge Whetstone equipped.",feedback[comparison])
        assert(buy(control,"silk")=="You need 350 more gold.",feedback[control])
        assert(buy(comparison,"silk")=="Warden Cuirass equipped.",feedback[comparison])
        assert(gold(a)==50 and gold(b)==150)
        assert(a:GetAttribute("Attack")==47 and b:GetAttribute("Attack")==47)
        assert(a:GetAttribute("MaxHP")==750 and b:GetAttribute("MaxHP")==850)
        print("OPENING_FIGHTER",time-startedAt,world.wave,gold(a),gold(b),
            a:GetAttribute("Attack"),b:GetAttribute("Attack"),a:GetAttribute("MaxHP"),b:GetAttribute("MaxHP"))
    end
end
