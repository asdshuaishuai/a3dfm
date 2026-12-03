///|
fn frame_texture(
  key : String,
  width : Int32,
  height : Int32,
  depth : Int32,
  format : String,
  pixels : JsUint8Array,
) -> JsObject {
  frame_texture_sampled(
    key, width, height, depth, format, pixels, "clamp", false,
  )
}

///|
fn frame_texture_sampled(
  key : String,
  width : Int32,
  height : Int32,
  depth : Int32,
  format : String,
  pixels : JsUint8Array,
  wrap : String,
  fixed : Bool,
) -> JsObject {
  let texture = js_object_new()
  js_set(texture, "key", to_js(key))
  js_set(texture, "width", to_js(width))
  js_set(texture, "height", to_js(height))
  js_set(texture, "depth", to_js(depth))
  js_set(texture, "format", to_js(format))
  js_set(texture, "pixels", to_js(pixels))
  js_set(texture, "wrap", to_js(wrap))
  js_set(texture, "static", to_js(fixed))
  texture
}

///|
fn frame_texture_byte(value : Float) -> Int32 {
  let clamped = if value < 0.0F {
    0.0F
  } else if value > 1.0F {
    1.0F
  } else {
    value
  }
  (clamped * 255.0F + 0.5F).to_int()
}
