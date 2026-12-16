#!/usr/bin/env bash
# Writes the dev-only path overrides each package needs before it can resolve
# its federated siblings. The files are gitignored; pub ignores overrides when
# publishing. CI runs this once, and a developer runs it after a fresh clone.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

write() { # <package> <override body>
    printf 'dependency_overrides:\n%s' "$2" \
        > "$ROOT/packages/$1/pubspec_overrides.yaml"
}

write zuraffa_ocr '  zuraffa_ocr_platform:
    path: ../zuraffa_ocr_platform
'

for pkg in zuraffa_ocr_android zuraffa_ocr_ios zuraffa_ocr_macos; do
    write "$pkg" '  zuraffa_ocr:
    path: ../zuraffa_ocr
  zuraffa_ocr_platform:
    path: ../zuraffa_ocr_platform
'
done

echo "Wrote pubspec_overrides.yaml for the 4 dependent packages under $ROOT/packages"
