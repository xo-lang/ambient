# Writing Ambient Plugins

Ambient supports two kinds of plugins:

1. **In-process Xo plugins (`ambient.PluginSpec`)** — compiled directly into your host binary with zero IPC overhead.
2. **Out-of-process stdio JSON-RPC plugins (`ambient.StdioPluginConfig`)** — standalone executables in any language communicating over newline-delimited JSON on `stdin`/`stdout`.

---

## 1. In-Process Xo Plugins

Every plugin implements `apply(ctx: ambient.Context[sync]) -> () ! Str uses sync`. Everything registered through `ctx` is automatically tracked on the plugin's `EffectScope` and unwound in strict LIFO order if the plugin is disposed, deactivated by a coeffect mismatch, or rolled back on error.

```xo
use github.com/xo-lang/ambient
use std/json

pub fn greeting_plugin() -> ambient.PluginSpec[sync] {
  ambient.PluginSpec{
    name: "greeting",
    coeffects: ambient.CoeffectSpec{
      forbidden_labels: {"mode": "silent"},
    },
    apply: fn(ctx: ambient.Context[sync]) -> () ! Str uses sync {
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
      let _ = ctx.effect("cleanup", fn() {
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
- Several host requests can be in flight at once, each with its own `id`; answer them in any order. A request not answered within `timeout_ms` fails on the host side, and a late answer is dropped.
- Messages flow both ways: the plugin may send its own requests to the host at any time after the handshake, including while it is handling a host request (see below). During the handshake the host does not answer them.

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
- `contract`: what the plugin provides and may touch, for example `{"provides":[{"name":"echo:upper","input":{"text":"str"},"output":"str"}],"calls":["core:upper"],"emits":["mail:new"],"listens":["completed"],"intercepts":["before_tool"]}`. A shape is a type (`str`, `int`, `float`, `bool`, `list`, `object`, `any`; a final `?` means optional) or an object of field types. `values` count as provided services.

The plugin's mounted name always comes from `StdioPluginConfig.name`; a `name` in the manifest is ignored.

### Messages after the handshake

- **Service call** (request): `{"jsonrpc":"2.0","id":11,"method":"ambient/service","params":{"name":"echo:upper","input":{"text":"hi"}}}`
  - Reply: `{"jsonrpc":"2.0","id":11,"result":"HI"}`. The `result` is what `call_service` returns.
- **Interceptor hook** (request): `{"jsonrpc":"2.0","id":12,"method":"ambient/hook","params":{"hook":"before_tool","payload":{...}}}`
  - Reply: `{"jsonrpc":"2.0","id":12,"result":{...}}`. The `result` is the value passed to the next interceptor; return `payload` unchanged to pass through.
- **Event** (notification): `{"jsonrpc":"2.0","method":"ambient/event","params":{"event":"completed","payload":{...}}}`. No reply.
- **Shutdown** (notification): `{"jsonrpc":"2.0","method":"ambient/shutdown","params":{}}`. No reply; exit promptly. The host kills and reaps the process right after sending it, so do not rely on time to clean up.

### Calling the host from a plugin

After the handshake a plugin can send these to the host. Requests carry an `id` of the plugin's choosing (a number or a string) and get one reply with that `id`; the host answers errors as `{"code":-32000,"message":"..."}`.

- **Call a service** (request): `{"jsonrpc":"2.0","id":900,"method":"ambient/call_service","params":{"name":"core:upper","input":"hi"}}`
  - Reply: `{"jsonrpc":"2.0","id":900,"result":"HI"}`, or an error when the service fails or is not available.
- **Read a value service** (request): `{"jsonrpc":"2.0","id":901,"method":"ambient/get_service","params":{"name":"ui:theme"}}`
  - Reply: the value, or `null` when nothing provides it.
- **Emit an event** (notification): `{"jsonrpc":"2.0","method":"ambient/emit","params":{"event":"mail:new","payload":{...}}}`. No reply. Sent as a request (with an `id`), it is answered with `true` once every listener has run.

Each plugin request runs on its own host task, so a plugin may call back while a host request to it is still pending, even into one of its own services: the host then sends that service call to the plugin while the plugin waits for its own answer, so a plugin that calls back must keep reading and answering host requests while it waits. See [testdata/stdio-callback-plugin.sh](../testdata/stdio-callback-plugin.sh).

A plugin with no `contract` can call any service the runtime has and emit any event. To limit one, set `StdioPluginConfig.grant`: the plugin then mounts only if its manifest declares a contract inside the grant, and the host refuses everything else. The process itself is not sandboxed, so only mount plugins you trust.

When the plugin exits, every pending call fails with `stdio plugin exited`, and so does every later one until the plugin is disposed.

See [examples/stdio-plugin/plugin.sh](../examples/stdio-plugin/plugin.sh) for a minimal working example; the test `examples/stdio-plugin example plugin completes the protocol` in `ambient_test.xo` runs it.

## 3. Handlers that do I/O

`new_ambient()` makes a runtime for in-memory work (`sync`). To let handlers use
the network or files, name those effects in the runtime's type:

```xo
use github.com/xo-lang/ambient
use std/json

pub fn notes_plugin(files: Fs) -> ambient.PluginSpec[fs] {
  ambient.PluginSpec{
    name: "notes",
    apply: fn(ctx: ambient.Context[fs]) -> () ! Str uses (sync, fs) {
      let _ = ctx.provide_fn("notes:read", fn(inp: json.Value) -> json.Value ! Str uses (sync, fs) {
        let text = files.read_text("notes/${ambient.get_str(inp, "name")}.txt") ?? e => return Err("${e}")
        Ok(ambient.jstr(text))
      })
      Ok(())
    },
  }
}

pub fn start(files: Fs) -> ambient.Ambient[fs] ! Str uses (sync, fs) {
  let rt: ambient.Ambient[fs] = ambient.new_ambient_with()
  let _ = rt.mount(notes_plugin(files))?
  Ok(rt)
}
```

- `mount`, `call_service`, `emit` and whatever else can run a plugin's code then
  perform those effects too.
- An undo (`ctx.effect`) stays `uses sync`: disposing never waits for I/O.
- `emit` runs listeners one after another, so a slow one holds up the caller.

## 4. Contracts

A plugin with a `contract` is held to it:

```xo
use github.com/xo-lang/ambient

pub fn add_contract() -> ambient.PluginContract {
  ambient.PluginContract{
    provides: [ambient.ServiceContract{
      name: "tasks:add",
      input: ambient.Shape.Fields(fields: [("title", "str"), ("note", "str?")]),
      output: ambient.Shape.One(kind: "int"),
    }],
    calls: [ambient.ServiceContract{name: "users:get"}],
    emits: ["tasks:added"],
  }
}
```

- Mounting fails when a declared service is not provided, when `apply` does
  something undeclared, or when a caller's shapes do not fit the provider's.
- Later, an undeclared call is an error that names both plugins. An undeclared
  emit, listen, provide or intercept does nothing. All show in `rt.status()`.
- Each call's input is checked against the provider's shape.
- A name may end in `*`. A service's own entry comes before a pattern.
- A contract is no sandbox: a compiled-in plugin shares the process.

## 5. Unmounting while work is running

`rt.dispose_plugin(pid)` undoes a plugin at once. `rt.retire_plugin(pid, clock)`
stops new work first, waits up to 10 s for running handlers, also those of
plugins it mounted, and then disposes. If they do not finish, the plugin goes on
and you get an error. A handler must not retire its own plugin.

## 6. Using a plugin that may not be there

`ctx.has_service("other:thing")` says whether a mounted plugin answers that
service now and your contract lets you call it. Use it to go on without an
optional plugin; a service that is there and fails is still an error.
