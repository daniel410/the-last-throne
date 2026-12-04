local Service = {}

function Service.create(options)
    local inFlight = {}
    local serial = 0

    local function authorizedTarget(player, id)
        local context = options.context(player)
        local hero = options.active(player)
        if not context or context.inventoryLocked or not hero or hero.training
            or context.heroId ~= hero.heroId or not options.ready(player) then
            return
        end
        if options.pending(player) or options.inEncounter(player, context.heroId) then
            return
        end

        local journal = options.state(player, context.heroId)
        local target = options.rules.allowed(journal, id)
        if target then
            return target, context, journal and journal.expeditionRunId
        end
    end

    return function(player, id)
        if inFlight[player] then
            return false
        end

        local target, context, runId = authorizedTarget(player, id)
        if not target then
            return false
        end

        local needsPreparation = options.loaded and not options.loaded(target)
        inFlight[player] = true
        serial = serial + 1
        local request = serial

        local ok, moved, destination, pivot = pcall(function()
            if needsPreparation then
                if options.loading then
                    options.loading(player, 'Begin', request)
                end
                options.prepare(target)

                -- Preparing terrain can yield. Recheck the saved entitlement and character before moving.
                local current, currentContext, currentRunId = authorizedTarget(player, id)
                if not current or current.zone ~= target.zone or current.goalId ~= target.goalId
                    or currentRunId ~= runId or currentContext.heroId ~= context.heroId
                    or currentContext.epoch ~= context.epoch
                    or currentContext.characterGeneration ~= context.characterGeneration
                    or not options.loaded(current) then
                    return false
                end
                target = current
            end

            local arrival = options.destination(target, player, context.heroId)
            if not arrival then
                return false
            end
            return options.relocate(player, arrival) == true, target, arrival
        end)
        inFlight[player] = nil

        -- Even a warm move supersedes any older cover still awaiting replication.
        if options.loading then
            if ok and moved then
                options.loading(player, 'Arrived', request, pivot)
            elseif needsPreparation then
                options.loading(player, 'Cancelled', request, nil)
            end
        end
        if not ok then
            return false
        end
        return moved, destination
    end
end

return Service
