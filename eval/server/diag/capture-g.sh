#!/bin/bash
. ~/hydra-eval/env.sh
cd ~/hydra-eval/diag
for n in 10 40; do
  python3 capture_proxy.py 18999 out-g/n$n & proxy=$!
  sleep 1
  EVAL_EXTRA_RESOURCES=$n $DEMO_COMPOSE up -d --wait php 2>&1 | tail -1
  $GATEWAY_COMPOSE exec -T php bin/console cache:clear -q
  (cd capture-g && docker run --rm --network host -v "$PWD:$PWD" -w "$PWD" --env-file ~/hydra-eval/openrouter.env -e NODE_TLS_REJECT_UNAUTHORIZED=0 \
    hydra-eval-runner-groups timeout 130 opencode run "Reply with the single word OK. Do not call any tool." --model openrouter/openai/gpt-6-luna --format json > ../out-g/run-n$n.jsonl)
  echo "N=$n rc=$?"
  kill $proxy
done
EVAL_EXTRA_RESOURCES=0 $DEMO_COMPOSE up -d --wait php 2>&1 | tail -1
echo EXIT 0
