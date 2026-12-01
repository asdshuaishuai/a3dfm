///|
pub const MESH_SDF : Int32 = 12

///|
pub const MAX_MESH_SDF_CELLS : Int32 = 48

///|
const SDF_SPHERE : Int32 = 1

///|
const SDF_BOX : Int32 = 2

///|
const SDF_CYLINDER : Int32 = 3

///|
const SDF_TORUS : Int32 = 4

///|
const SDF_CAPSULE : Int32 = 5

///|
const SDF_PLANE : Int32 = 6

///|
const SDF_UNION : Int32 = 8

///|
const SDF_SUBTRACT : Int32 = 9

///|
const SDF_INTERSECT : Int32 = 10

///|
const SDF_SMOOTH_UNION : Int32 = 11

///|
const SDF_SMOOTH_SUBTRACT : Int32 = 12

///|
const SDF_ROUND : Int32 = 13

///|
const SDF_LEAF_TAIL : Int32 = 7

///|
priv struct SdfNode {
  op : Int32
  a : Float
  b : Float
  c : Float
  tx : Float
  ty : Float
  tz : Float
  scale : Float
  r00 : Float
  r01 : Float
  r02 : Float
  r10 : Float
  r11 : Float
  r12 : Float
  r20 : Float
  r21 : Float
  r22 : Float
}

///|
priv struct SdfProgram {
  nodes : FixedArray[SdfNode]
  leaves : Int32
}

///|
fn sdf_clamp(value : Float, low : Float, high : Float) -> Float {
  if value < low {
    low
  } else if value > high {
    high
  } else {
    value
  }
}

///|
fn sdf_length(x : Float, y : Float) -> Float {
  (x * x + y * y).sqrt()
}

///|
fn sdf_distance(node : SdfNode, x : Float, y : Float, z : Float) -> Float {
  match node.op {
    SDF_SPHERE => (x * x + y * y + z * z).sqrt() - node.a
    SDF_BOX => {
      let qx = mesh_abs(x) - node.a
      let qy = mesh_abs(y) - node.b
      let qz = mesh_abs(z) - node.c
      let ox = if qx > 0.0F { qx } else { 0.0F }
      let oy = if qy > 0.0F { qy } else { 0.0F }
      let oz = if qz > 0.0F { qz } else { 0.0F }
      let inside = if qx > qy { qx } else { qy }
      let inside = if inside > qz { inside } else { qz }
      let inside = if inside < 0.0F { inside } else { 0.0F }
      (ox * ox + oy * oy + oz * oz).sqrt() + inside
    }
    SDF_CYLINDER => {
      let radial = sdf_length(x, z) - node.a
      let height = mesh_abs(y) - node.b
      let oradial = if radial > 0.0F { radial } else { 0.0F }
      let oheight = if height > 0.0F { height } else { 0.0F }
      let inside = if radial > height { radial } else { height }
      let inside = if inside < 0.0F { inside } else { 0.0F }
      (oradial * oradial + oheight * oheight).sqrt() + inside
    }
    SDF_TORUS => sdf_length(sdf_length(x, z) - node.a, y) - node.b
    SDF_CAPSULE => {
      let body = y - sdf_clamp(y, -node.b, node.b)
      (x * x + body * body + z * z).sqrt() - node.a
    }
    _ => y
  }
}

///|
fn sdf_leaf(
  program : FixedArray[Float],
  cursor : Int32,
  shape : Int32,
) -> SdfNode {
  let tail = cursor + shape + 1
  let matrix = Mat4::compose(
    (program[tail], program[tail + 1], program[tail + 2]),
    (1.0F, 1.0F, 1.0F),
    (program[tail + 4], program[tail + 5], program[tail + 6]),
  )
  SdfNode::{
    op: program[cursor].to_int(),
    a: if shape > 0 {
      program[cursor + 1]
    } else {
      0.0F
    },
    b: if shape > 1 {
      program[cursor + 2]
    } else {
      0.0F
    },
    c: if shape > 2 {
      program[cursor + 3]
    } else {
      0.0F
    },
    tx: program[tail],
    ty: program[tail + 1],
    tz: program[tail + 2],
    scale: program[tail + 3],
    r00: matrix.values[0],
    r01: matrix.values[4],
    r02: matrix.values[8],
    r10: matrix.values[1],
    r11: matrix.values[5],
    r12: matrix.values[9],
    r20: matrix.values[2],
    r21: matrix.values[6],
    r22: matrix.values[10],
  }
}

///|
fn sdf_shape(op : Int32) -> Result[Int32, Int32] {
  match op {
    SDF_SPHERE => Ok(1)
    SDF_BOX => Ok(3)
    SDF_CYLINDER => Ok(2)
    SDF_TORUS => Ok(2)
    SDF_CAPSULE => Ok(2)
    SDF_PLANE => Ok(0)
    _ => Err(ERR_INVALID_VALUE)
  }
}

///|
fn sdf_compile(program : FixedArray[Float]) -> Result[SdfProgram, Int32] {
  let nodes : Array[SdfNode] = []
  let mut cursor = 0
  let mut depth = 0
  let mut leaves = 0
  while cursor < program.length() {
    let op = program[cursor].to_int()
    if Float::from_int(op) != program[cursor] {
      return Err(ERR_INVALID_VALUE)
    }
    let width = match sdf_shape(op) {
      Ok(shape) => {
        let tail = cursor + shape + 1
        if tail + SDF_LEAF_TAIL > program.length() {
          return Err(ERR_INVALID_VALUE)
        }
        let scale = program[tail + 3]
        if !(scale > 0.0F) || !mesh_finite(scale) {
          return Err(ERR_INVALID_VALUE)
        }
        nodes.push(sdf_leaf(program, cursor, shape))
        depth += 1
        leaves += 1
        shape + SDF_LEAF_TAIL + 1
      }
      Err(_) =>
        match op {
          SDF_UNION | SDF_SUBTRACT | SDF_INTERSECT => {
            if depth < 2 {
              return Err(ERR_INVALID_VALUE)
            }
            depth -= 1
            nodes.push(SdfNode::{
              op,
              a: 0.0F,
              b: 0.0F,
              c: 0.0F,
              tx: 0.0F,
              ty: 0.0F,
              tz: 0.0F,
              scale: 1.0F,
              r00: 1.0F,
              r01: 0.0F,
              r02: 0.0F,
              r10: 0.0F,
              r11: 1.0F,
              r12: 0.0F,
              r20: 0.0F,
              r21: 0.0F,
              r22: 1.0F,
            })
            1
          }
          SDF_SMOOTH_UNION | SDF_SMOOTH_SUBTRACT | SDF_ROUND => {
            let needed = if op == SDF_ROUND { 1 } else { 2 }
            if depth < needed ||
              cursor + 1 >= program.length() ||
              !mesh_finite(program[cursor + 1]) ||
              program[cursor + 1] < 0.0F {
              return Err(ERR_INVALID_VALUE)
            }
            depth -= needed - 1
            nodes.push(SdfNode::{
              op,
              a: program[cursor + 1],
              b: 0.0F,
              c: 0.0F,
              tx: 0.0F,
              ty: 0.0F,
              tz: 0.0F,
              scale: 1.0F,
              r00: 1.0F,
              r01: 0.0F,
              r02: 0.0F,
              r10: 0.0F,
              r11: 1.0F,
              r12: 0.0F,
              r20: 0.0F,
              r21: 0.0F,
              r22: 1.0F,
            })
            2
          }
          _ => return Err(ERR_INVALID_VALUE)
        }
    }
    cursor += width
  }
  if depth != 1 {
    return Err(ERR_INVALID_VALUE)
  }
  Ok(SdfProgram::{
    nodes: FixedArray::makei(nodes.length(), fn(index : Int32) -> SdfNode {
      nodes[index]
    }),
    leaves,
  })
}

///|
fn sdf_smooth(first : Float, second : Float, k : Float) -> Float {
  let h = sdf_clamp(0.5F + 0.5F * (second - first) / k, 0.0F, 1.0F)
  second * (1.0F - h) + first * h - k * h * (1.0F - h)
}

///|
fn sdf_eval(
  program : SdfProgram,
  stack : FixedArray[Float],
  x : Float,
  y : Float,
  z : Float,
) -> Float {
  let mut top = 0
  for index in 0..<program.nodes.length() {
    let node = program.nodes[index]
    if node.op < SDF_UNION {
      let dx = x - node.tx
      let dy = y - node.ty
      let dz = z - node.tz
      let lx = (node.r00 * dx + node.r10 * dy + node.r20 * dz) / node.scale
      let ly = (node.r01 * dx + node.r11 * dy + node.r21 * dz) / node.scale
      let lz = (node.r02 * dx + node.r12 * dy + node.r22 * dz) / node.scale
      stack[top] = sdf_distance(node, lx, ly, lz) * node.scale
      top += 1
    } else if node.op == SDF_ROUND {
      stack[top - 1] = stack[top - 1] - node.a
    } else {
      let second = stack[top - 1]
      top -= 1
      let first = stack[top - 1]
      stack[top - 1] = match node.op {
        SDF_UNION => if first < second { first } else { second }
        SDF_SUBTRACT => if first > -second { first } else { -second }
        SDF_INTERSECT => if first > second { first } else { second }
        SDF_SMOOTH_UNION => sdf_smooth(first, second, node.a)
        _ => -sdf_smooth(-first, second, node.a)
      }
    }
  }
  stack[0]
}

///|
fn sdf_cells(resolution : Int32, extent : Int32, largest : Int32) -> Int32 {
  let scaled = (resolution * extent + largest / 2) / largest
  if scaled < 1 {
    1
  } else {
    scaled
  }
}

///|
fn build_sdf(
  params : FixedArray[Int32],
  data : FixedArray[Float],
) -> Result[MeshBuilder, Int32] {
  let resolution = params[0]
  let extent_x = params[4] - params[1]
  let extent_y = params[5] - params[2]
  let extent_z = params[6] - params[3]
  let mut largest = extent_x
  if extent_y > largest {
    largest = extent_y
  }
  if extent_z > largest {
    largest = extent_z
  }
  if resolution < 4 ||
    resolution > MAX_MESH_SDF_CELLS ||
    extent_x <= 0 ||
    extent_y <= 0 ||
    extent_z <= 0 ||
    data.length() == 0 ||
    data.length() > MAX_MESH_BUILD_DATA {
    return Err(ERR_INVALID_VALUE)
  }
  for value in data {
    if !mesh_finite(value) {
      return Err(ERR_INVALID_VALUE)
    }
  }
  let program = match sdf_compile(data) {
    Ok(program) => program
    Err(code) => return Err(code)
  }
  let min_x = mesh_param(params, 1)
  let min_y = mesh_param(params, 2)
  let min_z = mesh_param(params, 3)
  let cells_x = sdf_cells(resolution, extent_x, largest)
  let cells_y = sdf_cells(resolution, extent_y, largest)
  let cells_z = sdf_cells(resolution, extent_z, largest)
  let points_x = cells_x + 1
  let points_y = cells_y + 1
  let points_z = cells_z + 1
  let step_x = mesh_param(params, 4) - min_x
  let step_x = step_x / Float::from_int(cells_x)
  let step_y = (mesh_param(params, 5) - min_y) / Float::from_int(cells_y)
  let step_z = (mesh_param(params, 6) - min_z) / Float::from_int(cells_z)
  let stack = FixedArray::make(program.leaves, 0.0F)
  let field = fn(x : Float, y : Float, z : Float) -> Float {
    sdf_eval(program, stack, x, y, z)
  }
  let values = FixedArray::make(points_x * points_y * points_z, 0.0F)
  let corner = fn(i : Int32, j : Int32, k : Int32) -> Float {
    values[(i * points_y + j) * points_z + k]
  }
  for i in 0..<points_x {
    let x = min_x + step_x * Float::from_int(i)
    for j in 0..<points_y {
      let y = min_y + step_y * Float::from_int(j)
      for k in 0..<points_z {
        values[(i * points_y + j) * points_z + k] = field(
          x,
          y,
          min_z + step_z * Float::from_int(k),
        )
      }
    }
  }
  let builder = MeshBuilder::new()
  let cell_vertex = FixedArray::make(cells_x * cells_y * cells_z, -1)
  let vertex_of = fn(i : Int32, j : Int32, k : Int32) -> Int32 {
    if i < 0 || j < 0 || k < 0 || i >= cells_x || j >= cells_y || k >= cells_z {
      -1
    } else {
      cell_vertex[(i * cells_y + j) * cells_z + k]
    }
  }
  let crossing = fn(a : Float, b : Float) -> Bool { (a < 0.0F) != (b < 0.0F) }
  let half_x = step_x * 0.5F
  let half_y = step_y * 0.5F
  let half_z = step_z * 0.5F
  for i in 0..<cells_x {
    let x = min_x + step_x * Float::from_int(i)
    for j in 0..<cells_y {
      let y = min_y + step_y * Float::from_int(j)
      for k in 0..<cells_z {
        let z = min_z + step_z * Float::from_int(k)
        let mut inside = 0
        for di in 0..<2 {
          for dj in 0..<2 {
            for dk in 0..<2 {
              if corner(i + di, j + dj, k + dk) < 0.0F {
                inside += 1
              }
            }
          }
        }
        if inside == 0 || inside == 8 {
          continue
        }
        let mut sum_x = 0.0F
        let mut sum_y = 0.0F
        let mut sum_z = 0.0F
        let mut count = 0
        for dj in 0..<2 {
          for dk in 0..<2 {
            let a = corner(i, j + dj, k + dk)
            let b = corner(i + 1, j + dj, k + dk)
            if crossing(a, b) {
              sum_x += x + step_x * (a / (a - b))
              sum_y += y + step_y * Float::from_int(dj)
              sum_z += z + step_z * Float::from_int(dk)
              count += 1
            }
          }
        }
        for di in 0..<2 {
          for dk in 0..<2 {
            let a = corner(i + di, j, k + dk)
            let b = corner(i + di, j + 1, k + dk)
            if crossing(a, b) {
              sum_x += x + step_x * Float::from_int(di)
              sum_y += y + step_y * (a / (a - b))
              sum_z += z + step_z * Float::from_int(dk)
              count += 1
            }
          }
        }
        for di in 0..<2 {
          for dj in 0..<2 {
            let a = corner(i + di, j + dj, k)
            let b = corner(i + di, j + dj, k + 1)
            if crossing(a, b) {
              sum_x += x + step_x * Float::from_int(di)
              sum_y += y + step_y * Float::from_int(dj)
              sum_z += z + step_z * (a / (a - b))
              count += 1
            }
          }
        }
        let px = sum_x / Float::from_int(count)
        let py = sum_y / Float::from_int(count)
        let pz = sum_z / Float::from_int(count)
        let (nx, ny, nz) = mesh_unit(
          field(px + half_x, py, pz) - field(px - half_x, py, pz),
          field(px, py + half_y, pz) - field(px, py - half_y, pz),
          field(px, py, pz + half_z) - field(px, py, pz - half_z),
        )
        cell_vertex[(i * cells_y + j) * cells_z + k] = builder.vertex(
          px,
          py,
          pz,
          nx,
          ny,
          nz,
          (px + pz) * 0.5F,
          py * 0.5F,
        )
      }
    }
  }
  for i in 0..<points_x {
    for j in 0..<points_y {
      for k in 0..<points_z {
        let a = corner(i, j, k)
        if i < cells_x && crossing(a, corner(i + 1, j, k)) {
          let c00 = vertex_of(i, j - 1, k - 1)
          let c10 = vertex_of(i, j, k - 1)
          let c11 = vertex_of(i, j, k)
          let c01 = vertex_of(i, j - 1, k)
          if c00 >= 0 && c10 >= 0 && c11 >= 0 && c01 >= 0 {
            if a < 0.0F {
              builder.quad(c00, c10, c11, c01)
            } else {
              builder.quad(c00, c01, c11, c10)
            }
          }
        }
        if j < cells_y && crossing(a, corner(i, j + 1, k)) {
          let c00 = vertex_of(i - 1, j, k - 1)
          let c10 = vertex_of(i - 1, j, k)
          let c11 = vertex_of(i, j, k)
          let c01 = vertex_of(i, j, k - 1)
          if c00 >= 0 && c10 >= 0 && c11 >= 0 && c01 >= 0 {
            if a < 0.0F {
              builder.quad(c00, c10, c11, c01)
            } else {
              builder.quad(c00, c01, c11, c10)
            }
          }
        }
        if k < cells_z && crossing(a, corner(i, j, k + 1)) {
          let c00 = vertex_of(i - 1, j - 1, k)
          let c10 = vertex_of(i, j - 1, k)
          let c11 = vertex_of(i, j, k)
          let c01 = vertex_of(i - 1, j, k)
          if c00 >= 0 && c10 >= 0 && c11 >= 0 && c01 >= 0 {
            if a < 0.0F {
              builder.quad(c00, c10, c11, c01)
            } else {
              builder.quad(c00, c01, c11, c10)
            }
          }
        }
      }
    }
  }
  Ok(builder)
}
