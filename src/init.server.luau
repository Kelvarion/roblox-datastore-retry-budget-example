--!strict
-- How to use Retry in a game. Replace the store name and the update with your own.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")

local Retry = require(script:WaitForChild("Retry"))

local store = DataStoreService:GetDataStore("RetryExample_v1")

-- UpdateAsync uses one read and one write, so require both budgets
local function budget(): number
	return math.min(
		DataStoreService:GetRequestBudgetForRequestType(Enum.DataStoreRequestType.GetAsync),
		DataStoreService:GetRequestBudgetForRequestType(Enum.DataStoreRequestType.SetIncrementAsync)
	)
end

local function save(player: Player, coins: number): boolean
	local ok, problem = Retry.Run(function()
		return store:UpdateAsync(`player_{player.UserId}`, function(old)
			local data = old or { Coins = 0 }
			data.Coins = coins
			return data
		end)
	end, { attempts = 4, baseDelay = 1, budget = budget })
	if not ok then
		warn(`Save for {player.Name} failed: {problem}`)
	end
	return ok
end

Players.PlayerRemoving:Connect(function(player)
	save(player, 0) -- replace 0 with the player's real data
end)
