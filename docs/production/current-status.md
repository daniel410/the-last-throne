# 현재 개발 상태

소스 버전은 루트 [VERSION](../../VERSION)이 정본이다. 아래 게시 정보는 저장소에 남은 확인 기록 기준이다.

| 확인 범위 | 상태 | 근거 |
| --- | --- | --- |
| 최신 고정 후보 | 0.117.25에서 Gunner Shot 장착과 영웅 기술 음향을 검증했다. | [고정 빌드 및 Studio 검증](../evidence/hero-skill-audio-20261129/README.md) |
| 두 Place에 같은 빌드를 게시하고 Player에서 로비 진입을 확인한 기록 | 0.115.33, 로비 118·배틀 43. Dawnspire 입장과 기존 영웅 표시를 확인했다. | [비공개 게시와 Player 확인](../evidence/release-0.115.33-20261121/README.md) |
| 이후 Place별 작업 | 0.117.18은 배틀 47 게시·로비 124 저장을 확인했다. 당시 로비 게시 버전은 121이었고 후보의 로비 게시가 대기 중이었다. | [Place별 상태와 고정 빌드 대조](../evidence/boss-music-rotation-20261128/README.md#011718-비공개-게시-진행) |

## 남은 수용

- **원정·저장 · TLT-041/053.** 고정 후보에서 탐색 저장과 복귀 장애 복구를 검증했다. 게시 테스트 Experience에서 실제 3인 출발·왕복·재접속, 저장 장애와 부분 이동 실패를 확인한다. TD·League of Throne 포탈의 실제 클라이언트 이동도 별도로 확인한다. [저장·이동 장애 검증](../evidence/code-review-fixes-20261128/README.md) · [정식 출시 실행 계획](../planning/09.md#정식-출시-실행-계획) · [Experience 이동 계약](../experience-integration.md)
- **본편 · G5.** 5에픽 본편 35장과 선택 임무 12개가 소스에 있으며, 신규 영웅의 연속 완주·저장·지역 이동과 사용자 미술 수용이 남아 있다. Frozen Vale 지면과 네 사족보행 몬스터의 교전은 로컬 Studio에서 확인했다. [본편 줄거리](campaign-context-review-2026-11-10.md) · [Frozen Vale 및 사족 교전](../evidence/fv-s1-quadruped-play-20261128/README.md)
- **전투·온보딩·기기 · G4/G7.** 0.117.23에서 전투 타이밍 39건을 통과했다. 튜토리얼 후보에서는 엘프 전투에서 대장간 +1 강화 연습까지 Studio로 확인했다. 게시 클라이언트에서 실제 입력·지연, 네 클래스와 1~4인 및 AI 동행, 터치·패드 실기기와 성능을 수용한다. [전투 타이밍](../evidence/k0-timing-recovery-20261129/README.md) · [튜토리얼 검증](../evidence/training-tutorial-20261126/README.md) · [QA 계획](qa-and-release-plan.md)
- **상품·음향 · G7.** 실제 계정의 Robux 구매·재접속 후 지급, 게시 클라이언트의 지역·로딩·보스곡 청취를 확인한다. [상품·영수증 증거](../evidence/commerce-review-20261125/README.md) · [음악 검증과 게시 진행](../evidence/boss-music-rotation-20261128/README.md)

우선순위와 개별 수용 조건은 [백로그](../../backlog.md)에서 확인한다. 작업별 검증 결과는 `docs/evidence/`에서 작업ID나 기능명으로 찾는다. [이전 상태 기록](https://github.com/daniel410/the-last-throne/blob/21f35ef42a02e06cad52666434ee398706732502/docs/production/current-status.md)
