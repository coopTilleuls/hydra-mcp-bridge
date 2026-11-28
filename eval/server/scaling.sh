#!/bin/bash
# Scaling runs: same tasks at growing API sizes, luna only, A and B. Stops on the first guard abort.
. ~/hydra-eval/env.sh
cd ~/hydra-eval
for n in 10 40 100; do
  echo "=== N=$n $(date -u +%T)"
  EVAL_EXTRA_RESOURCES=$n $DEMO_COMPOSE up -d --wait php 2>&1 | tail -1
  $GATEWAY_COMPOSE exec -T php bin/console cache:clear -q
  # cache:clear keeps app pools, and docs.jsonld is cached there for 300 s.
  $GATEWAY_COMPOSE exec -T php bin/console cache:pool:clear cache.app -q
  for cond in A B; do
    for t in T1.1 T1.3 T2.1 T2.4 T4.1; do
      docker run --rm --network host --env-file ~/hydra-eval/openrouter.env -e EVAL_EXTRA_RESOURCES=$n -e EVAL_RESULTS_DIR=/home/soyuka/hydra-eval/gateway/var/eval/scaling/n$n \
        -v /var/run/docker.sock:/var/run/docker.sock -v /home/soyuka/hydra-eval:/home/soyuka/hydra-eval -w /home/soyuka/hydra-eval/gateway hydra-eval-runner \
        bash -c ". ../env.sh && node eval/run.mjs --condition $cond --task $t --runs 3 --skip-existing --model openrouter/openai/gpt-6-luna"
      rc=$?
      [ $rc -ne 0 ] && { echo "EXIT $rc at N=$n $cond $t"; EVAL_EXTRA_RESOURCES=0 $DEMO_COMPOSE up -d --wait php >/dev/null 2>&1; exit $rc; }
    done
  done
done
EVAL_EXTRA_RESOURCES=0 $DEMO_COMPOSE up -d --wait php 2>&1 | tail -1
echo "EXIT 0"
