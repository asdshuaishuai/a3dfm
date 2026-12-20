///|
// The engine's own double-precision sine, cosine, tangent, exponent, arc tangent, arc
// sine and arc cosine. On a wasm target the toolchain already answers them inside the
// module; on a JS engine, or on a native build, the host would answer them with its own
// library, and whatever they build a hash from would be the host's as well. These follow
// fdlibm, the source both the module's and V8's functions are ports of, so every target
// gives the same bits: softmath_tests_module.mbt sweeps them against the module's, and
// softmath_tests.mbt against values fdlibm is known to give. Nothing else in the engine
// calls them; the d functions that softmath_ported.mbt and softmath_module.mbt choose
// between are what the engine calls.
//
// Adapted from fdlibm (http://www.netlib.org/fdlibm): e_rem_pio2.c, k_rem_pio2.c,
// k_sin.c, k_cos.c, k_tan.c, e_exp.c, s_atan.c, e_atan2.c, e_asin.c and e_acos.c.
//
// Copyright (C) 1993, 2004 Sun Microsystems, Inc. All rights reserved.
// Developed at SunSoft, a Sun Microsystems, Inc. business.
// Permission to use, copy, modify, and distribute this software is freely granted, provided that this notice is preserved.

///|
// the quiet NaN every not-a-number result is, whoever evaluates it
fn soft_nan() -> Double {
  soft_words(0x7FF80000U, 0)
}

///|
fn soft_high(x : Double) -> UInt32 {
  (x.reinterpret_as_uint64() >> 32).to_uint()
}

///|
fn soft_low(x : Double) -> UInt32 {
  x.reinterpret_as_uint64().to_uint()
}

///|
fn soft_with_low(x : Double, low : UInt32) -> Double {
  let kept = x.reinterpret_as_uint64() & 0xFFFF_FFFF_0000_0000UL
  (kept | low.to_uint64()).reinterpret_as_double()
}

///|
fn soft_with_high(x : Double, high : UInt32) -> Double {
  let kept = x.reinterpret_as_uint64() & 0xFFFF_FFFFUL
  (kept | (high.to_uint64() << 32)).reinterpret_as_double()
}

///|
fn soft_words(high : UInt32, low : UInt32) -> Double {
  ((high.to_uint64() << 32) | low.to_uint64()).reinterpret_as_double()
}

///|
// x times 2^n, exact, and rounded once where the result is subnormal (scalbn)
fn soft_scalbn(x : Double, exp : Int32) -> Double {
  let mut n = exp
  let mut y = x
  if n > 1023 {
    y *= 0x1.0p1023
    n -= 1023
    if n > 1023 {
      y *= 0x1.0p1023
      n -= 1023
      if n > 1023 {
        n = 1023
      }
    }
  } else if n < -1022 {
    y *= 0x1.0p-1022 * 0x1.0p53
    n += 1022 - 53
    if n < -1022 {
      y *= 0x1.0p-1022 * 0x1.0p53
      n += 1022 - 53
      if n < -1022 {
        n = -1022
      }
    }
  }
  y * soft_words((0x3ff + n).reinterpret_as_uint() << 20, 0)
}

///|
const SOFT_PI_OVER_4 : Double = 0.785398163397448309616

///|
// pi/2 in three heads and tails: 33 bits, then 33 more, then 53 more
const SOFT_PIO2_1 : Double = 1.57079632673412561417e+00 // 0x3FF921FB, 0x54400000

///|
const SOFT_PIO2_1T : Double = 6.07710050650619224932e-11 // 0x3DD0B461, 0x1A626331

///|
const SOFT_PIO2_2 : Double = 6.07710050630396597660e-11 // 0x3DD0B461, 0x1A600000

///|
const SOFT_PIO2_2T : Double = 2.02226624879595063169e-21 // 0x3BA3198A, 0x2E037073

///|
const SOFT_PIO2_3 : Double = 2.02226624871116645580e-21 // 0x3BA3198A, 0x2E000000

///|
const SOFT_PIO2_3T : Double = 8.47842766036889956997e-32 // 0x397B839A, 0x252049C1

///|
const SOFT_INV_PIO2 : Double = 6.36619772367581382433e-01 // 0x3FE45F30, 0x6DC9C883

///|
const SOFT_TWO24 : Double = 16777216.0 // 0x41700000, 0x00000000

///|
// 2/pi in 24-bit digits, most significant first
let soft_two_over_pi : FixedArray[Int32] = (
  [
    0xA2F983, 0x6E4E44, 0x1529FC, 0x2757D1, 0xF534DD, 0xC0DB62, 0x95993C, 0x439041,
    0xFE5163, 0xABDEBB, 0xC561B7, 0x246E3A, 0x424DD2, 0xE00649, 0x2EEA09, 0xD1921C,
    0xFE1DEB, 0x1CB129, 0xA73EE8, 0x8235F5, 0x2EBB44, 0x84E99C, 0x7026B4, 0x5F7E41,
    0x3991D6, 0x398353, 0x39F49C, 0x845F8B, 0xBDF928, 0x3B1FF8, 0x97FFDE, 0x05980F,
    0xEF2F11, 0x8B5A0A, 0x6D1F6D, 0x367ECF, 0x27CB09, 0xB74F46, 0x3F669E, 0x5FEA2D,
    0x7527BA, 0xC7EBE5, 0xF17B3D, 0x0739F7, 0x8A5292, 0xEA6BFB, 0x5FB11F, 0x8D5D08,
    0x560330, 0x46FC7B, 0x6BABF0, 0xCFBC20, 0x9AF436, 0x1DA9E3, 0x91615E, 0xE61B08,
    0x659985, 0x5F14A0, 0x68408D, 0xFFD880, 0x4D7327, 0x310606, 0x1556CA, 0x73A8C9,
    0x60E27B, 0xC08C6B,
  ] : FixedArray[Int32])

///|
// pi/2 as a product of 24-bit chunks, least significant first
let soft_pi_over_2 : FixedArray[Double] = (
  [
    1.57079625129699707031e+00, // 0x3FF921FB, 0x40000000
     7.54978941586159635335e-08, // 0x3E74442D, 0x00000000
     5.39030252995776476554e-15, // 0x3CF84698, 0x80000000
     3.28200341580791294123e-22, // 0x3B78CC51, 0x60000000
     1.27065575308067607349e-29, // 0x39F01B83, 0x80000000
     1.22933308981111328932e-36, // 0x387A2520, 0x40000000
     2.73370053816464559624e-44, // 0x36E38222, 0x80000000
     2.16741683877804819444e-51, // 0x3569F31D, 0x00000000
  ] : FixedArray[Double])

///|
// the high word of the first 32 multiples of pi/2, where the first reduction alone is
// not enough
let soft_npio2_hw : FixedArray[Int32] = (
  [
    0x3FF921FB, 0x400921FB, 0x4012D97C, 0x401921FB, 0x401F6A7A, 0x4022D97C, 0x4025FDBB,
    0x402921FB, 0x402C463A, 0x402F6A7A, 0x4031475C, 0x4032D97C, 0x40346B9C, 0x4035FDBB,
    0x40378FDB, 0x403921FB, 0x403AB41B, 0x403C463A, 0x403DD85A, 0x403F6A7A, 0x40407E4C,
    0x4041475C, 0x4042106C, 0x4042D97C, 0x4043A28C, 0x40446B9C, 0x404534AC, 0x4045FDBB,
    0x4046C6CB, 0x40478FDB, 0x404858EB, 0x404921FB,
  ] : FixedArray[Int32])

///|
priv struct SoftReduced {
  mut head : Double
  mut tail : Double
}

///|
// x modulo pi/2 into (head, tail) and the quotient n: sin(x) = sin(head) cos(n pi/2) + ...,
// so n mod 4 picks the kernel and its sign. A head alone up to 3pi/4, three subtractions
// up to 2^19 pi/2, and beyond that the full product of pi/2 against the leading digits of x
fn soft_reduce(x : Double, reduced : SoftReduced) -> Int32 {
  let hx = soft_high(x).reinterpret_as_int()
  let ix = hx & 0x7fffffff
  if ix <= 0x3fe921fb {
    reduced.head = x
    reduced.tail = 0.0
    return 0
  }
  if ix < 0x4002d97c {
    if hx > 0 {
      let mut z = x - SOFT_PIO2_1
      if ix != 0x3ff921fb {
        reduced.head = z - SOFT_PIO2_1T
        reduced.tail = z - reduced.head - SOFT_PIO2_1T
      } else {
        z -= SOFT_PIO2_2
        reduced.head = z - SOFT_PIO2_2T
        reduced.tail = z - reduced.head - SOFT_PIO2_2T
      }
      return 1
    } else {
      let mut z = x + SOFT_PIO2_1
      if ix != 0x3ff921fb {
        reduced.head = z + SOFT_PIO2_1T
        reduced.tail = z - reduced.head + SOFT_PIO2_1T
      } else {
        z += SOFT_PIO2_2
        reduced.head = z + SOFT_PIO2_2T
        reduced.tail = z - reduced.head + SOFT_PIO2_2T
      }
      return -1
    }
  }
  if ix <= 0x413921fb {
    let t = x.abs()
    let n = (t * SOFT_INV_PIO2 + 0.5).to_int()
    let times = n.to_double()
    let mut r = t - times * SOFT_PIO2_1
    let mut w = times * SOFT_PIO2_1T
    if n < 32 && ix != soft_npio2_hw[n - 1] {
      reduced.head = r - w
    } else {
      reduced.head = r - w
      let top = ix >> 20
      let mut lost = top -
        ((soft_high(reduced.head).reinterpret_as_int() >> 20) & 0x7ff)
      if lost > 16 {
        // the second subtraction, good to 118 bits
        let t = r
        w = times * SOFT_PIO2_2
        r = t - w
        w = times * SOFT_PIO2_2T - (t - r - w)
        reduced.head = r - w
        lost = top -
          ((soft_high(reduced.head).reinterpret_as_int() >> 20) & 0x7ff)
        if lost > 49 {
          // the third, good to 151 bits
          let t = r
          w = times * SOFT_PIO2_3
          r = t - w
          w = times * SOFT_PIO2_3T - (t - r - w)
          reduced.head = r - w
        }
      }
    }
    reduced.tail = r - reduced.head - w
    if hx > 0 {
      return n
    } else {
      reduced.head = -reduced.head
      reduced.tail = -reduced.tail
      return -n
    }
  }

  // every larger argument
  if ix >= 0x7ff00000 {
    // infinite or not a number
    reduced.head = soft_nan()
    reduced.tail = reduced.head
    return 0
  }
  let mut z = soft_with_low(0.0, soft_low(x))
  let e0 = (ix >> 20) - 1046
  z = soft_with_high(z, (ix - (e0 << 20)).reinterpret_as_uint())
  let tx = [0.0, 0.0, 0.0]
  for i in 0..<2 {
    tx[i] = z.to_int().to_double()
    z = (z - tx[i]) * SOFT_TWO24
  }
  tx[2] = z
  let mut nx = 3
  while tx[nx - 1] == 0.0 {
    nx -= 1
  }
  let n = soft_reduce_digits(tx, reduced, e0, nx, 2)
  if hx > 0 {
    return n
  } else {
    reduced.head = -reduced.head
    reduced.tail = -reduced.tail
    return -n
  }
}

///|
// the remainder of x (a few 24-bit digits, scaled by 2^e0) modulo pi/2 for the arguments
// too large for three subtractions: the digits of 2/pi are multiplied into it in base 2^24,
// the leading digits of the product are rounded, and pi/2 is multiplied back
fn soft_reduce_digits(
  x : Array[Double],
  reduced : SoftReduced,
  e0 : Int32,
  nx : Int32,
  prec : Int32,
) -> Int32 {
  let init_jk = [2, 3, 4, 6]
  let twon24 : Double = 5.96046447753906250000e-08
  let mut jz = 0
  let mut jx = 0
  let mut jv = 0
  let mut jp = 0
  let mut jk = 0
  let mut carry = 0
  let mut n = 0
  let iq = FixedArray::make(20, 0)
  let mut i = 0
  let mut j = 0
  let mut k = 0
  let mut m = 0
  let mut q0 = 0
  let mut ih = 0
  let mut z = 0.0
  let mut fw = 0.0
  let f = FixedArray::make(20, 0.0)
  let fq = FixedArray::make(20, 0.0)
  let q = FixedArray::make(20, 0.0)
  jk = init_jk[prec]
  jp = jk

  // three is larger than q0
  jx = nx - 1
  jv = (e0 - 3) / 24
  if jv < 0 {
    jv = 0
  }
  q0 = e0 - 24 * (jv + 1)

  // f[0] to f[jx + jk], the shifted row of 2/pi
  j = jv - jx
  m = jx + jk
  i = 0
  while i <= m {
    f[i] = if j < 0 { 0.0 } else { soft_two_over_pi[j].to_double() }
    i += 1
    j += 1
  }

  // x times that row
  i = 0
  while i <= jk {
    j = 0
    fw = 0.0
    while j <= jx {
      fw += x[j] * f[jx + i - j]
      j += 1
    }
    q[i] = fw
    i += 1
  }
  jz = jk
  let mut recompute = true
  while recompute {
    recompute = false

    // q into 24-bit digits iq, least significant first
    i = 0
    j = jz
    z = q[jz]
    while j > 0 {
      fw = (twon24 * z).floor()
      iq[i] = (z - SOFT_TWO24 * fw).to_int()
      z = q[j - 1] + fw
      i += 1
      j -= 1
    }

    // the quotient modulo 8 and what is above half
    z = soft_scalbn(z, q0)
    z -= 8.0 * (z * 0.125).floor()
    n = z.to_int()
    z -= n.to_double()
    ih = 0
    if q0 > 0 {
      i = iq[jz - 1] >> (24 - q0)
      n += i
      iq[jz - 1] -= i << (24 - q0)
      ih = iq[jz - 1] >> (23 - q0)
    } else if q0 == 0 {
      ih = iq[jz - 1] >> 23
    } else if z >= 0.5 {
      ih = 2
    }
    if ih > 0 {
      // above half: complement
      n += 1
      carry = 0
      i = 0
      while i < jz {
        j = iq[i]
        if carry == 0 {
          if j != 0 {
            carry = 1
            iq[i] = 0x1000000 - j
          }
        } else {
          iq[i] = 0xffffff - j
        }
        i += 1
      }
      if q0 > 0 {
        // one time in twelve
        match q0 {
          1 => iq[jz - 1] = iq[jz - 1] & 0x7fffff
          2 => iq[jz - 1] = iq[jz - 1] & 0x3fffff
          _ => ()
        }
      }
      if ih == 2 {
        z = 1.0 - z
        if carry != 0 {
          z -= soft_scalbn(1.0, q0)
        }
      }
    }

    // a quotient that came out exactly needs more digits of the product
    if z == 0.0 {
      j = 0
      i = jz - 1
      while i >= jk {
        j = j | iq[i]
        i -= 1
      }
      if j == 0 {
        k = 1
        while iq[jk - k] == 0 {
          k += 1
        }
        i = jz + 1
        while i <= jz + k {
          f[jx + i] = soft_two_over_pi[jv + i].to_double()
          j = 0
          fw = 0.0
          while j <= jx {
            fw += x[j] * f[jx + i - j]
            j += 1
          }
          q[i] = fw
          i += 1
        }
        jz += k
        recompute = true
        continue
      }
    }

    // drop the digits that are zero, or split the leading one into 24 bits
    if z == 0.0 {
      jz -= 1
      q0 -= 24
      while iq[jz] == 0 {
        jz -= 1
        q0 -= 24
      }
    } else {
      z = soft_scalbn(z, -q0)
      if z >= SOFT_TWO24 {
        fw = (twon24 * z).floor()
        iq[jz] = (z - SOFT_TWO24 * fw).to_int()
        jz += 1
        q0 += 24
        iq[jz] = fw.to_int()
      } else {
        iq[jz] = z.to_int()
      }
    }

    // the digits back into a fraction
    fw = soft_scalbn(1.0, q0)
    i = jz
    while i >= 0 {
      q[i] = fw * iq[i].to_double()
      fw *= twon24
      i -= 1
    }

    // pi/2 times the fraction
    i = jz
    while i >= 0 {
      fw = 0.0
      k = 0
      while k <= jp && k <= jz - i {
        fw += soft_pi_over_2[k] * q[i + k]
        k += 1
      }
      fq[jz - i] = fw
      i -= 1
    }

    // the product into a head and a tail
    match prec {
      0 => {
        fw = 0.0
        i = jz
        while i >= 0 {
          fw += fq[i]
          i -= 1
        }
        reduced.head = if ih == 0 { fw } else { -fw }
      }
      1 | 2 => {
        fw = 0.0
        i = jz
        while i >= 0 {
          fw += fq[i]
          i -= 1
        }
        reduced.head = if ih == 0 { fw } else { -fw }
        fw = fq[0] - fw
        i = 1
        while i <= jz {
          fw += fq[i]
          i += 1
        }
        reduced.tail = if ih == 0 { fw } else { -fw }
      }
      _ => {
        i = jz
        while i > 0 {
          fw = fq[i - 1] + fq[i]
          fq[i] += fq[i - 1] - fw
          fq[i - 1] = fw
          i -= 1
        }
        i = jz
        while i > 1 {
          fw = fq[i - 1] + fq[i]
          fq[i] += fq[i - 1] - fw
          fq[i - 1] = fw
          i -= 1
        }
        fw = 0.0
        i = jz
        while i >= 2 {
          fw += fq[i]
          i -= 1
        }
        if ih == 0 {
          reduced.head = fq[0]
          reduced.tail = fq[1]
        } else {
          reduced.head = -fq[0]
          reduced.tail = -fq[1]
        }
      }
    }
  }
  n & 7
}

///|
// sin on [-pi/4, pi/4], with the correction tail when x came from a reduction (iy)
fn soft_kernel_sin(x : Double, y : Double, iy : Int32) -> Double {
  let s1 = -1.66666666666666324348e-01
  let s2 = 8.33333333332248946124e-03
  let s3 = -1.98412698298579493134e-04
  let s4 = 2.75573137070700676789e-06
  let s5 = -2.50507602534068634195e-08
  let s6 = 1.58969099521155010221e-10
  let ix = soft_high(x) & 0x7fffffff
  if ix < 0x3e400000 {
    if x.to_int() == 0 {
      return x
    }
  }
  let z = x * x
  let v = z * x
  let r = s2 + z * (s3 + z * (s4 + z * (s5 + z * s6)))
  if iy == 0 {
    x + v * (s1 + z * r)
  } else {
    x - (z * (0.5 * y - v * r) - y - v * s1)
  }
}

///|
// cos on [-pi/4, pi/4]
fn soft_kernel_cos(x : Double, y : Double) -> Double {
  let one = 1.0
  let c1 = 4.16666666666666019037e-02
  let c2 = -1.38888888888741095749e-03
  let c3 = 2.48015872894767294178e-05
  let c4 = -2.75573143513906633035e-07
  let c5 = 2.08757232129817482790e-09
  let c6 = -1.13596475577881948265e-11
  let ix = soft_high(x) & 0x7fffffff
  if ix < 0x3e400000 {
    if x.to_int() == 0 {
      return one
    }
  }
  let z = x * x
  let r = z * (c1 + z * (c2 + z * (c3 + z * (c4 + z * (c5 + z * c6)))))
  if ix < 0x3fd33333 {
    return one - (0.5 * z - (z * r - x * y))
  }
  let qx = if ix > 0x3fe90000 {
    0.28125
  } else {
    ((ix - 0x00200000).to_uint64() << 32).reinterpret_as_double()
  }
  let hz = 0.5 * z - qx
  let a = one - qx
  a - (hz - (z * r - x * y))
}

///|
// tan on [-pi/4, pi/4] when iy is 1, and -1/tan when iy is -1: the reduction leaves a
// cotangent to take where the quotient is odd
fn soft_kernel_tan(x : Double, y : Double, iy : Int32) -> Double {
  let one = 1.0
  let pio4 = 7.85398163397448278999e-01
  let pio4lo = 3.06161699786838301793e-17
  let t = [
    3.33333333333334091986e-01, // 0x3FD55555, 0x55555563
     1.33333333333201242699e-01, // 0x3FC11111, 0x1110FE7A
     5.39682539762260521377e-02, // 0x3FABA1BA, 0x1BB341FE
     2.18694882948595424599e-02, // 0x3F9664F4, 0x8406D637
     8.86323982359930005737e-03, // 0x3F8226E3, 0xE96E8493
     3.59207910759131235356e-03, // 0x3F6D6D22, 0xC9560328
     1.45620945432529025516e-03, // 0x3F57DBC8, 0xFEE08315
     5.88041240820264096874e-04, // 0x3F4344D8, 0xF2F26501
     2.46463134818469906812e-04, // 0x3F3026F7, 0x1A8D1068
     7.81794442939557092300e-05, // 0x3F147E88, 0xA03792A6
     7.14072491382608190305e-05, // 0x3F12B80F, 0x32F0A7E9
     -1.85586374855275456654e-05, // 0xBEF375CB, 0xDB605373
     2.59073051863633712884e-05, // 0x3EFB2A70, 0x74BF7AD4
     1.00000000000000000000e+00, // one
     7.85398163397448278999e-01, // 0x3FE921FB, 0x54442D18, pi/4
     3.06161699786838301793e-17, // 0x3C81A626, 0x33145C07, pi/4's tail
  ]
  let hx = soft_high(x).reinterpret_as_int()
  let ix = hx & 0x7fffffff
  if ix < 0x3e300000 {
    if x.to_int() == 0 {
      if (ix | soft_low(x).reinterpret_as_int() | (iy + 1)) == 0 {
        return one / x.abs()
      } else if iy == 1 {
        return x
      } else {
        let whole = x + y
        let high = soft_with_low(whole, 0)
        let rest = y - (high - x)
        let reciprocal = -one / whole
        let head = soft_with_low(reciprocal, 0)
        let sum = one + head * high
        return head + reciprocal * (sum + head * rest)
      }
    }
  }
  let mut x = x
  let mut y = y
  if ix >= 0x3fe59428 {
    if hx < 0 {
      x = -x
      y = -y
    }
    let z = pio4 - x
    let w = pio4lo - y
    x = z + w
    y = 0.0
  }
  let z = x * x
  let w = z * z
  let mut r = t[1] +
    w * (t[3] + w * (t[5] + w * (t[7] + w * (t[9] + w * t[11]))))
  let v = z *
    (t[2] + w * (t[4] + w * (t[6] + w * (t[8] + w * (t[10] + w * t[12])))))
  let s = z * x
  r = y + z * (s * (r + v) + y)
  r += t[0] * s
  let w = x + r
  if ix >= 0x3fe59428 {
    let v = iy.to_double()
    return (1 - ((hx >> 30) & 2)).to_double() *
      (v - 2.0 * (x - (w * w / (w + v) - r)))
  }
  if iy == 1 {
    return w
  }
  let high = soft_with_low(w, 0)
  let rest = r - (high - x)
  let reciprocal = -1.0 / w
  let head = soft_with_low(reciprocal, 0)
  let sum = 1.0 + head * high
  head + reciprocal * (sum + head * rest)
}

///|
fn soft_reduced() -> SoftReduced {
  { head: 0.0, tail: 0.0, }
}

///|
// the sine of x
pub fn soft_sin(x : Double) -> Double {
  if !x.is_finite() {
    return soft_nan()
  }
  if x.abs() <= SOFT_PI_OVER_4 {
    return soft_kernel_sin(x, 0.0, 0)
  }
  let reduced = soft_reduced()
  let n = soft_reduce(x, reduced)
  match n & 3 {
    0 => soft_kernel_sin(reduced.head, reduced.tail, 1)
    1 => soft_kernel_cos(reduced.head, reduced.tail)
    2 => -soft_kernel_sin(reduced.head, reduced.tail, 1)
    _ => -soft_kernel_cos(reduced.head, reduced.tail)
  }
}

///|
// the cosine of x
pub fn soft_cos(x : Double) -> Double {
  if !x.is_finite() {
    return soft_nan()
  }
  if x.abs() <= SOFT_PI_OVER_4 {
    return soft_kernel_cos(x, 0.0)
  }
  let reduced = soft_reduced()
  let n = soft_reduce(x, reduced)
  match n & 3 {
    0 => soft_kernel_cos(reduced.head, reduced.tail)
    1 => -soft_kernel_sin(reduced.head, reduced.tail, 1)
    2 => -soft_kernel_cos(reduced.head, reduced.tail)
    _ => soft_kernel_sin(reduced.head, reduced.tail, 1)
  }
}

///|
// the tangent of x
pub fn soft_tan(x : Double) -> Double {
  if !x.is_finite() {
    return soft_nan()
  }
  if x.abs() <= SOFT_PI_OVER_4 {
    return soft_kernel_tan(x, 0.0, 1)
  }
  let reduced = soft_reduced()
  let n = soft_reduce(x, reduced)
  soft_kernel_tan(reduced.head, reduced.tail, 1 - ((n & 1) << 1))
}

///|
// e raised to x
pub fn soft_exp(x : Double) -> Double {
  let original = x
  let one = 1.0
  let half = [0.5, -0.5]
  let overflow = 7.09782712893383973096e+02
  let underflow = -7.45133219101941108420e+02
  let ln2_high = [6.93147180369123816490e-01, -6.93147180369123816490e-01]
  let ln2_low = [1.90821492927058770002e-10, -1.90821492927058770002e-10]
  let invln2 = 1.44269504088896338700e+00
  let p1 = 1.66666666666666019037e-01
  let p2 = -2.77777777770155933842e-03
  let p3 = 6.61375632143793436117e-05
  let p4 = -1.65339022054652515390e-06
  let p5 = 4.13813679705723846039e-08
  let e = 2.718281828459045
  let huge = 1.0e+300
  let twom1000 = 9.33263618503218878990e-302
  let two1023 = 8.988465674311579539e307
  let sign = ((soft_high(original) >> 31) & 1).reinterpret_as_int()
  let hx = soft_high(original) & 0x7FFFFFFF
  if hx >= 0x40862E42 {
    if hx >= 0x7FF00000 {
      if ((hx & 0xFFFFF) | soft_low(original)) != 0 {
        return original + original
      } else if sign == 0 {
        return original
      } else {
        return 0.0
      }
    }
    if original > overflow {
      return huge * huge
    }
    if original < underflow {
      return twom1000 * twom1000
    }
  }
  let mut hi = 0.0
  let mut lo = 0.0
  let mut k = 0
  let scaled = hx > 0x3FD62E42
  if scaled {
    if hx < 0x3FF0A2B2 {
      if original == 1.0 {
        return e
      }
      hi = original - ln2_high[sign]
      lo = ln2_low[sign]
      k = 1 - sign - sign
    } else {
      k = (invln2 * original + half[sign]).to_int()
      let times = k.to_double()
      hi = original - times * ln2_high[0]
      lo = times * ln2_low[0]
    }
  } else if hx < 0x3E300000 {
    if huge + original > one {
      return one + original
    }
  }

  // x - k ln 2 where it was scaled by 2^k, and x itself otherwise
  let x = if scaled { hi - lo } else { original }
  let t = x * x
  let twopk = if k >= -1021 {
    soft_words(0x3FF00000U + (k.reinterpret_as_uint() << 20), 0)
  } else {
    soft_words(0x3FF00000U + ((k + 1000).reinterpret_as_uint() << 20), 0)
  }
  let c = x - t * (p1 + t * (p2 + t * (p3 + t * (p4 + t * p5))))
  if k == 0 {
    return one - (x * c / (c - 2.0) - x)
  }
  let y = one - (lo - x * c / (2.0 - c) - hi)
  if k >= -1021 {
    if k == 1024 {
      return y * 2.0 * two1023
    } else {
      return y * twopk
    }
  }
  y * twopk * twom1000
}

///|
// the arc tangent of x
pub fn soft_atan(x : Double) -> Double {
  if x.is_nan() || x == 0.0 {
    return x
  }
  let atan_hi = [
    4.63647609000806093515e-01, 7.85398163397448278999e-01, 9.82793723247329054082e-01,
    1.57079632679489655800e+00,
  ]
  let atan_lo = [
    2.26987774529616870924e-17, 3.06161699786838301793e-17, 1.39033110312309984516e-17,
    6.12323399573676603587e-17,
  ]
  let a_t = [
    3.33333333333329318027e-01, -1.99999999998764832476e-01, 1.42857142725034663711e-01,
    -1.11111104054623557880e-01, 9.09088713343650656196e-02, -7.69187620504482999495e-02,
    6.66107313738753120669e-02, -5.83357013379057348645e-02, 4.97687799461593236017e-02,
    -3.65315727442169155270e-02, 1.62858201153657823623e-02,
  ]
  let one = 1.0
  let huge = 1.0e300
  let ix = soft_high(x).reinterpret_as_int() & 0x7fffffff
  let negative = x < 0.0
  let mut id = 0
  let mut x = x
  if ix >= 0x44100000 {
    if x > 0 {
      return atan_hi[3] + atan_lo[3]
    } else {
      return -atan_hi[3] - atan_lo[3]
    }
  }
  if ix < 0x3fdc0000 {
    if ix < 0x3e200000 {
      if huge + x > one {
        return x
      }
    }
    id = -1
  } else {
    x = x.abs()
    if ix < 0x3ff30000 {
      if ix < 0x3fe60000 {
        id = 0
        x = (2.0 * x - one) / (2.0 + x)
      } else {
        id = 1
        x = (x - one) / (x + one)
      }
    } else if ix < 0x40038000 {
      id = 2
      x = (x - 1.5) / (one + 1.5 * x)
    } else {
      id = 3
      x = -1.0 / x
    }
  }
  let z = x * x
  let w = z * z
  let s1 = z *
    (
      a_t[0] +
      w * (a_t[2] + w * (a_t[4] + w * (a_t[6] + w * (a_t[8] + w * a_t[10]))))
    )
  let s2 = w *
    (a_t[1] + w * (a_t[3] + w * (a_t[5] + w * (a_t[7] + w * a_t[9]))))
  if id < 0 {
    return x - x * (s1 + s2)
  }
  let z = atan_hi[id] - (x * (s1 + s2) - atan_lo[id] - x)
  if negative {
    -z
  } else {
    z
  }
}

///|
// the angle of the point (x, y) from the positive x axis, in (-pi, pi]
pub fn soft_atan2(y : Double, x : Double) -> Double {
  if x.is_nan() || y.is_nan() {
    return soft_nan()
  }
  let tiny = 1.0e-300
  let zero = 0.0
  let pi_o_4 = 7.8539816339744827900E-01
  let pi_o_2 = 1.5707963267948965580E+00
  let pi = 3.1415926535897931160E+00
  let pi_lo = 1.2246467991473531772E-16
  let hx = soft_high(x).reinterpret_as_int()
  let hy = soft_high(y).reinterpret_as_int()
  let ix = hx & 0x7fffffff
  let iy = hy & 0x7fffffff
  if x == 1.0 {
    return soft_atan(y)
  }
  let m = ((hy >> 31) & 1) | ((hx >> 30) & 2)
  if y == 0 {
    match m {
      0 | 1 => return y
      2 => return pi + tiny
      _ => return -pi - tiny
    }
  }
  if x == 0 {
    return if hy < 0 { -pi_o_2 - tiny } else { pi_o_2 + tiny }
  }
  if x.is_inf() {
    if y.is_inf() {
      match m {
        0 => return pi_o_4 + tiny
        1 => return -pi_o_4 - tiny
        2 => return 3.0 * pi_o_4 + tiny
        _ => return -3.0 * pi_o_4 - tiny
      }
    } else {
      match m {
        0 => return zero
        1 => return -zero
        2 => return pi + tiny
        _ => return -pi - tiny
      }
    }
  }
  if y.is_inf() {
    return if hy < 0 { -pi_o_2 - tiny } else { pi_o_2 + tiny }
  }
  let k = (iy - ix) >> 20
  let (z, m) = if k > 60 {
    (pi_o_2 + 0.5 * pi_lo, m & 1)
  } else if hx < 0 && k < -60 {
    (0.0, m)
  } else {
    (soft_atan((y / x).abs()), m)
  }
  match m {
    0 => z
    1 => -z
    2 => pi - (z - pi_lo)
    _ => z - pi_lo - pi
  }
}

///|
// the angle whose sine is x
pub fn soft_asin(x : Double) -> Double {
  let huge = 1.0e+300
  let pio4_hi = 7.85398163397448278999e-01
  let pio2_hi = 1.57079632679489655800
  let pio2_lo = 6.12323399573676603587e-17
  let ps0 = 1.66666666666666657415e-01
  let ps1 = -3.25565818622400915405e-01
  let ps2 = 2.01212532134862925881e-01
  let ps3 = -4.00555345006794114027e-02
  let ps4 = 7.91534994289814532176e-04
  let ps5 = 3.47933107596021167570e-05
  let qs1 = -2.40339491173441421878e+00
  let qs2 = 2.02094576023350569471e+00
  let qs3 = -6.88283971605453293030e-01
  let qs4 = 7.70381505559019352791e-02
  let ix = soft_high(x).reinterpret_as_int() & 0x7fffffff
  let absx = x.abs()
  if absx >= 1.0 {
    if absx == 1.0 {
      return x * pio2_hi + x * pio2_lo
    } else {
      return soft_nan()
    }
  } else if absx < 0.5 {
    if ix < 0x3e400000 {
      if huge + x > 1.0 {
        return x
      }
    } else {
      let t = x * x
      let p = t *
        (ps0 + t * (ps1 + t * (ps2 + t * (ps3 + t * (ps4 + t * ps5)))))
      let q = 1.0 + t * (qs1 + t * (qs2 + t * (qs3 + t * qs4)))
      let w = p / q
      return x + x * w
    }
  }
  let w = 1.0 - absx
  let t = w * 0.5
  let p = t * (ps0 + t * (ps1 + t * (ps2 + t * (ps3 + t * (ps4 + t * ps5)))))
  let q = 1.0 + t * (qs1 + t * (qs2 + t * (qs3 + t * qs4)))
  let s = t.sqrt()
  if ix >= 0x3FEF3333 {
    let w = p / q
    let t = pio2_hi - (2.0 * (s + s * w) - pio2_lo)
    return if x > 0.0 { t } else { -t }
  } else {
    let w = soft_with_low(s, 0)
    let c = (t - w * w) / (s + w)
    let r = p / q
    let p = 2.0 * s * r - (pio2_lo - 2.0 * c)
    let q = pio4_hi - 2.0 * w
    let t = pio4_hi - (p - q)
    return if x > 0.0 { t } else { -t }
  }
}

///|
// the angle whose cosine is x
pub fn soft_acos(x : Double) -> Double {
  let one = 1.0
  let pi = 3.14159265358979311600
  let pio2_hi = 1.57079632679489655800
  let pio2_lo = 6.12323399573676603587e-17
  let ps0 = 1.66666666666666657415e-01
  let ps1 = -3.25565818622400915405e-01
  let ps2 = 2.01212532134862925881e-01
  let ps3 = -4.00555345006794114027e-02
  let ps4 = 7.91534994289814532176e-04
  let ps5 = 3.47933107596021167570e-05
  let qs1 = -2.40339491173441421878e+00
  let qs2 = 2.02094576023350569471e+00
  let qs3 = -6.88283971605453293030e-01
  let qs4 = 7.70381505559019352791e-02
  let ix = soft_high(x).reinterpret_as_int() & 0x7fffffff
  let absx = x.abs()
  if absx >= 1.0 {
    if absx == 1.0 {
      if x > 0 {
        return 0.0
      } else {
        return pi + 2.0 * pio2_lo
      }
    }
    return soft_nan()
  }
  if absx < 0.5 {
    if ix <= 0x3c600000 {
      return pio2_hi + pio2_lo
    }
    let z = x * x
    let p = z * (ps0 + z * (ps1 + z * (ps2 + z * (ps3 + z * (ps4 + z * ps5)))))
    let q = one + z * (qs1 + z * (qs2 + z * (qs3 + z * qs4)))
    let r = p / q
    return pio2_hi - (x - (pio2_lo - x * r))
  } else if x < 0 {
    let z = (one + x) * 0.5
    let p = z * (ps0 + z * (ps1 + z * (ps2 + z * (ps3 + z * (ps4 + z * ps5)))))
    let q = one + z * (qs1 + z * (qs2 + z * (qs3 + z * qs4)))
    let s = z.sqrt()
    let r = p / q
    let w = r * s - pio2_lo
    return pi - 2.0 * (s + w)
  } else {
    let z = (one - x) * 0.5
    let s = z.sqrt()
    // the low word cleared, so that df * df is exact
    let df = soft_with_low(s, 0)
    let c = (z - df * df) / (s + df)
    let p = z * (ps0 + z * (ps1 + z * (ps2 + z * (ps3 + z * (ps4 + z * ps5)))))
    let q = one + z * (qs1 + z * (qs2 + z * (qs3 + z * qs4)))
    let r = p / q
    let w = r * s + c
    return 2.0 * (df + w)
  }
}

///|
// the natural logarithm by the engine's own arithmetic: the ninth double function, and the
// one with no twin in the toolchain, because nothing in the module calls it, so there is no
// second implementation to keep equal. x is m · 2^e with m in (1/√2, √2]; ln m is the series
// of the area hyperbolic tangent on z = (m - 1) / (m + 1), |z| < 0.172, where the odd powers
// stop changing the sum at the twenty-first; then e · ln 2
pub fn soft_log(x : Double) -> Double {
  if x.is_nan() || x < 0.0 {
    return soft_words(0x7FF80000U, 1)
  }
  if x == 0.0 {
    return soft_words(0xFFF00000U, 0)
  }
  if !x.is_finite() {
    return soft_words(0x7FF00000U, 0)
  }
  let bits = x.reinterpret_as_uint64()
  let biased = ((bits >> 52) & 0x7FFUL).to_int()
  let mut exponent = biased - 1023
  let mut mantissa = ((bits & 0x000FFFFFFFFFFFFFUL) | 0x3FF0000000000000UL).reinterpret_as_double()
  if biased == 0 {
    // a subnormal is its fraction times 2^-1074: the fraction, 1.f - 1 above, at the
    // least normal exponent; the loop below counts the rest in
    mantissa = mantissa - 1.0
    exponent = -1022
  }
  while mantissa < 1.0 {
    mantissa = mantissa * 2.0
    exponent = exponent - 1
  }
  if mantissa > 1.4142135623730951 {
    mantissa = mantissa * 0.5
    exponent = exponent + 1
  }
  let z = (mantissa - 1.0) / (mantissa + 1.0)
  let square = z * z
  // Horner from the highest odd power down: 1/21, 1/19, …, 1
  let mut series = 1.0 / 21.0
  for step in 0..<10 {
    series = 1.0 / (19 - 2 * step).to_double() + square * series
  }
  // ln 2 in two parts, the first with its low bits clear, so that the exponent times it is
  // exact and is rounded once against the series
  2.0 * z * series +
  exponent.to_double() * 1.9082149292705877e-10 +
  exponent.to_double() * 0.6931471803691238
}

///|
pub fn dln(x : Double) -> Double {
  soft_log(x)
}
