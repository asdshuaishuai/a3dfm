///|
// The tree over a mesh's triangles: a median split of the triangle indices over
// their centroids, in fixed arrays, a leaf of up to BAKE_LEAF triangles and an
// inner node keeping -(left + 1) and right in meta. The bake walks it for every
// ray it sends, and the store keeps one per mesh for picking to walk (GM-12):
// built on the first walk that reads a mesh, and kept while the mesh has as many
// triangles. What it holds is the package's; a walk outside reads it by its
// questions: where a ray enters a node's box, which two nodes a node splits
// into, which triangles a leaf holds

///|
const BAKE_LEAF : Int32 = 4

///|
const BAKE_STACK : Int32 = 128

///|
pub struct MeshBVH {
  order : FixedArray[Int32]
  bounds : FixedArray[Float]
  meta : FixedArray[Int32]
  mut count : Int32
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
// the centre of every triangle on every axis, worked out once: the partition
// reads them as often as the tree is deep
fn bake_centroids(mesh : Mesh, triangles : Int32) -> FixedArray[Float] {
  FixedArray::makei(triangles * 3, fn(index : Int32) -> Float {
    let triangle = index / 3
    let axis = index % 3
    (
      bake_triangle_axis(mesh, triangle, 0, axis) +
      bake_triangle_axis(mesh, triangle, 1, axis) +
      bake_triangle_axis(mesh, triangle, 2, axis)
    ) /
    3.0F
  })
}

///|
// the box of a leaf: the lowest and the highest place of its triangles' corners
fn bake_leaf_bounds(bvh : MeshBVH, mesh : Mesh, node : Int32) -> Unit {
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
// the box of an inner node: both of its children's
fn bake_inner_bounds(bvh : MeshBVH, node : Int32) -> Unit {
  let left = (-bvh.meta[node * 2] - 1) * 6
  let right = bvh.meta[node * 2 + 1] * 6
  let base = node * 6
  for axis in 0..<3 {
    let low = if bvh.bounds[left + axis] <= bvh.bounds[right + axis] {
      bvh.bounds[left + axis]
    } else {
      bvh.bounds[right + axis]
    }
    let high = if bvh.bounds[left + axis + 3] >= bvh.bounds[right + axis + 3] {
      bvh.bounds[left + axis + 3]
    } else {
      bvh.bounds[right + axis + 3]
    }
    bvh.bounds[base + axis] = low
    bvh.bounds[base + axis + 3] = high
  }
}

///|
// Every box of the tree for the places the mesh has now: a leaf's from its
// triangles, an inner node's from its children, from the leaves up (a child is
// made after its parent, so it has the higher index). A tree built for other
// places serves a mesh whose triangles are the same many and moved through this:
// it keeps the order it split by, which a mesh that moved far from that shape
// makes a poor one, costing reads and never a wrong pick
fn bake_bounds(bvh : MeshBVH, mesh : Mesh) -> Unit {
  for node in 0..<bvh.count {
    if bvh.meta[node * 2] >= 0 {
      bake_leaf_bounds(bvh, mesh, node)
    }
  }
  let mut node = bvh.count - 1
  while node >= 0 {
    if bvh.meta[node * 2] < 0 {
      bake_inner_bounds(bvh, node)
    }
    node -= 1
  }
}

///|
// Hoare partition of order[start ..< start + count) around its median centroid
// on one axis: the first half ends up not above the second half
fn bake_partition(
  centroids : FixedArray[Float],
  order : FixedArray[Int32],
  start : Int32,
  count : Int32,
  axis : Int32,
) -> Int32 {
  let target = start + count / 2
  let mut low = start
  let mut high = start + count - 1
  while low < high {
    let pivot = centroids[order[(low + high) / 2] * 3 + axis]
    let mut left = low
    let mut right = high
    while left <= right {
      while centroids[order[left] * 3 + axis] < pivot {
        left += 1
      }
      while centroids[order[right] * 3 + axis] > pivot {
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
  let centroids = bake_centroids(mesh, triangles)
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
    if count <= BAKE_LEAF || bvh.count + 2 > capacity || top + 1 >= BAKE_STACK {
      continue
    }
    // the axis the range's centres lie widest along
    let mut low_x = 1.0e30F
    let mut low_y = 1.0e30F
    let mut low_z = 1.0e30F
    let mut high_x = -1.0e30F
    let mut high_y = -1.0e30F
    let mut high_z = -1.0e30F
    for item in start..<(start + count) {
      let at = bvh.order[item] * 3
      let x = centroids[at]
      let y = centroids[at + 1]
      let z = centroids[at + 2]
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
    let span_x = high_x - low_x
    let span_y = high_y - low_y
    let span_z = high_z - low_z
    let axis = if span_x >= span_y && span_x >= span_z {
      0
    } else if span_y >= span_z {
      1
    } else {
      2
    }
    let split = bake_partition(centroids, bvh.order, start, count, axis)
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
  bake_bounds(bvh, mesh)
  bvh
}

///|
// the tree with no room left over: one is built with room for every node a split
// could have made, and a tree that is kept for picking takes what it has
fn MeshBVH::packed(self : MeshBVH) -> MeshBVH {
  let count = self.count
  MeshBVH::{
    order: self.order,
    bounds: FixedArray::makei(count * 6, fn(index : Int32) -> Float {
      self.bounds[index]
    }),
    meta: FixedArray::makei(count * 2, fn(index : Int32) -> Int32 {
      self.meta[index]
    }),
    count,
  }
}

///|
// Where a ray enters and leaves a node's box along its forward half, the box
// grown by `margin`: (1, 0) when it never does
pub fn MeshBVH::entry(
  self : MeshBVH,
  node : Int32,
  origin : Array[Float],
  direction : Array[Float],
  margin : Float,
) -> (Float, Float) {
  let base = node * 6
  let mut near_t = 0.0F
  let mut far_t = 1.0e30F
  for axis in 0..<3 {
    let place = origin[axis]
    let slope = direction[axis]
    let low = self.bounds[base + axis] - margin
    let high = self.bounds[base + axis + 3] + margin
    if slope == 0.0F {
      // parallel to the slab: only whether the ray lies between the two planes
      if place < low || place > high {
        return (1.0F, 0.0F)
      }
    } else {
      let inverse = 1.0F / slope
      let mut first = (low - place) * inverse
      let mut second = (high - place) * inverse
      if first > second {
        let swap = first
        first = second
        second = swap
      }
      if first > near_t {
        near_t = first
      }
      if second < far_t {
        far_t = second
      }
      if near_t > far_t {
        return (1.0F, 0.0F)
      }
    }
  }
  (near_t, far_t)
}

///|
// whether a node splits into two
pub fn MeshBVH::splits(self : MeshBVH, node : Int32) -> Bool {
  self.meta[node * 2] < 0
}

///|
// the two nodes a splitting node splits into
pub fn MeshBVH::children(self : MeshBVH, node : Int32) -> (Int32, Int32) {
  (-self.meta[node * 2] - 1, self.meta[node * 2 + 1])
}

///|
// where the triangles a leaf holds begin in the order, and how many there are
pub fn MeshBVH::triangles(self : MeshBVH, node : Int32) -> (Int32, Int32) {
  (self.meta[node * 2], self.meta[node * 2 + 1])
}

///|
// the triangle at a place in the order
pub fn MeshBVH::triangle(self : MeshBVH, at : Int32) -> Int32 {
  self.order[at]
}

///|
pub(all) struct MeshTree {
  // the geometry the boxes were last worked out for
  mut geometry : UInt64
  triangles : Int32
  bvh : MeshBVH
  // a walk's stack, three floats to a place: the node, where the ray enters its
  // box and where it leaves it
  stack : FixedArray[Float]
}

///|
// The tree over a mesh's triangles for a ray to walk. It is built on the first
// walk that reads a mesh and kept: as it is while the geometry is the same, with
// its boxes taken from the places the mesh has now when the geometry is another
// with as many triangles (updateMesh keeps the triangles and moves the places),
// and built again for any other. None for a mesh that is gone, draws lines or
// holds no triangle
pub fn MeshStore::tree(self : MeshStore, id : Int32) -> MeshTree? {
  let mesh = match self.get(id) {
    Some(mesh) => mesh
    None => return None
  }
  let triangles = mesh.index_count() / 3
  if mesh.is_lines() || triangles < 1 {
    return None
  }
  let tree = match self.trees[id - 1] {
    Some(cached) if cached.geometry == mesh.geometry => cached
    Some(cached) if cached.triangles == triangles => {
      bake_bounds(cached.bvh, mesh)
      cached.geometry = mesh.geometry
      cached
    }
    _ =>
      MeshTree::{
        geometry: mesh.geometry,
        triangles,
        bvh: bake_bvh(mesh).packed(),
        stack: FixedArray::make(BAKE_STACK * 6, 0.0F),
      }
  }
  if mesh.geometry != 0UL {
    self.trees[id - 1] = Some(tree)
  }
  Some(tree)
}
