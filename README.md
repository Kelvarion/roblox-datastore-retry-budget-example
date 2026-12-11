# Roblox DataStore retry and request-budget example

A small, tested Luau helper that retries a failed DataStore call with exponential backoff and jitter, and waits for request budget instead of spending requests it does not have.

MIT licensed. Free to copy into your game.

## What it does

- Retries with a doubling wait (1 s, 2 s, 4 s ...), capped, with random jitter so many servers do not retry at the same moment.
- Does not retry errors that can only fail again (key and value validation errors). You can replace that check.
- Before each try, asks a budget function how many requests are left. If there are not enough, it waits, but only up to a limit, then gives up without calling.
- Everything it needs from Roblox is passed in, so the tests run in plain Lune.

## Files

- `src/Retry.luau`: the helper (no Roblox services)
- `src/init.server.luau`: using it with `UpdateAsync` and `GetRequestBudgetForRequestType`
- `tests/retry.luau`: tests for retries, backoff, the cap, jitter, permanent errors and budget waits

## Run the tests

```
rokit install
lune run tests/retry
```

## Limits worth knowing

- It does not decide your request limits. Read them live with `DataStoreService:GetRequestBudgetForRequestType()` and check Roblox's current limits page.
- Retrying a save can still lose to another server writing the same key. Use `UpdateAsync` and keep the change small.
- This is not a data layer: no session locking, no loading, no autosave.

## Learn more

- Calculator: [DataStore request budget calculator](https://kelvarionworks.com/roblox/datastore-budget-calculator/)
- Guide: [Safe DataStore saving with retries and auto-save](https://kelvarionworks.com/roblox/how-to-build-safe-roblox-datastore-saving-with-retries-and-auto-save/)
- Fixing one player's saved entry safely in Studio: [DataGuard on the Creator Store](https://create.roblox.com/store/asset/124545796854104) ($14.99)
