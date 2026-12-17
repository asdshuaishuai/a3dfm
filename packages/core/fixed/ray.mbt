///|
// What a ray meets: the parameter along it, and the point, in the space the ray
// and the triangle were given in
pub(all) struct RayHit {
  mut t : Float
  mut x : Float
  mut y : Float
  mut z : Float
}

///|
// Four ulps at the scale of an edge: what the rounding of a translation and of a
// shear may move an edge function by, relative to the product of the magnitudes
// of the edge's two vertices
const EDGE_ROUNDING : Float = 2.384185791015625e-7

///|
// The edge function of the edge a -> b for a ray along z, as its origin sees
// it: what the three edge tests of a triangle are made of. Each edge is judged
// on its own, from the ray and the edge's two vertices only, so that two
// triangles sharing an edge judge it identically whichever of them the ray is
// tested against.
//
// First in single precision on the translated and sheared vertices, which stands
// when the value is larger than `bound`, the rounding of those vertices times the
// magnitudes of the edge's two ends. A value within it is taken again in double
// precision from the vertices as they were given: their differences from the
// origin are exact there, and the sign of the edge is then the sign of the exact
// one, as far as the rounding of the shear. That is what tells a ray passing the
// width of a rounding from an edge from one landing on it
fn ray_edge_z(
  ox : Float,
  oy : Float,
  oz : Float,
  shear_x : Float,
  shear_y : Float,
  ax : Float,
  ay : Float,
  az : Float,
  bx : Float,
  by : Float,
  bz : Float,
  sheared_ax : Float,
  sheared_ay : Float,
  sheared_bx : Float,
  sheared_by : Float,
  bound : Double,
) -> Double {
  let edge = sheared_ax * sheared_by - sheared_ay * sheared_bx
  if edge.abs().to_double() > bound {
    return edge.to_double()
  }
  let a2 = az.to_double() - oz.to_double()
  let b2 = bz.to_double() - oz.to_double()
  let wide_shear_x = shear_x.to_double()
  let wide_shear_y = shear_y.to_double()
  let wide_ax = ax.to_double() - ox.to_double() - wide_shear_x * a2
  let wide_ay = ay.to_double() - oy.to_double() - wide_shear_y * a2
  let wide_bx = bx.to_double() - ox.to_double() - wide_shear_x * b2
  let wide_by = by.to_double() - oy.to_double() - wide_shear_y * b2
  wide_ax * wide_by - wide_ay * wide_bx
}

///|
// ray_triangle for a ray whose z is its largest component and is positive, with
// the ray, the triangle and the point met written in the coordinates that choice
// gives; ray_triangle brings every ray to this one
fn ray_hit_z(
  hit : RayHit,
  ox : Float,
  oy : Float,
  oz : Float,
  dx : Float,
  dy : Float,
  dz : Float,
  v0x : Float,
  v0y : Float,
  v0z : Float,
  v1x : Float,
  v1y : Float,
  v1z : Float,
  v2x : Float,
  v2y : Float,
  v2z : Float,
  near : Float,
  far : Float,
  slack : Float,
) -> Bool {
  if dz == 0.0F {
    return false
  }
  let shear_x = dx / dz
  let shear_y = dy / dz
  let scale = 1.0F / dz
  let az = v0z - oz
  let bz = v1z - oz
  let cz = v2z - oz
  let ax = v0x - ox - shear_x * az
  let ay = v0y - oy - shear_y * az
  let bx = v1x - ox - shear_x * bz
  let by = v1y - oy - shear_y * bz
  let cx = v2x - ox - shear_x * cz
  let cy = v2y - oy - shear_y * cz
  // what a rounding of a vertex is next to it: its translated and sheared size,
  // with what the shear could have moved in from the axis the ray was brought to
  let reach = shear_x.abs() + shear_y.abs()
  let extent_a = ax.abs() + ay.abs() + reach * az.abs()
  let extent_b = bx.abs() + by.abs() + reach * bz.abs()
  let extent_c = cx.abs() + cy.abs() + reach * cz.abs()
  // the edge functions: the first is the edge v1 -> v2, and weighs v0
  let first = ray_edge_z(
    ox,
    oy,
    oz,
    shear_x,
    shear_y,
    v1x,
    v1y,
    v1z,
    v2x,
    v2y,
    v2z,
    bx,
    by,
    cx,
    cy,
    (EDGE_ROUNDING * extent_b * extent_c).to_double(),
  )
  let second = ray_edge_z(
    ox,
    oy,
    oz,
    shear_x,
    shear_y,
    v2x,
    v2y,
    v2z,
    v0x,
    v0y,
    v0z,
    cx,
    cy,
    ax,
    ay,
    (EDGE_ROUNDING * extent_c * extent_a).to_double(),
  )
  let third = ray_edge_z(
    ox,
    oy,
    oz,
    shear_x,
    shear_y,
    v0x,
    v0y,
    v0z,
    v1x,
    v1y,
    v1z,
    ax,
    ay,
    bx,
    by,
    (EDGE_ROUNDING * extent_a * extent_b).to_double(),
  )
  let det = first + second + third
  // a ray of no length scales to nothing finite: a value that compares with
  // nothing is no determinant and no hit
  if !(det > 0.0 || det < 0.0) {
    return false
  }
  // The determinant is twice the area the triangle has across the ray. A ray
  // within a rounding of the triangle's plane gives an area at the scale of the
  // rounding times the square of the triangle's magnitude, and where it crosses
  // that plane is not a place but a drift: the ray a vertex of a lathe's seam
  // sends along the cap it stands on is one. The old tests dropped a ray whose
  // determinant was under a fixed 1e-7 for the same reason; this is that bound
  // with the triangle's own size in it
  let mut extent = extent_a
  if extent_b > extent {
    extent = extent_b
  }
  if extent_c > extent {
    extent = extent_c
  }
  if det.abs() <= (EDGE_ROUNDING * extent * extent).to_double() {
    return false
  }
  // an edge function within the slack of the determinant is an edge the ray is on
  let limit = slack.to_double() * det.abs()
  let outside = (first > limit || second > limit || third > limit) &&
    (first < -limit || second < -limit || third < -limit)
  if outside {
    return false
  }
  let scaled_a = (scale * az).to_double()
  let scaled_b = (scale * bz).to_double()
  let scaled_c = (scale * cz).to_double()
  let t = Float::from_double(
    (first * scaled_a + second * scaled_b + third * scaled_c) / det,
  )
  // a t that compares with nothing is no hit either
  if !(t > near && t < far) {
    return false
  }
  let weight1 = Float::from_double(second / det)
  let weight2 = Float::from_double(third / det)
  hit.t = t
  hit.x = v0x + (v1x - v0x) * weight1 + (v2x - v0x) * weight2
  hit.y = v0y + (v1y - v0y) * weight1 + (v2y - v0y) * weight2
  hit.z = v0z + (v1z - v0z) * weight1 + (v2z - v0z) * weight2
  true
}

///|
// Whether the ray from (ox, oy, oz) along (dx, dy, dz) meets the triangle v0 v1 v2
// on either face, strictly between `near` and `far` along the ray; what it meets
// goes into `hit`. The ray is brought to the unit ray along z by a translation, a
// permutation and a shear, and the triangle is then three edge tests in the plane
// (Woop et al., 2013): two triangles that share an edge judge it by the same
// value, so a ray lands on one side of it for both. With no slack an edge the ray
// lands on counts as inside the triangle and nothing past an edge does: that is
// what picking wants, where a ray on a crease used to pass through both of its
// faces. A slack of s takes a ray up to s of the triangle's extent outside an
// edge for a hit, as the bake always had it: a ray that lands on a vertex by the
// symmetry of a mesh (every normal of a torus's tube goes through the vertex
// opposite it) must not slip past it on the width of a last bit.
//
// The permutation takes the axis the direction is largest along for z, and the
// other two in a cycling order, swapped when the ray goes the other way, so that
// a triangle's winding is kept whichever way the ray runs; it is chosen here
// once, and the hit is written back in the ray's own coordinates
pub fn ray_triangle(
  hit : RayHit,
  ox : Float,
  oy : Float,
  oz : Float,
  dx : Float,
  dy : Float,
  dz : Float,
  v0x : Float,
  v0y : Float,
  v0z : Float,
  v1x : Float,
  v1y : Float,
  v1z : Float,
  v2x : Float,
  v2y : Float,
  v2z : Float,
  near : Float,
  far : Float,
  slack : Float,
) -> Bool {
  let largest = dx.abs()
  let wider = dy.abs()
  let widest = dz.abs()
  let mut met = false
  // x is z: (X, Y, Z) is (y, z, x), or (z, y, x) the other way
  if wider <= largest && widest <= largest {
    if dx >= 0.0F {
      met = ray_hit_z(
        hit, oy, oz, ox, dy, dz, dx, v0y, v0z, v0x, v1y, v1z, v1x, v2y, v2z, v2x,
        near, far, slack,
      )
      if met {
        let x = hit.z
        let y = hit.x
        let z = hit.y
        hit.x = x
        hit.y = y
        hit.z = z
      }
    } else {
      met = ray_hit_z(
        hit, oz, oy, ox, dz, dy, dx, v0z, v0y, v0x, v1z, v1y, v1x, v2z, v2y, v2x,
        near, far, slack,
      )
      if met {
        let x = hit.z
        let z = hit.x
        hit.x = x
        hit.z = z
      }
    }
  } else if widest > wider {
    // z is z: (x, y, z), or (y, x, z) the other way
    if dz >= 0.0F {
      met = ray_hit_z(
        hit, ox, oy, oz, dx, dy, dz, v0x, v0y, v0z, v1x, v1y, v1z, v2x, v2y, v2z,
        near, far, slack,
      )
    } else {
      met = ray_hit_z(
        hit, oy, ox, oz, dy, dx, dz, v0y, v0x, v0z, v1y, v1x, v1z, v2y, v2x, v2z,
        near, far, slack,
      )
      if met {
        let x = hit.y
        let y = hit.x
        hit.x = x
        hit.y = y
      }
    }
  } else if dy >= 0.0F {
    // y is z: (X, Y, Z) is (z, x, y), or (x, z, y) the other way
    met = ray_hit_z(
      hit, oz, ox, oy, dz, dx, dy, v0z, v0x, v0y, v1z, v1x, v1y, v2z, v2x, v2y, near,
      far, slack,
    )
    if met {
      let x = hit.y
      let y = hit.z
      let z = hit.x
      hit.x = x
      hit.y = y
      hit.z = z
    }
  } else {
    met = ray_hit_z(
      hit, ox, oz, oy, dx, dz, dy, v0x, v0z, v0y, v1x, v1z, v1y, v2x, v2z, v2y, near,
      far, slack,
    )
    if met {
      let y = hit.z
      let z = hit.y
      hit.y = y
      hit.z = z
    }
  }
  met
}
