#!/bin/bash
# GS rerun after find_groups lists group names on an empty or unmatched query (fork 98b19409dd, 2026-11-28).
# Grid at N=0 on the 19 tasks, then scaling at N=10/40/100 on the 5 scaling tasks, 3 models, k=3. Stops on the first failure.
. ~/hydra-eval/env.sh
cd ~/hydra-eval
R=/home/soyuka/hydra-eval/gateway/var/eval/gs2
MODELS=${MODELS:-openrouter/openai/gpt-6-luna openrouter/google/gemini-3.5-flash-lite openrouter/deepseek/deepseek-v4.1-flash}
run() { # dir task model
  docker run --rm --network host --env-file ~/hydra-eval/openrouter.env -e EVAL_EXTRA_RESOURCES=$n -e EVAL_RESULTS_DIR=$1 -e EVAL_OC_IMAGE=hydra-eval-runner-groups \
    -e EVAL_TEST_HYDRA_GROUPS_SEARCH_DIR=/home/soyuka/hydra-eval/test-hydra-groups-search-mcp \
    -v /var/run/docker.sock:/var/run/docker.sock -v /home/soyuka/hydra-eval:/home/soyuka/hydra-eval -w /home/soyuka/hydra-eval/gateway hydra-eval-runner \
    bash -c ". ../env.sh && node eval/run.mjs --condition GS --task $2 --runs 3 --skip-existing --model $3"
  rc=$?
  [ $rc -ne 0 ] && { echo "EXIT $rc at N=$n $2 $3"; EVAL_EXTRA_RESOURCES=0 $DEMO_COMPOSE up -d --wait php >/dev/null 2>&1; exit $rc; }
}
resize() {
  EVAL_EXTRA_RESOURCES=$n $DEMO_COMPOSE up -d --wait php 2>&1 | tail -1
  $GATEWAY_COMPOSE exec -T php bin/console cache:clear -q
  $GATEWAY_COMPOSE exec -T php bin/console cache:pool:clear cache.app -q
}
n=0; resize
TASKS=$(grep -oP "id: '\KT[0-9.]+" gateway/eval/tasks.mjs)
for m in $MODELS; do
  for t in $TASKS; do run $R/grid $t $m; done
  echo "grid done $m $(date -u +%T)"
done
for n in 10 40 100; do
  echo "=== N=$n $(date -u +%T)"
  resize
  for m in $MODELS; do
    for t in T1.1 T1.3 T2.1 T2.4 T4.1; do run $R/scaling/n$n $t $m; done
  done
  echo "scaling done N=$n $(date -u +%T)"
done
n=0; EVAL_EXTRA_RESOURCES=0 $DEMO_COMPOSE up -d --wait php 2>&1 | tail -1
echo "EXIT 0"
