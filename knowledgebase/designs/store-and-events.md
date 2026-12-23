# `store` and `events`: one database, durable events

Status: Accepted 2026-12-22 (built on branch `effects-prototype`; not released)

Two optional packages. An application that imports neither links no SQLite.

## `ambient/store`

One SQLite file for the application. Each plugin applies its own migrations
in `apply`, may create only tables named after itself (`tasks`,
`tasks_...`), and changes data in `Store.tx`, which is all or nothing.

- A transaction takes the write lock when it begins, so it does not fail
  halfway because another writer came first.
- Migrations run in one transaction, so processes that start together on a
  new file wait for each other. `std/migrate` takes no lock on SQLite (10 of
  240 such starts failed), so only its parser is used.
- A new database file has the mode 0600: it holds what every plugin stores.
  SQLite alone would let every account of the machine read it.
- The table names are checked in `CREATE TABLE` only. Nothing stops a
  plugin's query from reading another's table; the rule in
  [application-core.md](application-core.md) is for reviewers.
- The store is a value given to a plugin's constructor, not an Ambient
  service: a transaction cannot pass through JSON.

## `ambient/events`

`Ambient.emit` is in memory: a crash loses the event. `Bus.publish` writes
the event in the transaction that makes the change, so both exist or neither
does. A subscriber's handler gets the transaction that also marks the event
as handled, so its database changes happen exactly once.

- **A subscriber that is not mounted** keeps its place; its events wait.
  `forget` ends a subscription for good.
- **A handler that fails or faults** is undone and tried again after 1 s,
  2 s, 4 s and so on, up to an hour, then kept as dead after 10 attempts
  (`dead`, `revive`).
- **Contracts apply:** `emits` and `listens` cover durable events too.
- **Retiring a plugin** waits for its running delivery
  ([safe-unmount.md](safe-unmount.md)).
- `prune` deletes old events that every subscriber handled. Nothing calls it
  by itself.

## Limits

- Exactly once covers the database. A handler that sends a request can send
  it twice.
- A retried event arrives after later ones.
- Handlers run one at a time per bus, inside a write transaction: a slow one
  holds up every writer. Do slow work elsewhere, from a row the handler
  writes.
- Tested against a killed process, not a power cut. With SQLite's
  `synchronous=NORMAL`, a power cut can undo the last commits; a change and
  its event would go together.

## What the prototype showed

- `scripts/crash_test.sh`: 40 SIGKILLs at random moments; 5,863 tasks and
  5,863 messages, none lost or doubled. A variant that saved the task and
  the event separately ended 10 messages short, so the test does catch it.
- `events/events_test.xo`: undone changes, restart, unmounted subscribers,
  failures, faults, and two processes' worth of buses on one file.

## Alternatives

- **A message broker:** another service to run, and no shared transaction.
- **One delivery row per subscriber written at publish:** the publisher would
  need to know its subscribers.
