# Safe unmount

Status: Accepted (owner, 2026-12-22, as part of v0.2; prototyped on branch
`effects-prototype`, not released)

`dispose_plugin` undoes a plugin's effects at once, even while one of its
handlers runs. With handlers that write to a database, that can close what a
handler still uses.

`retire_plugin(pid, clock, within)` stops new work first: calls, events and
hooks skip the plugin, and a service it shadowed serves again. It then waits
for the running handlers and disposes. When something still runs after
`within`, the plugin takes work again and the caller gets an error; nothing
is half removed.

- `dispose_plugin` is unchanged: Hxo disposes plugins from inside their own
  commands, where waiting would never end. For the same reason a handler
  must not retire its own plugin.
- Work a package starts for a plugin (a durable event, a job) goes through
  `Context.run`, so it is waited for and never starts on a retired plugin.
- Plugins that depend on the retired one stay active until it is disposed.
  Their calls to it fail meanwhile.
- Plugins that the plugin mounted are waited for too, after it: its running
  handlers may still need them.
- Waiting polls every 2 ms.

Tests: `retire_test.xo`.
