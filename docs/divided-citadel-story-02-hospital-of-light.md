# 에픽6 · DC-02 빛이 머무는 병원

2026-10-30 · TLT-065/DC-02 · 상세 기획 초안, 게임 미구현

[에픽 전체](epic-06-divided-citadel-story.md) · [후반 공통 진행·성장·수용 계약](epics-05-08-content-contract.md) · [후반 몬스터 설계](epics-05-08-monsters.md) · [이전 DC-01](divided-citadel-story-01-sealed-homecoming.md) · [다음 DC-03](divided-citadel-story-03-orders-before-the-voice.md)

## 1. 역할·진입·이야기

en-US 가칭: **The Hospital of Borrowed Light** · 유형: 메인 스토리/퀘스트 · 안전 시작: `DC-02-SP` · 선행: `DC-01` 개인 완료. 권장 `51~52`는 미검증 위치 목표이며 실제 입장 레벨 제한을 확정하지 않는다.

병원에서는 왕좌의 빛이 약해질 때마다 환자의 통증이 돌아온다. 시장의 상인은 아이에게 잃어버린 기억을 묻지 않고 오늘 보낼 물품을 함께 센다. 플레이어는 두 사람이 다시 관계를 맺는 모습을 보면서도 그 손실을 그대로 두고 떠날 수 없다고 느낀다.

셀레네와 현지 의료진은 왕좌 없이 제공할 수 있는 돌봄과 피난 인원을 적는다. 플레이어가 병원·주거지·성문 담당자의 필요를 확인하면 먼저 옮길 수 있는 주민과 남아 돌봐야 할 사람이 분명해진다. 상인의 기억을 되돌리는 기적이나 구매 물약을 요구하지 않는다.

## 2. 세 국면과 성공 조건

| 목표ID·영어 제안 키 | 사건/공통 상호작용 | 영어 목표 초안 |
| --- | --- | --- |
| DC-02-O1 · `late.dc.02.objective.1` | 상인과 아이의 현재 사정을 듣는다 | Speak with the merchant and the child. |
| DC-02-O2 · `late.dc.02.objective.2` | 병원과 대피소의 지원 필요를 확인한다 | Check the hospital and refuge needs. |
| DC-02-O3 · `late.dc.02.objective.3` | 세 생활권의 피난 계획을 공유한다 | Share the evacuation plan. |

**완료 결과:** 전투 없는 거점에서 비상 가동의 이익과 피해를 함께 보고 대체 지원 계획을 얻는다.

## 3. 동선·교전과 대응

`DC-02-SP 안전 전실 → 국면1 구역 → 국면2 구역 → 국면3 확인 → 안전 출구/다음SP`가 공간 흐름이다. 좌표·크기·Place 분할은 미정이다. 중력/위상 연출도 공통 충돌 바닥을 유지하고 전투 전에 경고를 읽을 여유를 둔다.

적대 교전은 없다. 대화·판단·기록으로 진행하며 훈련 표적/배경 경비를 보상용 처치로 세지 않는다.

## 4. 체크포인트·재도전·협동

면담과 피난 계획은 개인 진행으로 보존한다. 셀레네 미편성도 의료진 기록으로 완료한다.

## 5. 보상·영어 원고·검증

| 제안 문자열 키 | en-US 초안 |
| --- | --- |
| `late.dc.02.title` | The Hospital of Borrowed Light |
| `late.dc.02.line` | I do not remember that day. I can still help her with this one. |

영어 문구는 검수 전 초안이고 런타임 키에 등록되지 않았다. 목표별 영어 제안 키는 표에 함께 기록했고 설계용 목표ID와 구분한다. 구현 시 정식 로컬라이제이션/플레이스홀더 계약에 연결한다.
