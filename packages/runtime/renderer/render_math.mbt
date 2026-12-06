///|
fn parse_hex(hex : String) -> Int32 {
  @string.parse_int(hex[1:], radix=16) catch {
    _ => 0
  }
}

///|
fn linear_color_values(hex : String) -> Array[Float] {
  let value = parse_hex(hex)
  let red = Float::from_int((value >> 16) & 0xFF) / 255.0F
  let green = Float::from_int((value >> 8) & 0xFF) / 255.0F
  let blue = Float::from_int(value & 0xFF) / 255.0F
  [@math.powf(red, 2.2F), @math.powf(green, 2.2F), @math.powf(blue, 2.2F)]
}

///|
pub fn linear_color(hex : String) -> JsArray {
  js_array_from(linear_color_values(hex))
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
  js_f32_array(multiply(projection, view))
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
