# Runtime effects: plugins that do I/O in their handlers

Status: Accepted (owner, 2026-12-22, including the breaking v0.2;
prototyped on branch `effects-prototype`, not released)

## Problem

In v0.1.1 every service handler, interceptor, listener and `apply` is typed
`uses sync`, so none can query a database or make a request. Hxo works
around it with a worker task per plugin and a channel (`ExtBridge` in its
`plugins_ext.xo`). An application whose plugins are mostly storage would
need that everywhere.

## Design

The runtime takes the effects its plugins may perform as a parameter:

```xo
let rt: Ambient[(net.dial, fs)] = new_ambient_with()
```

- `Ambient`, `Context`, `PluginSpec`, `PluginFactory` and
  `StdioPluginHandle` each take `fx`. Handlers and `apply` are
  `uses (sync, fx)`.
- Anything that can run plugin code performs `(sync, fx)`: `mount`,
  `reconfigure`, `set_label`, `provide`, `call_service`, `emit`,
  `run_pipeline`, `reconcile_profile`.
- Undo functions stay `uses sync`, so disposing never waits on I/O. A
  plugin that must close something hands it to a task.
- `new_ambient()` still returns a `sync` runtime. `start_stdio_plugin` still
  serves one; `start_stdio_plugin_for(rt, ...)` serves any runtime.

The compiler refuses a plugin that performs more than its runtime allows.

## What the prototype showed

- The 13 tests of v0.1.1 pass with no edits.
- `effects_test.xo`: handlers that query SQLite directly, 8 tasks calling
  one at once, dispose and remount, and a stdio plugin on the same runtime.
- Hxo (0ecab64) as written: 54 errors. After adding `[sync]` to its
  uses of the generic types (323 lines in 41 files, one regular
  expression), 0 errors. Its
  `scripts/check.sh` (check, tests, build) then passes: 419 passed, 0
  failed, 0 skipped.

## Costs

- It breaks callers that name these types where the effect cannot be
  inferred, so it needs v0.2.
- `fx` is one set for the whole runtime. Every `call_service` performs all
  of it, even a call to a plugin that does no I/O, so a signature no longer
  says which service touches the network. Permissions per plugin must cover
  that ([application-core.md](application-core.md)).
- A reusable plugin must be generic over `fx`
  ([gotcha](../gotchas/runtime-effect-arguments-exact.md)).
- A slow handler now blocks its caller, and `emit` runs listeners in turn.
  Not measured.

## Alternatives

- **A worker helper in Ambient** (a channel and a task per plugin): keeps
  `uses sync`, hides I/O from the types, and adds a hop to each call.
- **Handler types with `uses fx` alone:** a generic plugin could then not
  use a channel or a mutex (tried; the stdio bridge did not compile).
