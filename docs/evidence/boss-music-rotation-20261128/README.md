# 두 번째 보스 교전곡 연결

2026-11-28 · TLT-BOSS-BGM-ROTATION-20261128 · ENG · 소스 교대와 Studio 로드 확인

첨부 MP3를 **The Grave Bell Tolls**로 Roblox에 등록하고 The Last Throne `10773575153`에 `Use` 권한을 부여했다. 오디오 자산은 새 `102337245019777`과 기존 The Iron Bell Tolls `121793004717937`이다. [입력 해시·권한과 Studio 결과](manifest.json)

클라이언트는 첫 보스 교전에 The Iron Bell Tolls를 우선하고 이후 새 교전마다 두 곡을 번갈아 선택한다. 서버 스냅샷의 교전 시작 시각으로 같은 목표의 재시도를 구분한다. 로딩이나 거리 이탈 후 같은 교전으로 돌아오면 배정했던 곡을 이어 듣는다. 첫 선택 시 한 곡만 준비돼 있으면 그 곡을 선택하고, 두 곡이 모두 준비되지 않았으면 지역곡으로 넘어간다. 보스전이 끝나면 현재 지역곡으로 복귀한다. [음악 정책](../../../src/shared/DeepwoodMusicPolicy.luau) · [음악 컨트롤러](../../../src/client/K0BackgroundMusic.luau)

## 검증

- 원본 44.1 kHz 스테레오 MP3를 끝까지 디코딩했다. Open Cloud 자산은 `Active`·`Approved`였고 Experience 권한 부여는 성공 1개, 오류 0개였다.
- TLT 시작 Place `70829337938054`의 Studio Edit에서 새 곡과 기존 보스곡의 임시 Sound를 확인했다. 둘 다 `Success`, `IsLoaded=true`였고 새 곡의 로드 길이는 원본과 일치했다. 확인 후 임시 Sound를 제거했다.
- 음악 정책·에픽 배경음악·늦은 스토리 Remote·입장 로딩 회귀가 통과했다. 발급 ID·루프, 새 교전 교대, 같은 시도의 중단과 이어 재생, 같은 목표의 새 시도, 미준비 곡 대체와 지역곡 복귀를 소스 대역에서 확인했다. 체크포인트 이동과 리스폰 회귀도 통과했다.
- `story-region-handoff.spec.lua`의 `epic handoff prepares the road and keeps the hero in place` 단언은 기준 커밋 `b33511fb`를 별도 디렉터리에서 실행해도 같은 위치에서 실패했다.

## 0.117.18 단일 빌드

TLT-BOSS-BGM-ROTATION-20261128-BUILD · 입력 커밋 `250e9c3f84015449d9ea2a0dcd6cc986696bc31a` · Rojo 7.7.1

`python3 tools/build-game.py --source 250e9c3f84015449d9ea2a0dcd6cc986696bc31a --record docs/evidence/boss-music-rotation-20261128/build-0.117.18.json`으로 `builds/0.117.18/TheLastThrone-0.117.18.rbxlx` 단일 파일을 생성했다. 파일은 27,107,652바이트다. [빌드 명령·SHA-256·정적 검증](build-0.117.18.json)

빌드 XML에서 스크립트 594개를 읽었고, 음악 정책 두 사본, 클라이언트 음악, 입장 로딩, 서버 교전 코드가 입력 커밋과 일치했다. 사용된 LFS 입력 23개의 SHA-256을 대조했다. 고정 입력에서 음악 정책, 지역곡·보스 교대, 늦은 스토리 Remote 및 입장 로딩 테스트가 통과했다.

## 0.117.18 비공개 게시 진행

2026-11-28 · TLT-BOSS-BGM-ROTATION-20261128 · ENG → QA

| 대상 | Place ID | Studio 작업 | Creator Dashboard 확인 (EST) |
| --- | --- | --- | --- |
| The Last Throne Battles | `129388473517823` | `Publish As` | 게시 버전 47, 18:31 |
| The Last Throne | `70829337938054` | `Save to Roblox As` | 저장 버전 124, 18:32. 기존 게시 버전 121 |

Studio가 두 작업에 성공을 표시한 뒤 스크립트 업로드에 HTTP 429를 반환했다. 배틀 게시본 47과 로비 저장본 124를 별도 Studio 편집 세션에 다시 열었다. 두 Place 모두 스크립트 경로·클래스·소스 길이·두 체크섬을 정렬해 대조했고 스크립트 594개가 고정 빌드와 일치했다. 빈 소스는 0개였다. 로컬 빌드의 SHA-256도 게시 작업 전후 일치했다. [빌드 해시와 Place별 기록](build-0.117.18.json)

다른 프로젝트의 실행 중인 Studio 테스트 세션이 화면 제어에 연결되어 로비의 최종 `Publish`가 대기 중이다. ENG가 로비 게시와 릴리스 태그를 마무리하고, QA가 게시 클라이언트 원정 이동과 실제 보스 교전 청취 및 효과음 균형을 확인한다.
