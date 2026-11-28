#!/bin/bash
. ~/hydra-eval/env.sh
cd ~/hydra-eval/diag
n=40
mkdir -p out-g2
python3 capture_proxy.py 18999 out-g2/n$n & proxy=$!
sleep 1
EVAL_EXTRA_RESOURCES=$n $DEMO_COMPOSE up -d --wait php 2>&1 | tail -1
$GATEWAY_COMPOSE exec -T php bin/console cache:clear -q
$GATEWAY_COMPOSE exec -T php bin/console cache:pool:clear cache.app -q
(cd capture-g && docker run --rm --network host -v "$PWD:$PWD" -w "$PWD" --env-file ~/hydra-eval/openrouter.env -e NODE_TLS_REJECT_UNAUTHORIZED=0 \
  hydra-eval-runner-groups timeout 130 opencode run "Reply with the single word OK. Do not call any tool." --model openrouter/openai/gpt-6-luna --format json > ../out-g2/run-n$n.jsonl)
echo "N=$n rc=$?"
kill $proxy
EVAL_EXTRA_RESOURCES=0 $DEMO_COMPOSE up -d --wait php 2>&1 | tail -1
grep -o '"cache":{[^}]*}' out-g2/run-n$n.jsonl
python3 -c "import json,glob; b=json.load(open(glob.glob('out-g2/n40/*.req.json')[0])); print('groups', len(b['tools'][0]['function']['parameters']['properties']['name']['enum']))"
echo EXIT 0
