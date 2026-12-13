///|
// Chapter 13, the watcher. The figure is written as parametric patches: a patch
// is a function of two parameters in 0..1, `a` across it and `b` along it, with
// a point inside the surface that says which way its normals face, the place in
// the atlas its texture coordinates lie in, and the bones its vertices take
priv struct WPatch {
  rows : Int32
  cols : Int32
  point : (Float, Float) -> Vec3F
  away : (Float, Float) -> Vec3F
  uv : (Float, Float) -> (Float, Float)
  tag : Int32
}

///|
// a place in the atlas, in texels of the 512 by 512 sheet
priv struct WRect {
  x : Float
  y : Float
  w : Float
  h : Float
}

///|
const W_LOOP : Int32 = 960

///|
const W_SHEET : Float = 1024.0F

///|
// the loop of the pose, in ticks, and the skeleton's slots: the mesh's own
// entity is the still one, every bone hangs off another
const W_STILL : Int32 = 0

///|
const W_PELVIS : Int32 = 1

///|
const W_SPINE : Int32 = 2

///|
const W_CHEST : Int32 = 3

///|
const W_NECK : Int32 = 4

///|
const W_HEAD : Int32 = 5

///|
const W_SHOULDER_L : Int32 = 6

///|
const W_ELBOW_L : Int32 = 7

///|
const W_HAND_L : Int32 = 8

///|
const W_SHOULDER_R : Int32 = 9

///|
const W_ELBOW_R : Int32 = 10

///|
const W_HAND_R : Int32 = 11

///|
const W_HIP_L : Int32 = 12

///|
const W_KNEE_L : Int32 = 13

///|
const W_ANKLE_L : Int32 = 14

///|
const W_HIP_R : Int32 = 15

///|
const W_KNEE_R : Int32 = 16

///|
const W_ANKLE_R : Int32 = 17

///|
const W_SKIRT_F : Int32 = 18

///|
const W_SKIRT_L : Int32 = 19

///|
const W_SKIRT_R : Int32 = 20

///|
const W_HAIR : Int32 = 21

///|
const W_HAIR_L : Int32 = 22

///|
const W_HAIR_R : Int32 = 23

///|
const W_HAIR_END : Int32 = 24

///|
const W_BONES : Int32 = 25

///|
// what a part's vertices are bound by
const W_TAG_BODY : Int32 = 0

///|
const W_TAG_NECK : Int32 = 1

///|
const W_TAG_ARM_L : Int32 = 2

///|
const W_TAG_ARM_R : Int32 = 3

///|
const W_TAG_HAND_L : Int32 = 4

///|
const W_TAG_HAND_R : Int32 = 5

///|
const W_TAG_LEG_L : Int32 = 6

///|
const W_TAG_LEG_R : Int32 = 7

///|
const W_TAG_FOOT_L : Int32 = 8

///|
const W_TAG_FOOT_R : Int32 = 9

///|
const W_TAG_SKIRT : Int32 = 10

///|
const W_TAG_HAIR : Int32 = 11

///|
const W_TAG_HEAD : Int32 = 12

///|
// the atlas: the face twice (eyes open, eyes shut a sheet's 3/8 lower, which
// is the blink), skin under each so that the shift moves nothing else, and the
// cloths along the bottom
fn watcher_rect(x : Int32, y : Int32, w : Int32, h : Int32) -> WRect {
  WRect::{
    x: Float::from_int(x),
    y: Float::from_int(y),
    w: Float::from_int(w),
    h: Float::from_int(h),
  }
}

///|
fn w_rect_face_open() -> WRect {
  watcher_rect(0, 0, 768, 384)
}

///|
fn w_rect_skin() -> WRect {
  watcher_rect(768, 0, 256, 384)
}

///|
fn w_rect_hair_full() -> WRect {
  watcher_rect(0, 0, 1024, 1024)
}

///|
fn w_rect_hair() -> WRect {
  watcher_rect(0, 768, 224, 256)
}

///|
// a flat lavender in the atlas, beside the hair's gradient: the belt, the
// ends of the sash and the bow at the collar take it. It has to be a good
// deal darker than the cloth it lies on: what faces the light in this scene
// reaches white at an albedo of about 0.6
fn w_rect_sash() -> WRect {
  watcher_rect(228, 772, 24, 248)
}

///|
fn w_rect_coat_full() -> WRect {
  watcher_rect(0, 0, 1024, 1024)
}

///|
fn w_rect_skirt() -> WRect {
  watcher_rect(512, 768, 256, 256)
}

///|
fn w_rect_top() -> WRect {
  watcher_rect(768, 768, 128, 256)
}

///|
fn w_rect_boot() -> WRect {
  watcher_rect(896, 768, 128, 256)
}

///|
// the texture coordinates of a point of a part, kept `inset` texels inside its
// rectangle so that the far mip levels do not take the neighbouring part's
// colour
fn watcher_uv(rect : WRect, a : Float, b : Float) -> (Float, Float) {
  let inset = 3.0F
  let across = (rect.w - 2.0F * inset) * s_clamp01(a)
  let along = (rect.h - 2.0F * inset) * s_clamp01(b)
  ((rect.x + inset + across) / W_SHEET, (rect.y + inset + along) / W_SHEET)
}

///|
// the same without an inset, where the texels are placed one by one: the face
fn watcher_face_uv(rect : WRect, a : Float, b : Float) -> (Float, Float) {
  ((rect.x + a * rect.w) / W_SHEET, (rect.y + b * rect.h) / W_SHEET)
}

///|
// the surface's two slopes at a point, taken a little either side so that a
// seam between two patches of one part does not bend the shading
fn watcher_slopes(
  point : (Float, Float) -> Vec3F,
  a : Float,
  b : Float,
) -> (Vec3F, Vec3F) {
  let step = 0.0015F
  let across = vector_sub(point(a + step, b), point(a - step, b))
  let along = vector_sub(point(a, b + step), point(a, b - step))
  let turned = vector_cross(along, across)
  if turned.x * turned.x + turned.y * turned.y + turned.z * turned.z < 1.0e-14F {
    // a tip or a pole: the surface has no direction across it there, so it
    // takes the slopes of a point a little way in
    let inward = if b > 0.5F { b - 8.0F * step } else { b + 8.0F * step }
    (
      vector_sub(point(a + step, inward), point(a - step, inward)),
      vector_sub(point(a, inward + step), point(a, inward - step)),
    )
  } else {
    (across, along)
  }
}

///|
// writes a patch: a vertex a grid point with its normal from the surface's two
// slopes, turned away from the point inside it, and the quads between the rows
// as two triangles. Every vertex is reported with its part, for the skin
fn watcher_write(
  sink : MeshSink,
  patch : WPatch,
  on_vertex : (Vec3F, Int32) -> Unit,
) -> Unit {
  let base = sink.cursor / 8
  for i in 0..<=patch.rows {
    for j in 0..<=patch.cols {
      let a = Float::from_int(j) / Float::from_int(patch.cols)
      let b = Float::from_int(i) / Float::from_int(patch.rows)
      let here = (patch.point)(a, b)
      let (across, along) = watcher_slopes(patch.point, a, b)
      let mut normal = vector_normalize(vector_cross(along, across))
      if s_dot(normal, vector_sub(here, (patch.away)(a, b))) < 0.0F {
        normal = vector_scale(normal, -1.0F)
      }
      let (u, v) = (patch.uv)(a, b)
      s_sink_vertex(sink, here, normal, u, v)
      on_vertex(here, patch.tag)
    }
  }
  let stride = patch.cols + 1
  for i in 0..<patch.rows {
    for j in 0..<patch.cols {
      let at = base + i * stride + j
      s_sink_tri(sink, at, at + stride, at + 1)
      s_sink_tri(sink, at + 1, at + stride, at + stride + 1)
    }
  }
}

///|
// a ring of a stack, in the figure's frame: where it is centred, how wide and
// how deep, and the share of its width the folds take
priv struct WRing {
  y : Float
  x : Float
  z : Float
  rx : Float
  rz : Float
  fold : Float
}

///|
fn watcher_ring(y : Float, rx : Float, rz : Float) -> WRing {
  WRing::{ y, x: 0.0F, z: 0.0F, rx, rz, fold: 0.0F, }
}

///|
fn watcher_ring_at(rings : Array[WRing], b : Float) -> WRing {
  let last = rings.length() - 1
  let scaled = b * Float::from_int(last)
  let mut index = scaled.to_int()
  if index < 0 {
    index = 0
  }
  if index > last - 1 {
    index = last - 1
  }
  let share = scaled - Float::from_int(index)
  let low = rings[index]
  let high = rings[index + 1]
  WRing::{
    y: low.y + (high.y - low.y) * share,
    x: low.x + (high.x - low.x) * share,
    z: low.z + (high.z - low.z) * share,
    rx: low.rx + (high.rx - low.rx) * share,
    rz: low.rz + (high.rz - low.rz) * share,
    fold: low.fold + (high.fold - low.fold) * share,
  }
}

///|
// a stack's ring at a height. The rings are read by height, not by row: they
// are not evenly spaced in it, and reading them by row put the stars of the
// coat centimetres inside its cloth, the ends of its lapels off it and the
// ends of the sash inside the skirt. The stack's rings run from the top down
fn watcher_ring_at_height(rings : Array[WRing], y : Float) -> WRing {
  let last = rings.length() - 1
  let mut index = 0
  while index < last - 1 && y < rings[index + 1].y {
    index += 1
  }
  let low = rings[index]
  let high = rings[index + 1]
  let share = ((low.y - y) / (low.y - high.y)).clamp(min=0.0F, max=1.0F)
  WRing::{
    y,
    x: low.x + (high.x - low.x) * share,
    z: low.z + (high.z - low.z) * share,
    rx: low.rx + (high.rx - low.rx) * share,
    rz: low.rz + (high.rz - low.rz) * share,
    fold: low.fold + (high.fold - low.fold) * share,
  }
}

///|
// a stack of rings between two bearings, `from` and `to` in turns (equal for a
// closed one), with `folds` pleats that take `pleat` of the width where the
// rings say so. `a` runs along a ring and `b` up the stack
fn watcher_stack(
  rings : Array[WRing],
  from : Float,
  to : Float,
  folds : Int32,
  pleat : Float,
  cols : Int32,
  rect : WRect,
  tag : Int32,
) -> WPatch {
  let turns = 6.2831853F
  WPatch::{
    rows: rings.length() - 1,
    cols,
    point: fn(a : Float, b : Float) -> Vec3F {
      let ring = watcher_ring_at(rings, b)
      let theta = turns * (from + (to - from) * a)
      let wave = if folds > 0 {
        1.0F + pleat * ring.fold * s_cos(theta * Float::from_int(folds))
      } else {
        1.0F
      }
      Vec3F::{
        x: ring.x + ring.rx * wave * s_cos(theta),
        y: ring.y,
        z: ring.z + ring.rz * wave * s_sin(theta),
      }
    },
    away: fn(_a : Float, b : Float) -> Vec3F {
      let ring = watcher_ring_at(rings, b)
      Vec3F::{ x: ring.x, y: ring.y, z: ring.z, }
    },
    uv: fn(a : Float, b : Float) -> (Float, Float) { watcher_uv(rect, a, b) },
    tag,
  }
}

///|
// an ellipsoid: `b` from the bottom pole to the top, both left a hair open
fn watcher_ball(
  centre : Vec3F,
  radii : Vec3F,
  rows : Int32,
  cols : Int32,
  rect : WRect,
  tag : Int32,
) -> WPatch {
  WPatch::{
    rows,
    cols,
    point: fn(a : Float, b : Float) -> Vec3F {
      let phi = -1.5507963F + 3.1015927F * b
      let theta = 6.2831853F * a
      let reach = s_cos(phi)
      Vec3F::{
        x: centre.x + radii.x * reach * s_cos(theta),
        y: centre.y + radii.y * s_sin(phi),
        z: centre.z + radii.z * reach * s_sin(theta),
      }
    },
    away: fn(_a : Float, _b : Float) -> Vec3F { centre },
    uv: fn(a : Float, b : Float) -> (Float, Float) { watcher_uv(rect, a, b) },
    tag,
  }
}

///|
// a tube bent round an ellipse: `across` holds its two half-axes (along x and
// along z), `from` and `to` in turns say how much of the round it covers, and a
// `taper`ed one thins to its ends. `a` runs round the tube and `b` along it
fn watcher_torus(
  centre : Vec3F,
  across : Vec3F,
  tube : Float,
  from : Float,
  to : Float,
  taper : Bool,
  rows : Int32,
  cols : Int32,
  rect : WRect,
  tag : Int32,
) -> WPatch {
  let turns = 6.2831853F
  let spoke = fn(b : Float) -> Vec3F {
    let psi = turns * (from + (to - from) * b)
    Vec3F::{ x: across.x * s_cos(psi), y: 0.0F, z: across.z * s_sin(psi), }
  }
  WPatch::{
    rows,
    cols,
    point: fn(a : Float, b : Float) -> Vec3F {
      let arm = spoke(b)
      let out = vector_normalize(arm)
      let phi = turns * a
      let width = if taper {
        tube * (4.0F * b * (1.0F - b)).clamp(min=0.0F, max=1.0F).sqrt()
      } else {
        tube
      }
      let swell = s_cos(phi) * width
      Vec3F::{
        x: centre.x + arm.x + out.x * swell,
        y: centre.y + s_sin(phi) * width,
        z: centre.z + arm.z + out.z * swell,
      }
    },
    away: fn(_a : Float, b : Float) -> Vec3F {
      let arm = spoke(b)
      Vec3F::{ x: centre.x + arm.x, y: centre.y, z: centre.z + arm.z, }
    },
    uv: fn(a : Float, b : Float) -> (Float, Float) { watcher_uv(rect, a, b) },
    tag,
  }
}

///|
// a band bent over an ellipse in the x-y plane, its section `wide` along z
// and `thick` across the band: a sandal strap lies flat over a foot, where a
// round tube would cut into it
fn watcher_arch(
  centre : Vec3F,
  rx : Float,
  ry : Float,
  from : Float,
  to : Float,
  wide : Float,
  thick : Float,
  rows : Int32,
  cols : Int32,
  rect : WRect,
  tag : Int32,
) -> WPatch {
  let turns = 6.2831853F
  WPatch::{
    rows,
    cols,
    point: fn(a : Float, b : Float) -> Vec3F {
      let psi = from + (to - from) * b
      let out = Vec3F::{ x: s_cos(psi), y: s_sin(psi), z: 0.0F, }
      let phi = turns * a
      let radial = thick * s_cos(phi)
      let across = wide * s_sin(phi)
      Vec3F::{
        x: centre.x + (rx + radial) * out.x,
        y: centre.y + (ry + radial) * out.y,
        z: centre.z + across,
      }
    },
    away: fn(_a : Float, b : Float) -> Vec3F {
      let psi = from + (to - from) * b
      Vec3F::{
        x: centre.x + rx * s_cos(psi),
        y: centre.y + ry * s_sin(psi),
        z: centre.z,
      }
    },
    uv: fn(a : Float, b : Float) -> (Float, Float) { watcher_uv(rect, a, b) },
    tag,
  }
}

///|
// the same patch with its normals turned in: a lining, seen from its own side
fn watcher_turned(patch : WPatch) -> WPatch {
  let centre = patch.away
  WPatch::{
    rows: patch.rows,
    cols: patch.cols,
    point: patch.point,
    away: fn(a : Float, b : Float) -> Vec3F {
      let here = centre(a, b)
      Vec3F::{
        x: here.x + 0.5F * s_cos(6.2831853F * a),
        y: here.y,
        z: here.z + 0.5F * s_sin(6.2831853F * a),
      }
    },
    uv: patch.uv,
    tag: patch.tag,
  }
}

///|
// The head's silhouettes, read off the style's reference: at a height, how
// far the head reaches to the side, how far forward and how far back. The
// widest is the skull above the eyes, the cheeks stay full down to the mouth
// and the jaw rounds in to a small chin
fn watcher_head_table() -> Array[(Float, Float, Float, Float)] {
  [
    (1.342F, 0.0F, 0.0F, 0.0F),
    (1.347F, 0.020F, 0.034F, 0.032F),
    (1.357F, 0.040F, 0.054F, 0.055F),
    (1.372F, 0.060F, 0.068F, 0.073F),
    (1.392F, 0.076F, 0.079F, 0.090F),
    (1.415F, 0.091F, 0.088F, 0.104F),
    (1.44F, 0.097F, 0.095F, 0.112F),
    (1.465F, 0.1F, 0.1F, 0.116F),
    (1.49F, 0.101F, 0.108F, 0.119F),
    (1.515F, 0.1F, 0.11F, 0.118F),
    (1.538F, 0.092F, 0.1F, 0.108F),
    (1.558F, 0.082F, 0.088F, 0.096F),
    (1.574F, 0.068F, 0.074F, 0.082F),
    (1.586F, 0.052F, 0.056F, 0.064F),
    (1.594F, 0.034F, 0.036F, 0.042F),
    (1.6F, 0.0F, 0.0F, 0.0F),
  ]
}

///|
// A point of the head at a bearing and a height: the ring the silhouettes
// give at that height, the front of it pressed a little flat, then the
// features raised and sunk into it stroke by stroke. The heights are the
// face's own in the figure's frame: the eyes at 1.478, the tip of the nose
// at 1.438, the line of the lips at 1.394, the chin at 1.348
fn watcher_head_scale() -> Float {
  match url_query_param("head") {
    "small" => 0.95F
    "original" => 1.0F
    _ => 1.06F
  }
}

///|
fn watcher_head_point(theta : Float, y : Float) -> Vec3F {
  let rows = watcher_head_table()
  let side : Array[(Float, Float)] = []
  let front : Array[(Float, Float)] = []
  let back : Array[(Float, Float)] = []
  for row in rows {
    side.push((row.0, row.1))
    front.push((row.0, row.2))
    back.push((row.0, row.3))
  }
  let reach = sculpt_curve(side, y)
  let ahead = sculpt_curve(front, y)
  let behind = sculpt_curve(back, y)
  let sine = s_sin(theta)
  // a ring that reaches `ahead` forward and `behind` back, in one curve
  let middle = (ahead + behind) * 0.5F
  let lean = (ahead - behind) * 0.5F
  let flat = if sine > 0.0F { 1.0F - 0.07F * sine * sine } else { 1.0F }
  let mut point = Vec3F::{
    x: reach * s_cos(theta),
    y,
    z: (middle * sine + lean * sine * sine) * flat,
  }
  // the cheeks, full under the eyes
  for sign in [1.0F, -1.0F] {
    point = sculpt_move(
      point,
      Vec3F::{ x: sign * 0.062F, y: 1.428F, z: 0.05F, },
      0.045F,
      Vec3F::{ x: sign * 0.006F, y: 0.0F, z: 0.006F, },
    )
  }
  // the brow
  point = sculpt_move(
    point,
    Vec3F::{ x: 0.0F, y: 1.512F, z: 0.088F, },
    0.045F,
    Vec3F::{ x: 0.0F, y: 0.0F, z: 0.0045F, },
  )
  // the sockets of the eyes, the least bit in
  for sign in [1.0F, -1.0F] {
    point = sculpt_move(
      point,
      Vec3F::{ x: sign * 0.038F, y: 1.478F, z: 0.09F, },
      0.027F,
      Vec3F::{ x: 0.0F, y: 0.0F, z: -0.0035F, },
    )
  }
  // the nose: its bridge, its tip and the underside that turns back in under it
  point = sculpt_move(point, Vec3F::{ x: 0.0F, y: 1.46F, z: 0.09F, }, 0.02F, Vec3F::{
    x: 0.0F,
    y: 0.0F,
    z: 0.007F,
  })
  point = sculpt_move(point, Vec3F::{ x: 0.0F, y: 1.44F, z: 0.092F, }, 0.014F, Vec3F::{
    x: 0.0F,
    y: -0.001F,
    z: 0.016F,
  })
  point = sculpt_move(
    point,
    Vec3F::{ x: 0.0F, y: 1.429F, z: 0.086F, },
    0.009F,
    Vec3F::{ x: 0.0F, y: -0.002F, z: -0.0025F, },
  )
  for sign in [1.0F, -1.0F] {
    point = sculpt_move(
      point,
      Vec3F::{ x: sign * 0.011F, y: 1.432F, z: 0.082F, },
      0.008F,
      Vec3F::{ x: sign * 0.0015F, y: 0.0F, z: 0.0025F, },
    )
  }
  point = sculpt_move(
    point,
    Vec3F::{ x: 0.0F, y: 1.412F, z: 0.086F, },
    0.006F,
    Vec3F::{ x: 0.0F, y: 0.0F, z: -0.0012F, },
  )
  // the lips: a mound, each lip, the line between them and the crease below
  point = sculpt_move(point, Vec3F::{ x: 0.0F, y: 1.396F, z: 0.079F, }, 0.03F, Vec3F::{
    x: 0.0F,
    y: 0.0F,
    z: 0.006F,
  })
  point = sculpt_move(
    point,
    Vec3F::{ x: 0.0F, y: 1.401F, z: 0.085F, },
    0.016F,
    Vec3F::{ x: 0.0F, y: 0.001F, z: 0.0025F, },
  )
  point = sculpt_move(
    point,
    Vec3F::{ x: 0.0F, y: 1.388F, z: 0.085F, },
    0.015F,
    Vec3F::{ x: 0.0F, y: -0.001F, z: 0.003F, },
  )
  point = sculpt_move(
    point,
    Vec3F::{ x: 0.0F, y: 1.3945F, z: 0.09F, },
    0.008F,
    Vec3F::{ x: 0.0F, y: 0.0F, z: -0.0014F, },
  )
  point = sculpt_move(point, Vec3F::{ x: 0.0F, y: 1.379F, z: 0.08F, }, 0.013F, Vec3F::{
    x: 0.0F,
    y: 0.0F,
    z: -0.0020F,
  })
  // the chin: forward a little
  point = sculpt_move(point, Vec3F::{ x: 0.0F, y: 1.354F, z: 0.05F, }, 0.028F, Vec3F::{
    x: 0.0F,
    y: 0.0F,
    z: 0.010F,
  })
  let scale = watcher_head_scale()
  let vertical = 1.0F + (scale - 1.0F) * 0.85F
  let slim = if url_query_param("face") == "original" { 1.0F } else { 0.94F }
  Vec3F::{
    x: point.x * scale * slim,
    y: 1.34F + (point.y - 1.34F) * vertical,
    z: point.z * scale,
  }
}

///|
// the same, lifted off the surface along the line from the head's centre
fn watcher_on_head(theta : Float, y : Float, lift : Float) -> Vec3F {
  let here = watcher_head_point(theta, y)
  let middle = Vec3F::{ x: 0.0F, y: 1.487F, z: -0.004F, }
  let out = vector_normalize(vector_sub(here, middle))
  vector_add(here, vector_scale(out, lift))
}

///|
// the line a lock of hair runs along: on the scalp for as long as it is above
// the nape, then hanging, swinging out a little in the middle of its length
// and tucking its tip back in. `flick` and `twist` turn its bearing along its
// length, so that neighbouring locks cross, and `layer` lifts it off the
// scalp down its length, so that a second row can lie over a first
fn watcher_lock_spine(
  theta0 : Float,
  y0 : Float,
  ytip : Float,
  flick : Float,
  twist : Float,
  radius : Float,
  layer : Float,
  drift : Vec3F,
) -> (Float) -> Vec3F {
  let nape = 1.435F
  let leave = (y0 - nape) / (y0 - ytip)
  let spine = fn(b : Float) -> Vec3F {
    let theta = theta0 +
      (flick + twist) * b * b +
      0.012F * s_sin(6.2831853F * 2.0F * b)
    let y = y0 - (y0 - ytip) * b
    if y >= nape {
      let t = b.clamp(min=0.0F, max=1.0F)
      watcher_on_head(
        theta,
        y,
        radius * 0.5F * (1.0F - t * t).clamp(min=0.0F, max=1.0F).sqrt() +
        0.0035F +
        layer * t,
      )
    } else {
      // the lock leaves the scalp where it lay on it, without a step
      let lift = radius *
        0.5F *
        (1.0F - leave * leave).clamp(min=0.0F, max=1.0F).sqrt() +
        0.0035F +
        layer * leave
      let foot = watcher_on_head(
        theta0 + (flick + twist) * leave * leave,
        nape,
        lift,
      )
      let hang = (nape - y) / (nape - ytip)
      let swell = 0.03F * s_sin(3.1415927F * hang) * (1.0F - hang) -
        0.008F * hang * hang * hang +
        layer * hang
      let sideways = vector_normalize(Vec3F::{
        x: foot.x,
        y: 0.0F,
        z: foot.z + 0.0001F,
      })
      let lean = vector_add(
        vector_scale(sideways, swell),
        vector_scale(drift, hang),
      )
      Vec3F::{ x: foot.x + lean.x, y, z: foot.z + lean.z, }
    }
  }
  spine
}

///|
// a lock of hair round a line: flat, and `shape` says how wide and how deep
// it is along its length. `a` runs round it and `b` along it, over `v0` to
// `v1` of its place in the atlas
fn watcher_lock(
  spine : (Float) -> Vec3F,
  shape : (Float) -> (Float, Float),
  rows : Int32,
  cols : Int32,
  v0 : Float,
  v1 : Float,
) -> WPatch {
  let turn = 6.2831853F
  WPatch::{
    rows,
    cols,
    point: fn(a : Float, b : Float) -> Vec3F {
      let here = spine(b)
      let step = 0.004F
      let along = vector_normalize(vector_sub(spine(b + step), spine(b - step)))
      let reference = if here.x * here.x + here.z * here.z < 1.0e-6F {
        Vec3F::{ x: 0.0F, y: 0.0F, z: 1.0F, }
      } else {
        Vec3F::{ x: here.x, y: 0.0F, z: here.z, }
      }
      let across = vector_normalize(vector_cross(along, reference))
      let out = vector_normalize(vector_cross(across, along))
      let phi = turn * a
      let (wide, deep) = shape(b.clamp(min=0.0F, max=1.0F))
      let lobe = 1.0F + 0.05F * s_cos(6.0F * phi)
      let thin = s_cos(phi) * wide * lobe
      let thick = s_sin(phi) * deep * lobe
      Vec3F::{
        x: here.x + across.x * thin + out.x * thick,
        y: here.y + across.y * thin + out.y * thick,
        z: here.z + across.z * thin + out.z * thick,
      }
    },
    away: fn(_a : Float, b : Float) -> Vec3F { spine(b) },
    uv: fn(a : Float, b : Float) -> (Float, Float) {
      watcher_uv(w_rect_hair_full(), a, v0 + (v1 - v0) * b)
    },
    tag: W_TAG_HAIR,
  }
}

///|
// a lock of hair from the scalp: a clump, round and thick where it leaves,
// widest a little past its middle and drawn to a point. It lies on the scalp
// for as long as it is above the nape and then hangs. It is flat: `radius`
// thick and `flat` times as wide, over the first `vspan` of its place in the
// atlas (a short lock takes the root of the gradient, not its light)
fn watcher_strand(
  theta0 : Float,
  y0 : Float,
  ytip : Float,
  flick : Float,
  twist : Float,
  radius : Float,
  flat : Float,
  layer : Float,
  drift : Vec3F,
  rows : Int32,
  cols : Int32,
  vspan : Float,
) -> WPatch {
  let half = 3.1415927F
  watcher_lock(
    watcher_lock_spine(theta0, y0, ytip, flick, twist, radius, layer, drift),
    fn(t : Float) -> (Float, Float) {
      let square = t * t
      (
        radius *
        flat *
        (0.7F + 0.55F * s_sin(half * t)) *
        (1.0F - square * square).clamp(min=0.0F, max=1.0F).sqrt(),
        radius *
        (0.75F + 0.45F * (1.0F - t) * (1.0F - t)) *
        (1.0F - t * square).clamp(min=0.0F, max=1.0F).sqrt(),
      )
    },
    rows,
    cols,
    0.0F,
    vspan,
  )
}

///|
// where the coat's cloth runs, in turns of a ring. A ring's bearing 0 is +x
// and the front a quarter turn from it, and the coat is open 60 degrees either
// side of the front: it runs from one front edge round the back to the other.
// The lining, the lapels, the collar, the buttons and the stars all take their
// bearings from these two, so the opening can face only where they say. Until
// the fifth round the cloth ran 0.168 to 0.832, which is the same opening a
// quarter turn round: the coat was closed down the front and open down the
// left flank, and every picture read the white beside it as the dress
const W_COAT_FROM : Float = 0.417F

///|
const W_COAT_TO : Float = 1.083F

///|
// the coat's folds: nine soft ones, deepening from the waist to the hem, that
// take this share of the ring's width at their fullest. The cloth, the lining
// and the stars that lie on it all take them from here
const W_COAT_FOLDS : Int32 = 9

///|
const W_COAT_PLEAT : Float = 0.055F

///|
// the coat's rings, from the shoulder tops to the hem
fn watcher_coat_rings() -> Array[WRing] {
  [
    watcher_ring(1.284F, 0.104F, 0.07F),
    // the shoulder slopes away from the neck and the sleeve's cap covers its
    // end: a shelf here stood over the sleeve
    watcher_ring(1.262F, 0.13F, 0.09F),
    watcher_ring(1.222F, 0.16F, 0.106F),
    watcher_ring(1.14F, 0.152F, 0.113F),
    watcher_ring(1.04F, 0.14F, 0.104F),
    watcher_ring(0.98F, 0.134F, 0.1F),
    // wide enough over the hip that the skirt's pleats stay inside the coat,
    // in the troughs of the folds too
    WRing::{ y: 0.9F, x: 0.0F, z: 0.0F, rx: 0.17F, rz: 0.132F, fold: 0.15F, },
    WRing::{ y: 0.78F, x: 0.0F, z: 0.0F, rx: 0.216F, rz: 0.175F, fold: 0.4F, },
    WRing::{ y: 0.62F, x: 0.0F, z: 0.0F, rx: 0.288F, rz: 0.24F, fold: 0.7F, },
    WRing::{ y: 0.48F, x: 0.0F, z: 0.0F, rx: 0.314F, rz: 0.258F, fold: 0.9F, },
    WRing::{ y: 0.4F, x: 0.0F, z: 0.0F, rx: 0.328F, rz: 0.268F, fold: 1.0F, },
  ]
}

///|
// the coat's ring at a height
fn watcher_coat_at(y : Float) -> WRing {
  watcher_ring_at_height(watcher_coat_rings(), y)
}

///|
// the pleated skirt's rings, from the waist to below the knee: it opens as it
// falls and the pleats deepen toward the hem
fn watcher_skirt_rings() -> Array[WRing] {
  let skirt : Array[WRing] = []
  let flare = [
    (0.995F, 0.112F, 0.08F, 0.0F),
    (0.93F, 0.135F, 0.098F, 0.25F),
    (0.85F, 0.165F, 0.122F, 0.5F),
    (0.74F, 0.205F, 0.155F, 0.78F),
    (0.62F, 0.245F, 0.19F, 1.0F),
    (0.58F, 0.256F, 0.199F, 1.0F),
  ]
  for row in flare {
    skirt.push(WRing::{
      y: row.0,
      x: 0.0F,
      z: -0.004F,
      rx: row.1,
      rz: row.2,
      fold: row.3,
    })
  }
  skirt
}

///|
// how far forward the skirt's surface reaches at a height, over its pleats,
// anywhere between `x` - `half` and `x` + `half` of its middle line: what lies
// on the skirt has to sit outside this, or its pleats come through it. The
// rings are read by height, not by row: they are not evenly spaced
fn watcher_skirt_front(y : Float, x : Float, half : Float) -> Float {
  let ring = watcher_ring_at_height(watcher_skirt_rings(), y)
  let reach = ring.rx
  let depth = ring.rz
  let fold = ring.fold
  let at = fn(place : Float) -> Float {
    let wide = (place / reach).clamp(min=0.0F, max=0.9F)
    let wave = 1.0F + 0.11F * fold * s_cos(14.0F * (1.5707963F - wide))
    -0.004F +
    depth * wave * (1.0F - wide * wide).clamp(min=0.0F, max=1.0F).sqrt()
  }
  let mut front = at(x)
  for step in [-1.0F, -0.5F, 0.5F, 1.0F] {
    let here = at(x + half * step)
    if here > front {
      front = here
    }
  }
  front
}

///|
// a point of the coat's cloth, outside, at a bearing in radians and a height:
// the ring read by height and the folds over it. What is to lie on the coat is
// placed from here, never from radii of its own
fn watcher_coat_cloth(theta : Float, height : Float) -> Vec3F {
  let ring = watcher_coat_at(height)
  let wave = 1.0F +
    W_COAT_PLEAT * ring.fold * s_cos(Float::from_int(W_COAT_FOLDS) * theta)
  Vec3F::{
    x: ring.x + ring.rx * wave * s_cos(theta),
    y: height,
    z: ring.z + ring.rz * wave * s_sin(theta),
  }
}

///|
// a star embroidered on the coat, a point up and its middle raised 4 mm like
// `watcher_star`. Each of its points is read back onto the cloth, folds and
// all: a flat star laid across a fold stands off one side of it and sinks
// into the other
fn watcher_coat_star(theta : Float, height : Float, reach : Float) -> WPatch {
  let turns = 6.2831853F
  let step = 0.004F
  let along = fn(bearing : Float, at : Float) -> Vec3F {
    vector_sub(
      watcher_coat_cloth(bearing + step, at),
      watcher_coat_cloth(bearing - step, at),
    )
  }
  // how far a small turn of the bearing moves along the cloth, in metres a
  // radian, taken at the star's middle
  let scale = rig_length(along(theta, height)) / (2.0F * step)
  WPatch::{
    rows: 3,
    cols: 20,
    point: fn(a : Float, b : Float) -> Vec3F {
      let phi = turns * a
      let spike = reach * (0.64F + 0.36F * s_cos(5.0F * phi)) * b
      let bearing = theta + s_cos(phi) * spike / scale
      let at = height + s_sin(phi) * spike
      let here = watcher_coat_cloth(bearing, at)
      let slope = along(bearing, at)
      let out = vector_normalize(Vec3F::{ x: slope.z, y: 0.0F, z: -slope.x, })
      let lift = 0.0015F + 0.004F * (1.0F - b)
      Vec3F::{ x: here.x + out.x * lift, y: here.y, z: here.z + out.z * lift, }
    },
    away: fn(_a : Float, _b : Float) -> Vec3F {
      vector_scale(watcher_coat_cloth(theta, height), 0.8F)
    },
    uv: fn(a : Float, b : Float) -> (Float, Float) {
      watcher_uv(w_rect_skin(), a, b)
    },
    tag: W_TAG_BODY,
  }
}

///|
// the lapel down one front edge of the coat: a panel lying on the coat that is
// widest where it leaves the collar and runs out toward the chest. `edge` is
// the bearing of that front edge in turns and `sign` says which way the coat
// lies from it
fn watcher_lapel(edge : Float, sign : Float, rect : WRect) -> WPatch {
  let turns = 6.2831853F
  WPatch::{
    rows: 6,
    cols: 5,
    point: fn(a : Float, b : Float) -> Vec3F {
      let y = 1.266F - 0.185F * b
      let span = 0.06F * (1.0F - b) * (1.0F - b)
      let theta = turns * (edge + sign * span * a)
      let ring = watcher_coat_at(y)
      Vec3F::{
        x: ring.x + (ring.rx + 0.006F) * s_cos(theta),
        y,
        z: ring.z + (ring.rz + 0.006F) * s_sin(theta),
      }
    },
    away: fn(_a : Float, b : Float) -> Vec3F {
      let ring = watcher_coat_at(1.266F - 0.185F * b)
      Vec3F::{ x: ring.x, y: ring.y, z: ring.z, }
    },
    uv: fn(a : Float, b : Float) -> (Float, Float) { watcher_uv(rect, a, b) },
    tag: W_TAG_BODY,
  }
}

///|
// a bow: two flattened loops, a knot and two short ends, lying on the dress
fn watcher_bow(centre : Vec3F) -> Array[WPatch] {
  let parts : Array[WPatch] = []
  let sash = w_rect_sash()
  for side in [1.0F, -1.0F] {
    parts.push(
      watcher_ball(
        Vec3F::{
          x: centre.x + side * 0.016F,
          y: centre.y + 0.002F,
          z: centre.z,
        },
        Vec3F::{ x: 0.015F, y: 0.008F, z: 0.0045F, },
        4,
        10,
        sash,
        W_TAG_BODY,
      ),
    )
    // an end of the ribbon, falling a little away from the knot and following
    // the dress, which leans forward as it goes down
    let ends : Array[WRing] = []
    for
      row in [
        (0.0F, 0.005F, 0.0024F),
        (0.02F, 0.008F, 0.002F),
        (0.042F, 0.011F, 0.0014F),
      ] {
      ends.push(WRing::{
        y: centre.y - 0.004F - row.0,
        x: centre.x + side * (0.003F + row.1),
        z: centre.z + row.0 * 0.26F,
        rx: row.2 * 2.4F,
        rz: row.2,
        fold: 0.0F,
      })
    }
    parts.push(watcher_stack(ends, 0.0F, 1.0F, 0, 0.0F, 8, sash, W_TAG_BODY))
  }
  parts.push(
    watcher_ball(
      Vec3F::{ x: centre.x, y: centre.y, z: centre.z + 0.0025F, },
      Vec3F::{ x: 0.006F, y: 0.0065F, z: 0.0055F, },
      4,
      10,
      sash,
      W_TAG_BODY,
    ),
  )
  parts
}

///|
// a leg's silhouettes, read off the style's reference: at a height, how far it
// reaches to the side and how far front and back, and where its axis stands.
// The thigh is fullest high up, the knee is the narrowest between thigh and
// calf, the calf swells a third of the way down the shin and the ankle is
// narrow. The axis runs a little forward at the knee and back under the calf.
// The heights are the leg's own in the figure's frame: the knee at 0.455, the
// calf at 0.35, the ankle at 0.085
fn watcher_leg_tables() -> (
  Array[(Float, Float)],
  Array[(Float, Float)],
  Array[(Float, Float)],
) {
  (
    [
      (0.9F, 0.074F),
      (0.8F, 0.07F),
      (0.7F, 0.064F),
      (0.62F, 0.058F),
      (0.54F, 0.053F),
      (0.48F, 0.049F),
      (0.455F, 0.046F),
      (0.42F, 0.045F),
      (0.38F, 0.045F),
      (0.33F, 0.042F),
      (0.28F, 0.037F),
      (0.22F, 0.032F),
      (0.16F, 0.028F),
      (0.1F, 0.0255F),
      (0.04F, 0.024F),
      (0.0F, 0.0235F),
    ],
    [
      (0.9F, 0.076F),
      (0.8F, 0.074F),
      (0.7F, 0.07F),
      (0.62F, 0.064F),
      (0.54F, 0.058F),
      (0.48F, 0.052F),
      (0.455F, 0.049F),
      (0.42F, 0.049F),
      (0.38F, 0.052F),
      (0.33F, 0.05F),
      (0.28F, 0.043F),
      (0.22F, 0.036F),
      (0.16F, 0.03F),
      (0.1F, 0.027F),
      (0.04F, 0.026F),
      (0.0F, 0.0255F),
    ],
    [
      (0.9F, 0.0F),
      (0.62F, 0.0F),
      (0.48F, 0.004F),
      (0.42F, 0.0F),
      (0.36F, -0.008F),
      (0.28F, -0.008F),
      (0.16F, -0.004F),
      (0.04F, -0.004F),
    ],
  )
}

///|
// a point of a leg at a bearing and a height: the ring the silhouettes give,
// then the knee, the calf and the ankle raised and sunk into it stroke by
// stroke. `side` is +1 for the left leg and -1 for the right. `offset`
// thickens the ring all round: a stocking over the leg is the same surface a
// little outside it
fn watcher_leg_point(
  side : Float,
  theta : Float,
  y : Float,
  offset : Float,
) -> Vec3F {
  let (wide, deep, axis) = watcher_leg_tables()
  let reach = sculpt_curve(wide, y) + offset
  let depth = sculpt_curve(deep, y) + offset
  let foot = side * 0.075F
  let mut point = Vec3F::{
    x: foot + reach * s_cos(theta),
    y,
    z: sculpt_curve(axis, y) + depth * s_sin(theta),
  }
  // the knee cap, forward and a little up, and the two condyles either side
  point = sculpt_move(
    point,
    Vec3F::{ x: foot, y: 0.452F, z: 0.046F, },
    0.034F,
    Vec3F::{ x: 0.0F, y: 0.006F, z: 0.007F, },
  )
  for way in [1.0F, -1.0F] {
    point = sculpt_move(
      point,
      Vec3F::{ x: foot + way * 0.044F, y: 0.468F, z: 0.0F, },
      0.022F,
      Vec3F::{ x: way * 0.004F, y: 0.0F, z: 0.0F, },
    )
  }
  // the hollow behind the knee, the calf swelling back and inward, the ridge
  // of the shin and the two ankle bones
  point = sculpt_move(
    point,
    Vec3F::{ x: foot, y: 0.445F, z: -0.044F, },
    0.03F,
    Vec3F::{ x: 0.0F, y: 0.0F, z: 0.005F, },
  )
  point = sculpt_move(
    point,
    Vec3F::{ x: foot - side * 0.006F, y: 0.345F, z: -0.05F, },
    0.05F,
    Vec3F::{ x: -side * 0.003F, y: 0.003F, z: -0.01F, },
  )
  point = sculpt_move(point, Vec3F::{ x: foot, y: 0.26F, z: 0.03F, }, 0.03F, Vec3F::{
    x: 0.0F,
    y: 0.0F,
    z: 0.003F,
  })
  point = sculpt_move(
    point,
    Vec3F::{ x: foot - side * 0.021F, y: 0.085F, z: -0.004F, },
    0.015F,
    Vec3F::{ x: -side * 0.0060F, y: 0.0F, z: 0.0F, },
  )
  point = sculpt_move(
    point,
    Vec3F::{ x: foot + side * 0.021F, y: 0.075F, z: -0.004F, },
    0.015F,
    Vec3F::{ x: side * 0.0045F, y: 0.0F, z: 0.0F, },
  )
  // two creases over the knee cap and the tendon behind the ankle
  point = sculpt_move(point, Vec3F::{ x: foot, y: 0.48F, z: 0.043F, }, 0.02F, Vec3F::{
    x: 0.0F,
    y: 0.0F,
    z: -0.0018F,
  })
  point = sculpt_move(
    point,
    Vec3F::{ x: foot, y: 0.473F, z: 0.047F, },
    0.013F,
    Vec3F::{ x: 0.0F, y: 0.0F, z: -0.0022F, },
  )
  point = sculpt_move(point, Vec3F::{ x: foot, y: 0.12F, z: -0.03F, }, 0.014F, Vec3F::{
    x: 0.0F,
    y: 0.0F,
    z: -0.0020F,
  })
  // the thigh is full toward the other leg
  point = sculpt_move(
    point,
    Vec3F::{ x: foot - side * 0.02F, y: 0.64F, z: 0.0F, },
    0.06F,
    Vec3F::{ x: -side * 0.003F, y: 0.0F, z: 0.003F, },
  )
  point
}

///|
// a leg's surface between the first and the last of `heights`: `b` runs down
// them, so the rows crowd where the heights do, round the knee
fn watcher_leg_patch(
  side : Float,
  heights : Array[Float],
  offset : Float,
  cols : Int32,
  rect : WRect,
  tag : Int32,
) -> WPatch {
  let last = heights.length() - 1
  let height = fn(b : Float) -> Float {
    let scaled = b.clamp(min=0.0F, max=1.0F) * Float::from_int(last)
    let index = scaled.to_int().clamp(min=0, max=last - 1)
    let share = scaled - Float::from_int(index)
    heights[index] + (heights[index + 1] - heights[index]) * share
  }
  WPatch::{
    rows: last,
    cols,
    point: fn(a : Float, b : Float) -> Vec3F {
      watcher_leg_point(side, 6.2831853F * a, height(b), offset)
    },
    away: fn(_a : Float, b : Float) -> Vec3F {
      Vec3F::{ x: side * 0.075F, y: height(b), z: 0.0F, }
    },
    uv: fn(a : Float, b : Float) -> (Float, Float) { watcher_uv(rect, a, b) },
    tag,
  }
}

///|
// the legs, bare from the hip to the ankle: the sandals are 3D gold over the
// feet and a sole under them, in the body and gold parts
fn watcher_leg_parts() -> Array[WPatch] {
  let parts : Array[WPatch] = []
  let skin = [
    0.9F, 0.82F, 0.74F, 0.66F, 0.59F, 0.535F, 0.5F, 0.472F, 0.448F, 0.424F, 0.4F,
    0.375F, 0.35F, 0.325F, 0.3F, 0.265F, 0.23F, 0.19F, 0.15F, 0.11F, 0.07F, 0.03F,
  ]
  for side in [1.0F, -1.0F] {
    let tag = if side > 0.0F { W_TAG_LEG_L } else { W_TAG_LEG_R }
    parts.push(watcher_leg_patch(side, skin, 0.0F, 20, w_rect_skin(), tag))
  }
  parts
}

///|
// a line through points with its corners cut: every corner inside the line
// becomes two points, `cut` of the way along the segments either side of it,
// so a tube round the line bends at a joint instead of kinking there
fn watcher_round_line(points : Array[Vec3F], cut : Float) -> Array[Vec3F] {
  let line : Array[Vec3F] = [points[0]]
  let last = points.length() - 1
  for index in 1..<last {
    let before = points[index - 1]
    let corner = points[index]
    let after = points[index + 1]
    line.push(vector_add(corner, vector_scale(vector_sub(before, corner), cut)))
    line.push(vector_add(corner, vector_scale(vector_sub(after, corner), cut)))
  }
  line.push(points[points.length() - 1])
  line
}

///|
// the point `share` of the way along a line, by distance
fn watcher_on_line(line : Array[Vec3F], share : Float) -> Vec3F {
  let lengths : Array[Float] = [0.0F]
  let mut total = 0.0F
  for index in 1..<line.length() {
    total += rig_length(vector_sub(line[index], line[index - 1]))
    lengths.push(total)
  }
  let want = share.clamp(min=0.0F, max=1.0F) * total
  let mut index = 1
  while index < line.length() - 1 && lengths[index] < want {
    index += 1
  }
  let span = lengths[index] - lengths[index - 1]
  let part = if span > 0.0F { (want - lengths[index - 1]) / span } else { 0.0F }
  vector_add(
    vector_scale(line[index - 1], 1.0F - part),
    vector_scale(line[index], part),
  )
}

///|
// a finger's or a thumb's radius along its length: a little thinner toward the
// tip, swollen at its two joints (at `first` and `second` of its length) and
// rounded over its last tenth. It never quite closes, so the ring at the tip
// still has a normal
fn watcher_finger_shape(
  thick : Float,
  first : Float,
  second : Float,
) -> (Float) -> Float {
  let shape = fn(t : Float) -> Float {
    let taper = thick * (1.0F - 0.2F * t)
    let near = s_clamp01(1.0F - s_abs(t - first) / 0.12F)
    let far = s_clamp01(1.0F - s_abs(t - second) / 0.1F)
    let swell = 1.0F +
      0.08F * s_sin(1.5707963F * near) +
      0.06F * s_sin(1.5707963F * far)
    let crease = 1.0F -
      0.07F * s_clamp01(1.0F - s_abs(t - first) / 0.035F) -
      0.06F * s_clamp01(1.0F - s_abs(t - second) / 0.03F)
    let turn = ((t - 0.9F) / 0.1F).clamp(min=0.0F, max=1.0F)
    let round = (1.0F - turn * turn).clamp(min=0.0F, max=1.0F).sqrt()
    taper * swell * crease * (0.08F + 0.92F * round)
  }
  shape
}

///|
// a digit: a tube of round cross-section round a line, `shape` giving its
// radius along its length. `across` is a direction the line never runs along,
// which keeps its ring from turning round it
fn watcher_digit(
  line : Array[Vec3F],
  shape : (Float) -> Float,
  across : Vec3F,
  rect : WRect,
  tag : Int32,
) -> WPatch {
  let spine = fn(b : Float) -> Vec3F {
    watcher_on_line(line, sculpt_rows(b.clamp(min=0.0F, max=1.0F)))
  }
  let step = 0.004F
  WPatch::{
    rows: 12,
    cols: 10,
    point: fn(a : Float, b : Float) -> Vec3F {
      let here = spine(b)
      let along = vector_normalize(vector_sub(spine(b + step), spine(b - step)))
      let side = vector_normalize(
        vector_sub(across, vector_scale(along, s_dot(along, across))),
      )
      let up = vector_normalize(vector_cross(along, side))
      let radius = shape(b.clamp(min=0.0F, max=1.0F))
      let phi = 6.2831853F * a
      let thin = s_cos(phi) * radius
      let thick = s_sin(phi) * radius
      Vec3F::{
        x: here.x + side.x * thin + up.x * thick,
        y: here.y + side.y * thin + up.y * thick,
        z: here.z + side.z * thin + up.z * thick,
      }
    },
    away: fn(_a : Float, b : Float) -> Vec3F { spine(b) },
    uv: fn(a : Float, b : Float) -> (Float, Float) { watcher_uv(rect, a, b) },
    tag,
  }
}

///|
// The hands, a mesh of their own: each a flat palm with four fingers and a
// thumb. In the rest pose the palm faces the thigh and the fingers hang,
// curled a little toward it, the thumb toward the front. The left hand points:
// its index finger lies straight along the forearm and the other three are
// closed, so that the raised hand names a star. The right hand hangs with a
// little more of a curl, as one holding the lantern's ring would
fn watcher_hand_parts() -> Array[WPatch] {
  let parts : Array[WPatch] = []
  let skin = w_rect_skin()
  let across = Vec3F::{ x: 0.0F, y: 0.0F, z: 1.0F, }
  for side in [1.0F, -1.0F] {
    let tag = if side > 0.0F { W_TAG_HAND_L } else { W_TAG_HAND_R }
    let wrist = Vec3F::{ x: side * 0.23F, y: 0.845F, z: 0.046F, }
    let middle = wrist.x - side * 0.002F
    // the palm: flat, wider than the wrist, rounded along the line of the
    // knuckles
    let palm : Array[WRing] = []
    for
      row in [
        (0.845F, 0.0125F, 0.019F),
        (0.835F, 0.0135F, 0.0235F),
        (0.818F, 0.014F, 0.027F),
        (0.8F, 0.0135F, 0.028F),
        (0.79F, 0.0125F, 0.0275F),
        (0.783F, 0.0105F, 0.026F),
        (0.778F, 0.007F, 0.021F),
        (0.774F, 0.0035F, 0.013F),
        (0.772F, 0.0012F, 0.005F),
      ] {
      palm.push(WRing::{
        y: row.0,
        x: middle,
        z: wrist.z,
        rx: row.1,
        rz: row.2,
        fold: 0.0F,
      })
    }
    let flat = watcher_stack(palm, 0.0F, 1.0F, 0, 0.0F, 20, skin, tag)
    parts.push(WPatch::{
      rows: flat.rows,
      cols: flat.cols,
      point: fn(a : Float, b : Float) -> Vec3F {
        let mut point = (flat.point)(a, b)
        // the pad of the thumb, on its side of the palm and toward the front,
        // and the knuckles on the back of the hand
        point = sculpt_move(
          point,
          Vec3F::{ x: middle - side * 0.009F, y: 0.822F, z: wrist.z + 0.017F, },
          0.022F,
          Vec3F::{ x: -side * 0.0045F, y: 0.0F, z: 0.0035F, },
        )
        for knuckle in 0..<4 {
          point = sculpt_move(
            point,
            Vec3F::{
              x: middle + side * 0.012F,
              y: 0.79F,
              z: wrist.z + (Float::from_int(knuckle) - 1.5F) * 0.0148F,
            },
            0.013F,
            Vec3F::{ x: side * 0.0030F, y: 0.0F, z: 0.0F, },
          )
          if knuckle < 3 {
            point = sculpt_move(
              point,
              Vec3F::{
                x: middle + side * 0.012F,
                y: 0.788F,
                z: wrist.z + (Float::from_int(knuckle) - 1.0F) * 0.0148F,
              },
              0.007F,
              Vec3F::{ x: -side * 0.0012F, y: 0.0F, z: 0.0F, },
            )
          }
        }
        point
      },
      away: flat.away,
      uv: flat.uv,
      tag,
    })
    // four fingers from the line of the knuckles, each of three lengths
    // (46, 31 and 23 hundredths of it) bent toward the palm by its own three
    // angles, in radians
    for finger in 0..<4 {
      let reach = [0.06F, 0.066F, 0.061F, 0.049F][finger]
      let thick = [0.0066F, 0.0068F, 0.0064F, 0.0055F][finger]
      let angles = if side > 0.0F && finger == 0 {
        (0.02F, 0.03F, 0.03F)
      } else if side > 0.0F {
        (0.7F, 1.05F, 0.9F)
      } else {
        (0.30F, 0.44F, 0.34F)
      }
      let (first, second, third) = angles
      let root = Vec3F::{
        x: middle,
        y: 0.794F,
        z: wrist.z + (Float::from_int(finger) - 1.5F) * 0.0148F,
      }
      // a bend turns the finger toward the palm, which faces the thigh
      let turn = fn(theta : Float) -> Vec3F {
        Vec3F::{ x: -side * s_sin(theta), y: -s_cos(theta), z: 0.0F, }
      }
      let joints : Array[Vec3F] = [root]
      let mut theta = 0.0F
      for piece in [(0.46F, first), (0.31F, second), (0.23F, third)] {
        theta += piece.1
        let from = joints[joints.length() - 1]
        let fan = Vec3F::{
          x: 0.0F,
          y: 0.0F,
          z: (Float::from_int(finger) - 1.5F) * 0.0016F,
        }
        joints.push(
          vector_add(
            vector_add(from, vector_scale(turn(theta), reach * piece.0)),
            fan,
          ),
        )
      }
      // the root lies 4 mm inside the palm
      let whole = 0.004F + reach
      parts.push(
        watcher_digit(
          watcher_round_line(joints, 0.2F),
          watcher_finger_shape(
            thick,
            (0.004F + reach * 0.46F) / whole,
            (0.004F + reach * 0.77F) / whole,
          ),
          across,
          skin,
          tag,
        ),
      )
      // the nail: a thin pale plate on the back of the last joint
      let tip = joints[joints.length() - 1]
      parts.push(
        watcher_ball(
          Vec3F::{ x: tip.x + side * 0.0048F, y: tip.y + 0.002F, z: tip.z, },
          Vec3F::{ x: 0.0012F, y: 0.0032F, z: 0.0030F, },
          4,
          8,
          w_rect_top(),
          tag,
        ),
      )
    }
    // the thumb: out of the pad of the palm toward the front, then down and a
    // little toward the palm
    let thumb : Array[Vec3F] = [
      Vec3F::{ x: middle - side * 0.004F, y: 0.824F, z: wrist.z + 0.018F, },
      Vec3F::{ x: middle - side * 0.007F, y: 0.812F, z: wrist.z + 0.04F, },
      Vec3F::{ x: middle - side * 0.013F, y: 0.798F, z: wrist.z + 0.052F, },
      Vec3F::{ x: middle - side * 0.02F, y: 0.786F, z: wrist.z + 0.054F, },
    ]
    parts.push(
      watcher_digit(
        watcher_round_line(thumb, 0.22F),
        watcher_finger_shape(0.0082F, 0.42F, 0.72F),
        across,
        skin,
        tag,
      ),
    )
  }
  parts
}

///|
// a five-pointed star lying on a surface: `centre` on the surface, `out` the
// surface's own direction, `reach` the length of a point
fn watcher_star(
  centre : Vec3F,
  out : Vec3F,
  reach : Float,
  rect : WRect,
  tag : Int32,
) -> WPatch {
  let normal = vector_normalize(out)
  let across = vector_normalize(vector_cross(s_v(0.0F, 1.0F, 0.0F), normal))
  let along = vector_normalize(vector_cross(normal, across))
  WPatch::{
    rows: 3,
    cols: 20,
    point: fn(a : Float, b : Float) -> Vec3F {
      let phi = 6.2831853F * a
      let spike = reach * (0.64F + 0.36F * s_cos(5.0F * phi)) * b
      let lift = 0.004F * (1.0F - b)
      Vec3F::{
        x: centre.x +
        (across.x * s_cos(phi) + along.x * s_sin(phi)) * spike +
        normal.x * lift,
        y: centre.y +
        (across.y * s_cos(phi) + along.y * s_sin(phi)) * spike +
        normal.y * lift,
        z: centre.z +
        (across.z * s_cos(phi) + along.z * s_sin(phi)) * spike +
        normal.z * lift,
      }
    },
    away: fn(_a : Float, _b : Float) -> Vec3F {
      vector_add(centre, vector_scale(normal, -0.01F))
    },
    uv: fn(a : Float, b : Float) -> (Float, Float) { watcher_uv(rect, a, b) },
    tag,
  }
}

///|
// the sleeve's radius at a height
fn watcher_sleeve_at(y : Float) -> Float {
  let steps : Array[(Float, Float)] = [
    (1.208F, 0.065F),
    (1.19F, 0.07F),
    (1.145F, 0.062F),
    (1.08F, 0.056F),
    (1.035F, 0.055F),
    (0.985F, 0.058F),
    (0.94F, 0.07F),
    (0.9F, 0.084F),
    (0.878F, 0.089F),
  ]
  let mut radius = steps[0].1
  for index in 1..<steps.length() {
    let (high, above) = steps[index - 1]
    let (low, below) = steps[index]
    if y <= high && y >= low {
      radius = above + (below - above) * (high - y) / (high - low)
      break
    }
    radius = below
  }
  radius
}

///|
// where the star pin sits on the hair over the left temple
fn watcher_star_seat() -> Vec3F {
  watcher_on_head(6.2831853F * 0.31F, 1.548F, 0.03F)
}

///|
// The skeleton's rest pose, a joint a slot: the figure faces +z, its feet on
// y 0, 1.6 tall
fn watcher_rest() -> Array[Vec3F] {
  let rest = fn(x : Float, y : Float, z : Float) -> Vec3F { s_v(x, y, z) }
  [
    rest(0.0F, 0.0F, 0.0F),
    rest(0.0F, 0.9F, 0.0F),
    rest(0.0F, 1.0F, 0.0F),
    rest(0.0F, 1.13F, 0.0F),
    rest(0.0F, 1.3F, 0.0F),
    rest(0.0F, 1.385F, 0.0F),
    rest(0.15F, 1.265F, 0.0F),
    rest(0.194F, 1.035F, 0.025F),
    rest(0.23F, 0.845F, 0.046F),
    rest(-0.15F, 1.265F, 0.0F),
    rest(-0.194F, 1.035F, 0.025F),
    rest(-0.23F, 0.845F, 0.046F),
    rest(0.073F, 0.86F, 0.0F),
    rest(0.074F, 0.46F, 0.0F),
    rest(0.076F, 0.075F, -0.005F),
    rest(-0.073F, 0.86F, 0.0F),
    rest(-0.074F, 0.46F, 0.0F),
    rest(-0.076F, 0.075F, -0.005F),
    rest(0.0F, 0.8F, 0.09F),
    rest(-0.09F, 0.8F, -0.07F),
    rest(0.09F, 0.8F, -0.07F),
    rest(0.0F, 1.5F, -0.09F),
    rest(-0.08F, 1.48F, -0.05F),
    rest(0.08F, 1.48F, -0.05F),
    rest(0.0F, 1.26F, -0.12F),
  ]
}

///|
fn watcher_parent(slot : Int32) -> Int32 {
  let chain = [
    0, 0, 1, 2, 3, 4, 3, 6, 7, 3, 9, 10, 1, 12, 13, 1, 15, 16, 1, 1, 1, 5, 5, 5,
    21,
  ]
  chain[slot]
}

///|
fn watcher_label(slot : Int32) -> String {
  let names = [
    "守望者", "骨盆", "腰", "胸", "颈", "头", "左肩", "左肘", "左手",
    "右肩", "右肘", "右手", "左髋", "左膝", "左踝", "右髋", "右膝",
    "右踝", "裙前", "裙左", "裙右", "后发", "左发", "右发", "发梢",
  ]
  names[slot]
}

///|
// the two bones a place on a chain of joints takes: the joint below and the
// joint above, blended across `soft` either side of each
fn watcher_chain(
  value : Float,
  joints : Array[(Float, Int32)],
  soft : Float,
) -> (Int32, Float, Int32, Float) {
  let count = joints.length()
  let low = joints[0]
  let high = joints[count - 1]
  if value <= low.0 {
    return (low.1, 1.0F, low.1, 0.0F)
  }
  if value >= high.0 {
    return (high.1, 1.0F, high.1, 0.0F)
  }
  for index in 1..<count {
    let joint = joints[index]
    let before = joints[index - 1]
    if value < joint.0 - soft {
      return (before.1, 1.0F, before.1, 0.0F)
    }
    if value <= joint.0 + soft {
      let share = (value - (joint.0 - soft)) / (2.0F * soft)
      return (joint.1, share, before.1, 1.0F - share)
    }
  }
  (high.1, 1.0F, high.1, 0.0F)
}

///|
// every vertex's bones and shares, from where the rest pose puts it: the
// body up its spine, a limb along it, the skirt between the pelvis and the
// bone of its own quarter, the hair from the head down its length
fn watcher_bind(skin : RigSkin, tag : Int32, point : Vec3F) -> Unit {
  let mut first = W_STILL
  let mut second = W_STILL
  let mut third = W_STILL
  let mut w1 = 1.0F
  let mut w2 = 0.0F
  let mut w3 = 0.0F
  if tag == W_TAG_BODY {
    let (a, sa, b, sb) = watcher_chain(
      point.y,
      [(0.9F, W_PELVIS), (1.0F, W_SPINE), (1.13F, W_CHEST)],
      0.05F,
    )
    first = a
    second = b
    w1 = sa
    w2 = sb
  } else if tag == W_TAG_NECK {
    let (a, sa, b, sb) = watcher_chain(
      point.y,
      [(1.2F, W_CHEST), (1.345F, W_HEAD)],
      0.035F,
    )
    first = a
    second = b
    w1 = sa
    w2 = sb
  } else if tag == W_TAG_ARM_L || tag == W_TAG_ARM_R {
    let hand = if tag == W_TAG_ARM_L { W_HAND_L } else { W_HAND_R }
    let elbow = if tag == W_TAG_ARM_L { W_ELBOW_L } else { W_ELBOW_R }
    let shoulder = if tag == W_TAG_ARM_L { W_SHOULDER_L } else { W_SHOULDER_R }
    let (a, sa, b, sb) = watcher_chain(
      point.y,
      [(0.845F, hand), (1.035F, elbow), (1.238F, shoulder)],
      0.045F,
    )
    first = a
    second = b
    w1 = sa
    w2 = sb
  } else if tag == W_TAG_HAND_L {
    first = W_HAND_L
  } else if tag == W_TAG_HAND_R {
    first = W_HAND_R
  } else if tag == W_TAG_LEG_L || tag == W_TAG_LEG_R {
    let ankle = if tag == W_TAG_LEG_L { W_ANKLE_L } else { W_ANKLE_R }
    let knee = if tag == W_TAG_LEG_L { W_KNEE_L } else { W_KNEE_R }
    let hip = if tag == W_TAG_LEG_L { W_HIP_L } else { W_HIP_R }
    let (a, sa, b, sb) = watcher_chain(
      point.y,
      [(0.075F, ankle), (0.46F, knee), (0.86F, hip)],
      0.055F,
    )
    first = a
    second = b
    w1 = sa
    w2 = sb
  } else if tag == W_TAG_FOOT_L {
    first = W_ANKLE_L
  } else if tag == W_TAG_FOOT_R {
    first = W_ANKLE_R
  } else if tag == W_TAG_SKIRT {
    // the waist goes with the pelvis, the hem with the bone of its quarter
    let hang = s_clamp01((0.995F - point.y) / 0.415F)
    let reach = s_smooth(hang)
    let front = s_clamp01(point.z / 0.2F)
    let side = s_abs(point.x) / 0.25F
    let share = reach * front * (1.0F - side * 0.5F)
    first = W_PELVIS
    w1 = 1.0F - reach
    if point.x >= 0.0F {
      second = W_SKIRT_F
      third = W_SKIRT_R
      w2 = share
      w3 = reach - share
    } else {
      second = W_SKIRT_F
      third = W_SKIRT_L
      w2 = share
      w3 = reach - share
    }
  } else if tag == W_TAG_HAIR {
    let (a, sa, b, sb) = watcher_chain(
      point.y,
      [(1.2F, W_HAIR_END), (1.44F, W_HAIR), (1.5F, W_HEAD)],
      0.045F,
    )
    first = a
    second = b
    w1 = sa
    w2 = sb
  } else {
    first = W_HEAD
  }
  skin.indices.push(first)
  skin.indices.push(second)
  skin.indices.push(third)
  skin.indices.push(W_STILL)
  skin.weights.push(w1)
  skin.weights.push(w2)
  skin.weights.push(w3)
  skin.weights.push(0.0F)
}

///|
// Builds a mesh from its patches in two passes, one to count and one to fill,
// and fills the skin on the way. The mesh cache is the page's, keyed by name
fn watcher_mesh(
  state : AppState,
  patches : Array[WPatch],
  skin : RigSkin,
) -> Int32 {
  let counting = s_sink_new(16384 * 8, true)
  let none = fn(_point : Vec3F, _tag : Int32) -> Unit {  }
  for patch in patches {
    watcher_write(counting, patch, none)
  }
  let data = js_f32_array_new(counting.cursor)
  let sink = MeshSink::{ data, cursor: 0, indices: [], indexed: false, }
  for patch in patches {
    watcher_write(sink, patch, fn(point : Vec3F, tag : Int32) -> Unit {
      watcher_bind(skin, tag, point)
    })
  }
  js_int(
    call_engine(state, "uploadMesh", [
      to_js(data),
      to_js(js_array_from(counting.indices)),
    ]),
    "id",
  )
}

///|
// the body and its clothes, everything under the hair: the dress, the skin,
// the sleeves, the coat, the skirt, the boots
fn watcher_body_parts() -> Array[WPatch] {
  let parts : Array[WPatch] = []
  let top = w_rect_top()
  let skin = w_rect_skin()
  let boot = w_rect_boot()
  let stack = fn(
    rings : Array[WRing],
    from : Float,
    to : Float,
    folds : Int32,
    pleat : Float,
    cols : Int32,
    rect : WRect,
    tag : Int32,
  ) -> Unit {
    parts.push(watcher_stack(rings, from, to, folds, pleat, cols, rect, tag))
  }
  // the neck, into the head and down into the dress
  stack(
    [
      watcher_ring(1.27F, 0.036F, 0.034F),
      watcher_ring(1.3F, 0.032F, 0.031F),
      watcher_ring(1.345F, 0.03F, 0.03F),
      watcher_ring(1.39F, 0.033F, 0.034F),
    ],
    0.0F,
    1.0F,
    0,
    0.0F,
    20,
    skin,
    W_TAG_NECK,
  )
  // the dress from the hips to the neckline
  let dress : Array[WRing] = []
  for
    ring in [
      watcher_ring(0.8F, 0.112F, 0.08F),
      watcher_ring(0.9F, 0.128F, 0.088F),
      watcher_ring(0.98F, 0.107F, 0.075F),
      watcher_ring(1.06F, 0.117F, 0.083F),
      watcher_ring(1.12F, 0.13F, 0.094F),
      watcher_ring(1.19F, 0.127F, 0.09F),
      watcher_ring(1.245F, 0.118F, 0.08F),
      watcher_ring(1.275F, 0.1F, 0.068F),
      watcher_ring(1.29F, 0.04F, 0.038F),
    ] {
    dress.push(WRing::{
      y: ring.y,
      x: ring.x,
      z: ring.z,
      rx: ring.rx,
      rz: ring.rz,
      fold: 0.6F,
    })
  }
  stack(dress, 0.0F, 1.0F, 6, 0.025F, 40, top, W_TAG_BODY)
  // the belt over the waist of the dress
  stack(
    [
      watcher_ring(0.972F, 0.114F, 0.082F),
      watcher_ring(0.995F, 0.117F, 0.084F),
      watcher_ring(1.018F, 0.113F, 0.081F),
    ],
    0.0F,
    1.0F,
    0,
    0.0F,
    40,
    w_rect_sash(),
    W_TAG_BODY,
  )
  // two ends of the sash hang from the belt down over the front of the skirt,
  // on the outside of its pleats
  for sign in [1.0F, -1.0F] {
    let ends : Array[WRing] = []
    for
      row in [
        (0.975F, 0.022F, 0.012F),
        (0.93F, 0.03F, 0.013F),
        (0.85F, 0.04F, 0.014F),
        (0.78F, 0.048F, 0.014F),
        (0.74F, 0.052F, 0.008F),
      ] {
      ends.push(WRing::{
        y: row.0,
        x: sign * row.1,
        z: watcher_skirt_front(row.0, row.1, row.2) + 0.0045F,
        rx: row.2,
        rz: 0.0035F,
        fold: 0.0F,
      })
    }
    parts.push(
      watcher_stack(ends, 0.0F, 1.0F, 0, 0.0F, 12, w_rect_sash(), W_TAG_SKIRT),
    )
  }
  // the pleated skirt, from the waist to below the knee
  stack(
    watcher_skirt_rings(),
    0.0F,
    1.0F,
    14,
    0.11F,
    112,
    w_rect_skirt(),
    W_TAG_SKIRT,
  )
  // the lining, seen through the open front and when the coat swings: the
  // same rings a little inside, facing in, in the dark of the hair's root
  let lining : Array[WRing] = []
  for ring in watcher_coat_rings() {
    lining.push(WRing::{
      y: ring.y - 0.004F,
      x: 0.0F,
      z: 0.0F,
      rx: ring.rx - 0.005F,
      rz: ring.rz - 0.005F,
      fold: ring.fold,
    })
  }
  let dark = watcher_rect(0, 390, 112, 8)
  parts.push(
    watcher_turned(
      watcher_stack(
        lining,
        W_COAT_FROM,
        W_COAT_TO,
        W_COAT_FOLDS,
        W_COAT_PLEAT,
        96,
        dark,
        W_TAG_BODY,
      ),
    ),
  )
  // a lapel down each front edge, dark like the lining
  parts.push(watcher_lapel(W_COAT_FROM, 1.0F, dark))
  parts.push(watcher_lapel(W_COAT_TO, -1.0F, dark))
  // a white binding where the dress meets the neck
  parts.push(
    watcher_torus(
      Vec3F::{ x: 0.0F, y: 1.289F, z: 0.0F, },
      Vec3F::{ x: 0.044F, y: 0.0F, z: 0.042F, },
      0.0075F,
      0.0F,
      1.0F,
      false,
      5,
      24,
      top,
      W_TAG_BODY,
    ),
  )
  // a bow on the dress under the collar
  for patch in watcher_bow(Vec3F::{ x: 0.0F, y: 1.262F, z: 0.078F, }) {
    parts.push(patch)
  }
  // an arm a side: the shoulder, the arm itself, the wide sleeve and the hand
  for side in [1.0F, -1.0F] {
    let tag = if side > 0.0F { W_TAG_ARM_L } else { W_TAG_ARM_R }
    let at = fn(y : Float, half : Float, depth : Float) -> WRing {
      WRing::{
        y,
        x: side * (0.15F + (1.265F - y) * 0.19F),
        z: (1.265F - y) * 0.11F,
        rx: half,
        rz: depth,
        fold: 0.0F,
      }
    }
    let arm : Array[WRing] = []
    for
      row in [
        (1.236F, 0.034F, 0.034F),
        (1.2F, 0.04F, 0.04F),
        (1.1F, 0.038F, 0.038F),
        (1.035F, 0.035F, 0.035F),
        (0.95F, 0.032F, 0.03F),
        (0.88F, 0.028F, 0.025F),
        (0.842F, 0.025F, 0.021F),
      ] {
      arm.push(at(row.0, row.1, row.2))
    }
    parts.push(watcher_stack(arm, 0.0F, 1.0F, 0, 0.0F, 20, skin, tag))
    let lining : Array[WRing] = []
    for
      row in [
        (0.878F, 0.0835F, 0.0795F),
        (0.93F, 0.0655F, 0.0635F),
        (0.985F, 0.0525F, 0.0515F),
      ] {
      lining.push(at(row.0, row.1, row.2))
    }
    parts.push(
      watcher_turned(
        watcher_stack(lining, 0.0F, 1.0F, 0, 0.0F, 28, w_rect_hair(), tag),
      ),
    )
    // the bell's mouth has a rolled white edge
    parts.push(
      watcher_torus(
        Vec3F::{ x: side * 0.2233F, y: 0.879F, z: 0.0425F, },
        Vec3F::{ x: 0.0905F, y: 0.0F, z: 0.0865F, },
        0.005F,
        0.0F,
        1.0F,
        false,
        5,
        28,
        w_rect_top(),
        tag,
      ),
    )
    // the hand itself is the hands mesh's
    // the leg itself is the legs mesh's; here its bare foot, the sole it stands
    // on and the soft box of its toes. The gold straps over them are the gold
    // mesh's
    let foot_tag = if side > 0.0F { W_TAG_FOOT_L } else { W_TAG_FOOT_R }
    let x = side * 0.076F
    for
      part in [
        (0.045F, 0.02F, 0.037F, 0.033F, 0.07F, 10, false),
        (0.026F, 0.082F, 0.036F, 0.018F, 0.03F, 8, true),
        (0.03F, -0.03F, 0.029F, 0.03F, 0.033F, 8, false),
      ] {
      let ball = watcher_ball(
        Vec3F::{ x, y: part.0, z: part.1, },
        Vec3F::{ x: part.2, y: part.3, z: part.4, },
        part.5,
        20,
        skin,
        foot_tag,
      )
      if part.6 {
        // the toe box carries four shallow creases between the toes
        parts.push(WPatch::{
          rows: ball.rows,
          cols: ball.cols,
          point: fn(a : Float, b : Float) -> Vec3F {
            let mut point = (ball.point)(a, b)
            for groove in [-0.019F, -0.006F, 0.007F, 0.019F] {
              point = sculpt_move(
                point,
                Vec3F::{ x: x + groove, y: 0.028F, z: 0.107F, },
                0.011F,
                Vec3F::{ x: 0.0F, y: -0.0022F, z: -0.0015F, },
              )
            }
            point
          },
          away: ball.away,
          uv: ball.uv,
          tag: foot_tag,
        })
      } else {
        parts.push(ball)
      }
    }
    // five toenails, small pale plates on the toe box
    for toe in [-0.022F, -0.011F, 0.0F, 0.011F, 0.022F] {
      parts.push(
        watcher_ball(
          Vec3F::{ x: x + toe, y: 0.042F, z: 0.098F, },
          Vec3F::{ x: 0.0042F, y: 0.0016F, z: 0.0058F, },
          4,
          8,
          w_rect_top(),
          foot_tag,
        ),
      )
    }
    parts.push(
      watcher_ball(
        Vec3F::{ x, y: 0.007F, z: 0.024F, },
        Vec3F::{ x: 0.045F, y: 0.008F, z: 0.096F, },
        6,
        22,
        boot,
        foot_tag,
      ),
    )
    parts.push(
      watcher_ball(
        Vec3F::{ x, y: 0.018F, z: -0.055F, },
        Vec3F::{ x: 0.024F, y: 0.016F, z: 0.022F, },
        6,
        16,
        skin,
        foot_tag,
      ),
    )
  }
  parts
}

///|
// the coat is its own mesh and its own 1024 sheet: the cloth, lapels, collar
// and sleeves keep their satin material without sharing the dress's texture
fn watcher_coat_parts() -> Array[WPatch] {
  let parts : Array[WPatch] = []
  let stack = fn(
    rings : Array[WRing],
    from : Float,
    to : Float,
    folds : Int32,
    pleat : Float,
    cols : Int32,
    rect : WRect,
    tag : Int32,
  ) -> Unit {
    parts.push(watcher_stack(rings, from, to, folds, pleat, cols, rect, tag))
  }
  // the long coat, open down the front: it starts over the shoulders' tops
  // and closes in over the dress there
  stack(
    watcher_coat_rings(),
    W_COAT_FROM,
    W_COAT_TO,
    W_COAT_FOLDS,
    W_COAT_PLEAT,
    96,
    w_rect_coat_full(),
    W_TAG_BODY,
  )
  // the collar, rolled round the back of the neck
  parts.push(
    watcher_torus(
      Vec3F::{ x: 0.0F, y: 1.27F, z: -0.012F, },
      Vec3F::{ x: 0.112F, y: 0.0F, z: 0.084F, },
      0.021F,
      W_COAT_FROM,
      W_COAT_TO,
      true,
      10,
      14,
      w_rect_coat_full(),
      W_TAG_BODY,
    ),
  )
  for side in [1.0F, -1.0F] {
    let tag = if side > 0.0F { W_TAG_ARM_L } else { W_TAG_ARM_R }
    let at = fn(y : Float, half : Float, depth : Float) -> WRing {
      WRing::{
        y,
        x: side * (0.15F + (1.265F - y) * 0.19F),
        z: (1.265F - y) * 0.11F,
        rx: half,
        rz: depth,
        fold: 0.0F,
      }
    }
    let at_fold = fn(
      y : Float,
      half : Float,
      depth : Float,
      fold : Float,
    ) -> WRing {
      WRing::{
        y,
        x: side * (0.15F + (1.265F - y) * 0.19F),
        z: (1.265F - y) * 0.11F,
        rx: half,
        rz: depth,
        fold,
      }
    }
    let sleeve : Array[WRing] = []
    for
      row in [
        (1.248F, 0.012F, 0.012F),
        (1.238F, 0.04F, 0.04F),
        (1.224F, 0.058F, 0.058F),
        (1.208F, 0.065F, 0.064F),
        (1.19F, 0.07F, 0.068F),
        (1.145F, 0.062F, 0.06F),
        (1.08F, 0.056F, 0.055F),
        (1.035F, 0.055F, 0.054F),
        (0.985F, 0.058F, 0.057F),
        (0.94F, 0.07F, 0.068F),
        (0.9F, 0.084F, 0.08F),
        (0.878F, 0.089F, 0.085F),
      ] {
      let fold = if row.0 < 0.98F { 0.45F } else { 0.15F }
      sleeve.push(at_fold(row.0, row.1, row.2, fold))
    }
    parts.push(
      watcher_stack(sleeve, 0.0F, 1.0F, 7, 0.03F, 28, w_rect_coat_full(), tag),
    )
  }
  parts
}

///|
// the hair: a cap over the scalp, two rows of long ribbons down the back (a
// short inner one and a longer outer one lying over it), a fringe over the
// forehead and a lock either side of the face
fn watcher_hair_parts() -> Array[WPatch] {
  let parts : Array[WPatch] = []
  let turns = 6.2831853F
  let bob = url_query_param("hair") != "long"
  parts.push(WPatch::{
    rows: 8,
    cols: 72,
    point: fn(a : Float, b : Float) -> Vec3F {
      let theta = turns * a
      let front = s_smooth(
        s_clamp01((s_cos(theta - 1.5707963F) - 0.25F) / 0.55F),
      )
      let edge = 1.508F + (1.552F - 1.508F) * front
      let y = 1.6015F - (1.6015F - edge) * b
      watcher_on_head(theta, y, 0.0105F)
    },
    away: fn(_a : Float, _b : Float) -> Vec3F {
      Vec3F::{ x: 0.0F, y: 1.487F, z: -0.004F, }
    },
    uv: fn(_a : Float, b : Float) -> (Float, Float) {
      watcher_uv(w_rect_hair_full(), 0.25F, b * 0.5F)
    },
    tag: W_TAG_HAIR,
  })
  parts.push(
    watcher_ball(
      Vec3F::{ x: 0.0F, y: 1.6095F, z: -0.006F, },
      Vec3F::{ x: 0.013F, y: 0.004F, z: 0.013F, },
      4,
      16,
      w_rect_hair_full(),
      W_TAG_HEAD,
    ),
  )
  // the long hair, longest at the middle of the back and shorter toward the
  // face: an inner row to the shoulder blades, an outer one over it, staggered
  let rows = if bob {
    [(0.0F, 1.27F, 0.0105F, 0.0F), (0.0375F, 1.22F, 0.0110F, 0.022F)]
  } else {
    [(0.0F, 1.2F, 0.0088F, 0.0F), (0.0375F, 1.055F, 0.0094F, 0.022F)]
  }
  for row in rows {
    let (shift, reach, thick, layer) = row
    for strand in 0..<24 {
      let share = (Float::from_int(strand) + 0.5F) / 24.0F
      let theta = turns * (0.375F + 0.75F * share) + shift
      let off = (theta - 1.5F * turns) / turns
      let round_back = off * off
      let tip = reach +
        (0.025F + layer * 3.0F) * round_back +
        0.02F * (watcher_hash(strand, 2, 90) - 0.5F)
      let parity = if layer > 0.01F { (strand + 1) % 2 } else { strand % 2 }
      let twist = 0.055F * (if parity == 0 { 1.0F } else { -1.0F })
      let flick = 0.05F * off
      watcher_hair_add(
        parts,
        theta,
        1.55F,
        tip,
        flick,
        twist,
        thick,
        if bob {
          2.6F
        } else {
          2.4F
        },
        layer,
        Vec3F::{
          x: 0.008F * (watcher_hash(strand, 12, 92) - 0.5F),
          y: 0.0F,
          z: 0.008F * (watcher_hash(strand, 13, 93) - 0.5F),
        },
        1.0F,
      )
      // every other lock of the outer row forks above its tip, its prong
      // leaving sideways and ending lower: the hair ends in points, not a hem
      if layer > 0.0F || strand % 3 == 0 {
        let sign = if strand / 2 % 2 == 0 { 1.0F } else { -1.0F }
        watcher_hair_fork(
          parts,
          theta,
          1.55F,
          tip,
          flick,
          twist,
          thick,
          layer,
          if layer > 0.0F {
            0.62F
          } else {
            0.74F
          },
          Vec3F::{
            x: -s_sin(theta) * 0.03F * sign,
            y: -0.01F - 0.04F * watcher_hash(strand, 3, 51),
            z: s_cos(theta) * 0.03F * sign,
          },
        )
      }
    }
  }
  // a shell behind the long locks: from the crown round the back of the head
  // to below the nape, so the mass has no gaps through to the scalp
  parts.push(WPatch::{
    rows: 14,
    cols: 40,
    point: fn(a : Float, b : Float) -> Vec3F {
      let theta = turns * (0.40F + 0.70F * a)
      let top = 1.603F
      let bottom = if bob { 1.20F } else { 1.02F }
      let y = top - (top - bottom) * b
      let nape = 1.435F
      if y >= nape {
        watcher_on_head(theta, y, 0.008F)
      } else {
        let foot = watcher_on_head(theta, nape, 0.008F)
        let hang = (nape - y) / (nape - bottom)
        let taper = 1.0F - 0.14F * hang
        Vec3F::{ x: foot.x * taper, y, z: foot.z * taper - 0.008F * hang, }
      }
    },
    away: fn(_a : Float, _b : Float) -> Vec3F {
      Vec3F::{ x: 0.0F, y: 1.487F, z: -0.004F, }
    },
    uv: fn(a : Float, b : Float) -> (Float, Float) {
      watcher_uv(w_rect_hair_full(), a, b * 0.9F)
    },
    tag: W_TAG_HAIR,
  })
  // a third, shorter layer over the two: fine locks that end around the
  // shoulder blades, lifted further off the head so the mass has depth
  for strand in 0..<12 {
    let share = (Float::from_int(strand) + 0.5F) / 12.0F
    let theta = turns * (0.375F + 0.75F * share) + 0.056F
    let off = (theta - 1.5F * turns) / turns
    let tip = (if bob { 1.23F } else { 0.98F }) +
      0.03F * off * off +
      0.018F * (watcher_hash(strand, 3, 91) - 0.5F)
    watcher_hair_add(
      parts,
      theta,
      1.55F,
      tip,
      0.06F * off,
      0.05F * (if strand % 2 == 0 { 1.0F } else { -1.0F }),
      0.008F,
      2.2F,
      0.05F,
      Vec3F::zero(),
      0.9F,
    )
  }
  // loose strands that leave the mass and cross it, thin and shorter
  for strand in 0..<7 {
    let share = Float::from_int(strand) / 6.0F
    let side = if strand % 2 == 0 { 1.0F } else { -1.0F }
    watcher_hair_add(
      parts,
      turns * (0.37F + 0.76F * share),
      1.548F,
      1.24F + 0.08F * watcher_hash(strand, 1, 31),
      0.11F * side,
      0.07F * side,
      0.0048F,
      1.5F,
      0.03F,
      Vec3F::zero(),
      0.8F,
    )
  }
  // satellite strands: thin locks that start partway down the mass and end
  // at staggered tips, so the long hair reads as feathered layers
  if !bob {
    for strand in 0..<10 {
      let bearing = 0.36F + 0.33F * watcher_hash(strand, 20, 100)
      let start = 1.28F + 0.08F * watcher_hash(strand, 21, 101)
      let tip = 1.02F + 0.12F * watcher_hash(strand, 22, 102)
      watcher_hair_add(
        parts,
        turns * bearing,
        start,
        tip,
        0.06F * (watcher_hash(strand, 23, 103) - 0.5F),
        0.04F * (watcher_hash(strand, 24, 104) - 0.5F),
        0.0040F,
        2.0F,
        0.06F,
        Vec3F::{
          x: 0.01F * (watcher_hash(strand, 25, 105) - 0.5F),
          y: 0.0F,
          z: 0.01F * (watcher_hash(strand, 26, 106) - 0.5F),
        },
        0.8F,
      )
    }
  }
  // fine strands in front of the two face-framing locks
  for side in [1.0F, -1.0F] {
    for strand in 0..<3 {
      let bearing = 0.402F + 0.006F * Float::from_int(strand)
      watcher_hair_add(
        parts,
        turns * (if side > 0.0F { bearing } else { 0.5F - bearing }),
        1.55F,
        (if bob { 1.22F } else { 1.05F }) + 0.04F * Float::from_int(strand),
        -side * 0.025F,
        -side * 0.02F,
        0.0035F,
        2.0F,
        0.012F,
        Vec3F::{ x: side * 0.004F, y: 0.0F, z: 0.006F, },
        0.7F,
      )
    }
  }
  // tip wisps: very thin strands that fall past the ends of the long locks
  if !bob {
    for strand in 0..<10 {
      let bearing = 0.34F + 0.32F * watcher_hash(strand, 14, 94)
      let tip = 0.94F + 0.06F * watcher_hash(strand, 15, 95)
      watcher_hair_add(
        parts,
        turns * bearing,
        1.08F,
        tip,
        0.12F * (watcher_hash(strand, 16, 96) - 0.5F),
        0.08F * (watcher_hash(strand, 17, 97) - 0.5F),
        0.0022F,
        1.6F,
        0.06F,
        Vec3F::{
          x: 0.012F * (watcher_hash(strand, 18, 98) - 0.5F),
          y: 0.0F,
          z: 0.012F * (watcher_hash(strand, 19, 99) - 0.5F),
        },
        0.6F,
      )
    }
  }
  // flyaways: thin strands that escape the mass, at uneven bearings
  for strand in 0..<14 {
    let bearing = 0.34F + 0.30F * watcher_hash(strand, 6, 77)
    let tip = (if bob { 1.20F } else { 1.16F }) +
      (if bob { 0.10F } else { 0.22F }) * watcher_hash(strand, 7, 78)
    watcher_hair_add(
      parts,
      turns * bearing,
      1.545F,
      tip,
      0.10F * (watcher_hash(strand, 8, 79) - 0.5F),
      0.06F * (watcher_hash(strand, 9, 80) - 0.5F),
      0.0026F,
      1.8F,
      0.055F,
      Vec3F::{
        x: 0.02F * (watcher_hash(strand, 10, 81) - 0.5F),
        y: 0.0F,
        z: 0.02F * (watcher_hash(strand, 11, 82) - 0.5F),
      },
      0.7F,
    )
  }
  // the crown: short clumps that leave the top of the head together and lie
  // back over it, so that the scalp is hair and not a cap
  for strand in 0..<16 {
    let share = Float::from_int(strand) / 16.0F
    watcher_hair_add(
      parts,
      turns * share,
      1.597F,
      1.545F + 0.006F * watcher_hash(strand, 1, 41),
      0.03F * (if strand % 2 == 0 { 1.0F } else { -1.0F }),
      0.0F,
      0.0115F,
      2.2F,
      0.004F,
      Vec3F::zero(),
      0.5F,
    )
  }
  // the fringe as one sheet over the forehead, its lower edge cut into five
  // points that end at uneven heights: bangs, not a row of tubes
  parts.push(WPatch::{
    rows: 8,
    cols: 64,
    point: fn(a : Float, b : Float) -> Vec3F {
      let theta = turns * (0.16F + 0.18F * a)
      let tooth = 0.5F + 0.5F * s_cos(6.2831853F * 5.0F * a)
      let tip = 1.502F + 0.024F * tooth + 0.004F * watcher_hash(0, 0, 71)
      let y = 1.6F - (1.6F - tip) * b
      let clump = 1.0F - tooth
      watcher_on_head(theta, y, 0.013F + 0.004F * b + 0.004F * b * clump)
    },
    away: fn(_a : Float, _b : Float) -> Vec3F {
      Vec3F::{ x: 0.0F, y: 1.487F, z: -0.004F, }
    },
    uv: fn(a : Float, b : Float) -> (Float, Float) {
      watcher_uv(w_rect_hair_full(), a, b * 0.45F)
    },
    tag: W_TAG_HAIR,
  })
  // four clumps lie over the bang sheet, their tips a little lower and
  // rounder: the sheet gives the mass, these give it strands
  for strand in 0..<4 {
    let share = (Float::from_int(strand) + 0.5F) / 4.0F
    watcher_hair_add(
      parts,
      turns * (0.185F + 0.13F * share),
      1.585F,
      1.494F + 0.006F * watcher_hash(strand, 4, 63),
      0.02F * (share - 0.5F),
      0.006F * (share - 0.5F),
      0.0075F,
      2.2F,
      0.006F,
      Vec3F::zero(),
      0.4F,
    )
  }
  // two flat locks either side of the face, down to the chest: the front one
  // frames the cheek, the one behind it falls a little shorter
  for side in [1.0F, -1.0F] {
    for
      part in [
        (0.412F, 1.08F, 0.0065F, 2.3F, 0.003F, 0.012F, 0.9F),
        (0.420F, 1.17F, 0.0060F, 2.1F, 0.005F, 0.014F, 0.85F),
        (0.452F, 1.27F, 0.0058F, 2.2F, -0.006F, 0.02F, 0.8F),
      ] {
      let (bearing, tip, radius, flat, drift_x, drift_z, vspan) = part
      watcher_hair_add(
        parts,
        turns * (if side > 0.0F { bearing } else { 0.5F - bearing }),
        1.552F,
        tip,
        -side * 0.02F,
        -side * 0.03F,
        radius,
        flat,
        0.0F,
        Vec3F::{ x: side * drift_x, y: 0.0F, z: drift_z, },
        vspan,
      )
    }
  }
  parts
}

///|
fn watcher_hair_add(
  parts : Array[WPatch],
  theta : Float,
  y0 : Float,
  ytip : Float,
  flick : Float,
  twist : Float,
  radius : Float,
  flat : Float,
  layer : Float,
  drift : Vec3F,
  vspan : Float,
) -> Unit {
  parts.push(
    watcher_strand(
      theta, y0, ytip, flick, twist, radius, flat, layer, drift, 16, 18, vspan,
    ),
  )
}

///|
// a short clump that leaves a lock partway down its length and runs on apart
// from it: thin where it leaves, so that it comes out of the lock, and drawn
// to a point. It takes the atlas from where it leaves the lock, so its colour
// runs on from the lock's. `from` is how far down the lock it leaves and
// `step` where its tip lies from the lock's
fn watcher_hair_fork(
  parts : Array[WPatch],
  theta : Float,
  y0 : Float,
  ytip : Float,
  flick : Float,
  twist : Float,
  radius : Float,
  layer : Float,
  from : Float,
  step : Vec3F,
) -> Unit {
  let parent = watcher_lock_spine(
    theta,
    y0,
    ytip,
    flick,
    twist,
    radius,
    layer,
    Vec3F::zero(),
  )
  let own = fn(b : Float) -> Vec3F {
    vector_add(
      parent(from + (1.0F - from) * b),
      vector_scale(step, s_smooth(b)),
    )
  }
  let thin = radius * 0.62F
  parts.push(
    watcher_lock(
      own,
      fn(t : Float) -> (Float, Float) {
        (
          thin *
          1.6F *
          (0.4F + 0.6F * s_sin(3.1415927F * t)) *
          (1.0F - t * t * t).clamp(min=0.0F, max=1.0F).sqrt(),
          thin *
          (0.4F + 0.6F * (1.0F - t)) *
          (1.0F - t * t).clamp(min=0.0F, max=1.0F).sqrt(),
        )
      },
      8,
      10,
      from,
      1.0F,
    ),
  )
}

///|
// the head in three patches: the face, where the texels are placed one by
// one, and the two sides, which lie in the skin's own place in the atlas
fn watcher_head_parts() -> Array[WPatch] {
  let parts : Array[WPatch] = []
  let face = w_rect_face_open()
  parts.push(WPatch::{
    rows: 48,
    cols: 128,
    point: fn(a : Float, b : Float) -> Vec3F {
      watcher_head_point(
        6.2831853F * (0.1F + 0.3F * a),
        1.6F - 0.254F * sculpt_rows(b),
      )
    },
    away: fn(_a : Float, _b : Float) -> Vec3F {
      Vec3F::{ x: 0.0F, y: 1.487F, z: -0.004F, }
    },
    uv: fn(a : Float, b : Float) -> (Float, Float) {
      watcher_face_uv(face, a, sculpt_rows(b))
    },
    tag: W_TAG_HEAD,
  })
  for span in [(0.4F, 0.675F), (0.675F, 1.1F)] {
    let (from, to) = span
    parts.push(WPatch::{
      rows: 32,
      cols: 48,
      point: fn(a : Float, b : Float) -> Vec3F {
        watcher_head_point(
          6.2831853F * (from + (to - from) * a),
          1.6F - 0.254F * sculpt_rows(b),
        )
      },
      away: fn(_a : Float, _b : Float) -> Vec3F {
        Vec3F::{ x: 0.0F, y: 1.487F, z: -0.004F, }
      },
      uv: fn(a : Float, b : Float) -> (Float, Float) {
        watcher_uv(w_rect_skin(), a, sculpt_rows(b))
      },
      tag: W_TAG_HEAD,
    })
  }
  // an ear a side: an ellipsoid sculpted flat, with a smaller lobe, a bowl in
  // its outer face and a rim behind and above the bowl
  for side in [1.0F, -1.0F] {
    let middle = Vec3F::{ x: side * 0.099F, y: 1.463F, z: -0.004F, }
    parts.push(WPatch::{
      rows: 16,
      cols: 20,
      point: fn(a : Float, b : Float) -> Vec3F {
        let phi = -1.5507963F + 3.1015927F * b
        let theta = 6.2831853F * a
        let reach = s_cos(phi)
        let mut point = Vec3F::{
          x: middle.x + 0.009F * reach * s_cos(theta),
          y: middle.y + 0.027F * s_sin(phi),
          z: middle.z + 0.015F * reach * s_sin(theta),
        }
        point = sculpt_taper(
          point,
          middle.x,
          middle.z,
          Vec3F::{ x: 1.0F, y: 1.0F, z: 0.6F, },
          1.44F,
          1.475F,
        )
        point = sculpt_flatten(
          point,
          middle,
          0.06F,
          Vec3F::{ x: side * 0.1035F, y: middle.y, z: middle.z, },
          Vec3F::{ x: side, y: 0.0F, z: 0.0F, },
          0.55F,
        )
        point = sculpt_move(
          point,
          Vec3F::{ x: side * 0.104F, y: 1.464F, z: -0.002F, },
          0.011F,
          Vec3F::{ x: -side * 0.0045F, y: 0.0F, z: 0.0F, },
        )
        point = sculpt_move(
          point,
          Vec3F::{ x: side * 0.103F, y: 1.481F, z: -0.004F, },
          0.009F,
          Vec3F::{ x: side * 0.0025F, y: 0.002F, z: 0.0F, },
        )
        point = sculpt_move(
          point,
          Vec3F::{ x: side * 0.103F, y: 1.463F, z: -0.014F, },
          0.009F,
          Vec3F::{ x: side * 0.0025F, y: 0.0F, z: -0.002F, },
        )
        point = sculpt_gather(
          point,
          Vec3F::{ x: side * 0.102F, y: 1.44F, z: 0.0F, },
          0.014F,
          Vec3F::{ x: 1.15F, y: 1.1F, z: 1.1F, },
        )
        point
      },
      away: fn(_a : Float, _b : Float) -> Vec3F { middle },
      uv: fn(a : Float, b : Float) -> (Float, Float) {
        watcher_uv(w_rect_skin(), a, b)
      },
      tag: W_TAG_HEAD,
    })
  }
  parts
}

///|
// the gold: the piping down the coat's front edges, the sandals' straps and
// soles, the buckle of the belt, the buttons down the front, the braid above
// each cuff
fn watcher_gold_parts() -> Array[WPatch] {
  let parts : Array[WPatch] = []
  let blank = w_rect_skin()
  // a gold piping down each front edge of the coat: it rides 2 mm off the
  // cloth, and where the lapel lies over it, 4 mm, so it reads as the lapel's
  // own edge rather than a thread under the panel
  for edge in [W_COAT_FROM, W_COAT_TO] {
    let sign = if edge == W_COAT_FROM { 1.0F } else { -1.0F }
    let line : Array[Vec3F] = []
    for step in 0..<17 {
      let down = Float::from_int(step) / 16.0F
      let height = 1.278F - (1.278F - 0.404F) * down
      let theta = (edge + sign * 0.0035F) * 6.2831853F
      let seat = watcher_coat_cloth(theta, height)
      let ring = watcher_coat_at(height)
      let out = vector_normalize(Vec3F::{
        x: s_cos(theta) / ring.rx,
        y: 0.0F,
        z: s_sin(theta) / ring.rz,
      })
      let lift = 0.0022F +
        0.0020F * s_smooth(((height - 1.02F) / 0.08F).clamp(min=0.0F, max=1.0F))
      line.push(vector_add(seat, vector_scale(out, lift)))
    }
    let mid = watcher_coat_at(0.84F)
    let theta = (edge + sign * 0.0035F) * 6.2831853F
    let across = vector_normalize(Vec3F::{
      x: s_cos(theta) / mid.rx,
      y: 0.0F,
      z: s_sin(theta) / mid.rz,
    })
    parts.push(
      watcher_digit(
        line,
        fn(t : Float) -> Float {
          0.0012F +
          0.0017F * (4.0F * t * (1.0F - t)).clamp(min=0.0F, max=1.0F).sqrt()
        },
        across,
        blank,
        W_TAG_BODY,
      ),
    )
    // the lapel's inner edge gets its own thin gold trim: a V across the chest
    let inner : Array[Vec3F] = []
    for step in 0..<9 {
      let share = Float::from_int(step) / 8.0F
      let height = 1.266F - 0.185F * share
      let span = 0.06F * (1.0F - share) * (1.0F - share)
      let theta = 6.2831853F * (edge + sign * span)
      let ring = watcher_coat_at(height)
      let out = vector_normalize(Vec3F::{
        x: s_cos(theta) / ring.rx,
        y: 0.0F,
        z: s_sin(theta) / ring.rz,
      })
      let seat = Vec3F::{
        x: ring.x + (ring.rx + 0.006F) * s_cos(theta),
        y: height,
        z: ring.z + (ring.rz + 0.006F) * s_sin(theta),
      }
      inner.push(vector_add(seat, vector_scale(out, 0.0018F)))
    }
    let inner_mid = watcher_coat_at(1.17F)
    let inner_theta = 6.2831853F * (edge + sign * 0.06F)
    parts.push(
      watcher_digit(
        inner,
        fn(t : Float) -> Float {
          0.0016F +
          0.0012F * (4.0F * t * (1.0F - t)).clamp(min=0.0F, max=1.0F).sqrt()
        },
        vector_normalize(Vec3F::{
          x: s_cos(inner_theta) / inner_mid.rx,
          y: 0.0F,
          z: s_sin(inner_theta) / inner_mid.rz,
        }),
        blank,
        W_TAG_BODY,
      ),
    )
    // real gold beads along the edge, not a painted chain: ten per edge,
    // seated on the piping and pushed a little outward
    for step in 0..<10 {
      let share = (Float::from_int(step) + 0.5F) / 10.0F
      let index = (share * 16.0F).to_int().clamp(min=0, max=16)
      let seat = line[index]
      let ring = watcher_coat_at(1.278F - (1.278F - 0.404F) * share)
      let here_theta = (edge + sign * 0.0035F) * 6.2831853F
      let out = vector_normalize(Vec3F::{
        x: s_cos(here_theta) / ring.rx,
        y: 0.0F,
        z: s_sin(here_theta) / ring.rz,
      })
      parts.push(
        watcher_ball(
          vector_add(seat, vector_scale(out, 0.0012F)),
          Vec3F::{ x: 0.0044F, y: 0.0044F, z: 0.0044F, },
          4,
          8,
          blank,
          W_TAG_BODY,
        ),
      )
    }
  }
  for side in [1.0F, -1.0F] {
    let foot = if side > 0.0F { W_TAG_FOOT_L } else { W_TAG_FOOT_R }
    let x = side * 0.076F
    // the sole's gold rim, and the straps: a band round the ankle, a thin
    // anklet above it, an arc over the instep, a smaller one over the toes and
    // a counter behind the heel
    parts.push(
      watcher_torus(
        Vec3F::{ x, y: 0.008F, z: 0.024F, },
        Vec3F::{ x: 0.046F, y: 0.0F, z: 0.097F, },
        0.0012F,
        0.0F,
        1.0F,
        false,
        4,
        28,
        blank,
        foot,
      ),
    )
    for
      strap in [
        (0.089F, 0.040F, 0.044F, 0.0045F),
        (0.108F, 0.036F, 0.040F, 0.0020F),
      ] {
      parts.push(
        watcher_torus(
          Vec3F::{ x, y: strap.0, z: -0.004F, },
          Vec3F::{ x: strap.1, y: 0.0F, z: strap.2, },
          strap.3,
          0.0F,
          1.0F,
          false,
          4,
          22,
          blank,
          foot,
        ),
      )
    }
    // an instep band, a toe band and a heel counter, each a flat gold strap
    // bent over the foot's section, the ends dipping into the sole
    for
      strap in [
        (0.045F, 0.058F, 0.033F, 0.035F, 0.0070F, 0.0022F),
        (0.028F, 0.086F, 0.034F, 0.020F, 0.0050F, 0.0018F),
        (0.035F, -0.045F, 0.030F, 0.028F, 0.0060F, 0.0020F),
      ] {
      let (cy, cz, rx, ry, wide, thick) = strap
      parts.push(
        watcher_arch(
          Vec3F::{ x, y: cy, z: cz, },
          rx,
          ry,
          -0.15F * 3.1415927F,
          1.15F * 3.1415927F,
          wide,
          thick,
          6,
          24,
          blank,
          foot,
        ),
      )
      parts.push(
        watcher_ball(
          Vec3F::{ x, y: cy + ry + 0.003F, z: cz, },
          Vec3F::{ x: 0.0046F, y: 0.0046F, z: 0.0046F, },
          4,
          8,
          blank,
          foot,
        ),
      )
    }
    // sole stitching: tiny gold beads around the leather rim
    for step in 0..<14 {
      let psi = 6.2831853F * Float::from_int(step) / 14.0F
      parts.push(
        watcher_ball(
          Vec3F::{
            x: x + 0.046F * s_cos(psi),
            y: 0.010F,
            z: 0.024F + 0.097F * s_sin(psi),
          },
          Vec3F::{ x: 0.0015F, y: 0.0015F, z: 0.0015F, },
          3,
          6,
          blank,
          foot,
        ),
      )
    }
  }
  // a thin gold rim on the collar's outer edge, framing the neck
  parts.push(
    watcher_torus(
      Vec3F::{ x: 0.0F, y: 1.291F, z: -0.012F, },
      Vec3F::{ x: 0.112F, y: 0.0F, z: 0.084F, },
      0.0028F,
      W_COAT_FROM,
      W_COAT_TO,
      false,
      4,
      40,
      blank,
      W_TAG_BODY,
    ),
  )
  parts.push(
    watcher_ball(
      Vec3F::{ x: 0.0F, y: 0.995F, z: 0.086F, },
      Vec3F::{ x: 0.017F, y: 0.013F, z: 0.006F, },
      8,
      16,
      blank,
      W_TAG_BODY,
    ),
  )
  for side in [1.0F, -1.0F] {
    let arm = if side > 0.0F { W_TAG_ARM_L } else { W_TAG_ARM_R }
    parts.push(
      watcher_torus(
        Vec3F::{ x: side * 0.2201F, y: 0.896F, z: 0.0406F, },
        Vec3F::{ x: 0.0915F, y: 0.0F, z: 0.0875F, },
        0.0046F,
        0.0F,
        1.0F,
        false,
        5,
        24,
        blank,
        arm,
      ),
    )
    // four gold beads on the cuff's outer circle
    for step in 0..<4 {
      let psi = 1.5707963F * Float::from_int(step) + 0.7853982F
      parts.push(
        watcher_ball(
          Vec3F::{
            x: side * 0.2201F + 0.0915F * s_cos(psi),
            y: 0.896F,
            z: 0.0406F + 0.0875F * s_sin(psi),
          },
          Vec3F::{ x: 0.0042F, y: 0.0042F, z: 0.0042F, },
          4,
          8,
          blank,
          arm,
        ),
      )
    }
    // eight smaller beads on the braid band, between the two rings
    for step in 0..<8 {
      let psi = 6.2831853F * Float::from_int(step) / 8.0F
      parts.push(
        watcher_ball(
          Vec3F::{
            x: side * 0.2154F + 0.0775F * s_cos(psi),
            y: 0.921F,
            z: 0.0378F + 0.0752F * s_sin(psi),
          },
          Vec3F::{ x: 0.0036F, y: 0.0036F, z: 0.0036F, },
          4,
          8,
          blank,
          arm,
        ),
      )
    }
    // two fine braid rings above the wide cuff, on the sleeve's own radius
    for
      braid in [
        (0.914F, 0.0806F, 0.0773F, 0.0018F),
        (0.928F, 0.0757F, 0.0731F, 0.0016F),
      ] {
      let height = braid.0
      parts.push(
        watcher_torus(
          Vec3F::{
            x: side * (0.15F + (1.265F - height) * 0.19F),
            y: height,
            z: (1.265F - height) * 0.11F,
          },
          Vec3F::{ x: braid.1, y: 0.0F, z: braid.2, },
          braid.3,
          0.0F,
          1.0F,
          false,
          4,
          24,
          blank,
          arm,
        ),
      )
    }
    // a drop at the ear, under the hair
    let bearing = if side > 0.0F { 0.0F } else { 0.5F }
    let ear = watcher_on_head(6.2831853F * bearing, 1.452F, 0.006F)
    parts.push(
      watcher_stack(
        [
          WRing::{
            y: ear.y + 0.004F,
            x: ear.x,
            z: ear.z,
            rx: 0.0022F,
            rz: 0.0022F,
            fold: 0.0F,
          },
          WRing::{
            y: ear.y - 0.008F,
            x: ear.x,
            z: ear.z,
            rx: 0.0042F,
            rz: 0.0042F,
            fold: 0.0F,
          },
          WRing::{
            y: ear.y - 0.019F,
            x: ear.x,
            z: ear.z,
            rx: 0.003F,
            rz: 0.003F,
            fold: 0.0F,
          },
          WRing::{
            y: ear.y - 0.026F,
            x: ear.x,
            z: ear.z,
            rx: 0.0012F,
            rz: 0.0012F,
            fold: 0.0F,
          },
        ],
        0.0F,
        1.0F,
        0,
        0.0F,
        8,
        blank,
        W_TAG_HEAD,
      ),
    )
  }
  // a row of gold stars along the coat's hem, where the reference has its
  // heaviest embroidery
  for index in 0..<8 {
    let theta = 6.2831853F * (0.44F + 0.12F * Float::from_int(index))
    let height = 0.45F + 0.01F * watcher_hash(index, 30, 120)
    parts.push(watcher_coat_star(theta, height, 0.011F))
  }
  // stars embroidered over the coat and down the sleeves, each a small star
  // lying on the cloth where a fixed pattern puts it
  for index in 0..<26 {
    let bearing = W_COAT_FROM +
      0.05F +
      (W_COAT_TO - W_COAT_FROM - 0.1F) * watcher_hash(index, 1, 11)
    let height = 0.5F + 0.68F * watcher_hash(index, 2, 12)
    parts.push(
      watcher_coat_star(
        6.2831853F * bearing,
        height,
        0.019F + 0.007F * watcher_hash(index, 3, 13),
      ),
    )
  }
  for side in [1.0F, -1.0F] {
    let arm = if side > 0.0F { W_TAG_ARM_L } else { W_TAG_ARM_R }
    for index in 0..<5 {
      let height = 0.95F + 0.2F * watcher_hash(index, 4, 14)
      let theta = 6.2831853F * watcher_hash(index, 5, 15)
      let out = Vec3F::{ x: s_cos(theta), y: 0.0F, z: s_sin(theta), }
      let middle = Vec3F::{
        x: side * (0.15F + (1.265F - height) * 0.19F),
        y: height,
        z: (1.265F - height) * 0.11F,
      }
      let reach = watcher_sleeve_at(height)
      let seat = Vec3F::{
        x: middle.x + (reach + 0.0015F) * out.x,
        y: height,
        z: middle.z + (reach + 0.0015F) * out.z,
      }
      parts.push(watcher_star(seat, out, 0.016F, blank, arm))
    }
  }
  // three stars around each cuff, just above the gold rings
  for side in [1.0F, -1.0F] {
    let arm = if side > 0.0F { W_TAG_ARM_L } else { W_TAG_ARM_R }
    for index in 0..<3 {
      let height = 0.905F + 0.014F * Float::from_int(index)
      let bearing = 6.2831853F * (0.18F + 0.27F * Float::from_int(index))
      let reach = watcher_sleeve_at(height)
      let middle = Vec3F::{
        x: side * (0.15F + (1.265F - height) * 0.19F),
        y: height,
        z: (1.265F - height) * 0.11F,
      }
      let out = Vec3F::{ x: s_cos(bearing), y: 0.0F, z: s_sin(bearing), }
      let seat = vector_add(middle, vector_scale(out, reach + 0.0015F))
      parts.push(watcher_star(seat, out, 0.010F, blank, arm))
    }
  }
  let seat = watcher_star_seat()
  let head_middle = Vec3F::{ x: 0.0F, y: 1.487F, z: -0.004F, }
  parts.push(
    watcher_star(seat, vector_sub(seat, head_middle), 0.024F, blank, W_TAG_HEAD),
  )
  // a gold hairpin on the other temple: a chain of small beads ending in a
  // tiny star, lying on the hair
  let pin_theta = 6.2831853F * 0.19F
  for step in 0..<5 {
    let y = 1.566F - 0.014F * Float::from_int(step)
    parts.push(
      watcher_ball(
        watcher_on_head(pin_theta, y, 0.019F),
        Vec3F::{ x: 0.0032F, y: 0.0032F, z: 0.0032F, },
        4,
        8,
        blank,
        W_TAG_HEAD,
      ),
    )
  }
  let pin_bottom = watcher_on_head(pin_theta, 1.502F, 0.019F)
  parts.push(
    watcher_star(
      pin_bottom,
      vector_normalize(vector_sub(pin_bottom, head_middle)),
      0.009F,
      blank,
      W_TAG_HEAD,
    ),
  )
  for edge in [W_COAT_FROM, W_COAT_TO] {
    // the cloth lies from the edge toward the back: on one front edge that is
    // a turn one way and on the other the other way
    let inward = if edge == W_COAT_FROM { -0.0127F } else { 0.0127F }
    for height in [1.1F, 0.99F, 0.87F] {
      let theta = (edge + inward) * 6.2831853F
      let seat = watcher_coat_cloth(theta, height)
      let ring = watcher_coat_at(height)
      let out = vector_normalize(Vec3F::{
        x: s_cos(theta) / ring.rx,
        y: 0.0F,
        z: s_sin(theta) / ring.rz,
      })
      parts.push(
        watcher_ball(
          vector_add(seat, vector_scale(out, 0.004F)),
          Vec3F::{ x: 0.011F, y: 0.011F, z: 0.011F, },
          6,
          12,
          blank,
          W_TAG_BODY,
        ),
      )
    }
  }
  parts
}

///|
// the gem in the buckle: its own mesh, for its own light

///|
// the gem in the buckle and the light at the middle of the star pin: their own
// mesh, for their own light
fn watcher_gem_part() -> Array[WPatch] {
  let blank = w_rect_skin()
  let seat = watcher_star_seat()
  let head_middle = Vec3F::{ x: 0.0F, y: 1.487F, z: -0.004F, }
  let out = vector_normalize(vector_sub(seat, head_middle))
  let light = vector_add(seat, vector_scale(out, 0.006F))
  [
    watcher_ball(
      Vec3F::{ x: 0.0F, y: 0.995F, z: 0.093F, },
      Vec3F::{ x: 0.0085F, y: 0.0085F, z: 0.0055F, },
      8,
      14,
      blank,
      W_TAG_BODY,
    ),
    watcher_ball(
      light,
      Vec3F::{ x: 0.005F, y: 0.005F, z: 0.005F, },
      6,
      10,
      blank,
      W_TAG_HEAD,
    ),
  ]
}

///|
// the lantern the right hand carries, in its own frame: the handle's top at
// the origin, the light hanging below
fn watcher_lantern_parts() -> Array[WPatch] {
  let parts : Array[WPatch] = []
  let blank = w_rect_skin()
  let level = fn(y : Float, half : Float) -> WRing {
    WRing::{ y, x: 0.0F, z: 0.0F, rx: half, rz: half, fold: 0.0F, }
  }
  parts.push(
    watcher_torus(
      Vec3F::{ x: 0.0F, y: -0.022F, z: 0.0F, },
      Vec3F::{ x: 0.022F, y: 0.0F, z: 0.006F, },
      0.0035F,
      0.0F,
      1.0F,
      false,
      12,
      10,
      blank,
      W_TAG_HEAD,
    ),
  )
  parts.push(
    watcher_stack(
      [
        level(-0.04F, 0.004F),
        level(-0.028F, 0.0045F),
        level(-0.02F, 0.004F),
        level(-0.012F, 0.003F),
      ],
      0.0F,
      1.0F,
      0,
      0.0F,
      10,
      blank,
      W_TAG_HEAD,
    ),
  )
  parts.push(
    watcher_stack(
      [
        level(-0.046F, 0.012F),
        level(-0.042F, 0.03F),
        level(-0.036F, 0.034F),
        level(-0.03F, 0.03F),
      ],
      0.0F,
      1.0F,
      0,
      0.0F,
      20,
      blank,
      W_TAG_HEAD,
    ),
  )
  for spoke in 0..<4 {
    let theta = 1.5707963F * Float::from_int(spoke) + 0.7853982F
    let rod = fn(y : Float) -> WRing {
      WRing::{
        y,
        x: 0.033F * s_cos(theta),
        z: 0.033F * s_sin(theta),
        rx: 0.003F,
        rz: 0.003F,
        fold: 0.0F,
      }
    }
    parts.push(
      watcher_stack(
        [rod(-0.112F), rod(-0.08F), rod(-0.046F)],
        0.0F,
        1.0F,
        0,
        0.0F,
        6,
        blank,
        W_TAG_HEAD,
      ),
    )
  }
  parts.push(
    watcher_torus(
      Vec3F::{ x: 0.0F, y: -0.114F, z: 0.0F, },
      Vec3F::{ x: 0.03F, y: 0.0F, z: 0.03F, },
      0.0042F,
      0.0F,
      1.0F,
      false,
      6,
      20,
      blank,
      W_TAG_HEAD,
    ),
  )
  parts.push(
    watcher_stack(
      [
        level(-0.136F, 0.006F),
        level(-0.128F, 0.018F),
        level(-0.118F, 0.03F),
        level(-0.112F, 0.031F),
      ],
      0.0F,
      1.0F,
      0,
      0.0F,
      20,
      blank,
      W_TAG_HEAD,
    ),
  )
  parts
}

///|
fn watcher_glass_part() -> Array[WPatch] {
  [
    watcher_ball(
      Vec3F::{ x: 0.0F, y: -0.077F, z: 0.0F, },
      Vec3F::{ x: 0.026F, y: 0.03F, z: 0.026F, },
      10,
      18,
      w_rect_skin(),
      W_TAG_HEAD,
    ),
  ]
}

///|
// the meshes of the figure, and the skins they were given
priv struct WMeshes {
  body : Int32
  coat : Int32
  hair : Int32
  head : Int32
  legs : Int32
  hands : Int32
  gold : Int32
  gem : Int32
  lantern : Int32
  glass : Int32
  body_skin : RigSkin
  coat_skin : RigSkin
  hair_skin : RigSkin
  head_skin : RigSkin
  legs_skin : RigSkin
  hands_skin : RigSkin
  gold_skin : RigSkin
  gem_skin : RigSkin
}

///|
fn watcher_meshes(state : AppState) -> WMeshes {
  let fresh = fn() -> RigSkin { rig_skin_new(W_STILL) }
  let body_skin = fresh()
  let coat_skin = fresh()
  let hair_skin = fresh()
  let head_skin = fresh()
  let legs_skin = fresh()
  let hands_skin = fresh()
  let gold_skin = fresh()
  let gem_skin = fresh()
  let spare = fresh()
  let body = watcher_mesh(state, watcher_body_parts(), body_skin)
  let coat = watcher_mesh(state, watcher_coat_parts(), coat_skin)
  let hair = watcher_mesh(state, watcher_hair_parts(), hair_skin)
  let head = watcher_mesh(state, watcher_head_parts(), head_skin)
  let legs = watcher_mesh(state, watcher_leg_parts(), legs_skin)
  let hands = watcher_mesh(state, watcher_hand_parts(), hands_skin)
  let gold = watcher_mesh(state, watcher_gold_parts(), gold_skin)
  let gem = watcher_mesh(state, watcher_gem_part(), gem_skin)
  let lantern = watcher_mesh(state, watcher_lantern_parts(), spare)
  let glass = watcher_mesh(state, watcher_glass_part(), spare)
  WMeshes::{
    body,
    coat,
    hair,
    head,
    legs,
    hands,
    gold,
    gem,
    lantern,
    glass,
    body_skin,
    coat_skin,
    hair_skin,
    head_skin,
    legs_skin,
    hands_skin,
    gold_skin,
    gem_skin,
  }
}
