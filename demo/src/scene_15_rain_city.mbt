///|
// The city round the viaduct. A tower's walls are quads of one mesh a facade kind, and their
// windows are read off maps that tile: one cell of a map is a bay of windows wide and a floor
// high (RAIN_CITY_BAY, RAIN_CITY_FLOOR), so a window keeps its size on every tower whatever the
// tower's, and each tower starts its map a whole number of cells in, so neighbours do not repeat.
// What stands on a tower (its cornice, ledges, piers, crown light, roof plant, antenna, beacon)
// and the podium at its foot are boxes in the chapter's static batches.
const RAIN_CITY_BAY : Float = 1.1F

///|
const RAIN_CITY_FLOOR : Float = 1.1F

///|
const RAIN_CITY_CELLS : Int32 = 8

///|
const RAIN_CITY_CELL : Int32 = 64

///|
const RAIN_CITY_SIZE : Int32 = 512

///|
const RAIN_CITY_KINDS : Int32 = 3

///|
const RAIN_CITY_STREET : Float = -6.0F

///|
priv struct RainCityTower {
  x : Float
  z : Float
  width : Float
  depth : Float
  height : Float
  kind : Int32
  seed : Int32
  near : Bool
}

///|
// the towers a side of the road carries: six near it on podiums, seven behind them, taller
fn rain_city_towers(side : Float) -> Array[RainCityTower] {
  let towers : Array[RainCityTower] = []
  let side_index = if side < 0.0F { 0 } else { 1 }
  for index in 0..<6 {
    let seed = 100 + side_index * 50 + index
    let z = -13.2F +
      Float::from_int(index) * 5.28F +
      (rain_hash(seed, 1, 6101) - 0.5F) * 0.5F
    let width = 3.3F + rain_hash(seed, 2, 6103) * 1.1F
    let depth = 3.7F + rain_hash(seed, 3, 6105) * 0.9F
    let offset = 9.3F + rain_hash(seed, 4, 6107) * 0.9F + width / 2.0F
    towers.push(RainCityTower::{
      x: side * offset,
      z,
      width,
      depth,
      height: 14.5F + rain_hash(seed, 5, 6109) * 6.0F,
      kind: (seed * 7 + index) % RAIN_CITY_KINDS,
      seed,
      near: true,
    })
  }
  for index in 0..<7 {
    let seed = 300 + side_index * 50 + index
    let z = -15.0F +
      Float::from_int(index) * 5.0F +
      (rain_hash(seed, 1, 6111) - 0.5F) * 0.7F
    let width = 3.5F + rain_hash(seed, 2, 6113) * 1.2F
    let depth = 3.3F + rain_hash(seed, 3, 6115) * 1.1F
    let offset = 12.6F + rain_hash(seed, 4, 6117) * 1.2F + width / 2.0F
    towers.push(RainCityTower::{
      x: side * offset,
      z,
      width,
      depth,
      height: 17.0F + rain_hash(seed, 5, 6119) * 5.5F,
      kind: (seed * 5 + index + 1) % RAIN_CITY_KINDS,
      seed,
      near: false,
    })
  }
  towers
}

///|
// one pixel of a facade kind's maps: albedo, emissive and normal, each 0..255
fn rain_city_pixel(
  kind : Int32,
  px : Int32,
  py : Int32,
  cell_x : Int32,
  cell_y : Int32,
) -> (Float, Float, Float, Float, Float, Float, Float, Float, Float) {
  let cell = cell_y * RAIN_CITY_CELLS + cell_x
  let grain = rain_hash(px + cell_x * 64, py + cell_y * 64, 6201 + kind) - 0.5F
  let streak = @core.tile_noise_smooth(
    Float::from_int(px + cell_x * 64) / Float::from_int(RAIN_CITY_SIZE),
    Float::from_int(py + cell_y * 64) / Float::from_int(RAIN_CITY_SIZE),
    64,
    4,
    6203 + kind,
  )
  let lit = rain_hash(kind, cell, 6205)
  let warm = rain_hash(kind, cell, 6207) < 0.55F
  let tone = rain_hash(kind, cell, 6209)
  let curtain = rain_hash(kind, cell, 6211)
  let mut ar = 0.0F
  let mut ag = 0.0F
  let mut ab = 0.0F
  let mut er = 0.0F
  let mut eg = 0.0F
  let mut eb = 0.0F
  let mut nx = 0.0F
  let mut ny = 0.0F
  match kind {
    // an office block: punched windows in panels, a mullion cross, a sill under each
    0 => {
      let panel = 1.0F - streak * 0.22F + grain * 0.10F
      ar = 40.0F * panel
      ag = 48.0F * panel
      ab = 61.0F * panel
      if py >= 8 && py < 48 && px >= 10 && px < 54 {
        let frame = px < 12 || px >= 52 || py < 10 || py >= 46
        let mullion = (px >= 31 && px < 33) || (py >= 27 && py < 29)
        let row = rain_hash(kind, cell_y, 6213)
        let lit_row = row < 0.62F
        if frame || mullion {
          ar = 44.0F + grain * 8.0F
          ag = 51.0F + grain * 8.0F
          ab = 62.0F + grain * 8.0F
        } else if lit_row && lit < 0.46F {
          let level = 0.72F + tone * 0.5F
          let half = if curtain < 0.3F && py > 30 { 0.35F } else { 1.0F }
          if warm {
            ar = 196.0F * level
            ag = 150.0F * level
            ab = 92.0F * level
            er = 255.0F * level * half
            eg = 190.0F * level * half
            eb = 112.0F * level * half
          } else {
            ar = 150.0F * level
            ag = 170.0F * level
            ab = 196.0F * level
            er = 182.0F * level * half
            eg = 212.0F * level * half
            eb = 246.0F * level * half
          }
        } else {
          let sky = 1.0F - Float::from_int(py - 10) / 36.0F
          ar = 9.0F + sky * 13.0F + grain * 4.0F
          ag = 13.0F + sky * 17.0F + grain * 4.0F
          ab = 21.0F + sky * 24.0F + grain * 5.0F
        }
        nx = if px < 12 { -0.82F } else if px >= 52 { 0.82F } else { 0.0F }
        ny = if py < 10 { 0.82F } else if py >= 46 { -0.82F } else { 0.0F }
      } else if py >= 48 && py < 51 && px >= 8 && px < 56 {
        ar = 52.0F + grain * 8.0F
        ag = 59.0F + grain * 8.0F
        ab = 70.0F + grain * 8.0F
        ny = -0.6F
      }
    }
    // a glass tower: a curtain wall, mullions at the cell's edges, a spandrel under the glass
    1 => {
      let mullion = px < 3 || py < 3 || px >= 61 || py >= 61
      let spandrel = py >= 48 && py < 61
      if mullion {
        ar = 30.0F + grain * 6.0F
        ag = 35.0F + grain * 6.0F
        ab = 43.0F + grain * 6.0F
        nx = if px < 3 { 0.7F } else if px >= 61 { -0.7F } else { 0.0F }
        ny = if py < 3 { -0.7F } else if py >= 61 { 0.7F } else { 0.0F }
      } else if spandrel {
        ar = 17.0F + grain * 4.0F
        ag = 22.0F + grain * 4.0F
        ab = 31.0F + grain * 5.0F
        ny = 0.75F
      } else {
        let row = rain_hash(kind, cell_y, 6215)
        let lit_row = row < 0.42F
        let sky = 1.0F - Float::from_int(py) / 48.0F
        if lit_row && lit < 0.86F {
          let level = 0.6F + tone * 0.45F
          let half = if curtain < 0.25F && py > 26 { 0.3F } else { 1.0F }
          if warm {
            ar = 176.0F * level
            ag = 156.0F * level
            ab = 118.0F * level
            er = 226.0F * level * half
            eg = 198.0F * level * half
            eb = 146.0F * level * half
          } else {
            ar = 142.0F * level
            ag = 166.0F * level
            ab = 196.0F * level
            er = 170.0F * level * half
            eg = 202.0F * level * half
            eb = 238.0F * level * half
          }
        } else {
          ar = 12.0F + sky * 26.0F + grain * 5.0F
          ag = 22.0F + sky * 34.0F + grain * 5.0F
          ab = 34.0F + sky * 44.0F + grain * 6.0F
        }
      }
    }
    // housing: two narrow windows a bay, a balcony slab on every floor, warm light, blinds
    _ => {
      let panel = 1.0F - streak * 0.2F + grain * 0.12F
      ar = 60.0F * panel
      ag = 56.0F * panel
      ab = 62.0F * panel
      let window = py >= 14 &&
        py < 44 &&
        ((px >= 8 && px < 30) || (px >= 34 && px < 56))
      if window {
        let frame = px < 10 ||
          (px >= 28 && px < 30) ||
          (px >= 34 && px < 36) ||
          px >= 54 ||
          py < 16 ||
          py >= 42
        if frame {
          ar = 62.0F + grain * 8.0F
          ag = 60.0F + grain * 8.0F
          ab = 64.0F + grain * 8.0F
        } else if lit < 0.5F {
          let level = 0.68F + tone * 0.5F
          let half = if curtain < 0.35F && py > 28 { 0.25F } else { 1.0F }
          if warm {
            ar = 214.0F * level
            ag = 160.0F * level
            ab = 98.0F * level
            er = 255.0F * level * half
            eg = 186.0F * level * half
            eb = 108.0F * level * half
          } else {
            ar = 160.0F * level
            ag = 176.0F * level
            ab = 196.0F * level
            er = 190.0F * level * half
            eg = 214.0F * level * half
            eb = 240.0F * level * half
          }
        } else {
          ar = 12.0F + grain * 4.0F
          ag = 16.0F + grain * 4.0F
          ab = 24.0F + grain * 5.0F
        }
        nx = if px < 10 || (px >= 34 && px < 36) {
          -0.8F
        } else if px >= 54 || (px >= 28 && px < 30) {
          0.8F
        } else {
          0.0F
        }
        ny = if py < 16 { 0.8F } else if py >= 42 { -0.8F } else { 0.0F }
      } else if py >= 48 {
        // the balcony: its top lit by the sky, its face in shade, a rail line at its edge
        if py < 51 {
          ar = 78.0F + grain * 10.0F
          ag = 76.0F + grain * 10.0F
          ab = 80.0F + grain * 10.0F
          ny = 0.9F
        } else if px >= 56 || px < 2 {
          ar = 66.0F
          ag = 64.0F
          ab = 68.0F
          nx = if px < 2 { -0.7F } else { 0.7F }
        } else {
          ar = 30.0F + grain * 6.0F
          ag = 29.0F + grain * 6.0F
          ab = 33.0F + grain * 6.0F
        }
      }
    }
  }
  (ar, ag, ab, er, eg, eb, nx, ny, 0.0F)
}

///|
fn rain_city_maps(kind : Int32) -> (JsUint8Array, JsUint8Array, JsUint8Array) {
  let side = RAIN_CITY_SIZE * RAIN_CITY_SIZE * 4
  let albedo = js_u8_array_new(side)
  let emissive = js_u8_array_new(side)
  let normal = js_u8_array_new(side)
  let mut at = 0
  for y in 0..<RAIN_CITY_SIZE {
    for x in 0..<RAIN_CITY_SIZE {
      let (ar, ag, ab, er, eg, eb, nx, ny, _) = rain_city_pixel(
        kind,
        x % RAIN_CITY_CELL,
        y % RAIN_CITY_CELL,
        x / RAIN_CITY_CELL,
        y / RAIN_CITY_CELL,
      )
      let nz = (1.0F - nx * nx - ny * ny).sqrt()
      u8_set(albedo, at, rain_byte(ar))
      u8_set(albedo, at + 1, rain_byte(ag))
      u8_set(albedo, at + 2, rain_byte(ab))
      u8_set(albedo, at + 3, 255)
      u8_set(emissive, at, rain_byte(er))
      u8_set(emissive, at + 1, rain_byte(eg))
      u8_set(emissive, at + 2, rain_byte(eb))
      u8_set(emissive, at + 3, 255)
      u8_set(normal, at, rain_byte(128.0F + nx * 127.0F))
      u8_set(normal, at + 1, rain_byte(128.0F + ny * 127.0F))
      u8_set(normal, at + 2, rain_byte(128.0F + nz * 127.0F))
      u8_set(normal, at + 3, 255)
      at += 4
    }
  }
  (albedo, emissive, normal)
}

///|
// the three maps of a facade kind, tiling
fn rain_city_textures(state : AppState, kind : Int32) -> (Int32, Int32, Int32) {
  let (albedo, emissive, normal) = rain_city_maps(kind)
  let names = ["albedo", "emissive", "normal"]
  let maps = [albedo, emissive, normal]
  let ids : Array[Int32] = []
  for index in 0..<3 {
    let map = maps[index]
    ids.push(
      s_upload_bytes_cached(
        state,
        "rain-city-\{kind}-\{names[index]}",
        RAIN_CITY_SIZE,
        RAIN_CITY_SIZE,
        @core.TEXTURE_WRAP_REPEAT,
        fn() -> JsUint8Array { map },
      ),
    )
  }
  (ids[0], ids[1], ids[2])
}

///|
// a wall of a tower: four vertices in the world, its normal out, its uv in tiles of the maps
fn rain_city_wall(
  sink : MeshSink,
  c0 : Vec3F,
  c1 : Vec3F,
  c2 : Vec3F,
  c3 : Vec3F,
  normal : Vec3F,
  u0 : Float,
  v0 : Float,
  u1 : Float,
  v1 : Float,
) -> Unit {
  let corners = [c0, c1, c2, c3]
  let uvs = [(u0, v0), (u0, v1), (u1, v1), (u1, v0)]
  let base = sink.cursor / 8
  for index in 0..<4 {
    let (u, v) = uvs[index]
    s_sink_vertex(sink, corners[index], normal, u, v)
  }
  s_sink_tri(sink, base, base + 1, base + 2)
  s_sink_tri(sink, base, base + 2, base + 3)
}

///|
// every wall of every tower of a facade kind, one mesh; the roof is the roof batch's
fn rain_city_walls(state : AppState, towers : Array[RainCityTower]) -> Unit {
  let tile = Float::from_int(RAIN_CITY_CELLS)
  for kind in 0..<RAIN_CITY_KINDS {
    let mesh = s_sink_upload(
      state,
      "rain-city-walls-\{kind}",
      fn(sink : MeshSink) {
        for tower in towers {
          if tower.kind != kind {
            continue
          }
          let shift_u = Float::from_int(
              (rain_hash(tower.seed, 7, 6217) * tile).to_int(),
            ) /
            tile
          let shift_v = Float::from_int(
              (rain_hash(tower.seed, 8, 6219) * tile).to_int(),
            ) /
            tile
          let half_w = tower.width / 2.0F
          let half_d = tower.depth / 2.0F
          let top = RAIN_CITY_STREET + tower.height
          let bays_z = tower.depth / RAIN_CITY_BAY / tile
          let bays_x = tower.width / RAIN_CITY_BAY / tile
          let floors = tower.height / RAIN_CITY_FLOOR / tile
          // the two faces along the road (±x), u along z, v up
          for side in [-1.0F, 1.0F] {
            let x = tower.x + side * half_w
            let face = if side < 0.0F {
              tower.z - half_d
            } else {
              tower.z + half_d
            }
            let face_far = if side < 0.0F {
              tower.z + half_d
            } else {
              tower.z - half_d
            }
            rain_city_wall(
              sink,
              s_v(x, RAIN_CITY_STREET, face),
              s_v(x, top, face),
              s_v(x, top, face_far),
              s_v(x, RAIN_CITY_STREET, face_far),
              s_v(side, 0.0F, 0.0F),
              shift_u,
              shift_v,
              shift_u + bays_z,
              shift_v + floors,
            )
          }
          // the two end faces (±z), u along x
          for side in [-1.0F, 1.0F] {
            let z = tower.z + side * half_d
            let face = if side < 0.0F {
              tower.x + half_w
            } else {
              tower.x - half_w
            }
            let face_far = if side < 0.0F {
              tower.x - half_w
            } else {
              tower.x + half_w
            }
            rain_city_wall(
              sink,
              s_v(face, RAIN_CITY_STREET, z),
              s_v(face, top, z),
              s_v(face_far, top, z),
              s_v(face_far, RAIN_CITY_STREET, z),
              s_v(0.0F, 0.0F, side),
              shift_u,
              shift_v,
              shift_u + bays_x,
              shift_v + floors,
            )
          }
        }
      },
      capacity=4096,
    )
    let (albedo, emissive, normal) = rain_city_textures(state, kind)
    let walls = s_spawn_mesh(
      state,
      mesh,
      Vec3F::zero(),
      Vec3F::one(),
      Vec3F::zero(),
      0xFFFFFF,
      label="rain-static-city-towers-\{kind}",
    )
    let glass = kind == 1
    s_mat(
      state,
      walls,
      if glass {
        0.22F
      } else {
        0.04F
      },
      if glass {
        0.36F
      } else {
        0.62F
      },
      emissive=0.62F,
      clearcoat=if glass { 0.55F } else { 0.18F },
    )
    engine_do(state, "specular", [
      to_js(walls),
      to_js(if glass { 0.9F } else { 0.5F }),
    ])
    engine_do(state, "texture", [to_js(walls), to_js(albedo)])
    engine_do(state, "emissiveTexture", [to_js(walls), to_js(emissive)])
    engine_do(state, "normalTexture", [to_js(walls), to_js(normal)])
  }
}

///|
// what stands on the towers and at their feet, in the static batches
fn rain_city_detail(
  batches : Array[RainEnvStaticBatch],
  box : Int32,
  towers : Array[RainCityTower],
  signs : Array[Int32],
) -> Unit {
  for tower in towers {
    let away = if tower.x < 0.0F { -1.0F } else { 1.0F }
    let toward = -away
    let kind = (tower.seed % 3).to_int()
    if tower.near {
      // two signs standing out of the shop band toward the road
      for one in 0..<2 {
        rain_env_static_add(
          batches,
          "city-signs-\{kind}",
          "city-signs",
          box,
          s_v(
            tower.x - away * (tower.width / 2.0F + 1.1F) + toward * 1.50F,
            RAIN_CITY_STREET + 4.6F + Float::from_int(one) * 0.8F,
            tower.z +
            (Float::from_int(one) * 2.0F - 1.0F) * (tower.depth + 1.4F) * 0.27F,
          ),
          s_v(0.20F, 5.0F + Float::from_int(one) * 0.7F, 0.80F),
          0.0F,
          0xFFFFFF,
          roughness=0.4F,
          emissive=0.9F,
          texture=signs[kind],
          emissive_texture=signs[kind],
        )
      }
    }
    // a sign higher on the face toward the road, on a near tower or a far one alike
    let rise = 13.0F + rain_hash(tower.seed, 3, 991) * 10.0F
    if rise + 9.0F < tower.height {
      rain_env_static_add(
        batches,
        "city-signs-\{(kind + 1) % 3}",
        "city-signs",
        box,
        s_v(
          tower.x + toward * (tower.width / 2.0F + 0.42F),
          RAIN_CITY_STREET + rise,
          tower.z + (rain_hash(tower.seed, 5, 993) - 0.5F) * tower.depth * 0.5F,
        ),
        s_v(0.20F, 6.8F, 1.0F),
        0.0F,
        0xFFFFFF,
        roughness=0.4F,
        emissive=0.9F,
        texture=signs[(kind + 1) % 3],
        emissive_texture=signs[(kind + 1) % 3],
      )
    }
    let top = RAIN_CITY_STREET + tower.height
    let half_w = tower.width / 2.0F
    let half_d = tower.depth / 2.0F
    let glass = tower.kind == 1
    // the parapet, a ring the roof batch caps
    rain_env_static_add(
      batches,
      "city-roofs",
      "city-parapets",
      box,
      s_v(tower.x, top - 0.14F, tower.z),
      s_v(tower.width + 0.08F, 0.28F, tower.depth + 0.08F),
      0.0F,
      0x222A35,
      metallic=0.1F,
      roughness=0.78F,
      clearcoat=0.12F,
    )
    rain_env_static_add(
      batches,
      "city-roofs",
      "city-roofs",
      box,
      s_v(tower.x, top - 0.36F, tower.z),
      s_v(tower.width - 0.12F, 0.16F, tower.depth - 0.12F),
      0.0F,
      0x0E131A,
      metallic=0.2F,
      roughness=0.9F,
    )
    if !glass {
      // corner piers and a ledge every four floors
      for sx in [-1.0F, 1.0F] {
        for sz in [-1.0F, 1.0F] {
          rain_env_static_add(
            batches,
            "city-relief",
            "city-piers",
            box,
            s_v(
              tower.x + sx * half_w,
              RAIN_CITY_STREET + tower.height / 2.0F,
              tower.z + sz * half_d,
            ),
            s_v(0.26F, tower.height, 0.26F),
            0.0F,
            0x2B3440,
            metallic=0.0F,
            roughness=0.84F,
            clearcoat=0.1F,
          )
        }
      }
      let ledges = (tower.height / (RAIN_CITY_FLOOR * 4.0F)).to_int()
      for ledge in 1..<=ledges {
        let y = RAIN_CITY_STREET +
          Float::from_int(ledge) * RAIN_CITY_FLOOR * 4.0F
        if y < top - 0.6F {
          rain_env_static_add(
            batches,
            "city-relief",
            "city-ledges",
            box,
            s_v(tower.x, y, tower.z),
            s_v(tower.width + 0.12F, 0.07F, tower.depth + 0.12F),
            0.0F,
            0x303A47,
            metallic=0.0F,
            roughness=0.8F,
            clearcoat=0.14F,
          )
        }
      }
    } else {
      // a fin up each face along the road
      for side in [-1.0F, 1.0F] {
        rain_env_static_add(
          batches,
          "city-relief",
          "city-fins",
          box,
          s_v(
            tower.x + side * (half_w + 0.07F),
            RAIN_CITY_STREET + tower.height / 2.0F,
            tower.z,
          ),
          s_v(0.14F, tower.height, 0.22F),
          0.0F,
          0x1B232E,
          metallic=0.6F,
          roughness=0.36F,
        )
      }
    }
    if tower.seed % 3 == 0 {
      let crown = if tower.seed % 2 == 0 { 0x9FD8FF } else { 0xFFC98C }
      rain_env_static_add(
        batches,
        "city-crowns",
        "city-crowns",
        box,
        s_v(tower.x, top - 0.52F, tower.z),
        s_v(tower.width + 0.14F, 0.10F, tower.depth + 0.14F),
        0.0F,
        crown,
        roughness=0.3F,
        emissive=1.5F,
      )
    }
    // roof plant: a plant room, a fan or two, and on some an antenna with its beacon
    rain_env_static_add(
      batches,
      "city-roofs",
      "city-plant",
      box,
      s_v(tower.x - half_w * 0.35F, top + 0.35F, tower.z + half_d * 0.2F),
      s_v(1.0F, 0.7F, 0.9F),
      0.0F,
      0x1A212B,
      metallic=0.3F,
      roughness=0.7F,
    )
    for fan in 0..<2 {
      if rain_hash(tower.seed, fan, 6221) < 0.7F {
        rain_env_static_add(
          batches,
          "city-roofs",
          "city-fans",
          box,
          s_v(
            tower.x + half_w * (0.1F + Float::from_int(fan) * 0.45F),
            top + 0.22F,
            tower.z - half_d * 0.3F,
          ),
          s_v(0.5F, 0.44F, 0.5F),
          0.0F,
          0x2A323D,
          metallic=0.5F,
          roughness=0.5F,
        )
      }
    }
    if tower.seed % 2 == 0 {
      let mast = 1.6F + rain_hash(tower.seed, 9, 6223) * 1.8F
      rain_env_static_add(
        batches,
        "city-roofs",
        "city-antennas",
        box,
        s_v(
          tower.x + half_w * 0.3F,
          top + mast / 2.0F,
          tower.z - half_d * 0.25F,
        ),
        s_v(0.05F, mast, 0.05F),
        0.0F,
        0x39434F,
        metallic=0.8F,
        roughness=0.34F,
      )
      rain_env_static_add(
        batches,
        "city-beacons",
        "city-beacons",
        box,
        s_v(
          tower.x + half_w * 0.3F,
          top + mast + 0.07F,
          tower.z - half_d * 0.25F,
        ),
        s_v(0.10F, 0.10F, 0.10F),
        0.0F,
        0xE23A3A,
        roughness=0.3F,
        emissive=2.2F,
      )
    }
    for sx in [-1.0F, 1.0F] {
      rain_env_static_add(
        batches,
        "city-roof-lights",
        "city-roof-lights",
        box,
        s_v(
          tower.x + sx * tower.width * 0.24F,
          top - 0.26F,
          tower.z - tower.depth * 0.22F,
        ),
        s_v(0.30F, 0.03F, 0.30F),
        0.0F,
        0xFFE2B8,
        roughness=0.3F,
        emissive=0.85F,
      )
    }
    if tower.near {
      // the podium at its foot: a shop band and a canopy toward the road, plant on its roof
      let podium_depth = tower.depth + 1.4F
      let away = if tower.x < 0.0F { -1.0F } else { 1.0F }
      // the podium stands between the tower and the road, touching the tower's face; its face
      // toward the road keeps a sidewalk of two and a half metres beside the viaduct
      let centre_x = tower.x - away * (half_w + 1.1F)
      rain_env_static_add(
        batches,
        "city-relief",
        "city-podiums",
        box,
        s_v(centre_x, RAIN_CITY_STREET + 1.6F, tower.z),
        s_v(2.2F, 3.2F, podium_depth),
        0.0F,
        0x2A313C,
        metallic=0.0F,
        roughness=0.82F,
        clearcoat=0.14F,
      )
      rain_env_static_add(
        batches,
        "city-roofs",
        "city-podium-roofs",
        box,
        s_v(centre_x, RAIN_CITY_STREET + 3.24F, tower.z),
        s_v(2.1F, 0.08F, podium_depth - 0.1F),
        0.0F,
        0x3A4450,
        metallic=0.1F,
        roughness=0.78F,
      )
      let inner = centre_x - away * 1.13F
      let toward = -away
      rain_env_static_add(
        batches,
        "city-shops",
        "city-shops",
        box,
        s_v(inner + toward * 0.012F, RAIN_CITY_STREET + 1.05F, tower.z),
        s_v(0.02F, 0.78F, podium_depth * 0.84F),
        0.0F,
        0xFFC27A,
        roughness=0.3F,
        emissive=1.35F,
      )
      rain_env_static_add(
        batches,
        "city-relief",
        "city-canopies",
        box,
        s_v(inner + toward * 0.28F, RAIN_CITY_STREET + 1.62F, tower.z),
        s_v(0.56F, 0.07F, podium_depth * 0.9F),
        0.0F,
        0x1A212B,
        metallic=0.5F,
        roughness=0.5F,
      )
      rain_env_static_add(
        batches,
        "city-crowns",
        "city-podium-lights",
        box,
        s_v(inner + toward * 0.03F, RAIN_CITY_STREET + 3.22F, tower.z),
        s_v(0.06F, 0.05F, podium_depth),
        0.0F,
        0xFFD9A8,
        roughness=0.3F,
        emissive=1.2F,
      )
      for strip in 0..<4 {
        rain_env_static_add(
          batches,
          "city-roof-lights",
          "city-roof-lights",
          box,
          s_v(
            centre_x - toward * 0.35F,
            RAIN_CITY_STREET + 3.30F,
            tower.z + (Float::from_int(strip) - 1.5F) * podium_depth * 0.2F,
          ),
          s_v(0.6F, 0.03F, 0.09F),
          0.0F,
          0xFFE2B8,
          roughness=0.3F,
          emissive=0.75F,
        )
      }
      rain_env_static_add(
        batches,
        "city-roofs",
        "city-podium-plant",
        box,
        s_v(
          centre_x + toward * 0.2F,
          RAIN_CITY_STREET + 3.5F,
          tower.z + podium_depth * 0.2F,
        ),
        s_v(1.0F, 0.6F, 0.9F),
        0.0F,
        0x1A212B,
        metallic=0.3F,
        roughness=0.7F,
      )
    }
  }
}

///|
fn rain_city_build(
  state : AppState,
  batches : Array[RainEnvStaticBatch],
  box : Int32,
) -> Unit {
  let towers : Array[RainCityTower] = []
  for side in [-1.0F, 1.0F] {
    for tower in rain_city_towers(side) {
      towers.push(tower)
    }
  }
  rain_city_walls(state, towers)
  rain_city_detail(batches, box, towers, rain_city_sign_textures(state))
}

///|
// A sign's face: a dark panel with a thin frame and five characters of strokes down it,
// white, for the batch's colour to light; `seed` picks the strokes
fn rain_city_sign_map(seed : Int32, colour : Int32) -> JsUint8Array {
  let wide = 32
  let tall = 160
  let data = js_u8_array_new(wide * tall * 4)
  let mut at = 0
  for y in 0..<tall {
    for x in 0..<wide {
      let cell = (y - 4) / 31
      let row = (y - 4) % 31
      let column = x - 4
      let inside = x >= 4 &&
        x < 28 &&
        y >= 4 &&
        y < 159 &&
        cell >= 0 &&
        cell < 5 &&
        column < 24 &&
        row < 28
      let mut lit = false
      if inside {
        for stroke in 0..<5 {
          let h = rain_hash(seed * 7 + cell, stroke, 977)
          let v = rain_hash(seed * 7 + cell, stroke, 979)
          if rain_hash(seed * 7 + cell, stroke, 981) > 0.5F {
            let line = 3 + (v * 22.0F).to_int()
            if (row - line).abs() <= 1 &&
              column >= 2 + (h * 4.0F).to_int() &&
              column <= 20 - ((1.0F - h) * 4.0F).to_int() {
              lit = true
            }
          } else {
            let line = 3 + (h * 18.0F).to_int()
            if (column - line).abs() <= 1 &&
              row >= 2 + (v * 4.0F).to_int() &&
              row <= 24 - ((1.0F - v) * 4.0F).to_int() {
              lit = true
            }
          }
        }
      }
      if lit {
        u8_set(data, at, rain_byte(Float::from_int((colour >> 16) & 0xFF)))
        u8_set(data, at + 1, rain_byte(Float::from_int((colour >> 8) & 0xFF)))
        u8_set(data, at + 2, rain_byte(Float::from_int(colour & 0xFF)))
      } else if inside {
        u8_set(data, at, 30)
        u8_set(data, at + 1, 26)
        u8_set(data, at + 2, 34)
      } else {
        u8_set(data, at, 10)
        u8_set(data, at + 1, 12)
        u8_set(data, at + 2, 16)
      }
      u8_set(data, at + 3, 255)
      at += 4
    }
  }
  data
}

///|
// the three sign faces, one a colour of signs
fn rain_city_sign_textures(state : AppState) -> Array[Int32] {
  let signs : Array[Int32] = []
  for kind in 0..<3 {
    signs.push(
      s_upload_bytes_cached(
        state,
        "rain-city-sign-\{kind}",
        32,
        160,
        @core.TEXTURE_WRAP_CLAMP,
        fn() -> JsUint8Array {
          rain_city_sign_map(
            kind * 13 + 5,
            [0xFFB054, 0x60DCFF, 0xFF6096][kind],
          )
        },
      ),
    )
  }
  signs
}
