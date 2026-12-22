# A test gets real capabilities only for the effects it declares

Observed: 2026-12-22 (xo 0.63.2), in `effects_test.xo` and a timing script.

- Symptom: under `xo test --real`, `./examples/stdio-plugin/plugin.sh:
  executable file not found`, or files written that never appear on disk.
- Cause: a test without a `uses` clause ran on the fakes.
- Fix: declare them, `test "..." uses (clock, fs, proc) { ... }`.
