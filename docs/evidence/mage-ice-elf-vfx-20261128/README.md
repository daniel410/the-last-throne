# 마법사와 Ice Elf의 얼음 마법

TLT-033/056/062 · 2026-11-28 · 후보 0.117.20

- 마법사의 냉기 기술 10종을 다듬었다. Frost Lance는 뾰족한 얼음창, Ice Shard는 짧고 넓은 결정, Shatter Dart는 작은 파편, Glacial Spike는 두꺼운 본체와 양쪽 결정을 사용한다. 확정 명중은 단단한 얼음 조각이 바깥으로 퍼진다. [마법사 10종 전후](mage.png)
- Frost Ring은 솟아나는 결정과 바닥에서 갈라지는 서리 결을 사용한다. Frost Step은 출발점에 낮은 얼음과 서리를, Ice Ward는 몸 주위에 두꺼운 결정판을 세운다. Froststorm·Eternal Tempest는 휘도는 와류 안의 얼음 덩어리와 바닥 서리를 강조한다. Hailfall은 기존 우박 낙하점마다 얼음 파편과 옅은 안개가 퍼진다.
- Frozen Vale의 Ice Elf는 각진 얼음 탄, Queen Ice Elf는 겹쳐진 프리즘을 쏜다. 투사체는 착탄에서 청백색 파편과 냉기 안개로 갈라지고, 여왕의 지면 주문은 기존 공격 통로와 낙하 지점에서 결정이 솟는다. [Ice Elf와 Queen Ice Elf 전후](ice-elf.png)

두 엘프는 현재 냉기 주문을 쓰는 Frozen Vale 적이다. 범위 예고와 피격은 서버 이벤트와 기존 위치를 따른다. [원소별 연출 기준](../../production/element-vfx.md) · [공식 사례 비교](../../research/2026-11-28-ice-vfx-readability.md)

## 검증 및 인계

- 같은 격리 조명과 카메라에서 마법사 주문 10종, Ice Elf·Queen Ice Elf의 투사체·착탄·지면 주문 다섯 장면을 전후 비교했다. 시뮬레이션 단면 캡처다.
- 소스 `bfe727cf`의 단일 빌드에서 변경 모듈 5개의 소스를 커밋과 대조했다. 자동 실행을 비활성화한 빌드 복제본에서 Studio 검사 8묶음 17,189건, CPU 검사 13,857건을 통과했다. 냉기 전용 검사는 마법사 10종, 얼음 파편 이동과 여왕의 선형·낙하지점 결정, 번개·물과의 형상 구분을 확인했다. [빌드](build.json) · [세부 결과](verification.json)
- 기존 회귀 3묶음의 Lightning Line 분기 이름, Caldera 불꽃 빌보드, R6·R15 Shell Burst 뒷다리 자세 실패는 기준 빌드와 후보에서 재현됐다.
- 전투 QA가 게시 테스트 환경에서 설원의 밝은 장면, 다인 전투 중 범위 예고, 터치 실기기를 확인할 차례다. 게시 클라이언트는 미검증이다.
