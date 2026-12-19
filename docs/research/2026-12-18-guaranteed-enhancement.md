# TLT-044 · 확정 강화와 구매 경로

2026-12-18 · 대장간에서 플레이어가 재료를 쓰기 전에 다음 단계와 비용을 알 수 있도록 한다. 아래 관찰은 공식 문서와 로컬 소스에 근거한다.

| 공식 사례 | 대장간에 적용할 점 |
| --- | --- |
| Diablo IV 2.5의 명품화는 품질을 높이지만 상승폭과 최종 옵션에는 무작위 요소가 있다. [공식 패치](https://news.blizzard.com/en-us/article/24244466/diablo-iv-patch-notes-2-5) | TLT에서는 단계와 능력치 증가량을 모두 확정해 확인창의 수치가 그대로 결과가 되게 한다. |
| WoW Retail의 The War Within에서는 획득한 Valorstones를 장비 강화 상인에게 쓴다. [공식 업데이트](https://worldofwarcraft.blizzard.com/en-us/news/24226730/the-war-within-ghosts-of-karesh-goes-live-august-5) | 단계별 비용과 보유 재료를 대장간에 함께 표시한다. |
| Lost Ark 글로벌의 Abyssal Assault는 아칸 장비 19단계까지 재련 기본 성공률과 재료 비용을 조정했다. [공식 업데이트](https://www.playlostark.com/en-us/game/releases/abyssal-assault) | TLT에서 실패만 제거해도 총비용이 달라진다. 기존 1회 비용으로 +0부터 +9까지 필요한 총량을 안내한다. |

## 유료 재화와 무작위 결과

Roblox의 기준에는 Robux로 살 수 있는 재화로 시도하는 확률형 강화도 포함된다. TLT의 Diamonds 상품은 정량이며, 10 Diamonds로 500 Gold를 구매하고 그 Gold로 강화 비용과 재료를 지불할 수 있다. 이 경로를 모든 강화 가능 부위에서 확인해야 한다. [Roblox 유료 무작위 아이템 기준](https://create.roblox.com/docs/production/monetization/paid-random-items) · [Diamonds 상품](../../src/shared/DiamondProducts.luau) · [Gold 교환과 상점](../../src/shared/EconomyCatalog.luau)

조사한 런타임 상점에서 장비·물약·초기화권은 지정한 상품을 지급하고, 동료 이용권은 정해진 스토리 횟수를 지급한다. 장비 상자는 플레이어가 장비를 직접 선택한다. 이 경로에서 강화 외에 구매 대가로 추첨하는 상품은 찾지 못했다. [동료 이용권](../../src/shared/SupportPassRules.luau) · [장비 선택 및 강화 처리](../../src/shared/EquipmentTransactions.luau)

QA는 지원 장비의 +1~+9 결과, 정확한 차감량, 저장 재시도 시 중복 차감 여부를 확인한다. 운영 담당자는 실제 게시된 로비·배틀의 상품과 강화 규칙을 확인한 뒤 Creator Dashboard의 해당 게임에서 **Publish settings → Content ratings**로 들어간다. 기존 답변을 편집하거나 **Get a new rating**을 열어 유료 무작위 아이템 여부를 실제 제공 콘텐츠에 맞추고, 정량 개발자 상품 구매는 계속 신고한다. 미리보기를 확인하고 **Send**로 제출한 뒤 공개 게임 상세의 표기를 확인한다. 이 조사에서 게시본이나 운영 설문을 변경하지 않았다. [Roblox 등급 설문 지침](https://create.roblox.com/docs/production/promotion/content-ratings)
