///|
fn finding_text(finding : JsValue) -> String {
  let rule = js_string(finding, "rule")
  let first = js_int(finding, "a")
  let second = js_int(finding, "b")
  let pair = if second > 0 {
    "实体 #\{first} 与 #\{second}"
  } else {
    "实体 #\{first}"
  }
  match rule {
    "overlap" => "穿插  \{pair}  深度 \{fixed2(js_float(finding, "depth"))}"
    "floating" =>
      "悬空  \{pair}  离支撑面 \{fixed2(js_float(finding, "depth"))}"
    "outOfBounds" =>
      "越界  \{pair}  低于地面 \{fixed2(js_float(finding, "depth"))}"
    "emitterInside" => "发射器埋没  \{pair}"
    _ =>
      "位移突变  实体 #\{first}  轨道 #\{second}  速度 \{fixed2(js_float(finding, "value"))}/s"
  }
}

///|
fn physics_report_text(findings : JsValue) -> String {
  let count = js_array_length(findings)
  let mut text = if count == 0 {
    "未发现物理规则问题"
  } else {
    "\{count} 条发现"
  }
  for index in 0..<count {
    text += "\n\{finding_text(js_array_get(findings, index))}"
  }
  text
}

///|
fn run_physics_check(state : AppState) -> JsValue {
  let findings = call_engine(state, "checkPhysics", [])
  state.physics = findings
  dom_set_text(state.physics_text, physics_report_text(findings))
  findings
}

///|
fn physics_cube(
  state : AppState,
  position : Vec3F,
  size : Float,
  color : Int32,
  is_static : Bool,
) -> Int32 {
  let spawned = call_engine(state, "spawn", [
    to_js(
      spawn_config(
        "cube",
        position,
        Vec3F::{ x: size, y: size, z: size, },
        Vec3F::zero(),
        color,
      ),
    ),
  ])
  let id = js_int(spawned, "lastSpawned")
  let collider = js_object_new()
  js_set(collider, "target", to_js(id))
  js_set(collider, "kind", to_js("box"))
  js_set(collider, "isStatic", to_js(if is_static { 1 } else { 0 }))
  engine_do(state, "collider", [to_js(collider)])
  id
}

///|
fn run_physics_demo(state : AppState) -> JsValue {
  stop_playback(state)
  ignore(
    transact(state, fn() -> Unit {
      engine_do(state, "reset", [to_js(30)])
      ignore(
        physics_cube(
          state,
          Vec3F::{ x: 0.0F, y: 0.5F, z: 0.0F, },
          0.5F,
          0x26344A,
          true,
        ),
      )
      ignore(
        physics_cube(
          state,
          Vec3F::{ x: 0.0F, y: 1.5F, z: 0.0F, },
          0.5F,
          0x9CF27D,
          false,
        ),
      )
      ignore(
        physics_cube(
          state,
          Vec3F::{ x: 0.0F, y: 2.5F, z: 0.0F, },
          0.5F,
          0x9CF27D,
          false,
        ),
      )
      ignore(
        physics_cube(
          state,
          Vec3F::{ x: -2.0F, y: 1.5F, z: 0.0F, },
          0.5F,
          0xFFB86B,
          false,
        ),
      )
      ignore(
        physics_cube(
          state,
          Vec3F::{ x: 2.0F, y: 0.2F, z: 0.0F, },
          0.5F,
          0xFF7AA2,
          false,
        ),
      )
      let jumper = physics_cube(
        state,
        Vec3F::{ x: 0.0F, y: 1.75F, z: -2.5F, },
        0.5F,
        0x79D8FF,
        false,
      )
      engine_do(state, "track", [
        to_js(
          key_track(
            1,
            jumper,
            "position",
            [(0, 0.0F, 1.75F, -2.5F), (12, 3.0F, 1.75F, -2.5F)],
            "clamp",
            "linear",
            12,
          ),
        ),
      ])
      let buried = call_engine(state, "spawn", [
        to_js(
          spawn_config(
            "orb",
            Vec3F::{ x: 0.0F, y: 0.9F, z: 0.0F, },
            Vec3F::{ x: 0.05F, y: 0.05F, z: 0.05F, },
            Vec3F::zero(),
            0xFFFFFF,
          ),
        ),
      ])
      let emitter = js_object_new()
      js_set(emitter, "target", js_get(buried, "lastSpawned"))
      js_set(emitter, "count", to_js(8))
      js_set(emitter, "speed", to_js(1.0F))
      js_set(emitter, "life", to_js(30))
      js_set(emitter, "period", to_js(30))
      js_set(emitter, "seed", to_js(1))
      engine_do(state, "emitter", [to_js(emitter)])
      engine_do(state, "camera", [
        to_js(vec3_array(Vec3F::{ x: 6.0F, y: 4.0F, z: 8.0F, })),
        to_js(vec3_array(Vec3F::{ x: 0.0F, y: 0.8F, z: -0.5F, })),
      ])
    }),
  )
  ignore(draw_state(state, false))
  run_physics_check(state)
}
