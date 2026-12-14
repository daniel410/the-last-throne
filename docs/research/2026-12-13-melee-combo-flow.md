# 기사·드워프의 기본 공격 사이 동작

2026-12-13 확인 · TLT-005/055/084 · RES → ENG·QA

[기사 지정 구간의 기존 관찰](2026-11-15-knight-wide-combo.md)과 [드워프 3타 결정](2026-11-14-dwarf-three-hit-basic.md)을 유지한다. 이번에는 각 타격이 끝나는 자세, 연타를 멈췄을 때의 복귀와 다음 타격의 준비 동작을 조사했다.

| 공개 자료 | 확인한 내용 | 적용 판단 |
| --- | --- | --- |
| [Diablo III 수도사, Way of the Hundred Fists](https://eu.diablo3.blizzard.com/en-us/class/monk/active/way-of-the-hundred-fists) | 룬마다 첫 공격의 이동, 두 번째의 연타, 세 번째의 전방 효과처럼 서로 다른 단계를 강조한다. | 세 동작의 역할을 구분한다. 기사의 낮은 끝자세에서 올려베기를 잇고 세 번째는 가로베기의 폭을 유지한다. |
| [World of Warcraft 본편 7.3 전투 애니메이션 개발기](https://news.blizzard.com/en-us/article/20946579/patch-7-3-new-combat-animations-its-magic) | Legion 근접 개편의 목표와 7.3 주문 동작에서 반응성·무게감을 조율한 과정을 설명한다. | 서버 타이밍을 고정하고 접촉 전후의 움직임만 조정한다. 주문 사례에서 근접 3타의 프레임 수를 추정하지 않는다. |
| [Lost Ark 글로벌 2025년 4월 패치, Berserker](https://www.playlostark.com/en-us/news/articles/april-2025-update-release-notes) | Finish Strike의 후속 행동 시점과 Lights Out의 마지막 공격 애니메이션 속도를 각각 다뤘다. | 후속 동작의 연결과 타격 자체의 속도를 나눠 평가한다. 입력 허용 시간은 유지한다. |
| [Guild Wars 2 전사 기술 목록, 커뮤니티 위키](https://wiki.guildwars2.com/wiki/List_of_warrior_skills#Axe) | 한손 도끼의 Chop 계열이 3단계로 이어지고 단계별 타수가 다르다. | 드워프는 내려치기·되받기·큰 마무리의 리듬을 구분한다. 추가 타격이나 피해는 도입하지 않는다. |

문서에서 확인한 설계 사례다. 경쟁작 영상을 새로 프레임 분석하거나 현행 패치의 동작 시간을 측정하지 않았다. 각도·경로는 TLT 소유 모션과 Studio의 R6/R15 관절 측정에서 도출했다.

## 최소 실험과 위험

기존에는 드워프가 매번 도끼 손잡이를 대기 방향으로 풀고 기사 마지막 가로베기 후에는 같은 자세로 멈췄다. 두 체형의 팔 구조 차이로 한쪽에서 좋은 자세가 다른 쪽에서 회전량을 늘릴 수 있다. 기본 공격에만 각 체형별 연결 자세를 두고, 입력 중단 시 손과 장비를 함께 내린다. 다음 타격은 기존 서버 시작 시각이 들어와야 재생한다.

[Studio 비교와 수용 범위](../evidence/melee-combo-flow-20261213/README.md)에서 단독 공격 대비 연타 시 접촉점, 회수 중 장비 이동, 속도별 중단·재시작, 방패 간섭과 지면 여유를 확인한다. 실제 입력·보행 중의 타격감은 별도 사용자 수용 범위다.
