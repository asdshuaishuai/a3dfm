///|
// How many frames a WebGPU renderer has to deliver each time it is looked at: the first ones
// after it is installed, and the first ones after a chapter is switched to (a chapter's
// pipelines are made when it is first drawn).
let guard_frames : Int32 = 3

///|
// how many times a renderer that delivered its first frames may fail validation before it is
// replaced all the same
let uncaptured_limit : Int32 = 3

///|
fn on_webgpu(state : AppState) -> Bool {
  !js_is_null(state.renderer) &&
  !js_is_undefined(state.renderer) &&
  js_string(state.renderer, "backend") == "webgpu"
}

///|
fn guard_armed(state : AppState) -> Bool {
  on_webgpu(state) && state.guard_left > 0 && !state.guard_failed
}

///|
// the next frames of the WebGPU renderer are looked at
fn guard_arm(state : AppState) -> Unit {
  if on_webgpu(state) && !state.guard_failed {
    state.guard_left = guard_frames
    // only what the device reports from here on is held against these frames; an error from
    // before was counted and shown in the status, and three of those have their own way down
    state.guard_uncaptured = 0
  }
}

///|
// a renderer is installed: the counters start again, a WebGPU one is looked at from here and
// what its device reports on its own is heard
fn guard_install(state : AppState) -> Unit {
  state.guard_left = 0
  state.guard_failed = false
  state.uncaptured = 0
  state.uncaptured_first = ""
  state.guard_uncaptured = 0
  if on_webgpu(state) {
    guard_arm(state)
    let device = js_get(state.renderer, "device")
    dom_on(from_js(device), "uncapturederror", fn(event : JsValue) -> Unit {
      uncaptured_error(state, device, event)
    })
  }
}

///|
fn call_device(
  state : AppState,
  name : String,
  arguments : Array[JsValue],
) -> JsValue {
  let device = js_get(state.renderer, "device")
  js_apply(js_get(device, name), device, js_array_from(arguments))
}

///|
// the scope around a looked-at frame is closed and read: an error in it is that frame not
// delivered
fn guard_close(state : AppState) -> Unit {
  state.guard_left -= 1
  let device = js_get(state.renderer, "device")
  let verdict = call_device(state, "popErrorScope", [])
  ignore(
    js_promise_then(
      to_js(verdict),
      fn(error : JsValue) -> JsValue {
        guard_verdict(state, device, error)
        js_undefined()
      },
      // a scope the device will not close is the device's own loss, which has its way down
      fn(_ : JsValue) -> JsValue { js_undefined() },
    ),
  )
}

///|
fn guard_verdict(state : AppState, device : JsValue, error : JsValue) -> Unit {
  if state.guard_failed ||
    state.recovering ||
    !js_same_object(device, js_get(state.renderer, "device")) {
    return
  }
  let refused = !js_is_null(error) && !js_is_undefined(error)
  if refused || state.guard_uncaptured > 0 {
    let said = if refused {
      js_string(error, "message")
    } else {
      state.uncaptured_first
    }
    let said = if said == "" { "设备没有说明原因" } else { said }
    // the console gets what the device said in full; the status line gets its first line
    console_error(js_error(said))
    state.webgpu_error = js_error(
      "第一帧没有交出来，设备拒绝了它：\{first_line(said)}",
    )
    leave_webgpu(state)
  }
}

///|
// what the device reports on its own: counted and said in the status. While the frames are
// looked at, the frame's own verdict decides; past the limit the WebGPU renderer goes for it
fn uncaptured_error(
  state : AppState,
  device : JsValue,
  event : JsValue,
) -> Unit {
  if state.guard_failed ||
    state.recovering ||
    !js_same_object(device, js_get(state.renderer, "device")) {
    return
  }
  state.uncaptured += 1
  let message = js_string(js_get(event, "error"), "message")
  // while the frames are looked at, the frame's own verdict decides, and it says the first
  // error of that time
  if state.guard_left > 0 {
    if state.guard_uncaptured == 0 {
      state.uncaptured_first = message
    }
    state.guard_uncaptured += 1
    return
  }
  if state.uncaptured_first == "" {
    state.uncaptured_first = message
  }
  let brief = first_line(message)
  if state.uncaptured >= uncaptured_limit {
    state.webgpu_error = js_error(
      "交得出第一帧之后校验错误 \{state.uncaptured} 次，最近一次：\{brief}",
    )
    leave_webgpu(state)
  } else {
    dom_set_text(
      state.adapter_text,
      adapter_description(state.renderer) +
      " · WebGPU 校验错误 \{state.uncaptured} 次：\{brief}",
    )
  }
}

///|
// the WebGPU renderer goes, the WebGL2 one takes its place with the reason in the status, and
// the frame that was not delivered is drawn again
fn leave_webgpu(state : AppState) -> Unit {
  state.guard_failed = true
  console_error(state.webgpu_error)
  fallback_to_webgl2(state)
  render_frame(state, call_engine(state, "renderPlan", []))
}

///|
fn first_line(text : String) -> String {
  let line = StringBuilder()
  for char in text {
    if char == '\n' {
      break
    }
    line.write_char(char)
  }
  line.to_string()
}
