# A `Mutex.with` closure that returns Err undoes its writes

Observed: 2026-12-22, recording refused calls in `context.xo`.

- Symptom: warning `XO0540`; the refusal would have been returned but never
  kept in the plugin's `last_error`.
- Cause: changes made inside `Mutex.with` are kept only when the closure
  returns Ok (Xo's core spec, 5.4).
- Fix: return the outcome as a plain value (`Str?` in `permit_locked`) and
  turn it into an Err outside the lock (`Ambient.permit`).
