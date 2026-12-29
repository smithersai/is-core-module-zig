import { strict as assert } from "node:assert";
import { spawnSync } from "node:child_process";
import { closeSync, mkdtempSync, openSync, readFileSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { builtinModules, isBuiltin } from "node:module";
import core218 from "core218";
import core219 from "core219";
import { generate, interval, readTable, verifiedSource } from "./table.mjs";

const exe = process.argv[2];
assert.ok(exe);
const source = readFileSync(new URL("../src/table.zig", import.meta.url), "utf8");
assert.equal(source, verifiedSource(), "regenerate the table with node tests/table.mjs");
for (const bad of ["", "<= 3", ">= 8 || < 4", ">= x", ">= 3.0.0-rc", ">= 7 &&", false]) {
  assert.throws(() => interval(bad));
}
assert.throws(() => generate({ "bad\"name": true }));
assert.throws(() => generate({ name: [] }));

const table = readTable("core218");
const names = [...new Set([
  ...Object.keys(table), "", ".", "fs/", "./fs", "fs ", " FS", "FS", "node:", "node:node:fs",
  "node:nonexistent", "test", "sqlite", "vfs", "__proto__", "valueOf", "constructor",
  "toString", "hasOwnProperty", "🍓", "zz", "fs\n",
  ...Object.keys(table).flatMap(name => [
    name.startsWith("node:") ? name.slice(5) : "node:" + name,
    name + "/", name.toUpperCase(), name.slice(0, -1),
  ]),
])];
assert.equal(Object.keys(table).length, 164);

// Collect thresholds from the original text without using the generator's
// range parser. Probe the threshold and a release on either side of it.
const versions = new Set([
  "0.0.0", "18.20.8", "20.19.0", "22.19.0", "24.22.2", "26.15.1", "26.17.0",
  "27.0.0-alpha.0", "27.0.0-rc.1+demo", "999.0.0",
]);
for (const data of [table, readTable("core219")]) {
  for (const rule of Object.values(data).flat()) {
    if (typeof rule !== "string") continue;
    for (const [text] of rule.matchAll(/(?<= )\d+(?:\.\d+){0,2}/g)) {
      const [x, y = 0, z = 0] = text.split(".").map(Number);
      versions.add([x, y, z].join("."));
      versions.add([x, y, z + 1].join("."));
      if (x + y + z) {
        versions.add((z ? [x, y, z - 1] : y ? [x, y - 1, 99] : [x - 1, 99, 99]).join("."));
      }
    }
  }
}

function run(args, status, stdout, stderr = "") {
  const p = spawnSync(exe, args, { encoding: "utf8", timeout: 10_000 });
  if (p.error) throw p.error;
  assert.equal(p.status, status, p.stderr);
  assert.equal(p.stderr, stderr);
  assert.equal(p.stdout, stdout, "output mismatch for " + args[0]);
}

const lines = values => values.join("\n") + "\n";
for (const version of versions) {
  const expected = names.map(name => core218(name, version));
  assert.deepEqual(names.map(name => core219(name, version)), expected, version);
  run([version, ...names], 0, lines(expected));
}

// Node is a third, independent reference on these two tested runtimes.
assert.ok(["24.22.2", "26.15.1"].includes(process.versions.node));
const runtimeNames = [...new Set([...names, ...builtinModules, ...builtinModules.map(x => "node:" + x)])];
const builtin = runtimeNames.map(name => isBuiltin(name));
assert.deepEqual(runtimeNames.map(name => core218(name)), builtin);
assert.deepEqual(runtimeNames.map(name => core219(name)), builtin);
run([process.versions.node, ...runtimeNames], 0, lines(builtin));

const usage = "usage: is-core-module NODE_VERSION NAME [NAME ...]\n";
run([], 2, "", usage);
run(["24.22.2"], 2, "", usage);
for (const version of ["", "24", "v24.22.2", "24.0", "24.00.0", "1.2.3-", "24.22.2.3",
  "2_4.22.2", "1.2.3-01", "1.2.3+", "-1.2.3", " 1.2.3", "999999999999999999999.2.3",
  "1.0.0-999999999999999999999", "1.2.3-_"]) {
  run([version, "fs"], 2, "", "is-core-module: expected a Node version such as 24.22.2\n");
}
run(["24.22.2", ...Array(1000).fill("fs")], 0, "true\n".repeat(1000));
// A pipe cannot detect a positional write that replaces a previous result.
const dir = mkdtempSync(join(tmpdir(), "is-core-module-"));
try {
  const file = join(dir, "results");
  for (const [mode, queries] of [["w", ["fs", "./fs"]], ["a", ["path"]]]) {
    const fd = openSync(file, mode);
    try {
      for (const query of queries) {
        const p = spawnSync(exe, ["24.22.2", query], {
          stdio: ["ignore", fd, "pipe"], encoding: "utf8", timeout: 10_000,
        });
        if (p.error) throw p.error;
        assert.equal(p.status, 0, p.stderr);
        assert.equal(p.stderr, "");
      }
    } finally {
      closeSync(fd);
    }
  }
  assert.equal(readFileSync(file, "utf8"), "true\nfalse\ntrue\n");
} finally {
  rmSync(dir, { recursive: true, force: true });
}

console.log("Matched " + versions.size + " versions x " + names.length + " names against is-core-module 2.18.0 and 2.19.0");
console.log("Matched " + runtimeNames.length + " names against Node " + process.versions.node);
