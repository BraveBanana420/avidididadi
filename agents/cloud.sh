#!/usr/bin/env bash
# Prepara una sessione di Claude Code nel cloud per /orchestra: Flutter (la
# stessa versione di .github/workflows/ci.yml), OpenCode, storia completa della
# repo e identità dei commit. Si può rilanciare: salta quello che c'è già.
# Uso: bash agents/cloud.sh
set -euo pipefail

FLUTTER=3.47.9
OPENCODE=1.19.6
CARTELLA=/opt/fl

if [ "${CLAUDE_CODE_REMOTE:-}" != true ]; then
  echo "Questo script serve solo nelle sessioni nel cloud." >&2
  exit 1
fi
cd "$(dirname "$0")/.."

if ! command -v flutter >/dev/null; then
  echo "Scarico Flutter $FLUTTER…"
  mkdir -p "$CARTELLA"
  curl -fsS "https://storage.googleapis.com/flutter_infra_release/releases/stable/linux/flutter_linux_$FLUTTER-stable.tar.xz" | tar xJ -C "$CARTELLA"
  git config --global --add safe.directory "$CARTELLA/flutter"
  ln -sf "$CARTELLA/flutter/bin/flutter" "$CARTELLA/flutter/bin/dart" /usr/local/bin/
fi
command -v opencode >/dev/null || npm install -g --no-fund --no-audit "opencode-ai@$OPENCODE"

# I worker lavorano in cloni di questa cartella: serve la storia intera.
if [ "$(git rev-parse --is-shallow-repository)" = true ]; then
  git fetch -q --unshallow origin
fi
git fetch -q origin +refs/heads/staging:refs/remotes/origin/staging

git config user.name BraveBanana420
git config user.email 347462779+BraveBanana420@users.noreply.github.com
git config core.hooksPath tool/git-hooks

flutter pub get >/dev/null
flutter --version | head -1
echo "OpenCode $(opencode --version)"
node agents/orchestra.mjs quota
