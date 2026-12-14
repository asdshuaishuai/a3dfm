///|
// The eagle in the ash's highest branches (built by the sculpting pipeline,
// `scene_14_eagle_body.mbt` and its skin) and the hawk Veðrfölnir between its
// eyes; and Ratatoskr the squirrel, who runs up and down the trunk between the
// eagle and the dragon with the words each has for the other

///|
// the eagle on its perch: one mesh off the sculpting pipeline, its skin bound
// to it, turned on the spot to face along its branch
fn ygg_eagle(state : AppState, perch : Vec3F, heading : Vec3F) -> Unit {
  let plan = eag_skin_plan()
  let mesh = s_sink_upload(state, "ygg-eagle", capacity=16000, fn(
    sink : MeshSink,
  ) {
    eag_bird_write(sink, plan)
  })
  // the rest frame runs ahead along +x; a turn about y carries it onto the
  // heading. The bird is built the size of a sea eagle and set out EAG_SIZE
  // times over: the eagle of the myth, from the top of the branch up
  let yaw = s_atan2(0.0F - heading.z, heading.x)
  let id = s_spawn_mesh(
    state,
    mesh,
    perch,
    s_v(EAG_SIZE, EAG_SIZE, EAG_SIZE),
    s_v(0.0F, yaw, 0.0F),
    0xFFFFFF,
    label="eagle-vedrfolnir",
  )
  s_mat(state, id, 0.0F, 0.75F, scatter=0.25F)
  skin_bind(state, plan, "ygg-eagle-skin", id)
}

///|
// Ratatoskr on the trunk, head down the bark and belly to it, under a holder on
// the trunk's axis that turns one way while the squirrel runs down and the
// other while it runs up, so its head stays toward the way it goes. Its frame:
// out from the bark is +x, down the trunk is -y
fn ygg_ratatoskr(state : AppState) -> Unit {
  let holder = s_spawn(
    state,
    "orb",
    s_v(0.05F, 0.0F, -2.0F),
    Vec3F::one(),
    Vec3F::zero(),
    0,
    label="ratatoskr-run",
  )
  engine_do(state, "opacityMode", [to_js(holder), to_js("hidden")])
  // made the way the pelican was: every part a surface through rings reading
  // its own rectangle of one skin, in a rest frame of its own (ahead, up,
  // right) whose origin is the middle of its hold on the bark, turned a quarter
  // turn about its right axis: its back faces out from the trunk and its head
  // runs down it, and at twice its size its paws are on the bark
  let plan = squ_skin_plan()
  let mesh = s_sink_upload(state, "ygg-squirrel", capacity=9000, fn(
    sink : MeshSink,
  ) {
    squ_animal_write(sink, plan)
  })
  let squirrel = s_spawn_mesh(
    state,
    mesh,
    Vec3F::zero(),
    s_v(2.0F, 2.0F, 2.0F),
    s_v(0.0F, 0.0F, -1.5707963F),
    0xFFFFFF,
    label="ratatoskr",
  )
  s_mat(state, squirrel, 0.0F, 0.85F, scatter=0.25F)
  skin_bind(state, plan, "ygg-squirrel-skin", squirrel)
  engine_do(state, "parent", [to_js(squirrel), to_js(holder)])
  // the turn begins where the trunk faces the shot that looks at it
  let turns : Array[JsValue] = []
  for step in 0..<=24 {
    let share = if step <= 12 {
      Float::from_int(step) / 12.0F
    } else {
      Float::from_int(24 - step) / 12.0F
    }
    turns.push(
      s_key4(Float::from_int(step * 60), 0.0F, 1.92F + share * 12.566371F, 0.0F),
    )
  }
  s_track_keys(state, 90, holder, "rotation", "loop", "linear", YGG_LOOP, turns)
  let runs : Array[JsValue] = []
  for step in 0..<=48 {
    let share = if step <= 24 {
      s_smooth(Float::from_int(step) / 24.0F)
    } else {
      s_smooth(Float::from_int(48 - step) / 24.0F)
    }
    let height = 2.6F + share * 4.4F
    runs.push(
      s_key4(
        Float::from_int(step * 30),
        ygg_trunk_radius(height) + 0.17F,
        height,
        0.0F,
      ),
    )
  }
  s_track_keys(
    state,
    91,
    squirrel,
    "position",
    "loop",
    "linear",
    YGG_LOOP,
    runs,
  )
  // It faces the way it runs: head up the trunk over the first half of the
  // loop and head down over the second. On bark a squirrel turns about the
  // line straight out of the bark, its back to the bark's outside all the way
  // round, so the turn is the roll about that line — the first angle of its
  // rest frame's turn — from half a turn (head up) to none (head down). It
  // turns where its run has come to rest, at the top and at the foot
  let facings : Array[JsValue] = []
  // The last angle is the turn about the line along the bark that lays the
  // belly against the trunk's taper (`SQU_TILT`): with the roll at half a turn
  // it is subtracted from the quarter turn, with the roll at none added to it
  for
    (tick, roll, lean) in [
      (0, SQU_FACE_UP, -SQU_TILT),
      (690, SQU_FACE_UP, -SQU_TILT),
      (735, 0.0F, SQU_TILT),
      (1410, 0.0F, SQU_TILT),
      (YGG_LOOP, SQU_FACE_UP, -SQU_TILT),
    ] {
    facings.push(s_key4(Float::from_int(tick), roll, 0.0F, -1.5707963F + lean))
  }
  s_track_keys(
    state,
    92,
    squirrel,
    "rotation",
    "loop",
    "linear",
    YGG_LOOP,
    facings,
  )
}
