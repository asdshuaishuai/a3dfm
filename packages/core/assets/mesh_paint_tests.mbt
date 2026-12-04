///|
// A wall and a floor in a split layout: the floor owns v < 0.5, the wall
// v >= 0.5, so texture space tells the two surfaces apart.
fn paint_corner_mesh() -> Mesh {
  let builder = MeshBuilder::new()
  let f0 = builder.vertex(0.0F, 0.0F, 0.1F, 0.0F, 1.0F, 0.0F, 0.0F, 0.0F)
  let f1 = builder.vertex(2.0F, 0.0F, 0.1F, 0.0F, 1.0F, 0.0F, 1.0F, 0.0F)
  let f2 = builder.vertex(2.0F, 0.0F, 2.1F, 0.0F, 1.0F, 0.0F, 1.0F, 0.5F)
  let f3 = builder.vertex(0.0F, 0.0F, 2.1F, 0.0F, 1.0F, 0.0F, 0.0F, 0.5F)
  builder.quad(f0, f1, f2, f3)
  let w0 = builder.vertex(-1.0F, 0.0F, 0.0F, 0.0F, 0.0F, 1.0F, 0.0F, 0.5F)
  let w1 = builder.vertex(3.0F, 0.0F, 0.0F, 0.0F, 0.0F, 1.0F, 1.0F, 0.5F)
  let w2 = builder.vertex(3.0F, 2.1F, 0.0F, 0.0F, 0.0F, 1.0F, 1.0F, 1.0F)
  let w3 = builder.vertex(-1.0F, 2.1F, 0.0F, 0.0F, 0.0F, 1.0F, 0.0F, 1.0F)
  builder.quad(w0, w3, w2, w1)
  let (vertices, indices) = match builder.finish() {
    Ok(built) => built
    Err(code) => abort("corner mesh rejected: \{code}")
  }
  Mesh::{
    id: 1,
    vertices,
    indices,
    hash: 0UL,
    geometry: 0UL,
    bounds: mesh_bounds(vertices),
    bake: None,
    colours: no_attributes,
    bones: no_attributes,
    skin: no_attributes,
  }
}

///|
fn paint_seed(u : Float, v : Float, color : Int32) -> PaintSeed {
  PaintSeed::{ u, v, color, roughness: 0.5F, height: 0.5F, }
}

///|
fn paint_spec(
  resolution : Int32,
  iterations : Int32,
  diffusivity : Float,
  edge : Float,
  channel : Int32,
  seeds : Array[PaintSeed],
) -> PaintSpec {
  PaintSpec::{
    resolution,
    iterations,
    diffusivity,
    edge,
    channel,
    seeds: FixedArray::makei(seeds.length(), fn(index : Int32) -> PaintSeed {
      seeds[index]
    }),
  }
}

///|
fn paint_pixels(
  mesh : Mesh,
  bake : MeshBake?,
  spec : PaintSpec,
) -> FixedArray[Byte] {
  match paint_surface(mesh, bake, spec) {
    Ok(pixels) => pixels
    Err(code) => abort("paint rejected: \{code}")
  }
}

///|
fn paint_at(
  pixels : FixedArray[Byte],
  resolution : Int32,
  x : Int32,
  y : Int32,
) -> Int32 {
  pixels[(y * resolution + x) * 4].to_int()
}

///|
fn paint_run(
  value : FixedArray[Float],
  guide : FixedArray[Float],
  pinned : FixedArray[Bool],
  n : Int32,
  rate : Float,
  edge : Float,
  steps : Int32,
) -> FixedArray[Float] {
  let current = FixedArray::makei(value.length(), fn(index : Int32) -> Float {
    value[index]
  })
  let next = FixedArray::make(value.length(), 0.0F)
  for _ in 0..<steps {
    paint_diffuse(current, next, guide, pinned, n, rate, edge)
    for index in 0..<current.length() {
      current[index] = next[index]
    }
  }
  current
}

///|
test "the two-dimensional operator keeps a guided edge and conserves what it spreads" {
  let n = 32
  let total = n * n
  let value = FixedArray::make(total, 0.0F)
  // the guide's scalar part steps with the value: that is the edge the fill must keep
  let guide = FixedArray::make(total * PAINT_GUIDE, 0.0F)
  for y in 0..<n {
    for x in 0..<n {
      if x < n / 2 {
        value[y * n + x] = 1.0F
        guide[(y * n + x) * PAINT_GUIDE + 3] = 1.0F
      }
    }
  }
  let pinned = FixedArray::make(total, false)
  let flat = FixedArray::make(total * PAINT_GUIDE, 0.0F)
  let free = FixedArray::makei(total, fn(index : Int32) -> Float {
    value[index]
  })
  let free = paint_run(free, flat, pinned, n, 0.25F, 0.5F, 64)
  let kept = FixedArray::makei(total, fn(index : Int32) -> Float {
    value[index]
  })
  let kept = paint_run(kept, guide, pinned, n, 0.25F, 0.0625F, 64)
  // without a guide the step has spread over the eighth texel next to it; the guide holds it
  assert_true(free[8] < 0.97F)
  assert_true(kept[8] > 0.99F)
  // a normal step in the guide holds just as well: two surfaces meeting at a right angle
  let turned = FixedArray::makei(total * PAINT_GUIDE, fn(
    index : Int32,
  ) -> Float {
    if index % PAINT_GUIDE == 1 {
      1.0F
    } else {
      0.0F
    }
  })
  for y in 0..<n {
    for x in (n / 2)..<n {
      turned[(y * n + x) * PAINT_GUIDE + 1] = 0.0F
      turned[(y * n + x) * PAINT_GUIDE] = 1.0F
    }
  }
  let faced = paint_run(value, turned, pinned, n, 0.25F, 0.25F, 64)
  assert_true(faced[0] > 0.99F)
  let mut free_width = 0
  let mut kept_width = 0
  for x in 0..<n {
    let open = free[x]
    if open > 0.1F && open < 0.9F {
      free_width += 1
    }
    if kept[x] > 0.1F && kept[x] < 0.9F {
      kept_width += 1
    }
  }
  assert_true(free_width > 10)
  assert_true(kept_width <= 4)
  // nothing is created or lost along the way: a row sums to what it started with
  let mut before = 0.0F
  let mut after = 0.0F
  for x in 0..<n {
    before += value[x]
    after += kept[x]
  }
  assert_true((after - before).abs() < 0.0001F)
  // a pinned texel holds its value and feeds its neighbours
  let single = FixedArray::make(total, 0.0F)
  single[5 * n + 5] = 1.0F
  let held = FixedArray::make(total, false)
  held[5 * n + 5] = true
  let single = paint_run(single, flat, held, n, 0.25F, 0.5F, 400)
  assert_true(single[5 * n + 5] == 1.0F)
  // one pinned texel is a weak source: after 400 steps the field still falls away from it
  assert_true(single[5 * n + 6] > 0.5F)
  assert_true(single[6 * n + 6] > 0.3F)
  assert_true(single[0] < single[5 * n + 6] - 0.05F)
}

///|
test "sparse seeds fill a parameter domain and stop at a geometric edge" {
  let corner = paint_corner_mesh()
  let store = MeshStore::new()
  let id = store.upload(corner.vertices, corner.indices)
  assert_eq(store.bake(id, BAKE_AO | BAKE_CURVATURE, 32, 3, 1.0F), ERR_NONE)
  let mesh = match store.get(id) {
    Some(mesh) => mesh
    None => abort("corner mesh missing")
  }
  let bake = mesh.bake()
  let n = 32
  let spec = paint_spec(n, 64, 1.0F, 0.0625F, PAINT_COLOR, [
    paint_seed(0.5F, 0.1F, 0xFF0000),
    paint_seed(0.5F, 0.9F, 0x0000FF),
  ])
  let pixels = paint_pixels(mesh, bake, spec)
  assert_eq(pixels.length(), n * n * 4)
  // the floor's v runs from the wall (v = 0) outwards; the seed sits at v = 0.1
  let floor_seed = paint_at(pixels, n, 16, 3)
  let floor_edge = paint_at(pixels, n, 1, 15)
  let wall_far = paint_at(pixels, n, 16, 28)
  let edge_blue = pixels[(15 * n + 1) * 4 + 2].to_int()
  assert_true(floor_seed > 240 && floor_edge > 225)
  assert_true(wall_far < 15)
  assert_true(pixels[(16 * n + 30) * 4 + 2] > 230)
  assert_true(pixels[(3 * n + 16) * 4 + 2] < 15)
  assert_true(pixels[(28 * n + 16) * 4] < 15)
  assert_true(edge_blue < 30)
  let mut lowest = 255
  let mut highest = 0
  for y in 0..<(n / 2) {
    for x in 0..<n {
      let red = paint_at(pixels, n, x, y)
      if red < lowest {
        lowest = red
      }
      if red > highest {
        highest = red
      }
    }
  }
  assert_true(highest - lowest < 30)
  // the same spec paints the same texture, byte for byte; another seed does not
  let again = paint_pixels(mesh, bake, spec)
  for index in 0..<pixels.length() {
    assert_eq(pixels[index], again[index])
  }
  let other = paint_pixels(
    mesh,
    bake,
    paint_spec(n, 64, 1.0F, 0.0625F, PAINT_COLOR, [
      paint_seed(0.5F, 0.1F, 0xFF0000),
      paint_seed(0.5F, 0.9F, 0x00FF00),
    ]),
  )
  assert_true(other[(28 * n + 16) * 4 + 1] > 200)
  assert_true(pixels[(28 * n + 16) * 4 + 1] < 15)
}

///|
test "a baked field maps to grey values that follow the surface" {
  let corner = paint_corner_mesh()
  let store = MeshStore::new()
  let id = store.upload(corner.vertices, corner.indices)
  ignore(store.bake(id, BAKE_AO | BAKE_THICKNESS, 64, 3, 1.0F))
  let mesh = match store.get(id) {
    Some(mesh) => mesh
    None => abort("corner mesh missing")
  }
  let n = 32
  let ao = paint_pixels(
    mesh,
    mesh.bake(),
    paint_spec(n, 0, 0.5F, 0.25F, PAINT_AO, []),
  )
  // a tenth of a unit in front of the wall about half the hemisphere is walled off
  let floor_near = paint_at(ao, n, 16, 3)
  let floor_far = paint_at(ao, n, 16, 15)
  let wall = paint_at(ao, n, 16, 24)
  assert_true(floor_near < 180)
  assert_true(floor_far > 200)
  assert_true(wall > 240)
  for index in 0..<(n * n) {
    assert_eq(ao[index * 4], ao[index * 4 + 1])
    assert_eq(ao[index * 4], ao[index * 4 + 2])
    assert_eq(ao[index * 4 + 3].to_int(), 255)
  }
  // the thickness of the wall is the distance through it: a sheet has none, so it reads the cap
  let thickness = paint_pixels(
    mesh,
    mesh.bake(),
    paint_spec(n, 0, 0.5F, 0.25F, PAINT_THICKNESS, []),
  )
  assert_true(paint_at(thickness, n, 16, 24) == 255)
  // a scalar channel comes from the seeds' own values, in grey
  let rough = paint_pixels(
    mesh,
    mesh.bake(),
    paint_spec(n, 64, 1.0F, 0.0625F, PAINT_ROUGHNESS, [
      PaintSeed::{ u: 0.5F, v: 0.1F, color: 0, roughness: 0.25F, height: 0.5F, },
      PaintSeed::{ u: 0.5F, v: 0.9F, color: 0, roughness: 0.9F, height: 0.5F, },
    ]),
  )
  let floor_rough = paint_at(rough, n, 16, 12)
  let wall_rough = paint_at(rough, n, 16, 20)
  assert_true(floor_rough > 55 && floor_rough < 95)
  assert_true(wall_rough > 195)
}

///|
test "paint rejects what it cannot paint" {
  let corner = paint_corner_mesh()
  let unbaked = match
    paint_surface(corner, None, paint_spec(32, 4, 0.5F, 0.25F, PAINT_AO, [])) {
    Err(code) => code
    Ok(_) => abort("an unbaked mesh painted an occlusion map")
  }
  assert_eq(unbaked, ERR_INVALID_VALUE)
  let store = MeshStore::new()
  let id = store.upload(corner.vertices, corner.indices)
  ignore(store.bake(id, BAKE_AO, 8, 1, 1.0F))
  let mesh = match store.get(id) {
    Some(mesh) => mesh
    None => abort("corner mesh missing")
  }
  for
    spec in [
      paint_spec(15, 4, 0.5F, 0.25F, PAINT_COLOR, [
        paint_seed(0.5F, 0.1F, 0xFF0000),
      ]),
      paint_spec(1024, 4, 0.5F, 0.25F, PAINT_COLOR, [
        paint_seed(0.5F, 0.1F, 0xFF0000),
      ]),
      paint_spec(32, 65, 0.5F, 0.25F, PAINT_COLOR, [
        paint_seed(0.5F, 0.1F, 0xFF0000),
      ]),
      paint_spec(32, 4, 1.5F, 0.25F, PAINT_COLOR, [
        paint_seed(0.5F, 0.1F, 0xFF0000),
      ]),
      paint_spec(32, 4, 0.5F, 0.0F, PAINT_COLOR, [
        paint_seed(0.5F, 0.1F, 0xFF0000),
      ]),
      paint_spec(32, 4, 0.5F, 0.25F, PAINT_COLOR, []),
      paint_spec(32, 4, 0.5F, 0.25F, PAINT_COLOR, [
        paint_seed(1.5F, 0.1F, 0xFF0000),
      ]),
    ] {
    match paint_surface(mesh, mesh.bake(), spec) {
      Err(ERR_INVALID_VALUE) => ()
      _ => abort("an invalid paint spec was accepted")
    }
  }
  assert_eq(
    paint_validate(0, 32, 4, 0.5F, 0.25F, PAINT_COLOR, 1, true),
    ERR_INVALID_VALUE,
  )
}
