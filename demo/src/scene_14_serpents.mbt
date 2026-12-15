///|
// The serpents in the ash after Grímnismál 34, where the raven counts the
// snakes about the tree by name and says there are more of them than a simple
// tongue would guess. A serpent is not a product of the engine: it is the
// sculpting pipeline's sixth creature, laid here where it lies and moved.
//
// One lies on the bole, where the shots of the trunk see it and the squirrel's
// way round the bole does not cross it; two lie along the tops of limbs those
// shots see obliquely. Each is still in its hinder part, as a serpent basking
// or waiting is, and its forebody is raised: over a cycle of 480 ticks the
// head turns one way and holds, then the other, and nods, the turn shared
// down a chain of three bones (the two of its neck and the head's own), and
// its tongue flicks out four times.

///|
// where a track of a serpent's turns: the first neck bone, the second, the
// head and the tongue. The chapter leaves 67 to 79 below the 128 of the
// default tier; three serpents take four each
fn serp_track_id(index : Int32, track : Int32) -> Int32 {
  [67, 71, 75][index] + track
}

///|
const SERP_CYCLE : Int32 = 480

///|
// where the serpents lie. On the bole: in the face its shots look at, to the
// left of the squirrel's way round it (which runs from 78 degrees at the foot
// to 140 at half way and back to 94 at the top), above the flares of the roots
// and below the limbs. Along a limb: from where its top has come out of the
// bole to just before its first fork (0.4 of the way out)
fn serp_stands() -> Array[SerpPlace] {
  [
    SerpPlace::{
      index: 0,
      bole: true,
      limb: 0,
      from: 4.2F,
      rise: 2.3F,
      turn: 2.88F,
      side: 1.0F,
    },
    SerpPlace::{
      index: 1,
      bole: false,
      limb: 3,
      from: 0.15F,
      rise: 0.21F,
      turn: 0.0F,
      side: 1.0F,
    },
    SerpPlace::{
      index: 2,
      bole: false,
      limb: 2,
      from: 0.16F,
      rise: 0.2F,
      turn: 0.0F,
      side: -1.0F,
    },
  ]
}

///|
// where a serpent's cycle stands at a tick: the three do not move in step
fn serp_phase(index : Int32) -> Int32 {
  [0, 137, 251][index]
}

///|
// the head over a cycle, before the neck's shares: it turns one way and
// holds, then the other, and nods. (turn, nod)
fn serp_survey(over : Float) -> (Float, Float) {
  (
    hrt_line(over, [
      (0.0F, 0.0F),
      (36.0F, 0.55F),
      (96.0F, 0.6F),
      (132.0F, -0.15F),
      (176.0F, -0.25F),
      (214.0F, 0.35F),
      (262.0F, 0.3F),
      (300.0F, -0.5F),
      (372.0F, -0.45F),
      (430.0F, 0.0F),
      (480.0F, 0.0F),
    ]),
    hrt_line(over, [
      (0.0F, 0.0F),
      (60.0F, 0.1F),
      (120.0F, -0.25F),
      (200.0F, -0.2F),
      (300.0F, 0.15F),
      (400.0F, 0.05F),
      (480.0F, 0.0F),
    ]),
  )
}

///|
// when the tongue flicks in a cycle
fn serp_flicks() -> Array[Float] {
  [52.0F, 171.0F, 293.0F, 404.0F]
}

///|
// the tongue's scale at a tick of the cycle: a speck in the mouth, out for
// five ticks at every flick
fn serp_tongue(over : Float) -> Float {
  let mut scale = 0.02F
  for flick in serp_flicks() {
    let d = over - flick
    if d >= 0.0F && d < 6.0F {
      scale += 0.98F * (1.0F - s_sstep(5.0F, 6.0F, d))
    }
  }
  scale
}

///|
// the key ticks of each of a serpent's tracks: where its pose turns
fn serp_key_ticks(track : Int32) -> Array[Int32] {
  if track <= 2 {
    [0, 36, 60, 96, 120, 132, 176, 200, 214, 262, 300, 372, 400, 430, 480]
  } else {
    let ticks : Array[Int32] = []
    for flick in serp_flicks() {
      let centre = flick.to_int()
      for d in [-1, 0, 5, 6] {
        ticks.push(centre + d)
      }
    }
    ticks
  }
}

///|
// the turn that turns by the second rotation and then by the first
fn serp_rot_after(first : MeshRot, then : MeshRot) -> MeshRot {
  let by_first = fn(v : Vec3F) -> Vec3F {
    s_v(
      first.ax * v.x + first.ay * v.y + first.az * v.z,
      first.bx * v.x + first.by * v.y + first.bz * v.z,
      first.cx * v.x + first.cy * v.y + first.cz * v.z,
    )
  }
  let c0 = by_first(s_v(then.ax, then.bx, then.cx))
  let c1 = by_first(s_v(then.ay, then.by, then.cy))
  let c2 = by_first(s_v(then.az, then.bz, then.cz))
  MeshRot::{
    ax: c0.x,
    ay: c1.x,
    az: c2.x,
    bx: c0.y,
    by: c1.y,
    bz: c2.y,
    cx: c0.z,
    cy: c1.z,
    cz: c2.z,
  }
}

///|
// one of a serpent's tracks read off its tables at a tick of the cycle. The
// turn is about the way the serpent's back faces where it left the bark, which
// swings the forebody along the carrier; the nod is about the axis across it,
// which leans the forebody off the carrier. (x, y, z; a scale for the tongue)
fn serp_base_pose(
  track : Int32,
  tick : Int32,
  facing : Vec3F,
  across : Vec3F,
) -> (Float, Float, Float) {
  if track == 3 {
    let scale = serp_tongue(Float::from_int(tick))
    (scale, scale, scale)
  } else {
    let (turn, nod) = serp_survey(Float::from_int(tick))
    // the bones are a chain, so each adds its own share to the ones above it:
    // the first neck bone a third of the turn, the second as much again, and
    // the head the rest
    let (share_turn, share_nod) = if track == 0 {
      (0.35F, 0.3F)
    } else if track == 1 {
      (0.35F, 0.35F)
    } else {
      (0.3F, 0.35F)
    }
    let angles = rig_euler(
      serp_rot_after(
        rig_rot_unit(facing, turn * share_turn),
        rig_rot_unit(across, nod * share_nod),
      ),
    )
    (angles.x, angles.y, angles.z)
  }
}

///|
// whether a tick of a track's own table is one where its pose turns
fn serp_is_key(track : Int32, tick : Int32) -> Bool {
  for at in serp_key_ticks(track) {
    if at == tick {
      return true
    }
  }
  false
}

///|
// a serpent's track written out: a key at 0 and at the cycle's length (the
// pose is the same at both, so the loop closes), and one wherever its table
// turns, read at the serpent's own place in the cycle
fn serp_track_keys(
  track : Int32,
  phase : Int32,
  facing : Vec3F,
  across : Vec3F,
) -> Array[JsValue] {
  let keys : Array[JsValue] = []
  for at in 0..<=SERP_CYCLE {
    let tick = ((at - phase) % SERP_CYCLE + SERP_CYCLE) % SERP_CYCLE
    if at == 0 || at == SERP_CYCLE || serp_is_key(track, tick) {
      let (x, y, z) = serp_base_pose(track, tick, facing, across)
      keys.push(s_key4(Float::from_int(at), x, y, z))
    }
  }
  keys
}

///|
// the serpents on the ash, after the crown is built. One on the bole stands
// where it is; one on a limb hangs on the bone the wind turns that limb on
fn ygg_serpents(
  state : AppState,
  limbs : Array[Array[Vec3F]],
  winds : Array[Int32],
) -> Unit {
  let plan = serp_skin_plan()
  for place in serp_stands() {
    let (_, bones, path) = serp_animal_bound(
      state,
      plan,
      place,
      limbs,
      parent=if place.bole { 0 } else { winds[place.limb] },
    )
    let lift = (SERP_LIFT * Float::from_int(SERP_RINGS)).to_int()
    let facing = path.outward[lift]
    let tangent = o_norm(o_sub(path.points[lift + 1], path.points[lift - 1]))
    let across = o_cross(tangent, facing)
    for track in 0..<4 {
      s_track_keys(
        state,
        serp_track_id(place.index, track),
        from_js(bones[track + 1]),
        if track == 3 {
          "scale"
        } else {
          "rotation"
        },
        "loop",
        if track == 3 {
          "linear"
        } else {
          "smooth"
        },
        SERP_CYCLE,
        serp_track_keys(track, serp_phase(place.index), facing, across),
      )
    }
  }
}

///|
// where each serpent lies, twenty one numbers each, for the tests: on the bole
// or a limb, which limb, where its tail lies and how far its body runs, its
// bearing and the way its first hump swings, and the places of its tail, of
// where it leaves the bark, of its head's bone and of its snout, and the way
// its back faces where it leaves the bark
#export_name("serp_places_debug")
pub fn serp_places_debug() -> JsValue {
  let out : Array[JsValue] = []
  let limbs = ygg_limbs()
  for place in serp_stands() {
    let path = serp_path(place, limbs)
    let lift = (SERP_LIFT * Float::from_int(SERP_RINGS)).to_int()
    let head = (SERP_B_HEAD * Float::from_int(SERP_RINGS)).to_int()
    for
      value in [
        if place.bole {
          1
        } else {
          0
        },
        place.limb,
        (place.from * 1000.0F).to_int(),
        (place.rise * 1000.0F).to_int(),
        (place.turn * 1000.0F).to_int(),
        place.side.to_int(),
      ] {
      out.push(to_js(value))
    }
    for
      vector in [
        path.points[0],
        path.points[lift],
        path.points[head],
        path.points[SERP_RINGS],
        path.outward[lift],
      ] {
      out.push(to_js(vector.x))
      out.push(to_js(vector.y))
      out.push(to_js(vector.z))
    }
  }
  to_js(js_array_from(out))
}

///|
// every serpent's path, tail first, for the tests: `SERP_RINGS` and one
// samples each, one serpent after another
#export_name("serp_paths_debug")
pub fn serp_paths_debug() -> JsValue {
  let out : Array[JsValue] = []
  let limbs = ygg_limbs()
  for place in serp_stands() {
    for point in serp_path(place, limbs).points {
      out.push(to_js(point.x))
      out.push(to_js(point.y))
      out.push(to_js(point.z))
    }
  }
  to_js(js_array_from(out))
}

///|
// the axes a serpent's forebody turns about, where it leaves the bark, for
// the tests: the way its back faces and the axis across the carrier
#export_name("serp_axes_debug")
pub fn serp_axes_debug(index : Int32) -> JsValue {
  let limbs = ygg_limbs()
  let place = serp_stands()[index]
  let path = serp_path(place, limbs)
  let lift = (SERP_LIFT * Float::from_int(SERP_RINGS)).to_int()
  let facing = path.outward[lift]
  let tangent = o_norm(o_sub(path.points[lift + 1], path.points[lift - 1]))
  let across = o_cross(tangent, facing)
  let out : Array[JsValue] = []
  for vector in [facing, across] {
    out.push(to_js(vector.x))
    out.push(to_js(vector.y))
    out.push(to_js(vector.z))
  }
  to_js(js_array_from(out))
}

///|
// the four poses of one serpent at a tick, twelve numbers, for the tests
#export_name("serp_pose_debug")
pub fn serp_pose_debug(index : Int32, tick : Int32) -> JsValue {
  let limbs = ygg_limbs()
  let place = serp_stands()[index]
  let path = serp_path(place, limbs)
  let lift = (SERP_LIFT * Float::from_int(SERP_RINGS)).to_int()
  let facing = path.outward[lift]
  let tangent = o_norm(o_sub(path.points[lift + 1], path.points[lift - 1]))
  let across = o_cross(tangent, facing)
  let out : Array[JsValue] = []
  for track in 0..<4 {
    let (x, y, z) = serp_base_pose(
      track,
      ((tick - serp_phase(index)) % SERP_CYCLE + SERP_CYCLE) % SERP_CYCLE,
      facing,
      across,
    )
    out.push(to_js(x))
    out.push(to_js(y))
    out.push(to_js(z))
  }
  to_js(js_array_from(out))
}

///|
// the key ticks of one serpent's four tracks in the chapter's own time, for
// the tests
#export_name("serp_keys_debug")
pub fn serp_keys_debug(index : Int32) -> JsValue {
  let limbs = ygg_limbs()
  let place = serp_stands()[index]
  let path = serp_path(place, limbs)
  let lift = (SERP_LIFT * Float::from_int(SERP_RINGS)).to_int()
  let facing = path.outward[lift]
  let tangent = o_norm(o_sub(path.points[lift + 1], path.points[lift - 1]))
  let across = o_cross(tangent, facing)
  let out : Array[JsValue] = []
  for track in 0..<4 {
    let ticks : Array[JsValue] = []
    for key in serp_track_keys(track, serp_phase(index), facing, across) {
      let tick : Float = from_js(js_array_get(key, 0))
      ticks.push(to_js(tick.to_int()))
    }
    out.push(to_js(js_array_from(ticks)))
  }
  to_js(js_array_from(out))
}
