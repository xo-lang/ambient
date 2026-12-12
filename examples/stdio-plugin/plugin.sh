#!/bin/sh
# Minimal zero-dependency Ambient stdio JSON-RPC plugin example.
# Mount in hxo with: hxo --plugin echo=./examples/stdio-plugin/plugin.sh
#
# The host writes one JSON-RPC 2.0 message per line on stdin and reads one
# reply per line on stdout. Requests carry an "id" and need a reply with the
# same id; notifications (ambient/event, ambient/shutdown) carry none and get
# no reply. Logs go to stderr, never stdout. See docs/writing-plugins.md.
set -eu

# reply ID RESULT_JSON
reply() {
  printf '{"jsonrpc":"2.0","id":%s,"result":%s}\n' "$1" "$2"
}

while IFS= read -r line; do
  id=$(printf '%s\n' "$line" | sed -n 's/.*"id"[[:space:]]*:[[:space:]]*\([0-9][0-9]*\).*/\1/p')
  case "$line" in
    *'"ambient/manifest"'*)
      reply "$id" '{"services":[{"name":"example:ping","priority":10}],"hooks":[{"hook":"example:stamp","priority":10}],"events":["example:tick"],"meta":{"name":"example-echo","version":"1"}}'
      ;;
    *'"ambient/service"'*)
      reply "$id" '{"ok":true,"plugin":"example-echo"}'
      ;;
    *'"ambient/hook"'*)
      # A hook returns the payload the next interceptor sees; this one replaces it.
      reply "$id" '{"stamped":"example-echo"}'
      ;;
    *'"ambient/event"'*)
      # Notification: act on it, never reply.
      echo "example-echo: event" >&2
      ;;
    *'"ambient/shutdown"'*)
      exit 0
      ;;
    *)
      if [ -n "$id" ]; then
        printf '{"jsonrpc":"2.0","id":%s,"error":{"code":-32601,"message":"method not found"}}\n' "$id"
      fi
      ;;
  esac
done
