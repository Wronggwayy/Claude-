#!/usr/bin/env bash
# Construit dist/NeonFidelity-<version>.zip
set -euo pipefail
cd "$(dirname "$0")"
VERSION="${1:-0.1.0}"
OUT="dist/NeonFidelity-${VERSION}.zip"
mkdir -p dist
rm -f "$OUT"
zip -r -X "$OUT" engine optional README.md >/dev/null
echo "Créé : $OUT"
