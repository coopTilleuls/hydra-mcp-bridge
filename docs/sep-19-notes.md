# Notes for the groups SEP (progressive-disclosure-wg#19)

Raw material for a comment written by hand. The modelcontextprotocol org requires disclosing AI assistance in PRs, issues and comments (`AI_POLICY.md` in modelcontextprotocol/modelcontextprotocol): the gateway and the eval harness were built with AI assistance, say so.

## Thread context (2026-11-28)

- The spec does not say how a client presents groups to the model ("does **not** mandate how a client exposes the resulting instructions or scoped primitives").
- helloeve (11-07), local 8B/14B, 19 tools: groups save context but "do not beat a flat list the model can already read".
- abcreativ (11-16), 521 tools: upfront capability text helped more than grouping.
- No sponsor yet. Beta needs an Extensions Track SEP and a reference implementation in an official SDK (php-sdk is one). Stable needs one client and one server interoperating: the gateway and the OpenCode fork are that pair.

- #20 (helloeve, open, no measurements committed): TypeScript helper `@modelcontextprotocol/ext-grouping` over `@modelcontextprotocol/sdk` 1.27.x, flat `groups/get` shape, drops `ttlMs`/`cacheScope` (not in the base SDK). Clients: `groups-agent` (Claude, `list_groups` + `get_group` tools) and `groups-mod` (Claude Code plugin, group list injected in the prompt, `open_group`). Both are our inline presentation; no search variant anywhere. chughtapan's 4 review threads (membership, Identity, caching) unanswered.
- Other implementations: panyam/mcpkit (Go). #11 uses the older id `io.modelcontextprotocol/grouping`. #18 (Apify, 70k+ tools) asks for `tools/resolve`, no data.
- Ours matches #19: id `io.modelcontextprotocol/groups`, plural methods, flat result, `ttlMs`/`cacheScope` kept. A PHP server and a third client (OpenCode, inline and search) next to #20's TypeScript ones.
- Where to share: findings PR to `docs/experimental-findings.md` (CONTRIBUTING asks for reproducible detail, clients/servers tested, what worked/didn't/untested), a short #19 comment linking it, a line on Discord `#primitive-grouping-ig`.

## Setup

- Gateway: one group per Hydra class, generated from docs.jsonld, no hand-written groups. OpenCode fork negotiating `io.modelcontextprotocol/groups`.
- 19 tasks on a books API, 3 models through OpenRouter (gpt-6-luna, gemini-3.5-flash-lite, deepseek-v4.1-flash), reasoning effort low, k=3.
- Tokens: prompt tokens billed by the provider (input + cache), summed per task. Not a serialization size.
- Scaling: 19 → 519 operations with extra classes no task touches.
- Conditions: flat (the same gateway with every group's tools in `tools/list`, stock OpenCode; an earlier version of these notes used a separate OpenAPI MCP server as flat, which confounded server, schemas and prompt), inline (every group in the `load_group` description and enum), search (`find_groups(query)`, catalog out of the prompt).

## Numbers

Mean prompt tokens per task, 19 → 519 operations (scaling tasks):

| model | flat | inline | search |
|---|---|---|---|
| luna | 13.2k → 125.0k | 17.7k → 26.2k | 23.6k → 22.4k |
| gemini | 22.0k → 198.5k | 23.2k → 33.4k | 42.6k → 38.9k |
| deepseek | 17.4k → 228.3k | 28.1k → 33.7k | 44.0k → 35.2k |

Search column: client with the list-all fallback (fork 98b19409dd).

- Flat grows 9–13×, groups stay under 1.7×, same server, same tool definitions, same prompt. Flat already costs more than inline at 69 operations.
- At 19 operations flat is cheapest (13–22k vs 18–28k for inline; agrees with helloeve).
- Pass rates on the full grid (/57, judge applied): luna flat 57, inline 57, search 57; gemini 51 / 54 / 49; deepseek 54 / 54 / 52 (flat = F, search with the list-all fallback). Groups do not cost success.
- First-step prompt (tool definitions): inline grows with the API (luna 1.6k → 3.3k, gemini 4.4k → 6.2k, deepseek 2.9k → 4.7k), search stays flat.
- Billed cost per task, 19 → 519 operations, thousandths of a dollar (deepseek repriced at one price list, its provider's price moved during the runs): flat 0.79 → 5.58 (luna), 4.48 → 14.71 (gemini), 0.55 → 4.54 (deepseek); inline 1.23 → 1.73, 5.52 → 7.06, 0.94 → 1.07. Flat is cheaper at 19 operations, even at 69, 2–4× dearer at 519. Cache reads soften flat's growth but do not remove it, every step re-sends the catalog.
- Inline and search are indistinguishable end to end from 19 to 519 operations: at 519, luna 26.2k vs 22.4k, deepseek 33.7k vs 35.2k, gemini 33.4k vs 38.9k, and paired by task the sign flips on every model. Identical GS reruns on luna gave 23.0k / 26.6k / 22.4k at 519. Use the first-step probe (deterministic) for the per-step cost, not these means.

## Points for the spec

1. Client presentation decides how the cost grows. Inline adds about 17–18 tokens per group to every step (first-step probe, deterministic), search stays constant but pays an extra step. End to end the two are within noise up to 519 operations, so neither is a clear default.
2. Search alone needs a way to enumerate. Without it deepseek called `find_groups("a")`, `find_groups("*")` on T3.4 when it could not name the group, 584k–905k tokens per run. With an empty query returning group names (names only), those runs dropped to 112k–127k (one outlier at 762k from retrying a failing write, not searching). A client offering search should also be able to list (a SHOULD on the client side?).

Method and raw results: `docs/research-log.md`.
