// Sculpting by brush strokes, for a surface the page gives as a function. A
// stroke moves the points near its centre by a share that is all of it at the
// centre and falls smoothly to nothing at the stroke's radius, so what it
// raises or presses blends into what is around it. A form is sculpted by
// composing strokes over its base: a head is an ellipsoid with its jaw drawn
// in, its face pressed flat and its features raised, not a profile revolved.

///|
// how much of a stroke reaches a point
fn sculpt_reach(point : Vec3F, centre : Vec3F, radius : Float) -> Float {
  let gap = vector_sub(point, centre)
  s_smooth(1.0F - s_clamp01(rig_length(gap) / radius))
}

///|
// the region moves by `by`
fn sculpt_move(
  point : Vec3F,
  centre : Vec3F,
  radius : Float,
  by : Vec3F,
) -> Vec3F {
  vector_add(point, vector_scale(by, sculpt_reach(point, centre, radius)))
}

///|
// the region settles toward the plane through `on` whose normal is
// `normal`, by `share` of how far it lies from it
fn sculpt_flatten(
  point : Vec3F,
  centre : Vec3F,
  radius : Float,
  on : Vec3F,
  normal : Vec3F,
  share : Float,
) -> Vec3F {
  let off = s_dot(vector_sub(point, on), normal)
  sculpt_move(point, centre, radius, vector_scale(normal, -off * share))
}

///|
// the region draws toward `centre` (a factor under 1) or spreads from it
// (over 1), each way by its own factor
fn sculpt_gather(
  point : Vec3F,
  centre : Vec3F,
  radius : Float,
  factors : Vec3F,
) -> Vec3F {
  let share = sculpt_reach(point, centre, radius)
  let gap = vector_sub(point, centre)
  Vec3F::{
    x: centre.x + gap.x * (1.0F + share * (factors.x - 1.0F)),
    y: centre.y + gap.y * (1.0F + share * (factors.y - 1.0F)),
    z: centre.z + gap.z * (1.0F + share * (factors.z - 1.0F)),
  }
}

///|
// the part below `high` draws toward the upright line through (`axis_x`,
// `axis_z`), more the lower it lies and all of it from `low` down
fn sculpt_taper(
  point : Vec3F,
  axis_x : Float,
  axis_z : Float,
  factors : Vec3F,
  low : Float,
  high : Float,
) -> Vec3F {
  let share = s_smooth(s_clamp01((high - point.y) / (high - low)))
  Vec3F::{
    x: axis_x + (point.x - axis_x) * (1.0F + share * (factors.x - 1.0F)),
    y: point.y,
    z: axis_z + (point.z - axis_z) * (1.0F + share * (factors.z - 1.0F)),
  }
}

///|
// a curve through points placed at their own heights, for a silhouette read
// off a reference: between two of them it bends smoothly, with the slope it
// has there, so a loft through the curve has no crease at a point
fn sculpt_curve(table : Array[(Float, Float)], at : Float) -> Float {
  let count = table.length()
  let mut index = 0
  while index < count - 2 && at > table[index + 1].0 {
    index += 1
  }
  let low = table[index]
  let high = table[index + 1]
  let before = table[if index > 0 { index - 1 } else { index }]
  let after = table[if index + 2 < count { index + 2 } else { index + 1 }]
  let span = high.0 - low.0
  let slope_low = (high.1 - before.1) / (high.0 - before.0)
  let slope_high = (after.1 - low.1) / (after.0 - low.0)
  let share = ((at - low.0) / span).clamp(min=0.0F, max=1.0F)
  let squared = share * share
  let cubic = squared * share
  // the curve never leaves the two points it runs between, so a radius cannot
  // dip past nothing at a tip and turn inside out
  let value = (2.0F * cubic - 3.0F * squared + 1.0F) * low.1 +
    (cubic - 2.0F * squared + share) * span * slope_low +
    (-2.0F * cubic + 3.0F * squared) * high.1 +
    (cubic - squared) * span * slope_high
  value.clamp(
    min=if low.1 < high.1 { low.1 } else { high.1 },
    max=if low.1 < high.1 { high.1 } else { low.1 },
  )
}

///|
// where a patch's rows lie along it when they are the same count from end to
// end: spread so that they crowd toward both ends, where a rounded tip turns
// fastest (a quarter of the pitch at the ends, half as much again in the
// middle). The texture coordinates take the same curve, so what is painted at
// a height stays at that height
fn sculpt_rows(b : Float) -> Float {
  b - 0.12F * s_sin(6.2831853F * b)
}
