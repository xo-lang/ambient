#!/bin/bash
# Every xo example of README.md and docs/ compiles. A block with a `fn` or
# `pub fn` at its start of a line is a whole file; the others are statements.
set -euo pipefail
cd "$(dirname "$0")/.."
XO=${XO_BIN:-xo}; t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
python3 - "$t" <<'P'
import glob, os, re, sys
t, n = sys.argv[1], 0
for p in ["README.md"] + sorted(glob.glob("docs/*.md")):
    for b in re.findall(r"```xo\n(.*?)```", open(p).read(), re.S):
        n += 1
        uses = "".join(l + "\n" for l in b.split("\n") if l.startswith("use "))
        rest = "\n".join(l for l in b.split("\n") if not l.startswith("use "))
        # Later blocks go on from the first, and do not repeat its imports.
        for u, used in [("use github.com/xo-lang/ambient", r"\bambient\."), ("use std/json", r"\bjson\.")]:
            if u not in uses.split("\n") and (re.search(used, rest) or (u.endswith("ambient") and not re.search(r"^(pub )?fn ", rest, re.M))): uses += u + "\n"
        d = f"{t}/{os.path.basename(p)[:-3].lower().replace('-', '_').replace('.', '_')}_{n}"
        os.mkdir(d)
        whole = re.search(r"^(pub )?fn ", rest, re.M)
        body = rest if whole else "fn demo(os: Os, rt: ambient.Ambient[sync]) -> () ! {\n" + rest + "\n  Ok(())\n}\n"
        open(d + "/main.xo", "w").write(uses + "\n" + body + ("" if re.search(r"^fn main", rest, re.M) else "\nfn main() {}\n"))
print(n, "examples")
P
printf 'module example.com/docs\nedition preview\n' > "$t/xo.mod"
printf 'xo preview\n\nuse .\nuse %s\n' "$PWD" > "$t/xo.work"
(cd "$t" && "$XO" check ./...)
echo "ok: docs_test"
