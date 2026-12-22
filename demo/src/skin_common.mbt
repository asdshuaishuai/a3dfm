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

///|
priv struct SkinPlan {
  width : Int32
  height : Int32
  inset : Float
  rects : Array[(Int32, Int32, Int32, Int32)]
  metrics : Array[(Float, Float, Float)]
  colour : (Int32, Float, Float) -> Int32
  relief : (Int32, Float, Float) -> Float
  rough : (Int32, Float, Float) -> Float
}

///|
// A skin's drawing plan, the way the pelican's skin was drawn made general: the
// atlas is `width` by `height`; region i has a rectangle in it (x, y from the
// bottom, width, height) and a metric (how much world its a and b axes span,
// and how far relief 1 lifts); and three drawings say what each texel of a
// region shows, its colour, its relief and its roughness. A creature writes a
// plan and the builders below cut its maps from it, so one sculpting pipeline
// serves every creature and only the drawing changes.

///|
// uv inside one region of a plan from rectangle-local coordinates
fn skin_uv(
  plan : SkinPlan,
  region : Int32,
  a : Float,
  b : Float,
) -> (Float, Float) {
  let (x, y, w, h) = plan.rects[region]
  s_atlas_uv(x, y, w, h, plan.inset, plan.width, plan.height, a, b)
}

///|
// uv on one row of a plan's ramp block: flat colours in rows of four texels
// that start `inset` texels above the block's floor; `t` blends from a row
// into the one above it, which is how an eyelid gets its dark margin
fn skin_ramp_uv(
  plan : SkinPlan,
  ramp : Int32,
  row : Int32,
  t : Float,
) -> (Float, Float) {
  let (x, y, w, _) = plan.rects[ramp]
  s_atlas_ramp_uv(
    Float::from_int(x * 2 + w) / (2.0F * Float::from_int(plan.width)),
    y + plan.inset.to_int(),
    4,
    plan.height,
    row,
    t,
  )
}

///|
fn skin_region_map(plan : SkinPlan) -> FixedArray[Int32] {
  let map = FixedArray::make(plan.width * plan.height, -1)
  for region in 0..<plan.rects.length() {
    let (x, y, w, h) = plan.rects[region]
    for row in 0..<h {
      let at = (y + row) * plan.width + x
      for col in 0..<w {
        map[at + col] = region
      }
    }
  }
  map
}

///|
// texel centre of a full-size pixel in one region, in rectangle-local units
fn skin_local(
  plan : SkinPlan,
  region : Int32,
  px : Int32,
  py : Int32,
) -> (Float, Float) {
  let (x, y, w, h) = plan.rects[region]
  s_atlas_local(x, y, w, h, plan.inset, px, py)
}

///|
fn skin_albedo(plan : SkinPlan) -> JsUint8Array {
  let data = js_u8_array_new(plan.width * plan.height * 4)
  let map = skin_region_map(plan)
  let mut at = 0
  for y in 0..<plan.height {
    let line = y * plan.width
    for x in 0..<plan.width {
      let region = map[line + x]
      let colour = if region < 0 {
        0x808080
      } else {
        let (a, b) = skin_local(plan, region, x, y)
        (plan.colour)(region, a, b)
      }
      u8_set(data, at, colour >> 16)
      u8_set(data, at + 1, colour >> 8)
      u8_set(data, at + 2, colour)
      u8_set(data, at + 3, 255)
      at += 4
    }
  }
  data
}

///|
// the roughness at half the resolution
fn skin_roughness(plan : SkinPlan) -> JsUint8Array {
  let width = plan.width / 2
  let height = plan.height / 2
  let data = js_u8_array_new(width * height * 4)
  let map = skin_region_map(plan)
  let mut at = 0
  for y in 0..<height {
    let line = y * 2 * plan.width
    for x in 0..<width {
      let region = map[line + x * 2]
      let value = if region < 0 {
        0.8F
      } else {
        let (a, b) = skin_local(plan, region, x * 2, y * 2)
        (plan.rough)(region, a, b)
      }
      s_atlas_store(data, at, value)
      at += 4
    }
  }
  data
}

///|
// the relief sampled one texel either way: a slope per world unit, so the
// strength of a bump does not depend on the size of its rectangle
fn skin_normal(plan : SkinPlan) -> JsUint8Array {
  let width = plan.width / 2
  let height = plan.height / 2
  let data = js_u8_array_new(width * height * 4)
  let map = skin_region_map(plan)
  let mut at = 0
  for y in 0..<height {
    let line = y * 2 * plan.width
    for x in 0..<width {
      let region = map[line + x * 2]
      let lift = if region < 0 { 0.0F } else { plan.metrics[region].2 }
      if lift <= 0.0F {
        u8_set(data, at, 128)
        u8_set(data, at + 1, 128)
        u8_set(data, at + 2, 255)
      } else {
        let (a, b) = skin_local(plan, region, x * 2, y * 2)
        let (_, _, rw, rh) = plan.rects[region]
        let (extent_a, extent_b, _) = plan.metrics[region]
        let step_a = 2.0F / (Float::from_int(rw) - 2.0F * plan.inset)
        let step_b = 2.0F / (Float::from_int(rh) - 2.0F * plan.inset)
        let nx = (
            (plan.relief)(region, a - step_a, b) -
            (plan.relief)(region, a + step_a, b)
          ) *
          lift /
          (2.0F * step_a * extent_a)
        let ny = (
            (plan.relief)(region, a, b - step_b) -
            (plan.relief)(region, a, b + step_b)
          ) *
          lift /
          (2.0F * step_b * extent_b)
        let length = (nx * nx + ny * ny + 1.0F).sqrt()
        u8_set(data, at, (127.5F + 127.5F * nx / length).to_int())
        u8_set(data, at + 1, (127.5F + 127.5F * ny / length).to_int())
        u8_set(data, at + 2, (127.5F + 127.5F / length).to_int())
      }
      u8_set(data, at + 3, 255)
      at += 4
    }
  }
  data
}

///|
// uploads a plan's three maps once per page session under `key` and binds them
// to an entity
fn skin_bind(
  state : AppState,
  plan : SkinPlan,
  key : String,
  entity : Int32,
) -> Unit {
  let albedo = s_upload_bytes_cached(
    state,
    key,
    plan.width,
    plan.height,
    @core.TEXTURE_WRAP_CLAMP,
    fn() { skin_albedo(plan) },
  )
  let normal = s_upload_bytes_cached(
    state,
    key + "-normal",
    plan.width / 2,
    plan.height / 2,
    @core.TEXTURE_WRAP_CLAMP,
    fn() { skin_normal(plan) },
  )
  let rough = s_upload_bytes_cached(
    state,
    key + "-rough",
    plan.width / 2,
    plan.height / 2,
    @core.TEXTURE_WRAP_CLAMP,
    fn() { skin_roughness(plan) },
  )
  engine_do(state, "texture", [to_js(entity), to_js(albedo)])
  engine_do(state, "normalTexture", [to_js(entity), to_js(normal)])
  engine_do(state, "roughnessTexture", [to_js(entity), to_js(rough)])
}

///|
fn skin_frac(value : Float) -> Float {
  value - value.floor()
}

///|
// a soft bump: one at the centre, a quarter of that one width away
fn skin_fall(value : Float, width : Float) -> Float {
  let t = 1.0F + value * value / (width * width)
  1.0F / (t * t)
}

///|
// a colour times a factor, channel by channel, cut to a byte
fn skin_shade(colour : Int32, factor : Float) -> Int32 {
  let mut out = 0
  for shift in [16, 8, 0] {
    let n = (Float::from_int((colour >> shift) & 0xFF) * factor).to_int()
    out = out | ((if n < 0 { 0 } else if n > 255 { 255 } else { n }) << shift)
  }
  out
}

///|
// The scalloped feather field in feather units: `along` grows toward the roots
// by one per row and alternate rows are staggered by half a feather, so every
// feather lies on the one behind it and shows a rounded lobe of depth `lobe`.
// A feather is highest at its tip edge and sinks under the next one, so each
// edge is a step down. Returns the albedo multiplier and the relief (0 .. 1).
fn skin_feather(across : Float, along : Float, lobe : Float) -> (Float, Float) {
  let row = along.floor()
  let fb = along - row
  let fa = skin_frac(across - 0.5F * Float::from_int(row.to_int() & 1))
  let split = 2.0F * fa - 1.0F
  let dome = 1.0F - split * split
  let edge = 1.0F - lobe * dome.sqrt()
  if fb > edge {
    let d = fb - edge
    (
      1.0F +
      0.05F * skin_fall(d - 0.05F, 0.045F) -
      0.05F * skin_fall(d, 0.012F) +
      0.03F * dome +
      0.012F * s_sin(43.9823F * (s_abs(split) - 0.3F * d)),
      0.30F +
      0.30F * (1.0F - s_sstep(0.0F, 1.3F, d)) +
      0.05F * dome +
      0.04F * skin_fall(split, 0.12F),
    )
  } else {
    let low = 2.0F * skin_frac(fa + 0.5F) - 1.0F
    let dome_low = 1.0F - low * low
    let reach = fb + lobe * dome_low
    (
      1.0F -
      0.14F * skin_fall(edge - fb - 0.02F, 0.07F) +
      0.03F * dome_low +
      0.012F * s_sin(43.9823F * (s_abs(low) - 0.3F * reach)),
      0.30F +
      0.30F * (1.0F - s_sstep(0.0F, 1.3F, reach)) +
      0.05F * dome_low +
      0.04F * skin_fall(low, 0.12F),
    )
  }
}

///|
// the feather field over a rectangle: `count` feathers round and `rows` rows
// along, both wobbling a little so they are not a grid; `soft` scales how
// strongly the edges are shaded
fn skin_feather_field(
  a : Float,
  b : Float,
  count : Int32,
  rows : Int32,
  lobe : Float,
  soft : Float,
  seed : Int32,
) -> (Float, Float) {
  let across = a * Float::from_int(count) +
    0.30F * (s_value_noise(a, b, 6, seed) - 0.5F)
  let along = b * Float::from_int(rows) +
    64.0F +
    0.35F * (s_value_noise(a, b, 5, seed + 1) - 0.5F)
  let (shade, relief) = skin_feather(across, along, lobe)
  (1.0F + (shade - 1.0F) * soft, relief)
}

///|
// overlapping scales: `round` cells round the limb on `rows` rows along it,
// alternate rows staggered by half a cell. Returns how domed the cell is (1 at
// its middle, 0 past its edge) and the cell-local coordinates across and
// along; `reach` is how far a cell's dome runs toward its row's edges
fn skin_scales(
  a : Float,
  b : Float,
  round : Int32,
  rows : Int32,
  reach~ : Float = 0.6F,
) -> (Float, Float, Float) {
  let row = (b * Float::from_int(rows)).floor()
  let ca = skin_frac(
      a * Float::from_int(round) + 0.5F * Float::from_int(row.to_int() & 1),
    ) -
    0.5F
  let cb = skin_frac(b * Float::from_int(rows)) - 0.5F
  let span = 2.0F * reach
  (
    1.0F -
    s_sstep(0.25F, 0.52F, (ca * ca * 4.0F + cb * cb * span * span).sqrt()),
    ca,
    cb,
  )
}

///|
// fur: fine streaks across a coat, `across` whole periods of them, over broader
// waves half as many, drawn out `along` times: a streak is many times longer
// than it is wide. Returns the albedo multiplier and the relief
fn skin_fur(
  a : Float,
  b : Float,
  across : Int32,
  along : Float,
  seed : Int32,
) -> (Float, Float) {
  let fine = s_value_noise(a * Float::from_int(across), b * along, 8, seed) -
    0.5F
  let broad = s_value_noise(
      a * Float::from_int(across / 2),
      b * along * 0.5F,
      8,
      seed + 1,
    ) -
    0.5F
  (1.0F + 0.14F * fine + 0.1F * broad, 0.5F + 0.5F * fine + 0.3F * broad)
}

///|
// The axon of a creature: one surface from its hinder end to its nose, read
// from a table of stations — where the spine passes and how tall and how wide
// the section is there — through splines, `steps` rings between two stations.
// `a` rounds it from the belly (0) through the right side (1/4) and the back
// (1/2) to the belly again, `b` runs along it. A head is the front of this
// surface and not a part set on a neck, and what makes it a head are strokes
// on it. The first squirrel had an egg, a tube and a cone set end to end, and
// the bare model showed every seam of them. A spine that runs level, a beast's,
// carries its section's height along `reference`, up by default; one that runs
// upright, a rider's, carries it forward, and its width to the side
priv struct SkinAxon {
  spine : Array[Vec3F]
  up : Array[Vec3F]
  side : Array[Vec3F]
  tall : Array[Float]
  wide : Array[Float]
}

///|
fn skin_axon(
  stations : Array[(Vec3F, Vec3F)],
  steps : Int32,
  reference~ : Vec3F = s_v(0.0F, 1.0F, 0.0F),
) -> SkinAxon {
  let spine : Array[Vec3F] = []
  let girth : Array[Vec3F] = []
  for (at, size) in stations {
    spine.push(at)
    girth.push(size)
  }
  let count = (spine.length() - 1) * steps + 1
  let points = s_spline(spine, count)
  let (up, side) = s_frames(points, reference)
  let tall : Array[Float] = []
  let wide : Array[Float] = []
  for size in s_spline(girth, count) {
    tall.push(s_abs(size.x))
    wide.push(s_abs(size.y))
  }
  SkinAxon::{ spine: points, up, side, tall, wide, }
}

///|
// a point of the axon before any stroke: `a` rounds it from the belly and `b`
// runs along it, between two rings where it falls
fn skin_axon_base(axon : SkinAxon, a : Float, b : Float) -> Vec3F {
  let last = axon.spine.length() - 1
  let reach = Float::from_int(last)
  let at = s_clamp01(b) * reach
  let i = if at >= reach { last - 1 } else { at.to_int() }
  let turn = 6.2831853F * a - 1.5707963F
  let sine = s_sin(turn)
  let cosine = s_cos(turn)
  let ring = fn(k : Int32) -> Vec3F {
    vector_add(
      axon.spine[k],
      vector_add(
        vector_scale(axon.up[k], axon.tall[k] * sine),
        vector_scale(axon.side[k], axon.wide[k] * cosine),
      ),
    )
  }
  s_lerp(ring(i), ring(i + 1), at - Float::from_int(i))
}

///|
// the outward normal of the axon at a point of its coat, after its strokes,
// taken from its own slope and turned away from its spine
fn skin_axon_normal(
  axon : SkinAxon,
  stroke : (Vec3F) -> Vec3F,
  a : Float,
  b : Float,
) -> Vec3F {
  let e = 0.004F
  let here = stroke(skin_axon_base(axon, a, b))
  let around = vector_sub(
    stroke(skin_axon_base(axon, a + e, b)),
    stroke(skin_axon_base(axon, a - e, b)),
  )
  let along = vector_sub(
    stroke(skin_axon_base(axon, a, b + e)),
    stroke(skin_axon_base(axon, a, b - e)),
  )
  let mut normal = vector_normalize(vector_cross(around, along))
  let inward = vector_sub(here, skin_axon_base(axon, a, b))
  if s_dot(normal, inward) < 0.0F {
    normal = vector_scale(normal, -1.0F)
  }
  normal
}

///|
// the axon written as one closed loft reading `region` of a plan's skin: `a`
// rounds it and `b` runs along it, `sides` points to a ring
fn skin_axon_loft(
  sink : MeshSink,
  plan : SkinPlan,
  axon : SkinAxon,
  region : Int32,
  sides : Int32,
  stroke : (Vec3F) -> Vec3F,
) -> Unit {
  let rings : Array[Array[Vec3F]] = []
  let backs : Array[Vec3F] = []
  let last = axon.spine.length() - 1
  for i in 0..<=last {
    let ring : Array[Vec3F] = []
    for j in 0..<sides {
      ring.push(
        stroke(
          skin_axon_base(
            axon,
            Float::from_int(j) / Float::from_int(sides),
            Float::from_int(i) / Float::from_int(last),
          ),
        ),
      )
    }
    rings.push(ring)
    backs.push(axon.spine[i])
  }
  skin_loft(sink, rings, backs, fn(i : Int32, j : Int32) {
    skin_uv(
      plan,
      region,
      Float::from_int(j) / Float::from_int(sides),
      Float::from_int(i) / Float::from_int(last),
    )
  })
}

///|
// one feather as solid geometry: a thin lens, four points round and the first
// again to close it, lofted along the line `path` draws from the feather's root
// to its tip. `path` gives, at each share of the way, the point on the spine,
// the axis across the vane and the vane's outward normal. The vane is narrow
// at its root, fullest two fifths along and rounds to a point; its spine
// stands a little proud of its edges on the outer face and less on the inner,
// so it is shaded right from both sides. It is thin: a feather stood proud of
// its edges by a fifth of its width read as a row of pillows on a wing It reads `region` of a plan's skin, `a`
// running down it and `b` across its band
fn skin_vane(
  sink : MeshSink,
  plan : SkinPlan,
  region : Int32,
  path : (Float) -> (Vec3F, Vec3F, Vec3F),
  half : Float,
  a_from~ : Float = 0.0F,
  a_to~ : Float = 1.0F,
  b_from~ : Float = 0.0F,
  b_to~ : Float = 1.0F,
  rows~ : Int32 = 5,
) -> Unit {
  let rings : Array[Array[Vec3F]] = []
  let backs : Array[Vec3F] = []
  for k in 0..<=rows {
    let s = Float::from_int(k) / Float::from_int(rows)
    let (centre, across, normal) = path(s)
    // fullest at 0.45, then an ellipse's arc to the point
    let spread = if s < 0.45F {
      0.55F + 0.45F * s_smooth(s / 0.45F)
    } else {
      let t = (s - 0.45F) / 0.55F
      (1.0F - t * t).sqrt()
    }
    let width = half * spread + 0.0004F
    let edge = vector_sub(centre, vector_scale(across, width))
    rings.push([
      edge,
      vector_add(centre, vector_scale(normal, width * 0.07F)),
      vector_add(centre, vector_scale(across, width)),
      vector_sub(centre, vector_scale(normal, width * 0.04F)),
      edge,
    ])
    backs.push(vector_sub(centre, normal))
  }
  s_loft(sink, rings, backs, false, fn(i : Int32, j : Int32) {
    skin_uv(
      plan,
      region,
      a_from + (a_to - a_from) * Float::from_int(i) / Float::from_int(rows),
      b_from + (b_to - b_from) * Float::from_int(j) / 4.0F,
    )
  })
}

///|
// a limb as one tube through stations of place and radius: both splines read
// the same stations, so the limb bends and swells together and has no joint
// where one part was set on another. It reads `region` of a plan's skin, `a`
// from `a_from` to `a_to` along it
fn skin_limb(
  sink : MeshSink,
  plan : SkinPlan,
  stations : Array[(Vec3F, Float)],
  count : Int32,
  sides : Int32,
  region : Int32,
  a_from~ : Float = 0.0F,
  a_to~ : Float = 1.0F,
  reference~ : Vec3F = s_v(0.0F, 0.0F, 1.0F),
) -> Unit {
  let places : Array[Vec3F] = []
  let sizes : Array[Vec3F] = []
  for (at, radius) in stations {
    places.push(at)
    sizes.push(s_v(radius, 0.0F, 0.0F))
  }
  let points = s_spline(places, count)
  let radii : Array[Float] = []
  for size in s_spline(sizes, count) {
    radii.push(s_abs(size.x))
  }
  skin_tube(
    sink,
    plan,
    points,
    radii,
    sides,
    region,
    reference~,
    a_from~,
    a_to~,
  )
}

///|
// a closed loft that reads one region of a plan's skin round its ring: the
// ring's seam is written twice (`wrap_uv` of `s_loft`), so the skin meets
// itself where the ring closes
fn skin_loft(
  sink : MeshSink,
  rings : Array[Array[Vec3F]],
  backs : Array[Vec3F],
  uv : (Int32, Int32) -> (Float, Float),
) -> Unit {
  s_loft(sink, rings, backs, true, uv, wrap_uv=true)
}

///|
// a tube round a spine, its frame off a reference direction clear of the first
// leg, reading one region of a plan's skin: a runs along it, b rounds it and
// meets itself, the seam being written twice (`wrap_uv` of `s_loft`)
fn skin_tube(
  sink : MeshSink,
  plan : SkinPlan,
  points : Array[Vec3F],
  radii : Array[Float],
  sides : Int32,
  region : Int32,
  reference~ : Vec3F = s_v(0.0F, 0.0F, 1.0F),
  a_from~ : Float = 0.0F,
  a_to~ : Float = 1.0F,
) -> Unit {
  let (axis_a, axis_b) = s_frames(points, reference)
  let last = points.length() - 1
  s_tube(
    sink,
    points,
    axis_a,
    axis_b,
    radii,
    sides,
    fn(i : Int32, j : Int32) {
      skin_uv(
        plan,
        region,
        a_from + (a_to - a_from) * Float::from_int(i) / Float::from_int(last),
        Float::from_int(j) / Float::from_int(sides),
      )
    },
    wrap_uv=true,
  )
}

///|
// what the builders wrote into a sink as a skinned mesh: every vertex between
// two bones by `share` of its place (all of the first where it is 0), keeping
// the sink's uv. A part that follows one bone whole passes its slot twice. The
// sink has to have counted its indices
fn skin_bound(
  sink : MeshSink,
  first : Int32,
  second : Int32,
  share : (Vec3F) -> Float,
) -> FolkMesh {
  let mesh = folk_mesh_new()
  for v in 0..<(sink.cursor / 8) {
    let at = v * 8
    let x = float_get(sink.data, at)
    let y = float_get(sink.data, at + 1)
    let z = float_get(sink.data, at + 2)
    folk_vertex(
      mesh,
      x,
      y,
      z,
      float_get(sink.data, at + 3),
      float_get(sink.data, at + 4),
      float_get(sink.data, at + 5),
      0xFFFFFF,
      first,
      second,
      s_clamp01(share(s_v(x, y, z))),
    )
    let top = mesh.vertices.length()
    mesh.vertices[top - 2] = float_get(sink.data, at + 6)
    mesh.vertices[top - 1] = float_get(sink.data, at + 7)
  }
  for index in sink.indices {
    mesh.indices.push(index)
  }
  mesh
}

///|
priv struct SkinArch {
  wide : Float
  crown : Float
  belly : Float
  deep : Float
  wall : Float
  edge : Float
  round : Float
}

///|
// The section of a jaw, a beak or a shell: an arch with thick walls, open away
// from its crown. `a` runs round it from the middle of the inside (0) along
// the right inner wall to the right corner (0.3), over the outside (0.5 is the
// crown) to the left corner (0.7) and back to the middle; the lip's rounded
// edge takes a tenth of the way on each side. The outside is as wide as
// `wide` where it stands `belly` out of the lip plane (a neck's ring is widest
// above the lips) and `crown` high, as square as `round` says (2 an ellipse).
// The inside lies `deep` in toward the crown and its walls are `wall` thick.
// Returns how far the point stands out of the lip plane and how far to the
// side; the lower jaw of a head is the same read with the first one negated
fn skin_arch(section : SkinArch, a : Float) -> (Float, Float) {
  let reach = section.crown - section.belly
  let square = if section.round > 1.5F { section.round } else { 2.0F }
  let outside = fn(theta : Float) -> (Float, Float) {
    let sine = s_sin(theta)
    let cosine = s_cos(theta)
    let r = o_pow(
      o_pow(s_abs(sine), square) + o_pow(s_abs(cosine), square),
      0.0F - 1.0F / square,
    )
    (section.belly + reach * r * sine, section.wide * r * cosine)
  }
  // where the outside meets the lip plane: its angle, three times refined
  let mut corner = s_asin(0.0F - section.belly / reach)
  for _step in 0..<3 {
    let sine = s_sin(corner)
    let cosine = s_cos(corner)
    let r = o_pow(
      o_pow(s_abs(sine), square) + o_pow(s_abs(cosine), square),
      0.0F - 1.0F / square,
    )
    corner = s_asin(0.0F - section.belly / (reach * r))
  }
  let half = section.wide *
    s_cos(corner) *
    o_pow(
      o_pow(s_abs(s_sin(corner)), square) + o_pow(s_abs(s_cos(corner)), square),
      0.0F - 1.0F / square,
    )
  let wall = city_max(section.wall, 2.0F * section.edge + 0.001F)
  let mouth = city_max(half - wall, 0.0F)
  if a < 0.1F {
    (section.deep, mouth * (a / 0.1F))
  } else if a < 0.2F {
    let turn = (a - 0.1F) * 10.0F * 1.5707963F
    (
      section.deep * s_cos(turn),
      mouth + (wall - 2.0F * section.edge) * s_sin(turn),
    )
  } else if a < 0.3F {
    let turn = ((a - 0.2F) * 10.0F - 0.5F) * 3.1415927F
    (
      0.0F - section.edge * s_cos(turn),
      half - section.edge + section.edge * s_sin(turn),
    )
  } else if a < 0.7F {
    outside(corner + (a - 0.3F) * 2.5F * (3.1415927F - 2.0F * corner))
  } else if a < 0.8F {
    let turn = (0.5F - (a - 0.7F) * 10.0F) * 3.1415927F
    (
      0.0F - section.edge * s_cos(turn),
      0.0F - half + section.edge - section.edge * s_sin(turn),
    )
  } else if a < 0.9F {
    let turn = (a - 0.8F) * 10.0F * 1.5707963F
    (
      section.deep * s_cos(turn),
      0.0F - mouth - (wall - 2.0F * section.edge) * s_sin(turn),
    )
  } else {
    (section.deep, 0.0F - mouth * ((1.0F - a) / 0.1F))
  }
}
