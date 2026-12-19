# TLT-044 확정 강화 게시와 공개 등급 설명

2026-12-18 EST. The Last Throne 공개 Experience의 로비 131과 배틀 58에 확정 강화·대장간 메뉴·도움말을 게시했다. 릴리스 소스는 `d29fa2e54651dd6f050cd8d5ff7a5d0bc02bf517`, 태그는 `v0.117.42`이다.

- 게시 전 로비 129와 배틀 56의 스크립트·부품 지문을 대조하고 기준 빌드 0.117.31에서 강화 변경을 가져왔다. 두 로컬 빌드의 2,724개 인스턴스 중 스크립트 소스 7개만 달라졌다. [빌드 및 비교 기록](https://github.com/daniel410/the-last-throne/blob/86062c1c/docs/evidence/guaranteed-enhancement-release-20261218/README.md)
- 고정 빌드로 격리 Studio 검사 4,508건, 상점 서비스의 응답 유실 재시도와 3종 화면 크기에서의 메뉴 검사를 통과했다. [Studio 로그](native.log)
- 새 Studio 세션에서 검증된 로컬 빌드를 열고 같은 Experience의 두 기존 Place를 선택했다. Studio가 요청한 자산 사용 권한을 해당 Experience에 부여했다. Creator Dashboard의 게시 전용 이력에서 로비 131, 배틀 58을 확인했고 두 게시본의 스크립트 604개를 각각 고정 빌드와 대조했다. [게시본 대조 결과](verification.json)
- Creator Dashboard의 등급 설문에서 일반 디지털 상품 구매를 유지하고 유료 무작위 구매 응답을 No로 바꿔 제출했다. 제출 후 글로벌 등급은 Mild였으며 실제 공개 상세에는 Fear (Repeated/Mild), Violence (Repeated/Mild)만 표시됐다. 지역별 IARC 재배정 상태는 확인 당시 Pending이었다. [공개 상세](https://www.roblox.com/games/70829337938054/The-Last-Throne) · [등급 설정](https://create.roblox.com/dashboard/creations/experiences/10773575153/content-rating)
- QA 후속은 게시 Player에서 직접 강화·재접속과 실기기 입력을 확인하는 것이다.
