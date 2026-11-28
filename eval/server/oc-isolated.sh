#!/bin/bash
# Each OpenCode run gets its own container: only the test project dir is visible, fresh HOME every time.
# The container is named so a timeout (SIGTERM from the adapter) kills it, not just the docker client.
name="oc-$$-$RANDOM"
raw="/home/soyuka/hydra-eval/raw/$(date -u +%Y%m%dT%H%M%S)-$name.jsonl"
trap "docker kill $name >/dev/null 2>&1" TERM INT
docker run --rm --name "$name" --network host -v "$PWD:$PWD" -w "$PWD" \
  --env-file /home/soyuka/hydra-eval/openrouter.env -e NODE_TLS_REJECT_UNAUTHORIZED=0 \
  ${EVAL_OC_IMAGE:-hydra-eval-runner} timeout -k 5 ${EVAL_OC_TIMEOUT:-130} opencode "$@" > >(tee "$raw") &
pid=$!
wait $pid; rc=$?
[ $rc -gt 128 ] && { docker kill "$name" >/dev/null 2>&1; wait $pid; }
exit $rc
