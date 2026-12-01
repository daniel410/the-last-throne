# TD Death Knight의 Haunted Graveyard 적용

2026-11-29 · TLT-033/064 · ART, ENG, QA · 0.117.26

TD의 11월 29일 제작본을 `HG-06` 왕릉 경비와 `HG-07` Veyr 최종 경비에 적용했다. 본체 3,005 tris, 룬 대검 2,817 tris, 23본 리그, 오른손 45도 그립 보정, `Idle`·`Walk`를 가져왔다. Roblox 런타임 모델·Blender·GLB·클립은 원본 SHA-256과 일치한다. 두 프로젝트 매핑은 같은 런타임을 사용한다. [원본·Roblox 자산 ID·해시](../../../assets/shared/td-death-knight-20261129/manifest.json)

RPG 전투 리그에 외형을 부착하고 실제 이동 거리로 보행 주기를 계산한다. `Dread Cut`과 `Delayed Cleave`의 준비·타격·회수, 경직·노출은 기존 서버 전투 상태에 맞춰 오른팔과 몸통을 움직인다. 검 끝 잔상은 변형된 오른손을 따라가며 해당 타격에 맞춰 켜진다. 클릭 선택은 본체 메시를 사용한다. 전투 판정과 피해는 기존 서버 리그가 처리하고, 새 템플릿이 누락되면 기존 Death Knight 외형을 사용한다. [공격 연출 근거](../../research/2026-11-29-death-knight-presentation.md)

The Last Throne과 Throne Defense 및 메시·이미지 4개의 Roblox 소유자가 동일한 사용자 `9156786071`임을 확인했다. 원본의 Restricted 공개 범위를 유지하며 동일 소유자의 자산 사용 규칙을 적용한다. [Experience 메타데이터](https://games.roblox.com/v1/games?universeIds=10773575153,10770905829) · [Roblox 자산 권한](https://create.roblox.com/docs/projects/assets/privacy#what-asset-privacy-controls)

## 검증

- 고정 소스 `690d5d3073814d3f96cec7397b031c10c73fd3a0`에서 Rojo 7.7.1로 빌드했다. 두 프로젝트 소스맵과 역할·로딩 347건, Haunted Graveyard 기존 자산·클립 정적 검사를 통과했다. 최종 GLB에서 검 정점 5,420개가 모두 오른손에 가중치 100%로 묶였다. TD 원본의 Studio 바인드 23개와 대기·보행 2,448 자세의 변환도 재현했다. [빌드와 해시](build.json)
- Studio Solo Easy에서 레벨 58 Knight와 진행 저널을 시험용으로 준비했다. `HG-06/knights` 및 `HG-07/guard`의 첫 교전에 스토리 서비스를 통해 진입했다. 둘 다 추격·보행, 공격 준비·타격·회수, 검 잔상, 몸통 클릭, 자산 4개 로드, 양방향 피해 및 피격 후 교전 복귀를 확인했다. [로컬 플레이 기록](studio-play.json)
- 독립 QA에서 새 스킨 56건, Haunted Graveyard 11종 모션 371,673건, 기존 무기 경로 4종 18공격·34타격을 통과했다. 새 스킨 검사에는 거리 기반 보행, 오른손 검 끝, Delayed Cleave의 두 번째 타격 방향과 잔상, 노출 복귀, 4개 자산 로드, 기존 외형 폴백을 포함했다. [새 스킨](native.log) · [지역 회귀](haunted-motion.log) · [기존 무기](monster-weapons.log)

Studio 네이티브 검사는 `0.117.26` 빌드와 `tests/td-death-knight-native.luau`, `tests/haunted-monster-motion-native.luau`, `tests/monster-weapon-hands-native.luau`를 Studio `--task RunScript`로 실행했다. 게시 클라이언트와 실기기 플레이, 사용자 미술 수용은 QA 후속이다. 0.117.26의 후속 비공개 게시 상태는 [릴리스 기록](../release-0.117.26-20261130/README.md)에서 확인한다.
