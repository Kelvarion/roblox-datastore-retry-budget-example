--!strict
-- DataStore retry with backoff and a request-budget check. No Roblox services are used here:
-- the clock, the wait, the random jitter and the budget are passed in, so Lune can test it.

local Retry = {}

export type Options = {
	attempts: number?, -- tries in total, default 4
	baseDelay: number?, -- seconds before the 2nd try, doubled each time, default 1
	maxDelay: number?, -- longest single wait, default 30
	cost: number?, -- requests one try uses, default 1 (UpdateAsync is one read and one write: ask for both if you track them together)
	budget: (() -> number)?, -- requests left right now; in a game, wrap DataStoreService:GetRequestBudgetForRequestType
	maxBudgetWait: number?, -- the most seconds to wait for budget before giving up, default 10
	wait: ((number) -> ())?, -- default task.wait
	random: (() -> number)?, -- 0 to 1, default math.random
	retryable: ((string) -> boolean)?, -- default Retry.Retryable
}

-- Errors that mean "your request is wrong", so trying again can only fail again.
-- Codes are in the message, for example "104: Cannot store ...". Check the current error code list in the
-- DataStore documentation and change this to suit your game.
local PERMANENT = { "101", "102", "103", "104", "105", "106" }

function Retry.Retryable(message: string): boolean
	for _, code in PERMANENT do
		if string.find(message, "^" .. code .. ":") or string.find(message, "[^%d]" .. code .. ":") then
			return false
		end
	end
	return true
end

-- Seconds to wait before the next try. attempt is the try that just failed (1 for the first).
-- "Full jitter": a random wait from 0 to the doubled delay, so many servers do not retry together.
function Retry.Delay(attempt: number, base: number, cap: number, random: number): number
	local ceiling = math.min(cap, base * 2 ^ (attempt - 1))
	return ceiling * math.clamp(random, 0, 1)
end

-- Runs call() until it works. Returns ok, result or the last error message, and the number of tries made.
function Retry.Run(call: () -> any, options: Options?): (boolean, any, number)
	local o: Options = options or {}
	local attempts = math.max(1, math.floor(o.attempts or 4))
	local base, cap = o.baseDelay or 1, o.maxDelay or 30
	local cost = o.cost or 1
	local wait = o.wait or function(seconds: number)
		task.wait(seconds)
	end
	local random = o.random or math.random
	local retryable = o.retryable or Retry.Retryable
	local lastError: any = "no attempt was made"

	for attempt = 1, attempts do
		-- do not spend a request the budget cannot cover: wait, but only for so long
		if o.budget then
			local waited = 0
			local step = 1
			while o.budget() < cost do
				if waited >= (o.maxBudgetWait or 10) then
					return false, "out of request budget", attempt - 1
				end
				wait(step)
				waited += step
			end
		end

		local ok, result = pcall(call)
		if ok then
			return true, result, attempt
		end
		lastError = tostring(result)
		if attempt == attempts or not retryable(lastError) then
			return false, lastError, attempt
		end
		wait(Retry.Delay(attempt, base, cap, random()))
	end
	return false, lastError, attempts
end

return Retry
