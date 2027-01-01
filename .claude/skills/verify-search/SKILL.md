---
name: verify-search
description: Check the async search and Pagefind lifecycle in src/components/Search.vue with a TLA+ model. Use before finishing any change to Search.vue (startPagefind, watch(term), open, loading, failed, found, or Pagefind caching) or when upgrading Pagefind. Verifies that overlapping queries, dialog reopens, debounce cancellation, and load failures never leave a stuck spinner, show an error banner alongside results, display stale settled results, or wipe a live Pagefind promise.
---

# Verify search lifecycle

`src/components/Search.vue` runs inside `Header.vue` on every page. Visitors can type, clear, retype, and reopen the dialog while `startPagefind()`, `debouncedSearch()`, and `Promise.all(result.data())` are in flight. This skill checks every interleaving of those async steps inside a small TLA+ model.

## What is checked

Each invariant states one promise to visitors and the harm if it breaks.

| Property | Promise | Harm if broken |
| --- | --- | --- |
| `ClearedHidesResults` | Clearing the query hides results and stops the spinner right away | Visitors see stale results or a spinning icon in an empty search box |
| `ResultsMatchSettledTerm` | Once loading stops, any shown results match the current query | Visitors click links for an older query after editing the input |
| `NoContradictoryError` | The dialog never shows the failure banner and search results at the same time | Visitors see "Search failed" directly above working results |
| `NoStuckLoading` | Once every in-flight search exits, `loading` is false | The search icon pulses forever with no results and no error |
| `NoPrematureLoadingStop` | While the latest query's search is still running, `loading` stays true | An older search turns off the spinner while the current search is still running |
| `NoStaleCacheReset` | A failing old search never clears a newer `pagefind` promise created by `open()` | One stale error forces the next search to destroy and reload Pagefind |

## Run it

Read every check result with the pstack `/statechart` skill against these three files:

- Model: `.claude/skills/verify-search/Search.tla`
- Config: `.claude/skills/verify-search/Search.cfg`
- Plain-English view: `.claude/skills/verify-search/Search.view.mjs`

Run `/statechart` into a scratch output directory outside the repo so generated charts stay out of git. When an invariant breaks, `/statechart` reports the shortest step-by-step counterexample in plain words. When all invariants pass, `/statechart` reports every holding rule and draws a state chart when within its state budget.

## Current result

All six invariants and `NoDeadlock` hold.

An earlier version of `Search.vue` broke four of them (`NoStaleCacheReset`, `NoPrematureLoadingStop`, `NoContradictoryError`, `NoStuckLoading`) because it compared query text to decide whether a search was still current. Typing `"a"`, clearing the box and typing `"a"` again made an old search look current. Two checks prevent this, so keep both:

- `seq !== searchSeq` after every `await` and in `catch`. Each change to the query, including clearing it, takes a new number.
- `pagefind === current` in `catch`, so a failed search only drops the promise it was waiting on.

## Scope

Checked exhaustively (2,433 distinct states, under 1 second):

- All interleavings of up to `MAX_INITS = 2` `startPagefind()` calls and `MAX_RUNS = 2` non-empty `watch(term)` runs over two distinct non-empty queries (`"a"`, `"b"`) plus clearing to `""`.
- JavaScript microtask FIFO ordering for multiple watchers awaiting the same `pagefind` promise (`FirstAwaiter`).
- Pagefind's shared `searchID` cancellation inside `debouncedSearch()`, where a newer `debouncedSearch()` makes an older pending `debouncedSearch()` return `null`.

Not covered:

- Internal steps inside `startPagefind()` (`destroy()`, `options({ baseUrl: '/' })`, `init()`) interleaving with a second `startPagefind()` or destroying the worker mid-`result.data()` (treated as a `SearchOrDataFail` rejection instead of modeling separate `initial_options` loss).
- `isMatch()` text filtering, `toRows()` escaping, keyboard navigation (`ArrowUp`/`ArrowDown`/`Enter`), IME composition (`keyCode === 229`), and `astro:before-swap` closing the dialog.
- Real browser timing, network retries, or more than 2 concurrent `startPagefind()` / search runs.

## Reading a failure

When `/statechart` reports a failing invariant after a change to `src/components/Search.vue`:

1. **Replay the path against `Search.vue`.** Walk each numbered step in `report.md` against `src/components/Search.vue`. If the same sequence of events happens in the code, the failure is a real bug. Fix `Search.vue`, never weaken the invariant.
2. **Check for a modeling error.** If a step in the counterexample is impossible in Vue 3 or Pagefind (for example, after you change when a search counts as current), update the matching action in `Search.tla` so the model matches the new code, then rerun `/statechart`.
3. **Never delete or loosen an invariant to get a pass.** If a UI requirement genuinely changed, tell the user and let them decide.

## Confirm the check can still fail

After updating `Search.tla`, test one scratch break in both `src/components/Search.vue` and `Search.tla`, confirm `/statechart` reports the expected violation, and then revert both scratch edits.

| Scratch change in `Search.vue` and `Search.tla` | Expected violation |
| --- | --- |
| Remove `found.value = undefined` in `if (!value)` (`found' = found` in `ClearTerm`) | `ClearedHidesResults` |
| Remove `seq !== searchSeq` after `Promise.all` (drop `IF r /= latestRun` in `DataResolve`) | `ClearedHidesResults` |
| Set `pagefind = undefined` unconditionally in `catch` (`pfRef' = 0` in `CatchRun`) | `NoStaleCacheReset` |
| Compare `value !== term.value` instead of `seq !== searchSeq` in `catch` (`runTerm[r] /= term` in `CatchRun`) | `NoPrematureLoadingStop` |

## Coverage record

| Covered code | Modeled by |
| --- | --- |
| `src/components/Search.vue`: `term`, `found`, `loading`, `failed`, `pagefind`, `searchSeq` | `term`, `found`, `loading`, `failed`, `pfRef`, `latestRun` |
| `src/components/Search.vue`: `open()` | `Open` |
| `src/components/Search.vue`: `startPagefind()` resolution and rejection | `InitSucceed`, `InitFail` |
| `src/components/Search.vue`: `watch(term, ...)` non-empty and empty branches | `TypeTerm`, `ClearTerm`, `StartDebounce`, `DebounceSuperseded`, `DebounceResolve`, `DataResolve`, `InitCatch`, `SearchOrDataFail` |
| `dist/pagefind/pagefind.js`: `PagefindWrapper.debouncedSearch()` `searchID` superseding | `pfSearchSeq`, `runSid`, `DebounceSuperseded` |

The model matches `src/components/Search.vue` as of the last commit that changed `Search.tla`. Check whether `Search.vue` changed after it:

```bash
git log --oneline "$(git log -1 --format=%h -- .claude/skills/verify-search/Search.tla)"..HEAD -- src/components/Search.vue
```

If that prints commits, inspect each change, update `Search.tla` if the async control flow changed, and rerun `/statechart`.
