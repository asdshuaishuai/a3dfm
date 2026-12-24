// The page's loading of a stored scene. A chapter's bundle is fetched as it was baked
// compressed where the browser unpacks it, checked against the digest the index names and
// kept under that digest for the next visit; what reaches the engine is the bundle as it was
// baked, whoever carried it. The page's pieces are read here without a page: its fetch is
// answered from a table of files, its store is a table of keys, as a browser's would be.
import test from "node:test";
import assert from "node:assert/strict";
import { createHash } from "node:crypto";
import { promisify } from "node:util";
import { brotliCompress, brotliDecompress, constants, gunzip, gzip } from "node:zlib";

import { create_agent_field } from "../_build/js/release/build/packages/runtime/runtime.js";
import { headless_bundle_entries, headless_bundle_fetch, headless_bundle_report, headless_export_scene } from "../_build/js/release/build/demo/src/src.js";
import { bytes, sameBytes, sameText } from "./helpers.mjs";

const pack = promisify(gzip);
const roll = promisify(brotliCompress);
const unpack = promisify(gunzip);
const unroll = promisify(brotliDecompress);
const BROTLI = { params: { [constants.BROTLI_PARAM_QUALITY]: 9 } };
const sha256 = (data) => createHash("sha256").update(data).digest("hex");

// the page proves and keeps what it fetched after it has handed it over: a moment for that
const settled = () => new Promise((resolve) => setTimeout(resolve, 40));

let unpacksBrotli = true;
try {
  new DecompressionStream("brotli");
} catch {
  unpacksBrotli = false;
}

// what identifies a loaded scene
function identity(engine) {
  const digest = engine.canonicalDigest();
  const observation = engine.observe();
  return `${digest.worldSha256}/${digest.installSha256}/${digest.planSha256}/${observation.stateHashHex}/${engine.installManifest().hashHex}`;
}

// a deployment's files under the page's directory, answered to its fetch, each answer counted
function deployment(files) {
  const hits = [];
  globalThis.fetch = async (url) => {
    const name = new URL(url, "http://showcase.invalid/").pathname.slice(1);
    hits.push(name);
    if (!(name in files)) return new Response(null, { status: 404 });
    return new Response(files[name], { status: 200 });
  };
  return hits;
}

// a browser's Cache Storage: named stores of keys, each answer to `match` a fresh response
function store() {
  const stores = new Map();
  const entries = (name) => {
    if (!stores.has(name)) stores.set(name, new Map());
    return stores.get(name);
  };
  const caches = {
    open: async (name) => ({
      put: async (key, response) => {
        entries(name).set(String(key), new Uint8Array(await response.clone().arrayBuffer()));
      },
      keys: async () => [...entries(name).keys()].map((url) => ({ url })),
      delete: async (request) => entries(name).delete(request.url),
    }),
    match: async (key) => {
      for (const held of stores.values()) {
        if (held.has(String(key))) return new Response(held.get(String(key)));
      }
      return undefined;
    },
  };
  caches.kept = () => new Map([...stores.values()].flatMap((held) => [...held]));
  return caches;
}

// a chapter's bundle as a deployment bakes it: the bundle, its two compressed forms and the
// line the index names it by
async function baked(id) {
  const engine = create_agent_field(bytes);
  const built = headless_export_scene(engine, id);
  assert.equal(built.code, 0, `${id}: export`);
  const gzipped = await pack(built.bytes, { level: 9 });
  const brolled = await roll(built.bytes, BROTLI);
  assert.ok((await unpack(gzipped)).equals(Buffer.from(built.bytes)), `${id}: the gzip form unpacks as the bundle`);
  assert.ok((await unroll(brolled)).equals(Buffer.from(built.bytes)), `${id}: the brotli form unpacks as the bundle`);
  const line = `${id} ${sha256(built.bytes)} ${built.bytes.byteLength} ${gzipped.byteLength} ${brolled.byteLength}`;
  return { id, data: built.bytes, gzipped, brolled, line, engine };
}

// the page's own pieces, given back at the end of a test
function page(over) {
  const before = { fetch: globalThis.fetch, caches: globalThis.caches, DecompressionStream: globalThis.DecompressionStream };
  Object.assign(globalThis, over);
  return () => {
    for (const [name, value] of Object.entries(before)) {
      if (value === undefined) delete globalThis[name];
      else globalThis[name] = value;
    }
  };
}

const noStream = class {
  constructor() {
    throw new TypeError("no such format");
  }
};

// a page on an origin that is not secure: no SubtleCrypto to take a digest with
function withoutCrypto() {
  const before = Object.getOwnPropertyDescriptor(globalThis, "crypto");
  Object.defineProperty(globalThis, "crypto", { value: undefined, configurable: true, writable: true });
  return () => Object.defineProperty(globalThis, "crypto", before);
}

test("the page reads an index into its chapters: the id, the digest, the bundle and its two compressed sizes", () => {
  const listed = headless_bundle_entries("studio 0a1b2c 1024 300 250\n\nsolar 9f8e7d 2048 500 400\n");
  assert.equal(listed.length, 2);
  assert.deepEqual(listed[0], { id: "studio", digest: "0a1b2c", bytes: 1024, gzip: 300, brotli: 250 });
  assert.deepEqual(listed[1], { id: "solar", digest: "9f8e7d", bytes: 2048, gzip: 500, brotli: 400 });
  // an index an older bake wrote, without the compressed sizes
  assert.deepEqual(headless_bundle_entries("studio 0a1b2c 1024\n"), [{ id: "studio", digest: "0a1b2c", bytes: 1024, gzip: 0, brotli: 0 }]);
  assert.deepEqual(headless_bundle_entries(""), []);
  assert.deepEqual(headless_bundle_entries("studio\n"), []);
});

test("a bundle is fetched as it was baked compressed, kept under its digest, and read from there on the next visit", async () => {
  const { id, data, gzipped, brolled, line } = await baked("studio");
  const files = {
    "bundles/index.txt": `${line}\n`,
    [`bundles/${id}.bundle`]: data,
    [`bundles/${id}.bundle.gz`]: gzipped,
    [`bundles/${id}.bundle.br`]: brolled,
  };
  const caches = store();
  const giveBack = page({ caches });
  try {
    const hits = deployment(files);
    const first = await headless_bundle_fetch(line, "./");
    assert.equal(first.kept, 0, "the first visit downloads");
    // the smaller form this browser unpacks
    const extension = unpacksBrotli ? "br" : "gz";
    const packed = unpacksBrotli ? brolled : gzipped;
    assert.deepEqual(hits, [`bundles/${id}.bundle.${extension}`]);
    assert.equal(first.wire, packed.byteLength);
    assert.equal(first.proved, 1, "held against the digest the index names");
    assert.equal(sameBytes(first.bytes, data), "", "the bundle as it was baked");
    assert.ok(first.wire < data.byteLength, `${first.wire} bytes on the wire for ${data.byteLength}`);
    await settled();
    const kept = caches.kept();
    assert.equal(kept.size, 1, "one thing is kept");
    assert.deepEqual([...kept.keys()], [`./bundles/${sha256(data)}.${extension}`], "under the bundle's digest");
    assert.equal(sameBytes([...kept.values()][0], packed), "", "what is kept is the compressed file");
    // the next visit: nothing on the wire
    const second = await headless_bundle_fetch(line, "./");
    assert.equal(second.kept, 1);
    assert.equal(second.wire, 0);
    assert.equal(second.proved, 1, "what was kept is held against it again");
    assert.equal(sameBytes(second.bytes, data), "", "the same bundle");
    assert.equal(hits.length, 1, "the network was not asked again");
    // and it is the chapter: the engine reads either the same
    const engine = create_agent_field(bytes);
    engine.reset(1);
    const imported = engine.importBundle(second.bytes);
    assert.equal(imported.code, 0, "the import");
    const direct = create_agent_field(bytes);
    direct.reset(1);
    assert.equal(direct.importBundle(data).code, 0);
    assert.equal(sameText(identity(engine), identity(direct)), "", "loaded from the store as loaded from the file");
  } finally {
    giveBack();
  }
});

test("what does not prove to be the bundle the index names is refused and not kept", async () => {
  const { id, data, gzipped, brolled, line } = await baked("studio");
  const extension = unpacksBrotli ? "br" : "gz";
  const files = { [`bundles/${id}.bundle`]: data, [`bundles/${id}.bundle.gz`]: gzipped, [`bundles/${id}.bundle.br`]: brolled };
  // an index that names another digest for the chapter: the compressed file and the plain
  // one are both refused, so the page would model the chapter instead
  let caches = store();
  let giveBack = page({ caches });
  try {
    const hits = deployment(files);
    await assert.rejects(headless_bundle_fetch(line.replace(sha256(data), "0".repeat(64)), "./"), /not the bundle the index names/);
    assert.deepEqual([...hits].sort(), [`bundles/${id}.bundle`, `bundles/${id}.bundle.${extension}`], "the compressed file, then the plain one");
    await settled();
    assert.equal(caches.kept().size, 0, "and nothing is kept");
  } finally {
    giveBack();
  }
  // a kept copy that is not what its key says: another chapter's bundle under this one's
  // digest. The engine would take it, for it is a whole bundle, so the page must not hand
  // it over: it is refused, the file is fetched, and what is kept is set right
  caches = store();
  giveBack = page({ caches });
  try {
    const other = create_agent_field(bytes);
    const elsewhere = headless_export_scene(other, "lens").bytes;
    const packed = unpacksBrotli ? await roll(elsewhere, BROTLI) : await pack(elsewhere);
    await caches.open("a3dfm-bundles").then((held) => held.put(`./bundles/${sha256(data)}.${extension}`, new Response(packed)));
    const hits = deployment(files);
    const delivery = await headless_bundle_fetch(line, "./");
    assert.equal(delivery.kept, 0, "not off the store");
    assert.equal(sameBytes(delivery.bytes, data), "", "the chapter's own bundle, off the network");
    assert.equal(hits.length, 1);
    await settled();
    const kept = caches.kept();
    assert.equal(kept.size, 1);
    assert.equal(sameBytes(kept.get(`./bundles/${sha256(data)}.${extension}`), unpacksBrotli ? brolled : gzipped), "", "what is kept is set right");
  } finally {
    giveBack();
  }
});

test("a deployment without the compressed files, a browser that unpacks nothing and a page that keeps nothing all load the bundle as it stands", async () => {
  const { id, data, gzipped, brolled, line } = await baked("studio");
  // no compressed files there: the compressed request is answered 404 and the bundle follows
  let giveBack = page({ caches: undefined });
  try {
    const hits = deployment({ [`bundles/${id}.bundle`]: data });
    const delivery = await headless_bundle_fetch(line, "./");
    assert.equal(sameBytes(delivery.bytes, data), "");
    assert.equal(delivery.kept, 0);
    assert.equal(delivery.wire, data.byteLength);
    assert.equal(delivery.proved, 1);
    assert.equal(hits.at(-1), `bundles/${id}.bundle`);
  } finally {
    giveBack();
  }
  // a browser that unpacks nothing asks for the plain bundle straight away
  giveBack = page({ caches: undefined, DecompressionStream: noStream });
  try {
    const hits = deployment({ [`bundles/${id}.bundle`]: data, [`bundles/${id}.bundle.gz`]: gzipped, [`bundles/${id}.bundle.br`]: brolled });
    const delivery = await headless_bundle_fetch(line, "./");
    assert.deepEqual(hits, [`bundles/${id}.bundle`]);
    assert.equal(sameBytes(delivery.bytes, data), "");
  } finally {
    giveBack();
  }
  // a page that keeps nothing (no Cache Storage: an insecure origin, a private page) downloads every visit
  giveBack = page({ caches: undefined });
  try {
    const hits = deployment({ [`bundles/${id}.bundle`]: data, [`bundles/${id}.bundle.gz`]: gzipped, [`bundles/${id}.bundle.br`]: brolled });
    for (const visit of [1, 2]) {
      const delivery = await headless_bundle_fetch(line, "./");
      assert.equal(sameBytes(delivery.bytes, data), "");
      assert.equal(delivery.kept, 0);
      assert.equal(hits.length, visit, "a download a visit");
    }
  } finally {
    giveBack();
  }
});

test("a page that cannot take a digest loads the bundle as it stands, says it proved nothing and keeps nothing", async () => {
  const { id, data, gzipped, brolled, line } = await baked("studio");
  // an origin that is not secure has neither SubtleCrypto nor a store; a digest there
  // could not stand against the network anyway, so the bundle is loaded the way every
  // one was before the index named its digest — and reported as unproved
  const giveBack = page({ caches: undefined });
  const giveBackCrypto = withoutCrypto();
  try {
    const hits = deployment({ [`bundles/${id}.bundle`]: data, [`bundles/${id}.bundle.gz`]: gzipped, [`bundles/${id}.bundle.br`]: brolled });
    const delivery = await headless_bundle_fetch(line, "./");
    assert.equal(sameBytes(delivery.bytes, data), "", "the bundle as it stands");
    assert.equal(delivery.proved, 0, "proved nothing");
    assert.equal(delivery.kept, 0);
    assert.equal(delivery.wire, data.byteLength);
    assert.deepEqual(hits, [`bundles/${id}.bundle`], "the plain file, not a compressed one it could not judge");
  } finally {
    giveBackCrypto();
    giveBack();
  }
});

test("what was kept of a bundle the index no longer names is dropped when a chapter is kept or read again", async () => {
  const { id, data, gzipped, brolled, line } = await baked("studio");
  const extension = unpacksBrotli ? "br" : "gz";
  const caches = store();
  const giveBack = page({ caches });
  try {
    const held = await caches.open("a3dfm-bundles");
    // a copy of an earlier bake: baked again, the chapter has another digest, and the
    // old copy (the ash's is 17 MiB) would stand for good. And something the page
    // keeps that is not a bundle: left alone
    const stale = ["0", "1"].map((digit) => `./bundles/${digit.repeat(64)}.${extension}`);
    for (const key of stale) await held.put(key, new Response(new Uint8Array([1, 2, 3])));
    await held.put("./notes/a-page.html", new Response("kept"));
    const current = `./bundles/${sha256(data)}.${extension}`;
    deployment({ [`bundles/${id}.bundle`]: data, [`bundles/${id}.bundle.gz`]: gzipped, [`bundles/${id}.bundle.br`]: brolled });
    const first = await headless_bundle_fetch(line, "./");
    assert.equal(first.kept, 0);
    await settled();
    assert.deepEqual([...caches.kept().keys()].sort(), [current, "./notes/a-page.html"], "kept: this chapter's copy; dropped: the ones no index names");
    // a visit that reads its copy off the store prunes too
    await held.put(`./bundles/${"2".repeat(64)}.${extension}`, new Response(new Uint8Array([1, 2, 3])));
    const second = await headless_bundle_fetch(line, "./");
    assert.equal(second.kept, 1);
    await settled();
    assert.deepEqual([...caches.kept().keys()].sort(), [current, "./notes/a-page.html"]);
  } finally {
    giveBack();
  }
});

test("a host that unpacks the file on its way is answered with what came", async () => {
  const { id, data, gzipped, line } = await baked("studio");
  const caches = store();
  const giveBack = page({ caches });
  try {
    // the compressed files as the network hands them over after the host's own Content-Encoding: already the bundle
    const hits = deployment({ [`bundles/${id}.bundle`]: data, [`bundles/${id}.bundle.gz`]: data, [`bundles/${id}.bundle.br`]: data });
    const delivery = await headless_bundle_fetch(line, "./");
    assert.equal(sameBytes(delivery.bytes, data), "", "the bundle");
    assert.equal(delivery.kept, 0);
    assert.equal(hits.length, 1, "one request: what came was the bundle");
  } finally {
    giveBack();
  }
});

test("a kept copy that cannot be unpacked is not trusted: the file is fetched again", async () => {
  const { id, data, gzipped, brolled, line } = await baked("studio");
  const caches = store();
  const extension = unpacksBrotli ? "br" : "gz";
  const giveBack = page({ caches });
  try {
    await caches.open("a3dfm-bundles").then((held) => held.put(`./bundles/${sha256(data)}.${extension}`, new Response(new Uint8Array([1, 2, 3, 4, 5]))));
    const hits = deployment({ [`bundles/${id}.bundle`]: data, [`bundles/${id}.bundle.gz`]: gzipped, [`bundles/${id}.bundle.br`]: brolled });
    const delivery = await headless_bundle_fetch(line, "./");
    assert.equal(delivery.kept, 0);
    assert.equal(sameBytes(delivery.bytes, data), "", "the bundle, off the network");
    assert.equal(hits.length, 1);
  } finally {
    giveBack();
  }
});

test("the page's report says while a chapter's bundle is on its way, and keeps the engine's code when it refuses one", () => {
  // before anything was asked for, nothing is on its way and no chapter is said to have come from a bundle
  const quiet = headless_bundle_report("solar", 0);
  assert.equal(quiet.asked.pending, "solar");
  assert.deepEqual(pick(quiet.answered, ["id", "code", "pending"]), { id: "solar", code: 0, pending: "" });
  // a refusal is the engine's code in the report and one line in the console: the chapter is modelled instead
  const said = [];
  const warn = console.warn;
  console.warn = (line) => said.push(line);
  try {
    const refused = headless_bundle_report("rain", -1);
    assert.equal(refused.asked.pending, "rain");
    assert.deepEqual(pick(refused.answered, ["id", "code", "pending"]), { id: "", code: -1, pending: "" });
  } finally {
    console.warn = warn;
  }
  assert.deepEqual(said, ["bundle refused (-1): rain is modelled instead"]);
});

function pick(value, keys) {
  return Object.fromEntries(keys.map((key) => [key, value[key]]));
}

test("a line that is not one chapter of an index fails the fetch", async () => {
  const giveBack = page({ caches: undefined });
  try {
    deployment({});
    await assert.rejects(headless_bundle_fetch("studio 0a1b2c 10 4 3\nsolar 9f8e7d 20 5 4", "./"), /one line of an index/);
  } finally {
    giveBack();
  }
});

