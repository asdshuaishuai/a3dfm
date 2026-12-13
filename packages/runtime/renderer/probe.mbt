///|
// The scene probe on a round of its own. A stride of one draws every face again whenever the
// scene changes. A stride of six or more gives each face ticks of its own — face `f` is drawn
// on the ticks f, f + stride, ... — so a frame draws one face at most and pays a sixth of the
// probe, and the light it gives trails the scene by at most a stride. The tick a face shows is
// a function of the tick alone: its latest turn up to here, or the tick itself before its
// first turn. A face whose turn no frame took — a jump, a tick that was never drawn — is drawn
// by the next frame there is, from that frame's own scene, so after a jump the light can be
// up to a stride fresher than it is by playback; the direct light, the geometry and every
// other pass are the frame's own. The centre a face is drawn from is the one its own frame
// found, never a reason to draw the others: it is the middle of what the camera shows, and in
// a scene where anything walks it moves every tick
priv struct ProbeSchedule {
  mut stride : Int32
  drawn_tick : Array[Int32]
  drawn_scene : Array[String]
  mut base : String
}

///|
const PROBE_FACES : Int32 = 6

///|
fn probe_schedule_new() -> ProbeSchedule {
  ProbeSchedule::{
    stride: 1,
    drawn_tick: [-1, -1, -1, -1, -1, -1],
    drawn_scene: ["", "", "", "", "", ""],
    base: "",
  }
}

///|
// a stride from two to five could not give every face a turn of its own
pub fn probe_stride_taken(requested : Int32) -> Int32 {
  if requested <= 1 {
    1
  } else if requested < PROBE_FACES {
    PROBE_FACES
  } else {
    requested
  }
}

///|
// the tick face `face` shows at `tick`: with a stride of one the tick itself, else its
// latest turn up to here, and the tick itself before its first turn
pub fn probe_face_tick(tick : Int32, face : Int32, stride : Int32) -> Int32 {
  if stride <= 1 || tick - face < 0 {
    tick
  } else {
    tick - (tick - face) % stride
  }
}

///|
// the scene a face was drawn from says whether it is stale, not the tick alone: a scene
// nothing moves in keeps its probe through the ticks between one turn and the next
fn probe_face_due(
  schedule : ProbeSchedule,
  face : Int32,
  tick : Int32,
  scene : String,
  base : String,
) -> Bool {
  if schedule.base != base {
    return true
  }
  let shown = probe_face_tick(tick, face, schedule.stride)
  schedule.drawn_tick[face] != shown && schedule.drawn_scene[face] != scene
}

///|
// the stride moved, or the installation did: every face is drawn again as its turn comes,
// and one whose turn is past by the next frame
fn probe_round_reset(schedule : ProbeSchedule) -> Unit {
  for face in 0..<PROBE_FACES {
    schedule.drawn_tick[face] = -1
  }
}

///|
fn probe_face_drawn(
  schedule : ProbeSchedule,
  face : Int32,
  tick : Int32,
  scene : String,
  base : String,
) -> Unit {
  schedule.drawn_tick[face] = probe_face_tick(tick, face, schedule.stride)
  schedule.drawn_scene[face] = scene
  schedule.base = base
}

///|
// what the table on hand was made from: the faces and the ticks they claim, so the table is
// made again whenever a face is, and only then
fn probe_round_key(schedule : ProbeSchedule) -> String {
  let mut key = schedule.base
  for face in 0..<PROBE_FACES {
    key = "\{key}|\{schedule.drawn_tick[face]}"
  }
  key
}

///|
// whether any face is to be drawn for this frame
fn probe_any_due(
  schedule : ProbeSchedule,
  tick : Int32,
  scene : String,
  base : String,
) -> Bool {
  for face in 0..<PROBE_FACES {
    if probe_face_due(schedule, face, tick, scene, base) {
      return true
    }
  }
  false
}

///|
// the stride a statement asks for: one unless it names one
fn probe_stride_of(config : JsValue) -> Int32 {
  let value = js_get(config, "sceneIndirectStride")
  if js_is_undefined(value) || js_is_null(value) {
    return 1
  }
  let requested : Float = from_js(value)
  probe_stride_taken(requested.round().to_int())
}
