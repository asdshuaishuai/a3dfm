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
fn bake_vertex(mesh : Mesh, index : Int32, axis : Int32) -> Float {
  mesh.vertices[index * MESH_VERTEX_FLOATS + axis]
}

///|
// Distance to the nearest triangle along a ray, or -1 when nothing is closer
// than max_distance. Both sides of a triangle block.
fn bake_cast(
  mesh : Mesh,
  bvh : MeshBVH,
  stack : FixedArray[Int32],
  hit : RayHit,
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
      // a hit closer than a ten-thousandth is the surface the ray left, and a
      // ray within a hundred-thousandth of an edge is on it
      if ray_triangle(
          hit,
          origin_x,
          origin_y,
          origin_z,
          direction_x,
          direction_y,
          direction_z,
          bake_vertex(mesh, a, 0),
          bake_vertex(mesh, a, 1),
          bake_vertex(mesh, a, 2),
          bake_vertex(mesh, b, 0),
          bake_vertex(mesh, b, 1),
          bake_vertex(mesh, b, 2),
          bake_vertex(mesh, c, 0),
          bake_vertex(mesh, c, 1),
          bake_vertex(mesh, c, 2),
          0.0001F,
          best,
          0.00001F,
        ) {
        best = hit.t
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
          Float::from_double(@fixed.dacos(dot.to_double()))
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
  let ray_hit = RayHit::{ t: 0.0F, x: 0.0F, y: 0.0F, z: 0.0F, }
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
        ray_hit,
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
        let lx = rho * Float::from_double(@fixed.dcos(theta.to_double()))
        let ly = rho * Float::from_double(@fixed.dsin(theta.to_double()))
        let lz = (1.0F - r2).sqrt()
        let dx = tx / tl * lx + bx * ly + nx * lz
        let dy = ty / tl * lx + by * ly + ny * lz
        let dz = tz / tl * lx + bz * ly + nz * lz
        let hit = bake_cast(
          mesh,
          bvh,
          stack,
          ray_hit,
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
