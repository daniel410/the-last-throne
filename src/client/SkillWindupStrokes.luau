-- Short strokes in facing space around the moving socket, never range markers.
local Windup = {}
local v = Vector3.new
local function orbit(t)
    return v(math.cos(t),math.sin(t),0)
end

function Windup.stroke(style,i,u,scale)
    local side=i%2==0 and -1 or 1
    local a,b
    local close=1-u*u
    if style=="ShieldBrace" or style=="Shelter" then
        local x=side*(.88+.44*close)
        local y=i<=2 and .86 or -.86
        a=v(x,y,-.42)
        b=style=="Shelter" and v(side*(.12+.22*close),y*1.35,-.5) or v(x*.49,y*.53,-.52)
    elseif style=="Ram" or style=="Challenge" then
        local lift=style=="Challenge"
        local start=.34+u*.78-(i>2 and .52 or 0)
        local function point(t,width)
            return lift and v(side*width,t,-.4) or v(side*width,.18,-t)
        end
        a,b=point(start,.94),point(start+.48,.12+.21*close)
    elseif style=="DawnCrown" then
        local ray=orbit((i-1)*math.pi/4)
        a=ray*(.55+.4*close)-v(0,0,.32)
        b=a+ray*((i%2==1 and .81 or .54)*u+.12)
    elseif style=="CrossGuard" then
        local axis=v(side,i>2 and 1 or -1,0)
        a=axis*(.55+.39*close)-v(0,0,.28)
        b=axis*(.048+.46*close)-v(0,0,.42)
    elseif style=="TurningEdge" or style=="DrawnEdge" or style=="LowEdge" then
        local spin=style=="TurningEdge"
        local t=(i-1)*(spin and .64 or .49)+u*2.25
        local function edge(angle)
            local p=orbit(angle)*(1.08-.38*u)
            return v(p.X,style=="LowEdge" and -.27 or p.Y*(spin and .22 or .64),p.Y)
        end
        a,b=edge(t),edge(t+(spin and .62 or .47))
    elseif style=="FanDraw" then
        local lane=(i-3)*(.14+.24*u)
        local axis=v(math.sin(lane),.06,-math.cos(lane))
        a,b=axis*(.16+.28*close),axis*(.81+u*.65)
    elseif style=="HighDraw" or style=="MortarBrace" or style=="QuickDraw" then
        local lane=i-2
        local lift=style=="QuickDraw" and 0 or style=="HighDraw" and .94 or .63
        local start=1-math.abs(lane)*.33
        a=v(lane*.52,(u-.65)*lift,.17-.45*u)
        b=v(lane*(.16+.18*close),(u+.24)*lift,-.38-start*.83)
    elseif style=="SwordPoint" or style=="SightDraw" or style=="PiercingDraw" or style=="BoreBrackets" then
        local spread=side*(.15+.55*close)
        local length=style=="BoreBrackets" and .6 or style=="SwordPoint" and .92 or 1.32
        if i==3 then
            a,b=v(0,.46*close+.12,0),v(0,.04,-1.78)
        else
            a,b=v(spread,0,.16),v(spread*.29,.06,-length)
        end
    elseif style=="RisingGrit" or style=="Downstroke" or style=="FallingShards" then
        local lane=style=="Downstroke" and i-2 or i-3
        local sign=style=="RisingGrit" and -1 or 1
        local y=sign*(.26+close*1.1-.17*math.abs(lane))
        local x=lane*(.25+.21*close)
        a,b=v(x,y,i%2*.4),v(x*.67,y-sign*(.45+.19*(i%2)),-.18)
    elseif style=="GatheringFork" then
        local x=side*(1.2-.54*u)
        local y=i<=2 and .82 or -.62
        local joint=v(x*.54,side*.21,.11)
        a=i<=2 and v(x,y,.14) or joint
        b=i<=2 and joint or v(side*.08,.05,-.12)
    elseif style=="CrystalTips" or style=="LeafDraw" or style=="RootDraw" or style=="WardPetals" then
        local lane=math.ceil(i/2)
        local ward=style=="WardPetals"
        local angle=(lane-1)*math.pi*2/3+math.pi/2
        if style=="LeafDraw" or style=="RootDraw" then
            angle=(lane==1 and 0 or math.pi)+(style=="RootDraw" and 1 or -1)*(lane==1 and -.6 or .6)
        end
        local radial=orbit(angle+(ward and u*1.6 or 0))
        local tangent=v(-radial.Y,radial.X,0)
        local radius=ward and .55+.74*u or .68+.57*close
        a=radial*radius
        b=radial*(radius-.47)+tangent*(side*(ward and .49 or .22))-v(0,0,.21)
    elseif style=="GravityWell" or style=="ArcaneSpindle" then
        local gravity=style=="GravityWell"
        local t=(i-1)*math.pi/(gravity and 3 or 2)+u*3.6
        local r=.29+1.04*close
        a=orbit(t)*r
        b=orbit(t+.77)*r*.55-v(0,0,gravity and .14 or .93)
    else
        local water=style=="WaterCurl"
        local radius=.48+.49*close
        local angle=i*2.39996+(water and -1 or 1)*u*3.5
        local function curl(t)
            local p=orbit(t)*radius
            if style=="EmberCurl" or style=="FuseCurl" then
                return v(p.X,-.65+u*.97+(t-angle)*.91,p.Y)
            elseif style=="RollFuse" or style=="ReturnCoil" and i>2 then
                return v(0,p.X,p.Y)
            end
            return v(p.X,(t-angle)*.34,p.Y)
        end
        a,b=curl(angle),curl(angle+.72)
    end
    return a*scale,b*scale
end

return Windup
