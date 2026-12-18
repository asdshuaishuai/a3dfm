///|
// A and B at a node, integrated again from the GGX microsurface with fewer
// samples than the table was frozen with: enough to tell the frozen bytes
// from a wrong table
fn split_node(mu : Float, alpha : Float, samples : Int32) -> (Float, Float) {
  let vx = (1.0F - mu * mu).sqrt()
  let a2 = alpha * alpha
  let mut a = 0.0F
  let mut b = 0.0F
  for i in 0..<samples {
    let mut t = i + 1
    let mut u1 = 0.0F
    let mut f = 0.5F
    while t > 0 {
      if (t & 1) == 1 {
        u1 = u1 + f
      }
      t = t >> 1
      f = f * 0.5F
    }
    let u2 = (Float::from_int(i) + 0.5F) / Float::from_int(samples)
    let ct = ((1.0F - u2) / (u2 * (a2 - 1.0F) + 1.0F)).sqrt()
    let st = (1.0F - ct * ct).sqrt()
    let phi = 6.283185307F * u1
    // the view lies in the xz plane, so the half vector's y reaches nothing
    let hx = st * Float::from_double(@math.cos(phi.to_double()))
    let hv = hx * vx + ct * mu
    if hv <= 0.0F {
      continue
    }
    let lz = 2.0F * hv * ct - mu
    if lz <= 0.0F {
      continue
    }
    let lam_v = ((1.0F + a2 * (1.0F - mu * mu) / (mu * mu)).sqrt() - 1.0F) *
      0.5F
    let lam_l = ((1.0F + a2 * (1.0F - lz * lz) / (lz * lz)).sqrt() - 1.0F) *
      0.5F
    let weight = hv / ((1.0F + lam_v + lam_l) * mu * ct)
    let one = 1.0F - hv
    let c5 = one * one * one * one * one
    a = a + (1.0F - c5) * weight
    b = b + c5 * weight
  }
  (a / Float::from_int(samples), b / Float::from_int(samples))
}

///|
test "the frozen split-sum table is the microsurface's: integrated again at eight nodes, and right at its edges" {
  let table = brdf_split_table()
  let node = fn(row : Int32, column : Int32) -> (Float, Float) {
    let at = (row * BRDF_TABLE_SIDE + column) * 4
    (
      Float::from_int((table[at] << 8) | table[at + 1]) / 65535.0F,
      Float::from_int((table[at + 2] << 8) | table[at + 3]) / 65535.0F,
    )
  }
  assert_eq(table.length(), BRDF_TABLE_SIDE * BRDF_TABLE_SIDE * 4)
  // the horizon reflects everything, whatever the roughness
  for column in 0..<BRDF_TABLE_SIDE {
    let (a, b) = node(0, column)
    assert_eq(a, 1.0F)
    assert_eq(b, 0.0F)
  }
  // the mirror column is Schlick's Fresnel at the macro normal
  for row in [4, 11, 19, 27, 31] {
    let mu = Float::from_int(row) / 31.0F
    let one = 1.0F - mu
    let edge = one * one * one * one * one
    let (a, b) = node(row, 0)
    assert_true((a - (1.0F - edge)).abs() < 2.0F / 65535.0F)
    assert_true((b - edge).abs() < 2.0F / 65535.0F)
  }
  // a white microsurface returns 31% of the light at full roughness head on
  // (the research's first reading), and 59% of it seen from 75 degrees there
  let (smooth, smooth_b) = node(31, 31)
  assert_true(smooth + smooth_b > 0.29F && smooth + smooth_b < 0.32F)
  let (grazing, grazing_b) = node(8, 31)
  assert_true(grazing + grazing_b > 0.55F && grazing + grazing_b < 0.63F)
  // integrated again: within three hundredths of the frozen bytes
  for (row, column) in [(8, 8), (8, 24), (15, 12), (22, 16), (27, 27), (31, 31)] {
    let mu = Float::from_int(row) / 31.0F
    let root = Float::from_int(column) / 31.0F
    let (a, b) = split_node(mu, root * root, 1 << 13)
    let (frozen_a, frozen_b) = node(row, column)
    if (a - frozen_a).abs() >= 0.03F {
      fail("row \{row} column \{column}: A \{a} against \{frozen_a}")
    }
    if (b - frozen_b).abs() >= 0.03F {
      fail("row \{row} column \{column}: B \{b} against \{frozen_b}")
    }
  }
}
