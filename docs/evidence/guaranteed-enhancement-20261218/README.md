# TLT-044 대장간 확정 강화 검증

빌드 0.117.41, 소스 dc52ecc8. 무기·방어구·장신구가 같은 강화 처리기를 사용한다. 다음 단계와 비용을 확인한 뒤 확정하면 서버가 비용, 장비 단계와 영수증을 한 계정에 함께 저장한다. [단계별 사용 안내](../../guides/equipment-enhancement.md) · [공유 설명 페이지](https://chatgpt.com/space/page_f23783dc7b74819189b751edc73b6843).

| 검증 환경 | 확인한 결과 |
| --- | --- |
| 단일 빌드 | 로비·배틀 공용 산출물 생성. 역할 10건, 도착 로딩 337건, 마운트와 실제 산출물 검사 통과. [빌드 명세](build.json) |
| Lua 및 Studio | 장비 47종의 9단계와 능력치·비용 4,233건, 최대 단계·회수·저장 재시도 등 92건, 교환·구버전 영수증 183건 통과. 과거 비용과 실패 결과를 다시 청구하지 않는다. |
| Studio 격리 계정 | 실제 상점 서비스 함수에서 +8 무기의 +9 강화를 저장한 후 응답 유실·재시도를 재현했다. 50 Gold·보석 18개·마석 6개가 한 번만 차감됐다. [Studio 로그](native.log) |
| Studio UI | 1108×707, 844×390, 667×375에서 장비 카드의 확정 단계, 비용, +9 버튼 비활성화, 도움말 9행과 연습 메뉴 진입을 검사했다. |
| 공유 설명 | 같은 Page를 편집하고 저장된 본문을 다시 읽어 9단계 비용표와 합계를 확인했다. |
| Creator Dashboard 조회 | 12월 18일 조회 당시 대상 Experience의 글로벌 등급에 Paid Random Items (Policy API Followed)가 표시됐다. 최근 게시 버전은 로비 129·배틀 56(12월 13일)이었다. |

Studio 재현 명령은 다음과 같다.

```sh
python3 tools/prepare-enhancement-native-test.py
run-in-roblox --place builds/0.117.41/TheLastThrone-0.117.41.rbxlx --script builds/enhancement-native.luau
```

QA 후속은 게시된 클라이언트의 메뉴·재접속과 실기기 입력이다. 운영 담당자는 확정 강화를 게시본에 반영한 뒤 대상 Experience의 등급 설문과 최종 표기를 확인한다.
