///|
test "the writers into kept floats give what the allocating ones gave, bit for bit" {
  let cases : Array[(Vec3, Vec3, Vec3)] = [
    (Vec3::zero(), Vec3::{ x: ONE, y: ONE, z: ONE, }, Vec3::zero()),
    (
      Vec3::{ x: ONE, y: -2 * ONE, z: 0, },
      Vec3::{ x: 2 * ONE, y: ONE, z: ONE, },
      Vec3::zero(),
    ),
    (
      Vec3::zero(),
      Vec3::{ x: ONE / 2, y: 3 * ONE, z: ONE / 4, },
      Vec3::{ x: PI / 2, y: PI / 6, z: -PI / 3, },
    ),
    (
      Vec3::{ x: 3, y: 65535, z: -ONE / 7, },
      Vec3::{ x: ONE / 16, y: 16 * ONE, z: ONE, },
      Vec3::{ x: -PI, y: PI / 4, z: PI, },
    ),
    (Vec3::zero(), Vec3::{ x: 0, y: ONE, z: ONE, }, Vec3::zero()),
    (Vec3::zero(), Vec3::zero(), Vec3::zero()),
  ]
  let taken : FixedArray[Int32] = [0, 4, 8, 1, 5, 9, 2, 6, 10]
  for placed in cases {
    // the matrix the way it was made before the writer: a rotation array, then a matrix over it
    let reference = trs_matrix(
      rotation_matrix(angle(placed.2.x), angle(placed.2.y), angle(placed.2.z)),
      fixed_float(placed.1.x),
      fixed_float(placed.1.y),
      fixed_float(placed.1.z),
      fixed_float(placed.0.x),
      fixed_float(placed.0.y),
      fixed_float(placed.0.z),
    )
    let written = FixedArray::make(16, 0.0F)
    write_trs_q(written, placed.0, placed.1, placed.2)
    let made = Mat4::from_trs_q(placed.0, placed.1, placed.2)
    for index in 0..<16 {
      assert_eq(
        written[index].reinterpret_as_int(),
        reference.values[index].reinterpret_as_int(),
      )
      assert_eq(
        made.values[index].reinterpret_as_int(),
        reference.values[index].reinterpret_as_int(),
      )
    }
    // the normal matrix against the inverse its nine floats are taken from
    let out = FixedArray::make(9, 0.0F)
    reference.normal_matrix_into(out)
    match reference.inverse() {
      Some(inverse) =>
        for index in 0..<9 {
          assert_eq(
            out[index].reinterpret_as_int(),
            inverse.values[taken[index]].reinterpret_as_int(),
          )
        }
      None =>
        for index in 0..<9 {
          assert_eq(
            out[index].reinterpret_as_int(),
            (if index % 4 == 0 { 1.0F } else { 0.0F }).reinterpret_as_int(),
          )
        }
    }
  }
}
