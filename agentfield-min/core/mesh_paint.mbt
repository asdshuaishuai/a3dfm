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
  seeds : FixedArray[PaintSeed]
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
// The surface's values in texture space: every texel centre inside a
// triangle's uv takes the barycentric interpolation of the triangle's
// vertices. Overlapping layouts average, and a texel no triangle covers keeps
// a weight of zero.
// The guide is four floats per texel: the surface normal and a scalar
// (curvature plus missing occlusion). Diffusion slows where either changes.
const PAINT_GUIDE : Int32 = 4

///|
fn paint_guide_pair_difference(
  a_guide : FixedArray[Float],
  a : Int32,
  b_guide : FixedArray[Float],
  b : Int32,
) -> Float {
  let dx = a_guide[a * PAINT_GUIDE] - b_guide[b * PAINT_GUIDE]
  let dy = a_guide[a * PAINT_GUIDE + 1] - b_guide[b * PAINT_GUIDE + 1]
  let dz = a_guide[a * PAINT_GUIDE + 2] - b_guide[b * PAINT_GUIDE + 2]
  0.5F * (dx * dx + dy * dy + dz * dz).sqrt() +
  (a_guide[a * PAINT_GUIDE + 3] - b_guide[b * PAINT_GUIDE + 3]).abs()
}

///|
fn paint_guide_difference(
  guide : FixedArray[Float],
  a : Int32,
  b : Int32,
) -> Float {
  paint_guide_pair_difference(guide, a, guide, b)
}

///|
fn paint_rasterize(
  mesh : Mesh,
  bake : MeshBake?,
  channel : Int32,
  resolution : Int32,
  value : FixedArray[Float],
  guide : FixedArray[Float],
  weight : FixedArray[Float],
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
        value[texel] = value[texel] + wa * va + wb * vb + wc * vc
        for axis in 0..<3 {
          guide[texel * PAINT_GUIDE + axis] = guide[texel * PAINT_GUIDE + axis] +
            wa * bake_vertex(mesh, a, 3 + axis) +
            wb * bake_vertex(mesh, b, 3 + axis) +
            wc * bake_vertex(mesh, c, 3 + axis)
        }
        guide[texel * PAINT_GUIDE + 3] = guide[texel * PAINT_GUIDE + 3] +
          wa * ga +
          wb * gb +
          wc * gc
        weight[texel] = weight[texel] + 1.0F
      }
    }
  }
  for texel in 0..<(resolution * resolution) {
    if weight[texel] > 0.0F {
      value[texel] = value[texel] / weight[texel]
      for axis in 0..<PAINT_GUIDE {
        guide[texel * PAINT_GUIDE + axis] = guide[texel * PAINT_GUIDE + axis] /
          weight[texel]
      }
    } else {
      value[texel] = 0.0F
      for axis in 0..<PAINT_GUIDE {
        guide[texel * PAINT_GUIDE + axis] = 0.0F
      }
    }
  }
}

///|
// One step of edge-preserving diffusion on a square texture, written into
// `next`: a texel moves towards each neighbour in proportion to the shared
// face weight, which falls off with the difference of the guide across that
// face, so a geometric edge in the guide slows the spreading. Pinned texels
// hold.
fn paint_diffuse(
  value : FixedArray[Float],
  next : FixedArray[Float],
  guide : FixedArray[Float],
  pinned : FixedArray[Bool],
  resolution : Int32,
  rate : Float,
  edge : Float,
) -> Unit {
  let n = resolution
  for y in 0..<n {
    for x in 0..<n {
      let texel = y * n + x
      let here = value[texel]
      if pinned[texel] {
        next[texel] = here
        continue
      }
      let mut sum = 0.0F
      if x > 0 {
        sum += (value[texel - 1] - here) *
          scatter_edge_rate(
            rate,
            paint_guide_difference(guide, texel - 1, texel),
            edge,
          )
      }
      if x < n - 1 {
        sum += (value[texel + 1] - here) *
          scatter_edge_rate(
            rate,
            paint_guide_difference(guide, texel + 1, texel),
            edge,
          )
      }
      if y > 0 {
        sum += (value[texel - n] - here) *
          scatter_edge_rate(
            rate,
            paint_guide_difference(guide, texel - n, texel),
            edge,
          )
      }
      if y < n - 1 {
        sum += (value[texel + n] - here) *
          scatter_edge_rate(
            rate,
            paint_guide_difference(guide, texel + n, texel),
            edge,
          )
      }
      next[texel] = here + sum
    }
  }
}

///|
// One level down: every 2×2 block of the fine grid is one texel of the
// coarse grid (levels are half as wide), the mean of its values; a block with
// a pinned texel is pinned to the mean of those.
fn paint_downsample(
  value : FixedArray[Float],
  stride : Int32,
  pinned : FixedArray[Bool],
  fine : Int32,
  coarse_value : FixedArray[Float],
  coarse_pinned : FixedArray[Bool],
) -> Unit {
  let coarse = fine / 2
  for y in 0..<coarse {
    for x in 0..<coarse {
      let mut sum = 0.0F
      let mut count = 0
      let mut held_sum = 0.0F
      let mut held = 0
      for part in 0..<stride {
        sum = 0.0F
        count = 0
        for dy in 0..<2 {
          for dx in 0..<2 {
            let texel = (y * 2 + dy) * fine + x * 2 + dx
            sum += value[texel * stride + part]
            count += 1
          }
        }
        coarse_value[(y * coarse + x) * stride + part] = sum /
          Float::from_int(count)
      }
      for dy in 0..<2 {
        for dx in 0..<2 {
          let texel = (y * 2 + dy) * fine + x * 2 + dx
          if pinned[texel] {
            held_sum += value[texel * stride]
            held += 1
          }
        }
      }
      let target = y * coarse + x
      if held > 0 {
        coarse_value[target * stride] = held_sum / Float::from_int(held)
        coarse_pinned[target] = true
      } else {
        coarse_pinned[target] = false
      }
    }
  }
}

///|
fn paint_downsample_guide(
  fine_guide : FixedArray[Float],
  fine : Int32,
  coarse_guide : FixedArray[Float],
) -> Unit {
  let coarse = fine / 2
  for y in 0..<coarse {
    for x in 0..<coarse {
      let target = (y * coarse + x) * PAINT_GUIDE
      let mut nx = 0.0F
      let mut ny = 0.0F
      let mut nz = 0.0F
      let mut scalar = 0.0F
      for dy in 0..<2 {
        for dx in 0..<2 {
          let base = ((y * 2 + dy) * fine + x * 2 + dx) * PAINT_GUIDE
          nx += fine_guide[base]
          ny += fine_guide[base + 1]
          nz += fine_guide[base + 2]
          scalar += fine_guide[base + 3]
        }
      }
      let length = (nx * nx + ny * ny + nz * nz).sqrt()
      if length > 0.000001F {
        coarse_guide[target] = nx / length
        coarse_guide[target + 1] = ny / length
        coarse_guide[target + 2] = nz / length
      } else {
        coarse_guide[target] = 0.0F
        coarse_guide[target + 1] = 0.0F
        coarse_guide[target + 2] = 0.0F
      }
      coarse_guide[target + 3] = scalar * 0.25F
    }
  }
}

///|
fn paint_upsample_bilateral(
  coarse_value : FixedArray[Float],
  coarse_guide : FixedArray[Float],
  coarse : Int32,
  fine_guide : FixedArray[Float],
  value : FixedArray[Float],
  pinned : FixedArray[Bool],
  fine : Int32,
  edge : Float,
) -> Unit {
  let limit = if edge > 0.0001F { edge } else { 0.0001F }
  for y in 0..<fine {
    for x in 0..<fine {
      let texel = y * fine + x
      if pinned[texel] {
        continue
      }
      let fx = (Float::from_int(x) + 0.5F) / 2.0F - 0.5F
      let fy = (Float::from_int(y) + 0.5F) / 2.0F - 0.5F
      let x0 = fx.floor().to_int()
      let y0 = fy.floor().to_int()
      let cx = x0.clamp(min=0, max=coarse - 1)
      let cy = y0.clamp(min=0, max=coarse - 1)
      let x1 = (x0 + 1).clamp(min=0, max=coarse - 1)
      let y1 = (y0 + 1).clamp(min=0, max=coarse - 1)
      let tx = fx - Float::from_int(x0)
      let ty = fy - Float::from_int(y0)
      let c00 = cy * coarse + cx
      let c10 = cy * coarse + x1
      let c01 = y1 * coarse + cx
      let c11 = y1 * coarse + x1
      let d00 = paint_guide_pair_difference(
          fine_guide, texel, coarse_guide, c00,
        ) /
        limit
      let d10 = paint_guide_pair_difference(
          fine_guide, texel, coarse_guide, c10,
        ) /
        limit
      let d01 = paint_guide_pair_difference(
          fine_guide, texel, coarse_guide, c01,
        ) /
        limit
      let d11 = paint_guide_pair_difference(
          fine_guide, texel, coarse_guide, c11,
        ) /
        limit
      let w00 = (1.0F - tx) * (1.0F - ty) / (1.0F + d00 * d00)
      let w10 = tx * (1.0F - ty) / (1.0F + d10 * d10)
      let w01 = (1.0F - tx) * ty / (1.0F + d01 * d01)
      let w11 = tx * ty / (1.0F + d11 * d11)
      let total = w00 + w10 + w01 + w11
      if total > 0.0F {
        value[texel] = (
            coarse_value[c00] * w00 +
            coarse_value[c10] * w10 +
            coarse_value[c01] * w01 +
            coarse_value[c11] * w11
          ) /
          total
      } else {
        let top = coarse_value[c00] * (1.0F - tx) + coarse_value[c10] * tx
        let bottom = coarse_value[c01] * (1.0F - tx) + coarse_value[c11] * tx
        value[texel] = top * (1.0F - ty) + bottom * ty
      }
    }
  }
}

///|
// The guide holds four floats per texel; outside the layout it is the mean
// of the neighbours that hold one, one ring per pass.
fn paint_dilate(
  guide : FixedArray[Float],
  known : FixedArray[Bool],
  resolution : Int32,
) -> Unit {
  let n = resolution
  let mut remaining = 0
  for texel in 0..<(n * n) {
    if !known[texel] {
      remaining += 1
    }
  }
  let ring : FixedArray[Int32] = FixedArray::make(remaining.max(1), 0)
  while remaining > 0 {
    let mut filled = 0
    for y in 0..<n {
      for x in 0..<n {
        let texel = y * n + x
        if known[texel] {
          continue
        }
        let mut sum = 0.0F
        let mut count = 0
        let mut none = true
        for axis in 0..<PAINT_GUIDE {
          sum = 0.0F
          count = 0
          if x > 0 && known[texel - 1] {
            sum += guide[(texel - 1) * PAINT_GUIDE + axis]
            count += 1
          }
          if x < n - 1 && known[texel + 1] {
            sum += guide[(texel + 1) * PAINT_GUIDE + axis]
            count += 1
          }
          if y > 0 && known[texel - n] {
            sum += guide[(texel - n) * PAINT_GUIDE + axis]
            count += 1
          }
          if y < n - 1 && known[texel + n] {
            sum += guide[(texel + n) * PAINT_GUIDE + axis]
            count += 1
          }
          if count == 0 {
            none = false
          }
          guide[texel * PAINT_GUIDE + axis] = sum /
            Float::from_int(count.max(1))
        }
        if none {
          ring[filled] = texel
          filled += 1
        }
      }
    }
    if filled == 0 {
      return
    }
    for index in 0..<filled {
      known[ring[index]] = true
    }
    remaining -= filled
  }
}

///|
fn paint_dilate_values(
  value : FixedArray[Float],
  known : FixedArray[Bool],
  resolution : Int32,
) -> Unit {
  let n = resolution
  let mut remaining = 0
  for texel in 0..<(n * n) {
    if !known[texel] {
      remaining += 1
    }
  }
  let ring : FixedArray[Int32] = FixedArray::make(remaining.max(1), 0)
  while remaining > 0 {
    let mut filled = 0
    for y in 0..<n {
      for x in 0..<n {
        let texel = y * n + x
        if known[texel] {
          continue
        }
        let mut sum = 0.0F
        let mut count = 0
        if x > 0 && known[texel - 1] {
          sum += value[texel - 1]
          count += 1
        }
        if x < n - 1 && known[texel + 1] {
          sum += value[texel + 1]
          count += 1
        }
        if y > 0 && known[texel - n] {
          sum += value[texel - n]
          count += 1
        }
        if y < n - 1 && known[texel + n] {
          sum += value[texel + n]
          count += 1
        }
        if count == 0 {
          continue
        }
        ring[filled] = texel
        filled += 1
        value[texel] = sum / Float::from_int(count)
      }
    }
    if filled == 0 {
      return
    }
    for index in 0..<filled {
      known[ring[index]] = true
    }
    remaining -= filled
  }
}

///|
// The fill runs coarse to fine: a step of explicit diffusion travels half a
// texel, so a fine grid alone never covers a domain from a few seeds in any
// reasonable number of steps. Every level is half as wide as the one above
// it, and each level's result is the next finer level's starting point. The
// coarse levels are run to convergence (their grids are tiny) and the fine
// levels run `iterations` steps each, which only has to settle the detail.
fn paint_fill(
  levels : Int32,
  iterations : Int32,
  rate : Float,
  edge : Float,
  guides : FixedArray[FixedArray[Float]],
  values : FixedArray[FixedArray[FixedArray[Float]]],
  pinned : FixedArray[FixedArray[Bool]],
  sizes : FixedArray[Int32],
) -> Unit {
  for level in 0..<(levels - 1) {
    let fine = sizes[level]
    for part in 0..<values.length() {
      paint_downsample(
        values[part][level],
        1,
        pinned[level],
        fine,
        values[part][level + 1],
        pinned[level + 1],
      )
    }
    paint_downsample_guide(guides[level], fine, guides[level + 1])
  }
  let coarsest = sizes[levels - 1]
  let scratch : FixedArray[FixedArray[Float]] = FixedArray::makei(
    values.length(),
    fn(_ : Int32) -> FixedArray[Float] {
      FixedArray::make(coarsest * coarsest, 0.0F)
    },
  )
  for step in 0..<levels {
    let level = levels - 1 - step
    let n = sizes[level]
    let level_edge = edge
    if level < levels - 1 {
      for part in 0..<values.length() {
        paint_upsample_bilateral(
          values[part][level + 1],
          guides[level + 1],
          sizes[level + 1],
          guides[level],
          values[part][level],
          pinned[level],
          n,
          level_edge,
        )
      }
    }
    let steps = if level < levels - 4 {
      iterations
    } else {
      let schedule = 1024 >> (2 * (levels - 1 - level))
      if schedule > iterations {
        schedule
      } else {
        iterations
      }
    }
    for part in 0..<values.length() {
      let mut current = values[part][level]
      let mut next = if level == levels - 1 {
        scratch[part]
      } else {
        FixedArray::make(n * n, 0.0F)
      }
      for _ in 0..<steps {
        paint_diffuse(
          current,
          next,
          guides[level],
          pinned[level],
          n,
          rate,
          level_edge,
        )
        let swap = current
        current = next
        next = swap
      }
      values[part][level] = current
    }
  }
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
fn paint_seed_channel(seed : PaintSeed, channel : Int32, part : Int32) -> Float {
  if channel == PAINT_COLOR {
    let shift = (2 - part) * 8
    Float::from_int((seed.color >> shift) & 0xFF) / 255.0F
  } else {
    paint_seed_value(seed, channel)
  }
}

///|
fn paint_byte(value : Float) -> Byte {
  (value.clamp(min=0.0F, max=1.0F) * 255.0F + 0.5F).to_int().to_byte()
}

///|
pub fn paint_validate(
  mesh_id : Int32,
  resolution : Int32,
  iterations : Int32,
  diffusivity : Float,
  edge : Float,
  channel : Int32,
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
// normals are rasterised per texel as the guide. A colour, roughness or
// height is filled from its seeds: `iterations` steps of edge-preserving
// diffusion at every level of a coarse-to-fine pyramid, the seeds holding, the
// guide slowing the spread across geometric edges. Occlusion, curvature and
// thickness map the baked field itself in grey, the seams extended outward.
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
    spec.seeds.length(),
    bake is Some(_),
  )
  if code != ERR_NONE {
    return Err(code)
  }
  let total = resolution * resolution
  let guide = FixedArray::make(total * PAINT_GUIDE, 0.0F)
  let weight = FixedArray::make(total, 0.0F)
  let parts = if spec.channel == PAINT_COLOR { 3 } else { 1 }
  let channels : FixedArray[FixedArray[Float]] = FixedArray::makei(parts, fn(
    _ : Int32,
  ) -> FixedArray[Float] {
    FixedArray::make(total, 0.0F)
  })
  if spec.channel >= PAINT_AO {
    paint_rasterize(
      mesh,
      bake,
      spec.channel,
      resolution,
      channels[0],
      guide,
      weight,
    )
  } else {
    // the values come from the seeds; the guide still follows the surface
    let scratch = FixedArray::make(total, 0.0F)
    paint_rasterize(mesh, bake, PAINT_AO, resolution, scratch, guide, weight)
  }
  let known : FixedArray[Bool] = FixedArray::makei(total, fn(
    index : Int32,
  ) -> Bool {
    weight[index] > 0.0F
  })
  let pinned : FixedArray[Bool] = FixedArray::make(total, false)
  for seed in spec.seeds {
    let x = (seed.u * Float::from_int(resolution)).floor().to_int()
    let y = (seed.v * Float::from_int(resolution)).floor().to_int()
    if x < 0 || x >= resolution || y < 0 || y >= resolution {
      return Err(ERR_INVALID_VALUE)
    }
    let texel = y * resolution + x
    for part in 0..<parts {
      channels[part][texel] = paint_seed_channel(seed, spec.channel, part)
    }
    known[texel] = true
    pinned[texel] = true
  }
  if spec.channel >= PAINT_AO {
    // a baked field is a value on the surface: its seams extend outward, nothing diffuses
    paint_dilate_values(channels[0], known, resolution)
  } else {
    paint_dilate(guide, known, resolution)
    // the pyramid: every level half as wide, down to an 8 by 8 grid
    let mut levels = 1
    let mut size = resolution
    while size >= 16 {
      levels += 1
      size = size / 2
    }
    let sizes = FixedArray::makei(levels, fn(level : Int32) -> Int32 {
      resolution >> level
    })
    let guides : FixedArray[FixedArray[Float]] = FixedArray::makei(levels, fn(
      level : Int32,
    ) -> FixedArray[Float] {
      if level == 0 {
        guide
      } else {
        FixedArray::make(sizes[level] * sizes[level] * PAINT_GUIDE, 0.0F)
      }
    })
    let values : FixedArray[FixedArray[FixedArray[Float]]] = FixedArray::makei(
      parts,
      fn(part : Int32) -> FixedArray[FixedArray[Float]] {
        FixedArray::makei(levels, fn(level : Int32) -> FixedArray[Float] {
          if level == 0 {
            channels[part]
          } else {
            FixedArray::make(sizes[level] * sizes[level], 0.0F)
          }
        })
      },
    )
    let pins : FixedArray[FixedArray[Bool]] = FixedArray::makei(levels, fn(
      level : Int32,
    ) -> FixedArray[Bool] {
      if level == 0 {
        pinned
      } else {
        FixedArray::make(sizes[level] * sizes[level], false)
      }
    })
    paint_fill(
      levels,
      spec.iterations,
      spec.diffusivity / 4.0F,
      spec.edge,
      guides,
      values,
      pins,
      sizes,
    )
    for part in 0..<parts {
      channels[part] = values[part][0]
    }
  }
  let pixels = FixedArray::make(total * 4, b'\x00')
  for texel in 0..<total {
    let base = texel * 4
    if parts == 3 {
      pixels[base] = paint_byte(channels[0][texel])
      pixels[base + 1] = paint_byte(channels[1][texel])
      pixels[base + 2] = paint_byte(channels[2][texel])
    } else {
      let grey = paint_byte(channels[0][texel])
      pixels[base] = grey
      pixels[base + 1] = grey
      pixels[base + 2] = grey
    }
    pixels[base + 3] = b'\xff'
  }
  Ok(pixels)
}
