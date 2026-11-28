#!/bin/bash
# Scaling on gemini and deepseek: A, B, G, GS at growing API sizes, the 5 scaling tasks, k=3. N=0 comes from the full grid.
# Stops on the first guard abort. Override with SIZES / MODELS.
. ~/hydra-eval/env.sh
cd ~/hydra-eval
for n in ${SIZES:-10 40 100}; do
  echo "=== N=$n $(date -u +%T)"
  EVAL_EXTRA_RESOURCES=$n $DEMO_COMPOSE up -d --wait php 2>&1 | tail -1
  $GATEWAY_COMPOSE exec -T php bin/console cache:clear -q
  # cache:clear keeps app pools, and docs.jsonld is cached there for 300 s.
  $GATEWAY_COMPOSE exec -T php bin/console cache:pool:clear cache.app -q
  for m in ${MODELS:-openrouter/google/gemini-3.5-flash-lite openrouter/deepseek/deepseek-v4.1-flash}; do
    for c in A B G GS; do
      image=$([ $c = G ] || [ $c = GS ] && echo hydra-eval-runner-groups || echo hydra-eval-runner)
      for t in T1.1 T1.3 T2.1 T2.4 T4.1; do
        echo "=== $m $t $c N=$n $(date -u +%T)"
        docker run --rm --network host --env-file ~/hydra-eval/openrouter.env -e EVAL_EXTRA_RESOURCES=$n -e EVAL_RESULTS_DIR=/home/soyuka/hydra-eval/gateway/var/eval/scaling/n$n \
          -e EVAL_OC_IMAGE=$image -e EVAL_TEST_HYDRA_GROUPS_DIR=/home/soyuka/hydra-eval/test-hydra-groups-mcp -e EVAL_TEST_HYDRA_GROUPS_SEARCH_DIR=/home/soyuka/hydra-eval/test-hydra-groups-search-mcp \
          -v /var/run/docker.sock:/var/run/docker.sock -v /home/soyuka/hydra-eval:/home/soyuka/hydra-eval -w /home/soyuka/hydra-eval/gateway hydra-eval-runner \
          bash -c ". ../env.sh && node eval/run.mjs --condition $c --task $t --runs 3 --skip-existing --model $m"
        rc=$?
        [ $rc -ne 0 ] && { echo "EXIT $rc at N=$n $m $c $t"; EVAL_EXTRA_RESOURCES=0 $DEMO_COMPOSE up -d --wait php >/dev/null 2>&1; exit $rc; }
      done
    done
  done
done
EVAL_EXTRA_RESOURCES=0 $DEMO_COMPOSE up -d --wait php 2>&1 | tail -1
echo "EXIT 0"
