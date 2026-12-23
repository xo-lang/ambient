# Ambient

A native Xo framework for **spatiotemporal composability** — revertible effects, reactive coeffects, service shadowing stacks, prioritized middleware pipelines, transactional hot-reconfiguration, and declarative layered profiles.

Inspired by the programming paradigm formalized in *A Programming Paradigm for Spatiotemporal Composability* (Yifan Shi, Wei Zhang, and Tianyi Cui, [arXiv:2608.25512](https://arxiv.org/abs/2608.25512)) and the Cordis architecture, built clean-room from first principles in pure Xo with zero external dependencies.

## Core Concepts

- **Temporal Composability (`EffectScope` & Revertible Effects):** Every runtime registration (`ctx.effect`, `ctx.provide`, `ctx.provide_fn`, `ctx.on`, `ctx.intercept`, `ctx.set_label`, `ctx.fork`) records an explicit inverse on its owning scope. Disposing or deactivating a plugin unwinds all effects in strict LIFO order, and partial failures during `apply(ctx)` automatically roll back.
- **Spatial Composability (`CoeffectSpec` & Reactive Coeffects):** Plugins declare required services (`required_services`), required ambient labels (`labels`), and forbidden labels (`forbidden_labels`). As services mount/unmount or ambient labels change (e.g. toggling `mode=plan` vs `mode=edit`), plugins automatically activate or deactivate to a fixed point.
- **Service Shadowing Stack (`ctx.provide_fn`):** Higher-priority (or newer) plugins can replace an existing service or tool; unloading the override automatically restores the previous implementation underneath.
- **Transactional Hot-Swap (`rt.reconfigure`):** Unwinds a plugin's old effects, mounts with the new config, and automatically rolls back to the previous working config if initialization fails.
- **Declarative Layered Profiles (`merge_profile_layers` & `reconcile_profile`):** Stack base profiles, project patches, user overrides, and CLI overlays cleanly and diff-reconcile against the live runtime.
- **I/O in Handlers (`Ambient[fx]`):** A runtime names the effects its plugins may perform, such as `Ambient[(net.dial, fs)]`, and the compiler refuses a plugin that performs more. `new_ambient()` allows in-memory work only.
- **Contracts (`PluginSpec.contract`):** A plugin can declare which services, events and hooks it provides and uses, and the shapes they take. A mismatch fails at mount, and anything undeclared is refused. A plugin without a contract is not restricted.
- **Safe Unmount (`rt.retire_plugin`):** Stops new work, waits for running handlers, then disposes.
- **First-Class Introspection (`rt.status`):** Every plugin reports its state (`pending`/`active`/`failed`/`disposed`), active effect count, provided services, exact `missing_services`, and `mismatched_labels`.

## Quick Example

```xo
use github.com/xo-lang/ambient
use std/json

let rt = ambient.new_ambient({"mode": "edit"})

// Consumer mounts before `db` exists -> stays Pending until `db` arrives.
let _ = rt.mount(ambient.PluginSpec{
  name: "cache",
  coeffects: ambient.require_services(["db"]),
  apply: fn(ctx: ambient.Context) -> () ! Str uses sync {
    let _ = ctx.provide_fn("cache:get", fn(inp: json.Value) -> json.Value ! Str uses sync {
      Ok(inp)
    })
    Ok(())
  },
})?

// Providing `db` automatically activates `cache`.
let db_id = rt.mount(ambient.PluginSpec{
  name: "sqlite",
  apply: fn(ctx: ambient.Context) -> () ! Str uses sync {
    let _ = ctx.provide("db", ambient.jstr("sqlite://mem"))
    Ok(())
  },
})?

// Disposing `db` automatically unwinds `cache` and its `cache:get` service LIFO.
rt.dispose_plugin(db_id)
```

## Packages

- `github.com/xo-lang/ambient/store`: one SQLite file for all plugins. Each owns its tables and migrations, and a change is one transaction.
- `github.com/xo-lang/ambient/events`: durable events, saved in the transaction that makes the change and retried until every subscriber has handled them.

A program that imports neither links no SQLite.

## Documentation & Real-World Usage

- [Upgrading from v0.1 to v0.2](docs/upgrading-to-v0.2.md) and the [changelog](CHANGELOG.md).
- [Writing Ambient Plugins](docs/writing-plugins.md) — in-process Xo plugins, spatial coeffects, transactional hot-swap, and out-of-process stdio JSON-RPC plugins ([example](examples/stdio-plugin/plugin.sh)).
- [xo-lang/hxo](https://github.com/xo-lang/hxo) — full-featured Ambient-powered coding agent harness (CLI TUI, Web UI, MCP bridges, peer agent bus, declarative profiles).

## Verification

```sh
XO_WARNINGS=all xo check ./...
xo test --real ./...
scripts/crash_test.sh   # events survive killed processes
scripts/docs_test.sh    # the examples compile
```

## License

MIT — see [LICENSE](LICENSE).
