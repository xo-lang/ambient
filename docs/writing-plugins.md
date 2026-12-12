# Writing Ambient Plugins

Ambient supports two kinds of plugins:

1. **In-process Xo plugins (`ambient.PluginSpec`)** — compiled directly into your host binary with zero IPC overhead.
2. **Out-of-process stdio JSON-RPC plugins (`ambient.StdioPluginConfig`)** — standalone executables in any language communicating over newline-delimited JSON on `stdin`/`stdout`.

---

## 1. In-Process Xo Plugins

Every plugin implements `apply(ctx: ambient.Context) -> () ! Str uses sync`. Everything registered through `ctx` is automatically tracked on the plugin's `EffectScope` and unwound in strict LIFO order if the plugin is disposed, deactivated by a coeffect mismatch, or rolled back on error.

```xo
use github.com/xo-lang/ambient
use std/json

pub fn greeting_plugin() -> ambient.PluginSpec {
  ambient.PluginSpec{
    name: "greeting",
    coeffects: ambient.CoeffectSpec{
      forbidden_labels: {"mode": "silent"},
    },
    apply: fn(ctx: ambient.Context) -> () ! Str uses sync {
      // Register a callable service (higher priority shadows lower priority)
      let _ = ctx.provide_fn("greet", fn(inp: json.Value) -> json.Value ! Str uses sync {
        let who = ambient.get_str(inp, "name")
        Ok(ambient.jstr("Hello, ${if who != "" { who } else { "world" }}!"))
      }, 10)

      // Register a prioritized middleware interceptor on a pipeline
      let _ = ctx.intercept("before_action", 20, fn(v: json.Value) -> json.Value ! Str uses sync {
        Ok(v)
      })

      // Subscribe to an event bus topic
      let _ = ctx.on("completed", fn(_ev: json.Value) {})

      // Register any custom revertible side effect
      let _ = ctx.effect(fn() {
        // runs automatically on plugin dispose / deactivate
      })
      Ok(())
    },
  }
}
```

### Key Coeffect Patterns

- **Wait for a dependency service:** `coeffects: ambient.require_services(["db"])` — plugin stays `Pending` until `"db"` is mounted, activates automatically when `"db"` arrives, and deactivates cleanly if `"db"` unmounts.
- **Mode-gated capabilities:** `coeffects: ambient.CoeffectSpec{forbidden_labels: {"mode": "plan"}}` — automatically unmounts mutating tools whenever `rt.set_label("mode", "plan")` is called, and remounts them when switching back.
- **Hot reconfiguration:** `rt.reconfigure(plugin_id, new_config)` unwinds old effects and applies `new_config`; if `apply` returns `Err(...)`, Ambient automatically restores the previous config.

---

## 2. Out-of-Process Stdio JSON-RPC Plugins

Any executable speaking newline-delimited JSON-RPC 2.0 on `stdin`/`stdout` can mount into an Ambient runtime via `ambient.start_stdio_plugin` + `ambient.mount_stdio_bridge`.

### Mounting from Xo

```xo
let cfg = ambient.StdioPluginConfig{name: "echo", command: "./examples/stdio-plugin/plugin.sh"}
let (child, manifest, req_ch) = ambient.start_stdio_plugin(os.proc, os.clock, cfg)?
scope sc {
  sc.spawn(fn() { ambient.run_stdio_plugin_actor(child, os.clock, req_ch, cfg.timeout_ms) })
  let handle = ambient.mount_stdio_bridge(rt, cfg, manifest, req_ch)?
  // ... rt.call_service("example:ping", ...) now reaches the plugin ...
  rt.dispose_plugin(handle.plugin_id) // unmounts, sends ambient/shutdown, reaps the child
}
```

`StdioPluginConfig` also takes `args`, `workdir`, `env`, `coeffects`, `config` (sent in the handshake) and `timeout_ms` (per call, default 20000).

### Wire rules

- One JSON message per line, both directions. The host sends `"jsonrpc":"2.0"` on every message; replies are matched by `id` only.
- **Requests** (`ambient/manifest`, `ambient/service`, `ambient/hook`) carry an integer `id` and need exactly one reply line with the same `id`: `{"jsonrpc":"2.0","id":N,"result":...}` or `{"jsonrpc":"2.0","id":N,"error":...}`. Any JSON value works as `error`; the host reports it as `stdio plugin error (METHOD): <error as JSON>`. A JSON-RPC error object (`{"code":-32601,"message":"..."}`) is recommended.
- **Notifications** (`ambient/event`, `ambient/shutdown`) carry no `id` and must not be answered.
- Stdout is the protocol channel: write logs to **stderr**. While waiting for a reply the host skips lines it cannot parse or whose `id` does not match, but gives up after 32 lines or the timeout.
- Calls are serialized: the host sends one request and waits for its reply before sending the next.

### Handshake: `ambient/manifest`

On startup the host sends (`name` is `StdioPluginConfig.name`, `config` its `config`):

```json
{"jsonrpc":"2.0","id":1,"method":"ambient/manifest","params":{"name":"echo","config":{}}}
```

The plugin replies with its manifest. Every field is optional:

```json
{
  "jsonrpc": "2.0",
  "id": 1,
  "result": {
    "services": [{ "name": "echo:upper", "priority": 10 }],
    "hooks": [{ "hook": "before_tool", "priority": 50 }],
    "events": ["completed"],
    "values": [{ "name": "tool_schema:echo:upper", "priority": 10, "value": { "type": "object" } }],
    "meta": { "version": "1.0.0" }
  }
}
```

- `services`: callable services the plugin provides, shadowing lower-priority providers of the same name. A bare string (`"echo:upper"`) means priority 0.
- `hooks`: interceptors on the named pipeline (`run_pipeline`). A bare string means priority 0.
- `events`: event bus topics the plugin wants forwarded to it.
- `values`: static services mounted as-is (`ctx.provide`), for example `tool_schema:<name>`, `ui:theme` or `ui:panel:<name>`.
- `meta`: any JSON, mounted as the service `plugin_meta:<config name>`.

The plugin's mounted name always comes from `StdioPluginConfig.name`; a `name` in the manifest is ignored.

### Messages after the handshake

- **Service call** (request): `{"jsonrpc":"2.0","id":11,"method":"ambient/service","params":{"name":"echo:upper","input":{"text":"hi"}}}`
  - Reply: `{"jsonrpc":"2.0","id":11,"result":"HI"}`. The `result` is what `call_service` returns.
- **Interceptor hook** (request): `{"jsonrpc":"2.0","id":12,"method":"ambient/hook","params":{"hook":"before_tool","payload":{...}}}`
  - Reply: `{"jsonrpc":"2.0","id":12,"result":{...}}`. The `result` is the value passed to the next interceptor; return `payload` unchanged to pass through.
- **Event** (notification): `{"jsonrpc":"2.0","method":"ambient/event","params":{"event":"completed","payload":{...}}}`. No reply.
- **Shutdown** (notification): `{"jsonrpc":"2.0","method":"ambient/shutdown","params":{}}`. No reply; exit promptly. The host kills and reaps the process right after sending it, so do not rely on time to clean up.

### Not supported yet

The protocol is host-to-plugin only: a plugin cannot call host services or emit events back onto the bus, and only one call is in flight per plugin at a time.

See [examples/stdio-plugin/plugin.sh](../examples/stdio-plugin/plugin.sh) for a minimal working example; the test `examples/stdio-plugin example plugin completes the protocol` in `ambient_test.xo` runs it.
