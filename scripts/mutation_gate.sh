#!/usr/bin/env bash
# Thin adapter over the shared gate (`zuraffa_mutation_gate`).
#
# The model — scope parsing, shard partition, report grading, diff scoping —
# lives in the published package. This file is this repository's
# configuration: where the manifest is, which tree it protects, and where the
# report pair lives.
#
# Usage:
#   scripts/mutation_gate.sh [--shard <i>/<n>] [--out <dir>]
#                            [--report <xml>] [--strict]
#                            [--base <ref> --head <ref> --emit-changed-config <out>]
#
# The sweep is hours long over the whole scope; run one shard locally, or let
# .github/workflows/mutation.yml fan it out.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$HERE/.." && pwd)"

args=()
have_scope=0
while [ $# -gt 0 ]; do
    case "$1" in
        --scope)
            args+=("--config" "$2"); have_scope=1; shift 2 ;;
        *)
            args+=("$1"); shift ;;
    esac
done
[ "$have_scope" -eq 0 ] && args+=(--config "$REPO_ROOT/mutation-scope.xml")

# The gate's dev dependency is declared by the app package, so the command
# resolves there; --root still points at the whole monorepo tree.
cd "$REPO_ROOT/packages/zuraffa_ocr"
exec dart run zuraffa_mutation_gate:zmutation_gate \
    --root "$REPO_ROOT" \
    --lib-path "packages/zuraffa_ocr/lib" \
    --exclude 'packages/zuraffa_ocr/lib/**/*.zorphy.dart' \
    "${args[@]}"
