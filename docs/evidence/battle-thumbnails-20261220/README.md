# 전투 영상 기반 홍보용 썸네일 3종

작업 ID는 `AD-THUMB-20261220`이다. [TLT-093](../../tasks/11.md)의 스토어 정보 점검과 관련한 이미지 제작만 다룬다.

[20초 광고의 촬영 기록](../four-heroes-ad-20261218/README.md)에 있는 0.117.38 Studio 전투 녹화본을 사용했다. 아래 시각은 편집 전 파일별 탐색 위치다. 원본 3개의 SHA-256은 [촬영 대조표](../four-heroes-ad-20261218/captures.json)와 일치했다.

| 홍보용 PNG | 전투 | 원본과 위치 |
| --- | --- | --- |
| [마법사](../../../assets/marketing/battle-thumbnails-v1/01-mage-inferno.png) | EC-07 · InfernoOverlord | `mage3.mp4` 3.37초 |
| [기사](../../../assets/marketing/battle-thumbnails-v1/02-knight-skeletons.png) | HG-04 · SkeletonKnight | `knight2.mp4` 2.39초 |
| [엘프 궁수](../../../assets/marketing/battle-thumbnails-v1/03-archer-ice-queen.png) | FV-07 · QueenIceElf | `elfB.mp4` 0.99초, 여왕 외형 참조 4.82초 |

FFmpeg로 각 시점의 중앙 2528×1422 영역을 1280×720으로 추출했다. 내장 ImageGen에 [장면별 프롬프트](prompts.json)와 함께 입력해 시점, 자세, 조명과 효과를 재구성한 홍보 일러스트다. 생성본 1672×941을 Lanczos 방식으로 [Roblox 권장 크기](https://create.roblox.com/docs/production/publishing/thumbnails)인 1920×1080으로 변환했다.

## 검증

- 세 파일 모두 불투명 RGB PNG로 디코딩했다. 원본 크기와 축소 미리보기에서 영웅과 적, 무기, 공격 방향이 구별되고 자막과 HUD가 없음을 확인했다.
- [기존 홈용 썸네일](../../../assets/marketing/the-last-throne-main-thumbnail-v1.png)의 작업 전후 SHA-256은 `ec3578465c55e7a22b3c93725205080be50962b30f95217a2a43ba8488f318fd`로 동일하다.
- 게임, 버전, 영상, Roblox 게시 설정은 변경하지 않았다. 다음 담당은 시안을 검토할 사용자다. 플랫폼 심사, 게시 화면과 실기기 표시, 사용자 수용은 미검증이다.
