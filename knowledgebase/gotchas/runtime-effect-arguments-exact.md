# A type's effect arguments match exactly

Observed: 2026-12-22, building `Ambient[fx]`
([design](../designs/runtime-effects.md)).

**A narrow plugin does not mount on a wider runtime.**

- Symptom: `XO0701: this value's type has effects sync, but the expected
  type PluginSpec[net.dial] has net.dial`.
- Cause: function values accept fewer effects than expected, but a type's
  effect arguments match exactly (Xo's core spec, 6.2).
- Fix: write a reusable plugin over any runtime,
  `fn my_plugin[fx: Effects]() -> PluginSpec[fx]`, with
  `apply: fn(ctx: Context[fx]) -> () ! Str uses (sync, fx)`. See
  `counter_plugin` in `effects_test.xo`.

**Handler types say `uses (sync, fx)`.**

- Symptom, with `uses fx` alone: `the expected function type allows only
  fx, but performs sync` in any generic plugin that touches a channel, a
  mutex or the runtime (`mount_stdio_bridge`).
- Cause: `fx` is abstract there, so nothing says it includes `sync`.
- Fix: `uses (sync, fx)`. Inference then reads a literal's `fx` as
  including `sync`, so name the type where an entry is built
  (`let entry: ServiceFnEntry[fx] = ...`).
