# 현재 개발 상태

소스 버전은 루트 [VERSION](../../VERSION)이 정본이다. 아래 게시 정보는 저장소에 남은 확인 기록 기준이다.

| 확인 범위 | 상태 | 근거 |
| --- | --- | --- |
| 최신 고정 빌드 | 0.117.30에서 연속 더블 점프와 지연된 위치 갱신에 따른 착지 보정을 수정했다. | [이동 검증](../evidence/player-air-roll-continuous-20261207/README.md) · [빌드 명세](../evidence/player-air-roll-continuous-20261207/build-0.117.30.json) |
| 최신 비공개 게시 | 0.117.26, 로비 127·배틀 52. 두 게시 버전의 스크립트를 고정 빌드와 대조했다. | [게시와 스크립트 검증](../evidence/release-0.117.26-20261130/README.md) |
| Roblox Player의 로비 진입 검증 기록 | 0.115.33에서 Dawnspire 입장과 기존 영웅 표시를 확인했다. | [해당 Player 확인](../evidence/release-0.115.33-20261121/README.md) |

## 남은 수용

- **구버전 원정 · TLT-050/expand-contract.** 진행 중이던 원정에서 새 순찰 목표가 차단되는 문제를 수정했다. Studio와 게시 테스트 클라이언트에서 이어하기와 재접속을 확인한다. [Lua 회귀 검사](../evidence/expedition-regression-20261213/README.md)
- **계정·보상 · TLT-041/017.** 고정 빌드 이후 소스에서 영웅 명단 저장 복구와 퀘스트 보상 표시를 수정했다. Studio UI와 게시 클라이언트의 저장 장애·재접속 검증이 남았다. [변경과 회귀 검사](../evidence/roster-quest-fixes-20261213/README.md)
- **원정·저장 · TLT-041/053.** 고정 후보에서 탐색 저장과 복귀 장애 복구를 검증했다. 게시 테스트 Experience에서 실제 3인 출발·왕복·재접속, 저장 장애와 부분 이동 실패를 확인한다. TD·League of Throne 포탈의 실제 클라이언트 이동도 별도로 확인한다. [저장·이동 장애 검증](../evidence/code-review-fixes-20261128/README.md) · [정식 출시 실행 계획](../planning/09.md#정식-출시-실행-계획) · [Experience 이동 계약](../experience-integration.md)
- **본편 · G5.** 0.117.27 자동화 Studio Solo에서 5에픽 본편 35장과 Dawnspire 복귀 후 세션 진도를 확인했다. 0.117.26 지도 검증에서 에픽 간 도로 4개는 양방향으로 통과했다. `HG-04 ↔ HG-05`와 선택 연결 3개의 기본 안내가 충돌물에 닿는다. 연속 수동 완주, 게시 클라이언트 이동·저장·재접속과 사용자 미술 수용이 남아 있다. [본편 진행 검증](../evidence/build-0.117.27-20261205/README.md#검증) · [지도 이동 검증](../evidence/campaign-e2e-20261203/README.md) · [본편 줄거리](campaign-context-review-2026-11-10.md)
- **전투·온보딩·기기 · G4/G7.** 0.117.23에서 전투 타이밍 39건을 통과했다. 튜토리얼 후보에서는 엘프 전투에서 대장간 +1 강화 연습까지 Studio로 확인했다. 게시 클라이언트에서 실제 입력·지연, 네 클래스와 1~4인 및 AI 동행, 터치·패드 실기기와 성능을 수용한다. [전투 타이밍](../evidence/k0-timing-recovery-20261129/README.md) · [튜토리얼 검증](../evidence/training-tutorial-20261126/README.md) · [QA 계획](qa-and-release-plan.md)
- **상품·음향 · G7.** 실제 계정의 Robux 구매·재접속 후 지급, 게시 클라이언트의 지역·로딩·보스곡 청취를 확인한다. [상품·영수증 증거](../evidence/commerce-review-20261125/README.md) · [음악 검증과 게시 진행](../evidence/boss-music-rotation-20261128/README.md)

우선순위와 개별 수용 조건은 [백로그](../../backlog.md)에서 확인한다. 작업별 검증 결과는 `docs/evidence/`에서 작업ID나 기능명으로 찾는다. [이전 상태 기록](https://github.com/daniel410/the-last-throne/blob/21f35ef42a02e06cad52666434ee398706732502/docs/production/current-status.md)
