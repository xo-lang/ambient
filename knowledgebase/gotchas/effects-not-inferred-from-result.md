# Effect arguments are not inferred through a Result

Observed: 2026-12-22, `events.new_bus`.

- Symptom: `let bus: Bus[(net.dial, fs)] = new_bus(st)?` fails with `XO0701:
  this value's type is pure`. The same line without `?`, on a function that
  cannot fail, compiles (`new_ambient_with`).
- Fix: give the function a parameter that carries the effects. `new_bus` and
  `start_stdio_plugin_for` take the runtime.
