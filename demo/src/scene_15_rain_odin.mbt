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
fn rain_odin_scale_plate(
  sink : MeshSink,
  x : Float,
  y : Float,
  z : Float,
  width : Float,
  height : Float,
) -> Unit {
  let rings : Array[Array[Vec3F]] = []
  let backs : Array[Vec3F] = []
  for row in 0..<3 {
    let t = Float::from_int(row) / 2.0F
    let half = if row == 0 {
      width * 0.44F
    } else if row == 1 {
      width * 0.52F
    } else {
      width * 0.20F
    }
    let yy = y - t * height
    let ring : Array[Vec3F] = []
    for column in 0..<3 {
      let across = Float::from_int(column) - 1.0F
      let point_drop = if row == 2 { 0.008F } else { 0.0F }
      ring.push(
        s_v(
          x + across * half,
          yy - point_drop,
          z + (1.0F - across * across) * 0.016F,
        ),
      )
    }
    rings.push(ring)
    backs.push(s_v(x, yy, z - 0.08F))
  }
  s_loft(sink, rings, backs, false, rain_odin_path_uv(3, 3))
}

///|
fn rain_odin_fauld_plate(
  sink : MeshSink,
  layer : Int32,
  quadrant : Int32,
) -> Unit {
  let width = 0.315F + Float::from_int(layer) * 0.012F
  let depth = 0.225F + Float::from_int(layer) * 0.008F
  let base_y = 0.265F + Float::from_int(layer) * 0.115F
  let start = Float::from_int(quadrant) * 1.5707963F + 0.035F
  let rings : Array[Array[Vec3F]] = []
  let backs : Array[Vec3F] = []
  for row in 0..<3 {
    let t = Float::from_int(row) / 2.0F
    let yy = base_y + t * 0.105F
    let ring : Array[Vec3F] = []
    for column in 0..<6 {
      let share = Float::from_int(column) / 5.0F
      let angle = start + 1.5007963F * share
      let scallop = if row == 2 {
        s_sin(share * 3.1415927F) * 0.016F
      } else {
        0.0F
      }
      let facing = if s_sin(angle) < 0.0F { -1.0F } else { 1.0F }
      let ridge = (1.0F - s_abs(s_cos(angle))) * 0.012F * facing
      ring.push(
        s_v(width * s_cos(angle), yy - scallop, depth * s_sin(angle) + ridge),
      )
    }
    rings.push(ring)
    backs.push(s_v(0.0F, yy, 0.0F))
  }
  s_loft(sink, rings, backs, false, rain_odin_path_uv(3, 6))
}

///|
fn rain_odin_quad(
  sink : MeshSink,
  a : Vec3F,
  b : Vec3F,
  c : Vec3F,
  d : Vec3F,
  back : Vec3F,
) -> Unit {
  s_loft(sink, [[a, b], [d, c]], [back, back], false, fn(
    _i : Int32,
    j : Int32,
  ) {
    (Float::from_int(j), 0.0F)
  })
}

///|
fn rain_odin_rune(
  sink : MeshSink,
  x : Float,
  y : Float,
  z : Float,
  scale : Float,
  side : Float,
) -> Unit {
  rain_odin_line(sink, s_v(x, y - scale, z), s_v(x, y + scale, z), 0.0045F)
  rain_odin_line(
    sink,
    s_v(x, y + scale * 0.65F, z),
    s_v(x + side * scale * 0.70F, y + scale * 0.10F, z),
    0.0045F,
  )
  rain_odin_line(
    sink,
    s_v(x + side * scale * 0.70F, y + scale * 0.10F, z),
    s_v(x, y - scale * 0.35F, z),
    0.0045F,
  )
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
// The tack, every piece standing on the body's own surface: a blanket in two
// layers that lies on the barrel and hangs past its widest line; a saddle
// closed on it from the cantle to the pommel; a girth round the barrel; a
// crupper over the croup to the dock; a breast strap from the blanket's front
// down each shoulder and across the chest; and the bridle on the skin of the
// head — browband, cheek pieces, noseband, bit with its rings, a plume a side
// of the browband, and a rein from each ring up over the crest to a hand
fn rain_odin_horse_tack_mesh(state : AppState) -> Int32 {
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
      for
        (side, hand) in [
          (-1.0F, s_v(-0.30F, 2.43F, 0.43F)),
          (1.0F, s_v(0.78F, 2.70F, 0.33F)),
        ] {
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
fn rain_odin_underlay_mesh(state : AppState) -> Int32 {
  s_sink_upload(
    state,
    "rain-odin-underlay",
    fn(sink : MeshSink) {
      rain_odin_loft_y(
        sink,
        [
          (0.22F, 0.0F, 0.0F, 0.255F, 0.18F),
          (0.48F, 0.0F, 0.0F, 0.29F, 0.20F),
          (0.78F, 0.0F, 0.0F, 0.33F, 0.215F),
          (1.08F, 0.0F, 0.0F, 0.38F, 0.23F),
          (1.34F, 0.0F, 0.0F, 0.405F, 0.225F),
          (1.50F, 0.0F, 0.0F, 0.30F, 0.18F),
          (1.62F, 0.0F, 0.0F, 0.135F, 0.125F),
        ],
        24,
      )
      for index in 0..<6 {
        let angle = 6.2831853F * Float::from_int(index) / 6.0F
        let x = s_cos(angle) * 0.25F
        let z = s_sin(angle) * 0.19F
        rain_odin_hose(
          sink,
          [
            s_v(x, 0.38F, z),
            s_v(x * 1.25F, 0.12F, z * 1.25F),
            s_v(x * 1.45F, -0.18F, z * 1.40F),
          ],
          6,
          fn(t : Float) -> Float { 0.095F * (1.0F - t) + 0.055F },
          8,
        )
      }
      for side in [-1.0F, 1.0F] {
        rain_odin_quad(
          sink,
          s_v(side * 0.120F, 2.000F, 0.232F),
          s_v(side * 0.028F, 1.982F, 0.242F),
          s_v(side * 0.032F, 1.962F, 0.240F),
          s_v(side * 0.118F, 1.978F, 0.230F),
          s_v(side * 0.075F, 1.980F, 0.180F),
        )
      }
      for row in 0..<3 {
        let y = 1.815F - Float::from_int(row) * 0.030F
        rain_odin_quad(
          sink,
          s_v(-0.052F, y, 0.226F),
          s_v(0.052F, y, 0.226F),
          s_v(0.045F, y - 0.008F, 0.228F),
          s_v(-0.045F, y - 0.008F, 0.228F),
          s_v(0.0F, y, 0.180F),
        )
      }
    },
    capacity=900,
  )
}

///|
fn rain_odin_cuirass(sink : MeshSink, front : Bool) -> Unit {
  let sections : Array[(Float, Float, Float)] = [
    (0.620F, 0.292F, 0.190F),
    (0.780F, 0.322F, 0.212F),
    (0.980F, 0.382F, 0.246F),
    (1.180F, 0.425F, 0.262F),
    (1.340F, 0.400F, 0.238F),
    (1.460F, 0.310F, 0.192F),
  ]
  let rings : Array[Array[Vec3F]] = []
  let backs : Array[Vec3F] = []
  for (y, width, depth) in sections {
    let ring : Array[Vec3F] = []
    let start = if front { 0.220F } else { 3.362F }
    for column in 0..<12 {
      let share = Float::from_int(column) / 11.0F
      let angle = start + 2.404F * share
      let across = s_cos(angle)
      let ridge = if front {
        0.050F * (1.0F - s_abs(across))
      } else {
        -0.016F * (1.0F - s_abs(across))
      }
      let pectoral = if front && y > 0.92F && y < 1.38F {
        s_sin(share * 3.1415927F) * 0.018F
      } else {
        0.0F
      }
      ring.push(s_v(width * across, y, depth * s_sin(angle) + ridge + pectoral))
    }
    rings.push(ring)
    backs.push(s_v(0.0F, y, 0.0F))
  }
  s_loft(sink, rings, backs, false, rain_odin_path_uv(sections.length(), 12))
}

///|
fn rain_odin_pauldron_point(
  side : Float,
  layer : Int32,
  row : Int32,
  column : Int32,
) -> Vec3F {
  let along = Float::from_int(row) / 4.0F
  let share = Float::from_int(column) / 10.0F
  let x = side * (0.340F + Float::from_int(layer) * 0.052F + along * 0.115F)
  let centre_y = 1.430F - Float::from_int(layer) * 0.052F - along * 0.055F
  let radius_y = 0.165F + Float::from_int(layer) * 0.012F
  let radius_z = 0.250F + Float::from_int(layer) * 0.008F
  let angle = -1.08F + 2.16F * share
  let scallop = if row == 4 { s_sin(share * 3.1415927F) * 0.018F } else { 0.0F }
  let crown = (1.0F - s_abs(angle) / 1.08F) * 0.012F
  s_v(
    x + side * crown,
    centre_y + radius_y * s_sin(angle) - scallop,
    radius_z * s_cos(angle),
  )
}

///|
fn rain_odin_pauldron(sink : MeshSink, side : Float, layer : Int32) -> Unit {
  let rings : Array[Array[Vec3F]] = []
  let backs : Array[Vec3F] = []
  for row in 0..<5 {
    let ring : Array[Vec3F] = []
    for column in 0..<11 {
      ring.push(rain_odin_pauldron_point(side, layer, row, column))
    }
    rings.push(ring)
    backs.push(
      s_v(side * 0.240F, 1.40F - Float::from_int(layer) * 0.052F, 0.0F),
    )
  }
  s_loft(sink, rings, backs, false, rain_odin_path_uv(5, 11))
}

///|
fn rain_odin_armor_mesh(state : AppState) -> Int32 {
  s_sink_upload(
    state,
    "rain-odin-armor",
    fn(sink : MeshSink) {
      rain_odin_cuirass(sink, true)
      rain_odin_cuirass(sink, false)
      for layer in 0..<3 {
        for quadrant in 0..<4 {
          rain_odin_fauld_plate(sink, layer, quadrant)
        }
      }
      for side in [-1.0F, 1.0F] {
        for row in 0..<4 {
          for column in 0..<3 {
            rain_odin_scale_plate(
              sink,
              side * (0.105F + Float::from_int(column) * 0.062F),
              1.315F - Float::from_int(row) * 0.092F,
              0.238F - Float::from_int(column) * 0.018F,
              0.058F,
              0.078F,
            )
          }
        }
      }
      for side in [-1.0F, 1.0F] {
        for layer in 0..<3 {
          rain_odin_pauldron(sink, side, layer)
        }
        rain_odin_hose(
          sink,
          if side < 0.0F {
            [
              s_v(-0.40F, 1.34F, 0.0F),
              s_v(-0.56F, 1.03F, 0.20F),
              s_v(-0.30F, 0.88F, 0.48F),
            ]
          } else {
            [
              s_v(0.40F, 1.34F, 0.0F),
              s_v(0.62F, 1.02F, 0.16F),
              s_v(0.78F, 1.15F, 0.38F),
            ]
          },
          9,
          fn(t : Float) -> Float { 0.125F - t * 0.043F },
          11,
        )
        rain_odin_ball(
          sink,
          if side < 0.0F {
            s_v(-0.30F, 0.88F, 0.48F)
          } else {
            s_v(0.78F, 1.15F, 0.38F)
          },
          s_v(0.086F, 0.078F, 0.088F),
          12,
          8,
        )
        rain_odin_hose(
          sink,
          if side < 0.0F {
            [
              s_v(-0.40F, 1.01F, 0.27F),
              s_v(-0.35F, 0.94F, 0.38F),
              s_v(-0.30F, 0.89F, 0.47F),
            ]
          } else {
            [
              s_v(0.66F, 1.06F, 0.23F),
              s_v(0.73F, 1.11F, 0.32F),
              s_v(0.78F, 1.15F, 0.39F),
            ]
          },
          7,
          fn(t : Float) -> Float { 0.112F - t * 0.020F },
          10,
        )
        rain_odin_hose(
          sink,
          [
            s_v(side * 0.22F, 0.34F, 0.0F),
            s_v(side * 0.39F, 0.16F, 0.25F),
            s_v(side * 0.48F, 0.02F, 0.34F),
            s_v(side * 0.53F, -0.58F, 0.20F),
          ],
          11,
          fn(t : Float) -> Float { 0.15F - t * 0.055F },
          11,
        )
        rain_odin_ball(
          sink,
          s_v(side * 0.48F, 0.02F, 0.34F),
          s_v(0.125F, 0.12F, 0.13F),
          12,
          8,
        )
        rain_odin_loft_y(
          sink,
          [
            (-0.025F, side * 0.480F, 0.330F, 0.132F, 0.142F),
            (-0.180F, side * 0.500F, 0.285F, 0.120F, 0.130F),
            (-0.360F, side * 0.518F, 0.240F, 0.102F, 0.112F),
            (-0.520F, side * 0.530F, 0.205F, 0.088F, 0.098F),
          ],
          16,
          power=4,
        )
        rain_odin_loft_z(
          sink,
          [
            (-0.120F, side * 0.530F, -0.545F, 0.102F, 0.068F),
            (-0.020F, side * 0.535F, -0.560F, 0.128F, 0.078F),
            (0.120F, side * 0.535F, -0.575F, 0.120F, 0.070F),
            (0.235F, side * 0.530F, -0.585F, 0.086F, 0.052F),
          ],
          12,
          power=4,
        )
      }
      let helm_sections : Array[(Float, Float, Float)] = [
        (1.710F, 0.165F, 0.165F),
        (1.840F, 0.192F, 0.185F),
        (1.980F, 0.200F, 0.190F),
        (2.090F, 0.180F, 0.172F),
        (2.180F, 0.142F, 0.138F),
        (2.245F, 0.072F, 0.070F),
      ]
      let helm_rings : Array[Array[Vec3F]] = []
      let helm_backs : Array[Vec3F] = []
      for (y, width, depth) in helm_sections {
        let ring : Array[Vec3F] = []
        for column in 0..<15 {
          let angle = 0.60F + 5.0831853F * Float::from_int(column) / 14.0F
          ring.push(s_v(width * s_sin(angle), y, depth * s_cos(angle)))
        }
        helm_rings.push(ring)
        helm_backs.push(s_v(0.0F, y, -0.05F))
      }
      s_loft(
        sink,
        helm_rings,
        helm_backs,
        false,
        rain_odin_path_uv(helm_sections.length(), 15),
      )
      for side in [-1.0F, 1.0F] {
        let cheek_rings : Array[Array[Vec3F]] = []
        let cheek_backs : Array[Vec3F] = []
        for row in 0..<4 {
          let ring : Array[Vec3F] = []
          for column in 0..<3 {
            let across = Float::from_int(column) / 2.0F
            ring.push(
              s_v(
                side *
                (0.118F + across * 0.040F + Float::from_int(row) * 0.006F),
                2.045F - Float::from_int(row) * 0.072F,
                0.142F + across * 0.038F - Float::from_int(row) * 0.010F,
              ),
            )
          }
          cheek_rings.push(ring)
          cheek_backs.push(s_v(side * 0.11F, 1.94F, 0.05F))
        }
        s_loft(sink, cheek_rings, cheek_backs, false, rain_odin_path_uv(4, 3))
      }
      let mask_sections : Array[(Float, Float, Float)] = [
        (1.725F, 0.092F, 0.158F),
        (1.790F, 0.132F, 0.180F),
        (1.875F, 0.152F, 0.202F),
        (1.965F, 0.150F, 0.212F),
        (2.045F, 0.136F, 0.196F),
        (2.115F, 0.116F, 0.170F),
        (2.165F, 0.092F, 0.148F),
      ]
      let mask_rings : Array[Array[Vec3F]] = []
      let mask_backs : Array[Vec3F] = []
      for (y, width, base_z) in mask_sections {
        let ring : Array[Vec3F] = []
        for column in 0..<9 {
          let across = Float::from_int(column) / 8.0F * 2.0F - 1.0F
          let plane = (1.0F - across * across) * 0.032F
          let ridge = (1.0F - s_abs(across)) * 0.018F
          ring.push(s_v(across * width, y, base_z + plane + ridge))
        }
        mask_rings.push(ring)
        mask_backs.push(s_v(0.0F, y, -0.05F))
      }
      s_loft(
        sink,
        mask_rings,
        mask_backs,
        false,
        rain_odin_path_uv(mask_sections.length(), 9),
      )
    },
    capacity=3200,
  )
}

///|
fn rain_odin_gold_mesh(state : AppState) -> Int32 {
  s_sink_upload(
    state,
    "rain-odin-gold",
    fn(sink : MeshSink) {
      rain_odin_loft_y(
        sink,
        [
          (0.585F, 0.0F, 0.0F, 0.335F, 0.24F),
          (0.625F, 0.0F, 0.0F, 0.35F, 0.25F),
          (0.665F, 0.0F, 0.0F, 0.335F, 0.24F),
        ],
        24,
        power=4,
      )
      rain_odin_hose(
        sink,
        [
          s_v(-0.22F, 1.385F, 0.228F),
          s_v(0.0F, 1.205F, 0.268F),
          s_v(0.22F, 1.385F, 0.228F),
        ],
        11,
        fn(t : Float) -> Float { 0.008F + s_sin(t * 3.1415927F) * 0.003F },
        7,
      )
      rain_odin_loop(
        sink,
        s_v(0.0F, 1.490F, 0.232F),
        s_v(1.0F, 0.0F, 0.0F),
        s_v(0.0F, 1.0F, 0.0F),
        0.102F,
        0.128F,
        0.008F,
        4,
      )
      for y in [0.72F, 0.86F, 1.00F] {
        rain_odin_ball(
          sink,
          s_v(0.0F, y, 0.252F),
          s_v(0.018F, 0.018F, 0.012F),
          8,
          6,
        )
      }
      for side in [-1.0F, 1.0F] {
        rain_odin_hose(
          sink,
          [
            s_v(side * 0.31F, 1.42F, 0.145F),
            s_v(side * 0.28F, 1.12F, 0.225F),
            s_v(side * 0.21F, 0.72F, 0.205F),
          ],
          9,
          fn(_t : Float) -> Float { 0.011F },
          7,
        )
        for layer in 0..<3 {
          let edge : Array[Vec3F] = []
          for column in 0..<11 {
            edge.push(rain_odin_pauldron_point(side, layer, 4, column))
          }
          rain_odin_hose(sink, edge, 11, fn(_t : Float) -> Float { 0.008F }, 5)
          let rib : Array[Vec3F] = []
          for row in 0..<5 {
            rib.push(rain_odin_pauldron_point(side, layer, row, 5))
          }
          rain_odin_hose(sink, rib, 6, fn(_t : Float) -> Float { 0.006F }, 5)
          for column in [2, 8] {
            let point = rain_odin_pauldron_point(side, layer, 2, column)
            s_disc(
              sink,
              vector_add(point, s_v(side * 0.006F, 0.0F, 0.0F)),
              s_v(side, 0.0F, 0.0F),
              0.0F,
              0.011F,
              6,
              fn(i : Int32, j : Int32) {
                (Float::from_int(j) / 2.0F, Float::from_int(i) / 6.0F)
              },
            )
          }
        }
        rain_odin_loop(
          sink,
          if side < 0.0F {
            s_v(-0.315F, 0.925F, 0.435F)
          } else {
            s_v(0.755F, 1.125F, 0.355F)
          },
          s_v(1.0F, 0.0F, 0.0F),
          s_v(0.0F, 1.0F, 0.0F),
          0.096F,
          0.088F,
          0.008F,
          16,
        )
        rain_odin_hose(
          sink,
          [
            s_v(side * 0.480F, 0.055F, 0.472F),
            s_v(side * 0.500F, -0.180F, 0.417F),
            s_v(side * 0.518F, -0.360F, 0.354F),
            s_v(side * 0.530F, -0.520F, 0.303F),
          ],
          9,
          fn(t : Float) -> Float { 0.011F - t * 0.003F },
          7,
        )
        rain_odin_hose(
          sink,
          [
            s_v(side * 0.17F, 2.015F, -0.005F),
            s_v(side * 0.34F, 2.16F, -0.06F),
            s_v(side * 0.52F, 2.17F, -0.15F),
            s_v(side * 0.61F, 2.08F, -0.22F),
          ],
          10,
          fn(t : Float) -> Float { 0.034F * (1.0F - t) + 0.004F },
          9,
        )
        s_disc(
          sink,
          s_v(side * 0.53F, -0.50F, 0.20F),
          s_v(0.0F, 1.0F, 0.0F),
          0.088F,
          0.108F,
          14,
          fn(i : Int32, j : Int32) {
            (Float::from_int(j) / 2.0F, Float::from_int(i) / 14.0F)
          },
        )
      }
      rain_odin_hose(
        sink,
        [
          s_v(-0.15F, 2.075F, 0.165F),
          s_v(0.0F, 2.095F, 0.205F),
          s_v(0.15F, 2.075F, 0.165F),
        ],
        8,
        fn(_t : Float) -> Float { 0.014F },
        8,
      )
      for side in [-1.0F, 1.0F] {
        rain_odin_hose(
          sink,
          [
            s_v(side * 0.170F, 2.030F, 0.150F),
            s_v(side * 0.182F, 1.930F, 0.168F),
            s_v(side * 0.164F, 1.820F, 0.142F),
          ],
          8,
          fn(t : Float) -> Float { 0.010F - t * 0.002F },
          7,
        )
        rain_odin_loop(
          sink,
          s_v(side * 0.145F, 2.105F, -0.005F),
          s_v(0.0F, 0.0F, 1.0F),
          s_v(0.0F, 1.0F, 0.0F),
          0.052F,
          0.062F,
          0.008F,
          12,
        )
      }
      rain_odin_hose(
        sink,
        [
          s_v(0.0F, 2.075F, 0.21F),
          s_v(0.0F, 1.96F, 0.225F),
          s_v(0.0F, 1.79F, 0.21F),
        ],
        7,
        fn(t : Float) -> Float { 0.023F - t * 0.008F },
        8,
      )
      rain_odin_ball(
        sink,
        s_v(0.0F, 1.49F, 0.215F),
        s_v(0.075F, 0.075F, 0.035F),
        14,
        9,
      )
      s_disc(
        sink,
        s_v(0.0F, 0.625F, 0.255F),
        s_v(0.0F, 0.0F, 1.0F),
        0.038F,
        0.068F,
        16,
        fn(i : Int32, j : Int32) {
          (Float::from_int(j) / 2.0F, Float::from_int(i) / 16.0F)
        },
      )
    },
    capacity=2800,
  )
}

///|
fn rain_odin_emissive_mesh(state : AppState) -> Int32 {
  s_sink_upload(
    state,
    "rain-odin-emissive",
    fn(sink : MeshSink) {
      rain_odin_hose(
        sink,
        [
          s_v(-0.125F, 1.975F, 0.211F),
          s_v(0.0F, 1.99F, 0.222F),
          s_v(0.125F, 1.975F, 0.211F),
        ],
        8,
        fn(_t : Float) -> Float { 0.008F },
        7,
      )
      rain_odin_line(
        sink,
        s_v(0.0F, 1.31F, 0.258F),
        s_v(0.0F, 0.91F, 0.258F),
        0.006F,
      )
      rain_odin_line(
        sink,
        s_v(0.0F, 1.22F, 0.260F),
        s_v(-0.105F, 1.10F, 0.252F),
        0.006F,
      )
      rain_odin_line(
        sink,
        s_v(0.0F, 1.22F, 0.260F),
        s_v(0.105F, 1.10F, 0.252F),
        0.006F,
      )
      rain_odin_line(
        sink,
        s_v(0.0F, 1.01F, 0.260F),
        s_v(-0.075F, 0.92F, 0.255F),
        0.005F,
      )
      rain_odin_line(
        sink,
        s_v(0.0F, 1.01F, 0.260F),
        s_v(0.075F, 0.92F, 0.255F),
        0.005F,
      )
      rain_odin_ball(
        sink,
        s_v(0.0F, 2.155F, 0.145F),
        s_v(0.026F, 0.032F, 0.020F),
        12,
        8,
      )
      for side in [-1.0F, 1.0F] {
        rain_odin_rune(sink, side * 0.165F, 1.345F, 0.270F, 0.036F, side)
        rain_odin_rune(sink, side * 0.150F, 1.115F, 0.262F, 0.030F, -side)
        rain_odin_rune(sink, side * 0.072F, 2.090F, 0.238F, 0.026F, side)
        rain_odin_rune(sink, side * 0.420F, 1.455F, 0.255F, 0.030F, side)
      }
    },
    capacity=520,
  )
}

///|
fn rain_odin_cloak_point(t : Float, across : Float, offset : Float) -> Vec3F {
  let width = 0.345F + t * 0.535F
  let fold = s_sin(across * 18.8495559F + t * 2.2F) * (0.018F + t * 0.068F) +
    s_sin(across * 9.4247780F - t * 1.8F) * (0.008F + t * 0.018F)
  let t2 = t * t
  let hem = s_cos(across * 12.5663706F + 0.35F) * 0.092F * t2 * t2
  let billow = s_sin(t * 3.1415927F) * 0.052F
  let side_curl = across * across * across * across * t * 0.085F
  s_v(
    across * width * (1.0F + s_sin(t * 3.1415927F) * 0.025F),
    -1.980F * t + hem - across * t * 0.025F,
    -0.060F -
    t * 0.740F +
    billow +
    fold +
    across * across * 0.140F +
    side_curl +
    offset,
  )
}

///|
fn rain_odin_cloak_mesh(state : AppState) -> Int32 {
  s_sink_upload(
    state,
    "rain-odin-cloak",
    fn(sink : MeshSink) {
      for layer in 0..<2 {
        let offset = if layer == 0 { -0.010F } else { 0.010F }
        let rings : Array[Array[Vec3F]] = []
        let backs : Array[Vec3F] = []
        for row in 0..<15 {
          let t = Float::from_int(row) / 14.0F
          let ring : Array[Vec3F] = []
          for column in 0..<21 {
            let across = Float::from_int(column) / 20.0F * 2.0F - 1.0F
            ring.push(rain_odin_cloak_point(t, across, offset))
          }
          rings.push(ring)
          backs.push(
            s_v(0.0F, -2.02F * t, if layer == 0 { 1.0F } else { -1.0F }),
          )
        }
        s_loft(sink, rings, backs, false, rain_odin_path_uv(15, 21))
      }
      rain_odin_hose(
        sink,
        [
          s_v(-0.34F, 0.010F, -0.020F),
          s_v(-0.22F, 0.060F, -0.140F),
          s_v(0.0F, 0.080F, -0.180F),
          s_v(0.22F, 0.060F, -0.140F),
          s_v(0.34F, 0.010F, -0.020F),
        ],
        13,
        fn(t : Float) -> Float { 0.026F + s_sin(t * 3.1415927F) * 0.010F },
        9,
      )
    },
    capacity=900,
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
        for row in 0..<12 {
          let t = Float::from_int(row) / 11.0F
          points.push(rain_odin_cloak_point(t, side, -0.014F))
        }
        rain_odin_hose(sink, points, 17, fn(_t : Float) -> Float { 0.010F }, 6)
      }
      for band in [0.955F, 1.0F] {
        let hem_points : Array[Vec3F] = []
        for column in 0..<21 {
          let across = Float::from_int(column) / 20.0F * 2.0F - 1.0F
          hem_points.push(rain_odin_cloak_point(band, across, -0.016F))
        }
        rain_odin_hose(
          sink,
          hem_points,
          29,
          fn(_t : Float) -> Float { 0.010F },
          6,
        )
      }
      for index in 0..<7 {
        let across = -0.86F + Float::from_int(index) * 0.286F
        let point = rain_odin_cloak_point(0.975F, across, -0.026F)
        rain_odin_loop(
          sink,
          point,
          s_v(1.0F, 0.0F, 0.0F),
          s_v(0.0F, 1.0F, 0.0F),
          0.018F,
          0.026F,
          0.005F,
          4,
        )
      }
    },
    capacity=1100,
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
fn rain_odin_helm_wings_mesh(state : AppState) -> Int32 {
  s_sink_upload(state, "rain-odin-helm-wings", fn(sink : MeshSink) {
    for side in [-1.0F, 1.0F] {
      for index in 0..<4 {
        rain_odin_feather(
          sink,
          s_v(side * 0.125F, 2.105F + Float::from_int(index) * 0.020F, -0.010F),
          s_v(
            side * (0.420F + Float::from_int(index) * 0.105F),
            2.185F + Float::from_int(index) * 0.118F,
            -0.020F - Float::from_int(index) * 0.012F,
          ),
          0.070F - Float::from_int(index) * 0.007F,
          0.014F,
        )
      }
      rain_odin_feather(
        sink,
        s_v(side * 0.110F, 2.160F, -0.030F),
        s_v(side * 0.360F, 2.480F, -0.055F),
        0.082F,
        0.016F,
      )
    }
    rain_odin_feather(
      sink,
      s_v(0.0F, 2.160F, -0.025F),
      s_v(0.0F, 2.700F, -0.045F),
      0.074F,
      0.020F,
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
  let tack = rain_mesh_part(
    state,
    horse,
    rain_odin_horse_tack_mesh(state),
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
  let legs = steed.legs
  let root = rain_root(state, s_v(0.0F, 1.56F, -0.02F), "God_Odin")
  engine_do(state, "parent", [to_js(root), to_js(horse)])
  let underlay = rain_mesh_part(
    state,
    root,
    rain_odin_underlay_mesh(state),
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0x0B1320,
    "God_Odin_Underlay",
  )
  rain_odin_material(state, underlay, "cloth", 0.01F, 0.92F, uv_scale=3.0F)
  let armor = rain_mesh_part(
    state,
    root,
    rain_odin_armor_mesh(state),
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0x111927,
    "God_Odin_Armor",
  )
  rain_odin_material(
    state,
    armor,
    "armor",
    0.86F,
    0.35F,
    clearcoat=0.16F,
    uv_scale=2.5F,
  )
  let gold = rain_mesh_part(
    state,
    root,
    rain_odin_gold_mesh(state),
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0xA8792D,
    "God_Odin_Gold",
  )
  rain_odin_material(
    state,
    gold,
    "gold",
    0.92F,
    0.25F,
    emissive=0.05F,
    uv_scale=3.0F,
  )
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
  let embers = rain_mesh_part(
    state,
    root,
    rain_odin_emissive_mesh(state),
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0xD8A84A,
    "God_Odin_Runes",
  )
  s_mat(state, embers, 0.24F, 0.22F, emissive=2.2F)
  let cloak = rain_root(state, s_v(0.0F, 1.44F, -0.16F), "God_Odin_CloakPivot")
  engine_do(state, "parent", [to_js(cloak), to_js(root)])
  let cloak_mesh = rain_mesh_part(
    state,
    cloak,
    rain_odin_cloak_mesh(state),
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0x0A111C,
    "God_Odin_Cloak",
  )
  rain_odin_material(state, cloak_mesh, "cloth", 0.01F, 0.93F, uv_scale=2.0F)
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
  let spear = rain_root(state, s_v(0.80F, 1.16F, 0.40F), "Prop_Gungnir")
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
    legs,
    spear,
    steed_neck: steed.neck,
    steed_head: steed.head,
    steed_tail: steed.tail,
  }
}
