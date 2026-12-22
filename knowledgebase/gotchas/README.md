# Gotchas

Surprises that cost more than one attempt. Each file: the symptom, the
cause, the fix, and `Observed: YYYY-MM-DD` or `Anticipated`.

- [runtime-effect-arguments-exact.md](runtime-effect-arguments-exact.md): a `PluginSpec[sync]` does not mount on a wider runtime, and handler types need `uses (sync, fx)`, not `uses fx`.
