///|
// A chapter as it was modelled, stored and loaded. `npm run bake` writes every
// chapter's bundle under demo/web/bundles with an index beside them; a visitor's
// page then loads a chapter from its bundle instead of modelling it again, and
// models it where no bundle was baked or the engine refuses the one it finds.
// What the page keeps of a chapter besides the engine's state is small enough to
// ride on the bundle as its note

///|
extern "js" fn fetch_bytes(url : String) -> JsPromise[JsValue] =
  #| async (url) => { const response = await fetch(url); if (!response.ok) throw new Error(String(response.status)); return new Uint8Array(await response.arrayBuffer()); }

///|
extern "js" fn fetch_text(url : String) -> JsPromise[JsValue] =
  #| async (url) => { const response = await fetch(url); if (!response.ok) throw new Error(String(response.status)); return await response.text(); }

///|
extern "js" fn parse_whole(text : String) -> Int32 =
  #| (text) => Number.parseInt(text, 10)

///|
extern "js" fn parse_fraction(text : String) -> Float =
  #| (text) => Number.parseFloat(text)

///|
priv struct BundleList {
  // whether the index was read: until it was, nothing is known to be bundled
  mut read : Bool
  ids : Array[String]
  // the chapter asked for last: a fetch that comes back after another was asked
  // for is not the visitor's chapter any more
  mut asked : Int32
}

///|
let bundle_list : BundleList = { read: false, ids: [], asked: 0, }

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
}

///|
let bundle_report : BundleReport = {
  id: "",
  code: 0,
  ms: 0.0,
  host_ms: 0.0,
  total_ms: 0.0,
}

///|
fn bundle_report_js() -> JsValue {
  let report = js_object_new()
  js_set(report, "id", to_js(bundle_report.id))
  js_set(report, "code", to_js(bundle_report.code))
  js_set(report, "ms", to_js(bundle_report.ms))
  js_set(report, "hostMs", to_js(bundle_report.host_ms))
  js_set(report, "totalMs", to_js(bundle_report.total_ms))
  to_js(report)
}

///|
fn is_bundled(id : String) -> Bool {
  let mut found = false
  if bundle_list.read {
    for held in bundle_list.ids {
      if held == id {
        found = true
      }
    }
  }
  found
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
// the chapter an index line names: what stands before its first space
fn index_ids(text : String) -> Array[String] {
  let ids : Array[String] = []
  let mut id = ""
  let mut named = false
  for unit in text {
    if unit == '\n' {
      if id != "" {
        ids.push(id)
      }
      id = ""
      named = false
    } else if unit == ' ' {
      named = true
    } else if !named {
      id = id + unit.to_string()
    }
  }
  if id != "" {
    ids.push(id)
  }
  ids
}

///|
// what the engine says of a bundle it was handed: the code, or below zero when
// the answer is not an import's
fn import_code(result : JsValue) -> Int32 {
  js_int_or(js_get(result, "code"), -1)
}

///|
// A chapter opened the way a visitor sees it: from its bundle where one was
// baked, modelled again where none was. The scene around the engine's state is
// made the same either way, by `scene_load`
fn open_scene(state : AppState, id : String) -> Unit {
  if !is_bundled(id) {
    bundle_report.id = ""
    ignore(load_scene(state, id))
    return
  }
  let started = performance_now()
  bundle_list.asked += 1
  let asked = bundle_list.asked
  let fetched = fetch_bytes("./bundles/\{id}.bundle")
  ignore(
    js_promise_then(
      to_js(fetched),
      fn(bytes : JsValue) -> JsValue {
        if bundle_list.asked != asked {
          return js_undefined()
        }
        ignore(
          scene_load(state, id, fn() -> Unit {
            let result = call_engine(state, "importBundle", [bytes])
            if import_code(result) < 0 {
              // refused: the chapter is modelled instead, as if nothing was baked
              bundle_report.id = ""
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
          bundle_report.id = ""
          ignore(load_scene(state, id))
        }
        js_undefined()
      },
    ),
  )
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
        for name in index_ids(js_string_or(text, "")) {
          bundle_list.ids.push(name)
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
