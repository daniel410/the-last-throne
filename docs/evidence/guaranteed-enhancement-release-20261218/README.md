# TLT-044 · 게시 기준 후보에서 만든 확정 강화 빌드

0.117.31 소스 `cd10969d`에 확정 강화와 대장간 설명·검사 변경을 반영했다. 빌드 0.117.42의 소스는 `d29fa2e54651dd6f050cd8d5ff7a5d0bc02bf517`이다. [빌드 기록](build.json)

- 두 로컬 RBXLX의 전체 인스턴스 2,724개를 이름 경로·클래스·직렬화된 속성으로 비교했다. 추가·삭제는 0개다. 바뀐 속성은 모듈 7개의 Source뿐이다. 대상은 EnhancementGuide, EnhancementPractice, EnhancementView, InventoryService, AdventureText, Enhancement, EquipmentTransactions다.
- Lua에서 장비·9단계 4,233개, 확정 강화·저장 복구 92개, 재료 교환·비용 183개, 난이도 진입 947개, 난이도·강화 121개, DEX·보조 장비 130개, 장비 계열 514개, 재료 보상 41개 검사를 통과했다.
- `python3 tests/single-build.spec.py --artifact builds/0.117.42/TheLastThrone-0.117.42.rbxlx`로 역할 10개, 도착 로딩 337개, 프로젝트 마운트와 실제 산출물의 역할·설정·로딩을 확인했다.
- 이 기록의 검증 범위는 로컬 소스·빌드다. 실제 게시 기준 일치 확인, Studio 실행, 게시·등급 설문·실기기 수용은 별도로 기록한다.
