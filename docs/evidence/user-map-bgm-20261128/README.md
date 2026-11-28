# 사용자 첨부곡 4개의 에픽 배경음악 연결

2026-11-28 · TLT-061/062/063/084-USER-BGM-20261128 · ENG · 소스·자산 연결 및 Studio 로드 확인

사용자 지시로 첨부 MP3 4개를 각 맵의 기본 배경음악에 사용했다. 제출된 파일 바이트로 개인 소유 Roblox Audio 자산을 만들고 The Last Throne Experience `10773575153`에 `Use` 권한을 부여했다. 루프와 현재 보스 우선·로딩 전환은 기존 재생 경로를 따른다. [맵 정책](../../../src/shared/DeepwoodMusicPolicy.luau) · [입력 해시와 Open Cloud·Studio 결과](manifest.json)

| 맵 | 기본곡 | Roblox Audio ID |
| --- | --- | --- |
| Deepwood | Teeth in the Undergrowth | `108283995084441` |
| Gloamwood | The Weaver Tightening Grip | `96937496968160` |
| Frozen Vale | Beneath the Whiteout | `98998936359568` |
| Ember Caldera | Storming the Bastion | `105867638667764` |
| Haunted Graveyard | The Lantern Keeper's Waltz | `87214425116358` |

## 확인 결과

- 원본 MP3 4개를 끝까지 디코딩했다. 각 파일은 44.1 kHz 스테레오다. 최초 첨부와 승인 폴더에서 읽은 파일의 SHA-256이 일치했다.
- Open Cloud 생성 작업 4개가 완료됐고, 최종 조회에서 모두 `Active`, `Approved`였다.
- TLT에 4개 모두 사용권한을 부여했다. 후속 요청의 `TT`는 Creator Dashboard의 Throne Defense `10770905829`로 확인해 해석했다. Throne Defense와 League of Throne `10778387851`에도 같은 4개 자산의 `Use` 권한을 부여했다. 세 Experience에서 각각 성공 4개, 오류 0개다.
- 게시된 TLT 시작 Place `70829337938054`의 Studio 편집 컨텍스트에서 새 4곡과 Haunted Graveyard 대조곡을 임시 Sound로 로드했다. 다섯 곡 모두 `Success`, `IsLoaded=true`였고 새 곡의 길이는 각 원본과 일치했다. 임시 인스턴스는 제거했다.
- `lua tests/epic-background-music.spec.lua`, `lua tests/background-music-late-story.spec.lua`, `lua tests/arrival-loading.spec.lua` 통과. 발급 ID, 루프 속성, 에픽 선택·보스 우선·로딩·훈련 동작을 확인했다.
- 이 기록의 Studio 확인은 자산 로드까지다. 새 소스를 포함한 게시 Place, 게시 클라이언트의 실제 맵 이동·반복 청취·효과음 균형은 미검증이다. 게시와 클라이언트 수용 담당은 ENG/QA다.
