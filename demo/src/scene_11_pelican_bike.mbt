///|
// The bicycle. Everything that does not move is two static meshes, one painted
// (with the saddle, basket, grips and chain) and one chrome, so each gets its
// own material; the tyres, rims, cranks and pedals are entities on tracks. It is
// all built with the bird's loft builder and reads the small ramp atlas.

///|
// uv on one ramp of the small atlas; t runs along the ramp
fn pel_row_uv(row : Int32, t : Float) -> (Float, Float) {
  (
    (0.5F + s_clamp01(t) * 127.0F) / 128.0F,
    Float::from_int(row * 4 + 2) / 64.0F,
  )
}

///|
// a tube round a polyline. The ramp's t follows the light from above, so a
// tube keeps some form where no light reaches.
fn pel_sink_hose(
  sink : MeshSink,
  points : Array[Vec3F],
  radii : Array[Float],
  sides : Int32,
  row : Int32,
) -> Unit {
  let last = points.length() - 1
  s_hose(sink, points, radii, sides, fn(i : Int32, j : Int32) {
    let angle = 6.2831853F * Float::from_int(j) / Float::from_int(sides)
    pel_row_uv(
      row,
      0.55F +
      0.4F * (0.5F + 0.5F * s_cos(angle)) +
      0.08F * Float::from_int(i) / Float::from_int(last),
    )
  })
}

///|
// a straight tube between two points
fn pel_sink_rod(
  sink : MeshSink,
  from : Vec3F,
  to : Vec3F,
  radius : Float,
  sides : Int32,
  row : Int32,
) -> Unit {
  pel_sink_hose(sink, [from, to], [radius, radius], sides, row)
}

///|
// a flat ring (a disc when `inner` is 0) round an axis, both faces, in one
// colour of the ramp atlas
fn pel_sink_disc(
  sink : MeshSink,
  centre : Vec3F,
  axis : Vec3F,
  inner : Float,
  outer : Float,
  sides : Int32,
  row : Int32,
) -> Unit {
  s_disc(sink, centre, axis, inner, outer, sides, fn(_i : Int32, _j : Int32) {
    pel_row_uv(row, 0.7F)
  })
}

///|
// a mudguard over a wheel, its faces in two colours of the ramp atlas
fn pel_sink_fender(
  sink : MeshSink,
  axle : Vec3F,
  radius : Float,
  from : Float,
  to : Float,
  half : Float,
  row : Int32,
) -> Unit {
  s_fender(sink, axle, radius, from, to, half, fn(_i : Int32, j : Int32) {
    pel_row_uv(row, if j == 1 { 0.95F } else { 0.55F })
  })
}

///|
// a closed walk round a rounded rectangle in the xz plane at height y: `steps`
// points round each corner and along each side
fn pel_rounded_rect(
  centre_x : Float,
  y : Float,
  half_x : Float,
  half_z : Float,
  corner : Float,
  steps : Int32,
) -> Array[Vec3F] {
  // the centre and start angle of each corner, going round from the +x +z one
  let arcs = [
    (centre_x + half_x - corner, half_z - corner, 0.0F),
    (centre_x - half_x + corner, half_z - corner, 1.5707963F),
    (centre_x - half_x + corner, -half_z + corner, 3.1415927F),
    (centre_x + half_x - corner, -half_z + corner, 4.712389F),
  ]
  let path : Array[Vec3F] = []
  for index in 0..<4 {
    let (cx, cz, start) = arcs[index]
    for k in 0..<steps {
      let angle = start +
        1.5707963F * Float::from_int(k) / Float::from_int(steps)
      path.push(s_v(cx + corner * s_cos(angle), y, cz + corner * s_sin(angle)))
    }
    let end = start + 1.5707963F
    let from = s_v(cx + corner * s_cos(end), y, cz + corner * s_sin(end))
    let (nx, nz, nstart) = arcs[(index + 1) % 4]
    let to = s_v(nx + corner * s_cos(nstart), y, nz + corner * s_sin(nstart))
    for k in 1..<steps {
      path.push(s_lerp(from, to, Float::from_int(k) / Float::from_int(steps)))
    }
  }
  path.push(path[0])
  path
}

///|
// the saddle: rings from the nose to a rounded rear, flatter underneath
fn pel_bike_saddle(sink : MeshSink) -> Unit {
  let profile : Array[(Float, Float, Float)] = [
    (-0.05F, 0.0F, 0.0F),
    (-0.045F, 0.013F, 0.011F),
    (-0.10F, 0.032F, 0.016F),
    (-0.17F, 0.062F, 0.020F),
    (-0.24F, 0.088F, 0.023F),
    (-0.31F, 0.102F, 0.023F),
    (-0.355F, 0.097F, 0.021F),
    (-0.385F, 0.068F, 0.015F),
    (-0.40F, 0.0F, 0.0F),
  ]
  let rings : Array[Array[Vec3F]] = []
  let backs : Array[Vec3F] = []
  for entry in profile {
    let (x, half, tall) = entry
    let centre = s_v(x, 0.932F - (x + 0.05F) * 0.05F, 0.0F)
    let ring : Array[Vec3F] = []
    for j in 0..<12 {
      let theta = 6.2831853F * Float::from_int(j) / 12.0F
      let c = s_cos(theta)
      ring.push(
        s_v(
          x,
          centre.y + tall * c * (if c > 0.0F { 1.0F } else { 0.6F }),
          half * s_sin(theta),
        ),
      )
    }
    rings.push(ring)
    backs.push(centre)
  }
  s_loft(sink, rings, backs, true, fn(_i : Int32, j : Int32) {
    let theta = 6.2831853F * Float::from_int(j) / 12.0F
    pel_row_uv(PEL_ROW_LEATHER, 0.4F + 0.55F * (0.5F + 0.5F * s_cos(theta)))
  })
}

///|
// a fish diving head first into the basket, its forked tail in the air
fn pel_bike_fish(sink : MeshSink, root : Vec3F, lean : Vec3F) -> Unit {
  let along = vector_normalize(lean)
  let flat = vector_normalize(vector_cross(along, s_v(0.0F, 1.0F, 0.0F)))
  let wide = vector_normalize(vector_cross(flat, along))
  let reach = [-0.06F, 0.0F, 0.04F, 0.08F, 0.115F, 0.14F]
  let size = [0.012F, 0.024F, 0.034F, 0.031F, 0.020F, 0.008F]
  let rings : Array[Array[Vec3F]] = []
  let backs : Array[Vec3F] = []
  for k in 0..<6 {
    let centre = vector_add(root, vector_scale(along, reach[k]))
    let ring : Array[Vec3F] = []
    for j in 0..<8 {
      let theta = 6.2831853F * Float::from_int(j) / 8.0F
      ring.push(
        vector_add(
          centre,
          vector_add(
            vector_scale(wide, size[k] * s_cos(theta)),
            vector_scale(flat, 0.45F * size[k] * s_sin(theta)),
          ),
        ),
      )
    }
    rings.push(ring)
    backs.push(centre)
  }
  let uv = fn(_i : Int32, j : Int32) -> (Float, Float) {
    let theta = 6.2831853F * Float::from_int(j) / 8.0F
    pel_row_uv(PEL_ROW_FISH, 0.3F + 0.65F * (0.5F + 0.5F * s_cos(theta)))
  }
  s_loft(sink, rings, backs, true, uv)
  // the tail: two spikes in the plane of the fish's width
  let at = fn(d : Float, w : Float) -> Vec3F {
    vector_add(vector_add(root, vector_scale(along, d)), vector_scale(wide, w))
  }
  let tail = [
    [at(0.13F, -0.007F), at(0.13F, 0.0F), at(0.13F, 0.007F)],
    [at(0.22F, -0.05F), at(0.175F, 0.0F), at(0.22F, 0.05F)],
  ]
  let front : Array[Vec3F] = []
  let back : Array[Vec3F] = []
  for _ in 0..<2 {
    front.push(vector_add(root, flat))
    back.push(vector_sub(root, flat))
  }
  s_loft(sink, tail, back, false, uv)
  s_loft(sink, tail, front, false, uv)
}

///|
// a rolled-wicker basket ahead of the handlebar: five coils of a rounded
// rectangle that tapers toward the bottom, lashed by stakes at its corners
fn pel_bike_basket(sink : MeshSink) -> Unit {
  let centre_x = 0.635F
  let radii : Array[Float] = []
  for level in 0..<5 {
    let s = Float::from_int(level) / 4.0F
    let path = pel_rounded_rect(
      centre_x,
      0.935F + 0.215F * s,
      0.125F + 0.035F * s,
      0.112F + 0.040F * s,
      0.05F,
      3,
    )
    radii.clear()
    for _ in 0..<path.length() {
      radii.push(0.026F)
    }
    pel_sink_hose(sink, path, radii, 5, PEL_ROW_WICKER)
  }
  // stakes down the four corners
  let signs = [(1.0F, 1.0F), (-1.0F, 1.0F), (-1.0F, -1.0F), (1.0F, -1.0F)]
  for sign in signs {
    let (dx, dz) = sign
    pel_sink_rod(
      sink,
      s_v(centre_x + dx * 0.15F, 0.935F, dz * 0.137F),
      s_v(centre_x + dx * 0.185F, 1.17F, dz * 0.177F),
      0.008F,
      5,
      PEL_ROW_WICKER,
    )
  }
  pel_sink_disc(
    sink,
    s_v(centre_x, 0.935F, 0.0F),
    s_v(0.0F, 1.0F, 0.0F),
    0.0F,
    0.15F,
    16,
    PEL_ROW_WICKER,
  )
}

///|
// the teal frame with everything that is painted, leather, wicker or rubber
fn pel_bike_painted(sink : MeshSink) -> Unit {
  let bb = s_v(0.0F, 0.30F, 0.0F)
  let seat = s_v(-0.17F, 0.90F, 0.0F)
  let head_top = s_v(0.355F, 1.00F, 0.0F)
  let head_bottom = s_v(0.405F, 0.77F, 0.0F)
  pel_sink_rod(sink, bb, seat, 0.021F, 10, PEL_ROW_TEAL)
  pel_sink_rod(sink, seat, head_top, 0.019F, 10, PEL_ROW_TEAL)
  pel_sink_rod(sink, bb, head_bottom, 0.024F, 10, PEL_ROW_TEAL)
  pel_sink_rod(sink, head_bottom, head_top, 0.029F, 10, PEL_ROW_TEAL)
  for side in [1.0F, -1.0F] {
    pel_sink_rod(
      sink,
      s_v(-0.17F, 0.88F, 0.02F * side),
      s_v(-0.52F, 0.36F, 0.045F * side),
      0.012F,
      8,
      PEL_ROW_TEAL,
    )
    pel_sink_rod(
      sink,
      s_v(0.0F, 0.30F, 0.03F * side),
      s_v(-0.52F, 0.36F, 0.045F * side),
      0.012F,
      8,
      PEL_ROW_TEAL,
    )
    pel_sink_hose(
      sink,
      [
        s_v(0.375F, 1.08F, 0.2F * side),
        s_v(0.375F, 1.08F, 0.235F * side),
        s_v(0.375F, 1.08F, 0.262F * side),
        s_v(0.375F, 1.08F, 0.272F * side),
      ],
      [0.014F, 0.0175F, 0.0170F, 0.010F],
      10,
      PEL_ROW_DARK,
    )
  }
  pel_sink_rod(
    sink,
    s_v(0.0F, 0.40F, 0.062F),
    s_v(-0.52F, 0.425F, 0.062F),
    0.0055F,
    6,
    PEL_ROW_DARK,
  )
  pel_sink_rod(
    sink,
    s_v(0.0F, 0.20F, 0.062F),
    s_v(-0.52F, 0.295F, 0.062F),
    0.0055F,
    6,
    PEL_ROW_DARK,
  )
  pel_bike_saddle(sink)
  pel_bike_basket(sink)
  pel_bike_fish(sink, s_v(0.60F, 1.15F, -0.045F), s_v(0.30F, 0.92F, -0.25F))
  pel_bike_fish(sink, s_v(0.685F, 1.15F, 0.05F), s_v(0.16F, 0.95F, 0.26F))
}

///|
// fork, bars, mudguards, chain wheel and lamp: everything that is steel
fn pel_bike_chrome(sink : MeshSink) -> Unit {
  let front = s_v(0.52F, 0.36F, 0.0F)
  let rear = s_v(-0.52F, 0.36F, 0.0F)
  pel_sink_rod(
    sink,
    s_v(-0.17F, 0.90F, 0.0F),
    s_v(-0.19F, 0.95F, 0.0F),
    0.012F,
    8,
    PEL_ROW_STEEL,
  )
  pel_sink_rod(
    sink,
    s_v(0.355F, 1.00F, 0.0F),
    s_v(0.375F, 1.08F, 0.0F),
    0.014F,
    8,
    PEL_ROW_STEEL,
  )
  pel_sink_hose(
    sink,
    [
      s_v(0.375F, 1.08F, -0.21F),
      s_v(0.375F, 1.08F, 0.0F),
      s_v(0.375F, 1.08F, 0.21F),
    ],
    [0.0125F, 0.0135F, 0.0125F],
    8,
    PEL_ROW_STEEL,
  )
  pel_sink_rod(
    sink,
    s_v(0.405F, 0.78F, -0.045F),
    s_v(0.405F, 0.78F, 0.045F),
    0.021F,
    8,
    PEL_ROW_STEEL,
  )
  for side in [1.0F, -1.0F] {
    pel_sink_hose(
      sink,
      [
        s_v(0.405F, 0.78F, 0.032F * side),
        s_v(0.437F, 0.62F, 0.038F * side),
        s_v(0.478F, 0.47F, 0.042F * side),
        s_v(0.52F, 0.36F, 0.045F * side),
      ],
      [0.015F, 0.014F, 0.0135F, 0.013F],
      8,
      PEL_ROW_STEEL,
    )
    // the basket hangs on two brackets off the bar
    pel_sink_rod(
      sink,
      s_v(0.375F, 1.06F, 0.07F * side),
      s_v(0.5F, 1.05F, 0.07F * side),
      0.006F,
      5,
      PEL_ROW_STEEL,
    )
  }
  pel_sink_fender(sink, front, 0.405F, 0.62F, 2.62F, 0.042F, PEL_ROW_STEEL)
  pel_sink_fender(sink, rear, 0.405F, 0.70F, 3.75F, 0.042F, PEL_ROW_STEEL)
  for axle in [front, rear] {
    pel_sink_rod(
      sink,
      vector_add(axle, s_v(0.0F, 0.0F, -0.062F)),
      vector_add(axle, s_v(0.0F, 0.0F, 0.062F)),
      0.008F,
      6,
      PEL_ROW_STEEL,
    )
  }
  pel_sink_disc(
    sink,
    s_v(0.0F, 0.30F, 0.062F),
    s_v(0.0F, 0.0F, 1.0F),
    0.0F,
    0.102F,
    22,
    PEL_ROW_STEEL,
  )
  pel_sink_disc(
    sink,
    s_v(-0.52F, 0.36F, 0.062F),
    s_v(0.0F, 0.0F, 1.0F),
    0.0F,
    0.065F,
    16,
    PEL_ROW_STEEL,
  )
  // the headlamp hangs off the fork crown
  pel_sink_hose(
    sink,
    [
      s_v(0.418F, 0.845F, 0.0F),
      s_v(0.438F, 0.845F, 0.0F),
      s_v(0.468F, 0.845F, 0.0F),
      s_v(0.492F, 0.845F, 0.0F),
    ],
    [0.020F, 0.036F, 0.040F, 0.037F],
    12,
    PEL_ROW_STEEL,
  )
}

///|
// a tyre round its own axle: the tread band of a torus and two tan sidewalls
fn pel_bike_tyre(sink : MeshSink) -> Unit {
  let major = 0.334F
  let minor = 0.026F
  let rings : Array[Array[Vec3F]] = []
  let backs : Array[Vec3F] = []
  for k in 0..<=40 {
    let angle = 6.2831853F * Float::from_int(k % 40) / 40.0F
    let radial = s_v(s_cos(angle), s_sin(angle), 0.0F)
    let ring : Array[Vec3F] = []
    for j in 0..<5 {
      let beta = -1.1868F + 2.3736F * Float::from_int(j) / 4.0F
      ring.push(
        vector_add(
          vector_scale(radial, major + minor * s_cos(beta)),
          s_v(0.0F, 0.0F, minor * s_sin(beta)),
        ),
      )
    }
    rings.push(ring)
    backs.push(vector_scale(radial, major))
  }
  s_loft(sink, rings, backs, false, fn(_i : Int32, j : Int32) {
    pel_row_uv(PEL_ROW_DARK, if j == 2 { 0.45F } else { 0.15F })
  })
  for side in [1.0F, -1.0F] {
    pel_sink_disc(
      sink,
      s_v(0.0F, 0.0F, 0.0205F * side),
      s_v(0.0F, 0.0F, 1.0F),
      0.320F,
      0.347F,
      40,
      PEL_ROW_TAN,
    )
  }
}

///|
// rim, hub and twenty-four spokes
fn pel_bike_rim(sink : MeshSink) -> Unit {
  let rings : Array[Array[Vec3F]] = []
  let backs : Array[Vec3F] = []
  for k in 0..<=40 {
    let angle = 6.2831853F * Float::from_int(k % 40) / 40.0F
    let radial = s_v(s_cos(angle), s_sin(angle), 0.0F)
    let ring : Array[Vec3F] = []
    for j in 0..<6 {
      let beta = 6.2831853F * Float::from_int(j) / 6.0F
      ring.push(
        vector_add(
          vector_scale(radial, 0.307F + 0.0095F * s_cos(beta)),
          s_v(0.0F, 0.0F, 0.0095F * s_sin(beta)),
        ),
      )
    }
    rings.push(ring)
    backs.push(vector_scale(radial, 0.307F))
  }
  s_loft(sink, rings, backs, true, fn(_i : Int32, _j : Int32) {
    pel_row_uv(PEL_ROW_STEEL, 0.85F)
  })
  pel_sink_hose(
    sink,
    [
      s_v(0.0F, 0.0F, -0.05F),
      s_v(0.0F, 0.0F, -0.03F),
      s_v(0.0F, 0.0F, 0.03F),
      s_v(0.0F, 0.0F, 0.05F),
    ],
    [0.010F, 0.020F, 0.020F, 0.010F],
    8,
    PEL_ROW_STEEL,
  )
  for side in [1.0F, -1.0F] {
    pel_sink_disc(
      sink,
      s_v(0.0F, 0.0F, 0.03F * side),
      s_v(0.0F, 0.0F, 1.0F),
      0.0F,
      0.028F,
      10,
      PEL_ROW_STEEL,
    )
  }
  for k in 0..<24 {
    let side = if k % 2 == 0 { 1.0F } else { -1.0F }
    let angle = 6.2831853F * Float::from_int(k) / 24.0F
    let lace = angle + 0.3F * side
    pel_sink_rod(
      sink,
      s_v(0.024F * s_cos(lace), 0.024F * s_sin(lace), 0.03F * side),
      s_v(0.30F * s_cos(angle), 0.30F * s_sin(angle), 0.0F),
      0.0032F,
      4,
      PEL_ROW_STEEL,
    )
  }
}

///|
// one crank arm along -x from the axle, with its boss; the pedal is its own
// entity and reaches in to the arm
fn pel_bike_crank(sink : MeshSink) -> Unit {
  pel_sink_hose(
    sink,
    [s_v(0.014F, 0.0F, 0.0F), s_v(-0.08F, 0.0F, 0.0F), s_v(-0.17F, 0.0F, 0.0F)],
    [0.014F, 0.011F, 0.009F],
    8,
    PEL_ROW_STEEL,
  )
  pel_sink_hose(
    sink,
    [s_v(0.0F, 0.0F, -0.012F), s_v(0.0F, 0.0F, 0.012F)],
    [0.023F, 0.023F],
    10,
    PEL_ROW_STEEL,
  )
  pel_sink_hose(
    sink,
    [s_v(-0.17F, 0.0F, -0.012F), s_v(-0.17F, 0.0F, 0.012F)],
    [0.014F, 0.014F],
    8,
    PEL_ROW_STEEL,
  )
}

///|
// The whole bicycle. The cranks turn twice in 180 ticks, the wheels three
// times (a 1.5 gear ratio), and the pedals and the bird's legs turn with the
// cranks.
fn pel_bike(state : AppState) -> Unit {
  let still = Vec3F::zero()
  let one = Vec3F::one()
  let white = 0xFFFFFF
  let atlas = pel_atlas(state)
  let painted = s_sink_upload(state, "pelican-bike-painted", pel_bike_painted)
  let chrome = s_sink_upload(state, "pelican-bike-chrome", pel_bike_chrome)
  let tyre = s_sink_upload(state, "pelican-tyre", pel_bike_tyre)
  let rim = s_sink_upload(state, "pelican-rim", pel_bike_rim)
  let crank = s_sink_upload(state, "pelican-crank", pel_bike_crank)
  let frame = s_spawn_mesh(
    state,
    painted,
    still,
    one,
    still,
    white,
    label="bicycle-frame",
  )
  let steel = s_spawn_mesh(
    state,
    chrome,
    still,
    one,
    still,
    white,
    label="bicycle-chrome",
  )
  for part in [frame, steel] {
    engine_do(state, "texture", [to_js(part), to_js(atlas)])
  }
  s_mat(state, frame, 0.05F, 0.42F, clearcoat=0.45F)
  s_mat(state, steel, 0.85F, 0.28F)
  let front_axle = s_v(0.52F, 0.36F, 0.0F)
  let rear_axle = s_v(-0.52F, 0.36F, 0.0F)
  let front_tyre = s_spawn_mesh(
    state,
    tyre,
    front_axle,
    one,
    still,
    white,
    label="front-wheel",
  )
  let rear_tyre = s_spawn_mesh(
    state,
    tyre,
    rear_axle,
    one,
    still,
    white,
    label="rear-wheel",
  )
  let front_rim = s_spawn_mesh(
    state,
    rim,
    front_axle,
    one,
    still,
    white,
    label="front-rim",
  )
  let rear_rim = s_spawn_mesh(
    state,
    rim,
    rear_axle,
    one,
    still,
    white,
    label="rear-rim",
  )
  for part in [front_tyre, rear_tyre] {
    engine_do(state, "texture", [to_js(part), to_js(atlas)])
    s_mat(state, part, 0.0F, 0.72F)
  }
  for part in [front_rim, rear_rim] {
    engine_do(state, "texture", [to_js(part), to_js(atlas)])
    s_mat(state, part, 0.9F, 0.25F)
  }
  // twelve turns of each wheel and eight of each crank over the whole loop: they are angle tracks,
  // so one track each turns as far as it likes and the part receives its orientation modulo a turn
  let wheel_turns = -75.398224F
  for
    (track, part) in [
      (1, front_tyre),
      (2, rear_tyre),
      (7, front_rim),
      (8, rear_rim),
    ] {
    s_track_keys(
      state,
      track,
      part,
      "rotation",
      "loop",
      "linear",
      PEL_LOOP,
      [s_key4(0.0F, 0.0F, 0.0F, 0.0F), s_key4(720.0F, 0.0F, 0.0F, wheel_turns)],
      angles=true,
    )
  }
  let crank_r = s_spawn_mesh(
    state,
    crank,
    s_v(0.0F, 0.30F, 0.085F),
    one,
    still,
    white,
    label="crank-arm-r",
  )
  let crank_l = s_spawn_mesh(
    state,
    crank,
    s_v(0.0F, 0.30F, -0.085F),
    one,
    still,
    white,
    label="crank-arm-l",
  )
  for part in [crank_r, crank_l] {
    engine_do(state, "texture", [to_js(part), to_js(atlas)])
    s_mat(state, part, 0.85F, 0.3F)
  }
  // the arm points down -x unrotated, so the right one starts half a turn round
  let crank_turns = -50.265482F
  s_track_keys(
    state,
    3,
    crank_r,
    "rotation",
    "loop",
    "linear",
    PEL_LOOP,
    [
      s_key4(0.0F, 0.0F, 0.0F, 3.1415927F),
      s_key4(720.0F, 0.0F, 0.0F, 3.1415927F + crank_turns),
    ],
    angles=true,
  )
  s_track_keys(
    state,
    4,
    crank_l,
    "rotation",
    "loop",
    "linear",
    PEL_LOOP,
    [s_key4(0.0F, 0.0F, 0.0F, 0.0F), s_key4(720.0F, 0.0F, 0.0F, crank_turns)],
    angles=true,
  )
  pel_pedal(state, 5, 1.0F, 0.0F)
  pel_pedal(state, 6, -1.0F, 3.1415927F)
  let lamp = s_spawn(
    state,
    "orb",
    s_v(0.496F, 0.845F, 0.0F),
    s_v(0.007F, 0.033F, 0.033F),
    still,
    0xFFF4D8,
    label="headlamp",
  )
  s_mat(state, lamp, 0.0F, 0.3F, emissive=3.0F)
  let tail = s_spawn(
    state,
    "orb",
    s_v(-0.865F, 0.575F, 0.0F),
    s_v(0.014F, 0.022F, 0.020F),
    still,
    0xFF2A1E,
    label="tail-light",
  )
  s_mat(state, tail, 0.0F, 0.3F, emissive=2.0F)
}
