# 계정 저장·퀘스트 보상 코드 검토

2026-12-13 · TLT-041/017/030 · 기준 커밋 `3799138f`. [현재 상태](../../production/current-status.md) · [기술 계획](../../production/engineering-plan.md) · [QA 기준](../../production/qa-and-release-plan.md)

## 먼저 수정할 문제

### 1. 영웅 생성이 저장돼도 목록에서 누락될 수 있다 · TLT-041

[AccountStore.update](../../../src/server/Inventory/AccountStore.luau#L37)는 저장 호출 오류 시 같은 변환을 재시도한다. 첫 호출이 저장 후 응답만 잃으면 [Rules.addHero](../../../src/server/Inventory/InventoryRules.luau#L126)는 이미 있는 영웅 ID를 보고 `RequestConflict`를 반환한다. 모의 저장소에서 이때 저장된 영웅은 존재했지만 계정 캐시에는 없었다.

[로비 생성 처리](../../../src/server/Lobby/HeroSessionService.luau#L201)는 오류가 나면 명단 갱신 전에 반환한다. 계정 갱신으로 저장본을 다시 읽어도 로비의 별도 명단을 재구성하지 않는다. 재접속 전까지 생성한 영웅을 선택하지 못할 위험이 있다. 영웅 삭제나 중복 지급은 관측하지 않았다.

ENG는 동일한 서버 생성 ID·클래스의 재시도에서 기존 결과를 반환하고 다른 입력의 충돌은 유지한다. QA는 응답 유실 전후와 재접속 후에 명단·선택·초기 지급이 한 번만 반영되는지 확인한다.

### 2. 저장 결과가 불명확하면 로비 관리 기능이 잠길 수 있다 · TLT-041

[생성·선택](../../../src/server/Inventory/InventoryService.luau#L157)에서 세 번 모두 오류가 나면 `SaveUnknown`으로 계정을 무효화한다. 이때 갱신 대기 표시가 없다. 다른 대기 작업이 없는 일반 로비에서는 [주기 갱신 조건](../../../src/server/Inventory/InventoryService.luau#L677)을 충족하지 못하고 [영웅 관리와 시작](../../../src/server/Lobby/HeroSessionService.luau#L55)도 막힌다. 정적 분석 결과이며 실제 장애 주입은 남았다.

ENG는 소유권을 다시 확인한 뒤 저장된 명단과 선택을 동기화한다. QA는 저장 전 실패·저장 후 응답 유실·다른 서버의 소유권 획득을 분리하고, 기존 소유권이 유효한 경우에만 관리 기능이 복구되는지 확인한다.

### 3. 퀘스트 안내 XP와 원정 보상 계산이 다르다 · TLT-017

[퀘스트 창](../../../src/client/DeepwoodQuestBook.luau#L52)은 [표시 함수](../../../src/shared/DeepwoodQuestLog.luau#L106)에 규칙 버전을 전달하지만 XP에는 기본값을 쓴다. [원정 이벤트](../../../src/shared/AdventureRules.luau#L275)는 난이도·버전·회차를 넘겨 [지급 계산](../../../src/server/Inventory/InventoryRules.luau#L505)에 반영한다. 규칙 19, 첫 회차의 본편 35장 중 각 난이도에서 30장씩 달랐다.

| DW-01 | 안내 XP | 서버 계산 XP |
| --- | ---: | ---: |
| Easy | 140 | 98 |
| Hard | 140 | 286 |
| Insane | 140 | 344 |
| Hell | 140 | 450 |

ENG는 퀘스트 창과 지급 경로가 같은 원정 조건과 계산 함수를 쓰도록 한다. QA는 구버전 저장본·선택 임무의 기본 보상·Hell 반복도 대조한다. 이 검사는 표시 문자열과 지급 계산을 비교했다. 실제 지급 후 계정 잔액은 측정하지 않았다.

## 검증과 한계

- `src`의 서버 169개, 클라이언트 253개, 공유 176개, 로딩·캐릭터 각 1개를 포함해 `src/tests/tools/scripts` 네 디렉터리의 Lua·Luau 1,156개가 `luau-compile --null`을 통과했다. Python 263개 구문 컴파일, MJS 7개 `node --check`, Swift 1개 구문 분석도 통과했다. 정적 검사는 전수로 진행했고 수동 추적은 계정·보상·원정·영수증과 관련 UI를 중심으로 했다.
- Lua 5.5.1로 각 파일을 별도 프로세스에서 실행했다. 162개 중 129개 통과, 33개 실패. [실패 파일과 첫 오류](failures.tsv)에서 재검사 대상을 확인한다. 중간에 성공 메시지를 출력해도 종료 코드가 0이 아니면 실패로 집계했다.
- 예를 들어 `advanced-mode-damage`는 최신 규칙을 18로 고정하지만 현재는 19다. `battle-startup`의 대역에는 `StoryGateTemplates.prepare`가 없고 `pixelfx`는 `HeroActionStrokes`를 주입하지 않는다. QA는 이 대역과 버전별 기대값을 먼저 정리하고 `StoryLocked`, 보상·장비·표시 차이는 개별 재현한다. 33건을 모두 제품 결함으로 분류하지 않는다.
- 과거 증거·자산 내부 도구, Python 테스트 실행, Studio, 게시 클라이언트, 실기기, 사용자 수용은 이번 검증에서 제외했다. 제품 코드와 출시 게이트는 변경하지 않았다.

## 재현

저장소 루트에서 실행한다. [모의 검사](inspect.lua)는 검토 시점의 응답 유실 증상을 확인한다. 수정 후에는 정상 복구를 기대하도록 별도 회귀 검사를 작성한다. 일부 기존 검사가 결과 파일을 쓰므로 임시 경로에서 실행한다.

```sh
work=$(mktemp -d)
git archive 3799138f src tests scripts tools VERSION default.project.json battle.project.json | tar -x -C "$work"
cp docs/evidence/code-review-20261213/inspect.lua "$work/"
(
  cd "$work" || exit 1
  mkdir -p docs/evidence/hero-skills-20261104 logs
  lua inspect.lua
  find src tests tools scripts \( -name '*.lua' -o -name '*.luau' \) -print0 | xargs -0 luau-compile --null
  for f in tests/*.spec.lua; do
    lua "$f" >"logs/${f##*/}" 2>&1 || echo "$f"
  done
)
```
