#!/usr/bin/env bash
# Toolchain for HooBird Cloud Agents. No secrets. Idempotent.
set -euo pipefail

sudo apt-get update
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y \
  build-essential clang cmake ninja-build pkg-config \
  python3 python3-pip python3-venv \
  curl git unzip xz-utils zip libglu1-mesa \
  libgtk-3-dev liblzma-dev libstdc++-14-dev \
  postgresql-client \
  docker.io docker-compose-v2

FLUTTER_HOME="${HOME}/flutter"
if [[ ! -x "${FLUTTER_HOME}/bin/flutter" ]]; then
  git clone --depth 1 --branch 3.47.9 https://github.com/flutter/flutter.git "${FLUTTER_HOME}"
fi

if ! grep -q 'flutter/bin' "${HOME}/.bashrc" 2>/dev/null; then
  echo 'export PATH="$HOME/flutter/bin:$PATH"' >> "${HOME}/.bashrc"
fi

export PATH="${FLUTTER_HOME}/bin:${PATH}"
flutter config --no-analytics >/dev/null
flutter precache --linux --android >/dev/null || flutter precache --linux

echo "hoobird cloud base install ok"
