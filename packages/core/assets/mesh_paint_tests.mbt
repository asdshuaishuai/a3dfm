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
    topology: MESH_TOPOLOGY_TRIANGLES,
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
  paint_spec_seam(
    resolution,
    iterations,
    diffusivity,
    edge,
    channel,
    PAINT_SEAM_ANGLE,
    seeds,
  )
}

///|
fn paint_spec_seam(
  resolution : Int32,
  iterations : Int32,
  diffusivity : Float,
  edge : Float,
  channel : Int32,
  seam : Float,
  seeds : Array[PaintSeed],
) -> PaintSpec {
  PaintSpec::{
    resolution,
    iterations,
    diffusivity,
    edge,
    channel,
    seam_angle: seam,
    seeds: FixedArray::makei(seeds.length(), fn(index : Int32) -> PaintSeed {
      seeds[index]
    }),
    colour_space: 0,
  }
}

///|
// the same spec under the sRGB colour space
fn in_srgb(spec : PaintSpec) -> PaintSpec {
  { ..spec, colour_space: 1, }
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
// A flat sheet facing +z over a part of the uv square
fn paint_sheet(u0 : Float, u1 : Float) -> Mesh {
  let builder = MeshBuilder::new()
  let a = builder.vertex(u0, 0.0F, 0.0F, 0.0F, 0.0F, 1.0F, u0, 0.0F)
  let b = builder.vertex(u1, 0.0F, 0.0F, 0.0F, 0.0F, 1.0F, u1, 0.0F)
  let c = builder.vertex(u1, 1.0F, 0.0F, 0.0F, 0.0F, 1.0F, u1, 1.0F)
  let d = builder.vertex(u0, 1.0F, 0.0F, 0.0F, 0.0F, 1.0F, u0, 1.0F)
  builder.quad(a, b, c, d)
  let (vertices, indices) = match builder.finish() {
    Ok(built) => built
    Err(code) => abort("sheet mesh rejected: \{code}")
  }
  Mesh::{
    id: 1,
    topology: MESH_TOPOLOGY_TRIANGLES,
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
// A sheet split in two along u, so the layout tells the two apart with a gap
// between them that nothing covers
fn paint_two_sheets(gap : Float) -> Mesh {
  let builder = MeshBuilder::new()
  let a = builder.vertex(0.0F, 0.0F, 0.0F, 0.0F, 0.0F, 1.0F, 0.0F, 0.0F)
  let b = builder.vertex(1.0F, 0.0F, 0.0F, 0.0F, 0.0F, 1.0F, 0.5F - gap, 0.0F)
  let c = builder.vertex(1.0F, 1.0F, 0.0F, 0.0F, 0.0F, 1.0F, 0.5F - gap, 1.0F)
  let d = builder.vertex(0.0F, 1.0F, 0.0F, 0.0F, 0.0F, 1.0F, 0.0F, 1.0F)
  builder.quad(a, b, c, d)
  let e = builder.vertex(2.0F, 0.0F, 0.0F, 0.0F, 0.0F, 1.0F, 0.5F + gap, 0.0F)
  let f = builder.vertex(3.0F, 0.0F, 0.0F, 0.0F, 0.0F, 1.0F, 1.0F, 0.0F)
  let g = builder.vertex(3.0F, 1.0F, 0.0F, 0.0F, 0.0F, 1.0F, 1.0F, 1.0F)
  let h = builder.vertex(2.0F, 1.0F, 0.0F, 0.0F, 0.0F, 1.0F, 0.5F + gap, 1.0F)
  builder.quad(e, f, g, h)
  let (vertices, indices) = match builder.finish() {
    Ok(built) => built
    Err(code) => abort("two sheets rejected: \{code}")
  }
  Mesh::{
    id: 2,
    topology: MESH_TOPOLOGY_TRIANGLES,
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
// a column of seeds, one every `step` texels, in one grey
fn paint_column(
  u : Float,
  n : Int32,
  step : Int32,
  grey : Int32,
) -> Array[PaintSeed] {
  let seeds : Array[PaintSeed] = []
  let mut y = step / 2
  while y < n {
    seeds.push(PaintSeed::{
      u,
      v: (Float::from_int(y) + 0.5F) / Float::from_int(n),
      color: (grey << 16) | (grey << 8) | grey,
      roughness: 0.5F,
      height: 0.5F,
    })
    y += step
  }
  seeds
}

///|
test "a flat chart interpolates smoothly between its seeds, the same at every resolution" {
  let sheet = paint_sheet(0.0F, 1.0F)
  // two columns of seeds, a quarter and three quarters along u
  let expect = fn(x : Int32, n : Int32) -> Float {
    // linear from 64 to 191 between the centres of the texels holding the
    // seeds: a seed sits in the texel its u falls in, and that whole texel is
    // pinned, so the line starts at the texel's centre and not at the seed;
    // outside the two columns the fill holds the nearer seed's value
    let hold0 = n / 4
    let hold1 = n * 3 / 4
    if x <= hold0 {
      64.0F
    } else if x >= hold1 {
      191.0F
    } else {
      64.0F +
      Float::from_int(x - hold0) * 127.0F / Float::from_int(hold1 - hold0)
    }
  }
  let readings : Array[Float] = []
  for n in [16, 32, 64, 128] {
    // a column holds at most 32 seeds, so above 32² it is pinned every other
    // texel or every fourth
    let step = if n > 32 { n / 32 } else { 1 }
    let seeds = paint_column(0.25F, n, step, 64)
    for seed in paint_column(0.75F, n, step, 191) {
      seeds.push(seed)
    }
    let pixels = paint_pixels(
      sheet,
      None,
      paint_spec(n, 4, 1.0F, 0.25F, PAINT_COLOR, seeds),
    )
    // a pinned column gives the line to within two levels; a dotted one, whose
    // gaps let the rows mix a little, to within three
    let slack = if step == 1 { 2.0F } else { 3.0F }
    for y in [0, n / 5, n / 2, n - 1] {
      for x in 4..<(n - 4) {
        let u = (Float::from_int(x) + 0.5F) / Float::from_int(n)
        // the texels that hold a seed hold it exactly; the rest are the line between them
        if (u - 0.25F).abs() < 0.6F / Float::from_int(n) ||
          (u - 0.75F).abs() < 0.6F / Float::from_int(n) {
          continue
        }
        let got = Float::from_int(paint_at(pixels, n, x, y))
        let want = expect(x, n)
        if (got - want).abs() > slack {
          fail("n \{n}: (\{x}, \{y}) reads \{got}, the line says \{want}")
        }
      }
    }
    // the same uv at 64² and 128² reads the same to within three levels
    if n >= 64 {
      for u in [0.375F, 0.5F, 0.625F] {
        readings.push(
          Float::from_int(
            paint_at(pixels, n, (u * Float::from_int(n)).to_int(), n / 2),
          ),
        )
      }
    }
  }
  for place in 0..<3 {
    if (readings[place] - readings[place + 3]).abs() > 3.0F {
      fail(
        "the same uv reads \{readings[place]} at 64² and \{readings[place + 3]} at 128²",
      )
    }
  }
}

///|
test "under the sRGB colour space a colour is filled in linear light and encoded on its way out" {
  let sheet = paint_sheet(0.0F, 1.0F)
  let n = 64
  // a column holds at most 32 seeds, so at 64² the columns are dotted
  let seeds = paint_column(0.25F, n, 2, 64)
  for seed in paint_column(0.75F, n, 2, 191) {
    seeds.push(seed)
  }
  let plain = paint_pixels(
    sheet,
    None,
    paint_spec(n, 4, 1.0F, 0.25F, PAINT_COLOR, seeds),
  )
  let light = paint_pixels(
    sheet,
    None,
    in_srgb(paint_spec(n, 4, 1.0F, 0.25F, PAINT_COLOR, seeds)),
  )
  let decode = fn(grey : Int32) -> Float {
    colour_to_linear(Float::from_int(grey) / 255.0F, 1)
  }
  // a quarter, a half and three quarters of the way from the dark column to
  // the light one: the mean of the light, encoded. The bytes themselves,
  // which is what the default space fills, read 96, 128 and 159 there
  let shares = [0.25F, 0.5F, 0.75F]
  let as_bytes = [96.0F, 128.0F, 159.0F]
  for row in [n / 2, n / 2 + 1] {
    for place in 0..<3 {
      let share = shares[place]
      let x = n / 4 + (share * Float::from_int(n / 2)).to_int()
      let want = colour_to_encoded(
          decode(64) * (1.0F - share) + decode(191) * share,
          1,
        ) *
        255.0F
      let got = Float::from_int(paint_at(light, n, x, row))
      if (got - want).abs() > 5.0F {
        fail(
          "row \{row}, a \{share} of the way reads \{got} under sRGB, the light says \{want}",
        )
      }
      let byte = Float::from_int(paint_at(plain, n, x, row))
      if (byte - as_bytes[place]).abs() > 3.0F {
        fail(
          "row \{row}, a \{share} of the way reads \{byte} in the default space, the bytes say \{as_bytes[place]}",
        )
      }
      if (got - byte).abs() < 6.0F {
        fail(
          "row \{row}, a \{share} of the way reads \{got} under sRGB and \{byte} in the default space: the two spaces fill alike",
        )
      }
    }
  }
  // a seed keeps its own byte under either space, wherever it sits
  for y in [1, 13, 31, 63] {
    if paint_at(light, n, n / 4, y) != 64 ||
      paint_at(light, n, n * 3 / 4, y) != 191 {
      fail("a seed does not keep its byte under sRGB at row \{y}")
    }
  }
  // a value that is not a colour is filled as it is under either space
  let greys = paint_column(0.25F, n, 2, 0x404040)
  for seed in paint_column(0.75F, n, 2, 0xBFBFBF) {
    greys.push(seed)
  }
  let rough_plain = paint_pixels(
    sheet,
    None,
    paint_spec(n, 4, 1.0F, 0.25F, PAINT_ROUGHNESS, greys),
  )
  let rough_light = paint_pixels(
    sheet,
    None,
    in_srgb(paint_spec(n, 4, 1.0F, 0.25F, PAINT_ROUGHNESS, greys)),
  )
  for at in 0..<rough_plain.length() {
    if rough_plain[at] != rough_light[at] {
      abort("a roughness fill reads differently under sRGB at byte \{at}")
    }
  }
}

///|
test "the fill is the fixed point of its equation, and more sweeps move it by nothing" {
  let n = 64
  // a column at x = 8 holding 1 and one at x = 53 holding 0: the line between
  // them is a line, and either side of them nothing moves
  let pinned : Array[(Int32, Float)] = []
  for y in 0..<n {
    pinned.push((y * n + 8, 1.0F))
    pinned.push((y * n + 53, 0.0F))
  }
  let levels = paint_square(n, pinned)
  paint_solve(levels, 1, 0)
  let row = n + 2
  // the line is met to within two thirds of a level; what the solve leaves
  // sits next to the pinned cells, where the line is steepest
  for x in 10..<54 {
    let at = 33 * row + x + 1
    let want = Float::from_int(53 - x) / 45.0F
    if (levels[0].value[at] - want).abs() >= 0.0025F {
      fail("x \{x} reads \{levels[0].value[at]}, the line says \{want}")
    }
  }
  // outside the two columns the fill holds the nearer value
  for x in [0, 3, 7] {
    let at = 33 * row + x + 1
    if (levels[0].value[at] - 1.0F).abs() >= 0.0025F {
      fail("x \{x} reads \{levels[0].value[at]} left of the column at 1")
    }
  }
  for x in [54, 60, 63] {
    let at = 33 * row + x + 1
    if levels[0].value[at].abs() >= 0.0025F {
      fail("x \{x} reads \{levels[0].value[at]} right of the column at 0")
    }
  }
  // the solve is settled: no unknown would move by a fortieth of a level in
  // one more sweep
  let change = paint_change(
    levels[0].field,
    levels[0].value,
    levels[0].ask,
    levels[0].residual,
    1,
  )
  if change >= 0.0001F {
    fail("a sweep would still move an unknown by \{change}")
  }
  // a chart's hierarchy ends on a grid two or three cells wide
  let top = levels[levels.length() - 1].field
  if top.width < 2 || top.width > 3 {
    fail("the coarsest grid is \{top.width} wide")
  }
  assert_eq(levels.length(), 6)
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
  // the crease is closed: the floor's red is nowhere on the wall, not one level in
  // the ring beside the crease, where a tenth of it used to blend
  for x in 0..<n {
    for y in (n / 2)..<n {
      assert_true(pixels[(y * n + x) * 4].to_int() <= 2)
    }
  }
  for x in 0..<n {
    assert_true(pixels[((n / 2 - 1) * n + x) * 4 + 2].to_int() <= 2)
  }
  // with no seam closed the same scene reads the old order of bleed
  let open = paint_pixels(
    mesh,
    bake,
    paint_spec_seam(n, 64, 1.0F, 0.25F, PAINT_COLOR, 180.0F, [
      paint_seed(0.5F, 0.1F, 0xFF0000),
      paint_seed(0.5F, 0.9F, 0x0000FF),
    ]),
  )
  let mut bled = 0
  for x in 0..<n {
    bled += open[(n / 2 * n + x) * 4].to_int()
  }
  if bled <= 25 * n {
    fail("without a seam the floor's red should run into the wall: \{bled}")
  }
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
test "a chart without a seed of its own takes what the seam-less fill brings it" {
  // two sheets with a gap nothing covers between them: the gap is closed to the
  // hard solve, so the right sheet is a chart of its own, and it has no seed
  let sheets = paint_two_sheets(0.03125F)
  let n = 64
  let seeded = paint_pixels(
    sheets,
    None,
    paint_spec(n, 4, 1.0F, 0.25F, PAINT_COLOR, [
      paint_seed(0.2F, 0.5F, 0xFF0000),
    ]),
  )
  // the left sheet holds its red, and the right one is red too: the fill that
  // knows no seam brought it across the gap
  assert_true(paint_at(seeded, n, 8, 32) > 240)
  assert_true(paint_at(seeded, n, 56, 32) > 200)
  assert_true(pixels_green(seeded, n, 56, 32) < 40)
  // the gap itself takes the nearest covered values, so an island's edge reads
  // something of the island: the left of the gap is the left sheet's red
  assert_true(paint_at(seeded, n, 30, 32) > 200)
  // a seed on each sheet and nothing crosses: each keeps its own colour
  let both = paint_pixels(
    sheets,
    None,
    paint_spec(n, 4, 1.0F, 0.25F, PAINT_COLOR, [
      paint_seed(0.2F, 0.5F, 0xFF0000),
      paint_seed(0.8F, 0.5F, 0x0000FF),
    ]),
  )
  assert_true(paint_at(both, n, 56, 32) < 3)
  assert_true(pixels_green(both, n, 56, 32) < 3)
  assert_true(pixels_green(both, n, 8, 32) < 3)
}

///|
test "a seed off the layout lies in no chart: it marks nothing and the fill still reads it" {
  // the gap between the two sheets is covered by nothing, so a seed there
  // belongs to no chart: the right sheet, which has a seed of its own, takes
  // the hard solve on its own faces and keeps its colour; the left sheet has
  // none and takes what the seam-less fill brings, the seed in the gap included
  let sheets = paint_two_sheets(0.03125F)
  let n = 64
  let painted = paint_pixels(
    sheets,
    None,
    paint_spec(n, 4, 1.0F, 0.25F, PAINT_COLOR, [
      paint_seed(0.5F, 0.5F, 0xFF0000),
      paint_seed(0.8F, 0.5F, 0x0000FF),
    ]),
  )
  // the left sheet reads the gap's red, thinned by the blue beside it (77)
  assert_true(paint_at(painted, n, 8, 32) > 60)
  assert_true(paint_at(painted, n, 56, 32) < 3)
  assert_true(pixels_green(painted, n, 56, 32) < 3)
  // with no seed on either sheet every chart takes the fill, from the gap
  let gap_only = paint_pixels(
    sheets,
    None,
    paint_spec(n, 4, 1.0F, 0.25F, PAINT_COLOR, [
      paint_seed(0.5F, 0.5F, 0xFF0000),
    ]),
  )
  assert_true(paint_at(gap_only, n, 56, 32) > 200)
  assert_true(pixels_green(gap_only, n, 56, 32) < 3)
}

///|
fn pixels_green(
  pixels : FixedArray[Byte],
  n : Int32,
  x : Int32,
  y : Int32,
) -> Int32 {
  pixels[(y * n + x) * 4 + 1].to_int()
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
    paint_validate(
      0,
      32,
      4,
      0.5F,
      0.25F,
      PAINT_COLOR,
      PAINT_SEAM_ANGLE,
      1,
      true,
    ),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    paint_validate(1, 32, 4, 0.5F, 0.25F, PAINT_COLOR, 0.0F, 1, true),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    paint_validate(1, 32, 4, 0.5F, 0.25F, PAINT_COLOR, 180.5F, 1, true),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    paint_validate(1, 32, 4, 0.5F, 0.25F, PAINT_COLOR, 1.0F, 1, true),
    ERR_NONE,
  )
  assert_eq(
    paint_validate(1, 32, 4, 0.5F, 0.25F, PAINT_COLOR, 180.0F, 1, true),
    ERR_NONE,
  )
}

///|
// a square of n × n unknowns, every face a quarter and nothing outside it,
// with the cells `pinned` holding their value: the solver on its own, without
// a mesh
fn paint_square(n : Int32, pinned : Array[(Int32, Float)]) -> Array[PaintLevel] {
  paint_grid(n, n, pinned)
}

///|
// the same for a width by height grid; a pin is written as (index, value) with
// the index counting along rows
fn paint_grid(
  width : Int32,
  height : Int32,
  pinned : Array[(Int32, Float)],
) -> Array[PaintLevel] {
  let n = width
  let row = width + 2
  let cells = row * (height + 2)
  let mask = Array::make(cells, false)
  let east = Array::make(cells, 0.0F)
  let south = Array::make(cells, 0.0F)
  let value = Array::make(cells, 0.0F)
  for y in 0..<height {
    for x in 0..<width {
      let at = (y + 1) * row + (x + 1)
      mask[at] = true
      if x + 1 < n {
        east[at] = 0.25F
      }
      if y + 1 < height {
        south[at] = 0.25F
      }
    }
  }
  for held in pinned {
    let at = (held.0 / n + 1) * row + (held.0 % n + 1)
    mask[at] = false
    value[at] = held.1
  }
  let levels = paint_levels(
    paint_field_make(width, height, mask, east, south, Array::make(cells, 0.0F)),
    1,
  )
  levels[0].value = value
  levels
}

///|
test "a chart small enough to be one grid is solved outright" {
  // two by two and three by three: the hierarchy is the one grid, and what the
  // solve gives is what sweeps converge to
  for n in [2, 3] {
    let pinned = if n == 2 {
      [(0, 1.0F), (3, 0.25F)]
    } else {
      [(0, 1.0F), (4, 0.25F)]
    }
    let solved = paint_square(n, pinned)
    if solved.length() != 1 {
      fail("a \{n} by \{n} grid should be one level, not \{solved.length()}")
    }
    paint_solve(solved, 1, 0)
    let swept = paint_square(n, pinned)
    for _ in 0..<400 {
      paint_sweeps(swept[0].field, swept[0].value, swept[0].ask, 1)
    }
    let cells = solved[0].field.cells
    for index in 0..<cells.length() {
      let at = cells[index]
      let far = (solved[0].value[at] - swept[0].value[at]).abs()
      if far >= 0.000001F {
        fail(
          "n \{n}: cell \{at} reads \{solved[0].value[at]}, the sweeps say \{swept[0].value[at]}",
        )
      }
    }
    // the pinned cells hold
    for held in pinned {
      let at = (held.0 / n + 1) * (n + 2) + held.0 % n + 1
      if solved[0].value[at] != held.1 {
        fail("n \{n}: the pinned cell \{held.0} reads \{solved[0].value[at]}")
      }
    }
  }
}

///|
test "a long thin chart coarsens along its long side and solves outright at the top" {
  // 96 by 2 with three pinned columns: sixteen would be too many for the dense
  // solve, so the hierarchy goes up until both sides are three cells or fewer.
  // Both rows are the same, so the answer is three straight lines
  let pinned : Array[(Int32, Float)] = [
    (0, 1.0F),
    (96, 1.0F),
    (47, 0.5F),
    (143, 0.5F),
    (95, 0.0F),
    (191, 0.0F),
  ]
  let levels = paint_grid(96, 2, pinned)
  let top = levels[levels.length() - 1].field
  if top.width > 3 || top.height > 3 {
    fail("the coarsest grid is \{top.width} by \{top.height}")
  }
  if levels.length() != 6 {
    fail("a 96 by 2 grid should take six levels, not \{levels.length()}")
  }
  paint_solve(levels, 1, 0)
  // a line is the hardest case for the solve: what it leaves is within a level
  let row = 98
  for x in 1..<95 {
    let want = if x <= 47 {
      1.0F - 0.5F * Float::from_int(x) / 47.0F
    } else {
      0.5F * Float::from_int(95 - x) / 48.0F
    }
    for y in [1, 2] {
      let got = levels[0].value[y * row + x + 1]
      if (got - want).abs() >= 0.004F {
        fail("(\{x}, \{y}) reads \{got}, the line says \{want}")
      }
    }
  }
}
