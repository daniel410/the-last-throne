# Deepwood 개울 물결

2026-11-28 · TLT-061/DW/creek-current · 로컬 빌드 0.117.17

League of Throne의 Deepwood에서 사용하는 수면 잔물결, 중간 물살, 물가 포말을 옮겼다. 원본의 192×80 텍스처 생성 코드와 색, 수면 0.21회/초 및 포말 0.53회/초 스크롤 속도를 사용했다. TLT의 기존 개울 폭에 맞춰 효과 폭과 물가 위치를 조정했다. 굽이 양쪽이 같은 접점을 쓰며, 상류부터의 거리로 텍스처 위상을 이어 붙인다. 클라이언트는 공통 서버 시간을 기준으로 나중에 로드된 효과의 위상을 맞춘다. 참조는 League of Throne 커밋 `914b798`의 `game/server/RegionalWaterway.luau`와 `game/client/RiverVisuals.luau`다.

적용 위치는 `DW-01_exp_1`, `DW-01_exp_2`, `DW-Q1_exp_1`이다. 각 개울은 기존 수면 여섯 면과 징검돌 세 개 위에 수면 잔물결 6개, 중간 물살 4개, 물가 포말 3개를 그린다.

## 검증

- `rojo sourcemap default.project.json`에서 서버·클라이언트 모듈이 기본 프로젝트에 포함되는 것을 확인했다. 물결 텍스처 생성·변환 코드는 League of Throne 원본과 바이트 단위로 일치했다. 고정 소스 `b5ec098c`에서 빌드했다. [빌드 기록](build.json)
- 격리한 Roblox Studio에서 [개울 검사](../../../tests/deepwood-creek-surface-native.luau)를 실행했다. 세 곳의 수면 높이와 징검돌, 장식의 비충돌, 하류 방향과 속도, 공유 접점의 폭과 텍스처 위상을 확인했다. `CampaignWorld.create(1)` 실행 후 실제 월드에서 각 13개씩 39개가 생성됐으며, 39개 모두 생성된 텍스처를 받았다. 초기 로딩 이후 같은 태그로 추가된 효과에 텍스처가 적용되는 것도 확인했다.
- `DW-01_exp_1`의 고정 카메라에서 물결을 켠 화면 두 장과 끈 화면 한 장을 캡처했다. 시간차 화면의 징검돌 왼쪽 수면 표본에서 870픽셀 중 498픽셀은 RGB 채널 하나 이상에서 밝기 값이 6을 넘게 바뀌었다. [Studio 비교 화면](studio-comparison.png)

게시 클라이언트, 플레이어 조작, 실기기, 사용자 수용은 미검증이다. 생성 이미지 사용이 제한될 경우 Roblox 내장 텍스처로 같은 방향의 흐름을 표시한다. 다음 담당은 환경 아트와 QA이며 게시 테스트에서 원본 텍스처 적용과 플레이어 카메라의 가독성을 확인한다. [Roblox EditableImage 권한](https://create.roblox.com/docs/reference/engine/classes/EditableImage)
