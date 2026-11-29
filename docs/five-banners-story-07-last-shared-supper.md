# 에픽7 · FB-07 함께 먹는 마지막 저녁

2026-10-30 · TLT-065/FB-07 · 상세 기획 초안, 게임 미구현

[에픽 전체](epic-07-five-banners-story.md) · [후반 공통 진행·성장·수용 계약](epics-05-08-content-contract.md) · [후반 몬스터 설계](epics-05-08-monsters.md) · [이전 FB-06](five-banners-story-06-commander-of-fractures.md) · [다음 FC-01](fractured-crown-story-01-gate-between-homes.md)

## 1. 역할·진입·이야기

en-US 가칭: **The Last Shared Supper** · 유형: 메인 스토리/퀘스트 · 안전 시작: `FB-07-SP` · 선행: `FB-06` 개인 완료. 권장 `70·안전 거점`는 미검증 위치 목표이며 실제 입장 레벨 제한을 확정하지 않는다.

마지막 야영지의 식사는 조금 탄 빵과 지역마다 다른 차다. 브란은 주전자를 고치려다 이미 주민이 고쳐 보냈다는 쪽지를 발견한다. 에린은 귀환길 표식을 바꿔 두었고, 이리아는 도서관의 낙서와 아이의 그림을 같은 주머니에 넣는다.

주인공은 조각을 가진 자신이 남으면 모두 돌아갈 시간을 벌 수 있다고 말한다. 동료들은 남으라는 부탁 대신 각자 맡을 구간과 철회 신호를 답한다. 플레이어는 단독 희생을 거두고 자기 구간만 맡기로 한다. 마지막 공동 사업의 우선순위를 기록하고 다음 날 돌아올 길부터 확인한다.

## 2. 세 국면과 성공 조건

| 목표ID·영어 제안 키 | 사건/공통 상호작용 | 영어 목표 초안 |
| --- | --- | --- |
| FB-07-O1 · `late.fb.07.objective.1` | 동료와 지역 담당자의 맡은 구간을 확인한다 | Confirm everyone's part in the operation. |
| FB-07-O2 · `late.fb.07.objective.2` | 단독 희생 계획을 거두고 귀환 신호를 약속한다 | Agree on a shared return signal. |
| FB-07-O3 · `late.fb.07.objective.3` | 공동 사업 우선순위를 기록하고 출발을 준비한다 | Choose a rebuilding priority and prepare to depart. |

**완료 결과:** 개인 FB-C1을 기록하고 FC-01을 연다. 기본 동료 영입/편성은 필수가 아니며 연락으로 장면을 전달한다.

## 3. 동선·교전과 대응

`FB-07-SP 안전 전실 → 국면1 구역 → 국면2 구역 → 국면3 확인 → 안전 출구/다음SP`가 공간 흐름이다. 좌표·크기·Place 분할은 미정이다. 중력/위상 연출도 공통 충돌 바닥을 유지하고 전투 전에 경고를 읽을 여유를 둔다.

적대 교전은 없다. 대화·판단·기록으로 진행하며 훈련 표적/배경 경비를 보상용 처치로 세지 않는다.

## 4. 체크포인트·재도전·협동

대화/개인 선택만 남기고 전투 보상을 만들지 않는다. 로그아웃 후에도 같은 안전 야영지에서 준비한다.

## 5. 보상·영어 원고·검증

| 제안 문자열 키 | en-US 초안 |
| --- | --- |
| `late.fb.07.title` | The Last Shared Supper |
| `late.fb.07.line` | You do not have to carry my part. You have to trust me with it. |

영어 문구는 검수 전 초안이고 런타임 키에 등록되지 않았다. 목표별 영어 제안 키는 표에 함께 기록했고 설계용 목표ID와 구분한다. 구현 시 정식 로컬라이제이션/플레이스홀더 계약에 연결한다.
