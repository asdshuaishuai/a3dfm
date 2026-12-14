///|
// The people of the harbour. A figure is one mesh written out for the skin: every
// vertex carries the two bones it follows and their shares, so a limb bends round
// where it joins the one above it instead of breaking. The bones are hidden
// entities in a chain under the figure, their authored places are the rest pose,
// and the tracks on them are the walk, a closed form of the tick. One figure is
// one draw.

///|
priv struct FolkMesh {
  vertices : Array[Float]
  indices : Array[Int32]
  colours : Array[Float]
  bones : Array[Int32]
  weights : Array[Float]
}

///|
// what a figure wears: the coat, the trousers and the boots, its skin, what is on
// its head (a hood, a hat or its hair), and a cape and a scarf, either of which it
// may go without (a colour of 0)
priv struct FolkDress {
  coat : Int32
  trousers : Int32
  boots : Int32
  skin : Int32
  hat : Int32
  hair : Int32
  cape : Int32
  scarf : Int32
}

///|
// The bones of a figure, in order: the figure itself, its hips, its torso, its
// head, an arm and a forearm, a thigh and a shin, the left ones then the right.
// The left is +z of a figure that faces +x
const FOLK_ROOT : Int32 = 0

///|
const FOLK_HIPS : Int32 = 1

///|
const FOLK_TORSO : Int32 = 2

///|
const FOLK_HEAD : Int32 = 3

///|
const FOLK_ARM : Int32 = 4

///|
const FOLK_THIGH : Int32 = 8

///|
const FOLK_BONES : Int32 = 12

///|
// The joints of a figure at rest, in the figure's own frame: its feet on y = 0,
// its face towards +x, 0.39 tall. Each bone's place is in the frame of the bone
// above it
fn folk_joint(slot : Int32) -> (Int32, Vec3F) {
  match slot {
    1 => (0, s_v(0.0F, 0.185F, 0.0F))
    2 => (1, Vec3F::zero())
    3 => (2, s_v(0.0F, 0.133F, 0.0F))
    4 => (2, s_v(0.0F, 0.112F, 0.043F))
    5 => (4, s_v(0.0F, -0.069F, 0.007F))
    6 => (2, s_v(0.0F, 0.112F, -0.043F))
    7 => (6, s_v(0.0F, -0.069F, -0.007F))
    8 => (1, s_v(0.0F, 0.0F, 0.019F))
    9 => (8, s_v(0.0F, -0.087F, 0.002F))
    10 => (1, s_v(0.0F, 0.0F, -0.019F))
    _ => (10, s_v(0.0F, -0.087F, -0.002F))
  }
}

///|
fn folk_mesh_new() -> FolkMesh {
  FolkMesh::{ vertices: [], indices: [], colours: [], bones: [], weights: [], }
}

///|
// a vertex: where it is, the way it faces, the colour it shows, and the two bones
// it follows with their shares — all of the first and none of the second for a
// rigid part
fn folk_vertex(
  mesh : FolkMesh,
  x : Float,
  y : Float,
  z : Float,
  nx : Float,
  ny : Float,
  nz : Float,
  colour : Int32,
  first : Int32,
  second : Int32,
  share : Float,
) -> Unit {
  for value in [x, y, z, nx, ny, nz, 0.0F, 0.0F] {
    mesh.vertices.push(value)
  }
  for channel in 0..<3 {
    mesh.colours.push(
      Float::from_int((colour >> (16 - channel * 8)) & 255) / 255.0F,
    )
  }
  for slot in [first, second, 0, 0] {
    mesh.bones.push(slot)
  }
  for weight in [1.0F - share, share, 0.0F, 0.0F] {
    mesh.weights.push(weight)
  }
}

///|
fn folk_smoothstep(t : Float) -> Float {
  let cut = city_max(city_min(t, 1.0F), 0.0F)
  cut * cut * (3.0F - 2.0F * cut)
}

///|
// a limb from `from` to `to`: a tube of `sides` sides, from radius `low` at the
// joint to `high` at the far end. Its rings follow `slot` more and more from a
// tenth of the way on: at the joint they still follow the bone above, and the limb
// bends round there
fn folk_limb(
  mesh : FolkMesh,
  from : Vec3F,
  to : Vec3F,
  low : Float,
  high : Float,
  sides : Int32,
  colour : Int32,
  above : Int32,
  slot : Int32,
) -> Unit {
  let dx = to.x - from.x
  let dy = to.y - from.y
  let dz = to.z - from.z
  let length = city_sqrt(dx * dx + dy * dy + dz * dz)
  let along = s_v(dx / length, dy / length, dz / length)
  // a side of the limb: whatever is not along it
  let helper = if s_abs(along.y) < 0.9F {
    s_v(0.0F, 1.0F, 0.0F)
  } else {
    s_v(1.0F, 0.0F, 0.0F)
  }
  let cross = s_v(
    along.y * helper.z - along.z * helper.y,
    along.z * helper.x - along.x * helper.z,
    along.x * helper.y - along.y * helper.x,
  )
  let reach = city_sqrt(
    cross.x * cross.x + cross.y * cross.y + cross.z * cross.z,
  )
  let u = s_v(cross.x / reach, cross.y / reach, cross.z / reach)
  let v = s_v(
    along.y * u.z - along.z * u.y,
    along.z * u.x - along.x * u.z,
    along.x * u.y - along.y * u.x,
  )
  let rings = 3
  for ring in 0..<=rings {
    let t = Float::from_int(ring) / Float::from_int(rings)
    let cx = from.x + dx * t
    let cy = from.y + dy * t
    let cz = from.z + dz * t
    let radius = low + (high - low) * t
    let share = folk_smoothstep((t - 0.1F) / 0.35F)
    for side in 0..<=sides {
      let angle = 6.2831853F * Float::from_int(side) / Float::from_int(sides)
      let turn = s_cos(angle)
      let rise = s_sin(angle)
      let nx = u.x * turn + v.x * rise
      let ny = u.y * turn + v.y * rise
      let nz = u.z * turn + v.z * rise
      folk_vertex(
        mesh,
        cx + nx * radius,
        cy + ny * radius,
        cz + nz * radius,
        nx,
        ny,
        nz,
        colour,
        above,
        slot,
        share,
      )
    }
  }
  folk_grid(mesh, rings, sides)
}

///|
// the triangles between the rings a part has just written: `rings` of them after
// the first, each of `sides` and one vertex more
fn folk_grid(mesh : FolkMesh, rings : Int32, sides : Int32) -> Unit {
  let base = (mesh.vertices.length() / 8).to_int() - (rings + 1) * (sides + 1)
  for ring in 0..<rings {
    for side in 0..<sides {
      let here = base + ring * (sides + 1) + side
      let next = here + sides + 1
      city_triangles(
        mesh.indices,
        here,
        next,
        here + 1,
        here + 1,
        next,
        next + 1,
      )
    }
  }
}

///|
// A tube round the upright axis through (cx, cz): each ring its height and its two
// radii, along x and along z; a ring of no radius closes it. The rings follow
// `low` up to `y0` and `high` from `y1`, so a coat bends with the hips below and
// the torso above
fn folk_tube(
  mesh : FolkMesh,
  rings : Array[(Float, Float, Float)],
  cx : Float,
  cz : Float,
  sides : Int32,
  colour : Int32,
  low : Int32,
  high : Int32,
  y0 : Float,
  y1 : Float,
) -> Unit {
  for index in 0..<rings.length() {
    let (y, rx, rz) = rings[index]
    let before = rings[if index == 0 { 0 } else { index - 1 }]
    let after = rings[if index == rings.length() - 1 {
        index
      } else {
        index + 1
      }]
    // the normal leans against the slope of the profile
    let slope = (after.1 - before.1) / city_max(after.0 - before.0, 0.0001F)
    let share = folk_smoothstep((y - y0) / city_max(y1 - y0, 0.0001F))
    for side in 0..<=sides {
      let angle = 6.2831853F * Float::from_int(side) / Float::from_int(sides)
      let turn = s_cos(angle)
      let rise = s_sin(angle)
      let wide = city_max(rx, 0.0005F)
      let deep = city_max(rz, 0.0005F)
      let ex = turn / wide
      let ez = rise / deep
      let reach = city_sqrt(ex * ex + slope * slope + ez * ez)
      folk_vertex(
        mesh,
        cx + turn * rx,
        y,
        cz + rise * rz,
        ex / reach,
        -slope / reach,
        ez / reach,
        colour,
        low,
        high,
        share,
      )
    }
  }
  folk_grid(mesh, (rings.length() - 1).to_int(), sides)
}

///|
// a ball at `centre`, `radius` wide and `sx`, `sy`, `sz` times that along each axis
fn folk_ball(
  mesh : FolkMesh,
  centre : Vec3F,
  radius : Float,
  sx : Float,
  sy : Float,
  sz : Float,
  sides : Int32,
  rings : Int32,
  colour : Int32,
  bone : Int32,
) -> Unit {
  for ring in 0..<=rings {
    let lift = 3.1415927F * Float::from_int(ring) / Float::from_int(rings)
    let down = s_cos(lift)
    let round = s_sin(lift)
    for side in 0..<=sides {
      let angle = 6.2831853F * Float::from_int(side) / Float::from_int(sides)
      let turn = s_cos(angle)
      let rise = s_sin(angle)
      let nx = round * turn
      let nz = round * rise
      folk_vertex(
        mesh,
        centre.x + nx * radius * sx,
        centre.y + down * radius * sy,
        centre.z + nz * radius * sz,
        nx,
        down,
        nz,
        colour,
        bone,
        0,
        0.0F,
      )
    }
  }
  folk_grid(mesh, rings, sides)
}

///|
// a box for a figure, following one bone
fn folk_box(
  mesh : FolkMesh,
  at : Vec3F,
  size : Vec3F,
  colour : Int32,
  bone : Int32,
) -> Unit {
  let half = s_v(size.x / 2.0F, size.y / 2.0F, size.z / 2.0F)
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
  for face in faces {
    let (normal, c0, c1, c2, c3) = face
    let base = (mesh.vertices.length() / 8).to_int()
    for corner in [c0, c1, c2, c3] {
      folk_vertex(
        mesh,
        at.x + corner.x * half.x,
        at.y + corner.y * half.y,
        at.z + corner.z * half.z,
        normal.x,
        normal.y,
        normal.z,
        colour,
        bone,
        0,
        0.0F,
      )
    }
    city_triangles(
      mesh.indices,
      base,
      base + 1,
      base + 2,
      base,
      base + 2,
      base + 3,
    )
  }
}

///|
// a colour darkened to `share` of itself
fn folk_shade(colour : Int32, share : Float) -> Int32 {
  let red = (Float::from_int((colour >> 16) & 255) * share).to_int()
  let green = (Float::from_int((colour >> 8) & 255) * share).to_int()
  let blue = (Float::from_int(colour & 255) * share).to_int()
  (red << 16) | (green << 8) | blue
}

///|
// a dress from its colours: `hat` is 0 for a hood, 1 for a hat, 2 for bare hair;
// a cape or a scarf of 0 is none
fn folk_dress(
  coat : Int32,
  skin : Int32,
  hat : Int32,
  hair : Int32,
  cape : Int32,
  scarf : Int32,
) -> FolkDress {
  FolkDress::{
    coat,
    trousers: 0x2A2622,
    boots: 0x1E1A16,
    skin,
    hat,
    hair,
    cape,
    scarf,
  }
}

///|
// A pose for a figure that stands still: the forward turns of its limbs (the left
// upper arm and forearm, the right ones, the left thigh and shin, the right ones),
// how far its arms stand from its body, the turn of its head towards its left,
// and what it holds — nothing, a spear beside its right hand, or a rod in both
// hands
priv struct FolkStill {
  turns : Array[Float]
  spread : Float
  head : Float
  staff : Int32
}

///|
fn folk_still_rest() -> FolkStill {
  FolkStill::{
    turns: [0.0F, 0.0F, 0.0F, 0.0F, 0.0F, 0.0F, 0.0F, 0.0F],
    spread: 0.1F,
    head: 0.0F,
    staff: 0,
  }
}

///|
fn folk_still(
  turns : Array[Float],
  spread~ : Float = 0.1F,
  head~ : Float = 0.0F,
  staff~ : Int32 = 0,
) -> FolkStill {
  FolkStill::{ turns, spread, head, staff, }
}

///|
// the way a limb points that hangs from a joint: turned `forward` towards +x of
// the figure and `out` from its side (`side` is 1 on the left, -1 on the right)
fn folk_reach(forward : Float, out : Float, side : Float) -> Vec3F {
  s_v(
    s_sin(forward),
    -s_cos(forward) * s_cos(out),
    side * s_cos(forward) * s_sin(out),
  )
}

///|
// one figure's parts into another mesh, for several that stand together
fn folk_merge(into : FolkMesh, from : FolkMesh) -> Unit {
  let base = (into.vertices.length() / 8).to_int()
  for value in from.vertices {
    into.vertices.push(value)
  }
  for value in from.colours {
    into.colours.push(value)
  }
  for value in from.bones {
    into.bones.push(value)
  }
  for value in from.weights {
    into.weights.push(value)
  }
  for index in from.indices {
    into.indices.push(base + index)
  }
}

///|
// A figure in a pose that stands still, its feet on y = 0 and its face towards
// +x of the mesh, moved to `at` of the mesh. A figure at its rest pose is the
// mesh a walking one is skinned with
fn folk_build(dress : FolkDress, still : FolkStill, at : Vec3F) -> FolkMesh {
  let mesh = folk_mesh_new()
  // the coat: full at the hem, taken in at the waist, broad at the shoulders
  folk_tube(
    mesh,
    [
      (0.150F, 0.034F, 0.040F),
      (0.200F, 0.030F, 0.033F),
      (0.240F, 0.032F, 0.037F),
      (0.278F, 0.034F, 0.045F),
      (0.298F, 0.032F, 0.042F),
      (0.314F, 0.018F, 0.020F),
    ],
    0.0F,
    0.0F,
    10,
    dress.coat,
    FOLK_HIPS,
    FOLK_TORSO,
    0.185F,
    0.232F,
  )
  // the belt over the waist, and the coat's buttons down the front
  folk_tube(
    mesh,
    [(0.208F, 0.0325F, 0.0355F), (0.218F, 0.0325F, 0.0355F)],
    0.0F,
    0.0F,
    10,
    0x2A1E14,
    FOLK_HIPS,
    FOLK_TORSO,
    0.185F,
    0.232F,
  )
  for button in 0..<3 {
    folk_ball(
      mesh,
      s_v(0.0345F, 0.238F + Float::from_int(button) * 0.02F, 0.0F),
      0.0042F,
      1.0F,
      1.0F,
      1.0F,
      6,
      4,
      0x1E1610,
      FOLK_TORSO,
    )
  }
  if dress.cape != 0 {
    // a cape over the shoulders, to the middle of the back
    folk_tube(
      mesh,
      [
        (0.252F, 0.056F, 0.058F),
        (0.298F, 0.036F, 0.046F),
        (0.316F, 0.022F, 0.024F),
      ],
      -0.002F,
      0.0F,
      10,
      dress.cape,
      FOLK_TORSO,
      FOLK_TORSO,
      1.0F,
      2.0F,
    )
  }
  if dress.hat == 1 {
    // one who works for a living: a satchel at the right hip on a strap across the chest
    folk_limb(
      mesh,
      s_v(0.016F, 0.302F, 0.034F),
      s_v(0.024F, 0.208F, -0.036F),
      0.0045F,
      0.0045F,
      5,
      0x3A2A1A,
      FOLK_TORSO,
      FOLK_TORSO,
    )
    folk_box(
      mesh,
      s_v(-0.006F, 0.2F, -0.046F),
      s_v(0.036F, 0.038F, 0.016F),
      0x6E4E2E,
      FOLK_HIPS,
    )
  }
  // the joints of the limbs in this pose
  let hands : Array[Vec3F] = []
  for index in 0..<2 {
    let side = if index == 0 { 1.0F } else { -1.0F }
    let shoulder = s_v(0.0F, 0.297F, side * 0.043F)
    let upper = still.turns[index * 2]
    let fore = still.turns[index * 2 + 1]
    let elbow = s_v(
      shoulder.x + 0.069F * folk_reach(upper, still.spread, side).x,
      shoulder.y + 0.069F * folk_reach(upper, still.spread, side).y,
      shoulder.z + 0.069F * folk_reach(upper, still.spread, side).z,
    )
    let way = folk_reach(upper + fore, still.spread, side)
    let wrist = s_v(
      elbow.x + 0.062F * way.x,
      elbow.y + 0.062F * way.y,
      elbow.z + 0.062F * way.z,
    )
    hands.push(
      s_v(
        wrist.x + 0.009F * way.x,
        wrist.y + 0.009F * way.y,
        wrist.z + 0.009F * way.z,
      ),
    )
    let thigh = if index == 0 { FOLK_THIGH } else { FOLK_THIGH + 2 }
    let shin = thigh + 1
    let hip = s_v(0.0F, 0.185F, side * 0.019F)
    let swing = still.turns[4 + index * 2]
    let bend = still.turns[5 + index * 2]
    let leg = folk_reach(swing, 0.02F, side)
    let knee = s_v(
      hip.x + 0.087F * leg.x,
      hip.y + 0.087F * leg.y,
      hip.z + 0.087F * leg.z,
    )
    let shank = folk_reach(swing + bend, 0.02F, side)
    let ankle = s_v(
      knee.x + 0.084F * shank.x,
      knee.y + 0.084F * shank.y,
      knee.z + 0.084F * shank.z,
    )
    folk_limb(
      mesh,
      hip,
      knee,
      0.0165F,
      0.0135F,
      8,
      dress.trousers,
      FOLK_HIPS,
      thigh,
    )
    folk_limb(
      mesh,
      knee,
      ankle,
      0.013F,
      0.0105F,
      8,
      dress.trousers,
      thigh,
      shin,
    )
    folk_box(
      mesh,
      s_v(ankle.x + 0.01F, ankle.y - 0.007F, ankle.z),
      s_v(0.048F, 0.018F, 0.024F),
      dress.boots,
      shin,
    )
    folk_limb(
      mesh,
      shoulder,
      elbow,
      0.0125F,
      0.0105F,
      7,
      dress.coat,
      FOLK_TORSO,
      if index == 0 {
        FOLK_ARM
      } else {
        FOLK_ARM + 2
      },
    )
    folk_limb(
      mesh,
      elbow,
      wrist,
      0.0105F,
      0.0085F,
      7,
      dress.coat,
      if index == 0 {
        FOLK_ARM
      } else {
        FOLK_ARM + 2
      },
      if index == 0 {
        FOLK_ARM + 1
      } else {
        FOLK_ARM + 3
      },
    )
    folk_ball(
      mesh,
      hands[index],
      0.0105F,
      1.0F,
      1.1F,
      1.0F,
      7,
      5,
      dress.skin,
      if index == 0 {
        FOLK_ARM + 1
      } else {
        FOLK_ARM + 3
      },
    )
  }
  // what it holds: a spear standing by its right hand, or a rod out of both hands
  let right = hands[1]
  if still.staff == 1 {
    folk_limb(
      mesh,
      s_v(right.x - 0.014F, 0.0F, right.z - 0.006F),
      s_v(right.x - 0.014F, 0.62F, right.z - 0.006F),
      0.0055F,
      0.005F,
      6,
      0x5A4028,
      FOLK_ROOT,
      FOLK_ROOT,
    )
    folk_limb(
      mesh,
      s_v(right.x - 0.014F, 0.62F, right.z - 0.006F),
      s_v(right.x - 0.014F, 0.672F, right.z - 0.006F),
      0.015F,
      0.001F,
      6,
      0xC8CCC8,
      FOLK_ROOT,
      FOLK_ROOT,
    )
  } else if still.staff == 2 {
    let left = hands[0]
    folk_limb(
      mesh,
      s_v(
        (left.x + right.x) / 2.0F,
        (left.y + right.y) / 2.0F - 0.004F,
        (left.z + right.z) / 2.0F,
      ),
      s_v(
        (left.x + right.x) / 2.0F + 0.5F,
        (left.y + right.y) / 2.0F - 0.2F,
        (left.z + right.z) / 2.0F,
      ),
      0.0042F,
      0.0015F,
      5,
      0x8A7458,
      FOLK_ROOT,
      FOLK_ROOT,
    )
  }
  // the neck, the head, and the face; the head is turned about its own middle
  let turn = still.head
  let turned = fn(x : Float, y : Float, z : Float) -> Vec3F {
    s_v(x * s_cos(turn) - z * s_sin(turn), y, x * s_sin(turn) + z * s_cos(turn))
  }
  folk_tube(
    mesh,
    [
      (0.298F, 0.012F, 0.012F),
      (0.316F, 0.0115F, 0.0115F),
      (0.336F, 0.0115F, 0.0115F),
    ],
    0.0F,
    0.0F,
    8,
    dress.skin,
    FOLK_TORSO,
    FOLK_HEAD,
    0.300F,
    0.322F,
  )
  folk_ball(
    mesh,
    s_v(0.0F, 0.354F, 0.0F),
    0.036F,
    1.0F,
    1.08F,
    0.94F,
    12,
    8,
    dress.skin,
    FOLK_HEAD,
  )
  for side in [1.0F, -1.0F] {
    folk_ball(
      mesh,
      turned(0.0325F, 0.36F, side * 0.0135F),
      0.0042F,
      1.0F,
      1.0F,
      1.0F,
      6,
      4,
      0x14100E,
      FOLK_HEAD,
    )
  }
  folk_ball(
    mesh,
    turned(0.036F, 0.351F, 0.0F),
    0.0052F,
    1.0F,
    1.0F,
    1.0F,
    6,
    4,
    dress.skin,
    FOLK_HEAD,
  )
  if dress.hat == 0 {
    // a hood round the back of the head, open at the face
    folk_ball(
      mesh,
      turned(-0.010F, 0.358F, 0.0F),
      0.043F,
      0.98F,
      1.02F,
      1.02F,
      12,
      8,
      if dress.cape != 0 {
        dress.cape
      } else {
        folk_shade(dress.coat, 0.72F)
      },
      FOLK_HEAD,
    )
  } else if dress.hat == 1 {
    // the hair under a broad brim and a low crown
    folk_ball(
      mesh,
      turned(-0.006F, 0.364F, 0.0F),
      0.0365F,
      1.0F,
      0.98F,
      0.98F,
      10,
      7,
      dress.hair,
      FOLK_HEAD,
    )
    folk_tube(
      mesh,
      [(0.372F, 0.056F, 0.058F), (0.376F, 0.056F, 0.058F)],
      -0.006F,
      0.0F,
      12,
      0x6B4A2E,
      FOLK_HEAD,
      FOLK_HEAD,
      1.0F,
      2.0F,
    )
    folk_tube(
      mesh,
      [
        (0.376F, 0.028F, 0.030F),
        (0.400F, 0.026F, 0.028F),
        (0.406F, 0.004F, 0.004F),
      ],
      -0.006F,
      0.0F,
      10,
      0x6B4A2E,
      FOLK_HEAD,
      FOLK_HEAD,
      1.0F,
      2.0F,
    )
  } else {
    folk_ball(
      mesh,
      turned(-0.007F, 0.362F, 0.0F),
      0.0375F,
      1.0F,
      1.0F,
      1.0F,
      10,
      7,
      dress.hair,
      FOLK_HEAD,
    )
  }
  if dress.scarf != 0 {
    folk_tube(
      mesh,
      [(0.298F, 0.021F, 0.022F), (0.322F, 0.019F, 0.020F)],
      0.0F,
      0.0F,
      8,
      dress.scarf,
      FOLK_TORSO,
      FOLK_HEAD,
      0.300F,
      0.322F,
    )
  }
  // to its place in the mesh
  for vertex in 0..<(mesh.vertices.length() / 8) {
    for axis in 0..<3 {
      let shift = match axis {
        0 => at.x
        1 => at.y
        _ => at.z
      }
      mesh.vertices[vertex * 8 + axis] = mesh.vertices[vertex * 8 + axis] +
        shift
    }
  }
  mesh
}

///|
// A figure standing at the origin at its rest pose: the mesh a walking one is
// skinned with
fn folk_figure(dress : FolkDress) -> FolkMesh {
  folk_build(dress, folk_still_rest(), Vec3F::zero())
}

///|
// Those who stand and never move: figures baked in their poses into one mesh,
// each at its place in it, and one entity for the mesh. They need no bones
fn folk_standing(
  state : AppState,
  key : String,
  figures : Array[(FolkDress, FolkStill, Vec3F)],
  at : Vec3F,
  yaw : Float,
  label~ : String,
  scale~ : Float = 1.0F,
  parent~ : Int32 = 0,
) -> Int32 {
  let mesh = folk_mesh_new()
  for figure in figures {
    let (dress, still, place) = figure
    folk_merge(mesh, folk_build(dress, still, place))
  }
  let id = s_spawn_mesh(
    state,
    folk_mesh_id(state, key, mesh),
    at,
    s_v(scale, scale, scale),
    s_v(0.0F, yaw, 0.0F),
    0xFFFFFF,
    label~,
  )
  s_mat(state, id, 0.0F, 0.9F)
  if parent > 0 {
    engine_do(state, "parent", [to_js(id), to_js(parent)])
  }
  id
}

///|
// A figure's mesh in the store, uploaded with its colour per vertex. A skinned
// mesh follows one figure's bones, so every figure has a mesh of its own, kept by
// name that a second visit does not upload it again
fn folk_mesh_id(state : AppState, key : String, mesh : FolkMesh) -> Int32 {
  let cached = js_get(to_js(state.mesh_cache), key)
  if !(js_is_undefined(cached) || js_is_null(cached)) {
    return from_js(cached)
  }
  let id = js_int(
    call_engine(state, "uploadMesh", [
      to_js(js_array_from(mesh.vertices)),
      to_js(js_array_from(mesh.indices)),
    ]),
    "id",
  )
  if id <= 0 {
    abort("city: could not upload a figure")
  }
  ignore(
    call_engine(state, "vertexColours", [
      to_js(id),
      to_js(
        js_array_from(
          mesh.colours.map(fn(value : Float) -> JsValue { to_js(value) }),
        ),
      ),
    ]),
  )
  js_set(state.mesh_cache, key, to_js(id))
  id
}

///|
// The bones of one figure: hidden orbs of unit scale in a chain under it, at the
// places they were authored. Their scale stays one: the figure's lantern is a
// child of one of them, and a parent's scale reaches its children
fn folk_skeleton(state : AppState, root : Int32) -> Array[JsValue] {
  let bones : Array[JsValue] = [to_js(root)]
  for slot in 1..<FOLK_BONES {
    let (above, at) = folk_joint(slot)
    let bone = s_spawn(
      state,
      "orb",
      at,
      Vec3F::one(),
      Vec3F::zero(),
      0,
      label="bone",
    )
    let above_id : Int32 = from_js(bones[above])
    engine_do(state, "parent", [to_js(bone), to_js(above_id)])
    engine_do(state, "opacityMode", [to_js(bone), to_js("hidden")])
    bones.push(to_js(bone))
  }
  bones
}

///|
// Bind a mesh to the bones of one figure: every vertex's bones and their shares.
// A mesh kept from an earlier visit is bound again, to the bones of this one
fn folk_skin(
  state : AppState,
  id : Int32,
  bones : Array[JsValue],
  mesh : FolkMesh,
) -> Unit {
  let config = js_object_new()
  js_set(config, "bones", to_js(js_array_from(bones)))
  js_set(
    config,
    "indices",
    to_js(
      js_array_from(
        mesh.bones.map(fn(value : Int32) -> JsValue { to_js(value) }),
      ),
    ),
  )
  js_set(
    config,
    "weights",
    to_js(
      js_array_from(
        mesh.weights.map(fn(value : Float) -> JsValue { to_js(value) }),
      ),
    ),
  )
  let skinned = call_engine(state, "skin", [to_js(id), to_js(config)])
  if js_int(skinned, "lastError") != 0 {
    abort("city: could not skin a figure, \{js_int(skinned, "lastError")}")
  }
}

///|
// the lantern a figure carries: a ball of glass under a cap and over a foot, its
// colours per vertex, so the glass gives off light and the metal hardly does
fn folk_lantern_mesh() -> FolkMesh {
  let mesh = folk_mesh_new()
  folk_ball(
    mesh,
    Vec3F::zero(),
    0.025F,
    1.0F,
    1.15F,
    1.0F,
    8,
    5,
    0xFFD898,
    FOLK_ROOT,
  )
  folk_tube(
    mesh,
    [
      (0.021F, 0.018F, 0.018F),
      (0.030F, 0.011F, 0.011F),
      (0.035F, 0.003F, 0.003F),
    ],
    0.0F,
    0.0F,
    8,
    0x2A2420,
    FOLK_ROOT,
    FOLK_ROOT,
    1.0F,
    2.0F,
  )
  folk_tube(
    mesh,
    [(-0.032F, 0.014F, 0.014F), (-0.024F, 0.018F, 0.018F)],
    0.0F,
    0.0F,
    8,
    0x2A2420,
    FOLK_ROOT,
    FOLK_ROOT,
    1.0F,
    2.0F,
  )
  mesh
}

///|
// how much of the walk a figure shows `t` ticks into a leg of `length`: it comes
// up to it in the first dozen ticks and down over the last dozen
fn folk_ramp(t : Int32, length : Int32) -> Float {
  let edge = if t < length - t { t } else { length - t }
  Float::from_int(if edge > 12 { 12 } else { edge }) / 12.0F
}

///|
// where a figure is at a tick of its route: the share of the way from `from` to
// `to` (back again on the second leg), how much of the walk it shows, and how
// many ticks it has walked on this leg (-1 while it waits)
fn folk_leg(step : Int32, quarter : Int32) -> (Float, Float, Int32) {
  let length = Float::from_int(quarter)
  if step < quarter {
    (Float::from_int(step) / length, folk_ramp(step, quarter), step)
  } else if step < quarter * 2 {
    (1.0F, 0.0F, -1)
  } else if step < quarter * 3 {
    let t = step - quarter * 2
    (1.0F - Float::from_int(t) / length, folk_ramp(t, quarter), t)
  } else {
    (0.0F, 0.0F, -1)
  }
}

///|
// the way a figure faces at a tick of its route: along the first leg, round by a
// half turn in the middle of each wait, and back along the second
fn folk_facing(step : Int32, quarter : Int32, heading : Float) -> Float {
  let half = 3.1415927F
  let first = quarter + quarter / 2 - 12
  let second = quarter * 3 + quarter / 2 - 12
  if step >= first && step < first + 24 {
    heading + half * Float::from_int(step - first) / 24.0F
  } else if step >= first + 24 && step < second {
    heading + half
  } else if step >= second && step < second + 24 {
    heading + half - half * Float::from_int(step - second) / 24.0F
  } else {
    heading
  }
}

///|
// The turns of a figure's bones at a moment of its walk: the torso, the head,
// the left arm and forearm, the right ones, the left thigh and shin, the right
// ones. A limb's turn is about z, a swing towards the way (+x of the figure) or
// against it; the shin turns back only, as a knee does. `walked` is -1 while the
// figure waits, and then it stands with its weight even and glances about
fn folk_turns(
  walked : Int32,
  stride : Int32,
  energy : Float,
  step : Int32,
  seed : Float,
) -> Array[Vec3F] {
  let phase = if walked < 0 {
    0.0F
  } else {
    6.2831853F * Float::from_int(walked % stride) / Float::from_int(stride)
  }
  let swing = s_sin(phase)
  let lift = s_cos(phase)
  let e = energy
  let glance = (0.3F - 0.18F * e) * s_sin(Float::from_int(step) * 0.021F + seed)
  let turns : Array[Vec3F] = []
  // the torso sways with the stride and leans a little into the way; the head
  // steadies the glance against the sway
  turns.push(
    s_v(0.05F * e * swing, 0.0F, 0.05F + 0.02F * e * s_cos(2.0F * phase)),
  )
  turns.push(s_v(-0.03F * e * swing, glance, -0.04F))
  // the left arm swings against the left leg, and the elbow bends as it goes back
  turns.push(s_v(0.0F, 0.0F, -0.45F * e * swing))
  turns.push(s_v(0.0F, 0.0F, 0.22F + 0.25F * e * city_max(swing, 0.0F)))
  // the right hand carries the lantern out in front
  turns.push(s_v(0.0F, 0.0F, 0.05F))
  turns.push(s_v(0.0F, 0.0F, 0.75F))
  turns.push(s_v(0.0F, 0.0F, 0.6F * e * swing))
  turns.push(s_v(0.0F, 0.0F, -0.05F - 0.85F * e * city_max(lift, 0.0F)))
  turns.push(s_v(0.0F, 0.0F, -0.6F * e * swing))
  turns.push(s_v(0.0F, 0.0F, -0.05F - 0.85F * e * city_max(-lift, 0.0F)))
  turns
}

///|
// One who walks a stretch of the harbour and back with a lantern: a quarter of
// `period` each way and a quarter's wait at each end, turning round in the middle
// of each wait. The walk is a stride of `stride` ticks, two steps; it is chosen
// for the way a leg covers, that the feet keep to the ground. `place` is the
// track the figure is on and `bones` the first of the eleven that turn it
fn city_walker(
  state : AppState,
  from : Vec3F,
  to : Vec3F,
  period : Int32,
  stride : Int32,
  place : Int32,
  bones : Int32,
  dress~ : FolkDress,
  scale~ : Float = 1.0F,
) -> Unit {
  let figure = folk_figure(dress)
  let mesh = folk_mesh_id(state, "city-figure-\{place}", figure)
  let body = s_spawn_mesh(
    state,
    mesh,
    from,
    s_v(scale, scale, scale),
    Vec3F::zero(),
    0xFFFFFF,
    label="walker",
  )
  s_mat(state, body, 0.0F, 0.9F)
  let skeleton = folk_skeleton(state, body)
  folk_skin(state, mesh, skeleton, figure)
  // the lantern hangs from the right hand: a child of the torso, that it stays
  // upright while the arm swings
  let lantern = s_spawn_mesh(
    state,
    folk_mesh_id(state, "city-hand-lantern", folk_lantern_mesh()),
    s_v(0.042F, -0.085F, -0.058F),
    Vec3F::one(),
    Vec3F::zero(),
    0xFFFFFF,
    label="walker-lantern",
  )
  s_mat(state, lantern, 0.0F, 0.3F, emissive=1.3F)
  engine_do(state, "parent", [
    to_js(lantern),
    to_js(
      {
        let torso : Int32 = from_js(skeleton[FOLK_TORSO])
        torso
      },
    ),
  ])
  let quarter = period / 4
  let dx = to.x - from.x
  let dz = to.z - from.z
  let heading = s_atan2(-dz, dx)
  let places : Array[JsValue] = []
  let turns : Array[Array[JsValue]] = []
  for _index in 0..<11 {
    turns.push([])
  }
  let mut tick = 0
  while tick <= period {
    let step = tick % period
    let (share, energy, walked) = folk_leg(step, quarter)
    let phase = if walked < 0 {
      0.0F
    } else {
      6.2831853F * Float::from_int(walked % stride) / Float::from_int(stride)
    }
    // the figure rises twice a stride, as the weight comes over a foot
    let bob = 0.006F * energy * (0.5F - 0.5F * s_cos(2.0F * phase))
    places.push(
      s_key4(
        Float::from_int(tick),
        from.x + dx * share,
        from.y + bob,
        from.z + dz * share,
      ),
    )
    turns[0].push(
      s_key4(
        Float::from_int(tick),
        0.0F,
        folk_facing(step, quarter, heading),
        0.0F,
      ),
    )
    let pose = folk_turns(walked, stride, energy, step, Float::from_int(place))
    for bone in 1..<11 {
      let turn = pose[bone - 1]
      turns[bone].push(s_key4(Float::from_int(tick), turn.x, turn.y, turn.z))
    }
    tick += 2
  }
  s_track_keys(state, place, body, "position", "loop", "linear", period, places)
  for bone in 0..<11 {
    s_track_keys(
      state,
      bones + bone,
      from_js(skeleton[if bone == 0 { 0 } else { bone + 1 }]),
      "rotation",
      "loop",
      "linear",
      period,
      turns[bone],
    )
  }
}
