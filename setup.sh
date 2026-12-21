#!/usr/bin/env bash
# Store a MartLLM key in ~/.uberllm/key with safe permissions.
# The key is never echoed, never written to any repo file.
set -euo pipefail

DIR="$HOME/.uberllm"
KEY_FILE="$DIR/key"

if [ -n "${MARTLLM_API_KEY:-}" ]; then
  KEY="$MARTLLM_API_KEY"
else
  printf 'Paste your MartLLM key (ull_...) — hidden: '
  read -rs KEY
  printf '\n'
fi

case "$KEY" in
  ull_*) : ;;
  *) echo "ERROR: key does not start with ull_ — aborting, nothing written." >&2; exit 1 ;;
esac

mkdir -p "$DIR"
chmod 700 "$DIR"
printf '%s' "$KEY" > "$KEY_FILE"   # no trailing newline: some clients send it
chmod 600 "$KEY_FILE"
echo "Saved to $KEY_FILE (mode 600)."

# free check: balance
CODE=$(curl -sS -o /tmp/martllm_bal.json -w '%{http_code}' \
  https://api.martllm.com/v1/balance -H "Authorization: Bearer $KEY" || echo 000)
if [ "$CODE" = "200" ]; then
  echo "Key works. $(cat /tmp/martllm_bal.json)"
else
  echo "Balance check failed (HTTP $CODE). See README section 8." >&2
  exit 1
fi
rm -f /tmp/martllm_bal.json
