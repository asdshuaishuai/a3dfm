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
fn watcher_face(px : Float, py : Float, shut : Bool) -> Int32 {
  let mature = url_query_param("eyes") == "mature"
  let refined = mature || url_query_param("eyes") == "refined"
  let eye_centre = if mature { 55.0F } else if refined { 58.0F } else { 62.0F }
  let dx = px - 192.0F
  let dy = py - 91.5F
  let level = s_clamp01(py / 192.0F)
  let pores = s_sin(px * 2.1F) * s_sin(py * 2.3F) * 0.5F + 0.5F
  let warm = url_query_param("skin") != "original"
  let mut colour = if warm {
    s_mix_colour(0xE0B49B, 0xC98F79, level * level * 0.38F)
  } else {
    s_mix_colour(0xE7BEA6, 0xD29A86, level * level * 0.36F)
  }
  colour = watcher_over(colour, 0xF2CDB8, pores * 0.05F)
  // soft form: the sides of the face and the jaw fall away, the forehead sits
  // under the bangs, and the eye sockets carry their own shadow
  let side = s_smooth(s_clamp01((s_abs(dx) - 118.0F) / 64.0F))
  colour = watcher_over(colour, 0xC98F7C, side * 0.32F)
  colour = watcher_over(
    colour,
    0xC98F7C,
    s_smooth(s_clamp01((level - 0.60F) / 0.3F)) * 0.28F,
  )
  colour = watcher_over(
    colour,
    0xD8A492,
    s_smooth(s_clamp01((46.0F - py) / 46.0F)) * 0.20F,
  )
  // the bangs' shadow on the forehead
  colour = watcher_over(
    colour,
    0xB07C6C,
    s_smooth(s_clamp01((36.0F - py) / 42.0F)) * 0.46F,
  )
  // the blush under the eyes
  colour = watcher_over(
    colour,
    0xF49A98,
    s_clamp01(
      watcher_inside((s_abs(dx) - eye_centre) / 30.0F, (dy - 30.0F) / 10.0F),
    ) *
    0.3F,
  )
  // the nose's shadow and the mouth on the middle line
  colour = watcher_over(
    colour,
    0xD49A86,
    s_clamp01(watcher_inside(dx / 2.2F, (dy - 30.0F) / 2.6F)) * 0.55F,
  )
  colour = watcher_over(
    colour,
    0xFFF2E8,
    s_clamp01(watcher_inside(dx / 1.3F, (dy - 24.0F) / 2.2F)) * 0.4F,
  )
  colour = watcher_over(
    colour,
    0xC98F7C,
    s_clamp01(watcher_inside(dx / 21.0F, (dy - 36.0F) / 5.0F)) *
    s_clamp01(-dy / 8.0F + 4.0F) *
    0.18F,
  )
  colour = watcher_over(
    colour,
    0xA95A62,
    s_clamp01(watcher_inside((s_abs(dx) - 14.0F) / 2.4F, (dy - 67.0F) / 2.0F)) *
    0.20F,
  )
  // the nostril shadows
  colour = watcher_over(
    colour,
    0x8A5A4A,
    s_clamp01(watcher_inside((s_abs(dx) - 9.0F) / 2.2F, (dy - 36.0F) / 1.6F)) *
    0.30F,
  )
  let bow = s_clamp01(1.0F - dx / 3.0F * (dx / 3.0F))
  let smile = dy - 65.0F + 0.03F * dx * dx - 1.2F * bow
  colour = watcher_over(
    colour,
    0xA94E59,
    s_clamp01((2.8F - s_abs(smile)) * 1.1F) *
    s_clamp01((15.0F - s_abs(dx)) / 3.0F) *
    0.95F,
  )
  colour = watcher_over(
    colour,
    0xEEA6A0,
    s_clamp01((1.5F - s_abs(smile - 3.5F)) * 1.1F) *
    s_clamp01((8.0F - s_abs(dx)) / 3.0F) *
    0.3F,
  )
  colour = watcher_over(
    colour,
    0xF2B0A6,
    s_clamp01((1.2F - s_abs(smile - 6.0F)) * 1.4F) *
    s_clamp01((7.0F - s_abs(dx)) / 3.0F) *
    0.6F,
  )
  colour = watcher_over(
    colour,
    0xFFE4D8,
    s_clamp01(watcher_inside(dx / 5.0F, (dy - 70.0F) / 2.2F)) * 0.35F,
  )
  colour = watcher_over(
    colour,
    0xFFF1E8,
    s_clamp01(watcher_inside((dx - 3.0F) / 2.6F, (dy - 69.0F) / 1.4F)) * 0.22F,
  )
  colour = watcher_over(
    colour,
    0xE8B8AC,
    s_clamp01(watcher_inside(dx / 8.0F, (dy - 69.0F) / 3.0F)) *
    (0.5F + 0.5F * s_sin(38.0F * dx)) *
    0.18F,
  )
  // the nearer eye: `out` runs from its centre toward the temple
  let almond = refined || url_query_param("eyes") == "almond"
  let out = s_abs(dx) - eye_centre
  let wide = if refined { 38.0F } else if almond { 40.0F } else { 42.0F }
  let half = if refined {
    if dy < 0.0F {
      25.0F
    } else {
      24.0F
    }
  } else if almond {
    if dy < 0.0F {
      27.0F
    } else {
      27.0F
    }
  } else if dy < 0.0F {
    30.0F
  } else {
    26.0F
  }
  let shear = if refined {
    0.08F * out
  } else if almond {
    0.05F * out
  } else {
    0.0F
  }
  let opening = s_clamp01(
    watcher_inside(out / wide, (dy + 2.0F + shear) / half),
  )
  colour = watcher_over(
    colour,
    0xD19A88,
    s_clamp01(watcher_inside(out / (wide + 4.0F), (dy + 8.0F) / (half + 5.0F))) *
    0.28F,
  )
  // the chin catches a small light, the jaw a softer one
  colour = watcher_over(
    colour,
    0xFFF0E5,
    s_clamp01(watcher_inside(dx / 18.0F, (dy - 94.0F) / 6.0F)) * 0.14F,
  )
  colour = watcher_over(
    colour,
    0xF8DFD0,
    s_clamp01(watcher_inside((s_abs(dx) - 56.0F) / 30.0F, (dy - 82.0F) / 10.0F)) *
    0.08F,
  )
  // the tear trough under each eye and the cheek's hollow
  colour = watcher_over(
    colour,
    0xCE9586,
    s_clamp01((1.6F - s_abs(dy - (36.0F - 0.012F * s_abs(dx)))) * 0.9F) *
    s_clamp01((s_abs(dx) - 30.0F) / 8.0F) *
    s_clamp01((92.0F - s_abs(dx)) / 8.0F) *
    0.26F,
  )
  colour = watcher_over(
    colour,
    0xCE9586,
    s_clamp01(watcher_inside((s_abs(dx) - 88.0F) / 30.0F, (dy - 54.0F) / 26.0F)) *
    0.14F,
  )
  // the soft bag under the eye and a light on it
  colour = watcher_over(
    colour,
    0xFFEFE6,
    s_clamp01(
      watcher_inside((s_abs(dx) - eye_centre) / 34.0F, (dy - 31.0F) / 4.5F),
    ) *
    0.18F,
  )
  colour = watcher_over(
    colour,
    0xC98F7C,
    s_clamp01((0.9F - s_abs(dy - 36.0F)) * 0.7F) *
    s_clamp01((s_abs(dx) - 34.0F) / 8.0F) *
    s_clamp01((90.0F - s_abs(dx)) / 8.0F) *
    0.10F,
  )
  // the sides of the nose and a shadow under the chin
  colour = watcher_over(
    colour,
    0xC98F7C,
    s_clamp01((1.4F - s_abs(s_abs(dx) - 7.0F)) * 0.8F) *
    s_clamp01((dy - 18.0F) / 6.0F) *
    s_clamp01((42.0F - dy) / 6.0F) *
    0.20F,
  )
  colour = watcher_over(
    colour,
    0xC98F7C,
    s_clamp01(watcher_inside(dx / 26.0F, (dy - 98.0F) / 8.0F)) * 0.18F,
  )
  colour = watcher_over(
    colour,
    0xFFEDE2,
    s_clamp01(watcher_inside((s_abs(dx) - 70.0F) / 26.0F, (dy - 20.0F) / 12.0F)) *
    0.12F,
  )
  colour = watcher_over(
    colour,
    0xC98F7C,
    s_clamp01(watcher_inside((s_abs(dx) - 96.0F) / 22.0F, (dy + 10.0F) / 24.0F)) *
    0.12F,
  )
  colour = watcher_over(
    colour,
    0xF2B0A2,
    s_clamp01(
      watcher_inside((s_abs(dx) - eye_centre) / 26.0F, (dy - 24.0F) / 6.0F),
    ) *
    0.08F,
  )
  colour = watcher_over(
    colour,
    0xFFEDE2,
    s_clamp01(watcher_inside((s_abs(dx) - 11.0F) / 4.0F, (dy - 32.0F) / 3.0F)) *
    0.10F,
  )
  colour = watcher_over(
    colour,
    0xA97768,
    s_clamp01(watcher_inside((s_abs(dx) - 104.0F) / 30.0F, (dy - 2.0F) / 34.0F)) *
    0.15F,
  )
  // a broad light on the forehead and the bridge
  colour = watcher_over(
    colour,
    0xFFF4EA,
    s_clamp01(watcher_inside(dx / 42.0F, (dy - 8.0F) / 20.0F)) * 0.12F,
  )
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
    colour = watcher_over(
      colour,
      0xD3CAD0,
      opening * s_clamp01((-10.0F - dy) / 12.0F) * 0.35F,
    )
    // the iris, cut by the lids, blue at the rim and lit toward the lower
    // half: two thirds of the eye's height, so the sclera shows round it
    let iris_r = if mature { 17.5F } else if almond { 20.0F } else { 21.0F }
    let iris = out / iris_r * (out / iris_r) +
      (dy - 2.0F) / iris_r * ((dy - 2.0F) / iris_r)
    let blue = s_mix_colour(0x18224C, 0x6F9AF0, s_clamp01((dy + 21.0F) / 40.0F))
    let mut ink = watcher_over(blue, 0x0C1024, s_clamp01((iris - 0.8F) * 9.0F))
    // the iris: radial fibres and a dark limbal ring at its edge
    let iris_radius = (out * out + (dy - 2.0F) * (dy - 2.0F)).sqrt()
    let iris_angle = s_atan2(dy - 2.0F, out)
    let fibre = 0.5F + 0.5F * s_sin(11.0F * iris_angle + 0.7F)
    let ring = s_clamp01((iris_radius / iris_r - 0.70F) / 0.22F)
    ink = watcher_over(ink, 0x0A0E1E, ring * 0.5F)
    ink = watcher_over(ink, 0x9CB8FF, (1.0F - ring) * fibre * 0.24F)
    let pupil_r = if mature { 7.0F } else { 8.0F }
    let pupil_h = if mature { 9.5F } else { 11.0F }
    let pupil = out / pupil_r * (out / pupil_r) +
      (dy - 2.0F) / pupil_h * ((dy - 2.0F) / pupil_h)
    ink = watcher_over(ink, 0x05070E, s_clamp01((1.0F - pupil) * 10.0F))
    ink = watcher_over(
      ink,
      0x3B5FA8,
      s_clamp01((iris_radius - 8.5F) / 2.0F) *
      s_clamp01((11.5F - iris_radius) / 2.0F) *
      0.22F,
    )
    ink = watcher_over(
      ink,
      0x7FA2E8,
      s_clamp01((iris_radius - 8.0F) / 4.0F) *
      s_clamp01((16.0F - iris_radius) / 6.0F) *
      s_clamp01((dy + 4.0F) / 8.0F) *
      0.16F,
    )
    // the lash shadow on the eyeball and the light along the lower lid
    colour = watcher_over(
      colour,
      0xB9A8AE,
      opening * s_clamp01((-18.0F - dy) / 10.0F) * 0.28F,
    )
    colour = watcher_over(
      colour,
      0xFFFFFF,
      opening * s_clamp01((dy - 22.0F) / 4.0F) * 0.12F,
    )
    colour = watcher_over(colour, ink, opening)
    colour = watcher_over(
      colour,
      0xFFD9D2,
      s_clamp01(watcher_inside((out + 30.0F) / 6.0F, dy / 4.0F)) *
      opening *
      0.5F,
    )
    // the light in the eye: a big drop high on the iris, a small one low.
    // Both sit toward the frame's left, where the key light is
    let spark_r = if mature { 5.5F } else { 6.5F }
    let spark = (out - 7.5F) / spark_r * ((out - 7.5F) / spark_r) +
      (dy + 3.0F) / spark_r * ((dy + 3.0F) / spark_r)
    let gleam = (out + 8.5F) / 3.4F * ((out + 8.5F) / 3.4F) +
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
    let glint_low = (out + 2.0F) / 2.0F * ((out + 2.0F) / 2.0F) +
      (dy - 23.0F) / 2.0F * ((dy - 23.0F) / 2.0F)
    colour = watcher_over(
      colour,
      0xFFFFFF,
      s_clamp01((1.0F - glint_low) * 7.0F) * opening * 0.55F,
    )
    // the lid above the lash and the roots that break the lash line
    colour = watcher_over(
      colour,
      0xD8A492,
      s_clamp01(watcher_inside(out / (wide + 9.0F), (dy + 38.0F) / 5.0F)) *
      0.16F,
    )
    let grown = watcher_inside(out / (wide + 6.5F), (dy + 2.0F) / (half + 7.5F))
    let top = -2.0F -
      shear -
      half * (1.0F - out / wide * (out / wide)).clamp(min=0.0F, max=1.0F).sqrt()
    colour = watcher_over(
      colour,
      0x2A1620,
      s_clamp01(grown) *
      s_clamp01((top + 3.5F - dy) / 2.0F) *
      (0.82F + 0.18F * s_sin(46.0F * out)),
    )
    let wing = dy - (-21.0F - (out - 34.0F) * 0.5F)
    let taper = 6.5F * (1.0F - (out - 30.0F) / 26.0F)
    colour = watcher_over(
      colour,
      0x2A1620,
      s_clamp01(taper - s_abs(wing)) *
      s_clamp01((out - 29.0F) / 3.0F) *
      s_clamp01((56.0F - out) / 6.0F),
    )
    // a thin lower lash line along the opening's bottom
    colour = watcher_over(
      colour,
      0x2A1620,
      s_clamp01((1.4F - s_abs(dy - (-2.0F - shear + half - 3.0F))) * 1.2F) *
      opening *
      0.45F,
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
      0.42F,
    )
    colour = watcher_over(
      colour,
      0xE2B2A2,
      s_clamp01((1.0F - s_abs(dy + 42.0F)) * 1.2F) *
      s_clamp01((24.0F - s_abs(out)) / 6.0F) *
      0.22F,
    )
  }
  // the brow
  colour = watcher_over(
    colour,
    0x2C2A58,
    s_clamp01((2.8F - s_abs(dy - (-45.0F + 0.010F * out * out))) * 1.5F) *
    s_clamp01((31.0F - s_abs(out)) / 5.0F) *
    (0.75F + 0.25F * s_sin(34.0F * out)) *
    0.9F,
  )
  colour
}

///|
// a strand of hair across and along: dark at the root, lit toward the tip,
// its outer face lighter than its edges, and the ring of light anime hair
// carries a third of the way down
fn watcher_hair_texel(x : Float, y : Float) -> Int32 {
  let across = x / 1024.0F
  let along = y / 1024.0F
  // each face of a lock is lit along its middle and dark in the groove
  // where it meets its neighbours
  let bend = 0.22F * s_sin(6.2831853F * (0.7F * along + 0.2F))
  let edge = s_cos(6.2831853F * (4.0F * across + bend))
  let fine = s_cos(6.2831853F * (17.0F * across - bend * 2.0F))
  let micro = s_cos(6.2831853F * (31.0F * across - bend * 3.0F))
  // nine strand lines wander down the lock, each with its own phase: the
  // texture carries the hair strand detail, so the geometry stays coarse
  let mut strands = 0.0F
  let mut tones = 0.0F
  for line in 0..<9 {
    let share = (Float::from_int(line) + 0.5F) / 9.0F
    let wander = 0.018F *
      s_sin(6.2831853F * (0.45F * along + 0.11F * Float::from_int(line)))
    let distance = s_abs(across - share - wander)
    let hit = s_smooth(s_clamp01((0.011F - distance) / 0.011F))
    strands += hit
    tones += hit * (0.5F + 0.5F * s_sin(2.3F * Float::from_int(line) + 1.7F))
  }
  let root = s_smooth(s_clamp01((0.12F - along) / 0.12F))
  let tip = s_smooth(s_clamp01((along - 0.86F) / 0.14F))

  let shade = (1.0F - 0.36F * edge * edge * edge * edge) *
    (1.0F - 0.05F * fine) *
    (1.0F - 0.025F * micro)
  let base = s_mix_colour(0x3F478C, 0xB6BFF0, s_smooth(along))
  let ring = s_abs(along - 0.36F)
  let lit = s_clamp01((0.055F - ring) / 0.055F) * 0.55F
  let red = Float::from_int((base >> 16) & 0xFF) * shade
  let green = Float::from_int((base >> 8) & 0xFF) * shade
  let blue = Float::from_int(base & 0xFF) * shade
  let mut thread = watcher_over(
    watcher_rgb(red / 255.0F, green / 255.0F, blue / 255.0F),
    0xDDE6FF,
    strands * 0.10F,
  )
  thread = watcher_over(thread, 0xE8EEFF, tones * 0.10F)
  thread = watcher_over(thread, 0x2A3060, root * 0.22F)
  thread = watcher_over(thread, 0xEAF0FF, tip * 0.16F)
  watcher_over(thread, 0xEAF0FF, lit * 0.30F)
}

///|
// the coat: teal, darker toward the hem, with a gold stripe down each front
// edge. The stars over it are geometry, in the gold mesh
fn watcher_coat_texel(x : Float, y : Float) -> Int32 {
  let across = x / 128.0F
  let along = y / 128.0F
  let weave = 1.0F +
    0.05F * s_sin(x * 0.9F) * s_sin(y * 0.9F) +
    0.03F * s_sin(x * 2.3F + 1.7F) * s_sin(y * 2.1F) +
    0.025F * s_sin((x + y) * 1.9F)
  let shade = (1.0F - 0.2F * along) * weave
  let mut colour = watcher_rgb(0.10F * shade, 0.38F * shade, 0.44F * shade)
  // the gold piping down the two front edges
  let rim = if across < 0.5F { across } else { 1.0F - across }
  colour = watcher_over(colour, 0xDCB85C, 1.0F - s_clamp01(rim / 0.045F))
  // a gold scroll on the lower sleeves and a gold hem, kept off the centre
  let scroll = s_sin(21.0F * across + 4.0F * along) *
    s_sin(11.0F * along + 1.3F)
  let band = s_smooth(s_clamp01((along - 0.52F) / 0.12F)) *
    s_smooth(s_clamp01((0.94F - along) / 0.12F))
  let edge = s_smooth(s_clamp01((across - 0.18F) / 0.08F)) *
    s_smooth(s_clamp01((0.82F - across) / 0.08F))
  colour = watcher_over(
    colour,
    0xE2C46A,
    s_clamp01((scroll - 0.55F) * 2.6F) * band * edge * 0.7F,
  )
  let second = s_sin(13.0F * across - 3.0F * along + 0.4F) *
    s_sin(16.0F * along + 0.9F)
  colour = watcher_over(
    colour,
    0xE2C46A,
    s_clamp01((second - 0.72F) * 3.0F) * band * edge * 0.4F,
  )
  colour = watcher_over(
    colour,
    0xDCB85C,
    s_smooth(s_clamp01((along - 0.93F) / 0.04F)) * 0.7F,
  )
  // a border of small gold motifs above the hem, and a double line under it
  let motif = s_sin(26.0F * across + 2.0F) * s_sin(9.0F * along)
  colour = watcher_over(
    colour,
    0xE2C46A,
    s_clamp01((motif - 0.55F) * 3.0F) *
    s_smooth(s_clamp01((along - 0.82F) / 0.05F)) *
    s_smooth(s_clamp01((0.93F - along) / 0.04F)) *
    edge *
    0.6F,
  )
  colour = watcher_over(
    colour,
    0xDCB85C,
    s_smooth(s_clamp01((0.012F - s_abs(along - 0.86F)) / 0.012F)) * edge * 0.55F,
  )
  // two bead chains inside each front edge, each a dark-gold underlay with a
  // bright thread over it: a thicker, two-tone embroidery that survives the
  // downscale. 30 beads on the outer row, 18 inboard
  let chain_band = s_smooth(s_clamp01((0.11F - rim) / 0.025F)) *
    s_smooth(s_clamp01((rim - 0.03F) / 0.02F))
  let chain = 0.5F +
    0.5F *
    s_cos(6.2831853F * 36.0F * along + 0.9F * s_sin(6.2831853F * 3.0F * across))
  colour = watcher_over(
    colour,
    0x8A6A2A,
    chain_band * s_clamp01((chain - 0.35F) * 2.0F) * 0.45F,
  )
  colour = watcher_over(
    colour,
    0xE8CE7A,
    chain_band * s_clamp01((chain - 0.45F) * 2.4F) * 0.85F,
  )
  colour = watcher_over(
    colour,
    0xF2E3B0,
    s_smooth(s_clamp01((0.006F - s_abs(rim - 0.102F)) / 0.006F)) * 0.55F,
  )
  colour = watcher_over(
    colour,
    0x8A6A2A,
    s_smooth(s_clamp01((0.006F - s_abs(rim - 0.118F)) / 0.006F)) * 0.5F,
  )
  let chain2_band = s_smooth(s_clamp01((0.175F - rim) / 0.025F)) *
    s_smooth(s_clamp01((rim - 0.125F) / 0.02F))
  let chain2 = 0.5F + 0.5F * s_cos(6.2831853F * 18.0F * along + 3.1F)
  colour = watcher_over(
    colour,
    0x8A6A2A,
    chain2_band * s_clamp01((chain2 - 0.45F) * 2.0F) * 0.35F,
  )
  colour = watcher_over(
    colour,
    0xE2C46A,
    chain2_band * s_clamp01((chain2 - 0.55F) * 2.4F) * 0.65F,
  )
  colour
}

///|
// the pleated skirt: white, a grey furrow where each pleat folds in
fn watcher_skirt_texel(x : Float, y : Float) -> Int32 {
  let across = x / 128.0F
  let along = y / 128.0F
  let fold = 0.5F + 0.5F * s_cos(6.2831853F * 12.0F * across)
  let hem = s_smooth(s_clamp01((along - 0.90F) / 0.08F))
  let thread = 0.01F * s_sin(6.2831853F * 40.0F * along)
  let sheen = 0.02F *
    s_sin(3.1415927F * along) *
    (0.5F + 0.5F * s_cos(6.2831853F * 3.0F * across))
  let shade = (0.875F - 0.075F * fold) *
    (1.0F - 0.06F * along * along) *
    (1.0F - 0.08F * hem) +
    thread +
    sheen
  watcher_rgb(shade, shade * 0.985F, shade)
}

///|
// the sandal's sole: warm leather with a fine grain along it
fn watcher_sole_texel(x : Float, y : Float) -> Int32 {
  let grain = s_sin(x * 1.9F + s_sin(y * 1.3F) * 1.7F) * 0.5F + 0.5F
  let shade = 0.88F + 0.12F * grain
  watcher_rgb(0.42F * shade, 0.30F * shade, 0.17F * shade)
}

///|
// skin along a limb: a soft lengthwise gradient and a fine grain, so a neck
// or a leg is not one flat colour
fn watcher_skin_texel(x : Float, y : Float) -> Int32 {
  let along = y / 384.0F
  let grain = s_sin(x * 1.7F + s_sin(y * 0.8F) * 1.3F) * 0.5F + 0.5F
  let knee = s_smooth(s_clamp01((0.055F - s_abs(along - 0.52F)) / 0.055F))
  let shade = 0.955F +
    0.045F * s_sin(3.1415927F * along) +
    0.02F * grain -
    0.05F * knee -
    0.03F * s_smooth(s_clamp01((along - 0.88F) / 0.12F))
  let warm = url_query_param("skin") != "original"
  let red = Float::from_int(if warm { 0xE8 } else { 0xEE }) / 255.0F * shade
  let green = Float::from_int(if warm { 0xBA } else { 0xC4 }) / 255.0F * shade
  let blue = Float::from_int(if warm { 0xA2 } else { 0xB2 }) / 255.0F * shade
  watcher_rgb(red, green, blue)
}

///|
// the white bodice: a soft vertical gradient and a fine weave, so the dress
// has form where the light falls across it
fn watcher_top_texel(x : Float, y : Float) -> Int32 {
  let along = y / 256.0F
  let weave = 0.018F * s_sin(x * 1.1F) * s_sin(y * 0.9F) +
    0.015F * s_sin(6.2831853F * 24.0F * x / 128.0F)
  let seam = s_smooth(s_clamp01((0.006F - s_abs(x / 128.0F - 0.33F)) / 0.006F)) +
    s_smooth(s_clamp01((0.006F - s_abs(x / 128.0F - 0.67F)) / 0.006F))
  let neck = s_smooth(s_clamp01((along - 0.90F) / 0.08F))
  let shade = 0.84F + 0.045F * along + weave - 0.025F * seam - 0.03F * neck
  let mut colour = watcher_rgb(shade, shade * 0.992F, shade * 0.985F)
  let scallop = 0.5F + 0.5F * s_cos(6.2831853F * 18.0F * (x / 128.0F))
  let lace = s_smooth(s_clamp01((along - 0.93F) / 0.04F))
  colour = watcher_over(colour, 0xFFFDF8, lace * scallop * 0.35F)
  colour = watcher_over(colour, 0xE4E0E8, lace * (1.0F - scallop) * 0.18F)
  colour
}

///|
// one texel of the sheet
fn watcher_texel(x : Int32, y : Int32) -> Int32 {
  let cx = Float::from_int(x) * 0.5F + 0.25F
  let cy = Float::from_int(y) * 0.5F + 0.25F
  if y < 384 {
    if x < 768 {
      watcher_face(cx, cy, false)
    } else {
      watcher_skin_texel(cx - 384.0F, cy)
    }
  } else if y < 768 {
    if x < 768 {
      watcher_face(cx, cy - 192.0F, true)
    } else {
      watcher_skin_texel(cx - 384.0F, cy - 384.0F)
    }
  } else if x < 224 {
    watcher_rgb(0.20F, 0.22F, 0.38F)
  } else if x < 256 {
    0x5D66C7
  } else if x < 512 {
    watcher_coat_texel(cx - 128.0F, cy - 384.0F)
  } else if x < 768 {
    watcher_skirt_texel(cx - 256.0F, cy - 384.0F)
  } else if x < 896 {
    watcher_top_texel(cx - 384.0F, cy - 384.0F)
  } else {
    watcher_sole_texel(cx - 448.0F, cy - 384.0F)
  }
}

///|
fn watcher_sheet_albedo() -> JsUint8Array {
  let data = js_u8_array_new(1024 * 1024 * 4)
  let mut at = 0
  for y in 0..<1024 {
    for x in 0..<1024 {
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
  let data = js_u8_array_new(512 * 512 * 4)
  let mut at = 0
  for y in 0..<512 {
    for x in 0..<512 {
      let dull = if y < 384 {
        if x < 384 {
          0.55F
        } else {
          0.6F
        }
      } else if x < 128 {
        0.6F
      } else if x < 256 {
        0.82F
      } else if x < 384 {
        0.75F
      } else if x < 448 {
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
fn watcher_hair_sheet() -> JsUint8Array {
  let data = js_u8_array_new(1024 * 1024 * 4)
  let mut at = 0
  for y in 0..<1024 {
    for x in 0..<1024 {
      let colour = watcher_hair_texel(Float::from_int(x), Float::from_int(y))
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
fn watcher_hair_rough() -> JsUint8Array {
  let data = js_u8_array_new(4 * 4 * 4)
  let mut at = 0
  for _ in 0..<16 {
    s_atlas_store(data, at, 0.6F)
    at += 4
  }
  data
}

///|
fn watcher_coat_sheet() -> JsUint8Array {
  let data = js_u8_array_new(1024 * 1024 * 4)
  let mut at = 0
  for y in 0..<1024 {
    for x in 0..<1024 {
      let colour = watcher_coat_texel(
        Float::from_int(x) / 1024.0F * 128.0F,
        Float::from_int(y) / 1024.0F * 128.0F,
      )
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
fn watcher_coat_rough() -> JsUint8Array {
  let data = js_u8_array_new(4 * 4 * 4)
  let mut at = 0
  for _ in 0..<16 {
    s_atlas_store(data, at, 0.75F)
    at += 4
  }
  data
}

///|
fn watcher_coat_bind(state : AppState, entity : Int32) -> Unit {
  let clamp = @core.TEXTURE_WRAP_CLAMP
  let sheet = s_upload_bytes_cached(
    state, "watcher-coat-1024", 1024, 1024, clamp, watcher_coat_sheet,
  )
  let rough = s_upload_bytes_cached(
    state, "watcher-coat-rough", 4, 4, clamp, watcher_coat_rough,
  )
  engine_do(state, "texture", [to_js(entity), to_js(sheet)])
  engine_do(state, "roughnessTexture", [to_js(entity), to_js(rough)])
}

///|
// the hair has its own 1024 sheet, so the strand lines are not squeezed into
// the 224 x 256 corner of the figure's atlas
fn watcher_hair_bind(state : AppState, entity : Int32) -> Unit {
  let clamp = @core.TEXTURE_WRAP_CLAMP
  let sheet = s_upload_bytes_cached(
    state, "watcher-hair-1024", 1024, 1024, clamp, watcher_hair_sheet,
  )
  let rough = s_upload_bytes_cached(
    state, "watcher-hair-rough", 4, 4, clamp, watcher_hair_rough,
  )
  engine_do(state, "texture", [to_js(entity), to_js(sheet)])
  engine_do(state, "roughnessTexture", [to_js(entity), to_js(rough)])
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
    state, "watcher-sheet-1024", 1024, 1024, clamp, watcher_sheet_albedo,
  )
  let rough = s_upload_bytes_cached(
    state, "watcher-rough-512", 512, 512, clamp, watcher_sheet_rough,
  )
  engine_do(state, "texture", [to_js(entity), to_js(sheet)])
  engine_do(state, "roughnessTexture", [to_js(entity), to_js(rough)])
}
