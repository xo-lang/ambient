# std/migrate does not lock SQLite

Observed: 2026-12-22, when 12 processes opened a new database at once.

- Symptom: now and then `partial migration error ... table X already exists`.
- Cause: `migrate.up` reads the version table and applies later, and has no
  lock for the Sqlite dialect. A migration that only inserts could run twice.
- Fix: `store.migrate` does both in one write transaction.
- Tasks inside one process did not reproduce it; real processes did
  (`scripts/crash_test.sh`).
