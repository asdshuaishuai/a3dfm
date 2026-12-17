///|
type Triad = (Float, Float, Float)

///|
type Facet = (Triad, Triad, Triad)

///|
fn fresh_hit() -> RayHit {
  RayHit::{ t: 0.0F, x: 0.0F, y: 0.0F, z: 0.0F, }
}

///|
fn cast(
  hit : RayHit,
  origin : Triad,
  direction : Triad,
  triangle : Facet,
  near : Float,
  far : Float,
) -> Bool {
  let ((ox, oy, oz), (dx, dy, dz)) = (origin, direction)
  let ((v0x, v0y, v0z), (v1x, v1y, v1z), (v2x, v2y, v2z)) = triangle
  ray_triangle(
    hit, ox, oy, oz, dx, dy, dz, v0x, v0y, v0z, v1x, v1y, v1z, v2x, v2y, v2z, near,
    far, 0.0F,
  )
}

///|
// the same with a slack: what the bake asks of the intersection
fn cast_within(
  hit : RayHit,
  origin : Triad,
  direction : Triad,
  triangle : Facet,
  slack : Float,
) -> Bool {
  let ((ox, oy, oz), (dx, dy, dz)) = (origin, direction)
  let ((v0x, v0y, v0z), (v1x, v1y, v1z), (v2x, v2y, v2z)) = triangle
  ray_triangle(
    hit, ox, oy, oz, dx, dy, dz, v0x, v0y, v0z, v1x, v1y, v1z, v2x, v2y, v2z, 0.0F,
    1.0e30F, slack,
  )
}

///|
// The test the engine had for picking, Moller and Trumbore's with u and v taken
// strictly: what a ray on a crease used to be up against
fn strict_meet(origin : Triad, direction : Triad, triangle : Facet) -> Bool {
  let ((ox, oy, oz), (dx, dy, dz)) = (origin, direction)
  let ((v0x, v0y, v0z), (v1x, v1y, v1z), (v2x, v2y, v2z)) = triangle
  let e1x = v1x - v0x
  let e1y = v1y - v0y
  let e1z = v1z - v0z
  let e2x = v2x - v0x
  let e2y = v2y - v0y
  let e2z = v2z - v0z
  let px = dy * e2z - dz * e2y
  let py = dz * e2x - dx * e2z
  let pz = dx * e2y - dy * e2x
  let determinant = e1x * px + e1y * py + e1z * pz
  if determinant > -0.000001F && determinant < 0.000001F {
    return false
  }
  let inverse = 1.0F / determinant
  let tx = ox - v0x
  let ty = oy - v0y
  let tz = oz - v0z
  let u = (tx * px + ty * py + tz * pz) * inverse
  if u < 0.0F || u > 1.0F {
    return false
  }
  let qx = ty * e1z - tz * e1y
  let qy = tz * e1x - tx * e1z
  let qz = tx * e1y - ty * e1x
  let v = (dx * qx + dy * qy + dz * qz) * inverse
  if v < 0.0F || u + v > 1.0F {
    return false
  }
  (e2x * qx + e2y * qy + e2z * qz) * inverse > 0.0F
}

///|
test "a ray meets a triangle from either side where it should" {
  let triangle : Facet = (
    (0.0F, 0.0F, 0.0F),
    (2.0F, 0.0F, 0.0F),
    (0.0F, 2.0F, 0.0F),
  )
  let hit = fresh_hit()
  assert_true(
    cast(hit, (0.5F, 0.5F, 3.0F), (0.0F, 0.0F, -1.0F), triangle, 0.0F, 1.0e30F),
  )
  assert_eq(hit.t, 3.0F)
  assert_true(
    cast(hit, (0.5F, 0.5F, -3.0F), (0.0F, 0.0F, 1.0F), triangle, 0.0F, 1.0e30F),
  )
  assert_eq(hit.t, 3.0F)
  // the parameter is the ray's own, not the unit ray's
  assert_true(
    cast(hit, (0.5F, 0.5F, 3.0F), (0.0F, 0.0F, -2.0F), triangle, 0.0F, 1.0e30F),
  )
  assert_eq(hit.t, 1.5F)
  assert_true((hit.x - 0.5F).abs() < 0.000001F)
  assert_true((hit.y - 0.5F).abs() < 0.000001F)
  assert_true(hit.z.abs() < 0.000001F)
  // the ray that does not aim at it, and the one that aims behind it
  assert_false(
    cast(
      fresh_hit(),
      (0.5F, 0.5F, 3.0F),
      (0.0F, 1.0F, 0.0F),
      triangle,
      0.0F,
      1.0e30F,
    ),
  )
  assert_false(
    cast(
      fresh_hit(),
      (0.5F, 0.5F, 3.0F),
      (0.0F, 0.0F, 1.0F),
      triangle,
      0.0F,
      1.0e30F,
    ),
  )
}

///|
test "an edge and a vertex are inside the triangle, and a step past them is not" {
  let triangle : Facet = (
    (0.0F, 0.0F, 0.0F),
    (2.0F, 0.0F, 0.0F),
    (0.0F, 2.0F, 0.0F),
  )
  let hit = fresh_hit()
  for
    point in [
      (1.0F, 0.0F),
      (1.0F, 1.0F),
      (0.0F, 1.0F),
      (0.0F, 0.0F),
      (2.0F, 0.0F),
      (0.0F, 2.0F),
    ] {
    let (x, y) = point
    assert_true(
      cast(hit, (x, y, 3.0F), (0.0F, 0.0F, -1.0F), triangle, 0.0F, 1.0e30F),
    )
    assert_eq(hit.t, 3.0F)
  }
  for
    point in [
      (-0.0000001F, 0.0F),
      (0.0F, -0.0000001F),
      (1.0000001F, 1.0F),
      (0.25F, 1.7500001F),
    ] {
    let (x, y) = point
    assert_false(
      cast(
        fresh_hit(),
        (x, y, 3.0F),
        (0.0F, 0.0F, -1.0F),
        triangle,
        0.0F,
        1.0e30F,
      ),
    )
  }
}

///|
test "a slack takes a ray up to it outside an edge, and no further" {
  let triangle : Facet = (
    (0.0F, 0.0F, 0.0F),
    (2.0F, 0.0F, 0.0F),
    (0.0F, 2.0F, 0.0F),
  )
  let hit = fresh_hit()
  let down : Triad = (0.0F, 0.0F, -1.0F)
  // a last bit outside the bottom edge: nothing to an exact ray, the edge to the bake
  let hair : Triad = (1.0F, -0.0000001F, 3.0F)
  assert_false(cast(hit, hair, down, triangle, 0.0F, 1.0e30F))
  assert_true(cast_within(hit, hair, down, triangle, 0.00001F))
  assert_true((hit.t - 3.0F).abs() < 0.000001F)
  // a ten-thousandth of the way across is past the slack: the determinant of the
  // triangle is four, and the ray's edge function there is twice its distance
  // from the edge
  let step : Triad = (1.0F, -0.00005F, 3.0F)
  assert_false(cast_within(hit, step, down, triangle, 0.00001F))
  // the corner itself, either way
  let corner : Triad = (0.0F, 0.0F, 3.0F)
  assert_true(cast(hit, corner, down, triangle, 0.0F, 1.0e30F))
  assert_true(cast_within(hit, corner, down, triangle, 0.00001F))
}

///|
test "the hit lies strictly between near and far" {
  let triangle : Facet = (
    (0.0F, 0.0F, 0.0F),
    (2.0F, 0.0F, 0.0F),
    (0.0F, 2.0F, 0.0F),
  )
  let hit = fresh_hit()
  let origin : Triad = (0.5F, 0.5F, 3.0F)
  let direction : Triad = (0.0F, 0.0F, -1.0F)
  assert_true(cast(hit, origin, direction, triangle, 2.9F, 3.1F))
  assert_false(cast(hit, origin, direction, triangle, 3.0F, 3.1F))
  assert_false(cast(hit, origin, direction, triangle, 2.9F, 3.0F))
}

///|
test "a triangle without area and a ray in the plane meet nothing" {
  let hit = fresh_hit()
  let line : Facet = (
    (0.0F, 0.0F, 0.0F),
    (1.0F, 1.0F, 0.0F),
    (2.0F, 2.0F, 0.0F),
  )
  assert_false(
    cast(hit, (0.5F, 0.5F, 3.0F), (0.0F, 0.0F, -1.0F), line, 0.0F, 1.0e30F),
  )
  let point : Facet = (
    (1.0F, 1.0F, 1.0F),
    (1.0F, 1.0F, 1.0F),
    (1.0F, 1.0F, 1.0F),
  )
  assert_false(
    cast(hit, (1.0F, 1.0F, 3.0F), (0.0F, 0.0F, -1.0F), point, 0.0F, 1.0e30F),
  )
  let triangle : Facet = (
    (0.0F, 0.0F, 0.0F),
    (2.0F, 0.0F, 0.0F),
    (0.0F, 2.0F, 0.0F),
  )
  assert_false(
    cast(hit, (-1.0F, 0.5F, 0.0F), (1.0F, 0.0F, 0.0F), triangle, 0.0F, 1.0e30F),
  )
  // a ray without a direction
  assert_false(
    cast(hit, (0.5F, 0.5F, 3.0F), (0.0F, 0.0F, 0.0F), triangle, 0.0F, 1.0e30F),
  )
}

///|
test "a ray along the top face of a box meets the side face on the very edge they share" {
  // the side face x = 3.3541262 of a box a unit and a half out of the grid, as
  // two triangles; a ray lies in the plane of the top face and comes straight
  // across it, onto a point of the edge the top and the side share
  let low : Triad = (
    3.354126214981079F,
    1.7992780208587646F,
    -2.3017351627349854F,
  )
  let near : Triad = (
    3.354126214981079F, 1.7992780208587646F, 0.0976564884185791F,
  )
  let high : Triad = (
    3.354126214981079F, 4.19866943359375F, 0.0976564884185791F,
  )
  let far : Triad = (
    3.354126214981079F,
    4.19866943359375F,
    -2.3017351627349854F,
  )
  let first : Facet = (low, near, high)
  let second : Facet = (low, high, far)
  let left = 2.154430389404297F
  let bottom = 2.998973846435547F
  let back = -1.1020393371582031F
  let half = 1.1996958255767822F
  let hit = fresh_hit()
  let mut strict_neither = 0
  for step in 0..<=64 {
    let across = half * (-1.0F + 2.0F * (Float::from_int(step) / 64.0F))
    let origin : Triad = (left - half, bottom + half, back + across)
    let direction : Triad = (1.0F, 0.0F, 0.0F)
    let met_first = cast(hit, origin, direction, first, 0.0F, 1.0e30F)
    let met_second = cast(hit, origin, direction, second, 0.0F, 1.0e30F)
    assert_true(met_first || met_second)
    assert_true((hit.t - 2.0F * half).abs() < 0.00001F)
    if !strict_meet(origin, direction, first) &&
      !strict_meet(origin, direction, second) {
      strict_neither += 1
    }
  }
  // the strict test let some of these rays through the edge of the box: four of
  // the sixty-five, where they land exactly on the edge
  assert_eq(strict_neither, 4)
}

///|
test "over a square of two triangles every ray inside meets one and none outside does" {
  let lower : Facet = (
    (0.0F, 0.0F, 0.0F),
    (1.0F, 0.0F, 0.0F),
    (1.0F, 1.0F, 0.0F),
  )
  let upper : Facet = (
    (0.0F, 0.0F, 0.0F),
    (1.0F, 1.0F, 0.0F),
    (0.0F, 1.0F, 0.0F),
  )
  let hit = fresh_hit()
  let mut inside = 0
  let mut outside = 0
  for row in -2..<=42 {
    for column in -2..<=42 {
      let x = Float::from_int(column) / 40.0F
      let y = Float::from_int(row) / 40.0F
      let origin : Triad = (x, y, 1.0F)
      let direction : Triad = (0.0F, 0.0F, -1.0F)
      let met_lower = cast(hit, origin, direction, lower, 0.0F, 1.0e30F)
      let met_upper = cast(hit, origin, direction, upper, 0.0F, 1.0e30F)
      if x >= 0.0F && x <= 1.0F && y >= 0.0F && y <= 1.0F {
        inside += 1
        assert_true(met_lower || met_upper)
        assert_true((hit.x - x).abs() < 0.00001F)
        assert_true((hit.y - y).abs() < 0.00001F)
        assert_true(hit.z.abs() < 0.00001F)
        assert_true((hit.t - 1.0F).abs() < 0.0001F)
      } else {
        outside += 1
        assert_false(met_lower)
        assert_false(met_upper)
      }
    }
  }
  assert_eq(inside, 41 * 41)
  assert_eq(outside, 45 * 45 - 41 * 41)
}

///|
test "a ray through the vertex six triangles share meets every one of them" {
  let hit = fresh_hit()
  let mut seen = 0
  for sector in 0..<6 {
    let from = Float::from_int(sector) * 1.0471976F
    let to = Float::from_int(sector + 1) * 1.0471976F
    let p : Triad = (
      Float::from_double(@math.cos(from.to_double())),
      Float::from_double(@math.sin(from.to_double())),
      0.25F,
    )
    let q : Triad = (
      Float::from_double(@math.cos(to.to_double())),
      Float::from_double(@math.sin(to.to_double())),
      0.25F,
    )
    let centre : Triad = (0.0F, 0.0F, 0.25F)
    let sector_triangle : Facet = (centre, p, q)
    // the ray comes down through the centre, which every triangle has as a vertex
    if cast(
        hit,
        (0.0F, 0.0F, 1.0F),
        (0.0F, 0.0F, -1.0F),
        sector_triangle,
        0.0F,
        1.0e30F,
      ) {
      seen += 1
      assert_true((hit.t - 0.75F).abs() < 0.00001F)
    }
  }
  assert_eq(seen, 6)
}

///|
test "a sliver far from the origin is met, and not a step beside it" {
  // the sliver lies in the plane y = 8: half a unit long in x, a ten-thousandth
  // tall in z
  let sliver : Facet = (
    (8.0F, 8.0F, 8.0F),
    (8.5F, 8.0F, 8.0F),
    (8.25F, 8.0F, 8.0001F),
  )
  let hit = fresh_hit()
  // the ray comes down onto a point a third of the way up the sliver
  let x = 8.25F
  let z = 8.0F + 0.0001F / 3.0F
  let straight : Triad = (0.0F, -1.0F, 0.0F)
  assert_true(cast(hit, (x, 9.0F, z), straight, sliver, 0.0F, 1.0e30F))
  assert_true((hit.t - 1.0F).abs() < 0.0001F)
  assert_true((hit.x - x).abs() < 0.00001F)
  assert_true((hit.z - z).abs() < 0.00001F)
  // a sliver's width beside the point, below its long edge, meets nothing
  assert_false(
    cast(fresh_hit(), (x, 9.0F, z - 0.00005F), straight, sliver, 0.0F, 1.0e30F),
  )
}
