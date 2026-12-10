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

Any executable speaking newline-delimited JSON on `stdin`/`stdout` can mount into an Ambient runtime via `ambient.start_stdio_plugin` + `ambient.mount_stdio_bridge`.

### Handshake (`manifest`)

On startup, the host sends:

```json
{"id":1,"method":"manifest","params":{"config":{}}}
```

The plugin replies with its manifest:

```json
{
  "id": 1,
  "result": {
    "name": "example-plugin",
    "services": [
      { "name": "echo:upper", "priority": 10 }
    ],
    "hooks": [
      { "pipeline": "before_tool", "priority": 50 }
    ]
  }
}
```

### Handling Calls

- **Service call:** `{"id":2,"method":"call","params":{"service":"echo:upper","input":{"text":"hi"}}}`
  - Reply: `{"id":2,"result":"HI"}` (or `{"id":2,"error":"..."}`).
- **Interceptor hook:** `{"id":3,"method":"hook","params":{"pipeline":"before_tool","value":{...}}}`
  - Reply: `{"id":3,"result":{...modified value...}}`.
- **Shutdown:** `{"id":4,"method":"shutdown","params":{}}` → reply `{"id":4,"result":true}` and exit 0.

See [examples/stdio-plugin/plugin.sh](../examples/stdio-plugin/plugin.sh) for a minimal working example.
