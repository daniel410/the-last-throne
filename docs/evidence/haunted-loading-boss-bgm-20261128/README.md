# Haunted Graveyard·서버 로딩·보스 음악 연결

2026-11-28 · TLT-064-LOADING-BOSS-BGM-20261128 · ENG · 소스 매핑과 Studio 음원 로드 확인

사용자가 첨부한 MP3 3곡을 새 Audio 자산으로 등록하고 The Last Throne `10773575153`에 `Use` 권한을 부여했다. [입력 해시·자산과 검증 결과](manifest.json)

| 재생 구간 | 곡 | Roblox Audio ID |
| --- | --- | --- |
| Haunted Graveyard 기본 배경음악 | Beneath the Cathedral Floor | `119318314956950` |
| 서버 최초 입장·이동·복귀 로딩 | Before the Final Gate | `140441506293268` |
| 공통 보스 교전 | The Iron Bell Tolls | `121793004717937` |

ReplicatedFirst가 로딩곡을 시작하고 일반 클라이언트가 `TLTLoadingMusic` Sound를 이어받는다. 로비 입장이 끝나면 Riftstorm으로, 전장 입장이 끝나면 해당 지역곡으로 전환한다. 보스 중 로딩이 시작되면 로딩곡을 우선하며 보스 교전이 끝나면 지역곡으로 돌아간다. 준비되지 않은 로딩곡은 Riftstorm으로 대체한다. [음악 정책](../../../src/shared/DeepwoodMusicPolicy.luau) · [클라이언트 전환](../../../src/client/K0BackgroundMusic.luau) · [입장 로딩](../../../src/loading/ArrivalLoading.client.luau)

## 검증

- 원본 MP3 3개를 44.1 kHz 스테레오로 확인하고 전체 디코딩했다. Open Cloud에서 자산 3개가 `Active`, `Approved`였고 TLT 사용권한 부여 결과는 성공 3개, 오류 0개였다.
- TLT 시작 Place `70829337938054`의 Studio Edit에서 임시 Sound 로드를 검증했다. 새 3곡과 로비 대조곡 모두 `Success`, `IsLoaded=true`였다. 새 3곡의 Studio 길이는 원본과 일치했다. 확인 후 임시 Sound를 제거했다.
- `lua tests/deepwood-music-policy.spec.lua`, `lua tests/epic-background-music.spec.lua`, `lua tests/background-music-late-story.spec.lua`, `lua tests/arrival-loading.spec.lua` 통과. 새 ID·루프, 첫 입장·이동·실패 복귀, 로딩 Sound 인계, 보스 재생·종료 후 지역곡 복귀를 소스 대역에서 확인했다.
- 새 소스의 Place 게시, 게시 테스트 클라이언트의 실제 서버 이동·청취와 효과음 균형은 미검증이다. 게시와 청취 수용 담당은 ENG/QA다.
