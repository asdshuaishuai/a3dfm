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
    768,
    512,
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
    512,
    512,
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
    256,
    256,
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
// two triangles of a quad, by its corners round the rim
fn city_triangles(
  indices : Array[Int32],
  a : Int32,
  b : Int32,
  c : Int32,
  d : Int32,
  e : Int32,
  f : Int32,
) -> Unit {
  for index in [a, b, c, d, e, f] {
    indices.push(index)
  }
}

///|
// One section of a boat's hull at `t` of the way from the stern to the bow: a half
// ellipse from one gunwale to the other, `theta` from 0 to pi. The beam is widest a
// little before the middle and comes to a point at the bow, the bottom is deepest
// amidships, and the gunwale rises towards either end. `skin` is taken off the beam
// and the depth for the inside of the shell
fn city_hull_point(t : Float, theta : Float, skin : Float) -> Vec3F {
  let reach = s_sin(3.1415927F * (0.12F + 0.88F * t))
  let beam = 0.19F * reach * (0.55F + 0.45F * reach) - skin
  let deep = 0.09F + 0.12F * s_sin(3.1415927F * t) - skin
  let rise = 2.0F * t - 1.0F
  let gunwale = 0.16F + 0.06F * rise * rise
  s_v(
    -0.5F + 1.05F * t,
    gunwale - deep * s_sin(theta),
    city_max(beam, 0.0F) * s_cos(theta),
  )
}

///|
// the normal of the hull's surface at a point, from the surface itself, turned to
// face away from the middle of the section (or towards it, for the inside)
fn city_hull_normal(
  t : Float,
  theta : Float,
  skin : Float,
  inner : Bool,
) -> Vec3F {
  let h = 0.01F
  let along = city_hull_point(t + h, theta, skin)
  let back = city_hull_point(t - h, theta, skin)
  let round = city_hull_point(t, theta + h, skin)
  let unround = city_hull_point(t, theta - h, skin)
  let ax = along.x - back.x
  let ay = along.y - back.y
  let az = along.z - back.z
  let bx = round.x - unround.x
  let by = round.y - unround.y
  let bz = round.z - unround.z
  let mut nx = ay * bz - az * by
  let mut ny = az * bx - ax * bz
  let mut nz = ax * by - ay * bx
  // which way is out: from the middle of the section, at the gunwale's height
  let here = city_hull_point(t, theta, skin)
  let away = ny * (here.y - city_hull_point(t, 0.0F, skin).y) + nz * here.z
  if (away < 0.0F) != inner {
    nx = -nx
    ny = -ny
    nz = -nz
  }
  let length = city_sqrt(nx * nx + ny * ny + nz * nz)
  if length < 0.000001F {
    // the bow comes to a point: every direction there is along the boat
    s_v(if inner { -1.0F } else { 1.0F }, 0.0F, 0.0F)
  } else {
    s_v(nx / length, ny / length, nz / length)
  }
}

///|
// A boat's hull: the shell lofted over nine sections, the same shell again for the
// inside, a strip along either gunwale and the transom across the stern. The origin
// is at the waterline amidships and the bow is towards +x: the keel lies under the
// water and the bottom of either end is above it
fn city_hull() -> (Array[Float], Array[Int32]) {
  let sections = 8
  let around = 6
  let vertices : Array[Float] = []
  let indices : Array[Int32] = []
  let ring = around + 1
  // both shells, the outside first
  for inner in [false, true] {
    let skin = if inner { 0.014F } else { 0.0F }
    for i in 0..<=sections {
      let t = Float::from_int(i) / Float::from_int(sections)
      for j in 0..<=around {
        let theta = 3.1415927F * Float::from_int(j) / Float::from_int(around)
        let point = city_hull_point(t, theta, skin)
        let normal = city_hull_normal(t, theta, skin, inner)
        for
          value in [
            point.x,
            point.y,
            point.z,
            normal.x,
            normal.y,
            normal.z,
            t * 2.0F,
            Float::from_int(j) / Float::from_int(around),
          ] {
          vertices.push(value)
        }
      }
    }
    let base = if inner { (sections + 1) * ring } else { 0 }
    for i in 0..<sections {
      for j in 0..<around {
        let a = base + i * ring + j
        let b = a + ring
        city_triangles(indices, a, b, a + 1, a + 1, b, b + 1)
      }
    }
  }
  let outside = (sections + 1) * ring
  // the gunwale strips, flat up, and the transom, facing the stern: their own
  // vertices, that their normals are their own
  let flat = fn(points : Array[Vec3F], normal : Vec3F) -> Unit {
    let base = (vertices.length() / 8).to_int()
    for point in points {
      for
        value in [
          point.x,
          point.y,
          point.z,
          normal.x,
          normal.y,
          normal.z,
          0.0F,
          0.0F,
        ] {
        vertices.push(value)
      }
    }
    for j in 0..<(points.length() / 2 - 1) {
      let a = base + j * 2
      city_triangles(indices, a, a + 2, a + 1, a + 1, a + 2, a + 3)
    }
  }
  for side in [0, around] {
    let theta = 3.1415927F * Float::from_int(side) / Float::from_int(around)
    let points : Array[Vec3F] = []
    for i in 0..<=sections {
      let t = Float::from_int(i) / Float::from_int(sections)
      points.push(city_hull_point(t, theta, 0.0F))
      points.push(city_hull_point(t, theta, 0.014F))
    }
    flat(points, s_v(0.0F, 1.0F, 0.0F))
  }
  let stern : Array[Vec3F] = []
  for j in 0..<=around {
    let theta = 3.1415927F * Float::from_int(j) / Float::from_int(around)
    stern.push(city_hull_point(0.0F, theta, 0.0F))
    stern.push(city_hull_point(0.0F, theta, 0.014F))
  }
  flat(stern, s_v(-1.0F, 0.0F, 0.0F))
  ignore(outside)
  (vertices, indices)
}

///|
// a box for a mesh the page writes out itself: six faces of four corners, each face
// its own so that its normal and its texture coordinates are its own
fn city_append_box(
  vertices : Array[Float],
  indices : Array[Int32],
  at : Vec3F,
  size : Vec3F,
) -> Unit {
  let half = s_v(size.x / 2.0F, size.y / 2.0F, size.z / 2.0F)
  // the face's normal, then its four corners round it
  let faces : Array[(Vec3F, Vec3F, Vec3F, Vec3F, Vec3F)] = [
    (
      s_v(1.0F, 0.0F, 0.0F),
      s_v(1.0F, -1.0F, -1.0F),
      s_v(1.0F, 1.0F, -1.0F),
      s_v(1.0F, 1.0F, 1.0F),
      s_v(1.0F, -1.0F, 1.0F),
    ),
    (
      s_v(-1.0F, 0.0F, 0.0F),
      s_v(-1.0F, -1.0F, 1.0F),
      s_v(-1.0F, 1.0F, 1.0F),
      s_v(-1.0F, 1.0F, -1.0F),
      s_v(-1.0F, -1.0F, -1.0F),
    ),
    (
      s_v(0.0F, 1.0F, 0.0F),
      s_v(-1.0F, 1.0F, -1.0F),
      s_v(-1.0F, 1.0F, 1.0F),
      s_v(1.0F, 1.0F, 1.0F),
      s_v(1.0F, 1.0F, -1.0F),
    ),
    (
      s_v(0.0F, -1.0F, 0.0F),
      s_v(-1.0F, -1.0F, 1.0F),
      s_v(-1.0F, -1.0F, -1.0F),
      s_v(1.0F, -1.0F, -1.0F),
      s_v(1.0F, -1.0F, 1.0F),
    ),
    (
      s_v(0.0F, 0.0F, 1.0F),
      s_v(-1.0F, -1.0F, 1.0F),
      s_v(1.0F, -1.0F, 1.0F),
      s_v(1.0F, 1.0F, 1.0F),
      s_v(-1.0F, 1.0F, 1.0F),
    ),
    (
      s_v(0.0F, 0.0F, -1.0F),
      s_v(1.0F, -1.0F, -1.0F),
      s_v(-1.0F, -1.0F, -1.0F),
      s_v(-1.0F, 1.0F, -1.0F),
      s_v(1.0F, 1.0F, -1.0F),
    ),
  ]
  let uv : Array[(Float, Float)] = [
    (0.0F, 0.0F),
    (0.0F, 1.0F),
    (1.0F, 1.0F),
    (1.0F, 0.0F),
  ]
  for face in faces {
    let base = (vertices.length() / 8).to_int()
    let (normal, c0, c1, c2, c3) = face
    for index in 0..<4 {
      let corner = [c0, c1, c2, c3][index]
      let (u, v) = uv[index]
      for
        value in [
          at.x + corner.x * half.x,
          at.y + corner.y * half.y,
          at.z + corner.z * half.z,
          normal.x,
          normal.y,
          normal.z,
          u,
          v,
        ] {
        vertices.push(value)
      }
    }
    city_triangles(indices, base, base + 1, base + 2, base, base + 2, base + 3)
  }
}

///|
// a post of `sides` sides for a mesh the page writes out itself: standing on `foot`
// and running `length` along `axis` (0, 1 or 2), from radius `low` to `high`
fn city_append_post(
  vertices : Array[Float],
  indices : Array[Int32],
  axis : Int32,
  foot : Vec3F,
  length : Float,
  low : Float,
  high : Float,
  sides : Int32,
) -> Unit {
  let base = (vertices.length() / 8).to_int()
  for step in 0..<2 {
    for side in 0..<=sides {
      let angle = 6.2831853F *
        Float::from_int(side % sides) /
        Float::from_int(sides)
      let reach = if step == 0 { low } else { high }
      let a = s_cos(angle) * reach
      let b = s_sin(angle) * reach
      let along = length * Float::from_int(step)
      let point = match axis {
        0 => s_v(along, a, b)
        1 => s_v(a, along, b)
        _ => s_v(a, b, along)
      }
      let normal = match axis {
        0 => s_v(0.0F, a / reach, b / reach)
        1 => s_v(a / reach, 0.0F, b / reach)
        _ => s_v(a / reach, b / reach, 0.0F)
      }
      for
        value in [
          foot.x + point.x,
          foot.y + point.y,
          foot.z + point.z,
          normal.x,
          normal.y,
          normal.z,
          Float::from_int(side) / Float::from_int(sides),
          Float::from_int(step),
        ] {
        vertices.push(value)
      }
    }
  }
  let ring = sides + 1
  for side in 0..<sides {
    let here = base + side
    let next = here + ring
    city_triangles(indices, here, next, here + 1, here + 1, next, next + 1)
  }
}

///|
// A boat in one mesh, the origin at the waterline amidships and the bow towards
// +x: the hull, the thwarts across it, the mast (a unit tall from its foot, where
// the lantern hangs), and the yard and the boom the sail hangs from, half a unit
// long along z
fn city_boat_mesh() -> (Array[Float], Array[Int32]) {
  let (vertices, indices) = city_hull()
  let box = fn(at : Vec3F, size : Vec3F) -> Unit {
    city_append_box(vertices, indices, at, size)
  }
  box(s_v(-0.12F, 0.13F, 0.0F), s_v(0.06F, 0.02F, 0.3F))
  box(s_v(0.2F, 0.13F, 0.0F), s_v(0.06F, 0.02F, 0.3F))
  box(s_v(-0.36F, 0.1F, 0.0F), s_v(0.04F, 0.3F, 0.24F))
  city_append_post(
    vertices,
    indices,
    1,
    s_v(0.04F, 0.16F, 0.0F),
    1.0F,
    0.04F,
    0.035F,
    6,
  )
  city_append_post(
    vertices,
    indices,
    2,
    s_v(0.04F, 0.93F, -0.26F),
    0.52F,
    0.016F,
    0.016F,
    6,
  )
  city_append_post(
    vertices,
    indices,
    2,
    s_v(0.04F, 0.47F, -0.25F),
    0.5F,
    0.018F,
    0.018F,
    6,
  )
  (vertices, indices)
}

///|
fn city_boat(state : AppState) -> Int32 {
  s_upload_mesh_cached(state, "city-boat", fn() { city_boat_mesh() })
}

///|
// the boat's sail: a sheet of cloth hung from the yard across the boat, with a
// belly to the wind and a little narrower at the top. Its middle is the origin
fn city_sail_cloth() -> (Array[Float], Array[Int32]) {
  let steps = 6
  let vertices : Array[Float] = []
  let indices : Array[Int32] = []
  let sheet = fn(u : Float, v : Float) -> Vec3F {
    s_v(
      -0.075F * s_sin(3.1415927F * u) * s_sin(3.1415927F * v),
      (u - 0.5F) * 0.46F,
      (v - 0.5F) * 0.46F * (1.0F - 0.2F * u),
    )
  }
  for a in 0..<=steps {
    for b in 0..<=steps {
      let u = Float::from_int(a) / Float::from_int(steps)
      let v = Float::from_int(b) / Float::from_int(steps)
      let point = sheet(u, v)
      let up = sheet(u + 0.02F, v)
      let along = sheet(u, v + 0.02F)
      let ax = up.x - point.x
      let ay = up.y - point.y
      let az = up.z - point.z
      let bx = along.x - point.x
      let by = along.y - point.y
      let bz = along.z - point.z
      let nx = ay * bz - az * by
      let ny = az * bx - ax * bz
      let nz = ax * by - ay * bx
      let length = city_sqrt(nx * nx + ny * ny + nz * nz)
      for
        value in [
          point.x,
          point.y,
          point.z,
          nx / length,
          ny / length,
          nz / length,
          v,
          u,
        ] {
        vertices.push(value)
      }
    }
  }
  for a in 0..<steps {
    for b in 0..<steps {
      let here = a * (steps + 1) + b
      let next = here + steps + 1
      city_triangles(indices, here, next, here + 1, here + 1, next, next + 1)
    }
  }
  (vertices, indices)
}

///|
fn city_sail(state : AppState) -> Int32 {
  s_upload_mesh_cached(state, "city-sail-cloth", fn() { city_sail_cloth() })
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
