///|
// A fantasy harbour at dusk, built from the engine's own means: the ground is a
// height field, the houses, castle, trees and boats are procedural meshes drawn
// many times, the windows, roofs and falling water are textures written here,
// and everything that moves does so on a track — the camera, the water, the
// mist, gulls, boats, a water wheel, three floating islands with the chips of
// rock beside them, the lamps and the flags. The whole scene comes back to where
// it started every 1440 ticks.
const CITY_LOOP : Int32 = 1440

///|
// track ids: each thing that moves has its own, and none is shared. Sixty-three
// of the sixty-four the default budget holds.
const CITY_TRACK_CAMERA : Int32 = 1

///|
const CITY_TRACK_TARGET : Int32 = 2

///|
const CITY_TRACK_WATER : Int32 = 3

///|
const CITY_TRACK_MIST : Int32 = 4

///|
const CITY_TRACK_WHEEL : Int32 = 5

///|
// the three sheets of the waterfall take one each, 6 to 8

///|
const CITY_TRACK_FALL : Int32 = 6

///|
// the dusk itself: the colours of the ambient and of the key light, on the world

///|
const CITY_TRACK_AMBIENT : Int32 = 9

///|
// gulls take five each, 10 to 24

///|
const CITY_TRACK_GULLS : Int32 = 10

///|
const CITY_TRACK_LIGHT : Int32 = 25

///|
// the boats at the piers take two each, 26 to 33

///|
const CITY_TRACK_BOATS : Int32 = 26

///|
// the three islands, 35 to 37

///|
const CITY_TRACK_ISLANDS : Int32 = 35

///|
const CITY_TRACK_CRYSTAL : Int32 = 38

///|
// the three lamps, 39 to 41

///|
const CITY_TRACK_LAMPS : Int32 = 39

///|
// the castle's flags, 42 to 44

///|
const CITY_TRACK_FLAGS : Int32 = 42

///|
// two chips of rock beside the islands, 45 and 46

///|
const CITY_TRACK_SHARDS : Int32 = 45

///|
// the town's four quarters of windows, 47 to 50

///|
const CITY_TRACK_QUARTERS : Int32 = 47

///|
// the walkers, 51 to 58

///|
const CITY_TRACK_WALKERS : Int32 = 51

///|
// the two boats under way take two each, 59 to 62

///|
const CITY_TRACK_SAILING : Int32 = 59

///|
const CITY_TRACK_BEAM : Int32 = 63

///|
const CITY_TRACK_CRANE : Int32 = 64

///|
// the bones of the eight walkers, eleven tracks each from two hundred: the hero
// asset tier the chapter declares holds five hundred
const CITY_TRACK_FOLK : Int32 = 200

///|
// the three terraces the town stands on, one above the water
const CITY_T1 : Float = 0.8

///|
const CITY_T2 : Float = 2.0

///|
const CITY_T3 : Float = 3.2

///|
// the castle's centre and the height its walls rise from: the top of its plateau
const CITY_CASTLE_Z : Float = 10.4

///|
const CITY_CASTLE_Y : Float = 4.3

///|
const CITY_PLATEAU : Float = 4.2

///|
// the water's ripples repeat every this many units
const CITY_WATER_TILE : Float = 3.4F

///|
fn city_min(a : Float, b : Float) -> Float {
  if a < b {
    a
  } else {
    b
  }
}

///|
fn city_max(a : Float, b : Float) -> Float {
  if a > b {
    a
  } else {
    b
  }
}

///|
// 0 below `low`, 1 above `high`, a smooth step between
fn city_step(low : Float, high : Float, value : Float) -> Float {
  s_smooth((value - low) / (high - low))
}

///|
// value noise on a lattice whose cells are `cell` wide, in [0, 1]
fn city_noise(x : Float, z : Float, cell : Float, seed : Float) -> Float {
  let gx = (x / cell).floor()
  let gz = (z / cell).floor()
  let fx = s_smooth(x / cell - gx)
  let fz = s_smooth(z / cell - gz)
  let a = city_hash(gx, gz, seed)
  let b = city_hash(gx + 1.0F, gz, seed)
  let c = city_hash(gx, gz + 1.0F, seed)
  let d = city_hash(gx + 1.0F, gz + 1.0F, seed)
  let near = a + (b - a) * fx
  let far = c + (d - c) * fx
  near + (far - near) * fz
}

///|
fn city_sqrt(value : Float) -> Float {
  (if value > 0.0F { value } else { 0.0F }).sqrt()
}

///|
// the shore of the bay: it bends towards the water at the sides
fn city_shore(x : Float) -> Float {
  2.0F - 0.012F * x * x
}

///|
// the mainland by its distance `d` inland from its shore: the sea floor, the
// beach, three terraces the town stands on, and the mountain behind them
fn city_terraces(d : Float) -> Float {
  if d < 0.0F {
    -0.35F - city_min(-d * 0.2F, 1.9F)
  } else if d < 1.2F {
    -0.35F + (CITY_T1 + 0.35F) * s_smooth(d / 1.2F)
  } else if d < 4.2F {
    CITY_T1
  } else if d < 5.0F {
    CITY_T1 + (CITY_T2 - CITY_T1) * s_smooth((d - 4.2F) / 0.8F)
  } else if d < 8.0F {
    CITY_T2
  } else if d < 8.8F {
    CITY_T2 + (CITY_T3 - CITY_T2) * s_smooth((d - 8.0F) / 0.8F)
  } else if d < 11.4F {
    CITY_T3
  } else {
    CITY_T3 + city_min(d - 11.4F, 10.0F) * 0.42F
  }
}

///|
// The headland that closes the bay on one side. `side` is -1 or 1 and `reach`
// is how far its point stands out from the town's edge. Its coast runs from the
// town's edge out to that point and back; the land rises steeply from the water
// to a rough top that falls towards the point. -3 where there is none.
fn city_headland(
  x : Float,
  z : Float,
  side : Float,
  reach : Float,
  seed : Float,
) -> Float {
  let a = x * side
  let point = 8.6F + reach
  if a < 8.6F || a > 19.0F {
    return -3.0F
  }
  let out = city_step(8.6F, point, a)
  let back = city_step(point, 19.0F, a)
  // the coast wanders as it goes
  let coast = 2.2F -
    15.8F * out +
    25.6F * back +
    (city_noise(x, z, 1.9F, seed + 5.0F) - 0.5F) * 2.4F
  let rise = city_step(0.0F, 1.9F, z - coast)
  let top = 4.6F -
    3.0F * out -
    2.0F * back +
    (city_noise(x, z, 3.2F, seed) - 0.5F) * 3.2F +
    (city_noise(x, z, 1.4F, seed + 1.0F) - 0.5F) * 1.6F +
    (city_noise(x, z, 0.7F, seed + 2.0F) - 0.5F) * 0.8F
  let raw = -0.35F + (top + 0.35F) * rise
  // the rock comes in layers half a unit thick: a ledge, then a short face
  let layer = raw / 0.5F
  let whole = layer.floor()
  (whole + s_smooth((layer - whole - 0.5F) / 0.42F)) * 0.5F
}

///|
// the mainland: the terraces under the town and, away from it on either side,
// a hillside that climbs as smoothly as the terraces do in steps
fn city_mainland(x : Float, z : Float) -> Float {
  let d = z - city_shore(x)
  let slope = if d < 0.0F {
    -0.35F - city_min(-d * 0.2F, 1.9F)
  } else if d < 1.2F {
    -0.35F + (CITY_T1 + 0.35F) * s_smooth(d / 1.2F)
  } else {
    CITY_T1 + (d - 1.2F) * 0.27F
  }
  let steps = city_terraces(d)
  steps + (slope - steps) * city_step(7.4F, 9.6F, s_abs(x))
}

///|
// the height of the ground at (x, z): the higher of the mainland, the two
// headlands and the castle's plateau, and the mountain's roughness behind the
// town. The plateau is a mound about the castle's centre in three levels, each
// drop short enough to lie inside a wall a unit thick (`city_revetment`): the
// top, flat a hand's breadth under the walls; a ledge a shoulder wide; and the
// first terrace at its foot. Where the town's own terraces are higher they take
// over. Until 2026-12-14 it was a rise gated on the distance inland instead,
// which was nothing at the castle's own centre: the walls stood 1.1 to 2.3
// units over the ground. The first mound that replaced it had one long skirt,
// and the one wall it had showed a hand's breadth of stone over a slope of bare
// ground
fn city_height(x : Float, z : Float) -> Float {
  let d = z - city_shore(x)
  let mut ground = city_max(
    city_mainland(x, z),
    city_headland(x, z, -1.0F, 4.4F, 11.0F),
  )
  ground = city_max(ground, city_headland(x, z, 1.0F, 3.8F, 17.0F))
  let reach = city_sqrt(x * x + (z - CITY_CASTLE_Z) * (z - CITY_CASTLE_Z))
  ground = city_max(
    ground,
    CITY_PLATEAU -
    1.9F * city_step(3.6F, 3.9F, reach) -
    2.7F * city_step(5.6F, 5.9F, reach),
  )
  let mountain = city_step(11.4F, 13.6F, d)
  ground +
  (
    (city_noise(x, z, 5.0F, 3.0F) - 0.5F) * 3.4F * mountain +
    (city_noise(x, z, 1.7F, 8.0F) - 0.5F) * 0.8F * mountain
  )
}

///|
// the ground's colour at a vertex: the sea floor, wet rock at the waterline,
// grass on the flat, stone where it is steep and snow on the mountain
fn city_ground_colour(x : Float, z : Float, height : Float) -> Int32 {
  let dx = city_height(x + 0.18F, z) - city_height(x - 0.18F, z)
  let dz = city_height(x, z + 0.18F) - city_height(x, z - 0.18F)
  let slope = city_sqrt(dx * dx + dz * dz) / 0.36F
  let grain = city_hash(x * 37.0F, z * 37.0F, 5.0F)
  let mottle = city_noise(x, z, 2.2F, 23.0F)
  if height < -0.04F {
    city_shade(0x1C3436, 0.8F + grain * 0.3F)
  } else if height < 0.22F {
    city_shade(0x5E584E, 0.84F + grain * 0.2F)
  } else {
    let grass = s_mix_colour(
      city_shade(0x44692A, 0.82F + grain * 0.26F),
      city_shade(0x27503A, 0.82F + grain * 0.26F),
      city_step(1.0F, 5.0F, height),
    )
    let stone = city_shade(0x403A32, 0.62F + mottle * 0.56F + grain * 0.14F)
    let land = s_mix_colour(grass, stone, city_step(0.85F, 1.7F, slope))
    s_mix_colour(land, 0xE2E8F0, city_step(8.0F, 9.2F, height))
  }
}

///|
// One patch of the ground as a height field with a colour per vertex, `width`
// by `depth` about (cx, cz). The patches share the spacing of their vertices
// along their seams, so the ground is one surface, and the detail texture lies
// over each at two units to the tile.
fn city_ground_patch(
  state : AppState,
  detail : Int32,
  key : String,
  cx : Float,
  cz : Float,
  width : Float,
  depth : Float,
  columns : Int32,
  rows : Int32,
) -> Unit {
  let heights : Array[Float] = []
  let colours : Array[Float] = []
  for row in 0..<rows {
    let z = cz +
      (Float::from_int(row) / Float::from_int(rows - 1) - 0.5F) * depth
    for column in 0..<columns {
      let x = cx +
        (Float::from_int(column) / Float::from_int(columns - 1) - 0.5F) * width
      let height = city_height(x, z)
      heights.push(height)
      let colour = city_ground_colour(x, z, height)
      colours.push(Float::from_int((colour >> 16) & 255) / 255.0F)
      colours.push(Float::from_int((colour >> 8) & 255) / 255.0F)
      colours.push(Float::from_int(colour & 255) / 255.0F)
    }
  }
  let spec = js_object_new()
  js_set(spec, "kind", to_js("grid"))
  js_set(spec, "columns", to_js(columns))
  js_set(spec, "rows", to_js(rows))
  js_set(spec, "width", to_js(width))
  js_set(spec, "depth", to_js(depth))
  js_set(spec, "heightScale", to_js(1.0F))
  js_set(spec, "heights", to_js(js_array_from(heights)))
  let id = city_mesh(state, key, spec)
  let coloured_key = key + "-coloured"
  let coloured = js_get(to_js(state.mesh_cache), coloured_key)
  if js_is_undefined(coloured) || js_is_null(coloured) {
    engine_do(state, "vertexColours", [to_js(id), to_js(js_array_from(colours))])
    js_set(state.mesh_cache, coloured_key, to_js(1))
  }
  let ground = s_spawn_mesh(
    state,
    id,
    s_v(cx, 0.0F, cz),
    Vec3F::one(),
    Vec3F::zero(),
    0xFFFFFF,
    label="harbour-hill",
  )
  s_mat(state, ground, 0.0F, 0.92F)
  engine_do(state, "texture", [to_js(ground), to_js(detail)])
  s_uv(state, ground, width / 2.0F, depth / 2.0F, 0.0F, 0.0F)
}

///|
// the ground: the harbour in the middle at two thirds of a unit to the vertex, and
// five patches around it as far again, for the headlands and the mountain. The
// sea floor south of it lies under opaque water and is not drawn
fn city_build_ground(state : AppState, detail : Int32) -> Unit {
  city_ground_patch(
    state, detail, "city-ground", 0.0F, 0.0F, 32.0F, 32.0F, 49, 49,
  )
  city_ground_patch(
    state,
    detail,
    "city-ground-west-north",
    -24.0F,
    16.0F,
    16.0F,
    32.0F,
    25,
    49,
  )
  city_ground_patch(
    state,
    detail,
    "city-ground-west-south",
    -24.0F,
    -16.0F,
    16.0F,
    32.0F,
    25,
    49,
  )
  city_ground_patch(
    state, detail, "city-ground-east-north", 24.0F, 16.0F, 16.0F, 32.0F, 25, 49,
  )
  city_ground_patch(
    state,
    detail,
    "city-ground-east-south",
    24.0F,
    -16.0F,
    16.0F,
    32.0F,
    25,
    49,
  )
  city_ground_patch(
    state, detail, "city-ground-north", 0.0F, 24.0F, 32.0F, 16.0F, 49, 25,
  )
}

///|
// the ripples' normal map, generated for the tile the harbour repeats it at:
// one made for a small pool would be far too choppy spread over the sea
fn city_water_normal(state : AppState) -> Int32 {
  let key = "city-water-normal"
  let cached = js_get(to_js(state.texture_cache), key)
  if !(js_is_undefined(cached) || js_is_null(cached)) {
    return from_js(cached)
  }
  let cfg = js_object_new()
  js_set(cfg, "kind", to_js("waterNormal"))
  js_set(cfg, "width", to_js(256))
  js_set(cfg, "height", to_js(256))
  js_set(cfg, "seed", to_js(41))
  js_set(cfg, "tileUnits", to_js(CITY_WATER_TILE))
  js_set(cfg, "strength", to_js(0.07F))
  let id = js_int(
    call_engine(state, "uploadProceduralTexture", [to_js(cfg)]),
    "id",
  )
  js_set(state.texture_cache, key, to_js(id))
  id
}

///|
// the harbour's water: one sheet whose texture coordinates repeat every
// `CITY_WATER_TILE` units, so the ripples keep their size however far it reaches
fn city_water(state : AppState) -> Int32 {
  let normal = city_water_normal(state)
  let mesh = s_upload_mesh_cached(state, "city-water", fn() {
    let half = 96.0F
    let t = half / CITY_WATER_TILE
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
  let water = s_spawn_mesh(
    state,
    mesh,
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0x1C465C,
    label="harbour-water",
  )
  s_mat(state, water, 0.0F, 0.035F, clearcoat=1.0F)
  engine_do(state, "normalTexture", [to_js(water), to_js(normal)])
  water
}

///|
priv struct CityBatch {
  key : String
  label : String
  colour : Int32
  roughness : Float
  emissive : Float
  clearcoat : Float
  texture : Int32
  glow : Int32
  uv_x : Float
  uv_y : Float
  parts : Array[JsObject]
}

///|
// the chapter's static decoration, gathered while the chapter is placed
let city_batches : Array[CityBatch] = []

///|
// what the gathered decoration became, by label and colour: the tracks that
// drive some of it need the entity
let city_static_entities : Array[(String, Int32, Int32)] = []

///|
// the meshes the gathered decoration is merged from
let city_part_meshes : Array[Int32] = []

///|
// the tops of the first chimneys the town places, for their smoke
let city_chimneys : Array[Vec3F] = []

///|
// the entity one label and colour of the gathered decoration became, 0 if none
fn city_static_id(label : String, colour : Int32) -> Int32 {
  let mut found = 0
  for (name, tint, entity) in city_static_entities {
    if name == label && tint == colour {
      found = entity
    }
  }
  found
}

///|
// One piece of decoration that never moves on its own — a house, a lantern, a
// tree — gathered with everything that shares its material, to be drawn as one
// mesh at the end: five hundred entities are five hundred records in every
// frame's plan, and six times that in the scene probe.
fn city_static(
  mesh : Int32,
  at : Vec3F,
  scale : Vec3F,
  rot : Vec3F,
  colour : Int32,
  roughness : Float,
  emissive~ : Float = 0.0F,
  clearcoat~ : Float = 0.0F,
  texture~ : Int32 = 0,
  glow~ : Int32 = 0,
  uv~ : (Float, Float) = (1.0F, 1.0F),
  label~ : String,
) -> Unit {
  let (uv_x, uv_y) = uv
  let key = "\{colour}|\{roughness}|\{emissive}|\{clearcoat}|\{texture}|\{glow}|\{uv_x}|\{uv_y}"
  let mut found = None
  for batch in city_batches {
    if batch.key == key {
      found = Some(batch.parts)
    }
  }
  let parts = match found {
    Some(list) => list
    None => {
      let made : Array[JsObject] = []
      city_batches.push(CityBatch::{
        key,
        label,
        colour,
        roughness,
        emissive,
        clearcoat,
        texture,
        glow,
        uv_x,
        uv_y,
        parts: made,
      })
      made
    }
  }
  parts.push(s_merge_part(mesh, at, scale, rot~))
  city_part_meshes.push(mesh)
}

///|
// the gathered decoration: one entity per material, over a mesh the engine merges
fn city_static_flush(state : AppState) -> Unit {
  city_static_entities.clear()
  for batch in city_batches {
    let id = city_mesh(
      state,
      "city-static-\{batch.key}",
      city_merge_spec(batch.parts),
    )
    let entity = s_spawn_mesh(
      state,
      id,
      Vec3F::zero(),
      Vec3F::one(),
      Vec3F::zero(),
      batch.colour,
      label=batch.label,
    )
    s_mat(
      state,
      entity,
      0.0F,
      batch.roughness,
      emissive=batch.emissive,
      clearcoat=batch.clearcoat,
    )
    if batch.texture > 0 {
      engine_do(state, "texture", [to_js(entity), to_js(batch.texture)])
    }
    if batch.glow > 0 {
      engine_do(state, "emissiveTexture", [to_js(entity), to_js(batch.glow)])
    }
    if batch.uv_x != 1.0F || batch.uv_y != 1.0F {
      s_uv(state, entity, batch.uv_x, batch.uv_y, 0.0F, 0.0F)
    }
    city_static_entities.push((batch.label, batch.colour, entity))
  }
  city_batches.clear()
}

///|
// the gathered decoration is inside its batches now: a part no entity draws any more is let
// go, and the page's cache forgets it, so a later visit builds it again. The store then holds
// what the chapter shows: before this the harbour kept sixty-two meshes to draw forty-nine,
// and thirteen chapters in one engine came to the last mesh of the store
fn city_release_parts(state : AppState) -> Unit {
  let manifest = call_engine(state, "installManifest", [])
  let meshes = js_get(manifest, "meshes")
  let drawn : Array[Int32] = []
  for index in 0..<js_array_length(meshes) {
    drawn.push(js_int(js_array_get(meshes, index), "id"))
  }
  let released : Array[Int32] = []
  for id in city_part_meshes {
    let mut kept = false
    for other in drawn {
      if other == id {
        kept = true
      }
    }
    let mut done = false
    for other in released {
      if other == id {
        done = true
      }
    }
    if kept || done {
      continue
    }
    ignore(call_engine(state, "releaseMesh", [to_js(id)]))
    released.push(id)
  }
  drop_cached_ids(state.mesh_cache, released)
  city_part_meshes.clear()
}

///|
// a box of the unit mesh with its centre at `at`
fn city_box(
  state : AppState,
  at : Vec3F,
  size : Vec3F,
  yaw : Float,
  colour : Int32,
  label : String,
  rough~ : Float = 0.85F,
) -> Int32 {
  let id = s_spawn_mesh(
    state,
    city_unit_box(state),
    at,
    size,
    s_v(0.0F, yaw, 0.0F),
    colour,
    label~,
  )
  s_mat(state, id, 0.0F, rough)
  id
}

///|
// a house at `pos`, standing on the ground there: its body `width` by `height`
// by `depth`, its roof rising `rise` above it
fn city_place_house(
  state : AppState,
  pieces : CityPieces,
  house : CityHouse,
  pos : Vec3F,
  width : Float,
  height : Float,
  depth : Float,
  rise : Float,
  yaw : Float,
  wall : Int32,
  roof : Int32,
) -> Unit {
  city_static(
    house.body,
    s_v(pos.x, pos.y + height / 2.0F, pos.z),
    s_v(width, height, depth),
    s_v(0.0F, yaw, 0.0F),
    wall,
    0.82F,
    emissive=0.75F,
    texture=pieces.wall,
    glow=pieces.wall_glow,
    label="house",
  )
  let over = 0.07F
  let scale = if house.roof_gable && house.roof_turn > 1.0F {
    s_v(depth * house.roof_fit + over, rise, width * house.roof_fit + over)
  } else {
    s_v(width * house.roof_fit + over, rise, depth * house.roof_fit + over)
  }
  city_static(
    house.roof,
    s_v(pos.x, pos.y + height, pos.z),
    scale,
    s_v(0.0F, yaw + house.roof_turn, 0.0F),
    roof,
    0.6F,
    clearcoat=0.08F,
    texture=pieces.roof,
    label="roof",
  )
  // The door on the street side: a slab in a frame with a step before it, and over
  // every other one a small lamp. All three go into batches the town already gathers
  // a door is four fifths of one of the harbour's people, who stand 0.39
  let door_w = city_min(width * 0.26F, 0.15F)
  let door_h = city_min(height * 0.42F, 0.33F)
  let front = pos.z - depth / 2.0F
  let along = pos.x +
    (city_hash(width, depth, 31.0F) - 0.5F) * (width - door_w - 0.08F)
  let box = city_unit_box(state)
  city_static(
    box,
    s_v(along, pos.y + (door_h + 0.024F) / 2.0F, front - 0.006F),
    s_v(door_w + 0.024F, door_h + 0.024F, 0.012F),
    Vec3F::zero(),
    0x4A3826,
    0.85F,
    label="door-frame",
  )
  city_static(
    box,
    s_v(along, pos.y + door_h / 2.0F, front - 0.014F),
    s_v(door_w, door_h, 0.012F),
    Vec3F::zero(),
    0x1A1410,
    0.85F,
    label="door",
  )
  city_static(
    box,
    s_v(along, pos.y + 0.008F, front - 0.03F),
    s_v(door_w + 0.06F, 0.016F, 0.06F),
    Vec3F::zero(),
    0xB9B6AE,
    0.86F,
    label="door-step",
  )
  if city_hash(pos.x, pos.z, 33.0F) < 0.5F {
    city_static(
      city_orb(state),
      s_v(along + door_w / 2.0F + 0.03F, pos.y + door_h + 0.035F, front - 0.02F),
      s_v(0.02F, 0.02F, 0.02F),
      Vec3F::zero(),
      0xFFA040,
      0.3F,
      emissive=1.6F,
      label="door-lamp",
    )
  }
  if house.chimney {
    if city_chimneys.length() < 2 {
      city_chimneys.push(
        s_v(pos.x + 0.3F * width, pos.y + 1.3F * height, pos.z - 0.24F * depth),
      )
    }
    city_static(
      city_unit_box(state),
      s_v(pos.x + 0.3F * width, pos.y + 1.14F * height, pos.z - 0.24F * depth),
      s_v(0.1F * width, 0.3F * height, 0.1F * width),
      s_v(0.0F, yaw, 0.0F),
      0x5A5048,
      0.85F,
      label="chimney",
    )
  }
}

///|
// one row of houses along x on a terrace; `seed` decides their sizes, kinds and
// colours, and a row with towers lifts a few of its houses into slim towers
fn city_street(
  state : AppState,
  pieces : CityPieces,
  z : Float,
  y : Float,
  x_from : Float,
  x_to : Float,
  width_low : Float,
  width_high : Float,
  height_low : Float,
  height_high : Float,
  seed : Float,
  towers~ : Bool = false,
) -> Unit {
  // Four of each: a colour is part of an instance group's key, so every tint the
  // town adds is one more draw in every pass
  let walls : Array[Int32] = [0xFFFFFF, 0xF2D8C0, 0xCEDDE8, 0xE8E2D0]
  let roofs : Array[Int32] = [0xB5502F, 0x4C5864, 0x2F7F7A, 0x7A4A34]
  let mut x = x_from
  let mut index = 0
  while x < x_to {
    let key = seed * 13.0F + Float::from_int(index)
    let tower = towers && city_hash(key, 10.0F, 1.0F) < 0.12F
    let width = if tower {
      0.3F
    } else {
      width_low + (width_high - width_low) * city_hash(key, 1.0F, 1.0F)
    }
    if x + width > x_to {
      break
    }
    let depth = width * (0.68F + 0.34F * city_hash(key, 2.0F, 1.0F))
    let height = if tower {
      height_high * 1.75F
    } else {
      height_low + (height_high - height_low) * city_hash(key, 3.0F, 1.0F)
    }
    let kind = if tower {
      3
    } else {
      (city_hash(key, 4.0F, 1.0F) * 6.0F).to_int()
    }
    let wall = walls[(city_hash(key, 5.0F, 1.0F) * 4.0F).to_int()]
    let roof = roofs[(city_hash(key, 6.0F, 1.0F) * 4.0F).to_int()]
    let rise = height * (0.34F + 0.22F * city_hash(key, 7.0F, 1.0F))
    let drift = (city_hash(key, 8.0F, 1.0F) - 0.5F) * 0.12F
    city_place_house(
      state,
      pieces,
      pieces.houses[kind],
      s_v(x + width / 2.0F, y - 0.02F, z + drift),
      width,
      height,
      depth,
      rise,
      0.0F,
      wall,
      roof,
    )
    x += width + 0.04F + 0.08F * city_hash(key, 9.0F, 1.0F)
    index += 1
  }
}

///|
// the wall that holds up the terrace above `level`: it follows the shore's curve
// in five lengths, each turned to lie along it
fn city_terrace_wall(
  state : AppState,
  rock : Int32,
  level : Float,
  d : Float,
  x_from : Float,
  x_to : Float,
) -> Unit {
  let parts = 5
  for index in 0..<parts {
    let a = x_from +
      (x_to - x_from) * Float::from_int(index) / Float::from_int(parts)
    let b = x_from +
      (x_to - x_from) * Float::from_int(index + 1) / Float::from_int(parts)
    let za = city_shore(a) + d
    let zb = city_shore(b) + d
    let length = city_sqrt((b - a) * (b - a) + (za - zb) * (za - zb))
    city_static(
      city_unit_box(state),
      s_v((a + b) / 2.0F, level + 0.575F, (za + zb) / 2.0F),
      s_v(length, 1.35F, 0.22F),
      s_v(0.0F, s_atan2(za - zb, b - a), 0.0F),
      0x9C968A,
      0.85F,
      texture=rock,
      uv=(3.2F, 1.9F),
      label="terrace-wall",
    )
  }
}

///|
// a round tower of the castle's stone under a spire, with a lantern's worth of
// windows in its wall
fn city_tower(
  state : AppState,
  pieces : CityPieces,
  pos : Vec3F,
  radius : Float,
  height : Float,
  spire : Float,
  tint : Int32,
) -> Unit {
  city_static(
    city_mesh(
      state,
      "city-tower-wall",
      city_cylinder_spec(0.5F, 0.5F, 1.0F, 14, atlas=true),
    ),
    s_v(pos.x, pos.y + height / 2.0F, pos.z),
    s_v(radius * 2.0F, height, radius * 2.0F),
    Vec3F::zero(),
    tint,
    0.8F,
    emissive=1.2F,
    texture=pieces.tower,
    glow=pieces.tower_glow,
    label="tower",
  )
  city_static(
    city_spire(state),
    s_v(pos.x, pos.y + height, pos.z),
    s_v(radius * 2.7F, spire, radius * 2.7F),
    Vec3F::zero(),
    0x2F7F86,
    0.5F,
    clearcoat=0.2F,
    label="spire",
  )
}

///|
// a flag on a pole above `at`, its cloth swaying in the wind
fn city_flag(
  state : AppState,
  at : Vec3F,
  size : Float,
  banner : Int32,
  track : Int32,
  seed : Int32,
) -> Unit {
  let pole = s_spawn_mesh(
    state,
    city_post(state),
    at,
    s_v(0.12F, 0.3F, 0.12F),
    Vec3F::zero(),
    0x2A2420,
    label="flag-pole",
  )
  s_mat(state, pole, 0.0F, 0.7F)
  // the cloth hangs from the top of the pole, on one side of it
  let flag = s_spawn_mesh(
    state,
    city_sheet(state),
    s_v(at.x + size * 0.52F, at.y + 0.3F - size * 0.33F, at.z),
    s_v(size, size * 0.62F, 1.0F),
    Vec3F::zero(),
    0xFFFFFF,
    label="flag",
  )
  s_mat(state, flag, 0.0F, 0.9F, emissive=0.55F)
  engine_do(state, "texture", [to_js(flag), to_js(banner)])
  s_track_noise(
    state,
    track,
    flag,
    "rotation",
    CITY_LOOP,
    Vec3F::zero(),
    s_v(0.0F, 0.22F, 0.05F),
    3.4F,
    2,
    seed,
    relative=true,
  )
}

///|
// the castle on its plateau: a curtain wall with battlements, a tower at each
// corner, a keep, a gatehouse and the tall tower that carries the crystal
fn city_castle(state : AppState, pieces : CityPieces, rock~ : Int32) -> Int32 {
  let y = CITY_CASTLE_Y
  let cz = CITY_CASTLE_Z
  let battlement = city_mesh(
    state,
    "city-battlement",
    city_merge_spec(city_merlons(state)),
  )
  let crenellate = fn(length : Float, at : Vec3F, yaw : Float) -> Unit {
    city_static(
      battlement,
      at,
      s_v(length, 1.0F, 0.16F),
      s_v(0.0F, yaw, 0.0F),
      0xB9B6AE,
      0.86F,
      label="battlement",
    )
  }
  // the curtain wall: front and back, then the two ends
  city_stone_block(
    state,
    pieces,
    s_v(4.0F, 0.8F, 0.16F),
    s_v(0.0F, y + 0.4F, cz - 1.4F),
  )
  crenellate(4.0F, s_v(0.0F, y + 0.8F, cz - 1.4F), 0.0F)
  city_stone_block(
    state,
    pieces,
    s_v(4.0F, 0.8F, 0.16F),
    s_v(0.0F, y + 0.4F, cz + 1.4F),
  )
  crenellate(4.0F, s_v(0.0F, y + 0.8F, cz + 1.4F), 0.0F)
  for side in [-1.0F, 1.0F] {
    city_stone_block(
      state,
      pieces,
      s_v(0.16F, 0.8F, 2.64F),
      s_v(side * 2.0F, y + 0.4F, cz),
    )
    crenellate(2.64F, s_v(side * 2.0F, y + 0.8F, cz), 1.5707963F)
    city_tower(
      state,
      pieces,
      s_v(side * 2.0F, y, cz - 1.4F),
      0.3F,
      1.6F,
      1.0F,
      0xC8C4BC,
    )
    city_tower(
      state,
      pieces,
      s_v(side * 2.0F, y, cz + 1.4F),
      0.3F,
      1.6F,
      1.0F,
      0xC8C4BC,
    )
  }
  // the mound is faced in the castle's stone, as the town's terraces are in theirs: a wall
  // flush with the top, a ledge, and a lower wall on the first terrace. Both open at the
  // front, where the stair comes up from the harbour front
  city_revetment(state, pieces, 4.1F, 2.2F, y + 0.1F, 0.66F, "castle-wall")
  city_revetment(state, pieces, 5.8F, 0.3F, 2.4F, 0.66F, "castle-mound")
  // the stair: fifteen steps from the promenade's deck to the top wall, each a block that
  // reaches below the ground it stands on and is faced in the quay's stone, with a block of
  // the cheek on either side a hand's breadth higher
  for step in 0..<15 {
    let top = y - 0.22F * Float::from_int(step + 1)
    let z = cz - 4.725F - 0.25F * Float::from_int(step)
    city_static(
      city_unit_box(state),
      s_v(0.0F, (top + 0.5F) / 2.0F, z),
      s_v(1.0F, top - 0.5F, 0.25F),
      Vec3F::zero(),
      0x8A857B,
      0.9F,
      texture=rock,
      uv=(2.0F, 1.0F),
      label="castle-stair",
    )
    for side in [-1.0F, 1.0F] {
      city_static(
        city_unit_box(state),
        s_v(side * 0.57F, (top + 0.8F) / 2.0F, z),
        s_v(0.14F, top + 0.3F - 0.5F, 0.25F),
        Vec3F::zero(),
        0x8A857B,
        0.9F,
        texture=rock,
        uv=(2.0F, 1.0F),
        label="castle-stair",
      )
    }
  }
  // the keep and its roof
  city_stone_block(
    state,
    pieces,
    s_v(1.3F, 1.9F, 1.1F),
    s_v(0.2F, y + 0.95F, cz + 0.25F),
  )
  city_static(
    city_mesh(
      state,
      "city-roof-pyramid",
      city_cylinder_spec(0.7071068F, 0.0F, 1.0F, 4),
    ),
    s_v(0.2F, y + 1.9F, cz + 0.25F),
    s_v(1.5F, 0.85F, 1.3F),
    s_v(0.0F, 0.7853982F, 0.0F),
    0x2F7F86,
    0.5F,
    clearcoat=0.2F,
    label="keep-roof",
  )
  city_flag(
    state,
    s_v(0.2F, y + 2.75F, cz + 0.25F),
    0.26F,
    pieces.banner,
    CITY_TRACK_FLAGS,
    301,
  )
  // the gatehouse: a block over the gate between two small turrets
  city_stone_block(
    state,
    pieces,
    s_v(1.0F, 1.0F, 0.34F),
    s_v(0.0F, y + 0.5F, cz - 1.4F),
  )
  city_static(
    city_unit_box(state),
    s_v(0.0F, y + 0.26F, cz - 1.575F),
    s_v(0.36F, 0.52F, 0.012F),
    Vec3F::zero(),
    0x1A1410,
    0.85F,
    label="gate",
  )
  for side in [-1.0F, 1.0F] {
    city_tower(
      state,
      pieces,
      s_v(side * 0.52F, y, cz - 1.4F),
      0.13F,
      1.2F,
      0.45F,
      0xC8C4BC,
    )
    city_static(
      city_sheet(state),
      s_v(side * 0.28F, y + 0.74F, cz - 1.59F),
      s_v(0.14F, 0.42F, 1.0F),
      Vec3F::zero(),
      0xFFFFFF,
      0.85F,
      texture=pieces.banner_red,
      label="banner",
    )
  }
  // the tall tower and the crystal on its spire
  city_tower(
    state,
    pieces,
    s_v(-0.7F, y, cz + 0.6F),
    0.36F,
    3.0F,
    1.7F,
    0xC8C4BC,
  )
  city_flag(
    state,
    s_v(0.95F, y + 2.6F, cz + 1.4F),
    0.2F,
    pieces.banner_red,
    CITY_TRACK_FLAGS + 1,
    302,
  )
  let tip = y + 3.0F + 1.7F
  let crystal = s_spawn_mesh(
    state,
    city_orb(state),
    s_v(-0.7F, tip + 0.13F, cz + 0.6F),
    s_v(0.14F, 0.22F, 0.14F),
    Vec3F::zero(),
    0x9FECFF,
    label="crystal",
  )
  s_mat(state, crystal, 0.0F, 0.2F, emissive=3.0F)
  let halo = s_spawn_mesh(
    state,
    city_orb(state),
    s_v(-0.7F, tip + 0.13F, cz + 0.6F),
    s_v(0.6F, 0.6F, 0.6F),
    Vec3F::zero(),
    0x7FD8FF,
    label="crystal-halo",
  )
  s_mat(state, halo, 0.0F, 1.0F, emissive=0.8F)
  engine_do(state, "opacity", [to_js(halo), to_js(0.14F)])
  engine_do(state, "opacityMode", [to_js(halo), to_js("additive")])
  crystal
}

///|
// a box of the castle's stone: the wall atlas with its lit arrow slits
fn city_stone_block(
  state : AppState,
  pieces : CityPieces,
  size : Vec3F,
  at : Vec3F,
  yaw~ : Float = 0.0F,
) -> Unit {
  city_static(
    city_unit_box(state),
    at,
    size,
    s_v(0.0F, yaw, 0.0F),
    0xB9B6AE,
    0.86F,
    emissive=1.2F,
    texture=pieces.stone,
    glow=pieces.stone_glow,
    label="castle-wall",
  )
}

///|
// a unit length of battlement: sixteen merlons a unit deep, scaled to a wall
fn city_merlons(state : AppState) -> Array[JsObject] {
  let parts : Array[JsObject] = []
  for index in 0..<16 {
    parts.push(
      s_merge_part(
        city_unit_box(state),
        s_v(Float::from_int(index) / 16.0F - 0.46875F, 0.045F, 0.0F),
        s_v(1.0F / 36.0F, 0.09F, 1.0F),
      ),
    )
  }
  parts
}

///|
// a lantern on a post `height` tall, standing on the ground at `at`

///|
// One ring of the mound's facing: fourteen lengths of a box a unit thick with
// their centres `radius` from the ward's middle, standing from `bottom` to
// `top`. The length at the front is two pieces, leaving a gap `gate_half` wide
// on either side of the middle for the stair. A length runs a little past its
// neighbours so the corners meet
fn city_revetment(
  state : AppState,
  pieces : CityPieces,
  radius : Float,
  bottom : Float,
  top : Float,
  gate_half : Float,
  label : String,
) -> Unit {
  let cz = CITY_CASTLE_Z
  let sides = 14
  let turn = 6.2831853F / Float::from_int(sides)
  let piece = fn(a0 : Float, a1 : Float) -> Unit {
    let dx = (s_sin(a1) - s_sin(a0)) * radius
    let dz = (s_cos(a1) - s_cos(a0)) * radius
    city_static(
      city_unit_box(state),
      s_v(
        (s_sin(a0) + s_sin(a1)) * radius / 2.0F,
        (bottom + top) / 2.0F,
        cz + (s_cos(a0) + s_cos(a1)) * radius / 2.0F,
      ),
      s_v(city_sqrt(dx * dx + dz * dz) * 1.04F, top - bottom, 1.0F),
      s_v(0.0F, s_atan2(-dz, dx), 0.0F),
      0xB9B6AE,
      0.86F,
      emissive=1.2F,
      texture=pieces.stone,
      glow=pieces.stone_glow,
      label~,
    )
  }
  // the angle from the middle to the end of the gap
  let gap = s_atan2(
    gate_half,
    city_sqrt(radius * radius - gate_half * gate_half),
  )
  for side in 0..<sides {
    let a0 = turn * Float::from_int(side) - turn / 2.0F
    let a1 = a0 + turn
    if side * 2 == sides {
      piece(a0, 3.1415927F - gap)
      piece(3.1415927F + gap, a1)
    } else {
      piece(a0, a1)
    }
  }
}

///|
// a lantern's cage about a light at the origin: a plate under it, a cap over it
// and four bars between
fn city_lantern_cage(state : AppState) -> Int32 {
  let box = city_unit_box(state)
  let bars : Array[JsObject] = [
    s_merge_part(box, s_v(0.0F, 0.006F, 0.0F), s_v(0.09F, 0.012F, 0.09F)),
    s_merge_part(box, s_v(0.0F, 0.114F, 0.0F), s_v(0.11F, 0.016F, 0.11F)),
  ]
  for side_x in [-1.0F, 1.0F] {
    for side_z in [-1.0F, 1.0F] {
      bars.push(
        s_merge_part(
          box,
          s_v(side_x * 0.04F, 0.06F, side_z * 0.04F),
          s_v(0.013F, 0.104F, 0.013F),
        ),
      )
    }
  }
  city_mesh(state, "city-lantern-cage", city_merge_spec(bars))
}

///|
fn city_lantern(
  state : AppState,
  at : Vec3F,
  height : Float,
  warm~ : Int32 = 0xFFA040,
) -> Unit {
  city_static(
    city_post(state),
    s_v(at.x, at.y + height / 2.0F, at.z),
    s_v(1.0F, height, 1.0F),
    Vec3F::zero(),
    0x4A3826,
    0.85F,
    label="lamp-post",
  )
  // the light in a cage: a plate under it, a cap over it and four bars, so that it
  // reads as a lantern from a step away and not as a ball on a stick. The cage is
  // one mesh, a part of its batch per lantern: a merge holds two hundred and
  // fifty-six parts, and six each was over
  let top = at.y + height
  city_static(
    city_lantern_cage(state),
    s_v(at.x, top, at.z),
    Vec3F::one(),
    Vec3F::zero(),
    0x1A1410,
    0.85F,
    label="lantern-cage",
  )
  city_static(
    city_orb(state),
    s_v(at.x, top + 0.06F, at.z),
    s_v(0.042F, 0.05F, 0.042F),
    Vec3F::zero(),
    warm,
    0.3F,
    emissive=1.6F,
    label="lantern",
  )
}

///|
// a round tree or a cypress standing on the ground at (x, z)
fn city_tree(
  state : AppState,
  x : Float,
  z : Float,
  scale : Float,
  cypress~ : Bool = false,
) -> Unit {
  let y = city_height(x, z)
  // three greens, no more: a colour is part of an instance group's key
  let leaves : Array[Int32] = [0x4C7E3A, 0x3E7444]
  let leaf = leaves[(city_hash(x, z, 61.0F) * 2.0F).to_int()]
  if cypress {
    city_static(
      city_cypress(state),
      s_v(x, y - 0.02F, z),
      s_v(scale, scale, scale),
      Vec3F::zero(),
      0x2E5A34,
      0.88F,
      label="cypress",
    )
  } else {
    city_static(
      city_post(state),
      s_v(x, y + 0.2F * scale, z),
      s_v(scale, 0.5F * scale, scale),
      Vec3F::zero(),
      0x4C3826,
      0.9F,
      label="trunk",
    )
    city_static(
      city_crown(state),
      s_v(x, y + 0.62F * scale, z),
      s_v(0.8F * scale, 0.74F * scale, 0.8F * scale),
      Vec3F::zero(),
      leaf,
      0.88F,
      label="crown",
    )
  }
}

///|
// A floating island: the rock with a cap of grass, a tree and a lantern on it,
// crystals lit from inside under it and, for the one that carries it, a
// waterfall. Everything on it is placed in the island's own frame, so all of it
// rides the island's track. The island's entity comes back for that track.
fn city_island(
  state : AppState,
  pieces : CityPieces,
  at : Vec3F,
  scale : Float,
  fall~ : Bool = false,
) -> Int32 {
  let rock = s_spawn_mesh(
    state,
    city_rock_mesh(state, "city-island-rock", 7.0F, 18, 24),
    at,
    s_v(scale, scale, scale),
    Vec3F::zero(),
    0xFFFFFF,
    label="floating-island",
  )
  s_mat(state, rock, 0.0F, 0.9F)
  let grass = s_spawn_mesh(
    state,
    city_island_grass(state),
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0x6E9E46,
    label="island-grass",
  )
  s_mat(state, grass, 0.0F, 0.9F)
  let tree = s_spawn_mesh(
    state,
    city_cypress(state),
    s_v(-0.22F, 0.17F, 0.16F),
    s_v(0.62F, 0.62F, 0.62F),
    Vec3F::zero(),
    0x37683C,
    label="island-tree",
  )
  s_mat(state, tree, 0.0F, 0.88F)
  let light = s_spawn_mesh(
    state,
    city_orb(state),
    s_v(0.52F, 0.34F, -0.3F),
    s_v(0.065F, 0.065F, 0.065F),
    Vec3F::zero(),
    0xFFC070,
    label="island-lantern",
  )
  s_mat(state, light, 0.0F, 0.3F, emissive=1.8F)
  for part in [grass, tree, light] {
    engine_do(state, "parent", [to_js(part), to_js(rock)])
  }
  // crystals under the rock, lit from inside
  for
    (dx, dz, drop, size) in [
      (0.1F, -0.25F, 0.62F, 0.085F),
      (-0.3F, 0.1F, 0.5F, 0.06F),
      (0.36F, 0.2F, 0.4F, 0.05F),
    ] {
    let shard = s_spawn_mesh(
      state,
      city_orb(state),
      s_v(dx, -drop, dz),
      s_v(size, size * 1.7F, size),
      Vec3F::zero(),
      0x8FF0E0,
      label="island-crystal",
    )
    s_mat(state, shard, 0.0F, 0.2F, emissive=2.2F)
    engine_do(state, "parent", [to_js(shard), to_js(rock)])
  }
  if fall {
    // three sheets end to end, each fainter, all scrolling the same water
    for sheet in 0..<3 {
      let fall_sheet = s_spawn_mesh(
        state,
        city_sheet(state),
        s_v(0.6F, -0.3F - Float::from_int(sheet) * 0.64F, -0.86F),
        s_v(0.28F, 0.65F, 1.0F),
        s_v(-0.05F, 0.0F, 0.0F),
        0xB8DCEE,
        label="waterfall",
      )
      s_mat(state, fall_sheet, 0.0F, 0.6F, emissive=0.8F)
      engine_do(state, "texture", [to_js(fall_sheet), to_js(pieces.fall)])
      engine_do(state, "opacity", [
        to_js(fall_sheet),
        to_js([0.8F, 0.5F, 0.22F][sheet]),
      ])
      engine_do(state, "opacityMode", [to_js(fall_sheet), to_js("additive")])
      engine_do(state, "parent", [to_js(fall_sheet), to_js(rock)])
      s_track_keys(
        state,
        CITY_TRACK_FALL + sheet,
        fall_sheet,
        "uvOffset",
        "loop",
        "linear",
        CITY_LOOP / 12,
        [
          s_key4(0.0F, 0.0F, 0.0F, 0.0F),
          s_key4(Float::from_int(CITY_LOOP / 12), 0.0F, 1.0F, 0.0F),
        ],
      )
    }
  }
  rock
}

///|
// a chip of rock beside an island. With a track it floats on its own, rising and
// falling; the default budget has more chips than it has tracks.
fn city_shard_at(
  state : AppState,
  at : Vec3F,
  scale : Float,
  yaw : Float,
  track : Int32,
  seed : Int32,
) -> Unit {
  let shard = s_spawn_mesh(
    state,
    city_rock_mesh(state, "city-chip-rock", 7.0F, 10, 12),
    at,
    s_v(scale, scale * 1.3F, scale),
    s_v(2.4F, yaw, 0.3F),
    0xFFFFFF,
    label="floating-shard",
  )
  s_mat(state, shard, 0.0F, 0.9F)
  if track > 0 {
    s_track_noise(
      state,
      track,
      shard,
      "position",
      CITY_LOOP,
      Vec3F::zero(),
      s_v(0.05F, 0.14F, 0.05F),
      1.2F,
      2,
      seed,
      relative=true,
    )
  }
}

///|
// a wooden pier out into the harbour from the quay, on posts, with lanterns
fn city_pier(
  state : AppState,
  x : Float,
  z_from : Float,
  z_to : Float,
  wood : Int32,
) -> Unit {
  let length = z_from - z_to
  // the deck is its own entity: the planks repeat along it and the two piers are
  // not the same length
  let deck = city_box(
    state,
    s_v(x, 0.6F, z_to + length / 2.0F),
    s_v(0.9F, 0.07F, length),
    0.0F,
    0x8A6A48,
    "pier",
    rough=0.75F,
  )
  engine_do(state, "texture", [to_js(deck), to_js(wood)])
  s_uv(state, deck, 1.0F, 16.0F, 0.0F, 0.0F)
  let posts = (length / 0.6F).to_int() + 1
  for index in 0..<posts {
    let z = z_to + Float::from_int(index) * 0.6F
    for side in [-1.0F, 1.0F] {
      city_static(
        city_post(state),
        s_v(x + side * 0.4F, 0.2F, z),
        s_v(1.1F, 1.0F, 1.1F),
        Vec3F::zero(),
        0x4A3826,
        0.85F,
        label="pier-post",
      )
    }
  }
  for side in [-1.0F, 1.0F] {
    city_lantern(state, s_v(x + side * 0.36F, 0.635F, z_to + 0.1F), 0.34F)
  }
}

///|
// a boat at rest beside a pier: it rides two tracks of its own, a rise and fall
// and a lean
fn city_boat_at(
  state : AppState,
  x : Float,
  z : Float,
  yaw : Float,
  index : Int32,
) -> Unit {
  let boat = city_rigged_boat(state, s_v(x, 0.0F, z), yaw, 1.1F, "boat")
  s_track_noise(
    state,
    CITY_TRACK_BOATS + index * 2,
    boat,
    "position",
    CITY_LOOP,
    Vec3F::zero(),
    s_v(0.012F, 0.035F, 0.012F),
    0.9F,
    2,
    40 + index,
    relative=true,
  )
  s_track_noise(
    state,
    CITY_TRACK_BOATS + index * 2 + 1,
    boat,
    "rotation",
    CITY_LOOP,
    Vec3F::zero(),
    s_v(0.05F, 0.0F, 0.07F),
    1.1F,
    2,
    50 + index,
    relative=true,
  )
}

///|
// a barrel, a crate or a bale of cloth on the ground at `at`, each `size` wide
fn city_cargo(
  state : AppState,
  kind : Int32,
  at : Vec3F,
  size : Float,
  wood : Int32,
) -> Unit {
  let (mesh, scale, yaw, colour, label) = if kind == 0 {
    (city_barrel(state), s_v(size, size * 1.2F, size), 0.0F, 0x9A7450, "barrel")
  } else {
    (
      city_unit_box(state),
      s_v(size, size * 0.8F, size),
      0.4F,
      0x8A6A48,
      "crate",
    )
  }
  city_static(
    mesh,
    s_v(at.x, at.y + scale.y / 2.0F, at.z),
    scale,
    s_v(0.0F, yaw, 0.0F),
    colour,
    0.8F,
    texture=wood,
    label~,
  )
}

///|
// A wooden crane at the end of a pier: a post, a jib over the water and a rope
// in one mesh, and a crate hanging from the rope. The whole crane turns on its
// foot, so the jib swings out over the water and back; `yaw` is where it points
// in the middle of its swing.
fn city_crane(state : AppState, at : Vec3F, yaw : Float, wood : Int32) -> Unit {
  let crane = city_mesh(
    state,
    "city-crane",
    city_merge_spec([
      s_merge_part(city_post(state), Vec3F::zero(), s_v(1.0F, 1.3F, 1.0F)),
      s_merge_part(
        city_unit_box(state),
        s_v(0.0F, 1.26F, 0.4F),
        s_v(0.05F, 0.05F, 1.0F),
      ),
      s_merge_part(
        city_unit_box(state),
        s_v(0.0F, 1.0F, 0.78F),
        s_v(0.012F, 0.52F, 0.012F),
      ),
    ]),
  )
  let frame = s_spawn_mesh(
    state,
    crane,
    at,
    Vec3F::one(),
    s_v(0.0F, yaw, 0.0F),
    0x5A4430,
    label="crane",
  )
  s_mat(state, frame, 0.0F, 0.8F)
  // the crate hangs from the rope, in the crane's own frame
  let crate = s_spawn_mesh(
    state,
    city_unit_box(state),
    s_v(0.0F, 0.42F, 0.78F),
    s_v(0.16F, 0.128F, 0.16F),
    s_v(0.0F, 0.4F, 0.0F),
    0x8A6A48,
    label="crate",
  )
  s_mat(state, crate, 0.0F, 0.8F)
  engine_do(state, "texture", [to_js(crate), to_js(wood)])
  engine_do(state, "parent", [to_js(crate), to_js(frame)])
  s_track_keys(
    state,
    CITY_TRACK_CRANE,
    frame,
    "rotation",
    "loop",
    "smooth",
    480,
    [
      s_key4(0.0F, 0.0F, yaw + 0.45F, 0.0F),
      s_key4(240.0F, 0.0F, yaw - 0.35F, 0.0F),
      s_key4(480.0F, 0.0F, yaw + 0.45F, 0.0F),
    ],
  )
}

///|
// A boat with its sail up and a lantern at its mast: the sail and the lantern
// are the boat's children, so they go where it goes. The boat comes back for
// its tracks.
fn city_rigged_boat(
  state : AppState,
  at : Vec3F,
  yaw : Float,
  scale : Float,
  label : String,
) -> Int32 {
  let boat = s_spawn_mesh(
    state,
    city_boat(state),
    at,
    s_v(scale, scale, scale),
    s_v(0.0F, yaw, 0.0F),
    0x6E4E34,
    label~,
  )
  s_mat(state, boat, 0.0F, 0.7F)
  engine_do(state, "texture", [
    to_js(boat),
    to_js(s_proc_tex(state, "wood", 128, 128, 7)),
  ])
  let sail = s_spawn_mesh(
    state,
    city_sail(state),
    s_v(0.04F, 0.7F, 0.0F),
    Vec3F::one(),
    Vec3F::zero(),
    0xDCCFAC,
    label="sail",
  )
  s_mat(state, sail, 0.0F, 0.9F, emissive=0.12F)
  let light = s_spawn_mesh(
    state,
    city_orb(state),
    s_v(0.06F, 1.16F, 0.0F),
    s_v(0.06F, 0.06F, 0.06F),
    Vec3F::zero(),
    0xFFC070,
    label="boat-lantern",
  )
  s_mat(state, light, 0.0F, 0.3F, emissive=1.8F)
  for part in [sail, light] {
    engine_do(state, "parent", [to_js(part), to_js(boat)])
  }
  boat
}

///|
// A boat under way round an ellipse in the harbour, its bow along the way: one
// lap takes `period` ticks, which has to be a multiple of thirty-six. It takes
// two tracks, `track` for its place and the next for its heading.
fn city_sailing_boat(
  state : AppState,
  centre : Vec3F,
  rx : Float,
  rz : Float,
  period : Int32,
  phase : Float,
  track : Int32,
) -> Unit {
  let boat = city_rigged_boat(state, centre, 0.0F, 1.0F, "sailing-boat")
  // one at the tiller, a child of the boat: the same figure on both boats
  ignore(
    folk_standing(
      state,
      "city-still-boatman",
      [
        (
          folk_dress(0x2E4A5E, 0xC98E66, 2, 0x3A2A1E, 0, 0xB8422E),
          folk_still(
            [0.3F, 0.6F, 0.95F, 0.5F, 0.1F, 0.0F, -0.16F, 0.0F],
            spread=0.12F,
            head=0.7F,
          ),
          Vec3F::zero(),
        ),
      ],
      s_v(-0.3F, 0.17F, 0.0F),
      0.0F,
      label="boatman",
      scale=0.86F,
      parent=boat,
    ),
  )
  let step = period / 36
  let place : Array[JsValue] = []
  let heading : Array[JsValue] = []
  let mut yaw = 0.0F
  for k in 0..<=36 {
    let omega = 6.2831853F * Float::from_int(k) / 36.0F + phase
    place.push(
      s_key4(
        Float::from_int(k * step),
        centre.x + rx * s_cos(omega),
        centre.y,
        centre.z + rz * s_sin(omega),
      ),
    )
    // the bow follows the way: the boat's +x axis is its length
    let raw = s_atan2(-rz * s_cos(omega), -rx * s_sin(omega))
    yaw = if k == 0 { raw } else { yaw + s_wrap_angle(raw - yaw) }
    heading.push(s_key4(Float::from_int(k * step), 0.0F, yaw, 0.0F))
  }
  s_track_keys(state, track, boat, "position", "loop", "linear", period, place)
  s_track_keys(
    state,
    track + 1,
    boat,
    "rotation",
    "loop",
    "linear",
    period,
    heading,
  )
}

///|
// the windows of one quarter of the town — every house of one wall colour —
// by `keys` of tick and level
fn city_quarter(
  state : AppState,
  tint : Int32,
  track : Int32,
  keys : Array[JsValue],
) -> Unit {
  let houses = city_static_id("house", tint)
  if houses > 0 {
    s_track_keys(
      state,
      track,
      houses,
      "emissive",
      "loop",
      "linear",
      CITY_LOOP,
      keys,
    )
  }
}

///|
// the lighthouse's beam: light that leaves the lamp wide and thins to nothing
// four and a half units out, each way, going round three times a loop
fn city_lighthouse_beam(state : AppState, at : Vec3F) -> Unit {
  let cone = city_mesh(
    state,
    "city-beam-cone",
    city_cylinder_spec(0.12F, 0.0F, 1.0F, 8),
  )
  let beam = s_spawn_mesh(
    state,
    city_mesh(
      state,
      "city-beam",
      city_merge_spec([
        s_merge_part(
          cone,
          s_v(0.5F, 0.0F, 0.0F),
          Vec3F::one(),
          rot=s_v(0.0F, 0.0F, -1.5707963F),
        ),
        s_merge_part(
          cone,
          s_v(-0.5F, 0.0F, 0.0F),
          Vec3F::one(),
          rot=s_v(0.0F, 0.0F, 1.5707963F),
        ),
      ]),
    ),
    at,
    s_v(4.5F, 2.5F, 2.5F),
    Vec3F::zero(),
    0xBFE8FF,
    label="lighthouse-beam",
  )
  s_mat(state, beam, 0.0F, 0.6F, emissive=1.2F)
  let fade = s_upload_bytes_cached(
    state,
    "city-beam",
    4,
    64,
    @core.TEXTURE_WRAP_CLAMP,
    city_beam_light,
  )
  engine_do(state, "texture", [to_js(beam), to_js(fade)])
  engine_do(state, "opacity", [to_js(beam), to_js(0.3F)])
  engine_do(state, "opacityMode", [to_js(beam), to_js("additive")])
  s_track_keys(
    state,
    CITY_TRACK_BEAM,
    beam,
    "rotation",
    "loop",
    "linear",
    480,
    [
      s_key4(0.0F, 0.0F, 0.0F, 0.0F),
      s_key4(480.0F, 0.0F, -city_turns(1.0F), 0.0F),
    ],
    angles=true,
  )
}

///|
// smoke from a chimney: a slow stream of pale puffs that leans as it rises
fn city_smoke(state : AppState, at : Vec3F, seed : Int32) -> Unit {
  let puff = s_spawn_mesh(
    state,
    city_orb(state),
    at,
    s_v(0.042F, 0.042F, 0.042F),
    Vec3F::zero(),
    0x9AA6B4,
    label="chimney-smoke",
  )
  s_mat(state, puff, 0.0F, 1.0F)
  engine_do(state, "opacity", [to_js(puff), to_js(0.11F)])
  let stream = js_object_new()
  js_set(stream, "target", to_js(puff))
  js_set(stream, "count", to_js(28))
  js_set(stream, "speed", to_js(0.16F))
  js_set(stream, "spread", to_js(0.35F))
  js_set(stream, "tilt", to_js(0.25F))
  js_set(stream, "gravity", to_js(0.0F))
  js_set(stream, "life", to_js(360))
  js_set(stream, "period", to_js(360))
  js_set(stream, "seed", to_js(seed))
  js_set(stream, "floor", to_js(-1.0F))
  engine_do(state, "emitter", [to_js(stream)])
}

///|
// the square's fountain: a low crown of bright drops that rise and fall back
fn city_fountain(state : AppState, at : Vec3F) -> Unit {
  let drop = s_spawn_mesh(
    state,
    city_orb(state),
    at,
    s_v(0.022F, 0.022F, 0.022F),
    Vec3F::zero(),
    0xBFE8FF,
    label="fountain",
  )
  s_mat(state, drop, 0.0F, 0.3F, emissive=1.2F)
  engine_do(state, "opacity", [to_js(drop), to_js(0.6F)])
  engine_do(state, "opacityMode", [to_js(drop), to_js("additive")])
  let jet = js_object_new()
  js_set(jet, "target", to_js(drop))
  js_set(jet, "count", to_js(36))
  js_set(jet, "speed", to_js(0.9F))
  js_set(jet, "spread", to_js(0.4F))
  js_set(jet, "tilt", to_js(0.0F))
  js_set(jet, "gravity", to_js(1.6F))
  js_set(jet, "life", to_js(60))
  js_set(jet, "period", to_js(60))
  js_set(jet, "seed", to_js(5))
  js_set(jet, "floor", to_js(-1.0F))
  engine_do(state, "emitter", [to_js(jet)])
}

///|
// a shooting star: a line of bright drops thrown nearly along the sky, towards
// +x, each stretched along its way and followed by two ghosts. They leave
// `at` over fourteen ticks, `phase` ticks into every `period`.
fn city_shooting_star(
  state : AppState,
  at : Vec3F,
  period : Int32,
  phase : Int32,
) -> Unit {
  let star = s_spawn_mesh(
    state,
    city_orb(state),
    at,
    s_v(0.09F, 0.09F, 0.09F),
    Vec3F::zero(),
    0xD8E8FF,
    label="shooting-star",
  )
  s_mat(state, star, 0.0F, 0.3F, emissive=3.4F)
  engine_do(state, "opacity", [to_js(star), to_js(0.9F)])
  engine_do(state, "opacityMode", [to_js(star), to_js("additive")])
  let fall = js_object_new()
  js_set(fall, "target", to_js(star))
  js_set(fall, "count", to_js(8))
  js_set(fall, "speed", to_js(5.0F))
  js_set(fall, "spread", to_js(0.05F))
  js_set(fall, "tilt", to_js(1.45F))
  js_set(fall, "gravity", to_js(0.0F))
  js_set(fall, "life", to_js(34))
  js_set(fall, "period", to_js(period))
  // a burst of fourteen ticks: the births are then `phase` ticks into the
  // period, not wherever the hash puts them
  js_set(fall, "burst", to_js(14))
  js_set(fall, "phase", to_js(phase))
  js_set(fall, "seed", to_js(3))
  js_set(fall, "trail", to_js(2))
  js_set(fall, "stretch", to_js(1.0F))
  js_set(fall, "floor", to_js(-16.0F))
  engine_do(state, "emitter", [to_js(fall)])
}

///|
// a string of small lights hanging between two lantern posts, sagging a little
fn city_light_string(state : AppState, from : Vec3F, to : Vec3F) -> Unit {
  let count = 6
  for index in 1..<=count {
    let share = Float::from_int(index) / Float::from_int(count + 1)
    let sag = 0.07F * s_sin(share * 3.1415927F)
    city_static(
      city_orb(state),
      s_v(
        from.x + (to.x - from.x) * share,
        from.y + (to.y - from.y) * share - sag,
        from.z + (to.z - from.z) * share,
      ),
      s_v(0.022F, 0.022F, 0.022F),
      Vec3F::zero(),
      0xFFA040,
      0.3F,
      emissive=1.6F,
      label="light-string",
    )
  }
}

///|
// A market stall on the promenade: four posts, a counter, a cloth over the top
// sloping to the street with a skirt of the same cloth and of canvas hanging from
// its edge, crates and fruit on the counter, and a lamp under the cloth
fn city_awning(
  state : AppState,
  at : Vec3F,
  width : Float,
  cloth : Int32,
  wood : Int32,
) -> Unit {
  let post = city_post(state)
  let box = city_unit_box(state)
  for side in [-1.0F, 1.0F] {
    city_static(
      post,
      s_v(at.x + side * width * 0.46F, at.y, at.z - 0.15F),
      s_v(0.7F, 0.36F, 0.7F),
      Vec3F::zero(),
      0x4A3826,
      0.85F,
      label="stall-post",
    )
    city_static(
      post,
      s_v(at.x + side * width * 0.46F, at.y, at.z + 0.15F),
      s_v(0.7F, 0.3F, 0.7F),
      Vec3F::zero(),
      0x4A3826,
      0.85F,
      label="stall-post",
    )
  }
  city_static(
    box,
    s_v(at.x, at.y + 0.33F, at.z),
    s_v(width, 0.012F, 0.33F),
    s_v(-0.2F, 0.0F, 0.0F),
    cloth,
    0.95F,
    emissive=0.25F,
    label="awning",
  )
  // the skirt along the street side, the cloth and canvas by turns
  let count = 6
  for index in 0..<count {
    let x = at.x -
      width / 2.0F +
      (Float::from_int(index) + 0.5F) * width / Float::from_int(count)
    let plain = index % 2 == 1
    city_static(
      box,
      s_v(x, at.y + 0.335F, at.z - 0.162F),
      s_v(width / Float::from_int(count), 0.05F, 0.008F),
      Vec3F::zero(),
      if plain {
        0xE8DCC0
      } else {
        cloth
      },
      0.95F,
      emissive=0.25F,
      label="awning-skirt",
    )
  }
  city_static(
    box,
    s_v(at.x, at.y + 0.07F, at.z + 0.02F),
    s_v(width * 0.9F, 0.14F, 0.24F),
    Vec3F::zero(),
    0x8A6A48,
    0.8F,
    texture=wood,
    label="stall-table",
  )
  // what is for sale: three crates and two piles of oranges
  for index in 0..<3 {
    city_static(
      box,
      s_v(
        at.x - width * 0.3F + Float::from_int(index) * width * 0.3F,
        at.y + 0.17F,
        at.z + 0.05F,
      ),
      s_v(0.07F, 0.055F, 0.06F),
      s_v(0.0F, 0.2F * Float::from_int(index) - 0.2F, 0.0F),
      0x8A6A48,
      0.8F,
      texture=wood,
      label="stall-crate",
    )
  }
  for pile in 0..<2 {
    for orange in 0..<3 {
      city_static(
        city_orb(state),
        s_v(
          at.x -
          width * 0.12F +
          Float::from_int(pile) * width * 0.26F +
          (Float::from_int(orange % 2) - 0.5F) * 0.024F,
          at.y + 0.164F + Float::from_int(orange / 2) * 0.02F,
          at.z - 0.045F,
        ),
        s_v(0.021F, 0.021F, 0.021F),
        Vec3F::zero(),
        0xE0903A,
        0.7F,
        label="stall-fruit",
      )
    }
  }
  city_static(
    city_orb(state),
    s_v(at.x + width * 0.3F, at.y + 0.29F, at.z - 0.1F),
    s_v(0.028F, 0.034F, 0.028F),
    Vec3F::zero(),
    0xFFA040,
    0.3F,
    emissive=1.6F,
    label="stall-lamp",
  )
}

///|
// a bench: a seat, a back on its -z side, and two legs of iron. It joins the
// batches the posts and the gate already fill
fn city_bench(state : AppState, at : Vec3F, yaw : Float) -> Unit {
  let box = city_unit_box(state)
  let turned = fn(dx : Float, dz : Float) -> Vec3F {
    s_v(
      at.x + dx * s_cos(yaw) + dz * s_sin(yaw),
      0.0F,
      at.z - dx * s_sin(yaw) + dz * s_cos(yaw),
    )
  }
  let seat = turned(0.0F, 0.0F)
  let back = turned(0.0F, -0.045F)
  let facing = s_v(0.0F, yaw, 0.0F)
  city_static(
    box,
    s_v(seat.x, at.y + 0.06F, seat.z),
    s_v(0.34F, 0.016F, 0.09F),
    facing,
    0x4A3826,
    0.85F,
    label="bench",
  )
  city_static(
    box,
    s_v(back.x, at.y + 0.105F, back.z),
    s_v(0.34F, 0.07F, 0.012F),
    facing,
    0x4A3826,
    0.85F,
    label="bench",
  )
  for side in [-1.0F, 1.0F] {
    let leg = turned(side * 0.14F, 0.0F)
    city_static(
      box,
      s_v(leg.x, at.y + 0.026F, leg.z),
      s_v(0.016F, 0.052F, 0.08F),
      facing,
      0x1A1410,
      0.85F,
      label="bench",
    )
  }
}

///|
// what holds a boat to a pier: a bollard on the deck and a rope from it to the
// boat's bow. The ropes are tubes that sag a little, merged into one mesh
fn city_moorings(state : AppState, ties : Array[(Vec3F, Vec3F)]) -> Unit {
  let parts : Array[JsObject] = []
  for index in 0..<ties.length() {
    let (post, bow) = ties[index]
    let spec = js_object_new()
    js_set(spec, "kind", to_js("tube"))
    js_set(spec, "radius", to_js(0.006F))
    js_set(spec, "segments", to_js(5))
    js_set(spec, "miter", to_js(1))
    js_set(
      spec,
      "path",
      to_js(
        js_array_from([
          s_pt3(post.x, post.y + 0.05F, post.z),
          s_pt3(
            (post.x + bow.x) / 2.0F,
            (post.y + 0.05F + bow.y) / 2.0F - 0.045F,
            (post.z + bow.z) / 2.0F,
          ),
          s_pt3(bow.x, bow.y, bow.z),
        ]),
      ),
    )
    parts.push(
      s_merge_part(
        city_mesh(state, "city-rope-\{index}", spec),
        Vec3F::zero(),
        Vec3F::one(),
      ),
    )
    city_static(
      city_post(state),
      s_v(post.x, post.y + 0.035F, post.z),
      s_v(2.4F, 0.07F, 2.4F),
      Vec3F::zero(),
      0x1A1410,
      0.85F,
      label="bollard",
    )
    city_static(
      city_orb(state),
      s_v(post.x, post.y + 0.072F, post.z),
      s_v(0.045F, 0.03F, 0.045F),
      Vec3F::zero(),
      0x1A1410,
      0.85F,
      label="bollard",
    )
  }
  city_static(
    city_mesh(state, "city-ropes", city_merge_spec(parts)),
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0x9A8468,
    0.95F,
    label="rope",
  )
}

///|
fn build_scene_13_city(state : AppState) -> Unit {
  engine_do(state, "reset", [to_js(113)])
  city_batches.clear()
  city_static_entities.clear()
  city_chimneys.clear()
  city_part_meshes.clear()
  let budget = js_object_new()
  js_set(budget, "entities", to_js(1024))
  engine_do(state, "worldBudget", [to_js(budget)])
  // the colour maps of a city seen from up close are past the default tier's
  // eight megabytes once the twelve chapters before it are in the store
  let assets = js_object_new()
  js_set(assets, "tier", to_js("hero"))
  engine_do(state, "assetBudget", [to_js(assets)])
  let pieces = city_pieces(state)
  let wood = s_proc_tex(state, "wood", 128, 128, 7)
  let rock = s_upload_bytes_cached(
    state,
    "city-rock",
    128,
    128,
    @core.TEXTURE_WRAP_REPEAT,
    city_rock,
  )
  let detail = s_upload_bytes_cached(
    state,
    "city-ground-detail",
    256,
    256,
    @core.TEXTURE_WRAP_REPEAT,
    city_ground_detail,
  )
  city_build_ground(state, detail)
  let water = city_water(state)
  // the quay along the shore and the promenade behind it
  let quay = city_box(
    state,
    s_v(0.0F, (CITY_T1 - 0.15F - 0.4F) / 2.0F, 2.0F),
    s_v(16.0F, CITY_T1 + 0.25F, 0.2F),
    0.0F,
    0xC4BEB0,
    "quay",
  )
  engine_do(state, "texture", [to_js(quay), to_js(rock)])
  s_uv(state, quay, 16.0F, 2.0F, 0.0F, 0.0F)
  let walk = city_box(
    state,
    s_v(0.0F, CITY_T1 - 0.08F, 2.55F),
    s_v(16.0F, 0.1F, 1.3F),
    0.0F,
    0x9C968A,
    "promenade",
  )
  engine_do(state, "texture", [to_js(walk), to_js(rock)])
  s_uv(state, walk, 16.0F, 1.3F, 0.0F, 0.0F)
  city_static(
    city_mesh(
      state,
      "city-tower-wall-centred",
      city_cylinder_spec(0.5F, 0.5F, 1.0F, 12, atlas=true),
    ),
    s_v(-3.2F, CITY_T1 + 0.08F, 3.9F),
    s_v(0.44F, 0.2F, 0.44F),
    Vec3F::zero(),
    0xA8A49C,
    0.86F,
    texture=rock,
    label="well",
  )
  // the walls that hold up the second and the third terrace
  city_terrace_wall(state, rock, CITY_T1, 4.32F, -7.9F, 7.9F)
  city_terrace_wall(state, rock, CITY_T2, 8.12F, -7.9F, 7.9F)
  // the terraces, each with a row facing the water and one behind it
  city_street(
    state,
    pieces,
    3.7F,
    CITY_T1,
    -7.7F,
    -5.2F,
    0.45F,
    0.75F,
    0.7F,
    1.05F,
    1.0F,
  )
  city_street(
    state,
    pieces,
    3.7F,
    CITY_T1,
    -1.2F,
    7.7F,
    0.45F,
    0.75F,
    0.7F,
    1.05F,
    2.0F,
  )
  city_street(
    state,
    pieces,
    4.95F,
    CITY_T1,
    -7.7F,
    7.7F,
    0.48F,
    0.8F,
    0.9F,
    1.3F,
    3.0F,
  )
  city_street(
    state,
    pieces,
    7.55F,
    CITY_T2,
    -7.7F,
    7.7F,
    0.45F,
    0.72F,
    0.75F,
    1.1F,
    4.0F,
  )
  city_street(
    state,
    pieces,
    9.0F,
    CITY_T2,
    -7.7F,
    7.7F,
    0.48F,
    0.78F,
    0.95F,
    1.4F,
    5.0F,
    towers=true,
  )
  city_street(
    state,
    pieces,
    11.75F,
    CITY_T3,
    -7.4F,
    -3.3F,
    0.48F,
    0.75F,
    0.8F,
    1.2F,
    6.0F,
    towers=true,
  )
  city_street(
    state,
    pieces,
    11.75F,
    CITY_T3,
    3.3F,
    7.4F,
    0.48F,
    0.75F,
    0.8F,
    1.2F,
    7.0F,
    towers=true,
  )
  // the castle above the town
  let crystal = city_castle(state, pieces, rock~)
  // a lighthouse on one headland and a watchtower on the other
  let light_y = city_height(-10.4F, -1.0F)
  city_tower(
    state,
    pieces,
    s_v(-10.4F, light_y - 0.1F, -1.0F),
    0.32F,
    2.0F,
    0.5F,
    0xC8C4BC,
  )
  city_flag(
    state,
    s_v(-10.4F, light_y + 2.5F, -1.0F),
    0.22F,
    pieces.banner_red,
    CITY_TRACK_FLAGS + 2,
    303,
  )
  let watch_y = city_height(10.2F, 0.6F)
  city_tower(
    state,
    pieces,
    s_v(10.2F, watch_y - 0.1F, 0.6F),
    0.24F,
    1.3F,
    0.55F,
    0xC8C4BC,
  )
  // houses up on the headlands, where the ground is level enough
  for
    (x, z, kind, turn, wall, roof) in [
      (-9.6F, 3.4F, 1, 0.5F, 0xF2D8C0, 0xB5502F),
      (9.7F, 4.6F, 4, -0.4F, 0xCEDDE8, 0x4C5864),
      (10.6F, 7.4F, 5, 0.9F, 0xE8E2D0, 0x2F7F7A),
    ] {
    city_place_house(
      state,
      pieces,
      pieces.houses[kind],
      s_v(x, city_height(x, z) - 0.12F, z),
      0.56F,
      1.0F,
      0.46F,
      0.38F,
      turn,
      wall,
      roof,
    )
  }
  let trees = [
    (-6.4F, 2.9F, 1.0F, false),
    (-4.6F, 4.3F, 0.9F, true),
    (-1.8F, 4.3F, 0.9F, true),
    (1.4F, 6.4F, 1.0F, false),
    (-2.4F, 6.5F, 1.1F, true),
    (5.0F, 6.6F, 0.9F, false),
    (-6.6F, 6.7F, 0.9F, false),
    (1.4F, 10.2F, 1.0F, true),
    (-1.6F, 10.3F, 1.1F, true),
    (8.6F, 10.4F, 1.0F, false),
    (-8.7F, 10.6F, 1.0F, true),
    (-9.3F, -3.4F, 1.2F, false),
    (-11.2F, 1.6F, 1.1F, true),
    (9.4F, -1.4F, 1.2F, false),
    (11.0F, 3.4F, 1.1F, true),
    (-9.2F, 6.8F, 1.2F, false),
    (9.9F, 8.6F, 1.2F, true),
    (3.4F, 3.1F, 0.85F, true),
    (-5.4F, 3.0F, 0.8F, true),
  ]
  for tree in trees {
    city_tree(state, tree.0, tree.1, tree.2, cypress=tree.3)
  }
  // the forest on the slopes round the town. From the harbour the hill behind the
  // town fills most of the sky, and bare it read as a green cloud: cypresses give
  // it a scale. Not on a street, not in the castle's ward, not under the snow, and
  // not where the hill is too steep to stand
  for index in 0..<150 {
    let seed = Float::from_int(index)
    let x = (city_hash(seed, 3.0F, 91.0F) - 0.5F) * 30.0F
    let z = 1.0F + city_hash(seed, 7.0F, 92.0F) * 27.0F
    let y = city_height(x, z)
    let reach = city_sqrt(x * x + (z - CITY_CASTLE_Z) * (z - CITY_CASTLE_Z))
    let dx = city_height(x + 0.4F, z) - city_height(x - 0.4F, z)
    let dz = city_height(x, z + 0.4F) - city_height(x, z - 0.4F)
    let slope = city_sqrt(dx * dx + dz * dz) / 0.8F
    let on_town = s_abs(x) < 8.6F && z < 12.4F && z > -0.5F
    if on_town ||
      reach < 6.0F ||
      y < CITY_T1 + 0.25F ||
      y > 7.6F ||
      slope > 1.5F ||
      city_hash(seed, 11.0F, 93.0F) < 0.12F {
      continue
    }
    city_tree(
      state,
      x,
      z,
      0.9F + city_hash(seed, 13.0F, 94.0F) * 0.6F,
      cypress=true,
    )
  }
  // lanterns down the promenade and round the square
  // more islands far behind the mountain, over the haze: a skyline of them
  for
    (at, scale, yaw) in [
      (s_v(-2.2F, 12.0F, 34.0F), 2.2F, 1.2F),
      (s_v(8.7F, 14.5F, 40.0F), 3.0F, 3.6F),
      (s_v(-9.4F, 10.5F, 26.0F), 1.5F, 5.1F),
    ] {
    let far_rock = s_spawn_mesh(
      state,
      city_rock_mesh(state, "city-chip-rock", 7.0F, 10, 12),
      at,
      s_v(scale, scale, scale),
      s_v(0.0F, yaw, 0.12F),
      0xFFFFFF,
      label="far-island",
    )
    s_mat(state, far_rock, 0.0F, 0.9F)
  }
  let mut x = -7.2F
  while x < 7.4F {
    city_lantern(state, s_v(x, CITY_T1 - 0.03F, 2.3F), 0.5F)
    if x + 1.45F < 7.4F {
      city_light_string(
        state,
        s_v(x, CITY_T1 + 0.44F, 2.3F),
        s_v(x + 1.45F, CITY_T1 + 0.44F, 2.3F),
      )
    }
    x += 1.45F
  }
  city_lantern(state, s_v(-4.9F, CITY_T1, 3.4F), 0.5F)
  city_lantern(state, s_v(-1.5F, CITY_T1, 3.4F), 0.5F)
  city_lantern(state, s_v(-3.2F, CITY_T1, 4.7F), 0.5F)
  // two piers, boats beside them, and the water wheel by the promenade
  city_pier(state, -3.2F, 1.9F, -1.9F, wood)
  city_pier(state, 3.4F, 1.9F, -0.3F, wood)
  // the harbour at work: a crane, cargo on the quay, and stalls along the promenade
  city_crane(state, s_v(-3.2F, 0.64F, -1.75F), 0.5F, wood)
  for
    (kind, x, z, size) in [
      (1, -2.6F, 1.6F, 0.2F),
      (1, -2.38F, 1.74F, 0.14F),
      (0, -3.7F, 1.66F, 0.13F),
      (0, 2.9F, 1.62F, 0.13F),
      (1, 3.95F, 1.68F, 0.18F),
      (1, 1.1F, 1.5F, 0.16F),
      (0, -5.6F, 2.9F, 0.14F),
    ] {
    city_cargo(state, kind, s_v(x, CITY_T1 - 0.04F, z), size, wood)
  }
  city_awning(state, s_v(-4.2F, CITY_T1 - 0.03F, 2.7F), 0.5F, 0xB8382E, wood)
  city_awning(state, s_v(-2.3F, CITY_T1 - 0.03F, 2.7F), 0.5F, 0x2C7C88, wood)
  city_awning(state, s_v(0.3F, CITY_T1 - 0.03F, 2.7F), 0.5F, 0xB8382E, wood)
  city_awning(state, s_v(5.6F, CITY_T1 - 0.03F, 2.7F), 0.5F, 0x2C7C88, wood)
  city_boat_at(state, -4.25F, -0.9F, 0.1F, 0)
  city_boat_at(state, -2.15F, -1.3F, -0.15F, 1)
  city_boat_at(state, 2.35F, -0.8F, 0.25F, 2)
  city_boat_at(state, 4.45F, -0.4F, 3.0F, 3)
  // the boats are tied: a bollard on the pier and a rope to each bow
  city_moorings(state, [
    (s_v(-3.2F, 0.64F, -0.3F), s_v(-3.66F, 0.2F, -0.96F)),
    (s_v(-2.76F, 0.64F, -0.9F), s_v(-1.56F, 0.2F, -1.21F)),
    (s_v(3.36F, 0.64F, -0.1F), s_v(2.93F, 0.2F, -0.95F)),
    (s_v(3.86F, 0.64F, -0.1F), s_v(3.86F, 0.2F, -0.49F)),
  ])
  // benches on the promenade and in the square, their backs to the town
  city_bench(state, s_v(-5.4F, 0.77F, 2.95F), 3.1415927F)
  city_bench(state, s_v(2.6F, 0.77F, 2.95F), 3.1415927F)
  city_bench(state, s_v(-3.9F, 0.8F, 3.95F), 3.1415927F)
  // lanterns where people come and go: the foot and the head of the stair, the
  // gate, the heads of both piers, and the stall
  for side in [-1.0F, 1.0F] {
    city_lantern(state, s_v(side * 0.8F, 0.8F, 3.75F), 0.46F)
    city_lantern(state, s_v(side * 0.86F, 4.2F, 7.0F), 0.5F)
    city_lantern(state, s_v(side * 0.84F, 4.2F, 8.7F), 0.5F)
  }
  city_lantern(state, s_v(-2.98F, 0.64F, 1.35F), 0.6F)
  city_lantern(state, s_v(3.62F, 0.64F, 1.35F), 0.6F)
  city_lantern(state, s_v(-3.62F, 0.77F, 2.38F), 0.7F)
  // those who stand: two guards with spears at the gate of the castle, looking
  // down the stair; a fisher at the end of the west pier and one who watches;
  // the stall's keeper behind the counter
  ignore(
    folk_standing(
      state,
      "city-still-guards",
      [
        (
          folk_dress(0x6E3030, 0xE6B48E, 1, 0x2A1E16, 0, 0),
          folk_still([0.15F, 0.9F, 0.2F, 1.4F, 0.0F, 0.0F, 0.0F, 0.0F], staff=1),
          s_v(0.0F, 0.0F, -0.46F),
        ),
        (
          folk_dress(0x6E3030, 0xC98E66, 1, 0x1E1612, 0, 0),
          folk_still(
            [0.15F, 0.9F, 0.2F, 1.4F, 0.0F, 0.0F, 0.0F, 0.0F],
            head=0.3F,
            staff=1,
          ),
          s_v(0.0F, 0.0F, 0.46F),
        ),
      ],
      s_v(0.0F, 4.2F, 8.62F),
      1.5707963F,
      label="guard",
    ),
  )
  ignore(
    folk_standing(
      state,
      "city-still-pier",
      [
        (
          folk_dress(0x3E5A4E, 0xF2CCA4, 0, 0x3E5A4E, 0, 0),
          folk_still(
            [0.78F, 0.22F, 0.78F, 0.22F, 0.1F, 0.0F, -0.1F, 0.0F],
            spread=0.08F,
            staff=2,
          ),
          s_v(0.0F, 0.0F, -0.13F),
        ),
        (
          folk_dress(0x5A4A6E, 0xE6B48E, 2, 0x4A3424, 0, 0xC24A32),
          folk_still(
            [0.05F, 0.6F, 0.05F, 0.6F, 0.0F, 0.0F, 0.0F, 0.0F],
            head=0.7F,
          ),
          s_v(-0.2F, 0.0F, 0.19F),
        ),
      ],
      s_v(-2.98F, 0.64F, -1.32F),
      1.5707963F,
      label="fisher",
    ),
  )
  ignore(
    folk_standing(
      state,
      "city-still-stall",
      [
        (
          folk_dress(0x8A6A2E, 0xF2CCA4, 0, 0x8A6A2E, 0, 0x2A4A5A),
          folk_still(
            [0.6F, 0.55F, 0.6F, 0.55F, 0.0F, 0.0F, 0.0F, 0.0F],
            spread=0.3F,
          ),
          Vec3F::zero(),
        ),
      ],
      s_v(-4.2F, 0.77F, 2.94F),
      1.5707963F,
      label="stall-keeper",
    ),
  )
  // two boats under way: one lap of the harbour in twelve seconds and one in
  // twenty-four, between the piers and the mouth
  city_sailing_boat(
    state,
    s_v(0.0F, 0.0F, -4.6F),
    5.6F,
    1.9F,
    720,
    0.0F,
    CITY_TRACK_SAILING,
  )
  city_sailing_boat(
    state,
    s_v(-1.0F, 0.0F, -4.8F),
    7.6F,
    2.0F,
    1440,
    2.4F,
    CITY_TRACK_SAILING + 2,
  )
  let wheel = s_spawn_mesh(
    state,
    city_wheel(state),
    s_v(6.9F, 0.26F, 1.72F),
    Vec3F::one(),
    Vec3F::zero(),
    0x5A4230,
    label="water-wheel",
  )
  s_mat(state, wheel, 0.0F, 0.7F)
  s_track_keys(
    state,
    CITY_TRACK_WHEEL,
    wheel,
    "rotation",
    "loop",
    "linear",
    240,
    [
      s_key4(0.0F, 0.0F, 0.0F, 0.0F),
      s_key4(240.0F, 0.0F, 0.0F, city_turns(-1.0F)),
    ],
    angles=true,
  )
  // three islands float above the harbour; chips of rock float beside them
  let islands = [
    (s_v(-3.6F, 8.0F, 3.0F), 1.4F),
    (s_v(7.0F, 9.0F, 5.0F), 1.0F),
    (s_v(-6.6F, 7.0F, 7.0F), 0.7F),
  ]
  for index in 0..<islands.length() {
    let (at, scale) = islands[index]
    let rock_id = city_island(state, pieces, at, scale, fall=index == 0)
    // afloat: a slow rise and fall and a drift sideways
    s_track_noise(
      state,
      CITY_TRACK_ISLANDS + index,
      rock_id,
      "position",
      CITY_LOOP,
      Vec3F::zero(),
      s_v(0.22F, 0.16F, 0.18F),
      0.7F,
      2,
      80 + index,
      relative=true,
    )
  }
  let shards = [
    (s_v(-2.1F, 6.6F, 2.4F), 0.22F, 0.4F),
    (s_v(-5.0F, 6.4F, 3.6F), 0.16F, 1.9F),
    (s_v(-4.2F, 9.4F, 2.0F), 0.12F, 3.0F),
    (s_v(5.8F, 7.6F, 4.2F), 0.15F, 0.9F),
    (s_v(8.0F, 9.8F, 5.6F), 0.11F, 2.4F),
  ]
  for index in 0..<shards.length() {
    let (at, scale, yaw) = shards[index]
    city_shard_at(
      state,
      at,
      scale,
      yaw,
      if index < 2 {
        CITY_TRACK_SHARDS + index
      } else {
        0
      },
      120 + index,
    )
  }
  // eight walkers with lanterns: the promenade, both piers, the square and the
  // quay by the crane. Each one's stride is chosen for the way it covers in a
  // second (a stride of the legs is 0.42 units), that its feet keep to the ground;
  // its bones ride the tracks after the first two hundred
  let walk = CITY_T1 - 0.03F
  city_walker(
    state,
    s_v(-6.8F, walk, 2.42F),
    s_v(0.2F, walk, 2.42F),
    1440,
    21,
    CITY_TRACK_WALKERS + 0,
    CITY_TRACK_FOLK + 0 * 12,
    dress=folk_dress(0x4A3C64, 0xA8724C, 1, 0x1E1612, 0x3A2C50, 0),
    scale=1.04F,
  )
  city_walker(
    state,
    s_v(-0.4F, walk, 2.42F),
    s_v(6.6F, walk, 2.42F),
    1440,
    21,
    CITY_TRACK_WALKERS + 1,
    CITY_TRACK_FOLK + 1 * 12,
    dress=folk_dress(0x7A3E2E, 0xC89068, 1, 0x3A2A1E, 0, 0xD8A040),
    scale=0.97F,
  )
  city_walker(
    state,
    s_v(6.4F, walk, 2.62F),
    s_v(1.0F, walk, 2.62F),
    1440,
    27,
    CITY_TRACK_WALKERS + 2,
    CITY_TRACK_FOLK + 2 * 12,
    dress=folk_dress(0x2E6E62, 0xA87450, 2, 0x1E1612, 0x1F4A42, 0),
    scale=1.0F,
  )
  city_walker(
    state,
    s_v(-2.98F, 0.64F, 1.6F),
    s_v(-2.98F, 0.64F, -1.6F),
    720,
    24,
    CITY_TRACK_WALKERS + 3,
    CITY_TRACK_FOLK + 3 * 12,
    dress=folk_dress(0x5A4632, 0xF0C8A0, 0, 0x5A4632, 0, 0x2A4A5A),
    scale=0.94F,
  )
  city_walker(
    state,
    s_v(-2.98F, 0.64F, -1.6F),
    s_v(-2.98F, 0.64F, 1.6F),
    720,
    24,
    CITY_TRACK_WALKERS + 4,
    CITY_TRACK_FOLK + 4 * 12,
    dress=folk_dress(0x6A2E3E, 0xE0B08A, 1, 0x2A1E16, 0, 0x2A3558),
    scale=1.02F,
  )
  city_walker(
    state,
    s_v(3.62F, 0.64F, 1.6F),
    s_v(3.62F, 0.64F, -0.2F),
    480,
    27,
    CITY_TRACK_WALKERS + 5,
    CITY_TRACK_FOLK + 5 * 12,
    dress=folk_dress(0x2A4A5A, 0xC89068, 2, 0x4A3424, 0x7A6A4A, 0),
    scale=0.98F,
  )
  city_walker(
    state,
    s_v(-4.6F, CITY_T1, 3.3F),
    s_v(-1.8F, CITY_T1, 3.3F),
    720,
    26,
    CITY_TRACK_WALKERS + 6,
    CITY_TRACK_FOLK + 6 * 12,
    dress=folk_dress(0x8A6A3A, 0xF0C8A0, 0, 0x8A6A3A, 0, 0x3A4A7A),
    scale=0.92F,
  )
  city_walker(
    state,
    s_v(-2.0F, walk, 1.45F),
    s_v(-4.4F, walk, 1.45F),
    480,
    21,
    CITY_TRACK_WALKERS + 7,
    CITY_TRACK_FOLK + 7 * 12,
    dress=folk_dress(0x4A3A5A, 0xA87450, 1, 0x1E1612, 0x3A2A4A, 0),
    scale=1.0F,
  )
  // the mist on the water
  let mist = s_spawn(
    state,
    "orb",
    s_v(0.0F, 0.4F, -4.0F),
    s_v(0.02F, 0.02F, 0.02F),
    Vec3F::zero(),
    0xE6EEF6,
    label="harbour-mist",
  )
  engine_do(state, "opacity", [to_js(mist), to_js(0.0F)])
  let field = js_object_new()
  js_set(field, "target", to_js(mist))
  js_set(field, "source", to_js("noise"))
  js_set(field, "octaves", to_js(4))
  js_set(field, "frequency", to_js(0.11F))
  js_set(field, "seed", to_js(83))
  js_set(field, "coverage", to_js(0.62F))
  js_set(field, "detail", to_js(0.3F))
  js_set(field, "warp", to_js(0.1F))
  js_set(field, "baseFeather", to_js(0.2F))
  js_set(field, "density", to_js(0.7F))
  js_set(field, "centre", to_js(vec3_array(s_v(0.0F, 0.1F, -4.5F))))
  js_set(field, "halfExtent", to_js(vec3_array(s_v(12.0F, 0.45F, 9.0F))))
  js_set(field, "extinction", to_js(0.8F))
  js_set(field, "emission", to_js(0.9F))
  js_set(field, "anisotropy", to_js(0.5F))
  js_set(field, "lightSteps", to_js(3))
  js_set(field, "edgeFade", to_js(0.5F))
  js_set(field, "scatterOctaves", to_js(3))
  js_set(field, "powder", to_js(0.2F))
  js_set(field, "ambientGradient", to_js(0.5F))
  engine_do(state, "scatter", [to_js(field)])
  s_track_keys(
    state,
    CITY_TRACK_MIST,
    mist,
    "uvOffset",
    "loop",
    "linear",
    480,
    [s_key4(0.0F, 0.0F, 0.0F, 0.0F), s_key4(480.0F, 1.0F, 0.35F, 0.0F)],
  )
  // lanterns that rise from the end of a pier, and fireflies over the town
  let spark = s_spawn_mesh(
    state,
    city_orb(state),
    s_v(-3.2F, 1.3F, -1.9F),
    s_v(0.06F, 0.06F, 0.06F),
    Vec3F::zero(),
    0xFFA040,
    label="rising-lantern",
  )
  s_mat(state, spark, 0.0F, 0.3F, emissive=1.7F)
  engine_do(state, "opacity", [to_js(spark), to_js(0.6F)])
  engine_do(state, "opacityMode", [to_js(spark), to_js("additive")])
  let rising = js_object_new()
  js_set(rising, "target", to_js(spark))
  js_set(rising, "count", to_js(28))
  js_set(rising, "speed", to_js(0.3F))
  js_set(rising, "spread", to_js(0.5F))
  js_set(rising, "tilt", to_js(0.0F))
  js_set(rising, "gravity", to_js(0.008F))
  js_set(rising, "life", to_js(600))
  js_set(rising, "period", to_js(720))
  js_set(rising, "seed", to_js(17))
  js_set(rising, "floor", to_js(-1.0F))
  engine_do(state, "emitter", [to_js(rising)])
  let fly = s_spawn_mesh(
    state,
    city_orb(state),
    s_v(-1.0F, 3.6F, 7.0F),
    s_v(0.016F, 0.016F, 0.016F),
    Vec3F::zero(),
    0xB8FF70,
    label="firefly",
  )
  s_mat(state, fly, 0.0F, 0.3F, emissive=1.0F)
  engine_do(state, "opacity", [to_js(fly), to_js(0.55F)])
  engine_do(state, "opacityMode", [to_js(fly), to_js("additive")])
  let flies = js_object_new()
  js_set(flies, "target", to_js(fly))
  js_set(flies, "count", to_js(96))
  js_set(flies, "speed", to_js(0.07F))
  js_set(flies, "spread", to_js(3.1415927F))
  js_set(flies, "tilt", to_js(0.0F))
  js_set(flies, "gravity", to_js(0.0F))
  js_set(flies, "life", to_js(360))
  js_set(flies, "period", to_js(480))
  js_set(flies, "seed", to_js(29))
  js_set(flies, "floor", to_js(0.05F))
  engine_do(state, "emitter", [to_js(flies)])
  // gulls over the harbour
  let gulls = [
    (s_v(-2.0F, 5.0F, -4.0F), 3.4F, 2.0F, 288),
    (s_v(4.0F, 6.2F, 1.0F), 2.6F, 3.2F, 360),
    (s_v(1.0F, 7.0F, -6.0F), 4.5F, 2.4F, 720),
  ]
  for index in 0..<gulls.length() {
    let (centre, rx, rz, period) = gulls[index]
    s_gull(
      state,
      index,
      centre,
      rx,
      rz,
      period,
      Float::from_int(index) * 1.3F,
      CITY_TRACK_GULLS + index * 5,
    )
  }
  // three lamps: the pier's end, under the largest island and the lighthouse
  let lamps = [
    (s_v(-3.2F, 1.2F, -1.8F), 0xFFB060, 1.4F, 0.0F, "lamp-harbour"),
    (s_v(-3.6F, 8.0F - 1.3F, 3.0F), 0x5FE0C8, 0.8F, 1.0F, "lamp-island"),
    (
      s_v(-10.4F, light_y + 2.2F, -1.0F),
      0xCFE4FF,
      1.6F,
      2.0F,
      "lamp-lighthouse",
    ),
  ]
  for lamp in lamps {
    let holder = s_place_lamp(state, lamp.0, 0.01F, lamp.1, lamp.2, lamp.4)
    // a breath on the flame: nothing that lights a scene flickers by much
    s_track_noise(
      state,
      CITY_TRACK_LAMPS + lamp.3.to_int(),
      holder,
      "lampIntensity",
      240,
      Vec3F::zero(),
      s_v(0.12F * lamp.2, 0.0F, 0.0F),
      2.2F,
      2,
      60 + lamp.3.to_int(),
      relative=true,
    )
  }
  // everything that was gathered along the way, one mesh per material
  city_static_flush(state)
  // The town's windows wake and sleep by quarters: a wall colour is a quarter,
  // and its houses stand in every street, so the lights come and go all over
  // the town at once.
  let lights = fn(tick : Int32, level : Float) -> JsValue {
    s_key4(Float::from_int(tick), level, 0.0F, 0.0F)
  }
  city_quarter(state, 0xFFFFFF, CITY_TRACK_QUARTERS, [
    lights(0, 0.75F),
    lights(200, 0.75F),
    lights(320, 0.3F),
    lights(680, 0.3F),
    lights(860, 1.0F),
    lights(1260, 1.0F),
    lights(1440, 0.75F),
  ])
  city_quarter(state, 0xF2D8C0, CITY_TRACK_QUARTERS + 1, [
    lights(0, 0.3F),
    lights(140, 0.3F),
    lights(380, 0.95F),
    lights(900, 0.95F),
    lights(1120, 0.5F),
    lights(1440, 0.3F),
  ])
  city_quarter(state, 0xCEDDE8, CITY_TRACK_QUARTERS + 2, [
    lights(0, 0.95F),
    lights(430, 0.95F),
    lights(570, 0.4F),
    lights(1010, 0.4F),
    lights(1190, 0.85F),
    lights(1440, 0.95F),
  ])
  city_quarter(state, 0xE8E2D0, CITY_TRACK_QUARTERS + 3, [
    lights(0, 0.55F),
    lights(250, 1.0F),
    lights(790, 1.0F),
    lights(970, 0.3F),
    lights(1310, 0.3F),
    lights(1440, 0.55F),
  ])
  // smoke from two of the chimneys
  for index in 0..<city_chimneys.length() {
    city_smoke(state, city_chimneys[index], 140 + index)
  }
  // the tracks: water and crystal
  s_track_keys(
    state,
    CITY_TRACK_WATER,
    water,
    "uvOffset",
    "loop",
    "linear",
    240,
    [s_key4(0.0F, 0.0F, 0.0F, 0.0F), s_key4(240.0F, 0.22F, 0.47F, 0.0F)],
  )
  s_track_noise(
    state,
    CITY_TRACK_CRYSTAL,
    crystal,
    "emissive",
    CITY_LOOP,
    Vec3F::zero(),
    s_v(0.7F, 0.0F, 0.0F),
    1.6F,
    2,
    71,
    relative=true,
  )
  // the camera: six shots in a loop, cut from one to the next. The last key of a shot sits
  // one tick before the first of the next, and the ease between those two is never drawn
  let shots : Array[(Float, Vec3F, Vec3F)] = [
    (0.0F, s_v(4.2F, 4.3F, -9.2F), s_v(-0.6F, 3.6F, 7.0F)),
    (419.0F, s_v(0.8F, 3.6F, -10.6F), s_v(0.0F, 3.5F, 7.4F)),
    (420.0F, s_v(5.6F, 0.9F, -3.6F), s_v(-1.0F, 1.3F, 3.2F)),
    (659.0F, s_v(1.2F, 1.05F, -1.6F), s_v(-1.8F, 1.5F, 3.4F)),
    (660.0F, s_v(6.4F, 1.45F, 1.5F), s_v(1.4F, 1.2F, 3.1F)),
    (899.0F, s_v(0.6F, 1.45F, 1.5F), s_v(-5.0F, 1.3F, 3.4F)),
    (900.0F, s_v(-1.3F, 1.9F, 2.5F), s_v(-3.2F, 1.35F, 3.9F)),
    (1079.0F, s_v(-3.4F, 2.1F, 1.75F), s_v(-3.3F, 1.4F, 3.8F)),
    (1080.0F, s_v(0.7F, 2.1F, 2.3F), s_v(0.0F, 3.4F, 6.8F)),
    (1289.0F, s_v(0.1F, 5.4F, 6.2F), s_v(0.0F, 4.6F, 10.2F)),
    (1290.0F, s_v(-1.6F, 1.6F, -3.4F), s_v(-1.0F, 3.0F, 4.0F)),
    (1439.0F, s_v(-2.4F, 1.8F, -4.6F), s_v(-3.6F, 7.6F, 3.0F)),
  ]
  let camera_keys : Array[JsValue] = []
  let target_keys : Array[JsValue] = []
  for shot in shots {
    let (tick, at, look) = shot
    camera_keys.push(s_key4(tick, at.x, at.y, at.z))
    target_keys.push(s_key4(tick, look.x, look.y, look.z))
  }
  s_track_keys(
    state,
    CITY_TRACK_CAMERA,
    0,
    "cameraPosition",
    "loop",
    "ease",
    CITY_LOOP,
    camera_keys,
  )
  s_track_keys(
    state,
    CITY_TRACK_TARGET,
    0,
    "cameraTarget",
    "loop",
    "ease",
    CITY_LOOP,
    target_keys,
  )
  engine_do(state, "light", [
    to_js(vec3_array(s_v(-22.0F, 7.0F, -18.0F))),
    to_js(0xE8A060),
  ])
  // the lighthouse's beam, the square's fountain and, now and then, a star
  city_lighthouse_beam(state, s_v(-10.4F, light_y + 2.2F, -1.0F))
  city_fountain(state, s_v(-3.2F, CITY_T1 + 0.3F, 3.9F))
  city_shooting_star(state, s_v(-5.0F, 10.0F, 8.0F), 720, 276)
  // The dusk itself moves: over a loop the sky deepens towards night and comes
  // back. The light does not move — the sky's table is built for its direction.
  s_track_keys(
    state,
    CITY_TRACK_AMBIENT,
    0,
    "ambientColor",
    "loop",
    "smooth",
    CITY_LOOP,
    [
      s_key4(0.0F, 0.525F, 0.627F, 0.8F),
      s_key4(480.0F, 0.46F, 0.56F, 0.78F),
      s_key4(720.0F, 0.4F, 0.5F, 0.74F),
      s_key4(960.0F, 0.46F, 0.56F, 0.78F),
      s_key4(1440.0F, 0.525F, 0.627F, 0.8F),
    ],
  )
  s_track_keys(
    state,
    CITY_TRACK_LIGHT,
    0,
    "lightColor",
    "loop",
    "smooth",
    CITY_LOOP,
    [
      s_key4(0.0F, 0.91F, 0.627F, 0.376F),
      s_key4(720.0F, 0.8F, 0.55F, 0.46F),
      s_key4(1440.0F, 0.91F, 0.627F, 0.376F),
    ],
  )
  s_env(
    state,
    exposure=1.0F,
    ambient_color=0x86A0CC,
    ambient_intensity=0.7F,
    ambient_model="sky",
    sky_background=1.0F,
    shadow_softness=0.8F,
    ao_strength=0.4F,
    ao_radius=0.6F,
    bloom_strength=0.45F,
    bloom_threshold=1.0F,
    haze=0.26F,
    haze_distance=64.0F,
    star_field=0.16F,
    grade_vignette=0.2F,
  )
  city_release_parts(state)
}

///|
// the height of the ground at (x, z), for a test to read
#export_name("city_height_at")
pub fn city_height_at(x : Float, z : Float) -> Float {
  city_height(x, z)
}
