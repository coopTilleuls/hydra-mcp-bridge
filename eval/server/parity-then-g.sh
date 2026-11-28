#!/bin/bash
# Fork with groups off must match stock: condition A on the fork image, scaling tasks, N=0. Then the groups scaling.
. ~/hydra-eval/env.sh
cd ~/hydra-eval
echo "=== parity $(date -u +%T)"
for t in T1.1 T1.3 T2.1 T2.4 T4.1; do
  docker run --rm --network host --env-file ~/hydra-eval/openrouter.env -e EVAL_RESULTS_DIR=/home/soyuka/hydra-eval/gateway/var/eval/parity -e EVAL_OC_IMAGE=hydra-eval-runner-groups \
    -v /var/run/docker.sock:/var/run/docker.sock -v /home/soyuka/hydra-eval:/home/soyuka/hydra-eval -w /home/soyuka/hydra-eval/gateway hydra-eval-runner \
    bash -c ". ../env.sh && node eval/run.mjs --condition A --task $t --runs 3 --skip-existing --model openrouter/openai/gpt-6-luna"
  rc=$?; [ $rc -ne 0 ] && { echo "EXIT $rc at parity $t"; exit $rc; }
done
exec ~/hydra-eval/scaling-g.sh
