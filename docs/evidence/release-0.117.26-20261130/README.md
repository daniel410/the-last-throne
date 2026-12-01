# 0.117.26 비공개 게시

2026-11-30 · TLT-REL-20261130 · ENG → QA

고정 소스 `690d5d3073814d3f96cec7397b031c10c73fd3a0`의 단일 빌드 `TheLastThrone-0.117.26.rbxlx`를 The Last Throne Experience `10773575153`에 게시했다. 게시 전후 파일 SHA-256이 고정 빌드와 일치했다. Studio에서 검증한 로컬 파일을 새 세션에 열고 두 기존 Place를 각각 선택했다. 기존 비공개 설정을 유지했다. [고정 빌드](../td-death-knight-20261129/build.json)

| Place | Place ID | 게시 버전 | Studio 성공 시각 (EST) |
| --- | --- | --- | --- |
| The Last Throne Battles | `129388473517823` | 52 | 20:25:41 |
| The Last Throne | `70829337938054` | 127 | 20:26:26 |

## 게시 검증

- Studio가 배틀 게시 시 요청한 자산 사용 권한을 대상 Experience에 연결했다. Studio 로그의 `PublishSuccessful`과 Creator Dashboard의 **Show published only**에서 둘 다 확인했다. [로비 게시 이력](https://create.roblox.com/dashboard/creations/experiences/10773575153/places/70829337938054/version-history) · [배틀 게시 이력](https://create.roblox.com/dashboard/creations/experiences/10773575153/places/129388473517823/version-history)
- 성공 표시 후 Studio가 각 Place에서 스크립트 업로드 HTTP 429를 543건 기록했다. Studio CLI로 양쪽 게시 버전 52·127과 고정 로컬 파일을 읽어 스크립트의 경로·클래스·소스 바이트 길이·두 체크섬을 대조했다. 603개가 모두 일치했고 빈 스크립트는 0개였다. 당시 로비의 후속 저장 버전 128은 게시 전용 목록에 없었다. [Place 버전과 스크립트 대조](verification.json)
- 실제 산출물 기준 로비·배틀 역할 10건, 입장 로딩 337건, 프로젝트 호환 매핑이 통과했다. [Death Knight Studio 전투 검증](../td-death-knight-20261129/README.md)

릴리스 태그 `v0.117.26`은 고정 빌드의 소스 커밋을 가리킨다. 다음 담당 QA는 게시 Roblox Player의 로비 입장, 원정 출발·복귀, 저장·재접속, 실기기 화면과 음향을 확인한다.
