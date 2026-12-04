// Texture-atlas helpers shared by the showcase scenes: the uv and the texel
// coordinate inside one rectangle of an atlas, a grey texel, and one row of a
// ramp of flat colours. The rectangle and the atlas size are parameters, so a
// scene keeps its own layout and these stay layout-free.

///|
// uv inside one rectangle of an atlas from rectangle-local `a` and `b` in 0..1,
// kept `inset` texels inside the rectangle's edge; `width` and `height` are
// the atlas's
fn s_atlas_uv(
  x : Int32,
  y : Int32,
  w : Int32,
  h : Int32,
  inset : Float,
  width : Int32,
  height : Int32,
  a : Float,
  b : Float,
) -> (Float, Float) {
  let span_a = Float::from_int(w) - 2.0F * inset
  let span_b = Float::from_int(h) - 2.0F * inset
  (
    (Float::from_int(x) + inset + s_clamp01(a) * span_a) /
    Float::from_int(width),
    (Float::from_int(y) + inset + s_clamp01(b) * span_b) /
    Float::from_int(height),
  )
}

///|
// texel centre of a full-size pixel in rectangle-local units; the gutter
// pixels outside the inset repeat the edge, which keeps neighbours from
// bleeding in at a distance
fn s_atlas_local(
  x : Int32,
  y : Int32,
  w : Int32,
  h : Int32,
  inset : Float,
  px : Int32,
  py : Int32,
) -> (Float, Float) {
  (
    s_clamp01(
      (Float::from_int(px - x) + 0.5F - inset) /
      (Float::from_int(w) - 2.0F * inset),
    ),
    s_clamp01(
      (Float::from_int(py - y) + 0.5F - inset) /
      (Float::from_int(h) - 2.0F * inset),
    ),
  )
}

///|
// one grey value as an opaque texel
fn s_atlas_store(data : JsUint8Array, at : Int32, value : Float) -> Unit {
  u8_set(data, at, (value * 255.0F + 0.5F).to_int())
  u8_set(data, at + 1, (value * 255.0F + 0.5F).to_int())
  u8_set(data, at + 2, (value * 255.0F + 0.5F).to_int())
  u8_set(data, at + 3, 255)
}

///|
// uv on one row of a ramp of flat colours: rows are `pitch` texels tall and
// start `base` texels above the atlas's floor in an atlas `height` texels tall;
// `t` of the way from a row into the one above it
fn s_atlas_ramp_uv(
  u : Float,
  base : Int32,
  pitch : Int32,
  height : Int32,
  row : Int32,
  t : Float,
) -> (Float, Float) {
  (
    u,
    (
      Float::from_int(base) +
      Float::from_int(row * pitch) +
      s_clamp01(t) * Float::from_int(pitch)
    ) /
    Float::from_int(height),
  )
}
