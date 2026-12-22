# Plugin contracts: what a plugin provides and may touch

Status: Proposed (prototyped 2026-12-22 on branch `effects-prototype`; not
released)

## Problem

Any plugin could call any service, and every value is JSON, so a wrong name
or field showed up on the first call. With `Ambient[fx]`
([runtime-effects.md](runtime-effects.md)) the types no longer say which
plugin does I/O either.

## Design

`PluginSpec.contract` lists the services a plugin provides and calls, with
the shape of each input and output, and the events and hooks it uses
(`contract.xo`). Names may end in `*`.

- **At activation** the runtime compares the plugin's contract with those of
  the active plugins, both ways. What the caller sends must fit what the
  provider takes, and what the provider returns must fit what the caller
  reads. A mismatch fails the plugin that came second.
- **During `apply`**, going beyond the contract, or leaving out a declared
  service, fails the plugin and undoes its effects.
- **Later**, an undeclared call returns an error naming both plugins. An
  undeclared provide, listen, intercept or emit does nothing. All are kept
  in `last_error`.
- **On each call** the input is checked against the provider's shape.
- `provide_fn_from` tells a handler which plugin is calling.
- A child plugin needs a contract inside its parent's.
- A stdio plugin declares its contract in its manifest. The host's
  `StdioPluginConfig.grant` is the most it may ask for; more, or no
  contract, and it does not mount.
- No contract means no restrictions, so existing plugins run unchanged.

## Limits

- `ctx.rt` is public and acts as the host, so a compiled-in plugin can go
  around its contract. For those, a contract catches mistakes; it is not a
  security boundary. Stdio plugins have no such path.
- A contract does not limit what a stdio process does outside Ambient:
  files, network, other processes.
- Labels and `run_pipeline` are not covered.
- A contracted caller of a provider with no contract is checked for the
  name only. Outputs are compared at activation, not on each call.
- Handlers still take and return JSON. Shapes are one level deep.

## What the prototype showed

`contract_test.xo` covers each rule above, stdio plugins included. Hxo's
plugins, none with a contract, pass its `scripts/check.sh` (419 tests).

Cost of one `call_service` with 60 services mounted (darwin/arm64, xo
0.63.2, 9 rounds of 100,000 calls each, 2026-12-22): 0.10 us in v0.1.1, 0.15
us now without a contract, 0.29 us with contracts on both sides and a
two-field input.

## Alternatives

- **JSON Schema:** more than plugins need, and comparing two schemas for
  compatibility is hard. Flat shapes compare exactly.
- **Restrict every plugin at once:** would break every existing plugin.
