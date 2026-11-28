# 에픽별 신규 배경음악 5곡

2026-11-28 · TLT-061/062/063/064/084-ORIGINAL-MUSIC-20261128 · ENG · **WAV 제작과 파일 검증, Roblox 연동과 청취 수용 대기**

사용자가 맵마다 별도의 신곡을 요청했다. 각 맵의 A·B 선율, 화성 진행, 박자 안의 리듬, 구간별 편성과 타악 음색을 새로 작성했다. [악보 및 렌더 소스](../../../tools/render-original-map-bgm.py)

| 맵 | 곡 | 음악 구성 |
| --- | --- | --- |
| Deepwood | [Hounds Below the Roots](../../../assets/audio/tlt-original-map-bgm-v1/deepwood-original-bgm.wav) | 144 BPM·6/8. 어긋나는 리드 관악과 나무 타악, 끊어지는 저현으로 추격감을 만든다. |
| Gloamwood | [The Web Draws Tight](../../../assets/audio/tlt-original-map-bgm-v1/gloamwood-original-bgm.wav) | 146 BPM·5/4. 짧게 뜯는 선율, 트라이톤과 금속 타격으로 불규칙한 긴장을 쌓는다. |
| Frozen Vale | [The Ice Gives Way](../../../assets/audio/tlt-original-map-bgm-v1/frozen-vale-original-bgm.wav) | 116 BPM·4/4. 긴 호른 경고음 아래에 떨리는 현악과 얼음이 갈라지는 질감의 북을 배치했다. |
| Ember Caldera | [Below the Red Fault](../../../assets/audio/tlt-original-map-bgm-v1/ember-caldera-original-bgm.wav) | 152 BPM·4/4. 제철 망치처럼 짧은 타격과 빠른 저음 금관이 교차한다. |
| Haunted Graveyard | [March of the Unburied](../../../assets/audio/tlt-original-map-bgm-v1/haunted-graveyard-original-bgm.wav) | 120 BPM·3/4. 오르간과 종이 어두운 행진 선율을 주고받으며 북이 첫 박을 누른다. |

## 원본 사용과 재현

각 맵의 기존 WAV에서 0.28~0.52초를 골라 위상과 주파수 분포를 가공해 질감 샘플을 만들었다. 분리한 Throne Under Siege의 타격 샘플을 일부 강박에 얹고 맵마다 새로 합성한 타악기를 사용했다. 신곡의 선율, 진행과 구간 구성은 코드에 작성한 악보에서 생성한다. [입력·출력 SHA-256 및 구간표](../../../assets/audio/tlt-original-map-bgm-v1/manifest.json)

```sh
uv run --with numpy==2.2.6 --with scipy==1.15.3 python tools/render-original-map-bgm.py --output-dir /path/to/new-directory
```

TD의 형제 체크아웃 또는 `--td-audio`로 지정한 오디오 폴더에서 해시가 일치하는 보스 WAV와 합성 소스를 사용한다. 원본 WAV와 보스 파일은 읽기 전용 입력이다.

## 검증

- 전체 곡 5개를 독립 WAV 파일로 내보내 읽기 검사를 수행했다. 형식은 44.1 kHz·스테레오·16비트 PCM이다.
- 두 번째 렌더에서 WAV 5개와 매니페스트가 바이트 단위로 일치했다.
- 클리핑은 0이고 4배 오버샘플링 피크는 −3.63~−2.30 dBTP였다. 반복 경계의 샘플 변화량과 새 선율, 각 맵 원본 질감, 보스 타악과 새 타악이 5곡에 포함된 상태를 확인했다.
- 새로 작성한 A·B 선율의 5음 연속 구간 114개를 상대 음정과 발음 시점으로 대조했다. 기존 맵 악보 5곡과 일치하는 구간이 없었고 신곡끼리도 일치하는 구간이 없었다. 기존 에픽 오디오 선택 소스 회귀도 통과했다.
- Roblox 새 ID, 권한, Studio·게시 클라이언트·실기기 청취, 전투 효과음 밸런스와 사용자 청취 수용은 미검증이다. 수용 후 업로드·ID 연결·실제 재생 검증 담당은 ENG/QA다.
