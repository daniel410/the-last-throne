# 0.117.27 고정 빌드

2026-12-05 · TLT-028/041/043/050 · ENG·QA

`origin/main`의 빌드 소스 `f51710ab998edc4a7300fbf7686e3c56a4fa118b`에서 단일 Place 파일 `builds/0.117.27/TheLastThrone-0.117.27.rbxlx`를 생성했다. 0.117.26 게시 소스 이후 계정 저장, 본편 진도, 체크포인트 이동·로딩, 필드 지도 모듈의 리팩토링을 포함한다. 원격 소스 커밋을 확인한 뒤 아래 명령으로 빌드했다. [리팩토링과 앞선 검증](../runtime-refactor-20261204/README.md)

```sh
python3 tools/build-game.py --source f51710ab --record docs/evidence/build-0.117.27-20261205/build.json
```

Rojo 7.7.1, Python 3.14.3, Git LFS 3.8.0을 사용했다. 콘텐츠 정의와 저장 스키마 파일, 자산 입력의 버전은 소스 커밋으로 고정했다. 빌드 도구가 참조 LFS 입력 25개의 바이트를 커밋된 포인터와 대조했다. 산출물은 27,751,101바이트, SHA-256은 `a7807fe0546255e070239fe5e924fc677f2a24c05bb4c3748b76c698116a74ad`다. [빌드 명령·입력·산출물 기록](build.json)

## 검증

- `python3 tests/single-build.spec.py --artifact builds/0.117.27/TheLastThrone-0.117.27.rbxlx`로 프로젝트 매핑, Place 역할 10건, 로딩 337건을 통과했다. XML에 포함된 리팩토링 모듈 5개의 소스를 빌드 커밋과 바이트 단위로 대조했다.
- 빌드에 사용한 고정 소스에서 Lua 5.5.1로 회귀 스위트 9개를 실행했다. 본편 모드 진행 4,269건, 레거시 재플레이 3,723건, 진도 이관 88건, 체크포인트 이동 8,356건, 로딩 28건, 지도 배치 36건, 인벤토리 276건, 저장 지연 66건, 원정 복귀 장애 17건을 통과했다. [회귀 스위트 경로](../runtime-refactor-20261204/README.md#소스와-문서-검증)
- Studio `0.749.0.7491426`의 Solo에서 빌드 복제본으로 새 기사의 Easy 본편 35장, 목표 239개, 결말 UI, Dawnspire 복귀 후 세션 진도를 확인했다. 3,756건을 통과했다. 복제본을 식별하는 표식만 Place에 추가했고, 검사용 위치 배치와 가속 처치를 사용했다. 원본 산출물의 해시를 확인하고 테스트 세션 종료를 확인했다. [테스트 스크립트](../campaign-e2e-20261203/campaign-play.luau) · [Studio 결과](campaign-play.json)

## 남은 수용과 담당

게시, Roblox Player의 Place 이동·실제 저장과 재접속, 실기기·멀티플레이·사용자 수용은 이 빌드에서 미검증이다. 다음 담당은 게시 테스트 환경을 사용하는 QA다. [현재 개발 상태](../../production/current-status.md)
