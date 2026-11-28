# 드워프 Gunner 폭탄 착탄 연출

TLT-033/055 · 2026-11-28 · 후보 0.117.19

Bomb Toss, Shrapnel Toss, Skipping Charge, Rolling Charge는 착탄 지점에서 흰 섬광, 최대 6.4스터드의 주황색 화염 입자, 지면 충격파, 불티와 잔연기를 차례로 보여 준다. 동료 폭탄은 화염 크기를 유지하면서 입자 수를 22개에서 10개로 줄인다. 착탄마다 Roblox 내장 `impact_explosion_03.mp3`를 해당 지점에서 한 번 재생한다. 연속 투척은 서버가 확인한 펄스별로 폭발하며, 중복 이벤트는 기존 공격 순번 검사에서 걸러진다.

Diablo III의 Grenade는 튕김과 화염 폭발을 결합한다. World of Warcraft의 Wildfire Bomb은 첫 폭발에 무게를 두며, Lost Ark의 Artillerist는 조준점 착탄에 폭발을 배치한다. 이 사례를 참고해 첫 화염의 크기와 착탄 위치를 강조했다. [Diablo III](https://eu.diablo3.blizzard.com/en-gb/class/demon-hunter/active/grenade) · [World of Warcraft](https://worldofwarcraft.blizzard.com/en-us/news/23818247) · [Lost Ark](https://www.playlostark.com/en-us/news/articles/gunner-advanced-classes) · [Roblox 파티클 폭발](https://create.roblox.com/docs/tutorials/use-case-tutorials/vfx/use-particles-for-explosions)

## 검증 및 인계

- 격리된 Studio에서 실제 렌더러로 네 스킬의 착탄을 캡처했다. [착탄 화면](contact.png)
- 소스 `4ff40a59`에서 만든 단일 Place의 변경 모듈 4개를 커밋과 바이트 단위로 대조했다. 자동 실행 스크립트를 비활성화한 복제본에서 Gunner·VFX·오디오·영웅 타격 1,857건을 통과했다. 표적 없는 착탄 7회와 중복 이벤트를 검사했고, 폭발음은 약 2.59초로 정상 로드됐다. [빌드 기록](build.json) · [검증 결과](verification.json)
- CPU에서 스킬 연출과 전직 스킬 13,857건을 통과했다. 별도 검사에서 동결 마법의 장식, Shatter Dart 자세, Mountain Sweep 접촉, 난이도 규칙 버전의 기존 실패가 기준 소스에서도 재현됐다. [기준 소스와 검사 결과](verification.json)
- 게시 클라이언트의 실제 청취, 전투 중 볼륨 균형, 터치 실기기는 미검증이다. 다음 담당 전투 QA는 실제 교전에서 연속 착탄과 동료 폭탄의 시청각 가독성을 확인한다.
