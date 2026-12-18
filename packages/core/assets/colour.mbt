///|
// A colour channel on its way from the byte a texture or a hex colour holds it
// as to radiance, by the colour space the scene reads its colours in: the pure
// gamma of 2.2 the engine always read, or sRGB's piecewise curve
pub fn colour_to_linear(value : Float, colour_space : Int32) -> Float {
  if colour_space == 0 {
    @math.powf(value, 2.2F)
  } else if value <= 0.04045F {
    value / 12.92F
  } else {
    @math.powf((value + 0.055F) / 1.055F, 2.4F)
  }
}

///|
// the way back: radiance to the byte a colour map holds it as, for a level of
// a mip chain that was averaged in linear light
pub fn colour_to_encoded(value : Float, colour_space : Int32) -> Float {
  if colour_space == 0 {
    @math.powf(value, 1.0F / 2.2F)
  } else if value <= 0.0031308F {
    value * 12.92F
  } else {
    1.055F * @math.powf(value, 1.0F / 2.4F) - 0.055F
  }
}
