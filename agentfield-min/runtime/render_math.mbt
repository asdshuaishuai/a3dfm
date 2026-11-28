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
#export_name("linear_color")
pub fn linear_color(hex : String) -> JsArray {
  js_array_from(linear_color_values(hex))
}

///|
#export_name("draw_base_color")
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
fn subtract(a : Array[Float], b : Array[Float]) -> Array[Float] {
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
fn normalize(value : Array[Float]) -> Array[Float] {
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
#export_name("light_view_projection")
pub fn light_view_projection(plan : JsValue) -> JsFloat32Array {
  let light = js_get(plan, "light")
  let position = js_vec3(js_get(light, "position"))
  let eye = [position.x, position.y, position.z]
  let view = look_at(eye, [0.0F, 0.0F, 0.0F], [0.0F, 1.0F, 0.0F])
  let projection = ortho(-12.0F, 12.0F, -12.0F, 12.0F, 0.1F, 40.0F)
  js_f32_array(multiply(projection, view))
}
