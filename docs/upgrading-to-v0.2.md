# Upgrading from v0.1 to v0.2

v0.2 lets handlers do I/O. For that, the runtime's types name the effects its
plugins may perform. A plugin that did only in-memory work keeps doing so, and
its code changes only where it names one of these types.

## 1. Add `[sync]` to the type names

`Ambient`, `Context`, `PluginSpec`, `PluginFactory` and `StdioPluginHandle` take
the effects as a parameter. `sync` is what v0.1 allowed. This does it for a
module that imports the package as `ambient`:

```sh
find . -name '*.xo' -exec perl -pi -e 's/\bambient\.(Ambient|Context|PluginSpec|PluginFactory|StdioPluginHandle)\b(?![\[{])/ambient.$1\[sync]/g' {} +
```

It leaves out `ambient.PluginSpec{...}`: the compiler infers the effects of a
value. It also changes comments, which does no harm. `new_ambient()` still
returns a runtime for `sync`.

## 2. Check what else you used

| v0.1 | v0.2 |
| --- | --- |
| `ctx.rt` | private. Use `ctx.call_service`, `ctx.emit`, `ctx.get_label` and so on, or give a plugin what it needs when you make it. |
| `ctx.scope` | private. Use `ctx.effect` to add an undo. |
| a function that calls `run_stdio_plugin_actor` with `uses (clock, proc)` | add `sync` |

`uses sync` on your handlers stays right.

## 3. Take the new version

```sh
xo get github.com/xo-lang/ambient@v0.2.0
```

If `xo` stops because the module can now reach more effects than `xo.lock`
records, accept them with `xo mod accept-effects github.com/xo-lang/ambient`. The
packages `store` and `events` use files, the clock and the database driver. A
program that imports neither links no SQLite.

## Then, if you want

- **I/O in handlers:** `let rt: ambient.Ambient[(net.dial, fs)] =
  ambient.new_ambient_with()`, and handlers may use `net.dial` and `fs`. A worker
  task that existed only to get around `uses sync` can go.
- **Contracts:** set `PluginSpec.contract`. Without one a plugin may do
  everything, as before.
- **`rt.retire_plugin`** in place of `dispose_plugin`, where a running handler
  must finish first.
