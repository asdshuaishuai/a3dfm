///|
pub const ERR_NONE : Int32 = 0

///|
pub const ERR_MALFORMED : Int32 = -1

///|
pub const ERR_UNKNOWN_COMMAND : Int32 = -2

///|
pub const ERR_CAPACITY : Int32 = -3

///|
pub const ERR_NOT_FOUND : Int32 = -4

///|
pub const ERR_INVALID_VALUE : Int32 = -5

///|
pub const ERR_CAMERA : Int32 = -6

///|
pub const ERR_BUSY : Int32 = -7

///|
pub const ERR_SIM_BUDGET : Int32 = -8

///|
pub fn hash_u64(hash : UInt64, value : UInt64) -> UInt64 {
  (hash ^ value) * 10_995_951_162_821UL
}

///|
pub fn hash_vec(hash : UInt64, value : Vec3) -> UInt64 {
  hash_u64(
    hash_u64(
      hash_u64(hash, value.x.reinterpret_as_uint().to_uint64()),
      value.y.reinterpret_as_uint().to_uint64(),
    ),
    value.z.reinterpret_as_uint().to_uint64(),
  )
}

///|
// a world position over the same stream as its 32-bit form: each axis that
// fits an Int32 is the one word it always was, any other is the marker word
// (Int32's least value, never a narrow axis) followed by its low and high words
pub fn hash_vec_l(hash : UInt64, value : Vec3L) -> UInt64 {
  hash_axis(hash_axis(hash_axis(hash, value.x), value.y), value.z)
}

///|
pub fn hash_axis(hash : UInt64, value : Int64) -> UInt64 {
  if value > -2_147_483_648L && value <= 2_147_483_647L {
    hash_u64(hash, value.to_int().reinterpret_as_uint().to_uint64())
  } else {
    let low = (value & 0xFFFF_FFFFL).to_int()
    let high = (value >> 32).to_int()
    hash_u64(
      hash_u64(
        hash_u64(hash, (-2_147_483_648).reinterpret_as_uint().to_uint64()),
        low.reinterpret_as_uint().to_uint64(),
      ),
      high.reinterpret_as_uint().to_uint64(),
    )
  }
}

///|
pub fn scatter_edge_rate(
  rate : Float,
  difference : Float,
  edge : Float,
) -> Float {
  let ratio = difference / edge
  rate / (1.0F + ratio * ratio)
}
