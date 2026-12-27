---- MODULE Search ----
EXTENDS Naturals

CONSTANTS TERMS, MAX_INITS, MAX_RUNS

VARIABLES
  term,
  loading,
  failed,
  found,
  pfRef,
  nextInit,
  initState,
  pfSearchSeq,
  nextRun,
  latestRun,
  runPc,
  runTerm,
  runInit,
  runSid,
  staleCacheClobbered

vars == <<
  term, loading, failed, found,
  pfRef, nextInit, initState, pfSearchSeq,
  nextRun, latestRun, runPc, runTerm, runInit, runSid,
  staleCacheClobbered
>>

InitIds == 1..MAX_INITS
RunIds == 1..MAX_RUNS

Init ==
  /\ term = ""
  /\ loading = FALSE
  /\ failed = FALSE
  /\ found = ""
  /\ pfRef = 0
  /\ nextInit = 1
  /\ initState = [i \in InitIds |-> "unused"]
  /\ pfSearchSeq = 0
  /\ nextRun = 1
  /\ latestRun = 0
  /\ runPc = [r \in RunIds |-> "unused"]
  /\ runTerm = [r \in RunIds |-> ""]
  /\ runInit = [r \in RunIds |-> 0]
  /\ runSid = [r \in RunIds |-> 0]
  /\ staleCacheClobbered = FALSE

(* open() in src/components/Search.vue:135-141 *)
Open ==
  /\ nextInit <= MAX_INITS
  /\ pfRef' = nextInit
  /\ initState' = [initState EXCEPT ![nextInit] = "pending"]
  /\ nextInit' = nextInit + 1
  /\ UNCHANGED <<
       term, loading, failed, found,
       pfSearchSeq, nextRun, latestRun, runPc, runTerm, runInit, runSid,
       staleCacheClobbered
     >>

(* watch(term) with non-empty value in src/components/Search.vue:105-116 *)
TypeTerm(t) ==
  /\ t \in TERMS
  /\ t /= term
  /\ nextRun <= MAX_RUNS
  /\ (pfRef /= 0 \/ nextInit <= MAX_INITS)
  /\ term' = t
  /\ failed' = FALSE
  /\ loading' = TRUE
  /\ nextRun' = nextRun + 1
  /\ latestRun' = nextRun
  /\ runPc' = [runPc EXCEPT ![nextRun] = "awaitInit"]
  /\ runTerm' = [runTerm EXCEPT ![nextRun] = t]
  /\ IF pfRef = 0
     THEN /\ pfRef' = nextInit
          /\ initState' = [initState EXCEPT ![nextInit] = "pending"]
          /\ nextInit' = nextInit + 1
          /\ runInit' = [runInit EXCEPT ![nextRun] = nextInit]
     ELSE /\ runInit' = [runInit EXCEPT ![nextRun] = pfRef]
          /\ UNCHANGED <<pfRef, initState, nextInit>>
  /\ UNCHANGED <<found, pfSearchSeq, runSid, staleCacheClobbered>>

(* watch(term) when input is cleared in src/components/Search.vue:105-112 *)
ClearTerm ==
  /\ term /= ""
  /\ term' = ""
  /\ failed' = FALSE
  /\ loading' = FALSE
  /\ found' = ""
  /\ latestRun' = 0
  /\ UNCHANGED <<
       pfRef, nextInit, initState, pfSearchSeq,
       nextRun, runPc, runTerm, runInit, runSid,
       staleCacheClobbered
     >>

(* startPagefind() resolves in src/components/Search.vue:63-74 *)
InitSucceed(i) ==
  /\ i \in InitIds
  /\ initState[i] = "pending"
  /\ initState' = [initState EXCEPT ![i] = "ready"]
  /\ UNCHANGED <<
       term, loading, failed, found,
       pfRef, nextInit, pfSearchSeq,
       nextRun, latestRun, runPc, runTerm, runInit, runSid,
       staleCacheClobbered
     >>

(* startPagefind() rejects in src/components/Search.vue:63-74 *)
InitFail(i) ==
  /\ i \in InitIds
  /\ initState[i] = "pending"
  /\ initState' = [initState EXCEPT ![i] = "rejected"]
  /\ UNCHANGED <<
       term, loading, failed, found,
       pfRef, nextInit, pfSearchSeq,
       nextRun, latestRun, runPc, runTerm, runInit, runSid,
       staleCacheClobbered
     >>

(* Earlier watchers awaiting the same Promise resume first (JS microtask FIFO). *)
FirstAwaiter(r) ==
  ~\E r2 \in RunIds :
    r2 < r /\ runPc[r2] = "awaitInit" /\ runInit[r2] = runInit[r]

(* await pagefind resolves and calls debouncedSearch() in Search.vue:116 *)
StartDebounce(r) ==
  /\ r \in RunIds
  /\ runPc[r] = "awaitInit"
  /\ initState[runInit[r]] = "ready"
  /\ FirstAwaiter(r)
  /\ pfSearchSeq' = pfSearchSeq + 1
  /\ runSid' = [runSid EXCEPT ![r] = pfSearchSeq + 1]
  /\ runPc' = [runPc EXCEPT ![r] = "debouncing"]
  /\ UNCHANGED <<
       term, loading, failed, found,
       pfRef, nextInit, initState,
       nextRun, latestRun, runTerm, runInit,
       staleCacheClobbered
     >>

(* catch block in src/components/Search.vue:125-133 *)
CatchRun(r) ==
  /\ pfRef' = 0
  /\ staleCacheClobbered' = (staleCacheClobbered \/ (pfRef /= 0 /\ pfRef /= runInit[r]))
  /\ runPc' = [runPc EXCEPT ![r] = "done"]
  /\ IF runTerm[r] /= term
     THEN UNCHANGED <<found, failed, loading>>
     ELSE /\ found' = ""
          /\ failed' = TRUE
          /\ loading' = FALSE
  /\ UNCHANGED <<
       term, nextInit, initState, pfSearchSeq,
       nextRun, latestRun, runTerm, runInit, runSid
     >>

InitCatch(r) ==
  /\ r \in RunIds
  /\ runPc[r] = "awaitInit"
  /\ initState[runInit[r]] = "rejected"
  /\ FirstAwaiter(r)
  /\ CatchRun(r)

(* debouncedSearch returns null when superseded by a newer searchID *)
DebounceSuperseded(r) ==
  /\ r \in RunIds
  /\ runPc[r] = "debouncing"
  /\ runSid[r] /= pfSearchSeq
  /\ runPc' = [runPc EXCEPT ![r] = "done"]
  /\ UNCHANGED <<
       term, loading, failed, found,
       pfRef, nextInit, initState, pfSearchSeq,
       nextRun, latestRun, runTerm, runInit, runSid,
       staleCacheClobbered
     >>

(* debouncedSearch returns non-null results and starts Promise.all(result.data()) *)
DebounceResolve(r) ==
  /\ r \in RunIds
  /\ runPc[r] = "debouncing"
  /\ runSid[r] = pfSearchSeq
  /\ runPc' = [runPc EXCEPT ![r] = "fetching"]
  /\ UNCHANGED <<
       term, loading, failed, found,
       pfRef, nextInit, initState, pfSearchSeq,
       nextRun, latestRun, runTerm, runInit, runSid,
       staleCacheClobbered
     >>

(* active search() or result.data() rejects into catch *)
SearchOrDataFail(r) ==
  /\ r \in RunIds
  /\ (runPc[r] = "fetching" \/ (runPc[r] = "debouncing" /\ runSid[r] = pfSearchSeq))
  /\ CatchRun(r)

(* Promise.all(result.data()) resolves in src/components/Search.vue:118-133 *)
DataResolve(r) ==
  /\ r \in RunIds
  /\ runPc[r] = "fetching"
  /\ runPc' = [runPc EXCEPT ![r] = "done"]
  /\ IF runTerm[r] /= term
     THEN UNCHANGED <<found, loading>>
     ELSE /\ found' = runTerm[r]
          /\ loading' = FALSE
  /\ UNCHANGED <<
       term, failed,
       pfRef, nextInit, initState, pfSearchSeq,
       nextRun, latestRun, runTerm, runInit, runSid,
       staleCacheClobbered
     >>

Done ==
  /\ \A r \in RunIds : runPc[r] \in {"unused", "done"}
  /\ \A i \in InitIds : initState[i] \in {"unused", "ready", "rejected"}
  /\ UNCHANGED vars

Next ==
  \/ Open
  \/ \E t \in TERMS : TypeTerm(t)
  \/ ClearTerm
  \/ \E i \in InitIds : InitSucceed(i)
  \/ \E i \in InitIds : InitFail(i)
  \/ \E r \in RunIds : StartDebounce(r)
  \/ \E r \in RunIds : InitCatch(r)
  \/ \E r \in RunIds : DebounceSuperseded(r)
  \/ \E r \in RunIds : DebounceResolve(r)
  \/ \E r \in RunIds : SearchOrDataFail(r)
  \/ \E r \in RunIds : DataResolve(r)
  \/ Done

Spec == Init /\ [][Next]_vars

(* Invariants *)
ClearedHidesResults ==
  term = "" => (found = "" /\ ~loading)

ResultsMatchSettledTerm ==
  (~loading /\ found /= "") => found = term

NoContradictoryError ==
  ~(failed /\ found /= "")

NoStuckLoading ==
  (\A r \in RunIds : runPc[r] \in {"unused", "done"}) => ~loading

NoPrematureLoadingStop ==
  ( /\ latestRun /= 0
    /\ runPc[latestRun] \notin {"unused", "done"}
    /\ ~(runPc[latestRun] = "awaitInit" /\ initState[runInit[latestRun]] = "rejected")
  ) => loading

NoStaleCacheReset ==
  ~staleCacheClobbered

====
