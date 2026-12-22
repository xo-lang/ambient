# Checking and testing

Last verified: 2026-12-22 (xo 0.63.2, darwin/arm64)

```sh
XO_WARNINGS=all xo check ./...
xo test --real ./...
scripts/crash_test.sh        # real processes: started together, and killed; about 15 s
```

`./...` leaves out `testdata/`; the crash test builds `testdata/crash`.

## Against Hxo, without a release

Hxo is the main user of this module. In an Hxo worktree, an `xo.work` file
builds a local Ambient in place of the version in `xo.mod`:

```
xo preview

use .
use ../PATH-TO-AMBIENT
```

Then run Hxo's `scripts/check.sh`. Do not commit `xo.work`; a release build
refuses it (XO1308).
