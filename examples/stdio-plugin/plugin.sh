#!/bin/sh
# Minimal zero-dependency Ambient stdio JSON-RPC plugin example.
# Mount in hxo with: hxo --plugin echo=./examples/stdio-plugin/plugin.sh
set -eu

while IFS= read -r line; do
  id=$(printf '%s\n' "$line" | sed -n 's/.*"id"[[:space:]]*:[[:space:]]*\([0-9][0-9]*\).*/\1/p')
  [ -n "$id" ] || id=0
  case "$line" in
    *'"method":"manifest"'*|*'"method": "manifest"'*)
      printf '{"id":%s,"result":{"name":"example-echo","services":[{"name":"example:ping","priority":10}],"hooks":[]}}\n' "$id"
      ;;
    *'"method":"call"'*|*'"method": "call"'*)
      printf '{"id":%s,"result":{"ok":true,"plugin":"example-echo"}}\n' "$id"
      ;;
    *'"method":"shutdown"'*|*'"method": "shutdown"'*)
      printf '{"id":%s,"result":true}\n' "$id"
      exit 0
      ;;
    *)
      printf '{"id":%s,"error":"unknown method"}\n' "$id"
      ;;
  esac
done
