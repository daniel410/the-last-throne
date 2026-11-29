# TD 사족보행 몬스터 4종 연결

2026-11-28 · TLT-005/033/062/064 · ENG · 고정 빌드 0.117.21

Throne Defense의 `MESHY-QUADRUPEDS-20261128` 런타임과 대응하는 Idle/Walk 모듈 4개를 바이트 단위로 복제했다. Ice Wolf는 같은 날 교체된 흰 귀 버전이다. Frozen Vale의 Ice Wolf·Ice Bear·King Ice Bear와 Haunted Graveyard의 Hellhound가 스토리 교전에서 각 스킨을 생성한다. [모델·원본 Roblox ID·클립 SHA-256](../../../assets/shared/td-quadrupeds-20261128/manifest.json)

13본 스킨을 RPG 전투 리그에 연결하고 이동 거리로 원본 보행의 진행률을 계산한다. 대기 자세는 TD 원본이며, 공격 시 기존 RPG의 공격 시계·몸통 자세·엉덩이 회전을 사용한다. 경직·노출·대기 복귀도 RPG 전투 상태를 따른다. King Ice Bear는 TD의 모델 외형을 사용하고, 마법 표시용 소켓은 RPG에서 계속 제공한다. [서버 외형](../../../src/server/World/TdQuadrupedAppearance.luau) · [클라이언트 스킨 모션](../../../src/client/TdQuadrupedMotion.luau)

두 Experience와 실제 참조하는 Mesh·Image 8개의 소유자가 모두 계정 `9156786071`임을 공개 Roblox 메타데이터에서 확인했다. 동일 소유자의 Restricted 자산 사용 규칙을 적용했다. [Experience 소유자](https://games.roblox.com/v1/games?universeIds=10773575153,10770905829) · [Roblox 자산 권한 규칙](https://create.roblox.com/docs/projects/assets/privacy#what-asset-privacy-controls)

## 검증

- [고정 빌드](build.json)의 Rojo 계층에서 4종의 13본 부모·자식 관계, 실제 메시·텍스처 ID, 네 클립 모듈의 SHA-256, Git LFS 모델 SHA-256을 확인했다. `tests/single-build.spec.py --artifact builds/0.117.21/TheLastThrone-0.117.21.rbxlx`의 역할 10건과 로딩 337건도 통과했다.
- 격리 Studio에서 `run-in-roblox --place builds/0.117.21/TheLastThrone-0.117.21.rbxlx --script tests/td-quadrupeds-native.luau`로 스토리 템플릿과 게임 모션 컨트롤러를 실행했다. 212건 통과로 앞 방향·발 위치·거리 기반 보행·공격/노출/대기 복귀·전투 루트와 HP·메시/텍스처 로드 8건을 확인했다. [엔진 로그](native.log)
- 같은 Studio 빌드에서 Haunted Graveyard 모션 371,714건과 Frozen Vale 모션 3,545건이 통과했다. Frozen Vale 모션 검사는 지역 검사에서 월드/저장 구간을 제외하고 모션 구간을 실행했다. [Haunted Graveyard 로그](haunted.log) · [Frozen Vale 모션 로그](frozen-motion.log)

- Frozen Vale 전체 지역 검사는 변경 전 0.117.20과 이번 0.117.21 모두 `FV-S1` 지면 검사에서 중단됐다. 전체 지역·저장 검사는 QA 후속이다. [이전 빌드](frozen-baseline.log) · [이번 빌드](frozen-full.log)

## 후속 수용

Roblox Place는 게시 전이다. 게시 테스트 클라이언트의 정상 교전·시각 품질·실기기 수용은 QA가 확인한다.
