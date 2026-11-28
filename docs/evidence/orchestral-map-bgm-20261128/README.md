# 에픽별 대규모 오케스트라 신곡

2026-11-28 · TLT-061/062/063/064/084-ORCHESTRA-20261128 · ENG · **WAV 제작과 파일 검증, Roblox 연동과 청취 수용 대기**

사용자가 처음부터 새로 작곡한 맵별 오케스트라 음악을 요청했다. 독립된 신곡 5곡에 새 주선율, 화성, 리듬, 구간과 합주 파트를 작성했다. 첫 마디에서 합주를 들려주고, 각 곡의 추격·붕괴·행진 구간에서 현악, 목관, 금관, 타악이 동시에 연주한다. [악보 소스](../../../tools/map-bgm-scores.py)

| 맵 | 곡 | 음악 구성 |
| --- | --- | --- |
| Deepwood | [The Hunt Wakes](../../../assets/audio/tlt-orchestral-map-bgm-v1/deepwood-orchestra.wav) | 12/8. 바순의 추격 선율, 달리는 첼로, 나무 북과 금관 합주. |
| Gloamwood | [A Net of Knives](../../../assets/audio/tlt-orchestral-map-bgm-v1/gloamwood-orchestra.wav) | 7/8. 피치카토와 떨리는 현, 금속 악센트 위로 목관과 금관이 교차한다. |
| Frozen Vale | [Whiteout Warning](../../../assets/audio/tlt-orchestral-map-bgm-v1/frozen-vale-orchestra.wav) | 4/4. 호른 경고에서 시작해 현악 트레몰로, 팀파니와 금관의 붕괴 구간으로 이어진다. |
| Ember Caldera | [Furnace Gate](../../../assets/audio/tlt-orchestral-map-bgm-v1/ember-caldera-orchestra.wav) | 4/4. 156 BPM의 첼로, 트롬본과 트럼펫의 응답, 모루 타악. |
| Haunted Graveyard | [The Bell Calls Below](../../../assets/audio/tlt-orchestral-map-bgm-v1/haunted-graveyard-orchestra.wav) | 3/4. 종과 파이프 오르간의 행진 위로 현악과 금관 합주가 합류한다. |

## 음원 출처와 재현

악보와 개별 악기의 CC0 녹음만 렌더 입력으로 사용한다. VSCO 2 Community Edition의 개별 음과 타격 79개를 공개 원본 커밋과 Git blob 해시로 고정했다. 가상 악기 렌더에서 음 높이, 연주 길이, 악기 위치와 홀 반사를 적용한다. [악기별 입력 명세](../../../tools/map-bgm-orchestra.json) · [Versilian Studios CC0 안내](https://versilian-studios.com/vsco-community/) · [고정 원본](https://github.com/sgossner/VSCO-2-CE/tree/440300901dfe9275fd84e0b7763af1f8443ae62e)

```sh
uv run --with numpy==2.2.6 --with scipy==1.15.3 python tools/render-orchestral-map-bgm.py \
  --sample-cache /path/to/sample-cache --fetch-missing --output-dir /path/to/new-output
```

## 검증

- WAV 5곡을 독립 파일로 출력해 44.1 kHz·스테레오·16비트 PCM, 클리핑 0과 반복 경계를 확인했다. 4배 오버샘플링 피크는 −2.56~−1.85 dBTP였다.
- 독립된 빈 디렉터리에 렌더 소스 3개를 복사하고 악기 녹음을 새로 받아 재현했다. WAV 5개와 매니페스트가 첫 렌더와 바이트 단위로 일치했다.
- 첫 마디에 현악, 목관, 금관, 타악 파트가 동시에 들어가고, 가장 밀도 높은 순간에는 악기·주법 파트 15~17개가 함께 연주된다. 기존 에픽 오디오 선택 소스 회귀도 통과했다. [곡별 편성·해시 및 검사값](../../../assets/audio/tlt-orchestral-map-bgm-v1/manifest.json)
- Roblox 자산 업로드, 신규 ID·권한, Studio·게시 클라이언트·실기기 청취, 효과음 균형, 사용자 수용은 미검증이다. 수용 후 자산 연결과 인게임 검증 담당은 ENG/QA다.
