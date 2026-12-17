///|
// Half an ulp of the single and the double precision the host gives a Float and a
// Double, and with them Shewchuk's bounds on the error of an orientation
// determinant: (3 + 16e) e times the two products of a turn, (7 + 56e) e times the
// permanent of a tetrahedron, where e is half an ulp
const ROUND_SINGLE : Double = 5.960464477539063e-8

///|
const ROUND_DOUBLE : Double = 1.1102230246251565e-16

///|
// The order of three points of one plane: 1 when a, b, c turn counter-clockwise,
// -1 when they turn clockwise, 0 when they cannot be told from one line in double
// precision. The determinant is taken in single precision first and stands when it
// is larger than the bound of its own error, which is nearly every call; where it
// is not, a narrow turn looks like the other turn or like none, and it is taken
// again in double precision against the bound that holds there
pub fn orient2d(
  ax : Float,
  ay : Float,
  bx : Float,
  by : Float,
  cx : Float,
  cy : Float,
) -> Int32 {
  let left = (ax - cx) * (by - cy)
  let right = (ay - cy) * (bx - cx)
  let det = left - right
  let bound = (3.0 + 16.0 * ROUND_SINGLE) *
    ROUND_SINGLE *
    (left.abs().to_double() + right.abs().to_double())
  if det.to_double() > bound {
    return 1
  }
  if det.to_double() < -bound {
    return -1
  }
  let wide_left = (ax.to_double() - cx.to_double()) *
    (by.to_double() - cy.to_double())
  let wide_right = (ay.to_double() - cy.to_double()) *
    (bx.to_double() - cx.to_double())
  let wide = wide_left - wide_right
  let wide_bound = (3.0 + 16.0 * ROUND_DOUBLE) *
    ROUND_DOUBLE *
    (wide_left.abs() + wide_right.abs())
  if wide > wide_bound {
    1
  } else if wide < -wide_bound {
    -1
  } else {
    0
  }
}

///|
// The side of the plane through a, b, c that d lies on: 1 on the side the normal
// (b - a) x (c - a) points away from, -1 on the side it points to, 0 when the four
// points cannot be told from one plane in double precision. Filtered the way
// orient2d is
pub fn orient3d(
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
  let adx = ax - dx
  let ady = ay - dy
  let adz = az - dz
  let bdx = bx - dx
  let bdy = by - dy
  let bdz = bz - dz
  let cdx = cx - dx
  let cdy = cy - dy
  let cdz = cz - dz
  let det = adx * (bdy * cdz - bdz * cdy) +
    ady * (bdz * cdx - bdx * cdz) +
    adz * (bdx * cdy - bdy * cdx)
  let bound = (7.0 + 56.0 * ROUND_SINGLE) *
    ROUND_SINGLE *
    permanent(
      adx.abs().to_double(),
      ady.abs().to_double(),
      adz.abs().to_double(),
      bdx.abs().to_double(),
      bdy.abs().to_double(),
      bdz.abs().to_double(),
      cdx.abs().to_double(),
      cdy.abs().to_double(),
      cdz.abs().to_double(),
    )
  if det.to_double() > bound {
    return 1
  }
  if det.to_double() < -bound {
    return -1
  }
  let wadx = ax.to_double() - dx.to_double()
  let wady = ay.to_double() - dy.to_double()
  let wadz = az.to_double() - dz.to_double()
  let wbdx = bx.to_double() - dx.to_double()
  let wbdy = by.to_double() - dy.to_double()
  let wbdz = bz.to_double() - dz.to_double()
  let wcdx = cx.to_double() - dx.to_double()
  let wcdy = cy.to_double() - dy.to_double()
  let wcdz = cz.to_double() - dz.to_double()
  let wide = wadx * (wbdy * wcdz - wbdz * wcdy) +
    wady * (wbdz * wcdx - wbdx * wcdz) +
    wadz * (wbdx * wcdy - wbdy * wcdx)
  let wide_bound = (7.0 + 56.0 * ROUND_DOUBLE) *
    ROUND_DOUBLE *
    permanent(
      wadx.abs(),
      wady.abs(),
      wadz.abs(),
      wbdx.abs(),
      wbdy.abs(),
      wbdz.abs(),
      wcdx.abs(),
      wcdy.abs(),
      wcdz.abs(),
    )
  if wide > wide_bound {
    1
  } else if wide < -wide_bound {
    -1
  } else {
    0
  }
}

///|
// the sum of the six products one factor from each row and each column of the
// three differences: what every term of the determinant is measured against
fn permanent(
  adx : Double,
  ady : Double,
  adz : Double,
  bdx : Double,
  bdy : Double,
  bdz : Double,
  cdx : Double,
  cdy : Double,
  cdz : Double,
) -> Double {
  adx * bdy * cdz +
  adx * bdz * cdy +
  ady * bdx * cdz +
  ady * bdz * cdx +
  adz * bdx * cdy +
  adz * bdy * cdx
}
