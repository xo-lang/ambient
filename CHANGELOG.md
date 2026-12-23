# Changelog

## v0.2.0 (not released)

### Breaking

- `Ambient`, `Context`, `PluginSpec`, `PluginFactory` and `StdioPluginHandle`
  take the effects of their plugins as a parameter: write
  `ambient.Context[sync]` where you wrote `ambient.Context`.
- `Context.rt` and `Context.scope` are private.
- `run_stdio_plugin_actor` performs `sync` too.

[Upgrading from v0.1 to v0.2](docs/upgrading-to-v0.2.md) has a command for the
first and what to use for the others.

### Added

- Handlers and `apply` may do I/O: `new_ambient_with`, `start_stdio_plugin_for`.
- Contracts: what a plugin provides, calls, emits, listens to and intercepts,
  with the shape of each service's input and output (`PluginSpec.contract`). A
  stdio plugin declares its own in its manifest, and `StdioPluginConfig.grant`
  limits it.
- `retire_plugin` disposes a plugin after its running handlers, and those of the
  plugins it mounted, have finished.
- `provide_fn_from` tells a handler which plugin is calling.
- `Context.has_service`, `Context.get_label`, `Context.name`, `Context.permit`,
  `Context.run`.
- Package `store`: one SQLite file for all plugins, each with its own tables and
  migrations. A new file is only its owner's to read.
- Package `events`: events saved in the transaction that makes the change, and
  delivered until each subscriber has handled them.

### Fixed

- The examples in the README and the plugin guide did not compile
  (`scripts/docs_test.sh` checks them now).
