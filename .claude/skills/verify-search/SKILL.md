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

## Current baseline findings (at sync commit `38ec45da`)

Four invariants fail on `src/components/Search.vue` as written at `38ec45da`. Each counterexample was replayed against real Vue 3 reactive refs executing the exact control flow of `Search.vue`, and all four reproduce.

1. **`NoStaleCacheReset` (4 steps).** Visitor types `"a"` (starts `init1`), opens search again (`open()` overwrites `pagefind` with `init2`), `init1` rejects, and `catch` sets `pagefind = undefined` before checking whether `pagefind` still points to `init1`.
2. **`NoPrematureLoadingStop` (6 steps).** Visitor types `"a"` (`init1`), opens search (`init2`), clears the box, and types `"a"` again (`search #2` awaits `init2`). When `init1` rejects, `search #1` sees `value === term.value` (`"a" === "a"`) and sets `loading = false` and `failed = true` while `search #2` is still pending on `init2`.
3. **`NoContradictoryError` (9 steps).** Visitor types `"a"` (`search #1` gets a result list and awaits `result.data()`), clears the box, and types `"a"` again (`search #2`). When `search #2` fails (`failed = true`, `found = undefined`) and `search #1` resolves afterward, `search #1` sees `value === term.value` (`"a" === "a"`), sets `found` to results, and never resets `failed = false`. The template renders `"Search failed"` above the result list.
4. **`NoStuckLoading` (9 steps).** Visitor types `"a"` (`search #1` awaits `init1`), reopens search (`open()` creates `init2`), and types `"b"` (`search #2` awaits `init2`). `init2` resolves first so `search #2` starts `debouncedSearch("b")` (`searchID = 1`). `init1` resolves second so `search #1` calls `debouncedSearch("a")` on the shared Pagefind module (`searchID = 2`), superseding `search #2`. `search #2` gets `null` and returns early without clearing `loading`. `search #1` sees `"a" !== "b"` and also returns early without clearing `loading`. Both watchers exit with `loading === true` forever.

`ClearedHidesResults`, `ResultsMatchSettledTerm`, and `NoDeadlock` hold at `38ec45da`.

## Scope

Checked exhaustively (2,493 distinct states, under 1 second):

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
2. **Check for a modeling error.** If a step in the counterexample is impossible in Vue 3 or Pagefind (for example, after you change `Search.vue` to pass a monotonic request token or guard `pagefind === current`), update the matching action in `Search.tla` so the model matches the new code, then rerun `/statechart`.
3. **Never delete or loosen an invariant to get a pass.** If a UI requirement genuinely changed, tell the user and let them decide.

## Confirm the check can still fail

After updating `Search.tla` (for example, once `Search.vue` fixes the four baseline findings), test one scratch break in both `src/components/Search.vue` and `Search.tla`, confirm `/statechart` reports the expected violation, and then revert both scratch edits.

| Scratch change in `Search.vue` and `Search.tla` | Expected violation |
| --- | --- |
| Remove `found.value = undefined` in `if (!value)` (`found' = found` in `ClearTerm`) | `ClearedHidesResults` |
| Remove `value !== term.value` in `watch` success path (drop `IF runTerm[r] /= term` in `DataResolve`) | `ResultsMatchSettledTerm` |
| Set `pagefind = undefined` unconditionally in `catch` | `NoStaleCacheReset` |
| Omit `failed.value = false` on success when two same-term runs overlap | `NoContradictoryError` |

## Coverage record

| Covered code | Modeled by |
| --- | --- |
| `src/components/Search.vue`: `term`, `found`, `loading`, `failed`, `pagefind` | `term`, `found`, `loading`, `failed`, `pfRef` |
| `src/components/Search.vue`: `open()` | `Open` |
| `src/components/Search.vue`: `startPagefind()` resolution and rejection | `InitSucceed`, `InitFail` |
| `src/components/Search.vue`: `watch(term, ...)` non-empty and empty branches | `TypeTerm`, `ClearTerm`, `StartDebounce`, `DebounceSuperseded`, `DebounceResolve`, `DataResolve`, `InitCatch`, `SearchOrDataFail` |
| `dist/pagefind/pagefind.js`: `PagefindWrapper.debouncedSearch()` `searchID` superseding | `pfSearchSeq`, `runSid`, `DebounceSuperseded` |

Sync commit: `38ec45da`. The model was confirmed to describe `src/components/Search.vue` at this commit.

Check whether `Search.vue` changed after the sync commit:

```bash
git log --oneline 38ec45da..HEAD -- src/components/Search.vue
```

If that prints commits, inspect each change, update `Search.tla` if the async control flow changed, rerun `/statechart`, and only then move the sync commit forward. Do not advance the sync commit without confirming that `Search.tla` still matches `src/components/Search.vue`.
