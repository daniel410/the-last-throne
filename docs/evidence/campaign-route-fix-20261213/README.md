# 본편·지도 경로 수정과 재검증

2026-12-13 · G5 · TLT-061~064, TLT-073/074 · ENG·QA

기본 안내에서 캐릭터를 막았던 본편 1개와 선택 지역 3개 연결을 수정했다. 이전 0.117.30의 충돌 좌표와 방향별 결과를 기준으로 재현했다. [수정 전 검증](../campaign-map-retest-20261213/README.md)

| 연결 | 수정 |
| --- | --- |
| `HG-04 ↔ HG-05` | Fallen Belfry와 Royal Gate 양쪽 입구에서 기존 바닥 위로 돌출된 Terrain을 걷어냈다. |
| `DW-03 ↔ DW-S2` | Elder Tree의 원본 모델과 뿌리·줄기 충돌을 유지해 Waterfall Quarry 접근로 옆으로 옮겼다. |
| `FV-04 ↔ FV-S2` | Blue Lake Return Route 입구의 Terrain 돌출을 걷어냈다. 재검사에서 드러난 SnowTree 충돌은 장식 배치에 안내 경로 여유 폭을 적용해 해결했다. |
| `EC-04 ↔ EC-S2` | Volcano Shaman Altar 입구의 Terrain 돌출을 걷어냈다. |

고정 빌드 `0.117.31`은 소스 `cd10969da771a61f060b38c7ab2ccb53e9430adc`에서 Rojo 7.7.1로 만들었다. Roblox Studio `0.750.0.7502041`에서 게시 ID가 없는 Place 복사본을 실행했다. [빌드 입력·도구·해시](build.json)

## 검증

- Studio 지도 검사에서 R15 캐릭터가 기본 안내를 따라 57방향 모두 도착했다. 본편 순방향 34개, 에픽 사이 도로의 역방향 4개, 선택 연결의 양방향 18개, `HG-05 → HG-04` 역방향을 포함한다. 점프와 서버 위치 보정은 모두 0회였다. [방향별 결과](map.json)
- Studio Solo Easy에서 새 기사로 Dawnspire 출발부터 `HG-07`까지 35장, 필수 목표 239개, 적 1,238개, King Shaman과 Veyr의 방어막 단계 및 Crownheart 회수·포탈 폐쇄를 확인했다. 결말 UI가 표시됐고 Dawnspire 복귀 후 세션 진도가 유지됐다. 3,768개 검사를 통과했다. 목표 도달에 위치 배치를 사용하고 전투 처치를 가속했다. [본편 결과](campaign.json)

- 연속 도보 검사에서 R15 한 명이 `DW-01`에서 `HG-07`까지 본편 지도 35곳과 연결 34개를 순서대로 통과했다. 첫 배치 후 점프, 위치 재배치, 서버 위치 보정은 0회였다. 에픽 5개를 미리 생성하고 각 연결의 진도 조건을 순서대로 설정했다. 평지 88, 통로 32 studs/s로 가속한 시험 시간은 413초였다. [연속 도보 결과](continuous-walk.json)
- Lua 5.5.1에서 본편 안내 경로 8,791건, 지도 안내 105,907건, 전투 경로 77,381건과 관련 회귀를 통과했다. 레벨 1 새 기사의 진행 규칙을 적용해 35장, 처치 1,238회, 레벨 30에 도달했다. 고정 Place로 역할 10건과 도착 로딩 337건을 통과했다. [레벨 1 결과](level-one.log) · [규칙 검사](../campaign-e2e-20261203/level-one.lua) · [Place 검사](../../../tests/single-build.spec.py)

연속 수동 플레이, 게시 Roblox Player의 Place 이동·실제 저장·재접속, 멀티플레이와 실기기는 이번 검사 범위에 포함되지 않았다. 기획된 이후 에픽과 에필로그는 구현된 35장 범위 밖이다. 다음 수용은 게시 테스트 환경에서 QA가 맡는다.

## 재현

저장소 루트에서 고정 빌드의 복사본에 각 스크립트를 별도로 실행한다. [방향별 지도 검사](../campaign-e2e-20261203/map-walk.luau) · [본편 Solo](../campaign-e2e-20261203/campaign-play.luau) · [연속 도보](../../../tests/campaign-continuous-walk-native.luau)

```sh
route_qa_dir="$(mktemp -d)"
studio_bin="/Applications/RobloxStudio.app/Contents/MacOS/RobloxStudio"
cp builds/0.117.31/TheLastThrone-0.117.31.rbxlx "$route_qa_dir/Campaign.rbxlx"
"$studio_bin" --task RunScript --localPlaceFile "$route_qa_dir/Campaign.rbxlx" \
  --runScriptFile "$PWD/docs/evidence/campaign-e2e-20261203/map-walk.luau" \
  --outputFile "$route_qa_dir/map.log" --quitAfterExecution
```
