local Policy={normalId=73105938035554,loadingId=140441506293268,bossId=121793004717937,volume=.20,fade=1.5}
-- User-supplied region themes.
Policy.epicIds={
 Deepwood=108283995084441,
 FrozenVale=98998936359568,
 EmberCaldera=105867638667764,
 HauntedGraveyard=119318314956950,
 Gloamwood=96937496968160,
}
function Policy.loadingPhase(phase)
 return phase==nil or phase=='LoadingLobby' or phase=='LoadingTutorial' or phase=='ReturningLobby'
end
function Policy.normalFor(session)
 if session.serverLoading then return Policy.loadingId end
 if session.loading or session.mode~='Tutorial' or session.route=='Training' or not session.alive then return Policy.normalId end
 local id=Policy.epicIds[session.region]
 return type(id)=='number' and id>0 and id or Policy.normalId
end
function Policy.bossKey(snapshot,session)
 if not snapshot or snapshot.training or session.loading or not session.alive or session.mode~='Tutorial' or session.route=='Training'
  or not session.heroId or snapshot.heroId~=session.heroId then return nil end
 local selected
 for key,e in pairs(snapshot.encounters or {}) do
  local p=e.position;local here=session.position
  if e.boss==true and e.active==true and (e.remaining or 0)>0 and p and here then
   local dx,dy,dz=here[1]-p[1],here[2]-p[2],here[3]-p[3]
   if dx*dx+dy*dy+dz*dz<=110*110 and (not selected or key<selected) then selected=key end
  end
 end
 return selected
end
return Policy
