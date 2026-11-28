# source before running the eval inside the runner container; OPENROUTER_API_KEY lives in ~/hydra-eval/openrouter.env
E=/home/soyuka/hydra-eval
export EVAL_DEMO_API_DIR=$E/demo
export EVAL_DEMO_COMPOSE_ARGS="-p hydra-eval-demo -f $E/demo/compose.yaml -f $E/demo/compose.override.yaml -f $E/demo.eval.yaml"
export EVAL_DEMO_BASE_URL=https://localhost:18143
export EVAL_GATEWAY_MCP_URL=https://localhost:18200/mcp
export EVAL_TEST_HYDRA_DIR=$E/test-hydra-mcp
export EVAL_TEST_OPENAPI_DIR=$E/test-openapi-mcp
export EVAL_MODELS=openrouter/openai/gpt-6-luna,openrouter/google/gemini-3.5-flash-lite,openrouter/deepseek/deepseek-v4.1-flash
export DEMO_COMPOSE="env IMAGES_PREFIX=hydra-eval-demo- docker compose -p hydra-eval-demo -f $E/demo/compose.yaml -f $E/demo/compose.override.yaml -f $E/demo.eval.yaml"
export GATEWAY_COMPOSE="env IMAGES_PREFIX=hydra-eval-gateway- docker compose -p hydra-eval-gateway -f $E/gateway/compose.yaml -f $E/gateway/compose.override.yaml -f $E/gateway/compose.eval.yaml"
export OPENCODE_BIN=$E/oc-isolated.sh
