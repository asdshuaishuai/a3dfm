///|
priv struct Quality {
  name : String
  scale : Float
  ssr : Bool
  ao : Bool
  bloom : Bool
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
fn quality_tier(name : String) -> Quality {
  if name == "interactive" {
    Quality::{
      name,
      scale: 0.5,
      ssr: false,
      ao: false,
      bloom: false,
      parallax: false,
      refraction: false,
      indirect: false,
      antialias: true,
      denoise: false,
      bilateral: false,
      volume_denoise: true,
      anisotropy: 1,
      volume_resolution: 0.25,
      volume_steps: 28,
    }
  } else if name == "preview" {
    Quality::{
      name,
      scale: 0.75,
      ssr: true,
      ao: false,
      bloom: true,
      parallax: true,
      refraction: true,
      indirect: true,
      antialias: true,
      denoise: true,
      bilateral: false,
      volume_denoise: true,
      anisotropy: 4,
      volume_resolution: 0.5,
      volume_steps: 40,
    }
  } else {
    Quality::{
      name: "final",
      scale: 1.0,
      ssr: true,
      ao: true,
      bloom: true,
      parallax: true,
      refraction: true,
      indirect: true,
      antialias: true,
      denoise: true,
      bilateral: true,
      volume_denoise: true,
      anisotropy: 16,
      volume_resolution: 0.5,
      volume_steps: 64,
    }
  }
}

///|
const QUALITY_SLOW_MS : Float = 40.0

///|
const QUALITY_FAST_MS : Float = 20.0

///|
const QUALITY_WINDOW : Int32 = 12

///|
// the automatic mode settles the internal resolution in sixteenths of the full one
const QUALITY_FULL : Int32 = 16

///|
const QUALITY_LOWEST : Int32 = 4

///|
const QUALITY_DOWN : Int32 = 2

///|
// the effects follow the resolution: below half the preview set, below three eighths
// the interactive set
const QUALITY_FINAL_FROM : Int32 = 8

///|
const QUALITY_PREVIEW_FROM : Int32 = 6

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
fn apply_quality(state : AppState, refresh~ : Bool = true) -> Unit {
  let tier = quality_tier(state.quality)
  let width = (768.0F * quality_scale(state) * state.frame_scale / 4.0F)
    .round()
    .to_int() *
    4
  let height = (480.0F * quality_scale(state) * state.frame_scale / 4.0F)
    .round()
    .to_int() *
    4
  ignore(call_engine(state, "frameSize", [to_js(width), to_js(height)]))
  renderer_do(state, "setQuality", [to_js(quality_config(tier))])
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
  config
}

///|
fn publish_quality(state : AppState) -> JsValue {
  let tier = quality_tier(state.quality)
  let observation = call_engine(state, "observe", [])
  let scale = quality_scale(state)
  let report = js_object_new()
  js_set(report, "tier", to_js(tier.name))
  js_set(report, "auto", to_js(state.quality_auto))
  js_set(report, "resolutionScale", to_js(scale))
  js_set(report, "level", to_js(state.quality_state.level))
  js_set(report, "frameWidth", js_get(observation, "frameWidth"))
  js_set(report, "frameHeight", js_get(observation, "frameHeight"))
  js_set(report, "ssr", to_js(tier.ssr))
  js_set(report, "ao", to_js(tier.ao))
  js_set(report, "bloom", to_js(tier.bloom))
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
  js_set(report, "frameMs", to_js(state.quality_state.frame_ms))
  js_set(report, "switches", to_js(state.quality_state.switches))
  let features : JsObject = from_js(js_get(state.renderer, "features"))
  js_set(features, "quality", to_js(report))
  let label = if state.quality_auto {
    "（按帧时间自动，内部分辨率 \{fixed2(scale)}）"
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
