# 그레이브야드 보스 교체 및 에픽 최종 보스 비교

2026-12-18 · TLT-064 · [0.117.39 로컬 빌드](build.json) · 소스 `fad79021`

![에픽별 본편 최종 보스 5종과 왕릉 Royal Death Knight](epic-final-bosses.jpg)

본편 각 에픽의 마지막 전투에 등장하는 보스는 차례대로 King Shaman, Widow Queen, Queen Ice Elf, Inferno Overlord, Veyr다. 비교 컷에는 HG-06의 Royal Death Knight도 포함했다. 모든 모델은 같은 거리에서 본편 크기로 촬영했다.

- HG-06은 기존 `sovereign` 목표의 Lich Sovereign을 `DeathKnightBoss`로 교체한다. 표시 이름은 Royal Death Knight다. 외형은 9.98스터드고 기존 왕릉 경비의 검 예고를 재사용한다. 보스의 체력 구간마다 공격 순서, 검기 방향, 반격 시간이 달라진다. 왕릉 경비와 최종전 호위는 일반 Death Knight다.
- HG-07의 Veyr는 TD Lich Sovereign 외형과 지팡이 동작을 쓴다. 검기 모양의 예고는 Throne Sigils로 표시한다. 지팡이 끝의 충전 연출을 연결하고 기존 교전 거리, 피해 영역과 왕좌 방어막 조건을 유지했다.
- [Diablo IV 전투 효과 개발 글](https://news.blizzard.com/en-gb/article/23746639/diablo-iv-quarterly-updatedecember-2021), [World of Warcraft의 보스 시전 타임라인](https://worldofwarcraft.blizzard.com/en-us/news/24244455/), [Lost Ark 카제로스 공격 예고 업데이트](https://www.playlostark.com/en-us/game/releases/ends-of-the-abyss)를 참고했다. 데스나이트의 검을 들어 올리는 준비 자세와 이어지는 바닥 경고를 활용해 같은 적을 상대로 배운 대응을 왕릉 보스전에서 이어갈 수 있게 했다.

## 검증

- 왕릉 목표 ID와 퀘스트 보상은 유지했다. 이전 Lich Sovereign 전투와 새 전투의 호환 규칙, 난이도, 파티 크기 조합을 비교해 웨이브, 처치 ID, 체력·피해, 처치 XP·골드가 일치했다.
- 로컬 Studio에서 신규 전투·외형 6,799건, 일반 데스나이트 60건, 서버 공격 1,368시전, 서버·클라이언트 예고 기하 7,015건을 통과했다. [결과 발췌](native.log)
- 정적 검사는 스토리 1,060건, 패턴 3,717건, 전투 프로필 61,194건, 보스 기믹 23,696건, 크기 24종을 통과했다.

다음 QA는 HG-06 및 HG-07 전체를 실제 플레이해 검과 지팡이 연출의 가독성 및 장치 진행을 확인한다. Roblox 게시, 게시 클라이언트, 실기기와 사용자 수용은 미검증이다.
