# 저장소 문서 검토와 정리

2026-11-29 · TLT-DOC-REVIEW-20261129 · DIR/QA · 문서 정리

- [현재 상태](../../production/current-status.md)를 후보·양쪽 게시 확인·Place별 이후 작업·남은 수용으로 줄였다. 0.117.18은 배틀 47 게시와 로비 124 저장을 각각 기록했다. [게시 근거](../boss-music-rotation-20261128/README.md)
- [상품](../../items-and-monetization.md), [로비 지갑](../../production/lobby-economy-and-expeditions.md), [난이도](../../production/difficulty-rewards-and-entry-plan-2026-11-02.md), [전직과 스킬](../../class-advancement-and-skill-trees.md), [스탯](../../character-stats.md)을 현행 계약과 소스에 맞췄다. 대체된 가격표·초기 배율·전직 시험안·후보 이력은 고정 Git 기록에서 조회한다.
- 보류 후반 26개 시나리오와 4개 지역 확장안에서 반복 규칙을 기존 공통 문서로 통합했다. 고유 목표표·영어 원고와 완료 조건은 각 시나리오에서 확인한다. [후반 공통 계약](../../epics-05-08-content-contract.md) · [지역 확장 공통 기준](../../production/epic-story-map-expansion-2026-11-07.md#지역별-확장-공통-기준)
- 끊긴 저장소 링크·앵커 26개를 정리했다. Git에서 제외된 로컬 빌드 22개는 경로를 그대로 기록하고 기존 해시·빌드 기록을 연결했다. 작업 트리에서 기존에 빠진 자산을 참조한 7개 링크는 자산이 존재하는 고정 커밋을 가리킨다.

## 검증

- 저장소의 기존 Markdown 1,414개에서 링크, 제목 앵커, 반복 문단을 정적으로 검사했다. 정리 대상 본문은 현행 계약과 관련 결정·소스·검증 기록을 대조했다. 기준 커밋에서는 추적 대상 경로 24개와 제목 앵커 2개가 끊겼고 정리 후 검사에서 모두 해소했다. 저장소 외부 사이트와 형제 저장소 107개 경로는 별도 범위다.
- 후반 26개 문서의 제목·목표표·영어 원고·완료 결과와 기존 증거 문서 본문을 전후 대조했다. 갱신한 고정 Git 링크의 커밋·경로를 `git cat-file`로 확인했다. `git diff --cached --check`를 통과했다.
- Lua 5.5.1에서 경제·초회 Diamonds·보상 배율·Gold·4난이도 진행과 이관·Robux 영수증·리셋·전직·스킬·스탯의 기존 11개 테스트가 통과했다. 합계 20,949개 검사를 통과했으며, 초회 Diamonds 검사는 3,180개였다. 소스 카탈로그의 3/5/7/10 Diamonds와 영웅당 875개·4영웅 총 3,500개, RPG 상품 ID, 첫 임무 입장 및 Lv1/5/10 슬롯을 직접 대조했다.
- `lua tests/difficulty-level-free.spec.lua`는 현행과 수정 전 커밋 `672821d4`의 분리 실행에서 모두 24행의 구 캠페인 저널 대역이 `CampaignModeProgress`의 `Incompatible` 검증에 걸려 중단됐다. 현행 4난이도 진행 검사는 통과했다. [후속 입장 검사 수정과 재검증](../difficulty-admission-regression-20261129/README.md)

미검증은 Studio·게시 클라이언트·실계정 구매·실기기·사용자 수용이다. 이번 작업은 Markdown으로 한정했으며 게임 소스·VERSION·태그·Roblox 게시와 기존 티켓 수용 상태는 유지했다.

다음 담당은 제품 사양의 갱신을 맡는 DIR/PLAN과, 기존 난이도 검사의 대역 갱신 및 게시 원정 수용을 맡는 ENG/QA다.
