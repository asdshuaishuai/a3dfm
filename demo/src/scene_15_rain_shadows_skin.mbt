///|
// The shadow assassins' atlas: one mesh in twenty copies, each on its own
// bones, all reading the same three materials — a dark blue-grey cloth with a
// twill weave for the torso, the cloak, the collar, the hood, the mask and the
// limbs' sleeves; a grey-brown leather with a grain for the belt, the straps,
// the hands and the boots; and a pale steel, brushed and scratched, for the
// plates, the ridge, the rim, the visor, the guard, the shoulders, the bracers,
// the knees and the shin guards. The vertex colours stay and read white, so the
// entity's own colour tints each assassin as before
const RAIN_SH_SK_CLOTH : Int32 = 0

///|
const RAIN_SH_SK_LEATHER : Int32 = 1

///|
const RAIN_SH_SK_STEEL : Int32 = 2

///|
const RAIN_SH_SK_REGIONS : Int32 = 3

///|
// rectangle in the atlas in pixels, y from the bottom: x, y, width, height
fn rain_shadow_skin_rect(region : Int32) -> (Int32, Int32, Int32, Int32) {
  if region == RAIN_SH_SK_CLOTH {
    (0, 0, 256, 256)
  } else if region == RAIN_SH_SK_LEATHER {
    (256, 0, 128, 256)
  } else {
    (384, 0, 128, 256)
  }
}

///|
// how much world the rectangle's a and b axes span, and how far relief 1 lifts
fn rain_shadow_skin_metric(region : Int32) -> (Float, Float, Float) {
  if region == RAIN_SH_SK_CLOTH {
    (0.6F, 0.9F, 0.002F)
  } else if region == RAIN_SH_SK_LEATHER {
    (0.25F, 0.5F, 0.0015F)
  } else {
    (0.3F, 0.5F, 0.0008F)
  }
}

///|
// a share of a rectangle's axis, wrapped where a part's uv counts past its end
fn rain_shadow_wrap(share : Float) -> Float {
  let whole = share.to_int()
  let rest = share - Float::from_int(whole)
  if rest < 0.0F {
    rest + 1.0F
  } else {
    rest
  }
}

///|
fn rain_shadow_uv(
  plan : SkinPlan,
  region : Int32,
  a : Float,
  b : Float,
) -> (Float, Float) {
  skin_uv(plan, region, rain_shadow_wrap(a), rain_shadow_wrap(b))
}

///|
fn rain_shadow_uv_hose(
  plan : SkinPlan,
  region : Int32,
  count : Int32,
  sides : Int32,
) -> (Int32, Int32) -> (Float, Float) {
  let plain = rain_props_hose_uv(count, sides)
  fn(i : Int32, j : Int32) {
    let (a, b) = plain(i, j)
    rain_shadow_uv(plan, region, a, b)
  }
}

///|
fn rain_shadow_uv_ball(
  plan : SkinPlan,
  region : Int32,
  segments : Int32,
  rings : Int32,
) -> (Int32, Int32) -> (Float, Float) {
  let plain = rain_props_ball_uv(segments, rings)
  fn(i : Int32, j : Int32) {
    let (a, b) = plain(i, j)
    rain_shadow_uv(plan, region, a, b)
  }
}

///|
fn rain_shadow_skin_colour(region : Int32, a : Float, b : Float) -> Int32 {
  if region == RAIN_SH_SK_CLOTH {
    let warp = s_sin(226.1947F * a)
    let weft = s_sin(452.3893F * b)
    let twill = s_sin(188.4956F * (a + b * 0.5F))
    let wear = s_value_noise(a, b, 8, 701) - 0.5F
    skin_shade(
      0x6E798B,
      0.97F + 0.05F * wear + 0.022F * warp + 0.014F * weft + 0.012F * twill,
    )
  } else if region == RAIN_SH_SK_LEATHER {
    let grain = s_value_noise(a * 40.0F, b * 40.0F, 8, 703) - 0.5F
    let crease = s_value_noise(a * 6.0F, b * 14.0F, 8, 705) - 0.5F
    skin_shade(0x887C76, 1.0F + 0.08F * grain - 0.07F * s_abs(crease))
  } else {
    let brushed = s_value_noise(a * 90.0F, b * 5.0F, 8, 707) - 0.5F
    let scratch = s_sstep(
      0.93F,
      0.99F,
      s_abs(s_sin(150.7964F * (a + b * 0.18F))),
    )
    let edge = s_sstep(0.92F, 1.0F, s_abs(a - 0.5F) * 2.0F)
    s_mix_colour(
      skin_shade(0xB8C3D4, 0.96F + 0.07F * brushed + 0.08F * scratch),
      0xE2E8F2,
      edge * 0.5F,
    )
  }
}

///|
fn rain_shadow_skin_relief(region : Int32, a : Float, b : Float) -> Float {
  if region == RAIN_SH_SK_CLOTH {
    let warp = s_sin(226.1947F * a)
    let weft = s_sin(452.3893F * b)
    0.5F +
    0.04F * warp +
    0.03F * weft +
    0.03F * (s_value_noise(a, b, 8, 711) - 0.5F)
  } else if region == RAIN_SH_SK_LEATHER {
    0.5F + 0.1F * (s_value_noise(a * 40.0F, b * 40.0F, 8, 703) - 0.5F)
  } else {
    0.5F + 0.03F * (s_value_noise(a * 90.0F, b * 5.0F, 8, 707) - 0.5F)
  }
}

///|
fn rain_shadow_skin_rough(region : Int32, a : Float, b : Float) -> Float {
  ignore(b)
  if region == RAIN_SH_SK_CLOTH {
    0.9F
  } else if region == RAIN_SH_SK_LEATHER {
    0.62F
  } else {
    0.3F - 0.1F * s_sstep(0.92F, 1.0F, s_abs(a - 0.5F) * 2.0F)
  }
}

///|
fn rain_shadow_skin_plan() -> SkinPlan {
  let rects : Array[(Int32, Int32, Int32, Int32)] = []
  let metrics : Array[(Float, Float, Float)] = []
  for region in 0..<RAIN_SH_SK_REGIONS {
    rects.push(rain_shadow_skin_rect(region))
    metrics.push(rain_shadow_skin_metric(region))
  }
  SkinPlan::{
    width: 512,
    height: 512,
    inset: 3.0F,
    rects,
    metrics,
    colour: rain_shadow_skin_colour,
    relief: rain_shadow_skin_relief,
    rough: rain_shadow_skin_rough,
  }
}

///|
// the maps on their own, for the tests and for looking at them
#export_name("shadow_skin_debug")
pub fn shadow_skin_debug(kind : Int32) -> JsValue {
  let plan = rain_shadow_skin_plan()
  if kind == 0 {
    to_js(skin_albedo(plan))
  } else if kind == 1 {
    to_js(skin_normal(plan))
  } else {
    to_js(skin_roughness(plan))
  }
}
