-- 3799138f 기준. 실제 저장소에 연결하지 않고 응답 유실을 재현한다.
local Store = dofile("src/server/Inventory/AccountStore.luau")
local Rules = dofile("src/server/Inventory/InventoryRules.luau")
local Catalog = dofile("src/shared/ItemCatalog.luau")
local data, loseReply
local adapter = {}
function adapter:UpdateAsync(key, callback)
    local nextProfile = callback(Rules.copy(data))
    if nextProfile then data = Rules.copy(nextProfile) end
    if loseReply then
        loseReply = false
        error("Simulated lost acknowledgement")
    end
    return nextProfile
end
local store = Store.new(adapter, Rules, Catalog, function() return 100 end, function() end, "test")
assert(store:open(42))
loseReply = true
local result, reason = store:transact(42, function(profile)
    return Rules.addHero(profile, "hero", "knight", Catalog)
end)
print("result", result, "reason", reason, "stored", data.heroes.hero ~= nil, "cached", store.profiles[42].heroes.hero ~= nil)
assert(not result and reason == "RequestConflict" and data.heroes.hero and not store.profiles[42].heroes.hero)
assert(store:renew(42).heroes.hero)

local Content = dofile("src/shared/CampaignContent.luau")
local Budget = dofile("src/shared/CampaignGrowthBudget.luau")
local Log = dofile("src/shared/DeepwoodQuestLog.luau")
for _, mode in ipairs({"Easy", "Hard", "Insane", "Hell"}) do
    local mismatch = 0
    for _, chapter in ipairs(Content.mainChapters) do
        local shown = tonumber(Log.reward(chapter, 19):match("(%d+) XP"))
        local xp = Budget.questXP(chapter.id, mode, 19, 1) or chapter.reward.xp
        if shown ~= xp then mismatch = mismatch + 1 end
        if chapter.id == "DW-01" then print(mode, chapter.id, shown, xp) end
    end
    print(mode, "mismatches", mismatch, #Content.mainChapters)
end
