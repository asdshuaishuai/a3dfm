///|
// Ratatoskr, the squirrel who runs up and down the ash with the words the
// eagle and Níðhöggr have for each other (Grímnismál 32: he bears the eagle's
// words from above and tells them to Níðhöggr beneath; Gylfaginning 16: he
// runs up and down the ash bearing words between them). The film's loop is
// one errand: from the root where the dragon gnaws, up the trunk, out along
// the eagle's limb and back, and down to the dragon again, standing up to
// speak at either end.

///|
// one stop of the errand: a tick, a place, the way the squirrel faces and the
// way its back points there
priv struct SquStop {
  tick : Int32
  at : Vec3F
  ahead : Vec3F
  back : Vec3F
}

///|
// how far the squirrel's middle stands off the bark it runs on
const SQU_OFF_BARK : Float = 0.17F

///|
// the errand's stops in ticks of the loop: telling the dragon, the run to the
// trunk, the climb, the limb, the eagle, and the way back. They are set to the
// shots: the camera is at the foot of the trunk when the climb begins and
// follows it up, and out on the eagle's limb when the squirrel comes along it
const SQU_TOLD : Int32 = 40

///|
const SQU_AT_BARK : Int32 = 190

///|
// at the foot of the ash it looks along the bark before it goes up
const SQU_CLIMBS : Int32 = 360

///|
const SQU_AT_TOP : Int32 = 560

///|
const SQU_OUT : Int32 = 605

///|
const SQU_AT_EAGLE : Int32 = 670

///|
const SQU_LEAVES : Int32 = 750

///|
const SQU_BACK_OUT : Int32 = 800

///|
const SQU_OFF_LIMB : Int32 = 895

///|
const SQU_DOWN : Int32 = 910

///|
const SQU_AT_MID : Int32 = 1050

///|
const SQU_DOWN_AGAIN : Int32 = 1115

///|
const SQU_AT_FOOT : Int32 = 1258

///|
const SQU_TO_ROOT : Int32 = 1283

///|
const SQU_ARRIVES : Int32 = 1350

///|
const SQU_TURNS : Int32 = 1388

///|
// where the squirrel stands to tell the dragon, and where it leaves the root
// for the bark, as shares of the root's way out
const SQU_DELIVER : Float = 0.56F

///|
const SQU_BARK : Float = 0.12F

///|
// the top of the climb, a little over the root of the eagle's limb
const SQU_TOP : Float = 13.55F

///|
// where on the limb the squirrel steps off the trunk and where it stops to
// speak to the eagle
const SQU_LIMB_FOOT : Float = 0.11F

///|
const SQU_LIMB_STOP : Float = 0.45F

///|
// where on the trunk the climb starts, a little under the crest of the root
const SQU_FOOT : Float = 3.0F

///|
// where it stops half way down to look about, in the shot of the trunk
const SQU_MID : Float = 5.3F

///|
// the way round the trunk the climb takes at each height: the side the shot of
// the trunk looks at, and past the feet of the limbs between them
let squ_climb_turns : Array[(Float, Float)] = [
  (3.0, 1.37),
  (4.0, 1.8),
  (6.5, 2.44),
  (8.6, 2.0),
  (9.8, 1.72),
  (10.4, 1.64),
  (13.55, 1.64),
]

///|
// the errand's stops as they were last laid out, for the tests
let squ_stops : Array[SquStop] = []

///|
// a table read between its rows
fn squ_between(table : Array[(Float, Float)], x : Float) -> Float {
  let mut out = table[0].1
  for k in 0..<(table.length() - 1) {
    let (x0, y0) = table[k]
    let (x1, y1) = table[k + 1]
    if x >= x0 {
      out = y0 +
        (y1 - y0) * city_max(city_min((x - x0) / (x1 - x0), 1.0F), 0.0F)
    }
  }
  out
}

///|
// the way it faces made a unit long, and its back made square to that
fn squ_square(ahead : Vec3F, back : Vec3F) -> (Vec3F, Vec3F) {
  let facing = o_norm(ahead)
  let flat = o_sub(back, o_scale(facing, s_dot(back, facing)))
  (facing, o_norm(flat))
}

///|
fn squ_stop(tick : Int32, at : Vec3F, ahead : Vec3F, back : Vec3F) -> SquStop {
  let (facing, behind) = squ_square(ahead, back)
  SquStop::{ tick, at, ahead: facing, back: behind, }
}

///|
// on its hind legs: facing `way`, risen by `rise` of a right angle toward
// standing up
fn squ_upright(way : Vec3F, rise : Float) -> Vec3F {
  let level = o_norm(s_v(way.x, 0.0F, way.z))
  o_norm(o_lerp(level, s_v(0.0F, 1.0F, 0.0F), rise))
}

///|
// a point on the top of the root that runs to Hvergelmir, `share` of the way out
fn squ_on_root(root : Array[Vec3F], share : Float) -> Vec3F {
  let at = o_spline(root, share)
  s_v(at.x, at.y + ygg_root_radius(share, bend=0.0F) * 0.8F, at.z)
}

///|
fn squ_on_trunk(height : Float, turn : Float) -> Vec3F {
  let reach = ygg_trunk_radius(height) + SQU_OFF_BARK
  s_v(0.05F + reach * s_cos(turn), height, -2.0F + reach * s_sin(turn))
}

///|
fn squ_on_limb(limb : Array[Vec3F], share : Float) -> Vec3F {
  let at = o_spline(limb, share)
  s_v(at.x, at.y + ygg_limb_radius(share) + 0.12F, at.z)
}

///|
// a place on the root, facing out along it (`sign` +1) or in, its back to the
// sky
fn squ_root_place(
  root : Array[Vec3F],
  share : Float,
  sign : Float,
) -> (Vec3F, Vec3F, Vec3F) {
  let step = 0.004F
  let ahead = o_scale(
    o_sub(
      squ_on_root(root, city_min(share + step, 1.0F)),
      squ_on_root(root, city_max(share - step, 0.0F)),
    ),
    sign,
  )
  (squ_on_root(root, share), ahead, s_v(0.0F, 1.0F, 0.0F))
}

///|
// a place on the trunk's bark, `way` the way it goes: +1 up the trunk, -1 down
// it and 0 round it (`side` then says which way round)
fn squ_trunk_place(
  height : Float,
  turn : Float,
  way : Float,
  side~ : Float = 1.0F,
) -> (Vec3F, Vec3F, Vec3F) {
  let radial = s_v(s_cos(turn), 0.0F, s_sin(turn))
  // the trunk narrows upward and the squirrel's belly is flat: it leans its
  // upper end toward the axis by the trunk's own slope
  let ahead = if way == 0.0F {
    o_scale(s_v(0.0F - s_sin(turn), 0.0F, s_cos(turn)), side)
  } else {
    o_add(s_v(0.0F, way, 0.0F), o_scale(radial, way * -0.1F))
  }
  (squ_on_trunk(height, turn), ahead, radial)
}

///|
// a place on the top of the eagle's limb, facing out along it (`sign` +1) or in
fn squ_limb_place(
  limb : Array[Vec3F],
  share : Float,
  sign : Float,
) -> (Vec3F, Vec3F, Vec3F) {
  let step = 0.004F
  let ahead = o_scale(
    o_sub(
      squ_on_limb(limb, city_min(share + step, 1.0F)),
      squ_on_limb(limb, city_max(share - step, 0.0F)),
    ),
    sign,
  )
  (squ_on_limb(limb, share), ahead, s_v(0.0F, 1.0F, 0.0F))
}

///|
// the stops of a run: `count` + 1 of them from the place at share 0 to the
// place at share 1, `place` saying where each stands; the first is left off
// where the stop before it already stands
fn squ_run(
  stops : Array[SquStop],
  from : Int32,
  to : Int32,
  count : Int32,
  skip~ : Bool,
  place : (Float) -> (Vec3F, Vec3F, Vec3F),
) -> Unit {
  for k in 0..<=count {
    if skip && k == 0 {
      continue
    }
    let (at, ahead, back) = place(Float::from_int(k) / Float::from_int(count))
    stops.push(squ_stop(from + (to - from) * k / count, at, ahead, back))
  }
}

///|
// the errand: every stop of it, the first and the last the same place and the
// same pose, so the loop closes
fn squ_errand(
  root : Array[Vec3F],
  gnaw : Vec3F,
  limb : Array[Vec3F],
  heading : Vec3F,
) -> Array[SquStop] {
  let stops : Array[SquStop] = []
  let sky = s_v(0.0F, 1.0F, 0.0F)
  let spot = squ_on_root(root, SQU_DELIVER)
  let told = squ_upright(o_sub(gnaw, spot), 0.62F)
  let perch = squ_on_limb(limb, SQU_LIMB_STOP)
  let to_eagle = squ_upright(heading, 0.55F)
  let (_, homeward, root_sky) = squ_root_place(root, SQU_DELIVER, -1.0F)
  let (_, outward, _) = squ_root_place(root, SQU_BARK, 1.0F)
  let (_, away, limb_sky) = squ_limb_place(limb, SQU_LIMB_FOOT, 1.0F)
  let (_, inward, _) = squ_limb_place(limb, SQU_LIMB_STOP, -1.0F)
  let turn_top = squ_between(squ_climb_turns, SQU_TOP)
  let over = turn_top + 0.34F
  // at the root by the dragon, up on its hind legs and facing its snout: the
  // eagle's words. Then it turns away through the root's far side and runs in
  // along the root for the trunk
  stops.push(squ_stop(0, spot, told, sky))
  stops.push(squ_stop(SQU_TOLD, spot, told, sky))
  stops.push(squ_stop(SQU_TOLD + 22, spot, s_v(-1.0F, 0.1F, 0.0F), sky))
  stops.push(squ_stop(SQU_TOLD + 45, spot, homeward, root_sky))
  squ_run(stops, SQU_TOLD + 45, SQU_AT_BARK - 40, 5, skip=true, fn(
    share : Float,
  ) {
    squ_root_place(root, SQU_DELIVER + (SQU_BARK - SQU_DELIVER) * share, -1.0F)
  })
  // off the root onto the bark, and up it
  // at the foot of the ash it looks along the bark, the way it will turn as it
  // climbs, and up it goes
  let (bark_at, upward, bark_back) = squ_trunk_place(SQU_FOOT, 1.37F, 1.0F)
  let (_, along, _) = squ_trunk_place(SQU_FOOT, 1.37F, 0.0F)
  stops.push(squ_stop(SQU_AT_BARK, bark_at, upward, bark_back))
  stops.push(squ_stop(SQU_AT_BARK + 26, bark_at, along, bark_back))
  stops.push(squ_stop(SQU_CLIMBS - 14, bark_at, upward, bark_back))
  squ_run(stops, SQU_CLIMBS, SQU_AT_TOP, 12, skip=true, fn(share : Float) {
    let height = SQU_FOOT + (SQU_TOP - SQU_FOOT) * share
    squ_trunk_place(height, squ_between(squ_climb_turns, height), 1.0F)
  })
  // round over the root of the limb and onto its top
  stops.push(
    squ_stop(
      SQU_AT_TOP + 22,
      squ_on_trunk(SQU_TOP, over),
      s_v(0.0F - s_sin(turn_top), 0.0F, s_cos(turn_top)),
      s_v(s_cos(over), 0.0F, s_sin(over)),
    ),
  )
  stops.push(
    squ_stop(SQU_OUT, squ_on_limb(limb, SQU_LIMB_FOOT), away, limb_sky),
  )
  squ_run(stops, SQU_OUT, SQU_AT_EAGLE, 3, skip=true, fn(share : Float) {
    squ_limb_place(
      limb,
      SQU_LIMB_FOOT + (SQU_LIMB_STOP - SQU_LIMB_FOOT) * share,
      1.0F,
    )
  })
  // with the eagle: it lands from its last bound and comes up on its hindlegs
  // facing it, a quarter of a second's turn from the way it was running, and
  // so stands a while; then round and back
  stops.push(squ_stop(SQU_AT_EAGLE + 14, perch, to_eagle, sky))
  stops.push(squ_stop(SQU_LEAVES, perch, to_eagle, sky))
  let across = s_v(0.0F - heading.z, 0.0F, heading.x)
  stops.push(squ_stop(SQU_LEAVES + 25, perch, across, sky))
  stops.push(squ_stop(SQU_BACK_OUT, perch, inward, sky))
  squ_run(stops, SQU_BACK_OUT, SQU_OFF_LIMB - 25, 3, skip=true, fn(
    share : Float,
  ) {
    squ_limb_place(
      limb,
      SQU_LIMB_STOP + (SQU_LIMB_FOOT - SQU_LIMB_STOP) * share,
      -1.0F,
    )
  })
  // off the limb onto the bark and head down it
  stops.push(
    squ_stop(
      SQU_OFF_LIMB,
      squ_on_trunk(SQU_TOP, over),
      s_v(s_sin(turn_top), 0.0F, 0.0F - s_cos(turn_top)),
      s_v(s_cos(over), 0.0F, s_sin(over)),
    ),
  )
  let (_, downward, bark) = squ_trunk_place(SQU_TOP, turn_top, -1.0F)
  stops.push(
    squ_stop(SQU_DOWN, squ_on_trunk(SQU_TOP, turn_top), downward, bark),
  )
  // down the trunk head first, fast; half way it stops and looks about, in
  // the shot of the trunk, then goes on
  squ_run(stops, SQU_DOWN, SQU_AT_MID, 8, skip=true, fn(share : Float) {
    let height = SQU_TOP + (SQU_MID - SQU_TOP) * share
    squ_trunk_place(height, squ_between(squ_climb_turns, height), -1.0F)
  })
  stops.push(
    squ_stop(
      SQU_DOWN_AGAIN,
      squ_on_trunk(SQU_MID, squ_between(squ_climb_turns, SQU_MID)),
      s_v(0.0F, -1.0F, 0.0F),
      s_v(
        s_cos(squ_between(squ_climb_turns, SQU_MID)),
        0.0F,
        s_sin(squ_between(squ_climb_turns, SQU_MID)),
      ),
    ),
  )
  squ_run(stops, SQU_DOWN_AGAIN, SQU_AT_FOOT, 3, skip=true, fn(share : Float) {
    let height = SQU_MID + (SQU_FOOT - SQU_MID) * share
    squ_trunk_place(height, squ_between(squ_climb_turns, height), -1.0F)
  })
  // off the bark onto the root, and out along it to the dragon, where it
  // stands up to answer
  stops.push(squ_stop(SQU_TO_ROOT, squ_on_root(root, SQU_BARK), outward, sky))
  squ_run(stops, SQU_TO_ROOT, SQU_ARRIVES, 5, skip=true, fn(share : Float) {
    squ_root_place(root, SQU_BARK + (SQU_DELIVER - SQU_BARK) * share, 1.0F)
  })
  stops.push(squ_stop(SQU_TURNS, spot, told, sky))
  stops.push(squ_stop(YGG_LOOP, spot, told, sky))
  stops
}

///|
// where the squirrel is at a tick, which way it faces and which way its back
// points, and how fast it goes (units a second). Between two stops it goes
// straight and turns as it goes; the way out of a standstill and the way into
// one ease
fn squ_pose(
  stops : Array[SquStop],
  tick : Int32,
) -> (Vec3F, Vec3F, Vec3F, Float) {
  let last = stops.length() - 1
  let mut k = 0
  while k < last - 1 && tick >= stops[k + 1].tick {
    k += 1
  }
  let here = stops[k]
  let next = stops[k + 1]
  let span = next.tick - here.tick
  let share = city_max(
    city_min(Float::from_int(tick - here.tick) / Float::from_int(span), 1.0F),
    0.0F,
  )
  let stood = fn(a : SquStop, b : SquStop) -> Bool {
    o_length(o_sub(b.at, a.at)) < 0.001F
  }
  let ease = (k > 0 && stood(stops[k - 1], here)) ||
    (k + 1 < last && stood(next, stops[k + 2]))
  let gone = if ease { s_smooth(share) } else { share }
  let turned = s_smooth(share)
  let (facing, behind) = squ_square(
    o_lerp(here.ahead, next.ahead, turned),
    o_lerp(here.back, next.back, turned),
  )
  let speed = o_length(o_sub(next.at, here.at)) * 60.0F / Float::from_int(span)
  (o_lerp(here.at, next.at, gone), facing, behind, speed)
}

///|
// an angle carried on from the one before it: near it, though it may be a
// revolution away
fn squ_unturned(angle : Float, before : Float) -> Float {
  let mut out = angle
  while out - before > 3.1415927F {
    out -= 6.2831853F
  }

  while out - before < -3.1415927F {
    out += 6.2831853F
  }
  out
}

///|
// the squirrel on its bones, with its tracks: where it goes and how it bounds.
// A bound is the forelegs together and the hindlegs together, half a stride
// apart; the body pitches nose up as the hindlegs come forward under it and
// rises as they kick back, the head holds against the pitch and the plume
// trails each in its turn. At either end of the errand it stands up on its
// hindlegs, its forepaws to its chest and its plume raised, and its head goes
// as it speaks; wherever else it stands still it looks about

///|
// the wind's turn of the eagle's limb at a tick, read from the track that
// turns its bone: three small angles about x, y and z
fn squ_wind(state : AppState, track : Int32, tick : Int32) -> Vec3F {
  let samples = call_engine(state, "sampleTracks", [to_js(tick)])
  for index in 0..<js_array_length(samples) {
    let sample = js_array_get(samples, index)
    if js_int(sample, "id") == track {
      return js_vec3(js_get(sample, "value"))
    }
  }
  Vec3F::zero()
}

///|
fn ygg_ratatoskr(
  state : AppState,
  root : Array[Vec3F],
  gnaw : Vec3F,
  perch : YggPerch,
) -> Unit {
  let limb = perch.limb
  let heading = perch.heading
  let plan = squ_skin_plan()
  let (squirrel, bones) = squ_animal_bound(state, plan)
  let stops = squ_errand(root, gnaw, limb, heading)
  squ_stops.clear()
  for stop in stops {
    squ_stops.push(stop)
  }
  let places : Array[JsValue] = []
  let turns : Array[JsValue] = []
  let limbs : Array[Array[JsValue]] = []
  for _slot in 0..<8 {
    limbs.push([])
  }
  let mut phase = 0.0F
  let mut last = Vec3F::zero()
  let mut tick = 0
  while tick <= YGG_LOOP {
    let (stood, facing, behind, speed) = squ_pose(stops, tick)
    let t = Float::from_int(tick)
    // on the limb it goes where the wind takes the limb: the limb's turn
    // about its foot, read off the wind's own track, carries its place and
    // the way it faces, and comes on and off over the limb's root, where the
    // turn moves nothing
    let on_limb = s_sstep(
        Float::from_int(SQU_AT_TOP + 10),
        Float::from_int(SQU_OUT),
        t,
      ) *
      (
        1.0F -
        s_sstep(
          Float::from_int(SQU_OFF_LIMB),
          Float::from_int(SQU_OFF_LIMB + 12),
          t,
        )
      )
    let turn = o_scale(squ_wind(state, perch.sway, tick), on_limb)
    let swung = fn(v : Vec3F) -> Vec3F { o_add(v, o_cross(turn, v)) }
    let (facing, behind) = squ_square(swung(facing), swung(behind))
    let at = o_add(limb[0], swung(o_sub(stood, limb[0])))
    let moving = city_max(city_min(speed / 2.2F, 1.0F), 0.0F)
    // a bound every half unit of the way
    phase += 6.2831853F * speed * (2.0F / 60.0F) / 0.5F
    let still = 1.0F - moving
    // up on its hindlegs while it speaks to the dragon and while it speaks to
    // the eagle
    let at_dragon = city_max(
      s_sstep(
        Float::from_int(SQU_TURNS - 25),
        Float::from_int(SQU_TURNS + 5),
        t,
      ),
      1.0F -
      s_sstep(Float::from_int(SQU_TOLD - 5), Float::from_int(SQU_TOLD + 25), t),
    )
    let at_eagle = s_sstep(
        Float::from_int(SQU_AT_EAGLE - 34),
        Float::from_int(SQU_AT_EAGLE - 10),
        t,
      ) *
      (
        1.0F -
        s_sstep(
          Float::from_int(SQU_LEAVES - 5),
          Float::from_int(SQU_LEAVES + 25),
          t,
        )
      )
    let upright = city_min(at_dragon + at_eagle, 1.0F)
    let look = still *
      (1.0F - upright) *
      (0.4F * s_sin(t * 0.09F) + 0.2F * s_sin(t * 0.23F + 1.0F))
    // the body: pitched with the bound, and lifted off the bark as it kicks
    let pitch = 0.09F * moving * s_sin(phase + 3.1415927F)
    let lift = moving *
      (0.016F + 0.03F * (0.5F + 0.5F * s_sin(2.0F * phase - 1.5707963F)))
    let nose = o_add(
      o_scale(facing, s_cos(pitch)),
      o_scale(behind, s_sin(pitch)),
    )
    let spine = o_sub(
      o_scale(behind, s_cos(pitch)),
      o_scale(facing, s_sin(pitch)),
    )
    // on its hindlegs it stands on its hind paws, which are at the rump end:
    // risen upright about its middle it would sink them, and its rump, into
    // the bark, so it is lifted by what they went down
    let rise = city_max(city_min(nose.y, 1.0F), -1.0F)
    let stand = upright * (0.17F * rise + 0.14F * (1.0F - rise * rise).sqrt())
    let place = o_add(o_add(at, o_scale(behind, lift)), s_v(0.0F, stand, 0.0F))
    places.push(s_key4(Float::from_int(tick), place.x, place.y, place.z))
    let angles = rig_euler(rig_rot_frame(nose, spine, o_cross(nose, spine)))
    last = s_v(
      squ_unturned(angles.x, last.x),
      squ_unturned(angles.y, last.y),
      squ_unturned(angles.z, last.z),
    )
    turns.push(s_key4(Float::from_int(tick), last.x, last.y, last.z))
    // the head holds against the pitch, and nods as it speaks
    limbs[SQU_B_HEAD].push(
      s_key4(
        Float::from_int(tick),
        0.0F,
        look,
        0.0F -
        0.1F * moving * s_sin(phase + 3.1415927F) +
        0.07F * upright * s_sin(t * 0.7F),
      ),
    )
    let reach = s_sin(phase)
    let fore = moving *
      (if reach > 0.0F { 0.45F * reach } else { 0.2F * reach }) +
      0.9F * upright
    for slot in [SQU_B_FORE_A, SQU_B_FORE_B] {
      limbs[slot].push(s_key4(Float::from_int(tick), 0.0F, 0.0F, fore))
    }
    let kick = s_sin(phase + 2.6415927F)
    let hind = moving * (if kick > 0.0F { 0.5F * kick } else { 0.22F * kick }) -
      0.25F * upright
    for slot in [SQU_B_HIND_A, SQU_B_HIND_B] {
      limbs[slot].push(s_key4(Float::from_int(tick), 0.0F, 0.0F, hind))
    }
    limbs[SQU_B_PLUME].push(
      s_key4(
        Float::from_int(tick),
        0.0F,
        0.25F * moving * s_sin(phase - 0.8F),
        0.22F * moving * s_sin(phase + 3.1415927F) -
        0.5F * upright +
        0.1F * still * (1.0F - upright) * s_sin(t * 0.05F),
      ),
    )
    limbs[SQU_B_TIP].push(
      s_key4(
        Float::from_int(tick),
        0.0F,
        0.35F * moving * s_sin(phase - 1.9F),
        0.32F * moving * s_sin(phase + 3.6415927F) - 0.35F * upright,
      ),
    )
    tick += 2
  }
  s_track_keys(
    state,
    90,
    squirrel,
    "position",
    "loop",
    "linear",
    YGG_LOOP,
    places,
  )
  s_track_keys(
    state,
    91,
    squirrel,
    "rotation",
    "loop",
    "linear",
    YGG_LOOP,
    turns,
  )
  for slot in 1..<8 {
    s_track_keys(
      state,
      92 + slot,
      from_js(bones[slot]),
      "rotation",
      "loop",
      "linear",
      YGG_LOOP,
      limbs[slot],
    )
  }
}

///|
// the errand's stops for the tests: ten numbers a stop, its tick, where it
// stands, the way it faces and the way its back points
#export_name("squ_route_debug")
pub fn squ_route_debug() -> JsValue {
  let out : Array[Float] = []
  for stop in squ_stops {
    for
      value in [
        Float::from_int(stop.tick),
        stop.at.x,
        stop.at.y,
        stop.at.z,
        stop.ahead.x,
        stop.ahead.y,
        stop.ahead.z,
        stop.back.x,
        stop.back.y,
        stop.back.z,
      ] {
      out.push(value)
    }
  }
  to_js(js_array_from(out))
}

///|
// where the squirrel is at a tick: the place, the way it faces, the way its
// back points and its speed
#export_name("squ_pose_debug")
pub fn squ_pose_debug(tick : Int32) -> JsValue {
  let (at, facing, behind, speed) = squ_pose(squ_stops, tick)
  to_js(
    js_array_from([
      at.x,
      at.y,
      at.z,
      facing.x,
      facing.y,
      facing.z,
      behind.x,
      behind.y,
      behind.z,
      speed,
    ]),
  )
}
