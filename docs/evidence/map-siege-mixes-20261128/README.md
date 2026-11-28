# 맵별 Siege Assault 배경음악

2026-11-28 · TLT-061/062/063/064/084-MUSIC-20261128-V2 · ENG · **WAV 제작 및 파일 검증, Roblox 연동과 청취 수용 대기**

사용자가 첫 Siege Mix의 인상이 맵 원곡에 너무 가깝다고 평가했다. 이번 편곡은 Throne Under Siege 원본 WAV에서 활 현악, 저음·고음 금관, 북·스네어를 각각 분리해 첫 마디부터 빠른 16분음표와 짧은 금관 응답을 연주한다. 같은 보스곡의 4음 금관 윤곽을 지역별 화성에 맞게 이동하고 타악에 강약과 필인을 넣었다. 각 맵의 원본 WAV에서 짧은 선율을 세 차례 인용하며, 해당 구간은 보스 금관과 북의 밀도를 낮췄다. [첫 편곡 매니페스트](../../../assets/audio/tlt-map-siege-mixes-v1/manifest.json) · [음악 연출 참고](../../research/2026-11-28-map-siege-mixes.md)

| 맵 | 새 WAV | 편곡 |
| --- | --- | --- |
| Deepwood | [Paths Beneath the Leaves (Siege Assault)](../../../assets/audio/tlt-map-siege-assault-v2/deepwood-siege-assault.wav) | 132 BPM·6/8. 짧게 몰아치는 활과 두 박으로 나뉘는 전쟁북. |
| Gloamwood | [Between Seven Silver Threads (Siege Assault)](../../../assets/audio/tlt-map-siege-assault-v2/gloamwood-siege-assault.wav) | 138 BPM·7/8. 2+2+3 악센트와 반음으로 꺾이는 금관. |
| Frozen Vale | [Where the Snow Remembers (Siege Assault)](../../../assets/audio/tlt-map-siege-assault-v2/frozen-vale-siege-assault.wav) | 128 BPM·4/4. 팽팽한 현악과 큰 북, 짧고 강한 호른 응답. |
| Ember Caldera | [Heart of the Caldera (Siege Assault)](../../../assets/audio/tlt-map-siege-assault-v2/ember-caldera-siege-assault.wav) | 148 BPM·4/4. 촘촘한 전쟁북과 저음 금관, 마디 끝 타악 필인. |
| Haunted Graveyard | [The Lantern Keeper's Waltz (Siege Assault)](../../../assets/audio/tlt-map-siege-assault-v2/haunted-graveyard-siege-assault.wav) | 126 BPM·3/4. 빠른 왈츠에 앞당겨 들어오는 스네어와 하행 금관. |

## 원본과 검증

맵 입력은 TLT 원본 WAV 5곡, 보스 입력은 TD의 `assets/audio/throne-under-siege.wav`다. 보스 합성 코드를 메모리에서 실행해 원본 PCM과 재현 PCM을 대조한 뒤, 원본에서 해당 이벤트 외의 파형을 빼 타악·현악·금관 샘플을 얻었다. 믹스마다 맵 WAV에서 두 마디씩 세 구간을 사용했다. 템포를 바꾼 맵의 인용 오디오는 음정을 유지한 채 길이를 조정했다. [원본·산출물 해시와 트랙별 검사값](../../../assets/audio/tlt-map-siege-assault-v2/manifest.json)

```sh
uv run --with numpy==2.2.6 --with scipy==1.15.3 --with imageio-ffmpeg==0.6.0 python tools/render-map-siege-assault.py --output-dir /path/to/new-directory
```

TD의 형제 체크아웃 또는 `--td-audio`로 지정한 오디오 폴더가 필요하다. 맵 악보는 TD 작업 트리의 파일로, SHA-256으로 입력을 고정했다.

- WAV 5곡의 44.1 kHz·스테레오·16비트 PCM 형식과 클리핑 0, 반복 경계 인근 샘플 변화량을 확인했다. 4배 오버샘플링 피크는 −3.55~−2.92 dBTP였다.
- 두 번째 렌더의 WAV 5곡과 매니페스트가 첫 결과와 바이트 단위로 일치했다.
- 모든 곡의 첫 8초를 보스에서 분리한 샘플로 연주한다. 전체 루프에서 보스 악기 레이어의 RMS가 맵 원곡 인용 레이어보다 약 10.6 dB 높다. 각 곡에는 원곡 인용 6마디, 16분음표 활 현악 516~624회, 보스 타악 211~310회가 들어갔다.
- 에픽별 기존 오디오 선택 소스 회귀를 실행했다. Roblox 업로드, 신규 ID·권한, Studio·게시 클라이언트 재생, 기기별 전투 효과음과의 균형 및 사용자 청취 수용은 미검증이다. 수용 후 TLT 배치와 검증 담당은 ENG/QA다.
