///|
// The father as a figure of bricks (`brick_common`): black hair swept back, a stern face printed
// with a day's stubble, a grey vest and a buckled belt under a long navy coat with a standing
// collar, gloves and boots, and a long blade in his right clip. Where he stands and what he does
// is a table of placements solved by the rig, eased key by key — a strike gathers and whips, a
// recovery runs out — with his feet planted on the road step by step, so he walks under the
// cameras that follow him instead of sliding.

///|
// the first of the seventeen tracks his skeleton is sampled into
const RAIN_F_TRACK : Int32 = 22

///|
const RAIN_F_STEP : Int32 = 3

///|
// the tick his figure is written at: the first placement, standing on the road
const RAIN_F_STILL : Int32 = 0

///|
// how the way into a key is eased: both ways smooth; a strike, held back and then whipped
// through in its last four tenths; a recovery, off at once and settling out
const RAIN_F_EASE : Int32 = 0

///|
const RAIN_F_STRIKE : Int32 = 1

///|
const RAIN_F_RECOVER : Int32 = 2

///|
// the colours of the father's parts: a warm skin, near-black hair, a navy coat and sleeves, a
// grey vest, charcoal trousers, a black belt, gloves and boots
fn rain_father_colours() -> BrickColours {
  BrickColours::{
    skin: 0xD9A577,
    hair: 0x241F1D,
    torso: 0x596070,
    hips: 0x1C1816,
    legs: 0x262B35,
    boots: 0x14161A,
    arms: 0x32537F,
    hands: 0x14161A,
    coat: 0x32537F,
    trim: 0x1C1816,
  }
}

///|
// his face, printed over the front of the head: black eyes under heavy brows that come down
// toward the nose, a hard mouth, and the stubble of a day dotted over the jaw and the lip. The
// print's a runs across the face, half way at its middle, and its b up it
fn rain_father_face(a : Float, b : Float) -> Int32 {
  let skin = rain_father_colours().skin
  let ink = 0x15110F
  let across = s_abs(a - 0.5F)
  let jaw = (1.0F - s_sstep(0.27F, 0.34F, b)) *
    s_sstep(0.16F, 0.26F, a) *
    (1.0F - s_sstep(0.74F, 0.84F, a))
  let dot = pel_hash(
    (a * 256.0F).floor().to_int(),
    (b * 128.0F).floor().to_int(),
    17,
  )
  let mut colour = s_mix_colour(
    skin,
    0x6B523F,
    jaw * s_sstep(0.34F, 0.62F, dot),
  )
  // the eyes, each with a glint
  for side in [-1.0F, 1.0F] {
    let eye = brick_ellipse(
      a,
      b,
      0.5F + side * 0.15F,
      0.5F,
      0.05F,
      0.07F,
      0.14F,
    )
    colour = s_mix_colour(colour, ink, eye)
    let glint = brick_ellipse(
      a,
      b,
      0.5F + side * 0.132F,
      0.522F,
      0.012F,
      0.016F,
      0.3F,
    )
    colour = s_mix_colour(colour, 0xF2F2EE, glint * 0.9F)
  }
  // the brows: a bar over each eye, lower at its inner end
  if across > 0.05F && across < 0.235F {
    let line = 0.612F + (across - 0.05F) * 0.26F
    let brow = brick_line(s_abs(b - line), 0.018F, 0.032F) *
      shape_brow_end(across)
    colour = s_mix_colour(colour, 0x1C1714, brow)
  }
  // the mouth: a line that turns down at its ends
  if across < 0.12F {
    let mouth = 0.25F - 0.024F * s_sstep(0.05F, 0.115F, across)
    colour = s_mix_colour(
      colour,
      0x3A201C,
      brick_line(s_abs(b - mouth), 0.006F, 0.013F) *
      (1.0F - s_sstep(0.105F, 0.12F, across)),
    )
    let lower = brick_line(s_abs(b - (mouth - 0.045F)), 0.004F, 0.01F)
    colour = s_mix_colour(
      colour,
      0x8A6248,
      lower * (1.0F - s_sstep(0.07F, 0.1F, across)),
    )
  }
  colour
}

///|
// the brow fades out toward the temple
fn shape_brow_end(across : Float) -> Float {
  1.0F - s_sstep(0.2F, 0.235F, across)
}

///|
// what is printed on the father: his face over the head's front; over the torso, which the coat
// leaves open down its front (three quarters round it), the vest with its buttons and the shirt
// at the neck; over the hips, a buckle on the belt
fn rain_father_print(region : Int32, a : Float, b : Float) -> Int32 {
  if region == BRICK_SK_FACE {
    rain_father_face(a, b)
  } else if region == BRICK_SK_TORSO {
    let colours = rain_father_colours()
    let front = s_abs(a - 0.75F)
    let edge = if b > 0.84F { 0.0F } else { 0.07F }
    if front > edge && front < 0.215F {
      colours.arms
    } else if b > 0.9F && front < 0.075F {
      0xB9BEC6
    } else {
      let mut button = 0.0F
      for height in [0.25F, 0.4F, 0.55F, 0.7F] {
        if brick_in_ellipse(a, b, 0.75F, height, 0.011F, 0.03F) {
          button = 1.0F
        }
      }
      if button > 0.0F {
        0x15110F
      } else {
        -1
      }
    }
  } else if region == BRICK_SK_HIPS {
    let front = s_abs(a - 0.75F)
    if front < 0.016F && s_abs(b - 0.5F) < 0.16F {
      0x1C1816
    } else if front < 0.03F && s_abs(b - 0.5F) < 0.28F {
      0xC8B060
    } else {
      -1
    }
  } else {
    -1
  }
}

///|
// the atlas of the father's parts
fn rain_father_plan() -> SkinPlan {
  brick_plan(BrickColours::atlas(rain_father_colours()), rain_father_print)
}

///|
// where he is placed through the chapter, key by key: the point his pelvis turns about, how the
// body stands on it, where the head is turned, and where the hands reach, in his own frame. The
// feet are where they stand before his first step and through his two leaps; after that the
// steps place them. The blade is told where to point at the keys that name it, and points that
// way until the next of them. Each key says how the way into it is eased
let rain_father_keys : Array[(Int32, Int32, BrickPose)] = [
  (
    0,
    0,
    brick_pose(
      hip=s_v(0.0000F, 0.8000F, 0.0000F),
      foot_l=s_v(-0.1190F, 0.1300F, 0.0219F),
      foot_r=s_v(0.1190F, 0.1300F, 0.0219F),
      blade_r=s_v(1.0000F, -0.2500F, 0.1500F),
      hand_l=s_v(-0.360, 0.860, -0.060),
      hand_r=s_v(0.360, 0.860, -0.060),
    ),
  ),
  (
    120,
    0,
    brick_pose(
      hip=s_v(0.0000F, 0.8000F, 0.0000F),
      head_yaw=-0.0800F,
      head_pitch=0.0200F,
      foot_l=s_v(-0.1190F, 0.1300F, 0.0219F),
      foot_r=s_v(0.1190F, 0.1300F, 0.0219F),
      blade_r=s_v(1.0000F, -0.2500F, 0.1500F),
      hand_l=s_v(-0.360, 0.860, -0.060),
      hand_r=s_v(0.360, 0.860, -0.060),
    ),
  ),
  (
    180,
    0,
    brick_pose(
      hip=s_v(0.0000F, 0.8000F, 0.0000F),
      lean=-0.0600F,
      twist=-0.2800F,
      head_yaw=0.1800F,
      foot_l=s_v(-0.1190F, 0.1300F, 0.0219F),
      foot_r=s_v(0.1190F, 0.1300F, 0.0219F),
      blade_r=s_v(1.0000F, -0.2500F, 0.1500F),
      hand_l=s_v(-0.300, 1.220, 0.100),
      hand_r=s_v(0.360, 0.900, -0.020),
    ),
  ),
  (
    225,
    1,
    brick_pose(
      hip=s_v(0.0000F, 0.8000F, 0.0000F),
      lean=-0.1400F,
      twist=0.3800F,
      head_yaw=-0.1200F,
      foot_l=s_v(-0.1190F, 0.1300F, 0.0219F),
      foot_r=s_v(0.1190F, 0.1300F, 0.0219F),
      blade_r=s_v(1.0000F, -0.2500F, 0.1500F),
      hand_l=s_v(-0.140, 1.180, -0.460),
      hand_r=s_v(0.360, 0.880, -0.020),
    ),
  ),
  (
    270,
    2,
    brick_pose(
      hip=s_v(0.0000F, 0.8000F, 0.0000F),
      lean=-0.0800F,
      twist=0.1600F,
      foot_l=s_v(-0.1190F, 0.1300F, 0.0219F),
      foot_r=s_v(0.1190F, 0.1300F, 0.0219F),
      blade_r=s_v(1.0000F, -0.2500F, 0.1500F),
      hand_l=s_v(-0.220, 1.000, -0.340),
      hand_r=s_v(0.360, 0.860, -0.020),
    ),
  ),
  (
    330,
    0,
    brick_pose(
      hip=s_v(0.0000F, 0.7854F, 0.0000F),
      lean=0.0800F,
      foot_l=s_v(-0.1190F, 0.1300F, -0.1460F),
      foot_r=s_v(0.1190F, 0.1300F, 0.0219F),
      blade_r=s_v(1.0000F, -0.2500F, 0.1500F),
      hand_l=s_v(-0.340, 0.950, -0.160),
      hand_r=s_v(0.340, 0.950, -0.100),
    ),
  ),
  (
    420,
    0,
    brick_pose(
      hip=s_v(0.0000F, 0.7927F, 0.0000F),
      lean=0.0900F,
      foot_l=s_v(-0.1190F, 0.1300F, 0.1606F),
      foot_r=s_v(0.1190F, 0.1300F, 0.0219F),
      blade_r=s_v(1.0000F, -0.2500F, 0.1500F),
      hand_l=s_v(-0.240, 1.020, -0.300),
      hand_r=s_v(0.260, 1.040, -0.260),
    ),
  ),
  (
    510,
    0,
    brick_pose(
      hip=s_v(0.0000F, 0.7854F, 0.0000F),
      yaw=-0.1200F,
      lean=0.0700F,
      twist=-0.1800F,
      head_yaw=0.2200F,
      foot_l=s_v(-0.1360F, 0.1300F, -0.1314F),
      foot_r=s_v(0.1360F, 0.1300F, 0.1460F),
      blade_r=s_v(1.0000F, -0.2500F, 0.1500F),
      hand_l=s_v(-0.220, 1.020, -0.320),
      hand_r=s_v(0.280, 1.060, -0.220),
    ),
  ),
  (
    600,
    0,
    brick_pose(
      hip=s_v(0.0000F, 0.7927F, 0.0000F),
      yaw=-0.2000F,
      lean=0.0600F,
      twist=-0.3000F,
      head_yaw=0.3200F,
      foot_l=s_v(-0.1360F, 0.1300F, 0.1314F),
      foot_r=s_v(0.1360F, 0.1300F, -0.1314F),
      blade_r=s_v(1.0000F, -0.2500F, 0.1500F),
      hand_l=s_v(-0.220, 1.000, -0.320),
      hand_r=s_v(0.260, 1.050, -0.260),
    ),
  ),
  (
    690,
    0,
    brick_pose(
      hip=s_v(0.0000F, 0.7562F, 0.0000F),
      yaw=-0.2800F,
      lean=0.0200F,
      twist=-0.4200F,
      head_yaw=0.4200F,
      foot_l=s_v(-0.1530F, 0.1300F, 0.0730F),
      foot_r=s_v(0.1530F, 0.1300F, -0.0876F),
      blade_r=s_v(1.0000F, -0.2500F, 0.1500F),
      hand_l=s_v(-0.240, 1.000, -0.300),
      hand_r=s_v(0.240, 1.020, -0.300),
    ),
  ),
  (
    750,
    0,
    brick_pose(
      hip=s_v(0.0000F, 0.7708F, 0.0000F),
      yaw=-0.1000F,
      twist=-0.2000F,
      head_yaw=0.2000F,
      foot_l=s_v(-0.1530F, 0.1300F, 0.0438F),
      foot_r=s_v(0.1530F, 0.1300F, -0.0584F),
      blade_r=s_v(1.0000F, -0.2500F, 0.1500F),
      hand_l=s_v(-0.260, 1.020, -0.260),
      hand_r=s_v(0.300, 1.050, -0.160),
    ),
  ),
  (
    840,
    0,
    brick_pose(
      hip=s_v(0.0000F, 0.7562F, 0.0000F),
      lean=-0.0800F,
      twist=-0.5800F,
      head_yaw=-0.2800F,
      foot_l=s_v(-0.1700F, 0.1300F, 0.0584F),
      foot_r=s_v(0.1700F, 0.1300F, -0.0730F),
      blade_r=s_v(0.3000F, 0.9000F, 0.3500F),
      hand_l=s_v(-0.200, 1.100, -0.300),
      hand_r=s_v(0.500, 1.200, 0.140),
    ),
  ),
  (
    900,
    1,
    brick_pose(
      hip=s_v(0.0000F, 0.7416F, 0.0000F),
      lean=-0.2000F,
      twist=0.7600F,
      head_yaw=0.3200F,
      foot_l=s_v(-0.1870F, 0.1300F, 0.0876F),
      foot_r=s_v(0.1870F, 0.1300F, -0.1022F),
      blade_r=s_v(-0.8500F, 0.1000F, -0.5000F),
      hand_l=s_v(-0.140, 1.020, -0.400),
      hand_r=s_v(-0.020, 1.120, -0.440),
    ),
  ),
  (
    960,
    2,
    brick_pose(
      hip=s_v(0.0000F, 0.7270F, 0.0000F),
      lean=-0.1600F,
      twist=0.4400F,
      head_yaw=0.1800F,
      foot_l=s_v(-0.2040F, 0.1300F, 0.1022F),
      foot_r=s_v(0.2040F, 0.1300F, -0.1168F),
      blade_r=s_v(-0.6000F, 0.3000F, -0.5000F),
      hand_l=s_v(-0.180, 0.980, -0.340),
      hand_r=s_v(0.020, 1.020, -0.300),
    ),
  ),
  (
    1020,
    0,
    brick_pose(
      hip=s_v(0.0000F, 0.6832F, 0.0000F),
      lean=-0.2400F,
      twist=0.1800F,
      head_yaw=-0.1200F,
      foot_l=s_v(-0.2465F, 0.1300F, 0.1168F),
      foot_r=s_v(0.2465F, 0.1300F, -0.1314F),
      blade_r=s_v(-0.2000F, -0.6000F, -0.5000F),
      hand_l=s_v(-0.300, 0.960, -0.260),
      hand_r=s_v(0.340, 0.980, -0.300),
    ),
  ),
  (
    1080,
    0,
    brick_pose(
      hip=s_v(0.0000F, 0.6613F, 0.0000F),
      lean=-0.2800F,
      twist=0.1000F,
      head_yaw=-0.1600F,
      foot_l=s_v(-0.2635F, 0.1300F, 0.1314F),
      foot_r=s_v(0.2635F, 0.1300F, -0.1460F),
      blade_r=s_v(0.6000F, -0.3000F, -0.3000F),
      hand_l=s_v(-0.280, 0.920, -0.320),
      hand_r=s_v(0.300, 0.940, -0.300),
    ),
  ),
  (
    1200,
    0,
    brick_pose(
      hip=s_v(0.0000F, 0.6978F, 0.0000F),
      lean=-0.2200F,
      twist=-0.1200F,
      head_yaw=0.1200F,
      foot_l=s_v(-0.2550F, 0.1300F, 0.1168F),
      foot_r=s_v(0.2550F, 0.1300F, -0.1314F),
      blade_r=s_v(0.6000F, -0.3000F, -0.3000F),
      hand_l=s_v(-0.240, 0.980, -0.340),
      hand_r=s_v(0.280, 1.020, -0.280),
    ),
  ),
  (
    1320,
    0,
    brick_pose(
      hip=s_v(0.0000F, 0.7124F, 0.0000F),
      lean=-0.1200F,
      twist=-0.5200F,
      head_yaw=-0.2400F,
      foot_l=s_v(-0.2380F, 0.1300F, 0.1022F),
      foot_r=s_v(0.2380F, 0.1300F, -0.1168F),
      blade_r=s_v(0.3000F, 0.9000F, 0.3500F),
      hand_l=s_v(-0.180, 1.080, -0.320),
      hand_r=s_v(0.500, 1.180, 0.120),
    ),
  ),
  (
    1410,
    1,
    brick_pose(
      hip=s_v(0.0000F, 0.6832F, 0.0000F),
      lean=-0.2600F,
      twist=0.8200F,
      head_yaw=0.3000F,
      foot_l=s_v(-0.2635F, 0.1300F, 0.1314F),
      foot_r=s_v(0.2635F, 0.1300F, -0.1460F),
      blade_r=s_v(-0.8500F, 0.1000F, -0.5000F),
      hand_l=s_v(-0.120, 1.000, -0.400),
      hand_r=s_v(0.000, 1.100, -0.440),
    ),
  ),
  (
    1500,
    2,
    brick_pose(
      hip=s_v(0.0000F, 0.6686F, 0.0000F),
      lean=-0.3000F,
      twist=0.5600F,
      head_yaw=0.1600F,
      foot_l=s_v(-0.2720F, 0.1300F, 0.1460F),
      foot_r=s_v(0.2720F, 0.1300F, -0.1606F),
      blade_r=s_v(-0.7000F, 0.0000F, -0.5000F),
      hand_l=s_v(-0.180, 0.920, -0.320),
      hand_r=s_v(0.060, 0.980, -0.340),
    ),
  ),
  (
    1620,
    0,
    brick_pose(
      hip=s_v(0.0000F, 0.7270F, 0.0000F),
      lean=-0.1200F,
      twist=0.1600F,
      foot_l=s_v(-0.2210F, 0.1300F, 0.1022F),
      foot_r=s_v(0.1190F, 0.1300F, 0.0219F),
      blade_r=s_v(0.6000F, -0.4000F, -0.3000F),
      hand_l=s_v(-0.260, 0.980, -0.260),
      hand_r=s_v(0.200, 0.980, -0.300),
    ),
  ),
  (
    1740,
    0,
    brick_pose(
      hip=s_v(0.0000F, 0.7854F, 0.0000F),
      lean=0.0200F,
      head_yaw=-0.1000F,
      foot_l=s_v(-0.1530F, 0.1300F, 0.0438F),
      foot_r=s_v(0.1530F, 0.1300F, -0.0438F),
      blade_r=s_v(0.6000F, -0.4000F, -0.3000F),
      hand_l=s_v(-0.320, 0.920, -0.160),
      hand_r=s_v(0.340, 0.920, -0.140),
    ),
  ),
  (
    1800,
    0,
    brick_pose(
      hip=s_v(0.0000F, 0.6248F, 0.0000F),
      lean=-0.3200F,
      head_pitch=0.1000F,
      foot_l=s_v(-0.2210F, 0.1300F, 0.1314F),
      foot_r=s_v(0.2210F, 0.1300F, -0.1314F),
      blade_r=s_v(0.7000F, -0.3000F, 0.1000F),
      hand_l=s_v(-0.300, 0.880, -0.280),
      hand_r=s_v(0.320, 0.900, -0.260),
    ),
  ),
  (
    1860,
    0,
    brick_pose(
      hip=s_v(0.0000F, 0.9460F, 0.0000F),
      lean=-0.1000F,
      head_pitch=0.1600F,
      foot_l=s_v(-0.1700F, 0.3490F, 0.1752F),
      foot_r=s_v(0.1700F, 0.3198F, -0.1460F),
      blade_r=s_v(0.4000F, 0.7000F, -0.5000F),
      hand_l=s_v(-0.340, 1.200, -0.200),
      hand_r=s_v(0.360, 1.280, -0.120),
    ),
  ),
  (
    1920,
    0,
    brick_pose(
      hip=s_v(0.0000F, 1.0044F, 0.0000F),
      lean=-0.2400F,
      twist=0.6200F,
      head_yaw=0.2400F,
      head_pitch=0.0800F,
      foot_l=s_v(-0.1870F, 0.3928F, 0.2190F),
      foot_r=s_v(0.2040F, 0.3636F, -0.1898F),
      blade_r=s_v(0.8000F, 0.1000F, -0.4000F),
      hand_l=s_v(-0.200, 1.060, -0.360),
      hand_r=s_v(0.100, 1.180, -0.400),
    ),
  ),
  (
    1980,
    0,
    brick_pose(
      hip=s_v(0.0000F, 0.8584F, 0.0000F),
      lean=-0.1800F,
      twist=0.3000F,
      head_yaw=0.1200F,
      foot_l=s_v(-0.1870F, 0.2614F, 0.1606F),
      foot_r=s_v(0.1870F, 0.2468F, -0.1460F),
      blade_r=s_v(0.8000F, 0.1000F, -0.4000F),
      hand_l=s_v(-0.260, 1.000, -0.260),
      hand_r=s_v(0.220, 1.040, -0.340),
    ),
  ),
  (
    2040,
    0,
    brick_pose(
      hip=s_v(0.0000F, 0.6102F, 0.0000F),
      lean=-0.3400F,
      head_pitch=0.0400F,
      foot_l=s_v(-0.2380F, 0.1300F, 0.1460F),
      foot_r=s_v(0.2380F, 0.1300F, -0.1606F),
      blade_r=s_v(0.3000F, -0.5000F, -0.7000F),
      hand_l=s_v(-0.340, 0.860, -0.220),
      hand_r=s_v(0.300, 0.900, -0.300),
    ),
  ),
  (
    2100,
    0,
    brick_pose(
      hip=s_v(0.0000F, 0.7416F, 0.0000F),
      lean=0.2400F,
      roll=-0.1200F,
      twist=-0.3400F,
      head_yaw=-0.3000F,
      head_pitch=-0.0800F,
      foot_l=s_v(-0.1870F, 0.1300F, 0.0876F),
      foot_r=s_v(0.1870F, 0.1300F, -0.1022F),
      blade_r=s_v(0.2000F, 0.9000F, 0.3000F),
      hand_l=s_v(-0.300, 1.040, -0.140),
      hand_r=s_v(0.480, 1.120, 0.100),
    ),
  ),
  (
    2160,
    0,
    brick_pose(
      hip=s_v(0.0000F, 0.6394F, 0.0000F),
      lean=0.3600F,
      roll=-0.2400F,
      twist=-0.4200F,
      head_yaw=-0.3600F,
      head_pitch=-0.1200F,
      foot_l=s_v(-0.2040F, 0.1300F, 0.1168F),
      foot_r=s_v(0.2040F, 0.1300F, -0.1314F),
      blade_r=s_v(0.2000F, 0.9000F, 0.3000F),
      hand_l=s_v(-0.300, 0.960, -0.200),
      hand_r=s_v(0.440, 1.040, 0.140),
    ),
  ),
  (
    2220,
    0,
    brick_pose(
      hip=s_v(0.0000F, 0.4350F, 0.0000F),
      lean=0.6200F,
      roll=-0.4200F,
      twist=-0.3000F,
      head_yaw=-0.2800F,
      head_pitch=-0.1800F,
      foot_l=s_v(-0.2210F, 0.1300F, 0.1752F),
      foot_r=s_v(0.2210F, 0.1300F, -0.1752F),
      blade_r=s_v(0.2000F, 0.9000F, 0.3500F),
      hand_l=s_v(-0.300, 0.740, -0.240),
      hand_r=s_v(0.460, 0.800, 0.100),
    ),
  ),
  (
    2280,
    0,
    brick_pose(
      hip=s_v(0.0000F, 0.3036F, 0.0000F),
      lean=0.7800F,
      roll=-0.6200F,
      twist=-0.1600F,
      head_yaw=-0.2000F,
      head_pitch=-0.2200F,
      foot_l=s_v(-0.2380F, 0.1300F, 0.2044F),
      foot_r=s_v(0.2380F, 0.1300F, -0.2044F),
      blade_r=s_v(0.2000F, 0.9500F, 0.2500F),
      hand_l=s_v(-0.220, 0.860, -0.300),
      hand_r=s_v(0.360, 1.100, 0.140),
    ),
  ),
  (
    2340,
    0,
    brick_pose(
      hip=s_v(0.0000F, 0.3036F, 0.0000F),
      lean=0.7800F,
      roll=-0.6200F,
      twist=-0.1600F,
      head_yaw=-0.2000F,
      head_pitch=-0.2200F,
      foot_l=s_v(-0.2380F, 0.1300F, 0.2044F),
      foot_r=s_v(0.2380F, 0.1300F, -0.2044F),
      blade_r=s_v(0.2000F, 0.9500F, 0.2500F),
      hand_l=s_v(-0.220, 0.860, -0.300),
      hand_r=s_v(0.360, 1.100, 0.140),
    ),
  ),
  (
    2400,
    1,
    brick_pose(
      hip=s_v(0.0000F, 0.5664F, 0.0000F),
      lean=0.3400F,
      roll=-0.1800F,
      head_yaw=-0.1200F,
      foot_l=s_v(-0.2040F, 0.1300F, 0.1314F),
      foot_r=s_v(0.2040F, 0.1300F, -0.1460F),
      blade_r=s_v(0.1000F, -0.5000F, -0.8500F),
      hand_l=s_v(-0.240, 0.760, -0.440),
      hand_r=s_v(0.160, 0.800, -0.500),
    ),
  ),
  (
    2460,
    2,
    brick_pose(
      hip=s_v(0.0000F, 0.8146F, 0.0000F),
      lean=-0.1600F,
      head_yaw=0.0800F,
      head_pitch=0.2800F,
      foot_l=s_v(-0.1700F, 0.1300F, 0.0730F),
      foot_r=s_v(0.1700F, 0.1300F, -0.0730F),
      blade_r=s_v(0.8000F, -0.5000F, 0.1000F),
      hand_l=s_v(-0.460, 1.100, 0.040),
      hand_r=s_v(0.460, 1.100, 0.040),
    ),
  ),
  (
    2520,
    0,
    brick_pose(
      hip=s_v(0.0000F, 0.8146F, 0.0000F),
      lean=-0.1200F,
      head_yaw=-0.0800F,
      head_pitch=0.2400F,
      foot_l=s_v(-0.1700F, 0.1300F, 0.0730F),
      foot_r=s_v(0.1700F, 0.1300F, -0.0730F),
      blade_r=s_v(0.8000F, -0.6000F, 0.1000F),
      hand_l=s_v(-0.440, 1.040, 0.020),
      hand_r=s_v(0.440, 1.040, 0.020),
    ),
  ),
  (
    2580,
    0,
    brick_pose(
      hip=s_v(0.0000F, 0.7708F, 0.0000F),
      lean=-0.0600F,
      twist=-0.5200F,
      head_yaw=-0.2400F,
      foot_l=s_v(-0.1700F, 0.1300F, 0.0730F),
      foot_r=s_v(0.1700F, 0.1300F, -0.0876F),
      blade_r=s_v(0.2000F, 0.9000F, 0.4000F),
      hand_l=s_v(-0.220, 0.980, -0.220),
      hand_r=s_v(0.480, 1.160, 0.200),
    ),
  ),
  (
    2640,
    1,
    brick_pose(
      hip=s_v(0.0000F, 0.7562F, 0.0000F),
      lean=-0.1600F,
      twist=0.5400F,
      head_yaw=0.2200F,
      foot_l=s_v(-0.1870F, 0.1300F, 0.0876F),
      foot_r=s_v(0.1870F, 0.1300F, -0.1022F),
      blade_r=s_v(0.1000F, 0.6000F, -0.7000F),
      hand_l=s_v(-0.240, 0.960, -0.160),
      hand_r=s_v(0.160, 1.100, -0.520),
    ),
  ),
  (
    2660,
    2,
    brick_pose(
      hip=s_v(0.0000F, 0.7854F, 0.0000F),
      lean=-0.1200F,
      twist=0.3800F,
      head_yaw=0.4200F,
      head_pitch=-0.0800F,
      foot_l=s_v(-0.1700F, 0.1300F, 0.0730F),
      foot_r=s_v(0.1700F, 0.1300F, -0.0876F),
      blade_r=s_v(0.1000F, 0.9000F, -0.3000F),
      hand_l=s_v(-0.300, 0.940, -0.100),
      hand_r=s_v(0.240, 1.360, -0.300),
    ),
  ),
  (
    2700,
    0,
    brick_pose(
      hip=s_v(0.0000F, 0.7708F, 0.0000F),
      lean=-0.0800F,
      twist=0.2000F,
      head_yaw=0.1000F,
      foot_l=s_v(-0.1530F, 0.1300F, 0.0730F),
      foot_r=s_v(0.1530F, 0.1300F, -0.0730F),
      blade_r=s_v(0.1000F, 0.9000F, -0.3000F),
      hand_l=s_v(-0.340, 0.900, -0.100),
      hand_r=s_v(0.300, 0.960, -0.260),
    ),
  ),
  (
    2760,
    0,
    brick_pose(
      hip=s_v(0.0000F, 0.7927F, 0.0000F),
      lean=0.0400F,
      foot_l=s_v(-0.1360F, 0.1300F, 0.0584F),
      foot_r=s_v(0.1190F, 0.1300F, 0.0219F),
      blade_r=s_v(0.1000F, 0.9000F, -0.3000F),
      hand_l=s_v(-0.360, 0.860, -0.060),
      hand_r=s_v(0.360, 0.860, -0.060),
    ),
  ),
  (
    2880,
    0,
    brick_pose(
      hip=s_v(0.0000F, 0.7927F, 0.0000F),
      lean=0.0400F,
      foot_l=s_v(-0.1360F, 0.1300F, 0.0584F),
      foot_r=s_v(0.1190F, 0.1300F, 0.0219F),
      blade_r=s_v(0.1000F, 0.9000F, -0.3000F),
      hand_l=s_v(-0.360, 0.860, -0.060),
      hand_r=s_v(0.360, 0.860, -0.060),
    ),
  ),
]

///|
// a table of (tick, value) read at a tick, the way into the later key smooth, as the engine
// reads a smooth track
fn rain_key_at(table : Array[(Int32, Float)], tick : Int32) -> Float {
  let mut index = 0
  while index + 1 < table.length() && tick > table[index + 1].0 {
    index += 1
  }
  if index + 1 >= table.length() {
    return table[table.length() - 1].1
  }
  let (from, a) = table[index]
  let (to, b) = table[index + 1]
  a +
  (b - a) * s_smooth(Float::from_int(tick - from) / Float::from_int(to - from))
}

///|
// a table of (tick, x, y, z) read the same way
fn rain_key_vec(
  table : Array[(Int32, Float, Float, Float)],
  tick : Int32,
) -> Vec3F {
  let mut index = 0
  while index + 1 < table.length() && tick > table[index + 1].0 {
    index += 1
  }
  if index + 1 >= table.length() {
    let (_, x, y, z) = table[table.length() - 1]
    return s_v(x, y, z)
  }
  let (from, ax, ay, az) = table[index]
  let (to, bx, by, bz) = table[index + 1]
  let t = s_smooth(Float::from_int(tick - from) / Float::from_int(to - from))
  s_v(ax + (bx - ax) * t, ay + (by - ay) * t, az + (bz - az) * t)
}

///|
// where his root stands through the chapter and how it is turned: the keys the page's two tracks
// of him carry, read here the way the engine reads them, so his feet can be planted on the road
// under a root that moves. Heights are over the road; the two between 2160 and 2580 are the leap
// and the fall
let rain_father_path : Array[(Int32, Float, Float, Float)] = [
  (0, -0.9F, 0.0F, 0.5F),
  (300, -0.9F, 0.0F, 0.5F),
  (600, -0.8F, 0.0F, -0.2F),
  (900, -0.7F, 0.0F, -1.2F),
  (1200, -0.9F, 0.0F, -2.4F),
  (1500, -0.5F, 0.0F, -3.2F),
  (1800, -0.4F, 0.0F, -3.8F),
  (2160, -0.2F, 0.0F, -4.4F),
  (2340, -0.4F, 1.4F, -4.6F),
  (2460, -0.9F, 0.2F, -3.4F),
  (2580, -1.0F, 0.0F, -2.8F),
  (2700, -1.0F, 0.0F, -2.6F),
  (2880, -1.0F, 0.0F, -2.6F),
]

///|
let rain_father_turns : Array[(Int32, Float)] = [
  (0, 0.0F),
  (600, 0.0F),
  (720, 2.4F),
  (780, 0.0F),
  (2340, 0.0F),
  (2580, 2.7F),
  (2700, 0.0F),
  (2880, 0.0F),
]

///|
fn rain_father_root_at(tick : Int32, road_y : Float) -> Vec3F {
  let place = rain_key_vec(rain_father_path, tick)
  s_v(place.x, place.y + road_y, place.z)
}

///|
fn rain_father_root_yaw_at(tick : Int32) -> Float {
  rain_key_at(rain_father_turns, tick)
}

///|
// where his feet come down: the tick each lands, which foot, where in his root's frame, and how
// long the step takes. The case is thrown standing. He walks up the road in four steps, pivots on
// his left foot as he turns for the last stand and plants the right for the cut, then four steps
// to the middle of the bridge. In the domain each cut is a lunge and a recovery. He hops a
// shadow's blade and lands, gathers and leaps — through both of which his feet are the
// placement's own — and staggers to a stop when he comes down, where he stays for the throw
let rain_father_steps : Array[BrickStep] = [
  BrickStep::{
    tick: 345,
    side: -1,
    at: s_v(-0.13F, BRICK_ANKLE, -0.3F),
    swing: 16,
  },
  BrickStep::{
    tick: 435,
    side: 1,
    at: s_v(0.14F, BRICK_ANKLE, -0.34F),
    swing: 16,
  },
  BrickStep::{
    tick: 525,
    side: -1,
    at: s_v(-0.14F, BRICK_ANKLE, -0.38F),
    swing: 16,
  },
  BrickStep::{
    tick: 615,
    side: 1,
    at: s_v(0.15F, BRICK_ANKLE, -0.3F),
    swing: 16,
  },
  BrickStep::{
    tick: 690,
    side: -1,
    at: s_v(-0.34F, BRICK_ANKLE, 0.14F),
    swing: 14,
  },
  BrickStep::{
    tick: 762,
    side: 1,
    at: s_v(0.36F, BRICK_ANKLE, -0.24F),
    swing: 16,
  },
  BrickStep::{
    tick: 850,
    side: -1,
    at: s_v(-0.18F, BRICK_ANKLE, -0.36F),
    swing: 14,
  },
  BrickStep::{
    tick: 935,
    side: 1,
    at: s_v(0.15F, BRICK_ANKLE, -0.34F),
    swing: 14,
  },
  BrickStep::{
    tick: 1015,
    side: -1,
    at: s_v(-0.15F, BRICK_ANKLE, -0.36F),
    swing: 14,
  },
  BrickStep::{
    tick: 1095,
    side: 1,
    at: s_v(0.17F, BRICK_ANKLE, -0.36F),
    swing: 14,
  },
  BrickStep::{
    tick: 1175,
    side: -1,
    at: s_v(-0.2F, BRICK_ANKLE, -0.22F),
    swing: 14,
  },
  BrickStep::{
    tick: 1255,
    side: 1,
    at: s_v(0.2F, BRICK_ANKLE, -0.5F),
    swing: 12,
  },
  BrickStep::{
    tick: 1320,
    side: -1,
    at: s_v(-0.22F, BRICK_ANKLE, 0.02F),
    swing: 14,
  },
  BrickStep::{
    tick: 1400,
    side: 1,
    at: s_v(0.18F, BRICK_ANKLE, -0.48F),
    swing: 12,
  },
  BrickStep::{
    tick: 1470,
    side: -1,
    at: s_v(-0.22F, BRICK_ANKLE, -0.1F),
    swing: 14,
  },
  BrickStep::{
    tick: 1600,
    side: -1,
    at: s_v(-0.2F, BRICK_ANKLE, -0.46F),
    swing: 12,
  },
  BrickStep::{
    tick: 1680,
    side: 1,
    at: s_v(0.18F, BRICK_ANKLE, -0.14F),
    swing: 14,
  },
  BrickStep::{
    tick: 1750,
    side: -1,
    at: s_v(-0.16F, BRICK_ANKLE, -0.2F),
    swing: 14,
  },
  BrickStep::{
    tick: 1835,
    side: 1,
    at: s_v(0.18F, BRICK_ANKLE, -0.3F),
    swing: 12,
  },
  BrickStep::{
    tick: 1990,
    side: -1,
    at: s_v(-0.2F, BRICK_ANKLE, -0.3F),
    swing: 10,
  },
  BrickStep::{
    tick: 2030,
    side: 1,
    at: s_v(0.2F, BRICK_ANKLE, -0.06F),
    swing: 12,
  },
  BrickStep::{
    tick: 2100,
    side: -1,
    at: s_v(-0.18F, BRICK_ANKLE, -0.16F),
    swing: 14,
  },
  BrickStep::{
    tick: 2160,
    side: 1,
    at: s_v(0.16F, BRICK_ANKLE, -0.1F),
    swing: 12,
  },
  BrickStep::{
    tick: 2490,
    side: -1,
    at: s_v(-0.3F, BRICK_ANKLE, -0.18F),
    swing: 10,
  },
  BrickStep::{
    tick: 2530,
    side: 1,
    at: s_v(0.26F, BRICK_ANKLE, 0.06F),
    swing: 12,
  },
  BrickStep::{
    tick: 2600,
    side: -1,
    at: s_v(-0.18F, BRICK_ANKLE, 0.0F),
    swing: 14,
  },
  BrickStep::{
    tick: 2650,
    side: 1,
    at: s_v(0.15F, BRICK_ANKLE, -0.08F),
    swing: 12,
  },
]

///|
// the two spans his feet are off the road: the hop through the spear rain and the leap
let rain_father_air : Array[(Int32, Int32)] = [(1852, 1988), (2282, 2488)]

///|
// the placement at a tick, eased into the key it is on its way to
fn rain_father_pose_at(tick : Int32) -> BrickPose {
  let keys = rain_father_keys
  if tick <= keys[0].0 {
    return keys[0].2
  }
  let mut index = 0
  while index + 1 < keys.length() && tick > keys[index + 1].0 {
    index += 1
  }
  if index + 1 >= keys.length() {
    return keys[keys.length() - 1].2
  }
  let (from, _, a) = keys[index]
  let (to, ease, b) = keys[index + 1]
  let t = s_clamp01(Float::from_int(tick - from) / Float::from_int(to - from))
  let way = if ease == RAIN_F_STRIKE {
    s_smooth(s_clamp01((t - 0.55F) / 0.45F))
  } else if ease == RAIN_F_RECOVER {
    1.0F - o_pow(1.0F - t, 2.4F)
  } else if ease == RAIN_F_EASE {
    s_smooth(t)
  } else {
    s_smooth(t)
  }
  brick_mix(a, b, way)
}

///|
// his skeleton at a tick: the placement, settled under the feet as they come down, and with the
// feet planted on the road step by step under the root's own way along it
fn rain_father_skeleton(tick : Int32, road_y : Float) -> Array[RigBone] {
  let pose = rain_father_pose_at(tick)
  brick_settle(pose, tick, rain_father_steps)
  brick_planted(
    pose,
    tick,
    rain_father_pose_at,
    fn(at : Int32) -> Vec3F { rain_father_root_at(at, road_y) },
    rain_father_root_yaw_at,
    rain_father_steps,
    rain_father_air,
  )
  brick_world(pose, 1.0F)
}

///|
// what the father wears over the figure: his hair, a crop swept back with a jagged fringe; the
// coat, a skirt from the hips to below the knee open up the front; its collar standing round the
// neck and its two lapels over the chest
fn rain_father_dress(
  sink : MeshSink,
  skin : RigSkin,
  rest : Array[RigBone],
  plan : SkinPlan,
  scale : Float,
) -> Unit {
  let s = scale
  brick_wear(
    sink,
    skin,
    rest,
    plan,
    s,
    BrickWear::{
      front: 0.335F,
      side: 0.215F,
      back: 0.09F,
      top: 0.035F,
      lean: 0.035F,
      off: 0.016F,
      teeth: 5,
      tooth: 0.026F,
      grooves: 7,
      groove: 0.006F,
    },
    BRICK_SK_HAIR,
  )
  brick_coat(sink, skin, rest, plan, s, 0.52F, 0.07F, 0.2F)
  let neck = rest[BRICK_B_HEAD].position
  let chest = rest[BRICK_B_CHEST].rotation
  let from = sink.cursor / 8
  brick_band(
    sink,
    s_v(neck.x, neck.y - 0.02F * s, neck.z),
    0.2F * s,
    0.075F * s,
    0.08F * s,
    sides=40,
    uv=brick_uv(plan, BRICK_SK_COAT),
  )
  skin.run(sink.cursor / 8 - from, fn(_at : Int32) { skin.one(BRICK_B_CHEST) })
  for side in [-1.0F, 1.0F] {
    let from = sink.cursor / 8
    let turn = s_rot_mul(chest, s_rot_axis(2, -side * 0.5F))
    let base = s_rot_apply(
      chest,
      s_v(side * 0.055F * s, neck.y - 0.22F * s, -0.178F * s),
    )
    brick_solid(
      sink,
      base,
      turn,
      0.19F * s,
      (0.07F * s, 0.014F * s),
      (0.088F * s, 0.014F * s),
      fillet=0.006F * s,
      sides=16,
      uv=brick_uv(plan, BRICK_SK_COAT),
    )
    skin.run(sink.cursor / 8 - from, fn(_at : Int32) { skin.one(BRICK_B_CHEST) })
  }
}

///|
// the whole of the father on his still skeleton, into a sink with its skin
fn rain_father_figure(
  sink : MeshSink,
  skin : RigSkin,
  rest : Array[RigBone],
  scale : Float,
) -> Unit {
  let plan = rain_father_plan()
  brick_body(sink, skin, rest, plan, scale)
  rain_father_dress(sink, skin, rest, plan, scale)
}

///|
// his body mesh under a cache key: the figure written once to count and once to keep, the skin
// of the keeping write. The still skeleton is his first placement, standing on the road
fn rain_father_body_mesh(state : AppState) -> (Int32, RigSkin) {
  let rest = rain_father_skeleton(RAIN_F_STILL, 0.0F)
  let cached = js_get(to_js(state.mesh_cache), "rain-father-body")
  if !(js_is_undefined(cached) || js_is_null(cached)) {
    let skin = rig_skin_new(BRICK_STILL)
    rain_father_figure(s_sink_new(1024 * 8, true), skin, rest, 1.0F)
    return (from_js(cached), skin)
  }
  let counting = s_sink_new(32768 * 8, true)
  rain_father_figure(counting, rig_skin_new(BRICK_STILL), rest, 1.0F)
  let data = js_f32_array_new(counting.cursor)
  let sink = MeshSink::{ data, cursor: 0, indices: [], indexed: false, }
  let skin = rig_skin_new(BRICK_STILL)
  rain_father_figure(sink, skin, rest, 1.0F)
  let id = js_int(
    call_engine(state, "uploadMesh", [
      to_js(data),
      to_js(js_array_from(counting.indices)),
    ]),
    "id",
  )
  js_set(state.mesh_cache, "rain-father-body", to_js(id))
  (id, skin)
}

///|
// the point the right clip holds a bar at, in the hand's frame: the stud runs down -y, the clip
// opens toward -z and the bar it holds lies along x, through this point
fn rain_father_grip() -> Vec3F {
  s_v(0.0F, -0.102F, 0.0F)
}

///|
// a flat bar of steel, the blade: from its guard out along +x in the hand's frame, the way the
// clip holds it, a katana's length
fn rain_father_blade_mesh(state : AppState) -> Int32 {
  s_sink_upload(
    state,
    "rain-father-blade",
    fn(sink : MeshSink) {
      let flat = fn(_up : Float, _round : Float) -> (Float, Float) {
        (0.0F, 0.0F)
      }
      let grip = rain_father_grip()
      brick_solid(
        sink,
        s_v(grip.x + 0.115F, grip.y, grip.z),
        rig_carry(s_v(0.0F, 1.0F, 0.0F), s_v(1.0F, 0.0F, 0.0F)),
        0.915F,
        (0.026F, 0.008F),
        (0.013F, 0.005F),
        fillet=0.004F,
        sides=12,
        power=3,
        rows=6,
        uv=flat,
      )
    },
    capacity=2048,
  )
}

///|
// what the clip holds: the bar through it with a pommel behind and a guard before the blade
fn rain_father_hilt_mesh(state : AppState) -> Int32 {
  s_sink_upload(
    state,
    "rain-father-hilt",
    fn(sink : MeshSink) {
      let flat = fn(_up : Float, _round : Float) -> (Float, Float) {
        (0.0F, 0.0F)
      }
      let grip = rain_father_grip()
      brick_round(
        sink,
        s_v(grip.x - 0.04F, grip.y, grip.z),
        s_v(grip.x + 0.112F, grip.y, grip.z),
        0.019F,
        0.019F,
        sides=10,
        uv=flat,
      )
      brick_round(
        sink,
        s_v(grip.x - 0.062F, grip.y, grip.z),
        s_v(grip.x - 0.03F, grip.y, grip.z),
        0.024F,
        0.024F,
        sides=10,
        uv=flat,
      )
      brick_solid(
        sink,
        s_v(grip.x + 0.1F, grip.y, grip.z),
        rig_carry(s_v(0.0F, 1.0F, 0.0F), s_v(1.0F, 0.0F, 0.0F)),
        0.014F,
        (0.052F, 0.036F),
        (0.052F, 0.036F),
        fillet=0.004F,
        sides=16,
        uv=flat,
      )
    },
    capacity=2048,
  )
}

///|
// a ribbon the blade's sweep leaves: in the hand's frame, a fan out along the blade and curling
// toward `side`, widest in the middle of its length
fn rain_father_ribbon_mesh(
  state : AppState,
  key : String,
  side : Float,
  width : Float,
  reach : Float,
) -> Int32 {
  s_sink_upload(
    state,
    key,
    fn(sink : MeshSink) {
      let stations = 20
      let base = sink.cursor / 8
      let grip = rain_father_grip()
      for index in 0..<stations {
        let t = Float::from_int(index) / Float::from_int(stations - 1)
        let centre = s_v(
          grip.x + 0.12F + reach * t,
          grip.y,
          grip.z + side * 0.62F * t * t,
        )
        let across = vector_normalize(s_v(0.0F, 1.0F, side * 0.9F * t))
        let half = width * (0.08F + 0.92F * o_pow(s_sin(3.1415927F * t), 0.7F))
        let a = vector_sub(centre, vector_scale(across, half))
        let b = vector_add(centre, vector_scale(across, half))
        let normal = vector_normalize(s_v(0.0F, 0.2F, 1.0F))
        s_sink_vertex(sink, a, normal, 0.0F, t)
        s_sink_vertex(sink, b, normal, 1.0F, t)
      }
      for index in 0..<(stations - 1) {
        let a = base + index * 2
        let b = a + 1
        let c = a + 2
        let d = a + 3
        s_sink_tri(sink, a, b, c)
        s_sink_tri(sink, b, d, c)
      }
    },
    capacity=128,
  )
}

///|
fn rain_father_trail_keys(delay : Int32) -> Array[JsValue] {
  let windows : Array[(Int32, Int32, Float)] = [
    (870, 1050, 0.72F),
    (1350, 1660, 0.82F),
    (1840, 2050, 0.68F),
    (2220, 2380, 0.95F),
  ]
  let keys : Array[JsValue] = [s_key4(0.0F, 0.0F, 0.0F, 0.0F)]
  for (from, to, peak) in windows {
    let start = from + delay
    let end = to + delay
    keys.push(s_key4(Float::from_int(start - 36), 0.0F, 0.0F, 0.0F))
    keys.push(s_key4(Float::from_int(start), peak, 0.0F, 0.0F))
    keys.push(s_key4(Float::from_int(start + 54), peak * 0.88F, 0.0F, 0.0F))
    keys.push(s_key4(Float::from_int(end), 0.0F, 0.0F, 0.0F))
  }
  keys.push(s_key4(Float::from_int(RAIN_LOOP), 0.0F, 0.0F, 0.0F))
  keys
}

///|
// the two tracks of his root: where it stands and how it is turned, from the tables his feet read
fn rain_father_root_tracks(
  state : AppState,
  root : Int32,
  road_y : Float,
) -> Unit {
  let places : Array[JsValue] = []
  for (tick, x, over, z) in rain_father_path {
    places.push(s_key4(Float::from_int(tick), x, over + road_y, z))
  }
  s_track_keys(state, 20, root, "position", "loop", "smooth", RAIN_LOOP, places)
  let turns : Array[JsValue] = []
  for (tick, yaw) in rain_father_turns {
    turns.push(s_key4(Float::from_int(tick), 0.0F, yaw, 0.0F))
  }
  s_track_keys(state, 21, root, "rotation", "loop", "smooth", RAIN_LOOP, turns)
}

///|
fn rain_father_build(state : AppState, pos : Vec3F) -> RainFatherRig {
  let root = rain_root(state, pos, "Char_Father")
  let road_y = pos.y
  rain_father_root_tracks(state, root, road_y)
  let rim_carrier = rain_root(
    state,
    s_v(2.4F, 2.8F, 1.2F),
    "Char_Father_MoonRim",
  )
  engine_do(state, "parent", [to_js(rim_carrier), to_js(root)])
  let rim_lamp = js_object_new()
  js_set(rim_lamp, "target", to_js(rim_carrier))
  js_set(rim_lamp, "color", to_js(0x7FA9D8))
  js_set(rim_lamp, "intensity", to_js(0.75F))
  engine_do(state, "lamp", [to_js(rim_lamp)])
  let (mesh_id, skin) = rain_father_body_mesh(state)
  let mesh = rain_mesh_part(
    state,
    root,
    mesh_id,
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0xFFFFFF,
    "Char_Father_Body",
  )
  brick_skin(
    state,
    "rain-father-skin",
    mesh,
    rain_father_plan(),
    BrickColours::atlas(rain_father_colours()),
  )
  // the plastic of a toy out in the rain: smooth, with a wet coat over it
  s_mat(state, mesh, 0.0F, 0.4F, clearcoat=0.32F)
  engine_do(state, "specular", [to_js(mesh), to_js(0.5F)])
  let bones = brick_bind(
    state,
    root,
    mesh_id,
    skin,
    fn(tick : Int32) -> Array[RigBone] { rain_father_skeleton(tick, road_y) },
    RAIN_F_TRACK,
    "Char_Father",
    RAIN_LOOP,
    step=RAIN_F_STEP,
  )
  let hand = bones[BRICK_B_HAND_R]
  let sword = rain_mesh_part(
    state,
    hand,
    rain_father_blade_mesh(state),
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0xC9D2DA,
    "Prop_LongBlade",
  )
  s_mat(state, sword, 0.9F, 0.26F, clearcoat=0.2F)
  let hilt = rain_mesh_part(
    state,
    sword,
    rain_father_hilt_mesh(state),
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0x201C1A,
    "Prop_LongBlade_Hilt",
  )
  s_mat(state, hilt, 0.1F, 0.45F)
  let trail0 = rain_mesh_part(
    state,
    hand,
    rain_father_ribbon_mesh(state, "rain-father-slash-a", 1.0F, 0.11F, 0.92F),
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0x82D8FF,
    "Char_Father_SlashTrail_A",
  )
  let trail1 = rain_mesh_part(
    state,
    hand,
    rain_father_ribbon_mesh(state, "rain-father-slash-b", -1.0F, 0.065F, 0.78F),
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0xC4F0FF,
    "Char_Father_SlashTrail_B",
  )
  for trail in [trail0, trail1] {
    engine_do(state, "opacityMode", [to_js(trail), to_js("additive")])
    engine_do(state, "opacity", [to_js(trail), to_js(0.0F)])
    s_mat(state, trail, 0.0F, 0.22F, emissive=2.8F)
  }
  s_track_keys(
    state,
    47,
    trail0,
    "opacity",
    "loop",
    "linear",
    RAIN_LOOP,
    rain_father_trail_keys(0),
  )
  s_track_keys(
    state,
    48,
    trail1,
    "opacity",
    "loop",
    "linear",
    RAIN_LOOP,
    rain_father_trail_keys(18),
  )
  // the blade leaves his hand for the last throw: a second one, folded away until then, that
  // flies from where his hand is to the water wall; the blade in his hand folds away with it
  let thrown_sword = s_spawn_mesh(
    state,
    rain_father_blade_mesh(state),
    s_v(-1.0F, 1.2F, -2.6F),
    s_v(0.001F, 0.001F, 0.001F),
    Vec3F::zero(),
    0xC9D2DA,
    label="Prop_LongBlade_Thrown",
  )
  s_mat(state, thrown_sword, 0.9F, 0.26F, clearcoat=0.2F)
  let thrown_hilt = rain_mesh_part(
    state,
    thrown_sword,
    rain_father_hilt_mesh(state),
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0x201C1A,
    "Prop_LongBlade_Thrown_Hilt",
  )
  s_mat(state, thrown_hilt, 0.1F, 0.45F)
  s_track_keys(state, 49, sword, "scale", "loop", "smooth", RAIN_LOOP, [
    s_key4(0.0F, 1.0F, 1.0F, 1.0F),
    s_key4(2560.0F, 1.0F, 1.0F, 1.0F),
    s_key4(2700.0F, 1.0F, 1.0F, 1.0F),
    s_key4(2706.0F, 0.001F, 0.001F, 0.001F),
    s_key4(Float::from_int(RAIN_LOOP), 0.001F, 0.001F, 0.001F),
  ])
  s_track_keys(
    state,
    131,
    thrown_sword,
    "position",
    "loop",
    "linear",
    RAIN_LOOP,
    [
      s_key4(0.0F, -1.0F, 1.2F, -2.6F),
      s_key4(2696.0F, -1.0F, 1.2F, -2.6F),
      s_key4(2700.0F, -1.0F, 1.2F, -2.6F),
      s_key4(2760.0F, -1.4F, 2.2F, -5.2F),
      s_key4(2820.0F, -1.4F, 0.15F, -7.2F),
      s_key4(Float::from_int(RAIN_LOOP), -1.4F, 0.15F, -7.2F),
    ],
  )
  s_track_keys(
    state,
    132,
    thrown_sword,
    "rotation",
    "loop",
    "linear",
    RAIN_LOOP,
    [
      s_key4(0.0F, 0.0F, 0.0F, 0.0F),
      s_key4(2700.0F, 0.0F, 0.0F, 0.0F),
      s_key4(2760.0F, 3.2F, 1.4F, 2.2F),
      s_key4(2820.0F, 6.0F, 2.6F, 4.4F),
      s_key4(Float::from_int(RAIN_LOOP), 6.0F, 2.6F, 4.4F),
    ],
  )
  s_track_keys(state, 133, thrown_sword, "scale", "loop", "linear", RAIN_LOOP, [
    s_key4(0.0F, 0.001F, 0.001F, 0.001F),
    s_key4(2696.0F, 0.001F, 0.001F, 0.001F),
    s_key4(2700.0F, 1.0F, 1.0F, 1.0F),
    s_key4(Float::from_int(RAIN_LOOP), 1.0F, 1.0F, 1.0F),
  ])
  // breathing, a roll of the shoulders, a turn of the head and a sway of the pelvis, over the
  // placement
  s_track_keys(
    state,
    350,
    bones[BRICK_B_CHEST],
    "position",
    "loop",
    "smooth",
    120,
    [
      s_key4(0.0F, 0.0F, 0.0F, 0.0F),
      s_key4(30.0F, 0.0F, 0.008F, 0.0F),
      s_key4(60.0F, 0.0F, 0.0F, 0.0F),
      s_key4(90.0F, 0.0F, -0.003F, 0.0F),
      s_key4(120.0F, 0.0F, 0.0F, 0.0F),
    ],
    relative=true,
  )
  s_track_keys(
    state,
    351,
    bones[BRICK_B_CHEST],
    "rotation",
    "loop",
    "smooth",
    180,
    [
      s_key4(0.0F, 0.0F, 0.0F, 0.0F),
      s_key4(45.0F, 0.0F, 0.0F, 0.012F),
      s_key4(90.0F, 0.0F, 0.0F, 0.0F),
      s_key4(135.0F, 0.0F, 0.0F, -0.008F),
      s_key4(180.0F, 0.0F, 0.0F, 0.0F),
    ],
    relative=true,
    angles=true,
  )
  s_track_keys(
    state,
    352,
    bones[BRICK_B_HEAD],
    "rotation",
    "loop",
    "smooth",
    240,
    [
      s_key4(0.0F, 0.0F, 0.0F, 0.0F),
      s_key4(60.0F, 0.0F, 0.015F, 0.0F),
      s_key4(120.0F, 0.0F, -0.01F, 0.0F),
      s_key4(180.0F, 0.0F, 0.02F, 0.0F),
      s_key4(240.0F, 0.0F, 0.0F, 0.0F),
    ],
    relative=true,
    angles=true,
  )
  s_track_keys(
    state,
    353,
    bones[BRICK_B_PELVIS],
    "rotation",
    "loop",
    "smooth",
    150,
    [
      s_key4(0.0F, 0.0F, 0.0F, 0.0F),
      s_key4(50.0F, 0.004F, 0.0F, 0.0F),
      s_key4(100.0F, -0.003F, 0.0F, 0.0F),
      s_key4(150.0F, 0.0F, 0.0F, 0.0F),
    ],
    relative=true,
    angles=true,
  )
  RainFatherRig::{
    root,
    mesh,
    pelvis: bones[BRICK_B_PELVIS],
    chest: bones[BRICK_B_CHEST],
    head: bones[BRICK_B_HEAD],
    sword,
    thrown_sword,
    trails: [trail0, trail1],
  }
}

///|
// the albedo of one figure of bricks' atlas, for a test to read: 0 the father's, 1 the son's,
// 2 Odin's, 3 an assassin's
#export_name("rain_brick_atlas_debug")
pub fn rain_brick_atlas_debug(figure : Int32) -> JsValue {
  let (plan, colours) = if figure == 0 {
    (rain_father_plan(), BrickColours::atlas(rain_father_colours()))
  } else if figure == 1 {
    (rain_son_plan(), BrickColours::atlas(rain_son_colours()))
  } else if figure == 2 {
    (rain_odin_plan(), BrickColours::atlas(rain_odin_colours()))
  } else {
    (rain_shadow_plan(), BrickColours::atlas(rain_shadow_colours()))
  }
  to_js(brick_albedo(plan, colours))
}

///|
// where the bones of one figure of bricks stand at a tick, in its root's frame at the figure's
// own size and seventeen to a skeleton, for a test to read: 0 the father's (over ground at
// height 0), 1 the son's, 2 Odin's, and from 3 the assassins' in order
#export_name("rain_brick_joints_debug")
pub fn rain_brick_joints_debug(figure : Int32, tick : Int32) -> JsValue {
  let bones = if figure == 0 {
    rain_father_skeleton(tick, 0.0F)
  } else if figure == 1 {
    rain_son_skeleton(tick)
  } else if figure == 2 {
    rain_odin_skeleton(tick)
  } else {
    let mut index = figure - 3
    if index < 0 {
      index = 0
    }
    if index > 19 {
      index = 19
    }
    rain_shadow_skeleton(index, tick)
  }
  let out : Array[JsValue] = []
  for bone in bones {
    out.push(to_js(bone.position.x))
    out.push(to_js(bone.position.y))
    out.push(to_js(bone.position.z))
  }
  to_js(js_array_from(out))
}

///|
// where the father's root stands and how it is turned at a tick, over ground at height 0, for
// a test to read
#export_name("rain_brick_root_debug")
pub fn rain_brick_root_debug(tick : Int32) -> JsValue {
  let at = rain_father_root_at(tick, 0.0F)
  let out : Array[JsValue] = [
    to_js(at.x),
    to_js(at.y),
    to_js(at.z),
    to_js(rain_father_root_yaw_at(tick)),
  ]
  to_js(js_array_from(out))
}

///|
// what an assassin gives off of its own light, the atlas beside its albedo, for a test to read
#export_name("rain_brick_glow_debug")
pub fn rain_brick_glow_debug() -> JsValue {
  to_js(brick_glow(rain_shadow_plan(), rain_shadow_glow))
}
