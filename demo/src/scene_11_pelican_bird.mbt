///|
// The pelican is one mesh whose every surface reads the skin atlas. This file
// writes it as a function of the tick, the bind pose and the reference the
// skeleton is checked against; the skeleton itself is in the rig file.

///|
// a tube of `sides` around a spine with its frame, open at both ends, reading
// one region of the skin atlas from `v_from` to `v_to` round the tube
fn pel_sink_tube(
  sink : MeshSink,
  spine : Array[Vec3F],
  axis_a : Array[Vec3F],
  axis_b : Array[Vec3F],
  radii : Array[Float],
  sides : Int32,
  region : Int32,
  flip_b : Bool,
  v_from~ : Float = 0.0F,
  v_to~ : Float = 1.0F,
) -> Unit {
  let last = spine.length() - 1
  s_tube(sink, spine, axis_a, axis_b, radii, sides, fn(i : Int32, j : Int32) {
    let b = v_from +
      (v_to - v_from) * Float::from_int(j) / Float::from_int(sides)
    pel_skin_uv(
      region,
      Float::from_int(i) / Float::from_int(last),
      if flip_b {
        1.0F - b
      } else {
        b
      },
    )
  })
}

///|
// a sphere as rings from one pole to the other, reading one region of the
// skin atlas
fn pel_sink_ball(
  sink : MeshSink,
  centre : Vec3F,
  radii : Vec3F,
  rot : MeshRot,
  segments : Int32,
  rings : Int32,
  region : Int32,
) -> Unit {
  s_ball(sink, centre, radii, rot, segments, rings, fn(i : Int32, j : Int32) {
    pel_skin_uv(
      region,
      Float::from_int(j) / Float::from_int(segments),
      Float::from_int(i) / Float::from_int(rings),
    )
  })
}

///|
priv struct PelPose {
  time : Float
  body : MeshRot
  lift : Float
  head : MeshRot
  head_rest : Vec3F
  jaw : Float
  pouch : Float
  tail_yaw : Float
  flutter : Float
  lid : Float
}

///|
// the eyelid's travel, 0 open and 1 shut: four blinks per loop, one of them double
fn pel_blink(t : Float) -> Float {
  s_bump(t, 95.0F, 5.0F) +
  s_bump(t, 296.0F, 5.0F) +
  s_bump(t, 314.0F, 4.0F) +
  s_bump(t, 640.0F, 5.0F)
}

///|
// every term is periodic in the loop, and the one-off gestures (a glance down
// at the camera, a squawk) live inside their own windows. The torso bobs twice
// per pedal turn and the head holds steadier than the body it rides on.
fn pel_bird_pose(tick : Int32) -> PelPose {
  let loop_tick = tick % PEL_LOOP
  let t = Float::from_int(
    if loop_tick < 0 {
      loop_tick + PEL_LOOP
    } else {
      loop_tick
    },
  )
  // one pedal stroke per 45 ticks
  let phi = 6.2831853F * t / 45.0F
  let turn = 6.2831853F * t / Float::from_int(PEL_LOOP)
  let glance = s_bump(t, 180.0F, 110.0F)
  let squawk = s_bump(t, 520.0F, 40.0F)
  let body = s_rot_mul(
    s_rot_mul(
      s_rot_axis(1, 0.012F * s_sin(phi + 0.8F)),
      s_rot_axis(0, 0.024F * s_sin(phi)),
    ),
    s_rot_axis(2, 0.014F * s_sin(2.0F * phi + 0.5F)),
  )
  let turn_yaw = 0.10F * s_sin(turn + 0.7F) + 0.55F * glance
  let turn_roll = 0.26F * glance - 0.16F * squawk
  let turn_pitch = 0.05F * s_sin(2.0F * phi + 1.0F) + 0.04F * s_sin(turn + 2.0F)
  let head_turn = s_rot_mul(
    s_rot_mul(s_rot_axis(1, turn_yaw), s_rot_axis(2, turn_roll)),
    s_rot_axis(0, turn_pitch),
  )
  PelPose::{
    time: t,
    body,
    lift: 0.014F * s_cos(2.0F * phi),
    head: s_rot_mul(body, head_turn),
    head_rest: s_v(
      0.40F,
      2.06F + 0.008F * s_sin(2.0F * phi + 0.6F) + 0.02F * squawk,
      0.012F * glance,
    ),
    jaw: squawk,
    pouch: 1.0F + 0.06F * s_sin(2.0F * phi - 1.3F) + 0.10F * squawk,
    tail_yaw: 0.09F * s_sin(2.0F * phi + 1.2F) +
    0.06F * s_sin(2.0F * turn + 0.4F),
    flutter: s_sin(6.2831853F * t / 45.0F),
    lid: pel_blink(t),
  }
}

///|
// a rest-pose point of the torso moved by the body: a small rotation about the
// hips and the twice-per-revolution lift
fn pel_pose_place(pose : PelPose, point : Vec3F) -> Vec3F {
  vector_add(
    s_rot_about(pose.body, s_v(-0.12F, 1.03F, 0.0F), point),
    s_v(0.0F, pose.lift, 0.0F),
  )
}

///|
// a rest-pose direction of the torso
fn pel_pose_dir(pose : PelPose, direction : Vec3F) -> Vec3F {
  s_rot_apply(pose.body, direction)
}

///|
// a rest-pose point of the head: the head turns about its own centre
fn pel_pose_head(pose : PelPose, point : Vec3F) -> Vec3F {
  vector_add(
    pel_pose_place(pose, pose.head_rest),
    s_rot_apply(pose.head, vector_sub(point, pose.head_rest)),
  )
}

///|
// a rest-pose direction of the head
fn pel_pose_head_dir(pose : PelPose, direction : Vec3F) -> Vec3F {
  s_rot_apply(pose.head, direction)
}

///|
// the bird's mesh on its own, for the tests: counts, any non-finite value, the
// floats, and where each piece of the vertex order begins
#export_name("pel_bird_debug")
pub fn pel_bird_debug(tick : Int32) -> JsValue {
  let sink = s_sink_new(9000 * 8, true)
  let starts : Array[Int32] = []
  pel_bird_walk(sink, tick, fn(_piece : Int32, start : Int32) -> Unit {
    starts.push(start)
  })
  let bad : Array[JsValue] = []
  let count = sink.cursor / 8
  for v in 0..<count {
    for c in 0..<8 {
      let value = float_get(sink.data, v * 8 + c)
      if value - value != 0.0F {
        let entry : Array[Float] = [Float::from_int(v), Float::from_int(c)]
        for k in 0..<8 {
          entry.push(float_get(sink.data, v * 8 + k))
        }
        bad.push(to_js(js_array_from(entry)))
      }
    }
  }
  let out = js_object_new()
  js_set(out, "vertices", to_js(count))
  js_set(out, "indices", to_js(sink.indices.length()))
  js_set(out, "bad", to_js(js_array_from(bad)))
  js_set(out, "data", to_js(sink.data))
  js_set(out, "starts", to_js(js_array_from(starts)))
  to_js(out)
}
