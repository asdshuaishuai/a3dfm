///|
fn current_tick(state : AppState) -> Int32 {
  js_int(call_engine(state, "observe", []), "tick")
}

///|
fn sync_timeline_ui(state : AppState, tick : Int32) -> Unit {
  let max_tick = if state.play_length > 1 { state.play_length } else { 0 }
  let bar_value = if max_tick > 0 { tick % max_tick } else { 0 }
  dom_set_text(state.tick_text, tick.to_string())
  dom_set_value(state.scrubber, bar_value.to_string())
  dom_set_text(
    state.tick_readout,
    if max_tick > 0 {
      "Tick \{tick} · 循环"
    } else {
      "静态场景"
    },
  )
}

///|
fn show_tick(state : AppState, tick : Int32) -> JsValue {
  if state.pool is Some(pool) {
    pool_update(state, pool, tick)
  }
  warm_to(state, tick)
  let plan = call_engine(state, "renderAt", [to_js(tick)])
  render_frame(state, plan)
  state.shown_tick = tick
  sync_timeline_ui(state, tick)
  plan
}

///|
// a jump in state time (colliding particles, a field that carries) that one call
// may not afford is warmed in slices first: each steps what the budget allows,
// until the tick is reached or about 400 ms have gone into it, and then renderAt
// says so as it would have. A scene that is not state time is back at once
fn warm_to(state : AppState, tick : Int32) -> Unit {
  let started = performance_now()
  for _ in 0..<4096 {
    let warmed = call_engine(state, "warmSimulation", [to_js(tick)])
    if js_bool(warmed, "done") || js_int(warmed, "code") != 0 {
      return
    }
    if performance_now() - started > 400.0F {
      return
    }
  }
}

///|
// two frames may be on the GPU at once: a third would only queue, and a queue the
// GPU cannot drain blocks the page for its whole length at once
fn frame_pending(state : AppState) -> Bool {
  let pending = js_get(state.renderer, "framePending")
  if js_is_undefined(pending) {
    false
  } else {
    js_is_true(js_apply(pending, state.renderer, js_array_new()))
  }
}

///|
fn playback_frame(state : AppState) -> Unit {
  if !state.playing {
    return
  }
  if frame_pending(state) {
    request_frame(fn() -> Unit { playback_frame(state) })
    return
  }
  let elapsed = performance_now() - state.play_started
  let step = (elapsed / 1000.0F * Float::from_int(@core.TICK_RATE)).to_int()
  let tick = (state.play_from + step) % 5_184_000
  if tick != state.shown_tick {
    ignore(show_tick(state, tick))
    quality_frame(state)
  }
  if state.playing {
    request_frame(fn() -> Unit { playback_frame(state) })
  }
}

///|
fn stop_playback(state : AppState) -> Unit {
  if !state.playing {
    return
  }
  state.playing = false
  dom_set_text(state.play_button, "播放")
  update_ui(state, call_engine(state, "observe", []))
}

///|
fn start_playback(state : AppState) -> Unit {
  if state.play_length <= 1 {
    return
  }
  state.play_from = current_tick(state)
  state.shown_tick = -1
  state.play_started = performance_now()
  state.quality_stamp = 0.0
  state.playing = true
  dom_set_text(state.play_button, "暂停")
  request_frame(fn() -> Unit { playback_frame(state) })
}

///|
fn toggle_playback(state : AppState) -> Bool {
  if state.playing {
    stop_playback(state)
  } else {
    start_playback(state)
  }
  state.playing
}

///|
fn seek(state : AppState, tick : Int32) -> JsValue {
  stop_playback(state)
  let plan = show_tick(state, tick)
  update_ui(state, call_engine(state, "observe", []))
  plan
}

///|
fn contact_sheet(state : AppState, count : Int32, step : Int32) -> JsValue {
  stop_playback(state)
  sheet_clear(state.sheet)
  let frames : Array[JsValue] = []
  for index in 0..<count {
    let tick = index * step
    let plan = show_tick(state, tick)
    let entry = js_object_new()
    js_set(entry, "tick", to_js(tick))
    js_set(entry, "snapshotHash", js_get(plan, "snapshotHashHex"))
    js_set(entry, "planHash", js_get(plan, "hashHex"))
    js_set(entry, "draws", js_get(plan, "entityCount"))
    frames.push(to_js(entry))
    sheet_show(
      state.sheet,
      canvas_data_url(state.canvas),
      "t=\{tick} · \{js_string(plan, "snapshotHashHex")}",
    )
  }
  let report = js_object_new()
  js_set(report, "frames", to_js(js_array_from(frames)))
  dom_set_text(state.time_text, json_stringify(to_js(report)))
  to_js(report)
}

///|
fn render_page_still(state : AppState, config : JsValue) -> JsPromise[JsValue] {
  stop_playback(state)
  let meta = find_scene(state.current_scene)
  let settings = if js_is_undefined(config) || js_is_null(config) {
    let obj = js_object_new()
    js_set(obj, "samples", to_js(meta.still_samples))
    js_set(obj, "aperture", to_js(meta.still_aperture))
    js_set(obj, "focus", to_js(meta.still_focus))
    obj
  } else {
    config_object(config)
  }
  let samples = js_int_or(
    js_get(to_js(settings), "samples"),
    meta.still_samples,
  )
  let started = performance_now()
  dom_set_text(state.still_status, "渲染 \{samples} spp…")
  dom_set_text(state.render_state, "静帧累积 \{samples} 样本…")
  let observation = call_engine(state, "still", [to_js(settings)])
  let finished = call_renderer(state, "finish", [])
  js_promise_then(
    to_js(finished),
    fn(_ : JsValue) -> JsValue {
      let elapsed = performance_now() - started
      let code = js_int(observation, "lastError")
      if code == 0 {
        dom_set_text(
          state.still_status,
          "\{samples} spp · \{fixed2(elapsed)} ms",
        )
        dom_set_text(state.render_state, "静帧完成 · \{samples} spp")
      } else {
        dom_set_text(state.still_status, "参数被拒绝 (\{code})")
        dom_set_text(state.render_state, "静帧参数越界")
      }
      observation
    },
    fn(error : JsValue) -> JsValue {
      dom_set_text(state.still_status, "静帧失败")
      js_throw(error)
      js_undefined()
    },
  )
}

///|
fn profile_frames(state : AppState, frames : Int32) -> JsPromise[JsValue] {
  let count = if frames < 1 { 1 } else if frames > 120 { 120 } else { frames }
  let backend = js_string(state.renderer, "backend")
  if backend == "webgpu" {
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
  let totals = js_object_new()
  let counts = js_object_new()
  let names : Array[String] = []
  let started = performance_now()
  for _ in 0..<count {
    let plan = call_engine(state, "renderPlan", [])
    render_frame(state, plan)
    let marks = call_renderer(state, "profileReport", [])
    for index in 0..<js_array_length(marks) {
      let mark = js_array_get(marks, index)
      let name = js_string(mark, "name")
      let ms = js_float(mark, "ms")
      let seen = js_get(to_js(totals), name)
      if js_is_undefined(seen) || js_is_null(seen) {
        names.push(name)
        js_set(totals, name, to_js(ms))
        js_set(counts, name, to_js(1))
      } else {
        js_set(totals, name, to_js(js_float(to_js(totals), name) + ms))
        js_set(counts, name, to_js(js_int(to_js(counts), name) + 1))
      }
    }
  }
  let elapsed = performance_now() - started
  renderer_do(state, "setProfile", [to_js(false)])
  let passes : Array[JsValue] = []
  for name in names {
    let entry = js_object_new()
    js_set(entry, "name", to_js(name))
    let total = js_float(to_js(totals), name)
    let hits = js_int(to_js(counts), name)
    js_set(entry, "ms", to_js(total / Float::from_int(hits)))
    passes.push(to_js(entry))
  }
  let report = js_object_new()
  js_set(report, "backend", to_js(backend))
  js_set(report, "frames", to_js(count))
  js_set(report, "frameMs", to_js(elapsed / Float::from_int(count)))
  js_set(report, "passes", to_js(js_array_from(passes)))
  js_set(report, "method", to_js("readback"))
  js_promise_resolve(to_js(report))
}
