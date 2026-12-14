# 직업별 스킬의 준비·발동·잔동작

TLT-033/057/059 · RES·ART·ENG·QA · 2026-12-13 확인

[기존 연출 조사](2026-11-20-hero-skill-choreography.md)에 이어 기술의 방향과 무게가 캐릭터 동작만으로도 구분되는지 살폈다. 아래 공식 설명과 시연에서 관찰한 특징을 현재 캐릭터의 관절과 기존 스킬 시간에 맞게 해석했다. 타사 클립이나 자산은 게임에 넣지 않았다.

## 공식 설명과 적용 판단

| 자료 | 확인한 내용 | 이번 적용 |
| --- | --- | --- |
| Diablo III [도약 공격](https://kr.diablo3.blizzard.com/en-us/class/barbarian/active/leap)과 [다발 사격](https://kr.diablo3.blizzard.com/en-us/class/demon-hunter/active/multishot) | 도약은 착지가 공격의 기준이며 다발 사격은 전방 넓은 영역에 화살을 한꺼번에 보낸다. | 드워프는 착지 직후 무릎에 무게가 실리고, 엘프는 한 번의 발사 뒤 팔이 바깥으로 열린다. |
| World of Warcraft [7.3 주문 연출 개발 기록](https://news.blizzard.com/en-us/article/20946579/patch-7-3-new-combat-animations-its-magic) | 빠른 손짓과 무거운 주문의 큰 팔 동작을 구분했다. 신비한 화살은 여러 차례 발사하는 구조를 유지했다. | 마법사의 짧은 투사체는 손을 가슴 쪽으로 회수한다. 광역 기술은 시전 방향을 유지하며 보조 손과 상체가 순차적으로 움직인다. |
| Lost Ark [디스트로이어](https://www.playlostark.com/en-gb/news/articles/lost-ark-academy-destroyer-class)와 [호크아이 변경 사항](https://www.playlostark.com/en-us/game/releases/dimensions-unbound) | Earth Eater는 회전하면서 들어 올린 뒤 내려친다. Arrow Shower는 하늘로 쏘아 범위에 떨어뜨린다. | 기사의 중간 회전 타격은 정면을 통과하고 마지막만 감속한다. 엘프는 정밀 사격보다 곡사 준비 때 활시위를 늦게 당긴다. |

## 공식 영상에서 관찰한 자세

Riot 공식 웹 시연의 일부 시점을 비교했다. 시각은 각 영상 시작부터의 초 단위이며 우리 게임의 발동 시간과 독립적이다.

| 시연과 관찰 구간 | 자세 변화 | 이번 적용 |
| --- | --- | --- |
| [Leona Q](https://lol.dyn.riotcdn.net/x/videos/champion-abilities/0089/ability_0089_Q1.mp4) 3.0–4.0 | 접근 후 방패가 몸 앞에 드러난다. | 파티 보호 준비 때 상체 비틀림을 일부 상쇄해 방패를 가슴 앞에 유지한다. |
| [Darius Q](https://lol.dyn.riotcdn.net/x/videos/champion-abilities/0122/ability_0122_Q1.mp4) 1.0–2.33 | 도끼를 들어 바깥으로 열고 큰 원호를 그린 뒤 낮춘다. | 드워프는 들어 올리는 구간을 길게 쓰고 내려친 뒤 낮은 자세에서 바로 돌아온다. |
| [Ashe W](https://lol.dyn.riotcdn.net/x/videos/champion-abilities/0022/ability_0022_W1.mp4) 0.33–1.33 | 팔이 열리며 화살이 부채꼴로 퍼지고 상체가 돌아온다. | 정밀 사격·다발 사격·곡사의 보조 팔과 회수 방향을 구분한다. |
| [Lux R](https://lol.dyn.riotcdn.net/x/videos/champion-abilities/0099/ability_0099_R1.mp4) 0.5–1.5 | 가는 예고선, 팔을 뻗는 큰 발동, 자세 정리가 순서대로 보인다. | 지팡이의 발동 시점에 이어 유도 손과 가슴이 따라가도록 시차를 둔다. |

## 최소 실험과 수용 조건

ENG는 기존 서버 판정과 기본 공격을 유지하고 새 애니메이션 자산 없이 관절 보간을 조정한다. 자세를 더할 때 방패가 머리 뒤로 넘어가거나 여러 번 발동하는 기술의 중간에 회전이 멎을 수 있다. QA는 R6·R15 방패 방향, 중간 타격 전후 회전 속도, 활 발사 확인 지연, R15 손잡이의 표본 간 각도와 복귀를 [Studio 검사](../evidence/skill-animation-20261213/README.md)에서 확인한다. 추가 보간의 실제 프레임 비용과 이동 중 가독성은 실기기에서 평가하고, 사용자가 직업별 무게와 방향을 구분할 수 있는지 관찰한다.
