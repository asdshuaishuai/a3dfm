///|
pub(all) struct MeshBake {
  channels : Int32
  rays : Int32
  seed : Int32
  max_thickness : Float
  ao : FixedArray[Float]
  curvature : FixedArray[Float]
  thickness : FixedArray[Float]
}

///|
pub const BAKE_AO : Int32 = 1

///|
pub const BAKE_CURVATURE : Int32 = 2

///|
pub const BAKE_THICKNESS : Int32 = 4

///|
pub const BAKE_ALL_CHANNELS : Int32 = 7

///|
pub const MAX_BAKE_RAYS : Int32 = 64

///|
const BAKE_LEAF : Int32 = 4

///|
const BAKE_STACK : Int32 = 128

///|
priv struct MeshBVH {
  order : FixedArray[Int32]
  bounds : FixedArray[Float]
  meta : FixedArray[Int32]
  mut count : Int32
}

///|
fn bake_vertex(mesh : Mesh, index : Int32, axis : Int32) -> Float {
  mesh.vertices[index * MESH_VERTEX_FLOATS + axis]
}

///|
fn bake_triangle_axis(
  mesh : Mesh,
  triangle : Int32,
  corner : Int32,
  axis : Int32,
) -> Float {
  let vertex = mesh.indices[triangle * 3 + corner].reinterpret_as_int()
  bake_vertex(mesh, vertex, axis)
}

///|
fn bake_centroid(mesh : Mesh, triangle : Int32, axis : Int32) -> Float {
  (
    bake_triangle_axis(mesh, triangle, 0, axis) +
    bake_triangle_axis(mesh, triangle, 1, axis) +
    bake_triangle_axis(mesh, triangle, 2, axis)
  ) /
  3.0F
}

///|
fn bake_node_bounds(bvh : MeshBVH, mesh : Mesh, node : Int32) -> Unit {
  let start = bvh.meta[node * 2]
  let count = bvh.meta[node * 2 + 1]
  let base = node * 6
  let mut low_x = 1.0e30F
  let mut low_y = 1.0e30F
  let mut low_z = 1.0e30F
  let mut high_x = -1.0e30F
  let mut high_y = -1.0e30F
  let mut high_z = -1.0e30F
  for item in 0..<count {
    let triangle = bvh.order[start + item]
    for corner in 0..<3 {
      let vertex = mesh.indices[triangle * 3 + corner].reinterpret_as_int()
      let x = bake_vertex(mesh, vertex, 0)
      let y = bake_vertex(mesh, vertex, 1)
      let z = bake_vertex(mesh, vertex, 2)
      if x < low_x {
        low_x = x
      }
      if y < low_y {
        low_y = y
      }
      if z < low_z {
        low_z = z
      }
      if x > high_x {
        high_x = x
      }
      if y > high_y {
        high_y = y
      }
      if z > high_z {
        high_z = z
      }
    }
  }
  bvh.bounds[base] = low_x
  bvh.bounds[base + 1] = low_y
  bvh.bounds[base + 2] = low_z
  bvh.bounds[base + 3] = high_x
  bvh.bounds[base + 4] = high_y
  bvh.bounds[base + 5] = high_z
}

///|
// Hoare partition of order[start ..< start + count) around its median centroid
// on one axis: the first half ends up not above the second half.
fn bake_partition(
  mesh : Mesh,
  order : FixedArray[Int32],
  start : Int32,
  count : Int32,
  axis : Int32,
) -> Int32 {
  let target = start + count / 2
  let mut low = start
  let mut high = start + count - 1
  while low < high {
    let pivot = bake_centroid(mesh, order[(low + high) / 2], axis)
    let mut left = low
    let mut right = high
    while left <= right {
      while bake_centroid(mesh, order[left], axis) < pivot {
        left += 1
      }
      while bake_centroid(mesh, order[right], axis) > pivot {
        right -= 1
      }
      if left <= right {
        let swap = order[left]
        order[left] = order[right]
        order[right] = swap
        left += 1
        right -= 1
      }
    }
    if target <= right {
      high = right
    } else if target >= left {
      low = left
    } else {
      return target
    }
  }
  low
}

///|
fn bake_bvh(mesh : Mesh) -> MeshBVH {
  let triangles = mesh.index_count() / 3
  let capacity = if triangles < 1 { 1 } else { 2 * triangles - 1 }
  let bvh = MeshBVH::{
    order: FixedArray::makei(triangles, fn(index : Int32) -> Int32 { index }),
    bounds: FixedArray::make(capacity * 6, 0.0F),
    meta: FixedArray::make(capacity * 2, 0),
    count: 0,
  }
  if triangles < 1 {
    return bvh
  }
  // a leaf keeps its range in meta; an inner node keeps -(left + 1) and right
  let stack : FixedArray[Int32] = FixedArray::make(BAKE_STACK * 3, 0)
  stack[0] = 0
  stack[1] = 0
  stack[2] = triangles
  bvh.count = 1
  let mut top = 0
  while top >= 0 {
    let node = stack[top * 3]
    let start = stack[top * 3 + 1]
    let count = stack[top * 3 + 2]
    top -= 1
    bvh.meta[node * 2] = start
    bvh.meta[node * 2 + 1] = count
    bake_node_bounds(bvh, mesh, node)
    if count <= BAKE_LEAF || bvh.count + 2 > capacity || top + 1 >= BAKE_STACK {
      continue
    }
    let base = node * 6
    let span_x = bvh.bounds[base + 3] - bvh.bounds[base]
    let span_y = bvh.bounds[base + 4] - bvh.bounds[base + 1]
    let span_z = bvh.bounds[base + 5] - bvh.bounds[base + 2]
    let axis = if span_x >= span_y && span_x >= span_z {
      0
    } else if span_y >= span_z {
      1
    } else {
      2
    }
    let split = bake_partition(mesh, bvh.order, start, count, axis)
    if split <= start || split >= start + count {
      continue
    }
    let left = bvh.count
    let right = bvh.count + 1
    bvh.count += 2
    bvh.meta[node * 2] = -left - 1
    bvh.meta[node * 2 + 1] = right
    top += 1
    stack[top * 3] = right
    stack[top * 3 + 1] = split
    stack[top * 3 + 2] = start + count - split
    top += 1
    stack[top * 3] = left
    stack[top * 3 + 1] = start
    stack[top * 3 + 2] = split - start
  }
  bvh
}

///|
// Distance to the nearest triangle along a ray, or -1 when nothing is closer
// than max_distance. Both sides of a triangle block.
fn bake_cast(
  mesh : Mesh,
  bvh : MeshBVH,
  stack : FixedArray[Int32],
  origin_x : Float,
  origin_y : Float,
  origin_z : Float,
  direction_x : Float,
  direction_y : Float,
  direction_z : Float,
  max_distance : Float,
) -> Float {
  if bvh.count < 1 {
    return -1.0F
  }
  let mut best = max_distance
  stack[0] = 0
  let mut top = 0
  while top >= 0 {
    let node = stack[top]
    top -= 1
    let base = node * 6
    let mut near_t = 0.0F
    let mut far_t = best
    let mut missed = false
    for axis in 0..<3 {
      let origin = if axis == 0 {
        origin_x
      } else if axis == 1 {
        origin_y
      } else {
        origin_z
      }
      let direction = if axis == 0 {
        direction_x
      } else if axis == 1 {
        direction_y
      } else {
        direction_z
      }
      let low_bound = bvh.bounds[base + axis]
      let high_bound = bvh.bounds[base + axis + 3]
      if direction == 0.0F {
        // parallel to the slab: only whether the ray lies between the two planes
        if origin < low_bound || origin > high_bound {
          missed = true
          break
        }
        continue
      }
      let inverse = 1.0F / direction
      let mut low = (low_bound - origin) * inverse
      let mut high = (high_bound - origin) * inverse
      if low > high {
        let swap = low
        low = high
        high = swap
      }
      if low > near_t {
        near_t = low
      }
      if high < far_t {
        far_t = high
      }
      if near_t > far_t {
        missed = true
        break
      }
    }
    if missed {
      continue
    }
    let first = bvh.meta[node * 2]
    let second = bvh.meta[node * 2 + 1]
    if first < 0 {
      if top + 2 >= stack.length() {
        continue
      }
      stack[top + 1] = -first - 1
      stack[top + 2] = second
      top += 2
      continue
    }
    for item in 0..<second {
      let triangle = bvh.order[first + item]
      let a = mesh.indices[triangle * 3].reinterpret_as_int()
      let b = mesh.indices[triangle * 3 + 1].reinterpret_as_int()
      let c = mesh.indices[triangle * 3 + 2].reinterpret_as_int()
      let ax = bake_vertex(mesh, a, 0)
      let ay = bake_vertex(mesh, a, 1)
      let az = bake_vertex(mesh, a, 2)
      let edge_x = bake_vertex(mesh, b, 0) - ax
      let edge_y = bake_vertex(mesh, b, 1) - ay
      let edge_z = bake_vertex(mesh, b, 2) - az
      let edge2_x = bake_vertex(mesh, c, 0) - ax
      let edge2_y = bake_vertex(mesh, c, 1) - ay
      let edge2_z = bake_vertex(mesh, c, 2) - az
      let p_x = direction_y * edge2_z - direction_z * edge2_y
      let p_y = direction_z * edge2_x - direction_x * edge2_z
      let p_z = direction_x * edge2_y - direction_y * edge2_x
      let determinant = edge_x * p_x + edge_y * p_y + edge_z * p_z
      if determinant > -0.0000001F && determinant < 0.0000001F {
        continue
      }
      let inverse = 1.0F / determinant
      let t_x = origin_x - ax
      let t_y = origin_y - ay
      let t_z = origin_z - az
      // the small tolerance keeps hits that land exactly on an edge, which is
      // where a ray along a face from an edge vertex meets the far side
      let u = (t_x * p_x + t_y * p_y + t_z * p_z) * inverse
      if u < -0.00001F || u > 1.00001F {
        continue
      }
      let q_x = t_y * edge_z - t_z * edge_y
      let q_y = t_z * edge_x - t_x * edge_z
      let q_z = t_x * edge_y - t_y * edge_x
      let v = (direction_x * q_x + direction_y * q_y + direction_z * q_z) *
        inverse
      if v < -0.00001F || u + v > 1.00001F {
        continue
      }
      let t = (edge2_x * q_x + edge2_y * q_y + edge2_z * q_z) * inverse
      if t > 0.0001F && t < best {
        best = t
      }
    }
  }
  if best < max_distance {
    best
  } else {
    -1.0F
  }
}

///|
fn bake_random(seed : Int32, a : Int32, b : Int32) -> Float {
  let mut mixed = (
      seed.reinterpret_as_uint().to_uint64() * 0x9E3779B97F4A7C15UL
    ) ^
    (a.reinterpret_as_uint().to_uint64() * 0xBF58476D1CE4E5B9UL) ^
    (b.reinterpret_as_uint().to_uint64() * 0x94D049BB133111EBUL)
  mixed = (mixed ^ (mixed >> 30)) * 0xBF58476D1CE4E5B9UL
  mixed = (mixed ^ (mixed >> 27)) * 0x94D049BB133111EBUL
  mixed = mixed ^ (mixed >> 31)
  Float::from_double((mixed >> 40).to_uint().to_double()) / 16777216.0F
}

///|
fn bake_normal_length(mesh : Mesh, index : Int32) -> Float {
  let x = bake_vertex(mesh, index, 3)
  let y = bake_vertex(mesh, index, 4)
  let z = bake_vertex(mesh, index, 5)
  (x * x + y * y + z * z).sqrt()
}

///|
fn bake_curvature(mesh : Mesh, vertex_count : Int32) -> FixedArray[Float] {
  let result = FixedArray::make(vertex_count, 0.0F)
  // vertices are grouped by position, so the angle between the normals of
  // the copies of one point says how sharp the surface is there
  let cells : Array[(Int64, Int32)] = []
  for index in 0..<vertex_count {
    let key = (bake_vertex(mesh, index, 0) * 4096.0F).round().to_int64() *
      4_398_046_511_104L +
      (bake_vertex(mesh, index, 1) * 4096.0F).round().to_int64() * 2_097_152L +
      (bake_vertex(mesh, index, 2) * 4096.0F).round().to_int64()
    cells.push((key, index))
  }
  cells.sort_by(fn(a : (Int64, Int32), b : (Int64, Int32)) -> Int32 {
    a.0.compare(b.0)
  })
  let mut start = 0
  while start < cells.length() {
    let mut end = start + 1
    while end < cells.length() && cells[end].0 == cells[start].0 {
      end += 1
    }
    for item in start..<end {
      let index = cells[item].1
      let length = bake_normal_length(mesh, index)
      if length < 0.000001F {
        continue
      }
      let x = bake_vertex(mesh, index, 3) / length
      let y = bake_vertex(mesh, index, 4) / length
      let z = bake_vertex(mesh, index, 5) / length
      let mut total = 0.0F
      for other in start..<end {
        let neighbour = cells[other].1
        let other_length = bake_normal_length(mesh, neighbour)
        if other_length < 0.000001F {
          continue
        }
        let dot = x * bake_vertex(mesh, neighbour, 3) / other_length +
          y * bake_vertex(mesh, neighbour, 4) / other_length +
          z * bake_vertex(mesh, neighbour, 5) / other_length
        total += if dot > 1.0F {
          0.0F
        } else if dot < -1.0F {
          3.1415927F
        } else {
          Float::from_double(@math.acos(dot.to_double()))
        }
      }
      let mean = total / Float::from_int(end - start)
      result[index] = (mean / 1.5707963F).clamp(min=0.0F, max=1.0F)
    }
    start = end
  }
  result
}

///|
fn bake_mesh(
  mesh : Mesh,
  channels : Int32,
  rays : Int32,
  seed : Int32,
  max_thickness : Float,
) -> MeshBake {
  let vertex_count = mesh.vertex_count()
  let ao = FixedArray::make(vertex_count, 1.0F)
  let curvature = FixedArray::make(vertex_count, 0.0F)
  let thickness = FixedArray::make(vertex_count, max_thickness)
  let bake = MeshBake::{
    channels,
    rays,
    seed,
    max_thickness,
    ao,
    curvature,
    thickness,
  }
  if (channels & BAKE_CURVATURE) != 0 {
    let sharp = bake_curvature(mesh, vertex_count)
    for index in 0..<vertex_count {
      curvature[index] = sharp[index]
    }
  }
  if (channels & (BAKE_AO | BAKE_THICKNESS)) == 0 {
    return bake
  }
  let bvh = bake_bvh(mesh)
  let stack : FixedArray[Int32] = FixedArray::make(BAKE_STACK, 0)
  for index in 0..<vertex_count {
    let length = bake_normal_length(mesh, index)
    if length < 0.000001F {
      continue
    }
    let nx = bake_vertex(mesh, index, 3) / length
    let ny = bake_vertex(mesh, index, 4) / length
    let nz = bake_vertex(mesh, index, 5) / length
    let px = bake_vertex(mesh, index, 0)
    let py = bake_vertex(mesh, index, 1)
    let pz = bake_vertex(mesh, index, 2)
    if (channels & BAKE_THICKNESS) != 0 {
      let hit = bake_cast(
        mesh,
        bvh,
        stack,
        px - nx * 0.001F,
        py - ny * 0.001F,
        pz - nz * 0.001F,
        -nx,
        -ny,
        -nz,
        max_thickness,
      )
      thickness[index] = if hit < 0.0F { max_thickness } else { hit }
    }
    if (channels & BAKE_AO) != 0 {
      let ax = if ny < 0.9F && ny > -0.9F { 0.0F } else { 1.0F }
      let ay = if ny < 0.9F && ny > -0.9F { 1.0F } else { 0.0F }
      let tx = ny * 0.0F - nz * ay
      let ty = nz * ax - nx * 0.0F
      let tz = nx * ay - ny * ax
      let tl = (tx * tx + ty * ty + tz * tz).sqrt()
      let bx = ny * tz - nz * ty
      let by = nz * tx - nx * tz
      let bz = nx * ty - ny * tx
      let mut open = 0
      for sample in 0..<rays {
        let r1 = bake_random(seed, index, sample * 2)
        let r2 = bake_random(seed, index, sample * 2 + 1)
        let rho = r2.sqrt()
        let theta = 6.2831853F * r1
        let lx = rho * Float::from_double(@math.cos(theta.to_double()))
        let ly = rho * Float::from_double(@math.sin(theta.to_double()))
        let lz = (1.0F - r2).sqrt()
        let dx = tx / tl * lx + bx * ly + nx * lz
        let dy = ty / tl * lx + by * ly + ny * lz
        let dz = tz / tl * lx + bz * ly + nz * lz
        let hit = bake_cast(
          mesh,
          bvh,
          stack,
          px + nx * 0.001F,
          py + ny * 0.001F,
          pz + nz * 0.001F,
          dx,
          dy,
          dz,
          1.0e30F,
        )
        if hit < 0.0F {
          open += 1
        }
      }
      ao[index] = Float::from_int(open) / Float::from_int(rays)
    }
  }
  bake
}
