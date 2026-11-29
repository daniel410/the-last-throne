# 상위 난이도 입장 회귀 검사 수정

2026-11-29 · TLT-050/084 · ENG/QA

기준 커밋 `381eaff0`의 `difficulty-level-free.spec.lua`는 공통 저널의 `main`만 올리고 해당 스토리의 목표·완료 기록을 채우지 않았다. 난이도별 저널을 구성하는 서버 코드가 이 상태를 검증할 때 `Incompatible`로 중단됐다. [최초 재현 기록](../document-review-20261129/README.md)

입장 검사는 실제 목표 전이로 만든 저널을 선택 난이도에 적용하고 계정 형식을 검증한다. Hard의 Easy 미완료 입장과 Insane/Hell의 같은 임무 이전 난이도 선행을 확인한다. 다른 난이도의 진도만 있는 영웅은 이야기 잠금을 통과하지 못한다. 비전투 본편 장도 선행을 충족하면 입장하며, 첫 임무는 저장 규칙 1~19의 Lv1 출발과 재합류를 확인했다. [테스트](../../../tests/difficulty-level-free.spec.lua) · [난이도별 캠페인 계약](../../production/campaign-mode-progress-2026-11-15.md)

## Lua 5.5.1 검증

| 명령 | 결과 |
| --- | --- |
| `lua tests/difficulty-level-free.spec.lua` | 947건 통과 |
| `lua tests/campaign-mode-progress.spec.lua` | 4,269건 통과 |
| `lua tests/campaign-mode-migration.spec.lua` | 88건 통과 |
| `lua tests/difficulty-reward-rates.spec.lua` | 2,162건 통과 |
| `lua tests/expedition-departure.spec.lua` | 42건 통과 |

`difficulty-enhancement.spec.lua`는 포함된 입장 검사 947건을 통과한 뒤 23행의 기존 스토리 완료 도우미에서 `StoryLocked`로 중단됐다. `381eaff0`의 분리 실행에서 이미 재현한 입장 검사 호출만 건너뛰어 같은 행에서 재현했다. 다음 담당은 종합 검사의 스토리 완료 도우미를 점검할 ENG/QA다.

검증은 로컬 Lua에서 수행했다. Studio, 게시 클라이언트, 실제 재접속과 실기기는 미검증이다. 커밋 범위는 입장 테스트와 증거이며 기존 티켓 상태를 유지한다.
