export const title = 'Search dialog async lifecycle'

function findChangedRun(from, to, targetPc) {
  for (const id of Object.keys(to.runPc)) {
    if (from.runPc[id] !== to.runPc[id] && to.runPc[id] === targetPc)
      return id
  }
  return null
}

function brokenFlags(v) {
  const active = Object.values(v.runPc).filter(p => p !== 'unused' && p !== 'done').length
  const latestActive = v.latestRun !== 0
    && !['unused', 'done'].includes(v.runPc[v.latestRun])
    && !(v.runPc[v.latestRun] === 'awaitInit' && v.initState[v.runInit[v.latestRun]] === 'rejected')
  return {
    active,
    cleared: v.term === '' && (v.found !== '' || v.loading),
    staleResults: !v.loading && v.found !== '' && v.found !== v.term,
    contradiction: v.failed && v.found !== '',
    stuckLoading: active === 0 && v.loading,
    prematureStop: latestActive && !v.loading,
    clobbered: v.staleCacheClobbered,
  }
}

export function state(v) {
  const b = brokenFlags(v)
  const issues = []
  if (b.cleared)
    issues.push('Cleared box kept results')
  if (b.staleResults)
    issues.push('Stale results settled')
  if (b.contradiction)
    issues.push('Error banner + results shown')
  if (b.stuckLoading)
    issues.push('Idle with stuck spinner')
  if (b.prematureStop)
    issues.push('Spinner stopped while searching')
  if (b.clobbered)
    issues.push('Stale catch wiped Pagefind')
  if (issues.length > 0)
    return issues.join(' / ')
  if (v.failed)
    return 'Search failed'
  if (v.loading)
    return b.active > 1 ? 'Searching (overlapping)' : 'Searching'
  if (v.found !== '')
    return `Showing results (${v.found})`
  return 'Idle'
}

export function step(action, from, to) {
  if (action === 'Open')
    return 'visitor opens search'
  if (action === 'TypeTerm')
    return `visitor types "${to.term}"`
  if (action === 'ClearTerm')
    return 'visitor clears query'
  if (action === 'InitSucceed')
    return 'Pagefind finishes loading'
  if (action === 'InitFail')
    return 'Pagefind fails to load'
  if (action === 'StartDebounce') {
    const r = findChangedRun(from, to, 'debouncing')
    return r ? `search #${r} ("${to.runTerm[r]}") starts debounce` : 'search starts debounce'
  }
  if (action === 'InitCatch') {
    const r = findChangedRun(from, to, 'done')
    return r ? `search #${r} ("${from.runTerm[r]}") catches load error` : 'search catches load error'
  }
  if (action === 'DebounceSuperseded') {
    const r = findChangedRun(from, to, 'done')
    return r ? `search #${r} ("${from.runTerm[r]}") debounce returns null` : 'debounce returns null'
  }
  if (action === 'DebounceResolve') {
    const r = findChangedRun(from, to, 'fetching')
    return r ? `search #${r} ("${to.runTerm[r]}") gets result list` : 'debounce gets result list'
  }
  if (action === 'SearchOrDataFail') {
    const r = findChangedRun(from, to, 'done')
    return r ? `search #${r} ("${from.runTerm[r]}") fetch fails` : 'search fetch fails'
  }
  if (action === 'DataResolve') {
    const r = findChangedRun(from, to, 'done')
    return r ? `search #${r} ("${from.runTerm[r]}") page fetch resolves` : 'page fetch resolves'
  }
  if (action === 'Done')
    return null
  return action
}
