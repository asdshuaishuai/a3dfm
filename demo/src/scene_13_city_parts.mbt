///|
// The pieces the city is assembled from, each built once and drawn many times:
// houses with their roofs, the castle's walls, towers and spires, trees, piers,
// boats, a water wheel and the floating islands.
priv struct CityHouse {
  body : Int32
  roof : Int32
  roof_turn : Float
  roof_gable : Bool
  roof_fit : Float
  chimney : Bool
}

///|
priv struct CityPieces {
  houses : Array[CityHouse]
  wall : Int32
  wall_glow : Int32
  roof : Int32
  stone : Int32
  stone_glow : Int32
  tower : Int32
  tower_glow : Int32
  banner : Int32
  banner_red : Int32
  fall : Int32
}

///|
// a built mesh kept for the chapter: the engine answers a repeated spec with
// the mesh that exists, and the page keeps its id at hand
fn city_mesh(state : AppState, key : String, spec : JsObject) -> Int32 {
  let cached = js_get(to_js(state.mesh_cache), key)
  if !(js_is_undefined(cached) || js_is_null(cached)) {
    return from_js(cached)
  }
  let result = call_engine(state, "buildMesh", [to_js(spec)])
  let id = js_int(result, "id")
  if id <= 0 {
    abort("city: could not build \{key}: \{json_stringify(result)}")
  }
  js_set(state.mesh_cache, key, to_js(id))
  id
}

///|
fn city_box_spec(
  width : Float,
  height : Float,
  depth : Float,
  atlas~ : Bool = false,
) -> JsObject {
  let spec = js_object_new()
  js_set(spec, "kind", to_js("box"))
  js_set(spec, "width", to_js(width))
  js_set(spec, "height", to_js(height))
  js_set(spec, "depth", to_js(depth))
  if atlas {
    js_set(spec, "uvLayout", to_js("atlas"))
  }
  spec
}

///|
fn city_cylinder_spec(
  bottom : Float,
  top : Float,
  height : Float,
  segments : Int32,
  atlas~ : Bool = false,
) -> JsObject {
  let spec = js_object_new()
  js_set(spec, "kind", to_js("cylinder"))
  js_set(spec, "radiusBottom", to_js(bottom))
  js_set(spec, "radiusTop", to_js(top))
  js_set(spec, "height", to_js(height))
  js_set(spec, "segments", to_js(segments))
  if atlas {
    js_set(spec, "uvLayout", to_js("atlas"))
  }
  spec
}

///|
// a lathe about y: its profile as (radius, height) pairs from the bottom up
fn city_lathe_spec(profile : Array[Float], segments : Int32) -> JsObject {
  let spec = js_object_new()
  let points : Array[JsValue] = []
  for index in 0..<(profile.length() / 2) {
    points.push(s_pt2(profile[index * 2], profile[index * 2 + 1]))
  }
  js_set(spec, "kind", to_js("lathe"))
  js_set(spec, "segments", to_js(segments))
  js_set(spec, "profile", to_js(js_array_from(points)))
  spec
}

///|
fn city_extrude_spec(polygon : Array[JsValue], height : Float) -> JsObject {
  let spec = js_object_new()
  js_set(spec, "kind", to_js("extrude"))
  js_set(spec, "height", to_js(height))
  js_set(spec, "polygon", to_js(js_array_from(polygon)))
  spec
}

///|
fn city_torus_spec(
  major : Float,
  minor : Float,
  major_segments : Int32,
  minor_segments : Int32,
) -> JsObject {
  let spec = js_object_new()
  js_set(spec, "kind", to_js("torus"))
  js_set(spec, "majorRadius", to_js(major))
  js_set(spec, "minorRadius", to_js(minor))
  js_set(spec, "majorSegments", to_js(major_segments))
  js_set(spec, "minorSegments", to_js(minor_segments))
  spec
}

///|
fn city_merge_spec(parts : Array[JsObject]) -> JsObject {
  let spec = js_object_new()
  js_set(spec, "kind", to_js("merge"))
  js_set(spec, "parts", to_js(js_array_from(parts)))
  spec
}

///|
// a plain unit box with its centre at the origin
fn city_unit_box(state : AppState) -> Int32 {
  city_mesh(state, "city-unit-box", city_box_spec(1.0F, 1.0F, 1.0F))
}

///|
// a unit box with the wall atlas, its centre at the origin: a house on its own,
// the lower and the upper storey of one that jetties out, and a chimney
fn city_wall_box(state : AppState) -> Int32 {
  city_mesh(state, "city-wall-box", city_box_spec(1.0F, 1.0F, 1.0F, atlas=true))
}

///|
// A house stands on y = 0 and is one unit tall, one wide and one deep; where it
// is placed decides its size. Its walls are the wall atlas, its roof tiles that
// the roof's colour tints. The kinds: a plain house, one whose upper floor
// jetties out over the lower, one under a pyramid, a round tower, and one whose
// ridge runs across instead of along, and one with a chimney at its side.
fn city_house(state : AppState, kind : Int32) -> CityHouse {
  let box = city_wall_box(state)
  let gable = city_mesh(
    state,
    "city-roof-gable",
    city_extrude_spec(
      [s_pt2(-0.5F, 0.0F), s_pt2(0.5F, 0.0F), s_pt2(0.0F, 1.0F)],
      1.0F,
    ),
  )
  let pyramid = city_mesh(
    state,
    "city-roof-pyramid",
    city_cylinder_spec(0.7071068F, 0.0F, 1.0F, 4),
  )
  let cone = city_mesh(
    state,
    "city-roof-cone",
    city_cylinder_spec(0.58F, 0.0F, 1.0F, 12),
  )
  let body = match kind {
    1 =>
      city_mesh(
        state,
        "city-house-body-1",
        city_merge_spec([
          s_merge_part(box, s_v(0.0F, -0.225F, 0.0F), s_v(1.0F, 0.55F, 1.0F)),
          s_merge_part(box, s_v(0.0F, 0.275F, 0.0F), s_v(0.84F, 0.45F, 0.84F)),
        ]),
      )
    3 =>
      city_mesh(
        state,
        "city-tower-wall-centred",
        city_cylinder_spec(0.5F, 0.5F, 1.0F, 12, atlas=true),
      )
    _ => box
  }
  let (roof, turn, is_gable) = match kind {
    2 => (pyramid, 0.7853982F, false)
    3 => (cone, 0.0F, false)
    4 => (gable, 1.5707963F, true)
    _ => (gable, 0.0F, true)
  }
  CityHouse::{
    body,
    roof,
    roof_turn: turn,
    roof_gable: is_gable,
    roof_fit: if kind == 1 {
      0.84F
    } else {
      1.0F
    },
    chimney: kind == 5,
  }
}

///|
// the textures the chapter writes, uploaded once per page session
fn city_pieces(state : AppState) -> CityPieces {
  let wall = s_upload_bytes_cached(
    state,
    "city-wall",
    CITY_ATLAS_W,
    CITY_ATLAS_H,
    @core.TEXTURE_WRAP_CLAMP,
    fn() { city_wall_atlas() },
  )
  let wall_glow = s_upload_bytes_cached(
    state,
    "city-wall-glow",
    CITY_ATLAS_W / 2,
    CITY_ATLAS_H / 2,
    @core.TEXTURE_WRAP_CLAMP,
    city_wall_glow,
  )
  let stone = s_upload_bytes_cached(
    state,
    "city-stone",
    384,
    256,
    @core.TEXTURE_WRAP_CLAMP,
    fn() { city_stone_atlas() },
  )
  let stone_glow = s_upload_bytes_cached(
    state,
    "city-stone-glow",
    384,
    256,
    @core.TEXTURE_WRAP_CLAMP,
    fn() { city_stone_atlas(glow=true) },
  )
  let tower = s_upload_bytes_cached(
    state,
    "city-tower",
    256,
    256,
    @core.TEXTURE_WRAP_CLAMP,
    fn() { city_tower_atlas() },
  )
  let tower_glow = s_upload_bytes_cached(
    state,
    "city-tower-glow",
    256,
    256,
    @core.TEXTURE_WRAP_CLAMP,
    fn() { city_tower_atlas(glow=true) },
  )
  let roof = s_upload_bytes_cached(
    state,
    "city-roof",
    128,
    128,
    @core.TEXTURE_WRAP_REPEAT,
    city_roof_tiles,
  )
  let banner = s_upload_bytes_cached(
    state,
    "city-banner-teal",
    96,
    64,
    @core.TEXTURE_WRAP_CLAMP,
    fn() { city_banner(0x2C7C88) },
  )
  let banner_red = s_upload_bytes_cached(
    state,
    "city-banner-red",
    96,
    64,
    @core.TEXTURE_WRAP_CLAMP,
    fn() { city_banner(0xB8302C) },
  )
  let fall = s_upload_bytes_cached(
    state,
    "city-fall",
    64,
    128,
    @core.TEXTURE_WRAP_REPEAT,
    city_fall,
  )
  CityPieces::{
    houses: [0, 1, 2, 3, 4, 5].map(fn(kind) { city_house(state, kind) }),
    wall,
    wall_glow,
    roof,
    stone,
    stone_glow,
    tower,
    tower_glow,
    banner,
    banner_red,
    fall,
  }
}

///|
// a low sphere, a lantern or a bead when it is drawn small
fn city_orb(state : AppState) -> Int32 {
  let spec = js_object_new()
  js_set(spec, "kind", to_js("sphere"))
  js_set(spec, "radius", to_js(0.5F))
  js_set(spec, "segments", to_js(6))
  js_set(spec, "rings", to_js(4))
  city_mesh(state, "city-orb", spec)
}

///|
fn city_crown(state : AppState) -> Int32 {
  let spec = js_object_new()
  js_set(spec, "kind", to_js("sphere"))
  js_set(spec, "radius", to_js(0.5F))
  js_set(spec, "segments", to_js(7))
  js_set(spec, "rings", to_js(5))
  city_mesh(state, "city-crown", spec)
}

///|
// a cypress: narrow at the foot, widest a third of the way up, a point on top
fn city_cypress(state : AppState) -> Int32 {
  city_mesh(
    state,
    "city-cypress",
    city_lathe_spec(
      [0.03F, 0.0F, 0.15F, 0.14F, 0.14F, 0.42F, 0.08F, 0.78F, 0.0F, 1.12F],
      7,
    ),
  )
}

///|
fn city_post(state : AppState) -> Int32 {
  city_mesh(state, "city-post", city_cylinder_spec(0.04F, 0.035F, 1.0F, 6))
}

///|
// a boat: a hull with a rail round it, a mast and a square sail
fn city_boat(state : AppState) -> Int32 {
  let box = city_unit_box(state)
  city_mesh(
    state,
    "city-boat",
    city_merge_spec([
      s_merge_part(box, s_v(0.0F, 0.09F, 0.0F), s_v(0.9F, 0.18F, 0.34F)),
      s_merge_part(box, s_v(0.0F, 0.19F, 0.0F), s_v(1.0F, 0.04F, 0.42F)),
      // the mast is the chapter's post, a unit tall from its foot
      s_merge_part(city_post(state), s_v(0.04F, 0.16F, 0.0F), Vec3F::one()),
    ]),
  )
}

///|
// the boat's sail: a square of cloth hung from the mast, standing across it
fn city_sail(state : AppState) -> Int32 {
  city_mesh(
    state,
    "city-sail",
    city_merge_spec([
      s_merge_part(
        city_unit_box(state),
        Vec3F::zero(),
        s_v(0.012F, 0.46F, 0.46F),
      ),
    ]),
  )
}

///|
// a water wheel standing in the x-y plane, turning about z
fn city_wheel(state : AppState) -> Int32 {
  let rim = city_mesh(
    state,
    "city-wheel-rim",
    city_torus_spec(0.3F, 0.026F, 20, 5),
  )
  let box = city_unit_box(state)
  let standing = s_v(1.5707963F, 0.0F, 0.0F)
  let parts : Array[JsObject] = [
    s_merge_part(rim, s_v(0.0F, 0.0F, -0.08F), Vec3F::one(), rot=standing),
    s_merge_part(rim, s_v(0.0F, 0.0F, 0.08F), Vec3F::one(), rot=standing),
    s_merge_part(box, Vec3F::zero(), s_v(0.09F, 0.09F, 0.26F)),
  ]
  for spoke in 0..<8 {
    parts.push(
      s_merge_part(
        box,
        Vec3F::zero(),
        s_v(0.6F, 0.022F, 0.2F),
        rot=s_v(0.0F, 0.0F, city_turns(Float::from_int(spoke) / 8.0F)),
      ),
    )
  }
  city_mesh(state, "city-wheel", city_merge_spec(parts))
}

///|
// a spire with the concave sweep of a storybook tower
fn city_spire(state : AppState) -> Int32 {
  city_mesh(
    state,
    "city-spire",
    city_lathe_spec(
      [
        0.5F, 0.0F, 0.44F, 0.1F, 0.34F, 0.28F, 0.24F, 0.5F, 0.14F, 0.74F, 0.05F,
        0.92F, 0.0F, 1.0F,
      ],
      12,
    ),
  )
}

///|
// a floating island: a rock that comes to a point below and a cap of grass

///|
// A point of the rock of a floating island, by its share `t` of the way down
// and its `angle` round: a surface of revolution whose radius falls from a unit
// at the top to a point below, roughened round and down so that it keeps hollows
// and ledges instead of turning like a top.
fn city_rock_point(t : Float, angle : Float, seed : Float) -> Vec3F {
  let bell = city_sqrt(1.0F - t * t) * (1.0F - 0.25F * t)
  let cx = s_cos(angle)
  let sz = s_sin(angle)
  let coarse = city_noise(cx * 1.6F + 5.0F, sz * 1.6F + t * 2.2F, 0.9F, seed)
  let fine = city_noise(
    cx * 3.4F + 9.0F,
    sz * 3.4F + t * 5.0F,
    0.5F,
    seed + 3.0F,
  )
  let rough = 1.0F + (coarse - 0.5F) * 0.6F + (fine - 0.5F) * 0.24F
  let radius = 1.04F * bell * rough
  let ledge = s_sin(t * 26.0F + coarse * 4.0F) * 0.04F * t
  s_v(radius * cx, 0.06F - t * 1.4F + ledge, radius * sz)
}

///|
// the rock's colour at a point: laid down in layers, darker towards the point
// and green where the grass hangs over the top
fn city_rock_colour(t : Float, angle : Float, seed : Float) -> Int32 {
  let band = (t * 1.4F / 0.2F).floor()
  let shade = (0.78F + 0.36F * city_hash(band, seed, 44.0F)) *
    (1.0F - 0.42F * t)
  let stone = city_shade(0x746A5E, shade)
  let moss = city_noise(
    s_cos(angle) * 2.0F,
    s_sin(angle) * 2.0F,
    1.0F,
    seed + 9.0F,
  )
  s_mix_colour(
    stone,
    0x4E7A3C,
    (1.0F - city_step(0.0F, 0.2F, t)) * city_step(0.35F, 0.6F, moss),
  )
}

///|
// That rock as an uploaded mesh a unit across and 1.4 deep, closed on top,
// with its colour on every vertex. The same mesh serves the chips beside the
// islands at another size.
fn city_rock_mesh(
  state : AppState,
  key : String,
  seed : Float,
  rings : Int32,
  segments : Int32,
) -> Int32 {
  let cached = js_get(to_js(state.mesh_cache), key)
  if !(js_is_undefined(cached) || js_is_null(cached)) {
    return from_js(cached)
  }
  let turn = 6.2831855F / Float::from_int(segments)
  let vertices : Array[Float] = []
  let colours : Array[Float] = []
  // the top closes the rock under the grass
  for value in [0.0F, 0.06F, 0.0F, 0.0F, 1.0F, 0.0F, 0.5F, 0.5F] {
    vertices.push(value)
  }
  for channel in 0..<3 {
    let colour = city_rock_colour(0.0F, 0.0F, seed)
    colours.push(Float::from_int((colour >> (16 - channel * 8)) & 255) / 255.0F)
  }
  for ring in 0..<=rings {
    let t = Float::from_int(ring) / Float::from_int(rings)
    for segment in 0..<segments {
      let angle = Float::from_int(segment) * turn
      let p = city_rock_point(t, angle, seed)
      // the normal from two short steps along the surface
      let along = city_rock_point(t, angle + 0.05F, seed)
      let down = city_rock_point(city_min(t + 0.02F, 1.0F), angle, seed)
      let ax = along.x - p.x
      let ay = along.y - p.y
      let az = along.z - p.z
      let dx = down.x - p.x
      let dy = down.y - p.y
      let dz = down.z - p.z
      let nx = ay * dz - az * dy
      let ny = az * dx - ax * dz
      let nz = ax * dy - ay * dx
      let length = city_sqrt(nx * nx + ny * ny + nz * nz)
      let (vx, vy, vz) = if length < 0.000001F {
        (0.0F, -1.0F, 0.0F)
      } else {
        (nx / length, ny / length, nz / length)
      }
      vertices.push(p.x)
      vertices.push(p.y)
      vertices.push(p.z)
      vertices.push(vx)
      vertices.push(vy)
      vertices.push(vz)
      vertices.push(Float::from_int(segment) / Float::from_int(segments))
      vertices.push(t)
      let colour = city_rock_colour(t, angle, seed)
      colours.push(Float::from_int((colour >> 16) & 255) / 255.0F)
      colours.push(Float::from_int((colour >> 8) & 255) / 255.0F)
      colours.push(Float::from_int(colour & 255) / 255.0F)
    }
  }
  let indices : Array[Int32] = []
  for segment in 0..<segments {
    indices.push(0)
    indices.push(1 + segment)
    indices.push(1 + (segment + 1) % segments)
  }
  for ring in 0..<rings {
    for segment in 0..<segments {
      let a = 1 + ring * segments + segment
      let b = 1 + ring * segments + (segment + 1) % segments
      let c = 1 + (ring + 1) * segments + segment
      let d = 1 + (ring + 1) * segments + (segment + 1) % segments
      indices.push(a)
      indices.push(c)
      indices.push(b)
      indices.push(b)
      indices.push(c)
      indices.push(d)
    }
  }
  let id = js_int(
    call_engine(state, "uploadMesh", [
      to_js(js_array_from(vertices)),
      to_js(js_array_from(indices)),
    ]),
    "id",
  )
  if id <= 0 {
    abort("city: could not upload \{key}")
  }
  js_set(state.mesh_cache, key, to_js(id))
  engine_do(state, "vertexColours", [to_js(id), to_js(js_array_from(colours))])
  id
}

///|
// a figure the height of a house door's half: a cloak that is the chapter's
// post cut short and wide, and a head
fn city_walker_mesh(state : AppState) -> Int32 {
  city_mesh(
    state,
    "city-walker",
    city_merge_spec([
      s_merge_part(city_post(state), Vec3F::zero(), s_v(2.0F, 0.24F, 2.0F)),
      s_merge_part(
        city_orb(state),
        s_v(0.0F, 0.27F, 0.0F),
        s_v(0.085F, 0.09F, 0.085F),
      ),
    ]),
  )
}

///|
// a barrel: the cylinder the chapter already builds, as its own mesh
fn city_barrel(state : AppState) -> Int32 {
  city_mesh(state, "city-barrel", city_cylinder_spec(0.42F, 0.46F, 1.0F, 10))
}

///|
fn city_island_grass(state : AppState) -> Int32 {
  city_mesh(
    state,
    "city-island-grass",
    city_lathe_spec(
      [0.0F, 0.19F, 0.62F, 0.175F, 0.96F, 0.13F, 1.02F, 0.09F, 0.0F, 0.08F],
      14,
    ),
  )
}

///|
// a fraction of a turn as radians
fn city_turns(turns : Float) -> Float {
  turns * 6.2831855F
}

///|
// a sheet that stands up: the plane is built lying in x-z
fn city_sheet(state : AppState) -> Int32 {
  let lying = city_mesh(state, "city-sheet-lying", js_object_with_kind_plane())
  city_mesh(
    state,
    "city-sheet",
    city_merge_spec([
      s_merge_part(
        lying,
        Vec3F::zero(),
        Vec3F::one(),
        rot=s_v(1.5707963F, 0.0F, 0.0F),
      ),
    ]),
  )
}

///|
fn js_object_with_kind_plane() -> JsObject {
  let spec = js_object_new()
  js_set(spec, "kind", to_js("plane"))
  js_set(spec, "width", to_js(1.0F))
  js_set(spec, "depth", to_js(1.0F))
  spec
}
