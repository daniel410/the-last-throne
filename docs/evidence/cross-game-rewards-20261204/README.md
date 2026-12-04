# TD · TLT · LOT 보상 후속 검증

2026-12-04 · QA · TLT-045/050/084 관련. 세 게임의 출시 기록에 맞춘 소스 또는 빌드로 첫 구매, 코스별 보상, 신규 영웅 순수입을 검사했다.

| 게임 | 고정 입력 | 검증 수준 |
| --- | --- | --- |
| LOT | 비공개 게시 기록의 `v0.25.67`, `1b3eab983d14447f9d44710de2196a160c60eb5` | 실제 경기 서버·구매·장비 코드를 실행한 오프라인 멀티플레이 시뮬레이션 |
| TD | 비공개 게시 기록의 `v1.7.1`, `bf26d7770bab2f81d026dc01cd6de1fc8e644ad2` | 실제 웨이브·적·경로 코드를 실행한 고정 간격 시뮬레이션과 보상 지급 회귀 |
| TLT | 비공개 게시 기록의 `0.117.26`, `690d5d3073814d3f96cec7397b031c10c73fd3a0`. 서버 규칙 추가 검사 `477c78601d4a4693b0ef746446a513d98774a6bb` | 격리 Roblox Studio Solo 및 인메모리 지급·상점 규칙 |

## LOT 첫 웨이브 이전 구매

상대 진영의 같은 Lv1 영웅 둘을 각각 500 Gold와 50 Diamonds로 시작시켰다. 일반 3라인 Quick Battle과 플레이어 10명의 5대5 PvP 방을 오프라인으로 구성했다. 한쪽의 10 Diamonds 교환은 500 Gold를 추가했고 같은 경기의 재요청으로는 추가 지급되지 않았다. 아래 구매는 모두 서버 시계 0초, 미니언 0웨이브, 아군 우물에서 처리됐다. 첫 웨이브는 30초에 출발한다. [게시본 재현 결과](lot-published.tsv) · [경기 초반 안내](https://github.com/daniel410/league-of-throne/blob/1b3eab9833d14447f9d44710de2196a160c60eb5/docs/PlayerGuide.md#첫-웨이브)

| 영웅 | 교환 없이 시작 | 10 Diamonds 교환 후 시작 |
| --- | --- | --- |
| Swordsman | Forge Whetstone, 공격력 47, 최대 HP 750 | Forge Whetstone + Warden Cuirass, 공격력 47, 최대 HP 850 |
| Pyromancer | Arcane Spark, 주문력 14, 최대 MP 100 | Sage's Codex, 주문력 28, 최대 MP 128 |

별도의 경기 후반 조건에서 같은 Pyromancer에게 17,450 Gold를 부여했다. 8칸 계정은 6칸 계정보다 Runepiercer Codex와 Wither Codex를 더 장착해 주문력 **117 → 196**, 최대 HP **1,405 → 1,505**, 마법 관통 **0% → 25%**, 스킬 치유 감소를 얻었다. 6칸에서는 추가 구매가 거절됐다. 게시 소스와 검토 시점 소스에서 Quick Battle·PvP 방의 각 3개 시나리오가 동일하게 통과했고 경제 회귀 7묶음도 각각 통과했다. 실제 경기에서 아이템을 완성하는 시간과 승률 영향은 미측정이다. 다음 담당 ENG는 PvP의 골드 교환과 장비 칸 정책을 결정하고, QA는 같은 양측 계정 조건으로 회귀를 검증한다.

## TD Classic Hell과 Twin Gates

Forest, Snow, Cemetery, Volcano에서 같은 테마의 Classic Hell과 Twin Gates를 짝지었다. 둘 다 50웨이브, 기본 스폰 1,597마리와 보스 157마리였다. 솔로, 1배속, SKIP 미사용, 1/60초 간격으로 실행했다. 모든 적을 즉시 죽이는 조건과 무방어 조건은 모델의 양 끝을 확인하는 대조군이다. 구성된 지급량은 승리 시 실제 보상표에서 읽었다. 별도 인메모리 저장 회귀에서 맵 클리어 보상 17건과 경로·보상 통합 378건이 통과했다. [기존 경로 비교와 실측 조건](https://github.com/daniel410/throne-depense/blob/bf26d7770bab2f81d026dc01cd6de1fc8e644ad2/docs/evidence/map-route-reward-review-20261106/report.md#아직-판정할-수-없는-부분)

34개 시나리오에서 각 시도마다 전투 상태를 새로 만들었다. 즉시 처치 시 네 테마 모두 **31분 59.617초**로 같았고, 보상은 Classic Hell **50**, Twin Gates **100 Diamonds**였다. 무방어 시에는 모두 W3에 패배했고 Twin Gates의 왕좌가 테마에 따라 33.533~67.850초 먼저 무너졌다. [전체 시나리오](td-results.tsv)

Forest에서는 왕좌 반경 75스터드 안에서 0.25초마다 한 적을 타격하는 고정 방어를 추가했다. 적의 방어력·경로·보스 단계는 런타임 코드를 사용했다.

| 타격당 피해 | Classic Hell | Twin Gates |
| --- | --- | --- |
| 2,000 | 40:47.533 · W48 패배 · 0 Diamonds | 35:49.767 · W50 승리 · 100 Diamonds |
| 3,000 | 40:55.517 · W50 승리 · 시간당 73.30 Diamonds | 33:33.267 · W50 승리 · 시간당 178.81 Diamonds |

3,000 피해 조건에서 Twin Gates의 모델상 시간당 보상은 **2.44배**다. 이 고정 방어는 짧은 접근로에서 처치 마감이 앞당겨진다. 실제 플레이에서는 타워 배치·두 전선 대응·로비 복귀·저장 확정·재도전 시간의 영향이 남아 있다. 다음 담당 QA는 같은 영웅과 타워 편성으로 성공·실패를 모두 계측한다.

## TLT 신규 기사 순수입

고정 빌드의 로컬 복사본에서 Studio 전용 초기값만 운영 기준인 Lv1·0 Gold·0 Diamonds로 바꿨다. 계정은 Studio 세션 저장을 사용했다. Easy 솔로 필수 목표를 진행하며 엔진의 처치·퀘스트 완료 지급을 관찰했다. 위치 배치와 가속 처치를 사용했고, 상점 지출은 서버 인벤토리 구매·강화 함수로 처리했다. Studio **363개 검사**가 통과했다. [Studio 결과](tlt-studio.json) · [기존 진행 검사 방식](../campaign-e2e-20261203/README.md#studio-연속-진행)

| 완료 지점 | Easy 누적 Gold | Hard 누적 Gold | Easy Diamonds | Easy 강화 보석 |
| --- | ---: | ---: | ---: | ---: |
| DW-01 | 123 | 131 | 3 | 6 |
| DW-02 | 307 | 323 | 6 | 12 |
| DW-03 | 377 | 393 | 9 | 12 |
| DW-07 | 1,972 | 2,182 | 21 | 36 |

Studio는 Easy DW-01~03을 실행했다. Hard와 DW-07은 별도의 서버 규칙 검사다. 선택 퀘스트, 출석, 판매, 환전과 유료 구매는 표에서 제외했다. DW-03 이후 Dawnspire의 물약 두 개와 무기 +1 강화로 **Gold 100과 보석 2개**를 지출해 **277 Gold·9 Diamonds·보석 10개**가 남았다. 시작할 때 0 Gold로 소형 HP 물약을 사려는 요청은 거절됐고, 기본 소형 물약 3개는 이미 가방에 있었다. [규칙별 지급과 잔액](tlt-rules.tsv)

첫 장 Easy 전투는 처치 18과 완료 105 Gold를 줬다. 완료 보상 전에는 25 Gold 물약 값에 못 미쳤다. 첫 장 반복은 처치 18과 완료 18 Gold, 합계 **36 Gold**로, 소형 물약 한 개를 사용하면 **+11 Gold**, 두 개를 사용하면 **−14 Gold**다. 같은 테스트에서 다음 본편 DW-02 초회는 **+184 Gold**였다. 소모품은 가격 조건으로 계산했다. 실제 첫 30분의 완료 장·사용량, 선택 임무·귀환 시간, 수동 전투는 QA 후속이다. 물약·상점 316건, Gold 지급 8,321건, 강화 확률 2,869건이 통과했다. 별도 `reward-materials.spec.lua`는 이미 보고된 구 무기 fixture 오류에서 중단됐다. [기존 오류 기록](../campaign-review-fixes-20261107/README.md)

## 재현과 수용 범위

TLT 저장소 루트에서 다음을 실행한다. LOT과 TD는 표에 적힌 소스를 별도 디렉터리에 풀고 실행한다. `luau_bin`은 설치된 Luau CLI의 경로다.

```sh
qa_evidence="$PWD/docs/evidence/cross-game-rewards-20261204"
python3 "$qa_evidence/run-lot.py" "$lot_source" "$luau_bin" published-v0.25.67
(cd "$td_source" && TD_LUAU_BIN="$luau_bin" lua "$qa_evidence/run-td.lua" all)
lua "$qa_evidence/tlt-rules.lua"
python3 "$qa_evidence/run-tlt-studio.py"
```

게시 Roblox Player, 실제 DataStore 수령·재접속, 실기기 및 일반 플레이 소요 시간은 미검증이다. 공개·초대 접근이 가능한 별도 게시 테스트 계정은 확인되지 않았다.
