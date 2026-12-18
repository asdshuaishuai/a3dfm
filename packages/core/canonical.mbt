///|
// an axis of the world frame on the stream: inside an Int32 it is the one word
// it always was, any other is the marker word (Int32's least value, never a
// narrow axis) followed by its low and high words
fn wide(put : (Int32) -> Unit, value : Int64) -> Unit {
  if value > -2_147_483_648L && value <= 2_147_483_647L {
    put(value.to_int())
  } else {
    put(-2_147_483_648)
    put((value & 0xFFFF_FFFFL).to_int())
    put((value >> 32).to_int())
  }
}

///|
// "AWF1": an authoritative world, version 1
pub const CANONICAL_MAGIC : Int32 = 0x31465741

///|
pub const CANONICAL_VERSION : Int32 = 1

///|
// the authoritative world as one unambiguous stream of little-endian 32-bit
// words: a magic, a version, the protocol, then one section per table, each a
// tag, its count and its living rows with every field, default or not. What
// the state hash leaves out is left out here too: labels, the last spawned or
// failed command, the pick, the next entity id, and everything that is
// evaluated from tick to tick

///|
pub fn World::canonical_words(self : World) -> Array[Int32] {
  let words : Array[Int32] = []
  let put = fn(word : Int32) -> Unit { words.push(word) }
  let vec = fn(value : Vec3) -> Unit {
    put(value.x)
    put(value.y)
    put(value.z)
  }
  let vec_l = fn(value : Vec3L) -> Unit {
    wide(put, value.x)
    wide(put, value.y)
    wide(put, value.z)
  }
  let flag = fn(value : Bool) -> Unit { put(if value { 1 } else { 0 }) }
  put(CANONICAL_MAGIC)
  put(CANONICAL_VERSION)
  put(PROTOCOL_VERSION)
  put(1)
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
  if self.auto_exposure > 0 {
    put(self.auto_exposure)
  }
  if self.colour_space > 0 {
    put(self.colour_space)
  }
  if self.brdf_model > 0 {
    put(self.brdf_model)
  }
  let mut count = 0
  for entity in self.entities {
    if entity.alive {
      count += 1
    }
  }
  put(2)
  put(count)
  for entity in self.entities {
    if entity.alive {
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
      if entity.ior != IOR_DEFAULT {
        put(entity.ior)
      }
      put(entity.specular)
      put(entity.opacity_mode)
      put(entity.ao_texture_id)
      put(entity.height_texture_id)
      put(entity.height_scale)
      put(entity.scatter)
      if entity.shell_edge > 0 || entity.shell_rim > 0 {
        put(entity.shell_edge)
        put(entity.shell_rim)
      }
      if entity.line_width != ONE {
        put(entity.line_width)
      }
      if entity.shading != SHADING_PBR {
        put(entity.shading)
        put(entity.toon_softness)
      }
      if entity.outline_width > 0 {
        put(entity.outline_width)
        put(entity.outline_color)
      }
      if entity.anisotropy > 0 {
        put(entity.anisotropy)
        put(entity.anisotropy_rotation)
      }
      if entity.light_ramp_texture_id > 0 {
        put(entity.light_ramp_texture_id)
      }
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
  }
  count = 0
  for track in self.tracks {
    if track.alive {
      count += 1
    }
  }
  put(3)
  put(count)
  for track in self.tracks {
    if track.alive {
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
      for index in 0..<(track.key_count * 4) {
        wide(put, track.keys[index])
      }
    }
  }
  count = 0
  for emitter in self.emitters {
    if emitter.alive {
      count += 1
    }
  }
  put(4)
  put(count)
  for index in 0..<self.emitters.length() {
    let emitter = self.emitters[index]
    if emitter.alive {
      put(index)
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
  }
  count = 0
  for collider in self.colliders {
    if collider.alive {
      count += 1
    }
  }
  put(5)
  put(count)
  for index in 0..<self.colliders.length() {
    let collider = self.colliders[index]
    if collider.alive {
      put(index)
      put(collider.kind)
      put(collider.flags)
    }
  }
  count = 0
  for lamp in self.lamps {
    if lamp.alive {
      count += 1
    }
  }
  put(6)
  put(count)
  for index in 0..<self.lamps.length() {
    let lamp = self.lamps[index]
    if lamp.alive {
      put(index)
      put(lamp.color)
      put(lamp.intensity)
    }
  }
  count = 0
  for scatter in self.scatters {
    if scatter.alive {
      count += 1
    }
  }
  put(7)
  put(count)
  for index in 0..<self.scatters.length() {
    let scatter = self.scatters[index]
    if scatter.alive {
      put(index)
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
pub fn World::canonical_sha256(self : World) -> FixedArray[Byte] {
  let sha = Sha256::new()
  for word in self.canonical_words() {
    sha.update_word(word)
  }
  sha.digest()
}
