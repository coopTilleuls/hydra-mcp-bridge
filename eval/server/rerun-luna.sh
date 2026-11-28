#!/bin/bash
# Rerun after the stale docs.jsonld cache (2026-11-28): overhead probes on the 3 models, luna G and GS scaling.
# Writes to fresh dirs so nothing is skipped. Stops on the first failure.
. ~/hydra-eval/env.sh
cd ~/hydra-eval
R=/home/soyuka/hydra-eval/gateway/var/eval
LUNA=openrouter/openai/gpt-6-luna
run() { # dir condition model extra-args
  image=$([ $2 = G ] || [ $2 = GS ] && echo hydra-eval-runner-groups || echo hydra-eval-runner)
  docker run --rm --network host --env-file ~/hydra-eval/openrouter.env -e EVAL_EXTRA_RESOURCES=$n -e EVAL_RESULTS_DIR=$1 \
    -e EVAL_OC_IMAGE=$image -e EVAL_TEST_HYDRA_GROUPS_DIR=/home/soyuka/hydra-eval/test-hydra-groups-mcp -e EVAL_TEST_HYDRA_GROUPS_SEARCH_DIR=/home/soyuka/hydra-eval/test-hydra-groups-search-mcp \
    -v /var/run/docker.sock:/var/run/docker.sock -v /home/soyuka/hydra-eval:/home/soyuka/hydra-eval -w /home/soyuka/hydra-eval/gateway hydra-eval-runner \
    bash -c ". ../env.sh && node eval/run.mjs --condition $2 --model $3 --skip-existing $4"
  rc=$?
  [ $rc -ne 0 ] && { echo "EXIT $rc at N=$n $2 $3 $4"; EVAL_EXTRA_RESOURCES=0 $DEMO_COMPOSE up -d --wait php >/dev/null 2>&1; exit $rc; }
}
for n in ${SIZES:-0 10 40 100}; do
  echo "=== N=$n $(date -u +%T)"
  EVAL_EXTRA_RESOURCES=$n $DEMO_COMPOSE up -d --wait php 2>&1 | tail -1
  $GATEWAY_COMPOSE exec -T php bin/console cache:clear -q
  $GATEWAY_COMPOSE exec -T php bin/console cache:pool:clear cache.app -q
  for m in $LUNA openrouter/google/gemini-3.5-flash-lite openrouter/deepseek/deepseek-v4.1-flash; do
    for c in A B G GS; do run $R/overhead-fresh/n$n $c $m "--probe --runs 1"; done
  done
  echo "probes done N=$n $(date -u +%T)"
  for c in G GS; do
    for t in T1.1 T1.3 T2.1 T2.4 T4.1; do run $R/scaling-fresh/n$n $c $LUNA "--task $t --runs 3"; done
    echo "luna $c done N=$n $(date -u +%T)"
  done
done
EVAL_EXTRA_RESOURCES=0 $DEMO_COMPOSE up -d --wait php 2>&1 | tail -1
echo "EXIT 0"
