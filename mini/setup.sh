#!/usr/bin/env bash
# setup.sh: llama.cpp + Qwen4-35B-A3B (UD-Q4_K_M) on a 16 GB Apple Silicon Mac.
# Installs llama.cpp and makes the API key, then runs update.sh for the model and launcher.
# Safe to rerun: it keeps your API key and backs up an existing launcher.
# Options: PORT=8082 CTX=49152 LAN=1 bash setup.sh
set -euo pipefail

PORT="${PORT:-8082}"
CTX="${CTX:-49152}"
LAN="${LAN:-1}"      # 1 = reachable from your network, 0 = this Mac only
KEY_FILE="${HOME}/.qwen4-key"
HERE="$(cd "$(dirname "$0")" && pwd)"

log()  { printf '\n[setup] %s\n' "$*"; }
warn() { printf '\n[warn] %s\n' "$*" >&2; }
die()  { printf '\n[error] %s\n' "$*" >&2; exit 1; }

[[ "$(uname -s)" == "Darwin" ]] || die "This script is for macOS only."
[[ "$(uname -m)" == "arm64" ]] || die "Apple Silicon is required."
command -v brew >/dev/null || die "Install Homebrew first: https://brew.sh"

[[ -f "$HERE/update.sh" && -f "$HERE/qwen4-run" ]] || die "update.sh and qwen4-run must be beside this script."

if brew list --formula llama.cpp >/dev/null 2>&1; then
  log "Upgrading llama.cpp..."
  brew upgrade llama.cpp || warn "Upgrade failed; using the installed version."
else
  log "Installing llama.cpp..."
  brew install llama.cpp
fi

SERVER="$(brew --prefix)/bin/llama-server"
[[ -x "$SERVER" ]] || die "llama-server not found at ${SERVER}."

HELP="$("$SERVER" --help 2>&1 || true)"
for flag in --lazy-mode --load-mode --no-mmproj-offload --api-key-file --reasoning --cpu-moe; do
  grep -q -- "$flag" <<<"$HELP" || die "llama-server lacks ${flag}. Run 'brew update' and retry."
done

if [[ ! -s "$KEY_FILE" ]]; then
  log "Creating an API key in ${KEY_FILE}"
  ( umask 077; openssl rand -hex 16 > "$KEY_FILE" )
fi
chmod 600 "$KEY_FILE"

if ! grep -qs '\.local/bin' "${HOME}/.zshrc"; then
  printf '\nexport PATH="$HOME/.local/bin:$PATH"\n' >> "${HOME}/.zshrc"
  log "Added ~/.local/bin to your PATH (takes effect in a new Terminal)."
fi

if pgrep -qif docker 2>/dev/null; then
  warn "Docker appears to be running. Quit it to free memory for the model."
fi

PORT="$PORT" CTX="$CTX" LAN="$LAN" exec bash "$HERE/update.sh"
