///|
const RAIN_F_STILL : Int32 = 0

///|
const RAIN_F_PELVIS : Int32 = 1

///|
const RAIN_F_SPINE : Int32 = 2

///|
const RAIN_F_CHEST : Int32 = 3

///|
const RAIN_F_HEAD : Int32 = 4

///|
const RAIN_F_ARM_L : Int32 = 5

///|
const RAIN_F_FORE_L : Int32 = 6

///|
const RAIN_F_HAND_L : Int32 = 7

///|
const RAIN_F_ARM_R : Int32 = 8

///|
const RAIN_F_FORE_R : Int32 = 9

///|
const RAIN_F_HAND_R : Int32 = 10

///|
const RAIN_F_THIGH_L : Int32 = 11

///|
const RAIN_F_SHIN_L : Int32 = 12

///|
const RAIN_F_FOOT_L : Int32 = 13

///|
const RAIN_F_THIGH_R : Int32 = 14

///|
const RAIN_F_SHIN_R : Int32 = 15

///|
const RAIN_F_FOOT_R : Int32 = 16

///|
const RAIN_F_BONES : Int32 = 17

///|
const RAIN_F_TRACK : Int32 = 22

///|
const RAIN_F_STEP : Int32 = 3

///|
const RAIN_F_SK_COAT : Int32 = 0

///|
const RAIN_F_SK_LAPEL : Int32 = 1

///|
const RAIN_F_SK_LEATHER : Int32 = 2

///|
const RAIN_F_SK_TROUSERS : Int32 = 3

///|
const RAIN_F_SK_SKIN : Int32 = 4

///|
const RAIN_F_SK_HAIR : Int32 = 5

///|
const RAIN_F_SK_FACE : Int32 = 6

///|
const RAIN_F_SK_METAL : Int32 = 7

///|
const RAIN_F_SK_EYE : Int32 = 8

///|
const RAIN_F_SK_LINING : Int32 = 9

///|
const RAIN_F_SK_REGIONS : Int32 = 10

///|
priv struct RainFatherPose {
  mut hip : Vec3F
  yaw : Float
  mut lean : Float
  roll : Float
  twist : Float
  head_yaw : Float
  head_pitch : Float
  mut hand_l : Vec3F
  mut hand_r : Vec3F
  mut foot_l : Vec3F
  mut foot_r : Vec3F
  pole_l : Vec3F
  pole_r : Vec3F
  knee_pole : Vec3F
}

///|
fn rain_father_pose(
  hip~ : Vec3F = s_v(0.0F, 0.96F, 0.0F),
  yaw~ : Float = 0.0F,
  lean~ : Float = 0.0F,
  roll~ : Float = 0.0F,
  twist~ : Float = 0.0F,
  head_yaw~ : Float = 0.0F,
  head_pitch~ : Float = 0.0F,
  hand_l~ : Vec3F = s_v(-0.31F, 0.93F, 0.02F),
  hand_r~ : Vec3F = s_v(0.31F, 0.93F, 0.02F),
  foot_l~ : Vec3F = s_v(-0.14F, 0.12F, 0.03F),
  foot_r~ : Vec3F = s_v(0.14F, 0.12F, 0.03F),
  pole_l~ : Vec3F = s_v(-0.62F, 1.10F, 0.28F),
  pole_r~ : Vec3F = s_v(0.62F, 1.10F, 0.28F),
  knee_pole~ : Vec3F = s_v(0.0F, 0.52F, -1.0F),
) -> RainFatherPose {
  RainFatherPose::{
    hip,
    yaw,
    lean,
    roll,
    twist,
    head_yaw,
    head_pitch,
    hand_l,
    hand_r,
    foot_l,
    foot_r,
    pole_l,
    pole_r,
    knee_pole,
  }
}

///|
let rain_father_keys : Array[(Int32, RainFatherPose)] = [
  (0, rain_father_pose()),
  (120, rain_father_pose(head_yaw=-0.08F, head_pitch=0.02F)),
  (
    180,
    rain_father_pose(
      lean=-0.06F,
      twist=-0.28F,
      hand_l=s_v(-0.40F, 1.20F, 0.24F),
      hand_r=s_v(0.34F, 1.00F, 0.04F),
      head_yaw=0.18F,
    ),
  ),
  (
    225,
    rain_father_pose(
      lean=-0.14F,
      twist=0.38F,
      hand_l=s_v(-0.20F, 1.27F, -0.52F),
      hand_r=s_v(0.35F, 0.98F, 0.08F),
      head_yaw=-0.12F,
    ),
  ),
  (
    270,
    rain_father_pose(
      lean=-0.08F,
      twist=0.16F,
      hand_l=s_v(-0.13F, 1.02F, -0.40F),
      hand_r=s_v(0.33F, 0.95F, 0.05F),
    ),
  ),
  (
    330,
    rain_father_pose(
      hip=s_v(0.0F, 0.94F, 0.0F),
      lean=0.08F,
      hand_l=s_v(-0.32F, 1.00F, -0.18F),
      hand_r=s_v(0.32F, 1.00F, 0.20F),
      foot_l=s_v(-0.14F, 0.12F, -0.20F),
      foot_r=s_v(0.14F, 0.12F, 0.22F),
    ),
  ),
  (
    420,
    rain_father_pose(
      hip=s_v(0.0F, 0.95F, 0.0F),
      lean=0.09F,
      hand_l=s_v(-0.32F, 1.00F, 0.20F),
      hand_r=s_v(0.32F, 1.00F, -0.18F),
      foot_l=s_v(-0.14F, 0.12F, 0.22F),
      foot_r=s_v(0.14F, 0.12F, -0.20F),
    ),
  ),
  (
    510,
    rain_father_pose(
      hip=s_v(0.0F, 0.94F, 0.0F),
      yaw=-0.12F,
      lean=0.07F,
      twist=-0.18F,
      hand_l=s_v(-0.34F, 1.04F, -0.16F),
      hand_r=s_v(0.30F, 0.98F, 0.20F),
      foot_l=s_v(-0.16F, 0.12F, -0.18F),
      foot_r=s_v(0.16F, 0.12F, 0.20F),
      head_yaw=0.22F,
    ),
  ),
  (
    600,
    rain_father_pose(
      hip=s_v(0.0F, 0.95F, 0.0F),
      yaw=-0.20F,
      lean=0.06F,
      twist=-0.30F,
      hand_l=s_v(-0.35F, 1.02F, 0.18F),
      hand_r=s_v(0.30F, 1.00F, -0.16F),
      foot_l=s_v(-0.16F, 0.12F, 0.18F),
      foot_r=s_v(0.16F, 0.12F, -0.18F),
      head_yaw=0.32F,
    ),
  ),
  (
    690,
    rain_father_pose(
      hip=s_v(0.0F, 0.90F, 0.0F),
      yaw=-0.28F,
      lean=0.02F,
      twist=-0.42F,
      hand_l=s_v(-0.38F, 1.06F, 0.10F),
      hand_r=s_v(0.28F, 1.02F, -0.08F),
      foot_l=s_v(-0.18F, 0.12F, 0.10F),
      foot_r=s_v(0.18F, 0.12F, -0.12F),
      head_yaw=0.42F,
    ),
  ),
  (
    750,
    rain_father_pose(
      hip=s_v(0.0F, 0.92F, 0.0F),
      yaw=-0.10F,
      twist=-0.20F,
      hand_l=s_v(-0.36F, 1.08F, 0.02F),
      hand_r=s_v(0.30F, 1.04F, -0.04F),
      foot_l=s_v(-0.18F, 0.12F, 0.06F),
      foot_r=s_v(0.18F, 0.12F, -0.08F),
      head_yaw=0.20F,
    ),
  ),
  (
    840,
    rain_father_pose(
      hip=s_v(0.0F, 0.90F, 0.0F),
      lean=-0.08F,
      twist=-0.58F,
      hand_l=s_v(-0.22F, 1.18F, -0.12F),
      hand_r=s_v(0.50F, 1.36F, 0.28F),
      foot_l=s_v(-0.20F, 0.12F, 0.08F),
      foot_r=s_v(0.20F, 0.12F, -0.10F),
      head_yaw=-0.28F,
    ),
  ),
  (
    900,
    rain_father_pose(
      hip=s_v(0.0F, 0.88F, 0.0F),
      lean=-0.20F,
      twist=0.76F,
      hand_l=s_v(-0.18F, 1.12F, -0.22F),
      hand_r=s_v(-0.40F, 1.16F, -0.48F),
      foot_l=s_v(-0.22F, 0.12F, 0.12F),
      foot_r=s_v(0.22F, 0.12F, -0.14F),
      head_yaw=0.32F,
    ),
  ),
  (
    960,
    rain_father_pose(
      hip=s_v(0.0F, 0.86F, 0.0F),
      lean=-0.16F,
      twist=0.44F,
      hand_l=s_v(-0.16F, 1.02F, -0.18F),
      hand_r=s_v(-0.50F, 0.96F, -0.22F),
      foot_l=s_v(-0.24F, 0.12F, 0.14F),
      foot_r=s_v(0.24F, 0.12F, -0.16F),
      head_yaw=0.18F,
    ),
  ),
  (
    1020,
    rain_father_pose(
      hip=s_v(0.0F, 0.80F, 0.0F),
      lean=-0.24F,
      twist=0.18F,
      hand_l=s_v(-0.42F, 1.08F, -0.22F),
      hand_r=s_v(0.46F, 1.00F, -0.38F),
      foot_l=s_v(-0.29F, 0.12F, 0.16F),
      foot_r=s_v(0.29F, 0.12F, -0.18F),
      head_yaw=-0.12F,
    ),
  ),
  (
    1080,
    rain_father_pose(
      hip=s_v(0.0F, 0.77F, 0.0F),
      lean=-0.28F,
      twist=0.10F,
      hand_l=s_v(-0.44F, 1.06F, -0.26F),
      hand_r=s_v(0.52F, 0.92F, -0.52F),
      foot_l=s_v(-0.31F, 0.12F, 0.18F),
      foot_r=s_v(0.31F, 0.12F, -0.20F),
      head_yaw=-0.16F,
    ),
  ),
  (
    1200,
    rain_father_pose(
      hip=s_v(0.0F, 0.82F, 0.0F),
      lean=-0.22F,
      twist=-0.12F,
      hand_l=s_v(-0.40F, 1.10F, -0.18F),
      hand_r=s_v(0.48F, 1.02F, -0.44F),
      foot_l=s_v(-0.30F, 0.12F, 0.16F),
      foot_r=s_v(0.30F, 0.12F, -0.18F),
      head_yaw=0.12F,
    ),
  ),
  (
    1320,
    rain_father_pose(
      hip=s_v(0.0F, 0.84F, 0.0F),
      lean=-0.12F,
      twist=-0.52F,
      hand_l=s_v(-0.24F, 1.20F, -0.08F),
      hand_r=s_v(0.52F, 1.34F, 0.22F),
      foot_l=s_v(-0.28F, 0.12F, 0.14F),
      foot_r=s_v(0.28F, 0.12F, -0.16F),
      head_yaw=-0.24F,
    ),
  ),
  (
    1410,
    rain_father_pose(
      hip=s_v(0.0F, 0.80F, 0.0F),
      lean=-0.26F,
      twist=0.82F,
      hand_l=s_v(-0.20F, 1.12F, -0.24F),
      hand_r=s_v(-0.52F, 1.06F, -0.52F),
      foot_l=s_v(-0.31F, 0.12F, 0.18F),
      foot_r=s_v(0.31F, 0.12F, -0.20F),
      head_yaw=0.30F,
    ),
  ),
  (
    1500,
    rain_father_pose(
      hip=s_v(0.0F, 0.78F, 0.0F),
      lean=-0.30F,
      twist=0.56F,
      hand_l=s_v(-0.18F, 1.00F, -0.20F),
      hand_r=s_v(-0.48F, 0.86F, -0.36F),
      foot_l=s_v(-0.32F, 0.12F, 0.20F),
      foot_r=s_v(0.32F, 0.12F, -0.22F),
      head_yaw=0.16F,
    ),
  ),
  (
    1620,
    rain_father_pose(
      hip=s_v(0.0F, 0.86F, 0.0F),
      lean=-0.12F,
      twist=0.16F,
      hand_l=s_v(-0.34F, 1.06F, -0.12F),
      hand_r=s_v(-0.30F, 0.94F, -0.24F),
      foot_l=s_v(-0.26F, 0.12F, 0.14F),
      foot_r=s_v(0.26F, 0.12F, -0.16F),
    ),
  ),
  (
    1740,
    rain_father_pose(
      hip=s_v(0.0F, 0.94F, 0.0F),
      lean=0.02F,
      hand_l=s_v(-0.32F, 0.98F, 0.02F),
      hand_r=s_v(0.34F, 0.96F, -0.08F),
      foot_l=s_v(-0.18F, 0.12F, 0.06F),
      foot_r=s_v(0.18F, 0.12F, -0.06F),
      head_yaw=-0.10F,
    ),
  ),
  (
    1800,
    rain_father_pose(
      hip=s_v(0.0F, 0.72F, 0.0F),
      lean=-0.32F,
      hand_l=s_v(-0.40F, 1.02F, 0.18F),
      hand_r=s_v(0.42F, 1.10F, 0.22F),
      foot_l=s_v(-0.26F, 0.12F, 0.18F),
      foot_r=s_v(0.26F, 0.12F, -0.18F),
      head_pitch=0.10F,
    ),
  ),
  (
    1860,
    rain_father_pose(
      hip=s_v(0.0F, 1.16F, 0.0F),
      lean=-0.10F,
      hand_l=s_v(-0.34F, 1.52F, 0.06F),
      hand_r=s_v(0.24F, 1.92F, 0.12F),
      foot_l=s_v(-0.20F, 0.42F, 0.24F),
      foot_r=s_v(0.20F, 0.38F, -0.20F),
      head_pitch=0.16F,
    ),
  ),
  (
    1920,
    rain_father_pose(
      hip=s_v(0.0F, 1.24F, 0.0F),
      lean=-0.24F,
      twist=0.62F,
      hand_l=s_v(-0.22F, 1.42F, -0.28F),
      hand_r=s_v(-0.46F, 1.54F, -0.56F),
      foot_l=s_v(-0.22F, 0.48F, 0.30F),
      foot_r=s_v(0.24F, 0.44F, -0.26F),
      head_yaw=0.24F,
      head_pitch=0.08F,
    ),
  ),
  (
    1980,
    rain_father_pose(
      hip=s_v(0.0F, 1.04F, 0.0F),
      lean=-0.18F,
      twist=0.30F,
      hand_l=s_v(-0.20F, 1.22F, -0.20F),
      hand_r=s_v(-0.50F, 1.18F, -0.40F),
      foot_l=s_v(-0.22F, 0.30F, 0.22F),
      foot_r=s_v(0.22F, 0.28F, -0.20F),
      head_yaw=0.12F,
    ),
  ),
  (
    2040,
    rain_father_pose(
      hip=s_v(0.0F, 0.70F, 0.0F),
      lean=-0.34F,
      hand_l=s_v(-0.42F, 0.94F, -0.16F),
      hand_r=s_v(-0.44F, 0.90F, -0.30F),
      foot_l=s_v(-0.28F, 0.12F, 0.20F),
      foot_r=s_v(0.28F, 0.12F, -0.22F),
      head_pitch=0.04F,
    ),
  ),
  (
    2100,
    rain_father_pose(
      hip=s_v(0.0F, 0.88F, 0.0F),
      lean=0.24F,
      roll=-0.12F,
      twist=-0.34F,
      hand_l=s_v(-0.42F, 1.14F, 0.12F),
      hand_r=s_v(0.46F, 1.22F, 0.20F),
      foot_l=s_v(-0.22F, 0.12F, 0.12F),
      foot_r=s_v(0.22F, 0.12F, -0.14F),
      head_yaw=-0.30F,
      head_pitch=-0.08F,
    ),
  ),
  (
    2160,
    rain_father_pose(
      hip=s_v(0.0F, 0.74F, 0.0F),
      lean=0.36F,
      roll=-0.24F,
      twist=-0.42F,
      hand_l=s_v(-0.46F, 1.00F, 0.18F),
      hand_r=s_v(0.50F, 1.06F, 0.26F),
      foot_l=s_v(-0.24F, 0.12F, 0.16F),
      foot_r=s_v(0.24F, 0.12F, -0.18F),
      head_yaw=-0.36F,
      head_pitch=-0.12F,
    ),
  ),
  (
    2220,
    rain_father_pose(
      hip=s_v(0.0F, 0.46F, 0.0F),
      lean=0.62F,
      roll=-0.42F,
      twist=-0.30F,
      hand_l=s_v(-0.50F, 0.66F, 0.24F),
      hand_r=s_v(0.52F, 0.72F, 0.30F),
      foot_l=s_v(-0.26F, 0.12F, 0.24F),
      foot_r=s_v(0.26F, 0.12F, -0.24F),
      head_yaw=-0.28F,
      head_pitch=-0.18F,
    ),
  ),
  (
    2280,
    rain_father_pose(
      hip=s_v(0.0F, 0.28F, 0.0F),
      lean=0.78F,
      roll=-0.62F,
      twist=-0.16F,
      hand_l=s_v(-0.48F, 0.34F, 0.30F),
      hand_r=s_v(0.50F, 0.38F, 0.34F),
      foot_l=s_v(-0.28F, 0.12F, 0.28F),
      foot_r=s_v(0.28F, 0.12F, -0.28F),
      head_yaw=-0.20F,
      head_pitch=-0.22F,
    ),
  ),
  (
    2340,
    rain_father_pose(
      hip=s_v(0.0F, 0.28F, 0.0F),
      lean=0.78F,
      roll=-0.62F,
      twist=-0.16F,
      hand_l=s_v(-0.48F, 0.34F, 0.30F),
      hand_r=s_v(0.50F, 0.38F, 0.34F),
      foot_l=s_v(-0.28F, 0.12F, 0.28F),
      foot_r=s_v(0.28F, 0.12F, -0.28F),
      head_yaw=-0.20F,
      head_pitch=-0.22F,
    ),
  ),
  (
    2400,
    rain_father_pose(
      hip=s_v(0.0F, 0.64F, 0.0F),
      lean=0.34F,
      roll=-0.18F,
      hand_l=s_v(-0.44F, 0.88F, 0.18F),
      hand_r=s_v(0.44F, 0.92F, 0.20F),
      foot_l=s_v(-0.24F, 0.12F, 0.18F),
      foot_r=s_v(0.24F, 0.12F, -0.20F),
      head_yaw=-0.12F,
    ),
  ),
  (
    2460,
    rain_father_pose(
      hip=s_v(0.0F, 0.98F, 0.0F),
      lean=-0.16F,
      hand_l=s_v(-0.46F, 1.22F, 0.06F),
      hand_r=s_v(0.46F, 1.22F, 0.06F),
      foot_l=s_v(-0.20F, 0.12F, 0.10F),
      foot_r=s_v(0.20F, 0.12F, -0.10F),
      head_yaw=0.08F,
      head_pitch=0.28F,
    ),
  ),
  (
    2520,
    rain_father_pose(
      hip=s_v(0.0F, 0.98F, 0.0F),
      lean=-0.12F,
      hand_l=s_v(-0.48F, 1.20F, 0.02F),
      hand_r=s_v(0.48F, 1.20F, 0.02F),
      foot_l=s_v(-0.20F, 0.12F, 0.10F),
      foot_r=s_v(0.20F, 0.12F, -0.10F),
      head_yaw=-0.08F,
      head_pitch=0.24F,
    ),
  ),
  (
    2580,
    rain_father_pose(
      hip=s_v(0.0F, 0.92F, 0.0F),
      lean=-0.06F,
      twist=-0.52F,
      hand_l=s_v(-0.26F, 1.10F, -0.10F),
      hand_r=s_v(0.46F, 1.36F, 0.26F),
      foot_l=s_v(-0.20F, 0.12F, 0.10F),
      foot_r=s_v(0.20F, 0.12F, -0.12F),
      head_yaw=-0.24F,
    ),
  ),
  (
    2640,
    rain_father_pose(
      hip=s_v(0.0F, 0.90F, 0.0F),
      lean=-0.16F,
      twist=0.54F,
      hand_l=s_v(-0.22F, 1.06F, -0.16F),
      hand_r=s_v(0.18F, 1.26F, -0.58F),
      foot_l=s_v(-0.22F, 0.12F, 0.12F),
      foot_r=s_v(0.22F, 0.12F, -0.14F),
      head_yaw=0.22F,
    ),
  ),
  (
    2660,
    rain_father_pose(
      hip=s_v(0.0F, 0.94F, 0.0F),
      lean=-0.12F,
      twist=0.38F,
      hand_l=s_v(-0.34F, 1.16F, -0.02F),
      hand_r=s_v(0.24F, 1.68F, -0.22F),
      foot_l=s_v(-0.20F, 0.12F, 0.10F),
      foot_r=s_v(0.20F, 0.12F, -0.12F),
      head_yaw=0.42F,
      head_pitch=-0.08F,
    ),
  ),
  (
    2700,
    rain_father_pose(
      hip=s_v(0.0F, 0.92F, 0.0F),
      lean=-0.08F,
      twist=0.20F,
      hand_l=s_v(-0.28F, 1.00F, -0.12F),
      hand_r=s_v(0.12F, 0.96F, -0.38F),
      foot_l=s_v(-0.18F, 0.12F, 0.10F),
      foot_r=s_v(0.18F, 0.12F, -0.10F),
      head_yaw=0.10F,
    ),
  ),
  (
    2760,
    rain_father_pose(
      hip=s_v(0.0F, 0.95F, 0.0F),
      lean=0.04F,
      hand_l=s_v(-0.32F, 0.98F, 0.04F),
      hand_r=s_v(0.32F, 0.98F, 0.04F),
      foot_l=s_v(-0.16F, 0.12F, 0.08F),
      foot_r=s_v(0.16F, 0.12F, -0.08F),
    ),
  ),
  (
    2880,
    rain_father_pose(
      hip=s_v(0.0F, 0.95F, 0.0F),
      lean=0.04F,
      hand_l=s_v(-0.32F, 0.98F, 0.04F),
      hand_r=s_v(0.32F, 0.98F, 0.04F),
      foot_l=s_v(-0.16F, 0.12F, 0.08F),
      foot_r=s_v(0.16F, 0.12F, -0.08F),
    ),
  ),
]

///|
fn rain_father_mix(
  a : RainFatherPose,
  b : RainFatherPose,
  t : Float,
) -> RainFatherPose {
  rain_father_pose(
    hip=s_lerp(a.hip, b.hip, t),
    yaw=a.yaw + (b.yaw - a.yaw) * t,
    lean=a.lean + (b.lean - a.lean) * t,
    roll=a.roll + (b.roll - a.roll) * t,
    twist=a.twist + (b.twist - a.twist) * t,
    head_yaw=a.head_yaw + (b.head_yaw - a.head_yaw) * t,
    head_pitch=a.head_pitch + (b.head_pitch - a.head_pitch) * t,
    hand_l=s_lerp(a.hand_l, b.hand_l, t),
    hand_r=s_lerp(a.hand_r, b.hand_r, t),
    foot_l=s_lerp(a.foot_l, b.foot_l, t),
    foot_r=s_lerp(a.foot_r, b.foot_r, t),
    pole_l=s_lerp(a.pole_l, b.pole_l, t),
    pole_r=s_lerp(a.pole_r, b.pole_r, t),
    knee_pole=s_lerp(a.knee_pole, b.knee_pole, t),
  )
}

///|
fn rain_father_pose_at(tick : Int32) -> RainFatherPose {
  let keys = rain_father_keys
  if tick <= keys[0].0 {
    return keys[0].1
  }
  let mut index = 0
  while index + 1 < keys.length() && tick > keys[index + 1].0 {
    index += 1
  }
  if index + 1 >= keys.length() {
    return keys[keys.length() - 1].1
  }
  let a = keys[index]
  let b = keys[index + 1]
  let t = s_smooth(Float::from_int(tick - a.0) / Float::from_int(b.0 - a.0))
  rain_father_mix(a.1, b.1, t)
}

///|
fn rain_father_animated_pose(tick : Int32) -> RainFatherPose {
  let pose = rain_father_pose_at(tick)
  let run_a = s_sstep(300.0F, 340.0F, Float::from_int(tick)) *
    (1.0F - s_sstep(680.0F, 720.0F, Float::from_int(tick)))
  let run_b = s_sstep(2720.0F, 2760.0F, Float::from_int(tick)) *
    (1.0F - s_sstep(2820.0F, 2860.0F, Float::from_int(tick)))
  let run = if run_a > run_b { run_a } else { run_b }
  if run <= 0.0F {
    return pose
  }
  let phase_tick = if run_a >= run_b { tick - 300 } else { tick - 2720 }
  let phase = 6.2831853F * Float::from_int(phase_tick) / 24.0F
  let stride = s_sin(phase)
  let lift_l = if stride > 0.0F { stride * 0.17F } else { 0.0F }
  let lift_r = if stride < 0.0F { -stride * 0.17F } else { 0.0F }
  pose.hip = s_v(
    pose.hip.x,
    pose.hip.y + s_abs(s_sin(phase * 2.0F)) * 0.028F * run,
    pose.hip.z,
  )
  pose.foot_l = s_lerp(
    pose.foot_l,
    s_v(-0.15F, 0.12F + lift_l, 0.03F + stride * 0.30F),
    run,
  )
  pose.foot_r = s_lerp(
    pose.foot_r,
    s_v(0.15F, 0.12F + lift_r, 0.03F - stride * 0.30F),
    run,
  )
  pose.hand_l = s_lerp(
    pose.hand_l,
    s_v(-0.32F, 1.00F, 0.02F - stride * 0.24F),
    run,
  )
  pose.hand_r = s_lerp(
    pose.hand_r,
    s_v(0.32F, 1.00F, 0.02F + stride * 0.24F),
    run,
  )
  pose.lean = pose.lean + 0.08F * run
  pose
}

///|
fn rain_father_reach(root : Vec3F, target : Vec3F, length : Float) -> Vec3F {
  let delta = vector_sub(target, root)
  let distance = rig_length(delta)
  if distance <= length || distance < 1.0e-6F {
    target
  } else {
    vector_add(root, vector_scale(delta, length / distance))
  }
}

///|
fn rain_father_grip() -> MeshRot {
  s_rot_axis(0, -0.12F)
}

///|
fn rain_father_world(tick : Int32) -> Array[RigBone] {
  rain_body_world(rain_father_animated_pose(tick), 1.0F)
}

///|
// a figure's skeleton from a pose in its root's frame: the father's lengths, times `scale`
// (the son stands at nine tenths of him); the pose's points are in the father's units too
fn rain_body_world(pose : RainFatherPose, scale : Float) -> Array[RigBone] {
  let bones : Array[RigBone] = []
  for _index in 0..<RAIN_F_BONES {
    bones.push(rig_bone_new())
  }
  let body = s_rot_mul(
    s_rot_mul(s_rot_axis(1, pose.yaw), s_rot_axis(0, pose.lean)),
    s_rot_axis(2, pose.roll),
  )
  let spine = s_rot_mul(body, s_rot_axis(0, pose.lean * 0.35F))
  let chest = s_rot_mul(
    spine,
    s_rot_mul(s_rot_axis(1, pose.twist), s_rot_axis(2, -pose.roll * 0.20F)),
  )
  let head = s_rot_mul(
    chest,
    s_rot_mul(s_rot_axis(1, pose.head_yaw), s_rot_axis(0, pose.head_pitch)),
  )
  let pelvis = bones[RAIN_F_PELVIS]
  pelvis.position = s_v(
    pose.hip.x * scale,
    pose.hip.y * scale,
    pose.hip.z * scale,
  )
  pelvis.rotation = body
  let spine_bone = bones[RAIN_F_SPINE]
  spine_bone.position = vector_add(
    pelvis.position,
    s_rot_apply(body, s_v(0.0F, 0.20F * scale, 0.0F)),
  )
  spine_bone.rotation = spine
  let chest_bone = bones[RAIN_F_CHEST]
  chest_bone.position = vector_add(
    spine_bone.position,
    s_rot_apply(spine, s_v(0.0F, 0.22F * scale, 0.0F)),
  )
  chest_bone.rotation = chest
  let head_bone = bones[RAIN_F_HEAD]
  head_bone.position = vector_add(
    chest_bone.position,
    s_rot_apply(chest, s_v(0.0F, 0.22F * scale, 0.0F)),
  )
  head_bone.rotation = head
  for
    (side, arm, fore, hand, pole) in [
      (-1.0F, RAIN_F_ARM_L, RAIN_F_FORE_L, RAIN_F_HAND_L, pose.pole_l),
      (1.0F, RAIN_F_ARM_R, RAIN_F_FORE_R, RAIN_F_HAND_R, pose.pole_r),
    ] {
    let shoulder = vector_add(
      chest_bone.position,
      s_rot_apply(chest, s_v(side * 0.235F * scale, 0.07F * scale, 0.0F)),
    )
    let reach = if side < 0.0F { pose.hand_l } else { pose.hand_r }
    let authored = s_v(reach.x * scale, reach.y * scale, reach.z * scale)
    let wrist = rain_father_reach(shoulder, authored, 0.56F * scale)
    let (elbow, _) = rig_two_bone(
      shoulder,
      wrist,
      0.29F * scale,
      0.27F * scale,
      s_v(pole.x * scale, pole.y * scale, pole.z * scale),
    )
    let upper = bones[arm]
    upper.position = shoulder
    upper.rotation = rig_carry(
      s_v(0.0F, -1.0F, 0.0F),
      vector_sub(elbow, shoulder),
    )
    let lower = bones[fore]
    lower.position = elbow
    lower.rotation = rig_carry(s_v(0.0F, -1.0F, 0.0F), vector_sub(wrist, elbow))
    let hand_bone = bones[hand]
    hand_bone.position = wrist
    hand_bone.rotation = s_rot_mul(lower.rotation, rain_father_grip())
  }
  for
    (side, thigh, shin, foot) in [
      (-1.0F, RAIN_F_THIGH_L, RAIN_F_SHIN_L, RAIN_F_FOOT_L),
      (1.0F, RAIN_F_THIGH_R, RAIN_F_SHIN_R, RAIN_F_FOOT_R),
    ] {
    let hip = vector_add(
      pelvis.position,
      s_rot_apply(body, s_v(side * 0.115F * scale, -0.02F * scale, 0.0F)),
    )
    let step = if side < 0.0F { pose.foot_l } else { pose.foot_r }
    let authored = s_v(step.x * scale, step.y * scale, step.z * scale)
    let ankle = rain_father_reach(hip, authored, 0.86F * scale)
    let pole = s_v(
      hip.x + pose.knee_pole.x * scale,
      pose.knee_pole.y * scale,
      pose.knee_pole.z * scale,
    )
    let (knee, _) = rig_two_bone(hip, ankle, 0.43F * scale, 0.43F * scale, pole)
    let upper = bones[thigh]
    upper.position = hip
    upper.rotation = rig_carry(s_v(0.0F, -1.0F, 0.0F), vector_sub(knee, hip))
    let lower = bones[shin]
    lower.position = knee
    lower.rotation = rig_carry(s_v(0.0F, -1.0F, 0.0F), vector_sub(ankle, knee))
    let foot_bone = bones[foot]
    foot_bone.position = ankle
    foot_bone.rotation = s_rot_mul(
      s_rot_axis(1, pose.yaw),
      s_rot_axis(0, -pose.lean * 0.20F),
    )
  }
  bones
}

///|
fn rain_father_parent(slot : Int32) -> Int32 {
  if slot == RAIN_F_PELVIS || slot == RAIN_F_THIGH_L || slot == RAIN_F_THIGH_R {
    0
  } else if slot == RAIN_F_SPINE {
    RAIN_F_PELVIS
  } else if slot == RAIN_F_CHEST {
    RAIN_F_SPINE
  } else if slot == RAIN_F_HEAD || slot == RAIN_F_ARM_L || slot == RAIN_F_ARM_R {
    RAIN_F_CHEST
  } else if slot == RAIN_F_FORE_L {
    RAIN_F_ARM_L
  } else if slot == RAIN_F_FORE_R {
    RAIN_F_ARM_R
  } else if slot == RAIN_F_HAND_L {
    RAIN_F_FORE_L
  } else if slot == RAIN_F_HAND_R {
    RAIN_F_FORE_R
  } else if slot == RAIN_F_SHIN_L {
    RAIN_F_THIGH_L
  } else if slot == RAIN_F_SHIN_R {
    RAIN_F_THIGH_R
  } else {
    slot - 1
  }
}

///|
fn rain_father_label(slot : Int32) -> String {
  let names = [
    "Char_Father_Pelvis", "Char_Father_Spine", "Char_Father_Chest", "Char_Father_Head",
    "Char_Father_UpperArm_L", "Char_Father_Forearm_L", "Char_Father_Hand_L", "Char_Father_UpperArm_R",
    "Char_Father_Forearm_R", "Char_Father_Hand_R", "Char_Father_Thigh_L", "Char_Father_Shin_L",
    "Char_Father_Foot_L", "Char_Father_Thigh_R", "Char_Father_Shin_R", "Char_Father_Foot_R",
  ]
  names[slot - 1]
}

///|
fn rain_father_channels() -> Array[RigChannel] {
  let list : Array[RigChannel] = []
  let add = fn(slot : Int32, property : String) -> Unit {
    list.push(RigChannel::{ slot, property, })
  }
  add(RAIN_F_PELVIS, "position")
  add(RAIN_F_PELVIS, "rotation")
  add(RAIN_F_SPINE, "rotation")
  add(RAIN_F_CHEST, "rotation")
  add(RAIN_F_HEAD, "rotation")
  for
    (arm, fore, hand) in [
      (RAIN_F_ARM_L, RAIN_F_FORE_L, RAIN_F_HAND_L),
      (RAIN_F_ARM_R, RAIN_F_FORE_R, RAIN_F_HAND_R),
    ] {
    add(arm, "rotation")
    add(fore, "position")
    add(fore, "rotation")
    add(hand, "position")
    add(hand, "rotation")
  }
  for
    (thigh, shin, foot) in [
      (RAIN_F_THIGH_L, RAIN_F_SHIN_L, RAIN_F_FOOT_L),
      (RAIN_F_THIGH_R, RAIN_F_SHIN_R, RAIN_F_FOOT_R),
    ] {
    add(thigh, "rotation")
    add(shin, "position")
    add(shin, "rotation")
    add(foot, "position")
    add(foot, "rotation")
  }
  list
}

///|
fn rain_father_skin_rect(region : Int32) -> (Int32, Int32, Int32, Int32) {
  if region == RAIN_F_SK_COAT {
    (0, 256, 512, 256)
  } else if region == RAIN_F_SK_LAPEL {
    (512, 256, 256, 128)
  } else if region == RAIN_F_SK_LEATHER {
    (512, 384, 256, 128)
  } else if region == RAIN_F_SK_TROUSERS {
    (768, 256, 256, 256)
  } else if region == RAIN_F_SK_SKIN {
    (0, 128, 256, 128)
  } else if region == RAIN_F_SK_HAIR {
    (256, 128, 256, 128)
  } else if region == RAIN_F_SK_FACE {
    (512, 128, 256, 128)
  } else if region == RAIN_F_SK_METAL {
    (768, 128, 128, 128)
  } else if region == RAIN_F_SK_EYE {
    (896, 128, 128, 128)
  } else {
    (0, 0, 256, 128)
  }
}

///|
fn rain_father_skin_metric(region : Int32) -> (Float, Float, Float) {
  if region == RAIN_F_SK_COAT {
    (1.10F, 0.90F, 0.0036F)
  } else if region == RAIN_F_SK_LAPEL {
    (0.55F, 0.65F, 0.0018F)
  } else if region == RAIN_F_SK_LEATHER {
    (0.45F, 0.45F, 0.0032F)
  } else if region == RAIN_F_SK_TROUSERS {
    (0.55F, 0.85F, 0.0026F)
  } else if region == RAIN_F_SK_SKIN {
    (0.32F, 0.38F, 0.0012F)
  } else if region == RAIN_F_SK_HAIR {
    (0.32F, 0.32F, 0.0034F)
  } else if region == RAIN_F_SK_FACE {
    (0.26F, 0.32F, 0.0010F)
  } else if region == RAIN_F_SK_METAL {
    (0.12F, 0.12F, 0.0012F)
  } else if region == RAIN_F_SK_EYE {
    (0.05F, 0.05F, 0.0002F)
  } else {
    (0.80F, 0.60F, 0.0018F)
  }
}

///|
fn rain_father_skin_colour(region : Int32, a : Float, b : Float) -> Int32 {
  if region == RAIN_F_SK_COAT {
    let warp = s_sin(226.1947F * a)
    let weft = s_sin(452.3893F * b)
    let twill = s_sin(188.4956F * (a + b * 0.5F))
    let wear = s_value_noise(a, b, 8, 41)
    let damp = s_value_noise(a, b, 4, 46)
    skin_shade(
      0x2C3A4E,
      0.98F +
      0.050F * (wear - 0.5F) -
      0.060F * damp +
      0.020F * warp +
      0.012F * weft +
      0.010F * twill,
    )
  } else if region == RAIN_F_SK_LAPEL {
    let edge = 1.0F - s_sstep(0.0F, 0.13F, s_abs(a - 0.5F) * 2.0F)
    let weave = s_sin(502.6548F * (a + b * 0.35F))
    s_mix_colour(
      skin_shade(0x18212E, 0.96F + 0.020F * weave),
      0x46566A,
      edge * 0.48F,
    )
  } else if region == RAIN_F_SK_LEATHER {
    let grain = s_value_noise(a * 3.0F, b * 3.0F, 8, 43)
    let pore = s_value_noise(a * 8.0F, b * 8.0F, 8, 44)
    s_mix_colour(
      skin_shade(0x171D26, 0.94F + 0.12F * (grain - 0.5F)),
      0x463C34,
      s_clamp01((grain - 0.58F) * 2.0F) * 0.38F + pore * 0.05F,
    )
  } else if region == RAIN_F_SK_TROUSERS {
    let twill = s_sin(439.823F * (a * 0.65F - b))
    let weave = s_sin(301.5929F * b)
    skin_shade(
      0x243144,
      0.96F +
      0.040F * (s_value_noise(a, b, 8, 47) - 0.5F) +
      0.020F * twill +
      0.008F * weave,
    )
  } else if region == RAIN_F_SK_SKIN {
    let warmth = s_value_noise(a, b, 8, 53)
    let pore = s_value_noise(a * 5.0F, b * 5.0F, 8, 54)
    s_mix_colour(
      skin_shade(0xB98A72, 0.97F + 0.045F * (warmth - 0.5F)),
      0xC89A82,
      pore * 0.16F,
    )
  } else if region == RAIN_F_SK_HAIR {
    let strand = s_sin(289.0265F * a + 7.0F * s_sin(b * 12.5664F))
    let fine = s_sin(578.0532F * a - 11.0F * b)
    let sheen = s_value_noise(a, b, 8, 59)
    s_mix_colour(
      skin_shade(0x171716, 0.94F + 0.08F * strand + 0.035F * fine),
      0x4A3A30,
      s_clamp01(0.30F + 0.34F * strand + 0.18F * (sheen - 0.5F)),
    )
  } else if region == RAIN_F_SK_FACE {
    let skin = s_value_noise(a, b, 8, 61)
    let hairline = 0.34F + 0.10F * s_value_noise(a, b, 6, 62)
    let stubble = 1.0F - s_sstep(hairline, hairline + 0.24F, b)
    let dots = s_sstep(0.54F, 0.78F, s_value_noise(a * 9.0F, b * 9.0F, 8, 63))
    let cheek = s_bump(a, 0.5F, 0.5F) * s_bump(b, 0.46F, 0.34F)
    s_mix_colour(
      s_mix_colour(
        skin_shade(0xB98A72, 0.97F + 0.035F * (skin - 0.5F) + cheek * 0.025F),
        0x4A403A,
        stubble * (0.24F + dots * 0.18F),
      ),
      0xA87868,
      cheek * 0.035F,
    )
  } else if region == RAIN_F_SK_METAL {
    let brush = s_value_noise(a * 2.0F, b * 12.0F, 8, 67)
    let scratch = s_sstep(
      0.93F,
      0.99F,
      s_abs(s_sin(150.7964F * (a + b * 0.18F))),
    )
    skin_shade(0x8A939C, 0.92F + 0.14F * brush + 0.16F * scratch)
  } else if region == RAIN_F_SK_EYE {
    let dx = a - 0.75F
    let dy = b - 0.50F
    let radius = (dx * dx + dy * dy).sqrt()
    let iris = 1.0F - s_sstep(0.105F, 0.145F, radius)
    let pupil = 1.0F - s_sstep(0.032F, 0.052F, radius)
    let fibres = s_sin(439.823F * s_atan2(dy, dx) + radius * 180.0F)
    let limbal = s_sstep(0.082F, 0.125F, radius) * iris
    let primary = 1.0F -
      s_sstep(0.012F, 0.026F, rig_length(s_v(dx - 0.028F, dy - 0.034F, 0.0F)))
    let secondary = 1.0F -
      s_sstep(0.006F, 0.013F, rig_length(s_v(dx + 0.022F, dy - 0.018F, 0.0F)))
    let white = skin_shade(
      0xC9C2B8,
      0.90F + 0.10F * (1.0F - s_sstep(0.10F, 0.34F, radius)),
    )
    let iris_colour = s_mix_colour(0x3B2B20, 0x715239, 0.35F + 0.30F * fibres)
    let coloured = s_mix_colour(white, iris_colour, iris)
    let coloured = s_mix_colour(
      coloured,
      0x100D0B,
      pupil * 0.96F + limbal * 0.32F,
    )
    if primary > 0.5F || secondary > 0.5F {
      0xF4FAFF
    } else {
      coloured
    }
  } else {
    let satin = s_sin(301.5929F * (a + b * 0.5F))
    s_mix_colour(
      skin_shade(0x3A1F26, 0.96F + 0.035F * satin),
      0x6A3C46,
      0.20F + 0.10F * satin,
    )
  }
}

///|
fn rain_father_skin_relief(region : Int32, a : Float, b : Float) -> Float {
  if region == RAIN_F_SK_COAT {
    let warp = s_sin(226.1947F * a)
    let weft = s_sin(452.3893F * b)
    let twill = s_sin(188.4956F * (a + b * 0.5F))
    0.50F +
    0.055F * warp +
    0.032F * weft +
    0.026F * twill +
    0.045F * (s_value_noise(a, b, 8, 41) - 0.5F)
  } else if region == RAIN_F_SK_LAPEL {
    0.50F + 0.026F * s_sin(502.6548F * (a + b * 0.35F))
  } else if region == RAIN_F_SK_LEATHER {
    let grain = s_value_noise(a * 3.0F, b * 3.0F, 8, 43)
    let pore = s_value_noise(a * 8.0F, b * 8.0F, 8, 44)
    0.50F + 0.16F * (grain - 0.5F) + 0.08F * (pore - 0.5F)
  } else if region == RAIN_F_SK_TROUSERS {
    0.50F +
    0.038F * s_sin(439.823F * (a * 0.65F - b)) +
    0.014F * s_sin(301.5929F * b)
  } else if region == RAIN_F_SK_SKIN || region == RAIN_F_SK_FACE {
    let pore = s_value_noise(a * 5.0F, b * 5.0F, 8, 54)
    0.50F + 0.030F * (s_value_noise(a, b, 8, 53) - 0.5F) + 0.018F * pore
  } else if region == RAIN_F_SK_HAIR {
    let strand = s_sin(289.0265F * a + 7.0F * s_sin(b * 12.5664F))
    let fine = s_sin(578.0532F * a - 11.0F * b)
    0.50F + 0.15F * strand + 0.055F * fine
  } else if region == RAIN_F_SK_LINING {
    0.50F + 0.055F * s_sin(301.5929F * (a + b * 0.5F))
  } else if region == RAIN_F_SK_METAL {
    let scratch = s_sstep(
      0.93F,
      0.99F,
      s_abs(s_sin(150.7964F * (a + b * 0.18F))),
    )
    0.50F +
    0.045F * (s_value_noise(a * 2.0F, b * 12.0F, 8, 67) - 0.5F) -
    0.08F * scratch
  } else {
    0.50F
  }
}

///|
fn rain_father_skin_rough(region : Int32, a : Float, b : Float) -> Float {
  if region == RAIN_F_SK_METAL {
    let brush = s_value_noise(a * 2.0F, b * 12.0F, 8, 67)
    let scratch = s_sstep(
      0.93F,
      0.99F,
      s_abs(s_sin(150.7964F * (a + b * 0.18F))),
    )
    0.16F + 0.18F * brush + 0.10F * scratch
  } else if region == RAIN_F_SK_EYE {
    0.10F
  } else if region == RAIN_F_SK_LEATHER {
    let grain = s_value_noise(a * 3.0F, b * 3.0F, 8, 43)
    let pore = s_value_noise(a * 8.0F, b * 8.0F, 8, 44)
    0.42F + 0.16F * grain + 0.05F * pore
  } else if region == RAIN_F_SK_LAPEL {
    let edge = 1.0F - s_sstep(0.0F, 0.13F, s_abs(a - 0.5F) * 2.0F)
    0.74F - 0.14F * edge + 0.035F * s_value_noise(a, b, 8, 45)
  } else if region == RAIN_F_SK_SKIN || region == RAIN_F_SK_FACE {
    let warmth = s_value_noise(a, b, 8, 53)
    let pore = s_value_noise(a * 5.0F, b * 5.0F, 8, 54)
    0.48F + 0.12F * warmth + 0.04F * pore
  } else if region == RAIN_F_SK_HAIR {
    0.60F + 0.16F * s_value_noise(a, b, 8, 59) + 0.04F * s_sin(289.0265F * a)
  } else if region == RAIN_F_SK_LINING {
    0.58F + 0.08F * s_value_noise(a, b, 8, 71)
  } else if region == RAIN_F_SK_COAT {
    let damp = s_sstep(0.38F, 0.74F, s_value_noise(a, b, 4, 46))
    let weave = s_value_noise(a, b, 8, 41)
    0.90F - 0.26F * damp + 0.050F * (weave - 0.5F)
  } else if region == RAIN_F_SK_TROUSERS {
    0.82F + 0.06F * s_value_noise(a, b, 8, 47)
  } else {
    0.82F + 0.08F * s_value_noise(a, b, 8, 41)
  }
}

///|
fn rain_father_skin_plan() -> SkinPlan {
  let rects : Array[(Int32, Int32, Int32, Int32)] = []
  let metrics : Array[(Float, Float, Float)] = []
  for region in 0..<RAIN_F_SK_REGIONS {
    rects.push(rain_father_skin_rect(region))
    metrics.push(rain_father_skin_metric(region))
  }
  SkinPlan::{
    width: 1024,
    height: 512,
    inset: 3.0F,
    rects,
    metrics,
    colour: rain_father_skin_colour,
    relief: rain_father_skin_relief,
    rough: rain_father_skin_rough,
  }
}

///|
fn rain_father_loft(
  sink : MeshSink,
  skin : RigSkin,
  rings : Array[Array[Vec3F]],
  backs : Array[Vec3F],
  closed : Bool,
  region : Int32,
  plan : SkinPlan,
  weight : (Int32) -> Unit,
) -> Unit {
  let rows = rings.length()
  let sides = rings[0].length()
  let start = sink.cursor / 8
  s_loft(sink, rings, backs, closed, fn(i : Int32, j : Int32) {
    let across = if closed { sides } else { sides - 1 }
    skin_uv(
      plan,
      region,
      Float::from_int(j) / Float::from_int(across),
      Float::from_int(i) / Float::from_int(rows - 1),
    )
  })
  skin.run(sink.cursor / 8 - start, weight)
}

///|
fn rain_father_ball(
  sink : MeshSink,
  skin : RigSkin,
  centre : Vec3F,
  radii : Vec3F,
  rot : MeshRot,
  segments : Int32,
  rings : Int32,
  region : Int32,
  plan : SkinPlan,
  bone : Int32,
) -> Unit {
  let start = sink.cursor / 8
  s_ball(sink, centre, radii, rot, segments, rings, fn(i : Int32, j : Int32) {
    skin_uv(
      plan,
      region,
      Float::from_int(j) / Float::from_int(segments),
      Float::from_int(i) / Float::from_int(rings),
    )
  })
  skin.run(sink.cursor / 8 - start, fn(_at : Int32) -> Unit { skin.one(bone) })
}

///|
fn rain_father_ball_blend(
  sink : MeshSink,
  skin : RigSkin,
  centre : Vec3F,
  radii : Vec3F,
  rot : MeshRot,
  segments : Int32,
  rings : Int32,
  region : Int32,
  plan : SkinPlan,
  first : Int32,
  second : Int32,
  share : Float,
) -> Unit {
  let start = sink.cursor / 8
  s_ball(sink, centre, radii, rot, segments, rings, fn(i : Int32, j : Int32) {
    skin_uv(
      plan,
      region,
      Float::from_int(j) / Float::from_int(segments),
      Float::from_int(i) / Float::from_int(rings),
    )
  })
  skin.run(sink.cursor / 8 - start, fn(_at : Int32) -> Unit {
    skin.share(first, share, second)
  })
}

///|
fn rain_father_hose(
  sink : MeshSink,
  skin : RigSkin,
  points : Array[Vec3F],
  radii : Array[Float],
  sides : Int32,
  region : Int32,
  plan : SkinPlan,
  bone : Int32,
) -> Unit {
  let start = sink.cursor / 8
  s_hose(sink, points, radii, sides, fn(i : Int32, j : Int32) {
    skin_uv(
      plan,
      region,
      Float::from_int(i) / Float::from_int(points.length() - 1),
      Float::from_int(j) / Float::from_int(sides),
    )
  })
  skin.run(sink.cursor / 8 - start, fn(_at : Int32) -> Unit { skin.one(bone) })
}

///|
fn rain_father_points(from : Vec3F, to : Vec3F, count : Int32) -> Array[Vec3F] {
  let points : Array[Vec3F] = []
  for index in 0..<count {
    points.push(
      s_lerp(from, to, Float::from_int(index) / Float::from_int(count - 1)),
    )
  }
  points
}

///|
fn rain_father_panel(
  sink : MeshSink,
  skin : RigSkin,
  rows : Array[(Vec3F, Vec3F, Vec3F, Float, Float)],
  region : Int32,
  plan : SkinPlan,
  weight : (Int32) -> Unit,
) -> Unit {
  let rings : Array[Array[Vec3F]] = []
  let backs : Array[Vec3F] = []
  for (centre, across, normal, half, depth) in rows {
    rings.push(
      s_ring_ribbon(
        centre,
        vector_normalize(across),
        vector_normalize(normal),
        half,
        depth,
      ),
    )
    backs.push(centre)
  }
  let start = sink.cursor / 8
  s_loft(sink, rings, backs, false, fn(i : Int32, j : Int32) {
    skin_uv(
      plan,
      region,
      Float::from_int(j) / 3.0F,
      Float::from_int(i) / Float::from_int(rows.length() - 1),
    )
  })
  skin.run(sink.cursor / 8 - start, weight)
}

///|
fn rain_father_head(
  sink : MeshSink,
  skin : RigSkin,
  centre : Vec3F,
  rot : MeshRot,
  plan : SkinPlan,
) -> Unit {
  let rows = 16
  let sides = 22
  let rings : Array[Array[Vec3F]] = []
  let backs : Array[Vec3F] = []
  for index in 0..<rows {
    let phi = -1.5707963F +
      3.1415927F * Float::from_int(index) / Float::from_int(rows - 1)
    let y = s_sin(phi)
    let cp = s_cos(phi)
    let lower = s_sstep(-0.05F, -0.90F, y)
    let neck = s_sstep(-0.62F, -0.98F, y)
    let yy = y - 0.32F * neck
    let temple = 1.0F - 0.045F * s_bump(y, 0.34F, 0.20F)
    let jaw = (1.0F - 0.29F * lower) * temple
    let radial = cp * jaw + (0.34F - cp * jaw) * neck
    let ring : Array[Vec3F] = []
    for column in 0..<sides {
      let theta = 6.2831853F * Float::from_int(column) / Float::from_int(sides)
      let x = radial * s_cos(theta)
      let z = radial * s_sin(theta)
      let front = if -s_sin(theta) > 0.0F { -s_sin(theta) } else { 0.0F }
      let side = s_abs(s_cos(theta))
      let face = 1.0F - neck
      let cheek = 0.011F *
        s_bump(y, -0.06F, 0.24F) *
        s_bump(front, 0.82F, 0.18F) *
        face
      let socket = 0.008F *
        s_bump(y, 0.16F, 0.13F) *
        s_bump(side, 0.52F, 0.22F) *
        front *
        face
      let chin = 0.011F * s_bump(y, -0.76F, 0.18F) * front * face
      let brow = 0.006F * s_bump(y, 0.30F, 0.12F) * front * face
      let muzzle = 0.005F * s_bump(y, -0.34F, 0.20F) * front * face
      let shell_z = z * 0.103F * (1.0F - 0.06F * lower)
      let shell = shell_z + (-0.089F * front - shell_z) * front * 0.28F * face
      let point = s_v(
        x * 0.116F + cheek * side,
        yy * 0.148F,
        shell - cheek * front + socket - chin - brow - muzzle,
      )
      ring.push(vector_add(centre, s_rot_apply(rot, point)))
    }
    rings.push(ring)
    backs.push(centre)
  }
  rain_father_loft(sink, skin, rings, backs, true, RAIN_F_SK_SKIN, plan, fn(
    _at : Int32,
  ) -> Unit {
    skin.one(RAIN_F_HEAD)
  })
}

///|
fn rain_father_write(sink : MeshSink, skin : RigSkin) -> Unit {
  let rest = rain_father_world(0)
  let plan = rain_father_skin_plan()
  let pelvis = rest[RAIN_F_PELVIS]
  let spine = rest[RAIN_F_SPINE]
  let chest = rest[RAIN_F_CHEST]
  let head = rest[RAIN_F_HEAD]
  let body_x = s_rot_apply(pelvis.rotation, s_v(1.0F, 0.0F, 0.0F))
  let body_z = s_rot_apply(pelvis.rotation, s_v(0.0F, 0.0F, 1.0F))
  let torso_rows = 13
  let torso_sides = 20
  let torso_rings : Array[Array[Vec3F]] = []
  let torso_backs : Array[Vec3F] = []
  for index in 0..<torso_rows {
    let t = Float::from_int(index) / Float::from_int(torso_rows - 1)
    let y = 0.02F + 0.50F * t
    let waist = 1.0F - 0.17F * s_bump(t, 0.34F, 0.20F)
    let rx = (0.188F + 0.062F * s_sin(t * 1.5707963F)) * waist +
      0.012F * s_sstep(0.55F, 1.0F, t)
    let rz = (0.122F + 0.026F * t) * (1.0F - 0.08F * s_bump(t, 0.34F, 0.20F))
    let centre = vector_add(
      pelvis.position,
      s_rot_apply(pelvis.rotation, s_v(0.0F, y, 0.0F)),
    )
    torso_rings.push(s_ring(centre, body_x, body_z, rx, rz, torso_sides, 4))
    torso_backs.push(centre)
  }
  rain_father_loft(
    sink,
    skin,
    torso_rings,
    torso_backs,
    true,
    RAIN_F_SK_COAT,
    plan,
    fn(at : Int32) -> Unit {
      let row = at / torso_sides
      let y = 0.02F + 0.50F * Float::from_int(row) / 12.0F
      if y < 0.12F {
        skin.one(RAIN_F_PELVIS)
      } else if y < 0.28F {
        skin.share(RAIN_F_PELVIS, 1.0F - s_sstep(0.12F, 0.28F, y), RAIN_F_SPINE)
      } else if y < 0.40F {
        skin.one(RAIN_F_SPINE)
      } else if y < 0.50F {
        skin.share(RAIN_F_SPINE, 1.0F - s_sstep(0.40F, 0.50F, y), RAIN_F_CHEST)
      } else {
        skin.one(RAIN_F_CHEST)
      }
    },
  )
  let skirt_rows = 11
  let skirt_sides = 20
  let skirt_rings : Array[Array[Vec3F]] = []
  let skirt_backs : Array[Vec3F] = []
  for index in 0..<skirt_rows {
    let t = Float::from_int(index) / Float::from_int(skirt_rows - 1)
    let y = 0.04F - 0.56F * t
    let rx = 0.192F +
      0.020F * s_bump(t, 0.0F, 0.18F) +
      0.070F * t +
      0.014F * s_bump(t, 0.20F, 0.18F)
    let rz = 0.140F + 0.058F * t
    let centre = vector_add(
      pelvis.position,
      s_rot_apply(pelvis.rotation, s_v(0.0F, y, 0.018F * t)),
    )
    let ring = s_ring(centre, body_x, body_z, rx, rz, skirt_sides, 2)
    for column in 0..<skirt_sides {
      let theta = 6.2831853F *
        Float::from_int(column) /
        Float::from_int(skirt_sides)
      let fold = 1.0F +
        0.038F * t * s_cos(theta * 6.0F + 0.35F) +
        0.014F * t * s_cos(theta * 12.0F - 0.20F)
      ring[column] = vector_add(
        centre,
        vector_scale(vector_sub(ring[column], centre), fold),
      )
    }
    skirt_rings.push(ring)
    skirt_backs.push(centre)
  }
  rain_father_loft(
    sink,
    skin,
    skirt_rings,
    skirt_backs,
    true,
    RAIN_F_SK_COAT,
    plan,
    fn(at : Int32) -> Unit {
      let row = at / skirt_sides
      if row < 2 {
        skin.share(RAIN_F_PELVIS, 0.72F, RAIN_F_SPINE)
      } else {
        skin.one(RAIN_F_PELVIS)
      }
    },
  )
  for side in [-1.0F, 1.0F] {
    let lapel_rows : Array[(Vec3F, Vec3F, Vec3F, Float, Float)] = []
    let lining_rows : Array[(Vec3F, Vec3F, Vec3F, Float, Float)] = []
    for index in 0..<8 {
      let t = Float::from_int(index) / 7.0F
      let x = side * (0.045F + 0.105F * s_sin(t * 2.15F))
      let y = 0.48F - 0.56F * t
      let z = -0.118F - 0.065F * s_sin(t * 1.5707963F)
      let half = 0.020F + 0.027F * s_sin(t * 3.1415927F)
      let centre = vector_add(
        pelvis.position,
        s_rot_apply(pelvis.rotation, s_v(x, y, z)),
      )
      lapel_rows.push(
        (centre, body_x, vector_scale(body_z, -1.0F), half, 0.008F),
      )
      lining_rows.push(
        (
          vector_add(
            centre,
            s_rot_apply(pelvis.rotation, s_v(0.0F, 0.0F, 0.006F)),
          ),
          body_x,
          vector_scale(body_z, -1.0F),
          half * 0.72F,
          0.004F,
        ),
      )
    }
    rain_father_panel(sink, skin, lapel_rows, RAIN_F_SK_LAPEL, plan, fn(
      at : Int32,
    ) -> Unit {
      let row = at / 4
      if row < 2 {
        skin.share(RAIN_F_CHEST, 0.82F, RAIN_F_HEAD)
      } else if row < 5 {
        skin.one(RAIN_F_CHEST)
      } else {
        skin.share(RAIN_F_CHEST, 0.72F, RAIN_F_SPINE)
      }
    })
    rain_father_panel(sink, skin, lining_rows, RAIN_F_SK_LINING, plan, fn(
      at : Int32,
    ) -> Unit {
      let row = at / 4
      if row < 3 {
        skin.one(RAIN_F_CHEST)
      } else {
        skin.share(RAIN_F_CHEST, 0.70F, RAIN_F_SPINE)
      }
    })
    let collar_rows : Array[(Vec3F, Vec3F, Vec3F, Float, Float)] = []
    for index in 0..<6 {
      let t = Float::from_int(index) / 5.0F
      let radial = s_v(
        side * s_sin(t * 3.1415927F),
        0.0F,
        -s_cos(t * 3.1415927F),
      )
      let centre = vector_add(
        pelvis.position,
        s_rot_apply(
          pelvis.rotation,
          s_v(
            side * (0.038F + 0.070F * s_sin(t * 3.1415927F)),
            0.505F + 0.032F * s_sin(t * 3.1415927F),
            -0.082F + 0.164F * t,
          ),
        ),
      )
      collar_rows.push(
        (
          centre,
          s_rot_apply(pelvis.rotation, s_v(0.0F, 1.0F, 0.0F)),
          s_rot_apply(pelvis.rotation, radial),
          0.027F,
          0.006F,
        ),
      )
    }
    rain_father_panel(sink, skin, collar_rows, RAIN_F_SK_LAPEL, plan, fn(
      at : Int32,
    ) -> Unit {
      let row = at / 4
      if row < 3 {
        skin.share(RAIN_F_CHEST, 0.62F, RAIN_F_HEAD)
      } else {
        skin.share(RAIN_F_CHEST, 0.88F, RAIN_F_HEAD)
      }
    })
  }
  let back_collar_rows : Array[(Vec3F, Vec3F, Vec3F, Float, Float)] = []
  for index in 0..<5 {
    let t = Float::from_int(index) / 4.0F
    back_collar_rows.push(
      (
        vector_add(
          pelvis.position,
          s_rot_apply(
            pelvis.rotation,
            s_v(-0.072F + 0.144F * t, 0.515F, 0.086F),
          ),
        ),
        s_rot_apply(pelvis.rotation, s_v(0.0F, 1.0F, 0.0F)),
        body_z,
        0.030F,
        0.006F,
      ),
    )
  }
  rain_father_panel(sink, skin, back_collar_rows, RAIN_F_SK_LAPEL, plan, fn(
    _at : Int32,
  ) -> Unit {
    skin.share(RAIN_F_CHEST, 0.58F, RAIN_F_HEAD)
  })
  for side in [-1.0F, 1.0F] {
    let coat_rows : Array[(Vec3F, Vec3F, Vec3F, Float, Float)] = []
    let facing_rows : Array[(Vec3F, Vec3F, Vec3F, Float, Float)] = []
    for index in 0..<9 {
      let t = Float::from_int(index) / 8.0F
      let waist = s_bump(t, 0.43F, 0.22F)
      let half = 0.082F - 0.024F * waist + 0.030F * t
      let gap = 0.010F + 0.040F * s_sstep(0.28F, 1.0F, t)
      let centre = vector_add(
        pelvis.position,
        s_rot_apply(
          pelvis.rotation,
          s_v(
            side * (half + gap),
            0.405F - 0.91F * t,
            -0.145F - 0.006F * waist - 0.006F * t,
          ),
        ),
      )
      coat_rows.push(
        (
          centre,
          body_x,
          vector_scale(body_z, -1.0F),
          half,
          0.006F + 0.003F * (1.0F - waist),
        ),
      )
      facing_rows.push(
        (
          vector_add(
            centre,
            s_rot_apply(
              pelvis.rotation,
              s_v(-side * (half - 0.014F), 0.0F, -0.004F),
            ),
          ),
          body_x,
          vector_scale(body_z, -1.0F),
          0.014F,
          0.003F,
        ),
      )
    }
    rain_father_panel(sink, skin, coat_rows, RAIN_F_SK_COAT, plan, fn(
      at : Int32,
    ) -> Unit {
      let row = at / 4
      if row < 2 {
        skin.one(RAIN_F_CHEST)
      } else if row < 4 {
        skin.share(
          RAIN_F_CHEST,
          1.0F - Float::from_int(row - 1) * 0.42F,
          RAIN_F_SPINE,
        )
      } else if row < 6 {
        skin.share(
          RAIN_F_SPINE,
          1.0F - Float::from_int(row - 3) * 0.46F,
          RAIN_F_PELVIS,
        )
      } else {
        skin.one(RAIN_F_PELVIS)
      }
    })
    rain_father_panel(sink, skin, facing_rows, RAIN_F_SK_LINING, plan, fn(
      at : Int32,
    ) -> Unit {
      let row = at / 4
      if row < 3 {
        skin.share(RAIN_F_CHEST, 0.72F, RAIN_F_SPINE)
      } else if row < 6 {
        skin.share(RAIN_F_SPINE, 0.68F, RAIN_F_PELVIS)
      } else {
        skin.one(RAIN_F_PELVIS)
      }
    })
    let tail_rows : Array[(Vec3F, Vec3F, Vec3F, Float, Float)] = []
    let tail_lining : Array[(Vec3F, Vec3F, Vec3F, Float, Float)] = []
    for index in 0..<8 {
      let t = Float::from_int(index) / 7.0F
      let centre = vector_add(
        pelvis.position,
        s_rot_apply(
          pelvis.rotation,
          s_v(
            side * (0.092F + 0.088F * t),
            -0.015F - 0.66F * t + 0.012F * s_sin(t * 3.1415927F),
            0.150F + 0.105F * t + 0.016F * s_sin(t * 3.1415927F),
          ),
        ),
      )
      tail_rows.push((centre, body_x, body_z, 0.100F + 0.020F * t, 0.009F))
      tail_lining.push(
        (
          vector_add(
            centre,
            s_rot_apply(pelvis.rotation, s_v(0.0F, 0.0F, -0.007F)),
          ),
          body_x,
          vector_scale(body_z, -1.0F),
          0.086F + 0.018F * t,
          0.004F,
        ),
      )
    }
    rain_father_panel(sink, skin, tail_rows, RAIN_F_SK_COAT, plan, fn(
      _at : Int32,
    ) -> Unit {
      skin.one(RAIN_F_PELVIS)
    })
    rain_father_panel(sink, skin, tail_lining, RAIN_F_SK_LINING, plan, fn(
      _at : Int32,
    ) -> Unit {
      skin.one(RAIN_F_PELVIS)
    })
  }
  let yoke_rows : Array[(Vec3F, Vec3F, Vec3F, Float, Float)] = []
  for index in 0..<7 {
    let t = Float::from_int(index) / 6.0F
    yoke_rows.push(
      (
        vector_add(
          pelvis.position,
          s_rot_apply(
            pelvis.rotation,
            s_v(-0.205F + 0.410F * t, 0.455F, 0.148F),
          ),
        ),
        s_rot_apply(pelvis.rotation, s_v(0.0F, 1.0F, 0.0F)),
        body_z,
        0.036F,
        0.007F,
      ),
    )
  }
  rain_father_panel(sink, skin, yoke_rows, RAIN_F_SK_COAT, plan, fn(
    at : Int32,
  ) -> Unit {
    let column = at / 4 % 7
    if column < 2 {
      skin.share(RAIN_F_CHEST, 0.55F, RAIN_F_SPINE)
    } else if column > 4 {
      skin.share(RAIN_F_CHEST, 0.55F, RAIN_F_SPINE)
    } else {
      skin.one(RAIN_F_CHEST)
    }
  })
  for index in 0..<6 {
    let base_theta = -2.85F + 5.70F * Float::from_int(index) / 5.0F
    let pleat_rows : Array[(Vec3F, Vec3F, Vec3F, Float, Float)] = []
    for row in 0..<6 {
      let t = Float::from_int(row) / 5.0F
      let theta = base_theta + (Float::from_int(index) - 2.5F) * 0.022F * t
      let rx = 0.210F + 0.090F * t
      let rz = 0.150F + 0.066F * t
      let radial = s_rot_apply(
        pelvis.rotation,
        s_v(s_cos(theta), 0.0F, s_sin(theta)),
      )
      let centre = vector_add(
        pelvis.position,
        s_rot_apply(
          pelvis.rotation,
          s_v(
            s_cos(theta) * rx,
            0.015F - 0.55F * t,
            s_sin(theta) * rz + 0.018F * t,
          ),
        ),
      )
      pleat_rows.push(
        (
          centre,
          s_rot_apply(pelvis.rotation, s_v(-s_sin(theta), 0.0F, s_cos(theta))),
          radial,
          0.006F + 0.010F * t,
          0.003F + 0.007F * t,
        ),
      )
    }
    rain_father_panel(sink, skin, pleat_rows, RAIN_F_SK_COAT, plan, fn(
      _at : Int32,
    ) -> Unit {
      skin.one(RAIN_F_PELVIS)
    })
  }
  let belt_rings : Array[Array[Vec3F]] = []
  let belt_backs : Array[Vec3F] = []
  for index in 0..<3 {
    let t = Float::from_int(index) / 2.0F
    let centre = vector_add(
      pelvis.position,
      s_rot_apply(pelvis.rotation, s_v(0.0F, 0.015F + 0.055F * t, 0.0F)),
    )
    belt_rings.push(s_ring(centre, body_x, body_z, 0.211F, 0.141F, 18, 4))
    belt_backs.push(centre)
  }
  rain_father_loft(
    sink,
    skin,
    belt_rings,
    belt_backs,
    true,
    RAIN_F_SK_LEATHER,
    plan,
    fn(_at : Int32) -> Unit { skin.one(RAIN_F_PELVIS) },
  )
  rain_father_ball(
    sink,
    skin,
    vector_add(
      pelvis.position,
      s_rot_apply(pelvis.rotation, s_v(0.0F, 0.045F, -0.158F)),
    ),
    s_v(0.045F, 0.032F, 0.012F),
    pelvis.rotation,
    12,
    8,
    RAIN_F_SK_METAL,
    plan,
    RAIN_F_PELVIS,
  )
  rain_father_ball(
    sink,
    skin,
    vector_add(
      pelvis.position,
      s_rot_apply(pelvis.rotation, s_v(0.0F, 0.045F, -0.171F)),
    ),
    s_v(0.032F, 0.021F, 0.006F),
    pelvis.rotation,
    10,
    6,
    RAIN_F_SK_LEATHER,
    plan,
    RAIN_F_PELVIS,
  )
  rain_father_hose(
    sink,
    skin,
    [
      vector_add(
        pelvis.position,
        s_rot_apply(pelvis.rotation, s_v(-0.028F, 0.045F, -0.179F)),
      ),
      vector_add(
        pelvis.position,
        s_rot_apply(pelvis.rotation, s_v(0.030F, 0.045F, -0.179F)),
      ),
    ],
    [0.003F, 0.002F],
    5,
    RAIN_F_SK_METAL,
    plan,
    RAIN_F_PELVIS,
  )
  for index in 0..<10 {
    let theta = -3.1415927F + 6.2831853F * Float::from_int(index) / 10.0F
    if s_abs(s_wrap_angle(theta + 1.5707963F)) < 0.30F {
      continue
    }
    let radial = vector_add(
      vector_scale(body_x, s_cos(theta)),
      vector_scale(body_z, s_sin(theta)),
    )
    let tangent = vector_add(
      vector_scale(body_x, -s_sin(theta)),
      vector_scale(body_z, s_cos(theta)),
    )
    let loop_rows : Array[(Vec3F, Vec3F, Vec3F, Float, Float)] = []
    for row in 0..<3 {
      let centre = vector_add(
        pelvis.position,
        s_rot_apply(
          pelvis.rotation,
          s_v(
            0.216F * s_cos(theta),
            0.005F + 0.040F * Float::from_int(row),
            0.147F * s_sin(theta),
          ),
        ),
      )
      loop_rows.push((centre, tangent, radial, 0.008F, 0.004F))
    }
    rain_father_panel(sink, skin, loop_rows, RAIN_F_SK_LEATHER, plan, fn(
      _at : Int32,
    ) -> Unit {
      skin.one(RAIN_F_PELVIS)
    })
  }
  for side in [-1.0F, 1.0F] {
    rain_father_ball(
      sink,
      skin,
      vector_add(
        pelvis.position,
        s_rot_apply(pelvis.rotation, s_v(side * 0.235F, -0.025F, -0.015F)),
      ),
      s_v(0.052F, 0.072F, 0.042F),
      pelvis.rotation,
      10,
      7,
      RAIN_F_SK_LEATHER,
      plan,
      RAIN_F_PELVIS,
    )
    let flap_rows : Array[(Vec3F, Vec3F, Vec3F, Float, Float)] = []
    for index in 0..<4 {
      let t = Float::from_int(index) / 3.0F
      flap_rows.push(
        (
          vector_add(
            pelvis.position,
            s_rot_apply(
              pelvis.rotation,
              s_v(side * 0.262F, 0.020F, -0.060F + 0.090F * t),
            ),
          ),
          s_rot_apply(pelvis.rotation, s_v(0.0F, 1.0F, 0.0F)),
          vector_scale(body_x, side),
          0.038F,
          0.005F,
        ),
      )
    }
    rain_father_panel(sink, skin, flap_rows, RAIN_F_SK_LEATHER, plan, fn(
      _at : Int32,
    ) -> Unit {
      skin.one(RAIN_F_PELVIS)
    })
    rain_father_ball(
      sink,
      skin,
      vector_add(
        pelvis.position,
        s_rot_apply(pelvis.rotation, s_v(side * 0.269F, 0.022F, -0.052F)),
      ),
      s_v(0.007F, 0.009F, 0.007F),
      pelvis.rotation,
      6,
      4,
      RAIN_F_SK_METAL,
      plan,
      RAIN_F_PELVIS,
    )
  }
  for index in 0..<4 {
    rain_father_ball(
      sink,
      skin,
      vector_add(
        chest.position,
        s_rot_apply(
          chest.rotation,
          s_v(0.035F, 0.14F - Float::from_int(index) * 0.075F, -0.158F),
        ),
      ),
      s_v(0.012F, 0.012F, 0.008F),
      chest.rotation,
      8,
      6,
      RAIN_F_SK_METAL,
      plan,
      RAIN_F_CHEST,
    )
  }
  for
    (side, arm, fore, hand) in [
      (-1.0F, RAIN_F_ARM_L, RAIN_F_FORE_L, RAIN_F_HAND_L),
      (1.0F, RAIN_F_ARM_R, RAIN_F_FORE_R, RAIN_F_HAND_R),
    ] {
    let upper = rest[arm]
    let lower = rest[fore]
    let hand_bone = rest[hand]
    rain_father_ball_blend(
      sink,
      skin,
      upper.position,
      s_v(0.100F, 0.062F, 0.105F),
      chest.rotation,
      12,
      8,
      RAIN_F_SK_COAT,
      plan,
      RAIN_F_CHEST,
      arm,
      0.32F,
    )
    let shoulder_rows : Array[(Vec3F, Vec3F, Vec3F, Float, Float)] = []
    for index in 0..<5 {
      let t = Float::from_int(index) / 4.0F
      shoulder_rows.push(
        (
          vector_add(
            chest.position,
            s_rot_apply(
              chest.rotation,
              s_v(side * (0.060F + 0.170F * t), 0.145F - 0.055F * t, -0.005F),
            ),
          ),
          s_rot_apply(chest.rotation, s_v(0.0F, 0.0F, 1.0F)),
          s_rot_apply(chest.rotation, s_v(0.0F, 1.0F, 0.0F)),
          0.064F - 0.016F * t,
          0.010F - 0.003F * t,
        ),
      )
    }
    rain_father_panel(sink, skin, shoulder_rows, RAIN_F_SK_COAT, plan, fn(
      at : Int32,
    ) -> Unit {
      let row = at / 4
      if row < 2 {
        skin.share(RAIN_F_CHEST, 0.68F, arm)
      } else {
        skin.share(RAIN_F_CHEST, 0.38F, arm)
      }
    })
    rain_father_hose(
      sink,
      skin,
      rain_father_points(upper.position, lower.position, 5),
      [0.084F, 0.089F, 0.080F, 0.068F, 0.057F],
      10,
      RAIN_F_SK_COAT,
      plan,
      arm,
    )
    rain_father_ball_blend(
      sink,
      skin,
      lower.position,
      s_v(0.062F, 0.062F, 0.062F),
      lower.rotation,
      10,
      7,
      RAIN_F_SK_COAT,
      plan,
      arm,
      fore,
      0.5F,
    )
    rain_father_hose(
      sink,
      skin,
      rain_father_points(lower.position, hand_bone.position, 5),
      [0.061F, 0.065F, 0.058F, 0.048F, 0.042F],
      10,
      RAIN_F_SK_COAT,
      plan,
      fore,
    )
    let cuff_from = s_lerp(lower.position, hand_bone.position, 0.76F)
    rain_father_hose(
      sink,
      skin,
      rain_father_points(cuff_from, hand_bone.position, 3),
      [0.052F, 0.049F, 0.045F],
      10,
      RAIN_F_SK_LEATHER,
      plan,
      hand,
    )
    rain_father_ball(
      sink,
      skin,
      vector_add(
        hand_bone.position,
        s_rot_apply(hand_bone.rotation, s_v(0.0F, -0.047F, 0.0F)),
      ),
      s_v(0.046F, 0.066F, 0.040F),
      hand_bone.rotation,
      12,
      8,
      RAIN_F_SK_LEATHER,
      plan,
      hand,
    )
    let glove_rows : Array[(Vec3F, Vec3F, Vec3F, Float, Float)] = []
    for index in 0..<4 {
      let t = Float::from_int(index) / 3.0F
      glove_rows.push(
        (
          vector_add(
            hand_bone.position,
            s_rot_apply(
              hand_bone.rotation,
              s_v(
                0.0F,
                -0.010F - 0.075F * t,
                -0.034F - 0.008F * s_sin(t * 3.1415927F),
              ),
            ),
          ),
          s_rot_apply(hand_bone.rotation, s_v(1.0F, 0.0F, 0.0F)),
          s_rot_apply(hand_bone.rotation, s_v(0.0F, 0.0F, -1.0F)),
          0.041F - 0.009F * t,
          0.007F,
        ),
      )
    }
    rain_father_panel(sink, skin, glove_rows, RAIN_F_SK_LEATHER, plan, fn(
      _at : Int32,
    ) -> Unit {
      skin.one(hand)
    })
    rain_father_hose(
      sink,
      skin,
      [
        vector_add(
          hand_bone.position,
          s_rot_apply(hand_bone.rotation, s_v(-side * 0.040F, -0.018F, -0.006F)),
        ),
        vector_add(
          hand_bone.position,
          s_rot_apply(hand_bone.rotation, s_v(-side * 0.060F, -0.050F, -0.020F)),
        ),
        vector_add(
          hand_bone.position,
          s_rot_apply(hand_bone.rotation, s_v(-side * 0.048F, -0.078F, -0.036F)),
        ),
      ],
      [0.015F, 0.013F, 0.009F],
      6,
      RAIN_F_SK_LEATHER,
      plan,
      hand,
    )
    for finger in 0..<3 {
      let x = -0.028F + 0.027F * Float::from_int(finger)
      let tip = if finger == 0 {
        0.148F
      } else if finger == 1 {
        0.158F
      } else {
        0.151F
      }
      rain_father_hose(
        sink,
        skin,
        [
          vector_add(
            hand_bone.position,
            s_rot_apply(hand_bone.rotation, s_v(x, -0.096F, -0.004F)),
          ),
          vector_add(
            hand_bone.position,
            s_rot_apply(hand_bone.rotation, s_v(x, -0.126F, -0.018F)),
          ),
          vector_add(
            hand_bone.position,
            s_rot_apply(hand_bone.rotation, s_v(x, -tip, -0.036F)),
          ),
        ],
        [0.011F, 0.010F, 0.0075F],
        5,
        RAIN_F_SK_LEATHER,
        plan,
        hand,
      )
    }
    rain_father_ball(
      sink,
      skin,
      vector_add(
        hand_bone.position,
        s_rot_apply(hand_bone.rotation, s_v(side * 0.043F, -0.028F, -0.038F)),
      ),
      s_v(0.007F, 0.008F, 0.005F),
      hand_bone.rotation,
      6,
      4,
      RAIN_F_SK_METAL,
      plan,
      hand,
    )
    let _ = side
  }
  for
    (thigh, shin, foot) in [
      (RAIN_F_THIGH_L, RAIN_F_SHIN_L, RAIN_F_FOOT_L),
      (RAIN_F_THIGH_R, RAIN_F_SHIN_R, RAIN_F_FOOT_R),
    ] {
    let upper = rest[thigh]
    let lower = rest[shin]
    let foot_bone = rest[foot]
    rain_father_hose(
      sink,
      skin,
      rain_father_points(upper.position, lower.position, 6),
      [0.105F, 0.110F, 0.102F, 0.090F, 0.080F, 0.074F],
      12,
      RAIN_F_SK_TROUSERS,
      plan,
      thigh,
    )
    rain_father_ball_blend(
      sink,
      skin,
      lower.position,
      s_v(0.080F, 0.078F, 0.080F),
      lower.rotation,
      12,
      8,
      RAIN_F_SK_TROUSERS,
      plan,
      thigh,
      shin,
      0.5F,
    )
    rain_father_hose(
      sink,
      skin,
      rain_father_points(lower.position, foot_bone.position, 5),
      [0.074F, 0.070F, 0.062F, 0.056F, 0.052F],
      10,
      RAIN_F_SK_TROUSERS,
      plan,
      shin,
    )
    rain_father_hose(
      sink,
      skin,
      rain_father_points(
        vector_add(upper.position, s_v(0.0F, 0.0F, -0.098F)),
        vector_add(lower.position, s_v(0.0F, 0.0F, -0.074F)),
        5,
      ),
      [0.0035F, 0.0035F, 0.0035F, 0.0035F, 0.0035F],
      5,
      RAIN_F_SK_TROUSERS,
      plan,
      thigh,
    )
    rain_father_hose(
      sink,
      skin,
      rain_father_points(
        vector_add(lower.position, s_v(0.0F, 0.0F, -0.070F)),
        vector_add(foot_bone.position, s_v(0.0F, 0.0F, -0.052F)),
        5,
      ),
      [0.0035F, 0.0035F, 0.0035F, 0.0035F, 0.0035F],
      5,
      RAIN_F_SK_TROUSERS,
      plan,
      shin,
    )
    rain_father_hose(
      sink,
      skin,
      rain_father_points(
        s_lerp(lower.position, foot_bone.position, 0.52F),
        foot_bone.position,
        4,
      ),
      [0.076F, 0.080F, 0.074F, 0.067F],
      10,
      RAIN_F_SK_LEATHER,
      plan,
      shin,
    )
    rain_father_ball(
      sink,
      skin,
      vector_add(
        foot_bone.position,
        s_rot_apply(foot_bone.rotation, s_v(0.0F, -0.040F, -0.075F)),
      ),
      s_v(0.090F, 0.060F, 0.150F),
      foot_bone.rotation,
      14,
      9,
      RAIN_F_SK_LEATHER,
      plan,
      foot,
    )
    rain_father_ball(
      sink,
      skin,
      vector_add(
        foot_bone.position,
        s_rot_apply(foot_bone.rotation, s_v(0.0F, -0.082F, -0.080F)),
      ),
      s_v(0.094F, 0.015F, 0.152F),
      foot_bone.rotation,
      14,
      6,
      RAIN_F_SK_LEATHER,
      plan,
      foot,
    )
    rain_father_ball(
      sink,
      skin,
      vector_add(
        foot_bone.position,
        s_rot_apply(foot_bone.rotation, s_v(0.0F, -0.099F, -0.080F)),
      ),
      s_v(0.096F, 0.015F, 0.156F),
      foot_bone.rotation,
      14,
      6,
      RAIN_F_SK_LINING,
      plan,
      foot,
    )
    rain_father_ball(
      sink,
      skin,
      vector_add(
        foot_bone.position,
        s_rot_apply(foot_bone.rotation, s_v(0.0F, -0.079F, 0.042F)),
      ),
      s_v(0.078F, 0.026F, 0.048F),
      foot_bone.rotation,
      10,
      6,
      RAIN_F_SK_LEATHER,
      plan,
      foot,
    )
    let toe_rows : Array[(Vec3F, Vec3F, Vec3F, Float, Float)] = []
    for index in 0..<5 {
      let t = Float::from_int(index) / 4.0F
      toe_rows.push(
        (
          vector_add(
            foot_bone.position,
            s_rot_apply(
              foot_bone.rotation,
              s_v(
                0.0F,
                -0.008F - 0.038F * t - 0.008F * t * t,
                -0.018F - 0.180F * t,
              ),
            ),
          ),
          s_rot_apply(foot_bone.rotation, s_v(1.0F, 0.0F, 0.0F)),
          s_rot_apply(foot_bone.rotation, s_v(0.0F, 1.0F, 0.0F)),
          0.070F - 0.018F * t,
          0.007F,
        ),
      )
    }
    rain_father_panel(sink, skin, toe_rows, RAIN_F_SK_LEATHER, plan, fn(
      _at : Int32,
    ) -> Unit {
      skin.one(foot)
    })
    for lace in 0..<4 {
      let z = -0.025F - 0.027F * Float::from_int(lace)
      let y = 0.010F - 0.027F * Float::from_int(lace)
      rain_father_hose(
        sink,
        skin,
        [
          vector_add(
            foot_bone.position,
            s_rot_apply(foot_bone.rotation, s_v(-0.046F, y, z)),
          ),
          vector_add(
            foot_bone.position,
            s_rot_apply(foot_bone.rotation, s_v(0.0F, y + 0.007F, z - 0.006F)),
          ),
          vector_add(
            foot_bone.position,
            s_rot_apply(foot_bone.rotation, s_v(0.046F, y, z)),
          ),
        ],
        [0.003F, 0.003F, 0.003F],
        5,
        RAIN_F_SK_LEATHER,
        plan,
        foot,
      )
      for eyelet_side in [-1.0F, 1.0F] {
        rain_father_ball(
          sink,
          skin,
          vector_add(
            foot_bone.position,
            s_rot_apply(foot_bone.rotation, s_v(eyelet_side * 0.048F, y, z)),
          ),
          s_v(0.005F, 0.004F, 0.005F),
          foot_bone.rotation,
          4,
          3,
          RAIN_F_SK_METAL,
          plan,
          foot,
        )
      }
    }
    let collar_points : Array[Vec3F] = []
    for index in 0..<11 {
      let theta = 6.2831853F * Float::from_int(index % 10) / 10.0F
      collar_points.push(
        vector_add(
          foot_bone.position,
          s_rot_apply(
            foot_bone.rotation,
            s_v(0.070F * s_cos(theta), 0.014F, 0.062F * s_sin(theta)),
          ),
        ),
      )
    }
    rain_father_hose(
      sink,
      skin,
      collar_points,
      [
        0.006F, 0.006F, 0.006F, 0.006F, 0.006F, 0.006F, 0.006F, 0.006F, 0.006F, 0.006F,
        0.006F,
      ],
      5,
      RAIN_F_SK_LEATHER,
      plan,
      foot,
    )
  }
  let head_centre = vector_add(
    head.position,
    s_rot_apply(head.rotation, s_v(0.0F, 0.12F, -0.005F)),
  )
  rain_father_head(sink, skin, head_centre, head.rotation, plan)
  for side in [-1.0F, 1.0F] {
    rain_father_ball(
      sink,
      skin,
      vector_add(
        head_centre,
        s_rot_apply(head.rotation, s_v(side * 0.071F, -0.058F, -0.022F)),
      ),
      s_v(0.029F, 0.048F, 0.039F),
      head.rotation,
      10,
      7,
      RAIN_F_SK_FACE,
      plan,
      RAIN_F_HEAD,
    )
    rain_father_ball(
      sink,
      skin,
      vector_add(
        head_centre,
        s_rot_apply(head.rotation, s_v(side * 0.073F, -0.010F, -0.073F)),
      ),
      s_v(0.030F, 0.025F, 0.022F),
      head.rotation,
      10,
      7,
      RAIN_F_SK_SKIN,
      plan,
      RAIN_F_HEAD,
    )
  }
  rain_father_ball(
    sink,
    skin,
    vector_add(
      head_centre,
      s_rot_apply(head.rotation, s_v(0.0F, -0.119F, -0.061F)),
    ),
    s_v(0.040F, 0.024F, 0.030F),
    head.rotation,
    10,
    7,
    RAIN_F_SK_FACE,
    plan,
    RAIN_F_HEAD,
  )
  rain_father_hose(
    sink,
    skin,
    [
      vector_add(
        head_centre,
        s_rot_apply(head.rotation, s_v(0.0F, 0.052F, -0.098F)),
      ),
      vector_add(
        head_centre,
        s_rot_apply(head.rotation, s_v(0.0F, 0.016F, -0.116F)),
      ),
      vector_add(
        head_centre,
        s_rot_apply(head.rotation, s_v(0.0F, -0.016F, -0.130F)),
      ),
      vector_add(
        head_centre,
        s_rot_apply(head.rotation, s_v(0.0F, -0.028F, -0.127F)),
      ),
    ],
    [0.011F, 0.014F, 0.017F, 0.014F],
    8,
    RAIN_F_SK_SKIN,
    plan,
    RAIN_F_HEAD,
  )
  rain_father_ball(
    sink,
    skin,
    vector_add(
      head_centre,
      s_rot_apply(head.rotation, s_v(0.0F, -0.024F, -0.130F)),
    ),
    s_v(0.022F, 0.016F, 0.020F),
    head.rotation,
    8,
    6,
    RAIN_F_SK_SKIN,
    plan,
    RAIN_F_HEAD,
  )
  for side in [-1.0F, 1.0F] {
    rain_father_ball(
      sink,
      skin,
      vector_add(
        head_centre,
        s_rot_apply(head.rotation, s_v(side * 0.020F, -0.027F, -0.128F)),
      ),
      s_v(0.010F, 0.008F, 0.011F),
      head.rotation,
      6,
      4,
      RAIN_F_SK_SKIN,
      plan,
      RAIN_F_HEAD,
    )
    rain_father_ball(
      sink,
      skin,
      vector_add(
        head_centre,
        s_rot_apply(head.rotation, s_v(side * 0.012F, -0.036F, -0.143F)),
      ),
      s_v(0.005F, 0.003F, 0.004F),
      head.rotation,
      6,
      4,
      RAIN_F_SK_HAIR,
      plan,
      RAIN_F_HEAD,
    )
    rain_father_ball(
      sink,
      skin,
      vector_add(
        head_centre,
        s_rot_apply(head.rotation, s_v(side * 0.115F, 0.0F, 0.0F)),
      ),
      s_v(0.018F, 0.032F, 0.012F),
      head.rotation,
      8,
      6,
      RAIN_F_SK_SKIN,
      plan,
      RAIN_F_HEAD,
    )
    rain_father_ball(
      sink,
      skin,
      vector_add(
        head_centre,
        s_rot_apply(head.rotation, s_v(side * 0.126F, -0.002F, -0.002F)),
      ),
      s_v(0.006F, 0.021F, 0.008F),
      head.rotation,
      6,
      4,
      RAIN_F_SK_FACE,
      plan,
      RAIN_F_HEAD,
    )
    let ear_rim : Array[Vec3F] = []
    for index in 0..<10 {
      let angle = -2.55F + 5.10F * Float::from_int(index) / 9.0F
      ear_rim.push(
        vector_add(
          head_centre,
          s_rot_apply(
            head.rotation,
            s_v(side * 0.121F, 0.027F * s_sin(angle), 0.013F * s_cos(angle)),
          ),
        ),
      )
    }
    rain_father_hose(
      sink,
      skin,
      ear_rim,
      [
        0.0035F, 0.0035F, 0.0035F, 0.0035F, 0.0035F, 0.0035F, 0.0035F, 0.0035F, 0.0035F,
        0.0035F,
      ],
      5,
      RAIN_F_SK_SKIN,
      plan,
      RAIN_F_HEAD,
    )
    rain_father_ball(
      sink,
      skin,
      vector_add(
        head_centre,
        s_rot_apply(head.rotation, s_v(side * 0.045F, 0.052F, -0.088F)),
      ),
      s_v(0.042F, 0.014F, 0.020F),
      head.rotation,
      8,
      6,
      RAIN_F_SK_SKIN,
      plan,
      RAIN_F_HEAD,
    )
    rain_father_ball(
      sink,
      skin,
      vector_add(
        head_centre,
        s_rot_apply(head.rotation, s_v(side * 0.045F, 0.026F, -0.094F)),
      ),
      s_v(0.026F, 0.016F, 0.012F),
      head.rotation,
      8,
      6,
      RAIN_F_SK_SKIN,
      plan,
      RAIN_F_HEAD,
    )
    rain_father_ball(
      sink,
      skin,
      vector_add(
        head_centre,
        s_rot_apply(head.rotation, s_v(side * 0.045F, 0.026F, -0.106F)),
      ),
      s_v(0.020F, 0.010F, 0.009F),
      head.rotation,
      10,
      7,
      RAIN_F_SK_EYE,
      plan,
      RAIN_F_HEAD,
    )
    rain_father_hose(
      sink,
      skin,
      [
        vector_add(
          head_centre,
          s_rot_apply(head.rotation, s_v(side * 0.025F, 0.031F, -0.111F)),
        ),
        vector_add(
          head_centre,
          s_rot_apply(head.rotation, s_v(side * 0.045F, 0.036F, -0.114F)),
        ),
        vector_add(
          head_centre,
          s_rot_apply(head.rotation, s_v(side * 0.065F, 0.030F, -0.108F)),
        ),
      ],
      [0.0035F, 0.0040F, 0.0030F],
      5,
      RAIN_F_SK_SKIN,
      plan,
      RAIN_F_HEAD,
    )
    rain_father_hose(
      sink,
      skin,
      [
        vector_add(
          head_centre,
          s_rot_apply(head.rotation, s_v(side * 0.026F, 0.020F, -0.109F)),
        ),
        vector_add(
          head_centre,
          s_rot_apply(head.rotation, s_v(side * 0.045F, 0.017F, -0.113F)),
        ),
        vector_add(
          head_centre,
          s_rot_apply(head.rotation, s_v(side * 0.064F, 0.021F, -0.107F)),
        ),
      ],
      [0.0025F, 0.0030F, 0.0025F],
      5,
      RAIN_F_SK_SKIN,
      plan,
      RAIN_F_HEAD,
    )
    rain_father_hose(
      sink,
      skin,
      [
        vector_add(
          head_centre,
          s_rot_apply(head.rotation, s_v(side * 0.026F, 0.034F, -0.114F)),
        ),
        vector_add(
          head_centre,
          s_rot_apply(head.rotation, s_v(side * 0.045F, 0.038F, -0.117F)),
        ),
        vector_add(
          head_centre,
          s_rot_apply(head.rotation, s_v(side * 0.064F, 0.033F, -0.111F)),
        ),
      ],
      [0.0020F, 0.0025F, 0.0020F],
      5,
      RAIN_F_SK_HAIR,
      plan,
      RAIN_F_HEAD,
    )
    rain_father_hose(
      sink,
      skin,
      [
        vector_add(
          head_centre,
          s_rot_apply(head.rotation, s_v(side * 0.004F, -0.043F, -0.122F)),
        ),
        vector_add(
          head_centre,
          s_rot_apply(head.rotation, s_v(side * 0.018F, -0.049F, -0.121F)),
        ),
        vector_add(
          head_centre,
          s_rot_apply(head.rotation, s_v(side * 0.032F, -0.054F, -0.114F)),
        ),
      ],
      [0.0055F, 0.0045F, 0.0025F],
      5,
      RAIN_F_SK_HAIR,
      plan,
      RAIN_F_HEAD,
    )
    rain_father_ball(
      sink,
      skin,
      vector_add(
        head_centre,
        s_rot_apply(head.rotation, s_v(side * 0.102F, -0.005F, -0.015F)),
      ),
      s_v(0.015F, 0.045F, 0.020F),
      head.rotation,
      8,
      6,
      RAIN_F_SK_HAIR,
      plan,
      RAIN_F_HEAD,
    )
  }
  rain_father_hose(
    sink,
    skin,
    [
      vector_add(
        head_centre,
        s_rot_apply(head.rotation, s_v(-0.028F, -0.075F, -0.106F)),
      ),
      vector_add(
        head_centre,
        s_rot_apply(head.rotation, s_v(0.0F, -0.077F, -0.111F)),
      ),
      vector_add(
        head_centre,
        s_rot_apply(head.rotation, s_v(0.028F, -0.075F, -0.106F)),
      ),
    ],
    [0.0020F, 0.0025F, 0.0020F],
    5,
    RAIN_F_SK_HAIR,
    plan,
    RAIN_F_HEAD,
  )
  rain_father_hose(
    sink,
    skin,
    [
      vector_add(
        head_centre,
        s_rot_apply(head.rotation, s_v(-0.020F, -0.083F, -0.105F)),
      ),
      vector_add(
        head_centre,
        s_rot_apply(head.rotation, s_v(0.0F, -0.086F, -0.109F)),
      ),
      vector_add(
        head_centre,
        s_rot_apply(head.rotation, s_v(0.020F, -0.083F, -0.105F)),
      ),
    ],
    [0.0030F, 0.0040F, 0.0030F],
    5,
    RAIN_F_SK_SKIN,
    plan,
    RAIN_F_HEAD,
  )
  rain_father_ball(
    sink,
    skin,
    vector_add(
      head_centre,
      s_rot_apply(head.rotation, s_v(0.0F, 0.035F, 0.038F)),
    ),
    s_v(0.116F, 0.122F, 0.088F),
    head.rotation,
    12,
    8,
    RAIN_F_SK_HAIR,
    plan,
    RAIN_F_HEAD,
  )
  let hair_rows = 10
  let hair_cols = 17
  let hair_rings : Array[Array[Vec3F]] = []
  let hair_backs : Array[Vec3F] = []
  for index in 0..<hair_rows {
    let t = Float::from_int(index) / Float::from_int(hair_rows - 1)
    let ring : Array[Vec3F] = []
    for column in 0..<hair_cols {
      let theta = -2.35F +
        4.70F * Float::from_int(column) / Float::from_int(hair_cols - 1)
      let front = if -s_cos(theta) > 0.0F { -s_cos(theta) } else { 0.0F }
      let max_phi = 1.65F - 0.55F * front
      let phi = 0.05F + t * (max_phi - 0.05F)
      let dir = s_v(
        s_sin(phi) * s_sin(theta),
        s_cos(phi),
        s_sin(phi) * s_cos(theta),
      )
      let point = if index == 0 {
        vector_add(
          head_centre,
          s_rot_apply(head.rotation, s_v(0.0F, 0.150F, 0.0F)),
        )
      } else {
        vector_add(
          head_centre,
          s_rot_apply(
            head.rotation,
            s_v(dir.x * 0.120F, dir.y * 0.151F, dir.z * 0.111F),
          ),
        )
      }
      ring.push(point)
    }
    hair_rings.push(ring)
    hair_backs.push(head_centre)
  }
  rain_father_loft(
    sink,
    skin,
    hair_rings,
    hair_backs,
    false,
    RAIN_F_SK_HAIR,
    plan,
    fn(_at : Int32) -> Unit { skin.one(RAIN_F_HEAD) },
  )
  for index in 0..<12 {
    let x = -0.096F + 0.0175F * Float::from_int(index)
    let sweep = 0.010F * s_sin(Float::from_int(index) * 2.399963F)
    let lock_rows : Array[(Vec3F, Vec3F, Vec3F, Float, Float)] = []
    for row in 0..<5 {
      let t = Float::from_int(row) / 4.0F
      let centre = vector_add(
        head_centre,
        s_rot_apply(
          head.rotation,
          s_v(
            x * (1.0F + 0.12F * t) + sweep * t,
            0.142F - 0.105F * t - 0.012F * s_abs(x),
            -0.065F + 0.145F * t,
          ),
        ),
      )
      lock_rows.push(
        (
          centre,
          s_rot_apply(head.rotation, s_v(1.0F, 0.0F, 0.0F)),
          s_rot_apply(
            head.rotation,
            vector_normalize(s_v(x * 4.0F, 1.0F, -0.4F + 0.9F * t)),
          ),
          0.010F + 0.006F * s_sin(t * 3.1415927F),
          0.003F,
        ),
      )
    }
    rain_father_panel(sink, skin, lock_rows, RAIN_F_SK_HAIR, plan, fn(
      _at : Int32,
    ) -> Unit {
      skin.one(RAIN_F_HEAD)
    })
  }
  for side in [-1.0F, 1.0F] {
    for lock in 0..<2 {
      let temple_rows : Array[(Vec3F, Vec3F, Vec3F, Float, Float)] = []
      for row in 0..<5 {
        let t = Float::from_int(row) / 4.0F
        temple_rows.push(
          (
            vector_add(
              head_centre,
              s_rot_apply(
                head.rotation,
                s_v(
                  side *
                  (
                    0.098F +
                    0.020F * s_sin(t * 3.1415927F) +
                    0.006F * Float::from_int(lock)
                  ),
                  0.108F - 0.125F * t,
                  -0.052F + 0.090F * t + 0.014F * Float::from_int(lock),
                ),
              ),
            ),
            s_rot_apply(head.rotation, s_v(0.0F, 0.0F, 1.0F)),
            s_rot_apply(
              head.rotation,
              vector_normalize(s_v(side, 0.25F, -0.15F)),
            ),
            0.011F - 0.004F * t,
            0.003F,
          ),
        )
      }
      rain_father_panel(sink, skin, temple_rows, RAIN_F_SK_HAIR, plan, fn(
        _at : Int32,
      ) -> Unit {
        skin.one(RAIN_F_HEAD)
      })
    }
  }
  rain_father_hose(
    sink,
    skin,
    rain_father_points(
      vector_add(
        chest.position,
        s_rot_apply(chest.rotation, s_v(-0.18F, 0.15F, -0.150F)),
      ),
      vector_add(
        pelvis.position,
        s_rot_apply(pelvis.rotation, s_v(0.14F, -0.16F, -0.160F)),
      ),
      6,
    ),
    [0.012F, 0.012F, 0.012F, 0.012F, 0.012F, 0.012F],
    6,
    RAIN_F_SK_LEATHER,
    plan,
    RAIN_F_CHEST,
  )
  for index in 0..<3 {
    rain_father_ball(
      sink,
      skin,
      vector_add(
        chest.position,
        s_rot_apply(
          chest.rotation,
          s_v(0.02F, 0.12F - 0.10F * Float::from_int(index), -0.165F),
        ),
      ),
      s_v(0.014F, 0.014F, 0.008F),
      chest.rotation,
      8,
      6,
      RAIN_F_SK_METAL,
      plan,
      RAIN_F_CHEST,
    )
  }
  let _ = spine
}

///|
fn rain_father_body_mesh(state : AppState) -> (Int32, RigSkin) {
  rain_body_mesh(state, "rain-father-body")
}

///|
// the figure's body mesh under a cache key: the same geometry for the father and the son,
// each skin bound to the copy his own skeleton poses
fn rain_body_mesh(state : AppState, key : String) -> (Int32, RigSkin) {
  let counting = s_sink_new(8192 * 8, true)
  let skin = rig_skin_new(RAIN_F_STILL)
  rain_father_write(counting, skin)
  let cached = js_get(to_js(state.mesh_cache), key)
  if !(js_is_undefined(cached) || js_is_null(cached)) {
    return (from_js(cached), skin)
  }
  let data = js_f32_array_new(counting.cursor)
  let sink = MeshSink::{ data, cursor: 0, indices: [], indexed: false, }
  rain_father_write(sink, rig_skin_new(RAIN_F_STILL))
  let id = js_int(
    call_engine(state, "uploadMesh", [
      to_js(data),
      to_js(js_array_from(counting.indices)),
    ]),
    "id",
  )
  js_set(state.mesh_cache, key, to_js(id))
  (id, skin)
}

///|
fn rain_father_bind_sampled(
  state : AppState,
  root : Int32,
  mesh_id : Int32,
  skin : RigSkin,
) -> Array[Int32] {
  rain_body_bind_sampled(
    state,
    root,
    mesh_id,
    skin,
    rain_father_world,
    RAIN_F_TRACK,
    rain_father_label,
  )
}

///|
// the bind the father's rig uses, for any figure built on his skeleton: the hidden bones are
// spawned under the root, the skeleton is declared, and every channel of the figure's closed
// form is sampled into a track of its own from `first_track` on
fn rain_body_bind_sampled(
  state : AppState,
  root : Int32,
  mesh_id : Int32,
  skin : RigSkin,
  world : (Int32) -> Array[RigBone],
  first_track : Int32,
  label : (Int32) -> String,
) -> Array[Int32] {
  let spec = RigSpec::{
    root,
    mesh_id,
    bones: RAIN_F_BONES,
    parent: rain_father_parent,
    label,
    channels: rain_father_channels(),
    world,
    first_track,
    loop_ticks: RAIN_LOOP,
    skin,
  }
  let rest = world(0)
  let bones : Array[JsValue] = [to_js(root)]
  for slot in 1..<RAIN_F_BONES {
    let in_parent = rig_local(rest, slot, rain_father_parent)
    let bone = rest[slot]
    let id = s_spawn(
      state,
      "orb",
      in_parent.position,
      s_v(bone.sx, bone.sy, bone.sz),
      rig_euler(in_parent.rotation),
      0,
      label=label(slot),
    )
    let parent = rain_father_parent(slot)
    engine_do(state, "parent", [
      to_js(id),
      to_js(if parent == 0 { root } else { from_js(bones[parent]) }),
    ])
    engine_do(state, "opacityMode", [to_js(id), to_js("hidden")])
    bones.push(to_js(id))
  }
  rig_declare_skeleton(state, spec, bones)
  let channels = rain_father_channels()
  let keys : Array[Array[Vec3F]] = []
  for _index in channels {
    keys.push([])
  }
  let mut tick = 0
  while tick <= RAIN_LOOP {
    let posed = world(tick)
    for index in 0..<channels.length() {
      let channel = channels[index]
      keys[index].push(
        rig_channel_value(
          rig_local(posed, channel.slot, rain_father_parent),
          posed[channel.slot],
          channel.property,
        ),
      )
    }
    tick += RAIN_F_STEP
  }
  for index in 0..<channels.length() {
    let channel = channels[index]
    let listed : Array[JsValue] = []
    for key in 0..<keys[index].length() {
      let value = keys[index][key]
      listed.push(
        s_key4(Float::from_int(key * RAIN_F_STEP), value.x, value.y, value.z),
      )
    }
    s_track_keys(
      state,
      first_track + index,
      from_js(bones[channel.slot]),
      channel.property,
      "loop",
      "linear",
      RAIN_LOOP,
      listed,
    )
  }
  let config = js_object_new()
  js_set(config, "bones", to_js(js_array_from(bones)))
  js_set(
    config,
    "indices",
    to_js(
      js_array_from(
        skin.indices.map(fn(value : Int32) -> JsValue { to_js(value) }),
      ),
    ),
  )
  js_set(
    config,
    "weights",
    to_js(
      js_array_from(
        skin.weights.map(fn(value : Float) -> JsValue { to_js(value) }),
      ),
    ),
  )
  ignore(call_engine(state, "skin", [to_js(mesh_id), to_js(config)]))
  bones.map(fn(value : JsValue) -> Int32 { from_js(value) })
}

///|
fn rain_father_sword_mesh(state : AppState) -> Int32 {
  s_sink_upload(
    state,
    "rain-father-longblade",
    fn(sink : MeshSink) -> Unit {
      rain_father_hose(
        sink,
        rig_skin_new(RAIN_F_STILL),
        rain_father_points(s_v(0.0F, 0.02F, 0.0F), s_v(0.0F, -0.15F, 0.0F), 4),
        [0.022F, 0.024F, 0.024F, 0.022F],
        8,
        RAIN_F_SK_LEATHER,
        rain_father_skin_plan(),
        RAIN_F_STILL,
      )
      s_ball(
        sink,
        s_v(0.0F, 0.035F, 0.0F),
        s_v(0.032F, 0.030F, 0.032F),
        s_rot_identity(),
        10,
        7,
        fn(_i : Int32, _j : Int32) -> (Float, Float) { (0.0F, 0.0F) },
      )
      s_ball(
        sink,
        s_v(0.0F, -0.155F, 0.0F),
        s_v(0.125F, 0.018F, 0.038F),
        s_rot_identity(),
        12,
        7,
        fn(_i : Int32, _j : Int32) -> (Float, Float) { (0.0F, 0.0F) },
      )
      let rings : Array[Array[Vec3F]] = []
      let backs : Array[Vec3F] = []
      for
        (index, y, width, depth, z) in [
          (0, -0.18F, 0.038F, 0.013F, 0.0F),
          (1, -0.30F, 0.042F, 0.014F, 0.0F),
          (2, -0.72F, 0.036F, 0.012F, 0.006F),
          (3, -1.12F, 0.030F, 0.010F, 0.014F),
          (4, -1.34F, 0.001F, 0.001F, 0.020F),
        ] {
        let centre = s_v(0.0F, y, z)
        rings.push(
          s_ring(
            centre,
            s_v(1.0F, 0.0F, 0.0F),
            s_v(0.0F, 0.0F, 1.0F),
            width,
            depth,
            4,
            2,
          ),
        )
        backs.push(centre)
        let _ = index
      }
      s_loft(sink, rings, backs, true, fn(
        i : Int32,
        j : Int32,
      ) -> (Float, Float) {
        (Float::from_int(j) / 4.0F, Float::from_int(i) / 4.0F)
      })
    },
    capacity=1024,
  )
}

///|
fn rain_father_ribbon_mesh(
  state : AppState,
  key : String,
  side : Float,
  width : Float,
  length : Float,
) -> Int32 {
  s_sink_upload(
    state,
    key,
    fn(sink : MeshSink) -> Unit {
      let stations = 20
      let base = sink.cursor / 8
      for index in 0..<stations {
        let t = Float::from_int(index) / Float::from_int(stations - 1)
        let angle = -1.10F + 2.20F * t
        let radius = 0.18F + 0.65F * t
        let centre = s_v(
          side * (0.05F + radius * s_sin(angle)),
          -0.12F - length * t,
          0.04F + 0.22F * s_cos(angle),
        )
        let across = vector_normalize(
          s_v(s_cos(angle), -0.35F * s_sin(angle), 0.15F * side),
        )
        let half = width * (0.05F + 0.95F * s_sin(3.1415927F * t))
        let a = vector_sub(centre, vector_scale(across, half))
        let b = vector_add(centre, vector_scale(across, half))
        let normal = vector_normalize(s_v(0.15F * side, 0.10F, 1.0F))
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
fn rain_father_build(state : AppState, pos : Vec3F) -> RainFatherRig {
  let root = rain_root(state, pos, "Char_Father")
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
  skin_bind(state, rain_father_skin_plan(), "rain-father-skin", mesh)
  s_mat(state, mesh, 0.08F, 0.76F, clearcoat=0.0F)
  engine_do(state, "specular", [to_js(mesh), to_js(0.62F)])
  let bones = rain_father_bind_sampled(state, root, mesh_id, skin)
  let hand = bones[RAIN_F_HAND_R]
  let sword = rain_mesh_part(
    state,
    hand,
    rain_father_sword_mesh(state),
    s_v(0.0F, -0.02F, 0.0F),
    Vec3F::one(),
    s_v(0.16F, 0.0F, 0.0F),
    0xB8C2CC,
    "Prop_LongBlade",
  )
  s_mat(state, sword, 0.92F, 0.24F, clearcoat=0.16F)
  let trail0 = rain_mesh_part(
    state,
    hand,
    rain_father_ribbon_mesh(state, "rain-father-slash-a", 1.0F, 0.11F, 1.05F),
    Vec3F::zero(),
    Vec3F::one(),
    s_v(0.0F, -0.10F, 0.0F),
    0x82D8FF,
    "Char_Father_SlashTrail_A",
  )
  let trail1 = rain_mesh_part(
    state,
    hand,
    rain_father_ribbon_mesh(state, "rain-father-slash-b", -1.0F, 0.065F, 0.88F),
    Vec3F::zero(),
    Vec3F::one(),
    s_v(0.0F, 0.16F, 0.0F),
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
  let thrown_sword = s_spawn_mesh(
    state,
    rain_father_sword_mesh(state),
    s_v(-1.0F, 1.2F, -2.6F),
    s_v(0.001F, 0.001F, 0.001F),
    Vec3F::zero(),
    0xB8C2CC,
    label="Prop_LongBlade_Thrown",
  )
  s_mat(state, thrown_sword, 0.92F, 0.24F, clearcoat=0.16F)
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
  s_track_keys(
    state,
    350,
    bones[RAIN_F_CHEST],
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
    bones[RAIN_F_CHEST],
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
    bones[RAIN_F_HEAD],
    "rotation",
    "loop",
    "smooth",
    240,
    [
      s_key4(0.0F, 0.0F, 0.0F, 0.0F),
      s_key4(60.0F, 0.0F, 0.015F, 0.0F),
      s_key4(120.0F, 0.0F, -0.010F, 0.0F),
      s_key4(180.0F, 0.0F, 0.020F, 0.0F),
      s_key4(240.0F, 0.0F, 0.0F, 0.0F),
    ],
    relative=true,
    angles=true,
  )
  s_track_keys(
    state,
    353,
    bones[RAIN_F_PELVIS],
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
    pelvis: bones[RAIN_F_PELVIS],
    chest: bones[RAIN_F_CHEST],
    head: bones[RAIN_F_HEAD],
    sword,
    thrown_sword,
    trails: [trail0, trail1],
  }
}
