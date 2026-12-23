# Designs

Each file starts with a `Status:` line: Proposed, Accepted, Built, or
Superseded by `<file>`. A reversed design is never deleted.

- [application-core.md](application-core.md): Ambient as the core of every modular application: what belongs in the core, what belongs in optional packages, and the order of work (Proposed).
- [runtime-effects.md](runtime-effects.md): `Ambient[fx]`, a runtime whose plugins may do I/O directly in their handlers (Accepted; released in v0.2.0).
- [plugin-contracts.md](plugin-contracts.md): what each plugin provides and may call, checked when it mounts and on each call, and the grant for stdio plugins (Accepted; released in v0.2.0).
- [safe-unmount.md](safe-unmount.md): `retire_plugin` lets running handlers finish before a plugin goes (Accepted; released in v0.2.0).
- [store-and-events.md](store-and-events.md): the optional packages: one SQLite file with tables per plugin, and events that survive a crash (Accepted).
