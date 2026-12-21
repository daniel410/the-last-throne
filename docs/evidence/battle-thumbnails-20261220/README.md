# 전투 영상 기반 홍보용 썸네일 4종

작업 ID는 `AD-THUMB-20261220`이다. [TLT-093](../../tasks/11.md)의 스토어 정보 점검과 관련한 이미지 제작만 다룬다.

[20초 광고의 촬영 기록](../four-heroes-ad-20261218/README.md)의 0.117.38 Studio 녹화본을 마법사, 엘프 궁수, 드워프에 사용했다. 다섯 파일의 SHA-256은 [촬영 대조표](../four-heroes-ad-20261218/captures.json)와 일치했다.

| 홍보용 PNG | 전투 | 원본과 위치 |
| --- | --- | --- |
| [마법사](../../../assets/marketing/battle-thumbnails-v1/01-mage-inferno.png) | EC-07 · InfernoOverlord | `mage3.mp4` 3.37초 |
| [기사](../../../assets/marketing/battle-thumbnails-v1/02-knight-deepwood-orc.png) | DW-05 · Orc | [기사와 오크의 훈련장 영상](../knight-orc-reaction-20261220/orc-reaction.mp4) 7.10초 |
| [엘프 궁수](../../../assets/marketing/battle-thumbnails-v1/03-archer-ice-queen.png) | FV-07 · QueenIceElf | `elfB.mp4` 0.99초, 여왕 외형 참조 4.82초 |
| [드워프](../../../assets/marketing/battle-thumbnails-v1/04-dwarf-deepwood-ogre.png) | DW-06 · Ogre | `dwarf2.mp4` 0.43초, `dwarf.mp4` 5.00초, 드워프 외형 참조 `drun.mp4` 0.80초 |

기사 장면은 [0.117.45 훈련장 시연](../knight-orc-reaction-20261220/README.md)의 740×362 프레임에 [오크 모델](../deepwood-individual-review-20261102/Orc-after.png)과 [DW-05 지형](../story-terrain-fixes-20261113/0.105.3/DW-05-fixed.jpg)을 참고해 숲에서 검과 도끼가 맞닿는 순간을 연출했다. 드워프는 영상 속 도약과 [오우거 모델](../deepwood-individual-review-20261102/Ogre-after.png)을 참고해 가시 방망이를 뛰어넘는 장면으로 연출했다. 마법사, 궁수, 드워프는 FFmpeg로 각 녹화본의 중앙 2528×1422 영역을 1280×720으로 추출했다.

내장 ImageGen에 [장면별 프롬프트](prompts.json)와 함께 입력해 시점, 자세, 조명과 효과를 재구성한 홍보 일러스트다. 생성본 1672×941을 Lanczos 방식으로 [Roblox 권장 크기](https://create.roblox.com/docs/production/publishing/thumbnails)인 1920×1080으로 변환했다.

## 공통 로고

[홈용 이미지](../../../assets/marketing/the-last-throne-main-thumbnail-v1.png)에서 왼쪽 위 기준 (480, 0)의 700×360 영역을 추출했다. 내장 ImageGen으로 배경을 분리한 결과에서 투명도만 사용했다. 투명도 마스크를 700×360으로 맞추고 가장자리를 3픽셀 줄인 뒤 홈 원본 색상에 적용했다. (27, 14)의 646×336 영역을 잘라 가로 420픽셀로 축소했다. [장면과 로고 프롬프트](prompts.json)의 순서는 홍보용 이미지 1~4번, 로고 마스크 순이다.

로고 적용 전 네 장은 커밋 `d1117d33`에 있다. FFmpeg로 오른쪽 52픽셀, 아래 34픽셀의 여백을 두고 로고와 옅은 그림자를 합성했다.

## 검증

- 네 파일 모두 불투명 RGB PNG로 디코딩했다. 원본 크기와 축소 미리보기에서 영웅과 적, 무기, 공격 방향이 구별되고 자막과 HUD가 없음을 확인했다.
- [기존 홈용 썸네일](../../../assets/marketing/the-last-throne-main-thumbnail-v1.png)의 작업 전후 SHA-256은 `ec3578465c55e7a22b3c93725205080be50962b30f95217a2a43ba8488f318fd`로 동일하다.
- 384×216 미리보기에서 로고와 기사의 검격, 드워프의 도약, 오우거의 방망이가 구분됐다. 네 장 모두 우측 하단 504×292 영역 밖의 RGB 픽셀은 로고 적용 전과 일치했다.

## Roblox 상세 페이지 등록 · 2026-12-20 EST

[The Last Throne 썸네일 관리 화면](https://create.roblox.com/dashboard/creations/experiences/10773575153/places/70829337938054/thumbnails)의 `Experience Detail Page`에 커밋 `cf3d6594`의 로고 포함 PNG 네 장을 추가했다. 새로고침 후 드워프, 엘프 궁수, 기사, 마법사, 기존 이미지 순으로 다섯 장의 미리보기가 표시됐다.

`Home Page`는 등록 전후 동일한 이미지 한 장으로 유지됐고 개인화는 꺼져 있었다. 게임 빌드와 영상은 변경하지 않았다. 별도의 심사 승인 통지, 플레이어 화면과 실기기 노출, 사용자 수용은 미확인이다. 다음 확인 담당은 QA다.
