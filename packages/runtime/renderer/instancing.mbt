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
  first : JsValue
  draws : Array[JsValue]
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
// which draws may share one instanced draw: the bridge mixed the key from the
// plan words that decide how a draw is shaded (read_entity). The selected draw
// is marked, so the selection never lands on its twins
fn group_key(draw : JsValue, plan : JsValue) -> (Int32, Int32) {
  let lo = js_int(draw, "groupKeyLo")
  let hi = js_int(draw, "groupKeyHi")
  if js_int(draw, "id") == js_int(plan, "selectedId") {
    (lo ^ 0x05E1ECE0, hi ^ 0x50E1ECE0)
  } else {
    (lo, hi)
  }
}

///|
fn group_draws(plan : JsValue) -> Array[DrawGroup] {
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
      groups[existing].draws.push(draw)
    } else {
      groups.push(DrawGroup::{
        key: Pair::new(lo, hi).hex(),
        lo,
        hi,
        first: draw,
        draws: [draw],
      })
    }
  }
  groups
}

///|
fn shadow_groups(plan : JsValue) -> Array[(Int32, DrawGroup)] {
  shadow_casters(group_draws(plan))
}

///|
fn shadow_casters(groups : Array[DrawGroup]) -> Array[(Int32, DrawGroup)] {
  let casters : Array[(Int32, DrawGroup)] = []
  for index in 0..<groups.length() {
    let group = groups[index]
    if js_float(group.first, "transmission") <= 0.0001 &&
      js_string(group.first, "opacityMode") != "additive" {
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
          js_float(group.first, "transmission") > 0.0001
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
fn draw_instances(draw : JsValue) -> Int32 {
  let particles = js_int(draw, "particleCount")
  if particles > 0 {
    particles
  } else {
    1
  }
}

///|
fn group_instance_count(group : DrawGroup) -> Int32 {
  let mut count = 0
  for draw in group.draws {
    count += draw_instances(draw)
  }
  count
}

///|
fn instance_matrices(group : DrawGroup) -> Array[Float] {
  let values : Array[Float] = []
  for draw in group.draws {
    let particles = js_int(draw, "particleCount")
    if particles > 0 {
      let matrices : JsFloat32Array = from_js(js_get(draw, "particleMatrices"))
      for index in 0..<(particles * INSTANCE_FLOATS) {
        values.push(float_get(matrices, index))
      }
    } else {
      let model = js_numbers(js_get(draw, "model"))
      let normal = js_numbers(js_get(draw, "normalMatrix"))
      for index in 0..<16 {
        values.push(model[index])
      }
      for index in 0..<9 {
        values.push(normal[index])
      }
    }
  }
  values
}

///|
// the group's own matrices as two 32-bit words: what a draw's matrices became
// this frame was mixed by the bridge (matrixHashLo / matrixHashHi), and a
// particle draw's are read here from its typed array
fn group_snapshot_hash(group : DrawGroup) -> String {
  let hash = Pair::new(0x6A09E667, 0x3C6EF372)
  hash.mix(group.draws.length())
  for draw in group.draws {
    hash.mix(js_int(draw, "id"))
    let particles = js_int(draw, "particleCount")
    hash.mix(particles)
    if particles > 0 {
      let matrices : JsFloat32Array = from_js(js_get(draw, "particleMatrices"))
      for index in 0..<(particles * INSTANCE_FLOATS) {
        hash.mix(float_get(matrices, index).reinterpret_as_int())
      }
    } else {
      hash.mix(js_int(draw, "matrixHashLo"))
      hash.mix(js_int(draw, "matrixHashHi"))
    }
  }
  hash.hex()
}

///|
fn group_object(group : DrawGroup) -> JsObject {
  let object = js_object_new()
  js_set(object, "key", to_js(group.key))
  js_set(object, "first", group.first)
  js_set(object, "draws", to_js(js_array_from(group.draws)))
  js_set(object, "count", to_js(group.draws.length()))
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
