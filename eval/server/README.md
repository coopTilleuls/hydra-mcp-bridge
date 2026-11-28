# Eval server setup

Copy of `~/hydra-eval` on the eval server (2026-11-28), so a run can be reproduced from the repo. Paths assume that layout: the demo API in `demo/`, this repository in `gateway/`, the OpenRouter key in `openrouter.env` (not tracked).

- `env.sh`: compose commands and eval variables, sourced by every script.
- `setup.sh`: starts the demo and the gateway, builds `hydra-eval-runner`.
- `demo.eval.yaml`, `gateway.compose.eval.yaml` (lives at `gateway/compose.eval.yaml`): compose overrides for the eval ports and the `EVAL_EXTRA_RESOURCES` knob.
- `oc-isolated.sh`: runs each OpenCode call in its own container (`EVAL_OC_IMAGE`), raw output in `raw/`.
- `runner/`: stock OpenCode 1.19.6. `runner-groups/`: the same image with the fork binary as `opencode`.
- `test-*/opencode.json`: the OpenCode project per condition (A `test-hydra-mcp`, B `test-openapi-mcp`, G `test-hydra-groups-mcp`, GS `test-hydra-groups-search-mcp`).
- Run scripts: `grid-g.sh` (G/GS grid), `scaling*.sh`, `overhead.sh` (M6 probe), `rerun-luna.sh`, `gs2.sh` (GS with the list-all fallback), `parity-then-g.sh`, `gradecheck.*`.
- `diag/`: the logging proxy used to capture what OpenCode sends to OpenRouter.

After resizing the demo, scripts run `cache:clear` and `cache:pool:clear cache.app`: docs.jsonld is cached in `cache.app` for 300 s and `cache:clear` keeps app pools.

The fork binary (`runner-groups/opencode`, not tracked) is built from soyuka/opencode `feat/mcp-groups` with bun 1.4.4: `OPENCODE_VERSION=1.19.6 bun run build --single` in `packages/opencode`. Commit 98b19409dd for `gs2.sh`, 0d4e4d11f8 (image `hydra-eval-runner-groups:find-groups-v1`) for the earlier G/GS runs.
