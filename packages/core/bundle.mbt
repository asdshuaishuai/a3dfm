///|
// the authoritative world as a stream that reads back: every field of every living
// row is written, the default ones too, and so are the next entity id and the last
// spawned and failed command, which the state hash leaves out. The canonical stream
// (canonical.mbt) is a hash's input and skips what is default; this one is a
// scene's storage and cannot. What a tick evaluates (the launch poses, the entity
// index, the tracks' hash, the simulation's checkpoints) is left out and made again
pub fn World::bundle_words(self : World) -> Array[Int32] {
  let words : Array[Int32] = []
  let put = fn(word : Int32) -> Unit { words.push(word) }
  let wide = fn(value : Int64) -> Unit { bundle_put_wide(put, value) }
  let vec = fn(value : Vec3) -> Unit {
    put(value.x)
    put(value.y)
    put(value.z)
  }
  let vec_l = fn(value : Vec3L) -> Unit {
    wide(value.x)
    wide(value.y)
    wide(value.z)
  }
  let flag = fn(value : Bool) -> Unit { put(if value { 1 } else { 0 }) }
  put(BUNDLE_MAGIC)
  put(BUNDLE_VERSION)
  put(PROTOCOL_VERSION)
  put(self.capacity)
  put(self.asset_budget)
  put(self.used)
  put(self.next_id)
  put(self.seed.reinterpret_as_int())
  put(self.sequence)
  vec_l(self.camera.position)
  vec_l(self.camera.target)
  put(self.camera.focal)
  vec_l(self.light_position)
  put(self.light_color)
  put(self.exposure)
  put(self.ambient_color)
  put(self.ambient_intensity)
  put(self.ao_strength)
  put(self.ao_radius)
  put(self.bloom_strength)
  put(self.bloom_threshold)
  put(self.grade_saturation)
  put(self.grade_contrast)
  put(self.grade_vignette)
  put(self.grade_lift)
  put(self.grade_gamma)
  put(self.grade_gain)
  put(self.grade_tone)
  put(self.sky_strength)
  put(self.shadow_softness)
  put(self.ssr_strength)
  put(self.ambient_model)
  put(self.lamp_shadows)
  put(self.sky_background)
  put(self.haze)
  put(self.haze_distance)
  put(self.star_field)
  put(self.aperture)
  put(self.focus)
  put(self.auto_exposure)
  put(self.colour_space)
  put(self.brdf_model)
  put(self.last_spawned)
  put(self.last_error)
  put(self.query_id)
  put(2)
  put(self.used)
  for index in 0..<self.used {
    let entity = self.entities[index]
    flag(entity.alive)
    put(entity.id)
    put(entity.shape)
    vec_l(entity.position)
    vec(entity.scale)
    vec(entity.rotation)
    put(entity.color)
    put(entity.metallic)
    put(entity.roughness)
    put(entity.emissive)
    put(entity.opacity)
    put(entity.transmission)
    put(entity.ior)
    put(entity.specular)
    put(entity.opacity_mode)
    put(entity.ao_texture_id)
    put(entity.height_texture_id)
    put(entity.height_scale)
    put(entity.scatter)
    put(entity.shell_edge)
    put(entity.shell_rim)
    put(entity.line_width)
    put(entity.shading)
    put(entity.toon_softness)
    put(entity.outline_width)
    put(entity.outline_color)
    put(entity.anisotropy)
    put(entity.anisotropy_rotation)
    put(entity.light_ramp_texture_id)
    put(entity.absorption)
    put(entity.pattern)
    put(entity.pattern_scale)
    put(entity.clearcoat)
    put(entity.mesh_id)
    put(entity.texture_id)
    put(entity.normal_texture_id)
    put(entity.roughness_texture_id)
    put(entity.emissive_texture_id)
    put(entity.metallic_texture_id)
    put(entity.parent_id)
    put(entity.uv_scale_x)
    put(entity.uv_scale_y)
    put(entity.uv_offset_x)
    put(entity.uv_offset_y)
  }
  put(3)
  put(MAX_TRACKS)
  for index in 0..<MAX_TRACKS {
    let track = self.tracks[index]
    flag(track.alive)
    put(track.id)
    put(track.target)
    put(track.property)
    put(track.kind)
    put(track.mode)
    put(track.interp)
    put(track.start)
    put(track.length)
    put(track.offset)
    flag(track.relative)
    flag(track.angles)
    vec(track.wrap)
    put(track.key_count)
    for key in 0..<(track.key_count * 4) {
      wide(track.keys[key])
    }
  }
  put(4)
  put(self.used)
  for index in 0..<self.used {
    let emitter = self.emitters[index]
    flag(emitter.alive)
    put(emitter.count)
    put(emitter.speed)
    put(emitter.spread)
    put(emitter.tilt)
    put(emitter.gravity)
    put(emitter.life)
    put(emitter.period)
    put(emitter.seed)
    put(emitter.floor)
    put(emitter.trail)
    put(emitter.burst)
    put(emitter.stretch)
    put(emitter.phase)
    flag(emitter.collide)
    put(emitter.restitution)
    put(emitter.friction)
    put(emitter.drag)
    put(emitter.settle_speed)
  }
  put(5)
  put(self.used)
  for index in 0..<self.used {
    let collider = self.colliders[index]
    flag(collider.alive)
    put(collider.kind)
    put(collider.flags)
  }
  put(6)
  put(self.used)
  for index in 0..<self.used {
    let lamp = self.lamps[index]
    flag(lamp.alive)
    put(lamp.color)
    put(lamp.intensity)
  }
  put(7)
  put(self.used)
  for index in 0..<self.used {
    let scatter = self.scatters[index]
    flag(scatter.alive)
    put(scatter.resolution)
    put(scatter.iterations)
    put(scatter.diffusivity)
    vec(scatter.centre)
    vec(scatter.half_extent)
    put(scatter.extinction)
    put(scatter.emission)
    put(scatter.operator)
    put(scatter.anisotropy)
    put(scatter.light_steps)
    put(scatter.edge_fade)
    put(scatter.source)
    put(scatter.noise_octaves)
    put(scatter.noise_frequency)
    put(scatter.noise_seed)
    put(scatter.coverage)
    put(scatter.detail)
    put(scatter.warp)
    put(scatter.base_feather)
    put(scatter.density)
    put(scatter.scatter_octaves)
    put(scatter.powder)
    put(scatter.ambient_gradient)
    put(scatter.normal_shading)
    put(scatter.rim)
    put(scatter.receive_shadow)
    put(scatter.cast_shadow)
    put(scatter.carry)
  }
  put(8)
  flag(self.space_time.alive)
  put(self.space_time.id)
  put(self.space_time.metric)
  put(self.space_time.radius)
  put(self.space_time.extent)
  flag(self.celestial.alive)
  put(self.celestial.id)
  put(self.celestial.kind)
  put(self.celestial.inner)
  put(self.celestial.outer)
  put(self.celestial.temperature)
  put(self.celestial.brightness)
  put(self.celestial.time_scale)
  put(self.celestial.loop_ticks)
  put(self.celestial.turbulence)
  words
}

///|
fn bundle_flag(word : Int32) -> Bool {
  word != 0
}

///|
// a world from a stream the writer above made, into the world it is given after
// emptying it: ERR_MALFORMED when the stream is not one, ends early or names a
// capacity the tiers do not hold. The reader is meant for a world made anew, which
// a failed read leaves to be thrown away
pub fn World::read_bundle(
  self : World,
  source : @assets.BundleSource,
  cursor : @assets.BundleCursor,
) -> Int32 {
  let take = fn() -> Int32 { cursor.word(source) }
  let wide = fn() -> Int64 { cursor.wide(source) }
  let vec = fn() -> Vec3 {
    let x = take()
    let y = take()
    let z = take()
    { x, y, z, }
  }
  let vec_l = fn() -> Vec3L {
    let x = wide()
    let y = wide()
    let z = wide()
    { x, y, z, }
  }
  if take() != @assets.BUNDLE_MAGIC ||
    take() != @assets.BUNDLE_VERSION ||
    take() != PROTOCOL_VERSION {
    return ERR_MALFORMED
  }
  let capacity = take()
  let asset_budget = take()
  let used = take()
  let next_id = take()
  let seed = take()
  let sequence = take()
  let camera_position = vec_l()
  let camera_target = vec_l()
  let camera_focal = take()
  let light_position = vec_l()
  let light_color = take()
  let exposure = take()
  let ambient_color = take()
  let ambient_intensity = take()
  let ao_strength = take()
  let ao_radius = take()
  let bloom_strength = take()
  let bloom_threshold = take()
  let grade_saturation = take()
  let grade_contrast = take()
  let grade_vignette = take()
  let grade_lift = take()
  let grade_gamma = take()
  let grade_gain = take()
  let grade_tone = take()
  let sky_strength = take()
  let shadow_softness = take()
  let ssr_strength = take()
  let ambient_model = take()
  let lamp_shadows = take()
  let sky_background = take()
  let haze = take()
  let haze_distance = take()
  let star_field = take()
  let aperture = take()
  let focus = take()
  let auto_exposure = take()
  let colour_space = take()
  let brdf_model = take()
  let last_spawned = take()
  let last_error = take()
  let query_id = take()
  if cursor.failed {
    return ERR_MALFORMED
  }
  self.reset(seed.reinterpret_as_uint())
  if self.set_capacity(capacity) != ERR_NONE ||
    used < 0 ||
    used > self.capacity ||
    next_id < 1 {
    return ERR_MALFORMED
  }
  if cursor.failed || take() != 2 || take() != used {
    return ERR_MALFORMED
  }
  for index in 0..<used {
    let alive = bundle_flag(take())
    let id = take()
    let shape = take()
    let position = vec_l()
    let scale = vec()
    let rotation = vec()
    let color = take()
    let metallic = take()
    let roughness = take()
    let emissive = take()
    let opacity = take()
    let transmission = take()
    let ior = take()
    let specular = take()
    let opacity_mode = take()
    let ao_texture_id = take()
    let height_texture_id = take()
    let height_scale = take()
    let scatter = take()
    let shell_edge = take()
    let shell_rim = take()
    let line_width = take()
    let shading = take()
    let toon_softness = take()
    let outline_width = take()
    let outline_color = take()
    let anisotropy = take()
    let anisotropy_rotation = take()
    let light_ramp_texture_id = take()
    let absorption = take()
    let pattern = take()
    let pattern_scale = take()
    let clearcoat = take()
    let mesh_id = take()
    let texture_id = take()
    let normal_texture_id = take()
    let roughness_texture_id = take()
    let emissive_texture_id = take()
    let metallic_texture_id = take()
    let parent_id = take()
    let uv_scale_x = take()
    let uv_scale_y = take()
    let uv_offset_x = take()
    let uv_offset_y = take()

    self.entities[index] = Entity::{
      alive,
      id,
      shape,
      position,
      scale,
      rotation,
      color,
      metallic,
      roughness,
      emissive,
      opacity,
      transmission,
      ior,
      specular,
      opacity_mode,
      ao_texture_id,
      height_texture_id,
      height_scale,
      scatter,
      shell_edge,
      shell_rim,
      line_width,
      shading,
      toon_softness,
      outline_width,
      outline_color,
      anisotropy,
      anisotropy_rotation,
      light_ramp_texture_id,
      absorption,
      pattern,
      pattern_scale,
      clearcoat,
      mesh_id,
      texture_id,
      normal_texture_id,
      roughness_texture_id,
      emissive_texture_id,
      metallic_texture_id,
      parent_id,
      uv_scale_x,
      uv_scale_y,
      uv_offset_x,
      uv_offset_y,
    }
  }
  if cursor.failed || take() != 3 || take() != MAX_TRACKS {
    return ERR_MALFORMED
  }
  for index in 0..<MAX_TRACKS {
    let alive = bundle_flag(take())
    let id = take()
    let target = take()
    let property = take()
    let kind = take()
    let mode = take()
    let interp = take()
    let start = take()
    let length = take()
    let offset = take()
    let relative = bundle_flag(take())
    let angles = bundle_flag(take())
    let wrap = vec()
    let key_count = take()
    if key_count < 0 || key_count > MAX_TRACK_KEYS {
      return ERR_MALFORMED
    }
    // an empty track's keys are made when it is given some, as a track command does
    let keys = if key_count > 0 {
      let made : FixedArray[Int64] = FixedArray::make(MAX_TRACK_KEYS * 4, 0L)
      for key in 0..<(key_count * 4) {
        made[key] = wide()
      }
      made
    } else {
      self.tracks[index].keys
    }

    self.tracks[index] = Track::{
      alive,
      keys,
      id,
      target,
      property,
      kind,
      mode,
      interp,
      start,
      length,
      offset,
      relative,
      angles,
      wrap,
      key_count,
    }
  }
  if cursor.failed || take() != 4 || take() != used {
    return ERR_MALFORMED
  }
  for index in 0..<used {
    let alive = bundle_flag(take())
    let count = take()
    let speed = take()
    let spread = take()
    let tilt = take()
    let gravity = take()
    let life = take()
    let period = take()
    let seed = take()
    let floor = take()
    let trail = take()
    let burst = take()
    let stretch = take()
    let phase = take()
    let collide = bundle_flag(take())
    let restitution = take()
    let friction = take()
    let drag = take()
    let settle_speed = take()

    self.emitters[index] = Emitter::{
      alive,
      count,
      speed,
      spread,
      tilt,
      gravity,
      life,
      period,
      seed,
      floor,
      trail,
      burst,
      stretch,
      phase,
      collide,
      restitution,
      friction,
      drag,
      settle_speed,
    }
  }
  if cursor.failed || take() != 5 || take() != used {
    return ERR_MALFORMED
  }
  for index in 0..<used {
    let alive = bundle_flag(take())
    let kind = take()
    let flags = take()

    self.colliders[index] = Collider::{ alive, kind, flags, }
  }
  if cursor.failed || take() != 6 || take() != used {
    return ERR_MALFORMED
  }
  for index in 0..<used {
    let alive = bundle_flag(take())
    let color = take()
    let intensity = take()

    self.lamps[index] = Lamp::{ alive, color, intensity, }
  }
  if cursor.failed || take() != 7 || take() != used {
    return ERR_MALFORMED
  }
  for index in 0..<used {
    let alive = bundle_flag(take())
    let resolution = take()
    let iterations = take()
    let diffusivity = take()
    let centre = vec()
    let half_extent = vec()
    let extinction = take()
    let emission = take()
    let operator = take()
    let anisotropy = take()
    let light_steps = take()
    let edge_fade = take()
    let source = take()
    let noise_octaves = take()
    let noise_frequency = take()
    let noise_seed = take()
    let coverage = take()
    let detail = take()
    let warp = take()
    let base_feather = take()
    let density = take()
    let scatter_octaves = take()
    let powder = take()
    let ambient_gradient = take()
    let normal_shading = take()
    let rim = take()
    let receive_shadow = take()
    let cast_shadow = take()
    let carry = take()

    self.scatters[index] = Scatter::{
      alive,
      resolution,
      iterations,
      diffusivity,
      centre,
      half_extent,
      extinction,
      emission,
      operator,
      anisotropy,
      light_steps,
      edge_fade,
      source,
      noise_octaves,
      noise_frequency,
      noise_seed,
      coverage,
      detail,
      warp,
      base_feather,
      density,
      scatter_octaves,
      powder,
      ambient_gradient,
      normal_shading,
      rim,
      receive_shadow,
      cast_shadow,
      carry,
    }
  }
  if cursor.failed || take() != 8 {
    return ERR_MALFORMED
  }
  let alive = bundle_flag(take())
  let id = take()
  let metric = take()
  let radius = take()
  let extent = take()
  self.space_time = { alive, id, metric, radius, extent, }
  let alive = bundle_flag(take())
  let id = take()
  let kind = take()
  let inner = take()
  let outer = take()
  let temperature = take()
  let brightness = take()
  let time_scale = take()
  let loop_ticks = take()
  let turbulence = take()
  self.celestial = {
    alive,
    id,
    kind,
    inner,
    outer,
    temperature,
    brightness,
    time_scale,
    loop_ticks,
    turbulence,
  }
  if cursor.failed {
    return ERR_MALFORMED
  }
  self.asset_budget = asset_budget
  self.used = used
  self.next_id = next_id
  self.sequence = sequence
  self.camera = {
    position: camera_position,
    target: camera_target,
    focal: camera_focal,
  }
  self.light_position = light_position
  self.light_color = light_color
  self.exposure = exposure
  self.ambient_color = ambient_color
  self.ambient_intensity = ambient_intensity
  self.ao_strength = ao_strength
  self.ao_radius = ao_radius
  self.bloom_strength = bloom_strength
  self.bloom_threshold = bloom_threshold
  self.grade_saturation = grade_saturation
  self.grade_contrast = grade_contrast
  self.grade_vignette = grade_vignette
  self.grade_lift = grade_lift
  self.grade_gamma = grade_gamma
  self.grade_gain = grade_gain
  self.grade_tone = grade_tone
  self.sky_strength = sky_strength
  self.shadow_softness = shadow_softness
  self.ssr_strength = ssr_strength
  self.ambient_model = ambient_model
  self.lamp_shadows = lamp_shadows
  self.sky_background = sky_background
  self.haze = haze
  self.haze_distance = haze_distance
  self.star_field = star_field
  self.aperture = aperture
  self.focus = focus
  self.auto_exposure = auto_exposure
  self.colour_space = colour_space
  self.brdf_model = brdf_model
  self.last_spawned = last_spawned
  self.last_error = last_error
  self.query_id = query_id
  self.index_rebuild()
  self.temporal_valid = false
  self.sim_state = None
  ERR_NONE
}

///|
pub fn bundle_cursor() -> @assets.BundleCursor {
  @assets.BundleCursor::new()
}

///|
// that every mesh and texture a living entity names is in the stores a stream
// brought: ERR_MALFORMED for one that is not
pub fn World::bundle_references(
  self : World,
  meshes : MeshStore,
  textures : TextureStore,
) -> Int32 {
  for index in 0..<self.used {
    let entity = self.entities[index]
    if entity.alive {
      if entity.mesh_id > 0 && meshes.get(entity.mesh_id) is None {
        return ERR_MALFORMED
      }
      for
        texture in [
          entity.texture_id,
          entity.normal_texture_id,
          entity.roughness_texture_id,
          entity.emissive_texture_id,
          entity.metallic_texture_id,
          entity.ao_texture_id,
          entity.height_texture_id,
          entity.light_ramp_texture_id,
        ] {
        if texture > 0 && textures.get(texture) is None {
          return ERR_MALFORMED
        }
      }
    }
  }
  ERR_NONE
}
