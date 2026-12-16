#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/../.."
venv="$(mktemp -d)"
python3 -m venv "$venv"
"$venv/bin/pip" install --quiet --require-hashes -r .github/release/requirements.txt
"$venv/bin/python" -m build --no-isolation
"$venv/bin/twine" check --strict dist/*
