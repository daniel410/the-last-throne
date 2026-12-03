# 본편 연속 진행과 지도 이동 검증

2026-12-03 · G5 · TLT-061~064, TLT-073/074 · QA

고정 빌드 `0.117.26`, 소스 `690d5d3073814d3f96cec7397b031c10c73fd3a0`, SHA-256 `eb969a0679549fea94f8408d53d3a88e9a92b516399b5a7e33bd0f7c101d8c51`을 사용했다. Studio `0.748.0.7481526`에서 로컬 복제 Place를 실행했다. 현재 빌드의 본편 범위는 Dawnspire에서 시작해 Deepwood → Gloamwood → Frozen Vale → Ember Caldera → Haunted Graveyard의 35장까지다. 마지막 장은 `HG-07` *Together We Bring Back the Light*다. 전체 기획의 The Fractured Crown 및 에필로그는 이 빌드의 실행 가능한 캠페인 목록에 없다. [고정 빌드 기록](../td-death-knight-20261129/build.json) · [후반 에픽 기획](../../epics-05-08-story-design.md)

## Studio 연속 진행

새 기사 한 명으로 Dawnspire에서 `Easy Solo`를 시작했다. 첫 출발에서 마지막 장까지 같은 원정으로 35개 맵의 서버 지역 인식과 239개 필수 목표 저장을 확인했다. 교전 239웨이브와 처치 1,238개를 처리했고 King Shaman과 Veyr의 방어막 및 각각의 연결 기둥 2개를 검증했다. `HG-07`에서 Crownheart 회수와 포탈 폐쇄를 저장한 뒤 클라이언트에 `THE CROWNHEART IS HOME`이 표시됐다. Dawnspire 복귀 후 저널에 35장 완료가 유지됐다. [Studio 결과](campaign-play.json) · [플레이 검증 스크립트](campaign-play.luau)

Studio 신규 영웅의 기본값인 레벨 10에서 출발해 레벨 32가 됐다. 진도 입력에는 검사용 위치 배치와 가속 처치를 사용했다. 전투의 엔진 사망 처리, 목표·대화·선택의 서버 저장과 다음 장 준비는 본 게임 런타임을 거쳤다. 표시된 144초는 자동화 실행 시간이다. 지도 도보는 별도의 엔진 검사에서 확인했다.

## 지도 이동

Studio R15 캐릭터가 연결 양쪽 지역의 중심 사이를 기본 안내 경로로 점프 없이 이동했다. 본편 순방향 34개, 에픽 도로의 역방향 4개, 선택 지형 연결 9개의 양방향 18개와 본편 결함 구간의 역방향 1개를 검사했다. **57방향 중 51방향이 통과하고 6방향이 멈췄다.** 에픽 간 도로 4개의 양방향 8회는 모두 통과했다. 선행 미완료 통행 차단·완료 후 해제와 저장 오류 시 재시도를 점검하는 기존 Studio 회귀도 112건 통과했다. [방향별 위치·충돌 결과](map-walk.json) · [통행·저장 회귀](../../../tests/epic-overland-service-native.luau)

| 기본 안내에서 멈춘 길 | 방향 | 충돌 지점 |
| --- | --- | --- |
| `HG-04 ↔ HG-05` | 본편 양방향 | `Workspace.Terrain`. 순방향 캐릭터 위치 약 `(689.3, 191.7, -16963.2)` |
| `DW-03 ↔ DW-S2` | 선택 양방향 | Elder Tree의 뿌리와 줄기 메시 |
| `FV-04 → FV-S2` | 선택 진입 | `Workspace.Terrain` |
| `EC-04 → EC-S2` | 선택 진입 | `Workspace.Terrain` |

정지 지점에서 Roblox `PathfindingService`로 별도의 우회 경로를 계산하자 6방향 모두 점프와 서버 위치 보정 없이 도착했다. 기본 목표 안내가 충돌물에 캐릭터를 유도하므로 이동 수용은 실패다. [방향별 우회 기록](map-walk.json) · [Roblox 길찾기 API](https://create.roblox.com/docs/reference/engine/classes/PathfindingService)

## 진도와 저장 규칙

레벨 1 새 기사로 원정 규칙 19의 Easy 전체를 서버 규칙에 입력했다. 실제 캠페인 전투 편성의 처치 보상과 필수 목표를 적용해 `DW-01`부터 `HG-07`까지 35장, 처치 1,238개, 레벨 30, 최종 포탈 닫힘과 프로필 재로딩을 확인했다. [검증 입력](level-one.lua) · [장별 결과](level-one.log)

기존 소스 회귀 12개 중 10개가 통과했다. `story-continuation`은 규칙 19에서 필수로 활성화된 확장 목표를 건너뛰어 `StoryLocked`를 반환했다. `story-region-handoff`는 현재 구현의 비동기 지역 준비 대신 발췌한 코드 조각에서 즉시 준비를 기대해 실패했다. [소스 회귀 로그](static-regressions.log)

## 수용 상태와 인계

본편 서버 진행과 Studio 결말은 통과했다. 기본 지도 안내는 위 네 연결의 여섯 방향을 수정하고 재검증해야 한다. 연속 수동 플레이, 게시 Roblox Player의 로비·배틀 Place 이동과 실제 저장 후 재접속, 멀티플레이·실기기·사용자 수용은 미검증이다. 테스트용 Studio 세션은 종료했다. 다음 담당은 지도·경로 담당 ENG와 재검증 QA다. G5와 TLT-073/074는 진행 중이다.

## 재현

저장소 루트에서 실행한다. Studio 플레이는 `StudioTestService`의 Solo 세션으로 실행하며 로컬 Place 복제 파일과 세션 저장을 사용한다. 맵 검사는 본편 선행을 완료한 상태로 경로별 출발 위치에 R15를 배치하고, 이후 이동은 `Humanoid:MoveTo`와 서버 지역 검사로 진행한다. [Roblox Studio 테스트 API](https://create.roblox.com/docs/reference/engine/classes/StudioTestService#ExecutePlayModeAsync)

```sh
qa_dir="$(mktemp -d)"
qa_source="$PWD/docs/evidence/campaign-e2e-20261203"
studio_bin="/Applications/RobloxStudio.app/Contents/MacOS/RobloxStudio"
cp builds/0.117.26/TheLastThrone-0.117.26.rbxlx "$qa_dir/Campaign.rbxlx"
"$studio_bin" --task RunScript --localPlaceFile "$qa_dir/Campaign.rbxlx" \
  --runScriptFile "$qa_source/campaign-play.luau" --outputFile "$qa_dir/campaign.log" --quitAfterExecution
"$studio_bin" --task RunScript --localPlaceFile "$qa_dir/Campaign.rbxlx" \
  --runScriptFile "$qa_source/map-walk.luau" --outputFile "$qa_dir/map.log" --quitAfterExecution
lua "$qa_source/level-one.lua"
```
