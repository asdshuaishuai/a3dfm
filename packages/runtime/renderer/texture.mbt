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
// The levels below a texture's own, as both renderers upload them: every texel
// of a level is the mean of the texels of the level above it. With `linear` a
// colour map's colour is averaged in linear light and written back in sRGB:
// averaged as bytes, two texels of black and white would shade as 22% of the
// light of the white one where they are half of it. Alpha is averaged as it is
// either way, and so is every channel of a data map
fn mip_chain_of(
  pixels : JsUint8Array,
  width : Int32,
  height : Int32,
  linear : Bool,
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
          let in_light = linear && channel < 3
          let mut sum = 0
          let mut light = 0.0
          for row in y_start..<y_end {
            for column in x_start..<x_end {
              let byte = u8_get(source, (row * w + column) * 4 + channel)
              if in_light {
                light = light +
                  @core.colour_to_linear(Float::from_int(byte) / 255.0F, 1).to_double()
              } else {
                sum = sum + byte
              }
            }
          }
          u8_set(
            level,
            (y * next_w + x) * 4 + channel,
            if in_light {
              let mean = Float::from_double(light / count.to_double())
              let encoded = (@core.colour_to_encoded(mean, 1) * 255.0F + 0.5F).to_int()
              if encoded < 0 {
                0
              } else if encoded > 255 {
                255
              } else {
                encoded
              }
            } else {
              (sum + count / 2) / count
            },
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
// the levels of a texture as objects, for a test to read: `linear` averages a
// colour map's colour in linear light
pub fn build_mip_chain_of(
  pixels : JsValue,
  width : Int32,
  height : Int32,
  linear : Bool,
) -> JsArray {
  js_array_from(
    mip_chain_of(rgba_pixels(pixels), width, height, linear).map(fn(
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

///|
pub fn build_mip_chain(
  pixels : JsValue,
  width : Int32,
  height : Int32,
) -> JsArray {
  build_mip_chain_of(pixels, width, height, false)
}
