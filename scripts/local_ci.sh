#!/usr/bin/env sh
# The local gate: zci reproduces this repository's pull_request workflows.
# Run it as `sh scripts/local_ci.sh` (or `./scripts/local_ci.sh`).
set -eu
exec dart run zuraffa_ci:local_ci "$@"
