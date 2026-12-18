# 무기에서 시작하는 스킬 동작과 효과

TLT-033/057/059 · 2026-12-18 확인 · WoW를 주 기준으로 삼고 디아블로의 공격 형태와 강도 차이를 참고했다. [직전 모션 조사](2026-12-13-skill-animation.md)에서 다룬 회수에 이어, 준비만 봐도 사격 방향과 주문의 성격을 읽을 수 있는지 살폈다.

## 플레이와 시연에서 확인한 것

YouTube 공개 영상의 해당 구간을 무음으로 표본 추출했다. 시각은 원본 영상 기준 근삿값이다. 편집된 플레이와 개별 기술 시연을 구분했다. 겹치는 효과의 시전자나 피해 수치는 추정하지 않았다.

| 영상과 표본 | 관찰 | 적용 |
| --- | --- | --- |
| WoW Dragonflight · ZucoWoW [분노 전사 던전 플레이 14분 44초부터](https://www.youtube.com/watch?v=J6x6CWHAQVs&t=884s) 약 10초 | 큰 적 아래의 붉은 경계 안팎에 짧은 호와 여러 색의 피격 효과가 겹친다. | 기사 회전 궤적을 짧게 남기고 바닥 원판의 중앙을 흐리게 한다. |
| WoW Legion 7.3 · [Blizzard Arcane Missiles 시연](https://www.youtube.com/watch?v=i2nFMCg_GDg) 0~6초 | 손 주변과 표적 쪽의 빛이 분리되며 중간을 휜 궤적이 잇는다. | Mana Bolt에 지팡이 끝으로 감겨 드는 선을 두고 별도 발사체와 이어 준다. |
| WoW Legion 7.3 · Wowhead [Frostbolt 10초부터](https://www.youtube.com/watch?v=P9opNjoMiBo&t=10s) 약 9초 | 카메라가 멀어져도 손 근처 청백색 점들이 보인다. | 냉기에는 각진 결정을 모은다. 손에서 나가는 Ice Shard는 손에 초점을 둔다. |
| Diablo III 시즌 13 · [다발 사격 대균열 플레이 1분 36초부터](https://www.youtube.com/watch?v=hX98jhIQXU4&t=96s) 약 9초 | 약 1분 40~41초에 한 점에서 여러 밝은 선이 부채꼴로 뻗고 이후 다른 효과와 섞인다. | 다발은 활에서 펼치고 정밀은 좁힌다. 아군에게 보이는 다발 준비선은 양 끝과 가운데를 남긴다. |
| Diablo IV · [선조의 망치 빌드 전투 1분 16초부터](https://www.youtube.com/watch?v=Q6V9qRmIbgU&t=76s) 약 9초 | 지면에 낮은 흙빛 충격이 번진다. 교전 중 큰 청색 벽이 겹쳐 캐릭터의 팔이 가려지는 구간도 있다. | 드워프가 들어 올릴 때와 내려찍을 때의 방향을 나눈다. 바닥의 기존 균열과 외곽은 보존한다. |

## 제작 근거와 시험

- [Blizzard의 Legion 7.3 제작 기록](https://news.blizzard.com/en-us/article/20946579/patch-7-3-new-combat-animations-its-magic)은 준비 동작을 점차 키우면서 기존 연사 구조를 보존한 사례를 설명한다. [WoW 2025년 12월 19일 수정 내역](https://worldofwarcraft.blizzard.com/en-us/news/24245107/hotfixes-16-de-diciembre-de-2025)은 설정에 따른 주문 밀도 완화를 다룬다. 여기서는 소유자와 아군의 장식 밀도에만 차이를 뒀다.
- Diablo III [Multishot](https://kr.diablo3.blizzard.com/en-us/class/demon-hunter/active/multishot)과 [Seismic Slam](https://kr.diablo3.blizzard.com/en-gb/class/barbarian/active/seismic-slam)은 각각 다발과 전방 충격을 설명한다. [Diablo IV 2021년 12월 개발 기록](https://news.blizzard.com/en-us/article/23746639/diablo-iv-quarterly-updatedecember-2021)은 강도에 따라 구성 요소를 개별 조정한다. 우리 게임에서는 궁극기의 준비선 두께와 상체 동작에 차이를 두며 사거리는 그대로 둔다.
- 글로벌 Lost Ark [2022년 5월 디스트로이어 소개](https://www.playlostark.com/en-gb/news/articles/lost-ark-academy-destroyer-class)에서 묵직한 준비와 빠른 이동을 구별했다. [Roblox Trail 지침](https://create.roblox.com/docs/effects/trails)에 따라 기존 무기 양 끝의 잔상 수명을 동작별로 조정했다. 타사 영상·원본 자산은 배포하지 않는다.

ENG는 기존 장비와 판정 시간을 유지한다. QA는 일반 공격 복귀, 중단, 양 체형 방패와 포격, 한 번의 시전에 중복 효과가 없는지 검사한다. 밝은 배경의 가는 선, 좁은 화면에서 동료 주문과 적 예고가 겹치는 경우, 실기기 성능은 별도 확인한다. 위 영상으로 현행 라이브 버전의 수치나 동등한 품질을 판정하지 않는다.
