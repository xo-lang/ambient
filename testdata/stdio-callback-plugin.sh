#!/bin/sh
# Test plugin for ambient_test.xo: calls back into the host (ambient/call_service,
# ambient/emit), answers out of order, never answers, and dies on request.
set -eu

id_of() { printf '%s\n' "$1" | sed -n 's/.*"id"[[:space:]]*:[[:space:]]*\([0-9][0-9]*\).*/\1/p'; }
svc_of() { printf '%s\n' "$1" | sed -n 's/.*"name"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p'; }
reply() { printf '{"jsonrpc":"2.0","id":%s,"result":%s}\n' "$1" "$2"; }
call_line() { printf '{"jsonrpc":"2.0","id":%s,"method":"ambient/call_service","params":{"name":"%s","input":"hi"}}' "$1" "$2"; }

slow_id=""
answer=""

# ask ID REQUEST: send a request to the host and wait for the reply with ID,
# serving the host's own requests meanwhile (the host may call back into us).
# Sets answer to the reply's result, or "error".
ask() {
  local want l
  want=$1
  printf '%s\n' "$2"
  while IFS= read -r l; do
    case "$l" in
      *'"method"'*) handle "$l" ;;
      *"\"id\":$want,"*|*"\"id\":$want}"*)
        case "$l" in
          *'"error"'*) answer='"error"' ;;
          *) answer=$(printf '%s\n' "$l" | sed -n 's/.*"result":\(.*\)}$/\1/p') ;;
        esac
        return 0
        ;;
    esac
  done
  exit 0
}

handle() {
  local line id
  line=$1
  id=$(id_of "$line")
  case "$line" in
    *'"ambient/manifest"'*)
      reply "$id" '{"services":["cb:echo","cb:relay","cb:self","cb:missing","cb:emit","cb:slow","cb:fast","cb:never","cb:die"]}'
      ;;
    *'"ambient/service"'*)
      case "$(svc_of "$line")" in
        cb:echo) reply "$id" '"echo"' ;;
        cb:relay) ask 900 "$(call_line 900 core:upper)"; reply "$id" "$answer" ;;
        cb:self) ask 901 "$(call_line 901 cb:echo)"; reply "$id" "$answer" ;;
        cb:missing) ask 902 "$(call_line 902 nope)"; reply "$id" "$answer" ;;
        cb:emit)
          printf '{"jsonrpc":"2.0","method":"ambient/emit","params":{"event":"from-plugin","payload":{"n":1}}}\n'
          reply "$id" true
          ;;
        cb:slow) slow_id=$id ;;
        cb:fast)
          reply "$id" '"fast"'
          if [ -n "$slow_id" ]; then reply "$slow_id" '"slow"'; slow_id=""; fi
          ;;
        cb:never) ;;
        cb:die) exit 3 ;;
      esac
      ;;
    *'"ambient/shutdown"'*) exit 0 ;;
  esac
}

while IFS= read -r line; do
  handle "$line"
done
