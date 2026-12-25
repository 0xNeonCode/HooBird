#!/usr/bin/env bash
# Repo bootstrap for HooBird Cloud Agents. Idempotent. No secrets.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

export PATH="${HOME}/flutter/bin:${PATH}"

python3 -m venv .venv
.venv/bin/pip install -q -r policy/requirements.txt pytest httpx 'matrix-nio[e2e]==0.26.0' Pillow piexif psycopg2-binary pynacl signedjson
.venv/bin/python -c "import nacl.signing, signedjson.key"

if ! command -v psql >/dev/null; then
  echo "psql fehlt. baseInstall prüfen." >&2
  exit 1
fi

if [[ -x "${HOME}/flutter/bin/flutter" ]]; then
  (cd app && flutter pub get)
else
  echo "Flutter fehlt unter ${HOME}/flutter. baseInstall prüfen." >&2
  exit 1
fi

echo "hoobird cloud install ok"
