-- Independent story journals and first-clear receipts. Account payouts are handled by the caller.
local function load(name)
    return game and require(script.Parent[name]) or dofile('src/shared/' .. name .. '.luau')
end

local Progress = load('DeepwoodProgress')
local Content = load('CampaignContent')
local ModeProgress = { order = { 'Easy', 'Hard', 'Insane', 'Hell' } }

local chapterFields = { 'flags', 'activities', 'decisions', 'accepted', 'clues', 'expansionWaivers', 'pacingWaivers' }
local directlyMergedFields = { 'flags', 'clears', 'accepted', 'expansionWaivers', 'pacingWaivers' }

local function belongsToChapter(key, chapterId)
    return key == chapterId or key:sub(1, #chapterId + 1) == chapterId .. ':'
end

local function copyChapterFields(target, source, chapter)
    for _, field in ipairs(chapterFields) do
        target[field] = target[field] or {}
        for key, value in pairs(source[field] or {}) do
            if belongsToChapter(key, chapter.id) then
                target[field][key] = Progress.copy(value)
            end
        end
    end
    if chapter.id == 'DW-07' then
        target.choice = source.choice
    end
end

local function hasChapterFields(journal, chapter)
    for _, field in ipairs(chapterFields) do
        for key in pairs(journal[field] or {}) do
            if belongsToChapter(key, chapter.id) then
                return true
            end
        end
    end
    return false
end

local function updateFrontier(journal)
    journal.main = 0
    while journal.main < Content.mainCount and journal.clears[Content.mainChapters[journal.main + 1].id] do
        journal.main = journal.main + 1
    end
end

local function legacyReceipt(hero, id, mode)
    local expeditions = hero.expeditions
    local modes = expeditions and expeditions.clears and expeditions.clears[id]
    if modes then
        return modes[mode] == true
    end
    return mode == 'Easy' and hero.deepwood and hero.deepwood.clears[id] == true or false
end

local function completeFromReceipt(journal, chapter, source)
    if source.clears[chapter.id] then
        if not chapter.side then
            journal.main = chapter.number
        end
        copyChapterFields(journal, source, chapter)
        journal.clears[chapter.id] = true
        journal.coins = journal.coins + (chapter.journalCoins or chapter.reward.coins)
        return journal
    end

    if chapter.side then
        journal.accepted[chapter.id] = true
    end
    for _, goal in ipairs(chapter.goals) do
        if Progress.required(journal, goal) then
            for _, step in ipairs(goal.activity and goal.activity.steps or { false }) do
                local choice = step and step.choices and (step.solution or step.choices[1].id)
                    or goal.choice and 'sanctuary' or nil
                journal = assert(Progress.apply(journal, chapter.id, goal.id, choice, step and step.id or nil))
            end
        end
    end
    return journal
end

local function restoreLegacyClears(journal, source, hero, mode)
    while journal.main < Content.mainCount and hero
        and legacyReceipt(hero, Content.mainChapters[journal.main + 1].id, mode) do
        journal = completeFromReceipt(journal, Content.mainChapters[journal.main + 1], source)
    end

    -- Preserve the cleared prefix from the pre-Gloamwood order for this mode.
    if source.legacyMain then
        local legacyMain = 0
        for index = 1, source.legacyMain do
            if not legacyReceipt(hero, Content.legacyMainChapters[index].id, mode) then
                break
            end
            legacyMain = index
        end
        if legacyMain > 0 then
            journal.legacyMain = legacyMain
            for _, chapter in ipairs(Content.mainChapters) do
                if chapter.number > journal.main and chapter.legacyNumber <= legacyMain
                    and legacyReceipt(hero, chapter.id, mode) then
                    journal = completeFromReceipt(journal, chapter, source)
                end
            end
            updateFrontier(journal)
        end
    end

    for _, chapter in ipairs(Content.chapters) do
        if chapter.side and hero and legacyReceipt(hero, chapter.id, mode)
            and Content.accessible(journal, chapter.minMain, chapter.legacyMinMain) then
            journal = completeFromReceipt(journal, chapter, source)
        end
    end
    return journal
end

local function restoreLegacyPartials(journal, base, active, mode)
    local activeJournal = active and assert(Progress.upgrade(active.journal))
    if activeJournal and activeJournal.expansionVersion == 1 then
        activeJournal = assert(Progress.enableExpansion(activeJournal))
    end

    local activeChapter = active and Content.byId[active.missionId]
    if activeChapter and active.completed and not activeChapter.side then
        local main = active.returnToCampaign and active.campaignMain or activeJournal.main
        local nextChapter = Content.mainChapters[main + 1]
        activeChapter = nextChapter and hasChapterFields(activeJournal, nextChapter) and nextChapter or nil
    end

    -- The active chapter belongs to its server-bound mode. Other unscoped legacy partials belong to Easy.
    local function sourceFor(chapter)
        if activeChapter and activeChapter.id == chapter.id then
            return active.difficultyId == mode and activeJournal or nil
        end
        return mode == 'Easy' and base or nil
    end

    local function copyPartial(source, chapter)
        if source.expansionVersion == 1 and journal.expansionVersion ~= 1 then
            journal = assert(Progress.enableExpansion(journal))
        end
        copyChapterFields(journal, source, chapter)
    end

    local resumeSource = mode == 'Easy' and base or active and active.difficultyId == mode and activeJournal
    local resumeChapter = resumeSource and resumeSource.legacyResume and Content.byId[resumeSource.legacyResume]
    if resumeChapter and journal.legacyMain and resumeChapter.legacyNumber == journal.legacyMain + 1 then
        journal.legacyResume = resumeChapter.id
        local source = sourceFor(resumeChapter)
        if source and not source.clears[resumeChapter.id] then
            copyPartial(source, resumeChapter)
        end
    end

    local nextChapter = Content.mainChapters[journal.main + 1]
    for _, chapter in ipairs(Content.chapters) do
        local source = sourceFor(chapter)
        if source and not journal.clears[chapter.id] and not source.clears[chapter.id]
            and (chapter == nextChapter or chapter.side
                and Content.accessible(journal, chapter.minMain, chapter.legacyMinMain)) then
            copyPartial(source, chapter)
        end
    end
    return journal
end

function ModeProgress.claimed(hero, id, mode)
    local expeditions = hero and hero.expeditions
    if expeditions and expeditions.modeRewardClaims then
        local claims = expeditions.modeRewardClaims[mode]
        return claims and claims[id] == true or false
    end
    return hero and legacyReceipt(hero, id, mode) or false
end

function ModeProgress.journal(hero, mode)
    local expeditions = hero and hero.expeditions
    if expeditions and expeditions.modeJournals then
        return Progress.copy(expeditions.modeJournals[mode] or Progress.new())
    end

    local base = assert(Progress.upgrade(hero and hero.deepwood or Progress.new()))
    local journal = Progress.new()
    if base.expansionVersion == 1 then
        base = assert(Progress.enableExpansion(base))
        journal = assert(Progress.enableExpansion(journal))
    end
    journal = restoreLegacyClears(journal, base, hero, mode)
    journal = restoreLegacyPartials(journal, base, expeditions and expeditions.active, mode)
    if not Progress.validate(journal) then
        error('Invalid legacy mode journal: ' .. mode)
    end
    return journal
end

function ModeProgress.ensure(hero, paidClaims)
    local expeditions = hero.expeditions
    if expeditions and expeditions.modeJournals then
        return false
    end

    if paidClaims and next(paidClaims) then
        expeditions = expeditions or { version = 1, clears = {}, cacheProgress = {} }
        hero.expeditions = expeditions
        for id, modes in pairs(paidClaims) do
            expeditions.clears[id] = expeditions.clears[id] or {}
            for mode, paid in pairs(modes) do
                if paid then
                    expeditions.clears[id][mode] = true
                end
            end
        end
    end

    local journals, claims = {}, {}
    for _, mode in ipairs(ModeProgress.order) do
        journals[mode] = ModeProgress.journal(hero, mode)
        claims[mode] = {}
        for _, chapter in ipairs(Content.chapters) do
            if legacyReceipt(hero, chapter.id, mode) then
                claims[mode][chapter.id] = true
            end
        end
    end

    expeditions = expeditions or { version = 1, clears = {}, cacheProgress = {} }
    hero.expeditions = expeditions
    expeditions.modeJournals = journals
    expeditions.modeRewardClaims = claims
    expeditions.runsByMode = {}
    -- Keep the original checkpoint while new admissions use the actual frontier for the selected mode.
    if expeditions.active then
        expeditions.runsByMode[expeditions.active.difficultyId] = Progress.copy(expeditions.active)
    end
    return true
end

function ModeProgress.merge(base, update, chapterId)
    local journal = assert(Progress.upgrade(base or Progress.new()))
    local incoming = assert(Progress.upgrade(update))
    assert(chapterId == nil or Content.byId[chapterId], 'Unknown campaign chapter')

    local function includes(key)
        return not chapterId or belongsToChapter(key, chapterId)
    end

    if journal.expansionVersion == 1 or incoming.expansionVersion == 1 then
        journal = assert(Progress.enableExpansion(journal))
        incoming = assert(Progress.enableExpansion(incoming))
    end

    for _, field in ipairs(directlyMergedFields) do
        journal[field] = journal[field] or {}
        for key, value in pairs(incoming[field] or {}) do
            if includes(key) then
                journal[field][key] = value
            end
        end
    end

    -- A partial update can add progress, while the first recorded choice remains authoritative.
    journal.activities = journal.activities or {}
    journal.decisions = journal.decisions or {}
    journal.clues = journal.clues or {}
    for key, count in pairs(incoming.activities or {}) do
        if includes(key) then
            journal.activities[key] = math.max(journal.activities[key] or 0, count)
        end
    end
    for key, choice in pairs(incoming.decisions or {}) do
        if includes(key) then
            journal.decisions[key] = journal.decisions[key] or choice
        end
    end
    for key, values in pairs(incoming.clues or {}) do
        if includes(key) then
            local clues = journal.clues[key] or {}
            journal.clues[key] = clues
            for id, value in pairs(values) do
                clues[id] = value
            end
            -- Investigation progress is the union of distinct clues.
            local count = 0
            for _ in pairs(clues) do
                count = count + 1
            end
            journal.activities[key] = count
        end
    end
    if journal.choice == '' and (not chapterId or chapterId == 'DW-07') then
        journal.choice = incoming.choice
    end

    updateFrontier(journal)
    journal.coins = 0
    for id in pairs(journal.clears) do
        local chapter = Content.byId[id]
        journal.coins = journal.coins + (chapter.journalCoins or chapter.reward.coins)
    end
    assert(Progress.validate(journal), 'Invalid merged campaign journal')
    return journal
end

function ModeProgress.save(hero, active, chapterId)
    local expeditions = hero.expeditions
    local mode = active.difficultyId

    -- A replay journal's synthetic prefix is used for navigation. A replay event can merge its own chapter.
    if not active.replay or chapterId then
        expeditions.modeJournals[mode] = ModeProgress.merge(
            expeditions.modeJournals[mode], active.journal, active.replay and chapterId or nil
        )
    end
    if not active.partyAssist then
        expeditions.runsByMode[mode] = Progress.copy(active)
        return
    end

    -- Carry kills from the helper's own chapter home if they leave before the next objective save.
    local parked = expeditions.runsByMode[mode]
    if not parked then
        return
    end
    local chapter = Content.byId[parked.missionId]
    if parked.completed and chapter and not chapter.side then
        chapter = Content.mainChapters[parked.journal.main + 1]
    end
    if not chapter or chapter.id == active.missionId then
        return
    end

    local prefix = chapter.id .. ':'
    for key in pairs(active.kills) do
        if key:sub(1, #prefix) == prefix then
            local originalKey = parked.missionId == chapter.id and key:sub(#prefix + 1) or key
            parked.kills[originalKey] = true
        end
    end
end

return ModeProgress
