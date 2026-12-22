# Ambient as the core of modular applications

Status: Accepted in direction (owner, 2026-12-22); each part has its own
design file

## Goal

Every application is a small kernel plus plugins. The kernel loads
configuration, mounts plugins, routes calls and shuts down. Storage,
commands, HTTP and each feature are plugins, so lines of responsibility
stay visible.

## Core and packages

The core stays small and has no dependencies. Heavier parts are optional
packages in this repository, so an application that needs no database
carries none.

| Part | Where | State |
| --- | --- | --- |
| Effects in handlers | core | prototyped, [runtime-effects.md](runtime-effects.md) |
| Typed service contracts, checked at mount | core | prototyped, [plugin-contracts.md](plugin-contracts.md) |
| Caller identity, and what each plugin may call | core | prototyped, [plugin-contracts.md](plugin-contracts.md) |
| Safe unmount: running calls finish first | core | prototyped, [safe-unmount.md](safe-unmount.md) |
| `store`: SQLite, migrations per plugin, transactions | package | prototyped, [store-and-events.md](store-and-events.md) |
| `events`: durable events, saved with the change, retried | package | prototyped, [store-and-events.md](store-and-events.md) |
| `app`: startup, config, CLI commands, health, shutdown | package | extracted from a real application later |
| `web`: routes, login hooks, live panels | package | extracted from a real application later |
| `testkit`: contract tests, crash tests, fake services | package | not designed |

## Rules

- A feature enters the core only when two applications need it.
- A plugin owns its tables. Another plugin calls its services and never
  reads its tables.
- Two pieces that must change in one transaction belong in one plugin.
- Small libraries and one-shot tools stay plain Xo: modules already
  separate them.
- A compiled-in plugin is not a security boundary, since it shares the
  process. Untrusted plugins run as stdio plugins with permissions
  enforced by the host.

## What v0.1.1 lacks

- `emit` calls listeners in memory, one after another; a crash loses the
  event (`Ambient.emit` in `context.xo`).
- A stdio plugin can call any service and emit any event; there are no
  permissions per plugin (`docs/writing-plugins.md`).
- `dispose_plugin` unwinds at once. A call already running keeps running
  after its plugin's effects are undone (`dispose_plugin_internal`).

## Order

1. [runtime-effects.md](runtime-effects.md) (accepted 2026-12-22).
2. Contracts, permissions and safe unmount in the core.
3. `store` and `events`, built against a small real application.
4. Move Hxo to the new core, then release v0.2.
5. Extract `app` and `web` from the first application that has them.
