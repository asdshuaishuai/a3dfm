///|
// Chapter 14: Níðhöggr and the world tree, after the Norse telling. The ash
// stands on an island over the three wells its roots run to: Hvergelmir, the
// seething one, where the dragon gnaws the root that reaches it; Urðarbrunnr,
// where the three Norns sprinkle the tree with its water; and, out in the mist,
// Mímisbrunnr. The eagle sits in the highest branches with the hawk Veðrfölnir
// between its eyes, and Ratatoskr the squirrel runs up and down the trunk
// between the eagle and the dragon

priv struct YggMaps {
  colour : Int32
  normal : Int32
  rough : Int32
  height : Int32
}

///|
const YGG_WELL_X : Float = 1.3F

///|
const YGG_WELL_Z : Float = 9.2F

///|
const YGG_URD_X : Float = -9.6F

///|
const YGG_URD_Z : Float = 3.0F

///|
const YGG_SEA : Float = -0.35F

///|
// where the root that runs to Hvergelmir leaves the rim of the well (the
// ground there is the crest the arch is measured from), how far over the crest
// it arcs, and where on it the dragon's teeth meet it
const YGG_ARCH_X : Float = 1.1F

///|
const YGG_ARCH_Z : Float = 6.0F

///|
const YGG_ARCH_RISE : Float = 2.4F

///|
const YGG_GNAW_SHARE : Float = 0.8F

///|
const YGG_LOOP : Int32 = 1440

///|
// the ground's shape: an island with the ash on a mound at its centre, the
// seething well sunk in front of the root that reaches it, the Norns' basin
// under the root that runs west, and cliffs down to the sea
fn ygg_height(x : Float, z : Float) -> Float {
  let reach = (x * x + z * z).sqrt()
  let wide = o_fbm((x + 16.0F) / 32.0F, (z + 16.0F) / 32.0F, 5.0F, 3.0F, 4)
  let detail = o_fbm((x + 16.0F) / 32.0F, (z + 16.0F) / 32.0F, 26.0F, 13.0F, 3)
  let shore = s_smooth((reach - 10.2F) / 2.6F)
  let ground = 0.9F + wide * 1.3F + (detail - 0.5F) * 0.5F - shore * 3.6F
  let mound = 0.7F * (1.0F - s_smooth(reach / 5.6F))
  let to_well = ((x - YGG_WELL_X) * (x - YGG_WELL_X) +
  (z - YGG_WELL_Z) * (z - YGG_WELL_Z)).sqrt()
  let bowl = -2.4F * (1.0F - s_smooth(to_well / 3.0F)) +
    0.6F *
    s_smooth((to_well - 2.4F) / 0.5F) *
    (1.0F - s_smooth((to_well - 3.0F) / 1.4F))
  let to_urd = ((x - YGG_URD_X) * (x - YGG_URD_X) +
  (z - YGG_URD_Z) * (z - YGG_URD_Z)).sqrt()
  let basin = -1.2F * (1.0F - s_smooth(to_urd / 1.9F))
  ground + mound + bowl + basin
}

///|
// the distance of a point from the well and from the Norns' basin
fn ygg_trunk_radius(height : Float) -> Float {
  let share = city_max(city_min(height / 19.0F, 1.0F), 0.0F)
  2.7F * o_pow(1.0F - share, 0.62F) + 0.3F
}

///|
// bark: long plates over narrow furrows. A jittered lattice gives the plates,
// twenty-four round the tile and three along it, about three times as long as
// they are wide on the bole, with flattish tops and short shoulders; fibres run
// along them, and every plate is pushed out by its own share, so no two catch
// the light alike. The tile's fine detail is laid on when its maps are made
fn ygg_bark_relief(u : Float, v : Float) -> Float {
  let (heart, rim, own) = o_plate(u, v, 24, 3, 3.0F)
  let plate = s_smooth(rim / 0.1F)
  let crown = city_max(1.0F - heart * 0.85F, 0.0F)
  let fibre = o_fbm(u * 3.0F, v * 0.4F, 24.0F, 11.0F, 2)
  let sway = o_fbm(u, v, 6.0F, 5.0F, 3)
  plate * (0.34F + 0.3F * crown + 0.2F * own + 0.16F * sway) +
  (fibre - 0.5F) * 0.18F +
  (1.0F - plate) * 0.12F
}

///|
fn ygg_bark_detail(u : Float, v : Float) -> Float {
  (o_fbm(u, v, 96.0F, 17.0F, 2) - 0.5F) * 0.12F
}

///|
// ash bark: dark grey-brown plates, each a shade of its own, darker where the
// fissures shut out the sky, moss in what is shut in, the ridges rubbed pale
// and lichen on their tops. Dark on purpose: under a moon it is the light
// that separates the plates, not the colour
fn ygg_bark_shade(
  u : Float,
  v : Float,
  h : Float,
  sky : Float,
  bend : Float,
  _across : Float,
  _upward : Float,
) -> (Int32, Int32, Int32, Int32) {
  let tone = city_max(city_min(h, 1.0F), 0.0F)
  let (_, _, own) = o_plate(u, v, 24, 3, 3.0F)
  let shut = 1.0F - sky
  let moss = o_fbm(u, v, 7.0F, 23.0F, 2)
  let lichen = o_noise(u, v, 11, 31)
  let speck = o_noise(u, v, 96, 19) - 0.5F
  let green = city_min(city_max(moss - 0.42F, 0.0F) * 3.4F * shut, 1.0F)
  let wear = city_min(city_max(0.0F - bend, 0.0F) * 2.0F, 1.0F) * tone
  let pale = city_min(city_max(lichen - 0.8F, 0.0F) * 3.0F * tone, 1.0F)
  let base = 19.0F + tone * 30.0F + own * 15.0F
  let mut r = (base + speck * 14.0F + 3.0F) * (1.0F - 0.5F * shut * shut)
  let mut g = (base + speck * 14.0F + 1.0F) * (1.0F - 0.45F * shut * shut)
  let mut b = (base + speck * 12.0F + 4.0F) * (1.0F - 0.5F * shut * shut)
  r = r + (40.0F - r) * green
  g = g + (62.0F - g) * green
  b = b + (36.0F - b) * green
  r = r + (108.0F - r) * pale
  g = g + (112.0F - g) * pale
  b = b + (100.0F - b) * pale
  r = r + (96.0F - r) * wear * 0.45F
  g = g + (96.0F - g) * wear * 0.45F
  b = b + (92.0F - b) * wear * 0.45F
  (o_byte(r / 255.0F), o_byte(g / 255.0F), o_byte(b / 255.0F), 255)
}

///|
// a ridge is dry and rubbed smooth, a fissure damp and dull
fn ygg_bark_dry(
  _u : Float,
  _v : Float,
  h : Float,
  sky : Float,
  bend : Float,
  _across : Float,
  _upward : Float,
) -> Float {
  let tone = city_max(city_min(h, 1.0F), 0.0F)
  let wear = city_min(city_max(0.0F - bend, 0.0F) * 2.0F, 1.0F)
  city_max(
    0.7F + (1.0F - tone) * 0.22F + (1.0F - sky) * 0.1F - wear * 0.16F,
    0.5F,
  )
}

///|
// stone: swells bent out of true, bedded in bands, cracked where plates part
fn ygg_rock_relief(u : Float, v : Float) -> Float {
  let warp = o_fbm(u, v, 4.0F, 41.0F, 3)
  let broad = o_fbm(
    u + (warp - 0.5F) * 0.25F,
    v + (warp - 0.5F) * 0.25F,
    4.0F,
    43.0F,
    4,
  )
  let bed = 0.5F + 0.5F * s_sin(3.1415927F * (v * 14.0F + (warp - 0.5F) * 6.0F))
  let (_, rim, _) = o_plate(u, v, 6, 6, 53.0F)
  let crack = s_smooth(rim / 0.12F)
  broad * 0.66F + bed * 0.2F + crack * 0.07F
}

///|
fn ygg_rock_detail(u : Float, v : Float) -> Float {
  (o_fbm(u, v, 80.0F, 59.0F, 2) - 0.5F) * 0.14F
}

///|
// a face flat enough to hold dust or frost, read off how little it slopes
fn ygg_lying(across : Float, upward : Float) -> Float {
  s_smooth((3.0F - o_abs(across) - o_abs(upward)) / 2.5F)
}

///|
// wet basalt: dark blue-grey, darker in the pits, moss in what is shut in,
// and a little pale dust wherever a face lies flat
fn ygg_rock_shade(
  u : Float,
  v : Float,
  h : Float,
  sky : Float,
  _bend : Float,
  across : Float,
  upward : Float,
) -> (Int32, Int32, Int32, Int32) {
  let tone = city_max(city_min(h, 1.1F), 0.0F) / 1.1F
  let shut = 1.0F - sky
  let moss = o_fbm(u, v, 6.0F, 67.0F, 2)
  let speck = o_noise(u, v, 80, 71) - 0.5F
  let green = city_min(
    city_max(moss - 0.5F, 0.0F) * 2.4F * (1.0F - tone) * (0.4F + 0.6F * shut),
    1.0F,
  )
  let pit = city_min(shut * shut * 1.3F, 1.0F)
  let dust = ygg_lying(across, upward) *
    (0.35F + 0.65F * tone) *
    city_min(city_max(0.5F - shut, 0.0F) * 2.5F, 1.0F)
  let mut r = (25.0F + tone * 34.0F + speck * 14.0F) * (1.0F - 0.55F * pit)
  let mut g = (28.0F + tone * 37.0F + speck * 14.0F) * (1.0F - 0.5F * pit)
  let mut b = (34.0F + tone * 42.0F + speck * 15.0F) * (1.0F - 0.5F * pit)
  r = r + (44.0F - r) * green
  g = g + (70.0F - g) * green
  b = b + (48.0F - b) * green
  // dark on purpose: under the moon a wet stone is told by what it reflects,
  // and a pale one reads as snow
  r = r + (98.0F - r) * dust * 0.45F
  g = g + (104.0F - g) * dust * 0.45F
  b = b + (116.0F - b) * dust * 0.45F
  (o_byte(r / 255.0F), o_byte(g / 255.0F), o_byte(b / 255.0F), 255)
}

///|
// wet, so dull where water stands in the pits and on steep faces, and dry
// where dust lies
fn ygg_rock_dry(
  _u : Float,
  _v : Float,
  _h : Float,
  sky : Float,
  _bend : Float,
  across : Float,
  upward : Float,
) -> Float {
  city_max(
    city_min(
      0.66F + ygg_lying(across, upward) * 0.2F - (1.0F - sky) * 0.2F,
      0.95F,
    ),
    0.4F,
  )
}

///|
// The maps of a surface, cut from one relief: what it shows, how it faces and
// how wet it is. The relief is read coarse, then carried to twice the side
// with a fine detail laid on, so one map holds both scales of a surface; and
// what a texel shows follows from how much sky it sees and whether it is a
// ridge or a pit. The relief itself is the geometry's: the skin is pushed out
// by it, so there is no map of height
fn ygg_maps(
  state : AppState,
  name : String,
  relief : (Float, Float) -> Float,
  detail : (Float, Float) -> Float,
  strength : Float,
  shade : (Float, Float, Float, Float, Float, Float, Float) -> (
    Int32,
    Int32,
    Int32,
    Int32,
  ),
  dry : (Float, Float, Float, Float, Float, Float, Float) -> Float,
) -> YggMaps {
  let known = js_get(to_js(state.texture_cache), "\{name}-colour")
  let coarse = if js_is_undefined(known) || js_is_null(known) {
    o_relief(512, relief)
  } else {
    []
  }
  let field = if coarse.length() > 0 {
    o_refined(coarse, 512, detail)
  } else {
    []
  }
  let wrap = @core.TEXTURE_WRAP_REPEAT
  let grey = fn(
    _u : Float,
    _v : Float,
    h : Float,
    sky : Float,
    bend : Float,
    across : Float,
    upward : Float,
  ) {
    let level = o_byte(
      city_max(city_min(dry(_u, _v, h, sky, bend, across, upward), 1.0F), 0.0F),
    )
    (level, level, level, 255)
  }
  YggMaps::{
    colour: s_upload_bytes_cached(state, "\{name}-colour", 1024, 1024, wrap, fn() {
      o_layered(field, shade)
    }),
    normal: s_upload_bytes_cached(state, "\{name}-normal", 1024, 1024, wrap, fn() {
      o_normals(field, strength)
    }),
    rough: s_upload_bytes_cached(state, "\{name}-rough", 512, 512, wrap, fn() {
      o_layered(coarse, grey)
    }),
    height: 0,
  }
}

///|
// dress an entity in a surface's maps
fn ygg_wear(
  state : AppState,
  id : Int32,
  maps : YggMaps,
  metallic : Float,
  clearcoat~ : Float = 0.0F,
) -> Unit {
  s_mat(state, id, metallic, 1.0F, clearcoat~)
  engine_do(state, "texture", [to_js(id), to_js(maps.colour)])
  engine_do(state, "normalTexture", [to_js(id), to_js(maps.normal)])
  engine_do(state, "roughnessTexture", [to_js(id), to_js(maps.rough)])
}

///|
// What a shape keeps from the sky is read back into its colour: the engine
// bakes how much of a hemisphere each of its vertices sees, and one that sees
// little is darker by `shut`, as dirt and damp gather where a surface folds in
fn ygg_cavity(
  state : AppState,
  id : Int32,
  mesh : FolkMesh,
  shut : Float,
) -> Unit {
  let cfg = js_object_new()
  js_set(cfg, "ao", to_js(true))
  js_set(cfg, "rays", to_js(6))
  js_set(cfg, "seed", to_js(5))
  engine_do(state, "bakeMesh", [to_js(id), to_js(cfg)])
  let baked = call_engine(state, "meshBake", [to_js(id)])
  let seen = js_numbers(js_get(baked, "ao"))
  if seen.length() == 0 || seen.length() * 3 != mesh.colours.length() {
    return
  }
  for index in 0..<seen.length() {
    let dim = 1.0F - shut * (1.0F - city_max(city_min(seen[index], 1.0F), 0.0F))
    for channel in 0..<3 {
      mesh.colours[index * 3 + channel] = mesh.colours[index * 3 + channel] *
        dim
    }
  }
  engine_do(state, "vertexColours", [
    to_js(id),
    to_js(
      js_array_from(
        mesh.colours.map(fn(value : Float) -> JsValue { to_js(value) }),
      ),
    ),
  ])
}

///|
// one leaflet of a compound leaf: where it points from its foot, how long it
// is, and its shade. -1 where the leaflet is not
fn ygg_leaflet(
  dx : Float,
  dy : Float,
  toward_x : Float,
  toward_y : Float,
  length : Float,
  shade : Float,
) -> Int32 {
  let along = dx * toward_x + dy * toward_y
  let across = dx * (0.0F - toward_y) + dy * toward_x
  if along > 0.0F && along < length {
    let share = along / length
    let tooth = o_abs(s_sin(share * 3.1415927F * 8.0F))
    let half = 0.1F *
      o_pow(s_sin(share * 3.1415927F), 0.75F) *
      (1.0F - 0.22F * tooth)
    if o_abs(across) < half {
      // dark at the foot and along the edge, palest just off the rib, mottled,
      // with the side veins leaving the rib at a slant
      let edge = city_min((half - o_abs(across)) / 0.035F, 1.0F)
      let mottle = o_noise(dx + 0.5F, dy, 64, 77)
      let vein = o_abs(s_sin((along - o_abs(across) * 1.4F) * 150.0F))
      let lit = (0.7F + 0.3F * share) *
        (0.82F + 0.36F * mottle) *
        (0.6F + 0.4F * s_smooth(edge))
      let rib = city_min(city_max(0.5F - vein * 9.0F, 0.0F) * 2.0F, 1.0F)
      let r = (30.0F + shade * 16.0F) * lit + rib * 10.0F
      let g = (56.0F + shade * 20.0F) * lit + rib * 14.0F
      let b = (40.0F + shade * 12.0F) * lit + rib * 8.0F
      if o_abs(across) < 0.004F {
        return o_rgb(r / 255.0F + 0.1F, g / 255.0F + 0.11F, b / 255.0F + 0.05F)
      }
      return o_rgb(r / 255.0F, g / 255.0F, b / 255.0F)
    }
  }
  -1
}

///|
// a card of ash leaves: nine leaflets up a rib, the lowest pair the shortest,
// each serrated, and one at the top. The first row is the foot of the leaf
fn ygg_leaf_card() -> JsUint8Array {
  o_pixels(256, fn(u : Float, v : Float) -> (Int32, Int32, Int32, Int32) {
    let dx = u - 0.5F
    let dy = v - 0.06F
    let mut colour = -1
    if o_abs(dx) < 0.0045F * (1.0F - v * 0.6F) && dy > 0.0F && dy < 0.9F {
      colour = 0x5C7440
    }
    for pair in 0..<5 {
      let foot = 0.14F + Float::from_int(pair) * 0.13F
      let length = 0.36F * (1.0F - o_abs(Float::from_int(pair) - 2.0F) * 0.1F)
      let sweep = 0.95F - Float::from_int(pair) * 0.11F
      let shade = city_hash(Float::from_int(pair), 1.0F, 3.0F)
      for sign in [1.0F, -1.0F] {
        let found = ygg_leaflet(
          dx,
          dy - foot,
          s_sin(sweep) * sign,
          s_cos(sweep),
          length,
          shade,
        )
        if found >= 0 {
          colour = found
        }
      }
    }
    let top = ygg_leaflet(dx, dy - 0.78F, 0.0F, 1.0F, 0.2F, 0.6F)
    if top >= 0 {
      colour = top
    }
    if colour < 0 {
      (0, 0, 0, 0)
    } else {
      ((colour >> 16) & 255, (colour >> 8) & 255, colour & 255, 255)
    }
  })
}

///|
fn ygg_leaf_tint(index : Int32) -> Int32 {
  let share = Float::from_int(index)
  let v = 0.6F + 0.4F * city_hash(share, 1.0F, 1.0F)
  let warm = city_hash(share, 2.0F, 1.0F)
  // one leaf in six has turned: the ash's yellow
  if warm > 0.84F {
    return o_rgb(v * 1.3F, v * 1.02F, v * 0.5F)
  }
  o_rgb(v * (0.8F + 0.22F * warm), v * (0.96F + 0.04F * warm), v * 0.86F)
}

///|
// a tuft of grass: eleven blades from one foot, each leaning its own way, pale
// at the tip. The first row is the foot
fn ygg_grass_card() -> JsUint8Array {
  o_pixels(128, fn(u : Float, v : Float) -> (Int32, Int32, Int32, Int32) {
    let dx = u - 0.5F
    let dy = v - 0.02F
    let mut colour = -1
    for blade in 0..<11 {
      let share = Float::from_int(blade)
      let lean = (city_hash(share, 1.0F, 5.0F) - 0.5F) * 1.5F
      let length = 0.62F + city_hash(share, 2.0F, 5.0F) * 0.34F
      let tone = city_hash(share, 3.0F, 5.0F)
      if dy > 0.0F && dy < length {
        let along = dy / length
        let centre = lean * along * along
        let half = 0.022F * (1.0F - along) + 0.0015F
        if o_abs(dx - centre) < half {
          colour = o_rgb(
            (26.0F + along * 54.0F) * (0.8F + tone * 0.4F) / 255.0F,
            (48.0F + along * 70.0F) * (0.8F + tone * 0.4F) / 255.0F,
            (36.0F + along * 34.0F) * (0.8F + tone * 0.4F) / 255.0F,
          )
        }
      }
    }
    if colour < 0 {
      (0, 0, 0, 0)
    } else {
      ((colour >> 16) & 255, (colour >> 8) & 255, colour & 255, 255)
    }
  })
}

///|
fn ygg_grass_tint(index : Int32) -> Int32 {
  let v = 0.55F + 0.45F * city_hash(Float::from_int(index), 1.0F, 1.0F)
  o_rgb(v * 0.84F, v, v * 0.74F)
}

///|
// a hanging vine: a stem down the middle with a leaf on either side at every
// joint. The first row is its top
fn ygg_vine_card() -> JsUint8Array {
  o_pixels(128, fn(u : Float, v : Float) -> (Int32, Int32, Int32, Int32) {
    let dx = u - 0.5F
    let sway = 0.06F * s_sin(v * 9.0F)
    let mut colour = -1
    if o_abs(dx - sway) < 0.009F && v < 0.97F {
      colour = 0x4E4A32
    }
    for joint in 0..<14 {
      let foot = 0.06F + Float::from_int(joint) * 0.064F
      let side = if joint % 2 == 0 { 1.0F } else { -1.0F }
      let centre = 0.06F * s_sin(foot * 9.0F) + side * 0.038F
      let wide = (dx - centre) / 0.038F
      let high = (v - foot) / 0.027F
      if wide * wide + high * high < 1.0F {
        let tone = 0.8F + city_hash(Float::from_int(joint), 1.0F, 9.0F) * 0.4F
        colour = o_rgb(
          44.0F * tone / 255.0F,
          84.0F * tone / 255.0F,
          46.0F * tone / 255.0F,
        )
      }
    }
    if colour < 0 {
      (0, 0, 0, 0)
    } else {
      ((colour >> 16) & 255, (colour >> 8) & 255, colour & 255, 255)
    }
  })
}

///|
// foam: long streaks crossed by lace, nothing where the water is bare
fn ygg_foam_card() -> JsUint8Array {
  o_pixels(256, fn(u : Float, v : Float) -> (Int32, Int32, Int32, Int32) {
    let streak = o_fbm(u, v * 0.25F, 8.0F, 83.0F, 3)
    let lace = o_fbm(u, v, 20.0F, 89.0F, 3)
    let level = s_smooth((streak * 0.6F + lace * 0.4F - 0.6F) / 0.16F)
    (196, 212, 220, o_byte(level * 0.85F))
  })
}

///|
// the northern lights: broad curtains with dark gaps between them, each with
// a thin bright green foot, rays inside a curtain that thin out with height
// and turn violet. Seen from the island the band is minified many times
// over, so the curtains carry the picture and the rays are its grain: a card
// of rays alone averaged into one pale band with an edge
fn ygg_aurora_card() -> JsUint8Array {
  o_pixels(256, fn(u : Float, v : Float) -> (Int32, Int32, Int32, Int32) {
    let curtain = o_fbm(u, 0.3F, 5.0F, 97.0F, 2)
    let gate = s_smooth((curtain - 0.42F) / 0.22F)
    let foot = 0.05F + 0.1F * o_noise(u, 0.3F, 7, 99)
    let above = v - foot
    let ray = o_fbm(u, above * 0.25F, 48.0F, 101.0F, 2)
    let fine = o_noise(u, above * 0.12F, 96, 103)
    let shape = if above < 0.0F {
      0.0F
    } else {
      let rise = s_smooth(above / 0.02F)
      let fade = 1.0F - s_smooth((above - 0.06F) / 0.62F)
      rise * fade * (0.25F + 0.75F * ray) * (0.7F + 0.3F * fine)
    }
    let glow = city_min(gate * shape, 0.85F)
    let climb = s_smooth(above / 0.5F)
    (
      o_byte(glow * (0.25F + 0.35F * climb)),
      o_byte(glow * (0.95F - 0.6F * climb)),
      o_byte(glow * (0.6F + 0.3F * climb)),
      o_byte(glow * 0.75F),
    )
  })
}

///|
// the ground is dark and wet near the water, greener with moss on its heights
fn ygg_ground_colour(x : Float, z : Float, y : Float) -> Int32 {
  let moss = o_fbm((x + 16.0F) / 32.0F, (z + 16.0F) / 32.0F, 14.0F, 61.0F, 3)
  let wet = s_smooth((YGG_SEA + 0.9F - y) / 0.9F)
  let green = city_max(moss - 0.46F, 0.0F) * 1.8F * (1.0F - wet)
  let tone = 0.66F - wet * 0.3F
  o_rgb(
    tone * (1.0F - green * 0.55F),
    tone * (1.0F - green * 0.15F),
    tone * (1.0F - green * 0.6F),
  )
}

///|
fn ygg_ground(state : AppState, rock : YggMaps) -> Int32 {
  let mesh = folk_mesh_new()
  let cells = 160
  for row in 0..<=cells {
    let z = -16.0F + 32.0F * Float::from_int(row) / Float::from_int(cells)
    for column in 0..<=cells {
      let x = -16.0F + 32.0F * Float::from_int(column) / Float::from_int(cells)
      let y = ygg_height(x, z)
      let step = 0.08F
      o_vertex(
        mesh,
        s_v(x, y, z),
        o_norm(
          s_v(
            0.0F -
            (ygg_height(x + step, z) - ygg_height(x - step, z)) / (2.0F * step),
            1.0F,
            0.0F -
            (ygg_height(x, z + step) - ygg_height(x, z - step)) / (2.0F * step),
          ),
        ),
        ygg_ground_colour(x, z, y),
        0,
        0,
        0.0F,
        x / 6.5F,
        z / 6.5F,
      )
    }
  }
  folk_grid(mesh, cells, cells)
  let id = s_spawn_mesh(
    state,
    folk_mesh_id(state, "ygg-ground", mesh),
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0xFFFFFF,
    label="ground",
  )
  ygg_wear(state, id, rock, 0.0F, clearcoat=0.12F)
  // half the dielectric sheen: at the full one the wet ground outshines the
  // stone and the root under the moon, and its speckle is all the eye reads
  engine_do(state, "specular", [to_js(id), to_js(0.5F)])
  id
}

///|
// the sea round the island: one sheet far out to the horizon, its ripples
// carried by a normal map that drifts
fn ygg_sea(state : AppState) -> Int32 {
  let cfg = js_object_new()
  js_set(cfg, "kind", to_js("waterNormal"))
  js_set(cfg, "width", to_js(256))
  js_set(cfg, "height", to_js(256))
  js_set(cfg, "seed", to_js(43))
  js_set(cfg, "tileUnits", to_js(1.9F))
  js_set(cfg, "strength", to_js(0.11F))
  let normal = js_int(
    call_engine(state, "uploadProceduralTexture", [to_js(cfg)]),
    "id",
  )
  // the sheet runs out far beyond where the haze has made it the sky's own
  // colour: one that stops nearer leaves its edge as a line across the horizon
  let mesh = s_upload_mesh_cached(state, "ygg-sea", fn() {
    let half = 600.0F
    let t = half / 1.9F
    let vertices : Array[Float] = [
      -half,
      0.0F,
      -half,
      0.0F,
      1.0F,
      0.0F,
      -t,
      -t,
      half,
      0.0F,
      -half,
      0.0F,
      1.0F,
      0.0F,
      t,
      -t,
      -half,
      0.0F,
      half,
      0.0F,
      1.0F,
      0.0F,
      -t,
      t,
      half,
      0.0F,
      half,
      0.0F,
      1.0F,
      0.0F,
      t,
      t,
    ]
    (vertices, [0, 2, 1, 2, 3, 1])
  })
  let sea = s_spawn_mesh(
    state,
    mesh,
    s_v(0.0F, YGG_SEA, 0.0F),
    Vec3F::one(),
    Vec3F::zero(),
    0x0C2430,
    label="sea",
  )
  s_mat(state, sea, 0.0F, 0.025F, clearcoat=1.0F)
  engine_do(state, "normalTexture", [to_js(sea), to_js(normal)])
  s_track_keys(state, 3, sea, "uvOffset", "loop", "linear", YGG_LOOP, [
    s_key4(0.0F, 0.0F, 0.0F, 0.0F),
    s_key4(Float::from_int(YGG_LOOP), 1.0F, 2.0F, 0.0F),
  ])
  sea
}

///|
// a disc in the XZ plane, its map a planar one that repeats every `tile` units
fn ygg_disc(
  state : AppState,
  key : String,
  radius : Float,
  tile : Float,
) -> Int32 {
  let mesh = folk_mesh_new()
  let rings = 6
  let segments = 36
  for ring in 0..<=rings {
    let reach = radius * Float::from_int(ring) / Float::from_int(rings)
    for segment in 0..<=segments {
      let angle = 6.2831853F *
        Float::from_int(segment) /
        Float::from_int(segments)
      o_vertex(
        mesh,
        s_v(s_cos(angle) * reach, 0.0F, s_sin(angle) * reach),
        s_v(0.0F, 1.0F, 0.0F),
        0xFFFFFF,
        0,
        0,
        0.0F,
        s_cos(angle) * reach / tile,
        s_sin(angle) * reach / tile,
      )
    }
  }
  for ring in 0..<rings {
    for segment in 0..<segments {
      let here = ring * (segments + 1) + segment
      let next = here + segments + 1
      s_triangles(mesh.indices, here, here + 1, next, here + 1, next + 1, next)
    }
  }
  folk_mesh_id(state, key, mesh)
}

///|
// the water of the two wells: both dark under the moon, with a highlight the
// ripples break up (a flat mirror here would give back the analytic sky and
// nothing else, which is a pale disc with an edge: there is no screen-space
// reflection in this chapter), Hvergelmir
// seethes with foam lit like anything else over it and a ripple of its own,
// Urðarbrunnr lies still
fn ygg_wells(state : AppState) -> Unit {
  let cfg = js_object_new()
  js_set(cfg, "kind", to_js("waterNormal"))
  js_set(cfg, "width", to_js(256))
  js_set(cfg, "height", to_js(256))
  js_set(cfg, "seed", to_js(47))
  js_set(cfg, "tileUnits", to_js(0.9F))
  js_set(cfg, "strength", to_js(0.16F))
  let seethe = js_int(
    call_engine(state, "uploadProceduralTexture", [to_js(cfg)]),
    "id",
  )
  let well = s_spawn_mesh(
    state,
    ygg_disc(state, "ygg-well-disc", 1.9F, 1.6F),
    s_v(YGG_WELL_X, YGG_SEA, YGG_WELL_Z),
    Vec3F::one(),
    Vec3F::zero(),
    0x132A31,
    label="hvergelmir",
  )
  s_mat(state, well, 0.0F, 0.14F, clearcoat=0.6F)
  engine_do(state, "normalTexture", [to_js(well), to_js(seethe)])
  s_track_keys(state, 4, well, "uvOffset", "loop", "linear", YGG_LOOP, [
    s_key4(0.0F, 0.0F, 0.0F, 0.0F),
    s_key4(Float::from_int(YGG_LOOP), -2.0F, 1.0F, 0.0F),
  ])
  let foam_id = s_upload_bytes_cached(
    state,
    "ygg-foam",
    256,
    256,
    @core.TEXTURE_WRAP_REPEAT,
    ygg_foam_card,
  )
  let foam = s_spawn_mesh(
    state,
    ygg_disc(state, "ygg-foam-disc", 2.1F, 1.3F),
    s_v(YGG_WELL_X, YGG_SEA + 0.03F, YGG_WELL_Z),
    Vec3F::one(),
    Vec3F::zero(),
    0xFFFFFF,
    label="foam",
  )
  // foam the moon lights, blended like anything else: additive and lit from
  // within it was a lamp in the ground, a pale disc with an edge
  s_mat(state, foam, 0.0F, 0.75F, emissive=0.12F, scatter=0.3F)
  engine_do(state, "texture", [to_js(foam), to_js(foam_id)])
  engine_do(state, "opacity", [to_js(foam), to_js(0.9F)])
  s_track_keys(state, 5, foam, "uvOffset", "loop", "linear", YGG_LOOP, [
    s_key4(0.0F, 0.0F, 0.0F, 0.0F),
    s_key4(Float::from_int(YGG_LOOP), 1.0F, -1.0F, 0.0F),
  ])
  let floor = ygg_height(YGG_URD_X, YGG_URD_Z)
  let urd = s_spawn_mesh(
    state,
    ygg_disc(state, "ygg-urd-disc", 1.15F, 1.6F),
    s_v(YGG_URD_X, floor + 0.42F, YGG_URD_Z),
    Vec3F::one(),
    Vec3F::zero(),
    0x162A31,
    label="urth-well",
  )
  s_mat(state, urd, 0.0F, 0.1F, clearcoat=0.5F)
  engine_do(state, "normalTexture", [to_js(urd), to_js(seethe)])
}

///|
// a hidden orb of unit scale under `parent`, at `at` against it: what a skinned
// mesh or a lamp hangs on
fn ygg_bone(
  state : AppState,
  parent : Int32,
  at : Vec3F,
  label : String,
) -> Int32 {
  let bone = s_spawn(state, "orb", at, Vec3F::one(), Vec3F::zero(), 0, label~)
  if parent > 0 {
    engine_do(state, "parent", [to_js(bone), to_js(parent)])
  }
  engine_do(state, "opacityMode", [to_js(bone), to_js("hidden")])
  bone
}

///|
// a sway on the wind: a small noise turn about a bone's own foot
fn ygg_sway(
  state : AppState,
  track : Int32,
  bone : Int32,
  amplitude : Vec3F,
  frequency : Float,
  seed : Int32,
) -> Unit {
  s_track_noise(
    state,
    track,
    bone,
    "rotation",
    YGG_LOOP,
    Vec3F::zero(),
    amplitude,
    frequency,
    2,
    seed,
    relative=true,
  )
}

///|
fn ygg_bark_trunk(share : Float) -> Int32 {
  let lift = s_smooth(share / 0.4F)
  o_rgb(0.56F + 0.42F * lift, 0.58F + 0.38F * lift, 0.5F + 0.44F * lift)
}

///|
fn ygg_bark_root(share : Float) -> Int32 {
  let lift = s_smooth(share)
  o_rgb(0.5F + 0.2F * lift, 0.55F + 0.17F * lift, 0.44F + 0.2F * lift)
}

///|
const YGG_BOUGH_COLOUR : Int32 = 0xF4F0E6

///|
// the ash's bole: the trunk, eight buttresses round its foot, and the three
// great roots, each lying on the ground it runs over. It is one mesh. The
// points of the root that runs to Hvergelmir come back for the dragon

///|
// the radius of a great root `share` of the way out from the trunk
fn ygg_root_radius(share : Float, bend~ : Float) -> Float {
  (1.03F * o_pow(1.0F - share, 0.9F) + 0.22F) *
  (1.0F + 0.06F * s_sin(share * 21.0F + bend))
}

///|
fn ygg_trunk(state : AppState, bark : YggMaps) -> Array[Vec3F] {
  let mesh = folk_mesh_new()
  ignore(
    o_limb_relief(
      mesh,
      [
        s_v(0.25F, -0.5F, -2.2F),
        s_v(-0.12F, 3.0F, -2.0F),
        s_v(0.15F, 7.0F, -1.9F),
        s_v(-0.18F, 11.0F, -2.1F),
        s_v(0.08F, 14.5F, -2.0F),
        s_v(0.0F, 17.5F, -1.9F),
        s_v(0.0F, 20.0F, -2.0F),
      ],
      110,
      fn(share : Float) -> Float { 2.7F * o_pow(1.0F - share, 0.62F) + 0.3F },
      96,
      2.6F,
      around=4.0F,
      relief=ygg_bark_relief,
      depth=0.05F,
      tint=ygg_bark_trunk,
    ),
  )
  for index in 0..<8 {
    let turn = Float::from_int(index) * 0.7853982F +
      0.39F +
      0.1F * s_sin(Float::from_int(index) * 2.3F)
    let out = s_v(s_cos(turn), 0.0F, s_sin(turn))
    let top = 3.4F + 0.5F * s_cos(Float::from_int(index) * 1.7F)
    let foot = o_add(s_v(0.0F, 0.0F, -2.0F), o_scale(out, 4.9F))
    let knee = o_add(s_v(0.0F, 0.0F, -2.0F), o_scale(out, 3.9F))
    ignore(
      o_limb_relief(
        mesh,
        [
          o_add(s_v(0.0F, top, -2.0F), o_scale(out, 1.3F)),
          o_add(s_v(0.0F, top * 0.42F, -2.0F), o_scale(out, 2.5F)),
          s_v(knee.x, ygg_height(knee.x, knee.z) + 0.3F, knee.z),
          s_v(foot.x, ygg_height(foot.x, foot.z) + 0.05F, foot.z),
        ],
        30,
        fn(share : Float) -> Float { 0.2F + 0.72F * o_pow(share, 1.3F) },
        28,
        2.6F,
        flat=0.5F,
        around=1.0F,
        relief=ygg_bark_relief,
        depth=0.05F,
        tint=ygg_bark_root,
      ),
    )
  }
  let great = [
    [
      (0.6F, -0.6F, 1.25F),
      (0.62F, 1.8F, 1.05F),
      (0.78F, 4.0F, 0.82F),
      (0.95F, 6.0F, 0.66F),
      (1.1F, 7.6F, 0.5F),
      (1.2F, 8.6F, 0.36F),
      (1.3F, 9.4F, 0.2F),
    ],
    [
      (-0.8F, -1.6F, 1.15F),
      (-2.4F, -0.4F, 0.98F),
      (-4.6F, 0.8F, 0.8F),
      (-6.8F, 1.8F, 0.62F),
      (-8.4F, 2.6F, 0.44F),
      (-9.3F, 3.0F, 0.26F),
      (-9.8F, 3.1F, 0.12F),
    ],
    [
      (0.9F, -3.0F, 1.15F),
      (2.0F, -5.2F, 0.98F),
      (3.2F, -7.6F, 0.8F),
      (4.2F, -9.4F, 0.62F),
      (5.0F, -10.6F, 0.44F),
      (5.4F, -11.8F, 0.26F),
      (5.6F, -12.8F, 0.12F),
    ],
  ]
  let mut first : Array[Vec3F] = []
  let bends = [0.0F, 0.9F, 1.9F]
  for index in 0..<3 {
    let run : Array[Vec3F] = []
    for mark in great[index] {
      let (x, z, reach) = mark
      // the root that runs to Hvergelmir climbs off the rim of the well, arcs
      // over its water and dives back in: Níðhöggr rises out of the seething
      // well to gnaw it from below (Gylfaginning 15, Grímnismál 35)
      let crest = ygg_height(YGG_ARCH_X, YGG_ARCH_Z)
      let height = if index == 0 && z > 9.0F {
        YGG_SEA + 0.3F
      } else if index == 0 && z > 7.0F {
        crest + YGG_ARCH_RISE - (z - 7.6F) * 0.3F
      } else {
        ygg_height(x, z) + reach * 0.28F
      }
      run.push(s_v(x, height, z))
    }
    ignore(
      o_limb_relief(
        mesh,
        run,
        44,
        fn(share : Float) -> Float { ygg_root_radius(share, bend=bends[index]) },
        40,
        2.6F,
        flat=0.8F,
        around=1.4F,
        relief=ygg_bark_relief,
        depth=0.05F,
        tint=ygg_bark_root,
      ),
    )
    if index == 0 {
      first = run
    }
    // two rootlets leave it half way out
    let side = if index == 1 { -1.0F } else { 1.0F }
    for split in 0..<2 {
      let share = 0.36F + Float::from_int(split) * 0.2F
      let start = o_spline(run, share)
      let fork = o_add(
        start,
        s_v(
          -1.4F * side,
          0.0F,
          1.5F * side * (1.0F - Float::from_int(split) * 0.4F),
        ),
      )
      ignore(
        o_limb_relief(
          mesh,
          [
            start,
            s_v(
              fork.x * 0.5F + start.x * 0.5F,
              start.y - 0.1F,
              fork.z * 0.5F + start.z * 0.5F,
            ),
            s_v(fork.x, ygg_height(fork.x, fork.z) + 0.04F, fork.z),
          ],
          14,
          fn(t : Float) -> Float { 0.26F * (1.0F - t) + 0.05F },
          18,
          2.6F,
          flat=0.7F,
          relief=ygg_bark_relief,
          depth=0.03F,
          tint=ygg_bark_root,
        ),
      )
    }
  }
  let mesh_id = folk_mesh_id(state, "ygg-trunk", mesh)
  ygg_cavity(state, mesh_id, mesh, 0.6F)
  let id = s_spawn_mesh(
    state,
    mesh_id,
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0xFFFFFF,
    label="yggdrasil",
  )
  ygg_wear(state, id, bark, 0.0F, clearcoat=0.08F)
  first
}

///|
// where the camera ends to look at the eagle on its perch, facing along
// `heading`: the far stop two and a half units out on the bird's right and the
// near one a little round towards its front, so the bird fills a quarter of
// the frame and then more than half; and what both look at. The crown leaves
// the perch and both lines of sight open
fn ygg_eagle_stops(perch : Vec3F, heading : Vec3F) -> (Vec3F, Vec3F, Vec3F) {
  // the bird is `EAG_SIZE` times a sea eagle: its head stands 1.8 over the
  // branch, half a length ahead of it. The far stop reads the whole bird from
  // its right, a little ahead of it and above; the near stop its head and
  // shoulders from the right front, which is the heroic bearing
  let lift = s_v(0.0F, 1.0F, 0.0F)
  let right = o_norm(o_cross(heading, lift))
  let far = o_add(
    o_add(o_add(perch, o_scale(heading, 0.9F)), o_scale(right, 4.4F)),
    o_scale(lift, 2.2F),
  )
  let near = o_add(
    o_add(o_add(perch, o_scale(heading, 2.3F)), o_scale(right, 1.7F)),
    o_scale(lift, 1.9F),
  )
  let look = o_add(o_add(perch, o_scale(heading, 0.55F)), o_scale(lift, 1.6F))
  (far, near, look)
}

///|
// where the squirrel stands before the eagle, a little way back along its
// limb, and the shot of the two of them: the camera out on the bird's right
// and a little toward its tip, the look two thirds of the way on to the bird,
// so the eagle is read in profile with its head turned right round and the
// squirrel faces it from the right of the frame; the nearer stop a fifth again
// nearer. (The first looked at the squirrel alone, and the eagle hung cut in
// two at the frame's edge)

///|
fn ygg_audience(perch : Vec3F, heading : Vec3F) -> (Vec3F, Vec3F, Vec3F, Vec3F) {
  let lift = s_v(0.0F, 1.0F, 0.0F)
  let right = o_norm(o_cross(heading, lift))
  let at = o_add(o_sub(perch, o_scale(heading, 3.86F)), o_scale(lift, 0.2F))
  let look = o_add(o_add(at, o_scale(lift, 0.7F)), o_scale(heading, 1.9F))
  let far = o_add(
    o_add(o_add(at, o_scale(right, 5.6F)), o_scale(heading, 1.1F)),
    o_scale(lift, 1.2F),
  )
  let near = o_add(
    o_add(o_add(at, o_scale(right, 4.7F)), o_scale(heading, 0.9F)),
    o_scale(lift, 1.1F),
  )
  (at, far, near, look)
}

///|
// what the crown's leaves keep clear of: the eagle's perch and air round the
// bird, a unit and a half of it — the bird is `EAG_SIZE` times a sea eagle —
// then a chain of points down each line of sight, from a stop to the head it
// looks at, close enough that no card can hang between two of them
fn ygg_eagle_clear(perch : Vec3F, heading : Vec3F) -> Array[Vec3F] {
  let lift = s_v(0.0F, 1.0F, 0.0F)
  let right = o_norm(o_cross(heading, lift))
  let (far, near, look) = ygg_eagle_stops(perch, heading)
  let keep : Array[Vec3F] = [
    perch,
    o_add(perch, o_scale(heading, 0.6F)),
    o_add(o_add(perch, o_scale(heading, 0.5F)), o_scale(lift, 1.7F)),
    o_add(perch, o_scale(lift, 1.0F)),
    o_add(o_add(perch, o_scale(lift, 1.0F)), o_scale(right, 0.45F)),
    o_sub(o_add(perch, o_scale(lift, 1.0F)), o_scale(right, 0.45F)),
    o_add(o_sub(perch, o_scale(heading, 0.7F)), o_scale(lift, 0.45F)),
  ]
  for stop in [far, near] {
    for step in 0..<12 {
      keep.push(o_lerp(stop, look, Float::from_int(step) / 12.0F))
    }
  }
  // and the shot of the squirrel before the eagle: its line in to the
  // squirrel, on to the bird, and the nearer stop's
  let (_, audience_far, audience_near, audience_look) = ygg_audience(
    perch, heading,
  )
  for stop in [audience_far, audience_near] {
    for step in 0..<12 {
      keep.push(o_lerp(stop, audience_look, Float::from_int(step) / 12.0F))
    }
  }
  let bird = o_add(perch, o_scale(lift, 1.2F))
  for step in 0..<8 {
    keep.push(o_lerp(audience_look, bird, Float::from_int(step) / 8.0F))
  }
  keep
}

///|
// the crown: twelve limbs that leave the trunk in two tiers, each with three that
// leave it and two from each of those, in one mesh that sways on a bone at the
// foot of each limb; their leaves and the vines under them sway with
// them. Where the eagle perches, and the way it looks, come back

///|
// the radius of a limb of the crown `share` of the way out from the trunk
fn ygg_limb_radius(share : Float) -> Float {
  0.56F * o_pow(1.0F - share, 0.85F) + 0.07F
}

///|
// where the eagle perches: the place, the way the limb runs out, the limb
// itself, and the bone the wind turns it on with the track that turns the
// bone. The bone stands at the limb's foot, so what hangs on it is placed
// against the foot
priv struct YggPerch {
  at : Vec3F
  heading : Vec3F
  limb : Array[Vec3F]
  wind : Int32
  sway : Int32
  limbs : Array[Array[Vec3F]]
  winds : Array[Int32]
}

///|
let ygg_turns : Array[Float] = [
  0.35F, 1.7F, 1.25F, 3.5F, 2.2F, 5.0F, 3.1F, 0.9F, 4.0F, 2.7F, 4.9F, 5.75F,
]

///|
// the limbs of the lower tier reach further and climb less
let ygg_lifts : Array[Float] = [
  9.4F, 7.6F, 10.9F, 8.4F, 12.3F, 9.1F, 11.4F, 8.0F, 12.9F, 9.8F, 10.1F, 13.7F,
]

///|
let ygg_reaches : Array[Float] = [
  7.4F, 8.6F, 6.8F, 8.2F, 7.9F, 7.2F, 7.0F, 8.8F, 7.5F, 7.8F, 6.5F, 6.2F,
]

///|
let ygg_climbs : Array[Float] = [
  2.5F, 1.9F, 3.0F, 2.2F, 2.8F, 2.4F, 3.3F, 2.0F, 3.1F, 2.5F, 2.7F, 3.5F,
]

///|
// the twelve limbs of the crown, each four marks from its foot on the bole
// out along its bearing, up and a little over at the tip
fn ygg_limbs() -> Array[Array[Vec3F]] {
  let limbs : Array[Array[Vec3F]] = []
  for index in 0..<12 {
    let turn = ygg_turns[index]
    let out = s_v(s_cos(turn), 0.0F, s_sin(turn))
    let height = ygg_lifts[index]
    let foot = o_add(
      s_v(0.05F, height, -2.0F),
      o_scale(out, ygg_trunk_radius(height) * 0.5F),
    )
    let reach = ygg_reaches[index]
    let climb = ygg_climbs[index]
    limbs.push([
      foot,
      o_add(
        foot,
        o_add(o_scale(out, reach * 0.38F), s_v(0.0F, climb * 0.6F, 0.0F)),
      ),
      o_add(
        foot,
        o_add(o_scale(out, reach * 0.74F), s_v(0.0F, climb * 0.97F, 0.0F)),
      ),
      o_add(foot, o_add(o_scale(out, reach), s_v(0.0F, climb * 0.9F, 0.0F))),
    ])
  }
  limbs
}

///|
fn ygg_crown(state : AppState, bark : YggMaps) -> YggPerch {
  let limbs = ygg_limbs()
  let mesh = folk_mesh_new()
  let leaves = folk_mesh_new()
  let vines = folk_mesh_new()
  let feet : Array[Vec3F] = []
  let tips : Array[Vec3F] = []
  let headings : Array[Vec3F] = []
  let bark_of = fn(_share : Float) -> Int32 { YGG_BOUGH_COLOUR }
  // the eagle's limb is the fifth: its tip is where the bird perches, and the
  // leaves keep clear of it and of the lines the last two shots look along
  let eagle_limb = limbs[4]
  let eagle_heading = s_v(s_cos(ygg_turns[4]), 0.0F, s_sin(ygg_turns[4]))
  let eagle_perch = o_add(eagle_limb[3], s_v(0.0F, 0.08F, 0.0F))
  // the harts stand on four of the limbs; the leaves keep clear of their
  // bodies, and each bites at a shoot of its own off its limb
  let harts = hrt_places(limbs)
  let open = ygg_eagle_clear(eagle_perch, eagle_heading)
  for hart in harts {
    for point in hrt_clear(hart) {
      open.push(point)
    }
  }
  for index in 0..<12 {
    let share = Float::from_int(index)
    let turn = ygg_turns[index]
    let out = s_v(s_cos(turn), 0.0F, s_sin(turn))
    let limb = limbs[index]
    let foot = limb[0]
    let slot = index + 1
    feet.push(foot)
    tips.push(limb[3])
    headings.push(out)
    ignore(
      o_limb(
        mesh,
        limb,
        14,
        ygg_limb_radius,
        14,
        2.2F,
        around=1.6F,
        slot~,
        tint=bark_of,
      ),
    )
    let parts = [0.4F, 0.66F, 0.9F]
    for part in 0..<3 {
      let way = turn + (if (part + index) % 2 == 0 { 0.85F } else { -0.85F })
      let fork = s_v(s_cos(way), 0.0F, s_sin(way))
      let start = o_spline(limb, parts[part])
      let span = 2.7F + 0.6F * city_hash(share, Float::from_int(part), 1.0F)
      let second = [
        start,
        o_add(start, o_add(o_scale(fork, span * 0.5F), s_v(0.0F, 0.9F, 0.0F))),
        o_add(start, o_add(o_scale(fork, span * 0.95F), s_v(0.0F, 1.6F, 0.0F))),
      ]
      ignore(
        o_limb(
          mesh,
          second,
          9,
          fn(t : Float) -> Float { 0.14F * (1.0F - t) + 0.03F },
          10,
          2.2F,
          around=1.0F,
          slot~,
          tint=bark_of,
        ),
      )
      // the eagle's limb keeps its tip clear
      let leaf_share = if index == 4 { 0.35F } else { 1.0F }
      o_cards(
        leaves,
        slot,
        second[2],
        s_v(1.9F, 1.15F, 1.9F),
        0.42F,
        (100.0F * leaf_share).to_int(),
        31 + index * 11 + part,
        ygg_leaf_tint,
        both=true,
        keep=open,
        clear=0.8F,
      )
      o_cards(
        leaves,
        slot,
        o_spline(second, 0.62F),
        s_v(1.2F, 0.7F, 1.2F),
        0.36F,
        (40.0F * leaf_share).to_int(),
        97 + index * 11 + part,
        ygg_leaf_tint,
        both=true,
        keep=open,
        clear=0.8F,
      )
      for twig in 0..<2 {
        let aside = way + (if twig == 0 { 0.6F } else { -0.6F })
        let twig_out = s_v(s_cos(aside), 0.0F, s_sin(aside))
        let twig_start = o_spline(second, if twig == 0 { 0.5F } else { 1.0F })
        let twig_end = o_add(
          twig_start,
          o_add(o_scale(twig_out, 1.4F), s_v(0.0F, 0.8F, 0.0F)),
        )
        ignore(
          o_limb(
            mesh,
            [
              twig_start,
              o_add(o_lerp(twig_start, twig_end, 0.5F), s_v(0.0F, 0.3F, 0.0F)),
              twig_end,
            ],
            5,
            fn(t : Float) -> Float { 0.04F * (1.0F - t) + 0.012F },
            7,
            2.2F,
            slot~,
            tint=bark_of,
          ),
        )
        o_cards(
          leaves,
          slot,
          twig_end,
          s_v(1.15F, 0.7F, 1.15F),
          0.34F,
          (32.0F * leaf_share).to_int(),
          151 + index * 9 + part * 2 + twig,
          ygg_leaf_tint,
          both=true,
          keep=open,
          clear=0.8F,
        )
      }
    }
    // a hart's shoot: a twig off the top of its limb ahead of its forefeet,
    // leaning to the side it turns to, with leaves at its end and along it
    for hart in harts {
      if hart.limb == index {
        let hand = hrt_hand(hart.index)
        let shoot = hrt_shoot(hart)
        ignore(
          o_limb(
            mesh,
            shoot,
            7,
            fn(t : Float) -> Float { 0.045F * (1.0F - t) + 0.012F },
            7,
            2.2F,
            slot~,
            tint=bark_of,
          ),
        )
        o_cards(
          leaves,
          slot,
          shoot[2],
          s_v(1.1F, 0.7F, 1.1F),
          0.38F,
          44,
          611 + hart.index * 17,
          ygg_leaf_tint,
          both=true,
          keep=open,
          clear=0.8F,
        )
        o_cards(
          leaves,
          slot,
          o_spline(shoot, 0.62F),
          s_v(0.8F, 0.5F, 0.8F),
          0.34F,
          24,
          631 + hart.index * 17,
          ygg_leaf_tint,
          both=true,
          keep=open,
          clear=0.8F,
        )
        for twig in 0..<2 {
          let start = o_spline(shoot, if twig == 0 { 0.55F } else { 1.0F })
          let end = o_add(
            start,
            o_add(
              o_scale(hart.ahead, 0.7F),
              o_add(
                o_scale(
                  hart.right,
                  hand * (if twig == 0 { 0.8F } else { -0.6F }),
                ),
                o_scale(hart.up, 0.6F),
              ),
            ),
          )
          ignore(
            o_limb(
              mesh,
              [
                start,
                o_add(o_lerp(start, end, 0.5F), o_scale(hart.up, 0.15F)),
                end,
              ],
              5,
              fn(t : Float) -> Float { 0.03F * (1.0F - t) + 0.01F },
              6,
              2.2F,
              slot~,
              tint=bark_of,
            ),
          )
          o_cards(
            leaves,
            slot,
            end,
            s_v(0.9F, 0.55F, 0.9F),
            0.34F,
            30,
            651 + hart.index * 11 + twig,
            ygg_leaf_tint,
            both=true,
            keep=open,
            clear=0.8F,
          )
        }
      }
    }
    for vine in 0..<9 {
      let along = 0.28F + Float::from_int(vine) * 0.06F
      let hang = o_sub(o_spline(limb, along), s_v(0.0F, 1.5F, 0.0F))
      o_cards(
        vines,
        slot,
        hang,
        s_v(0.7F, 0.4F, 0.7F),
        0.42F,
        1,
        211 + index * 9 + vine,
        fn(_at : Int32) -> Int32 { 0xD8DCCC },
        lean=0.1F,
        tall=3.6F,
      )
    }
  }
  let limbs_mesh = folk_mesh_id(state, "ygg-limbs", mesh)
  let branches = s_spawn_mesh(
    state,
    limbs_mesh,
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0xFFFFFF,
    label="branches",
  )
  ygg_wear(state, branches, bark, 0.0F, clearcoat=0.08F)
  let leaf_id = s_upload_bytes_cached(
    state,
    "ygg-leaf",
    256,
    256,
    @core.TEXTURE_WRAP_CLAMP,
    ygg_leaf_card,
  )
  let vine_id = s_upload_bytes_cached(
    state,
    "ygg-vine",
    128,
    128,
    @core.TEXTURE_WRAP_CLAMP,
    ygg_vine_card,
  )
  let leaves_mesh = folk_mesh_id(state, "ygg-leaves", leaves)
  let crown = s_spawn_mesh(
    state,
    leaves_mesh,
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0xFFFFFF,
    label="leaves",
  )
  s_mat(state, crown, 0.0F, 0.55F, scatter=0.4F, emissive=0.05F)
  engine_do(state, "texture", [to_js(crown), to_js(leaf_id)])
  engine_do(state, "opacityMode", [to_js(crown), to_js("cutout")])
  let vines_mesh = folk_mesh_id(state, "ygg-vines", vines)
  let hang = s_spawn_mesh(
    state,
    vines_mesh,
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0xFFFFFF,
    label="vines",
  )
  s_mat(state, hang, 0.0F, 0.6F, scatter=0.25F)
  engine_do(state, "texture", [to_js(hang), to_js(vine_id)])
  engine_do(state, "opacityMode", [to_js(hang), to_js("cutout")])
  let bones : Array[JsValue] = [to_js(branches)]
  let winds : Array[Int32] = []
  for index in 0..<12 {
    let bone = ygg_bone(state, branches, feet[index], "wind")
    bones.push(to_js(bone))
    winds.push(bone)
    ygg_sway(
      state,
      10 + index,
      bone,
      s_v(0.011F, 0.0F, 0.014F),
      2.6F,
      400 + index,
    )
  }
  folk_skin(state, limbs_mesh, bones, mesh)
  folk_skin(state, leaves_mesh, bones, leaves)
  folk_skin(state, vines_mesh, bones, vines)
  YggPerch::{
    at: eagle_perch,
    heading: headings[4],
    limb: eagle_limb,
    wind: winds[4],
    sway: 14,
    limbs,
    winds,
  }
}

///|
// grass and ferns over the island where the ground is dry and open, in tufts
// that each sway on a bone at their foot
fn ygg_grass(state : AppState) -> Unit {
  let grass = folk_mesh_new()
  let ferns = folk_mesh_new()
  let feet : Array[Vec3F] = []
  for attempt in 0..<300 {
    if feet.length() >= 90 {
      break
    }
    let share = Float::from_int(attempt)
    let x = -11.0F + 22.0F * city_hash(share, 1.0F, 11.0F)
    let z = -11.0F + 22.0F * city_hash(share, 2.0F, 11.0F)
    let reach = (x * x + z * z).sqrt()
    let to_well = ((x - YGG_WELL_X) * (x - YGG_WELL_X) +
    (z - YGG_WELL_Z) * (z - YGG_WELL_Z)).sqrt()
    let to_urd = ((x - YGG_URD_X) * (x - YGG_URD_X) +
    (z - YGG_URD_Z) * (z - YGG_URD_Z)).sqrt()
    let to_trunk = ((x - 0.05F) * (x - 0.05F) + (z + 2.0F) * (z + 2.0F)).sqrt()
    let y = ygg_height(x, z)
    if reach < 10.2F &&
      to_well > 3.6F &&
      to_urd > 2.3F &&
      to_trunk > 3.5F &&
      y > YGG_SEA + 0.6F {
      let slot = feet.length() + 1
      feet.push(s_v(x, y, z))
      o_cards(
        grass,
        slot,
        s_v(x, y + 0.2F, z),
        s_v(1.1F, 0.12F, 1.1F),
        0.3F,
        40,
        500 + attempt,
        ygg_grass_tint,
        lean=0.3F,
      )
      o_cards(
        ferns,
        slot,
        s_v(x, y + 0.32F, z),
        s_v(0.8F, 0.2F, 0.8F),
        0.38F,
        10,
        700 + attempt,
        fn(at : Int32) -> Int32 {
          let v = 0.5F + 0.3F * city_hash(Float::from_int(at), 1.0F, 1.0F)
          o_rgb(v * 0.86F, v, v * 0.84F)
        },
        lean=0.9F,
      )
    }
  }
  let grass_id = s_upload_bytes_cached(
    state,
    "ygg-grass",
    128,
    128,
    @core.TEXTURE_WRAP_CLAMP,
    ygg_grass_card,
  )
  let leaf_id = s_upload_bytes_cached(
    state,
    "ygg-leaf",
    256,
    256,
    @core.TEXTURE_WRAP_CLAMP,
    ygg_leaf_card,
  )
  let tufts_mesh = folk_mesh_id(state, "ygg-tufts", grass)
  let tufts = s_spawn_mesh(
    state,
    tufts_mesh,
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0xFFFFFF,
    label="grass",
  )
  s_mat(state, tufts, 0.0F, 0.6F, scatter=0.3F)
  engine_do(state, "texture", [to_js(tufts), to_js(grass_id)])
  engine_do(state, "opacityMode", [to_js(tufts), to_js("cutout")])
  let ferns_mesh = folk_mesh_id(state, "ygg-ferns", ferns)
  let brakes = s_spawn_mesh(
    state,
    ferns_mesh,
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0xFFFFFF,
    label="ferns",
  )
  s_mat(state, brakes, 0.0F, 0.55F, scatter=0.3F)
  engine_do(state, "texture", [to_js(brakes), to_js(leaf_id)])
  engine_do(state, "opacityMode", [to_js(brakes), to_js("cutout")])
  let bones : Array[JsValue] = [to_js(tufts)]
  for index in 0..<feet.length() {
    let bone = ygg_bone(state, tufts, feet[index], "wind")
    bones.push(to_js(bone))
    ygg_sway(
      state,
      120 + index,
      bone,
      s_v(0.035F, 0.0F, 0.045F),
      3.1F,
      600 + index,
    )
  }
  folk_skin(state, tufts_mesh, bones, grass)
  folk_skin(state, ferns_mesh, bones, ferns)
}

///|
// how far a point is from the line between two points, on the ground
fn ygg_off_line(
  x : Float,
  z : Float,
  ax : Float,
  az : Float,
  bx : Float,
  bz : Float,
) -> Float {
  let along_x = bx - ax
  let along_z = bz - az
  let share = city_max(
    city_min(
      ((x - ax) * along_x + (z - az) * along_z) /
      (along_x * along_x + along_z * along_z),
      1.0F,
    ),
    0.0F,
  )
  ((x - ax - along_x * share) * (x - ax - along_x * share) +
  (z - az - along_z * share) * (z - az - along_z * share)).sqrt()
}

///|
// whether a stone of half-width `reach` may lie at (x, z): not on the dragon,
// not over a root, not in the seething well or the Norns' basin
fn ygg_clear(x : Float, z : Float, reach : Float, spine : Array[Vec3F]) -> Bool {
  let to_well = ((x - YGG_WELL_X) * (x - YGG_WELL_X) +
  (z - YGG_WELL_Z) * (z - YGG_WELL_Z)).sqrt()
  let to_urd = ((x - YGG_URD_X) * (x - YGG_URD_X) +
  (z - YGG_URD_Z) * (z - YGG_URD_Z)).sqrt()
  let to_trunk = ((x - 0.05F) * (x - 0.05F) + (z + 2.0F) * (z + 2.0F)).sqrt()
  let mut clear = to_well > 3.7F + reach &&
    to_urd > 2.5F + reach &&
    to_trunk > 3.6F + reach &&
    ygg_off_line(x, z, 0.6F, 0.0F, 1.2F, 9.0F) > 1.0F + reach &&
    ygg_off_line(x, z, -0.8F, -1.6F, -9.4F, 3.0F) > 1.1F + reach &&
    ygg_off_line(x, z, 0.9F, -3.0F, 4.6F, -10.2F) > 1.1F + reach
  for joint in spine {
    let gap = o_sub(joint, s_v(x, joint.y, z))
    if o_length(gap) < reach + 0.9F {
      clear = false
    }
  }
  clear
}

///|
// The stone of the island in one mesh: boulders round the seething well and
// over its shore, the white kerb of Urðarbrunnr, and the stacks that stand in
// the sea beyond, in the mist. A boulder is drawn as the facets of one unit
// wide, turned, spread and set down
fn ygg_rocks(state : AppState, rock : YggMaps, spine : Array[Vec3F]) -> Unit {
  let mesh = folk_mesh_new()
  let place = fn(
    at : Vec3F,
    scale : Vec3F,
    yaw : Float,
    colour : Int32,
    rings : Int32,
    sides : Int32,
  ) -> Unit {
    let seed = 3.0F + city_hash(at.x * 3.1F, at.z * 2.7F, 1.0F) * 30.0F
    // a stone is one smooth blob a field of its angles pushes in and out, so
    // its map lies over the whole of it and the light runs round it: separate
    // flat faces read as a cut gem however fine the map
    o_blob(
      mesh,
      s_v(at.x, at.y - scale.y * 0.2F, at.z),
      scale,
      yaw,
      rings + 4,
      sides + 8,
      fn(theta : Float, phi : Float) -> Float {
        let nx = s_sin(theta) * s_cos(phi)
        let ny = s_cos(theta)
        let nz = s_sin(theta) * s_sin(phi)
        let broad = city_noise(
          nx * 1.6F + 4.0F,
          nz * 1.6F + ny * 1.1F,
          1.0F,
          seed,
        )
        let fine = city_noise(
          nz * 2.6F + 9.0F,
          ny * 2.4F - nx * 1.5F,
          1.0F,
          seed + 7.0F,
        )
        0.5F + broad * 0.56F + (fine - 0.5F) * 0.2F
      },
      tint=fn(_ring : Int32) -> Int32 { colour },
    )
  }
  // round the seething well, on the side the root does not come in from
  for index in 0..<13 {
    let share = Float::from_int(index)
    let turn = -1.0472F + share * 0.3792F + 0.1F * city_hash(share, 1.0F, 1.0F)
    let reach = 2.95F + 0.5F * city_hash(share, 2.0F, 1.0F)
    let x = YGG_WELL_X + s_cos(turn) * reach
    let z = YGG_WELL_Z + s_sin(turn) * reach
    let wide = 0.55F + 0.6F * city_hash(share, 3.0F, 1.0F)
    place(
      s_v(x, ygg_height(x, z) + 0.1F, z),
      s_v(
        wide,
        0.4F + 0.45F * city_hash(share, 4.0F, 1.0F),
        0.55F + 0.55F * city_hash(share, 5.0F, 1.0F),
      ),
      city_hash(share, 6.0F, 1.0F) * 6.2831853F,
      0xD8DCE0,
      14,
      20,
    )
  }
  // over the shore and the island
  let mut set = 0
  for index in 0..<90 {
    if set >= 17 {
      break
    }
    let share = Float::from_int(index)
    let turn = city_hash(share, 7.0F, 1.0F) * 6.2831853F
    let reach = 4.6F + 6.0F * city_hash(share, 8.0F, 1.0F)
    let x = s_cos(turn) * reach
    let z = s_sin(turn) * reach
    let wide = 0.4F + 0.9F * city_hash(share, 9.0F, 1.0F)
    let high = wide * (0.55F + 0.5F * city_hash(share, 10.0F, 1.0F))
    if ygg_clear(x, z, wide * 1.2F, spine) {
      set += 1
      place(
        s_v(x, ygg_height(x, z) - 0.12F, z),
        s_v(wide, high, wide * (0.7F + 0.5F * city_hash(share, 11.0F, 1.0F))),
        city_hash(share, 12.0F, 1.0F) * 6.2831853F,
        0xC8CCD0,
        14,
        20,
      )
    }
  }
  // the white stones round Urðarbrunnr
  for index in 0..<13 {
    let share = Float::from_int(index)
    let turn = share * 0.4833211F
    let x = YGG_URD_X + s_cos(turn) * 1.95F
    let z = YGG_URD_Z + s_sin(turn) * 1.95F
    place(
      s_v(x, ygg_height(x, z) + 0.12F, z),
      s_v(
        0.4F + 0.12F * city_hash(share, 13.0F, 1.0F),
        0.28F + 0.14F * city_hash(share, 14.0F, 1.0F),
        0.32F,
      ),
      turn,
      0xFFFFFF,
      8,
      10,
    )
  }
  // the stacks in the sea
  let stacks = [
    (-24.0F, 22.0F, 8.5F),
    (27.0F, 12.0F, 7.0F),
    (18.0F, -26.0F, 9.5F),
    (-21.0F, -20.0F, 6.0F),
  ]
  for stack in stacks {
    let (x, z, rise) = stack
    let lean = city_hash(x, z, 1.0F)
    ignore(
      o_limb(
        mesh,
        [
          s_v(x, -2.6F, z),
          s_v(x + lean * 1.6F, -2.6F + rise * 0.4F, z + 0.8F),
          s_v(x + lean * 2.4F, -2.6F + rise * 0.75F, z + 1.2F),
          s_v(x + lean * 2.0F, -2.6F + rise, z + 1.0F),
        ],
        16,
        fn(t : Float) -> Float {
          (2.2F + lean * 1.2F) * o_pow(1.0F - t, 0.45F) +
          0.25F +
          0.14F * s_sin(t * 17.0F + lean * 9.0F)
        },
        18,
        3.5F,
        around=5.0F,
        boxy=0.2F,
        tint=fn(_share : Float) -> Int32 { 0xD4D8DC },
      ),
    )
  }
  let id = s_spawn_mesh(
    state,
    folk_mesh_id(state, "ygg-rocks", mesh),
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0xFFFFFF,
    label="rocks",
  )
  ygg_wear(state, id, rock, 0.0F, clearcoat=0.04F)
}

///|
// the northern lights: a curtain far out and high up, all round the horizon
fn ygg_aurora(state : AppState) -> Unit {
  let card = s_upload_bytes_cached(
    state,
    "ygg-aurora",
    256,
    256,
    @core.TEXTURE_WRAP_REPEAT,
    ygg_aurora_card,
  )
  ignore(card)
  let vertices : Array[Float] = []
  let indices : Array[Int32] = []
  let segments = 72
  for segment in 0..<=segments {
    let angle = 6.2831853F *
      Float::from_int(segment) /
      Float::from_int(segments)
    let reach = 74.0F + 6.0F * s_sin(angle * 5.0F)
    for row in 0..<=2 {
      let height = 30.0F + Float::from_int(row) * 18.0F
      let facing = o_norm(s_v(0.0F - s_cos(angle), 0.0F, 0.0F - s_sin(angle)))
      for
        value in [
          s_cos(angle) * reach,
          height,
          s_sin(angle) * reach,
          facing.x,
          facing.y,
          facing.z,
          Float::from_int(segment) / 12.0F,
          Float::from_int(row) * 0.5F,
        ] {
        vertices.push(value)
      }
    }
    if segment > 0 {
      let here = (segment - 1) * 3
      let next = segment * 3
      for row in 0..<2 {
        s_triangles(
          indices,
          here + row,
          next + row,
          here + row + 1,
          next + row,
          next + row + 1,
          here + row + 1,
        )
      }
    }
  }
  let id = s_spawn_mesh(
    state,
    s_upload_mesh_cached(state, "ygg-aurora-band", fn() { (vertices, indices) }),
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0xFFFFFF,
    label="aurora",
  )
  s_mat(state, id, 0.0F, 1.0F, emissive=0.6F)
  engine_do(state, "emissiveTexture", [to_js(id), to_js(card)])
  engine_do(state, "opacityMode", [to_js(id), to_js("additive")])
  s_track_keys(state, 8, id, "uvOffset", "loop", "linear", YGG_LOOP, [
    s_key4(0.0F, 0.0F, 0.0F, 0.0F),
    s_key4(Float::from_int(YGG_LOOP), 1.0F, 0.0F, 0.0F),
  ])
}

///|
// a structure of scattered matter — mist over the island, steam over the well —
// from noise, drifting
fn ygg_field(
  state : AppState,
  label : String,
  colour : Int32,
  centre : Vec3F,
  half : Vec3F,
  frequency : Float,
  coverage : Float,
  density : Float,
  extinction : Float,
  emission : Float,
  seed : Int32,
  drift : Vec3F,
  track : Int32,
  cells : Int32,
) -> Unit {
  let holder = s_spawn(
    state,
    "orb",
    centre,
    s_v(0.02F, 0.02F, 0.02F),
    Vec3F::zero(),
    colour,
    label~,
  )
  engine_do(state, "opacity", [to_js(holder), to_js(0.0F)])
  let field = js_object_new()
  js_set(field, "target", to_js(holder))
  js_set(field, "source", to_js("noise"))
  js_set(field, "resolution", to_js(cells))
  js_set(field, "octaves", to_js(3))
  js_set(field, "frequency", to_js(frequency))
  js_set(field, "seed", to_js(seed))
  js_set(field, "coverage", to_js(coverage))
  js_set(field, "detail", to_js(0.35F))
  js_set(field, "warp", to_js(0.3F))
  js_set(field, "baseFeather", to_js(0.6F))
  js_set(field, "density", to_js(density))
  js_set(field, "centre", to_js(vec3_array(centre)))
  js_set(field, "halfExtent", to_js(vec3_array(half)))
  js_set(field, "extinction", to_js(extinction))
  js_set(field, "emission", to_js(emission))
  js_set(field, "anisotropy", to_js(0.35F))
  js_set(field, "lightSteps", to_js(4))
  js_set(field, "edgeFade", to_js(0.7F))
  js_set(field, "scatterOctaves", to_js(3))
  js_set(field, "powder", to_js(0.2F))
  js_set(field, "ambientGradient", to_js(0.6F))
  engine_do(state, "scatter", [to_js(field)])
  s_track_keys(state, track, holder, "uvOffset", "loop", "linear", YGG_LOOP, [
    s_key4(0.0F, 0.0F, 0.0F, 0.0F),
    s_key4(Float::from_int(YGG_LOOP), drift.x, drift.y, drift.z),
  ])
}

///|
// a drinking horn: a cone that widens from its point, along +y of its own frame
fn ygg_horn_mesh() -> FolkMesh {
  let mesh = folk_mesh_new()
  folk_tube(
    mesh,
    [
      (0.0F, 0.004F, 0.004F),
      (0.03F, 0.011F, 0.011F),
      (0.065F, 0.019F, 0.019F),
      (0.1F, 0.027F, 0.027F),
    ],
    0.0F,
    0.0F,
    10,
    0xE8DCC4,
    FOLK_ROOT,
    FOLK_ROOT,
    0.0F,
    1.0F,
  )
  mesh
}

///|
// the Norns' day, in ticks of its cycle: the pourer stoops to the well, fills
// her horn, stands up with it and pours it out over the root of the ash
const YGG_NORN_CYCLE : Int32 = 480

///|
// how far into its cycle the Norns' day stands at the first tick: set so
// that the pour falls while the shot of the well stands nearest, its camera
// arrived and not yet away for the trunk
const YGG_NORN_LAG : Int32 = 36

///|
let ygg_norn_pose : Array[(Int32, Array[Float])] = [
  (0, [0.0F, 0.0F, 0.0F, 0.05F, 0.1F, 0.05F, 0.1F]),
  (200, [0.0F, 0.0F, 0.0F, 0.05F, 0.1F, 0.05F, 0.1F]),
  (290, [-0.3F, -0.8F, 0.55F, 0.3F, 0.1F, -0.35F, 0.1F]),
  (325, [-0.3F, -0.8F, 0.55F, 0.3F, 0.1F, -0.35F, 0.1F]),
  (345, [-0.3F, -0.8F, 0.55F, 0.3F, 0.1F, 0.45F, 0.25F]),
  (360, [0.0F, -0.05F, 0.0F, 0.1F, 0.15F, 1.4F, 0.3F]),
  (390, [0.0F, 0.1F, -0.25F, 0.1F, 0.15F, 0.2F, 0.3F]),
  (420, [0.0F, 0.1F, -0.25F, 0.1F, 0.15F, 0.2F, 0.3F]),
  (470, [0.0F, 0.0F, 0.0F, 0.05F, 0.1F, 0.05F, 0.1F]),
]

///|
// the pourer's pose at a tick of the cycle: seven turns, of the hips, the
// torso, the head, the left arm's two bones and the right's, each read between
// the rows of the table
fn ygg_norn_turns(within : Int32) -> Array[Float] {
  let out : Array[Float] = []
  let last = ygg_norn_pose.length() - 1
  let mut k = 0
  while k < last - 1 && within >= ygg_norn_pose[k + 1].0 {
    k += 1
  }
  let (from, a) = ygg_norn_pose[k]
  let (to, b) = ygg_norn_pose[k + 1]
  let share = city_max(
    city_min(Float::from_int(within - from) / Float::from_int(to - from), 1.0F),
    0.0F,
  )
  let share = s_smooth(share)
  for bone in 0..<7 {
    out.push(a[bone] + (b[bone] - a[bone]) * share)
  }
  out
}

///|
// The three Norns at Urðarbrunnr, hooded. Two stand; the third does what the
// Norns do there every day (Gylfaginning 16): she takes water of the well in
// her horn and pours it out over the root of the ash that runs to the well,
// with the clay that lies about it, so that its limbs do not wither nor rot.
// She is on her bones, that she stoops and rises; the water leaves her horn
// as she pours, white as the film within an eggshell
fn ygg_norns(state : AppState) -> Unit {
  let robes = [0x3A3430, 0x2C3338, 0x26222A]
  let scarves = [0x8C7C68, 0x5C6C78, 0x6A5A66]
  let marks = [
    (YGG_URD_X - 1.6F, YGG_URD_Z - 0.9F),
    // the pourer at the rim on the south side, where the root does not arch
    // over her and she faces its end in the water
    (YGG_URD_X + 0.75F, YGG_URD_Z + 1.05F),
    (YGG_URD_X - 0.6F, YGG_URD_Z + 1.6F),
  ]
  for index in 0..<3 {
    let (x, z) = marks[index]
    let y = ygg_height(x, z)
    let yaw = s_atan2(0.0F - (YGG_URD_Z - z), YGG_URD_X - x)
    let dress = folk_dress(
      robes[index],
      0xD2BDA8,
      0,
      0xE4DED4,
      0,
      scarves[index],
    )
    if index == 1 {
      ygg_norn_pourer(state, dress, s_v(x, y, z), yaw)
      continue
    }
    let still = folk_still(
      [0.05F, 0.1F, 0.05F, 0.1F, 0.0F, 0.0F, 0.0F, 0.0F],
      head=0.4F,
    )
    let norn = folk_standing(
      state,
      "ygg-norn-\{index}",
      [(dress, still, Vec3F::zero())],
      s_v(x, y, z),
      yaw,
      label="norn",
      scale=1.7F,
    )
    ignore(norn)
  }
}

///|
// a turn about z of the figure's own frame
fn ygg_turn(x : Float, y : Float, angle : Float) -> (Float, Float) {
  (x * s_cos(angle) - y * s_sin(angle), x * s_sin(angle) + y * s_cos(angle))
}

///|
// where the mouth of the pourer's horn stands and the way it points in the
// world, in a pose of the table: the right arm read out from the hips, a
// figure `scale` times the size of its own frame and turned `yaw` at `at`
fn ygg_norn_mouth(
  at : Vec3F,
  yaw : Float,
  scale : Float,
  pose : Array[Float],
) -> (Vec3F, Vec3F) {
  let read = fn(x : Float, y : Float) -> (Float, Float) {
    // the forearm's turn, the upper arm's, the torso's and the hips'
    let (x, y) = ygg_turn(x, y, pose[6])
    let (x, y) = ygg_turn(x, y - 0.069F, pose[5])
    let (x, y) = ygg_turn(x, y + 0.112F, pose[1])
    // the hips' turn is about the hips, not about the feet
    let (x, y) = ygg_turn(x, y, pose[0])
    (x, y + 0.185F)
  }
  // the mouth in the forearm's frame: the horn's place at the hand and its
  // length forward; the way it points is that frame's own +x
  let (x, y) = read(0.127F, -0.082F)
  let (dx, dy) = read(1.0F, 0.0F)
  let facing = s_v(s_cos(yaw), 0.0F, 0.0F - s_sin(yaw))
  let lift = s_v(0.0F, 1.0F, 0.0F)
  let along = fn(a : Float, b : Float) -> Vec3F {
    o_add(o_scale(facing, a), o_scale(lift, b))
  }
  (o_add(at, o_scale(along(x, y), scale)), o_norm(along(dx, dy)))
}

///|
// the one who pours: a figure on her bones, a horn in her right hand and the
// water at its mouth while she pours, and her day on eleven tracks
fn ygg_norn_pourer(
  state : AppState,
  dress : FolkDress,
  at : Vec3F,
  yaw : Float,
) -> Unit {
  let figure = folk_figure(dress)
  let mesh = folk_mesh_id(state, "ygg-norn-pourer", figure)
  let body = s_spawn_mesh(
    state,
    mesh,
    at,
    s_v(1.7F, 1.7F, 1.7F),
    s_v(0.0F, yaw, 0.0F),
    0xFFFFFF,
    label="norn",
  )
  s_mat(state, body, 0.0F, 0.9F)
  let skeleton = folk_skeleton(state, body)
  folk_skin(state, mesh, skeleton, figure)
  // the horn stands in her fist with its mouth forward; the water leaves the
  // mouth the way it points
  let fore : Int32 = from_js(skeleton[7])
  let horn = s_spawn_mesh(
    state,
    folk_mesh_id(state, "ygg-norn-horn", ygg_horn_mesh()),
    s_v(0.022F, -0.082F, 0.0F),
    Vec3F::one(),
    s_v(0.0F, 0.0F, -1.5707963F),
    0xFFFFFF,
    label="norn-horn",
  )
  s_mat(state, horn, 0.0F, 0.35F, clearcoat=0.3F)
  engine_do(state, "parent", [to_js(horn), to_js(fore)])
  // the water stands where the mouth is while she pours, and goes the way the
  // mouth points then: an emitter launches from its own entity's authored
  // place, which for a child is its place against its parent, so it cannot
  // hang on the horn and follow it
  let (mouth_at, mouth_way) = ygg_norn_mouth(at, yaw, 1.7F, ygg_norn_turns(400))
  let mouth = s_spawn(
    state,
    "orb",
    mouth_at,
    s_v(0.022F, 0.022F, 0.022F),
    rig_euler(
      rig_rot_frame(
        mouth_way,
        o_cross(s_v(s_sin(yaw), 0.0F, s_cos(yaw)), mouth_way),
        s_v(s_sin(yaw), 0.0F, s_cos(yaw)),
      ),
    ),
    0xF2F4EE,
    label="norn-stream",
  )
  s_mat(state, mouth, 0.0F, 0.1F, emissive=0.9F)
  let jet = js_object_new()
  js_set(jet, "target", to_js(mouth))
  js_set(jet, "count", to_js(70))
  js_set(jet, "speed", to_js(1.4F))
  js_set(jet, "spread", to_js(0.16F))
  js_set(jet, "tilt", to_js(0.0F))
  js_set(jet, "gravity", to_js(2.2F))
  js_set(jet, "life", to_js(48))
  js_set(jet, "period", to_js(YGG_NORN_CYCLE))
  js_set(jet, "seed", to_js(9))
  js_set(jet, "floor", to_js(at.y - 0.3F))
  js_set(jet, "burst", to_js(22))
  js_set(jet, "phase", to_js(394 - YGG_NORN_LAG))
  engine_do(state, "emitter", [to_js(jet)])
  // her day: the fling falls where the shot of the well is nearest
  let turns : Array[Array[JsValue]] = []
  for _bone in 0..<11 {
    turns.push([])
  }
  let mut tick = 0
  while tick <= YGG_LOOP {
    let pose = ygg_norn_turns((tick + YGG_NORN_LAG) % YGG_NORN_CYCLE)
    let t = Float::from_int(tick)
    let breathe = 0.012F * s_sin(t * 0.0314159F)
    turns[0].push(s_key4(t, 0.0F, 0.0F, pose[0]))
    turns[1].push(s_key4(t, breathe, 0.0F, pose[1] + breathe))
    turns[2].push(s_key4(t, 0.0F, 0.0F, pose[2]))
    turns[3].push(s_key4(t, 0.0F, 0.0F, pose[3]))
    turns[4].push(s_key4(t, 0.0F, 0.0F, pose[4]))
    turns[5].push(s_key4(t, 0.0F, 0.0F, pose[5]))
    turns[6].push(s_key4(t, 0.0F, 0.0F, pose[6]))
    // her legs stand, a little apart, as the others' do
    for bone in 7..<11 {
      turns[bone].push(
        s_key4(t, 0.0F, 0.0F, if bone % 2 == 1 { 0.05F } else { 0.1F }),
      )
    }
    tick += 3
  }
  for bone in 0..<11 {
    s_track_keys(
      state,
      40 + bone,
      from_js(skeleton[if bone == 0 { 0 } else { bone + 1 }]),
      "rotation",
      "loop",
      "linear",
      YGG_LOOP,
      turns[bone],
    )
  }
}

///|
fn build_scene_14_yggdrasil(state : AppState) -> Unit {
  engine_do(state, "reset", [to_js(114)])
  let budget = js_object_new()
  js_set(budget, "entities", to_js(1024))
  engine_do(state, "worldBudget", [to_js(budget)])
  let assets = js_object_new()
  js_set(assets, "tier", to_js("hero"))
  engine_do(state, "assetBudget", [to_js(assets)])
  let bark = ygg_maps(
    state, "ygg-bark", ygg_bark_relief, ygg_bark_detail, 0.02F, ygg_bark_shade, ygg_bark_dry,
  )
  let rock = ygg_maps(
    state, "ygg-rock", ygg_rock_relief, ygg_rock_detail, 0.013F, ygg_rock_shade,
    ygg_rock_dry,
  )
  ignore(ygg_ground(state, rock))
  ignore(ygg_sea(state))
  let root = ygg_trunk(state, bark)
  // the dragon gnaws the root from below, where the root arcs over the well
  let gnaw = o_sub(
    o_spline(root, YGG_GNAW_SHARE),
    s_v(0.0F, ygg_root_radius(YGG_GNAW_SHARE, bend=0.0F) * 0.96F, 0.0F),
  )
  ygg_rocks(state, rock, ygg_dragon_spine(gnaw).0)
  let crown = ygg_crown(state, bark)
  let perch = crown.at
  let heading = crown.heading
  ygg_eagle(state, crown)
  ygg_harts(state, crown.limbs, crown.winds)
  ygg_serpents(state, crown.limbs, crown.winds)
  ygg_grass(state)
  ygg_wells(state)
  ygg_norns(state)
  ygg_aurora(state)
  ygg_field(
    state,
    "mist",
    0xA4B6CC,
    s_v(0.0F, 0.3F, 0.0F),
    s_v(15.6F, 1.9F, 15.6F),
    0.07F,
    0.5F,
    0.55F,
    1.0F,
    0.6F,
    301,
    s_v(1.0F, 0.0F, 1.0F),
    6,
    16,
  )
  ygg_field(
    state,
    "steam",
    0xD2E4E8,
    s_v(YGG_WELL_X, 0.9F, YGG_WELL_Z),
    s_v(2.6F, 1.5F, 2.6F),
    0.22F,
    0.5F,
    0.5F,
    1.0F,
    0.35F,
    307,
    s_v(0.0F, 2.0F, 0.0F),
    7,
    14,
  )
  ygg_dragon(state, root, gnaw)
  ygg_ratatoskr(state, root, gnaw, crown)
  // The camera: a long look at the dragon's head where it gnaws, the squirrel
  // telling it something on the root; back over its whole coil and the
  // seething well; to the foot of the trunk, where the squirrel looks along
  // the bark and climbs, and up after it; out on the eagle's limb, where the
  // squirrel stands before the eagle and the eagle turns its head to it; round
  // to the Norns at their well; to the trunk again, where the squirrel comes
  // down and stops half way; up round the trunk to the eagle and the hawk in
  // front of the lights. The keys are linear and the easing is baked into
  // them; the loop closes on a cut
  // the head is two and a half units out from its snout, and the shot that
  // opens the film stands three from the middle of it, out from its flank
  // under the root's arch on the side the moon rises from, a little under the
  // snout: the arch over the head, the eye, the near flank, and the jaw as it
  // drops from under the root. (While the dragon leaned over the root and bit
  // down into it, the shot stood off its snout's side and hardly above the
  // line of its lips. The first of that kind stood four and a half away, and
  // the head was a small dark shape between the horns; the second a third
  // higher, and the hanging jaw hid under the upper one from every tick it
  // moved. The first under the arch stood off the head's quarter on the side
  // away from the trunk, where the root's own climb out of the rim lay
  // across the foreground)
  let look = o_add(gnaw, s_v(0.2F, -0.6F, -0.2F))
  let near = o_add(gnaw, s_v(-3.2F, -0.9F, 0.0F))
  let nearer = o_add(gnaw, s_v(-2.2F, -0.2F, 0.4F))
  let wide = s_v(-9.0F, 6.5F, 14.0F)
  let dragon = s_v(2.5F, 1.5F, 5.0F)
  let norns_ground = ygg_height(YGG_URD_X, YGG_URD_Z)
  let norns = s_v(YGG_URD_X - 2.0F, norns_ground + 1.7F, YGG_URD_Z + 2.4F)
  let norn_look = s_v(YGG_URD_X - 0.1F, norns_ground + 0.5F, YGG_URD_Z + 0.1F)
  let bark_watch = s_v(-5.2F, 5.8F, 2.4F)
  let bark_look = s_v(0.0F, 5.3F, -2.0F)
  // the same side of the trunk, raised and tilted up to follow the climb
  let bark_high = s_v(-5.2F, 7.6F, 2.4F)
  let bark_high_look = s_v(0.0F, 10.2F, -2.0F)
  // the squirrel before the eagle, and the shot of the two of them
  let (_, audience_cam, audience_near, audience_look) = ygg_audience(
    perch, heading,
  )
  let lift = s_v(0.0F, 1.0F, 0.0F)
  let crown_side = s_v(-7.8F, 15.2F, 0.5F)
  let crown_look = s_v(2.0F, 15.5F, -2.5F)
  // the eagle from its right, a little above it, the far stop off its beam
  // and the near one round towards its front: a bird is read in profile, and
  // head on it is a ball with a spike. The crown's stop stands behind the
  // bird on this same side, so the camera comes round it and never through it
  let eagle_right = o_norm(o_cross(heading, lift))
  // two and a half units out at the far stop and one and two thirds at the
  // near one, so the bird fills a quarter of the frame and then more than half
  let (eagle_far, eagle_near, eagle_look) = ygg_eagle_stops(perch, heading)
  let legs : Array[(Float, Int32, Vec3F, Vec3F, Vec3F, Vec3F)] = [
    (0.0F, 240, near, nearer, look, look),
    (240.0F, 80, nearer, wide, look, dragon),
    (320.0F, 70, wide, bark_watch, dragon, bark_look),
    (390.0F, 120, bark_watch, bark_high, bark_look, bark_high_look),
    (510.0F, 80, bark_high, audience_cam, bark_high_look, audience_look),
    (590.0F, 150, audience_cam, audience_near, audience_look, audience_look),
    // from the limb the camera rises to the eagle's own far stop, which is
    // over the crown and clear of it, and goes down to the well from there:
    // straight down from the limb, or from the stop behind the bird, the way
    // lies through the leaves and the limbs of the tier below
    (740.0F, 45, audience_near, eagle_far, audience_look, eagle_look),
    (785.0F, 55, eagle_far, norns, eagle_look, norn_look),
    (840.0F, 220, norns, bark_watch, norn_look, bark_look),
    (1060.0F, 90, bark_watch, crown_side, bark_look, crown_look),
    (1150.0F, 230, crown_side, eagle_far, crown_look, eagle_look),
    (1380.0F, 60, eagle_far, eagle_near, eagle_look, eagle_look),
  ]
  let camera_keys : Array[JsValue] = []
  let target_keys : Array[JsValue] = []
  for leg in legs {
    let (start, ticks, from, to, look_from, look_to) = leg
    for step in 0..<=7 {
      let e = s_smooth(Float::from_int(step) / 7.0F)
      let tick = start + Float::from_int(ticks * step / 7)
      if step == 0 && start > 0.0F {
        continue
      }
      camera_keys.push(
        s_key4(
          tick,
          from.x + (to.x - from.x) * e,
          from.y + (to.y - from.y) * e,
          from.z + (to.z - from.z) * e,
        ),
      )
      target_keys.push(
        s_key4(
          tick,
          look_from.x + (look_to.x - look_from.x) * e,
          look_from.y + (look_to.y - look_from.y) * e,
          look_from.z + (look_to.z - look_from.z) * e,
        ),
      )
    }
  }
  s_track_keys(
    state,
    1,
    0,
    "cameraPosition",
    "loop",
    "linear",
    YGG_LOOP,
    camera_keys,
  )
  // The moon rises with the camera. The key is a point light that falls off
  // with the square of its distance, so no one place lights both the ground
  // and a crown fifteen units above it: from the ground's place the eagle is
  // lit from below and three times over, from the crown's the island goes
  // dark. It holds for the first four legs and climbs while the camera does,
  // to the upper left in front of the crown, twelve units from the eagle.
  let moon_low = s_v(-9.0F, 12.0F, 6.0F)
  // over the eagle's right shoulder, nine units from its head, while the
  // squirrel stands before it: the same lighting as its own shot later, come
  // early for that one, and away again before the camera is at the Norns
  let moon_mid = o_add(
    o_add(o_add(perch, o_scale(lift, 6.0F)), o_scale(eagle_right, 7.5F)),
    o_scale(heading, -1.0F),
  )
  // over the last shot's shoulder, the camera's side of the bird and a little
  // in front of it, eleven units from it: the face and the near flank take the
  // light, the white of the head is the brightest thing in the frame and
  // nothing is clipped
  let moon_high = o_add(
    o_add(o_add(perch, o_scale(lift, 8.0F)), o_scale(eagle_right, 7.0F)),
    o_scale(heading, 3.5F),
  )
  s_track_keys(state, 6, 0, "lightPosition", "loop", "smooth", YGG_LOOP, [
    s_key4(0.0F, moon_low.x, moon_low.y, moon_low.z),
    s_key4(440.0F, moon_low.x, moon_low.y, moon_low.z),
    s_key4(560.0F, moon_mid.x, moon_mid.y, moon_mid.z),
    s_key4(720.0F, moon_mid.x, moon_mid.y, moon_mid.z),
    s_key4(830.0F, moon_low.x, moon_low.y, moon_low.z),
    s_key4(1160.0F, moon_high.x, moon_high.y, moon_high.z),
    s_key4(Float::from_int(YGG_LOOP), moon_high.x, moon_high.y, moon_high.z),
  ])
  s_track_keys(
    state,
    2,
    0,
    "cameraTarget",
    "loop",
    "linear",
    YGG_LOOP,
    target_keys,
  )
  engine_do(state, "cameraFocal", [
    to_js(vec3_array(near)),
    to_js(vec3_array(look)),
    to_js(1.5F),
  ])
  engine_do(state, "light", [
    to_js(vec3_array(s_v(-9.0F, 12.0F, 6.0F))),
    to_js(0xD6E2FA),
  ])
  ignore(
    s_place_lamp(
      state,
      // the well's own light, a little up out of the water: it is what lights
      // the dragon's throat and the root it gnaws, the moon being kept off
      // them by the arch
      s_v(YGG_WELL_X - 0.4F, 1.6F, YGG_WELL_Z - 0.2F),
      0.05F,
      0x9FD8D8,
      2.0F,
      "well-lamp",
    ),
  )
  ignore(
    s_place_lamp(
      state,
      s_v(
        YGG_URD_X + 0.9F,
        ygg_height(YGG_URD_X + 0.9F, YGG_URD_Z - 0.9F) + 0.6F,
        YGG_URD_Z - 0.9F,
      ),
      0.04F,
      0xFFB478,
      1.0F,
      "norn-lamp",
    ),
  )
  let rim = s_place_lamp(
    state,
    s_v(7.0F, 5.0F, -2.0F),
    0.02F,
    0x7FA6E6,
    2.2F,
    "rim",
  )
  engine_do(state, "opacityMode", [to_js(rim), to_js("hidden")])
  engine_do(state, "environment", [to_js(ygg_environment())])
}

///|
// a cold night under a high moon: the sea and the stone take its light, the
// mist and the far stacks thin into the sky behind them, and the frame is
// graded low in saturation with a vignette to hold the eye on the dragon. The
// water mirrors the analytic sky alone and the lamps cast no shadows: with
// reflections on and three shadowed lamps the frame cost 67 ms on the hardware
// against the harbour's 40, and about 60 without them, so the page's automatic
// tier steps down on that machine either way
fn ygg_environment() -> JsObject {
  let env = js_object_new()
  js_set(env, "exposure", to_js(1.5F))
  js_set(env, "ambientColor", to_js(0x5E7096))
  js_set(env, "ambientIntensity", to_js(0.55F))
  js_set(env, "ambientModel", to_js("sky"))
  js_set(env, "skyBackground", to_js(0.35F))
  js_set(env, "shadowSoftness", to_js(0.5F))
  js_set(env, "ssrStrength", to_js(0.0F))
  js_set(env, "aoStrength", to_js(0.9F))
  js_set(env, "aoRadius", to_js(0.8F))
  js_set(env, "bloomStrength", to_js(0.2F))
  js_set(env, "bloomThreshold", to_js(1.3F))
  js_set(env, "lampShadows", to_js(0.0F))
  js_set(env, "haze", to_js(0.95F))
  js_set(env, "hazeDistance", to_js(48.0F))
  js_set(env, "starField", to_js(0.3F))
  js_set(env, "gradeSaturation", to_js(0.9F))
  js_set(env, "gradeContrast", to_js(1.1F))
  js_set(env, "gradeVignette", to_js(0.35F))
  env
}
