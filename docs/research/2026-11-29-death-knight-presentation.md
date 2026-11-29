# Death Knight 공격 연출 참고

2026-11-29 · TLT-033/064

- Diablo IV 개발진은 적의 위협과 피해 영역을 전투 중 함께 읽을 수 있게 하고, 큰 위협에 더 강한 시각 신호를 준다. [Blizzard 개발 업데이트](https://news.blizzard.com/en-gb/article/23746639/diablo-iv-quarterly-updatedecember-2021)
- World of Warcraft의 Boss Timeline은 다음 시전 순서를 알려 주고, 화면 경고는 위험도에 따라 달라진다. [Blizzard Midnight 패치 노트](https://worldofwarcraft.blizzard.com/en-us/news/24244455/)
- Lost Ark는 Kazeros의 이동 중 지정 방향 예고를 개선해 플레이어가 중단해야 할 공격을 읽기 쉽게 했다. [Lost Ark 패치 노트](https://www.playlostark.com/en-us/game/releases/ends-of-the-abyss)

TLT의 두 기존 공격은 각각 검을 옆으로 당기고 위로 들어 올려 준비 자세에서 구별한다. 서버 공격 시계와 바닥 예고를 기준으로 검의 타격과 후속 타격을 표시한다. 검 끝 궤적, 각 타격의 방향과 타이밍, 노출 후 대기 복귀를 로컬 Studio에서 확인한다. [구현과 검증](../evidence/td-death-knight-20261129/README.md)
