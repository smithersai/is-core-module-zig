# is-core-module for Zig

Check whether a module specifier names a Node built-in for a chosen Node
version. For example, `node:test` is built in on Node 24 and `test` is a
package name. The lookup uses a sorted table and allocates no memory.
It never loads code or probes the host filesystem.

## First lookup

Start in an empty directory on x86-64 Linux with Git and Zig 0.17.1.
The native build has no dependencies. Only the comparison suite needs
Node 24.22.2, npm and access to the npm registry.

```sh
git clone https://github.com/smithersai/is-core-module-zig.git
cd is-core-module-zig
zig version
zig build
./zig-out/bin/is-core-module 24.22.2 node:test test fs/promises ./fs
```

Expect Zig `0.17.1` and four lines from the command.

```text
true
false
true
false
```

Exit status 0 means the lookup ran successfully. Read the output to learn
whether each name matched. Names are case sensitive. The CLI writes one
line per argument in the original order.

Try `./zig-out/bin/is-core-module 24 fs`. It exits 2 with empty stdout
and this message on stderr.

```text
is-core-module: expected a Node version such as 24.22.2
```

Supply all three version numbers. Run
`./zig-out/bin/is-core-module 26.15.1 fs` and expect `true`.
Missing arguments also exit 2 and print usage.

## Add the module to a project

Create a sibling consumer. Keep the clone beside it.

```sh
cd ..
mkdir lookup
cd lookup
zig init
```

Inside the `.dependencies` block of the new `build.zig.zon`, add this entry.

```zig
.is_core_module = .{ .path = "../is-core-module-zig" },
```

Immediately after the declaration of `exe` in `build.zig`, add the following lines.

```zig
const dep = b.dependency("is_core_module", .{ .target = target, .optimize = optimize });
exe.root_module.addImport("is_core_module", dep.module("is_core_module"));
```

Replace `src/main.zig` in the consumer.

```zig
const std = @import("std");
const core = @import("is_core_module");

pub fn main(init: std.process.Init) !void {
    const target = try std.SemanticVersion.parse("24.22.2");
    const found = core.isCore("_stream_wrap", target);
    try std.Io.File.stdout().writeStreamingAll(init.io, if (found) "builtin\n" else "package\n");
}
```

Run `zig build run` and expect `builtin` on stdout. Change `24.22.2`
to `26.15.1` in the consumer and run it again. Expect `package`.
Restore `24.22.2` and check that the original result returns. If Zig
cannot find the module, check the relative path and both import names.
Leave the consumer and remove just the directory created for this exercise.

```sh
cd ..
rm -rf lookup
cd is-core-module-zig
```

## Compatibility

The [table](src/table.zig) represents the same 164 names and numeric
version ranges as [is-core-module](https://github.com/inspect-js/is-core-module)
2.18.0 and 2.19.0. The JavaScript packages use own-property lookup.
In Zig an exact byte comparison also rejects inherited names such as
`constructor`. Callers supply the target version explicitly. The CLI accepts
`major.minor.patch` with optional SemVer prerelease and build suffixes.
Use decimal components that fit in `usize`, including numeric prerelease
identifiers. Partial versions, digit separators and a leading `v` are
unsupported. Prerelease and build metadata do not affect membership.

The table is a snapshot. Open upper bounds can predict a match on a future
version of Node. Test against a real runtime when changing the target.
A negative result says nothing about whether a package exists on disk.

## Verification

From the repository root, run the following commands with Node 24.22.2.

```sh
zig fmt --check build.zig build.zig.zon src
zig build test --summary all
zig build test -Doptimize=ReleaseSafe --summary all
npm ci --prefix tests --ignore-scripts --no-fund --no-audit
zig build parity
```

Expect 10 tests in each native mode and these comparison results.

```text
Matched 176 versions x 688 names against is-core-module 2.18.0 and 2.19.0
Matched 692 names against Node 24.22.2
```

CI repeats the comparison on Node 26.15.1, which checks 693 names against
the runtime. The [comparison](tests/parity.mjs) verifies every version
boundary, similar names, invalid CLI input and output shared between programs.
It also checks the table against both locked archives and their license.

To update the snapshot, review both package pins and licenses, then use
`node tests/table.mjs > table.new` and inspect the diff against `src/table.zig`.
The generator uses the final value for duplicate keys, as JSON.parse does.
It stops if the two versions produce different numeric rules or an unfamiliar
range appears. Reconcile those changes explicitly before replacing the table.

Remove local build products with
`rm -rf tests/node_modules .zig-cache zig-out`. A fresh clone should now
show no output from `git status --short`.

## License

[MIT](LICENSE). The generated table carries the
[upstream MIT notice](LICENSE.is-core-module). See the [changelog](CHANGELOG.md)
for release history.
