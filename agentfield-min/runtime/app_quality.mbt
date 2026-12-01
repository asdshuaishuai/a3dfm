///|
priv struct Quality {
  name : String
  scale : Float
  ssr : Bool
  ao : Bool
  bloom : Bool
  anisotropy : Int32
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
    }
  } else if name == "preview" {
    Quality::{
      name,
      scale: 0.75,
      ssr: true,
      ao: false,
      bloom: true,
      anisotropy: 4,
    }
  } else {
    Quality::{
      name: "final",
      scale: 1.0,
      ssr: true,
      ao: true,
      bloom: true,
      anisotropy: 16,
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
  let width = (768.0F * tier.scale / 4.0F).round().to_int() * 4
  let height = (480.0F * tier.scale / 4.0F).round().to_int() * 4
  ignore(call_engine(state, "frameSize", [to_js(width), to_js(height)]))
  let config = js_object_new()
  js_set(config, "ssr", to_js(tier.ssr))
  js_set(config, "ao", to_js(tier.ao))
  js_set(config, "bloom", to_js(tier.bloom))
  js_set(config, "anisotropy", to_js(tier.anisotropy))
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
  if name == "auto" {
    state.quality_auto = true
    state.quality_frame_ms = 0.0
    state.quality_fast = 0
  } else {
    state.quality_auto = false
    state.quality = quality_tier(name).name
  }
  state.quality_stamp = 0.0
  apply_quality(state)
  publish_quality(state)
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
  let frame = now - stamp
  state.quality_frame_ms = if state.quality_frame_ms <= 0.0F {
    frame
  } else {
    state.quality_frame_ms * 0.75 + frame * 0.25
  }
  state.quality_frames += 1
  if state.quality_frames < QUALITY_WINDOW {
    return
  }
  state.quality_frames = 0
  let index = quality_index(state.quality)
  if state.quality_frame_ms > QUALITY_SLOW_MS && index > 0 {
    state.quality = quality_tiers()[index - 1]
    state.quality_switches += 1
    state.quality_fast = 0
    apply_quality(state)
  } else if state.quality_frame_ms < QUALITY_FAST_MS && index < 2 {
    state.quality_fast += 1
    if state.quality_fast >= 4 {
      state.quality = quality_tiers()[index + 1]
      state.quality_switches += 1
      state.quality_fast = 0
      apply_quality(state)
    }
  } else {
    state.quality_fast = 0
  }
}
