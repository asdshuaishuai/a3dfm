///|
const INSTANCE_FLOATS : Int32 = @core.PARTICLE_FLOATS

///|
const INSTANCE_CACHE_LIMIT : Int32 = @core.MAX_ENTITIES

///|
priv struct DrawGroup {
  // the sixteen hex digits of the key's two words, named once per group for
  // the renderers' caches
  key : String
  lo : Int32
  hi : Int32
  // the first draw as an object: the one every draw of the group shades like
  first : JsValue
  // the group's draws. A plan that carries its words (every plan the engine
  // hands out) is read through them, and a draw is its record number: no other
  // object is made. A plan that came without them, a spread copy or a
  // hand-made one, names its draws by their objects
  plan : JsValue
  words : JsValue
  floats : JsValue
  particleCounts : JsValue
  particles : JsValue
  // the plan's block words (`clusters.mbt`): which of a draw's blocks a class of
  // passes draws. Undefined for a plan made without them
  clusters : JsValue
  slots : Array[Int32]
  objects : Array[JsValue]
}

///|
// a surface whose reflection is traced from the buffer. The limit is 0.6, not the
// 0.7 the main shader's inline trace takes: a rougher surface costs eight rays a
// texel for a reflection that is barely there
fn group_glossy(group : DrawGroup) -> Bool {
  js_float(group.first, "roughness") <= 0.6
}

///|
// a transmissive surface at full opacity: it is drawn with the transparent groups,
// because it shows the scene behind it, but nothing of it is blended away, so its
// reflection is traced from the buffer like an opaque surface's
fn group_refractive(group : DrawGroup) -> Bool {
  js_float(group.first, "transmission") > 0.0001 &&
  js_float(group.first, "opacity") >= 0.9999 &&
  js_string(group.first, "opacityMode") == "auto" &&
  group_glossy(group)
}

///|
// which draws may share one instanced draw: the key is the one the wasm host
// mixed into the plan's record from the words that decide how a draw is
// shaded, carried in the record. The selected draw is marked, so the selection
// never lands on its twins
fn group_key(draw : JsValue, plan : JsValue) -> (Int32, Int32) {
  let mut lo = js_int(draw, "groupKeyLo")
  let mut hi = js_int(draw, "groupKeyHi")
  if js_int(draw, "shape") == @core.SHAPE_ORB &&
    js_int(draw, "particleCount") > 0 {
    lo = lo ^ 0x0FA11C1E
    hi = hi ^ 0x5FA11C1E
  }
  if js_int(draw, "id") == js_int(plan, "selectedId") {
    lo = lo ^ 0x05E1ECE0
    hi = hi ^ 0x50E1ECE0
  }
  (lo, hi)
}

///|
fn group_typed(group : DrawGroup) -> Bool {
  !js_is_undefined(group.words)
}

///|
// where a draw's record begins in the plan's words
fn group_base(group : DrawGroup, index : Int32) -> Int32 {
  REQUEST_HEADER_WORDS + group.slots[index] * PLAN_RECORD_WORDS
}

///|
// a draw's object
fn group_draw(group : DrawGroup, index : Int32) -> JsValue {
  if group_typed(group) {
    js_call1(
      js_get(group.plan, "materialise"),
      js_undefined(),
      to_js(group.slots[index]),
    )
  } else {
    group.objects[index]
  }
}

///|
// a group's draws as objects: what the tools that read groups get
fn group_draw_objects(group : DrawGroup) -> Array[JsValue] {
  if group_typed(group) {
    let objects : Array[JsValue] = []
    for index in 0..<group.slots.length() {
      objects.push(group_draw(group, index))
    }
    objects
  } else {
    group.objects
  }
}

///|
fn object_groups(plan : JsValue) -> Array[DrawGroup] {
  let groups : Array[DrawGroup] = []
  let draws = js_get(plan, "draws")
  for index in 0..<js_array_length(draws) {
    let draw = js_array_get(draws, index)
    let (lo, hi) = group_key(draw, plan)
    let mut existing = -1
    for group_index in 0..<groups.length() {
      if groups[group_index].lo == lo && groups[group_index].hi == hi {
        existing = group_index
        break
      }
    }
    if existing >= 0 {
      groups[existing].objects.push(draw)
    } else {
      groups.push(DrawGroup::{
        key: Pair::new(lo, hi).hex(),
        lo,
        hi,
        first: draw,
        plan,
        words: js_undefined(),
        floats: js_undefined(),
        particleCounts: js_null(),
        particles: js_null(),
        clusters: js_undefined(),
        slots: [],
        objects: [draw],
      })
    }
  }
  groups
}

///|
fn group_draws(plan : JsValue) -> Array[DrawGroup] {
  let words = js_get(plan, "words")
  if js_is_undefined(words) {
    return object_groups(plan)
  }
  // grouped once per plan: the renderers ask several times a frame (what to
  // draw, what casts, in what order), and every one of them finds the groups
  let grouped = js_get(plan, "groups")
  if !js_is_undefined(grouped) {
    return from_js(grouped)
  }
  let typed : JsInt32Array = from_js(words)
  let selected = js_int(plan, "selectedId")
  let floats = js_get(plan, "floats")
  let particle_counts = js_get(plan, "particleCounts")
  let particles = js_get(plan, "particles")
  let clusters = js_get(plan, "clusters")
  let materialise = js_get(plan, "materialise")
  let groups : Array[DrawGroup] = []
  for index in 0..<js_int(plan, "entityCount") {
    let base = REQUEST_HEADER_WORDS + index * PLAN_RECORD_WORDS
    let mut lo = i32_get(typed, base + @core.ENT_KEY_LO)
    let mut hi = i32_get(typed, base + @core.ENT_KEY_HI)
    if i32_get(typed, base + @core.ENT_SHAPE) == @core.SHAPE_ORB &&
      !js_is_null(particle_counts) &&
      i32_get(from_js(particle_counts), index) > 0 {
      lo = lo ^ 0x0FA11C1E
      hi = hi ^ 0x5FA11C1E
    }
    if i32_get(typed, base + @core.ENT_ID) == selected {
      lo = lo ^ 0x05E1ECE0
      hi = hi ^ 0x50E1ECE0
    }
    let mut existing = -1
    for group_index in 0..<groups.length() {
      if groups[group_index].lo == lo && groups[group_index].hi == hi {
        existing = group_index
        break
      }
    }
    if existing >= 0 {
      groups[existing].slots.push(index)
    } else {
      groups.push(DrawGroup::{
        key: Pair::new(lo, hi).hex(),
        lo,
        hi,
        // the one object a group costs: what its draws shade like
        first: js_call1(materialise, js_undefined(), to_js(index)),
        plan,
        words,
        floats,
        particleCounts: particle_counts,
        particles,
        clusters,
        slots: [index],
        objects: [],
      })
    }
  }
  js_define_hidden(from_js(plan), "groups", to_js(groups))
  groups
}

///|
fn shadow_groups(plan : JsValue) -> Array[(Int32, DrawGroup)] {
  shadow_casters(group_draws(plan))
}

///|

///|
fn draw_is_shell(draw : JsValue) -> Bool {
  js_float(draw, "shellEdge") > 0.0001 || js_float(draw, "shellRim") > 0.0001
}

///|
fn shadow_casters(groups : Array[DrawGroup]) -> Array[(Int32, DrawGroup)] {
  let casters : Array[(Int32, DrawGroup)] = []
  for index in 0..<groups.length() {
    let group = groups[index]
    let mode = js_string(group.first, "opacityMode")
    if js_float(group.first, "transmission") <= 0.0001 &&
      mode != "additive" &&
      !(mode != "opaque" && draw_is_shell(group.first)) {
      casters.push((index, group))
    }
  }
  casters
}

///|
fn group_depth(plan : JsValue, group : DrawGroup) -> Float {
  let eye = js_get(js_get(plan, "camera"), "position")
  let position = js_get(group.first, "position")
  let dx = js_float(position, "x") - js_float(eye, "x")
  let dy = js_float(position, "y") - js_float(eye, "y")
  let dz = js_float(position, "z") - js_float(eye, "z")
  dx * dx + dy * dy + dz * dz
}

///|
fn ordered_groups(
  plan : JsValue,
  groups : Array[DrawGroup],
) -> Array[DrawGroup] {
  let solid : Array[DrawGroup] = []
  let transparent : Array[DrawGroup] = []
  for group in groups {
    // opaque and cutout keep their depth: only the automatic mode blends below full opacity
    let mode = js_string(group.first, "opacityMode")
    let blends = mode == "additive" ||
      (
        mode == "auto" &&
        (
          js_float(group.first, "opacity") < 0.9999 ||
          js_float(group.first, "transmission") > 0.0001 ||
          draw_is_shell(group.first)
        )
      )
    if blends {
      transparent.push(group)
    } else {
      solid.push(group)
    }
  }
  for index in 1..<transparent.length() {
    let value = transparent[index]
    let depth = group_depth(plan, value)
    let mut cursor = index - 1
    while cursor >= 0 && group_depth(plan, transparent[cursor]) < depth {
      transparent[cursor + 1] = transparent[cursor]
      cursor = cursor - 1
    }
    transparent[cursor + 1] = value
  }
  solid + transparent
}

///|

///|
fn draw_instances(draw : JsValue) -> Int32 {
  let particles = js_int(draw, "particleCount")
  if particles > 0 {
    particles
  } else {
    1
  }
}

///|
// the particles that stand for a draw: none is no emitter
fn group_particles(group : DrawGroup, index : Int32) -> Int32 {
  if group_typed(group) {
    if js_is_null(group.particleCounts) {
      0
    } else {
      let counts : JsInt32Array = from_js(group.particleCounts)
      i32_get(counts, group.slots[index])
    }
  } else {
    js_int(group.objects[index], "particleCount")
  }
}

///|
// how many instances a draw of the group takes: a particle draw is one per
// particle, anything else one
fn group_draw_instances(group : DrawGroup, index : Int32) -> Int32 {
  let particles = group_particles(group, index)
  if particles > 0 {
    particles
  } else {
    1
  }
}

///|
fn group_instance_count(group : DrawGroup) -> Int32 {
  let mut count = 0
  for index in 0..<group.slots.length() {
    count += group_draw_instances(group, index)
  }
  for draw in group.objects {
    count += draw_instances(draw)
  }
  count
}

///|
// the matrices of the group's instances in a row: twenty-five floats each, a
// draw's own or those of its particles
fn instance_matrices(group : DrawGroup) -> JsFloat32Array {
  let output = js_f32_array_new(group_instance_count(group) * INSTANCE_FLOATS)
  let mut cursor = 0
  if group_typed(group) {
    let floats : JsFloat32Array = from_js(group.floats)
    for index in 0..<group.slots.length() {
      let particles = group_particles(group, index)
      if particles > 0 {
        let matrices : JsFloat32Array = from_js(
          js_array_get(group.particles, group.slots[index]),
        )
        for offset in 0..<(particles * INSTANCE_FLOATS) {
          float_set(output, cursor + offset, float_get(matrices, offset))
        }
        cursor += particles * INSTANCE_FLOATS
      } else {
        // a draw's own matrix and normal matrix are twenty-five floats in a row
        let base = group_base(group, index) + @core.ENT_MODEL
        for offset in 0..<INSTANCE_FLOATS {
          float_set(output, cursor + offset, float_get(floats, base + offset))
        }
        cursor += INSTANCE_FLOATS
      }
    }
  } else {
    for draw in group.objects {
      let particles = js_int(draw, "particleCount")
      if particles > 0 {
        let matrices : JsFloat32Array = from_js(
          js_get(draw, "particleMatrices"),
        )
        for offset in 0..<(particles * INSTANCE_FLOATS) {
          float_set(output, cursor + offset, float_get(matrices, offset))
        }
        cursor += particles * INSTANCE_FLOATS
      } else {
        let model = js_numbers(js_get(draw, "model"))
        let normal = js_numbers(js_get(draw, "normalMatrix"))
        for offset in 0..<16 {
          float_set(output, cursor + offset, model[offset])
        }
        for offset in 0..<9 {
          float_set(output, cursor + 16 + offset, normal[offset])
        }
        cursor += INSTANCE_FLOATS
      }
    }
  }
  output
}

///|
// the group's own matrices as two 32-bit words: what a draw's matrices became
// this frame is carried in its record, mixed where the record was written, and
// a particle draw's are read from its typed array
fn group_snapshot_hash(group : DrawGroup) -> String {
  let hash = Pair::new(0x6A09E667, 0x3C6EF372)
  if group_typed(group) {
    let words : JsInt32Array = from_js(group.words)
    hash.mix(group.slots.length())
    for index in 0..<group.slots.length() {
      let slot = group.slots[index]
      let base = group_base(group, index)
      hash.mix(i32_get(words, base + @core.ENT_ID))
      let particles = group_particles(group, index)
      hash.mix(particles)
      if particles > 0 {
        let matrices : JsFloat32Array = from_js(
          js_array_get(group.particles, slot),
        )
        for offset in 0..<(particles * INSTANCE_FLOATS) {
          hash.mix(float_get(matrices, offset).reinterpret_as_int())
        }
      } else {
        let (matrix_lo, matrix_hi) = (
          i32_get(words, base + @core.ENT_MATRIX_LO),
          i32_get(words, base + @core.ENT_MATRIX_HI),
        )
        hash.mix(matrix_lo)
        hash.mix(matrix_hi)
      }
    }
  } else {
    hash.mix(group.objects.length())
    for draw in group.objects {
      hash.mix(js_int(draw, "id"))
      let particles = js_int(draw, "particleCount")
      hash.mix(particles)
      if particles > 0 {
        let matrices : JsFloat32Array = from_js(
          js_get(draw, "particleMatrices"),
        )
        for offset in 0..<(particles * INSTANCE_FLOATS) {
          hash.mix(float_get(matrices, offset).reinterpret_as_int())
        }
      } else {
        hash.mix(js_int(draw, "matrixHashLo"))
        hash.mix(js_int(draw, "matrixHashHi"))
      }
    }
  }
  hash.hex()
}

///|
// the half-extent of a draw's box: its shape's or its mesh's, each recorded with the mesh
// the renderer holds
fn draw_half_extents(
  shape_half : (Int32) -> (Float, Float, Float),
  mesh_half_of : (Int32) -> (Float, Float, Float),
  shape : Int32,
  mesh_id : Int32,
) -> (Float, Float, Float) {
  if shape == @core.SHAPE_MESH {
    mesh_half_of(mesh_id)
  } else {
    shape_half(shape)
  }
}

///|
// where a probe stands when no structure places it: the centre of what the frame shows.
// The opaque draws whose boxes reach the camera's frustum, each by a separating-axis test
// of the box against the camera's planes (a corner test alone would miss a floor whose
// corners all lie outside the frame); the centre of their extent, and the camera where that
// centre lies inside one of the boxes, as it does when the subject stands in the middle of
// the frame: the engine does not cull, so a probe inside a mesh would look at its inner walls.
// Particle draws are left out: what they show is not the emitter's own box
fn scene_probe_centre(
  plan : JsValue,
  groups : Array[DrawGroup],
  count : Int32,
  half_of : (Int32, Int32) -> (Float, Float, Float),
) -> Vec3F {
  let camera = js_get(plan, "camera")
  let eye_x = js_float(js_get(camera, "position"), "x")
  let eye_y = js_float(js_get(camera, "position"), "y")
  let eye_z = js_float(js_get(camera, "position"), "z")
  let clip : JsFloat32Array = camera_view_projection(plan)
  let mut low_x = 1.0e9F
  let mut low_y = 1.0e9F
  let mut low_z = 1.0e9F
  let mut high_x = -1.0e9F
  let mut high_y = -1.0e9F
  let mut high_z = -1.0e9F
  let mut seen = false
  // the boxes that reach the frustum, six floats each: the centre's test
  let boxes : Array[Float] = []
  // one instance's box by its model matrix: its eight corners in the world, in view or not
  let consider = fn(
    model : Array[Float],
    half : (Float, Float, Float),
  ) -> Unit {
    let (half_x, half_y, half_z) = half
    let mut box_low_x = 1.0e9F
    let mut box_low_y = 1.0e9F
    let mut box_low_z = 1.0e9F
    let mut box_high_x = -1.0e9F
    let mut box_high_y = -1.0e9F
    let mut box_high_z = -1.0e9F
    let mut corner_inside = false
    for corner in 0..<8 {
      let cx = if (corner & 1) == 0 { -half_x } else { half_x }
      let cy = if (corner & 2) == 0 { -half_y } else { half_y }
      let cz = if (corner & 4) == 0 { -half_z } else { half_z }
      let wx = model[0] * cx + model[4] * cy + model[8] * cz + model[12]
      let wy = model[1] * cx + model[5] * cy + model[9] * cz + model[13]
      let wz = model[2] * cx + model[6] * cy + model[10] * cz + model[14]
      if wx < box_low_x {
        box_low_x = wx
      }
      if wx > box_high_x {
        box_high_x = wx
      }
      if wy < box_low_y {
        box_low_y = wy
      }
      if wy > box_high_y {
        box_high_y = wy
      }
      if wz < box_low_z {
        box_low_z = wz
      }
      if wz > box_high_z {
        box_high_z = wz
      }
      let clip_x = float_get(clip, 0) * wx +
        float_get(clip, 4) * wy +
        float_get(clip, 8) * wz +
        float_get(clip, 12)
      let clip_y = float_get(clip, 1) * wx +
        float_get(clip, 5) * wy +
        float_get(clip, 9) * wz +
        float_get(clip, 13)
      let clip_w = float_get(clip, 3) * wx +
        float_get(clip, 7) * wy +
        float_get(clip, 11) * wz +
        float_get(clip, 15)
      if clip_w > 0.0F && clip_x.abs() <= clip_w && clip_y.abs() <= clip_w {
        corner_inside = true
      }
    }
    let centre_x = (box_low_x + box_high_x) * 0.5F
    let centre_y = (box_low_y + box_high_y) * 0.5F
    let centre_z = (box_low_z + box_high_z) * 0.5F
    let reach_x = (box_high_x - box_low_x) * 0.5F
    let reach_y = (box_high_y - box_low_y) * 0.5F
    let reach_z = (box_high_z - box_low_z) * 0.5F
    // the camera's planes in the clip matrix's rows: left and right (3 +- 0), bottom and
    // top (3 +- 1), and the plane of the eye itself (3). A box the plane separates from the
    // frustum is out; one that crosses every plane reaches it, corners or no corners
    let mut reaches = corner_inside
    if !reaches {
      for plane in 0..<5 {
        let sign = if plane == 1 || plane == 3 { -1.0F } else { 1.0F }
        let row = if plane < 2 { 0 } else if plane < 4 { 1 } else { -1 }
        let nx = float_get(clip, 3) +
          (if row >= 0 { sign * float_get(clip, row) } else { 0.0F })
        let ny = float_get(clip, 7) +
          (if row >= 0 { sign * float_get(clip, 4 + row) } else { 0.0F })
        let nz = float_get(clip, 11) +
          (if row >= 0 { sign * float_get(clip, 8 + row) } else { 0.0F })
        let offset = float_get(clip, 15) +
          (if row >= 0 { sign * float_get(clip, 12 + row) } else { 0.0F })
        let reach = reach_x * nx.abs() + reach_y * ny.abs() + reach_z * nz.abs()
        if nx * centre_x + ny * centre_y + nz * centre_z + offset + reach < 0.0F {
          return
        }
      }
      reaches = true
    }
    if reaches {
      seen = true
      boxes.push(box_low_x)
      boxes.push(box_low_y)
      boxes.push(box_low_z)
      boxes.push(box_high_x)
      boxes.push(box_high_y)
      boxes.push(box_high_z)
      if box_low_x < low_x {
        low_x = box_low_x
      }
      if box_low_y < low_y {
        low_y = box_low_y
      }
      if box_low_z < low_z {
        low_z = box_low_z
      }
      if box_high_x > high_x {
        high_x = box_high_x
      }
      if box_high_y > high_y {
        high_y = box_high_y
      }
      if box_high_z > high_z {
        high_z = box_high_z
      }
    }
  }
  for group_index in 0..<count {
    let group = groups[group_index]
    let draw = group.first
    let half = half_of(js_int(draw, "shape"), js_int(draw, "meshId"))
    if group_typed(group) {
      let floats : JsFloat32Array = from_js(group.floats)
      for index in 0..<group.slots.length() {
        if group_particles(group, index) > 0 {
          continue
        }
        let base = group_base(group, index) + @core.ENT_MODEL
        let model : Array[Float] = []
        for item in 0..<16 {
          model.push(float_get(floats, base + item))
        }
        consider(model, half)
      }
    } else {
      for item in group.objects {
        if js_int(item, "particleCount") > 0 {
          continue
        }
        consider(js_numbers(js_get(item, "model")), half)
      }
    }
  }
  if !seen {
    return Vec3F::{ x: eye_x, y: eye_y, z: eye_z, }
  }
  let mut centre_x = (low_x + high_x) * 0.5F
  let mut centre_y = (low_y + high_y) * 0.5F
  let mut centre_z = (low_z + high_z) * 0.5F
  for box in 0..<(boxes.length() / 6) {
    let at = box * 6
    if boxes[at] < centre_x &&
      centre_x < boxes[at + 3] &&
      boxes[at + 1] < centre_y &&
      centre_y < boxes[at + 4] &&
      boxes[at + 2] < centre_z &&
      centre_z < boxes[at + 5] {
      centre_x = eye_x
      centre_y = eye_y
      centre_z = eye_z
    }
  }
  Vec3F::{ x: centre_x, y: centre_y, z: centre_z, }
}

///|
fn group_object(group : DrawGroup) -> JsObject {
  let object = js_object_new()
  js_set(object, "key", to_js(group.key))
  js_set(object, "first", group.first)
  // the draw objects are made when they are read, as a plan's are
  js_define_getter(object, "draws", fn() {
    to_js(js_array_from(group_draw_objects(group)))
  })
  js_set(object, "count", to_js(group.slots.length() + group.objects.length()))
  js_set(object, "snapshotHash", to_js(group_snapshot_hash(group)))
  object
}

///|
pub fn build_instance_groups(plan : JsValue) -> JsArray {
  js_array_from(
    group_draws(plan).map(fn(group : DrawGroup) -> JsObject {
      group_object(group)
    }),
  )
}

///|
pub fn shadow_instance_groups(plan : JsValue) -> JsArray {
  js_array_from(
    shadow_groups(plan).map(fn(caster : (Int32, DrawGroup)) -> JsObject {
      group_object(caster.1)
    }),
  )
}
