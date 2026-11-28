#!/bin/bash
# Full grid for the groups conditions: 19 tasks, k=3, N=0, G then GS per task. Stops on the first guard abort.
# Models default to luna, gemini, deepseek; override with MODELS.
. ~/hydra-eval/env.sh
cd ~/hydra-eval
EVAL_EXTRA_RESOURCES=0 $DEMO_COMPOSE up -d --wait php 2>&1 | tail -1
TASKS=$(grep -oP "id: '\KT[0-9.]+" gateway/eval/tasks.mjs)
for m in ${MODELS:-openrouter/openai/gpt-6-luna openrouter/google/gemini-3.5-flash-lite openrouter/deepseek/deepseek-v4.1-flash}; do
  for t in $TASKS; do
    for c in G GS; do
      echo "=== $m $t $c $(date -u +%T)"
      docker run --rm --network host --env-file ~/hydra-eval/openrouter.env -e EVAL_OC_IMAGE=hydra-eval-runner-groups \
        -e EVAL_TEST_HYDRA_GROUPS_DIR=/home/soyuka/hydra-eval/test-hydra-groups-mcp -e EVAL_TEST_HYDRA_GROUPS_SEARCH_DIR=/home/soyuka/hydra-eval/test-hydra-groups-search-mcp \
        -v /var/run/docker.sock:/var/run/docker.sock -v /home/soyuka/hydra-eval:/home/soyuka/hydra-eval -w /home/soyuka/hydra-eval/gateway hydra-eval-runner \
        bash -c ". ../env.sh && node eval/run.mjs --condition $c --task $t --runs 3 --skip-existing --model $m"
      rc=$?
      [ $rc -ne 0 ] && { echo "EXIT $rc at $m $t $c"; exit $rc; }
    done
  done
done
echo "EXIT 0"
