set -e
. ~/hydra-eval/env.sh
$DEMO_COMPOSE up -d --build --wait
$GATEWAY_COMPOSE up -d --build --wait
docker build -t hydra-eval-runner ~/hydra-eval/runner
echo SETUP_DONE
