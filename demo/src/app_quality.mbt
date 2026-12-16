///|
priv struct Quality {
  name : String
  scale : Float
  ssr : Bool
  ao : Bool
  bloom : Bool
  soft_shadows : Bool
  parallax : Bool
  refraction : Bool
  indirect : Bool
  antialias : Bool
  denoise : Bool
  bilateral : Bool
  volume_denoise : Bool
  anisotropy : Int32
  volume_resolution : Float
  volume_steps : Int32
}

///|
// the smallest frame the page asks for, and the largest the engine lays out
const FRAME_MIN_WIDTH : Int32 = 768

///|
const FRAME_MIN_HEIGHT : Int32 = 480

///|
const FRAME_MAX_WIDTH : Int32 = 1920

///|
const FRAME_MAX_HEIGHT : Int32 = 1080

///|
// a display's pixel ratio is followed up to here: beyond it the canvas is shown larger than
// its own pixels, which no chapter on this engine could hold
const FRAME_PIXEL_RATIO_MAX : Float = 2.0F

///|
fn quality_statement(
  name : String,
  scale : Float,
  ssr : Bool,
  ao : Bool,
  bloom : Bool,
  soft_shadows : Bool,
  parallax : Bool,
  refraction : Bool,
  indirect : Bool,
  antialias : Bool,
  denoise : Bool,
  bilateral : Bool,
  volume_denoise : Bool,
  anisotropy : Int32,
  volume_resolution : Float,
  volume_steps : Int32,
) -> Quality {
  Quality::{
    name,
    scale,
    ssr,
    ao,
    bloom,
    soft_shadows,
    parallax,
    refraction,
    indirect,
    antialias,
    denoise,
    bilateral,
    volume_denoise,
    anisotropy,
    volume_resolution,
    volume_steps,
  }
}

///|
// what an automatic level sends to the renderer: its resolution in sixteenths of the base,
// and the effects of its rung. The dearest go first — the scene probe, which is drawn again
// whenever anything moves and costs what the geometry costs rather than what the pixels
// cost, then the soft shadows — the dearest pixels of all, a blocker search behind every
// penumbra, on the top rung alone — then the reflection, then the occlusion — and the lowest
// rung keeps the edge filter and the volume's because a lower resolution needs the first
fn quality_at(level : Int32) -> Quality {
  let name = quality_tier_for_level(level)
  let scale = quality_resolution(level)
  quality_statement(
    name,
    scale,
    level >= QUALITY_REFLECTION_FROM,
    level >= QUALITY_OCCLUSION_FROM,
    level >= QUALITY_PREVIEW_FROM,
    level >= QUALITY_SOFT_FROM,
    level >= QUALITY_PREVIEW_FROM,
    level >= QUALITY_PREVIEW_FROM,
    level >= QUALITY_INDIRECT_FROM,
    true,
    level >= QUALITY_REFLECTION_FROM,
    level >= QUALITY_OCCLUSION_FROM,
    true,
    if level >= QUALITY_FINAL_FROM {
      16
    } else if level >= QUALITY_PREVIEW_FROM {
      8
    } else {
      2
    },
    if level >= QUALITY_PREVIEW_FROM {
      0.5F
    } else {
      0.25F
    },
    if level >= QUALITY_FINAL_FROM {
      64
    } else if level >= QUALITY_PREVIEW_FROM {
      48
    } else {
      28
    },
  )
}

///|
// a tier chosen by hand: a rung of the ladder at the tier's own resolution
fn quality_tier(name : String) -> Quality {
  if name == "interactive" {
    quality_rescaled(quality_at(QUALITY_LOWEST), name, 0.5F)
  } else if name == "preview" {
    quality_rescaled(quality_at(QUALITY_PREVIEW_FROM + 2), name, 0.75F)
  } else {
    quality_rescaled(quality_at(QUALITY_FULL), "final", 1.0F)
  }
}

///|
fn quality_rescaled(tier : Quality, name : String, scale : Float) -> Quality {
  quality_statement(
    name,
    scale,
    tier.ssr,
    tier.ao,
    tier.bloom,
    tier.soft_shadows,
    tier.parallax,
    tier.refraction,
    tier.indirect,
    tier.antialias,
    tier.denoise,
    tier.bilateral,
    tier.volume_denoise,
    tier.anisotropy,
    tier.volume_resolution,
    tier.volume_steps,
  )
}

///|
const QUALITY_SLOW_MS : Float = 40.0

///|
const QUALITY_FAST_MS : Float = 20.0

///|
const QUALITY_WINDOW : Int32 = 12

///|
// the automatic mode settles the internal resolution in sixteenths of the base, and never
// below its half: under that an effect goes, not the pixels. Until 2026-12-14 it went down
// to the quarter of a 768x480 frame, which stretched over the canvas was the blur the
// visitor saw
const QUALITY_FULL : Int32 = 16

///|
const QUALITY_LOWEST : Int32 = 8

///|
const QUALITY_DOWN : Int32 = 2

///|
// the scene probe from here, the soft shadows from here (the top rung alone: a step down
// is two levels, and the ash at the level below the top still read 38 of the 40 ms a slow
// window is judged by), the reflection from here, the occlusion from here; below the
// preview set every optional effect is off
const QUALITY_INDIRECT_FROM : Int32 = 15

///|
const QUALITY_SOFT_FROM : Int32 = 16

///|
const QUALITY_REFLECTION_FROM : Int32 = 13

///|
const QUALITY_OCCLUSION_FROM : Int32 = 11

///|
const QUALITY_PREVIEW_FROM : Int32 = 10

///|
// a tier is named by its level: the final set without the scene probe is still final
const QUALITY_FINAL_FROM : Int32 = 13

///|
// a level is climbed without two fast windows behind it only this slowly
const QUALITY_PROBE_AFTER : Int32 = 24

///|
priv struct QualityState {
  mut level : Int32
  mut window_ms : Float
  mut frames : Int32
  mut fast : Int32
  mut slow : Int32
  mut held : Int32
  mut probe : Bool
  mut probe_from : Int32
  mut ceiling : Int32
  mut switches : Int32
  mut frame_ms : Float
}

///|
fn quality_state_new() -> QualityState {
  QualityState::{
    level: QUALITY_FULL,
    window_ms: 0.0,
    frames: 0,
    fast: 0,
    slow: 0,
    held: 0,
    probe: false,
    probe_from: QUALITY_FULL,
    ceiling: 0,
    switches: 0,
    frame_ms: 0.0,
  }
}

///|
fn quality_reset(state : QualityState) -> Unit {
  state.level = QUALITY_FULL
  state.window_ms = 0.0
  state.frames = 0
  state.fast = 0
  state.slow = 0
  state.held = 0
  state.probe = false
  state.probe_from = QUALITY_FULL
  state.ceiling = 0
  state.frame_ms = 0.0
}

///|
fn quality_tier_for_level(level : Int32) -> String {
  if level >= QUALITY_FINAL_FROM {
    "final"
  } else if level >= QUALITY_PREVIEW_FROM {
    "preview"
  } else {
    "interactive"
  }
}

///|
fn quality_resolution(level : Int32) -> Float {
  Float::from_int(level) / Float::from_int(QUALITY_FULL)
}

///|
// one level up: the next window says whether it holds
fn quality_up(state : QualityState) -> Unit {
  state.probe_from = state.level
  state.level += 1
  state.held = 0
  state.fast = 0
  state.probe = true
}

///|
// turning an effect off is the louder change: a tier is only left on the second
// slow window in a row
fn quality_down(state : QualityState) -> Unit {
  let target = if state.level - QUALITY_DOWN > QUALITY_LOWEST {
    state.level - QUALITY_DOWN
  } else {
    QUALITY_LOWEST
  }
  if quality_tier_for_level(target) != quality_tier_for_level(state.level) &&
    state.slow < 2 {
    return
  }
  state.level = target
  state.held = 0
}

///|
// the level up was too much: back at once, and above it only at the slow cadence
fn quality_back(state : QualityState) -> Unit {
  state.level = state.probe_from
  state.ceiling = state.level
  state.held = 0
}

///|
// one shown frame. The window closes every QUALITY_WINDOW frames and is judged by
// its mean interval, so a stall is not averaged into the frames after it. The
// controller settles on the highest level whose window is not slow: a slow window
// lowers the level at once, a fast one raises it after two in a row, and a level
// nothing changes is raised anyway after QUALITY_PROBE_AFTER quiet windows, which
// is how a resolution lost to a burst or to a slower view comes back
fn quality_step(state : QualityState, raw : Float) -> Bool {
  let frame = if raw > 120.0F {
    120.0F
  } else if raw < 1.0F {
    1.0F
  } else {
    raw
  }
  state.window_ms = state.window_ms + frame
  state.frames += 1
  if state.frames < QUALITY_WINDOW {
    return false
  }
  let mean = state.window_ms / Float::from_int(QUALITY_WINDOW)
  state.frame_ms = mean
  state.window_ms = 0.0
  state.frames = 0
  let before = state.level
  let tier_before = quality_tier_for_level(state.level)
  let probed = state.probe
  state.probe = false
  state.held += 1
  if mean > QUALITY_SLOW_MS {
    state.fast = 0
    if probed {
      quality_back(state)
      state.slow = 0
    } else {
      state.slow += 1
      quality_down(state)
    }
  } else if mean < QUALITY_FAST_MS {
    state.slow = 0
    state.fast += 1
    let limit = if state.ceiling > 0 { state.ceiling } else { QUALITY_FULL }
    if state.fast >= 2 && state.level < limit {
      quality_up(state)
    } else if state.held >= QUALITY_PROBE_AFTER && state.level < QUALITY_FULL {
      quality_up(state)
    }
  } else {
    state.fast = 0
    state.slow = 0
    if state.held >= QUALITY_PROBE_AFTER && state.level < QUALITY_FULL {
      quality_up(state)
    }
  }
  if quality_tier_for_level(state.level) != tier_before {
    state.switches += 1
  }
  before != state.level
}

///|
// the internal resolution of the frame: the tier's own when the tier is chosen by
// hand, the settled level when it follows the frame time
fn quality_scale(state : AppState) -> Float {
  if state.quality_auto {
    quality_resolution(state.quality_state.level)
  } else {
    quality_tier(state.quality).scale
  }
}

///|
// the whole statement of the moment: a rung of the ladder when the level follows the
// frame time, the tier chosen by hand otherwise
fn quality_current(state : AppState) -> Quality {
  if state.quality_auto {
    quality_at(state.quality_state.level)
  } else {
    quality_tier(state.quality)
  }
}

///|
fn frame_four(value : Float) -> Int32 {
  (value / 4.0F).floor().to_int() * 4
}

///|
// the canvas in its own pixels, in whole fours
fn canvas_pixels(canvas : JsObject) -> (Int32, Int32) {
  let size = canvas_client_size(canvas)
  let ratio = window_device_pixel_ratio()
  let ratio = if ratio > FRAME_PIXEL_RATIO_MAX {
    FRAME_PIXEL_RATIO_MAX
  } else if ratio < 1.0F {
    1.0F
  } else {
    ratio
  }
  (
    frame_four(js_float(to_js(size), "width") * ratio),
    frame_four(js_float(to_js(size), "height") * ratio),
  )
}

///|
// never over what the engine lays out: a larger canvas keeps its shape at the largest frame
fn frame_clamp(size : (Int32, Int32)) -> (Int32, Int32) {
  let width = Float::from_int(size.0)
  let height = Float::from_int(size.1)
  let mut fit = 1.0F
  if width > Float::from_int(FRAME_MAX_WIDTH) {
    fit = Float::from_int(FRAME_MAX_WIDTH) / width
  }
  if height * fit > Float::from_int(FRAME_MAX_HEIGHT) {
    fit = Float::from_int(FRAME_MAX_HEIGHT) / height
  }
  (frame_four(width * fit), frame_four(height * fit))
}

///|
// the base the internal resolution is taken from. A pinned size (the tools, or the address's
// frame=) and a chapter that asks for a frame scale are the 768x480 frame scaled, as the page
// always drew them: that scale is a supersampling, not a display size. Otherwise the base is
// the canvas at its own pixels, and never under 768x480
fn frame_base_for(
  pinned : (Int32, Int32),
  client : (Int32, Int32),
  frame_scale : Float,
) -> (Int32, Int32) {
  let is_pinned = pinned.0 > 0 && pinned.1 > 0
  if is_pinned || frame_scale != 1.0F {
    let asked = if is_pinned {
      pinned
    } else {
      (FRAME_MIN_WIDTH, FRAME_MIN_HEIGHT)
    }
    return frame_clamp(
      (
        (Float::from_int(asked.0) * frame_scale / 4.0F).round().to_int() * 4,
        (Float::from_int(asked.1) * frame_scale / 4.0F).round().to_int() * 4,
      ),
    )
  }
  let width = if client.0 > FRAME_MIN_WIDTH {
    client.0
  } else {
    FRAME_MIN_WIDTH
  }
  let height = if client.1 > FRAME_MIN_HEIGHT {
    client.1
  } else {
    FRAME_MIN_HEIGHT
  }
  frame_clamp(
    (frame_four(Float::from_int(width)), frame_four(Float::from_int(height))),
  )
}

///|
fn frame_base(state : AppState) -> (Int32, Int32) {
  frame_base_for(
    (state.frame_pin_width, state.frame_pin_height),
    canvas_pixels(state.canvas),
    state.frame_scale,
  )
}

///|
// a tier that shades under the base size shows the base size: the declared history
// rebuilds the frame there (next-version design §17.49). The final tier shades what
// it shows and keeps the path every frame took before
fn quality_temporal(tier : Quality) -> Bool {
  tier.scale < 1.0F
}

///|
fn apply_quality(state : AppState, refresh~ : Bool = true) -> Unit {
  let base = frame_base(state)
  state.frame_base_width = base.0
  state.frame_base_height = base.1
  let scale = quality_scale(state)
  let width = (Float::from_int(base.0) * scale / 4.0F).round().to_int() * 4
  let height = (Float::from_int(base.1) * scale / 4.0F).round().to_int() * 4
  let width = if width < 64 { 64 } else { width }
  let height = if height < 64 { 64 } else { height }
  ignore(call_engine(state, "frameSize", [to_js(width), to_js(height)]))
  // the size the frame is shown at: the base size where the history rebuilds the
  // frame, and otherwise none, which is the shaded size
  let shown = if quality_temporal(quality_current(state)) {
    (base.0, base.1)
  } else {
    (0, 0)
  }
  renderer_do(state, "setOutputSize", [to_js(shown.0), to_js(shown.1)])
  let config = quality_config(quality_current(state))
  // the probe's round is the chapter's choice, and a statement is whole: it is named every time
  js_set(config, "sceneIndirectStride", to_js(state.indirect_stride))
  renderer_do(state, "setQuality", [to_js(config)])
  ignore(publish_quality(state))
  if refresh && !state.playing {
    render_frame(state, call_engine(state, "renderPlan", []))
  }
}

///|
// the whole statement a tier sends to the renderer: the effect switches, every opt-in
// lever, and the filtering and volume settings. The edge filter and the volume's filter
// are in every tier (a lower resolution needs the first more, and the second costs
// little there), the reflection's filter comes with the reflection, and the occlusion's
// with the occlusion, which the final tier alone draws
fn quality_config(tier : Quality) -> JsObject {
  let config = js_object_new()
  js_set(config, "ssr", to_js(tier.ssr))
  js_set(config, "ao", to_js(tier.ao))
  js_set(config, "bloom", to_js(tier.bloom))
  js_set(config, "softShadows", to_js(tier.soft_shadows))
  js_set(config, "parallaxOcclusion", to_js(tier.parallax))
  js_set(config, "refraction", to_js(tier.refraction))
  js_set(config, "sceneIndirect", to_js(tier.indirect))
  js_set(config, "antialias", to_js(tier.antialias))
  js_set(config, "ssrDenoise", to_js(tier.denoise))
  js_set(config, "aoBilateral", to_js(tier.bilateral))
  js_set(config, "volumeDenoise", to_js(tier.volume_denoise))
  js_set(config, "anisotropy", to_js(tier.anisotropy))
  js_set(config, "volumeResolution", to_js(tier.volume_resolution))
  js_set(config, "volumeSteps", to_js(tier.volume_steps))
  js_set(config, "temporalUp", to_js(quality_temporal(tier)))
  config
}

///|
fn publish_quality(state : AppState) -> JsValue {
  let tier = quality_current(state)
  let observation = call_engine(state, "observe", [])
  let scale = quality_scale(state)
  let report = js_object_new()
  js_set(report, "tier", to_js(tier.name))
  js_set(report, "auto", to_js(state.quality_auto))
  js_set(report, "resolutionScale", to_js(scale))
  js_set(report, "level", to_js(state.quality_state.level))
  js_set(report, "sceneIndirectStride", to_js(state.indirect_stride))
  js_set(report, "frameWidth", js_get(observation, "frameWidth"))
  js_set(report, "frameHeight", js_get(observation, "frameHeight"))
  js_set(report, "baseWidth", to_js(state.frame_base_width))
  js_set(report, "baseHeight", to_js(state.frame_base_height))
  js_set(
    report,
    "framePinned",
    to_js(state.frame_pin_width > 0 && state.frame_pin_height > 0),
  )
  js_set(report, "ssr", to_js(tier.ssr))
  js_set(report, "ao", to_js(tier.ao))
  js_set(report, "bloom", to_js(tier.bloom))
  js_set(report, "softShadows", to_js(tier.soft_shadows))
  js_set(report, "parallaxOcclusion", to_js(tier.parallax))
  js_set(report, "refraction", to_js(tier.refraction))
  js_set(report, "sceneIndirect", to_js(tier.indirect))
  js_set(report, "antialias", to_js(tier.antialias))
  js_set(report, "ssrDenoise", to_js(tier.denoise))
  js_set(report, "aoBilateral", to_js(tier.bilateral))
  js_set(report, "volumeDenoise", to_js(tier.volume_denoise))
  let features : JsObject = from_js(js_get(state.renderer, "features"))
  js_set(report, "anisotropy", js_get(to_js(features), "anisotropy"))
  js_set(
    report,
    "volumeResolution",
    js_get(to_js(features), "volumeResolution"),
  )
  js_set(report, "volumeSteps", js_get(to_js(features), "volumeSteps"))
  // the declared history: whether this tier rebuilds the frame from the frames before
  // it, and how many of them the frame shown keeps behind it
  js_set(report, "temporalUp", to_js(quality_temporal(tier)))
  js_set(report, "historyFrames", call_renderer(state, "historyFrames", []))
  js_set(report, "frameMs", to_js(state.quality_state.frame_ms))
  js_set(report, "switches", to_js(state.quality_state.switches))
  let features : JsObject = from_js(js_get(state.renderer, "features"))
  js_set(features, "quality", to_js(report))
  // what the lower rungs gain: a frame shaded under the base size is rebuilt from
  // the frames before it, so it shows no stair edge and no shimmer
  let history = if quality_temporal(tier) { "，时间升采样" } else { "" }
  let label = if state.quality_auto {
    "（按帧时间自动，内部分辨率 \{fixed2(scale)}，\{state.frame_base_width}×\{state.frame_base_height} 的\{history}）"
  } else {
    "（手动）"
  }
  let ms = if state.quality_state.frame_ms > 0.0F {
    "，帧时间 \{fixed2(state.quality_state.frame_ms)} ms"
  } else {
    ""
  }
  dom_set_text(state.quality_text, "质量档 \{tier.name}\{label}\{ms}")
  to_js(report)
}

///|
fn set_quality(state : AppState, request : JsValue) -> JsValue {
  let name = js_string_or(request, "final")
  state.quality_pinned = true
  state.quality_auto = name == "auto"
  state.quality = "final"
  quality_reset(state.quality_state)
  if !state.quality_auto {
    state.quality = quality_tier(name).name
  }
  state.quality_stamp = 0.0
  apply_quality(state)
  publish_quality(state)
}

///|
fn scene_quality_default(state : AppState, auto : Bool) -> Unit {
  if state.quality_pinned {
    return
  }
  state.quality_auto = auto
  state.quality = "final"
  quality_reset(state.quality_state)
  state.quality_stamp = 0.0
}

///|
fn cycle_quality(state : AppState) -> JsValue {
  let next = if state.quality_auto {
    "final"
  } else if state.quality == "final" {
    "preview"
  } else if state.quality == "preview" {
    "interactive"
  } else {
    "auto"
  }
  set_quality(state, to_js(next))
}

///|
fn quality_frame(state : AppState) -> Unit {
  let now = performance_now()
  let stamp = state.quality_stamp
  state.quality_stamp = now
  if !state.quality_auto || stamp <= 0.0F {
    return
  }
  if quality_step(state.quality_state, now - stamp) {
    state.quality = quality_tier_for_level(state.quality_state.level)
    apply_quality(state)
  }
}

///|
fn quality_report(state : QualityState) -> JsObject {
  let report = js_object_new()
  js_set(report, "tier", to_js(quality_tier_for_level(state.level)))
  js_set(report, "level", to_js(state.level))
  js_set(report, "resolution", to_js(quality_resolution(state.level)))
  js_set(report, "frameMs", to_js(state.frame_ms))
  js_set(report, "switches", to_js(state.switches))
  js_set(report, "ceiling", to_js(state.ceiling))
  report
}

///|
// the controller over recorded frame intervals; the third argument starts it at a
// level other than the top
#export_name("simulate_quality_auto")
pub fn simulate_quality_auto(
  initial : String,
  samples : JsValue,
  level : JsValue,
) -> JsObject {
  let state = quality_state_new()
  if !js_is_undefined(level) {
    state.level = js_int_or(level, QUALITY_FULL)
  }
  ignore(initial)
  for value in js_numbers(samples) {
    ignore(quality_step(state, value))
  }
  quality_report(state)
}

///|
// what a tier sends to the renderer, for a test to read: an unknown name is the final tier
#export_name("quality_tier_config")
pub fn quality_tier_config(name : String) -> JsObject {
  quality_config(quality_tier(name))
}

///|
// the internal resolution a tier shades at: a tool lays a frame out the way the page does
#export_name("quality_tier_resolution")
pub fn quality_tier_resolution(name : String) -> Float {
  quality_tier(name).scale
}

///|
// the controller in the loop with a frame-time model: the model is called with the
// current level and returns the next frame's milliseconds, or nothing to stop
#export_name("simulate_quality_model")
pub fn simulate_quality_model(level : Int32, model : JsValue) -> JsObject {
  let state = quality_state_new()
  state.level = level
  for _ in 0..<4000 {
    let frame = js_apply(
      model,
      js_undefined(),
      js_array_from([to_js(state.level)]),
    )
    if js_is_undefined(frame) || js_is_null(frame) {
      break
    }
    let milliseconds = js_float_or(frame, -1.0F)
    if milliseconds < 0.0F {
      break
    }
    ignore(quality_step(state, milliseconds))
  }
  quality_report(state)
}

///|
// the window changed its size: the base follows the canvas again when that moved it
fn follow_window_resize(state : AppState) -> Unit {
  if state.frame_pin_width > 0 || state.frame_pin_height > 0 {
    return
  }
  if js_is_null(state.renderer) || js_is_undefined(state.renderer) {
    return
  }
  let base = frame_base(state)
  if base.0 != state.frame_base_width || base.1 != state.frame_base_height {
    apply_quality(state)
  }
}

///|
// pin the base the internal resolution is taken from, in whole fours and no larger than the
// engine lays out; nothing (a zero) lets it follow the canvas again
fn pin_frame_base(state : AppState, width : Int32, height : Int32) -> JsValue {
  if width > 0 && height > 0 {
    let pinned = frame_clamp(
      (
        maximum(64, frame_four(Float::from_int(width))),
        maximum(64, frame_four(Float::from_int(height))),
      ),
    )
    state.frame_pin_width = pinned.0
    state.frame_pin_height = pinned.1
  } else {
    state.frame_pin_width = 0
    state.frame_pin_height = 0
  }
  if !js_is_null(state.renderer) && !js_is_undefined(state.renderer) {
    apply_quality(state)
  }
  publish_quality(state)
}

///|
fn maximum(low : Int32, value : Int32) -> Int32 {
  if value < low {
    low
  } else {
    value
  }
}

///|
// the base the internal resolution would be taken from, for a test to read
#export_name("frame_base_for")
pub fn frame_base_js(
  pinned_width : Int32,
  pinned_height : Int32,
  client_width : Int32,
  client_height : Int32,
  frame_scale : Float,
) -> JsObject {
  let base = frame_base_for(
    (pinned_width, pinned_height),
    (client_width, client_height),
    frame_scale,
  )
  let report = js_object_new()
  js_set(report, "width", to_js(base.0))
  js_set(report, "height", to_js(base.1))
  report
}

///|
// what an automatic level sends to the renderer, with its tier and its resolution, for a test
#export_name("quality_level_config")
pub fn quality_level_config(level : Int32) -> JsObject {
  let report = quality_config(quality_at(level))
  js_set(report, "scale", to_js(quality_resolution(level)))
  js_set(report, "tier", to_js(quality_tier_for_level(level)))
  report
}
