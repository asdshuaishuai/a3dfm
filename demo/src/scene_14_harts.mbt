///|
// Four harts stand on the limbs of the crown and bite the shoots off them:
// Dáinn, Dvalinn, Duneyrr and Duraþrór, named for that in Grímnismál 33, where
// they run in the branches of the ash and bite the shoots. A hart is not a
// product of the engine: it is the sculpting pipeline's fifth creature, after
// the pelican, the squirrel, the eagle and the dragon's head, placed and moved
// here.
//
// Each stands on a limb of the crown with the way it faces along the limb and
// its feet on the bark's top, and hangs on the bone the wind turns that limb
// on, as the eagle does, so it rides the wind with its branch. The shoot it
// bites at is a twig of its own off the limb ahead of its forefeet, with leaves
// at its end, and the leaves of the crown keep clear of its body.
//
// Its browsing is a cycle of 480 ticks, read as a function of the tick and
// written into eight tracks (keys): the head's envelope, the tugs on top of it,
// an ear each, the tail, a hindleg each (one rests at a time) and the breath.
// The breath is relative, since it turns the hart's own frame: an absolute
// track on it replaced the frame with a turn near zero, and every hart stood
// along the world instead of along its limb.
// The harts stand each at another place in the cycle, so they do not move in
// step.

///|
// the hart is modelled at the size of a red deer stag and set this much larger, as the eagle is
const HRT_SIZE : Float = 1.3F

///|
const HRT_CYCLE : Int32 = 480

///|
const HRT_COUNT : Int32 = 4

///|
// A track's id is at most 128, and this chapter's are spent in blocks: 1 to 21
// (the camera, the water, the moon and the wind), 40 to 50 (a Norn's bones),
// 80 (the eagle's head), 90 to 99 (the squirrel), 100 to 127 (the dragon). The
// harts take eight each out of what is left: the first two under the wind's,
// the other two under a Norn's
fn hrt_track_id(index : Int32, track : Int32) -> Int32 {
  [22, 30, 51, 59][index] + track
}

///|
priv struct HrtPlace {
  index : Int32
  limb : Int32
  share : Float
  foot : Vec3F
  ahead : Vec3F
  up : Vec3F
  right : Vec3F
  // the limb's own spine under the hart and the limb's radius there
  bare : Vec3F
  radius : Float
}

///|
// where each hart stands: a limb of the crown and a share of the way out
// along it. The outer third of every limb is nearly level (the limb climbs to
// three quarters of the way out and sinks a little after that), and between
// the forks at 0.66 and 0.9 there is room for a hart's body without a fork
// standing up through it. Further in the limb slopes at 13 to 25 degrees, and
// a hart set level with it stood with its nose in the air. The limbs are
// chosen for the shots: the twelfth faces the stop behind the crown (1060 to
// 1150), the fifth the climb (390 to 590, seen from below), the first the
// climb again and the edges of the shots at the crown, and the first limb
// lies low under both the shots of the crown. The second and the seventh limb
// run toward the squirrel before the eagle, and a hart on either stood in the
// background right behind the squirrel, its antlers over the squirrel's back
// as if they were the squirrel's; the ninth runs under the camera's own way
// there
fn hrt_stands() -> Array[(Int32, Float)] {
  [(11, 0.78F), (0, 0.78F), (5, 0.78F), (1, 0.78F)]
}

///|
// the way a hart's shoot leans, and with it the way it turns its head to bite:
// one side for the even harts and the other for the odd
fn hrt_hand(index : Int32) -> Float {
  if index % 2 == 0 {
    1.0F
  } else {
    -1.0F
  }
}

///|
// where a hart's cycle stands at a tick: the harts do not chew together
fn hrt_phase(index : Int32) -> Int32 {
  [191, 97, 233, 341][index]
}

///|
// one hart's place on its limb: the soles of its hooves on the top of the
// bark, the way the limb runs out there and the upright off it
fn hrt_place(limbs : Array[Array[Vec3F]], index : Int32) -> HrtPlace {
  let (limb, share) = hrt_stands()[index]
  let points = limbs[limb]
  let e = 0.004F
  let ahead = o_norm(
    o_sub(o_spline(points, share + e), o_spline(points, share - e)),
  )
  let lift = s_v(0.0F, 1.0F, 0.0F)
  let up = o_norm(o_sub(lift, o_scale(ahead, o_dot(lift, ahead))))
  let bare = o_spline(points, share)
  let radius = ygg_limb_radius(share)
  HrtPlace::{
    index,
    limb,
    share,
    // the bark falls away to either side of the limb's crown, so the hart
    // stands a little above it and its outer hooves sink a little into it
    foot: o_add(bare, o_scale(up, radius + 0.035F)),
    ahead,
    up,
    right: o_cross(ahead, up),
    bare,
    radius,
  }
}

///|
fn hrt_places(limbs : Array[Array[Vec3F]]) -> Array[HrtPlace] {
  let places : Array[HrtPlace] = []
  for index in 0..<HRT_COUNT {
    places.push(hrt_place(limbs, index))
  }
  places
}

///|
// the shoot a hart bites at: a twig off the top of the limb ahead of its
// forefeet, leaning to its side, with leaves at its end and along it
fn hrt_shoot(place : HrtPlace) -> Array[Vec3F] {
  let hand = hrt_hand(place.index)
  let base = o_add(
    o_add(
      place.foot,
      o_add(o_scale(place.ahead, 1.2F), o_scale(place.right, 0.06F * hand)),
    ),
    o_scale(place.up, -0.1F),
  )
  [
    base,
    o_add(
      base,
      o_add(
        o_add(o_scale(place.up, 0.5F), o_scale(place.ahead, 0.12F)),
        o_scale(place.right, 0.12F * hand),
      ),
    ),
    o_add(
      base,
      o_add(
        o_add(o_scale(place.up, 0.95F), o_scale(place.ahead, 0.3F)),
        o_scale(place.right, 0.3F * hand),
      ),
    ),
  ]
}

///|
// the points of a hart's body the leaves of the crown keep clear of, each
// clearing the cards' own reach round it
fn hrt_clear(place : HrtPlace) -> Array[Vec3F] {
  let out : Array[Vec3F] = []
  for along in [-0.9F, -0.3F, 0.3F] {
    out.push(
      o_add(
        place.foot,
        o_add(o_scale(place.ahead, along * HRT_SIZE), o_scale(place.up, 1.0F)),
      ),
    )
  }
  out
}

///|
// a straight line through its marks
fn hrt_line(x : Float, marks : Array[(Float, Float)]) -> Float {
  let mut out = 0.0F
  for i in 0..<(marks.length() - 1) {
    let (x0, y0) = marks[i]
    let (x1, y1) = marks[i + 1]
    if x >= x0 && x <= x1 {
      out = y0 + (y1 - y0) * (x - x0) / (x1 - x0)
    }
  }
  out
}

///|
// how far the head is down at the shoot, down at the shoots under it, and up
// to smell the wind
fn hrt_head_bouts(p : Float) -> (Float, Float, Float) {
  let down = s_sstep(70.0F, 105.0F, p) * (1.0F - s_sstep(250.0F, 280.0F, p))
  let low = s_sstep(305.0F, 335.0F, p) * (1.0F - s_sstep(390.0F, 422.0F, p))
  let high = s_sstep(390.0F, 422.0F, p) * (1.0F - s_sstep(452.0F, 480.0F, p))
  (down, low, high)
}

///|
// the head over a cycle: it stands and looks about, a turn one way and back
// and then the other, lowers to the shoot and tears at it, lifts to chew,
// lowers again to the shoots under it, and raises its nose to the wind. The
// pitch is about the foot of the neck and the yaw turns the nose to the shoot's
// side. (pitch, yaw, roll)
fn hrt_head_pose(index : Int32, p : Float) -> (Float, Float, Float) {
  let hand = hrt_hand(index)
  let (down, low, high) = hrt_head_bouts(p)
  let over = if p >= 440.0F { p - 440.0F } else { p + 40.0F }
  let look = hrt_line(over, [
      (0.0F, 0.0F),
      (12.0F, -0.35F),
      (28.0F, -0.3F),
      (40.0F, 0.0F),
      (52.0F, 0.32F),
      (96.0F, 0.28F),
      (110.0F, 0.0F),
    ]) *
    hand *
    (1.0F - high)
  let pitch = -0.78F * down - 1.0F * low + 0.12F * high
  let yaw = -0.24F * hand * (down + low) + look
  let roll = 0.05F * hand * (down - low)
  (pitch, yaw, roll)
}

///|
// the tugs on top of the envelope: five at the shoot, each a press in and a
// tear to the shoot's side, and four lower down. (pitch, yaw, roll)
fn hrt_tug_pose(index : Int32, p : Float) -> (Float, Float, Float) {
  let hand = hrt_hand(index)
  let at = fn(
    centre : Float,
    reach : Float,
    from : Float,
    to : Float,
  ) -> Float {
    hrt_line(p, [
      (centre - reach, 0.0F),
      (centre - 1.0F, from),
      (centre + 4.0F, to),
      (centre + 10.0F, 0.0F),
    ])
  }
  let mut pitch = 0.0F
  let mut yaw = 0.0F
  let mut roll = 0.0F
  for i in 0..<5 {
    let centre = 128.0F + 26.0F * Float::from_int(i)
    pitch += at(centre, 6.0F, -0.07F, 0.035F)
    yaw += at(centre, 6.0F, 0.05F * hand, -0.09F * hand)
    roll += at(centre, 6.0F, 0.09F * hand, -0.05F * hand)
  }
  for i in 0..<4 {
    let centre = 344.0F + 14.0F * Float::from_int(i)
    pitch += at(centre, 4.0F, -0.06F, 0.03F)
    yaw += at(centre, 4.0F, 0.04F * hand, -0.07F * hand)
    roll += at(centre, 4.0F, 0.06F * hand, -0.04F * hand)
  }
  (pitch, yaw, roll)
}

///|
// an ear: forward while the hart stands and looks, out and back while its head
// is down at the shoots, and a flick of its own now and then. The ear's side
// is +1 for the right ear and -1 for the left; a turn about the ahead axis
// tilts the right ear out for a positive angle and the left for a negative, so
// both take their own side's share, and one about the upright sweeps them back.
// (out, aside, back)
fn hrt_ear_pose(ear : Int32, p : Float) -> (Float, Float, Float) {
  let side = if ear == 0 { 1.0F } else { -1.0F }
  let (down, low, high) = hrt_head_bouts(p)
  let bent = down + low
  let flicks = if ear == 0 {
    [150.0F, 214.0F, 366.0F]
  } else {
    [133.0F, 238.0F, 388.0F]
  }
  let mut flick = 0.0F
  for centre in flicks {
    let d = p - centre
    if d > -5.0F && d < 5.0F {
      flick += 1.0F - d * d / 25.0F
    }
  }
  (
    0.04F * side + 0.32F * side * bent + 0.5F * side * flick,
    0.0F,
    -0.16F * (1.0F - bent) * (1.0F - high) + 0.3F * bent + 0.15F * flick,
  )
}

///|
// the tail: a flag that hangs and swings to one side and back a few times a
// cycle, each way by turns
fn hrt_tail_pose(index : Int32, p : Float) -> (Float, Float, Float) {
  let hand = hrt_hand(index)
  let mut swing = 0.0F
  let starts = [44.0F, 228.0F, 398.0F]
  for i in 0..<3 {
    let d = p - starts[i]
    let way = hand * (if i % 2 == 0 { 1.0F } else { -1.0F })
    swing += way *
      hrt_line(d, [
        (-12.0F, 0.0F),
        (-4.0F, 0.75F),
        (2.0F, -0.6F),
        (8.0F, 0.3F),
        (14.0F, 0.0F),
      ])
  }
  (swing, 0.0F, 0.0F)
}

///|
// a hindleg at rest swings forward off the hip: the hoof slides a little
// forward on the bark. One leg at a time, changing with the cycle
fn hrt_rest_pose(leg : Int32, over : Int32) -> (Float, Float, Float) {
  let turn = hrt_line(Float::from_int(over), [
    (0.0F, if leg == 0 { 0.14F } else { 0.0F }),
    (440.0F, if leg == 0 { 0.14F } else { 0.0F }),
    (480.0F, if leg == 0 { 0.0F } else { 0.14F }),
    (920.0F, if leg == 0 { 0.0F } else { 0.14F }),
    (960.0F, if leg == 0 { 0.14F } else { 0.0F }),
    (1440.0F, if leg == 0 { 0.14F } else { 0.0F }),
  ])
  (0.0F, 0.0F, turn)
}

///|
// the breath: a slow sway to one side and back and a small bob four times
// faster, the body's own bone turning about the middle of its stance
fn hrt_breath_pose(p : Float) -> (Float, Float, Float) {
  let step = p / 30.0F
  let bob = 0.005F * (if step.to_int() % 2 == 0 { 1.0F } else { -1.0F })
  (0.012F * s_sin(6.2831853F * p / 240.0F), 0.0F, bob)
}

///|
// the key ticks of each of a hart's tracks: where its pose turns
fn hrt_key_ticks(track : Int32) -> Array[Int32] {
  if track == 0 {
    [
      0, 12, 56, 70, 88, 105, 250, 265, 280, 305, 320, 335, 390, 406, 422, 440, 452,
      468, 480,
    ]
  } else if track == 1 {
    let ticks : Array[Int32] = []
    for i in 0..<5 {
      let centre = 128 + 26 * i
      for d in [-6, -1, 4, 10] {
        ticks.push(centre + d)
      }
    }
    for i in 0..<4 {
      let centre = 344 + 14 * i
      for d in [-4, -1, 3, 7] {
        ticks.push(centre + d)
      }
    }
    ticks
  } else if track == 2 || track == 3 {
    let ticks : Array[Int32] = [
      0, 12, 56, 70, 88, 105, 250, 265, 280, 305, 320, 335, 390, 406, 422, 440, 452,
      468, 480,
    ]
    let flicks = if track == 2 { [150, 214, 366] } else { [133, 238, 388] }
    for centre in flicks {
      for d in [-5, 0, 5] {
        ticks.push(centre + d)
      }
    }
    ticks
  } else if track == 4 {
    let ticks : Array[Int32] = []
    for centre in [44, 228, 398] {
      for d in [-12, -4, 2, 8, 14] {
        ticks.push(centre + d)
      }
    }
    ticks
  } else if track == 5 || track == 6 {
    [0, 440, 480, 920, 960, 1440]
  } else {
    let ticks : Array[Int32] = []
    for i in 0..<=16 {
      ticks.push(i * 30)
    }
    ticks
  }
}

///|
// one of a hart's tracks read off its own table of poses at a tick of the
// cycle, before the hart's own place in the cycle is added
fn hrt_base_pose(
  index : Int32,
  track : Int32,
  tick : Int32,
) -> (Float, Float, Float) {
  let p = Float::from_int(tick)
  if track == 0 {
    hrt_head_pose(index, p)
  } else if track == 1 {
    hrt_tug_pose(index, p)
  } else if track == 2 {
    hrt_ear_pose(0, p)
  } else if track == 3 {
    hrt_ear_pose(1, p)
  } else if track == 4 {
    hrt_tail_pose(index, p)
  } else if track == 5 {
    hrt_rest_pose(0, tick)
  } else if track == 6 {
    hrt_rest_pose(1, tick)
  } else {
    hrt_breath_pose(p)
  }
}

///|
// how long a hart's track runs before it loops: the two that rest a leg change
// with every browse, and three browses to the chapter's loop make one whole
fn hrt_length(track : Int32) -> Int32 {
  if track == 5 || track == 6 {
    YGG_LOOP
  } else {
    HRT_CYCLE
  }
}

///|
// the bone each of a hart's tracks turns
fn hrt_bone_slot(track : Int32) -> Int32 {
  if track == 0 || track == 1 {
    HRT_B_HEAD
  } else if track == 2 {
    HRT_B_EAR_A
  } else if track == 3 {
    HRT_B_EAR_B
  } else if track == 4 {
    HRT_B_TAIL
  } else if track == 5 {
    HRT_B_HIND_A
  } else if track == 6 {
    HRT_B_HIND_B
  } else {
    HRT_B_ROOT
  }
}

///|
// whether a tick of a track's own table is one where its pose turns
fn hrt_is_key(track : Int32, tick : Int32) -> Bool {
  for at in hrt_key_ticks(track) {
    if at == tick {
      return true
    }
  }
  false
}

///|
// a hart's track written out: a key at 0 and at its length (the pose is the
// same at both, so the loop closes), and one wherever its table turns, read at
// the hart's own place in the cycle
fn hrt_track_keys(index : Int32, track : Int32) -> Array[JsValue] {
  let phase = hrt_phase(index)
  let length = hrt_length(track)
  let keys : Array[JsValue] = []
  for at in 0..<=length {
    let tick = ((at - phase) % length + length) % length
    if at == 0 || at == length || hrt_is_key(track, tick) {
      let (x, y, z) = hrt_base_pose(index, track, tick)
      keys.push(s_key4(Float::from_int(at), x, y, z))
    }
  }
  keys
}

///|
// the harts' tracks, in the order of the tracks' table: the head's envelope,
// the tugs on top of it, an ear each, the tail, a hindleg each and the breath
fn hrt_tracks(state : AppState, index : Int32, bones : Array[JsValue]) -> Unit {
  for track in 0..<8 {
    s_track_keys(
      state,
      hrt_track_id(index, track),
      from_js(bones[hrt_bone_slot(track)]),
      "rotation",
      "loop",
      if track >= 1 && track <= 4 {
        "linear"
      } else {
        "smooth"
      },
      hrt_length(track),
      hrt_track_keys(index, track),
      // the breath is a turn on top of the frame the hart was set with: an absolute
      // rotation track would replace that frame and stand the hart along the world
      relative=track == 1 || track == 7,
    )
  }
}

///|
// the four harts on their limbs, after the crown is built
fn ygg_harts(
  state : AppState,
  limbs : Array[Array[Vec3F]],
  winds : Array[Int32],
) -> Unit {
  let plan = hrt_skin_plan()
  for place in hrt_places(limbs) {
    // against the bone the wind turns its limb on, which stands at the limb's foot
    let (hart, bones) = hrt_animal_bound(
      state,
      plan,
      "ygg-hart-\{place.index}",
      o_sub(place.foot, limbs[place.limb][0]),
      place.ahead,
      place.up,
      HRT_SIZE,
      parent=winds[place.limb],
    )
    ignore(hart)
    hrt_tracks(state, place.index, bones)
  }
}

///|
// the harts' places on the crown, twenty two numbers each, for the tests
#export_name("hrt_places_debug")
pub fn hrt_places_debug() -> JsValue {
  let out : Array[JsValue] = []
  for place in hrt_places(ygg_limbs()) {
    for value in [place.limb, place.index, (place.share * 1000.0F).to_int()] {
      out.push(to_js(value))
    }
    for vector in [place.foot, place.ahead, place.up, place.right, place.bare] {
      out.push(to_js(vector.x))
      out.push(to_js(vector.y))
      out.push(to_js(vector.z))
    }
    out.push(to_js((place.radius * 1000.0F).to_int()))
    // the foot of the limb, where the bone the wind turns it on stands
    let foot = ygg_limbs()[place.limb][0]
    out.push(to_js(foot.x))
    out.push(to_js(foot.y))
    out.push(to_js(foot.z))
  }
  to_js(js_array_from(out))
}

///|
// the eight poses of one hart at a tick, twenty four numbers, for the tests
#export_name("hrt_pose_debug")
pub fn hrt_pose_debug(index : Int32, tick : Int32) -> JsValue {
  let out : Array[JsValue] = []
  for track in 0..<8 {
    let length = hrt_length(track)
    let (x, y, z) = hrt_base_pose(
      index,
      track,
      ((tick - hrt_phase(index)) % length + length) % length,
    )
    out.push(to_js(x))
    out.push(to_js(y))
    out.push(to_js(z))
  }
  to_js(js_array_from(out))
}

///|
// the key ticks of one hart's eight tracks in the chapter's own time, for the
// tests
#export_name("hrt_keys_debug")
pub fn hrt_keys_debug(index : Int32) -> JsValue {
  let out : Array[JsValue] = []
  for track in 0..<8 {
    let ticks : Array[JsValue] = []
    for key in hrt_track_keys(index, track) {
      let tick : Float = from_js(js_array_get(key, 0))
      ticks.push(to_js(tick.to_int()))
    }
    out.push(to_js(js_array_from(ticks)))
  }
  to_js(js_array_from(out))
}
