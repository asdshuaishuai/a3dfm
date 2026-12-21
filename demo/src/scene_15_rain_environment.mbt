///|
priv struct RainEnvStaticBatch {
  key : String
  label : String
  colour : Int32
  metallic : Float
  roughness : Float
  emissive : Float
  clearcoat : Float
  texture : Int32
  emissive_texture : Int32
  normal_texture : Int32
  parts : Array[JsObject]
}

///|
fn rain_env_static_add(
  batches : Array[RainEnvStaticBatch],
  key : String,
  label : String,
  mesh : Int32,
  at : Vec3F,
  scale : Vec3F,
  yaw : Float,
  colour : Int32,
  metallic~ : Float = 0.0F,
  roughness~ : Float = 0.85F,
  emissive~ : Float = 0.0F,
  clearcoat~ : Float = 0.0F,
  texture~ : Int32 = 0,
  emissive_texture~ : Int32 = 0,
  normal_texture~ : Int32 = 0,
) -> Unit {
  let mut found = -1
  for index in 0..<batches.length() {
    if batches[index].key == key {
      found = index
    }
  }
  if found < 0 {
    batches.push(RainEnvStaticBatch::{
      key,
      label,
      colour,
      metallic,
      roughness,
      emissive,
      clearcoat,
      texture,
      emissive_texture,
      normal_texture,
      parts: [],
    })
    found = batches.length() - 1
  }
  batches[found].parts.push(
    s_merge_part(mesh, at, scale, rot=s_v(0.0F, yaw, 0.0F)),
  )
}

///|
fn rain_env_static_beam(
  batches : Array[RainEnvStaticBatch],
  key : String,
  mesh : Int32,
  from : Vec3F,
  to : Vec3F,
  width : Float,
  depth : Float,
) -> Unit {
  let delta = vector_sub(to, from)
  let length = rig_length(delta)
  if length < 1.0e-5F {
    return
  }
  let rotation = rig_euler(rig_carry(s_v(0.0F, 1.0F, 0.0F), delta))
  let centre = s_lerp(from, to, 0.5F)
  for batch in batches {
    if batch.key == key {
      batch.parts.push(
        s_merge_part(mesh, centre, s_v(width, length, depth), rot=rotation),
      )
      return
    }
  }
  abort("missing rain static batch \{key}")
}

///|
fn rain_env_static_flush(
  state : AppState,
  batches : Array[RainEnvStaticBatch],
) -> Unit {
  for batch in batches {
    let mut start = 0
    let mut chunk = 0
    while start < batch.parts.length() {
      let end = if start + 192 < batch.parts.length() {
        start + 192
      } else {
        batch.parts.length()
      }
      let parts : Array[JsObject] = []
      for index in start..<end {
        parts.push(batch.parts[index])
      }
      let mesh = s_mesh(
        state,
        "rain-static-batch-\{batch.key}-\{chunk}",
        s_merge_spec(parts),
      )
      let suffix = if chunk == 0 { "" } else { "_\{chunk}" }
      let entity = s_spawn_mesh(
        state,
        mesh,
        Vec3F::zero(),
        Vec3F::one(),
        Vec3F::zero(),
        batch.colour,
        label="rain-static-\{batch.label}\{suffix}",
      )
      s_mat(
        state,
        entity,
        batch.metallic,
        batch.roughness,
        emissive=batch.emissive,
        clearcoat=batch.clearcoat,
      )
      if batch.texture > 0 {
        engine_do(state, "texture", [to_js(entity), to_js(batch.texture)])
      }
      if batch.emissive_texture > 0 {
        engine_do(state, "emissiveTexture", [
          to_js(entity),
          to_js(batch.emissive_texture),
        ])
      }
      if batch.normal_texture > 0 {
        engine_do(state, "normalTexture", [
          to_js(entity),
          to_js(batch.normal_texture),
        ])
      }
      start = end
      chunk += 1
    }
  }
}

///|
fn rain_env_road_x(z : Float) -> Float {
  0.62F * s_sin(z * 0.11F) + 0.16F * s_sin(z * 0.23F + 0.7F)
}

///|
fn rain_env_road_yaw(z : Float) -> Float {
  let dx = 0.62F * 0.11F * s_cos(z * 0.11F) +
    0.16F * 0.23F * s_cos(z * 0.23F + 0.7F)
  s_atan2(dx, 1.0F)
}

///|
fn rain_env_road_point(z : Float, offset : Float, y : Float) -> Vec3F {
  let yaw = rain_env_road_yaw(z)
  s_v(rain_env_road_x(z) + s_cos(yaw) * offset, y, z - s_sin(yaw) * offset)
}

///|
fn rain_env_road_mesh(state : AppState) -> Int32 {
  s_sink_upload(
    state,
    "rain-static-road",
    fn(sink : MeshSink) {
      let rows : Array[Array[Vec3F]] = []
      let backs : Array[Vec3F] = []
      for index in 0..<=64 {
        let z = -16.0F + 32.0F * Float::from_int(index) / 64.0F
        let centre = rain_env_road_point(z, 0.0F, 0.0F)
        rows.push([
          rain_env_road_point(z, -4.0F, 0.0F),
          rain_env_road_point(z, -2.0F, 0.012F),
          rain_env_road_point(z, 0.0F, 0.032F),
          rain_env_road_point(z, 2.0F, 0.012F),
          rain_env_road_point(z, 4.0F, 0.0F),
        ])
        backs.push(s_v(centre.x, -1.0F, centre.z))
      }
      s_loft(sink, rows, backs, false, fn(index : Int32, side : Int32) {
        (Float::from_int(side) * 0.5F, Float::from_int(index) * 0.1875F)
      })
    },
    capacity=384,
  )
}

///|
// the light pool a sodium lamp under the deck leaves on the ground: amber, falling off from
// the middle to nothing at the rim of the quad it is mapped on
fn rain_env_soffit_lights(state : AppState) -> Int32 {
  s_upload_bytes_cached(
    state,
    "rain-static-underpass-pool",
    32,
    32,
    @core.TEXTURE_WRAP_CLAMP,
    fn() -> JsUint8Array {
      let data = js_u8_array_new(32 * 32 * 4)
      let mut at = 0
      for y in 0..<32 {
        let v = Float::from_int(y) / 31.0F * 2.0F - 1.0F
        for x in 0..<32 {
          let u = Float::from_int(x) / 31.0F * 2.0F - 1.0F
          let mut fall = 1.0F - (u * u + v * v)
          if fall < 0.0F {
            fall = 0.0F
          }
          fall = fall * fall
          u8_set(data, at, rain_byte(255.0F * fall))
          u8_set(data, at + 1, rain_byte(186.0F * fall))
          u8_set(data, at + 2, rain_byte(118.0F * fall))
          u8_set(data, at + 3, 255)
          at += 4
        }
      }
      data
    },
  )
}

///|
fn rain_env_puddle_mesh(state : AppState) -> Int32 {
  s_sink_upload(
    state,
    "rain-static-puddles",
    fn(sink : MeshSink) {
      let up = s_v(0.0F, 1.0F, 0.0F)
      for index in 0..<12 {
        let z = -14.2F +
          Float::from_int(index) * 2.55F +
          (rain_hash(index, 1, 811) - 0.5F) * 0.7F
        let lane = if index % 2 == 0 { -1.65F } else { 1.55F }
        let offset = lane + (rain_hash(index, 2, 813) - 0.5F) * 0.3F
        let centre = rain_env_road_point(z, offset, 0.009F)
        let turn = s_rot_axis(1, rain_env_road_yaw(z))
        let sides = 18
        let base = sink.cursor / 8
        s_sink_vertex(sink, centre, up, 0.5F, 0.5F)
        for side in 0..<sides {
          let angle = 6.2831853F *
            Float::from_int(side) /
            Float::from_int(sides)
          let jag = 0.78F + rain_hash(index, side, 821) * 0.22F
          let radius_x = (0.55F + rain_hash(index, 2, 823) * 0.35F) * jag
          let radius_z = (0.9F + rain_hash(index, 3, 827) * 0.6F) * jag
          let radial = s_v(
            s_cos(angle) * radius_x,
            0.0F,
            s_sin(angle) * radius_z,
          )
          let point = vector_add(centre, s_rot_apply(turn, radial))
          s_sink_vertex(
            sink,
            point,
            up,
            0.5F + s_cos(angle) * 0.5F,
            0.5F + s_sin(angle) * 0.5F,
          )
        }
        for side in 0..<sides {
          let next = if side + 1 < sides { side + 1 } else { 0 }
          s_sink_tri(sink, base, base + 1 + next, base + 1 + side)
        }
      }
    },
    capacity=256,
  )
}

///|
fn rain_env_asphalt_height(u : Float, v : Float) -> Float {
  @core.tile_noise_smooth(u, v, 24, 24, 151) * 0.55F +
  @core.tile_noise_smooth(u, v, 64, 64, 307) * 0.3F +
  @core.tile_noise_smooth(u, v, 128, 128, 409) * 0.15F
}

///|
fn rain_env_asphalt_textures(state : AppState) -> (Int32, Int32, Int32) {
  let albedo = s_upload_bytes_cached(
    state,
    "rain-static-asphalt-albedo",
    256,
    256,
    @core.TEXTURE_WRAP_REPEAT,
    fn() -> JsUint8Array {
      let data = js_u8_array_new(256 * 256 * 4)
      let mut at = 0
      for y in 0..<256 {
        let v = Float::from_int(y) / 256.0F
        for x in 0..<256 {
          let u = Float::from_int(x) / 256.0F
          let broad = rain_env_asphalt_height(u, v)
          let grain = @core.tile_noise_smooth(u, v, 96, 96, 233)
          let speck = rain_hash(x, y, 17)
          let value = 16.0F + broad * 18.0F + grain * 7.0F + speck * 3.0F
          u8_set(data, at, rain_byte(value * 0.76F))
          u8_set(data, at + 1, rain_byte(value * 0.86F))
          u8_set(data, at + 2, rain_byte(value * 1.0F))
          u8_set(data, at + 3, 255)
          at += 4
        }
      }
      data
    },
  )
  let normal = s_upload_bytes_cached(
    state,
    "rain-static-asphalt-normal",
    256,
    256,
    @core.TEXTURE_WRAP_REPEAT,
    fn() -> JsUint8Array {
      let data = js_u8_array_new(256 * 256 * 4)
      let mut at = 0
      let step = 1.0F / 256.0F
      for y in 0..<256 {
        let v = Float::from_int(y) / 256.0F
        for x in 0..<256 {
          let u = Float::from_int(x) / 256.0F
          let dx = rain_env_asphalt_height(u + step, v) -
            rain_env_asphalt_height(u - step, v)
          let dy = rain_env_asphalt_height(u, v + step) -
            rain_env_asphalt_height(u, v - step)
          let nx = -dx * 3.8F
          let ny = -dy * 3.8F
          let length = (1.0F + nx * nx + ny * ny).sqrt()
          u8_set(data, at, rain_byte(128.0F + nx / length * 127.0F))
          u8_set(data, at + 1, rain_byte(128.0F + ny / length * 127.0F))
          u8_set(data, at + 2, rain_byte(128.0F + 127.0F / length))
          u8_set(data, at + 3, 255)
          at += 4
        }
      }
      data
    },
  )
  let roughness = s_upload_bytes_cached(
    state,
    "rain-static-asphalt-roughness",
    256,
    256,
    @core.TEXTURE_WRAP_REPEAT,
    fn() -> JsUint8Array {
      let data = js_u8_array_new(256 * 256 * 4)
      let mut at = 0
      for y in 0..<256 {
        let v = Float::from_int(y) / 256.0F
        for x in 0..<256 {
          let u = Float::from_int(x) / 256.0F
          let wet = @core.tile_noise_smooth(u, v, 7, 7, 61)
          let fine = @core.tile_noise_smooth(u, v, 53, 53, 97)
          let value = 150.0F - wet * 62.0F + (fine - 0.5F) * 26.0F
          let byte = rain_byte(value)
          u8_set(data, at, byte)
          u8_set(data, at + 1, byte)
          u8_set(data, at + 2, byte)
          u8_set(data, at + 3, 255)
          at += 4
        }
      }
      data
    },
  )
  (albedo, normal, roughness)
}

///|
fn rain_env_sign_arrow(
  batches : Array[RainEnvStaticBatch],
  box : Int32,
  z : Float,
  offset : Float,
  y : Float,
  kind : Int32,
) -> Unit {
  let yaw = rain_env_road_yaw(z)
  let facing = s_v(s_sin(yaw), 0.0F, s_cos(yaw))
  for side in [-1.0F, 1.0F] {
    let lift = vector_scale(facing, side * 0.072F)
    let point = fn(dx : Float, dy : Float) -> Vec3F {
      vector_add(rain_env_road_point(z, offset + dx, y + dy), lift)
    }
    if kind == 0 {
      rain_env_static_beam(
        batches,
        "sign-arrows",
        box,
        point(0.0F, -0.20F),
        point(0.0F, 0.06F),
        0.055F,
        0.018F,
      )
      rain_env_static_beam(
        batches,
        "sign-arrows",
        box,
        point(-0.14F, -0.06F),
        point(0.0F, 0.10F),
        0.055F,
        0.018F,
      )
      rain_env_static_beam(
        batches,
        "sign-arrows",
        box,
        point(0.14F, -0.06F),
        point(0.0F, 0.10F),
        0.055F,
        0.018F,
      )
    } else {
      rain_env_static_beam(
        batches,
        "sign-arrows",
        box,
        point(-0.20F, 0.0F),
        point(0.10F, 0.0F),
        0.055F,
        0.018F,
      )
      rain_env_static_beam(
        batches,
        "sign-arrows",
        box,
        point(-0.04F, -0.14F),
        point(0.10F, 0.0F),
        0.055F,
        0.018F,
      )
      rain_env_static_beam(
        batches,
        "sign-arrows",
        box,
        point(-0.04F, 0.14F),
        point(0.10F, 0.0F),
        0.055F,
        0.018F,
      )
    }
  }
}

///|
fn rain_environment_build(state : AppState) -> Float {
  let road_y = 0.0F
  let (asphalt_albedo, asphalt_normal, asphalt_roughness) = rain_env_asphalt_textures(
    state,
  )
  let ground_spec = js_object_new()
  js_set(ground_spec, "kind", to_js("plane"))
  js_set(ground_spec, "width", to_js(32.0F))
  js_set(ground_spec, "depth", to_js(32.0F))
  let ground = s_spawn_mesh(
    state,
    s_mesh(state, "rain-static-ground", ground_spec),
    s_v(0.0F, -6.0F, 0.0F),
    Vec3F::one(),
    Vec3F::zero(),
    0x04070D,
    label="rain-static-ground",
  )
  s_mat(state, ground, 0.0F, 0.96F)
  let road = s_spawn_mesh(
    state,
    rain_env_road_mesh(state),
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0xB7C2CF,
    label="rain-static-asphalt",
  )
  s_mat(state, road, 0.04F, 0.76F, clearcoat=0.55F)
  engine_do(state, "specular", [to_js(road), to_js(0.82F)])
  engine_do(state, "texture", [to_js(road), to_js(asphalt_albedo)])
  engine_do(state, "normalTexture", [to_js(road), to_js(asphalt_normal)])
  engine_do(state, "roughnessTexture", [to_js(road), to_js(asphalt_roughness)])
  let puddles = s_spawn_mesh(
    state,
    rain_env_puddle_mesh(state),
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0x050B14,
    label="rain-static-puddles",
  )
  s_mat(state, puddles, 0.18F, 0.035F, clearcoat=1.0F)
  engine_do(state, "specular", [to_js(puddles), to_js(0.92F)])
  engine_do(state, "normalTexture", [to_js(puddles), to_js(asphalt_normal)])
  engine_do(state, "roughnessTexture", [
    to_js(puddles),
    to_js(asphalt_roughness),
  ])
  let box = s_mesh(state, "rain-static-unit-box", s_box_spec(1.0F, 1.0F, 1.0F))
  let pole = s_mesh(
    state,
    "rain-static-streetlight-pole",
    s_cylinder_spec(0.075F, 0.065F, 1.0F, 10),
  )
  let batches : Array[RainEnvStaticBatch] = []
  for side in [-1.0F, 1.0F] {
    for segment in 0..<16 {
      let z = -14.5F + Float::from_int(segment) * 29.0F / 15.0F
      let yaw = rain_env_road_yaw(z)
      rain_env_static_add(
        batches,
        "bridge-structure",
        "viaduct-deck",
        box,
        rain_env_road_point(z, side * 4.42F, -0.55F),
        s_v(0.62F, 1.18F, 1.96F),
        yaw,
        0x18222F,
        metallic=0.18F,
        roughness=0.68F,
        clearcoat=0.14F,
      )
      rain_env_static_add(
        batches,
        "bridge-structure",
        "viaduct-girder",
        box,
        rain_env_road_point(z, side * 3.55F, -0.92F),
        s_v(0.42F, 0.78F, 1.96F),
        yaw,
        0x0B141F,
        metallic=0.42F,
        roughness=0.54F,
      )
      rain_env_static_add(
        batches,
        "deck-edge-lights",
        "viaduct-edge-lights",
        box,
        rain_env_road_point(z, side * 4.742F, -0.20F),
        s_v(0.035F, 0.05F, 1.96F),
        yaw,
        0xD4EBFF,
        roughness=0.30F,
        emissive=0.90F,
      )
    }
  }
  for beam in 0..<9 {
    let z = -14.0F + Float::from_int(beam) * 3.5F
    rain_env_static_add(
      batches,
      "bridge-structure",
      "viaduct-underside",
      box,
      rain_env_road_point(z, 0.0F, -1.18F),
      s_v(8.85F, 0.30F, 3.46F),
      rain_env_road_yaw(z),
      0x0A121C,
      metallic=0.16F,
      roughness=0.82F,
    )
    rain_env_static_add(
      batches,
      "bridge-structure",
      "viaduct-crossbeam",
      box,
      rain_env_road_point(z, 0.0F, -0.98F),
      s_v(9.15F, 0.62F, 0.34F),
      rain_env_road_yaw(z),
      0x131D29,
      metallic=0.32F,
      roughness=0.62F,
    )
  }
  let column = s_mesh(
    state,
    "rain-static-viaduct-column",
    s_cylinder_spec(0.5F, 0.5F, 1.0F, 16),
  )
  let concrete = 0x5A6673
  for pier_z in [-10.25F, 0.0F, 10.25F] {
    let yaw = rain_env_road_yaw(pier_z)
    for side in [-1.0F, 1.0F] {
      let offset = side * 3.55F
      rain_env_static_add(
        batches,
        "bridge-concrete",
        "viaduct-concrete",
        box,
        rain_env_road_point(pier_z, offset, -5.87F),
        s_v(1.34F, 0.26F, 1.34F),
        yaw,
        concrete,
        roughness=0.88F,
      )
      rain_env_static_add(
        batches,
        "bridge-concrete",
        "viaduct-concrete",
        column,
        rain_env_road_point(pier_z, offset, -4.07F),
        s_v(1.06F, 3.86F, 1.06F),
        yaw,
        concrete,
        roughness=0.88F,
      )
      for band in 0..<3 {
        rain_env_static_add(
          batches,
          "pier-bands",
          "viaduct-hazard-bands",
          column,
          rain_env_road_point(
            pier_z,
            offset,
            -5.62F + Float::from_int(band) * 0.52F,
          ),
          s_v(1.10F, 0.22F, 1.10F),
          yaw,
          0xDFA14C,
          roughness=0.60F,
          emissive=0.42F,
        )
      }
      rain_env_static_add(
        batches,
        "bridge-steel",
        "viaduct-steel",
        box,
        rain_env_road_point(pier_z, offset, -1.545F),
        s_v(0.62F, 0.42F, 0.62F),
        yaw,
        0x556070,
        metallic=0.70F,
        roughness=0.42F,
      )
    }
    rain_env_static_add(
      batches,
      "bridge-concrete",
      "viaduct-concrete",
      box,
      rain_env_road_point(pier_z, 0.0F, -1.98F),
      s_v(9.05F, 0.46F, 1.25F),
      yaw,
      concrete,
      roughness=0.88F,
    )
  }
  let soffit_lights = rain_env_soffit_lights(state)
  for bay in 0..<8 {
    let z = -12.25F + Float::from_int(bay) * 3.5F
    let yaw = rain_env_road_yaw(z)
    for side in [-1.0F, 1.0F] {
      rain_env_static_add(
        batches,
        "underpass-lights",
        "underpass-lights",
        box,
        rain_env_road_point(z, side * 2.3F, -1.35F),
        s_v(0.50F, 0.035F, 0.20F),
        yaw,
        0xFFC084,
        roughness=0.40F,
        emissive=1.90F,
      )
    }
    rain_env_static_add(
      batches,
      "underpass-pools",
      "underpass-light-pools",
      box,
      rain_env_road_point(z, 0.0F, -5.935F),
      s_v(5.40F, 0.012F, 2.90F),
      yaw,
      0xFFFFFF,
      roughness=0.80F,
      emissive=0.62F,
      texture=soffit_lights,
      emissive_texture=soffit_lights,
    )
  }
  for end_z in [-15.35F, 15.35F] {
    rain_env_static_add(
      batches,
      "bridge-concrete",
      "viaduct-concrete",
      box,
      rain_env_road_point(end_z, 0.0F, -3.15F),
      s_v(9.30F, 5.70F, 1.15F),
      rain_env_road_yaw(end_z),
      concrete,
      roughness=0.88F,
    )
  }
  rain_env_static_add(
    batches,
    "bridge-structure",
    "distant-overpass",
    box,
    s_v(0.0F, 3.00F, -15.15F),
    s_v(31.0F, 0.55F, 1.15F),
    0.0F,
    0x111A26,
    roughness=0.70F,
  )
  for side in [-1.0F, 1.0F] {
    rain_env_static_add(
      batches,
      "bridge-structure",
      "distant-overpass-pier",
      box,
      s_v(side * 12.4F, -1.5F, -15.15F),
      s_v(1.1F, 9.0F, 1.25F),
      0.0F,
      0x1B2532,
      roughness=0.86F,
    )
  }
  for side in [-1.0F, 1.0F] {
    for segment in 0..<16 {
      let z = -14.5F + Float::from_int(segment) * 29.0F / 15.0F
      rain_env_static_add(
        batches,
        "bridge-structure",
        "viaduct-fascia-rib",
        box,
        rain_env_road_point(z, side * 4.12F, -0.38F),
        s_v(0.12F, 1.25F, 1.84F),
        rain_env_road_yaw(z),
        0x141E2A,
        metallic=0.30F,
        roughness=0.58F,
      )
    }
    for segment in 0..<15 {
      let z0 = -14.5F + Float::from_int(segment) * 29.0F / 15.0F
      let z1 = -14.5F + Float::from_int(segment + 1) * 29.0F / 15.0F
      rain_env_static_beam(
        batches,
        "bridge-structure",
        box,
        rain_env_road_point(z0, side * 3.55F, -1.28F),
        rain_env_road_point(z1, side * 3.55F, -1.28F),
        0.22F,
        0.26F,
      )
    }
    for bay in 0..<8 {
      let z0 = -14.0F + Float::from_int(bay) * 3.5F
      let z1 = z0 + 3.5F
      rain_env_static_beam(
        batches,
        "bridge-structure",
        box,
        rain_env_road_point(z0, side * 3.72F, -1.20F),
        rain_env_road_point(z1, side * 3.72F, -0.38F),
        0.10F,
        0.12F,
      )
      rain_env_static_beam(
        batches,
        "bridge-structure",
        box,
        rain_env_road_point(z1, side * 3.72F, -1.20F),
        rain_env_road_point(z0, side * 3.72F, -0.38F),
        0.10F,
        0.12F,
      )
    }
    rain_env_static_beam(
      batches,
      "bridge-structure",
      box,
      s_v(-12.4F, 2.55F, -15.15F + side * 0.52F),
      s_v(0.0F, 3.45F, -15.15F + side * 0.52F),
      0.08F,
      0.08F,
    )
    rain_env_static_beam(
      batches,
      "bridge-structure",
      box,
      s_v(0.0F, 2.55F, -15.15F + side * 0.52F),
      s_v(-12.4F, 3.45F, -15.15F + side * 0.52F),
      0.08F,
      0.08F,
    )
  }
  for side in [-1.0F, 1.0F] {
    for beam in 0..<9 {
      let z = -14.0F + Float::from_int(beam) * 3.5F
      rain_env_static_add(
        batches,
        "bridge-steel",
        "viaduct-steel",
        box,
        rain_env_road_point(z, side * 4.70F, -0.85F),
        s_v(0.07F, 1.20F, 0.07F),
        rain_env_road_yaw(z),
        0x556070,
        metallic=0.70F,
        roughness=0.42F,
      )
    }
  }
  for side in [-1.0F, 1.0F] {
    for segment in 0..<16 {
      let z = -14.5F + Float::from_int(segment) * 29.0F / 15.0F
      let yaw = rain_env_road_yaw(z)
      let base = rain_env_road_point(z, side * 4.35F, 0.09F)
      let body = rain_env_road_point(z, side * 4.35F, 0.47F)
      let cap = rain_env_road_point(z, side * 4.35F, 0.80F)
      rain_env_static_add(
        batches,
        "barriers",
        "concrete-barriers",
        box,
        base,
        s_v(0.44F, 0.18F, 1.90F),
        yaw,
        0x303A47,
        roughness=0.74F,
        clearcoat=0.18F,
      )
      rain_env_static_add(
        batches,
        "barriers",
        "concrete-barriers",
        box,
        body,
        s_v(0.28F, 0.58F, 1.90F),
        yaw,
        0x303A47,
        roughness=0.74F,
        clearcoat=0.18F,
      )
      rain_env_static_add(
        batches,
        "barriers",
        "concrete-barriers",
        box,
        cap,
        s_v(0.32F, 0.08F, 1.90F),
        yaw,
        0x303A47,
        roughness=0.74F,
        clearcoat=0.18F,
      )
      rain_env_static_add(
        batches,
        "barriers",
        "concrete-barriers",
        box,
        rain_env_road_point(z, side * 4.35F, 0.025F),
        s_v(0.50F, 0.05F, 1.96F),
        yaw,
        0x252F3B,
        roughness=0.66F,
        clearcoat=0.22F,
      )
      rain_env_static_add(
        batches,
        "joints",
        "expansion-joints",
        box,
        rain_env_road_point(z, side * 4.35F, 0.848F),
        s_v(0.30F, 0.018F, 1.82F),
        yaw,
        0x252C35,
        roughness=0.96F,
      )
      rain_env_static_add(
        batches,
        "joints",
        "expansion-joints",
        box,
        rain_env_road_point(z, side * 4.195F, 0.47F),
        s_v(0.014F, 0.56F, 0.022F),
        yaw,
        0x252C35,
        roughness=0.96F,
      )
      if segment % 2 == 0 {
        rain_env_static_add(
          batches,
          "warm-windows",
          "warm-city-windows",
          box,
          rain_env_road_point(z, side * 4.185F, 0.56F),
          s_v(0.020F, 0.09F, 0.18F),
          yaw,
          0xB8743E,
          roughness=0.38F,
          emissive=0.75F,
        )
      }
    }
  }
  for joint in 0..<8 {
    let z = -14.0F + Float::from_int(joint) * 4.0F
    rain_env_static_add(
      batches,
      "joints",
      "expansion-joints",
      box,
      rain_env_road_point(z, 0.0F, 0.004F),
      s_v(7.96F, 0.008F, 0.035F),
      rain_env_road_yaw(z),
      0x111722,
      roughness=0.98F,
    )
  }
  for side in [-1.0F, 1.0F] {
    for segment in 0..<16 {
      let z = -14.5F + Float::from_int(segment) * 29.0F / 15.0F
      rain_env_static_add(
        batches,
        "markings",
        "lane-markings",
        box,
        rain_env_road_point(z, side * 3.65F, 0.014F),
        s_v(0.10F, 0.008F, 1.88F),
        rain_env_road_yaw(z),
        0x777E8A,
        roughness=0.70F,
        clearcoat=0.24F,
      )
    }
  }
  for dash in 0..<11 {
    let z = -14.0F + Float::from_int(dash) * 2.8F
    rain_env_static_add(
      batches,
      "markings",
      "lane-markings",
      box,
      rain_env_road_point(z, 0.0F, 0.014F),
      s_v(0.12F, 0.008F, 1.35F),
      rain_env_road_yaw(z),
      0xD8D2B8,
      roughness=0.62F,
      clearcoat=0.18F,
    )
  }
  for group in 0..<4 {
    let z = -12.0F + Float::from_int(group) * 8.0F
    let side = if group % 2 == 0 { -1.0F } else { 1.0F }
    let yaw = rain_env_road_yaw(z)
    rain_env_static_add(
      batches,
      "streetlight-metal",
      "streetlight-metal",
      box,
      rain_env_road_point(z, side * 5.05F, 0.09F),
      s_v(0.28F, 0.18F, 0.28F),
      yaw,
      0x111A24,
      metallic=0.82F,
      roughness=0.30F,
    )
    rain_env_static_add(
      batches,
      "streetlight-metal",
      "streetlight-metal",
      pole,
      rain_env_road_point(z, side * 5.05F, 2.75F),
      s_v(1.0F, 5.5F, 1.0F),
      yaw,
      0x111A24,
      metallic=0.82F,
      roughness=0.30F,
    )
    rain_env_static_add(
      batches,
      "streetlight-metal",
      "streetlight-metal",
      pole,
      rain_env_road_point(z, side * 5.05F, 0.30F),
      s_v(1.65F, 0.30F, 1.65F),
      yaw,
      0x111A24,
      metallic=0.82F,
      roughness=0.30F,
    )
    rain_env_static_add(
      batches,
      "streetlight-metal",
      "streetlight-metal",
      box,
      rain_env_road_point(z, side * 4.275F, 5.35F),
      s_v(1.55F, 0.09F, 0.09F),
      yaw,
      0x111A24,
      metallic=0.82F,
      roughness=0.30F,
    )
    rain_env_static_beam(
      batches,
      "streetlight-metal",
      box,
      rain_env_road_point(z, side * 4.93F, 4.72F),
      rain_env_road_point(z, side * 4.28F, 5.31F),
      0.055F,
      0.055F,
    )
    rain_env_static_add(
      batches,
      "streetlight-metal",
      "streetlight-metal",
      box,
      rain_env_road_point(z, side * 3.5F, 5.28F),
      s_v(0.72F, 0.14F, 0.30F),
      yaw,
      0x111A24,
      metallic=0.82F,
      roughness=0.30F,
    )
    rain_env_static_add(
      batches,
      "streetlight-metal",
      "streetlight-metal",
      box,
      rain_env_road_point(z, side * 3.14F, 5.28F),
      s_v(0.055F, 0.16F, 0.32F),
      yaw,
      0x111A24,
      metallic=0.82F,
      roughness=0.30F,
    )
    let panel = rain_env_road_point(z, side * 3.5F, 5.195F)
    rain_env_static_add(
      batches,
      "streetlight-panels",
      "streetlight-panels",
      box,
      panel,
      s_v(0.56F, 0.025F, 0.22F),
      yaw,
      0xFFC98C,
      roughness=0.28F,
      emissive=1.65F,
    )
    if group < 1 {
      let carrier = rain_root(
        state,
        panel,
        "rain-static-streetlight-carrier-\{group}",
      )
      let lamp = js_object_new()
      js_set(lamp, "target", to_js(carrier))
      js_set(lamp, "color", to_js(0xFFC27A))
      js_set(lamp, "intensity", to_js(1.8F))
      engine_do(state, "lamp", [to_js(lamp)])
    }
  }
  for tower_z in [-10.25F, 10.25F] {
    let yaw = rain_env_road_yaw(tower_z)
    for side in [-1.0F, 1.0F] {
      let offset = side * 5.45F
      rain_env_static_add(
        batches,
        "streetlight-metal",
        "streetlight-metal",
        box,
        rain_env_road_point(tower_z, offset, 0.16F),
        s_v(0.78F, 0.32F, 1.15F),
        yaw,
        0x293440,
        metallic=0.72F,
        roughness=0.38F,
      )
      rain_env_static_add(
        batches,
        "streetlight-metal",
        "streetlight-metal",
        box,
        rain_env_road_point(tower_z, offset, 2.55F),
        s_v(0.46F, 4.60F, 0.62F),
        yaw,
        0x293440,
        metallic=0.72F,
        roughness=0.38F,
      )
      rain_env_static_add(
        batches,
        "streetlight-metal",
        "streetlight-metal",
        box,
        rain_env_road_point(tower_z, offset, 6.55F),
        s_v(0.34F, 3.40F, 0.46F),
        yaw,
        0x293440,
        metallic=0.72F,
        roughness=0.38F,
      )
      rain_env_static_add(
        batches,
        "streetlight-metal",
        "streetlight-metal",
        box,
        rain_env_road_point(tower_z, offset, 8.38F),
        s_v(0.44F, 0.26F, 0.56F),
        yaw,
        0x293440,
        metallic=0.72F,
        roughness=0.38F,
      )
    }
    rain_env_static_add(
      batches,
      "streetlight-metal",
      "streetlight-metal",
      box,
      rain_env_road_point(tower_z, 0.0F, 5.55F),
      s_v(11.15F, 0.34F, 0.46F),
      yaw,
      0x111A24,
      metallic=0.82F,
      roughness=0.30F,
    )
    rain_env_static_add(
      batches,
      "streetlight-metal",
      "streetlight-metal",
      box,
      rain_env_road_point(tower_z, 0.0F, 8.16F),
      s_v(10.95F, 0.24F, 0.36F),
      yaw,
      0x111A24,
      metallic=0.82F,
      roughness=0.30F,
    )
    for side in [-1.0F, 1.0F] {
      for cable_offset in [-4.60F, -2.80F, 2.80F, 4.60F] {
        let anchor_z = tower_z + cable_offset
        let top = rain_env_road_point(
          tower_z + cable_offset * 0.04F,
          side * 5.22F,
          8.26F,
        )
        let anchor = rain_env_road_point(anchor_z, side * 4.58F, 0.86F)
        rain_env_static_beam(
          batches, "streetlight-metal", pole, top, anchor, 0.30F, 0.30F,
        )
        rain_env_static_add(
          batches,
          "streetlight-metal",
          "streetlight-metal",
          box,
          anchor,
          s_v(0.18F, 0.12F, 0.26F),
          rain_env_road_yaw(anchor_z),
          0x293440,
          metallic=0.72F,
          roughness=0.38F,
        )
      }
    }
  }
  for gantry in 0..<2 {
    let z = if gantry == 0 { -7.4F } else { 7.6F }
    let yaw = rain_env_road_yaw(z)
    for side in [-1.0F, 1.0F] {
      rain_env_static_add(
        batches,
        "streetlight-metal",
        "streetlight-metal",
        box,
        rain_env_road_point(z, side * 5.18F, 0.16F),
        s_v(0.40F, 0.32F, 0.46F),
        yaw,
        0x293440,
        metallic=0.72F,
        roughness=0.38F,
      )
      rain_env_static_add(
        batches,
        "streetlight-metal",
        "streetlight-metal",
        box,
        rain_env_road_point(z, side * 5.18F, 3.02F),
        s_v(0.22F, 5.72F, 0.28F),
        yaw,
        0x293440,
        metallic=0.72F,
        roughness=0.38F,
      )
    }
    rain_env_static_add(
      batches,
      "streetlight-metal",
      "streetlight-metal",
      box,
      rain_env_road_point(z, 0.0F, 5.96F),
      s_v(10.85F, 0.28F, 0.34F),
      yaw,
      0x111A24,
      metallic=0.82F,
      roughness=0.30F,
    )
    for panel in 0..<2 {
      let offset = if panel == 0 { -2.25F } else { 2.25F }
      rain_env_static_add(
        batches,
        "streetlight-metal",
        "streetlight-metal",
        box,
        rain_env_road_point(z, offset, 5.78F),
        s_v(0.08F, 0.28F, 0.12F),
        yaw,
        0x293440,
        metallic=0.72F,
        roughness=0.38F,
      )
      rain_env_static_add(
        batches,
        "sign-panels",
        "highway-sign-panels",
        box,
        rain_env_road_point(z, offset, 5.46F),
        s_v(1.85F, 0.58F, 0.12F),
        yaw,
        0x071B1D,
        metallic=0.10F,
        roughness=0.50F,
        emissive=0.10F,
        clearcoat=0.12F,
      )
      rain_env_static_add(
        batches,
        "sign-arrows",
        "highway-sign-arrows",
        box,
        rain_env_road_point(z, offset, 5.46F),
        s_v(0.055F, 0.055F, 0.14F),
        yaw,
        0x6E9BAE,
        metallic=0.0F,
        roughness=0.36F,
        emissive=0.65F,
      )
      rain_env_sign_arrow(batches, box, z, offset, 5.46F, panel)
    }
  }
  for index in 0..<12 {
    let z = -14.0F + Float::from_int(index) * 28.0F / 11.0F
    for offset in [-3.28F, -1.72F, 1.72F, 3.28F] {
      rain_env_static_add(
        batches,
        "road-studs",
        "reflective-lane-studs",
        box,
        rain_env_road_point(z, offset, 0.038F),
        s_v(0.10F, 0.025F, 0.16F),
        rain_env_road_yaw(z),
        0xC9A672,
        metallic=0.12F,
        roughness=0.30F,
        emissive=0.55F,
      )
    }
  }
  for segment in 0..<16 {
    let z = -14.5F + Float::from_int(segment) * 29.0F / 15.0F
    for side in [-1.0F, 1.0F] {
      rain_env_static_add(
        batches,
        "guardrail-reflectors",
        "guardrail-reflectors",
        box,
        rain_env_road_point(z, side * 4.35F, 0.885F),
        s_v(0.10F, 0.07F, 0.14F),
        rain_env_road_yaw(z),
        0xB34B38,
        metallic=0.10F,
        roughness=0.32F,
        emissive=0.80F,
      )
    }
  }
  for index in 0..<10 {
    let z = -14.0F + Float::from_int(index) * 28.0F / 9.0F
    let yaw = rain_env_road_yaw(z)
    for side in [-1.0F, 1.0F] {
      let offset = side * 4.02F
      for edge in [-1.0F, 1.0F] {
        rain_env_static_add(
          batches,
          "drainage",
          "drainage-grilles",
          box,
          rain_env_road_point(z, offset + edge * 0.13F, 0.026F),
          s_v(0.025F, 0.022F, 0.52F),
          yaw,
          0x18222D,
          metallic=0.55F,
          roughness=0.48F,
        )
        rain_env_static_add(
          batches,
          "drainage",
          "drainage-grilles",
          box,
          rain_env_road_point(z + edge * 0.24F, offset, 0.026F),
          s_v(0.28F, 0.022F, 0.025F),
          yaw,
          0x18222D,
          metallic=0.55F,
          roughness=0.48F,
        )
      }
    }
  }
  rain_city_build(state, batches, box)
  for index in 0..<112 {
    let side = if index % 2 == 0 { -1.0F } else { 1.0F }
    let z = -15.0F + rain_hash(index, 1, 941) * 30.0F
    let offset = 5.8F + rain_hash(index, 2, 943) * 8.2F
    let warm = rain_hash(index, 3, 947) < 0.55F
    let key = if warm { "city-warm-windows" } else { "city-cool-windows" }
    let label = if warm { "warm-city-windows" } else { "cool-city-windows" }
    let colour = if warm { 0xFFB86C } else { 0x6FA8D0 }
    rain_env_static_add(
      batches,
      key,
      label,
      box,
      rain_env_road_point(
        z,
        side * offset,
        -5.86F + rain_hash(index, 4, 951) * 0.28F,
      ),
      s_v(0.085F, 0.045F, 0.22F),
      0.0F,
      colour,
      roughness=0.35F,
      emissive=1.8F,
    )
  }
  for road in 0..<2 {
    let z = -5.125F + Float::from_int(road) * 10.25F
    rain_env_static_add(
      batches,
      "under-city-roads",
      "under-city-roads",
      box,
      s_v(0.0F, -5.965F, z),
      s_v(28.0F, 0.05F, 4.40F),
      0.0F,
      0x0A1019,
      metallic=0.08F,
      roughness=0.72F,
      clearcoat=0.20F,
    )
    for side in [-1.0F, 1.0F] {
      rain_env_static_add(
        batches,
        "bridge-concrete",
        "viaduct-concrete",
        box,
        s_v(0.0F, -5.93F, z + side * 2.31F),
        s_v(28.0F, 0.14F, 0.22F),
        0.0F,
        concrete,
        roughness=0.88F,
      )
      rain_env_static_add(
        batches,
        "under-road-lines",
        "underpass-road-lines",
        box,
        s_v(0.0F, -5.930F, z + side * 1.90F),
        s_v(27.6F, 0.012F, 0.060F),
        0.0F,
        0x7A7166,
        roughness=0.70F,
      )
    }
    for dash in 0..<14 {
      rain_env_static_add(
        batches,
        "under-road-lines",
        "underpass-road-lines",
        box,
        s_v(-13.0F + Float::from_int(dash) * 2.0F, -5.930F, z),
        s_v(0.55F, 0.012F, 0.035F),
        0.0F,
        0x6E7682,
        roughness=0.70F,
      )
    }
  }
  rain_env_static_add(
    batches,
    "under-city-roads",
    "under-city-roads",
    box,
    s_v(0.0F, 3.575F, -15.15F),
    s_v(31.0F, 0.045F, 1.05F),
    0.0F,
    0x101927,
    metallic=0.04F,
    roughness=0.92F,
  )
  for side in [-1.0F, 1.0F] {
    rain_env_static_add(
      batches,
      "streetlight-metal",
      "streetlight-metal",
      box,
      s_v(0.0F, 3.73F, -15.15F + side * 0.52F),
      s_v(31.0F, 0.08F, 0.08F),
      0.0F,
      0x111A24,
      metallic=0.82F,
      roughness=0.30F,
    )
  }
  for post in 0..<13 {
    rain_env_static_add(
      batches,
      "streetlight-metal",
      "streetlight-metal",
      box,
      s_v(-14.4F + Float::from_int(post) * 2.4F, 3.37F, -15.15F),
      s_v(0.08F, 0.72F, 0.08F),
      0.0F,
      0x111A24,
      metallic=0.82F,
      roughness=0.30F,
    )
  }
  rain_env_static_flush(state, batches)
  let static_sources = [box, pole, column]
  let released_sources = release_ids(state, static_sources, "releaseMesh")
  drop_cached_ids(state.mesh_cache, released_sources)
  engine_do(state, "light", [
    to_js(vec3_array(s_v(-5.5F, 9.5F, 7.5F))),
    to_js(0x395B86),
  ])
  road_y
}
