# FV-S1 지면과 TD 몬스터 교전 검증

2026-11-28 · TLT-062/064 · ENG/QA · [고정 빌드 0.117.21](../td-quadrupeds-20261128/build.json)

FV-S1 지면 실패는 기존 검사에서 캠페인 재배치 전 좌표 `(-310, 68, -5300)`를 사용해 발생했다. 지면 검사를 프로덕션 월드와 같은 `CampaignContent.region('FV')` 좌표와 `CampaignBounds` 높이를 사용하도록 수정했다. 실제 FV-S1 중앙 `(-412.85, 92, -8937.90)`에서 충돌 가능한 `SnowGround`가 높이 92에 잡혔다. FV-03 연결로를 포함한 지역 내 9개 연결로는 각각 11개 지점에서 조사했다. [이전 좌표 결과](old-coordinate.log) · [지면 회귀 검사](../../../tests/frozen-vale-native.luau)

Studio Solo Play의 서버에서 프로덕션 `CampaignWorld`로 Frozen Vale과 Haunted Graveyard를 만들고 `DeepwoodService`로 각 교전을 시작했다. 테스트용 기사 Lv58의 진행 상태와 King Ice Bear 앞 웨이브의 처치 기록을 메모리에 넣었다. 클라이언트는 게임과 같은 몬스터 모션과 피격 표시 모듈을 구동했고, `Humanoid:MoveTo`와 게임의 기본 공격 입력으로 반격했다. [서버 시험](../../../tests/td-quadruped-encounters-play.server.luau) · [클라이언트 시험](../../../tests/td-quadruped-encounters-play.client.luau)

| 몬스터 | 교전 · 웨이브 | 추격 이동(stud) | 공격 · 회수 자세 변화 표본 |
| --- | --- | ---: | ---: |
| Ice Wolf | `FV-03:wolves` · 1 | 17.05 | 52 · 19 |
| Ice Bear | `FV-03:bear` · 1 | 15.57 | 13 · 8 |
| King Ice Bear | `FV-Q3:guardian` · 2 | 2.04 | 31 · 9 |
| Hellhound | `HG-05:hellhounds` · 1 | 15.88 | 28 · 14 |

네 종 모두 메시와 텍스처가 로드됐고 추격 중 다리 본이 움직였다. 서버의 공격 준비, 타격, 회수 상태에서 클라이언트 자세 변화를 관측했다. 영웅과 몬스터 양쪽에 서버가 실제 피해를 적용했고, 각 몬스터는 영웅의 반격을 받은 뒤 전투를 재개했다. 프레임 수는 관측 표본이며 타격 시간이나 애니메이션 길이를 뜻하지 않는다. [Studio Play 구조화 결과](play.json)

Frozen Vale 전체 격리 Studio 회귀는 지면·연결로·모션·본편 저장·선택 퀘스트와 `SaveUnknown` 및 `Busy` 재시도를 포함해 **4,463건 통과**했다. 단일 빌드 역할 10건과 로딩 337건도 통과했다. [Frozen Vale 전체 엔진 결과](frozen-native.json)

후속 수정으로 `frozen-vale.spec.lua` 569건과 `campaign-reorder.spec.lua` 1,873건을 통과했다. Frozen Vale 검사는 기본 저널의 필수 목표로 진행한다. 캠페인 재배치 검사는 과거 저장을 실제 계정 변환에 통과시키고, Easy 재도전이 반복 보상과 자체 후속 교전을 유지하는 동안 미완료 Gloamwood 본편이 보존되는지 검사한다. 모드별 과거 재도전 3,723건, 저장 변환 88건, XP 및 레벨 요건 301,935건도 통과했다. [Frozen Vale Lua 검사](../../../tests/frozen-vale.spec.lua) · [캠페인 재배치 Lua 검사](../../../tests/campaign-reorder.spec.lua)

별도 `campaign-expansion.spec.lua`는 최초 완료 Gold의 기존 19,170 고정값 검사에서 중단됐다. 해당 스위트와 게임 규칙은 이번 수정 범위 밖이며 후속 점검 담당은 QA다.

## 재현

```bash
run-in-roblox --place "$PWD/builds/0.117.21/TheLastThrone-0.117.21.rbxlx" \
  --script "$PWD/tests/frozen-vale-native.luau"
python3 tools/prepare-td-quadruped-play.py --output /tmp/tlt-td-quadruped-play.luau
/Applications/RobloxStudio.app/Contents/MacOS/RobloxStudio --task RunScript \
  --localPlaceFile "$PWD/builds/0.117.21/TheLastThrone-0.117.21.rbxlx" \
  --runScriptFile /tmp/tlt-td-quadruped-play.luau \
  --outputFile /tmp/tlt-td-quadruped-play.log --quitAfterExecution
```

교전 검증은 로컬 Studio의 Solo Easy 조건이다. QA 후속은 게시 클라이언트와 실기기에서의 플레이 및 시각 수용이다. 이번 변경은 테스트·증거에 적용했으며 빌드 0.117.21의 바이트를 그대로 사용했다. [Studio Solo 실행 API](https://create.roblox.com/docs/reference/engine/classes/StudioTestService#ExecutePlayModeAsync)
