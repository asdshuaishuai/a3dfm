///|
fn rgba_pixels(value : JsValue) -> JsUint8Array {
  if js_is_array(value) {
    let output = js_u8_array_new(js_array_length(value))
    for index in 0..<js_array_length(value) {
      let pixel : Int32 = from_js(js_array_get(value, index))
      u8_set(output, index, pixel)
    }
    output
  } else {
    from_js(value)
  }
}

///|
priv struct MipLevel {
  width : Int32
  height : Int32
  pixels : JsUint8Array
}

///|
fn mip_chain(
  pixels : JsUint8Array,
  width : Int32,
  height : Int32,
) -> Array[MipLevel] {
  let levels : Array[MipLevel] = []
  let mut source = pixels
  let mut w = width
  let mut h = height
  while w > 1 || h > 1 {
    let next_w = if w > 1 { w / 2 } else { 1 }
    let next_h = if h > 1 { h / 2 } else { 1 }
    let level = js_u8_array_new(next_w * next_h * 4)
    for y in 0..<next_h {
      let y_start = y * h / next_h
      let y_end = (y + 1) * h / next_h
      for x in 0..<next_w {
        let x_start = x * w / next_w
        let x_end = (x + 1) * w / next_w
        let count = (x_end - x_start) * (y_end - y_start)
        for channel in 0..<4 {
          let mut sum = 0
          for row in y_start..<y_end {
            for column in x_start..<x_end {
              sum = sum + u8_get(source, (row * w + column) * 4 + channel)
            }
          }
          u8_set(
            level,
            (y * next_w + x) * 4 + channel,
            (sum + count / 2) / count,
          )
        }
      }
    }
    levels.push(MipLevel::{ width: next_w, height: next_h, pixels: level, })
    source = level
    w = next_w
    h = next_h
  }
  levels
}

///|
#export_name("build_mip_chain")
pub fn build_mip_chain(
  pixels : JsValue,
  width : Int32,
  height : Int32,
) -> JsArray {
  js_array_from(
    mip_chain(rgba_pixels(pixels), width, height).map(fn(
      level : MipLevel,
    ) -> JsObject {
      let object = js_object_new()
      js_set(object, "width", to_js(level.width))
      js_set(object, "height", to_js(level.height))
      js_set(object, "pixels", to_js(level.pixels))
      object
    }),
  )
}
