///|
// A chapter as it was modelled, stored and loaded. `npm run bake` writes every
// chapter's bundle under demo/web/bundles, each compressed twice over beside an
// index of them; a visitor's page then loads a chapter from its bundle — the
// compressed file its browser can unpack, read off the page's own store where an
// earlier visit kept it — instead of modelling it again, and models it where no
// bundle was baked or the engine refuses the one it finds. What the page keeps of
// a chapter besides the engine's state is small enough to ride on the bundle as
// its note

///|
extern "js" fn fetch_bytes(url : String) -> JsPromise[JsValue] =
  #| async (url) => { const response = await fetch(url); if (!response.ok) throw new Error(String(response.status)); return new Uint8Array(await response.arrayBuffer()); }

///|
extern "js" fn fetch_text(url : String) -> JsPromise[JsValue] =
  #| async (url) => { const response = await fetch(url); if (!response.ok) throw new Error(String(response.status)); return await response.text(); }

///|
// whether the page may keep what it downloaded and read it back on a later visit
extern "js" fn keeps_between_visits() -> Bool =
  #| () => typeof caches !== "undefined"

///|
// whether this page's browser unpacks a stream compressed in a format
extern "js" fn unpacks(format : String) -> Bool =
  #| (format) => { try { new DecompressionStream(format); return true; } catch (error) { return false; } }

///|
// what the page kept under a key on an earlier visit, as bytes, or null where it
// kept nothing
extern "js" fn kept_bytes(key : String) -> JsPromise[JsValue] =
  #| async (key) => { const hit = await caches.match(key); return hit ? new Uint8Array(await hit.arrayBuffer()) : null; }

///|
// bytes kept under a key for a later visit
extern "js" fn keep_bytes(
  store : String,
  key : String,
  bytes : JsValue,
) -> JsPromise[JsValue] =
  #| async (store, key, bytes) => { const cache = await caches.open(store); await cache.put(key, new Response(bytes)); }

///|
// the kept copies of bundles the index no longer names, dropped: a chapter baked
// again has another digest, and what was kept of the old one would stand for good.
// What the page keeps that is not a bundle is left alone
extern "js" fn prune_kept(
  store : String,
  digests : FixedArray[JsValue],
) -> JsPromise[JsValue] =
  #| async (store, digests) => { const named = new Set(digests); const cache = await caches.open(store); for (const request of await cache.keys()) { if (!request.url.includes("/bundles/")) continue; if (!named.has(request.url.split("/").pop().split(".")[0])) await cache.delete(request); } }

///|
// bytes as their compressed stream unpacks to
extern "js" fn unpacked(bytes : JsValue, format : String) -> JsPromise[JsValue] =
  #| async (bytes, format) => new Uint8Array(await new Response(new Blob([bytes]).stream().pipeThrough(new DecompressionStream(format))).arrayBuffer())

///|
// a SHA-256 of bytes as lowercase hex, by the page's own crypto
extern "js" fn sha256_hex(bytes : JsValue) -> JsPromise[JsValue] =
  #| async (bytes) => Array.from(new Uint8Array(await crypto.subtle.digest("SHA-256", bytes)), (byte) => byte.toString(16).padStart(2, "0")).join("")

///|
// a promise that fails at once with a message
extern "js" fn failed_promise(message : String) -> JsPromise[JsValue] =
  #| (message) => Promise.reject(new Error(message))

///|
// whether this page can take a digest of bytes: a page on an origin that is not
// secure has no SubtleCrypto, and can prove nothing
extern "js" fn takes_digests() -> Bool =
  #| () => typeof crypto !== "undefined" && crypto.subtle !== undefined

///|
extern "js" fn parse_whole(text : String) -> Int32 =
  #| (text) => Number.parseInt(text, 10)

///|
extern "js" fn parse_fraction(text : String) -> Float =
  #| (text) => Number.parseFloat(text)

///|
// the page's own store of what it keeps between visits
const BUNDLE_STORE : String = "a3dfm-bundles"

///|
priv struct BundleEntry {
  id : String
  // the digest of the bundle as it was baked, its size, and the sizes of its two
  // compressed forms where it was baked with them
  digest : String
  bytes : Int32
  gzip : Int32
  brotli : Int32
}

///|
priv struct BundleList {
  // whether the index was read: until it was, nothing is known to be bundled
  mut read : Bool
  entries : Array[BundleEntry]
  // the chapter asked for last: a fetch that comes back after another was asked
  // for is not the visitor's chapter any more
  mut asked : Int32
}

///|
let bundle_list : BundleList = { read: false, entries: [], asked: 0, }

///|
// the last bundle a chapter was loaded from, for a receipt and the page's console
priv struct BundleReport {
  mut id : String
  // the engine's code for the bundle, and what the engine's part and the host's
  // copies of it took
  mut code : Int32
  mut ms : Float
  mut host_ms : Float
  mut total_ms : Float
  // whether the bytes came off the page's own store rather than the network, and
  // how many bytes the network carried for them
  mut kept : Bool
  mut wire : Int32
  // whether the bytes were held against the digest the index names before the
  // engine was handed them
  mut proved : Bool
  // the chapter whose bundle is on its way: until it comes, nothing is known of
  // how that chapter will open
  mut pending : String
}

///|
let bundle_report : BundleReport = {
  id: "",
  code: 0,
  ms: 0.0,
  host_ms: 0.0,
  total_ms: 0.0,
  kept: false,
  wire: 0,
  proved: false,
  pending: "",
}

///|
fn bundle_report_js() -> JsValue {
  let report = js_object_new()
  js_set(report, "id", to_js(bundle_report.id))
  js_set(report, "code", to_js(bundle_report.code))
  js_set(report, "ms", to_js(bundle_report.ms))
  js_set(report, "hostMs", to_js(bundle_report.host_ms))
  js_set(report, "totalMs", to_js(bundle_report.total_ms))
  js_set(report, "kept", to_js(bundle_report.kept))
  js_set(report, "wire", to_js(bundle_report.wire))
  js_set(report, "proved", to_js(bundle_report.proved))
  js_set(report, "pending", to_js(bundle_report.pending))
  to_js(report)
}

///|
// the chapter an index names, where the index names it
fn bundle_entry(id : String) -> BundleEntry? {
  let mut found : BundleEntry? = None
  if bundle_list.read {
    for held in bundle_list.entries {
      if held.id == id {
        found = Some(held)
      }
    }
  }
  found
}

///|
// the chapters an index names, one a line: the id, the digest of its bundle, the
// bundle's size, and the sizes of its compressed forms where it was baked with them
fn index_entries(text : String) -> Array[BundleEntry] {
  let entries : Array[BundleEntry] = []
  let mut fields : Array[String] = []
  let mut field = ""
  for unit in text {
    if unit == '\n' {
      if field != "" {
        fields.push(field)
      }
      if fields.length() >= 3 {
        entries.push(index_entry(fields))
      }
      fields = []
      field = ""
    } else if unit == ' ' {
      if field != "" {
        fields.push(field)
      }
      field = ""
    } else {
      field = field + unit.to_string()
    }
  }
  if field != "" {
    fields.push(field)
  }
  if fields.length() >= 3 {
    entries.push(index_entry(fields))
  }
  entries
}

///|
fn index_entry(fields : Array[String]) -> BundleEntry {
  BundleEntry::{
    id: fields[0],
    digest: fields[1],
    bytes: parse_whole(fields[2]),
    gzip: if fields.length() > 3 {
      parse_whole(fields[3])
    } else {
      0
    },
    brotli: if fields.length() > 4 {
      parse_whole(fields[4])
    } else {
      0
    },
  }
}

///|
fn entry_js(entry : BundleEntry) -> JsValue {
  let shown = js_object_new()
  js_set(shown, "id", to_js(entry.id))
  js_set(shown, "digest", to_js(entry.digest))
  js_set(shown, "bytes", to_js(entry.bytes))
  js_set(shown, "gzip", to_js(entry.gzip))
  js_set(shown, "brotli", to_js(entry.brotli))
  to_js(shown)
}

///|
// the file a chapter's bundle is fetched as: the smaller of its compressed forms
// that this page's browser unpacks, or none where it unpacks neither. The format
// the stream is in, the file's extension, and the file's size
fn packed_choice(entry : BundleEntry) -> (String, String, Int32) {
  if entry.brotli > 0 && unpacks("brotli") {
    ("brotli", "br", entry.brotli)
  } else if entry.gzip > 0 && unpacks("gzip") {
    ("gzip", "gz", entry.gzip)
  } else {
    ("", "", entry.bytes)
  }
}

///|
// how many bytes a fetched file has
fn byte_count(bytes : JsValue) -> Int32 {
  js_int_or(js_get(bytes, "length"), 0)
}

///|
// what a fetch hands the scene: the bytes, whether they came off the page's own
// store, how many bytes the network carried for them, and whether they were held
// against the digest the index names
fn delivered(
  bytes : JsValue,
  kept : Bool,
  wire : Int32,
  proved : Bool,
) -> JsValue {
  let delivery = js_object_new()
  js_set(delivery, "bytes", bytes)
  js_set(delivery, "kept", to_js(if kept { 1 } else { 0 }))
  js_set(delivery, "wire", to_js(wire))
  js_set(delivery, "proved", to_js(if proved { 1 } else { 0 }))
  to_js(delivery)
}

///|
// the bytes once they prove to be the bundle the index names: a promise of them, or
// of a refusal where they are not. The engine judges a bundle against the digests it
// carries itself, which says the bytes are the scene they were written from and not
// which chapter that is; the index's digest says which
fn named_bundle(entry : BundleEntry, bytes : JsValue) -> JsPromise[JsValue] {
  js_promise_then(
    to_js(sha256_hex(bytes)),
    fn(hex : JsValue) -> JsValue {
      if js_string_or(hex, "") == entry.digest {
        bytes
      } else {
        to_js(failed_promise("not the bundle the index names"))
      }
    },
    fn(_ : JsValue) -> JsValue {
      to_js(failed_promise("the digest could not be taken"))
    },
  )
}

///|
// a promise of the bundle as it stands: fetched, and refused where it is not the
// bundle the index names
fn fetch_named_plain(entry : BundleEntry, base : String) -> JsPromise[JsValue] {
  js_promise_then(
    to_js(fetch_bytes("\{base}bundles/\{entry.id}.bundle")),
    fn(bytes : JsValue) -> JsValue { to_js(named_bundle(entry, bytes)) },
    fn(error : JsValue) -> JsValue {
      js_throw(error)
      js_undefined()
    },
  )
}

///|
// the bundle as it stands, fetched and proved: a promise of what the fetch hands the
// scene
fn fetch_plain(entry : BundleEntry, base : String) -> JsPromise[JsValue] {
  js_promise_then(
    to_js(fetch_named_plain(entry, base)),
    fn(bytes : JsValue) -> JsValue {
      delivered(bytes, false, byte_count(bytes), true)
    },
    fn(error : JsValue) -> JsValue {
      js_throw(error)
      js_undefined()
    },
  )
}

///|
// a promise of the bundle as it stands on a page that cannot take a digest: loaded
// the way every bundle was before the index's digest was held against it, and said
// to be unproved. Such a page keeps nothing either, for it has no store
fn fetch_unproved(entry : BundleEntry, base : String) -> JsPromise[JsValue] {
  js_promise_then(
    to_js(fetch_bytes("\{base}bundles/\{entry.id}.bundle")),
    fn(bytes : JsValue) -> JsValue {
      delivered(bytes, false, byte_count(bytes), false)
    },
    fn(error : JsValue) -> JsValue {
      js_throw(error)
      js_undefined()
    },
  )
}

///|
// a promise of what a fetched compressed file unpacks to, where that is the bundle
// the index names, and of a refusal where it is not. A host that unpacks the file on
// its way (a `Content-Encoding` of its own) is answered with what came, if its size
// says it is the bundle
fn opened_bundle(
  entry : BundleEntry,
  packed : JsValue,
  format : String,
) -> JsPromise[JsValue] {
  js_promise_then(
    to_js(unpacked(packed, format)),
    fn(bytes : JsValue) -> JsValue { to_js(named_bundle(entry, bytes)) },
    fn(_ : JsValue) -> JsValue {
      if byte_count(packed) == entry.bytes && entry.bytes > 0 {
        to_js(named_bundle(entry, packed))
      } else {
        to_js(failed_promise("not a stream in that format"))
      }
    },
  )
}

///|
// the page's kept copies cut to the bundles the index names: done after a copy is
// kept and after one is read, so a copy that no index names any more does not
// stand for good. Whether it can be done is not the visitor's problem
fn prune_to_index(entry : BundleEntry) -> Unit {
  if !keeps_between_visits() {
    return
  }
  let named = bundle_list.entries.filter(fn(held : BundleEntry) -> Bool {
    held.digest != entry.digest
  })
  let digests = FixedArray::makei(named.length() + 1, fn(
    index : Int32,
  ) -> JsValue {
    if index == 0 {
      to_js(entry.digest)
    } else {
      to_js(named[index - 1].digest)
    }
  })
  ignore(
    js_promise_then(
      to_js(prune_kept(BUNDLE_STORE, digests)),
      fn(_ : JsValue) -> JsValue { js_undefined() },
      fn(_ : JsValue) -> JsValue { js_undefined() },
    ),
  )
}

///|
// The bundle as it was baked compressed: fetched, unpacked and proved to be the
// bundle the index names, then — where a key names what to keep — kept under it in
// its compressed form for a later visit. Whether the page can keep it is not the
// visitor's problem: the bundle was had all the same. What is not the bundle the
// index names is refused, and the bundle is asked for as it stands
fn fetch_packed(
  entry : BundleEntry,
  base : String,
  key : String,
  format : String,
) -> JsPromise[JsValue] {
  let extension = if format == "brotli" { "br" } else { "gz" }
  js_promise_then(
    to_js(fetch_bytes("\{base}bundles/\{entry.id}.bundle.\{extension}")),
    fn(packed : JsValue) -> JsValue {
      let wire = byte_count(packed)
      to_js(
        js_promise_then(
          to_js(opened_bundle(entry, packed, format)),
          fn(bytes : JsValue) -> JsValue {
            if key != "" {
              ignore(
                js_promise_then(
                  to_js(keep_bytes(BUNDLE_STORE, key, packed)),
                  fn(_ : JsValue) -> JsValue { js_undefined() },
                  fn(_ : JsValue) -> JsValue { js_undefined() },
                ),
              )
              prune_to_index(entry)
            }
            delivered(bytes, false, wire, true)
          },
          fn(_ : JsValue) -> JsValue { to_js(fetch_plain(entry, base)) },
        ),
      )
    },
    fn(_ : JsValue) -> JsValue { to_js(fetch_plain(entry, base)) },
  )
}

///|
// A chapter's bundle as bytes: off the page's store where an earlier visit kept
// it, and off the network otherwise, in whatever form this page's browser reads.
// What comes off the network is kept under the bundle's digest, so that the next
// visit reads it from there and downloads nothing; and nothing reaches the engine
// from either way that is not the bundle the index names. A page that cannot take
// a digest — an origin that is not secure, where nothing could be proved against
// the network anyway — is handed the bundle as it stands, as every page was before
fn fetch_bundle(entry : BundleEntry, base : String) -> JsPromise[JsValue] {
  if !takes_digests() {
    return fetch_unproved(entry, base)
  }
  let (format, extension, _) = packed_choice(entry)
  if format == "" {
    return fetch_plain(entry, base)
  }
  if keeps_between_visits() {
    let key = "\{base}bundles/\{entry.digest}.\{extension}"
    return js_promise_then(
      to_js(kept_bytes(key)),
      fn(kept : JsValue) -> JsValue {
        if js_is_null(kept) || js_is_undefined(kept) {
          return to_js(fetch_packed(entry, base, key, format))
        }
        // what was kept is read as the network's answer is: proved to be the bundle
        // the index names before the engine is handed it
        to_js(
          js_promise_then(
            to_js(opened_bundle(entry, kept, format)),
            fn(bytes : JsValue) -> JsValue {
              prune_to_index(entry)
              delivered(bytes, true, 0, true)
            },
            fn(_ : JsValue) -> JsValue {
              to_js(fetch_packed(entry, base, key, format))
            },
          ),
        )
      },
      fn(_ : JsValue) -> JsValue {
        to_js(fetch_packed(entry, base, key, format))
      },
    )
  }
  fetch_packed(entry, base, "", format)
}

///|
// the page's note on a chapter: what it keeps of it besides the engine's state,
// for the chapters that keep something from tick to tick
fn scene_note(state : AppState, id : String) -> String {
  if id == "atrium" {
    match state.pool {
      Some(pool) =>
        "pool=\{pool.mesh_id};\{pool.cols};\{pool.rows};\{pool.width};\{pool.depth}"
      None => ""
    }
  } else {
    ""
  }
}

///|
fn scene_attach(state : AppState, id : String, note : String) -> Unit {
  if id == "atrium" && note.has_prefix("pool=") {
    let parts = note_fields(note[5:].to_owned())
    if parts.length() == 5 {
      state.pool = Some({
        mesh_id: parse_whole(parts[0]),
        cols: parse_whole(parts[1]),
        rows: parse_whole(parts[2]),
        width: parse_fraction(parts[3]),
        depth: parse_fraction(parts[4]),
        last_tick: -1,
      })
    }
  }
}

///|
// a note's fields, separated by semicolons
fn note_fields(text : String) -> Array[String] {
  let fields : Array[String] = []
  let mut field = ""
  for unit in text {
    if unit == ';' {
      fields.push(field)
      field = ""
    } else {
      field = field + unit.to_string()
    }
  }
  fields.push(field)
  fields
}

///|
// what the engine says of a bundle it was handed: the code, or below zero when
// the answer is not an import's
fn import_code(result : JsValue) -> Int32 {
  js_int_or(js_get(result, "code"), -1)
}

///|
// a chapter's bundle asked for: the report says it is on its way, and the page
// says so too, for the chapter before stays on the canvas until it comes
fn bundle_asked(state : AppState, id : String) -> Unit {
  bundle_list.asked += 1
  bundle_report.pending = id
  set_stage(state, "write", "active")
  dom_set_text(
    state.render_state,
    "正在载入「\{find_scene(id).title}」的 bundle…",
  )
}

///|
// the answer to a chapter's bundle is in: nothing is on its way any more
fn bundle_answered() -> Unit {
  bundle_report.pending = ""
}

///|
// the chapter modelled on purpose: a bundle on its way is not waited for, and the
// report does not go on saying the chapter came from one
fn bundle_modelled() -> Unit {
  bundle_list.asked += 1
  bundle_answered()
  bundle_report.id = ""
}

///|
// the engine refused a chapter's bundle: the report keeps its code and the page's
// console says so, for the chapter is modelled instead and nothing else shows it
fn bundle_refused(id : String, code : Int32) -> Unit {
  bundle_report.id = ""
  bundle_report.code = code
  bundle_report.ms = 0.0
  bundle_report.host_ms = 0.0
  bundle_report.total_ms = 0.0
  console_warn("bundle refused (\{code}): \{id} is modelled instead")
}

///|
// A chapter opened the way a visitor sees it: from its bundle where one was
// baked, modelled again where none was. The scene around the engine's state is
// made the same either way, by `scene_load`
fn open_scene(state : AppState, id : String) -> Unit {
  match bundle_entry(id) {
    None => {
      bundle_report.id = ""
      ignore(load_scene(state, id))
    }
    Some(entry) => open_bundled(state, id, entry)
  }
}

///|
// the chapter opened from its bundle: fetched the way the page reads one, then
// handed to the engine inside the scene's own load
fn open_bundled(state : AppState, id : String, entry : BundleEntry) -> Unit {
  let started = performance_now()
  bundle_asked(state, id)
  let asked = bundle_list.asked
  let fetched = fetch_bundle(entry, "./")
  ignore(
    js_promise_then(
      to_js(fetched),
      fn(delivery : JsValue) -> JsValue {
        if bundle_list.asked != asked {
          return js_undefined()
        }
        bundle_answered()
        let bytes = js_get(delivery, "bytes")
        bundle_report.kept = js_int_or(js_get(delivery, "kept"), 0) == 1
        bundle_report.wire = js_int_or(js_get(delivery, "wire"), 0)
        bundle_report.proved = js_int_or(js_get(delivery, "proved"), 0) == 1
        ignore(
          scene_load(state, id, fn() -> Unit {
            let result = call_engine(state, "importBundle", [bytes])
            let code = import_code(result)
            if code < 0 {
              // refused: the chapter is modelled instead, as if nothing was baked
              bundle_refused(id, code)
              ignore(
                transact(state, fn() -> Unit { build_showcase_scene(state, id) }),
              )
            } else {
              scene_attach(state, id, js_string_or(js_get(result, "note"), ""))
              bundle_report.id = id
              bundle_report.code = 0
              bundle_report.ms = js_float(result, "ms")
              bundle_report.host_ms = js_float(result, "hostMs")
              bundle_report.total_ms = performance_now() - started
            }
          }),
        )
        js_undefined()
      },
      fn(_ : JsValue) -> JsValue {
        if bundle_list.asked == asked {
          bundle_answered()
          bundle_report.id = ""
          ignore(load_scene(state, id))
        }
        js_undefined()
      },
    ),
  )
}

///|
// the page's report through the opening of a chapter's bundle, for a test of the
// report without a page: asked for, then answered by the engine with a code
#export_name("headless_bundle_report")
pub fn headless_bundle_report(id : String, code : Int32) -> JsValue {
  let state = new_app_state(headless_element, "")
  bundle_asked(state, id)
  let asked = bundle_report_js()
  bundle_answered()
  if code < 0 {
    bundle_refused(id, code)
  } else {
    bundle_report.id = id
    bundle_report.code = 0
  }
  let shown = js_object_new()
  js_set(shown, "asked", asked)
  js_set(shown, "answered", bundle_report_js())
  to_js(shown)
}

///|
// the index of the bundles a deployment baked, then the chapter opened: until the
// index is read nothing is taken for bundled
fn bundles_then_open(state : AppState, id : String) -> Unit {
  let fetched = fetch_text("./bundles/index.txt")
  ignore(
    js_promise_then(
      to_js(fetched),
      fn(text : JsValue) -> JsValue {
        for entry in index_entries(js_string_or(text, "")) {
          bundle_list.entries.push(entry)
        }
        bundle_list.read = true
        open_scene(state, id)
        js_undefined()
      },
      fn(_ : JsValue) -> JsValue {
        bundle_list.read = true
        open_scene(state, id)
        js_undefined()
      },
    ),
  )
}

///|
// the chapter built as the page builds it and written out as it stands, the
// note riding on it; for `npm run bake`
#export_name("headless_export_scene")
pub fn headless_export_scene(engine : JsValue, id : String) -> JsValue {
  let state = new_app_state(headless_element, "")
  state.engine = engine
  ignore(transact(state, fn() -> Unit { build_showcase_scene(state, id) }))
  call_engine(state, "exportBundle", [to_js(scene_note(state, id))])
}

///|
// the chapters an index names, as the page reads them; for a test of the loading
// without a page
#export_name("headless_bundle_entries")
pub fn headless_bundle_entries(text : String) -> JsValue {
  let listed = js_array_new()
  for entry in index_entries(text) {
    js_array_push(listed, entry_js(entry))
  }
  to_js(listed)
}

///|
// what the page would fetch for one line of an index, read under `base`: a promise
// of the bytes, whether they came off the page's store and what the network
// carried; for a test of the loading without a page
#export_name("headless_bundle_fetch")
pub fn headless_bundle_fetch(line : String, base : String) -> JsValue {
  let entries = index_entries(line)
  if entries.length() != 1 {
    to_js(failed_promise("one line of an index, naming one chapter"))
  } else {
    to_js(fetch_bundle(entries[0], base))
  }
}
