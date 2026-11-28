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
