///|
fn parse_hex(hex : String) -> Int32 {
  @string.parse_int(hex[1:], radix=16) catch {
    _ => 0
  }
}

///|
// the linear colour of every hex string asked for so far
let linear_colour_memory : Map[String, (Float, Float, Float)] = Map([])

///|
// the colour space the frame being drawn reads its colours in, 1 for sRGB and
// 0 for the gamma of 2.2. A word of the module's own: a hex colour is turned
// into radiance in twenty places that know the string and nothing of the plan
let colour_space_seen : Ref[Int32] = Ref(0)

///|
// what the block's `srgb` field holds for a frame: 1 when the scene's colour
// space is sRGB
pub fn colour_space_of(environment : JsValue) -> Float {
  if js_string(environment, "colourSpace") == "srgb" {
    1.0F
  } else {
    0.0F
  }
}

///|
// the ambient model's code as the shader's one uniform carries it: the
// hemisphere, the sky's table, or a constant
pub fn ambient_model_code(environment : JsValue) -> Float {
  let model = js_string(environment, "ambientModel")
  if model == "sky" {
    1.0F
  } else if model == "constant" {
    2.0F
  } else {
    0.0F
  }
}

///|
// what the block's `brdf` field holds for a frame: 1 when the scene asks for
// the energy-conserving model
pub fn brdf_model_of(environment : JsValue) -> Float {
  if js_string(environment, "brdfModel") == "energy" {
    1.0F
  } else {
    0.0F
  }
}

///|
// the frame to come reads its colours in the plan's colour space; one read in
// another space is not a colour to remember
pub fn note_colour_space(plan : JsValue) -> Unit {
  let seen = if colour_space_of(js_get(plan, "environment")) > 0.5F {
    1
  } else {
    0
  }
  if seen != colour_space_seen.val {
    colour_space_seen.val = seen
    linear_colour_memory.clear()
  }
}

///|
fn linear_color_values(hex : String) -> Array[Float] {
  // remembered by its string: a frame asks for a colour once per draw per pass, and
  // a scene has a few dozen of them (a track that changes one every tick is bounded
  // by the table being started again when it grows)
  match linear_colour_memory.get(hex) {
    Some(colour) => [colour.0, colour.1, colour.2]
    None => {
      let value = parse_hex(hex)
      let red = Float::from_int((value >> 16) & 0xFF) / 255.0F
      let green = Float::from_int((value >> 8) & 0xFF) / 255.0F
      let blue = Float::from_int(value & 0xFF) / 255.0F
      let colour = (
        @core.colour_to_linear(red, colour_space_seen.val),
        @core.colour_to_linear(green, colour_space_seen.val),
        @core.colour_to_linear(blue, colour_space_seen.val),
      )
      if linear_colour_memory.length() >= 4096 {
        linear_colour_memory.clear()
      }
      linear_colour_memory[hex] = colour
      [colour.0, colour.1, colour.2]
    }
  }
}

///|
pub fn linear_color(hex : String) -> JsArray {
  js_array_from(linear_color_values(hex))
}

///|
// a hex colour as radiance under a colour space named, for a test: the frame's
// own space is what linear_color reads
pub fn linear_color_as(hex : String, colour_space : Int32) -> JsArray {
  let value = parse_hex(hex)
  js_array_from([
    @core.colour_to_linear(
      Float::from_int((value >> 16) & 0xFF) / 255.0F,
      colour_space,
    ),
    @core.colour_to_linear(
      Float::from_int((value >> 8) & 0xFF) / 255.0F,
      colour_space,
    ),
    @core.colour_to_linear(Float::from_int(value & 0xFF) / 255.0F, colour_space),
  ])
}

///|
pub fn draw_base_color(draw : JsValue, plan : JsValue) -> JsArray {
  let draw_id : Int32 = from_js(js_get(draw, "id"))
  let selected_id : Int32 = from_js(js_get(plan, "selectedId"))
  if draw_id == selected_id {
    js_array_from(linear_color_values("#79d8ff"))
  } else {
    let color : String = from_js(js_get(draw, "color"))
    js_array_from(linear_color_values(color))
  }
}

///|
pub fn subtract(a : Array[Float], b : Array[Float]) -> Array[Float] {
  [a[0] - b[0], a[1] - b[1], a[2] - b[2]]
}

///|
fn dot(a : Array[Float], b : Array[Float]) -> Float {
  a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
}

///|
fn cross(a : Array[Float], b : Array[Float]) -> Array[Float] {
  [
    a[1] * b[2] - a[2] * b[1],
    a[2] * b[0] - a[0] * b[2],
    a[0] * b[1] - a[1] * b[0],
  ]
}

///|
pub fn normalize(value : Array[Float]) -> Array[Float] {
  let length = (value[0] * value[0] + value[1] * value[1] + value[2] * value[2]).sqrt()
  let divisor = if length == 0.0F { 1.0F } else { length }
  [value[0] / divisor, value[1] / divisor, value[2] / divisor]
}

///|
fn look_at(
  eye : Array[Float],
  target : Array[Float],
  up : Array[Float],
) -> Array[Float] {
  let z = normalize(subtract(eye, target))
  let x = normalize(cross(up, z))
  let y = cross(z, x)
  [
    x[0],
    y[0],
    z[0],
    0.0F,
    x[1],
    y[1],
    z[1],
    0.0F,
    x[2],
    y[2],
    z[2],
    0.0F,
    -dot(x, eye),
    -dot(y, eye),
    -dot(z, eye),
    1.0F,
  ]
}

///|
fn ortho(
  left : Float,
  right : Float,
  bottom : Float,
  top : Float,
  near : Float,
  far : Float,
) -> Array[Float] {
  [
    2.0F / (right - left),
    0.0F,
    0.0F,
    0.0F,
    0.0F,
    2.0F / (top - bottom),
    0.0F,
    0.0F,
    0.0F,
    0.0F,
    -2.0F / (far - near),
    0.0F,
    -(right + left) / (right - left),
    -(top + bottom) / (top - bottom),
    -(far + near) / (far - near),
    1.0F,
  ]
}

///|
fn multiply(a : Array[Float], b : Array[Float]) -> Array[Float] {
  let output = FixedArray::make(16, 0.0F)
  for column in 0..<4 {
    for row in 0..<4 {
      let mut value = 0.0F
      for index in 0..<4 {
        value += a[index * 4 + row] * b[column * 4 + index]
      }
      output[column * 4 + row] = value
    }
  }
  Array::from_fixed_array(output)
}

///|
fn js_f32_array(values : Array[Float]) -> JsFloat32Array {
  let output = js_f32_array_new(values.length())
  for index in 0..<values.length() {
    float_set(output, index, values[index])
  }
  output
}

///|
pub fn light_view_projection(plan : JsValue) -> JsFloat32Array {
  js_f32_array(light_view_projection_words(plan))
}

///|
// the same matrix as its sixteen words, column-major
pub fn light_view_projection_words(plan : JsValue) -> Array[Float] {
  let light = js_get(plan, "light")
  let position = js_vec3(js_get(light, "position"))
  let eye = [position.x, position.y, position.z]
  let view = look_at(eye, [0.0F, 0.0F, 0.0F], [0.0F, 1.0F, 0.0F])
  let box = shadow_box_of(plan)
  let projection = ortho(
    box.centre.x - box.half,
    box.centre.x + box.half,
    box.centre.y - box.half,
    box.centre.y + box.half,
    box.near,
    box.far,
  )
  multiply(projection, view)
}

///|
// the light's frame for the map of what the fields that cast keep of the key
// light: the shadow map's own sides, so a receiver reads both maps at one
// place, and as deep as the casting fields' boxes plus two texels, so the
// march's steps all fall where the density is and none of it is cut off in
// front of the depth the frame's own entities gave the shadow box
pub fn field_shadow_view_projection_words(plan : JsValue) -> Array[Float] {
  let light = js_get(plan, "light")
  let position = js_vec3(js_get(light, "position"))
  let eye = [position.x, position.y, position.z]
  let view = look_at(eye, [0.0F, 0.0F, 0.0F], [0.0F, 1.0F, 0.0F])
  let box = shadow_box_of(plan)
  // the frame's third row points from the scene back at the light
  let toward = [-view[2], -view[6], -view[10]]
  let scatters = js_get(plan, "scatters")
  let mut near = @core.SHADOW_FAR
  let mut far = @core.SHADOW_NEAR
  for index in 0..<js_array_length(scatters) {
    let field = js_array_get(scatters, index)
    if js_float(field, "castShadow") <= 0.0001F {
      continue
    }
    let centre = js_vec3(js_get(field, "centre"))
    let half = js_vec3(js_get(field, "halfExtent"))
    let depth = (centre.x - eye[0]) * toward[0] +
      (centre.y - eye[1]) * toward[1] +
      (centre.z - eye[2]) * toward[2]
    let reach = half.x * toward[0].abs() +
      half.y * toward[1].abs() +
      half.z * toward[2].abs()
    if depth - reach < near {
      near = depth - reach
    }
    if depth + reach > far {
      far = depth + reach
    }
  }
  near = near - box.texel * 2.0F
  far = far + box.texel * 2.0F
  if near < @core.SHADOW_NEAR {
    near = @core.SHADOW_NEAR
  }
  if far > @core.SHADOW_FAR {
    far = @core.SHADOW_FAR
  }
  if far < near + box.texel * 4.0F {
    far = near + box.texel * 4.0F
  }
  let projection = ortho(
    box.centre.x - box.half,
    box.centre.x + box.half,
    box.centre.y - box.half,
    box.centre.y + box.half,
    near,
    far,
  )
  multiply(projection, view)
}

///|
// a side of the map of what the fields that cast keep of the key light: a
// quarter of the shadow map's
pub const FIELD_SHADOW_SIZE : Int32 = 256

///|
// the inverse of a column-major 4x4, by Gauss-Jordan with partial pivoting: a
// texel of the light's transmittance map is a place in the world through it
pub fn invert4(matrix : Array[Float]) -> Array[Float] {
  let rows : Array[Array[Float]] = []
  for row in 0..<4 {
    let line : Array[Float] = []
    for column in 0..<4 {
      line.push(matrix[column * 4 + row])
    }
    for column in 0..<4 {
      line.push(if column == row { 1.0F } else { 0.0F })
    }
    rows.push(line)
  }
  for column in 0..<4 {
    let mut pivot = column
    for row in (column + 1)..<4 {
      if rows[row][column].abs() > rows[pivot][column].abs() {
        pivot = row
      }
    }
    if pivot != column {
      let held = rows[column]
      rows[column] = rows[pivot]
      rows[pivot] = held
    }
    let scale = rows[column][column]
    if scale.abs() < 0.0000000001F {
      continue
    }
    for index in 0..<8 {
      rows[column][index] = rows[column][index] / scale
    }
    for row in 0..<4 {
      if row != column {
        let factor = rows[row][column]
        for index in 0..<8 {
          rows[row][index] = rows[row][index] - factor * rows[column][index]
        }
      }
    }
  }
  let inverse : Array[Float] = []
  for column in 0..<4 {
    for row in 0..<4 {
      inverse.push(rows[row][column + 4])
    }
  }
  inverse
}

///|
// the shadow box a plan carries: the one its frame fitted to what it draws.
// A plan made by hand, without one, gets the box that never fitted anything
pub fn shadow_box_of(plan : JsValue) -> PlanShadowBox {
  let box = js_get(plan, "shadowBox")
  if js_is_undefined(box) || js_is_null(box) {
    return PlanShadowBox::{
      centre: Vec3F::{ x: 0.0F, y: 0.0F, z: 0.0F, },
      half: @core.SHADOW_HALF,
      near: @core.SHADOW_NEAR,
      far: @core.SHADOW_FAR,
      texel: 2.0F * @core.SHADOW_HALF / Float::from_int(@core.SHADOW_SIZE),
      fitted: false,
    }
  }
  PlanShadowBox::{
    centre: js_vec3(js_get(box, "centre")),
    half: js_float(box, "half"),
    near: js_float(box, "near"),
    far: js_float(box, "far"),
    texel: js_float(box, "texel"),
    fitted: js_bool(box, "fitted"),
  }
}

///|
const LAMP_SHADOW_SIZE : Int32 = 512

///|
pub fn lamp_view_projection(plan : JsValue, lamp : Int32) -> JsFloat32Array {
  let position = js_vec3(
    js_get(js_array_get(js_get(plan, "lamps"), lamp), "position"),
  )
  let eye = [position.x, position.y, position.z]
  let view = look_at(eye, [position.x, position.y - 1.0F, position.z], [
    0.0F,
    0.0F,
    -1.0F,
  ])
  let near = @core.LAMP_SHADOW_NEAR
  let far = @core.LAMP_SHADOW_FAR
  let projection = [
    @core.LAMP_SHADOW_FOCAL,
    0.0F,
    0.0F,
    0.0F,
    0.0F,
    @core.LAMP_SHADOW_FOCAL,
    0.0F,
    0.0F,
    0.0F,
    0.0F,
    -(far + near) / (far - near),
    -1.0F,
    0.0F,
    0.0F,
    -2.0F * far * near / (far - near),
    0.0F,
  ]
  js_f32_array(multiply(projection, view))
}

///|
pub fn camera_view_projection(plan : JsValue) -> JsFloat32Array {
  let camera = js_get(plan, "camera")
  let position = js_vec3(js_get(camera, "position"))
  let target = js_vec3(js_get(camera, "target"))
  let eye = [position.x, position.y, position.z]
  let forward = normalize([
    target.x - position.x,
    target.y - position.y,
    target.z - position.z,
  ])
  let right = normalize(cross(forward, [0.0F, 1.0F, 0.0F]))
  let up = cross(right, forward)
  let view = [
    right[0],
    up[0],
    forward[0],
    0.0F,
    right[1],
    up[1],
    forward[1],
    0.0F,
    right[2],
    up[2],
    forward[2],
    0.0F,
    -dot(right, eye),
    -dot(up, eye),
    -dot(forward, eye),
    1.0F,
  ]
  let width : Float = from_js(js_get(plan, "width"))
  let height : Float = from_js(js_get(plan, "height"))
  let focal = js_float(camera, "focal")
  let near = @core.CAMERA_NEAR
  let far = @core.CAMERA_FAR
  let projection = [
    focal * height / width,
    0.0F,
    0.0F,
    0.0F,
    0.0F,
    focal,
    0.0F,
    0.0F,
    0.0F,
    0.0F,
    (far + near) / (far - near),
    1.0F,
    0.0F,
    0.0F,
    -2.0F * far * near / (far - near),
    0.0F,
  ]
  js_f32_array(multiply(projection, view))
}

///|
fn radical_inverse(index : Int32, base : Int32) -> Float {
  let mut result = 0.0F
  let mut fraction = 1.0F / Float::from_int(base)
  let mut value = index
  while value > 0 {
    result += Float::from_int(value % base) * fraction
    value = value / base
    fraction = fraction / Float::from_int(base)
  }
  result
}
