# 현재 개발 상태

소스 버전은 루트 [VERSION](../../VERSION)이 정본이다. 아래 게시 정보는 저장소에 남은 확인 기록 기준이다.

| 확인 범위 | 상태 | 근거 |
| --- | --- | --- |
| 개발 브랜치 고정 빌드 | 0.117.46에서 네 영웅의 공격에 맞춰 몬스터 반동과 피격 섬광, 파편, 피해 숫자를 조정했다. | [기사·드워프의 오크 피격 비교와 Studio 검증](../evidence/throne-bound-impact-20261221/README.md) · [도끼날 방향](../evidence/dwarf-axe-grip-20261220/README.md) |
| 최신 공개 게시 | 0.117.42, 로비 131·배틀 58. 운영 기준에 확정 강화와 대장간 변경을 반영했다. | [게시본 대조와 공개 등급](../evidence/release-0.117.42-20261218/README.md) |
| Roblox Player의 로비 진입 검증 기록 | 0.115.33에서 Dawnspire 입장과 기존 영웅 표시를 확인했다. | [해당 Player 확인](../evidence/release-0.115.33-20261121/README.md) |

## 남은 수용

- **구버전 원정 · TLT-050/expand-contract.** 진행 중이던 원정에서 새 순찰 목표가 차단되는 문제를 수정했다. Studio와 게시 테스트 클라이언트에서 이어하기와 재접속을 확인한다. [Lua 회귀 검사](../evidence/expedition-regression-20261213/README.md)
- **계정·보상 · TLT-041/017.** 영웅 명단 저장 복구와 퀘스트 보상 표시를 수정했다. Studio UI와 게시 클라이언트의 저장 장애·재접속 검증이 남았다. [변경과 회귀 검사](../evidence/roster-quest-fixes-20261213/README.md)
- **원정·저장 · TLT-041/053.** 고정 후보에서 탐색 저장과 복귀 장애 복구를 검증했다. 게시 테스트 Experience에서 실제 3인 출발·왕복·재접속, 저장 장애와 부분 이동 실패를 확인한다. TD·League of Throne 포탈의 실제 클라이언트 이동도 별도로 확인한다. [저장·이동 장애 검증](../evidence/code-review-fixes-20261128/README.md) · [정식 출시 실행 계획](../planning/09.md#정식-출시-실행-계획) · [Experience 이동 계약](../experience-integration.md)
- **본편 · G5.** 0.117.31의 Studio 지도 검사에서 본편 순방향 전체와 선택 연결 등을 포함한 57방향이 통과했다. Solo 자동화에서 5에픽 본편 35장과 Dawnspire 복귀 후 세션 진도를 확인했다. 연속 수동 완주, 게시 클라이언트 이동·저장·재접속과 사용자 미술 수용이 남아 있다. [본편·지도 재검증](../evidence/campaign-route-fix-20261213/README.md) · [본편 줄거리](campaign-context-review-2026-11-10.md)
- **전투·온보딩·기기 · G4/G7.** 0.117.23에서 전투 타이밍 39건을 통과했다. 튜토리얼 후보에서는 엘프 전투에서 대장간 +1 강화 연습까지 Studio로 확인했다. 게시 클라이언트에서 실제 입력·지연, 네 클래스와 1~4인 및 AI 동행, 터치·패드 실기기와 성능을 수용한다. [전투 타이밍](../evidence/k0-timing-recovery-20261129/README.md) · [튜토리얼 검증](../evidence/training-tutorial-20261126/README.md) · [QA 계획](qa-and-release-plan.md)
- **상품·음향 · G7.** 실제 계정의 Robux 구매·재접속 후 지급, 게시 클라이언트의 지역·로딩·보스곡 청취를 확인한다. [상품·영수증 증거](../evidence/commerce-review-20261125/README.md) · [음악 검증과 게시 진행](../evidence/boss-music-rotation-20261128/README.md)

우선순위와 개별 수용 조건은 [백로그](../../backlog.md)에서 확인한다. 작업별 검증 결과는 `docs/evidence/`에서 작업ID나 기능명으로 찾는다. [이전 상태 기록](https://github.com/daniel410/the-last-throne/blob/21f35ef42a02e06cad52666434ee398706732502/docs/production/current-status.md)
