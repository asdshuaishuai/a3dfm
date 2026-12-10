///|
// a colour from three shares, packed the way the engine takes it
fn watcher_rgb(red : Float, green : Float, blue : Float) -> Int32 {
  let r = (s_clamp01(red) * 255.0F + 0.5F).to_int()
  let g = (s_clamp01(green) * 255.0F + 0.5F).to_int()
  let b = (s_clamp01(blue) * 255.0F + 0.5F).to_int()
  (r << 16) | (g << 8) | b
}

///|
// a colour over another by a share: 0 leaves the one below, 1 covers it
fn watcher_over(under : Int32, over : Int32, share : Float) -> Int32 {
  s_mix_colour(under, over, s_clamp01(share))
}

///|
// how far inside a rounded shape a point is: 0 on its edge, growing inward.
// `across` and `along` are measured in the shape's half sizes
fn watcher_inside(across : Float, along : Float) -> Float {
  let a = (across * across).sqrt()
  let b = (along * along).sqrt()
  let reach = watcher_pow22(a) + watcher_pow22(b)
  (1.0F - reach) * 16.0F
}

///|
fn watcher_pow22(value : Float) -> Float {
  value * value * value.sqrt()
}

///|
// a fixed pattern's next number: where a star is embroidered in its square of
// the coat
fn watcher_hash(column : Int32, row : Int32, salt : Int32) -> Float {
  let mixed = (column * 73856093 + row * 19349663 + salt * 83492791) &
    0x7FFFFFFF
  Float::from_int((mixed >> 7) & 1023) / 1023.0F
}

///|
// The face, open or shut: the skin, the blush, an eye with its light, the brow,
// the nose's shadow and the mouth. The texels are the head's own: a third of
// the way round its front and from the crown to the chin, so the eye is 67
// texels wide and 45 tall
fn watcher_face(px : Int32, py : Int32, shut : Bool) -> Int32 {
  let dx = Float::from_int(px) + 0.5F - 192.0F
  let dy = Float::from_int(py) + 0.5F - 91.5F
  let level = s_clamp01(Float::from_int(py) / 192.0F)
  let mut colour = s_mix_colour(0xF8E1D0, 0xEFC6B3, level * level * 0.35F)
  // the blush under the eyes
  colour = watcher_over(
    colour,
    0xF28E8C,
    s_clamp01(watcher_inside((s_abs(dx) - 62.0F) / 30.0F, (dy - 30.0F) / 10.0F)) *
    0.2F,
  )
  // the nose's shadow and the mouth on the middle line
  colour = watcher_over(
    colour,
    0xD49A86,
    s_clamp01(watcher_inside(dx / 2.2F, (dy - 30.0F) / 2.6F)) * 0.35F,
  )
  let smile = dy - 65.0F - 0.03F * dx * dx
  colour = watcher_over(
    colour,
    0xB25A60,
    s_clamp01((1.8F - s_abs(smile)) * 1.1F) *
    s_clamp01((10.0F - s_abs(dx)) / 3.0F) *
    0.85F,
  )
  colour = watcher_over(
    colour,
    0xE89A96,
    s_clamp01((1.5F - s_abs(smile - 3.5F)) * 1.1F) *
    s_clamp01((8.0F - s_abs(dx)) / 3.0F) *
    0.3F,
  )
  // the nearer eye: `out` runs from its centre toward the temple
  let out = s_abs(dx) - 58.5F
  let wide = 33.5F
  let half = if dy < 0.0F { 24.0F } else { 20.0F }
  let opening = s_clamp01(watcher_inside(out / wide, (dy + 2.0F) / half))
  if shut {
    // a lash line that curves down, and its flick at the outer end
    let arc = dy - (3.0F - 0.01F * out * out)
    colour = watcher_over(
      colour,
      0x2A1620,
      s_clamp01((2.6F - s_abs(arc)) * 1.2F) *
      s_clamp01((33.0F - s_abs(out)) / 5.0F),
    )
    let flick = dy - (-1.0F - (out - 18.0F) * 0.45F)
    colour = watcher_over(
      colour,
      0x2A1620,
      s_clamp01((1.4F - s_abs(flick)) * 1.4F) *
      s_clamp01((out - 17.0F) / 3.0F) *
      s_clamp01((41.0F - out) / 4.0F),
    )
  } else {
    colour = watcher_over(colour, 0xFBF6F4, opening)
    // the iris, cut by the lids, its amber dark at the top and lit below
    let iris = out / 22.5F * (out / 22.5F) +
      (dy - 2.0F) / 23.0F * ((dy - 2.0F) / 23.0F)
    let amber = s_mix_colour(
      0x7A400E,
      0xF4BE66,
      s_clamp01((dy + 21.0F) / 44.0F),
    )
    let mut ink = watcher_over(amber, 0x2E1706, s_clamp01((iris - 0.8F) * 9.0F))
    let pupil = out / 9.0F * (out / 9.0F) +
      (dy - 2.0F) / 13.0F * ((dy - 2.0F) / 13.0F)
    ink = watcher_over(ink, 0x1E0E05, s_clamp01((1.0F - pupil) * 10.0F))
    colour = watcher_over(colour, ink, opening)
    // the light in the eye: a big drop high on the iris, a small one low.
    // Both sit toward the frame's left, where the key light is
    let spark = (out - 7.0F) / 7.0F * ((out - 7.0F) / 7.0F) +
      (dy + 3.0F) / 7.0F * ((dy + 3.0F) / 7.0F)
    let gleam = (out + 8.0F) / 3.4F * ((out + 8.0F) / 3.4F) +
      (dy - 13.0F) / 3.4F * ((dy - 13.0F) / 3.4F)
    colour = watcher_over(
      colour,
      0xFFFFFF,
      s_clamp01((1.0F - spark) * 6.0F) * opening,
    )
    colour = watcher_over(
      colour,
      0xFFFFFF,
      s_clamp01((1.0F - gleam) * 6.0F) * opening * 0.85F,
    )
    // the upper lash: a thick line over the opening's top, with a wing
    let grown = watcher_inside(out / (wide + 5.5F), (dy + 2.0F) / (half + 6.5F))
    let top = -2.0F -
      half * (1.0F - out / wide * (out / wide)).clamp(min=0.0F, max=1.0F).sqrt()
    colour = watcher_over(
      colour,
      0x2A1620,
      s_clamp01(grown) * s_clamp01((top + 3.5F - dy) / 2.0F),
    )
    let wing = dy - (-19.0F - (out - 28.0F) * 0.5F)
    let taper = 5.5F * (1.0F - (out - 24.0F) / 24.0F)
    colour = watcher_over(
      colour,
      0x2A1620,
      s_clamp01(taper - s_abs(wing)) *
      s_clamp01((out - 23.0F) / 3.0F) *
      s_clamp01((48.0F - out) / 6.0F),
    )
    // the lower lid and the crease above the lash
    colour = watcher_over(
      colour,
      0xC9867A,
      s_clamp01(
        watcher_inside(out / (wide + 2.5F), (dy + 2.0F) / (half + 2.5F)),
      ) *
      (1.0F - opening) *
      s_clamp01((dy - 6.0F) / 4.0F) *
      0.55F,
    )
    colour = watcher_over(
      colour,
      0xD9A090,
      s_clamp01((1.6F - s_abs(dy + 35.0F)) * 1.2F) *
      s_clamp01((26.0F - s_abs(out)) / 6.0F) *
      0.35F,
    )
  }
  // the brow
  colour = watcher_over(
    colour,
    0x2C2A58,
    s_clamp01((2.3F - s_abs(dy - (-47.0F + 0.012F * out * out))) * 1.5F) *
    s_clamp01((27.0F - s_abs(out)) / 5.0F) *
    0.9F,
  )
  colour
}

///|
// a strand of hair across and along: dark at the root, lit toward the tip,
// its outer face lighter than its edges, and the ring of light anime hair
// carries a third of the way down
fn watcher_hair_texel(x : Int32, y : Int32) -> Int32 {
  let across = (Float::from_int(x) + 0.5F) / 128.0F
  let along = (Float::from_int(y) + 0.5F) / 128.0F
  let shade = 0.93F + 0.07F * s_cos(6.2831853F * (across - 0.25F))
  let base = s_mix_colour(0x4D5390, 0xA6B0E4, s_smooth(along))
  let ring = s_abs(along - 0.36F)
  let lit = s_clamp01((0.055F - ring) / 0.055F) * 0.55F
  let red = Float::from_int((base >> 16) & 0xFF) * shade
  let green = Float::from_int((base >> 8) & 0xFF) * shade
  let blue = Float::from_int(base & 0xFF) * shade
  watcher_over(
    watcher_rgb(red / 255.0F, green / 255.0F, blue / 255.0F),
    0xEAF0FF,
    lit * 0.45F,
  )
}

///|
// the coat: teal, darker toward the hem, a gold stripe down each front edge,
// and stars embroidered over it
fn watcher_coat_texel(x : Int32, y : Int32) -> Int32 {
  let across = (Float::from_int(x) + 0.5F) / 128.0F
  let along = (Float::from_int(y) + 0.5F) / 128.0F
  let weave = 1.0F +
    0.025F * s_sin(Float::from_int(x) * 0.9F) * s_sin(Float::from_int(y) * 0.9F)
  let shade = (1.0F - 0.2F * along) * weave
  let mut colour = watcher_rgb(0.17F * shade, 0.54F * shade, 0.59F * shade)
  // the stars: one a square of sixteen texels, where the pattern puts it
  let column = x / 16
  let row = y / 16
  if row > 1 && column > 0 && column < 7 && watcher_hash(column, row, 3) > 0.4F {
    let cx = Float::from_int(column * 16) +
      4.0F +
      8.0F * watcher_hash(column, row, 1)
    let cy = Float::from_int(row * 16) +
      4.0F +
      8.0F * watcher_hash(column, row, 2)
    let dx = Float::from_int(x) + 0.5F - cx
    let dy = Float::from_int(y) + 0.5F - cy
    let arm = s_abs(dx) * 3.0F + s_abs(dy)
    let arm_up = s_abs(dy) * 3.0F + s_abs(dx)
    let star = if arm < arm_up { 6.5F - arm } else { 6.5F - arm_up }
    colour = watcher_over(colour, 0xF0D890, s_clamp01(star * 0.9F) * 0.9F)
  }
  // the gold piping down the two front edges
  let rim = if across < 0.5F { across } else { 1.0F - across }
  colour = watcher_over(colour, 0xDCB85C, 1.0F - s_clamp01(rim / 0.045F))
  colour
}

///|
// the pleated skirt: white, a grey furrow where each pleat folds in
fn watcher_skirt_texel(x : Int32, y : Int32) -> Int32 {
  let across = (Float::from_int(x) + 0.5F) / 128.0F
  let along = (Float::from_int(y) + 0.5F) / 128.0F
  let fold = 0.5F + 0.5F * s_cos(6.2831853F * 12.0F * across)
  let shade = (0.955F - 0.045F * fold) * (1.0F - 0.05F * along * along)
  watcher_rgb(shade, shade * 0.985F, shade)
}

///|
// one texel of the sheet
fn watcher_texel(x : Int32, y : Int32) -> Int32 {
  if y < 192 {
    if x < 384 {
      watcher_face(x, y, false)
    } else {
      0xF8E1D0
    }
  } else if y < 384 {
    if x < 384 {
      watcher_face(x, y - 192, true)
    } else {
      0xF8E1D0
    }
  } else if x < 128 {
    watcher_hair_texel(x, y - 384)
  } else if x < 256 {
    watcher_coat_texel(x - 128, y - 384)
  } else if x < 384 {
    watcher_skirt_texel(x - 256, y - 384)
  } else if x < 448 {
    0xF6F2F6
  } else {
    0xF2F0EE
  }
}

///|
fn watcher_sheet_albedo() -> JsUint8Array {
  let data = js_u8_array_new(512 * 512 * 4)
  let mut at = 0
  for y in 0..<512 {
    for x in 0..<512 {
      let colour = watcher_texel(x, y)
      u8_set(data, at, (colour >> 16) & 0xFF)
      u8_set(data, at + 1, (colour >> 8) & 0xFF)
      u8_set(data, at + 2, colour & 0xFF)
      u8_set(data, at + 3, 255)
      at += 4
    }
  }
  data
}

///|
// how dull each part is: the hair and the boots take a shine, the cloth none
fn watcher_sheet_rough() -> JsUint8Array {
  let data = js_u8_array_new(256 * 256 * 4)
  let mut at = 0
  for y in 0..<256 {
    for x in 0..<256 {
      let dull = if y < 192 {
        if x < 192 {
          0.55F
        } else {
          0.6F
        }
      } else if x < 64 {
        0.6F
      } else if x < 128 {
        0.82F
      } else if x < 192 {
        0.75F
      } else if x < 224 {
        0.75F
      } else {
        0.42F
      }
      s_atlas_store(data, at, dull)
      at += 4
    }
  }
  data
}

///|
// the figure's skin: the sheet with everything painted on it, and the map
// that says how dull each part is. There is no normal map: the pleats of the
// skirt are geometry, and a relief of the same period on top of them is
// minified to where the two backends pick different mip levels, which parted
// the pleats by more than 48 levels on 0.62% of the frame
fn watcher_skin_bind(state : AppState, entity : Int32) -> Unit {
  let clamp = @core.TEXTURE_WRAP_CLAMP
  let sheet = s_upload_bytes_cached(
    state, "watcher-sheet", 512, 512, clamp, watcher_sheet_albedo,
  )
  let rough = s_upload_bytes_cached(
    state, "watcher-rough", 256, 256, clamp, watcher_sheet_rough,
  )
  engine_do(state, "texture", [to_js(entity), to_js(sheet)])
  engine_do(state, "roughnessTexture", [to_js(entity), to_js(rough)])
}
