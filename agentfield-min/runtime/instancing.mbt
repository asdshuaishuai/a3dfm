///|
const INSTANCE_FLOATS : Int32 = 25

///|
const INSTANCE_CACHE_LIMIT : Int32 = 32

///|
priv struct DrawGroup {
  key : String
  first : JsValue
  draws : Array[JsValue]
}

///|
fn group_glossy(group : DrawGroup) -> Bool {
  js_float(group.first, "roughness") <= 0.6
}

///|
fn group_key(draw : JsValue, plan : JsValue) -> String {
  let shape = js_int(draw, "shape")
  let mesh = if shape == @core.SHAPE_MESH {
    "mesh-\{js_int(draw, "meshId")}"
  } else {
    "shape-\{shape}"
  }
  let selected = js_int(draw, "id") == js_int(plan, "selectedId")
  let uv_scale = js_vec2(js_get(draw, "uvScale"))
  let uv_offset = js_vec2(js_get(draw, "uvOffset"))
  let color = if selected { "selected" } else { js_string(draw, "color") }
  "\{mesh}|t\{js_int(draw, "textureId")}|n\{js_int(draw, "normalTextureId")}|r\{js_int(draw, "roughnessTextureId")}|e\{js_int(draw, "emissiveTextureId")}|m\{js_int(draw, "metallicTextureId")}|\{color}|\{js_float(draw, "metallic")}|\{js_float(draw, "roughness")}|\{js_float(draw, "emissive")}|\{js_float(draw, "opacity")}|\{js_float(draw, "transmission")}|\{js_float(draw, "absorption")}|\{js_int(draw, "pattern")}|\{js_float(draw, "patternScale")}|\{js_float(draw, "clearcoat")}|\{js_float(draw, "specular")}|\{js_string(draw, "opacityMode")}|a\{js_int(draw, "aoTextureId")}|h\{js_int(draw, "heightTextureId")},\{js_float(draw, "heightScale")}|uv\{uv_scale.x},\{uv_scale.y},\{uv_offset.x},\{uv_offset.y}"
}

///|
fn group_draws(plan : JsValue) -> Array[DrawGroup] {
  let groups : Array[DrawGroup] = []
  let draws = js_get(plan, "draws")
  for index in 0..<js_array_length(draws) {
    let draw = js_array_get(draws, index)
    let key = group_key(draw, plan)
    let mut existing = -1
    for group_index in 0..<groups.length() {
      if groups[group_index].key == key {
        existing = group_index
        break
      }
    }
    if existing >= 0 {
      groups[existing].draws.push(draw)
    } else {
      groups.push(DrawGroup::{ key, first: draw, draws: [draw], })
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
    if js_float(group.first, "transmission") <= 0.0001 {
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
    let blends = js_string(group.first, "opacityMode") == "auto" &&
      (
        js_float(group.first, "opacity") < 0.9999 ||
        js_float(group.first, "transmission") > 0.0001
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
fn group_object(group : DrawGroup) -> JsObject {
  let object = js_object_new()
  js_set(object, "key", to_js(group.key))
  js_set(object, "first", group.first)
  js_set(object, "draws", to_js(js_array_from(group.draws)))
  js_set(object, "count", to_js(group.draws.length()))
  object
}

///|
#export_name("build_instance_groups")
pub fn build_instance_groups(plan : JsValue) -> JsArray {
  js_array_from(
    group_draws(plan).map(fn(group : DrawGroup) -> JsObject {
      group_object(group)
    }),
  )
}

///|
#export_name("shadow_instance_groups")
pub fn shadow_instance_groups(plan : JsValue) -> JsArray {
  js_array_from(
    shadow_groups(plan).map(fn(caster : (Int32, DrawGroup)) -> JsObject {
      group_object(caster.1)
    }),
  )
}
