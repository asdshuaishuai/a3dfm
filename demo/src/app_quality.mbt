///|
priv struct Quality {
  name : String
  scale : Float
  ssr : Bool
  ao : Bool
  bloom : Bool
  anisotropy : Int32
  volume_resolution : Float
  volume_steps : Int32
}

///|
fn quality_tiers() -> Array[String] {
  ["interactive", "preview", "final"]
}

///|
const QUALITY_SLOW_MS : Float = 40.0

///|
const QUALITY_FAST_MS : Float = 20.0

///|
const QUALITY_WINDOW : Int32 = 12

///|
fn quality_tier(name : String) -> Quality {
  if name == "interactive" {
    Quality::{
      name,
      scale: 0.5,
      ssr: false,
      ao: false,
      bloom: false,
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
      anisotropy: 16,
      volume_resolution: 0.5,
      volume_steps: 64,
    }
  }
}

///|
fn quality_index(name : String) -> Int32 {
  let mut index = 0
  for slot in 0..<quality_tiers().length() {
    if quality_tiers()[slot] == name {
      index = slot
    }
  }
  index
}

///|
fn apply_quality(state : AppState, refresh~ : Bool = true) -> Unit {
  let tier = quality_tier(state.quality)
  let width = (768.0F * tier.scale * state.frame_scale / 4.0F).round().to_int() *
    4
  let height = (480.0F * tier.scale * state.frame_scale / 4.0F).round().to_int() *
    4
  ignore(call_engine(state, "frameSize", [to_js(width), to_js(height)]))
  let config = js_object_new()
  js_set(config, "ssr", to_js(tier.ssr))
  js_set(config, "ao", to_js(tier.ao))
  js_set(config, "bloom", to_js(tier.bloom))
  js_set(config, "anisotropy", to_js(tier.anisotropy))
  js_set(config, "volumeResolution", to_js(tier.volume_resolution))
  js_set(config, "volumeSteps", to_js(tier.volume_steps))
  renderer_do(state, "setQuality", [to_js(config)])
  ignore(publish_quality(state))
  if refresh && !state.playing {
    render_frame(state, call_engine(state, "renderPlan", []))
  }
}

///|
fn publish_quality(state : AppState) -> JsValue {
  let tier = quality_tier(state.quality)
  let observation = call_engine(state, "observe", [])
  let report = js_object_new()
  js_set(report, "tier", to_js(tier.name))
  js_set(report, "auto", to_js(state.quality_auto))
  js_set(report, "resolutionScale", to_js(tier.scale))
  js_set(report, "frameWidth", js_get(observation, "frameWidth"))
  js_set(report, "frameHeight", js_get(observation, "frameHeight"))
  js_set(report, "ssr", to_js(tier.ssr))
  js_set(report, "ao", to_js(tier.ao))
  js_set(report, "bloom", to_js(tier.bloom))
  let features : JsObject = from_js(js_get(state.renderer, "features"))
  js_set(report, "anisotropy", js_get(to_js(features), "anisotropy"))
  js_set(
    report,
    "volumeResolution",
    js_get(to_js(features), "volumeResolution"),
  )
  js_set(report, "volumeSteps", js_get(to_js(features), "volumeSteps"))
  js_set(report, "frameMs", to_js(state.quality_frame_ms))
  js_set(report, "switches", to_js(state.quality_switches))
  let features : JsObject = from_js(js_get(state.renderer, "features"))
  js_set(features, "quality", to_js(report))
  let label = if state.quality_auto {
    "（按帧时间自动）"
  } else {
    "（手动）"
  }
  let ms = if state.quality_frame_ms > 0.0F {
    "，帧时间 \{fixed2(state.quality_frame_ms)} ms"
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
  if name == "auto" {
    state.quality_auto = true
    state.quality_frame_ms = 0.0
    state.quality_fast = 0
    state.quality_slow = 0
  } else {
    state.quality_auto = false
    state.quality = quality_tier(name).name
    state.quality_slow = 0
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
  state.quality_frame_ms = 0.0
  state.quality_fast = 0
  state.quality_slow = 0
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
priv struct QualityStep {
  tier : String
  frame_ms : Float
  frames : Int32
  fast : Int32
  slow : Int32
  switches : Int32
  changed : Bool
}

///|
fn quality_step(
  tier : String,
  frame_ms : Float,
  frames : Int32,
  fast : Int32,
  slow : Int32,
  switches : Int32,
  raw : Float,
) -> QualityStep {
  let frame = if raw > 120.0F { 120.0F } else { raw }
  let smoothed = if frame_ms <= 0.0F {
    frame
  } else {
    frame_ms * 0.75 + frame * 0.25
  }
  let next_frames = frames + 1
  if next_frames < QUALITY_WINDOW {
    return QualityStep::{
      tier,
      frame_ms: smoothed,
      frames: next_frames,
      fast,
      slow,
      switches,
      changed: false,
    }
  }
  let index = quality_index(tier)
  if smoothed > QUALITY_SLOW_MS && index > 0 {
    let next_slow = slow + 1
    if next_slow >= 2 {
      QualityStep::{
        tier: quality_tiers()[index - 1],
        frame_ms: smoothed,
        frames: 0,
        fast: 0,
        slow: 0,
        switches: switches + 1,
        changed: true,
      }
    } else {
      QualityStep::{
        tier,
        frame_ms: smoothed,
        frames: 0,
        fast: 0,
        slow: next_slow,
        switches,
        changed: false,
      }
    }
  } else if smoothed < QUALITY_FAST_MS && index < 2 {
    let next_fast = fast + 1
    if next_fast >= 4 {
      QualityStep::{
        tier: quality_tiers()[index + 1],
        frame_ms: smoothed,
        frames: 0,
        fast: 0,
        slow: 0,
        switches: switches + 1,
        changed: true,
      }
    } else {
      QualityStep::{
        tier,
        frame_ms: smoothed,
        frames: 0,
        fast: next_fast,
        slow: 0,
        switches,
        changed: false,
      }
    }
  } else {
    QualityStep::{
      tier,
      frame_ms: smoothed,
      frames: 0,
      fast: 0,
      slow: 0,
      switches,
      changed: false,
    }
  }
}

///|
fn quality_frame(state : AppState) -> Unit {
  let now = performance_now()
  let stamp = state.quality_stamp
  state.quality_stamp = now
  if !state.quality_auto || stamp <= 0.0F {
    return
  }
  let step = quality_step(
    state.quality,
    state.quality_frame_ms,
    state.quality_frames,
    state.quality_fast,
    state.quality_slow,
    state.quality_switches,
    now - stamp,
  )
  state.quality = step.tier
  state.quality_frame_ms = step.frame_ms
  state.quality_frames = step.frames
  state.quality_fast = step.fast
  state.quality_slow = step.slow
  state.quality_switches = step.switches
  if step.changed {
    apply_quality(state)
  }
}

///|
#export_name("simulate_quality_auto")
pub fn simulate_quality_auto(initial : String, samples : JsValue) -> JsObject {
  let mut tier = quality_tier(initial).name
  let mut frame_ms = 0.0F
  let mut frames = 0
  let mut fast = 0
  let mut slow = 0
  let mut switches = 0
  let values = js_numbers(samples)
  for value in values {
    let step = quality_step(tier, frame_ms, frames, fast, slow, switches, value)
    tier = step.tier
    frame_ms = step.frame_ms
    frames = step.frames
    fast = step.fast
    slow = step.slow
    switches = step.switches
  }
  let report = js_object_new()
  js_set(report, "tier", to_js(tier))
  js_set(report, "frameMs", to_js(frame_ms))
  js_set(report, "switches", to_js(switches))
  js_set(report, "fast", to_js(fast))
  js_set(report, "slow", to_js(slow))
  report
}
