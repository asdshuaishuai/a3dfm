///|
pub(all) struct PaintSeed {
  u : Float
  v : Float
  color : Int32
  roughness : Float
  height : Float
}

///|
pub(all) struct PaintSpec {
  resolution : Int32
  iterations : Int32
  diffusivity : Float
  edge : Float
  channel : Int32
  // the angle in degrees between two texels' normals past which no colour
  // crosses
  seam_angle : Float
  seeds : FixedArray[PaintSeed]
  // the colour space a colour's seeds are encoded in: under sRGB a colour is
  // filled in linear light and encoded again on its way out; any other value
  // fills the bytes as they are
  colour_space : Int32
}

///|
pub const PAINT_COLOR : Int32 = 0

///|
pub const PAINT_ROUGHNESS : Int32 = 1

///|
pub const PAINT_HEIGHT : Int32 = 2

///|
pub const PAINT_AO : Int32 = 3

///|
pub const PAINT_CURVATURE : Int32 = 4

///|
pub const PAINT_THICKNESS : Int32 = 5

///|
pub const MAX_PAINT_SEEDS : Int32 = 64

///|
pub const MAX_PAINT_RESOLUTION : Int32 = 512

///|
fn paint_min(a : Float, b : Float, c : Float) -> Float {
  if a < b {
    if a < c {
      a
    } else {
      c
    }
  } else if b < c {
    b
  } else {
    c
  }
}

///|
fn paint_max(a : Float, b : Float, c : Float) -> Float {
  if a > b {
    if a > c {
      a
    } else {
      c
    }
  } else if b > c {
    b
  } else {
    c
  }
}

///|
fn paint_uv(mesh : Mesh, index : Int32, axis : Int32) -> Float {
  mesh.vertices[index * MESH_VERTEX_FLOATS + 6 + axis]
}

///|
fn paint_channel_value(
  bake : MeshBake?,
  channel : Int32,
  index : Int32,
) -> Float {
  match bake {
    None => 0.0F
    Some(baked) =>
      if channel == PAINT_AO {
        baked.ao[index]
      } else if channel == PAINT_CURVATURE {
        baked.curvature[index]
      } else if channel == PAINT_THICKNESS {
        baked.thickness[index] / baked.max_thickness
      } else {
        0.0F
      }
  }
}

///|
// The surface in texture space, seven floats per texel: the structure tensor
// of the normals (xx, yy, zz, xy, xz, yz) and a scalar (curvature plus
// missing occlusion). Every texel centre inside a triangle's uv takes the
// triangle's share; overlapping layouts average, and a texel no triangle
// covers keeps a weight of zero. A face's weight falls off with the difference
// of the tensors across it, so a geometric edge slows the spreading; two
// texels whose normals meet at more than the seam angle exchange nothing.
// The fill's arrays are `Array`s read without a bound check: every index is a
// texel or a cell of the array's own grid. That is not a mannerism — in this
// toolchain a checked `FixedArray` access costs about seven nanoseconds and
// this one about one, and the whole fill is passes over such arrays (measured:
// a half-sweep over 512² cells with three parts, 15.3 ms against 1.9 ms)
const PAINT_GUIDE : Int32 = 7

///|
// the angle in degrees past which no colour crosses from one texel to the
// next when the spec names none: a right angle always stops, a turn of thirty
// degrees goes
pub const PAINT_SEAM_ANGLE : Float = 45.0F

///|
// a fill is settled when no unknown would move by more than this in one sweep:
// a fortieth of a level. What is left of the error sits next to seeds, where
// the solution falls steeply, and is a few levels there at the worst and a
// fraction of one everywhere else
const PAINT_TOLERANCE : Float = 0.0001F

///|
// the cycles after the full multigrid are capped, so a layout nothing has met
// cannot run for good
const PAINT_CYCLES : Int32 = 12

///|
// a two by two system this close to singular is not solved: the two answers
// stand as they came
const PAINT_K_FLOOR : Float = 0.000001F

///|
// six floats per cell: the face to the west, east, north and south neighbour,
// the weight of the cell's equation, and the inverse of that weight
const PAINT_WEIGHTS : Int32 = 6

///|
// the coarsest grid holds at most nine cells, so its dense matrix fits this
const PAINT_DENSE : Int32 = 9

///|
// the squared Frobenius norm of a texel's tensor: the three diagonal squares
// and twice the three off-diagonal ones
fn paint_tensor_norm(guide : Array[Float], at : Int32) -> Float {
  let base = at * PAINT_GUIDE
  let xx = guide.unsafe_get(base)
  let yy = guide.unsafe_get(base + 1)
  let zz = guide.unsafe_get(base + 2)
  let xy = guide.unsafe_get(base + 3)
  let xz = guide.unsafe_get(base + 4)
  let yz = guide.unsafe_get(base + 5)
  xx * xx + yy * yy + zz * zz + 2.0F * (xy * xy + xz * xz + yz * yz)
}

///|
fn paint_tensor_norms(guide : Array[Float]) -> Array[Float] {
  let count = guide.length() / PAINT_GUIDE
  let norms = Array::make(count, 0.0F)
  for at in 0..<count {
    norms[at] = paint_tensor_norm(guide, at)
  }
  norms
}

///|
// the cosine of the angle two texels' normals make, as their tensors tell it:
// a rank-one tensor is one normal, and the squared distance of two of those is
// 2 − 2 cos²; a tensor that mixes faces gives the angle of the mix, which is
// what tells a block straddling a crease from a flat one
fn paint_guide_cosine(
  guide : Array[Float],
  norms : Array[Float],
  a : Int32,
  b : Int32,
) -> Float {
  let ga = a * PAINT_GUIDE
  let gb = b * PAINT_GUIDE
  let product = guide.unsafe_get(ga) * guide.unsafe_get(gb) +
    guide.unsafe_get(ga + 1) * guide.unsafe_get(gb + 1) +
    guide.unsafe_get(ga + 2) * guide.unsafe_get(gb + 2) +
    2.0F *
    (
      guide.unsafe_get(ga + 3) * guide.unsafe_get(gb + 3) +
      guide.unsafe_get(ga + 4) * guide.unsafe_get(gb + 4) +
      guide.unsafe_get(ga + 5) * guide.unsafe_get(gb + 5)
    )
  let squared = 1.0F -
    (norms.unsafe_get(a) + norms.unsafe_get(b) - 2.0F * product) * 0.5F
  if squared > 0.0F {
    squared.sqrt()
  } else {
    0.0F
  }
}

///|
// how freely a value crosses the face between two texels whose normals meet
// at `cosine` or less: what stands between them is the chord of the angle —
// half the distance of two unit normals, as it always was for one normal on
// each side — and the difference of the scalar
fn paint_face_weight(
  guide : Array[Float],
  a : Int32,
  b : Int32,
  cosine : Float,
  rate : Float,
  edge : Float,
) -> Float {
  let chord = if cosine < 1.0F {
    0.5F * (2.0F - 2.0F * cosine).sqrt()
  } else {
    0.0F
  }
  let difference = chord +
    (guide.unsafe_get(a * PAINT_GUIDE + 6) -
    guide.unsafe_get(b * PAINT_GUIDE + 6)).abs()
  let ratio = difference / edge
  rate / (1.0F + ratio * ratio)
}

///|
fn paint_rasterize(
  mesh : Mesh,
  bake : MeshBake?,
  channel : Int32,
  resolution : Int32,
  value : Array[Float],
  guide : Array[Float],
  weight : Array[Float],
) -> Unit {
  let triangles = mesh.index_count() / 3
  let scale = Float::from_int(resolution)
  for triangle in 0..<triangles {
    let a = mesh.indices[triangle * 3].reinterpret_as_int()
    let b = mesh.indices[triangle * 3 + 1].reinterpret_as_int()
    let c = mesh.indices[triangle * 3 + 2].reinterpret_as_int()
    let au = paint_uv(mesh, a, 0)
    let av = paint_uv(mesh, a, 1)
    let bu = paint_uv(mesh, b, 0)
    let bv = paint_uv(mesh, b, 1)
    let cu = paint_uv(mesh, c, 0)
    let cv = paint_uv(mesh, c, 1)
    let area = (bu - au) * (cv - av) - (cu - au) * (bv - av)
    if area > -0.000000001F && area < 0.000000001F {
      continue
    }
    let inverse = 1.0F / area
    let va = paint_channel_value(bake, channel, a)
    let vb = paint_channel_value(bake, channel, b)
    let vc = paint_channel_value(bake, channel, c)
    let ga = paint_channel_value(bake, PAINT_CURVATURE, a) +
      (1.0F - paint_channel_value(bake, PAINT_AO, a))
    let gb = paint_channel_value(bake, PAINT_CURVATURE, b) +
      (1.0F - paint_channel_value(bake, PAINT_AO, b))
    let gc = paint_channel_value(bake, PAINT_CURVATURE, c) +
      (1.0F - paint_channel_value(bake, PAINT_AO, c))
    let na_x = bake_vertex(mesh, a, 3)
    let na_y = bake_vertex(mesh, a, 4)
    let na_z = bake_vertex(mesh, a, 5)
    let nb_x = bake_vertex(mesh, b, 3)
    let nb_y = bake_vertex(mesh, b, 4)
    let nb_z = bake_vertex(mesh, b, 5)
    let nc_x = bake_vertex(mesh, c, 3)
    let nc_y = bake_vertex(mesh, c, 4)
    let nc_z = bake_vertex(mesh, c, 5)
    let min_u = paint_min(au, bu, cu) * scale
    let max_u = paint_max(au, bu, cu) * scale
    let min_v = paint_min(av, bv, cv) * scale
    let max_v = paint_max(av, bv, cv) * scale
    let from_x = (min_u - 0.5F).floor().to_int()
    let to_x = (max_u - 0.5F).ceil().to_int()
    let from_y = (min_v - 0.5F).floor().to_int()
    let to_y = (max_v - 0.5F).ceil().to_int()
    for y in from_y..<=to_y {
      if y < 0 || y >= resolution {
        continue
      }
      for x in from_x..<=to_x {
        if x < 0 || x >= resolution {
          continue
        }
        let u = (Float::from_int(x) + 0.5F) / scale
        let v = (Float::from_int(y) + 0.5F) / scale
        let wa = ((bu - u) * (cv - v) - (cu - u) * (bv - v)) * inverse
        let wb = ((cu - u) * (av - v) - (au - u) * (cv - v)) * inverse
        let wc = 1.0F - wa - wb
        if wa < -0.001F || wb < -0.001F || wc < -0.001F {
          continue
        }
        let texel = y * resolution + x
        value.unsafe_set(
          texel,
          value.unsafe_get(texel) + wa * va + wb * vb + wc * vc,
        )
        // the tensor of the normal: the mix of two faces stays a mix, where
        // their normals averaged would cancel or pass for a third
        let at = texel * PAINT_GUIDE
        guide.unsafe_set(
          at,
          guide.unsafe_get(at) +
          (wa * na_x * na_x + wb * nb_x * nb_x + wc * nc_x * nc_x),
        )
        guide.unsafe_set(
          at + 1,
          guide.unsafe_get(at + 1) +
          (wa * na_y * na_y + wb * nb_y * nb_y + wc * nc_y * nc_y),
        )
        guide.unsafe_set(
          at + 2,
          guide.unsafe_get(at + 2) +
          (wa * na_z * na_z + wb * nb_z * nb_z + wc * nc_z * nc_z),
        )
        guide.unsafe_set(
          at + 3,
          guide.unsafe_get(at + 3) +
          (wa * na_x * na_y + wb * nb_x * nb_y + wc * nc_x * nc_y),
        )
        guide.unsafe_set(
          at + 4,
          guide.unsafe_get(at + 4) +
          (wa * na_x * na_z + wb * nb_x * nb_z + wc * nc_x * nc_z),
        )
        guide.unsafe_set(
          at + 5,
          guide.unsafe_get(at + 5) +
          (wa * na_y * na_z + wb * nb_y * nb_z + wc * nc_y * nc_z),
        )
        guide.unsafe_set(
          at + 6,
          guide.unsafe_get(at + 6) + wa * ga + wb * gb + wc * gc,
        )
        weight.unsafe_set(texel, weight.unsafe_get(texel) + 1.0F)
      }
    }
  }
  for texel in 0..<(resolution * resolution) {
    let cover = weight.unsafe_get(texel)
    let at = texel * PAINT_GUIDE
    if cover > 0.0F {
      value.unsafe_set(texel, value.unsafe_get(texel) / cover)
      for part in 0..<PAINT_GUIDE {
        guide.unsafe_set(at + part, guide.unsafe_get(at + part) / cover)
      }
    } else {
      value.unsafe_set(texel, 0.0F)
      for part in 0..<PAINT_GUIDE {
        guide.unsafe_set(at + part, 0.0F)
      }
    }
  }
}

///|
// What a texel outside a layout takes: the mean of the neighbours that hold
// one, `parts` floats apiece, one ring per step until the square is full. The
// rings are tracked through a frontier, so the whole dilation is one pass over
// the square and not one per ring
fn paint_dilate(
  data : Array[Float],
  parts : Int32,
  known : Array[Bool],
  n : Int32,
) -> Unit {
  let total = n * n
  let touched = Array::make(total, 0)
  let mut frontier : Array[Int32] = []
  let mut at = 0
  for y in 0..<n {
    for x in 0..<n {
      if !known.unsafe_get(at) &&
        (
          (x > 0 && known.unsafe_get(at - 1)) ||
          (x < n - 1 && known.unsafe_get(at + 1)) ||
          (y > 0 && known.unsafe_get(at - n)) ||
          (y < n - 1 && known.unsafe_get(at + n))
        ) {
        frontier.push(at)
      }
      at += 1
    }
  }
  let mut ring = 0
  while frontier.length() > 0 {
    ring += 1
    let next : Array[Int32] = []
    for index in 0..<frontier.length() {
      let at = frontier.unsafe_get(index)
      let x = at % n
      let y = at / n
      let west = x > 0 && known.unsafe_get(at - 1)
      let east = x < n - 1 && known.unsafe_get(at + 1)
      let north = y > 0 && known.unsafe_get(at - n)
      let south = y < n - 1 && known.unsafe_get(at + n)
      let count = (if west { 1 } else { 0 }) +
        (if east { 1 } else { 0 }) +
        (if north { 1 } else { 0 }) +
        (if south { 1 } else { 0 })
      if count == 0 {
        continue
      }
      let scale = 1.0F / Float::from_int(count)
      for part in 0..<parts {
        let mut sum = 0.0F
        if west {
          sum = sum + data.unsafe_get((at - 1) * parts + part)
        }
        if east {
          sum = sum + data.unsafe_get((at + 1) * parts + part)
        }
        if north {
          sum = sum + data.unsafe_get((at - n) * parts + part)
        }
        if south {
          sum = sum + data.unsafe_get((at + n) * parts + part)
        }
        data.unsafe_set(at * parts + part, sum * scale)
      }
      next.push(at)
    }
    if next.length() == 0 {
      return
    }
    for index in 0..<next.length() {
      known.unsafe_set(next.unsafe_get(index), true)
    }
    // the next ring: the unknown neighbours of this one, each taken once
    let following : Array[Int32] = []
    for index in 0..<next.length() {
      let at = next.unsafe_get(index)
      let x = at % n
      let y = at / n
      for side in 0..<4 {
        let takes = (side == 0 && x > 0) ||
          (side == 1 && x < n - 1) ||
          (side == 2 && y > 0) ||
          (side == 3 && y < n - 1)
        if !takes {
          continue
        }
        let to = if side == 0 {
          at - 1
        } else if side == 1 {
          at + 1
        } else if side == 2 {
          at - n
        } else {
          at + n
        }
        if !known.unsafe_get(to) && touched.unsafe_get(to) != ring {
          touched.unsafe_set(to, ring)
          following.push(to)
        }
      }
    }
    frontier = following
  }
}

///|
// The fill's problem on one grid. The grid has a one-cell border that nothing
// owns, so every cell's four neighbours exist, and the cells the mask names
// are the unknowns. A cell's equation weighs its own value against its four
// neighbours and what the level asks of it:
//   weight · u = asked + west·u(west) + east·u(east) + north·u(north) + south·u(south)
// At the finest level a face that reaches a cell holding a seed is a face like
// any other, and the pinned cell's value is what its neighbours read; above it
// a face reaches only cells that level owns, and what the finer level's cells
// weigh towards everything else is in the coarse cell's weight
priv struct PaintField {
  // cells in a row, the border included
  row : Int32
  // the cells the problem owns, the border excluded
  width : Int32
  height : Int32
  mask : Array[Bool]
  weights : Array[Float]
  // the unknowns, the red ones first (`reds` of them), then the black ones
  cells : Array[Int32]
  reds : Int32
  // for every cell, the border's included, the cell of the level above it
  // belongs to: nothing on the coarsest level
  mut owner : Array[Int32]
  // nothing asks this level, as the finest one: the pull of the pinned cells
  // is in their values, and the sweeps need not read a row of zeros
  plain : Bool
}

///|
fn paint_field_make(
  width : Int32,
  height : Int32,
  mask : Array[Bool],
  east : Array[Float],
  south : Array[Float],
  held : Array[Float],
  asked~ : Bool = false,
) -> PaintField {
  let row = width + 2
  let cells = row * (height + 2)
  let weights = Array::make(cells * PAINT_WEIGHTS, 0.0F)
  let red : Array[Int32] = []
  let black : Array[Int32] = []
  for y in 1..<=height {
    for x in 1..<=width {
      let at = y * row + x
      if !mask.unsafe_get(at) {
        continue
      }
      // a face that leaves the grid is closed
      let west_face = if x > 1 { east.unsafe_get(at - 1) } else { 0.0F }
      let east_face = if x < width { east.unsafe_get(at) } else { 0.0F }
      let north_face = if y > 1 { south.unsafe_get(at - row) } else { 0.0F }
      let south_face = if y < height { south.unsafe_get(at) } else { 0.0F }
      let weight = west_face +
        east_face +
        north_face +
        south_face +
        held.unsafe_get(at)
      let base = at * PAINT_WEIGHTS
      weights.unsafe_set(base, west_face)
      weights.unsafe_set(base + 1, east_face)
      weights.unsafe_set(base + 2, north_face)
      weights.unsafe_set(base + 3, south_face)
      weights.unsafe_set(base + 4, weight)
      weights.unsafe_set(
        base + 5,
        if weight > 0.0F {
          1.0F / weight
        } else {
          0.0F
        },
      )
      if (x + y) % 2 == 1 {
        red.push(at)
      } else {
        black.push(at)
      }
    }
  }
  let unknowns = Array::make(red.length() + black.length(), 0)
  for index in 0..<red.length() {
    unknowns[index] = red[index]
  }
  for index in 0..<black.length() {
    unknowns[red.length() + index] = black[index]
  }
  PaintField::{
    row,
    width,
    height,
    mask,
    weights,
    cells: unknowns,
    reds: red.length(),
    owner: Array::make(0, 0),
    plain: !asked,
  }
}

///|
// The level above: every 2×2 block of cells is one coarse cell for the
// unknowns it holds, and the coarse equations are what the fine ones add up
// to under a value shared by a block (Galerkin on aggregates): a coarse cell
// weighs what its cells weigh together, less twice the faces inside the block,
// and a coarse face weighs the fine faces crossing it together, so a closed
// face stays closed up the hierarchy. What is left over — faces to cells
// holding a seed, to cells no level owns, to the border — stays with the
// coarse cell's own equation
fn paint_field_coarse(fine : PaintField) -> PaintField {
  let width = (fine.width + 1) / 2
  let height = (fine.height + 1) / 2
  let row = width + 2
  let cells = row * (height + 2)
  let mask = Array::make(cells, false)
  let east = Array::make(cells, 0.0F)
  let south = Array::make(cells, 0.0F)
  let held = Array::make(cells, 0.0F)
  let own = Array::make(cells, 0.0F)
  let inner = Array::make(cells, 0.0F)
  let weights = fine.weights
  for big_y in 0..<height {
    for big_x in 0..<width {
      let at = (big_y + 1) * row + (big_x + 1)
      for dy in 0..<2 {
        for dx in 0..<2 {
          let x = big_x * 2 + dx
          let y = big_y * 2 + dy
          if x >= fine.width || y >= fine.height {
            continue
          }
          let fine_at = (y + 1) * fine.row + (x + 1)
          if !fine.mask.unsafe_get(fine_at) {
            continue
          }
          mask.unsafe_set(at, true)
          own.unsafe_set(
            at,
            own.unsafe_get(at) + weights.unsafe_get(fine_at * PAINT_WEIGHTS + 4),
          )
          if x + 1 < fine.width && fine.mask.unsafe_get(fine_at + 1) {
            // the neighbour's face back to this cell is the same face
            let face = weights.unsafe_get((fine_at + 1) * PAINT_WEIGHTS)
            if dx == 1 {
              east.unsafe_set(at, east.unsafe_get(at) + face)
            } else {
              inner.unsafe_set(at, inner.unsafe_get(at) + face)
            }
          }
          if y + 1 < fine.height && fine.mask.unsafe_get(fine_at + fine.row) {
            let face = weights.unsafe_get(
              (fine_at + fine.row) * PAINT_WEIGHTS + 2,
            )
            if dy == 1 {
              south.unsafe_set(at, south.unsafe_get(at) + face)
            } else {
              inner.unsafe_set(at, inner.unsafe_get(at) + face)
            }
          }
        }
      }
      if mask.unsafe_get(at) {
        held.unsafe_set(
          at,
          own.unsafe_get(at) -
          2.0F * inner.unsafe_get(at) -
          east.unsafe_get(at) -
          east.unsafe_get(at - 1) -
          south.unsafe_get(at) -
          south.unsafe_get(at - row),
        )
      }
    }
  }
  let coarse = paint_field_make(
    width,
    height,
    mask,
    east,
    south,
    held,
    asked=true,
  )
  // every fine cell's coarse cell, figured out once
  let owner = Array::make(fine.row * (fine.height + 2), 0)
  for y in 0..<(fine.height + 2) {
    for x in 0..<fine.row {
      let at = y * fine.row + x
      owner[at] = ((y - 1) / 2 + 1) * coarse.row + ((x - 1) / 2 + 1)
    }
  }
  fine.owner = owner
  coarse
}

///|
// One level of the hierarchy with its working arrays, `parts` floats per
// cell: the values, what the level is asked, the room for a residual and for
// the first of two answers. The coarsest level also holds its matrix in
// factored form with its pivot order and a little room, so solving it is a
// substitution
priv struct PaintLevel {
  field : PaintField
  // the values being solved for
  mut value : Array[Float]
  // what the level is asked
  ask : Array[Float]
  // room for a residual
  residual : Array[Float]
  // room for the first of two answers
  first : Array[Float]
  factored : FixedArray[Float]
  order : FixedArray[Int32]
  room : FixedArray[Float]
  // the unknowns the factored matrix covers
  mut size : Int32
}

///|
fn paint_levels(field : PaintField, parts : Int32) -> Array[PaintLevel] {
  let levels : Array[PaintLevel] = []
  let mut current = field
  let mut going = true
  while going {
    let cells = current.row * (current.height + 2)
    // nothing asks the finest level and no level asks it for a second answer,
    // so its room is one array under three names; elsewhere the residual of
    // the level above and the first answer kept for it must not overlap
    let asked = Array::make(cells * parts, 0.0F)
    let (room, kept) = if current.plain {
      (asked, asked)
    } else {
      (Array::make(cells * parts, 0.0F), Array::make(cells * parts, 0.0F))
    }
    levels.push(PaintLevel::{
      field: current,
      value: Array::make(cells * parts, 0.0F),
      ask: asked,
      residual: room,
      first: kept,
      factored: FixedArray::make(PAINT_DENSE * PAINT_DENSE, 0.0F),
      order: FixedArray::make(PAINT_DENSE, 0),
      room: FixedArray::make(PAINT_DENSE, 0.0F),
      size: 0,
    })
    // the levels go up until the coarsest grid is at most three cells each
    // way, which is what its matrix is solved outright for; a long thin chart
    // keeps coarsening along its long side
    going = current.width >= 4 || current.height >= 4
    if going {
      current = paint_field_coarse(current)
    }
  }
  paint_factor(levels[levels.length() - 1])
  levels
}

///|
// One colour of a red-black Gauss-Seidel sweep: every unknown of that colour,
// from `from` to `to` in the field's list, takes the weighted mean of its
// neighbours and of what the level asks of it
fn paint_sweep(
  field : PaintField,
  from : Int32,
  to : Int32,
  value : Array[Float],
  ask : Array[Float],
  parts : Int32,
) -> Unit {
  let weights = field.weights
  let cells = field.cells
  let plain = field.plain
  let stride = field.row * parts
  for index in from..<to {
    let at = cells.unsafe_get(index)
    let base = at * PAINT_WEIGHTS
    let here = at * parts
    let west = here - parts
    let east = here + parts
    let north = here - stride
    let south = here + stride
    let west_face = weights.unsafe_get(base)
    let east_face = weights.unsafe_get(base + 1)
    let north_face = weights.unsafe_get(base + 2)
    let south_face = weights.unsafe_get(base + 3)
    let scale = weights.unsafe_get(base + 5)
    for part in 0..<parts {
      value.unsafe_set(
        here + part,
        (
          (if plain { 0.0F } else { ask.unsafe_get(here + part) }) +
          west_face * value.unsafe_get(west + part) +
          east_face * value.unsafe_get(east + part) +
          north_face * value.unsafe_get(north + part) +
          south_face * value.unsafe_get(south + part)
        ) *
        scale,
      )
    }
  }
}

///|
// both colours of a sweep, in order
fn paint_sweeps(
  field : PaintField,
  value : Array[Float],
  ask : Array[Float],
  parts : Int32,
) -> Unit {
  paint_sweep(field, 0, field.reds, value, ask, parts)
  paint_sweep(field, field.reds, field.cells.length(), value, ask, parts)
}

///|
// what the equation still asks of every unknown: what the level asks, plus the
// pull of the four neighbours, less the cell's own weight times its value.
// `out` may be `ask` itself: a cell reads only its own entry
fn paint_residual(
  field : PaintField,
  value : Array[Float],
  ask : Array[Float],
  out : Array[Float],
  parts : Int32,
) -> Unit {
  let weights = field.weights
  let cells = field.cells
  let plain = field.plain
  let stride = field.row * parts
  for index in 0..<cells.length() {
    let at = cells.unsafe_get(index)
    let base = at * PAINT_WEIGHTS
    let here = at * parts
    let west = here - parts
    let east = here + parts
    let north = here - stride
    let south = here + stride
    let west_face = weights.unsafe_get(base)
    let east_face = weights.unsafe_get(base + 1)
    let north_face = weights.unsafe_get(base + 2)
    let south_face = weights.unsafe_get(base + 3)
    let weight = weights.unsafe_get(base + 4)
    for part in 0..<parts {
      out.unsafe_set(
        here + part,
        (if plain { 0.0F } else { ask.unsafe_get(here + part) }) +
        west_face * value.unsafe_get(west + part) +
        east_face * value.unsafe_get(east + part) +
        north_face * value.unsafe_get(north + part) +
        south_face * value.unsafe_get(south + part) -
        weight * value.unsafe_get(here + part),
      )
    }
  }
}

///|
// The most any unknown would move in one sweep: its residual over the weight
// of its equation, which is a value whatever the faces weigh
fn paint_change(
  field : PaintField,
  value : Array[Float],
  ask : Array[Float],
  room : Array[Float],
  parts : Int32,
) -> Float {
  paint_residual(field, value, ask, room, parts)
  let weights = field.weights
  let cells = field.cells
  let mut most = 0.0F
  for index in 0..<cells.length() {
    let here = cells.unsafe_get(index) * parts
    let scale = weights.unsafe_get(cells.unsafe_get(index) * PAINT_WEIGHTS + 5)
    for part in 0..<parts {
      let shift = (room.unsafe_get(here + part) * scale).abs()
      if shift > most {
        most = shift
      }
    }
  }
  most
}

///|
// What a finer level still asks of every unknown is summed block by block into
// what the level above is asked, which starts at nothing: the finer level's
// residual goes straight up and is never written down itself
fn paint_restrict(
  fine : PaintField,
  value : Array[Float],
  ask : Array[Float],
  coarse_ask : Array[Float],
  parts : Int32,
) -> Unit {
  let weights = fine.weights
  let cells = fine.cells
  let owners = fine.owner
  let plain = fine.plain
  let stride = fine.row * parts
  for index in 0..<cells.length() {
    let at = cells.unsafe_get(index)
    let base = at * PAINT_WEIGHTS
    let here = at * parts
    let west = here - parts
    let east = here + parts
    let north = here - stride
    let south = here + stride
    let west_face = weights.unsafe_get(base)
    let east_face = weights.unsafe_get(base + 1)
    let north_face = weights.unsafe_get(base + 2)
    let south_face = weights.unsafe_get(base + 3)
    let weight = weights.unsafe_get(base + 4)
    let above = owners.unsafe_get(at) * parts
    for part in 0..<parts {
      coarse_ask.unsafe_set(
        above + part,
        coarse_ask.unsafe_get(above + part) +
        (
          (if plain { 0.0F } else { ask.unsafe_get(here + part) }) +
          west_face * value.unsafe_get(west + part) +
          east_face * value.unsafe_get(east + part) +
          north_face * value.unsafe_get(north + part) +
          south_face * value.unsafe_get(south + part) -
          weight * value.unsafe_get(here + part)
        ),
      )
    }
  }
}

///|
// every unknown of a finer level takes its coarse cell's value, or takes it
// added
fn paint_prolong(
  fine : PaintField,
  fine_values : Array[Float],
  coarse_values : Array[Float],
  parts : Int32,
  add~ : Bool,
) -> Unit {
  let cells = fine.cells
  let owners = fine.owner
  for index in 0..<cells.length() {
    let at = cells.unsafe_get(index)
    let here = at * parts
    let above = owners.unsafe_get(at) * parts
    for part in 0..<parts {
      if add {
        fine_values.unsafe_set(
          here + part,
          fine_values.unsafe_get(here + part) +
          coarse_values.unsafe_get(above + part),
        )
      } else {
        fine_values.unsafe_set(
          here + part,
          coarse_values.unsafe_get(above + part),
        )
      }
    }
  }
}

///|
// The first answer kept: the residual it left goes to `residual`, the answer
// itself to `first`, and what comes back is what the answer was asked and what
// it left, both against the answer
fn paint_keep_first(
  field : PaintField,
  level : PaintLevel,
  parts : Int32,
) -> (Float, Float) {
  paint_residual(field, level.value, level.ask, level.residual, parts)
  let cells = field.cells
  let mut asked = 0.0F
  let mut left = 0.0F
  for index in 0..<cells.length() {
    let here = cells.unsafe_get(index) * parts
    for part in 0..<parts {
      let answer = level.value.unsafe_get(here + part)
      asked = asked + level.ask.unsafe_get(here + part) * answer
      left = left + level.residual.unsafe_get(here + part) * answer
      level.first.unsafe_set(here + part, answer)
    }
  }
  (asked, left)
}

///|
// The second answer measured: what it was asked (the residual the first one
// left, still in `ask`) and what it left, which goes to `residual`; against
// the first answer, what each of the two left. One pass over the unknowns
fn paint_second(
  field : PaintField,
  level : PaintLevel,
  parts : Int32,
) -> (Float, Float, Float, Float) {
  paint_residual(field, level.value, level.ask, level.residual, parts)
  let cells = field.cells
  let mut asked = 0.0F
  let mut left = 0.0F
  let mut carried = 0.0F
  let mut crossed = 0.0F
  for index in 0..<cells.length() {
    let here = cells.unsafe_get(index) * parts
    for part in 0..<parts {
      let answer = level.value.unsafe_get(here + part)
      let ask = level.ask.unsafe_get(here + part)
      let left_over = level.residual.unsafe_get(here + part)
      let first = level.first.unsafe_get(here + part)
      asked = asked + ask * answer
      left = left + left_over * answer
      carried = carried + ask * first
      crossed = crossed + left_over * first
    }
  }
  (asked, left, carried, crossed)
}

///|
// value = a·first + b·second over the unknowns
fn paint_combine(
  field : PaintField,
  out : Array[Float],
  a : Float,
  first : Array[Float],
  b : Float,
  second : Array[Float],
  parts : Int32,
) -> Unit {
  let cells = field.cells
  for index in 0..<cells.length() {
    let here = cells.unsafe_get(index) * parts
    for part in 0..<parts {
      out.unsafe_set(
        here + part,
        a * first.unsafe_get(here + part) + b * second.unsafe_get(here + part),
      )
    }
  }
}

///|
// The matrix of a level of at most nine unknowns, factored in place with its
// rows pivoted: a cell's own weight on the diagonal, the negative of the face
// between two cells off it
fn paint_factor(level : PaintLevel) -> Unit {
  let field = level.field
  let weights = field.weights
  let count = field.cells.length()
  level.size = count
  let dense = level.factored
  for i in 0..<count {
    let at = field.cells[i]
    let x = at % field.row
    let y = at / field.row
    for j in 0..<count {
      let other = field.cells[j]
      let ox = other % field.row
      let oy = other / field.row
      dense[i * PAINT_DENSE + j] = if i == j {
        weights[at * PAINT_WEIGHTS + 4]
      } else if ox == x - 1 && oy == y {
        -weights[at * PAINT_WEIGHTS]
      } else if ox == x + 1 && oy == y {
        -weights[at * PAINT_WEIGHTS + 1]
      } else if ox == x && oy == y - 1 {
        -weights[at * PAINT_WEIGHTS + 2]
      } else if ox == x && oy == y + 1 {
        -weights[at * PAINT_WEIGHTS + 3]
      } else {
        0.0F
      }
    }
    level.order[i] = i
  }
  for step in 0..<count {
    // the row with the largest entry in this column, from this row down
    let mut best = step
    for i in (step + 1)..<count {
      if dense[i * PAINT_DENSE + step].abs() >
        dense[best * PAINT_DENSE + step].abs() {
        best = i
      }
    }
    if best != step {
      for j in 0..<count {
        let swap = dense[step * PAINT_DENSE + j]
        dense[step * PAINT_DENSE + j] = dense[best * PAINT_DENSE + j]
        dense[best * PAINT_DENSE + j] = swap
      }
      let swap = level.order[step]
      level.order[step] = level.order[best]
      level.order[best] = swap
    }
    let pivot = dense[step * PAINT_DENSE + step]
    if pivot == 0.0F {
      continue
    }
    for i in (step + 1)..<count {
      let factor = dense[i * PAINT_DENSE + step] / pivot
      dense[i * PAINT_DENSE + step] = factor
      if factor != 0.0F {
        for j in (step + 1)..<count {
          dense[i * PAINT_DENSE + j] = dense[i * PAINT_DENSE + j] -
            factor * dense[step * PAINT_DENSE + j]
        }
      }
    }
  }
}

///|
// The coarsest level, solved outright for what it is asked, part by part. A
// row of the factored matrix is one unknown, found through the pivot order; a
// row that pivoted to nothing leaves its cell at nothing
fn paint_substitute(
  level : PaintLevel,
  asked : Array[Float],
  parts : Int32,
) -> Unit {
  let count = level.size
  let dense = level.factored
  let room = level.room
  let cells = level.field.cells
  let order = level.order
  for part in 0..<parts {
    for i in 0..<count {
      room[i] = asked[cells.unsafe_get(order.unsafe_get(i)) * parts + part]
    }
    for i in 0..<count {
      let mut sum = room[i]
      for j in 0..<i {
        sum = sum - dense[i * PAINT_DENSE + j] * room[j]
      }
      room[i] = sum
    }
    let mut i = count - 1
    while i >= 0 {
      let mut sum = room[i]
      for j in (i + 1)..<count {
        sum = sum - dense[i * PAINT_DENSE + j] * room[j]
      }
      let pivot = dense[i * PAINT_DENSE + i]
      room[i] = if pivot == 0.0F { 0.0F } else { sum / pivot }
      i -= 1
    }
    for i in 0..<count {
      level.value[cells.unsafe_get(order.unsafe_get(i)) * parts + part] = room[i]
    }
  }
}

///|
// One cycle on a level, in place: a sweep, a correction from the level above,
// a sweep. The correction asks the level above twice — for what this level
// still wants, then for what the first answer left — and keeps the
// combination of the two answers that carries the least energy of the level
// above: on aggregates alone a plain cycle corrects too little (measured: the
// unweighed pair leaves twice the error after eight cycles), and this is what
// makes a cycle worth one. The coarsest grid is solved outright
fn paint_cycle(
  levels : Array[PaintLevel],
  level : Int32,
  parts : Int32,
) -> Unit {
  let here = levels[level]
  if level == levels.length() - 1 {
    paint_substitute(here, here.ask, parts)
    return
  }
  paint_sweeps(here.field, here.value, here.ask, parts)
  let above = levels[level + 1]
  // the level above is asked for what this level still wants; the first
  // answer starts from nothing
  above.ask.fill(0.0F)
  paint_restrict(here.field, here.value, here.ask, above.ask, parts)
  above.value.fill(0.0F)
  paint_cycle(levels, level + 1, parts)
  // what that answer was asked and what it left: the difference is the energy
  // it carries. The answer is kept, and the level above is asked for what it
  // left
  let (asked_first, left_first) = paint_keep_first(above.field, above, parts)
  Array::unsafe_blit(above.ask, 0, above.residual, 0, above.ask.length())
  above.value.fill(0.0F)
  paint_cycle(levels, level + 1, parts)
  // against the second answer: what it was asked and what it left; against
  // the first: what each left
  let (asked_second, left_second, carried, crossed) = paint_second(
    above.field,
    above,
    parts,
  )
  let own_first = asked_first - left_first
  let own_second = asked_second - left_second
  // the first answer against what the second left: what the level was asked
  // less what it left is what an answer carries
  let cross = carried - crossed
  // the least-energy combination a·first + b·second of the two answers solves
  // a two by two system; the second answer was asked for what the first left
  // and for the first answer itself
  let determinant = own_first * own_second - cross * cross
  if own_first > 0.0F &&
    own_second > 0.0F &&
    determinant > own_first * own_second * PAINT_K_FLOOR {
    let second_ask = asked_second + cross
    let a = (own_second * asked_first - cross * second_ask) / determinant
    let b = (own_first * second_ask - cross * asked_first) / determinant
    paint_combine(
      above.field,
      above.value,
      a,
      above.first,
      b,
      above.value,
      parts,
    )
  } else {
    paint_combine(
      above.field,
      above.value,
      1.0F,
      above.first,
      1.0F,
      above.value,
      parts,
    )
  }
  paint_prolong(here.field, here.value, above.value, parts, add=true)
  paint_sweeps(here.field, here.value, here.ask, parts)
}

///|
// A hierarchy of one level, solved outright: its unknowns stand at nothing, so
// what the pinned cells pull them by is its residual, and that is what it is
// asked. Nothing follows it — an exact solve has no cycles to take
fn paint_solve_single(level : PaintLevel, parts : Int32) -> Unit {
  paint_residual(level.field, level.value, level.ask, level.residual, parts)
  paint_substitute(level, level.residual, parts)
}

///|
// The fill is the fixed point of the edge-preserving diffusion: every unknown
// takes the weighted mean of its neighbours, the pinned cells hold. It is
// reached full-multigrid: the finest level's unknowns stand at nothing, so its
// residual is the pull of the pinned cells; upwards that is summed block by
// block, the coarsest grid is solved outright, and every level downwards
// starts from the one above it and settles by a cycle. Cycles follow on the
// finest level until no unknown would move more than the tolerance in one
// sweep, at most PAINT_CYCLES of them and none after the change stops falling;
// then `extra` half-sweeps
fn paint_solve(
  levels : Array[PaintLevel],
  parts : Int32,
  extra : Int32,
) -> Unit {
  let count = levels.length()
  if count == 1 {
    paint_solve_single(levels[0], parts)
    return
  }
  for level in 1..<count {
    levels[level].ask.fill(0.0F)
    paint_restrict(
      levels[level - 1].field,
      levels[level - 1].value,
      levels[level - 1].ask,
      levels[level].ask,
      parts,
    )
    levels[level].value.fill(0.0F)
  }
  paint_cycle(levels, count - 1, parts)
  for step in 1..<count {
    let level = count - 1 - step
    paint_prolong(
      levels[level].field,
      levels[level].value,
      levels[level + 1].value,
      parts,
      add=false,
    )
    paint_cycle(levels, level, parts)
  }
  let fine = levels[0]
  let mut cycles = 0
  let mut previous = 1.0e30F
  let mut stuck = 0
  while cycles < PAINT_CYCLES {
    let change = paint_change(
      fine.field,
      fine.value,
      fine.ask,
      fine.residual,
      parts,
    )
    if change <= PAINT_TOLERANCE {
      break
    }
    // a change that no longer falls by a twentieth is going nowhere: what is
    // left is not the cycles' to take
    if change > previous * 0.95F {
      stuck += 1
      if stuck == 2 {
        break
      }
    } else {
      stuck = 0
    }
    previous = change
    paint_cycle(levels, 0, parts)
    cycles += 1
  }
  for half in 0..<extra {
    if half % 2 == 0 {
      paint_sweep(fine.field, 0, fine.field.reds, fine.value, fine.ask, parts)
    } else {
      paint_sweep(
        fine.field,
        fine.field.reds,
        fine.field.cells.length(),
        fine.value,
        fine.ask,
        parts,
      )
    }
  }
}

///|
// The weights of the faces of a grid laid out with a border: a face between
// two texels of the layout weighs by the guide, and closes when their normals
// meet at more than the seam angle; a face that leaves the layout is closed,
// so a colour stays on the surface
fn paint_faces(
  n : Int32,
  inside : Array[Bool],
  guide : Array[Float],
  norms : Array[Float],
  rate : Float,
  edge : Float,
  seam : Float,
) -> (Array[Float], Array[Float]) {
  let row = n + 2
  let east = Array::make(row * row, 0.0F)
  let south = Array::make(row * row, 0.0F)
  let turn = @math.PI / 180.0
  let limit = Float::from_double(@fixed.dcos(seam.to_double() * turn))
  for y in 0..<n {
    for x in 0..<n {
      let at = y * n + x
      if !inside.unsafe_get(at) {
        continue
      }
      let here = (y + 1) * row + (x + 1)
      if x + 1 < n && inside.unsafe_get(at + 1) {
        let cosine = paint_guide_cosine(guide, norms, at, at + 1)
        if cosine >= limit {
          east[here] = paint_face_weight(guide, at, at + 1, cosine, rate, edge)
        }
      }
      if y + 1 < n && inside.unsafe_get(at + n) {
        let cosine = paint_guide_cosine(guide, norms, at, at + n)
        if cosine >= limit {
          south[here] = paint_face_weight(guide, at, at + n, cosine, rate, edge)
        }
      }
    }
  }
  (east, south)
}

///|
// The connected blocks of a layout under its open faces, as a number per
// cell of the padded grid (-1 on the border): the charts. What a chart is
// asked by its seeds decides whether it takes the hard solve
fn paint_charts(
  n : Int32,
  inside : Array[Bool],
  east : Array[Float],
  south : Array[Float],
) -> (Array[Int32], Array[Bool], Int32) {
  let row = n + 2
  let cells = row * row
  // -1 is no cell of the layout, -2 one no chart has taken yet
  let chart = Array::make(cells, -1)
  let stack = Array::make(cells, 0)
  let mut texel = 0
  for y in 0..<n {
    for x in 0..<n {
      if inside.unsafe_get(texel) {
        chart[(y + 1) * row + x + 1] = -2
      }
      texel += 1
    }
  }
  let mut count = 0
  for start in 0..<cells {
    if chart.unsafe_get(start) != -2 {
      continue
    }
    let mut top = 0
    stack[0] = start
    top += 1
    chart[start] = count
    while top > 0 {
      top -= 1
      let here = stack.unsafe_get(top)
      for side in 0..<4 {
        let (to, face) = if side == 0 {
          (here - 1, east.unsafe_get(here - 1))
        } else if side == 1 {
          (here + 1, east.unsafe_get(here))
        } else if side == 2 {
          (here - row, south.unsafe_get(here - row))
        } else {
          (here + row, south.unsafe_get(here))
        }
        if face > 0.0F && chart.unsafe_get(to) == -2 {
          chart[to] = count
          stack[top] = to
          top += 1
        }
      }
    }
    count += 1
  }
  (chart, Array::make(count, false), count)
}

///|
// The problem of one chart on a grid of its own: the bounding box of its
// cells, with the layout's faces and its pinned cells' values where they fall
// inside the box. `channels` holds one array per part, `out` one array of
// `parts` floats per texel of the whole square
fn paint_chart_solve(
  n : Int32,
  chart : Int32,
  charts : Array[Int32],
  pinned : Array[Bool],
  east : Array[Float],
  south : Array[Float],
  channels : Array[Array[Float]],
  parts : Int32,
  extra : Int32,
  out : Array[Float],
) -> Unit {
  let mut low_x = n
  let mut low_y = n
  let mut high_x = -1
  let mut high_y = -1
  let mut row = n + 2
  let mut at = 0
  for y in 0..<n {
    for x in 0..<n {
      at = (y + 1) * row + x + 1
      if charts.unsafe_get(at) != chart {
        continue
      }
      if x < low_x {
        low_x = x
      }
      if x > high_x {
        high_x = x
      }
      if y < low_y {
        low_y = y
      }
      if y > high_y {
        high_y = y
      }
    }
  }
  let width = high_x - low_x + 1
  let height = high_y - low_y + 1
  row = width + 2
  let cells = row * (height + 2)
  let mask = Array::make(cells, false)
  let box_east = Array::make(cells, 0.0F)
  let box_south = Array::make(cells, 0.0F)
  let value = Array::make(cells * parts, 0.0F)
  for y in 0..<height {
    for x in 0..<width {
      let at = (low_y + y) * n + low_x + x
      let chart_at = (low_y + y + 1) * (n + 2) + low_x + x + 1
      let here = (y + 1) * row + (x + 1)
      if charts.unsafe_get(chart_at) != chart {
        continue
      }
      if pinned.unsafe_get(at) {
        // the pinned cells are not unknowns: they hold, and their faces feed
        for part in 0..<parts {
          value[here * parts + part] = channels.unsafe_get(part).unsafe_get(at)
        }
      } else {
        mask[here] = true
      }
      if x + 1 < width {
        box_east[here] = east[(low_y + y + 1) * (n + 2) + (low_x + x) + 1]
      }
      if y + 1 < height {
        box_south[here] = south[(low_y + y + 1) * (n + 2) + (low_x + x) + 1]
      }
    }
  }
  let levels = paint_levels(
    paint_field_make(
      width,
      height,
      mask,
      box_east,
      box_south,
      Array::make(cells, 0.0F),
    ),
    parts,
  )
  levels[0].value = value
  paint_solve(levels, parts, extra)
  for y in 0..<height {
    for x in 0..<width {
      let at = (low_y + y) * n + low_x + x
      let here = (y + 1) * row + (x + 1)
      if mask.unsafe_get(here) {
        for part in 0..<parts {
          out[at * parts + part] = levels[0].value[here * parts + part]
        }
      }
    }
  }
}

///|
// The fill over the whole square with no seam closed and no border honoured,
// the way every fill ran before there were charts: what a chart without a
// seed of its own takes. `out` holds `parts` floats per texel
fn paint_soft_solve(
  n : Int32,
  guide : Array[Float],
  norms : Array[Float],
  pinned : Array[Bool],
  channels : Array[Array[Float]],
  parts : Int32,
  rate : Float,
  edge : Float,
  extra : Int32,
) -> Array[Float] {
  let inside = Array::make(n * n, true)
  let (east, south) = paint_faces(n, inside, guide, norms, rate, edge, 180.0F)
  let row = n + 2
  let cells = row * row
  let mask = Array::make(cells, false)
  let value = Array::make(cells * parts, 0.0F)
  for at in 0..<(n * n) {
    let here = (at / n + 1) * row + (at % n + 1)
    if pinned.unsafe_get(at) {
      for part in 0..<parts {
        value[here * parts + part] = channels.unsafe_get(part).unsafe_get(at)
      }
    } else {
      mask[here] = true
    }
  }
  let levels = paint_levels(
    paint_field_make(n, n, mask, east, south, Array::make(cells, 0.0F)),
    parts,
  )
  levels[0].value = value
  paint_solve(levels, parts, extra)
  let out = Array::make(n * n * parts, 0.0F)
  for at in 0..<(n * n) {
    let here = (at / n + 1) * row + (at % n + 1)
    for part in 0..<parts {
      out[at * parts + part] = levels[0].value[here * parts + part]
    }
  }
  out
}

///|
fn paint_seed_value(seed : PaintSeed, channel : Int32) -> Float {
  if channel == PAINT_ROUGHNESS {
    seed.roughness
  } else if channel == PAINT_HEIGHT {
    seed.height
  } else {
    0.0F
  }
}

///|
fn paint_seed_channel(
  seed : PaintSeed,
  channel : Int32,
  part : Int32,
  colour_space : Int32,
) -> Float {
  if channel == PAINT_COLOR {
    let shift = (2 - part) * 8
    let value = Float::from_int((seed.color >> shift) & 0xFF) / 255.0F
    if colour_space == 1 {
      colour_to_linear(value, 1)
    } else {
      value
    }
  } else {
    paint_seed_value(seed, channel)
  }
}

///|
fn paint_byte(value : Float) -> Byte {
  (value.clamp(min=0.0F, max=1.0F) * 255.0F + 0.5F).to_int().to_byte()
}

///|
// a colour channel's value on its way out: the linear light it was filled in
// is encoded again under the space its seeds came in
fn paint_colour_byte(value : Float, colour_space : Int32) -> Byte {
  let clamped = value.clamp(min=0.0F, max=1.0F)
  if colour_space == 1 {
    (colour_to_encoded(clamped, 1) * 255.0F + 0.5F).to_int().to_byte()
  } else {
    (clamped * 255.0F + 0.5F).to_int().to_byte()
  }
}

///|
pub fn paint_validate(
  mesh_id : Int32,
  resolution : Int32,
  iterations : Int32,
  diffusivity : Float,
  edge : Float,
  channel : Int32,
  seam : Float,
  seed_count : Int32,
  baked : Bool,
) -> Int32 {
  if mesh_id < 1 ||
    resolution < 16 ||
    resolution > MAX_PAINT_RESOLUTION ||
    (resolution & (resolution - 1)) != 0 ||
    iterations < 0 ||
    iterations > 64 ||
    diffusivity < 0.0F ||
    diffusivity > 1.0F ||
    edge < 0.03125F ||
    edge > 4.0F ||
    channel < PAINT_COLOR ||
    channel > PAINT_THICKNESS ||
    seam < 1.0F ||
    seam > 180.0F ||
    seed_count < 0 ||
    seed_count > MAX_PAINT_SEEDS {
    return ERR_INVALID_VALUE
  }
  if channel >= PAINT_AO {
    if !baked || seed_count != 0 {
      return ERR_INVALID_VALUE
    }
  } else if seed_count == 0 {
    return ERR_INVALID_VALUE
  }
  ERR_NONE
}

///|
// A texture over a mesh's parameter domain. The mesh's baked fields and its
// normals are rasterised per texel as a guide (the structure tensor of the
// normals and one scalar). A colour, roughness or height is filled from its
// seeds as the fixed point of an edge-preserving diffusion: the layout falls
// into charts, cut where neighbouring texels' normals meet at more than the
// seam angle and closed at the layout's border; a chart with a seed takes the
// solve on its own faces, a chart without one takes what the seam-less fill
// brings to it; what the layout does not cover is extended outward afterwards.
// Occlusion, curvature and thickness map the baked field itself in grey
pub fn paint_surface(
  mesh : Mesh,
  bake : MeshBake?,
  spec : PaintSpec,
) -> Result[FixedArray[Byte], Int32] {
  let resolution = spec.resolution
  let code = paint_validate(
    mesh.id,
    resolution,
    spec.iterations,
    spec.diffusivity,
    spec.edge,
    spec.channel,
    spec.seam_angle,
    spec.seeds.length(),
    bake is Some(_),
  )
  if code != ERR_NONE {
    return Err(code)
  }
  let total = resolution * resolution
  let guide = Array::make(total * PAINT_GUIDE, 0.0F)
  let weight = Array::make(total, 0.0F)
  let parts = if spec.channel == PAINT_COLOR { 3 } else { 1 }
  let channels : Array[Array[Float]] = Array::makei(parts, fn(
    _ : Int32,
  ) -> Array[Float] {
    Array::make(total, 0.0F)
  })
  if spec.channel >= PAINT_AO {
    paint_rasterize(
      mesh,
      bake,
      spec.channel,
      resolution,
      channels.unsafe_get(0),
      guide,
      weight,
    )
  } else {
    // the values come from the seeds; the guide still follows the surface
    let scratch = Array::make(total, 0.0F)
    paint_rasterize(mesh, bake, PAINT_AO, resolution, scratch, guide, weight)
  }
  let known = Array::make(total, false)
  for at in 0..<total {
    known[at] = weight.unsafe_get(at) > 0.0F
  }
  let pinned = Array::make(total, false)
  for seed in spec.seeds {
    let x = (seed.u * Float::from_int(resolution)).floor().to_int()
    let y = (seed.v * Float::from_int(resolution)).floor().to_int()
    if x < 0 || x >= resolution || y < 0 || y >= resolution {
      return Err(ERR_INVALID_VALUE)
    }
    let texel = y * resolution + x
    for part in 0..<parts {
      channels
      .unsafe_get(part)
      .unsafe_set(
        texel,
        paint_seed_channel(seed, spec.channel, part, spec.colour_space),
      )
    }
    known[texel] = true
    pinned[texel] = true
  }
  if spec.channel >= PAINT_AO {
    // a baked field is a value on the surface: its seams extend outward,
    // nothing diffuses
    paint_dilate(channels.unsafe_get(0), 1, known, resolution)
  } else {
    // the guide reaches every texel, so the seam-less fill has a guide to
    // read where the layout is not
    paint_dilate(guide, PAINT_GUIDE, known, resolution)
    // the covered texels again, now that `known` has grown to hold the seeds
    let inside = Array::make(total, false)
    for at in 0..<total {
      inside[at] = weight.unsafe_get(at) > 0.0F
    }
    let norms = paint_tensor_norms(guide)
    let rate = spec.diffusivity * 0.25F
    let extra = spec.iterations
    let (east, south) = paint_faces(
      resolution,
      inside,
      guide,
      norms,
      rate,
      spec.edge,
      spec.seam_angle,
    )
    let (charts, seeded, chart_count) = paint_charts(
      resolution, inside, east, south,
    )
    let mut at = 0
    for y in 0..<resolution {
      for x in 0..<resolution {
        // a seed off the layout is in no chart: it stays a pinned source for
        // the seam-less fill and marks nothing
        if pinned.unsafe_get(at) && inside.unsafe_get(at) {
          seeded.unsafe_set(
            charts.unsafe_get((y + 1) * (resolution + 2) + x + 1),
            true,
          )
        }
        at += 1
      }
    }
    let mut every_chart_has_a_seed = true
    for chart in 0..<chart_count {
      if !seeded.unsafe_get(chart) {
        every_chart_has_a_seed = false
      }
    }
    // a chart without a seed of its own takes what the seam-less fill brings
    let soft = if every_chart_has_a_seed {
      Array::make(0, 0.0F)
    } else {
      paint_soft_solve(
        resolution,
        guide,
        norms,
        pinned,
        channels,
        parts,
        rate,
        spec.edge,
        extra,
      )
    }
    let solved = Array::make(total * parts, 0.0F)
    for chart in 0..<chart_count {
      if seeded.unsafe_get(chart) {
        paint_chart_solve(
          resolution, chart, charts, pinned, east, south, channels, parts, extra,
          solved,
        )
      }
    }
    // the charts are numbered on the padded grid, the values live per texel
    let mut at = 0
    for y in 0..<resolution {
      let mut chart_at = (y + 1) * (resolution + 2) + 1
      for _ in 0..<resolution {
        let chart = charts.unsafe_get(chart_at)
        if inside.unsafe_get(at) && !pinned.unsafe_get(at) {
          for part in 0..<parts {
            channels
            .unsafe_get(part)
            .unsafe_set(
              at,
              if seeded.unsafe_get(chart) {
                solved.unsafe_get(at * parts + part)
              } else {
                soft.unsafe_get(at * parts + part)
              },
            )
          }
        }
        at += 1
        chart_at += 1
      }
    }
    // what the layout does not cover takes the nearest covered values, one
    // ring per step, so filtering at an island's edge reads something of it
    for part in 0..<parts {
      let cover = Array::make(total, false)
      for at in 0..<total {
        cover[at] = inside.unsafe_get(at)
      }
      paint_dilate(channels.unsafe_get(part), 1, cover, resolution)
    }
  }
  // every texel is opaque; the dilated seams keep the colour of the layout
  let pixels = FixedArray::make(total * 4, b'\xff')
  let red = channels.unsafe_get(0)
  if parts == 3 {
    let green = channels.unsafe_get(1)
    let blue = channels.unsafe_get(2)
    for texel in 0..<total {
      let base = texel * 4
      pixels.unsafe_set(
        base,
        paint_colour_byte(red.unsafe_get(texel), spec.colour_space),
      )
      pixels.unsafe_set(
        base + 1,
        paint_colour_byte(green.unsafe_get(texel), spec.colour_space),
      )
      pixels.unsafe_set(
        base + 2,
        paint_colour_byte(blue.unsafe_get(texel), spec.colour_space),
      )
    }
  } else {
    for texel in 0..<total {
      let base = texel * 4
      let grey = paint_byte(red.unsafe_get(texel))
      pixels.unsafe_set(base, grey)
      pixels.unsafe_set(base + 1, grey)
      pixels.unsafe_set(base + 2, grey)
    }
  }
  Ok(pixels)
}
