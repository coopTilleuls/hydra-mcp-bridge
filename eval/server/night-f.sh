#!/bin/bash
# Review follow-ups (2026-11-29), in priority order, 3 models, k=3. Stops on the first failure.
# 1. F (gateway listing every typed tool, stock OpenCode): grid at N=0, scaling at N=10/40/100.
# 2. Prompt swap on the judged tasks at N=0: B with rules-only.md, A with no system prompt.
# 3. A grid with the corrected prompt (read_api_resource), to measure the old tool-name typo.
. ~/hydra-eval/env.sh
cd ~/hydra-eval
R=/home/soyuka/hydra-eval/gateway/var/eval/night
MODELS=${MODELS:-openrouter/openai/gpt-6-luna openrouter/google/gemini-3.5-flash-lite openrouter/deepseek/deepseek-v4.1-flash}
JUDGED="T1.5 T2.5 T2.6 T3.4 T4.4"
SCALING="T1.1 T1.3 T2.1 T2.4 T4.1"
TASKS=$(grep -oP "id: '\KT[0-9.]+" gateway/eval/tasks.mjs)

gateway() { # discovery mode
  HYDRA_LEGACY_DISCOVERY=$1 $GATEWAY_COMPOSE up -d --wait php 2>&1 | tail -1
}
resize() {
  EVAL_EXTRA_RESOURCES=$n $DEMO_COMPOSE up -d --wait php 2>&1 | tail -1
  $GATEWAY_COMPOSE exec -T php bin/console cache:clear -q
  # cache:clear keeps app pools, and docs.jsonld is cached there for 300 s.
  $GATEWAY_COMPOSE exec -T php bin/console cache:pool:clear cache.app -q
}
restore() {
  n=0; resize >/dev/null 2>&1
  gateway dynamic >/dev/null 2>&1
}
run() { # dir condition task model [extra args]
  docker run --rm --network host --env-file ~/hydra-eval/openrouter.env -e EVAL_EXTRA_RESOURCES=$n -e EVAL_RESULTS_DIR=$1 \
    -v /var/run/docker.sock:/var/run/docker.sock -v /home/soyuka/hydra-eval:/home/soyuka/hydra-eval -w /home/soyuka/hydra-eval/gateway hydra-eval-runner \
    bash -c ". ../env.sh && node eval/run.mjs --condition $2 --task $3 --runs 3 --skip-existing --model $4 $5"
  rc=$?
  [ $rc -ne 0 ] && { echo "EXIT $rc at N=$n $2 $3 $4 $5"; restore; exit $rc; }
}

gateway flat
n=0; resize
for m in $MODELS; do
  for t in $TASKS; do run $R/f-grid F $t $m; done
  echo "F grid done $m $(date -u +%T)"
done
for n in ${F_SIZES:-10 40 100}; do
  echo "=== N=$n $(date -u +%T)"
  resize
  for m in $MODELS; do
    for t in $SCALING; do run $R/f-scaling/n$n F $t $m; done
  done
  echo "F scaling done N=$n $(date -u +%T)"
done

gateway dynamic
n=0; resize
for m in $MODELS; do
  for t in $JUDGED; do
    run $R/b-rules B $t $m "--system-prompt eval/prompts/rules-only.md"
    run $R/a-noprompt A $t $m "--system-prompt none"
  done
  echo "prompt swap done $m $(date -u +%T)"
done

for m in $MODELS; do
  for t in $TASKS; do run $R/a-fixed A $t $m; done
  echo "A fixed grid done $m $(date -u +%T)"
done
echo "EXIT 0"
