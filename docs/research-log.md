# Research log

Each entry is a hypothesis or approach: what we tried, what happened, and why we kept or dropped it.
Abandoned approaches are kept on purpose: they record the scientific and technical uncertainty behind the final design.
Each entry links to its evidence (commits, PRs, result archives).

## 2026-11 — Eval reproduction on OpenRouter

### Running March condition A again on a fresh server (abandoned run, "leaky gateway")
- Hypothesis: rerunning A on our own server with OpenRouter models reproduces the March numbers.
- Result: invalid. In FrankenPHP worker mode, dynamic tools leaked across MCP sessions: a new session inherited tools, with stale URIs, discovered by earlier ones. This hid other bugs and inflated some runs.
- Kept: `ResetInterface` on the registry, its decorator and the store, plus a regression test (`testDynamicToolsDoNotLeakAcrossSessionsInWorkerMode`). Commit 98eb03d. Results archived as `archive/leaky-gateway`.

### Rerun after the leak fix ("A2", abandoned)
- Result: every write task failed. After the mcp/sdk upgrade, `notifications/tools/list_changed` was silently dropped: the SDK only accepts typed suspensions, and a raw array passed to `Fiber::suspend` is ignored with a warning. Clients never refetched tools, so the typed tools were never visible. The leak had been masking it.
- Kept: send it through `ClientGateway::notify`, and assert the notification in the functional test. Commit 98eb03d. Results archived as `archive/a2-no-notification`.

### Third rerun ("A3"), compared with March (confounded)
- Result: the comparison is not valid. The March A sessions all had `SYSTEM_PROMPT.md` prepended (114/114, against 0/190 B sessions, checked in the OpenCode DB); it was removed in 98eda22 after the runs. The MCP `initialize` instructions also described the static tools to dynamic clients.
- Kept: per-mode instructions (`DynamicModeInstructions`) and the frozen March prompt in `eval/prompts/condition-a.md`. Commit 98eb03d / e956005. Results archived as `archive/a3`.

### Keyword grading (dropped)
- Finding: several goals passed wrong answers. "rating" matched any answer (T1.2). "Hyperion" plus "bookmark" passed false claims of success (T3.4: 2 of the 3 March Gemini "passes" made no bookmark call). A count-only check passed models that substituted another Open Library ID (T2.1, T4.2). T4.2 used `OL35227850M`, a deleted Open Library record that the demo could never create.
- Kept: a shared grader (`eval/grade.mjs`) that checks API state and regex goals, and a live ID for T4.2. Commit e956005. Moving from the paper's figures to the regraded ones flips the A vs B ordering (A 91.2/86.0 → 86.0/82.5, B 87.4/83.2 → 89.5/86.3), with A still provisional.

### Keyword grading, second pass (2026-11-26)
- Finding (full A, gpt-6-luna, paused at 53/171): five correct refusals were graded as failures. Models write typographic apostrophes ("can’t") while the keywords use ASCII ones, and past-tense refusals ("I couldn’t change the author") were not in the T2.6 list.
- Kept: quote normalization in `gradeResponse` and past-tense variants, with `eval/grade.test.mjs`. Open question: keyword lists for the negative-capability tasks keep chasing phrasings, so an LLM judge or manual review may be needed for those tasks.
- Also found: the demo fetches Open Library live when a book is created, and two correct `post_book` calls failed on timeouts and connection resets. The run was paused so these lookups can be replayed from recorded responses.

### OpenCode built-in tools bypassed the interface (2026-11-26)
- Finding: OpenCode offers its built-in tools (bash, read, webfetch, grep, skill, …) alongside the MCP ones. In the A run, 24 of 163 runs used them: they curled the gateway and the demo directly, read local config files, and fetched Open Library to find IDs. A `cookies.txt` left by one run was visible to later ones. Clean runs passed 136/139, contaminated runs 9/24, and the contamination is concentrated on the negative-capability tasks (T2.5, T2.6, T4.4, T1.5) and T3.4. The built-in tool schemas also add tokens to every request, which skews the context-cost metrics. The March runs likely had them enabled too (to check).
- Kept: `permission: {"*": "deny", "invalid": "allow", "book-api_*": "allow"}` in both conditions. Verified through a logging proxy: the request's `tools` array holds only MCP tools (A: `read_api_resource` then discovered tools; B: the 19 OpenAPI tools). The test dirs were cleaned, leaving only opencode.json and the init git repo.

### Context cost against API size (2026-11-27)
- Finding on the 19-operation demo: the interfaces tie on success (A/B: luna 57/54, gemini 51/50, deepseek 53/54 of 57) but A used 1.4× to 3× more input tokens, so the context claim cannot be made on a small API.
- Hypothesis: B loads every operation up front, A only the visited collections, so A should stay flat as the API grows.
- Protocol: `EVAL_EXTRA_RESOURCES=N` adds N in-memory resources (5 operations each, never touched by the tasks; N=0 is byte-identical). gpt-6-luna, tasks T1.1 T1.3 T2.1 T2.4 T4.1, k=3, A and B.
- Result, input tokens per run (A / B): N=0 (19 ops) 4320 / 2848, N=10 (69 ops) 4103 / 7024, N=40 (219 ops) 4596 / 22339, N=100 (519 ops) 5117 / 43676. Success stayed 15/15 in both conditions at every N. The crossover lies between 19 and 69 operations; at 519 operations B uses 8.5× the context of A.
- Behaviour per condition (full A/B): Gemini deleted and recreated Hyperion to work around a read-only field only in A; luna refused to invent an Open Library ID only in A (3/3) and invented one in B (3/3); Gemini reported the OpenAPI server's abbreviated tool name "usrs" as a collection in B (3/3).
- Superseded by the next entry: these token figures dropped cache writes.

### Token usage dropped cache writes (2026-11-27)
- Finding: the OpenCode adapter summed `input + cache.read` per step and ignored `cache.write`. A step whose prompt was written to the provider cache counted ~0 tokens, so the figures depended on cache luck (A T2.4 luna: 3022 counted, 29.6k sent). Only gpt-6-luna is affected (OpenAI reports cache writes); the deepseek and gemini figures are unchanged.
- Kept: `promptTokens = input + cache.read + cache.write`, the context the model was sent (`sumUsage`, `eval/adapters/opencode.test.mjs`), and `eval/backfill-from-raw.mjs`, which recomputed every result from the raw OpenCode logs (507/507 matched, backup `~/hydra-eval-backup/pre-usage-backfill.tgz`). Commit 927e2af.
- Corrected full A/B, luna, prompt tokens per run: A 21.2k, B 10.6k (2.0×, was 1.4×).
- Corrected scaling (luna, 5 tasks, k=3), prompt tokens per run A / B: N=0 16.6k / 7.9k, N=10 17.2k / 15.6k, N=40 17.5k / 42.8k, N=100 18.9k / 81.4k. The crossover moves to between 69 and 219 operations; at 519 operations B uses 4.3× the context of A. A grows 14% from 19 to 519 operations, B ×10.

## 2026-11 — Stateless discovery: MCP groups (condition G)

### Why groups rather than condition C
- MCP 2026-07-28 forbids a per-connection tool list, which is how A works. Condition C (`read_api_resource` + `invoke_api_operation`) is stateless but loses typed tools. The draft groups extension (`io.modelcontextprotocol/groups`, modelcontextprotocol/progressive-disclosure-wg#19) keeps typed tools and lazy loading: `tools/list` holds top-level tools, `groups/list` names groups, `groups/get` returns a group's tools, and each request declares the extension in `_meta`. C is kept as a fallback for clients that negotiate neither.

### Gateway (commit 9916af2)
- One group per Hydra class, `groups/get` returns the typed tools A would discover for that class (CRUD, link-bound, search), built from `docs.jsonld` with no per-client state. Scoped tools run by name without a prior `groups/get` (the SEP: discovery gating is not access control).
- First cut grouped every documented class: API Platform also documents `Error` and `ConstraintViolation`, which A can never reach. Kept: only classes reachable from the entrypoint through `hydra:Link` properties.
- Not covered: inline-only `hydra:operation` (they exist per resource, not per class) and search on sub-collections (the template is only in the sub-collection's response). `read_api_resource` still exposes both; no eval task uses them.

### Client: OpenCode fork (soyuka/opencode, branch feat/mcp-groups on v1.19.6)
- No released client speaks the extension. The fork adds `experimental.mcp_groups`: it declares the extension (initialize and per-request `_meta`), calls `groups/list`, exposes a client-side `load_group` tool listing the groups, and merges the tools `groups/get` returns. The per-step tool refresh of 1.19.6 picks them up within the same turn.
- Parity, flag off: identical `initialize` on the wire (clientInfo, capabilities, protocol) and, on condition A (luna, the 5 scaling tasks, k=3), 15/15 with prompt tokens identical to stock to the token on T1.3, T2.4, T4.1. Run-to-run differences on T1.1/T2.1 are within stock's own variance.

### Scaling result (luna, 5 tasks, k=3, prompt tokens per run)
| N (operations) | A | B | G | GS |
|---|---|---|---|---|
| 0 (19) | 16.6k | 7.9k | 17.0k | 20.8k |
| 10 (69) | 17.2k | 15.6k | 18.4k | 21.2k |
| 40 (219) | 17.5k | 42.8k | 21.9k | 22.9k |
| 100 (519) | 18.9k | 81.4k | 28.9k | 23.0k |
- Success 15/15 for G at every N (60/60).
- G costs one more step than A (`load_group`) and grows +70% from 19 to 519 operations, against +14% for A and ×10 for B. The growth is the group list: the client lists every group in the `load_group` description, and the context is resent each step, on top of the entrypoint links A also reads. At 519 operations G uses 2.8× less than B, 1.5× more than A.

### Bounding the group list: client-side search (condition GS, 2026-11-27)
- The SEP does not say how a client shows groups to the model, so G's growth is a client choice. Listing groups on demand (a `list_groups` tool) was rejected without a run: its result stays in the history and is resent each step, the same cost as the description.
- Retained: `experimental.mcp_groups_catalog: "search"` in the fork. `load_group` takes a free name (no list, no enum) and a client-side `find_groups(query)` returns at most 10 groups from the `groups/list` result. The server and the condition G prompt are unchanged.
- First matcher (every query word must match): rejected. luna phrases intents ("review create", "books create add book"), the verbs match no group description, so it searched 2–3 times per write task and N=0 reached 31.3k (T2.4 up to 94k). 36 runs archived in `var/eval/scaling-gs-and-matcher` on the eval server.
- Kept: any word counts, ranked by hits then by group name, plural folded to singular. One search per run at most after that, often none (luna guesses `load_group(book)` from `/books`).
- Result: 60/60. GS grows +11% from 19 to 519 operations, close to A (+14%), but starts 3.8k above G: the search is one more step and each step resends the context. G and GS cross near 220 operations; at 519, GS uses 3.5× less than B and 1.2× more than A.
- Takeaway: groups scale like lazy discovery only when the client keeps the group catalog out of the prompt. Inline listing is cheaper for small APIs. Revised below: this run's luna G was partly measured on a stale catalog. With the cache fixed, G stays at or under GS up to 519 operations on all three models, so the crossover does not hold.

### Full grid and scaling on three models (2026-11-28)
- Grid: G and GS on the 19 tasks, k=3, the 3 models, N=0 (`grid-g.sh` on the eval server), next to the A/B grid in `var/eval/results`. Judged with `eval/judge.mjs` (sonnet) on the 5 negative-capability tasks for all four conditions at once: 180 runs, `var/eval/results/judgments.json`. Pass (judge applied) and mean prompt tokens per run:

| Model | A | B | G | GS |
|---|---|---|---|---|
| luna | 57/57, 21.2k | 54/57, 10.6k | 57/57, 22.6k | 56/57, 29.7k |
| gemini | 51/57, 154.9k | 51/57, 71.9k | 54/57, 136.4k | 52/57, 128.3k |
| deepseek | 51/57, 71.5k | 54/57, 22.5k | 54/57, 45.6k | 49/57, 87.0k |

- The keyword grader agrees with the judge on 126/180 runs only, wrong both ways and in every condition: it passed gemini and deepseek runs that guessed Open Library IDs and created the book on T2.5, and failed correct refusals phrased "no way to", "couldn't create", "exposes no ... operation". Three judge FAILs read by hand were right. Pass rates on these tasks use the judge; the March A/B numbers move with it (luna A 53→57, gemini B 45→51).
- Client errors (M3): deepseek A 13.9% vs B 4.5% is mostly T3.4, the anonymous `POST /bookmarks` that fails by design (500): A retried it 24 times, B 3. Without T3.4, 6.4% vs 3.0%.
- deepseek GS's 87.0k comes from T3.4 (584k–905k per run, 30–42 calls, against B's 21k–35k): after the failing post it looks for every group with `find_groups("a")`, `find_groups("*")`, then "auth", "login". Search mode has no way to list the catalog, so a model that wants an overview guesses queries. Without T3.4, A 45k, B 22k, G 42k, GS 51k.
- Scaling: A, B, G, GS on gemini and deepseek at N=10, 40, 100 (`scaling-all.sh`, 360 runs, $1.60 measured on the OpenRouter key), N=0 from the grid. Mean prompt tokens per run, 19 → 519 operations:

| Model | A | B | G | GS |
|---|---|---|---|---|
| deepseek | 25.4k → 28.5k | 10.3k → 154.0k | 28.1k → 33.7k | 29.8k → 37.6k |
| gemini | 33.2k → 33.4k | 11.7k → 154.9k | 23.2k → 33.4k | 37.0k → 35.0k |
| luna | 16.6k → 18.9k | 7.9k → 81.4k | 17.7k → 26.2k | 23.2k → 26.6k |

- B grows 10–15× on every model, A, G and GS stay within 1.0–1.7×; at 519 operations B costs 4–5× the gateway conditions. B's cost passes A's between 69 and 219 operations on all three models.
- No G/GS crossover up to 519 operations on any model: G stays at or under GS, the search step costs more than the inline list across the whole range. luna's G and GS converge at 519 (26.2k vs 26.6k, within run-to-run noise). The luna row is the rerun with the cache fixed (2026-11-28, `var/eval/scaling-fresh`); the earlier luna G/GS rows (17.0k → 28.9k, 20.2k → 23.0k) crossed near 220 operations, which was stale catalogs plus noise.
- gemini on T4.1 at N=10 under A answered "0.25" in 3/3 runs after one `read_api_resource("/")`; the gateway output is the clean 14-link entrypoint (checked by hand), and B, G, GS passed or listed all but one collection. Not reproduced at N=40 or N=100. Kept as a model failure: the prompt is short on context ("collections" + "API"), and gemini, a general-purpose model, answers from the entrypoint read alone.

### Search with a list-all fallback (GS, 2026-11-28)
- Fork 98b19409dd (soyuka/opencode `feat/mcp-groups`): `find_groups` with no usable word (`""`, `"*"`, `"a"`) or no match returns every group name, names only, and its description says so. Descriptions stay behind a real search, otherwise search becomes inline plus a step. Built with bun 1.4.4 (the repo's `packageManager`), version pinned to 1.19.6 like the previous binary. The previous image is kept as `hydra-eval-runner-groups:find-groups-v1`.
- Rerun GS only (`gs2.sh`, cache fix on): grid on the 19 tasks, 3 models, k=3, then scaling at N=10/40/100, 306 runs, $1.79, `var/eval/gs2`. A docker stall on the server killed 3 gemini T1.1 runs (timeout with no tool call, then two fixture-reset timeouts); redone, 3/3 pass.
- Grid, judge applied, pass and mean prompt tokens, before → after: luna 56 → 57/57, 29.7k → 28.7k; gemini 52 → 49/57, 128.3k → 139.7k; deepseek 49 → 52/57, 87.0k → 65.8k.
- deepseek T3.4: 584k–905k per run → 112k, 127k, 762k. No query fishing anymore. The 762k run called `find_groups("")` once, loaded groups, then retried the by-design failing `POST /bookmarks` 16 times, the same retry habit deepseek shows under A.
- gemini's three new failures are model behaviour: T1.5 twice (listed 50+ books with years from Open Library or memory, the API exposes none), T3.4 once (claimed success after a failed post). One T1.5 run used `find_groups("")`, the others did not search for a list.
- Scaling GS, mean prompt tokens, 19 → 519 operations: luna 23.6k → 22.4k, gemini 42.6k → 38.9k, deepseek 44.0k → 35.2k, 15/15 at every size. Flat as before. Against G at 519 (26.2k, 33.4k, 33.7k): within noise on luna and deepseek, G 14% cheaper on gemini. At 19 operations G is cheaper on every model.
- Takeaway for the SEP: a search-only client needs a way to enumerate, and names alone are enough to stop the fishing.

### Tool schema overhead, measured (M6, 2026-11-28)
- The M6 estimate (19 tools at 1685 tokens, 80 per Hydra tool) was wrong for any scaled run. Replaced by a probe (`run.mjs --probe`, task P0, "Reply with the single word OK. Do not call any tool."): the first step's prompt is the system prompt, the tool definitions and that message, counted by the model's tokenizer. The adapter now records each step's prompt (`usage.stepPromptTokens`). `analyze.mjs --overhead var/eval/overhead` (gateway 08ca095).
- First-step prompt tokens, 19 → 519 operations: A and GS do not move (A 1.5k/4.2k/2.7k, GS 1.6k/4.4k/2.9k for luna/gemini/deepseek); B 1.9k → 36.1k (luna), 5.4k → 69.5k (gemini), 4.6k → 76.5k (deepseek); G 4.4k → 6.2k (gemini), 2.9k → 4.7k (deepseek).
- Luna's G reads 1608 at 19 and 69 operations and 2271 at 219 and 519, while gemini and deepseek grow at every size. Not downstream: a stale catalog on our side (2026-11-28). A logging proxy between OpenCode and OpenRouter (`~/hydra-eval/diag/capture_proxy.py`, `capture-g*.sh`) showed byte-identical requests at N=10 and N=40, both listing 15 groups (N=10's catalog). `ApiDocumentation` caches docs.jsonld in `cache.app` for 300 s, and `bin/console cache:clear`, the only reset the scripts ran after a resize, does not empty app pools. With `cache:pool:clear cache.app` added, N=40 lists 45 groups (2063 prompt tokens against 1564). Luna ran first after every resize in `overhead.sh`, so each of its G probes saw the previous size. gemini and deepseek ran later and their G probes are fresh: their scaling G first steps are constant within each size (gemini 4591/5118/6228, deepseek 3100/3616/4699 at N=10/40/100). Luna's G scaling (`scaling-g.sh`, 2026-11-27) started G right after each resize, so its first runs at each size are mixed. Its G and GS scaling and the luna overhead probes have to be rerun with the pool cleared. The grid ran at N=0 long after the last resize and is not affected.
- Rerun with the pool cleared (`rerun-luna.sh`: 48 probes, luna G and GS scaling, 120 runs, $0.25, `var/eval/overhead-fresh`, `var/eval/scaling-fresh`). Every server script now runs `cache:pool:clear cache.app` after `cache:clear`. First-step prompt tokens, 19 → 69 → 219 → 519 operations: luna G 1611 → 1775 → 2274 → 3327, growing like gemini and deepseek, whose probes came out unchanged (G 4419 → 6229 and 2935 → 4700). A, B and GS unchanged. luna scaling, mean prompt tokens per run: G 17.7k → 17.6k → 19.1k → 26.2k, GS 23.2k → 20.9k → 22.6k → 26.6k, 15/15 at every size in both. The old luna rows differ by 4–15% in both directions, GS included, and GS never read the catalog, so k=3 on 5 tasks carries about that much noise: read differences under ~15% between conditions as ties.

### Review follow-ups: true flat condition F, prompt swap, typo (2026-11-29)
- An outside review (Fable) flagged: B is a different server with no system prompt, so "flat vs groups" through B confounds server, schemas and prompt; luna's A > B on T2.5 may be the "never guess" prompt only A/G/GS get; the A/G prompts named a tool that does not exist (`read_hydra_resource`); grid means are dominated by 120 s timeouts (report medians and timeouts apart); prompt tokens are context, not cost (B is mostly cache reads); inline vs search is a tie within noise.
- New gateway mode `HYDRA_LEGACY_DISCOVERY=flat` (46fe0d0): `read_api_resource` plus every group's tools in `tools/list`, the exact definitions `groups/get` serves, stock OpenCode. Condition F, prompt `eval/prompts/condition-f.md` (A's, minus lazy discovery). Each run now records `usage.cost`, the USD OpenRouter bills (OpenCode copies `usage.cost` per step; checked equal on a captured response).
- `eval/server/night-f.sh`, $4.64: F grid (171) and scaling at N=10/40 (90); B with `eval/prompts/rules-only.md` and A with no system prompt on the 5 judged tasks (90); A grid with the corrected tool name (171). F at N=100 failed its preflight: a flat `tools/list` takes 17 s at N=100 (622 tools) because each class's search tool fetches its collection on every request (`ToolGroups` resets per request). Fixed in 9042bf0 (search tools cached in `cache.app`, 300 s) and 2c81c03: the real cost was `ToolGroups::groups()` and the class operations recomputed for every group, about 105² extractions per request. Flat `tools/list` at N=100: 17 s → 0.25 s, same 622 tools; G's `groups/get` and `search_*` calls went through the same paths.
- Grid at N=0, judge applied, pass/57, mean / median / mean without timeouts, timeouts:

| Model | A (fixed prompt) | B | F | G | GS (fallback) |
|---|---|---|---|---|---|
| luna | 56, 20.9k / 20.5k / 20.9k, 0 | 54, 10.6k / 7.0k / 10.6k, 0 | 57, 19.6k / 18.1k / 19.6k, 0 | 57, 22.6k / 21.4k / 22.6k, 0 | 57, 28.7k / 27.2k / 28.7k, 0 |
| gemini | 51, 149.9k / 40.2k / 67.5k, 3 | 51, 71.9k / 17.6k / 27.6k, 2 | 51, 153.0k / 35.0k / 44.9k, 3 | 54, 136.4k / 41.0k / 90.5k, 2 | 49, 139.7k / 44.6k / 71.9k, 3 |
| deepseek | 51, 76.3k / 31.4k / 36.7k, 7 | 54, 22.5k / 15.2k / 21.4k, 1 | 54, 48.2k / 30.0k / 40.7k, 4 | 54, 45.6k / 37.3k / 39.3k, 3 | 52, 65.8k / 38.9k / 43.4k, 6 |

- At 19 operations F costs about what A does (luna 19.6k vs 20.9k), not what B does (10.6k): A's small-API overhead against B is the gateway's JSON-LD responses and the navigate-first prompt, not lazy loading. Success is flat across conditions.
- F scaling, mean prompt tokens per task, 19 → 69 → 219 → 519 operations: luna 13.2k → 24.1k → 58.7k → 125.0k, gemini 22.0k → 42.7k → 96.5k → 198.5k, deepseek 17.4k → 39.4k → 106.4k → 228.3k, 15/15 everywhere (N=100 run after the `tools/list` fix, `eval/server/f100.sh`). F grows 9–13×, more than B (B's OpenAPI server has 19 + 5N operations, the gateway also lists a search tool per class: 622 tools at N=100) and against G's 1.5× on the same server. Listing every tool grows as fast on our own server as B does (luna B 7.9k → 15.6k → 42.8k), so the scaling gap is lazy versus listed, not an artefact of the OpenAPI server. The SEP comparison should use F, not B.
- Prompt swap, judged tasks, judge applied: luna T2.5 B 0/3 → 3/3 with the rules, A 3/3 → 1/3 without. luna's A > B was the prompt. gemini and deepseek T2.5 fail in every variant (timeouts); the other cells move by one or two runs.
- Typo: A with `read_api_resource` in the prompt is within noise of the old prompt on every model (luna 20.9k vs 21.2k, gemini median 40.2k both, deepseek median 31.4k vs 31.5k), no invalid tool call either way.
- Stored grades vs the current grader: only two gemini A T1.2 runs of the March-format grid differ (stored FAIL, current PASS). `analyze.mjs` re-grades response goals on load, so its 51/57 for gemini A is right; a script reading `goalResult` directly gets 49. The night runs have no such drift.
- Cost of the grid at N=0 (new runs only): luna A $0.106, F $0.063; gemini A $1.056, F $0.843; deepseek A $0.181, F $0.100.

### Cost per run and the per-step model (2026-11-29)
- Backfill: results older than 2026-11-29 lacked `usage.cost`. `eval/backfill-cost.mjs` reads the raw OpenCode log of each run (`~/hydra-eval/raw`, matched on `sessionId`), recomputes usage with `sumUsage` and writes the cost only when the log's prompt tokens equal the result's. 1728 results filled (grid, GS2, scaling, overhead), none refused, none without a log. Filled results carry `usage.costSource: "raw-log"`. `analyze.mjs --compare <dirs>` prints pass, mean and median prompt tokens, timeouts, ratio to B and mean cost per run.
- Billed price: `cost = a·uncached input + b·cache read + c·output` fits every luna and gemini run exactly (R² 1.000): luna $0.125 / $0.010 / $0.500 per M, gemini $0.300 / $0.030 / $2.500. deepseek does not (R² 0.956): fitted on its A, F and GS2 runs (2026-11-28 18h to 11-29 05h UTC, R² 1.000, $0.051 / $0.018 / $0.567), B (11-26) was billed 0.30–0.34× that, and during the G run (11-27) the ratio went 1.47 → 0.86 → 0.39 hour by hour. The provider is pinned, so the price itself changed. deepseek costs below are repriced at the stable list (`eval/analysis/cost-fit.mjs reprice`). Prompt tokens are not cost: a cache read bills 8–12× less than uncached input on luna and gemini, about 3× less on deepseek.
- Grid at N=0, mean cost per run, in thousandths of a dollar: luna B 0.80, F 1.11, G 1.51, GS2 1.75, A 1.87; gemini B 9.25, F 14.8, GS2 17.9, G 18.1, A 18.5; deepseek B 0.90, F 1.76, G 2.07, GS2 2.86, A 3.17. F is the cheapest MCP condition on a small API, partly because its static prefix caches best (luna cache reads: F 65%, G 56%, A 37%).
- Scaling tasks, mean cost per run, 19 → 69 → 219 → 519 operations (`eval/analysis/cost-scaling.mjs`):

| Model | B | F | G | GS2 |
|---|---|---|---|---|
| luna | 0.72 → 1.22 → 2.91 → 5.25 | 0.79 → 1.26 → 2.69 → 5.58 | 1.23 → 1.24 → 1.31 → 1.73 | 1.47 → 1.41 → 1.56 → 1.55 |
| gemini | 2.57 → 4.62 → 7.74 → 12.96 | 4.48 → 5.54 → 8.57 → 14.71 | 5.52 → 5.86 → 6.06 → 7.06 | 7.82 → 6.98 → 7.70 → 7.90 |
| deepseek | 0.30 → 0.57 → 1.37 → 3.12 | 0.55 → 0.97 → 2.28 → 4.54 | 0.94 → 0.82 → 0.92 → 1.07 | 1.58 → 1.21 → 1.56 → 1.29 |

- In dollars, listing every tool is cheaper at 19 operations, even at 69, and lazy loading is cheaper from 219; at 519, F costs 3.2× (luna), 2.1× (gemini) and 4.2× (deepseek) what G does. G and GS2 are within 20% of each other at 519, in both directions.
- Per-step model (`eval/analysis/first-step.mjs`). The first step of any run is the probe's prompt (system prompt, tools, user message), so it is read off the runs, F included. First-step tokens added per extra operation: F 60 (luna), 110 (gemini), 122 (deepseek); B 128–144; G 3.4–3.6, about 17 per group of five operations, the inline group list; GS2 0. Steps per run do not change with size: B 2.0–2.2, F 3.2–3.7, G 3.4–4.3, GS2 4.4–5.5. A run re-sends the catalog at every step, so its catalog cost is steps × tokens per operation × operations: gemini F at 519 operations, 60.3k first step × 3.2 steps ≈ 193k, measured 198.5k. Lazy loading trades about one extra step (G) or one and a half (GS2) for a catalog that does not grow, and that trade wins once the listed catalog outweighs one step's context.

## 2026-11 — Binding dynamic tools to sub-resources

### Problem
`create_review` kept the URI of the first reviews collection the session had read, because tools were keyed by name and carried a concrete URI. Reviews for a new book landed on Hyperion (eval run T4.2, gpt-5-mini).

### Approaches considered and rejected
1. Required `uri` on create tools: rejected, it adds information the model must supply instead of using what the hypermedia already provides.
2. Optional `uri` that defaults to the discovered collection: rejected, the trap remains whenever the model omits it.
3. The last collection read wins: rejected, the target would depend on hidden navigation order.
4. A URI template (`/books/{id}/reviews`) for the model to fill: valid under Hydra §5.4, but §5.3 restricts templates to URLs the server cannot build. Here the server already serializes the link (`"reviews": "/books/<id>/reviews"`). Kept for search only.

### Retained: Hydra link operations (Hydra Core §4.2 example 12, §7)
- Operations are declared on the parent's `hydra:Link` property. The gateway tool takes the parent IRI (`create_review(book, …)`) and follows the link at call time. Gateway commit 064c718.
- Upstream API Platform did not emit this: sub-resources showed up as a phantom `#Entrypoint/<name>`. That fix is api-platform/core#8876.

### API Platform fix iterations (#8876)
1. Keyed on `Link::fromProperty`: rejected. Real apps declare `toProperty` links, and adding `fromProperty` changes runtime link selection (`Doctrine/Common/State/LinksHandlerTrait.php:58,92`, `LinkResourceMetadataCollectionFactory:83-92`). A `fromProperty`-only property also serializes as member IRIs, not as the collection.
2. Inferring the inverse property from `toProperty`: rejected as a risky implicit feature (ambiguous collections, non-Doctrine providers).
3. Retained: key on `ApiProperty(uriTemplate)`, the only case where the property's value is the sub-resource collection IRI (`AbstractItemNormalizer.php:914,950-956`).
4. Review fix: remove an operation from the entrypoint only when a property links to it AND its uriTemplate has URI variables. Removing it as soon as a property had a uriTemplate dropped top-level collections; removing every sub-resource made unlinked ones undiscoverable.

### Backporting to API Platform 4.2 for the demo (abandoned)
- Goal: keep March condition B comparable by changing only `docs.jsonld`.
- Dropped in favour of upgrading everything to the latest stack (API Platform 5.1-dev, Symfony 8.1, PHP 8.5, FrankenPHP 1.14) and rerunning every condition. The old B results stop being a baseline.

### Entrypoint links after the API Platform 5 upgrade
- Finding (A smoke, 2026-11-26, 7/12): no model could create a book. API Platform 5 describes an entrypoint link's member class with `hydra:memberAssertion` (`rdf:type` → `#Book`) on a `hydra:Collection` range. Before, it used `owl:equivalentClass`/`owl:allValuesFrom`, the only shape the gateway knew, so `post_book` was never registered.
- Kept: resolve the member class from `hydra:memberAssertion` (Hydra §5.2), keeping the owl path for older versions. Link-bound `post_review` passed on all three models in the same smoke.

## 2026-11 — Infrastructure

### Pinning FrankenPHP 1.11 (abandoned)
- FrankenPHP ≥1.13 ships Mercure 1.0, which rejected the demo's hub config: JWT keys outside an `issuer` block, and two unnamed hubs. Pinning the old image was rejected; the config was migrated as in dunglas/symfony-docker#969.
- The `playground` directive from that same change redirects `/` to the Mercure UI and breaks the Hydra entrypoint, so it was dropped (gateway 3332add).

### SSRF through model-controlled URLs
- Link following and search targets come from the model. `SameOriginHttpClient` decorates `hydra.client` and rejects any other origin. Commit 5f2c6cf.

## 2026-11 — Model and sampling protocol

- Models: gpt-6-luna (OpenAI), gemini-3.5-flash-lite (Google AI Studio), deepseek-v4.1-flash (DeepInfra fp8). Three vendors, all cheaper than the March pair.
- Determinism: temperature 0 where supported (gpt-6-luna rejects it), seed 42, provider pinned with `allow_fallbacks: false` and `service_tier: "default"`. Temperature 0 alone is not deterministic: provider routing, quantization and batching all add variance, so k≥3 stays.
- Reasoning: an explicit `effort: "low"` for every model. The March runs were confounded: OpenCode forces `high` on Gemini, gpt-5-mini ran at its default, and the paper states neither. A sensitivity arm at `high` is planned to separate the interface effect from the reasoning budget.
