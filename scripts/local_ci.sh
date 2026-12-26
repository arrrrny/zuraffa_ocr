#!/usr/bin/env sh
# The local gate: zci reproduces this repository's pull_request workflows.
# Run it as `sh scripts/local_ci.sh` (or `./scripts/local_ci.sh`).
set -eu
ZURAFFA_CI_VERSION="${ZURAFFA_CI_VERSION:-^1.5.7}"
. "$(dirname "$0")/zci_engine.sh"
zci_engine_guard || exit 2
exec dart run zuraffa_ci:local_ci "$@"
