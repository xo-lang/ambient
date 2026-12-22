# Gotchas

Surprises that cost more than one attempt. Each file: the symptom, the
cause, the fix, and `Observed: YYYY-MM-DD` or `Anticipated`.

- [runtime-effect-arguments-exact.md](runtime-effect-arguments-exact.md): a `PluginSpec[sync]` does not mount on a wider runtime, and handler types need `uses (sync, fx)`, not `uses fx`.
- [mutex-with-err-undoes-writes.md](mutex-with-err-undoes-writes.md): state recorded inside `Mutex.with` is lost when the closure returns Err.
- [test-real-needs-uses.md](test-real-needs-uses.md): under `xo test --real`, a test with no `uses` clause still runs on fake files, processes and clock.
- [effects-not-inferred-from-result.md](effects-not-inferred-from-result.md): a fallible constructor cannot take its effect argument from the result type.
- [sqlite-migrations-race-between-processes.md](sqlite-migrations-race-between-processes.md): `std/migrate` takes no lock on SQLite.
