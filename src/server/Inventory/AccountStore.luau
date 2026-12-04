-- Adapter owns UpdateAsync; this module never replaces a failed read with a new profile.
local Delivery = game and require(script.Parent.Parent.Lobby.DeliveryRules)
	or dofile("src/server/Lobby/DeliveryRules.luau")

local AccountStore = {}
AccountStore.__index = AccountStore

local function ownedLease(profile, token, epoch)
	local lease = profile and profile.lease
	if lease and lease.token == token and profile.epoch == epoch then
		return lease
	end
end

local function wasReleasedBy(profile, token, epoch)
	local release = profile and profile.release
	return release and not profile.lease and release.token == token and release.epoch == epoch
end

local function validProfile(store, profile)
	return store.rules.validate(profile, store.catalog) and Delivery.valid(profile)
end

function AccountStore.new(adapter, rules, catalog, clock, waitForRetry, token)
	return setmetatable({
		adapter = adapter,
		rules = rules,
		catalog = catalog,
		clock = clock,
		waitForRetry = waitForRetry,
		token = token,
		profiles = {},
		leaseSeconds = 120,
	}, AccountStore)
end

function AccountStore:update(userId, transform)
	for attempt = 1, 3 do
		local outcome, replayed
		local ok, result = pcall(function()
			return self.adapter:UpdateAsync("account:" .. userId, function(current)
				outcome, replayed = nil, nil
				if current ~= nil
					and (type(current) ~= "table" or current.userId ~= userId or not validProfile(self, current)) then
					outcome = "Incompatible"
					return nil
				end
				local nextProfile, errorCode, repeated = transform(current, self.clock())
				outcome, replayed = errorCode, repeated
				return nextProfile
			end)
		end)
		if ok then
			if outcome then return nil, outcome end
			if type(result) ~= "table" then return nil, "Unavailable" end
			self.profiles[userId] = self.rules.copy(result)
			return self.rules.copy(result), nil, replayed
		end
		if attempt < 3 then self.waitForRetry(0.4 * 2 ^ (attempt - 1)) end
	end
	return nil, "SaveUnknown"
end

function AccountStore:open(userId, releasedEpoch)
	return self:update(userId, function(current, time)
		if releasedEpoch then
			-- A rolled-back transfer may see the release or our own unacknowledged reopen.
			local lease = current and current.lease
			local stillOwned = lease and lease.token == self.token
				and (current.epoch == releasedEpoch or current.epoch == releasedEpoch + 1)
			if not stillOwned and not wasReleasedBy(current, self.token, releasedEpoch) then
				return nil, "AccountBusy"
			end
		end
		local profile = current or self.rules.new(userId)
		local lease = profile.lease
		if lease and lease.token ~= self.token and lease.expiresAt > time then return nil, "AccountBusy" end
		profile = self.rules.copy(profile)
		if self.rules.upgrade then profile = self.rules.upgrade(profile, self.catalog) end
		if not self.rules.validate(profile, self.catalog) then return nil, "Incompatible" end
		if not lease or lease.token ~= self.token then profile.epoch = profile.epoch + 1 end
		profile.lease = {token = self.token, epoch = profile.epoch, expiresAt = time + self.leaseSeconds}
		profile.release = nil
		return profile
	end)
end

function AccountStore:transact(userId, transform)
	local known = self.profiles[userId]
	if not known then return nil, "Unavailable" end
	local epoch = known.epoch
	return self:update(userId, function(profile, time)
		local lease = ownedLease(profile, self.token, epoch)
		if not lease or lease.expiresAt <= time then return nil, "AccountBusy" end

		local nextProfile, errorCode, repeated = transform(self.rules.copy(profile))
		if not nextProfile then return nil, errorCode end
		if not validProfile(self, nextProfile) then return nil, "Incompatible" end
		if nextProfile.lease then nextProfile.lease.expiresAt = time + self.leaseSeconds end
		return nextProfile, nil, repeated
	end)
end

function AccountStore:renew(userId, transform)
	local known = self.profiles[userId]
	if not known then return nil, "Unavailable" end
	-- An expired lease can only be renewed if nobody released or replaced this exact owner.
	return self:update(userId, function(current, time)
		if not ownedLease(current, self.token, known.epoch) then return nil, "AccountBusy" end

		local profile = self.rules.copy(current)
		if transform then
			local errorCode
			profile, errorCode = transform(profile)
			if not profile then return nil, errorCode end
			if not validProfile(self, profile) then return nil, "Incompatible" end
		end
		profile.lease.expiresAt = time + self.leaseSeconds
		return profile
	end)
end

function AccountStore:close(userId)
	local profile = self.profiles[userId]
	if not profile then return end
	local epoch = profile.epoch
	local result, errorCode = self:update(userId, function(current, time)
		if wasReleasedBy(current, self.token, epoch) then return current end
		local lease = ownedLease(current, self.token, epoch)
		if not lease or lease.expiresAt <= time then return nil, "AccountBusy" end

		local released = self.rules.copy(current)
		released.lease = nil
		released.release = {token = self.token, epoch = epoch}
		return released
	end)
	if result then self.profiles[userId] = nil end
	return result, errorCode
end

return AccountStore
