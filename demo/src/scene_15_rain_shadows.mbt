///|
const RAIN_SH_STILL : Int32 = 0

///|
const RAIN_SH_PELVIS : Int32 = 1

///|
const RAIN_SH_CHEST : Int32 = 2

///|
const RAIN_SH_HEAD : Int32 = 3

///|
const RAIN_SH_ARM_L : Int32 = 4

///|
const RAIN_SH_ARM_R : Int32 = 5

///|
const RAIN_SH_LEG_L : Int32 = 6

///|
const RAIN_SH_LEG_R : Int32 = 7

///|
const RAIN_SH_BONES : Int32 = 8

///|
priv struct RainShadowRig {
  root : Int32
  mesh : Int32
  pelvis : Int32
  chest : Int32
  head : Int32
  arm_l : Int32
  arm_r : Int32
  leg_l : Int32
  leg_r : Int32
}

///|
fn rain_shadow_parent(slot : Int32) -> Int32 {
  if slot == RAIN_SH_CHEST {
    RAIN_SH_PELVIS
  } else if slot == RAIN_SH_HEAD ||
    slot == RAIN_SH_ARM_L ||
    slot == RAIN_SH_ARM_R {
    RAIN_SH_CHEST
  } else if slot == RAIN_SH_LEG_L || slot == RAIN_SH_LEG_R {
    RAIN_SH_PELVIS
  } else {
    0
  }
}

///|
fn rain_shadow_bone_label(slot : Int32) -> String {
  let labels : Array[String] = [
    "Root", "Pelvis", "Chest", "Head", "ArmL", "ArmR", "LegL", "LegR",
  ]
  labels[slot]
}

///|
fn rain_shadow_rest() -> Array[RigBone] {
  let bones : Array[RigBone] = []
  for _index in 0..<RAIN_SH_BONES {
    bones.push(rig_bone_new())
  }
  bones[RAIN_SH_PELVIS].position = s_v(0.0F, 0.85F, 0.0F)
  bones[RAIN_SH_CHEST].position = s_v(0.0F, 1.35F, 0.0F)
  bones[RAIN_SH_HEAD].position = s_v(0.0F, 1.78F, 0.0F)
  bones[RAIN_SH_ARM_L].position = s_v(-0.30F, 1.55F, 0.0F)
  bones[RAIN_SH_ARM_R].position = s_v(0.30F, 1.55F, 0.0F)
  bones[RAIN_SH_LEG_L].position = s_v(-0.12F, 0.85F, 0.0F)
  bones[RAIN_SH_LEG_R].position = s_v(0.12F, 0.85F, 0.0F)
  bones
}

///|
fn rain_shadow_colour_run(
  colours : Array[Float],
  count : Int32,
  colour : Int32,
) -> Unit {
  for _index in 0..<count {
    colours.push(Float::from_int((colour >> 16) & 0xFF) / 255.0F)
    colours.push(Float::from_int((colour >> 8) & 0xFF) / 255.0F)
    colours.push(Float::from_int(colour & 0xFF) / 255.0F)
  }
}

///|
fn rain_shadow_write_coloured(
  sink : MeshSink,
  skin : RigSkin,
  colours : Array[Float],
  plan : SkinPlan,
) -> Unit {
  let torso_rows : Array[(Float, Float, Float)] = [
    (0.66F, 0.24F, 0.16F),
    (0.80F, 0.23F, 0.15F),
    (0.96F, 0.25F, 0.17F),
    (1.12F, 0.30F, 0.19F),
    (1.30F, 0.34F, 0.20F),
    (1.46F, 0.38F, 0.17F),
    (1.54F, 0.16F, 0.12F),
  ]
  let torso_rings : Array[Array[Vec3F]] = []
  let torso_backs : Array[Vec3F] = []
  for (y, width, depth) in torso_rows {
    let ring : Array[Vec3F] = []
    for index in 0..<14 {
      let angle = 6.2831853F * Float::from_int(index) / 14.0F
      let fold = 1.0F + 0.035F * s_sin(angle * 5.0F + y * 3.0F)
      ring.push(
        s_v(s_cos(angle) * width * fold, y, s_sin(angle) * depth * fold),
      )
    }
    torso_rings.push(ring)
    torso_backs.push(s_v(0.0F, y, 0.0F))
  }
  let torso_start = sink.cursor / 8
  s_loft(sink, torso_rings, torso_backs, true, fn(i : Int32, j : Int32) {
    rain_shadow_uv(
      plan,
      RAIN_SH_SK_CLOTH,
      Float::from_int(j) / 14.0F,
      Float::from_int(i) / 6.0F,
    )
  })
  skin.run(sink.cursor / 8 - torso_start, fn(at : Int32) -> Unit {
    let row = at / 14
    if row < 2 {
      skin.one(RAIN_SH_PELVIS)
    } else if row < 4 {
      skin.share(
        RAIN_SH_PELVIS,
        1.0F - s_sstep(0.0F, 1.0F, Float::from_int(row - 1)),
        RAIN_SH_CHEST,
      )
    } else {
      skin.one(RAIN_SH_CHEST)
    }
  })
  rain_shadow_colour_run(colours, sink.cursor / 8 - torso_start, 0xFFFFFF)
  let belt_start = sink.cursor / 8
  let belt_rings : Array[Array[Vec3F]] = []
  let belt_backs : Array[Vec3F] = []
  for (y, width, depth) in [(0.84F, 0.255F, 0.175F), (0.92F, 0.25F, 0.17F)] {
    let ring : Array[Vec3F] = []
    for index in 0..<14 {
      let angle = 6.2831853F * Float::from_int(index) / 14.0F
      ring.push(s_v(s_cos(angle) * width, y, s_sin(angle) * depth))
    }
    belt_rings.push(ring)
    belt_backs.push(s_v(0.0F, y, 0.0F))
  }
  s_loft(sink, belt_rings, belt_backs, true, fn(i : Int32, j : Int32) {
    rain_shadow_uv(
      plan,
      RAIN_SH_SK_LEATHER,
      Float::from_int(j) / 14.0F,
      Float::from_int(i),
    )
  })
  skin.run(sink.cursor / 8 - belt_start, fn(_at : Int32) -> Unit {
    skin.one(RAIN_SH_PELVIS)
  })
  rain_shadow_colour_run(colours, sink.cursor / 8 - belt_start, 0xFFFFFF)
  let fauld_start = sink.cursor / 8
  let fauld_rings : Array[Array[Vec3F]] = []
  let fauld_backs : Array[Vec3F] = []
  for
    (y, width, depth) in [
      (0.86F, 0.20F, 0.055F),
      (0.74F, 0.18F, 0.050F),
      (0.60F, 0.13F, 0.040F),
    ] {
    let ring : Array[Vec3F] = []
    for index in 0..<10 {
      let angle = 6.2831853F * Float::from_int(index) / 10.0F
      ring.push(s_v(s_cos(angle) * width, y, -0.17F + s_sin(angle) * depth))
    }
    fauld_rings.push(ring)
    fauld_backs.push(s_v(0.0F, y, -0.10F))
  }
  s_loft(sink, fauld_rings, fauld_backs, true, fn(i : Int32, j : Int32) {
    rain_shadow_uv(
      plan,
      RAIN_SH_SK_STEEL,
      Float::from_int(j) / 10.0F,
      Float::from_int(i) / 2.0F,
    )
  })
  skin.run(sink.cursor / 8 - fauld_start, fn(_at : Int32) -> Unit {
    skin.one(RAIN_SH_PELVIS)
  })
  rain_shadow_colour_run(colours, sink.cursor / 8 - fauld_start, 0xFFFFFF)
  let plate_start = sink.cursor / 8
  let plate_rings : Array[Array[Vec3F]] = []
  let plate_backs : Array[Vec3F] = []
  for
    (y, width, depth) in [
      (1.00F, 0.20F, 0.035F),
      (1.18F, 0.27F, 0.045F),
      (1.36F, 0.29F, 0.050F),
      (1.48F, 0.22F, 0.035F),
    ] {
    let ring : Array[Vec3F] = []
    for index in 0..<12 {
      let angle = 6.2831853F * Float::from_int(index) / 12.0F
      ring.push(s_v(s_cos(angle) * width, y, -0.19F + s_sin(angle) * depth))
    }
    plate_rings.push(ring)
    plate_backs.push(s_v(0.0F, y, -0.12F))
  }
  s_loft(sink, plate_rings, plate_backs, true, fn(i : Int32, j : Int32) {
    rain_shadow_uv(
      plan,
      RAIN_SH_SK_STEEL,
      Float::from_int(j) / 12.0F,
      Float::from_int(i) / 3.0F,
    )
  })
  skin.run(sink.cursor / 8 - plate_start, fn(at : Int32) -> Unit {
    if at / 12 == 0 {
      skin.share(RAIN_SH_CHEST, 0.55F, RAIN_SH_PELVIS)
    } else {
      skin.one(RAIN_SH_CHEST)
    }
  })
  rain_shadow_colour_run(colours, sink.cursor / 8 - plate_start, 0xFFFFFF)
  let ridge_start = sink.cursor / 8
  let ridge_rings : Array[Array[Vec3F]] = []
  let ridge_backs : Array[Vec3F] = []
  for (y, width) in [(1.06F, 0.018F), (1.28F, 0.024F), (1.44F, 0.014F)] {
    let ring : Array[Vec3F] = []
    for index in 0..<6 {
      let angle = 6.2831853F * Float::from_int(index) / 6.0F
      ring.push(s_v(s_cos(angle) * width, y, -0.245F + s_sin(angle) * 0.012F))
    }
    ridge_rings.push(ring)
    ridge_backs.push(s_v(0.0F, y, -0.20F))
  }
  s_loft(sink, ridge_rings, ridge_backs, true, fn(i : Int32, j : Int32) {
    rain_shadow_uv(
      plan,
      RAIN_SH_SK_STEEL,
      Float::from_int(j) / 6.0F,
      Float::from_int(i) / 2.0F,
    )
  })
  skin.run(sink.cursor / 8 - ridge_start, fn(_at : Int32) -> Unit {
    skin.one(RAIN_SH_CHEST)
  })
  rain_shadow_colour_run(colours, sink.cursor / 8 - ridge_start, 0xFFFFFF)
  for side in [-1.0F, 1.0F] {
    let strap_start = sink.cursor / 8
    let strap_rows : Array[(Float, Float, Float)] = [
      (1.48F, side * 0.27F, -0.205F),
      (1.30F, side * 0.23F, -0.225F),
      (1.10F, side * 0.18F, -0.215F),
      (0.94F, side * 0.15F, -0.190F),
    ]
    let strap_rings : Array[Array[Vec3F]] = []
    let strap_backs : Array[Vec3F] = []
    for (y, x, z) in strap_rows {
      strap_rings.push([s_v(x - 0.022F, y, z), s_v(x + 0.022F, y, z)])
      strap_backs.push(s_v(x, y, z + 0.05F))
    }
    s_loft(sink, strap_rings, strap_backs, false, fn(i : Int32, j : Int32) {
      rain_shadow_uv(
        plan,
        RAIN_SH_SK_LEATHER,
        Float::from_int(j),
        Float::from_int(i) / 3.0F,
      )
    })
    skin.run(sink.cursor / 8 - strap_start, fn(at : Int32) -> Unit {
      let row = at / 2
      if row < 2 {
        skin.one(RAIN_SH_CHEST)
      } else if row == 2 {
        skin.share(RAIN_SH_CHEST, 0.55F, RAIN_SH_PELVIS)
      } else {
        skin.one(RAIN_SH_PELVIS)
      }
    })
    rain_shadow_colour_run(colours, sink.cursor / 8 - strap_start, 0xFFFFFF)
  }
  for side in [-1.0F, 1.0F] {
    let cloak_start = sink.cursor / 8
    let cloak_rows : Array[(Float, Float)] = [
      (1.50F, 0.22F),
      (1.28F, 0.25F),
      (1.04F, 0.28F),
      (0.80F, 0.31F),
      (0.56F, 0.34F),
      (0.34F, 0.37F),
    ]
    let cloak_rings : Array[Array[Vec3F]] = []
    let cloak_backs : Array[Vec3F] = []
    for row in 0..<cloak_rows.length() {
      let (y, width) = cloak_rows[row]
      let ring : Array[Vec3F] = []
      for col in 0..<7 {
        let t = Float::from_int(col) / 6.0F
        let x = side * (0.025F + t * (width - 0.025F))
        let fold = 0.018F *
          s_sin(t * 9.424778F + Float::from_int(row) * 0.7F + side)
        let hem = if row == cloak_rows.length() - 1 {
          0.025F * s_sin(t * 6.2831853F + side)
        } else {
          0.0F
        }
        ring.push(s_v(x, y + hem, 0.17F + 0.08F * t + fold))
      }
      cloak_rings.push(ring)
      cloak_backs.push(s_v(side * 0.14F, y, 0.04F))
    }
    s_loft(sink, cloak_rings, cloak_backs, false, fn(i : Int32, j : Int32) {
      rain_shadow_uv(
        plan,
        RAIN_SH_SK_CLOTH,
        Float::from_int(j) / 6.0F,
        Float::from_int(i) / 5.0F,
      )
    })
    skin.run(sink.cursor / 8 - cloak_start, fn(at : Int32) -> Unit {
      let row = at / 7
      if row < 2 {
        skin.one(RAIN_SH_CHEST)
      } else if row == 2 {
        skin.share(RAIN_SH_CHEST, 0.65F, RAIN_SH_PELVIS)
      } else {
        skin.one(RAIN_SH_PELVIS)
      }
    })
    rain_shadow_colour_run(
      colours,
      sink.cursor / 8 - cloak_start,
      if side < 0.0F {
        0xFFFFFF
      } else {
        0x737E90
      },
    )
  }
  let collar_start = sink.cursor / 8
  let collar_rings : Array[Array[Vec3F]] = []
  let collar_backs : Array[Vec3F] = []
  for
    (y, width, depth) in [
      (1.49F, 0.18F, 0.15F),
      (1.59F, 0.16F, 0.14F),
      (1.65F, 0.13F, 0.12F),
    ] {
    let ring : Array[Vec3F] = []
    for index in 0..<12 {
      let angle = 6.2831853F * Float::from_int(index) / 12.0F
      ring.push(s_v(s_cos(angle) * width, y, s_sin(angle) * depth))
    }
    collar_rings.push(ring)
    collar_backs.push(s_v(0.0F, y, 0.0F))
  }
  s_loft(sink, collar_rings, collar_backs, true, fn(i : Int32, j : Int32) {
    rain_shadow_uv(
      plan,
      RAIN_SH_SK_CLOTH,
      Float::from_int(j) / 12.0F,
      Float::from_int(i) / 2.0F,
    )
  })
  skin.run(sink.cursor / 8 - collar_start, fn(at : Int32) -> Unit {
    let row = at / 12
    if row == 0 {
      skin.one(RAIN_SH_CHEST)
    } else if row == 1 {
      skin.share(RAIN_SH_CHEST, 0.5F, RAIN_SH_HEAD)
    } else {
      skin.one(RAIN_SH_HEAD)
    }
  })
  rain_shadow_colour_run(colours, sink.cursor / 8 - collar_start, 0xFFFFFF)
  let neck_start = sink.cursor / 8
  s_hose(
    sink,
    [s_v(0.0F, 1.50F, 0.0F), s_v(0.0F, 1.68F, 0.0F)],
    [0.08F, 0.07F],
    8,
    rain_shadow_uv_hose(plan, RAIN_SH_SK_CLOTH, 2, 8),
  )
  skin.run(sink.cursor / 8 - neck_start, fn(at : Int32) -> Unit {
    if at / 8 == 0 {
      skin.one(RAIN_SH_CHEST)
    } else {
      skin.one(RAIN_SH_HEAD)
    }
  })
  rain_shadow_colour_run(colours, sink.cursor / 8 - neck_start, 0xFFFFFF)
  let head_start = sink.cursor / 8
  s_ball(
    sink,
    s_v(0.0F, 1.79F, -0.02F),
    s_v(0.125F, 0.16F, 0.115F),
    s_rot_identity(),
    10,
    7,
    rain_shadow_uv_ball(plan, RAIN_SH_SK_CLOTH, 10, 7),
  )
  skin.run(sink.cursor / 8 - head_start, fn(_at : Int32) -> Unit {
    skin.one(RAIN_SH_HEAD)
  })
  rain_shadow_colour_run(colours, sink.cursor / 8 - head_start, 0xFFFFFF)
  let hood_start = sink.cursor / 8
  let hood_rows : Array[(Float, Float, Float)] = [
    (1.60F, 0.17F, 0.17F),
    (1.72F, 0.20F, 0.20F),
    (1.86F, 0.19F, 0.20F),
    (1.98F, 0.14F, 0.17F),
    (2.07F, 0.020F, 0.045F),
  ]
  let hood_rings : Array[Array[Vec3F]] = []
  let hood_backs : Array[Vec3F] = []
  for (y, width, depth) in hood_rows {
    let ring : Array[Vec3F] = []
    for index in 0..<9 {
      let angle = -2.35F + 4.70F * Float::from_int(index) / 8.0F
      ring.push(
        s_v(
          s_sin(angle) * width,
          y,
          s_cos(angle) * depth + 0.015F + (y - 1.60F) * 0.08F,
        ),
      )
    }
    hood_rings.push(ring)
    hood_backs.push(s_v(0.0F, y, 0.0F))
  }
  s_loft(sink, hood_rings, hood_backs, false, fn(i : Int32, j : Int32) {
    rain_shadow_uv(
      plan,
      RAIN_SH_SK_CLOTH,
      Float::from_int(j) / 8.0F,
      Float::from_int(i) / 4.0F,
    )
  })
  skin.run(sink.cursor / 8 - hood_start, fn(_at : Int32) -> Unit {
    skin.one(RAIN_SH_HEAD)
  })
  rain_shadow_colour_run(colours, sink.cursor / 8 - hood_start, 0xFFFFFF)
  let rim_start = sink.cursor / 8
  s_hose(
    sink,
    [
      s_v(-0.13F, 1.62F, -0.11F),
      s_v(-0.15F, 1.78F, -0.14F),
      s_v(-0.10F, 1.91F, -0.15F),
      s_v(0.0F, 1.94F, -0.17F),
      s_v(0.10F, 1.91F, -0.15F),
      s_v(0.15F, 1.78F, -0.14F),
      s_v(0.13F, 1.62F, -0.11F),
    ],
    [0.018F, 0.018F, 0.018F, 0.018F, 0.018F, 0.018F, 0.018F],
    6,
    rain_shadow_uv_hose(plan, RAIN_SH_SK_STEEL, 7, 6),
  )
  skin.run(sink.cursor / 8 - rim_start, fn(_at : Int32) -> Unit {
    skin.one(RAIN_SH_HEAD)
  })
  rain_shadow_colour_run(colours, sink.cursor / 8 - rim_start, 0xFFFFFF)
  let mask_start = sink.cursor / 8
  let mask_rings : Array[Array[Vec3F]] = []
  let mask_backs : Array[Vec3F] = []
  for
    (y, width, depth) in [
      (1.68F, 0.09F, 0.025F),
      (1.78F, 0.11F, 0.030F),
      (1.86F, 0.08F, 0.020F),
    ] {
    let ring : Array[Vec3F] = []
    for index in 0..<8 {
      let angle = 6.2831853F * Float::from_int(index) / 8.0F
      ring.push(s_v(s_cos(angle) * width, y, -0.145F + s_sin(angle) * depth))
    }
    mask_rings.push(ring)
    mask_backs.push(s_v(0.0F, y, -0.10F))
  }
  s_loft(sink, mask_rings, mask_backs, true, fn(i : Int32, j : Int32) {
    rain_shadow_uv(
      plan,
      RAIN_SH_SK_CLOTH,
      Float::from_int(j) / 8.0F,
      Float::from_int(i) / 2.0F,
    )
  })
  skin.run(sink.cursor / 8 - mask_start, fn(_at : Int32) -> Unit {
    skin.one(RAIN_SH_HEAD)
  })
  rain_shadow_colour_run(colours, sink.cursor / 8 - mask_start, 0xFFFFFF)
  let guard_start = sink.cursor / 8
  let guard_rings : Array[Array[Vec3F]] = []
  let guard_backs : Array[Vec3F] = []
  for (y, width) in [(1.70F, 0.014F), (1.80F, 0.012F), (1.88F, 0.008F)] {
    let ring : Array[Vec3F] = []
    for index in 0..<4 {
      let angle = 6.2831853F * Float::from_int(index) / 4.0F
      ring.push(s_v(s_cos(angle) * width, y, -0.180F + s_sin(angle) * 0.010F))
    }
    guard_rings.push(ring)
    guard_backs.push(s_v(0.0F, y, -0.15F))
  }
  s_loft(sink, guard_rings, guard_backs, true, fn(i : Int32, j : Int32) {
    rain_shadow_uv(
      plan,
      RAIN_SH_SK_STEEL,
      Float::from_int(j) / 4.0F,
      Float::from_int(i) / 2.0F,
    )
  })
  skin.run(sink.cursor / 8 - guard_start, fn(_at : Int32) -> Unit {
    skin.one(RAIN_SH_HEAD)
  })
  rain_shadow_colour_run(colours, sink.cursor / 8 - guard_start, 0xFFFFFF)
  let visor_start = sink.cursor / 8
  s_ball(
    sink,
    s_v(0.0F, 1.82F, -0.177F),
    s_v(0.072F, 0.008F, 0.012F),
    s_rot_identity(),
    8,
    4,
    rain_shadow_uv_ball(plan, RAIN_SH_SK_STEEL, 8, 4),
  )
  skin.run(sink.cursor / 8 - visor_start, fn(_at : Int32) -> Unit {
    skin.one(RAIN_SH_HEAD)
  })
  rain_shadow_colour_run(colours, sink.cursor / 8 - visor_start, 0xFFFFFF)
  for (side, bone) in [(-1.0F, RAIN_SH_ARM_L), (1.0F, RAIN_SH_ARM_R)] {
    let shoulder_start = sink.cursor / 8
    s_hose(
      sink,
      [
        s_v(side * 0.30F, 1.55F, 0.0F),
        s_v(side * 0.38F, 1.50F, 0.0F),
        s_v(side * 0.43F, 1.40F, -0.01F),
      ],
      [0.11F, 0.15F, 0.12F],
      8,
      rain_shadow_uv_hose(plan, RAIN_SH_SK_STEEL, 3, 8),
    )
    skin.run(sink.cursor / 8 - shoulder_start, fn(at : Int32) -> Unit {
      if at / 8 == 0 {
        skin.share(RAIN_SH_CHEST, 0.35F, bone)
      } else {
        skin.one(bone)
      }
    })
    rain_shadow_colour_run(colours, sink.cursor / 8 - shoulder_start, 0xFFFFFF)
    let arm_start = sink.cursor / 8
    s_hose(
      sink,
      [
        s_v(side * 0.36F, 1.47F, 0.0F),
        s_v(side * 0.40F, 1.32F, -0.01F),
        s_v(side * 0.41F, 1.18F, -0.02F),
      ],
      [0.075F, 0.068F, 0.060F],
      8,
      rain_shadow_uv_hose(plan, RAIN_SH_SK_CLOTH, 3, 8),
    )
    s_ball(
      sink,
      s_v(side * 0.41F, 1.17F, -0.02F),
      s_v(0.065F, 0.070F, 0.065F),
      s_rot_identity(),
      8,
      5,
      rain_shadow_uv_ball(plan, RAIN_SH_SK_CLOTH, 8, 5),
    )
    s_hose(
      sink,
      [
        s_v(side * 0.41F, 1.16F, -0.02F),
        s_v(side * 0.39F, 1.06F, -0.08F),
        s_v(side * 0.36F, 0.96F, -0.16F),
      ],
      [0.062F, 0.055F, 0.040F],
      8,
      rain_shadow_uv_hose(plan, RAIN_SH_SK_CLOTH, 3, 8),
    )
    skin.run(sink.cursor / 8 - arm_start, fn(_at : Int32) -> Unit {
      skin.one(bone)
    })
    rain_shadow_colour_run(colours, sink.cursor / 8 - arm_start, 0xFFFFFF)
    let bracer_start = sink.cursor / 8
    s_hose(
      sink,
      [
        s_v(side * 0.40F, 1.10F, -0.06F),
        s_v(side * 0.38F, 1.02F, -0.12F),
        s_v(side * 0.36F, 0.95F, -0.16F),
      ],
      [0.070F, 0.060F, 0.045F],
      8,
      rain_shadow_uv_hose(plan, RAIN_SH_SK_STEEL, 3, 8),
    )
    skin.run(sink.cursor / 8 - bracer_start, fn(_at : Int32) -> Unit {
      skin.one(bone)
    })
    rain_shadow_colour_run(colours, sink.cursor / 8 - bracer_start, 0xFFFFFF)
    let hand_start = sink.cursor / 8
    s_ball(
      sink,
      s_v(side * 0.35F, 0.90F, -0.17F),
      s_v(0.050F, 0.065F, 0.035F),
      s_rot_identity(),
      8,
      5,
      rain_shadow_uv_ball(plan, RAIN_SH_SK_LEATHER, 8, 5),
    )
    for finger in 0..<3 {
      let x = side * 0.35F + (Float::from_int(finger) - 1.0F) * 0.022F
      s_hose(
        sink,
        [s_v(x, 0.88F, -0.18F), s_v(x, 0.81F, -0.17F)],
        [0.012F, 0.009F],
        5,
        rain_shadow_uv_hose(plan, RAIN_SH_SK_LEATHER, 2, 5),
      )
    }
    s_hose(
      sink,
      [s_v(side * 0.31F, 0.91F, -0.16F), s_v(side * 0.30F, 0.86F, -0.19F)],
      [0.014F, 0.010F],
      5,
      rain_shadow_uv_hose(plan, RAIN_SH_SK_LEATHER, 2, 5),
    )
    skin.run(sink.cursor / 8 - hand_start, fn(_at : Int32) -> Unit {
      skin.one(bone)
    })
    rain_shadow_colour_run(colours, sink.cursor / 8 - hand_start, 0xFFFFFF)
  }
  for (side, bone) in [(-1.0F, RAIN_SH_LEG_L), (1.0F, RAIN_SH_LEG_R)] {
    let thigh_start = sink.cursor / 8
    s_hose(
      sink,
      [
        s_v(side * 0.12F, 0.84F, 0.0F),
        s_v(side * 0.13F, 0.65F, 0.02F),
        s_v(side * 0.14F, 0.46F, 0.03F),
      ],
      [0.100F, 0.085F, 0.070F],
      8,
      rain_shadow_uv_hose(plan, RAIN_SH_SK_CLOTH, 3, 8),
    )
    skin.run(sink.cursor / 8 - thigh_start, fn(_at : Int32) -> Unit {
      skin.one(bone)
    })
    rain_shadow_colour_run(colours, sink.cursor / 8 - thigh_start, 0xFFFFFF)
    let thigh_plate_start = sink.cursor / 8
    let thigh_plate_rings : Array[Array[Vec3F]] = []
    let thigh_plate_backs : Array[Vec3F] = []
    for (y, width) in [(0.80F, 0.075F), (0.65F, 0.070F), (0.52F, 0.055F)] {
      let ring : Array[Vec3F] = []
      for index in 0..<6 {
        let angle = 6.2831853F * Float::from_int(index) / 6.0F
        ring.push(
          s_v(
            side * 0.13F + s_cos(angle) * width,
            y,
            -0.075F + s_sin(angle) * 0.020F,
          ),
        )
      }
      thigh_plate_rings.push(ring)
      thigh_plate_backs.push(s_v(side * 0.13F, y, -0.04F))
    }
    s_loft(sink, thigh_plate_rings, thigh_plate_backs, true, fn(
      i : Int32,
      j : Int32,
    ) {
      rain_shadow_uv(
        plan,
        RAIN_SH_SK_STEEL,
        Float::from_int(j) / 6.0F,
        Float::from_int(i) / 2.0F,
      )
    })
    skin.run(sink.cursor / 8 - thigh_plate_start, fn(_at : Int32) -> Unit {
      skin.one(bone)
    })
    rain_shadow_colour_run(
      colours,
      sink.cursor / 8 - thigh_plate_start,
      0xFFFFFF,
    )
    let knee_start = sink.cursor / 8
    s_ball(
      sink,
      s_v(side * 0.14F, 0.45F, -0.03F),
      s_v(0.080F, 0.090F, 0.060F),
      s_rot_identity(),
      8,
      5,
      rain_shadow_uv_ball(plan, RAIN_SH_SK_STEEL, 8, 5),
    )
    skin.run(sink.cursor / 8 - knee_start, fn(_at : Int32) -> Unit {
      skin.one(bone)
    })
    rain_shadow_colour_run(colours, sink.cursor / 8 - knee_start, 0xFFFFFF)
    let shin_start = sink.cursor / 8
    s_hose(
      sink,
      [
        s_v(side * 0.14F, 0.44F, 0.03F),
        s_v(side * 0.15F, 0.28F, -0.01F),
        s_v(side * 0.16F, 0.10F, -0.06F),
      ],
      [0.068F, 0.060F, 0.045F],
      8,
      rain_shadow_uv_hose(plan, RAIN_SH_SK_CLOTH, 3, 8),
    )
    skin.run(sink.cursor / 8 - shin_start, fn(_at : Int32) -> Unit {
      skin.one(bone)
    })
    rain_shadow_colour_run(colours, sink.cursor / 8 - shin_start, 0xFFFFFF)
    let shin_plate_start = sink.cursor / 8
    let shin_plate_rings : Array[Array[Vec3F]] = []
    let shin_plate_backs : Array[Vec3F] = []
    for (y, width) in [(0.40F, 0.060F), (0.26F, 0.055F), (0.14F, 0.045F)] {
      let ring : Array[Vec3F] = []
      for index in 0..<6 {
        let angle = 6.2831853F * Float::from_int(index) / 6.0F
        ring.push(
          s_v(
            side * 0.15F + s_cos(angle) * width,
            y,
            -0.075F + s_sin(angle) * 0.018F,
          ),
        )
      }
      shin_plate_rings.push(ring)
      shin_plate_backs.push(s_v(side * 0.15F, y, -0.04F))
    }
    s_loft(sink, shin_plate_rings, shin_plate_backs, true, fn(
      i : Int32,
      j : Int32,
    ) {
      rain_shadow_uv(
        plan,
        RAIN_SH_SK_STEEL,
        Float::from_int(j) / 6.0F,
        Float::from_int(i) / 2.0F,
      )
    })
    skin.run(sink.cursor / 8 - shin_plate_start, fn(_at : Int32) -> Unit {
      skin.one(bone)
    })
    rain_shadow_colour_run(
      colours,
      sink.cursor / 8 - shin_plate_start,
      0xFFFFFF,
    )
    let boot_start = sink.cursor / 8
    s_hose(
      sink,
      [
        s_v(side * 0.15F, 0.34F, -0.01F),
        s_v(side * 0.16F, 0.20F, -0.04F),
        s_v(side * 0.16F, 0.08F, -0.07F),
      ],
      [0.075F, 0.065F, 0.055F],
      8,
      rain_shadow_uv_hose(plan, RAIN_SH_SK_LEATHER, 3, 8),
    )
    s_ball(
      sink,
      s_v(side * 0.16F, 0.055F, -0.13F),
      s_v(0.075F, 0.050F, 0.145F),
      s_rot_identity(),
      8,
      5,
      rain_shadow_uv_ball(plan, RAIN_SH_SK_LEATHER, 8, 5),
    )
    s_ball(
      sink,
      s_v(side * 0.16F, 0.060F, -0.22F),
      s_v(0.070F, 0.040F, 0.060F),
      s_rot_identity(),
      8,
      4,
      rain_shadow_uv_ball(plan, RAIN_SH_SK_LEATHER, 8, 4),
    )
    s_ball(
      sink,
      s_v(side * 0.16F, 0.022F, -0.13F),
      s_v(0.080F, 0.018F, 0.150F),
      s_rot_identity(),
      8,
      4,
      rain_shadow_uv_ball(plan, RAIN_SH_SK_LEATHER, 8, 4),
    )
    skin.run(sink.cursor / 8 - boot_start, fn(_at : Int32) -> Unit {
      skin.one(bone)
    })
    rain_shadow_colour_run(colours, sink.cursor / 8 - boot_start, 0xFFFFFF)
  }
  let buckle_start = sink.cursor / 8
  s_ball(
    sink,
    s_v(0.0F, 0.88F, -0.190F),
    s_v(0.040F, 0.030F, 0.015F),
    s_rot_identity(),
    8,
    4,
    rain_shadow_uv_ball(plan, RAIN_SH_SK_STEEL, 8, 4),
  )
  skin.run(sink.cursor / 8 - buckle_start, fn(_at : Int32) -> Unit {
    skin.one(RAIN_SH_PELVIS)
  })
  rain_shadow_colour_run(colours, sink.cursor / 8 - buckle_start, 0xFFFFFF)
}

///|
fn rain_shadow_write(sink : MeshSink, skin : RigSkin) -> Unit {
  rain_shadow_write_coloured(sink, skin, [], rain_shadow_skin_plan())
}

///|
fn rain_shadow_body_geometry() -> (JsFloat32Array, JsArray, RigSkin) {
  let counting = s_sink_new(4096 * 8, true)
  let skin = rig_skin_new(RAIN_SH_STILL)
  rain_shadow_write(counting, skin)
  let data = js_f32_array_new(counting.cursor)
  let sink = MeshSink::{ data, cursor: 0, indices: [], indexed: false, }
  rain_shadow_write(sink, rig_skin_new(RAIN_SH_STILL))
  (data, js_array_from(counting.indices), skin)
}

///|
fn rain_shadow_body_colours() -> Array[Float] {
  let counting = s_sink_new(4096 * 8, true)
  let colours : Array[Float] = []
  rain_shadow_write_coloured(
    counting,
    rig_skin_new(RAIN_SH_STILL),
    colours,
    rain_shadow_skin_plan(),
  )
  colours
}

///|
fn rain_shadow_target(index : Int32) -> Vec3F {
  if index < 10 {
    let angle = 6.2831853F * Float::from_int(index) / 10.0F
    let radius = 0.75F + rain_hash(index, 4, 631) * 0.75F
    return s_v(
      -2.2F + s_cos(angle) * radius,
      0.0F,
      -4.5F + s_sin(angle) * radius,
    )
  }
  let lane = Float::from_int(index - 10)
  s_v(-3.4F + lane * 0.74F, 0.0F, -1.4F - rain_hash(index, 5, 637) * 3.2F)
}

///|
fn rain_shadow_start(index : Int32) -> Vec3F {
  let side = if index < 10 { -1.0F } else { 1.0F }
  s_v(
    side * (2.4F + rain_hash(index, 1, 611) * 2.0F),
    0.0F,
    -7.0F - rain_hash(index, 2, 613) * 3.5F,
  )
}

///|
fn rain_shadow_limb_pose(
  kind : Int32,
  side : Float,
  wave : Float,
  flail : Bool,
) -> Vec3F {
  if kind < 2 {
    return s_v(
      if flail {
        wave * 2.2F
      } else {
        -0.20F + wave * 0.55F
      },
      0.0F,
      side * (if flail { 1.05F + wave * 0.35F } else { 0.16F }),
    )
  }
  s_v(
    if flail {
      wave * 1.9F
    } else {
      side * 0.14F + wave * 0.38F
    },
    0.0F,
    side * 0.06F,
  )
}

///|
fn rain_shadow_limb_keys(index : Int32, kind : Int32) -> Array[JsValue] {
  let side = if kind == 0 { -1.0F } else { 1.0F }
  let phase = Float::from_int(index) * 0.71 + Float::from_int(kind) * 0.43
  let wave = fn(tick : Int32) -> Float {
    s_sin(phase + Float::from_int(tick) * 0.16F)
  }
  let neutral = rain_shadow_limb_pose(kind, side, 0.0F, false)
  let keys : Array[JsValue] = [
    s_key4(0.0F, neutral.x, neutral.y, neutral.z),
    s_key4(360.0F, neutral.x, neutral.y, neutral.z),
  ]
  for tick in [400, 440, 480] {
    let value = rain_shadow_limb_pose(kind, side, wave(tick), false)
    keys.push(s_key4(Float::from_int(tick), value.x, value.y, value.z))
  }
  keys.push(s_key4(600.0F, neutral.x, neutral.y, neutral.z))
  keys.push(s_key4(1260.0F, neutral.x, neutral.y, neutral.z))
  keys.push(s_key4(1800.0F, neutral.x, neutral.y, neutral.z))
  for tick in [1860, 1920, 1980] {
    let value = rain_shadow_limb_pose(kind, side, wave(tick), true)
    keys.push(s_key4(Float::from_int(tick), value.x, value.y, value.z))
  }
  let last = rain_shadow_limb_pose(kind, side, wave(1980), true)
  keys.push(s_key4(Float::from_int(RAIN_LOOP), last.x, last.y, last.z))
  keys
}

///|
fn rain_shadow_body_keys(index : Int32, head : Bool) -> Array[JsValue] {
  let phase = Float::from_int(index) * 0.37
  let twist = fn(tick : Int32, amount : Float) -> Float {
    s_sin(phase + Float::from_int(tick) * 0.11F) * amount
  }
  [
    s_key4(0.0F, 0.0F, 0.0F, 0.0F),
    s_key4(360.0F, 0.0F, 0.0F, 0.0F),
    s_key4(480.0F, if head { -0.08F } else { 0.04F }, twist(480, 0.08F), 0.0F),
    s_key4(1260.0F, if head { -0.08F } else { 0.04F }, twist(480, 0.08F), 0.0F),
    s_key4(1800.0F, if head { -0.08F } else { 0.04F }, twist(480, 0.08F), 0.0F),
    s_key4(1860.0F, twist(1860, 0.22F), twist(1860, 0.28F), twist(1860, 0.18F)),
    s_key4(1920.0F, twist(1920, 0.55F), twist(1920, 0.70F), twist(1920, 0.42F)),
    s_key4(1980.0F, twist(1980, 0.90F), twist(1980, 1.10F), twist(1980, 0.65F)),
    s_key4(
      Float::from_int(RAIN_LOOP),
      twist(1980, 0.90F),
      twist(1980, 1.10F),
      twist(1980, 0.65F),
    ),
  ]
}

///|
fn rain_shadows_build(state : AppState) -> Array[RainShadowRig] {
  let (data, indices, skin) = rain_shadow_body_geometry()
  let colour_values = js_array_from(
    rain_shadow_body_colours().map(fn(value : Float) -> JsValue { to_js(value) }),
  )
  let rest = rain_shadow_rest()
  let shadows : Array[RainShadowRig] = []
  for index in 0..<20 {
    let key = if index < 10 { "0\{index}" } else { "\{index}" }
    let mesh_id = js_int(
      call_engine(state, "uploadMesh", [to_js(data), to_js(indices)]),
      "id",
    )
    ignore(
      call_engine(state, "vertexColours", [to_js(mesh_id), to_js(colour_values)]),
    )
    let root = rain_root(
      state,
      rain_shadow_start(index),
      "FX_ShadowAssassin_\{key}",
    )
    let mesh = rain_mesh_part(
      state,
      root,
      mesh_id,
      Vec3F::zero(),
      Vec3F::one(),
      Vec3F::zero(),
      if index % 3 == 0 {
        0x46536A
      } else {
        0x3E4A60
      },
      "FX_ShadowAssassin_\{key}_Body",
    )
    skin_bind(state, rain_shadow_skin_plan(), "rain-shadow-skin", mesh)
    let metallic = 0.32F + rain_hash(index, 7, 643) * 0.10F
    let roughness = 0.50F + rain_hash(index, 8, 647) * 0.08F
    let clearcoat = 0.46F + rain_hash(index, 9, 653) * 0.14F
    s_mat(state, mesh, metallic, roughness, emissive=0.0F, clearcoat~)
    let bones : Array[JsValue] = [to_js(root)]
    for slot in 1..<RAIN_SH_BONES {
      let parent = rain_shadow_parent(slot)
      let base = if parent == 0 { Vec3F::zero() } else { rest[parent].position }
      let bind_position = vector_sub(rest[slot].position, base)
      let bone = s_spawn(
        state,
        "orb",
        bind_position,
        Vec3F::one(),
        Vec3F::zero(),
        0,
        label="FX_ShadowAssassin_\{key}_\{rain_shadow_bone_label(slot)}",
      )
      engine_do(state, "parent", [
        to_js(bone),
        to_js(if parent == 0 { root } else { from_js(bones[parent]) }),
      ])
      engine_do(state, "opacityMode", [to_js(bone), to_js("hidden")])
      bones.push(to_js(bone))
    }
    let spec = RigSpec::{
      root,
      mesh_id,
      bones: RAIN_SH_BONES,
      parent: rain_shadow_parent,
      label: rain_shadow_bone_label,
      channels: [],
      world: fn(_tick : Int32) -> Array[RigBone] { rest },
      first_track: 0,
      loop_ticks: RAIN_LOOP,
      skin,
    }
    rig_declare_skeleton(state, spec, bones)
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
    shadows.push(RainShadowRig::{
      root,
      mesh,
      pelvis: from_js(bones[RAIN_SH_PELVIS]),
      chest: from_js(bones[RAIN_SH_CHEST]),
      head: from_js(bones[RAIN_SH_HEAD]),
      arm_l: from_js(bones[RAIN_SH_ARM_L]),
      arm_r: from_js(bones[RAIN_SH_ARM_R]),
      leg_l: from_js(bones[RAIN_SH_LEG_L]),
      leg_r: from_js(bones[RAIN_SH_LEG_R]),
    })
  }
  shadows
}

///|
fn rain_shadows_animate(
  state : AppState,
  shadows : Array[RainShadowRig],
) -> Unit {
  for index in 0..<shadows.length() {
    let rig = shadows[index]
    let start = rain_shadow_start(index)
    let target = rain_shadow_target(index)
    let yaw = s_atan2(target.x - start.x, target.z - start.z)
    let side = if index < 10 { -1.0F } else { 1.0F }
    let scale = 0.86F + rain_hash(index, 6, 641) * 0.24F
    let delta = vector_sub(target, s_v(0.0F, 0.0F, -3.5F))
    let distance = rig_length(delta)
    let scatter = if distance > 0.001F {
      vector_scale(delta, 1.0F / distance)
    } else {
      s_v(side, 0.0F, 0.0F)
    }
    let track = 144 + index * 10
    s_track_keys(
      state,
      track,
      rig.root,
      "position",
      "loop",
      "linear",
      RAIN_LOOP,
      [
        s_key4(0.0F, start.x, start.y, start.z),
        s_key4(300.0F, start.x, start.y, start.z),
        s_key4(480.0F, target.x, target.y, target.z),
        s_key4(1260.0F, target.x, target.y, target.z),
        s_key4(1800.0F, target.x, target.y, target.z),
        s_key4(
          1860.0F,
          target.x + scatter.x * 0.18F,
          0.05F,
          target.z + scatter.z * 0.18F,
        ),
        s_key4(
          1920.0F,
          target.x + scatter.x * 1.25F,
          0.38F,
          target.z + scatter.z * 1.25F,
        ),
        s_key4(
          1980.0F,
          target.x + scatter.x * 2.60F,
          1.15F,
          target.z + scatter.z * 2.60F,
        ),
        s_key4(
          Float::from_int(RAIN_LOOP),
          target.x + scatter.x * 2.60F,
          1.15F,
          target.z + scatter.z * 2.60F,
        ),
      ],
    )
    s_track_keys(
      state,
      track + 1,
      rig.root,
      "rotation",
      "loop",
      "linear",
      RAIN_LOOP,
      [
        s_key4(0.0F, 0.0F, yaw, 0.0F),
        s_key4(480.0F, 0.0F, yaw, 0.0F),
        s_key4(1800.0F, 0.0F, yaw, 0.0F),
        s_key4(1920.0F, 0.35F, yaw + side * 1.1F, side * 0.25F),
        s_key4(1980.0F, 0.85F, yaw + side * 2.2F, side * 0.55F),
        s_key4(
          Float::from_int(RAIN_LOOP),
          0.85F,
          yaw + side * 2.2F,
          side * 0.55F,
        ),
      ],
      angles=true,
    )
    s_track_keys(
      state,
      track + 2,
      rig.root,
      "scale",
      "loop",
      "linear",
      RAIN_LOOP,
      [
        s_key4(0.0F, 0.001F, 0.001F, 0.001F),
        s_key4(360.0F, 0.001F, 0.001F, 0.001F),
        s_key4(480.0F, scale, scale, scale),
        s_key4(1800.0F, scale, scale, scale),
        s_key4(1860.0F, scale * 1.06F, scale * 1.06F, scale * 1.06F),
        s_key4(1920.0F, scale * 0.90F, scale * 0.90F, scale * 0.90F),
        s_key4(1980.0F, 0.001F, 0.001F, 0.001F),
        s_key4(Float::from_int(RAIN_LOOP), 0.001F, 0.001F, 0.001F),
      ],
    )
    s_track_keys(
      state,
      track + 3,
      rig.mesh,
      "opacity",
      "loop",
      "linear",
      RAIN_LOOP,
      [
        s_key4(0.0F, 0.0F, 0.0F, 0.0F),
        s_key4(360.0F, 0.0F, 0.0F, 0.0F),
        s_key4(480.0F, 0.96F, 0.0F, 0.0F),
        s_key4(1800.0F, 0.96F, 0.0F, 0.0F),
        s_key4(1860.0F, 0.72F, 0.0F, 0.0F),
        s_key4(1920.0F, 0.34F, 0.0F, 0.0F),
        s_key4(1980.0F, 0.0F, 0.0F, 0.0F),
        s_key4(Float::from_int(RAIN_LOOP), 0.0F, 0.0F, 0.0F),
      ],
    )
    s_track_keys(
      state,
      track + 4,
      rig.chest,
      "rotation",
      "loop",
      "linear",
      RAIN_LOOP,
      rain_shadow_body_keys(index, false),
      angles=true,
    )
    s_track_keys(
      state,
      track + 5,
      rig.head,
      "rotation",
      "loop",
      "linear",
      RAIN_LOOP,
      rain_shadow_body_keys(index, true),
      angles=true,
    )
    s_track_keys(
      state,
      track + 6,
      rig.arm_l,
      "rotation",
      "loop",
      "linear",
      RAIN_LOOP,
      rain_shadow_limb_keys(index, 0),
      angles=true,
    )
    s_track_keys(
      state,
      track + 7,
      rig.arm_r,
      "rotation",
      "loop",
      "linear",
      RAIN_LOOP,
      rain_shadow_limb_keys(index, 1),
      angles=true,
    )
    s_track_keys(
      state,
      track + 8,
      rig.leg_l,
      "rotation",
      "loop",
      "linear",
      RAIN_LOOP,
      rain_shadow_limb_keys(index, 4),
      angles=true,
    )
    s_track_keys(
      state,
      track + 9,
      rig.leg_r,
      "rotation",
      "loop",
      "linear",
      RAIN_LOOP,
      rain_shadow_limb_keys(index, 5),
      angles=true,
    )
  }
}
