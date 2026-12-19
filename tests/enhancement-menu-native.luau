-- Assembled by tools/prepare-enhancement-native-test.py for an isolated Studio place.
local Rules = require(game.ServerScriptService.Server.Inventory.InventoryRules)
local Catalog = require(game.ReplicatedStorage.Shared.ItemCatalog)
local E = require(game.ReplicatedStorage.Shared.Enhancement)
local F = require(game.ReplicatedStorage.Shared.EquipmentTransactions)
local saved = assert(Rules.addHero(Rules.new(42), 'hero', 'knight', Catalog))
local weapon = assert(Rules.equipped(saved, 'hero', 'weapon'))
weapon.enhancementLevel = 8
saved.wallet.gold = 100
assert(F.grant(saved, Rules, Catalog, 'hero', 'enhancement_gem', 18, 'gems'))
assert(F.grant(saved, Rules, Catalog, 'hero', 'magic_stone', 6, 'stones'))

local player = {UserId = 42, GetAttribute = function() return 'Lobby' end}
local loseReply = true
local state = {profile = Rules.copy(saved), valid = true}
state.store = {transact = function(_, _, transform)
    local first = assert(transform(Rules.copy(saved)))
    saved = assert(transform(Rules.copy(saved)))
    assert(saved.wallet.gold == first.wallet.gold)
    if loseReply then return nil, 'SaveUnknown' end
    return Rules.copy(saved)
end}
local accounts = {[player] = state}
local options = {heroSession = {
    getInventoryContext = function() return {heroId = 'hero', atHub = true} end,
    refresh = function() end,
}}
local Service = {refreshCharacter = function() end}
local function publish() end
local workspace = {GetAttribute = function() return 'Lobby' end}
-- INSERT SHOP BODY

local command = {
    action = 'Enhance', store = 'blacksmith', requestId = 'ninth', heroId = 'hero',
    instanceId = weapon.instanceId, itemVersion = weapon.version, revision = saved.revision,
    rulesVersion = E.version, expectedLevel = 8,
}
local before = Rules.copy(saved)
assert(Service.shop(player, command) == 'SaveUnknown')
local conflicting = Rules.copy(command)
conflicting.expectedLevel = 7
assert(Service.shop(player, conflicting) == 'RequestConflict')
loseReply = false
local reason, outcome = Service.shop(player, command)
assert(not reason and outcome.success and outcome.level == 9 and outcome.roll == nil)
assert(saved.wallet.gold == 50 and saved.items[weapon.instanceId].enhancementLevel == 9)
assert(Rules.quantity(saved, 'hero', 'enhancement_gem') == Rules.quantity(before, 'hero', 'enhancement_gem') - 18)
assert(Rules.quantity(saved, 'hero', 'magic_stone') == Rules.quantity(before, 'hero', 'magic_stone') - 6)
assert(state.valid and not state.shopPending)
print('InventoryService.shop lost-reply recovery PASS')

local gui = Instance.new('ScreenGui')
gui.Parent = game.CoreGui
local host = Instance.new('Frame')
host.Parent = gui
local client = game.StarterPlayer.StarterPlayerScripts.Client
local view = require(client.ArmoryView).create(host, function() error('unexpected UI trade') end, false, 'blacksmith')
local function snapshot(profile)
    local items = {}
    for _, item in pairs(profile.items) do table.insert(items, item) end
    return {heroId = 'hero', heroes = profile.heroes, items = items, revision = profile.revision, wallet = profile.wallet, ready = true}
end

for _, size in ipairs({Vector2.new(1108, 707), Vector2.new(844, 390), Vector2.new(667, 375)}) do
    host.Size = UDim2.fromOffset(size.X, size.Y)
    view.panel.Visible = true
    view.render(snapshot(before))
    view.setMode('Guide')
    task.wait(.2)
    local guide = view.panel.EnhancementGuide
    assert(guide.Visible and not view.panel.Offers.Visible)
    assert(guide.AttemptRules.Body.Text:find('guaranteed', 1, true))
    for target = 1, 9 do
        local body = guide['Stage' .. target].Body
        local cost = string.format('50 Gold + %d Gems + %d Magic Stones', 2 * target, math.max(0, target - 3))
        assert(body.Text:find(cost, 1, true) and body.Text:find('+' .. 3 * target .. '% base stats', 1, true))
        assert(body.TextBounds.Y <= body.AbsoluteSize.Y + 2, 'clipped guide text at +' .. target)
    end
    view.setMode('Enhance')
    local card = view.panel.Offers[weapon.instanceId]
    assert(card.Action1.Active and card.Description.Text:find('Guaranteed upgrade to +9', 1, true))
    assert(view.panel.EnhancementHelp.Visible and view.panel.PracticeEnhancement.Visible)
    local exchange = view.panel.Offers.StoneExchange
    assert(exchange.Action1.Caption.Text == 'BUY · 50 GOLD → 1 GEM')
    view.render(snapshot(saved))
    card = view.panel.Offers[weapon.instanceId]
    assert(not card.Action1.Active and card.Description.Text:find('MAX ENHANCEMENT', 1, true))
    assert(not card.Description.Text:find('Next:', 1, true))
    view.setMode('Practice')
    assert(view.panel.EnhancementPractice.Visible and not guide.Visible and not view.panel.Offers.Visible)
    assert(view.panel.EnhancementPractice.Instructions.Progress.Text:find('1 / 4', 1, true))
    print(string.format('Forge guide, upgrade, cap, and practice menu PASS at %dx%d', size.X, size.Y))
end
gui:Destroy()
print('TLT_GUARANTEED_ENHANCEMENT_NATIVE_PASS')
