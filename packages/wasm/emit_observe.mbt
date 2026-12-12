///|
// an entity's position is three pairs of words. In an observation and an
// installation it is the world position, an Int64 per axis as its low and high
// word; in a plan it is that position less the render origin, as the f32 of a
// Q16.16 followed by a zero
fn write_entity_at(
  base : Int32,
  cursor : Int32,
  entity : @core.Entity,
  model : @core.Mat4?,
  normal_matrix : FixedArray[Float]?,
  bone_base : Int32,
  world_position~ : Bool,
  origin~ : @core.Vec3L,
) -> Unit {
  let record = base + cursor * 4
  let position = entity.position()
  let scale = entity.scale()
  let rotation = entity.rotation()
  put_at(record, @core.ENT_ID, entity.id())
  put_at(record, @core.ENT_SHAPE, entity.shape())
  if world_position {
    put_at(record, @core.ENT_POS_X, place_low(position.x))
    put_at(record, @core.ENT_POS_X_HI, place_high(position.x))
    put_at(record, @core.ENT_POS_Y, place_low(position.y))
    put_at(record, @core.ENT_POS_Y_HI, place_high(position.y))
    put_at(record, @core.ENT_POS_Z, place_low(position.z))
    put_at(record, @core.ENT_POS_Z_HI, place_high(position.z))
  } else {
    let at = position.offset(origin)
    put_at(record, @core.ENT_POS_X, f32_bits_q(at.x))
    put_at(record, @core.ENT_POS_X_HI, 0)
    put_at(record, @core.ENT_POS_Y, f32_bits_q(at.y))
    put_at(record, @core.ENT_POS_Y_HI, 0)
    put_at(record, @core.ENT_POS_Z, f32_bits_q(at.z))
    put_at(record, @core.ENT_POS_Z_HI, 0)
  }
  put_at(record, @core.ENT_SCALE_X, f32_bits_q(scale.x))
  put_at(record, @core.ENT_SCALE_Y, f32_bits_q(scale.y))
  put_at(record, @core.ENT_SCALE_Z, f32_bits_q(scale.z))
  put_at(record, @core.ENT_ROT_X, f32_bits_q(rotation.x))
  put_at(record, @core.ENT_ROT_Y, f32_bits_q(rotation.y))
  put_at(record, @core.ENT_ROT_Z, f32_bits_q(rotation.z))
  put_at(record, @core.ENT_COLOR, entity.color())
  put_at(record, @core.ENT_METALLIC, f32_bits_q(entity.metallic()))
  put_at(record, @core.ENT_ROUGHNESS, f32_bits_q(entity.roughness()))
  put_at(record, @core.ENT_EMISSIVE, f32_bits_q(entity.emissive()))
  put_at(record, @core.ENT_PATTERN, entity.pattern())
  put_at(record, @core.ENT_PATTERN_SCALE, f32_bits_q(entity.pattern_scale()))
  put_at(record, @core.ENT_CLEARCOAT, f32_bits_q(entity.clearcoat()))
  put_at(record, @core.ENT_MESH_ID, entity.mesh_id())
  put_at(record, @core.ENT_TEX_COLOR, entity.texture_id())
  put_at(record, @core.ENT_TEX_NORMAL, entity.normal_texture_id())
  put_at(record, @core.ENT_TEX_ROUGHNESS, entity.roughness_texture_id())
  put_at(record, @core.ENT_TEX_EMISSIVE, entity.emissive_texture_id())
  put_at(record, @core.ENT_PARENT_ID, entity.parent_id())
  match model {
    Some(matrix) =>
      for index in 0..<16 {
        put_at(
          record,
          @core.ENT_MODEL + index,
          matrix.values[index].reinterpret_as_int(),
        )
      }
    None =>
      for index in 0..<16 {
        put_at(record, @core.ENT_MODEL + index, 0)
      }
  }
  match normal_matrix {
    Some(matrix) =>
      for index in 0..<9 {
        put_at(
          record,
          @core.ENT_NORMAL_MATRIX + index,
          matrix[index].reinterpret_as_int(),
        )
      }
    None =>
      for index in 0..<9 {
        put_at(record, @core.ENT_NORMAL_MATRIX + index, 0)
      }
  }
  put_at(record, @core.ENT_UV_SCALE_X, entity.uv_scale_x())
  put_at(record, @core.ENT_UV_SCALE_Y, entity.uv_scale_y())
  put_at(record, @core.ENT_UV_OFFSET_X, entity.uv_offset_x())
  put_at(record, @core.ENT_UV_OFFSET_Y, entity.uv_offset_y())
  put_at(record, @core.ENT_TEX_METALLIC, entity.metallic_texture_id())
  put_at(record, @core.ENT_OPACITY, f32_bits_q(entity.opacity()))
  put_at(record, @core.ENT_TRANSMISSION, f32_bits_q(entity.transmission()))
  put_at(record, @core.ENT_IOR, f32_bits_q(entity.ior()))
  put_at(record, @core.ENT_ABSORPTION, f32_bits_q(entity.absorption()))
  put_at(record, @core.ENT_SPECULAR, f32_bits_q(entity.specular()))
  put_at(record, @core.ENT_OPACITY_MODE, entity.opacity_mode())
  put_at(record, @core.ENT_TEX_AO, entity.ao_texture_id())
  put_at(record, @core.ENT_TEX_HEIGHT, entity.height_texture_id())
  put_at(record, @core.ENT_HEIGHT_SCALE, f32_bits_q(entity.height_scale()))
  put_at(record, @core.ENT_SCATTER, f32_bits_q(entity.scatter()))
  put_at(record, @core.ENT_BONE_BASE, bone_base)
  put_at(record, @core.ENT_SHELL_EDGE, f32_bits_q(entity.shell_edge()))
  put_at(record, @core.ENT_SHELL_RIM, f32_bits_q(entity.shell_rim()))
  put_at(record, @core.ENT_LINE_WIDTH, f32_bits_q(entity.line_width()))
  put_at(record, @core.ENT_SHADING, entity.shading())
  put_at(record, @core.ENT_TOON_SOFTNESS, f32_bits_q(entity.toon_softness()))
  put_at(record, @core.ENT_OUTLINE_WIDTH, f32_bits_q(entity.outline_width()))
  put_at(record, @core.ENT_OUTLINE_COLOR, entity.outline_color())
  put_at(record, @core.ENT_ANISOTROPY, f32_bits_q(entity.anisotropy()))
  put_at(
    record,
    @core.ENT_ANISOTROPY_ROTATION,
    f32_bits_q(entity.anisotropy_rotation()),
  )
  put_at(record, @core.ENT_TEX_LIGHT_RAMP, entity.light_ramp_texture_id())
}

///|
fn emit_observation(world : @core.World, is_staged : Bool) -> Unit {
  let state_hash = world.state_hash()
  host_metric(@core.METRIC_PROTOCOL, PROTOCOL_VERSION)
  host_metric(@core.METRIC_SEQUENCE, world.sequence())
  host_metric(@core.METRIC_SEED, world.seed())
  host_metric(@core.METRIC_STATE_HASH_LO, hash_lo(state_hash))
  host_metric(@core.METRIC_STATE_HASH_HI, hash_hi(state_hash))
  host_metric(@core.METRIC_ENTITY_COUNT, world.entity_count())
  host_metric(@core.METRIC_ENTITY_CAPACITY, world.capacity())
  host_metric(@core.METRIC_LAST_SPAWNED, world.last_spawned())
  host_metric(@core.METRIC_LAST_ERROR, world.last_error())
  host_metric(@core.METRIC_PLAN_HASH_LO, hash_lo(runtime.plan_hash))
  host_metric(@core.METRIC_PLAN_HASH_HI, hash_hi(runtime.plan_hash))
  host_metric(@core.METRIC_PLAN_LENGTH, runtime.plan_length)
  host_metric(@core.METRIC_QUERY_ID, world.query_id())
  let camera = world.camera()
  host_metric(@core.METRIC_CAMERA_X, camera.position().x.to_int())
  host_metric(@core.METRIC_CAMERA_Y, camera.position().y.to_int())
  host_metric(@core.METRIC_CAMERA_Z, camera.position().z.to_int())
  host_metric(@core.METRIC_TARGET_X, camera.target().x.to_int())
  host_metric(@core.METRIC_TARGET_Y, camera.target().y.to_int())
  host_metric(@core.METRIC_TARGET_Z, camera.target().z.to_int())
  host_metric(@core.METRIC_CAMERA_X_HI, place_high(camera.position().x))
  host_metric(@core.METRIC_CAMERA_Y_HI, place_high(camera.position().y))
  host_metric(@core.METRIC_CAMERA_Z_HI, place_high(camera.position().z))
  host_metric(@core.METRIC_TARGET_X_HI, place_high(camera.target().x))
  host_metric(@core.METRIC_TARGET_Y_HI, place_high(camera.target().y))
  host_metric(@core.METRIC_TARGET_Z_HI, place_high(camera.target().z))
  host_metric(@core.METRIC_ANCHOR_X_LO, place_low(world.anchor().x))
  host_metric(@core.METRIC_ANCHOR_X_HI, place_high(world.anchor().x))
  host_metric(@core.METRIC_ANCHOR_Y_LO, place_low(world.anchor().y))
  host_metric(@core.METRIC_ANCHOR_Y_HI, place_high(world.anchor().y))
  host_metric(@core.METRIC_ANCHOR_Z_LO, place_low(world.anchor().z))
  host_metric(@core.METRIC_ANCHOR_Z_HI, place_high(world.anchor().z))
  host_metric(@core.METRIC_FRAME_WIDTH, runtime.frame_width)
  host_metric(@core.METRIC_FRAME_HEIGHT, runtime.frame_height)
  host_metric(@core.METRIC_STAGED, if is_staged { 1 } else { 0 })
  host_metric(@core.METRIC_INSTALL_HASH_LO, hash_lo(runtime.install_hash))
  host_metric(@core.METRIC_INSTALL_HASH_HI, hash_hi(runtime.install_hash))
  host_metric(@core.METRIC_INSTALL_REVISION, runtime.install_revision)
  host_metric(@core.METRIC_EXPOSURE, world.exposure())
  host_metric(@core.METRIC_AMBIENT_COLOR, world.ambient_color())
  host_metric(@core.METRIC_AMBIENT_INTENSITY, world.ambient_intensity())
  host_metric(@core.METRIC_AO_STRENGTH, world.ao_strength())
  host_metric(@core.METRIC_AO_RADIUS, world.ao_radius())
  host_metric(@core.METRIC_BLOOM_STRENGTH, world.bloom_strength())
  host_metric(@core.METRIC_BLOOM_THRESHOLD, world.bloom_threshold())
  host_metric(@core.METRIC_GRADE_SATURATION, world.grade_saturation())
  host_metric(@core.METRIC_GRADE_CONTRAST, world.grade_contrast())
  host_metric(@core.METRIC_GRADE_VIGNETTE, world.grade_vignette())
  host_metric(@core.METRIC_GRADE_LIFT, world.grade_lift())
  host_metric(@core.METRIC_GRADE_GAMMA, world.grade_gamma())
  host_metric(@core.METRIC_GRADE_GAIN, world.grade_gain())
  host_metric(@core.METRIC_GRADE_TONE, world.grade_tone())
  host_metric(@core.METRIC_LAST_BUILT_MESH, runtime.last_built)
  host_metric(@core.METRIC_CAMERA_FOCAL, camera.focal())
  host_metric(@core.METRIC_TICK, runtime.tick)
  host_metric(@core.METRIC_TRACK_COUNT, world.track_count())
  host_metric(@core.METRIC_SKY_STRENGTH, world.sky_strength())
  host_metric(@core.METRIC_SHADOW_SOFTNESS, world.shadow_softness())
  host_metric(@core.METRIC_LAMP_COUNT, world.lamp_count())
  host_metric(@core.METRIC_SSR_STRENGTH, world.ssr_strength())
  host_metric(@core.METRIC_SCATTER_COUNT, world.scatter_count())
  host_metric(@core.METRIC_AMBIENT_MODEL, world.ambient_model())
  host_metric(@core.METRIC_LAMP_SHADOWS, world.lamp_shadows())
  host_metric(@core.METRIC_SKY_BACKGROUND, world.sky_background())
  host_metric(@core.METRIC_APERTURE, world.aperture())
  host_metric(@core.METRIC_FOCUS, world.focus())
  host_metric(@core.METRIC_AUTO_EXPOSURE, world.auto_exposure())
  host_metric(@core.METRIC_HAZE, world.haze())
  host_metric(@core.METRIC_HAZE_DISTANCE, world.haze_distance())
  host_metric(@core.METRIC_STAR_FIELD, world.star_field())
  let structure = world_structure_words(world, fn(index : Int32) -> @core.Mat4 {
    world.world_matrix(index)
  })
  for offset in 0..<@core.STRUCTURE_WORDS {
    host_metric(@core.METRIC_SPACE_TIME + offset, structure[offset])
  }
  let sim_cache = if is_staged {
    runtime.staged_sim_cache
  } else {
    runtime.sim_cache
  }
  let sim_active = world.sim_needed()
  let sim_digest = if sim_active { sim_cache.current_digest() } else { 0UL }
  host_metric(@core.METRIC_SIM_ACTIVE, if sim_active { 1 } else { 0 })
  host_metric(
    @core.METRIC_SIM_TICK,
    if sim_active {
      sim_cache.current_tick()
    } else {
      0
    },
  )
  host_metric(
    @core.METRIC_SIM_CHECKPOINTS,
    if sim_active {
      sim_cache.checkpoint_count()
    } else {
      0
    },
  )
  host_metric(
    @core.METRIC_SIM_STEPS_LAST,
    if sim_active {
      sim_cache.last_steps()
    } else {
      0
    },
  )
  host_metric(@core.METRIC_SIM_DIGEST_LO, hash_lo(sim_digest))
  host_metric(@core.METRIC_SIM_DIGEST_HI, hash_hi(sim_digest))
  let mut cursor = 0
  for i in 0..<world.used() {
    let entity = world.entity(i)
    if entity.alive() {
      write_entity_at(
        OBSERVE_ADDRESS,
        cursor,
        entity,
        None,
        None,
        -1,
        world_position=true,
        origin=@core.Vec3L::zero(),
      )
      cursor += ENTITY_WORDS
    }
  }
}

///|
#export_name("observe_address")
pub fn observe_address() -> Int32 {
  OBSERVE_ADDRESS
}

///|
#export_name("observe")
pub fn observe() -> Int32 {
  emit_observation(runtime.world, false)
  0
}

///|
#export_name("observe_active")
pub fn observe_active() -> Int32 {
  emit_observation(active_world(), staged())
  0
}

///|
// every alive entity the way a tick evaluates it, in the record format of a
// plan and with its matrices, written into the observation region: the
// evaluated readout for whoever reads the whole evaluated world (the compact
// observation, and the completion of what a plan left out). On demand — no
// frame calls it. The readout's snapshot hash is what says whether it is the
// world a given plan was made for
#export_name("observe_evaluated")
pub fn observe_evaluated(tick : Int32) -> Int32 {
  let world = match read_evaluated(tick) {
    Ok(evaluated) => evaluated
    Err(code) => return code
  }
  let origin = world.render_origin()
  let matrices = world.world_matrices_from(origin)
  let mut cursor = 0
  for i in 0..<world.used {
    let entity = world.entity(i)
    if entity.alive() {
      let model = matrices[i]
      write_entity_at(
        OBSERVE_ADDRESS,
        cursor,
        entity,
        Some(model),
        Some(model.normal_matrix()),
        -1,
        world_position=false,
        origin~,
      )
      cursor += ENTITY_WORDS
    }
  }
  runtime.evaluated_snapshot = world.snapshot_hash(tick)
  runtime.evaluated_length = cursor * 4
  0
}

///|
#export_name("evaluated_snapshot_lo")
pub fn evaluated_snapshot_lo() -> Int32 {
  hash_lo(runtime.evaluated_snapshot)
}

///|
#export_name("evaluated_snapshot_hi")
pub fn evaluated_snapshot_hi() -> Int32 {
  hash_hi(runtime.evaluated_snapshot)
}

///|
#export_name("evaluated_length")
pub fn evaluated_length() -> Int32 {
  runtime.evaluated_length
}

///|
#export_name("query")
pub fn query(pixel_x : Int32, pixel_y : Int32) -> Int32 {
  let world = evaluated_copy(runtime.tick)
  let id = world.query_meshes(
    runtime.meshes,
    pixel_x,
    pixel_y,
    runtime.frame_width,
    runtime.frame_height,
  )
  match runtime.candidate {
    Some(candidate) => candidate.note_query(world.query_id())
    None => runtime.world.note_query(world.query_id())
  }
  id
}

///|
// the selection a run of picking probes leaves behind is put back: the
// improvement loop samples the frame without an entity ending up selected
#export_name("note_query")
pub fn note_query(id : Int32) -> Int32 {
  match runtime.candidate {
    Some(candidate) => candidate.note_query(id)
    None => runtime.world.note_query(id)
  }
  0
}

///|
fn emit_install() -> UInt64 {
  // read in place: nothing here changes the world, so it is not copied
  let world = active_world()
  let is_staged = staged()
  let staged_word = if is_staged { 1 } else { 0 }
  let meshes = runtime.meshes.changes()
  let textures = runtime.textures.changes()
  let epoch = runtime.authored_changes
  if runtime.install_valid &&
    runtime.install_epoch == epoch &&
    runtime.install_sequence == world.sequence() &&
    runtime.install_staged == staged_word &&
    runtime.install_meshes == meshes &&
    runtime.install_textures == textures {
    return runtime.install_hash
  }
  let light = world.light_position()
  let mut count = 0
  let mut triangles = 0
  let mut hash = 14_694_088_237_337_031_017UL
  hash = hash_i32(hash, 1)
  hash = hash_i32(hash, world.sequence())
  hash = hash_i32(hash, if is_staged { 1 } else { 0 })
  hash = hash_place(hash, light.x)
  hash = hash_place(hash, light.y)
  hash = hash_place(hash, light.z)
  hash = hash_i32(hash, world.light_color())
  let lamps = lamp_slots(world)
  hash = hash_i32(hash, lamps.length())
  for slot in lamps {
    let lamp = world.lamps[slot]
    hash = hash_i32(hash, world.entities[slot].id())
    hash = hash_i32(hash, lamp.color)
    hash = hash_i32(hash, lamp.intensity)
  }
  hash = hash_i32(hash, world.exposure())
  hash = hash_i32(hash, world.ambient_color())
  hash = hash_i32(hash, world.ambient_intensity())
  hash = hash_i32(hash, world.ao_strength())
  hash = hash_i32(hash, world.ao_radius())
  hash = hash_i32(hash, world.bloom_strength())
  hash = hash_i32(hash, world.bloom_threshold())
  hash = hash_i32(hash, world.grade_saturation())
  hash = hash_i32(hash, world.grade_contrast())
  hash = hash_i32(hash, world.grade_vignette())
  hash = hash_i32(hash, world.grade_lift())
  hash = hash_i32(hash, world.grade_gamma())
  hash = hash_i32(hash, world.grade_gain())
  hash = hash_i32(hash, world.grade_tone())
  if world.sky_strength() > 0 {
    hash = hash_i32(hash, world.sky_strength())
  }
  if world.shadow_softness() > 0 {
    hash = hash_i32(hash, world.shadow_softness())
  }
  if world.ssr_strength() > 0 {
    hash = hash_i32(hash, world.ssr_strength())
  }
  for i in 0..<world.used() {
    let entity = world.entity(i)
    if entity.alive() {
      let position = entity.position()
      let scale = entity.scale()
      let rotation = entity.rotation()
      hash = hash_i32(hash, entity.id())
      hash = hash_i32(hash, entity.shape())
      hash = hash_place(hash, position.x)
      hash = hash_place(hash, position.y)
      hash = hash_place(hash, position.z)
      hash = hash_i32(hash, f32_bits_q(scale.x))
      hash = hash_i32(hash, f32_bits_q(scale.y))
      hash = hash_i32(hash, f32_bits_q(scale.z))
      hash = hash_i32(hash, f32_bits_q(rotation.x))
      hash = hash_i32(hash, f32_bits_q(rotation.y))
      hash = hash_i32(hash, f32_bits_q(rotation.z))
      hash = hash_i32(hash, entity.color())
      hash = hash_i32(hash, f32_bits_q(entity.metallic()))
      hash = hash_i32(hash, f32_bits_q(entity.roughness()))
      hash = hash_i32(hash, f32_bits_q(entity.emissive()))
      hash = hash_i32(hash, f32_bits_q(entity.opacity()))
      hash = hash_i32(hash, f32_bits_q(entity.transmission()))
      hash = hash_i32(hash, f32_bits_q(entity.absorption()))
      hash = hash_i32(hash, f32_bits_q(entity.specular()))
      if entity.ior() != @core.IOR_DEFAULT {
        hash = hash_i32(hash, f32_bits_q(entity.ior()))
      }
      hash = hash_i32(hash, entity.opacity_mode())
      if entity.ao_texture_id() > 0 {
        hash = hash_i32(hash, entity.ao_texture_id())
      }
      if entity.height_texture_id() > 0 {
        hash = hash_i32(hash, entity.height_texture_id())
      }
      if entity.height_scale() != 0 {
        hash = hash_i32(hash, entity.height_scale())
      }
      if entity.scatter() > 0 {
        hash = hash_i32(hash, entity.scatter())
      }
      if entity.shell_edge() > 0 || entity.shell_rim() > 0 {
        hash = hash_i32(hash, entity.shell_edge())
        hash = hash_i32(hash, entity.shell_rim())
      }
      if entity.line_width() != @core.ONE {
        hash = hash_i32(hash, entity.line_width())
      }
      if entity.shading() != @core.SHADING_PBR {
        hash = hash_i32(hash, entity.shading())
        if entity.toon_softness() != 0 {
          hash = hash_i32(hash, entity.toon_softness())
        }
      }
      if entity.outline_width() > 0 {
        hash = hash_i32(hash, entity.outline_width())
        hash = hash_i32(hash, entity.outline_color())
      }
      if entity.anisotropy() > 0 {
        hash = hash_i32(hash, entity.anisotropy())
        if entity.anisotropy_rotation() != 0 {
          hash = hash_i32(hash, entity.anisotropy_rotation())
        }
      }
      if entity.light_ramp_texture_id() > 0 {
        hash = hash_i32(hash, entity.light_ramp_texture_id())
      }
      hash = hash_i32(hash, entity.pattern())
      hash = hash_i32(hash, entity.pattern_scale())
      hash = hash_i32(hash, entity.clearcoat())
      hash = hash_i32(hash, entity.mesh_id())
      hash = hash_i32(hash, entity.texture_id())
      hash = hash_i32(hash, entity.normal_texture_id())
      hash = hash_i32(hash, entity.roughness_texture_id())
      hash = hash_i32(hash, entity.emissive_texture_id())
      hash = hash_i32(hash, entity.metallic_texture_id())
      for slot in 0..<@core.TEXTURE_SLOT_COUNT {
        let texture_id = entity.texture_slot(slot)
        if texture_id > 0 {
          match runtime.textures.get(texture_id) {
            Some(texture) => {
              hash = hash_i32(hash, hash_lo(texture.parameter_hash()))
              hash = hash_i32(hash, hash_hi(texture.parameter_hash()))
            }
            None => ()
          }
        }
      }
      if entity.shape() == @core.SHAPE_MESH {
        match runtime.meshes.get(entity.mesh_id()) {
          Some(mesh) => {
            hash = hash_i32(hash, hash_lo(mesh.parameter_hash()))
            hash = hash_i32(hash, hash_hi(mesh.parameter_hash()))
          }
          None => ()
        }
      }
      hash = hash_i32(hash, entity.parent_id())
      hash = hash_i32(hash, entity.uv_scale_x())
      hash = hash_i32(hash, entity.uv_scale_y())
      hash = hash_i32(hash, entity.uv_offset_x())
      hash = hash_i32(hash, entity.uv_offset_y())
      let model = world.world_matrix(i)
      hash = hash_float_array(hash, model.values)
      hash = hash_float_array(hash, model.normal_matrix())
      triangles += if entity.shape() == @core.SHAPE_MESH {
        match runtime.meshes.get(entity.mesh_id()) {
          Some(mesh) => if mesh.is_lines() { 0 } else { mesh.index_count() / 3 }
          None => 0
        }
      } else {
        @core.shape_triangles(entity.shape())
      }
      count += 1
    }
  }
  write_install_word(0, INSTALL_MAGIC)
  write_install_word(1, 1)
  write_install_word(2, world.sequence())
  write_install_word(3, count)
  if world.track_count() > 0 {
    let temporal = world.temporal_hash()
    hash = hash_i32(hash, hash_lo(temporal))
    hash = hash_i32(hash, hash_hi(temporal))
  }
  let structure = world_structure_words(world, fn(index : Int32) -> @core.Mat4 {
    world.world_matrix(index)
  })
  for offset in 0..<@core.STRUCTURE_WORDS {
    hash = hash_i32(hash, structure[offset])
  }
  write_install_word(4, hash_lo(hash))
  write_install_word(5, hash_hi(hash))
  write_install_word(6, if is_staged { 1 } else { 0 })
  write_install_word(7, triangles)
  write_install_word(8, light.x.to_int())
  write_install_word(9, light.y.to_int())
  write_install_word(10, light.z.to_int())
  write_install_word(@core.INSTALL_LIGHT, place_low(light.x))
  write_install_word(@core.INSTALL_LIGHT + 1, place_high(light.x))
  write_install_word(@core.INSTALL_LIGHT + 2, place_low(light.y))
  write_install_word(@core.INSTALL_LIGHT + 3, place_high(light.y))
  write_install_word(@core.INSTALL_LIGHT + 4, place_low(light.z))
  write_install_word(@core.INSTALL_LIGHT + 5, place_high(light.z))
  write_install_word(11, world.light_color())
  write_install_word(12, world.exposure())
  write_install_word(13, world.ambient_color())
  write_install_word(14, world.ambient_intensity())
  write_install_word(15, world.ao_strength())
  write_install_word(16, world.ao_radius())
  write_install_word(17, world.bloom_strength())
  write_install_word(18, world.bloom_threshold())
  write_install_word(19, world.grade_saturation())
  write_install_word(20, world.grade_contrast())
  write_install_word(21, world.grade_vignette())
  write_install_word(22, world.grade_lift())
  write_install_word(23, world.grade_gamma())
  write_install_word(24, world.grade_gain())
  write_install_word(25, world.grade_tone())
  write_install_word(26, world.sky_strength())
  write_install_word(27, world.shadow_softness())
  write_install_word(28, lamps.length())
  for index in 0..<lamps.length() {
    let slot = lamps[index]
    let lamp = world.lamps[slot]
    write_install_word(29 + index * 3, world.entities[slot].id())
    write_install_word(30 + index * 3, lamp.color)
    write_install_word(31 + index * 3, lamp.intensity)
  }
  // every word of the header is written on every emission: the receipt's
  // canonical digest reads the region's bytes, and a word left over from a
  // frame that had more lamps would make it depend on the history
  for index in lamps.length()..<@core.MAX_LAMPS {
    for word in 0..<3 {
      write_install_word(29 + index * 3 + word, 0)
    }
  }
  write_install_word(38, world.ssr_strength())
  for offset in 0..<@core.STRUCTURE_WORDS {
    write_install_word(INSTALL_STRUCTURE + offset, structure[offset])
  }
  let mut cursor = INSTALL_HEADER_WORDS
  for i in 0..<world.used() {
    let entity = world.entity(i)
    if entity.alive() {
      let model = world.world_matrix(i)
      write_entity_at(
        INSTALL_ADDRESS,
        cursor,
        entity,
        Some(model),
        Some(model.normal_matrix()),
        -1,
        world_position=true,
        origin=@core.Vec3L::zero(),
      )
      cursor += ENTITY_WORDS
    }
  }
  runtime.install_hash = hash
  runtime.install_length = cursor * 4
  runtime.install_revision = world.sequence()
  runtime.install_valid = true
  runtime.install_epoch = epoch
  runtime.install_sequence = world.sequence()
  runtime.install_staged = staged_word
  runtime.install_meshes = meshes
  runtime.install_textures = textures
  hash
}

///|
const CANONICAL_BYTES : Int32 = @core.CANONICAL_WORDS * 4

///|
const CANONICAL_MAGIC : Int32 = 0x314E4341

///|
const CANONICAL_ADDRESS : Int32 = @core.CANONICAL_ADDRESS

///|
// a run of linear memory, a word at a time
fn digest_memory(sha : @core.Sha256, address : Int32, length : Int32) -> Unit {
  let words = length / 4
  for index in 0..<words {
    sha.update_word(memory_load_u32(address + index * 4).reinterpret_as_int())
  }
  for index in (words * 4)..<length {
    sha.update_byte(memory_load_u8(address + index).to_byte())
  }
}

///|
fn digest_header(sha : @core.Sha256, stream : Int32) -> Unit {
  sha.update_word(CANONICAL_MAGIC)
  sha.update_word(@core.CANONICAL_VERSION)
  sha.update_word(PROTOCOL_VERSION)
  sha.update_word(stream)
}

///|
fn store_digest(address : Int32, digest : FixedArray[Byte]) -> Unit {
  for index in 0..<32 {
    memory_store_u8(address + index, digest[index].to_int())
  }
}

///|
// every mesh and texture an alive entity draws, in id order, with the bytes the
// renderer is given for it: the 64-bit content hashes the install hash mixes in
// are not a cryptographic promise, so the content itself is what is digested
fn digest_resources(sha : @core.Sha256, world : @core.World) -> Unit {
  let mesh_wanted = FixedArray::make(@core.MAX_MESHES + 1, false)
  let texture_wanted = FixedArray::make(@core.MAX_TEXTURES + 1, false)
  for index in 0..<world.used() {
    let entity = world.entity(index)
    if entity.alive() {
      let mesh_id = entity.mesh_id()
      if entity.shape() == @core.SHAPE_MESH &&
        mesh_id >= 1 &&
        mesh_id <= @core.MAX_MESHES {
        mesh_wanted[mesh_id] = true
      }
      for slot in 0..<@core.TEXTURE_SLOT_COUNT {
        let texture_id = entity.texture_slot(slot)
        if texture_id >= 1 && texture_id <= @core.MAX_TEXTURES {
          texture_wanted[texture_id] = true
        }
      }
    }
  }
  let mut meshes = 0
  for id in 1..<=@core.MAX_MESHES {
    if mesh_wanted[id] {
      meshes += 1
    }
  }
  digest_header(sha, 2)
  sha.update_word(meshes)
  for id in 1..<=@core.MAX_MESHES {
    if mesh_wanted[id] {
      sha.update_word(id)
      match runtime.meshes.get(id) {
        Some(mesh) => {
          let vertex_count = mesh.vertex_count()
          let index_count = mesh.index_count()
          if mesh.topology() != @core.MESH_TOPOLOGY_TRIANGLES {
            sha.update_word(mesh.topology())
          }
          sha.update_word(vertex_count)
          sha.update_word(index_count)
          for index in 0..<(vertex_count * @core.MESH_VERTEX_FLOATS) {
            sha.update_double(mesh.vertices[index])
          }
          for index in 0..<index_count {
            sha.update_word(mesh.indices[index].reinterpret_as_int())
          }
          match mesh.bake() {
            Some(baked) => {
              sha.update_word(1)
              sha.update_word(baked.channels)
              sha.update_word(baked.rays)
              sha.update_word(baked.seed)
              sha.update_double(baked.max_thickness)
              for index in 0..<vertex_count {
                sha.update_double(baked.ao[index])
                sha.update_double(baked.curvature[index])
                sha.update_double(baked.thickness[index])
              }
            }
            None => sha.update_word(0)
          }
          for attribute in [mesh.colours(), mesh.bones(), mesh.skin()] {
            sha.update_word(attribute.length())
            for index in 0..<attribute.length() {
              sha.update_word(attribute[index])
            }
          }
        }
        None => sha.update_word(-1)
      }
    }
  }
  let mut textures = 0
  for id in 1..<=@core.MAX_TEXTURES {
    if texture_wanted[id] {
      textures += 1
    }
  }
  digest_header(sha, 3)
  sha.update_word(textures)
  for id in 1..<=@core.MAX_TEXTURES {
    if texture_wanted[id] {
      sha.update_word(id)
      match runtime.textures.get(id) {
        Some(texture) => {
          let pixels = texture.pixels()
          let byte_count = pixels.length()
          sha.update_word(texture.width())
          sha.update_word(texture.height())
          sha.update_word(texture.wrap())
          sha.update_word(texture.filter())
          sha.update_word(byte_count)
          let words = byte_count / 4
          for index in 0..<words {
            let base = index * 4
            sha.update_word(
              pixels[base].to_int() |
              (pixels[base + 1].to_int() << 8) |
              (pixels[base + 2].to_int() << 16) |
              (pixels[base + 3].to_int() << 24),
            )
          }
          for index in (words * 4)..<byte_count {
            sha.update_byte(pixels[index])
          }
        }
        None => sha.update_word(-1)
      }
    }
  }
}

///|
#export_name("canonical_address")
pub fn canonical_address() -> Int32 {
  CANONICAL_ADDRESS
}

///|
// The canonical digests of the active state, for a receipt. Words: magic, the
// canonical version, the protocol, staged, the tick, the sequence, the code of
// the plan's render and 0; then three SHA-256 of 32 bytes: the world, the
// install, the plan. The world is the authoritative stream of core; the
// install is the install region as the renderer reads it followed by the
// content of every resource it references; the plan is the plan region at the
// current tick, rendered here so the three belong to one state.
#export_name("canonical_digest")
pub fn canonical_digest() -> Int32 {
  let world = active_world()
  let is_staged = staged()
  ignore(emit_install())
  let plan_code = render()
  memory_store_i32(CANONICAL_ADDRESS, CANONICAL_MAGIC)
  memory_store_i32(CANONICAL_ADDRESS + 4, @core.CANONICAL_VERSION)
  memory_store_i32(CANONICAL_ADDRESS + 8, PROTOCOL_VERSION)
  memory_store_i32(CANONICAL_ADDRESS + 12, if is_staged { 1 } else { 0 })
  memory_store_i32(CANONICAL_ADDRESS + 16, runtime.tick)
  memory_store_i32(CANONICAL_ADDRESS + 20, world.sequence())
  memory_store_i32(CANONICAL_ADDRESS + 24, plan_code)
  memory_store_i32(CANONICAL_ADDRESS + 28, 0)
  store_digest(CANONICAL_ADDRESS + 32, world.canonical_sha256())
  let install = @core.Sha256::new()
  digest_header(install, 1)
  digest_memory(install, INSTALL_ADDRESS, runtime.install_length)
  digest_resources(install, world)
  store_digest(CANONICAL_ADDRESS + 64, install.digest())
  let plan = @core.Sha256::new()
  digest_header(plan, 4)
  if plan_code >= 0 {
    digest_memory(plan, PLAN_ADDRESS, runtime.plan_length)
  }
  store_digest(CANONICAL_ADDRESS + 96, plan.digest())
  CANONICAL_BYTES
}
