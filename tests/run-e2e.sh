#!/usr/bin/env bash
# Run the letsencrypt e2e suite: bring up the local Pebble ACME test server and
# certbot (mwaeckerlin/letsencrypt), then verify certbot obtained a real
# certificate from Pebble.
# Usage: bash tests/run-e2e.sh [pytest-args...]
set -euo pipefail

COMPOSE_FILE="tests/e2e/docker-compose.yml"
cd "$(dirname "$0")/.."

source tests/stack.sh
stack_use letsencrypt-e2e
COMPOSE=(docker compose -f "${COMPOSE_FILE}")
# the image under test, built by this run from this checkout under its own tag
export E2E_IMAGE="letsencrypt-test:e2e-${E2E_OWNER}"
STACK_DOWN_ARGS=(--rmi local)

# the stack with its derived images, then the image under test of this checkout;
# a stack of another owner stays
cleanup() {
    stack_down && stack_image_rm "${E2E_IMAGE}" "${COMPOSE_PROJECT_NAME}-test-runner"
}
stack_down || exit 1
STACK_CLEANUP=cleanup
trap stack_finish EXIT

echo "==> Building test stack..."
"${COMPOSE[@]}" --profile runner build --quiet || exit 1

echo "==> Starting Pebble and letsencrypt..."
"${COMPOSE[@]}" up -d --remove-orphans || exit 1

echo "==> Running tests..."
EXIT=0
"${COMPOSE[@]}" run --rm test-runner "$@" || EXIT=$?

if [[ $EXIT -ne 0 ]]; then
    echo "==> Collecting logs on failure..."
    "${COMPOSE[@]}" logs 2>&1 | tail -160
fi

exit $EXIT
