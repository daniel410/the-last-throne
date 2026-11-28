# Dawnspire 파티 아이콘 복원과 포탈 배너

2026-11-28 · TLT-053 / TLT-024 · G3 · ENG → QA

- 0.117.13의 로컬 격리본에서 EditableImage 경로를 끄자 PARTY 그림이 최대 23행의 대체 밴드로 표시됐다. 실제로 활성 밴드 45개를 확인했고 이름표는 정상 표시됐다. LoT의 내장 그림과 `td-party-icon.png`가 같은 일러스트임을 대조한 뒤, 기존 TD 자산 `135705589802868`의 원본 그림 영역을 직접 불러오도록 변경했다. [공유 원본 레지스트리](../../../assets/shared/td-asset-registry.json) · [기존 파티 진입 검증](../lobby-party-icon-20261126/README.md).
- TD의 `ExperiencePortal.lua`에 있는 280×84 목적지 배너를 기준으로 Dawnspire의 두 포탈 위에 공식 Experience 아이콘과 영문 제목·장르·개인 이동 안내를 나란히 배치했다. 가까이 접근하면 카메라를 향하고, 벽이나 구조물에 가려질 수 있다. 기존 서버 입력·이동 검증을 사용한다. [Experience 이동 계약](../../experience-integration.md#dawnspire--league-of-throne--throne-defense).
- 첫 빌드 0.117.14에서 지도 안내를 열면 공유 음영 함수를 찾지 못하는 회귀를 발견했다. 0.117.15에서 복구했고, 0.117.16에서 배너에 월드 가림을 적용했다. 최종 빌드의 아이콘 41개, 그리드와 지도 안내 2,172개, 포탈·시설·서버 입력 모의 검사 266개가 통과했다. 대장간 테스트의 `EconomyCatalog.category(nil)` 오류는 수정 후보와 변경 이전 0.117.13 모두에서 재현됐다. [초기 빌드](initial-build.json) · [2차 빌드](second-build.json) · [최종 빌드와 SHA-256](build.json) · [Studio 로그](native.log).
- 0.117.16의 격리된 Studio Play 클라이언트에서 PARTY와 두 공식 썸네일의 로드, 두 배너의 네 줄 표시, PARTY 클릭 후 **ADVENTURES**의 2·3·4인 모집 버튼을 확인했다. [League of Throne 포탈과 PARTY](league-of-throne.jpg) · [Throne Defense 포탈과 PARTY](throne-defense.jpg).
- QA 후속은 게시된 테스트 Experience의 Roblox Player에서 두 배너와 PARTY를 확인하고, 실제 포탈 이동과 모바일 실기기 가독성을 검증하는 것이다. 게시·실기기·사용자 수용은 미검증이며 G3 티켓은 열린 상태다.
