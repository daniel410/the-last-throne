# Gunner Shot 장착과 영웅 기술 효과음

2026-11-29 · TLT-033/057/086 · ENG → QA·ART · [고정 빌드 0.117.25](build.json)

Gunner Shot 발사 자세에서 총열은 전방을 향했다. 손잡이 중심은 왼손 장착점에서 R6 약 1.08 stud, R15 약 0.68 stud 떨어져 있었다. 총과 포격 소품의 손잡이를 왼손 소켓에 맞추고, R6·R15의 팔 관절 차이에 맞춰 직사 자세의 각도를 보정했다. 포구 소켓은 총열 끝에서 총열 방향을 따른다. 오른손 도끼는 기존 계약을 따른다. [거너 무기와 방출 처리](../../../src/client/AdvancedSkillVisual.luau)

기존 총성 ID를 문자열로 프리로드하면 격리 Studio에서 타입 불일치가 발생했다. 같은 ID를 지정한 `Sound`는 로드됐다. 전체 전투 효과음의 프리로드를 `Sound` 인스턴스로 바꿨다. 총성이 준비되기 전에는 게임에 포함된 짧은 화약음을 사용한다. 단발·속사·산탄·관통탄은 같은 총성 원음의 음량·피치·지속시간을 다르게 설정했다. 직사 발사음은 확인된 탄선 시작점에서 펄스당 한 번, 포격음은 낙하 시작과 서버 확인 착탄 때 각각 재생한다. 카탈로그에서 활을 놓는 동작과 신성 방패 타격의 발동음을 실제 무기 종류에 맞췄다. 기사 기본 공격과 마법사 기술음에는 사용자가 복구를 지정한 설정을 적용한다. [음향 카탈로그](../../../src/shared/CombatAudioCatalog.luau) · [이전 복구 결정](../combat-audio-rollback-20261106/README.md) · [Roblox ContentProvider](https://create.roblox.com/docs/reference/engine/classes/ContentProvider#PreloadAsync)

발사와 충돌을 따로 읽히게 하고 협동전에서 동시에 들리는 소리를 줄이는 기준을 사용했다. Diablo IV의 개발자 글은 기술 발동·충돌과 음향 우선순위를 설명한다. WoW 전투 접근성 업데이트와 Lost Ark의 오디오 설정은 청취 검토에 참고했다. 이 비교는 각 게임의 개발 문서에 근거한다. [Diablo IV 음향 개발자 글](https://news.blizzard.com/en-gb/article/23731236/diablo-iv-quarterly-updateoctober-2021) · [World of Warcraft 전투 음향 안내](https://worldofwarcraft.blizzard.com/en-us/news/24244638/12-1-5-content-update-notes) · [Lost Ark 오디오 설정](https://help.playlostark.com/hc/en-us/articles/37754234136475-Accessibility-Options)

## 검증

PlaceId 0 격리 Studio에서 기존 리그와 실행 모듈을 사용했다. 독립 구현 리뷰에서 발견한 근접 엄폐의 탄선·총성 원점 차이와 착탄 뒤 늦은 발사음 가능성을 수정했다.

| 검사 | 결과 | 확인 조건 |
| --- | --- | --- |
| `combat-audio-native.luau` | 833건 통과, 음원 13/13 로드 | 네 직업 기술 128개·199펄스, 무기별 발동/타격, 대체음, 로드된 총성 재생 진행, 중복·취소·거리 및 발동 8/명중 8 음원 상한 |
| `gunner-payload-native.luau` | 297건 통과 | 거너 13개 기술의 R6·R15 왼손 소품, 총 손잡이·포구 방향, 포격 발사/착탄, 빈 지면 착탄, 취소 |
| `hero-weapon-releases-native.luau` | 43건 통과 | 기사 검격, 거너 총성, 엘프 화살, 마법사 지팡이 방출, 근접 엄폐, 관전자 중복 |
| `four-family-weapons-native.luau` · `four-family-shields-native.luau` | 각각 700건·199건 통과 | 네 직업의 무기와 기사 방패 장착, R6·R15, 자산 로드 |
| `single-build.spec.py` | 역할 10건·로딩 337건 통과 | 고정 빌드의 로비·배틀 역할 및 로딩 |

고정 빌드의 첫 거너 검사에서 Shrapnel Toss의 짧은 비행 대기 구간을 놓쳤다. 같은 빌드에서 재실행해 297건을 통과했다. 과거 무기 검사의 22개 사례는 0.117.23과 수정 오버레이에서 동일하게 실패했다. `hero-hit-feedback-native.luau`는 0.117.24와 0.117.25 모두 1,662번째 검사에서 서버 대역의 `GetAttribute` 호출 오류로 중단됐다. 순수 Lua PixelFX 검사도 기준과 후보 모두 기존 모듈 대역 누락으로 중단됐다.

```sh
run-in-roblox --place builds/0.117.25/TheLastThrone-0.117.25.rbxlx --script tests/combat-audio-native.luau
run-in-roblox --place builds/0.117.25/TheLastThrone-0.117.25.rbxlx --script tests/gunner-payload-native.luau
python3 tests/single-build.spec.py --artifact builds/0.117.25/TheLastThrone-0.117.25.rbxlx
```

게시 클라이언트의 음원 권한, 실제 1~4인과 음악이 함께 재생되는 환경의 청취, 실기기에서 총을 드는 모습은 QA·ART 수용이 남았다.
