-- Run with Lune: lune run tests/retry
local Retry = require("../src/Retry")

local function check(name: string, ok: boolean)
	if not ok then
		error("FAILED: " .. name)
	end
	print("ok  " .. name)
end

local function clock()
	local c = { waits = {}, total = 0 }
	function c.wait(seconds: number)
		table.insert(c.waits, seconds)
		c.total += seconds
	end
	return c
end

local function failing(times: number, message: string?)
	local calls = 0
	return function()
		calls += 1
		if calls <= times then
			error(message or "request failed", 0)
		end
		return "saved"
	end,
		function()
			return calls
		end
end

do
	local c = clock()
	local call, calls = failing(0)
	local ok, result, tries = Retry.Run(call, { wait = c.wait })
	check("a working call runs once and does not wait", ok and result == "saved" and tries == 1 and calls() == 1 and #c.waits == 0)
end

do
	local c = clock()
	local call, calls = failing(2)
	local ok, _, tries = Retry.Run(call, { wait = c.wait, random = function() return 1 end })
	check("it retries until the call works", ok and tries == 3 and calls() == 3)
	check("the wait doubles each time", c.waits[1] == 1 and c.waits[2] == 2 and #c.waits == 2)
end

do
	local c = clock()
	local call, calls = failing(10)
	local ok, problem, tries = Retry.Run(call, { wait = c.wait, attempts = 3, random = function() return 0.5 end })
	check("it stops after the attempt limit and returns the last error", not ok and problem == "request failed" and tries == 3 and calls() == 3)
end

check("the delay is capped", Retry.Delay(10, 1, 30, 1) == 30)
check("jitter spreads the wait between 0 and the ceiling", Retry.Delay(3, 1, 30, 0) == 0 and Retry.Delay(3, 1, 30, 0.5) == 2)
check("random outside 0 to 1 is clamped", Retry.Delay(1, 1, 30, 5) == 1 and Retry.Delay(1, 1, 30, -5) == 0)

do
	local c = clock()
	local call, calls = failing(5, "104: Cannot store value")
	local ok, _, tries = Retry.Run(call, { wait = c.wait })
	check("a permanent error is not retried", not ok and tries == 1 and calls() == 1 and #c.waits == 0)
	check("a throttling error is retried", Retry.Retryable("429: request was throttled"))
	check("a code inside a longer message is still found", not Retry.Retryable("DataStoreService: 105: value too large"))
end

do
	local c = clock()
	local left = 0
	local function budget()
		return left
	end
	local call, calls = failing(0)
	local ok, _, tries = Retry.Run(call, {
		wait = function(s)
			c.wait(s)
			if c.total >= 3 then
				left = 2
			end
		end,
		budget = budget,
		cost = 2,
	})
	check("it waits for budget before spending a request", ok and tries == 1 and c.total == 3 and calls() == 1)
end

do
	local c = clock()
	local call, calls = failing(0)
	local ok, problem, tries = Retry.Run(call, { wait = c.wait, budget = function() return 0 end, maxBudgetWait = 4 })
	check("it gives up when the budget never comes back, without calling", not ok and problem == "out of request budget" and calls() == 0 and tries == 0 and c.total == 4)
end

check("zero or negative attempts still make one try", select(3, Retry.Run(failing(0), { attempts = 0 })) == 1)
print("all retry tests passed")
