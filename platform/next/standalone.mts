// Next 16 standalone output contains absolute build paths and per-build secrets.
// Ship neither. Only the private runtime copy gets fresh, single-instance values.
import assert from "node:assert/strict";
import { randomBytes } from "node:crypto";
import {
  chmodSync,
  cpSync,
  mkdtempSync,
  readFileSync,
  rmSync,
  writeFileSync,
} from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { pathToFileURL } from "node:url";

const [, , mode, source] = process.argv;
const build = mode === "pack";
assert(build || mode === "serve");
process.umask(0o077);
let dir = build ? source : process.env.SITE_RUNTIME_DIR;
if (!dir) {
  const tmp = mkdtempSync(join(tmpdir(), "website-"));
  process.on("exit", () => rmSync(tmp, { recursive: true, force: true }));
  dir = join(tmp, "site");
  cpSync(source, dir, { recursive: true, verbatimSymlinks: true });
}

function read(path: string) {
  return readFileSync(join(dir!, path), "utf8");
}
function write(path: string, data: string) {
  const file = join(dir!, path);
  chmodSync(file, 0o600);
  writeFileSync(file, data);
}
const root = "__NEXT_RUNTIME_ROOT__";
for (const path of ["server.js", ".next/required-server-files.json"]) {
  const from = JSON.stringify(build ? process.cwd() : root);
  const to = JSON.stringify(build ? root : dir);
  const text = read(path);
  assert(text.includes(from), "Check Next standalone paths after an upgrade");
  write(
    path,
    text.replaceAll(from, () => to),
  );
}

const prerender = ".next/prerender-manifest.json";
const manifest = JSON.parse(read(prerender));
const preview = ".next/server/preview-props.json";
assert.deepEqual(manifest.preview, JSON.parse(read(preview)));
manifest.preview = build
  ? {}
  : {
      previewModeId: randomBytes(16).toString("hex"),
      previewModeSigningKey: randomBytes(32).toString("hex"),
      previewModeEncryptionKey: randomBytes(32).toString("hex"),
    };
write(preview, JSON.stringify(manifest.preview));
write(prerender, JSON.stringify(manifest));

const refs = ".next/server/server-reference-manifest";
const actions = JSON.parse(read(refs + ".json"));
assert.deepEqual(
  actions.node,
  {},
  "Review key management before enabling Server Actions",
);
assert.deepEqual(actions.edge, {});
actions.encryptionKey = build ? null : randomBytes(32).toString("base64");
const data = JSON.stringify(actions);
write(refs + ".json", data);
write(refs + ".js", "self.__RSC_SERVER_MANIFEST=" + JSON.stringify(data));

if (!build) {
  await import(pathToFileURL(join(dir, "server.js")).href);
}
