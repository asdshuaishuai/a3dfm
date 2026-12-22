///|
fn rain_odin_ball_uv(
  segments : Int32,
  rings : Int32,
) -> (Int32, Int32) -> (Float, Float) {
  fn(i : Int32, j : Int32) -> (Float, Float) {
    (
      Float::from_int(j) / Float::from_int(segments),
      Float::from_int(i) / Float::from_int(rings),
    )
  }
}

///|
fn rain_odin_ball(
  sink : MeshSink,
  centre : Vec3F,
  radii : Vec3F,
  segments : Int32,
  rings : Int32,
) -> Unit {
  s_ball(
    sink,
    centre,
    radii,
    s_rot_identity(),
    segments,
    rings,
    rain_odin_ball_uv(segments, rings),
  )
}

///|
fn rain_odin_loft_y(
  sink : MeshSink,
  sections : Array[(Float, Float, Float, Float, Float)],
  sides : Int32,
  power~ : Int32 = 2,
) -> Unit {
  let rings : Array[Array[Vec3F]] = []
  let backs : Array[Vec3F] = []
  for (y, x, z, width, depth) in sections {
    let centre = s_v(x, y, z)
    rings.push(
      s_ring(
        centre,
        s_v(1.0F, 0.0F, 0.0F),
        s_v(0.0F, 0.0F, 1.0F),
        width,
        depth,
        sides,
        power,
      ),
    )
    backs.push(centre)
  }
  s_loft(sink, rings, backs, true, rain_odin_path_uv(sections.length(), sides))
}

///|
fn rain_odin_path_uv(
  count : Int32,
  sides : Int32,
) -> (Int32, Int32) -> (Float, Float) {
  fn(i : Int32, j : Int32) -> (Float, Float) {
    (
      Float::from_int(i) / Float::from_int(count - 1),
      Float::from_int(j) / Float::from_int(sides),
    )
  }
}

///|
fn rain_odin_hose(
  sink : MeshSink,
  control : Array[Vec3F],
  count : Int32,
  radius : (Float) -> Float,
  sides : Int32,
) -> Unit {
  let spine = s_spline(control, count)
  let radii : Array[Float] = []
  for index in 0..<count {
    radii.push(radius(Float::from_int(index) / Float::from_int(count - 1)))
  }
  s_hose(sink, spine, radii, sides, rain_odin_path_uv(count, sides))
}

///|
fn rain_odin_line(
  sink : MeshSink,
  from : Vec3F,
  to : Vec3F,
  radius : Float,
  sides~ : Int32 = 6,
) -> Unit {
  s_hose(sink, [from, to], [radius, radius], sides, rain_odin_path_uv(2, sides))
}

///|
fn rain_odin_loop(
  sink : MeshSink,
  centre : Vec3F,
  axis_a : Vec3F,
  axis_b : Vec3F,
  radius_a : Float,
  radius_b : Float,
  thickness : Float,
  segments : Int32,
) -> Unit {
  let points = s_ring(centre, axis_a, axis_b, radius_a, radius_b, segments, 2)
  points.push(points[0])
  let radii : Array[Float] = []
  for _index in 0..<points.length() {
    radii.push(thickness)
  }
  s_hose(sink, points, radii, 8, rain_odin_path_uv(points.length(), 8))
}

///|
fn rain_odin_feather(
  sink : MeshSink,
  root : Vec3F,
  tip : Vec3F,
  width : Float,
  depth : Float,
) -> Unit {
  let delta = vector_sub(tip, root)
  let direction = vector_normalize(delta)
  let across = vector_normalize(vector_cross(direction, s_v(0.0F, 0.0F, 1.0F)))
  let rings : Array[Array[Vec3F]] = []
  let backs : Array[Vec3F] = []
  for row in 0..<8 {
    let t = Float::from_int(row) / 7.0F
    let centre = vector_add(root, vector_scale(delta, t))
    let profile = if row == 0 {
      0.28F
    } else if row == 7 {
      0.02F
    } else {
      s_sin(t * 3.1415927F)
    }
    let half = width * profile
    rings.push([
      vector_sub(centre, vector_scale(across, half)),
      vector_add(centre, s_v(0.0F, 0.0F, depth)),
      vector_add(centre, vector_scale(across, half)),
    ])
    backs.push(vector_sub(centre, s_v(0.0F, 0.0F, 0.08F)))
  }
  s_loft(sink, rings, backs, false, rain_odin_path_uv(8, 3))
}

///|
fn rain_odin_loft_z(
  sink : MeshSink,
  sections : Array[(Float, Float, Float, Float, Float)],
  sides : Int32,
  power~ : Int32 = 2,
) -> Unit {
  let rings : Array[Array[Vec3F]] = []
  let backs : Array[Vec3F] = []
  for (z, x, y, width, height) in sections {
    let centre = s_v(x, y, z)
    rings.push(
      s_ring(
        centre,
        s_v(1.0F, 0.0F, 0.0F),
        s_v(0.0F, 1.0F, 0.0F),
        width,
        height,
        sides,
        power,
      ),
    )
    backs.push(centre)
  }
  s_loft(sink, rings, backs, true, rain_odin_path_uv(sections.length(), sides))
}

///|
// The tack, every piece standing on the body's own surface: a blanket in two
// layers that lies on the barrel and hangs past its widest line; a saddle
// closed on it from the cantle to the pommel; a girth round the barrel; a
// crupper over the croup to the dock; a breast strap from the blanket's front
// down each shoulder and across the chest; and the bridle on the skin of the
// head — browband, cheek pieces, noseband, bit with its rings, a plume a side
// of the browband, and a rein from each ring up over the crest to a hand
fn rain_odin_horse_tack_mesh(
  state : AppState,
  rein : Vec3F,
  spear : Vec3F,
) -> Int32 {
  s_sink_upload(
    state,
    "rain-odin-horse-tack",
    fn(sink : MeshSink) {
      let axon = sle_axon()
      for layer in 0..<2 {
        let rings : Array[Array[Vec3F]] = []
        let backs : Array[Vec3F] = []
        for row in 0..<10 {
          let z = -0.56F + Float::from_int(row) * 0.125F
          let ring : Array[Vec3F] = []
          for column in 0..<14 {
            let angle = -1.75F + 3.5F * Float::from_int(column) / 13.0F
            ring.push(
              sle_barrel(
                z + 0.008F * s_sin(angle * 5.0F),
                angle,
                0.010F +
                Float::from_int(layer) * 0.007F +
                0.004F * s_sin(z * 9.0F + angle * 3.0F),
              ),
            )
          }
          rings.push(ring)
          backs.push(s_v(0.0F, 1.0F, z))
        }
        s_loft(sink, rings, backs, false, fn(i : Int32, j : Int32) {
          (Float::from_int(j) / 13.0F, Float::from_int(i) / 9.0F)
        })
      }
      let seat : Array[Array[Vec3F]] = []
      let seat_backs : Array[Vec3F] = []
      for row in 0..<13 {
        let z = -0.44F + Float::from_int(row) * 0.0667F
        let ring : Array[Vec3F] = []
        for column in 0..<13 {
          ring.push(
            sle_saddle(z, -1.2F + 2.4F * Float::from_int(column) / 12.0F, true),
          )
        }
        for column in [11, 10, 9, 8, 7, 6, 5, 4, 3, 2, 1] {
          ring.push(
            sle_saddle(z, -1.2F + 2.4F * Float::from_int(column) / 12.0F, false),
          )
        }
        seat.push(ring)
        seat_backs.push(s_v(0.0F, 1.25F, z))
      }
      s_loft(sink, seat, seat_backs, true, rain_odin_path_uv(13, 24))
      rain_odin_loop(
        sink,
        s_v(0.0F, 1.20F, 0.10F),
        s_v(1.0F, 0.0F, 0.0F),
        s_v(0.0F, 1.0F, 0.0F),
        0.392F,
        0.370F,
        0.022F,
        28,
      )
      rain_odin_hose(
        sink,
        [
          s_v(0.0F, 1.585F, -0.40F),
          s_v(0.0F, 1.565F, -0.78F),
          s_v(0.0F, 1.445F, -1.03F),
        ],
        9,
        fn(_t : Float) -> Float { 0.016F },
        7,
      )
      rain_odin_hose(
        sink,
        [
          s_v(-0.39F, 1.32F, 0.50F),
          s_v(-0.315F, 1.25F, 0.80F),
          s_v(-0.15F, 1.20F, 1.05F),
          s_v(0.0F, 1.18F, 1.13F),
          s_v(0.15F, 1.20F, 1.05F),
          s_v(0.315F, 1.25F, 0.80F),
          s_v(0.39F, 1.32F, 0.50F),
        ],
        15,
        fn(t : Float) -> Float { 0.020F + s_sin(t * 3.1415927F) * 0.005F },
        8,
      )
      sle_strap_round(sink, axon, 0.684F, 0.006F, 0.011F, 8)
      sle_strap_round(sink, axon, 0.822F, 0.006F, 0.012F, 8)
      let bit : Array[Vec3F] = []
      for k in 0..<=6 {
        bit.push(
          sle_coat(
            axon,
            0.85F,
            0.10F - 0.20F * Float::from_int(k) / 6.0F,
            0.004F,
          ),
        )
      }
      rain_odin_hose(sink, bit, 9, fn(_t : Float) -> Float { 0.008F }, 7)
      for (side, hand) in [(-1.0F, rein), (1.0F, spear)] {
        let edge = if side < 0.0F { 0.31F } else { 0.69F }
        let mouth = if side < 0.0F { 0.10F } else { 0.90F }
        let cheek : Array[Vec3F] = []
        for k in 0..<7 {
          let t = Float::from_int(k) / 6.0F
          cheek.push(
            sle_coat(
              axon,
              0.684F + 0.166F * t,
              edge + (mouth - edge) * t,
              0.007F,
            ),
          )
        }
        rain_odin_hose(sink, cheek, 9, fn(_t : Float) -> Float { 0.011F }, 7)
        let base = sle_coat(
          axon,
          0.684F,
          if side < 0.0F {
            0.36F
          } else {
            0.64F
          },
          0.012F,
        )
        rain_odin_feather(
          sink,
          base,
          vector_add(base, s_v(side * 0.035F, 0.21F, -0.05F)),
          0.024F,
          0.006F,
        )
        let rein : Array[Vec3F] = [
          sle_coat(axon, 0.85F, mouth, 0.014F),
          s_v(side * 0.21F, 1.93F, 1.00F),
          vector_add(hand, s_v(-side * 0.32F, -0.38F, 0.26F)),
          hand,
        ]
        rain_odin_hose(
          sink,
          rein,
          12,
          fn(t : Float) -> Float { 0.010F - t * 0.002F },
          7,
        )
      }
    },
    capacity=5000,
  )
}

///|
// a point of a flanchard: the plate hangs on the barrel's side from under the
// saddle's skirt to below the flank, bows outward at mid-length, and its rear
// edge is scalloped
fn rain_odin_horse_plate_point(
  side : Float,
  z : Float,
  layer : Int32,
  row : Int32,
  column : Int32,
) -> Vec3F {
  let along = Float::from_int(row) / 3.0F
  let share = Float::from_int(column) / 8.0F
  let scallop = if row == 3 { s_sin(share * 3.1415927F) * 0.022F } else { 0.0F }
  let lift = 0.020F +
    Float::from_int(layer) * 0.004F +
    s_sin(along * 3.1415927F) * 0.012F +
    s_sin(share * 3.1415927F) * 0.006F
  let point = sle_barrel(
    z + (along - 0.5F) * 0.144F + scallop,
    1.25F + 1.45F * share,
    lift,
  )
  s_v(side * point.x, point.y, point.z)
}

///|
fn rain_odin_horse_plate(
  sink : MeshSink,
  side : Float,
  z : Float,
  layer : Int32,
) -> Unit {
  let rings : Array[Array[Vec3F]] = []
  let backs : Array[Vec3F] = []
  for row in 0..<4 {
    let ring : Array[Vec3F] = []
    for column in 0..<9 {
      ring.push(rain_odin_horse_plate_point(side, z, layer, row, column))
    }
    rings.push(ring)
    backs.push(s_v(0.0F, 1.20F, z))
  }
  s_loft(sink, rings, backs, false, rain_odin_path_uv(4, 9))
}

///|
// The horse's armour: a flanchard of three plates a side before and behind the
// saddle, a peytral down the front of the chest, a plate over the croup, and a
// chamfron down the bridge of the face with a ridge lifted over the brow, under
// which the forelock comes out over its upper edge
fn rain_odin_horse_armor_mesh(state : AppState) -> Int32 {
  s_sink_upload(
    state,
    "rain-odin-horse-armor",
    fn(sink : MeshSink) {
      let axon = sle_axon()
      for side in [-1.0F, 1.0F] {
        for group in 0..<2 {
          for layer in 0..<3 {
            let z = if group == 0 {
              0.62F - Float::from_int(layer) * 0.18F
            } else {
              -0.24F - Float::from_int(layer) * 0.18F
            }
            rain_odin_horse_plate(sink, side, z, layer)
          }
        }
      }
      rain_odin_loft_z(
        sink,
        [
          (1.030F, 0.0F, 0.960F, 0.200F, 0.040F),
          (1.070F, 0.0F, 1.080F, 0.285F, 0.052F),
          (1.120F, 0.0F, 1.190F, 0.300F, 0.050F),
          (1.165F, 0.0F, 1.300F, 0.250F, 0.042F),
        ],
        20,
        power=4,
      )
      rain_odin_loft_z(
        sink,
        [
          (-0.780F, 0.0F, 1.205F, 0.395F, 0.370F),
          (-0.840F, 0.0F, 1.200F, 0.380F, 0.360F),
          (-0.900F, 0.0F, 1.195F, 0.345F, 0.330F),
          (-0.960F, 0.0F, 1.190F, 0.290F, 0.275F),
        ],
        20,
        power=4,
      )
      let chamfron : Array[Array[Vec3F]] = []
      let chamfron_backs : Array[Vec3F] = []
      for
        (b, reach) in [
          (0.712F, 0.120F),
          (0.735F, 0.145F),
          (0.760F, 0.150F),
          (0.785F, 0.140F),
          (0.812F, 0.128F),
          (0.840F, 0.110F),
          (0.870F, 0.090F),
          (0.905F, 0.060F),
        ] {
        let ring : Array[Vec3F] = []
        for column in 0..<9 {
          let arc = Float::from_int(column) / 4.0F - 1.0F
          let crown = (1.0F - arc * arc) * (1.0F - arc * arc)
          ring.push(
            sle_coat(
              axon,
              b,
              0.5F + arc * reach,
              0.016F + 0.010F * arc * arc * arc * arc + 0.008F * crown,
            ),
          )
        }
        chamfron.push(ring)
        chamfron_backs.push(sle_coat(axon, b, 0.5F, -0.04F))
      }
      s_loft(sink, chamfron, chamfron_backs, false, rain_odin_path_uv(8, 9))
    },
    capacity=1500,
  )
}

///|
// The horse's gold: the edges, ribs and rivets of the flanchards; the piping of
// the blanket's hem and ends and of the cantle and the pommel; the roundels of
// the browband and the noseband and the rings of the bit; the ridge of the
// chamfron; and a band round the body before and behind the saddle
fn rain_odin_horse_gold_mesh(state : AppState) -> Int32 {
  s_sink_upload(
    state,
    "rain-odin-horse-gold",
    fn(sink : MeshSink) {
      let axon = sle_axon()
      for side in [-1.0F, 1.0F] {
        for group in 0..<2 {
          for layer in 0..<3 {
            let z = if group == 0 {
              0.62F - Float::from_int(layer) * 0.18F
            } else {
              -0.24F - Float::from_int(layer) * 0.18F
            }
            let edge : Array[Vec3F] = []
            for column in 0..<9 {
              edge.push(rain_odin_horse_plate_point(side, z, layer, 3, column))
            }
            rain_odin_hose(
              sink,
              edge,
              11,
              fn(_t : Float) -> Float { 0.008F },
              5,
            )
            let rib : Array[Vec3F] = []
            for row in 0..<4 {
              rib.push(rain_odin_horse_plate_point(side, z, layer, row, 4))
            }
            rain_odin_hose(sink, rib, 6, fn(_t : Float) -> Float { 0.006F }, 5)
            for (row, column) in [(1, 2), (2, 6)] {
              let point = rain_odin_horse_plate_point(
                side, z, layer, row, column,
              )
              s_disc(
                sink,
                vector_add(point, s_v(side * 0.006F, 0.0F, 0.0F)),
                s_v(side, 0.0F, 0.0F),
                0.0F,
                0.012F,
                6,
                fn(i : Int32, j : Int32) {
                  (Float::from_int(j) / 2.0F, Float::from_int(i) / 6.0F)
                },
              )
            }
          }
        }
        let hem : Array[Vec3F] = []
        for row in 0..<10 {
          hem.push(
            sle_barrel(
              -0.56F + Float::from_int(row) * 0.125F,
              side * 1.75F,
              0.026F,
            ),
          )
        }
        rain_odin_hose(sink, hem, 15, fn(_t : Float) -> Float { 0.008F }, 6)
        for end in [-1.0F, 1.0F] {
          let trim : Array[Vec3F] = []
          for column in 0..<7 {
            trim.push(
              sle_barrel(
                end * 0.56F,
                side * (0.2F + 1.55F * Float::from_int(column) / 6.0F),
                0.026F,
              ),
            )
          }
          rain_odin_hose(sink, trim, 9, fn(_t : Float) -> Float { 0.008F }, 6)
        }
        for (b, a) in [(0.684F, 0.31F), (0.822F, 0.24F)] {
          s_disc(
            sink,
            sle_coat(axon, b, if side < 0.0F { a } else { 1.0F - a }, 0.022F),
            s_v(side, 0.15F, 0.2F),
            0.0F,
            0.024F,
            12,
            fn(i : Int32, j : Int32) {
              (Float::from_int(j) / 2.0F, Float::from_int(i) / 12.0F)
            },
          )
        }
        rain_odin_loop(
          sink,
          vector_add(
            sle_coat(
              axon,
              0.85F,
              if side < 0.0F {
                0.10F
              } else {
                0.90F
              },
              0.012F,
            ),
            s_v(0.0F, -0.012F, 0.008F),
          ),
          s_v(0.0F, -0.707F, 0.707F),
          s_v(0.0F, 0.707F, 0.707F),
          0.034F,
          0.036F,
          0.006F,
          14,
        )
      }
      sle_strap_round(sink, axon, 0.400F, 0.010F, 0.009F, 6)
      sle_strap_round(sink, axon, 0.100F, 0.010F, 0.009F, 6)
      let ridge : Array[Vec3F] = []
      for k in 0..<8 {
        ridge.push(
          sle_coat(
            axon,
            0.712F + 0.193F * Float::from_int(k) / 7.0F,
            0.5F,
            0.032F,
          ),
        )
      }
      rain_odin_hose(sink, ridge, 9, fn(_t : Float) -> Float { 0.007F }, 6)
      for z in [-0.395F, 0.315F] {
        let trim : Array[Vec3F] = []
        for column in 0..<9 {
          trim.push(
            vector_add(
              sle_saddle(z, -1.2F + 2.4F * Float::from_int(column) / 8.0F, true),
              s_v(0.0F, 0.004F, 0.0F),
            ),
          )
        }
        rain_odin_hose(sink, trim, 11, fn(_t : Float) -> Float { 0.007F }, 6)
      }
    },
    capacity=4000,
  )
}

///|
// where the cloak's centre line passes at `t` of its length from the shoulders,
// its half width there and how far its sides hang below it: down the rider's
// back to the saddle, back over the croup, and down behind the rump
fn rain_odin_cloak_key(t : Float) -> (Float, Float, Float, Float) {
  let keys = [
    (0.0F, 0.00F, 0.00F, 0.28F, 0.03F),
    (0.22F, -0.52F, -0.04F, 0.33F, 0.07F),
    (0.42F, -0.90F, -0.10F, 0.40F, 0.13F),
    (0.62F, -0.95F, -0.52F, 0.45F, 0.20F),
    (0.82F, -1.06F, -0.90F, 0.46F, 0.26F),
    (1.0F, -1.30F, -1.02F, 0.44F, 0.30F),
  ]
  let last = keys[keys.length() - 1]
  let mut y = last.1
  let mut z = last.2
  let mut wide = last.3
  let mut drape = last.4
  for index in 1..<keys.length() {
    let before = keys[index - 1]
    let after = keys[index]
    if t <= after.0 {
      let s = s_smooth((t - before.0) / (after.0 - before.0))
      y = before.1 + (after.1 - before.1) * s
      z = before.2 + (after.2 - before.2) * s
      wide = before.3 + (after.3 - before.3) * s
      drape = before.4 + (after.4 - before.4) * s
      break
    }
  }
  (y, z, wide, drape)
}

///|
// a point of the cloak: `t` of the way down it and `across` it from one edge to
// the other, with folds that deepen toward the hem, a hem that waves, and the
// sides hanging; `offset` lifts it off its other layer
fn rain_odin_cloak_point(t : Float, across : Float, offset : Float) -> Vec3F {
  let (y, z, wide, drape) = rain_odin_cloak_key(t)
  let fold = s_sin(across * 10.9955743F + t * 2.2F) * (0.012F + t * 0.030F) +
    s_sin(across * 5.4977871F - t * 1.8F) * (0.008F + t * 0.014F)
  let hem = s_cos(across * 12.5663706F + 0.35F) * 0.070F * t * t * t * t
  s_v(
    across * wide * (1.0F + s_sin(t * 3.1415927F) * 0.03F),
    y - drape * across * across + hem - across * t * 0.02F,
    z + fold + across * across * (0.05F + 0.10F * t) + offset,
  )
}

///|
// the cloak in two layers that read the cloth of the atlas, and a collar of fur
// across the shoulders that reads its fur
fn rain_odin_cloak_mesh(state : AppState) -> Int32 {
  let plan = odin_skin_plan()
  s_sink_upload(
    state,
    "rain-odin-cloak",
    fn(sink : MeshSink) {
      for layer in 0..<2 {
        let offset = if layer == 0 { -0.010F } else { 0.010F }
        let rings : Array[Array[Vec3F]] = []
        let backs : Array[Vec3F] = []
        for row in 0..<24 {
          let t = Float::from_int(row) / 23.0F
          let ring : Array[Vec3F] = []
          for column in 0..<25 {
            let across = Float::from_int(column) / 12.0F * 2.0F - 1.0F
            ring.push(rain_odin_cloak_point(t, across, offset))
          }
          rings.push(ring)
          let (y, z, _, _) = rain_odin_cloak_key(t)
          backs.push(s_v(0.0F, y, if layer == 0 { z + 1.0F } else { z - 1.0F }))
        }
        s_loft(sink, rings, backs, false, fn(i : Int32, j : Int32) {
          skin_uv(
            plan,
            ODN_SK_CLOAK,
            Float::from_int(j) / 24.0F,
            Float::from_int(i) / 23.0F,
          )
        })
      }
      let collar : Array[Vec3F] = []
      let thick : Array[Float] = []
      for k in 0..<15 {
        let s = Float::from_int(k) / 14.0F * 2.0F - 1.0F
        collar.push(
          s_v(s * 0.36F, 0.03F - 0.07F * s * s, 0.06F - 0.21F * (1.0F - s * s)),
        )
        thick.push(0.050F + s_sin((s + 1.0F) * 1.5707963F) * 0.016F)
      }
      s_hose(sink, collar, thick, 10, fn(i : Int32, j : Int32) {
        skin_uv(
          plan,
          ODN_SK_FUR,
          Float::from_int(j) / 10.0F,
          0.1F + Float::from_int(i) / 18.0F,
        )
      })
    },
    capacity=3000,
  )
}

///|
fn rain_odin_cloak_trim_mesh(state : AppState) -> Int32 {
  s_sink_upload(
    state,
    "rain-odin-cloak-trim",
    fn(sink : MeshSink) {
      for side in [-1.0F, 1.0F] {
        let points : Array[Vec3F] = []
        for row in 0..<18 {
          points.push(
            rain_odin_cloak_point(Float::from_int(row) / 17.0F, side, -0.014F),
          )
        }
        rain_odin_hose(sink, points, 25, fn(_t : Float) -> Float { 0.010F }, 6)
      }
      let hem : Array[Vec3F] = []
      for column in 0..<15 {
        hem.push(
          rain_odin_cloak_point(
            1.0F,
            Float::from_int(column) / 14.0F * 2.0F - 1.0F,
            -0.014F,
          ),
        )
      }
      rain_odin_hose(sink, hem, 21, fn(_t : Float) -> Float { 0.010F }, 6)
    },
    capacity=600,
  )
}

///|
fn rain_odin_gungnir_shaft_mesh(state : AppState) -> Int32 {
  s_sink_upload(
    state,
    "rain-odin-gungnir-shaft",
    fn(sink : MeshSink) {
      rain_odin_hose(
        sink,
        [
          s_v(0.0F, -1.16F, 0.0F),
          s_v(0.0F, -0.42F, 0.0F),
          s_v(0.0F, 0.42F, 0.0F),
          s_v(0.0F, 1.34F, 0.0F),
        ],
        12,
        fn(t : Float) -> Float { 0.027F - t * 0.011F },
        10,
      )
      rain_odin_loop(
        sink,
        s_v(0.0F, -0.08F, 0.0F),
        s_v(1.0F, 0.0F, 0.0F),
        s_v(0.0F, 0.0F, 1.0F),
        0.027F,
        0.027F,
        0.006F,
        14,
      )
      rain_odin_loop(
        sink,
        s_v(0.0F, 0.16F, 0.0F),
        s_v(1.0F, 0.0F, 0.0F),
        s_v(0.0F, 0.0F, 1.0F),
        0.026F,
        0.026F,
        0.006F,
        14,
      )
    },
    capacity=240,
  )
}

///|
fn rain_odin_gungnir_gold_mesh(state : AppState) -> Int32 {
  s_sink_upload(
    state,
    "rain-odin-gungnir-gold",
    fn(sink : MeshSink) {
      rain_odin_loft_y(
        sink,
        [
          (1.27F, 0.0F, 0.0F, 0.050F, 0.022F),
          (1.43F, 0.0F, 0.0F, 0.125F, 0.034F),
          (1.66F, 0.0F, 0.0F, 0.095F, 0.027F),
          (1.86F, 0.0F, 0.0F, 0.045F, 0.016F),
          (2.02F, 0.0F, 0.0F, 0.002F, 0.002F),
        ],
        4,
      )
      rain_odin_hose(
        sink,
        [
          s_v(-0.23F, 1.34F, 0.0F),
          s_v(-0.12F, 1.27F, 0.0F),
          s_v(0.0F, 1.25F, 0.0F),
          s_v(0.12F, 1.27F, 0.0F),
          s_v(0.23F, 1.34F, 0.0F),
        ],
        11,
        fn(t : Float) -> Float { 0.012F + s_sin(t * 3.1415927F) * 0.010F },
        8,
      )
      rain_odin_ball(
        sink,
        s_v(0.0F, 1.255F, 0.0F),
        s_v(0.048F, 0.058F, 0.048F),
        12,
        8,
      )
    },
    capacity=180,
  )
}

///|
fn rain_odin_gungnir_runes_mesh(state : AppState) -> Int32 {
  s_sink_upload(
    state,
    "rain-odin-gungnir-runes",
    fn(sink : MeshSink) {
      rain_odin_line(
        sink,
        s_v(0.0F, -0.92F, 0.027F),
        s_v(0.0F, 1.20F, 0.017F),
        0.0045F,
      )
      for y in [-0.72F, -0.34F, 0.04F, 0.42F, 0.80F, 1.12F] {
        s_disc(
          sink,
          s_v(0.0F, y, 0.0F),
          s_v(0.0F, 1.0F, 0.0F),
          0.023F,
          0.027F,
          12,
          fn(i : Int32, j : Int32) {
            (Float::from_int(j) / 2.0F, Float::from_int(i) / 12.0F)
          },
        )
      }
      rain_odin_line(
        sink,
        s_v(0.0F, 1.34F, 0.035F),
        s_v(0.0F, 1.91F, 0.006F),
        0.005F,
      )
    },
    capacity=180,
  )
}

///|
// the wings on the helm: five feathers a side that sweep back and up from
// above the ears, and one standing up from the crown
fn rain_odin_helm_wings_mesh(state : AppState) -> Int32 {
  s_sink_upload(state, "rain-odin-helm-wings", fn(sink : MeshSink) {
    for side in [-1.0F, 1.0F] {
      for index in 0..<5 {
        let t = Float::from_int(index) / 4.0F
        rain_odin_feather(
          sink,
          s_v(side * 0.112F, 1.445F - t * 0.030F, -0.020F - t * 0.010F),
          s_v(side * (0.30F + t * 0.13F), 1.66F - t * 0.42F, -0.09F - t * 0.20F),
          0.056F - t * 0.010F,
          0.012F,
        )
      }
    }
    rain_odin_feather(
      sink,
      s_v(0.0F, 1.520F, -0.030F),
      s_v(0.0F, 1.760F, -0.110F),
      0.060F,
      0.018F,
    )
  })
}

///|
fn rain_odin_surface_height(
  kind : String,
  seed : Int32,
  u : Float,
  v : Float,
) -> Float {
  let broad = @core.tile_noise_smooth(u, v, 6, 6, seed)
  let mid = @core.tile_noise_smooth(u, v, 24, 24, seed + 17)
  let fine = @core.tile_noise_smooth(u, v, 96, 96, seed + 41)
  if kind == "armor" {
    broad * 0.18F + mid * 0.32F + fine * 0.50F
  } else if kind == "gold" {
    let scratch = s_abs(s_sin((u * 53.0F + v * 7.0F + mid * 0.10) * 6.2831853F))
    broad * 0.22F + mid * 0.18F + fine * 0.42F + scratch * 0.18F
  } else if kind == "leather" {
    let pore = s_abs(s_sin((u * 83.0F + v * 47.0F + mid * 0.12) * 6.2831853F))
    broad * 0.12F + mid * 0.43F + fine * 0.37F + pore * 0.08F
  } else if kind == "cloth" {
    let weave = (s_sin(u * 402.1239F) * s_sin(v * 386.3971F) + 1.0F) * 0.5F
    broad * 0.18F + fine * 0.22F + weave * 0.60F
  } else if kind == "hide" {
    let hair = @core.tile_noise_smooth(u, v, 128, 32, seed + 73)
    let strand = (s_sin((u * 118.0F + broad * 0.18) * 6.2831853F) + 1.0F) * 0.5F
    broad * 0.20F + hair * 0.38F + fine * 0.27F + strand * 0.15F
  } else {
    let strand = (s_sin((u * 128.0F + broad * 0.16) * 6.2831853F) + 1.0F) * 0.5F
    broad * 0.25F + fine * 0.25F + strand * 0.50F
  }
}

///|
fn rain_odin_normal_strength(kind : String) -> Float {
  if kind == "armor" {
    3.2F
  } else if kind == "gold" {
    1.6F
  } else if kind == "leather" {
    4.6F
  } else if kind == "cloth" {
    2.8F
  } else if kind == "hide" {
    3.2F
  } else {
    3.8F
  }
}

///|
fn rain_odin_surface_pixels(
  state : AppState,
  kind : String,
  seed : Int32,
  channel : Int32,
) -> Int32 {
  let suffix = if channel == 0 {
    "albedo"
  } else if channel == 1 {
    "normal"
  } else {
    "roughness"
  }
  s_upload_bytes_cached(
    state,
    "rain-odin-\{kind}-\{suffix}",
    256,
    256,
    @core.TEXTURE_WRAP_REPEAT,
    fn() -> JsUint8Array {
      let data = js_u8_array_new(256 * 256 * 4)
      let step = 1.0F / 256.0F
      let strength = rain_odin_normal_strength(kind)
      let mut at = 0
      for y in 0..<256 {
        let v = Float::from_int(y) / 256.0F
        for x in 0..<256 {
          let u = Float::from_int(x) / 256.0F
          let height = rain_odin_surface_height(kind, seed, u, v)
          if channel == 1 {
            let dx = rain_odin_surface_height(kind, seed, u + step, v) -
              rain_odin_surface_height(kind, seed, u - step, v)
            let dy = rain_odin_surface_height(kind, seed, u, v + step) -
              rain_odin_surface_height(kind, seed, u, v - step)
            let nx = -dx * strength
            let ny = -dy * strength
            let length = (1.0F + nx * nx + ny * ny).sqrt()
            u8_set(data, at, rain_byte(128.0F + nx / length * 127.0F))
            u8_set(data, at + 1, rain_byte(128.0F + ny / length * 127.0F))
            u8_set(data, at + 2, rain_byte(128.0F + 127.0F / length))
          } else {
            let broad = @core.tile_noise_smooth(u, v, 6, 6, seed)
            let mid = @core.tile_noise_smooth(u, v, 24, 24, seed + 17)
            let fine = @core.tile_noise_smooth(u, v, 96, 96, seed + 41)
            let base = if channel == 0 {
              if kind == "armor" {
                240.0F + (fine - 0.5F) * 14.0F + (mid - 0.5F) * 8.0F
              } else if kind == "gold" {
                250.0F - broad * 14.0F + (fine - 0.5F) * 8.0F
              } else if kind == "leather" {
                228.0F + (mid - 0.5F) * 24.0F + (fine - 0.5F) * 10.0F
              } else if kind == "cloth" {
                let weave = (s_sin(u * 402.1239F) * s_sin(v * 386.3971F) + 1.0F) *
                  0.5F
                224.0F + (weave - 0.5F) * 24.0F + (broad - 0.5F) * 10.0F
              } else if kind == "hide" {
                218.0F + (broad - 0.5F) * 26.0F + (fine - 0.5F) * 12.0F
              } else {
                let strand = (
                    s_sin((u * 128.0F + broad * 0.16) * 6.2831853F) + 1.0F
                  ) *
                  0.5F
                210.0F + (strand - 0.5F) * 36.0F + (fine - 0.5F) * 8.0F
              }
            } else if kind == "armor" {
              184.0F + (mid - 0.5F) * 40.0F + (fine - 0.5F) * 24.0F
            } else if kind == "gold" {
              168.0F + (fine - 0.5F) * 30.0F + (broad - 0.5F) * 30.0F
            } else if kind == "leather" {
              208.0F + (mid - 0.5F) * 42.0F + (fine - 0.5F) * 20.0F
            } else if kind == "cloth" {
              let weave = (s_sin(u * 402.1239F) * s_sin(v * 386.3971F) + 1.0F) *
                0.5F
              242.0F + (weave - 0.5F) * 8.0F + (fine - 0.5F) * 6.0F
            } else if kind == "hide" {
              214.0F + (broad - 0.5F) * 36.0F + (fine - 0.5F) * 20.0F
            } else {
              let strand = (
                  s_sin((u * 128.0F + broad * 0.16) * 6.2831853F) + 1.0F
                ) *
                0.5F
              232.0F + (strand - 0.5F) * 20.0F + (fine - 0.5F) * 10.0F
            }
            let value = base + (height - 0.5F) * 4.0F
            let byte = rain_byte(value)
            u8_set(data, at, byte)
            u8_set(data, at + 1, byte)
            u8_set(data, at + 2, byte)
          }
          u8_set(data, at + 3, 255)
          at += 4
        }
      }
      data
    },
  )
}

///|
fn rain_odin_material_maps(
  state : AppState,
  kind : String,
  seed : Int32,
) -> (Int32, Int32, Int32) {
  (
    rain_odin_surface_pixels(state, kind, seed, 0),
    rain_odin_surface_pixels(state, kind, seed, 1),
    rain_odin_surface_pixels(state, kind, seed, 2),
  )
}

///|
fn rain_odin_material(
  state : AppState,
  id : Int32,
  kind : String,
  metallic : Float,
  roughness : Float,
  emissive~ : Float = 0.0F,
  clearcoat~ : Float = 0.0F,
  scatter~ : Float = 0.0F,
  uv_scale~ : Float = 3.0F,
) -> Unit {
  let (albedo, normal, rough) = rain_odin_material_maps(state, kind, 131)
  s_mat(state, id, metallic, roughness, emissive~, clearcoat~, scatter~)
  engine_do(state, "texture", [to_js(id), to_js(albedo)])
  engine_do(state, "normalTexture", [to_js(id), to_js(normal)])
  engine_do(state, "roughnessTexture", [to_js(id), to_js(rough)])
  s_uv(state, id, uv_scale, uv_scale, 0.0F, 0.0F)
}

///|
fn rain_odin_build(state : AppState, road_y : Float) -> RainOdinRig {
  let horse = rain_root(state, s_v(0.0F, road_y, -7.2F), "Horse_Sleipnir")
  let steed = rain_sleipnir_bind(state, horse)
  let odin = rain_odin_bind(state, horse)
  let seat = s_v(0.0F, 1.58F, -0.04F)
  let tack = rain_mesh_part(
    state,
    horse,
    rain_odin_horse_tack_mesh(
      state,
      vector_add(odin.rein, seat),
      vector_add(odin.spear, seat),
    ),
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0x2A1D16,
    "Horse_Sleipnir_Tack",
  )
  rain_odin_material(
    state,
    tack,
    "leather",
    0.04F,
    0.64F,
    clearcoat=0.08F,
    uv_scale=5.0F,
  )
  let horse_armor = rain_mesh_part(
    state,
    horse,
    rain_odin_horse_armor_mesh(state),
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0x161E29,
    "Horse_Sleipnir_Armor",
  )
  rain_odin_material(
    state,
    horse_armor,
    "armor",
    0.88F,
    0.34F,
    clearcoat=0.18F,
    uv_scale=2.5F,
  )
  let horse_gold = rain_mesh_part(
    state,
    horse,
    rain_odin_horse_gold_mesh(state),
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0xA8792D,
    "Horse_Sleipnir_Gold",
  )
  rain_odin_material(
    state,
    horse_gold,
    "gold",
    0.92F,
    0.26F,
    emissive=0.04F,
    uv_scale=3.0F,
  )
  let root = odin.root
  let helm_wings = rain_mesh_part(
    state,
    root,
    rain_odin_helm_wings_mesh(state),
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0xC0923D,
    "God_Odin_HelmWings",
  )
  rain_odin_material(
    state,
    helm_wings,
    "gold",
    0.90F,
    0.24F,
    emissive=0.08F,
    uv_scale=3.0F,
  )
  let cloak = rain_root(state, s_v(0.0F, 0.92F, -0.15F), "God_Odin_CloakPivot")
  engine_do(state, "parent", [to_js(cloak), to_js(root)])
  let cloak_mesh = rain_mesh_part(
    state,
    cloak,
    rain_odin_cloak_mesh(state),
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0xFFFFFF,
    "God_Odin_Cloak",
  )
  skin_bind(state, odin_skin_plan(), "rain-odin-skin", cloak_mesh)
  s_mat(state, cloak_mesh, 0.0F, 0.92F)
  let cloak_trim = rain_mesh_part(
    state,
    cloak,
    rain_odin_cloak_trim_mesh(state),
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0xA8792D,
    "God_Odin_CloakTrim",
  )
  rain_odin_material(
    state,
    cloak_trim,
    "gold",
    0.90F,
    0.30F,
    emissive=0.03F,
    uv_scale=3.0F,
  )
  let spear = rain_root(state, odin.spear, "Prop_Gungnir")
  engine_do(state, "parent", [to_js(spear), to_js(root)])
  let shaft = rain_mesh_part(
    state,
    spear,
    rain_odin_gungnir_shaft_mesh(state),
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0x171E28,
    "Prop_Gungnir_Shaft",
  )
  rain_odin_material(
    state,
    shaft,
    "leather",
    0.72F,
    0.30F,
    clearcoat=0.16F,
    uv_scale=4.0F,
  )
  let blade = rain_mesh_part(
    state,
    spear,
    rain_odin_gungnir_gold_mesh(state),
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0xC0923D,
    "Prop_Gungnir_Blade",
  )
  rain_odin_material(
    state,
    blade,
    "gold",
    0.94F,
    0.20F,
    emissive=0.12F,
    uv_scale=3.0F,
  )
  let runes = rain_mesh_part(
    state,
    spear,
    rain_odin_gungnir_runes_mesh(state),
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0xD8A84A,
    "Prop_Gungnir_Runes",
  )
  s_mat(state, runes, 0.20F, 0.20F, emissive=2.6F)
  s_track_keys(state, 60, root, "rotation", "loop", "smooth", 360, [
    s_key4(0.0F, 0.0F, 0.0F, 0.0F),
    s_key4(90.0F, 0.012F, 0.0F, 0.006F),
    s_key4(180.0F, 0.0F, 0.0F, 0.0F),
    s_key4(270.0F, -0.010F, 0.0F, -0.006F),
    s_key4(360.0F, 0.0F, 0.0F, 0.0F),
  ])
  s_track_keys(state, 61, cloak, "rotation", "loop", "smooth", 360, [
    s_key4(0.0F, 0.0F, 0.0F, 0.0F),
    s_key4(90.0F, -0.022F, 0.0F, -0.018F),
    s_key4(180.0F, 0.0F, 0.0F, 0.0F),
    s_key4(270.0F, 0.026F, 0.0F, 0.020F),
    s_key4(360.0F, 0.0F, 0.0F, 0.0F),
  ])
  s_track_keys(state, 62, steed.neck, "rotation", "loop", "smooth", 240, [
    s_key4(0.0F, 0.0F, 0.0F, 0.0F),
    s_key4(60.0F, 0.014F, 0.0F, 0.022F),
    s_key4(120.0F, 0.0F, 0.0F, 0.0F),
    s_key4(180.0F, -0.012F, 0.0F, -0.020F),
    s_key4(240.0F, 0.0F, 0.0F, 0.0F),
  ])
  s_track_keys(state, 63, steed.tail, "rotation", "loop", "smooth", 300, [
    s_key4(0.0F, 0.0F, 0.0F, 0.0F),
    s_key4(75.0F, -0.055F, 0.0F, 0.070F),
    s_key4(150.0F, 0.0F, 0.0F, 0.0F),
    s_key4(225.0F, 0.060F, 0.0F, -0.075F),
    s_key4(300.0F, 0.0F, 0.0F, 0.0F),
  ])
  s_track_keys(state, 64, spear, "rotation", "loop", "smooth", RAIN_LOOP, [
    s_key4(0.0F, 0.06F, 0.0F, -0.10F),
    s_key4(1800.0F, 0.06F, 0.0F, -0.10F),
    s_key4(1860.0F, -0.32F, 0.0F, -0.28F),
    s_key4(1980.0F, 0.48F, 0.0F, 0.18F),
    s_key4(2100.0F, 0.06F, 0.0F, -0.10F),
    s_key4(2280.0F, -0.24F, 0.0F, -0.22F),
    s_key4(2360.0F, 0.52F, 0.0F, 0.20F),
    s_key4(2440.0F, 0.12F, 0.0F, -0.04F),
    s_key4(2700.0F, 0.06F, 0.0F, -0.10F),
    s_key4(Float::from_int(RAIN_LOOP), 0.06F, 0.0F, -0.10F),
  ])
  RainOdinRig::{
    root,
    horse,
    legs: steed.legs,
    spear,
    steed_neck: steed.neck,
    steed_head: steed.head,
    steed_tail: steed.tail,
  }
}
