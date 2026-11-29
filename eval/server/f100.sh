#!/bin/bash
# F scaling at N=100, after the flat tools/list fix (2c81c03). Same setup as night-f.sh.
. ~/hydra-eval/env.sh
cd ~/hydra-eval
R=/home/soyuka/hydra-eval/gateway/var/eval/night
n=100
HYDRA_LEGACY_DISCOVERY=flat $GATEWAY_COMPOSE up -d --wait php 2>&1 | tail -1
EVAL_EXTRA_RESOURCES=$n $DEMO_COMPOSE up -d --wait php 2>&1 | tail -1
$GATEWAY_COMPOSE exec -T php bin/console cache:clear -q
$GATEWAY_COMPOSE exec -T php bin/console cache:pool:clear cache.app -q
for m in openrouter/openai/gpt-6-luna openrouter/google/gemini-3.5-flash-lite openrouter/deepseek/deepseek-v4.1-flash; do
  for t in T1.1 T1.3 T2.1 T2.4 T4.1; do
    docker run --rm --network host --env-file ~/hydra-eval/openrouter.env -e EVAL_EXTRA_RESOURCES=$n -e EVAL_RESULTS_DIR=$R/f-scaling/n$n \
      -v /var/run/docker.sock:/var/run/docker.sock -v /home/soyuka/hydra-eval:/home/soyuka/hydra-eval -w /home/soyuka/hydra-eval/gateway hydra-eval-runner \
      bash -c ". ../env.sh && node eval/run.mjs --condition F --task $t --runs 3 --skip-existing --model $m"
    rc=$?
    [ $rc -ne 0 ] && { echo "EXIT $rc at $m $t"; break 2; }
  done
  echo "F N=100 done $m $(date -u +%T)"
done
EVAL_EXTRA_RESOURCES=0 $DEMO_COMPOSE up -d --wait php 2>&1 | tail -1
HYDRA_LEGACY_DISCOVERY=dynamic $GATEWAY_COMPOSE up -d --wait php 2>&1 | tail -1
echo "EXIT ${rc:-0}"
