#!/usr/bin/env bash

set -euo pipefail

cd /home/runner/actions-runner

RUNNER_NAME="${RUNNER_NAME:-$(hostname)}"
RUNNER_LABELS="${RUNNER_LABELS:-docker,arti-labs}"
RUNNER_GROUP="${RUNNER_GROUP:-Default}"

if [ ! -f .runner ]; then

    : "${GITHUB_URL:?GITHUB_URL is required}"
    : "${RUNNER_TOKEN:?RUNNER_TOKEN is required}"

    echo "Registering GitHub Actions Runner..."
    echo "Runner name: ${RUNNER_NAME}"
    echo "Runner group: ${RUNNER_GROUP}"
    echo "Runner labels: ${RUNNER_LABELS}"

    ./config.sh \
        --url "${GITHUB_URL}" \
        --token "${RUNNER_TOKEN}" \
        --name "${RUNNER_NAME}" \
        --runnergroup "${RUNNER_GROUP}" \
        --labels "${RUNNER_LABELS}" \
        --work "_work" \
        --unattended

else

    if [ ! -s .credentials ]; then
        echo "Runner configuration exists but credentials are missing; restore or re-register explicitly." >&2
        exit 1
    fi
    echo "Runner already registered."

fi

unset RUNNER_TOKEN

echo "Starting GitHub Actions Runner..."

exec ./run.sh
