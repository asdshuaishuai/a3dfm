///|
fn build_scatter_scene(state : AppState) -> Unit {
  engine_do(state, "reset", [to_js(3)])
  ignore(
    call_engine(state, "spawn", [
      to_js(
        spawn_config(
          "cube",
          Vec3F::{ x: 0.0F, y: -0.5F, z: 0.0F, },
          Vec3F::{ x: 6.0F, y: 0.1F, z: 6.0F, },
          Vec3F::zero(),
          0x304050,
        ),
      ),
    ]),
  )
  let nozzle = call_engine(state, "spawn", [
    to_js(
      spawn_config(
        "orb",
        Vec3F::{ x: 0.0F, y: 0.6F, z: 0.0F, },
        Vec3F::{ x: 0.06F, y: 0.06F, z: 0.06F, },
        Vec3F::zero(),
        0xFFA040,
      ),
    ),
  ])
  let id = js_int(nozzle, "lastSpawned")
  let emitter = js_object_new()
  js_set(emitter, "target", to_js(id))
  js_set(emitter, "count", to_js(96))
  js_set(emitter, "speed", to_js(2.2F))
  js_set(emitter, "spread", to_js(0.25F))
  js_set(emitter, "gravity", to_js(2.5F))
  js_set(emitter, "life", to_js(70))
  js_set(emitter, "period", to_js(90))
  js_set(emitter, "seed", to_js(5))
  engine_do(state, "emitter", [to_js(emitter)])
  let field = js_object_new()
  js_set(field, "target", to_js(id))
  js_set(field, "resolution", to_js(16))
  js_set(field, "iterations", to_js(6))
  js_set(field, "diffusivity", to_js(1.0F))
  js_set(
    field,
    "centre",
    to_js(vec3_array(Vec3F::{ x: 0.0F, y: 1.2F, z: 0.0F, })),
  )
  js_set(
    field,
    "halfExtent",
    to_js(vec3_array(Vec3F::{ x: 1.5F, y: 1.8F, z: 1.5F, })),
  )
  js_set(field, "extinction", to_js(2.5F))
  engine_do(state, "scatter", [to_js(field)])
  engine_do(state, "camera", [
    to_js(vec3_array(Vec3F::{ x: 0.0F, y: 1.2F, z: 5.5F, })),
    to_js(vec3_array(Vec3F::{ x: 0.0F, y: 1.2F, z: 0.0F, })),
  ])
  engine_do(state, "light", [
    to_js(vec3_array(Vec3F::{ x: -3.0F, y: 6.0F, z: 4.0F, })),
    to_js(0xFFF1D6),
  ])
}

///|
fn run_scatter_demo(state : AppState) -> JsValue {
  stop_playback(state)
  state.surface = None
  ignore(transact(state, fn() -> Unit { build_scatter_scene(state) }))
  state.play_length = 90
  ignore(seek(state, 20))
  start_playback(state)
  let observation = call_engine(state, "observe", [])
  let plan = call_engine(state, "renderPlan", [])
  let summary = js_object_new()
  js_set(summary, "playing", to_js(state.playing))
  js_set(summary, "entities", js_get(observation, "entityCount"))
  js_set(summary, "scatters", js_get(observation, "scatterCount"))
  let fields = js_get(plan, "scatters")
  let hashes : Array[JsValue] = []
  for index in 0..<js_array_length(fields) {
    hashes.push(to_js(js_string(js_array_get(fields, index), "hashHex")))
  }
  js_set(summary, "fieldHashes", to_js(js_array_from(hashes)))
  js_set(
    summary,
    "frameTextures",
    to_js(js_array_length(js_get(plan, "frameTextures"))),
  )
  js_set(
    summary,
    "volumes",
    js_get(js_get(state.renderer, "features"), "scatterVolumes"),
  )
  js_set(summary, "lastError", js_get(observation, "lastError"))
  to_js(summary)
}

///|
fn profile_frames(state : AppState, frames : Int32) -> JsPromise[JsValue] {
  let count = if frames < 1 { 1 } else if frames > 120 { 120 } else { frames }
  let backend = js_string(state.renderer, "backend")
  if backend == "webgpu" {
    // WebGPU has no readback to sync on: every pass is the difference between
    // two frame prefixes that each waited for the graphics work
    let plan = call_engine(state, "renderPlan", [])
    let profiled = call_renderer(state, "profilePasses", [
      plan,
      state.render_graph,
      to_js(count),
    ])
    return js_promise_then(
      to_js(profiled),
      fn(value : JsValue) -> JsValue {
        let report = js_object_new()
        js_set(report, "backend", to_js(backend))
        js_set(report, "frames", to_js(count))
        js_set(report, "frameMs", js_get(value, "frameMs"))
        js_set(report, "passes", js_get(value, "passes"))
        js_set(report, "method", to_js("prefix"))
        to_js(report)
      },
      fn(error : JsValue) -> JsValue {
        js_throw(error)
        js_undefined()
      },
    )
  }
  renderer_do(state, "setProfile", [to_js(true)])
  ignore(call_renderer(state, "profileReport", []))
  let started = performance_now()
  for _ in 0..<count {
    render_frame(state, call_engine(state, "renderPlan", []))
  }
  let wall = (performance_now() - started) / Float::from_int(count)
  renderer_do(state, "setProfile", [to_js(false)])
  let report = js_object_new()
  js_set(report, "backend", to_js(backend))
  js_set(report, "frames", to_js(count))
  js_set(report, "frameMs", to_js(wall))
  js_set(report, "passes", call_renderer(state, "profileReport", []))
  js_set(report, "method", to_js("readback"))
  js_promise_resolve(to_js(report))
}
