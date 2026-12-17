///|
// a Float in [-16, 16) out of an integer hash: repeatable, and with no state kept
fn robust_noise(seed : Int32, stream : Int32) -> Float {
  let mixed = ((seed * 73856093) ^ (stream * 19349663)) * 1103515245
  Float::from_int(mixed & 0xFFFFF) / 32768.0F - 16.0F
}

///|
// the turn in double precision, with the bound that vouches for its sign
fn reference2d(
  ax : Float,
  ay : Float,
  bx : Float,
  by : Float,
  cx : Float,
  cy : Float,
) -> (Double, Double) {
  let left = (ax.to_double() - cx.to_double()) *
    (by.to_double() - cy.to_double())
  let right = (ay.to_double() - cy.to_double()) *
    (bx.to_double() - cx.to_double())
  (left - right, 3.4e-16 * (left.abs() + right.abs()))
}

///|
// the side of a plane in double precision, with the bound that vouches for its sign
fn reference3d(
  ax : Float,
  ay : Float,
  az : Float,
  bx : Float,
  by : Float,
  bz : Float,
  cx : Float,
  cy : Float,
  cz : Float,
  dx : Float,
  dy : Float,
  dz : Float,
) -> (Double, Double) {
  let adx = ax.to_double() - dx.to_double()
  let ady = ay.to_double() - dy.to_double()
  let adz = az.to_double() - dz.to_double()
  let bdx = bx.to_double() - dx.to_double()
  let bdy = by.to_double() - dy.to_double()
  let bdz = bz.to_double() - dz.to_double()
  let cdx = cx.to_double() - dx.to_double()
  let cdy = cy.to_double() - dy.to_double()
  let cdz = cz.to_double() - dz.to_double()
  let det = adx * (bdy * cdz - bdz * cdy) +
    ady * (bdz * cdx - bdx * cdz) +
    adz * (bdx * cdy - bdy * cdx)
  let size = adx.abs() * bdy.abs() * cdz.abs() +
    adx.abs() * bdz.abs() * cdy.abs() +
    ady.abs() * bdx.abs() * cdz.abs() +
    ady.abs() * bdz.abs() * cdx.abs() +
    adz.abs() * bdx.abs() * cdy.abs() +
    adz.abs() * bdy.abs() * cdx.abs()
  (det, 8.0e-15 * size)
}

///|
fn reference_sign(det : Double, bound : Double) -> Int32 {
  if det > bound {
    1
  } else if det < -bound {
    -1
  } else {
    0
  }
}

///|
// 0 when the predicate says what a certain reference says, 1 when it does not,
// 2 when the reference itself cannot tell
fn check_turn(
  ax : Float,
  ay : Float,
  bx : Float,
  by : Float,
  cx : Float,
  cy : Float,
) -> Int32 {
  let (det, bound) = reference2d(ax, ay, bx, by, cx, cy)
  let sign = reference_sign(det, bound)
  let got = orient2d(ax, ay, bx, by, cx, cy)
  if sign == 0 {
    2
  } else if got == sign {
    0
  } else {
    1
  }
}

///|
fn check_side(
  ax : Float,
  ay : Float,
  az : Float,
  bx : Float,
  by : Float,
  bz : Float,
  cx : Float,
  cy : Float,
  cz : Float,
  dx : Float,
  dy : Float,
  dz : Float,
) -> Int32 {
  let (det, bound) = reference3d(ax, ay, az, bx, by, bz, cx, cy, cz, dx, dy, dz)
  let sign = reference_sign(det, bound)
  let got = orient3d(ax, ay, az, bx, by, bz, cx, cy, cz, dx, dy, dz)
  if sign == 0 {
    2
  } else if got == sign {
    0
  } else {
    1
  }
}

///|
test "a turn too narrow for the single precision determinant is read in double precision" {
  // three points a last bit off one line: the single precision determinant of
  // the turn is positive, and the turn is the other way
  let ax = 1.0345802307128906F
  let ay = 0.5172901153564453F
  let bx = 0.7673377394676208F
  let by = 0.3836688697338104F
  let cx = -0.6589623689651489F
  let cy = -0.3294811546802521F
  let narrow = (ax - cx) * (by - cy) - (ay - cy) * (bx - cx)
  assert_true(narrow > 0.0F)
  assert_eq(orient2d(ax, ay, bx, by, cx, cy), -1)
  // four points a last bit off one plane: the single precision determinant of
  // the side is negative, and d is on the other side
  let pax = 1.0976474285125732F
  let pay = 0.8455191850662231F
  let paz = -0.9316455721855164F
  let pbx = 1.5090563297271729F
  let pby = 1.1383603811264038F
  let pbz = -0.9248073697090149F
  let pcx = 1.14816153049469F
  let pcy = 1.0258240699768066F
  let pcz = -1.8469407558441162F
  let pdx = 0.6940328478813171F
  let pdy = 0.7788124084472656F
  let pdz = -2.338343381881714F
  let adx = pax - pdx
  let ady = pay - pdy
  let adz = paz - pdz
  let bdx = pbx - pdx
  let bdy = pby - pdy
  let bdz = pbz - pdz
  let cdx = pcx - pdx
  let cdy = pcy - pdy
  let cdz = pcz - pdz
  let flat = adx * (bdy * cdz - bdz * cdy) +
    ady * (bdz * cdx - bdx * cdz) +
    adz * (bdx * cdy - bdy * cdx)
  assert_true(flat < 0.0F)
  assert_eq(
    orient3d(pax, pay, paz, pbx, pby, pbz, pcx, pcy, pcz, pdx, pdy, pdz),
    1,
  )
}

///|
test "the turns and the sides of planes whose determinants are whole numbers" {
  assert_eq(orient2d(0.0F, 0.0F, 1.0F, 0.0F, 1.0F, 1.0F), 1)
  assert_eq(orient2d(0.0F, 0.0F, 1.0F, 1.0F, 1.0F, 0.0F), -1)
  assert_eq(orient2d(0.0F, 0.0F, 1.0F, 1.0F, 2.0F, 2.0F), 0)
  assert_eq(orient2d(3.0F, -5.0F, 3.0F, -5.0F, 3.0F, -5.0F), 0)
  assert_eq(orient2d(0.0F, 0.0F, 0.1F, 0.2F, 0.3F, 0.6F), 0)
  // d behind the plane of a, b, c, seen from the tip of that plane's normal
  assert_eq(
    orient3d(
      0.0F, 0.0F, 1.0F, 0.0F, 1.0F, 0.0F, 1.0F, 0.0F, 0.0F, 0.0F, 0.0F, 0.0F,
    ),
    -1,
  )
  assert_eq(
    orient3d(
      0.0F, 0.0F, 1.0F, 0.0F, 1.0F, 0.0F, 1.0F, 0.0F, 0.0F, 0.0F, 0.0F, 3.0F,
    ),
    1,
  )
  assert_eq(
    orient3d(
      1.0F, 1.0F, 1.0F, 2.0F, 1.0F, 0.0F, 0.0F, 1.0F, 2.0F, 1.0F, 0.0F, 1.0F,
    ),
    0,
  )
}

///|
test "wherever the double precision reference is certain, the predicates say what it says" {
  let mut wrong = 0
  for sample in 0..<20000 {
    // four points off the street: the reference is always certain there, and
    // always obeyed
    let ax = robust_noise(1, sample * 12)
    let ay = robust_noise(1, sample * 12 + 1)
    let az = robust_noise(1, sample * 12 + 2)
    let bx = robust_noise(1, sample * 12 + 3)
    let by = robust_noise(1, sample * 12 + 4)
    let bz = robust_noise(1, sample * 12 + 5)
    let cx = robust_noise(1, sample * 12 + 6)
    let cy = robust_noise(1, sample * 12 + 7)
    let cz = robust_noise(1, sample * 12 + 8)
    let dx = robust_noise(1, sample * 12 + 9)
    let dy = robust_noise(1, sample * 12 + 10)
    let dz = robust_noise(1, sample * 12 + 11)
    assert_eq(check_side(ax, ay, az, bx, by, bz, cx, cy, cz, dx, dy, dz), 0)
    assert_eq(check_turn(ax, ay, bx, by, cx, cy), 0)
    // four points of one plane, each a last bit off it where it was built: the
    // plane through p that u and v span, with a, b, c and d on it
    let step = Float::from_int(sample % 17) / 16.0F
    let px = robust_noise(2, sample * 9)
    let py = robust_noise(2, sample * 9 + 1)
    let pz = robust_noise(2, sample * 9 + 2)
    let ux = robust_noise(2, sample * 9 + 3)
    let uy = robust_noise(2, sample * 9 + 4)
    let uz = robust_noise(2, sample * 9 + 5)
    let vx = robust_noise(2, sample * 9 + 6)
    let vy = robust_noise(2, sample * 9 + 7)
    let vz = robust_noise(2, sample * 9 + 8)
    let wide_a = (
      px + ux * step + vx * 0.75F,
      py + uy * step + vy * 0.75F,
      pz + uz * step + vz * 0.75F,
    )
    let wide_b = (
      px + ux * 0.75F + vx * step,
      py + uy * 0.75F + vy * step,
      pz + uz * 0.75F + vz * step,
    )
    let wide_c = (px, py, pz)
    let wide_d = (px - ux * step, py - uy * step, pz - uz * step)
    let (ax0, ay0, az0) = wide_a
    let (bx0, by0, bz0) = wide_b
    let (cx0, cy0, cz0) = wide_c
    let (dx0, dy0, dz0) = wide_d
    // the reference gives up on the ones that came out exactly one plane
    assert_true(
      check_side(ax0, ay0, az0, bx0, by0, bz0, cx0, cy0, cz0, dx0, dy0, dz0) !=
      1,
    )
    // three points of one line in the plane z = 0: the line through t in the
    // direction of (1, 0.5), with c a last bit off it where it was built
    let tx = robust_noise(3, sample * 2)
    let ty = robust_noise(3, sample * 2 + 1)
    let along_a = robust_noise(3, sample * 2 + 40000) * 0.25F
    let along_c = robust_noise(3, sample * 2 + 60000) * 0.25F
    let ax1 = tx
    let ay1 = ty
    let bx1 = tx + along_a
    let by1 = ty + along_a * 0.5F
    let cx1 = tx + along_c
    let cy1 = ty + along_c * 0.5F
    assert_true(check_turn(ax1, ay1, bx1, by1, cx1, cy1) != 1)
    // what the single precision determinant alone makes of them
    let adx = ax0 - dx0
    let ady = ay0 - dy0
    let adz = az0 - dz0
    let bdx = bx0 - dx0
    let bdy = by0 - dy0
    let bdz = bz0 - dz0
    let cdx = cx0 - dx0
    let cdy = cy0 - dy0
    let cdz = cz0 - dz0
    let flat = adx * (bdy * cdz - bdz * cdy) +
      ady * (bdz * cdx - bdx * cdz) +
      adz * (bdx * cdy - bdy * cdx)
    let turned = (ax1 - cx1) * (by1 - cy1) - (ay1 - cy1) * (bx1 - cx1)
    let side_got = orient3d(
      ax0, ay0, az0, bx0, by0, bz0, cx0, cy0, cz0, dx0, dy0, dz0,
    )
    let turn_got = orient2d(ax1, ay1, bx1, by1, cx1, cy1)
    if (flat > 0.0F && side_got < 0) ||
      (flat < 0.0F && side_got > 0) ||
      (turned > 0.0F && turn_got < 0) ||
      (turned < 0.0F && turn_got > 0) {
      wrong += 1
    }
  }
  // the single precision sign alone is wrong now and then: the filter is not for nothing
  assert_true(wrong > 0)
}
