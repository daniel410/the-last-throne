-- Isolated Studio only. No player, network or production boot.
assert(game.PlaceId == 0 and #game.Players:GetPlayers() == 0)
for _,s in game:GetDescendants() do
    if s:IsA("Script") or s:IsA("LocalScript") then s.Disabled = true end
end
local Visual = require(game.StarterPlayer.StarterPlayerScripts.Client.K0SwordVisual)
local Config = require(game.ReplicatedStorage.Shared.K0Config)
local Run = game:GetService("RunService")
local floor = Instance.new("Part",workspace)
floor.Anchored, floor.Size, floor.Position = true,Vector3.new(200,1,200),Vector3.new(0,495,0)
if not Run:IsRunning() then Run:Run() end
local report = {checks=0,classes=0}
local function check(ok,label)
    report.checks+=1
    assert(ok,label)
end
for _,rig in {Enum.HumanoidRigType.R6,Enum.HumanoidRigType.R15} do
    local desc = Instance.new("HumanoidDescription")
    local char = game.Players:CreateHumanoidModelFromDescriptionAsync(desc,rig)
    desc:Destroy()
    char.Parent=workspace
    char:PivotTo(CFrame.new(0,501,0))
    local human=char.Humanoid
    human.AutoRotate=false
    local hip=char:FindFirstChild("LeftHip",true) or char:FindFirstChild("Left Hip",true)
    local otherHip=char:FindFirstChild("RightHip",true) or char:FindFirstChild("Right Hip",true)
    local ankle=char:FindFirstChild("LeftAnkle",true)
    local knee=char:FindFirstChild("LeftKnee",true)
    task.wait(.75)
    for _,class in {"knight","dwarf","mage"} do
        human:Move(Vector3.zero)
        char:SetAttribute("K0State","Attack")
        char:SetAttribute("K0AttackPhase","Active")
        char:SetAttribute("K0ClassId",class)
        char:SetAttribute("K0AttackKind","Basic")
        char:SetAttribute("K0Combo",1)
        char:SetAttribute("K0AttackStartedAt",100)
        local d=Config.BasicAttackProfiles[class].attacks[1]
        local t=100+d.windup+(d.hitDelay or 0)
        local root=char.HumanoidRootPart.CFrame
        check(human.FloorMaterial~=Enum.Material.Air and human.MoveDirection.Magnitude<.1,"standing on floor")
        local pose=Visual.renderArms(char,1/60,t)
        check(hip.Transform~=CFrame.identity,"grounded stride "..class)
        if knee then
            check(ankle.Transform~=CFrame.identity and knee.Transform.LookVector.Y<0 and pose.root.Position.Z<-.1,"R15 planted contact")
        end
        human:Move(Vector3.xAxis)
        check(human.MoveDirection.Magnitude>.1,"moving")
        -- Stand in for a stride already written by Animator this frame.
        local stride=CFrame.Angles(.32,0,0)
        hip.Transform=stride
        if ankle then ankle.Transform=stride end
        -- Joint storage may normalize the input rotation on assignment.
        local readHip,readAnkle=hip.Transform,ankle and ankle.Transform
        check(otherHip.Transform~=CFrame.identity,"off leg planted "..class)
        Visual.renderArms(char,1/60,t+.016)
        check(hip.Transform==readHip and (not ankle or ankle.Transform==readAnkle),"stride retained "..class)
        check(otherHip.Transform==CFrame.identity,"off leg released "..class)
        check(root==char.HumanoidRootPart.CFrame,"root preserved")
        report.classes+=1
    end
    char:Destroy()
end
floor:Destroy()
report.pass=true
print("HERO_MOVEMENT_NATIVE "..game.HttpService:JSONEncode(report))
