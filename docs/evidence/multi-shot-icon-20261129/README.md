# Multi Shot 아이콘 로딩 수정

2026-11-29 · TLT-057/059 · 단일 빌드 0.117.24

게시 Player에서 Elf Archer의 전투 3번 슬롯에 `MU`가 남았다. 스크린샷 직전인 11:59:39(토론토) 로그에서 `elf.common.multi`의 기존 ID `124992984983217`이 `HttpError: NetFail`과 `Invalid image or texture.`를 반환했다. 당일 로컬 Player 로그를 전체 128개 등록 ID로 대조했을 때 이미지 오류는 이 ID에만 기록됐다. 같은 기존 ID는 새 Studio 문서에서 로드됐으므로 실패한 세션의 관찰과 구분한다.

원본 PNG를 그대로 올렸을 때 같은 ID가 반환됐다. 동일한 그림을 512 × 512로 리사이즈해 얻은 ID `126035940861754`를 스킬트리, 상세, 편성, 전투 HUD가 공유하는 등록표에 연결했다. Roblox Studio 자산 조회에서 교체 전후 소유자와 자산 유형이 동일했다. [업로드 응답 및 원본 해시](../../../assets/ui/hero-skill-icons-v2/uploads/21-multi-shot-replacement.json).

## 검증 결과

- 정적 **통과**. 128개 스킬 정의·같은 수의 고유 Roblox ID·원본 PNG를 대조했다. 원본과 업로드 사본의 SHA-256이 영수증과 일치하며 이전 등록표와 비교해 `elf.common.multi`만 바뀌었다.
- Studio 로딩 **128/128 통과**. 0.117.24 빌드를 새 문서로 열어 빌드에 포함된 `SkillGlyph.draw`로 모든 이미지를 생성했다. Knight, Elf Archer, Dwarf Axe Thrower, Mage가 각 32/32였다. 전부 `IsLoaded=true`, `AssetFetchStatus=Success`, 대체 문구 숨김을 확인했다. [스킬별 결과](studio.json).
- Studio UI **2,240개 검사 통과**. 모의 플레이어로 8개 계열의 세 화면 폭(스킬트리 24조건)과 전투 HUD 28조건을 검사했다. 엘프 전투 3번 슬롯은 새 자산이 로드되고 `MU`가 숨겨졌다. [네이티브 검사](../../../tests/hero-skill-icons-native.luau).
- 소스 `9611c7eb67c39fbb2713c8141fc8877ef709c040`에서 단일 빌드를 생성했다. [빌드 기록과 SHA-256](build.json).

QA 후속은 다음 게시 후보의 Roblox Player에서 엘프 3번 슬롯의 첫 로딩 확인이다. 이번 빌드의 Place 게시, 게시 클라이언트 재검증, 실기기 및 사용자 수용은 미검증이다.
