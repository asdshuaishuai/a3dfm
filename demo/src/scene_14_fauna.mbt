///|
// The eagle in the ash's highest branches (built by the sculpting pipeline,
// `scene_14_eagle_body.mbt` and its skin) and the hawk Veðrfölnir between its
// eyes. The eagle has no name in the sources: Hræsvelgr is a giant at heaven's
// end (Vafþrúðnismál 37), not this bird. Ratatoskr is in
// `scene_14_ratatoskr.mbt`

///|
// where the eagle's head turns from: the foot of its neck in the rest frame,
// and the line its neck runs along
fn eag_neck() -> Vec3F {
  s_v(0.175F, 0.74F, 0.0F)
}

///|
fn eag_neck_line() -> Vec3F {
  s_v(0.414F, 0.91F, 0.0F)
}

///|
// the eagle's glances over the loop: the tick, the turn of its head about the
// upright through the top of its neck (positive toward its left) and its nod
// (positive, the beak up). A bird on a perch holds its head still and moves
// it in quick turns: it looks away and back, and when the squirrel comes out
// along its limb with the dragon's answer it turns its head right round and
// down to it, and follows it a while as it goes back to the trunk. In the
// shot of the eagle it looks back over its shoulder, down the trunk the
// squirrel went down, and round to the front again before the loop closes.
// The keys are set to the squirrel's errand (`scene_14_ratatoskr.mbt`): it
// has its head turned to it from 545, while the squirrel comes out along the
// limb (605-670) and stands before it (670-750).
// (The first turned the head about the line of the neck, which leans up and
// ahead: a turn about so steep an axis carries the beak up with it, and the
// eagle looked at the sky over its back while the squirrel stood below it)
let eag_glances : Array[(Int32, Float, Float)] = [
  (0, 0.0F, 0.0F),
  (60, 0.0F, 0.0F),
  (68, 0.6F, 0.05F),
  (150, 0.6F, 0.05F),
  (158, -0.3F, 0.0F),
  (260, -0.3F, 0.0F),
  (268, 0.2F, -0.1F),
  (330, 0.2F, -0.1F),
  (338, -0.6F, -0.25F),
  (470, -0.6F, -0.25F),
  (545, -3.1415927F, -0.22F),
  (750, -3.1415927F, -0.22F),
  (782, -2.9F, -0.4F),
  (840, -2.9F, -0.4F),
  (852, 0.1F, 0.0F),
  (900, 0.1F, 0.0F),
  (916, 0.7F, 0.1F),
  (1010, 0.7F, 0.1F),
  (1024, -0.2F, -0.05F),
  (1176, -0.2F, -0.05F),
  (1188, 0.9F, 0.0F),
  (1240, 0.9F, 0.0F),
  (1252, -0.65F, -0.1F),
  (1300, -0.65F, -0.1F),
  (1314, -2.5F, -0.5F),
  (1366, -2.5F, -0.5F),
  (1394, -0.2F, -0.05F),
  (1428, 0.0F, 0.0F),
  (1440, 0.0F, 0.0F),
]

///|
// the eagle on its perch: one mesh off the sculpting pipeline, its skin bound
// to it, turned on the spot to face along its branch; its head and all that
// stands on it, the hawk between its eyes, on a bone at the foot of its neck
fn ygg_eagle(state : AppState, perch : YggPerch) -> Unit {
  let plan = eag_skin_plan()
  let sink = s_sink_new(200000, true)
  eag_bird_write(sink, plan)
  // the head and the top of the neck follow the head's bone, the neck giving
  // to the body's bone over a short span below them, as a bird's neck turns
  // mostly in its upper half; and only what lies near the line of the neck or
  // forward of the shoulders follows it, the wings joining the body below (the
  // bill stands off the line of the neck, and a bill half on the head's bone
  // stretches into a streak when the head turns round)
  let neck = eag_neck()
  let line = eag_neck_line()
  let mesh = skin_bound(sink, 0, 1, fn(point : Vec3F) {
    let reach = o_sub(point, neck)
    let ahead = s_dot(reach, line)
    let off = o_length(o_sub(reach, o_scale(line, ahead)))
    let wide = city_max(ahead - 0.06F, 0.0F) * 0.8F
    s_sstep(0.0F, 0.05F, ahead) *
    city_max(
      1.0F - s_sstep(0.12F + wide, 0.17F + wide, off),
      s_sstep(0.2F, 0.24F, point.x),
    )
  })
  let mesh_id = folk_mesh_id(state, "ygg-eagle", mesh)
  // the rest frame runs ahead along +x; a turn about y carries it onto the
  // heading. The bird is built the size of a sea eagle and set out EAG_SIZE
  // times over: the eagle of the myth, from the top of the branch up. It
  // hangs on the bone the wind turns the limb on, placed against the limb's
  // foot where the bone stands, so its feet stay on the bark as the limb
  // sways under them
  let yaw = s_atan2(0.0F - perch.heading.z, perch.heading.x)
  let id = s_spawn_mesh(
    state,
    mesh_id,
    o_sub(perch.at, perch.limb[0]),
    s_v(EAG_SIZE, EAG_SIZE, EAG_SIZE),
    s_v(0.0F, yaw, 0.0F),
    0xFFFFFF,
    label="eagle",
  )
  engine_do(state, "parent", [to_js(id), to_js(perch.wind)])
  s_mat(state, id, 0.0F, 0.75F, scatter=0.25F)
  skin_bind(state, plan, "ygg-eagle-skin", id)
  let head = ygg_bone(state, id, neck, "eagle-head")
  folk_skin(state, mesh_id, [to_js(id), to_js(head)], mesh)
  // the glances: a turn about the upright through the top of the neck, then
  // the nod about the head's own line from side to side
  let keys : Array[JsValue] = []
  let mut last = Vec3F::zero()
  for (tick, turn, nod) in eag_glances {
    let turned = rig_rot_unit(s_v(0.0F, 1.0F, 0.0F), turn)
    let c0 = s_v(turned.ax, turned.bx, turned.cx)
    let c1 = s_v(turned.ay, turned.by, turned.cy)
    let c2 = s_v(turned.az, turned.bz, turned.cz)
    let nose = o_add(o_scale(c0, s_cos(nod)), o_scale(c1, s_sin(nod)))
    let crown = o_sub(o_scale(c1, s_cos(nod)), o_scale(c0, s_sin(nod)))
    let angles = rig_euler(rig_rot_frame(nose, crown, c2))
    last = s_v(
      squ_unturned(angles.x, last.x),
      squ_unturned(angles.y, last.y),
      squ_unturned(angles.z, last.z),
    )
    keys.push(s_key4(Float::from_int(tick), last.x, last.y, last.z))
  }
  s_track_keys(state, 80, head, "rotation", "loop", "linear", YGG_LOOP, keys)
}
