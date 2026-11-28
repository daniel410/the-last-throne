# 맵별 Siege Mix 5곡

2026-11-28 · TLT-061/062/063/064/084-MUSIC-20261128 · ENG · **WAV 제작 및 파일 검증 통과, Roblox 연동과 청취 수용 대기**

사용자 요청에 따라 해당 맵의 원본 WAV를 직접 편곡에 넣고, Throne Under Siege 원본 WAV에서 분리한 북·스네어와 원본 악보의 4음 금관 모티프를 더했다. 원본 맵 악보의 주선율은 낮은 음역으로 겹쳐 연주하고, 저현과 금관으로 저역을 보강했다. 구간별로 강약을 변화시키고 맵마다 원래 박자와 WAV 길이를 사용했다. [편곡 참고](../../research/2026-11-28-map-siege-mixes.md)

| 맵 | WAV | 편곡 |
| --- | --- | --- |
| Deepwood | [Paths Beneath the Leaves (Siege Mix)](../../../assets/audio/tlt-map-siege-mixes-v1/deepwood-siege-mix.wav) | 6/8 목관 아래에 두 번의 무거운 북과 짧은 저현을 배치했다. |
| Gloamwood | [Between Seven Silver Threads (Siege Mix)](../../../assets/audio/tlt-map-siege-mixes-v1/gloamwood-siege-mix.wav) | 7/8의 2+2+3 악센트에 어긋나는 북과 낮은 피치카토를 배치했다. |
| Frozen Vale | [Where the Snow Remembers (Siege Mix)](../../../assets/audio/tlt-map-siege-mixes-v1/frozen-vale-siege-mix.wav) | 멀리서 울리는 북과 길게 이어지는 낮은 현으로 긴장을 쌓았다. |
| Ember Caldera | [Heart of the Caldera (Siege Mix)](../../../assets/audio/tlt-map-siege-mixes-v1/ember-caldera-siege-mix.wav) | 3+3+2 전쟁북과 짧은 저현, 저음 금관 응답을 가장 밀도 높게 배치했다. |
| Haunted Graveyard | [The Lantern Keeper's Waltz (Siege Mix)](../../../assets/audio/tlt-map-siege-mixes-v1/haunted-graveyard-siege-mix.wav) | 3/4 왈츠의 첫 박과 끝 박에 북을 두고 낮은 목관과 피치카토를 얹었다. |

## 원본과 검증

맵 입력은 TLT에 저장된 원본 5곡이며 보스 입력은 TD의 `assets/audio/throne-under-siege.wav`다. 보스 생성 코드를 메모리에서 재실행한 결과가 보스 원본 WAV의 모든 PCM 샘플과 일치했다. 원본에서 타악기 이외의 성분을 빼서 북·스네어를 분리했다. 모든 믹스에서 맵 PCM과 보스 PCM에서 추출한 타악기 레이어를 개별 확인했다. TD 원본 악보·음색 파일과 6개 원본 WAV 및 5개 산출물의 해시는 [매니페스트](../../../assets/audio/tlt-map-siege-mixes-v1/manifest.json)에 있다.

```sh
uv run --with numpy==2.2.6 --with scipy==1.15.3 python tools/render-map-siege-mixes.py --output-dir /path/to/new-directory
```

TD의 형제 체크아웃 또는 `--td-audio`로 지정한 TD 오디오 폴더가 필요하다. TD의 맵 악보와 음색 스크립트는 당시 작업 트리의 파일이며 커밋 대신 SHA-256으로 입력을 고정했다. 해시가 달라지면 렌더를 거부한다.

- 두 번째 렌더의 WAV 5곡과 매니페스트가 첫 결과와 바이트 단위로 일치했다.
- WAV 5곡 모두 44.1 kHz·스테레오·16비트 PCM, 원본과 동일한 프레임 수, 클리핑 0으로 확인했다.
- 4배 오버샘플링의 피크는 −7.16~−5.35 dBTP였다. 반복 경계의 샘플 변화량은 각 곡의 경계 인근 99.5백분위보다 작았다. 35~180 Hz 대역의 상대 RMS 비중은 원본 대비 2.98~11.62 dB 높아졌다.
- `lua tests/epic-background-music.spec.lua`의 기존 에픽별 오디오 선택 회귀가 통과했다. 이 검사는 등록된 기존 ID와 코드 경로를 확인한다.
- Roblox 업로드, 신규 ID·권한, Studio 및 게시 클라이언트 재생, 스피커·폰·전투 SFX 밸런스, 사용자 청취 수용은 미검증이다. 다음 담당은 오디오 수용 후 TLT용 ID 연결과 클라이언트 검증을 맡는 ENG/QA다.
