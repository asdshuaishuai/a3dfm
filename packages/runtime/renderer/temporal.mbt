///|
// The declared render history (next-version design §17.49): what a frame may
// remember of the frames before it, when that memory starts over, and how much
// of it a frame takes. The state is the renderer's, the rules are the engine's,
// and nothing outside a renderer keeps a history of its own. Off by default,
// and off is the path every frame took before
pub(all) struct TemporalState {
  // the scene is shaded at the plan's size and rebuilt, from the frames before
  // it, at the output size
  mut enabled : Bool
  mut output_width : Int32
  mut output_height : Int32
  // the frames since the last reset, and what the frame before this one was
  // drawn for
  mut frames : Int32
  mut tick : Int32
  mut install : String
  mut scene_width : Int32
  mut scene_height : Int32
}

///|
// the history stops growing here: it holds at most fifteen frames before this
// one, so a frame keeps at most fifteen sixteenths of what stood before it and
// something that moved is let in within a few frames
pub const TEMPORAL_MAX_FRAMES : Int32 = 15

///|
// the jitter the shaded frame is moved by, one of this many places in a pixel
pub const TEMPORAL_JITTER_SAMPLES : Int32 = 8

///|
pub fn temporal_state_new() -> TemporalState {
  {
    enabled: false,
    output_width: 0,
    output_height: 0,
    frames: 0,
    tick: -1,
    install: "",
    scene_width: 0,
    scene_height: 0,
  }
}

///|
// Whether the frame drawn for a plan of this size goes through the history: the
// lever is on, this is no still, an output size was named, it is not the plan's
// own size, and it is not smaller than the plan on either side (the history lifts
// a frame; to shade more than is shown is the still path's business, not this
// one's). Both renderers ask this one question, so they answer it alike
pub fn temporal_wanted(
  state : TemporalState,
  still : Bool,
  width : Int32,
  height : Int32,
) -> Bool {
  state.enabled &&
  !still &&
  state.output_width >= width &&
  state.output_height >= height &&
  (state.output_width != width || state.output_height != height)
}

///|
// How much of the frame before this one the rebuilt frame keeps: nothing for
// the first frame after a reset, half of the second, and at most fifteen
// sixteenths
pub fn temporal_history_weight(frames : Int32) -> Float {
  let held = if frames >= TEMPORAL_MAX_FRAMES {
    TEMPORAL_MAX_FRAMES
  } else if frames < 0 {
    0
  } else {
    frames
  }
  Float::from_int(held) / Float::from_int(held + 1)
}

///|
// The first half of a frame's decision, taken before the frame is drawn: whether
// the history starts over. It does when the installation changed, when either size
// changed, or when the tick did not move on by exactly nothing or one: a seek is a
// new film. The jitter is chosen after it, so the first frame of a film is sampled
// in the same place whatever stood before it
pub fn temporal_begin(
  state : TemporalState,
  tick : Int32,
  install : String,
  output_width : Int32,
  output_height : Int32,
  scene_width : Int32,
  scene_height : Int32,
) -> Bool {
  if !state.enabled {
    state.frames = 0
    state.tick = tick
    return true
  }
  let moved = state.tick < 0 ||
    tick < state.tick ||
    tick > state.tick + 1 ||
    install != state.install ||
    output_width != state.output_width ||
    output_height != state.output_height ||
    scene_width != state.scene_width ||
    scene_height != state.scene_height
  if moved {
    state.frames = 0
    state.install = install
    state.output_width = output_width
    state.output_height = output_height
    state.scene_width = scene_width
    state.scene_height = scene_height
  }
  // the frame to come is what the next one is measured against
  state.tick = tick
  moved
}

///|
// The second half: how much of the frame before this one the frame drawn now
// keeps, and the count of the frames of this film so far
pub fn temporal_weight(state : TemporalState) -> Float {
  let weight = temporal_history_weight(state.frames)
  state.frames += 1
  weight
}

///|
// A whole frame's decision in one call, for a caller that draws nothing first: the
// history starts over as `temporal_begin` says, and the weight is what the frames
// since then give. With the history off a frame is not counted at all
pub fn temporal_frame(
  state : TemporalState,
  tick : Int32,
  install : String,
  output_width : Int32,
  output_height : Int32,
  scene_width : Int32,
  scene_height : Int32,
) -> Float {
  ignore(
    temporal_begin(
      state, tick, install, output_width, output_height, scene_width, scene_height,
    ),
  )
  if !state.enabled {
    return 0.0F
  }
  temporal_weight(state)
}

///|
// one place of an 8-point Halton sequence in two and three, centred on the pixel
fn temporal_halton(index : Int32, base : Int32) -> Float {
  let mut result = 0.0F
  let base_value = Float::from_int(base)
  let mut fraction = 1.0F / base_value
  let mut value = index
  while value > 0 {
    result = result + Float::from_int(value % base) * fraction
    value = value / base
    fraction = fraction / base_value
  }
  result
}

///|
// where in a shaded pixel the `index`-th frame since the reset is sampled: in
// pixel units, each between minus and plus a half, the mean of a period on the
// pixel's centre
pub fn temporal_jitter(index : Int32) -> (Float, Float) {
  let place = index % TEMPORAL_JITTER_SAMPLES + 1
  // in two the eight places do not sit around the centre by themselves (their
  // mean is 0.4453); in three they do
  (
    temporal_halton(place, 2) - TEMPORAL_JITTER_CENTRE_X,
    temporal_halton(place, 3) - 0.5F,
  )
}

///|
const TEMPORAL_JITTER_CENTRE_X : Float = 0.4453125F
