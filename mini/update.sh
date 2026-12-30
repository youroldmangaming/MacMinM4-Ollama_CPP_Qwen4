#!/usr/bin/env bash
# update.sh: puts Qwen4-35B-A3B UD-Q4_K_M (4-bit) in place of the 2-bit model. Run it on the Mac mini.
# Order: stop Qwen, download, check, start and test the new model, and only then delete the old one.
# If the new model fails its test, the old launcher comes back and the old model stays.
# Safe to rerun: an interrupted download continues where it stopped.
# Options: PORT=8082 CTX=49152 LAN=1 KEEP_OLD=1 bash update.sh
set -euo pipefail

PORT="${PORT:-8082}"; CTX="${CTX:-49152}"; LAN="${LAN:-1}"; KEEP_OLD="${KEEP_OLD:-0}"
HERE="$(cd "$(dirname "$0")" && pwd)"
REPO=unsloth/Qwen4-35B-A3B-GGUF
REV=e1bd2361e113c6445bcacb4f1f9c8b99e46a2dda
DIR="$HOME/models/qwen4-35b-q4_k_m"
OLD="$HOME/.cache/huggingface/hub/models--unsloth--Qwen4-35B-A3B-GGUF"
LAUNCHER="$HOME/.local/bin/qwen4-run"
KEY_FILE="$HOME/.qwen4-key"
LOG="$HOME/Library/Logs/qwen4.log"
SERVER=/opt/homebrew/bin/llama-server
MAIN=Qwen4-35B-A3B-UD-Q4_K_M-00001-of-00002.gguf
# sha256, bytes, path in the repository
FILES="d37d19099ff3c2eebc58c0bea9e0919fb4a1a4697d61e6081660762489b5f433 23664328800 UD-Q4_K_M/$MAIN
419b93856e79a6f2338160d98d3b6b75042c57786af92c3010405b7b808dc4b4 11520258240 UD-Q4_K_M/Qwen4-35B-A3B-UD-Q4_K_M-00002-of-00002.gguf
db3ccef727493272bd338ca87a3e186caaf5fe442118de1c561f7e07ac15a70e 902822144 mmproj-BF16.gguf"

log() { printf '\n[update] %s\n' "$*"; }
die() { printf '\n[error] %s\n' "$*" >&2; exit 1; }
size() { stat -f %z "$1" 2>/dev/null || echo 0; }

[[ "$(uname -s)-$(uname -m)" == Darwin-arm64 ]] || die "This script is for an Apple Silicon Mac."
[[ -f "$HERE/qwen4-run" ]] || die "qwen4-run must be beside this script."
[[ -x "$SERVER" ]] || die "llama-server is missing. Run setup.sh first."
[[ -s "$KEY_FILE" ]] || die "$KEY_FILE is missing. Run setup.sh first."
"$SERVER" --help 2>&1 | grep -q -- '--cpu-moe' || die "llama-server is too old: brew upgrade llama.cpp"

stop_qwen() {
  local pid
  for pid in $(pgrep -x llama-server || true); do
    # only the Qwen4 server, not another model's
    ps -o command= -p "$pid" | grep -q 'Qwen4-35B-A3B' || continue
    log "Stopping Qwen (process $pid)"
    kill "$pid" 2>/dev/null || true
    for _ in $(seq 30); do kill -0 "$pid" 2>/dev/null || break; sleep 1; done
    kill -9 "$pid" 2>/dev/null || true
  done
}

stop_qwen
if lsof -nP -iTCP:"$PORT" -sTCP:LISTEN >/dev/null 2>&1; then die "Port $PORT is used by another program."; fi

# ---- files: reuse what the old cache holds, download the rest
rm -f "$OLD"/blobs/*.downloadInProgress
mkdir -p "$DIR" "$(dirname "$LAUNCHER")" "$(dirname "$LOG")"
need=0
while read -r sha bytes path; do
  f="$DIR/$(basename "$path")"
  [[ -f "$f" ]] && continue
  if [[ "$(size "$OLD/blobs/$sha")" == "$bytes" ]]; then
    ln "$OLD/blobs/$sha" "$f"   # a hard link: takes no space, and outlives the old cache
    log "Reusing $(basename "$path")"
  else
    need=$((need + bytes - $(size "$f.part")))
  fi
done <<<"$FILES"
free=$(( $(df -k "$HOME" | awk 'NR==2 {print $4}') * 1024 ))
(( need == 0 || free > need + 6000000000 )) || die "Need $((need / 1000000000 + 6)) GB free, found $((free / 1000000000)) GB."

while read -r sha bytes path; do
  f="$DIR/$(basename "$path")"
  [[ -f "$f" ]] && continue
  log "Downloading $(basename "$path") ($((bytes / 1000000000)) GB)"
  for try in $(seq 20); do
    [[ "$(size "$f.part")" == "$bytes" ]] && break
    curl -fL -sS -C - --connect-timeout 30 --speed-limit 1000 --speed-time 120 \
      -o "$f.part" "https://huggingface.co/$REPO/resolve/$REV/$path" || { echo "retry $try"; sleep 10; }
  done
  [[ "$(size "$f.part")" == "$bytes" ]] || die "Download incomplete. Run this script again to continue it."
  log "Checking its checksum"
  [[ "$(shasum -a 256 "$f.part" | awk '{print $1}')" == "$sha" ]] || { rm -f "$f.part"; die "Checksum is wrong. Run this script again."; }
  mv "$f.part" "$f"
done <<<"$FILES"

# ---- launcher
HOST=127.0.0.1; [[ "$LAN" == 1 ]] && HOST=0.0.0.0
SAVED=""
if [[ -f "$LAUNCHER" ]]; then
  SAVED="$LAUNCHER.before-$(date +%m%d-%H%M%S)"
  cp -p "$LAUNCHER" "$SAVED"
  log "Old launcher saved as $SAVED"
fi
sed -e "s/CTX:-49152/CTX:-$CTX/" -e "s/PORT:-8082/PORT:-$PORT/" -e "s/HOST:-0.0.0.0/HOST:-$HOST/" "$HERE/qwen4-run" > "$LAUNCHER.new"
chmod +x "$LAUNCHER.new"
mv "$LAUNCHER.new" "$LAUNCHER"

# ---- start and test
back() {
  tail -25 "$LOG" >&2
  stop_qwen
  [[ -n "$SAVED" ]] && cp -p "$SAVED" "$LAUNCHER"
  die "$1 The old launcher is back and the old model was not deleted. Log: $LOG"
}
log "Starting the new model (log: $LOG)"
env -u HOST PORT="$PORT" CTX="$CTX" nohup "$LAUNCHER" >"$LOG" 2>&1 </dev/null &
pid=$!
for _ in $(seq 180); do
  curl -fs -m 5 "http://127.0.0.1:$PORT/health" >/dev/null && break
  kill -0 "$pid" 2>/dev/null || back "The new model stopped while loading."
  sleep 5
done
curl -fs -m 5 "http://127.0.0.1:$PORT/health" >/dev/null || back "The new model did not load in 15 minutes."
log "Loaded. Asking it a test question (this can take minutes)"
reply="$(curl -fs -m 1800 "http://127.0.0.1:$PORT/v1/chat/completions" -H "Authorization: Bearer $(cat "$KEY_FILE")" \
  -H 'Content-Type: application/json' -d '{"max_tokens":600,"messages":[{"role":"user","content":"Reply with one word: ready"}]}')" \
  || back "The new model gave no answer."
grep -q '"choices"' <<<"$reply" || back "The new model gave a wrong answer."
grep -E 'eval time' "$LOG" | tail -2 || true

# ---- the new model works: remove the old one
if [[ "$KEEP_OLD" == 1 ]]; then
  log "Kept the old model in $OLD"
elif [[ -d "$OLD" ]]; then
  rm -rf "$OLD"
  log "Deleted the old model"
fi
log "Done. Qwen (UD-Q4_K_M) is running on port $PORT. Free disk: $(df -h "$HOME" | awk 'NR==2 {print $4}')"
echo "Stop it with: pkill -x llama-server     Start it again with: qwen4-run"
