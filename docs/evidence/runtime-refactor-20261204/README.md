# 계정 저장·본편 진도·체크포인트 리팩토링 검증

2026-12-04 · TLT-028/041/043/050 · ENG·QA · 비교 기준 `16c42687d5daee19a70b61e2df053c3ae52ea472`

| 경로 | 변경 |
| --- | --- |
| 계정 저장 | 동일 토큰·epoch의 소유권 검사와 이전 이동의 해제 기록 검사를 공통화했다. 쓰기·닫기의 만료 조건과 기존 소유자의 갱신 조건을 각 경로에 명시했다. |
| 본편 저널 | 난이도별 완료 영수증 복원과 미완료 목표 이관을 분리했다. 기존 저널과 건별 갱신에 같은 장 식별 규칙을 사용한다. |
| 체크포인트 | 서버가 지역 준비 후 이동 자격을 다시 확인하는 순서를 드러냈다. 클라이언트는 입력을 가리는 화면과 목적지별 스트리밍 결과를 각각 추적한다. |
| 필드 지도 | 낮은 화면과 일반 화면의 배치를 한 번씩 적용한다. 지도 배치 800개 상태에서 변경 전후의 최종 값을 대조했다. |

독립 리뷰에서 저장·복귀 중 소유권 변경, 이전 저널 이관, 체크포인트 교체와 지연된 스트리밍 결과를 확인했다. 로딩 준비 검사에서 유효하지 않은 거리 값을 기존과 같이 거부하도록 비교 조건을 맞췄다.

## 소스와 문서 검증

- `luau-compile --null`로 `src/`의 Luau·Lua 파일 599개를 컴파일했다. Rojo 7.7.1 소스맵에서 변경 모듈 5개의 실행 위치를 확인했다.
- Lua 5.5.1로 난이도별 본편 진행 4,269건, 레거시 재플레이 3,723건, 진도 이관 88건, 체크포인트 8,356건, 로딩 28건, 지도 배치 36건, 인벤토리 276건, 저장 지연·응답 유실 66건, 원정 복귀 장애 17건을 통과했다. [모드 진행](../../../tests/campaign-mode-progress.spec.lua) · [레거시 재플레이](../../../tests/campaign-mode-legacy-replay.spec.lua) · [진도 이관](../../../tests/campaign-mode-migration.spec.lua) · [체크포인트](../../../tests/checkpoint-travel.spec.lua) · [로딩](../../../tests/checkpoint-loading.spec.lua) · [지도 배치](../../../tests/checkpoint-map-layout.spec.lua) · [인벤토리](../../../tests/inventory.spec.lua) · [저장](../../../tests/campaign-save-latency.spec.lua) · [복귀](../../../tests/expedition-outage.spec.lua)
- 전체 `tests/*.spec.lua` 161개를 비교했다. 변경 전후 모두 128개가 통과했고 33개는 같은 첫 오류로 실패했다. 전체 실행에서 기준본의 난이도별 Diamonds 검사가 180초 제한에 걸렸다. 별도로 제한을 늘려 다시 실행한 결과 기준본과 변경본 모두 3,180건을 통과했다. [원정 규칙 오류 예시](../../../tests/advanced-mode-damage.spec.lua) · [본편 진행 오류 예시](../../../tests/story-continuation.spec.lua) · [Diamonds 검사](../../../tests/difficulty-diamonds.spec.lua)
- Markdown 6개의 상대 링크·제목 앵커와 코드 펜스를 확인했다. 기술 계획에 실제 Rojo 구조를 반영했고, QA의 초기 정적 검사 기록은 기존 보고서로 연결했다. 가방과 백로그는 승인된 장신구 자동 장착 사양을 참조한다.

## Studio 엔진 검증

Studio `0.748.0.7481526`에서 0.117.26 고정 Place의 로컬 복제본을 열었다. 변경 모듈 5개의 `Source`를 검사 시작 시 메모리에 적용했다. [기존 고정 빌드](../td-death-knight-20261129/build.json)

| 검사 | 결과 |
| --- | --- |
| 난이도별 진도 소비자 | 저널·지도·필드 장식 64건 통과. [테스트](../../../tests/campaign-mode-consumers-native.luau) |
| 필드 지도 | 배치·지역 전환·체크포인트 선택 444건 통과. [테스트](../../../tests/deepwood-atlas-native.luau) |
| 계정 권리 | 지원권의 응답 유실과 동일 요청 복구 18건 통과. [테스트](../../../tests/support-pass-service-native.luau) |
| 체크포인트 목적지 | 서버가 검증한 영웅 식별자 전달과 `CFrame` 2건 통과. 전체 구형 검사는 변경 전후 모두 `authored onward route`에서 실패해 서버 이동 사례를 따로 실행했다. [테스트](../../../tests/story-obstacles-travel-native.luau) |
| 본편 연속 진행 | Studio Solo에서 새 기사의 Easy 본편 35장, 239개 필수 목표, 결말 UI와 Dawnspire 복귀 후 저널을 확인했다. 3,772건 통과. 검사용 위치 배치와 가속 처치를 사용했다. [검증 스크립트](../campaign-e2e-20261203/campaign-play.luau) · [Studio 결과](campaign-play.json) |

## 커밋 재검증

커밋 `477c7860`과 직전 커밋을 별도 소스 트리에서 비교했다. 핵심 Lua 검사 22개 중 양쪽에서 19개가 통과했다. 기존 실패 3개는 같은 첫 오류를 재현했다. 현재 시작 장비와 비교값을 사용한 임시 장신구 검사에서는 슬롯 우선순위·가득 찬 가방 교환·중복 요청·전투 중 거부 89건을 통과했다.

Studio 복제 Place에 커밋에서 꺼낸 변경 모듈 5개를 메모리에 적용했다. 저널·지도·지원권과 함께 체크포인트 버튼 배치 25건, 포털 16건, 에픽 통행·장애 복구 112건을 확인했다. 본편 연속 진행을 재실행해 35장·필수 목표 239개·결말 UI·Dawnspire 복귀를 확인했다. 3,776건 통과. [지도 배치](../../../tests/checkpoint-map-native.luau) · [포털](../../../tests/checkpoint-portal-native.luau) · [에픽 통행](../../../tests/epic-overland-service-native.luau)

Studio Solo에서 새 기사로 `DW-01`을 완료하고 실제 클라이언트의 체크포인트 요청을 보냈다. 미완료 지역 이동 거부 2건, 이미 준비된 지역 이동, 준비 중 취소, 준비 뒤 도착을 확인했다. 준비 필요 상태와 오류는 주입했다. 클라이언트에서 로딩 화면과 입력 차단이 표시되고 해제됐다. 서버에서 도착 좌표를 확인했고 이동 전후 진도와 보상이 같았다. Dawnspire 복귀 뒤 `DW-01` 완료가 유지됐다. 175건 통과. [체크포인트 결과](checkpoint-play.json)

검증용 Studio 세션은 실행 후 종료했다. 기존 비공개 게시 기록의 빌드 소스는 `690d5d30`이다. 고정 Place의 모듈 5개가 그 소스와 일치한다. 이번 재검증 대상 `477c7860`의 Roblox Player 검증에는 별도 게시 후보가 필요하다. [비공개 게시 검증](../release-0.117.26-20261130/README.md)

## 남은 수용과 담당

QA가 게시 테스트 Roblox Player에서 Place 이동과 재접속 저장을 확인한다. 실제 DataStore·MemoryStore·Teleport 장애, 멀티플레이, 터치·패드 실기기, 사용자 수용은 이번 검증 범위 밖이다. 관련 게이트의 상태는 [현재 개발 상태](../../production/current-status.md)를 따른다.
