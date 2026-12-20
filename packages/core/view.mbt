///|
// what a frame needs. The plan carries an entity when it can matter to the
// picture: its sphere meets the camera's frustum, or the key light's shadow
// box, or a lamp's shadow cone while lamp shadows are on; what acts beyond
// its own surface is never left out. A pure function of the evaluated state
// and the camera, taken on spheres so that rotation cannot hide a corner

///|
fn view_unit(x : Float, y : Float, z : Float) -> (Float, Float, Float) {
  let length = (x * x + y * y + z * z).sqrt()
  let divisor = if length == 0.0F { 1.0F } else { length }
  (x / divisor, y / divisor, z / divisor)
}

///|
fn view_cross(
  ax : Float,
  ay : Float,
  az : Float,
  bx : Float,
  by : Float,
  bz : Float,
) -> (Float, Float, Float) {
  (ay * bz - az * by, az * bx - ax * bz, ax * by - ay * bx)
}

///|
fn view_dot(
  ax : Float,
  ay : Float,
  az : Float,
  bx : Float,
  by : Float,
  bz : Float,
) -> Float {
  ax * bx + ay * by + az * bz
}

///|
// the camera's frustum as both backends project it: the camera's basis in the
// render frame, the slopes of its four sides, the near and far planes. The
// basis is built the way `camera_view_projection` builds its view matrix
pub struct Frustum {
  ex : Float
  ey : Float
  ez : Float
  rx : Float
  ry : Float
  rz : Float
  ux : Float
  uy : Float
  uz : Float
  fx : Float
  fy : Float
  fz : Float
  slope_x : Float
  slope_y : Float
  side_x : Float
  side_y : Float
  // a camera looking straight up or down has no frame: nothing is outside it
  upright : Bool
}

///|
pub fn Frustum::build(
  eye : Vec3,
  target : Vec3,
  focal : Int32,
  width : Int32,
  height : Int32,
) -> Frustum {
  let ex = Float::from_int(eye.x) / 65536.0F
  let ey = Float::from_int(eye.y) / 65536.0F
  let ez = Float::from_int(eye.z) / 65536.0F
  let tx = Float::from_int(target.x) / 65536.0F
  let ty = Float::from_int(target.y) / 65536.0F
  let tz = Float::from_int(target.z) / 65536.0F
  let (fx, fy, fz) = view_unit(tx - ex, ty - ey, tz - ez)
  let (cx, cy, cz) = view_cross(fx, fy, fz, 0.0F, 1.0F, 0.0F)
  let (rx, ry, rz) = view_unit(cx, cy, cz)
  let upright = rx * rx + ry * ry + rz * rz > 0.5F
  let (ux, uy, uz) = view_cross(rx, ry, rz, fx, fy, fz)
  let reach = Float::from_int(focal) / 65536.0F
  let slope_y = 1.0F / reach
  let slope_x = slope_y * Float::from_int(width) / Float::from_int(height)
  Frustum::{
    ex,
    ey,
    ez,
    rx,
    ry,
    rz,
    ux,
    uy,
    uz,
    fx,
    fy,
    fz,
    slope_x,
    slope_y,
    side_x: (1.0F + slope_x * slope_x).sqrt(),
    side_y: (1.0F + slope_y * slope_y).sqrt(),
    upright,
  }
}

///|
// a sphere at (x, y, z): does any part of it lie inside?
pub fn Frustum::holds(
  self : Frustum,
  x : Float,
  y : Float,
  z : Float,
  radius : Float,
) -> Bool {
  if !self.upright {
    return true
  }
  let dx = x - self.ex
  let dy = y - self.ey
  let dz = z - self.ez
  self.holds_camera(
    view_dot(dx, dy, dz, self.rx, self.ry, self.rz),
    view_dot(dx, dy, dz, self.ux, self.uy, self.uz),
    view_dot(dx, dy, dz, self.fx, self.fy, self.fz),
    radius,
  )
}

///|
// the same for a place already read in the camera's frame: across, up, and
// how far down the axis
pub fn Frustum::holds_camera(
  self : Frustum,
  vx : Float,
  vy : Float,
  vz : Float,
  radius : Float,
) -> Bool {
  if !self.upright {
    return true
  }
  if vz + radius < CAMERA_NEAR {
    return false
  }
  if vz - radius > CAMERA_FAR {
    return false
  }
  // the four sides pass through the eye: the sphere is past one when its
  // centre is further than a radius outside it
  let reach_x = radius * self.side_x
  let reach_y = radius * self.side_y
  // the right and the top planes: x = slope * z and y = slope * z through the eye
  let side = vx - self.slope_x * vz
  if side > reach_x {
    return false
  }
  let side = vy - self.slope_y * vz
  if side > reach_y {
    return false
  }
  // the left and the bottom planes: x = -slope * z and y = -slope * z
  let side = vx + self.slope_x * vz
  if side < -reach_x {
    return false
  }
  let side = vy + self.slope_y * vz
  if side < -reach_y {
    return false
  }
  true
}

///|
// the same sphere, asked the other way round: is all of it inside? Every plane
// is a distance of its radius or more away
pub fn Frustum::encloses_camera(
  self : Frustum,
  vx : Float,
  vy : Float,
  vz : Float,
  radius : Float,
) -> Bool {
  if !self.upright {
    return true
  }
  if vz - radius < CAMERA_NEAR || vz + radius > CAMERA_FAR {
    return false
  }
  // the four sides pass through the eye: the centre stands a radius or more
  // inside each of them. The right and the top planes are x = slope * z and
  // y = slope * z through the eye, the left and the bottom x = -slope * z and
  // y = -slope * z
  let reach_x = radius * self.side_x
  let reach_y = radius * self.side_y
  let side = vx - self.slope_x * vz
  if side > -reach_x {
    return false
  }
  let side = vx + self.slope_x * vz
  if side < reach_x {
    return false
  }
  let side = vy - self.slope_y * vz
  if side > -reach_y {
    return false
  }
  let side = vy + self.slope_y * vz
  if side < reach_y {
    return false
  }
  true
}

///|
pub fn Frustum::encloses(
  self : Frustum,
  x : Float,
  y : Float,
  z : Float,
  radius : Float,
) -> Bool {
  if !self.upright {
    return true
  }
  let dx = x - self.ex
  let dy = y - self.ey
  let dz = z - self.ez
  self.encloses_camera(
    view_dot(dx, dy, dz, self.rx, self.ry, self.rz),
    view_dot(dx, dy, dz, self.ux, self.uy, self.uz),
    view_dot(dx, dy, dz, self.fx, self.fy, self.fz),
    radius,
  )
}

///|
// the key light's shadow box: the light looking at the render origin, as
// `light_view_projection` places it on both backends. `build` gives the box
// that fitted nothing — the render origin's own, SHADOW_HALF wide and
// SHADOW_NEAR to SHADOW_FAR deep — and `fit` the one a frame shows. A caster
// outside it is clipped by the projection, so it leaves no texel: leaving it
// out of the plan changes no shadow
pub struct ShadowBox {
  ex : Float
  ey : Float
  ez : Float
  rx : Float
  ry : Float
  rz : Float
  ux : Float
  uy : Float
  uz : Float
  zx : Float
  zy : Float
  zz : Float
  // a light standing on the render origin looks at nothing: nothing is outside
  aimed : Bool
  // the box in the light's own frame: where its axis stands, how wide it is
  // (a square, SHADOW_SIZE texels across), and how near and how far it reaches
  // in front of the light
  cx : Float
  cy : Float
  half : Float
  near : Float
  far : Float
  // whether a frame had something to fit the box to
  fitted : Bool
}

///|
pub fn ShadowBox::build(light : Vec3) -> ShadowBox {
  let ex = Float::from_int(light.x) / 65536.0F
  let ey = Float::from_int(light.y) / 65536.0F
  let ez = Float::from_int(light.z) / 65536.0F
  let (zx, zy, zz) = view_unit(ex, ey, ez)
  let (cx, cy, cz) = view_cross(0.0F, 1.0F, 0.0F, zx, zy, zz)
  let (rx, ry, rz) = view_unit(cx, cy, cz)
  let aimed = rx * rx + ry * ry + rz * rz > 0.5F
  let (ux, uy, uz) = view_cross(zx, zy, zz, rx, ry, rz)
  ShadowBox::{
    ex,
    ey,
    ez,
    rx,
    ry,
    rz,
    ux,
    uy,
    uz,
    zx,
    zy,
    zz,
    aimed,
    cx: 0.0F,
    cy: 0.0F,
    half: SHADOW_HALF,
    near: SHADOW_NEAR,
    far: SHADOW_FAR,
    fitted: false,
  }
}

///|
pub fn ShadowBox::holds(
  self : ShadowBox,
  x : Float,
  y : Float,
  z : Float,
  radius : Float,
) -> Bool {
  if !self.aimed {
    return true
  }
  let dx = x - self.ex
  let dy = y - self.ey
  let dz = z - self.ez
  let side_x = view_dot(dx, dy, dz, self.rx, self.ry, self.rz) - self.cx
  let side_y = view_dot(dx, dy, dz, self.ux, self.uy, self.uz) - self.cy
  let reach = self.half + radius
  if side_x > reach || -side_x > reach || side_y > reach || -side_y > reach {
    return false
  }
  // the box looks down its own negative z: a point in front has negative vz
  let depth = -view_dot(dx, dy, dz, self.zx, self.zy, self.zz)
  depth >= self.near - radius && depth <= self.far + radius
}

///|
// the same sphere wholly inside the box
pub fn ShadowBox::encloses(
  self : ShadowBox,
  x : Float,
  y : Float,
  z : Float,
  radius : Float,
) -> Bool {
  if !self.aimed {
    return true
  }
  let dx = x - self.ex
  let dy = y - self.ey
  let dz = z - self.ez
  let side_x = view_dot(dx, dy, dz, self.rx, self.ry, self.rz) - self.cx
  let side_y = view_dot(dx, dy, dz, self.ux, self.uy, self.uz) - self.cy
  let reach = self.half - radius
  if side_x > reach || -side_x > reach || side_y > reach || -side_y > reach {
    return false
  }
  let depth = -view_dot(dx, dy, dz, self.zx, self.zy, self.zz)
  depth - radius >= self.near && depth + radius <= self.far
}

///|
// the scratch a fit works in, kept from frame to frame: nothing is made per
// entity per frame
pub(all) struct ShadowFit {
  // per slot: how wide the entity's sphere is, whether the frustum holds it,
  // and whether the frame draws it at all (alive and not hidden)
  radii : FixedArray[Float]
  held : FixedArray[Bool]
  live : FixedArray[Bool]
  // per slot, three floats each: where the entity stands in the camera's frame
  // and in the light's, taken once a frame
  camera : FixedArray[Float]
  light : FixedArray[Float]
  // the extents met so far, in the light's frame, six floats a set: x0, x1,
  // y0, y1, the deepest point, and whether there is any. The first set is
  // everything the frame shows, the second what stands within SHADOW_FOCUS of
  // the camera
  extents : FixedArray[Float]
  // the eight corners of the box being fitted, six floats each: where each
  // stands, and where it stands in the camera's frame
  corners : FixedArray[Float]
  // two polygons of ten points, six floats each, for the clipping
  polygons : FixedArray[Float]
  // what a clip left, as world points: six faces of ten points at the most
  points : FixedArray[Float]
  // the rotation and scale of the box's entity
  block : FixedArray[Float]
  // where every entity stood when the fit last ran its whole length: the
  // frame's own array, kept by reference and compared word for word. And the
  // bounds of the mesh each one draws, six floats a slot
  mut places : FixedArray[Float]
  bounds : FixedArray[Float]
  // the frustum and the light's frame that fit ran in, and the one met now:
  // thirty floats each (fit_frame_same lists them)
  frame : FixedArray[Float]
  frame_now : FixedArray[Float]
  mut frame_valid : Bool
  // the host's count of the changes that may have reached an entity then
  mut epoch : Int32
  mut epoch_valid : Bool
  // the box that fit made, and how many entities the last frame left as they
  // stood when it took that box again (none when it fitted again)
  mut box : ShadowBox
  mut box_valid : Bool
  mut reused : Int32
}

///|
pub fn ShadowFit::new(capacity : Int32) -> ShadowFit {
  ShadowFit::{
    radii: FixedArray::make(capacity, 0.0F),
    held: FixedArray::make(capacity, false),
    live: FixedArray::make(capacity, false),
    camera: FixedArray::make(capacity * 3, 0.0F),
    light: FixedArray::make(capacity * 3, 0.0F),
    extents: FixedArray::make(12, 0.0F),
    corners: FixedArray::make(8 * 6, 0.0F),
    polygons: FixedArray::make(2 * 10 * 6, 0.0F),
    points: FixedArray::make(6 * 10 * 3, 0.0F),
    block: FixedArray::make(16, 0.0F),
    places: FixedArray::make(0, 0.0F),
    bounds: FixedArray::make(capacity * 6, 0.0F),
    frame: FixedArray::make(30, 0.0F),
    frame_now: FixedArray::make(30, 0.0F),
    frame_valid: false,
    epoch: 0,
    epoch_valid: false,
    box: ShadowBox::build(Vec3::zero()),
    box_valid: false,
    reused: 0,
  }
}

///|
// how many entities the last fit left as they stood: all of them, when it
// took the box the frame before made, and none when it fitted again
pub fn ShadowFit::reused(self : ShadowFit) -> Int32 {
  self.reused
}

///|
// a corner of one of a box's six faces, by corner index (bit 0 the high side
// of x, bit 1 of y, bit 2 of z): the four of a face in order around it
fn fit_face(face : Int32, corner : Int32) -> Int32 {
  let axis = face / 2
  let first = if axis == 0 { 1 } else { 0 }
  let second = if axis == 2 { 1 } else { 2 }
  let here = if corner == 1 || corner == 2 { 1 } else { 0 }
  let there = if corner >= 2 { 1 } else { 0 }
  ((face & 1) << axis) | (here << first) | (there << second)
}

///|
const FIT_POLYGON : Int32 = 10 * 6

///|
fn fit_reset(extents : FixedArray[Float], base : Int32) -> Unit {
  for slot in 0..<6 {
    extents[base + slot] = 0.0F
  }
}

///|
// whether this frame's frustum and light's frame are the ones the last fit
// ran in; either way they are the ones the next frame is asked about
fn fit_frame_same(fit : ShadowFit, frustum : Frustum, box : ShadowBox) -> Bool {
  let now = fit.frame_now
  now[0] = frustum.ex
  now[1] = frustum.ey
  now[2] = frustum.ez
  now[3] = frustum.rx
  now[4] = frustum.ry
  now[5] = frustum.rz
  now[6] = frustum.ux
  now[7] = frustum.uy
  now[8] = frustum.uz
  now[9] = frustum.fx
  now[10] = frustum.fy
  now[11] = frustum.fz
  now[12] = frustum.slope_x
  now[13] = frustum.slope_y
  now[14] = frustum.side_x
  now[15] = frustum.side_y
  now[16] = if frustum.upright { 1.0F } else { 0.0F }
  now[17] = box.ex
  now[18] = box.ey
  now[19] = box.ez
  now[20] = box.rx
  now[21] = box.ry
  now[22] = box.rz
  now[23] = box.ux
  now[24] = box.uy
  now[25] = box.uz
  now[26] = box.zx
  now[27] = box.zy
  now[28] = box.zz
  now[29] = if box.aimed { 1.0F } else { 0.0F }
  let mut same = fit.frame_valid
  if same {
    for slot in 0..<30 {
      if now[slot] != fit.frame[slot] {
        same = false
      }
    }
  }
  for slot in 0..<30 {
    fit.frame[slot] = now[slot]
  }
  fit.frame_valid = true
  same
}

///|
// whether the host has counted no change that may have reached an entity
// since the last fit; the count met now is the one kept
fn ShadowFit::same_epoch(self : ShadowFit, epoch : Int32) -> Bool {
  let same = self.epoch_valid && self.epoch == epoch
  self.epoch = epoch
  self.epoch_valid = true
  same
}

///|
// whether every entity a tick could move, or stand somewhere else than it
// did when the fit last ran its whole length, or has drawn another set of
// mesh bounds since (updateMesh is counted as no change to an entity): how
// many entities the frame draws when all of them stand as they stood, and
// none when one does not
fn fit_unchanged(
  fit : ShadowFit,
  world : World,
  places : FixedArray[Float],
  animated : FixedArray[Bool],
  meshes : MeshStore?,
) -> Int32 {
  let mut drawn = 0
  for index in 0..<world.used {
    let entity = world.entities[index]
    if entity.alive && entity.opacity_mode() != OPACITY_HIDDEN {
      if animated[index] {
        return -1
      }
      let stood = index * 3
      if fit.places[stood] != places[stood] ||
        fit.places[stood + 1] != places[stood + 1] ||
        fit.places[stood + 2] != places[stood + 2] {
        return -1
      }
      if entity.shape == SHAPE_MESH &&
        !fit_bounds_same(fit, index, meshes, entity.mesh_id) {
        return -1
      }
      drawn += 1
    }
  }
  drawn
}

///|
fn fit_bounds_same(
  fit : ShadowFit,
  index : Int32,
  meshes : MeshStore?,
  mesh : Int32,
) -> Bool {
  match meshes {
    Some(store) =>
      match store.get(mesh) {
        Some(record) => {
          let bounds = record.bounds()
          let kept = index * 6
          fit.bounds[kept] == bounds.min_x &&
          fit.bounds[kept + 1] == bounds.max_x &&
          fit.bounds[kept + 2] == bounds.min_y &&
          fit.bounds[kept + 3] == bounds.max_y &&
          fit.bounds[kept + 4] == bounds.min_z &&
          fit.bounds[kept + 5] == bounds.max_z
        }
        None => false
      }
    None => false
  }
}

///|
// the bounds of the mesh an entity draws, as they are now
fn fit_bounds_keep(
  fit : ShadowFit,
  index : Int32,
  meshes : MeshStore?,
  mesh : Int32,
) -> Unit {
  match meshes {
    Some(store) =>
      match store.get(mesh) {
        Some(record) => {
          let bounds = record.bounds()
          let kept = index * 6
          fit.bounds[kept] = bounds.min_x
          fit.bounds[kept + 1] = bounds.max_x
          fit.bounds[kept + 2] = bounds.min_y
          fit.bounds[kept + 3] = bounds.max_y
          fit.bounds[kept + 4] = bounds.min_z
          fit.bounds[kept + 5] = bounds.max_z
        }
        None => ()
      }
    None => ()
  }
}

///|
fn fit_note(
  extents : FixedArray[Float],
  base : Int32,
  vx : Float,
  vy : Float,
  depth : Float,
) -> Unit {
  if extents[base + 5] > 0.5F {
    if vx < extents[base] {
      extents[base] = vx
    }
    if vx > extents[base + 1] {
      extents[base + 1] = vx
    }
    if vy < extents[base + 2] {
      extents[base + 2] = vy
    }
    if vy > extents[base + 3] {
      extents[base + 3] = vy
    }
    if depth > extents[base + 4] {
      extents[base + 4] = depth
    }
  } else {
    extents[base] = vx
    extents[base + 1] = vx
    extents[base + 2] = vy
    extents[base + 3] = vy
    extents[base + 4] = depth
    extents[base + 5] = 1.0F
  }
}

///|
// a sphere: a radius either way across, and its far side the deepest. Written
// out rather than as two notes: every receiver goes through it
fn fit_note_sphere(
  extents : FixedArray[Float],
  base : Int32,
  vx : Float,
  vy : Float,
  depth : Float,
  radius : Float,
) -> Unit {
  let low_x = vx - radius
  let high_x = vx + radius
  let low_y = vy - radius
  let high_y = vy + radius
  let deep = depth + radius
  if extents[base + 5] > 0.5F {
    if low_x < extents[base] {
      extents[base] = low_x
    }
    if high_x > extents[base + 1] {
      extents[base + 1] = high_x
    }
    if low_y < extents[base + 2] {
      extents[base + 2] = low_y
    }
    if high_y > extents[base + 3] {
      extents[base + 3] = high_y
    }
    if deep > extents[base + 4] {
      extents[base + 4] = deep
    }
  } else {
    extents[base] = low_x
    extents[base + 1] = high_x
    extents[base + 2] = low_y
    extents[base + 3] = high_y
    extents[base + 4] = deep
    extents[base + 5] = 1.0F
  }
}

///|
// where the low and the high corner of an entity's box stand on an axis, in
// its own frame: a mesh by its bounds, a torus a quarter as tall as it is
// wide, every other shape the unit box the built-in meshes are
fn fit_local(
  entity : Entity,
  meshes : MeshStore?,
  axis : Int32,
) -> (Float, Float) {
  if entity.shape == SHAPE_MESH {
    match meshes {
      Some(store) =>
        match store.get(entity.mesh_id) {
          Some(mesh) => {
            let bounds = mesh.bounds()
            match axis {
              0 => (bounds.min_x, bounds.max_x)
              1 => (bounds.min_y, bounds.max_y)
              _ => (bounds.min_z, bounds.max_z)
            }
          }
          None => (-0.5F, 0.5F)
        }
      None => (-0.5F, 0.5F)
    }
  } else if entity.shape == SHAPE_TORUS && axis == 1 {
    (-0.25F, 0.25F)
  } else {
    (-1.0F, 1.0F)
  }
}

///|
// the eight corners of an entity's box where it stands in the render frame:
// world x, y, z, then the same point in the camera's frame, six floats each
fn fit_corners(
  world : World,
  index : Int32,
  x : Float,
  y : Float,
  z : Float,
  frustum : Frustum,
  meshes : MeshStore?,
  fit : ShadowFit,
) -> Unit {
  let entity = world.entities[index]
  let block = fit.block
  write_trs_q(block, Vec3::zero(), entity.scale(), entity.rotation())
  let (low_x, high_x) = fit_local(entity, meshes, 0)
  let (low_y, high_y) = fit_local(entity, meshes, 1)
  let (low_z, high_z) = fit_local(entity, meshes, 2)
  let corners = fit.corners
  for corner in 0..<8 {
    let lx = if (corner & 1) == 1 { high_x } else { low_x }
    let ly = if (corner & 2) == 2 { high_y } else { low_y }
    let lz = if (corner & 4) == 4 { high_z } else { low_z }
    let wx = x + block[0] * lx + block[4] * ly + block[8] * lz
    let wy = y + block[1] * lx + block[5] * ly + block[9] * lz
    let wz = z + block[2] * lx + block[6] * ly + block[10] * lz
    let dx = wx - frustum.ex
    let dy = wy - frustum.ey
    let dz = wz - frustum.ez
    let at = corner * 6
    corners[at] = wx
    corners[at + 1] = wy
    corners[at + 2] = wz
    corners[at + 3] = view_dot(dx, dy, dz, frustum.rx, frustum.ry, frustum.rz)
    corners[at + 4] = view_dot(dx, dy, dz, frustum.ux, frustum.uy, frustum.uz)
    corners[at + 5] = view_dot(dx, dy, dz, frustum.fx, frustum.fy, frustum.fz)
  }
}

///|
// one polygon clipped by one plane of the camera's frame, a x + b y + c z + d
// at least zero inside: the points that stay and the crossings, written into
// the other buffer
fn fit_clip_plane(
  polygons : FixedArray[Float],
  from : Int32,
  length : Int32,
  to : Int32,
  a : Float,
  b : Float,
  c : Float,
  d : Float,
) -> Int32 {
  let mut count = 0
  for index in 0..<length {
    let next = if index + 1 == length { 0 } else { index + 1 }
    let p = from + index * 6
    let q = from + next * 6
    let dp = a * polygons[p + 3] + b * polygons[p + 4] + c * polygons[p + 5] + d
    let dq = a * polygons[q + 3] + b * polygons[q + 4] + c * polygons[q + 5] + d
    let inside_p = dp >= 0.0F
    let inside_q = dq >= 0.0F
    if inside_p {
      for axis in 0..<6 {
        polygons[to + count * 6 + axis] = polygons[p + axis]
      }
      count += 1
    }
    if inside_p != inside_q {
      let share = dp / (dp - dq)
      for axis in 0..<6 {
        polygons[to + count * 6 + axis] = polygons[p + axis] +
          (polygons[q + axis] - polygons[p + axis]) * share
      }
      count += 1
    }
  }
  count
}

///|
// the part of a box that lies in the camera's frame — inside its four sides
// and no further than `far` from the camera — as world points in the fit's
// points: how many. A camera looking straight up or down has no sides
fn fit_clip(frustum : Frustum, far : Float, fit : ShadowFit) -> Int32 {
  let polygons = fit.polygons
  let corners = fit.corners
  let points = fit.points
  let mut count = 0
  for face in 0..<6 {
    let mut length = 4
    for corner in 0..<4 {
      let index = fit_face(face, corner) * 6
      for axis in 0..<6 {
        polygons[corner * 6 + axis] = corners[index + axis]
      }
    }
    let mut flipped = false
    let sides = if frustum.upright { 4 } else { 0 }
    for side in 0..<(sides + 1) {
      let from = if flipped { FIT_POLYGON } else { 0 }
      let to = FIT_POLYGON - from
      if side == 0 {
        length = fit_clip_plane(
          polygons,
          from,
          length,
          to,
          -1.0F,
          0.0F,
          frustum.slope_x,
          0.0F,
        )
      } else if side == 1 {
        length = fit_clip_plane(
          polygons,
          from,
          length,
          to,
          1.0F,
          0.0F,
          frustum.slope_x,
          0.0F,
        )
      } else if side == 2 {
        length = fit_clip_plane(
          polygons,
          from,
          length,
          to,
          0.0F,
          -1.0F,
          frustum.slope_y,
          0.0F,
        )
      } else if side == 3 {
        length = fit_clip_plane(
          polygons,
          from,
          length,
          to,
          0.0F,
          1.0F,
          frustum.slope_y,
          0.0F,
        )
      } else {
        length = fit_clip_plane(
          polygons,
          from,
          length,
          to,
          0.0F,
          0.0F,
          -1.0F,
          far,
        )
      }
      flipped = !flipped
      if length == 0 {
        break
      }
    }
    let from = if flipped { FIT_POLYGON } else { 0 }
    for index in 0..<length {
      let p = from + index * 6
      points[count * 3] = polygons[p]
      points[count * 3 + 1] = polygons[p + 1]
      points[count * 3 + 2] = polygons[p + 2]
      count += 1
    }
  }
  count
}

///|
// are all eight corners of the fitted box inside the camera's sides and no
// further than `far`?
fn fit_whole(frustum : Frustum, far : Float, fit : ShadowFit) -> Bool {
  let corners = fit.corners
  for corner in 0..<8 {
    let at = corner * 6
    let cx = corners[at + 3]
    let cy = corners[at + 4]
    let cz = corners[at + 5]
    if cz > far {
      return false
    }
    if frustum.upright &&
      (
        cx - frustum.slope_x * cz > 0.0F ||
        -cx - frustum.slope_x * cz > 0.0F ||
        cy - frustum.slope_y * cz > 0.0F ||
        -cy - frustum.slope_y * cz > 0.0F
      ) {
      return false
    }
  }
  true
}

///|
// the nearest the fitted box comes to the camera's eye, along its axis
fn fit_nearest(fit : ShadowFit) -> Float {
  let mut nearest = 1.0e30F
  for corner in 0..<8 {
    let depth = fit.corners[corner * 6 + 5]
    if depth < nearest {
      nearest = depth
    }
  }
  nearest
}

///|
// the eight corners of the camera's frame between its near plane and `far`,
// noted into a set of extents
fn fit_slab(
  box : ShadowBox,
  frustum : Frustum,
  far : Float,
  extents : FixedArray[Float],
  base : Int32,
) -> Unit {
  let sides = if frustum.upright { 1.0F } else { 0.0F }
  for depth in [CAMERA_NEAR, far] {
    for side_x in [-1.0F, 1.0F] {
      for side_y in [-1.0F, 1.0F] {
        let reach_x = frustum.slope_x * depth * side_x * sides
        let reach_y = frustum.slope_y * depth * side_y * sides
        let x = frustum.ex +
          frustum.rx * reach_x +
          frustum.ux * reach_y +
          frustum.fx * depth
        let y = frustum.ey +
          frustum.ry * reach_x +
          frustum.uy * reach_y +
          frustum.fy * depth
        let z = frustum.ez +
          frustum.rz * reach_x +
          frustum.uz * reach_y +
          frustum.fz * depth
        let (vx, vy, deep) = fit_light(box, x, y, z)
        fit_note(extents, base, vx, vy, deep)
      }
    }
  }
}

///|
// a world point in the light's frame: across, across, and how deep in front
// of the light
fn fit_light(
  box : ShadowBox,
  x : Float,
  y : Float,
  z : Float,
) -> (Float, Float, Float) {
  let dx = x - box.ex
  let dy = y - box.ey
  let dz = z - box.ez
  (
    view_dot(dx, dy, dz, box.rx, box.ry, box.rz),
    view_dot(dx, dy, dz, box.ux, box.uy, box.uz),
    -view_dot(dx, dy, dz, box.zx, box.zy, box.zz),
  )
}

///|
// does the camera's eye stand inside the fitted box? A box no face of which
// the frame cuts is either out of the frame altogether or around the whole
// of it
fn fit_encloses(
  frustum : Frustum,
  fit : ShadowFit,
  world : World,
  index : Int32,
  meshes : MeshStore?,
  x : Float,
  y : Float,
  z : Float,
) -> Bool {
  let entity = world.entities[index]
  let block = fit.block
  let dx = frustum.ex - x
  let dy = frustum.ey - y
  let dz = frustum.ez - z
  for axis in 0..<3 {
    let bx = block[axis * 4]
    let by = block[axis * 4 + 1]
    let bz = block[axis * 4 + 2]
    let length = bx * bx + by * by + bz * bz
    let (low, high) = fit_local(entity, meshes, axis)
    if length < 1.0e-12F {
      if low > 0.0F || high < 0.0F {
        return false
      }
    } else {
      let along = (dx * bx + dy * by + dz * bz) / length
      if along < low || along > high {
        return false
      }
    }
  }
  true
}

///|
// the box a frame shows: fitted to what it draws. Every entity the frustum
// holds is a receiver, and the part of it the frame sees is what counts — a
// floor a hundred units across gives the piece in view. The box is as wide as
// that, and never wider than SHADOW_HALF: a view with more in it keeps the
// texel it always had and gives the near side of the scene the room, as a
// view with more in it than the box always had none outside twelve. The depth
// is the casters' and the receivers', not a fixed reach from the light
pub fn ShadowBox::fit(
  self : ShadowBox,
  world : World,
  places : FixedArray[Float],
  frustum : Frustum,
  meshes : MeshStore?,
  fit : ShadowFit,
  animated : FixedArray[Bool],
  epoch : Int32,
  reuse : Bool,
) -> ShadowBox {
  // a frame in the same frustum and the same light's frame, under the same
  // count of the changes that may have reached an entity, in which every
  // entity stands where it stood when the fit last ran its whole length and
  // no track moves it, has nothing left to fit: the box is the one that fit
  // made, and what it took of every entity is still what the frame reads.
  // Anything else is the whole fit again, never a guess. Both questions are
  // asked whatever `reuse` says: each remembers what it was asked about
  let frame_same = fit_frame_same(fit, frustum, self)
  let still = fit.same_epoch(epoch)
  fit.reused = 0
  if reuse && frame_same && still && fit.box_valid {
    let unchanged = fit_unchanged(fit, world, places, animated, meshes)
    if unchanged >= 0 {
      fit.reused = unchanged
      return fit.box
    }
  }
  // this frame's places are what the next one is asked about: the array is
  // the frame's own and nothing writes to it after this
  fit.places = places
  let radii = fit.radii
  let held = fit.held
  let live = fit.live
  let camera = fit.camera
  let light = fit.light
  // every entity's sphere and its place in both frames are taken once a
  // frame: the fit, the matter test and the depth read them and take nothing
  // again
  for index in 0..<world.used {
    let entity = world.entities[index]
    if entity.alive && entity.opacity_mode() != OPACITY_HIDDEN {
      let radius = world.entity_radius(index, meshes)
      radii[index] = radius
      live[index] = true
      let dx = places[index * 3] - frustum.ex
      let dy = places[index * 3 + 1] - frustum.ey
      let dz = places[index * 3 + 2] - frustum.ez
      let cx = view_dot(dx, dy, dz, frustum.rx, frustum.ry, frustum.rz)
      let cy = view_dot(dx, dy, dz, frustum.ux, frustum.uy, frustum.uz)
      let cz = view_dot(dx, dy, dz, frustum.fx, frustum.fy, frustum.fz)
      camera[index * 3] = cx
      camera[index * 3 + 1] = cy
      camera[index * 3 + 2] = cz
      held[index] = frustum.holds_camera(cx, cy, cz, radius)
      let lx = places[index * 3] - self.ex
      let ly = places[index * 3 + 1] - self.ey
      let lz = places[index * 3 + 2] - self.ez
      light[index * 3] = view_dot(lx, ly, lz, self.rx, self.ry, self.rz)
      light[index * 3 + 1] = view_dot(lx, ly, lz, self.ux, self.uy, self.uz)
      // the box looks down its own negative z: a point in front has negative vz
      light[index * 3 + 2] = -view_dot(lx, ly, lz, self.zx, self.zy, self.zz)
      if reuse && entity.shape == SHAPE_MESH {
        fit_bounds_keep(fit, index, meshes, entity.mesh_id)
      }
    } else {
      radii[index] = 0.0F
      held[index] = false
      live[index] = false
    }
  }
  let unfitted = ShadowBox::{
    ex: self.ex,
    ey: self.ey,
    ez: self.ez,
    rx: self.rx,
    ry: self.ry,
    rz: self.rz,
    ux: self.ux,
    uy: self.uy,
    uz: self.uz,
    zx: self.zx,
    zy: self.zy,
    zz: self.zz,
    aimed: self.aimed,
    cx: 0.0F,
    cy: 0.0F,
    half: SHADOW_HALF,
    near: SHADOW_NEAR,
    far: SHADOW_FAR,
    fitted: false,
  }
  if !self.aimed {
    fit.box = unfitted
    fit.box_valid = true
    return unfitted
  }
  let extents = fit.extents
  fit_reset(extents, 0)
  fit_reset(extents, 6)
  let corners = fit.corners
  let upright = frustum.upright
  let mut around = false
  for index in 0..<world.used {
    if !held[index] {
      continue
    }
    let radius = radii[index]
    let side_x = camera[index * 3]
    let side_y = camera[index * 3 + 1]
    let camera_depth = camera[index * 3 + 2]
    let vx = light[index * 3]
    let vy = light[index * 3 + 1]
    let depth = light[index * 3 + 2]
    // an upright camera measures how near the camera the place is; one looking
    // straight up or down has no near zone at all
    let near = !upright || camera_depth - radius <= SHADOW_FOCUS
    // a receiver that fills a quarter of the frame's angle and pokes out of the
    // frame is clipped to the part of it the frame sees. Every other one — an
    // orb, anything small, anything whole inside the frame — counts for its
    // whole sphere: no corner and no sine is taken for it
    let large = radius * 4.0F > camera_depth
    let inside = !large ||
      (
        camera_depth + radius <= SHADOW_FAR &&
        (
          !upright ||
          (
            side_x - frustum.slope_x * camera_depth <= -radius * frustum.side_x &&
            -side_x - frustum.slope_x * camera_depth <= -radius * frustum.side_x &&
            side_y - frustum.slope_y * camera_depth <= -radius * frustum.side_y &&
            -side_y - frustum.slope_y * camera_depth <= -radius * frustum.side_y
          )
        )
      )
    if world.entities[index].shape == SHAPE_ORB || inside {
      fit_note_sphere(extents, 0, vx, vy, depth, radius)
      if near {
        fit_note_sphere(extents, 6, vx, vy, depth, radius)
      }
      continue
    }
    let x = places[index * 3]
    let y = places[index * 3 + 1]
    let z = places[index * 3 + 2]
    fit_corners(world, index, x, y, z, frustum, meshes, fit)
    let whole = fit_whole(frustum, SHADOW_FAR, fit)
    let near_whole = fit_whole(frustum, SHADOW_FOCUS, fit)
    let noted = if whole {
      for corner in 0..<8 {
        let at = corner * 6
        let (cvx, cvy, cdepth) = fit_light(
          self,
          corners[at],
          corners[at + 1],
          corners[at + 2],
        )
        fit_note(extents, 0, cvx, cvy, cdepth)
      }
      true
    } else {
      let count = fit_clip(frustum, SHADOW_FAR, fit)
      for point in 0..<count {
        let at = point * 3
        let (cvx, cvy, cdepth) = fit_light(
          self,
          fit.points[at],
          fit.points[at + 1],
          fit.points[at + 2],
        )
        fit_note(extents, 0, cvx, cvy, cdepth)
      }
      count > 0
    }
    if !noted && fit_encloses(frustum, fit, world, index, meshes, x, y, z) {
      // the camera stands inside this one: the frame could show any of it
      around = true
    }
    if !upright || fit_nearest(fit) <= SHADOW_FOCUS {
      if near_whole {
        for corner in 0..<8 {
          let at = corner * 6
          let (cvx, cvy, cdepth) = fit_light(
            self,
            corners[at],
            corners[at + 1],
            corners[at + 2],
          )
          fit_note(extents, 6, cvx, cvy, cdepth)
        }
      } else {
        let count = fit_clip(frustum, SHADOW_FOCUS, fit)
        for point in 0..<count {
          let at = point * 3
          let (cvx, cvy, cdepth) = fit_light(
            self,
            fit.points[at],
            fit.points[at + 1],
            fit.points[at + 2],
          )
          fit_note(extents, 6, cvx, cvy, cdepth)
        }
      }
    }
  }
  if around {
    fit_slab(self, frustum, SHADOW_FAR, extents, 0)
    fit_slab(self, frustum, SHADOW_FOCUS, extents, 6)
  }
  if extents[5] < 0.5F {
    fit.box = unfitted
    fit.box_valid = true
    return unfitted
  }
  if extents[11] < 0.5F {
    // nothing within the near zone: what the frame shows is the near zone
    for slot in 0..<6 {
      extents[6 + slot] = extents[slot]
    }
  }
  let wide = extents[1] - extents[0]
  let high = extents[3] - extents[2]
  let span = if wide > high { wide } else { high }
  // half the span, and two texels of the box it makes either way
  let mut half = span * 0.5F * (1.0F + 1.0F / 255.0F)
  if half < SHADOW_FIT_MIN {
    half = SHADOW_FIT_MIN
  }
  // up to a sixty-fourth, so the texel is a negative power of two
  half = (half * 64.0F).ceil() / 64.0F
  if half > SHADOW_HALF {
    half = SHADOW_HALF
  }
  let texel = half * 2.0F / Float::from_int(SHADOW_SIZE)
  let centre_x = (extents[0] + extents[1]) * 0.5F
  let centre_y = (extents[2] + extents[3]) * 0.5F
  let cx = fit_centre(centre_x, extents[6], extents[7], half, texel)
  let cy = fit_centre(centre_y, extents[8], extents[9], half, texel)
  // the depth: the casters in front of what the frame shows, and its far side
  let mut far = extents[4] + texel * 2.0F
  let mut first = far
  let reach = half
  for index in 0..<world.used {
    if !live[index] {
      continue
    }
    let radius = radii[index]
    let vx = light[index * 3]
    let vy = light[index * 3 + 1]
    let side_x = vx - cx
    let side_y = vy - cy
    if side_x > reach + radius ||
      -side_x > reach + radius ||
      side_y > reach + radius ||
      -side_y > reach + radius {
      continue
    }
    let front = light[index * 3 + 2] - radius
    if front < first {
      first = front
    }
  }
  let near = if first - texel * 2.0F > SHADOW_NEAR {
    first - texel * 2.0F
  } else {
    SHADOW_NEAR
  }
  // a receiver behind the light's own plane has no box in front of it worth
  // naming: the box keeps its depth
  if far < near + texel * 4.0F {
    far = near + texel * 4.0F
  }
  let box = ShadowBox::{
    ex: self.ex,
    ey: self.ey,
    ez: self.ez,
    rx: self.rx,
    ry: self.ry,
    rz: self.rz,
    ux: self.ux,
    uy: self.uy,
    uz: self.uz,
    zx: self.zx,
    zy: self.zy,
    zz: self.zz,
    aimed: true,
    cx,
    cy,
    half,
    near,
    far,
    fitted: true,
  }
  fit.box = box
  fit.box_valid = true
  box
}

///|
// where the box's axis stands on one side: the centre of what the frame
// shows, slid onto what stands near the camera when that fits, and the centre
// of the near side alone when the near side is wider than the box. Always on
// the box's own texel grid, and never slid so far that the near side falls out
fn fit_centre(
  centre : Float,
  near_low : Float,
  near_high : Float,
  half : Float,
  texel : Float,
) -> Float {
  // the box [c - half, c + half] holds [near_low, near_high] while
  // near_high - half <= c <= near_low + half
  let low = ((near_high - half) / texel).ceil() * texel
  let high = ((near_low + half) / texel).floor() * texel
  if low > high {
    ((near_low + near_high) * 0.5F / texel + 0.5F).floor() * texel
  } else {
    let snapped = (centre / texel + 0.5F).floor() * texel
    if snapped < low {
      low
    } else if snapped > high {
      high
    } else {
      snapped
    }
  }
}

///|
// a lamp's shadow map, while lamp shadows are on: straight down from the
// lamp, a square of half-width `LAMP_SHADOW_FOCAL`'s inverse a unit down
pub struct LampCone {
  x : Float
  y : Float
  z : Float
}

///|
pub fn LampCone::holds(
  self : LampCone,
  x : Float,
  y : Float,
  z : Float,
  radius : Float,
) -> Bool {
  // the part of the sphere's height that lies between the map's near and far planes
  let top = self.y - LAMP_SHADOW_NEAR
  let bottom = self.y - LAMP_SHADOW_FAR
  let high = if y + radius < top { y + radius } else { top }
  let low = if y - radius > bottom { y - radius } else { bottom }
  if low > high {
    return false
  }
  // the cone is widest at the deepest of those heights, the sphere at its centre
  let reach = (self.y - low) / LAMP_SHADOW_FOCAL + radius
  let dx = (x - self.x).abs()
  let dz = (z - self.z).abs()
  dx <= reach && dz <= reach
}

///|
// a frame's view: the frustum, the shadow box, the shadow cones of the lamps
pub struct View {
  frustum : Frustum
  shadow : ShadowBox
  cones : FixedArray[LampCone]
}

///|
pub fn View::new(
  frustum : Frustum,
  shadow : ShadowBox,
  cones : FixedArray[LampCone],
) -> View {
  View::{ frustum, shadow, cones, }
}

///|
// the radius of the sphere around an entity's origin that holds its shape
// whatever its rotation: the box the shape fits in, turned into a sphere
pub fn World::entity_radius(
  self : World,
  index : Int32,
  meshes : MeshStore?,
) -> Float {
  let entity = self.entities[index]
  let scale = entity.scale()
  let mut largest = scale.x.abs()
  if scale.y.abs() > largest {
    largest = scale.y.abs()
  }
  if scale.z.abs() > largest {
    largest = scale.z.abs()
  }
  let largest = Float::from_int(largest) / 65536.0F
  if entity.shape == SHAPE_ORB {
    return largest
  }
  let half_x = local_half_extents(entity, meshes, 0)
  let half_y = local_half_extents(entity, meshes, 1)
  let half_z = local_half_extents(entity, meshes, 2)
  (half_x * half_x + half_y * half_y + half_z * half_z).sqrt() * largest
}

///|
// can this entity matter to the frame? What acts beyond its own surface is
// kept whatever the view: the particles of an emitter are its draw, a field
// and the space-time structure ride their entities
pub fn World::entity_matters(
  self : World,
  index : Int32,
  view : View,
  x : Float,
  y : Float,
  z : Float,
  radius : Float,
) -> Bool {
  if self.emitter(index).alive() ||
    self.scatter(index).alive() ||
    index == self.space_time_index() ||
    index == self.celestial_index() {
    return true
  }
  if view.frustum.holds(x, y, z, radius) {
    return true
  }
  if view.shadow.holds(x, y, z, radius) {
    return true
  }
  for cone in view.cones {
    if cone.holds(x, y, z, radius) {
      return true
    }
  }
  false
}

///|
// the view of one frame, read off the world: its camera and key light in the
// render frame, and the lamps' cones while lamp shadows are on. The places
// are the frame's, so a lamp sits where its holder stands. The shadow box is
// fitted again, whatever the frame before made of it
pub fn World::frame_view(
  self : World,
  places : FixedArray[Float],
  width : Int32,
  height : Int32,
  meshes : MeshStore?,
  fit : ShadowFit,
) -> View {
  self.frame_view_by(
    places,
    width,
    height,
    meshes,
    fit,
    FixedArray::make(0, false),
    0,
    false,
  )
}

///|
// the same view, in a frame that may take the shadow box the frame before
// made: `animated` names, per slot, the entities a tick may move (the slots
// the tracks name and what hangs from them), `epoch` is the host's count of
// the changes that may have reached an entity, and with `reuse` false the box
// is fitted again and the plan is the same
pub fn World::frame_view_kept(
  self : World,
  places : FixedArray[Float],
  width : Int32,
  height : Int32,
  meshes : MeshStore?,
  fit : ShadowFit,
  animated : FixedArray[Bool],
  epoch : Int32,
  reuse : Bool,
) -> View {
  self.frame_view_by(places, width, height, meshes, fit, animated, epoch, reuse)
}

///|
fn World::frame_view_by(
  self : World,
  places : FixedArray[Float],
  width : Int32,
  height : Int32,
  meshes : MeshStore?,
  fit : ShadowFit,
  animated : FixedArray[Bool],
  epoch : Int32,
  reuse : Bool,
) -> View {
  let cones = if self.lamp_shadows() > 0 {
    let cones = FixedArray::make(self.lamp_count(), LampCone::{
      x: 0.0F,
      y: 0.0F,
      z: 0.0F,
    })
    let mut found = 0
    for slot in 0..<self.used {
      if found < cones.length() && self.lamp(slot).alive() {
        cones[found] = LampCone::{
          x: places[slot * 3],
          y: places[slot * 3 + 1],
          z: places[slot * 3 + 2],
        }
        found += 1
      }
    }
    cones
  } else {
    FixedArray::make(0, LampCone::{ x: 0.0F, y: 0.0F, z: 0.0F, })
  }
  let frustum = Frustum::build(
    self.camera_position_framed(),
    self.camera_target_framed(),
    self.camera().focal(),
    width,
    height,
  )
  View::new(
    frustum,
    ShadowBox::build(self.light_position_framed()).fit(
      self, places, frustum, meshes, fit, animated, epoch, reuse,
    ),
    cones,
  )
}

///|
// where every entity's sphere sits in the render frame of an origin, read
// before a matrix is made for any entity's own sake (V2 work package 3.3 step
// 5): a root stands at its own position, which is the translation its matrix
// carries, the same float the same way; a child stands where its chain puts
// it, which takes the chain's matrices, written into the slots the caller
// keeps. Three floats per slot, and which slots had their matrix written on
// the way (frame_matrix writes any other)
pub fn World::frame_places(
  self : World,
  origin : Vec3L,
  matrices : FixedArray[Mat4],
) -> (FixedArray[Float], FixedArray[Bool]) {
  let places = FixedArray::make(self.used * 3, 0.0F)
  let done = FixedArray::make(self.used, false)
  for index in 0..<self.used {
    let entity = self.entities[index]
    if entity.alive {
      if entity.parent_id == 0 {
        let at = entity.position.offset(origin)
        places[index * 3] = fixed_float(at.x)
        places[index * 3 + 1] = fixed_float(at.y)
        places[index * 3 + 2] = fixed_float(at.z)
      } else {
        if !done[index] {
          ignore(write_evaluate(self, index, 0, matrices, done, origin))
        }
        let placed = matrices[index].values
        places[index * 3] = placed[12]
        places[index * 3 + 1] = placed[13]
        places[index * 3 + 2] = placed[14]
      }
    }
  }
  (places, done)
}

///|
// the matrix of one entity for the frame, in its slot: written now unless the
// places already wrote it (a child, and the chain it hangs from). A root that
// nothing hung from is the one frame_places left out
pub fn World::frame_matrix(
  self : World,
  index : Int32,
  origin : Vec3L,
  matrices : FixedArray[Mat4],
  written : FixedArray[Bool],
) -> Unit {
  if !written[index] {
    ignore(write_evaluate(self, index, 0, matrices, written, origin))
  }
}

///|
// for every slot: does the entity drawn there matter to the frame? Its sphere
// sits where frame_places put it, as wide as its shape at its largest scale
pub fn World::frame_matters_at(
  self : World,
  places : FixedArray[Float],
  view : View,
  meshes : MeshStore?,
) -> FixedArray[Bool] {
  let radii = FixedArray::make(self.used, 0.0F)
  for index in 0..<self.used {
    let entity = self.entities[index]
    if entity.alive && entity.opacity_mode() != OPACITY_HIDDEN {
      radii[index] = self.entity_radius(index, meshes)
    }
  }
  self.frame_matters_by(places, view, radii)
}

///|
// the same, from the radii the frame's fit already took of every entity
// (ShadowFit::radii): the frame asks once
pub fn World::frame_matters_by(
  self : World,
  places : FixedArray[Float],
  view : View,
  radii : FixedArray[Float],
) -> FixedArray[Bool] {
  let matters = FixedArray::make(self.used, false)
  for index in 0..<self.used {
    let entity = self.entities[index]
    if entity.alive && entity.opacity_mode() != OPACITY_HIDDEN {
      matters[index] = self.entity_matters(
        index,
        view,
        places[index * 3],
        places[index * 3 + 1],
        places[index * 3 + 2],
        radii[index],
      )
    }
  }
  matters
}

///|
pub fn World::frame_matters(
  self : World,
  matrices : FixedArray[Mat4],
  view : View,
  meshes : MeshStore?,
) -> FixedArray[Bool] {
  let places = FixedArray::make(self.used * 3, 0.0F)
  for index in 0..<self.used {
    let values = matrices[index].values
    places[index * 3] = values[12]
    places[index * 3 + 1] = values[13]
    places[index * 3 + 2] = values[14]
  }
  self.frame_matters_at(places, view, meshes)
}

///|

///|
// The blocks of a mesh's index buffer that a class of a frame's passes draws
// (mesh_clusters.mbt makes them; GM-15). A block leaves no fragment in a pass
// when the sphere that holds it lies wholly outside what the pass projects,
// grown by a skin for the rounding of the frame and for what a pass moves by
// itself. Nothing here is made per draw or per block: the frame's fit took
// every draw's place in the camera's frame and in the light's once, the skin
// is made once a frame, and the sides go into a scratch of floats. A draw is
// read by its blocks for the sides alone a block of it can lie past, which are
// usually one

///|
// the skin every block wears: the rounding of a place taken from the mesh's
// own frame into the render frame, a sixtieth of a pixel at arm's length
const CLUSTER_SKIN : Float = 0.00390625F

///|
// how far past a side a block of a draw that has none can lie: not at all,
// wherever its sphere stands
pub const CLUSTER_NO_BLOCKS : Float = -1.0e30F

///|
// how far a vertex may stand from the place its mesh gives it, in the passes
// that look through the camera: a still's jitter and an outline move it by
// pixels, the lens by the aperture times its distance from the focus. Made
// once a frame; the pixels are a draw's own
pub struct ClusterSkin {
  // the width of a pixel a unit down the camera's axis, on the wider of the frame's two sides
  pixel : Float
  // the aperture's reach a unit from the focus, on the wider side: 0 while the lens is off
  lens : Float
  focus : Float
}

///|
// no pixel and no lens: the skin of the passes that look through the light
pub fn ClusterSkin::plain() -> ClusterSkin {
  ClusterSkin::{ pixel: 0.0F, lens: 0.0F, focus: 1.0F, }
}

///|
// the skin of a block whose vertices may move `pixels` pixels, at a depth
fn ClusterSkin::at(self : ClusterSkin, depth : Float, pixels : Float) -> Float {
  let mut skin = CLUSTER_SKIN
  if depth > 0.0F {
    skin += self.pixel * pixels * depth
  }
  skin + self.lens * (depth - self.focus).abs()
}

///|
// the skin of a frame for the passes that look through the camera: `height` is
// the frame's height in pixels, `aperture` and `focus` the lens in world units.
// A camera without a frame draws everything, so its skin is none
pub fn Frustum::cluster_skin(
  self : Frustum,
  height : Int32,
  aperture : Float,
  focus : Float,
) -> ClusterSkin {
  if !self.upright {
    return ClusterSkin::plain()
  }
  let mut aspect = self.slope_x / self.slope_y
  if aspect < 1.0F {
    aspect = 1.0F
  }
  ClusterSkin::{
    pixel: 2.0F * self.slope_y * aspect / Float::from_int(height),
    lens: if aperture > 0.0F {
      aperture * aspect / focus
    } else {
      0.0F
    },
    focus,
  }
}

///|
pub fn View::cluster_skin(
  self : View,
  height : Int32,
  aperture : Float,
  focus : Float,
) -> ClusterSkin {
  self.frustum.cluster_skin(height, aperture, focus)
}

///|
// How a draw stands for the passes that look through the camera by its own
// sphere, grown by the skin: 0 for every block, -1 for none of it, and
// otherwise a side's bit for each of the frustum's sides a block of its mesh
// can lie past — the near plane's 1, the far plane's 2, the right's 4, the
// left's 8, the top's 16, the bottom's 32 —, which are the sides its blocks
// are read by: a side without its bit has no block past it, whatever the
// blocks are. `vx`, `vy`, `vz` is the draw's place in the camera's frame and
// `held` whether the frustum holds its sphere ungrown, both as the frame's fit
// took them; `margin` is how far past a side through the place a block of the
// mesh can lie (`Entity::cluster_margin`), so a block lies wholly past a side
// only where the place stands closer to it than that
pub fn Frustum::cluster_whole(
  self : Frustum,
  held : Bool,
  vx : Float,
  vy : Float,
  vz : Float,
  radius : Float,
  skin : ClusterSkin,
  pixels : Float,
  margin : Float,
) -> Int32 {
  if !self.upright {
    return 0
  }
  let pad = skin.at(vz, pixels)
  let grown = radius + pad
  if self.encloses_camera(vx, vy, vz, grown) {
    return 0
  }
  if !held && !self.holds_camera(vx, vy, vz, grown) {
    return -1
  }
  // a side the place stands within a block's reach of: the skin is the blocks'
  // too, and each side's reach is in its own units
  let room = margin + pad
  let room_x = room * self.side_x
  let room_y = room * self.side_y
  let across = self.slope_x * vz
  let rise = self.slope_y * vz
  let mut sides = 0
  if vz - CAMERA_NEAR < room {
    sides = sides | 1
  }
  if CAMERA_FAR - vz < room {
    sides = sides | 2
  }
  if across - vx < room_x {
    sides = sides | 4
  }
  if vx + across < room_x {
    sides = sides | 8
  }
  if rise - vy < room_y {
    sides = sides | 16
  }
  if vy + rise < room_y {
    sides = sides | 32
  }
  sides
}

///|
// the same for a view: the frustum's reading
pub fn View::cluster_whole(
  self : View,
  held : Bool,
  vx : Float,
  vy : Float,
  vz : Float,
  radius : Float,
  skin : ClusterSkin,
  pixels : Float,
  margin : Float,
) -> Int32 {
  self.frustum.cluster_whole(held, vx, vy, vz, radius, skin, pixels, margin)
}

///|
// How far past a side through a draw's place one of the blocks of its mesh can
// lie, in world units: a block's centre stands no further from the mesh's
// origin than its farthest (`span`, in the mesh's own frame) and its sphere
// reaches at least its narrowest (`least`). A root's matrix is its own, so its
// scales bound both, the largest the one and the smallest the other (a child's
// place is a chain's: `cluster_chain_margin`). A draw without blocks: none of
// it can lie past a side
pub fn Entity::cluster_margin(
  self : Entity,
  blocks : Int32,
  span : Float,
  least : Float,
) -> Float {
  if blocks <= 0 {
    return CLUSTER_NO_BLOCKS
  }
  let scale = self.scale
  let mut largest = scale.x.abs()
  let mut smallest = largest
  if scale.y.abs() > largest {
    largest = scale.y.abs()
  }
  if scale.y.abs() < smallest {
    smallest = scale.y.abs()
  }
  if scale.z.abs() > largest {
    largest = scale.z.abs()
  }
  if scale.z.abs() < smallest {
    smallest = scale.z.abs()
  }
  (Float::from_int(largest) * span - Float::from_int(smallest) * least) /
  65536.0F
}

///|
// the margin of a draw whose place a chain put there: its matrix is the
// chain's, and no scale of its own bounds what the chain makes of its blocks,
// so a block's centre can stand as far out as the farthest times the widest
// the matrix makes anything (`cluster_reach`), and its width is not taken off
pub fn cluster_chain_margin(matrix : Mat4, span : Float) -> Float {
  cluster_reach(matrix.values) * span
}

///|
// the key light's shadow box for a sphere already read in the light's frame,
// its centre from the box's own: is any part of it inside?
fn ShadowBox::holds_light(
  self : ShadowBox,
  side_x : Float,
  side_y : Float,
  depth : Float,
  radius : Float,
) -> Bool {
  let reach = self.half + radius
  if side_x > reach || -side_x > reach || side_y > reach || -side_y > reach {
    return false
  }
  depth >= self.near - radius && depth <= self.far + radius
}

///|
// the same sphere wholly inside the box
fn ShadowBox::encloses_light(
  self : ShadowBox,
  side_x : Float,
  side_y : Float,
  depth : Float,
  radius : Float,
) -> Bool {
  let reach = self.half - radius
  if side_x > reach || -side_x > reach || side_y > reach || -side_y > reach {
    return false
  }
  depth - radius >= self.near && depth + radius <= self.far
}

///|
// How a draw stands for the passes that look through the light by its own
// sphere, grown by the rounding: 0 for every block, -1 for none of it, and
// otherwise a side's bit for each of the key light's shadow box's sides a block
// of its mesh can lie past — across, its negative side's 1 and its positive
// side's 2; up, its negative side's 4 and its positive side's 8; depth, the
// near 16 and the far 32, each the side `ShadowBox::pull` takes in its place —,
// which are the sides its blocks are read by. What casts is held by the box and by the lamps'
// cones together, and a cone is not read by sides: a draw a cone alone holds is
// read by the box's sides as it stands. `side_x`, `side_y` and `depth` are the
// draw's place in the light's frame, as the frame's fit took it, and (x, y, z)
// where it stands in the render frame; `margin` is how far past a side through
// the place a block of its mesh can lie
pub fn View::cluster_casts(
  self : View,
  side_x : Float,
  side_y : Float,
  depth : Float,
  x : Float,
  y : Float,
  z : Float,
  radius : Float,
  margin : Float,
) -> Int32 {
  let box = self.shadow
  if !box.aimed {
    return 0
  }
  let grown = radius + CLUSTER_SKIN
  let across = side_x - box.cx
  let rise = side_y - box.cy
  if box.encloses_light(across, rise, depth, grown) {
    return 0
  }
  if !box.holds_light(across, rise, depth, grown) {
    let mut cast = false
    for cone in self.cones {
      if cone.holds(x, y, z, grown) {
        cast = true
        break
      }
    }
    if !cast {
      return -1
    }
  }
  // each side by the place's own distance to it: a big draw reaches past both
  // sides of an axis at once
  let room = margin + CLUSTER_SKIN
  let mut sides = 0
  if across + box.half < room {
    sides = sides | 1
  }
  if box.half - across < room {
    sides = sides | 2
  }
  if rise + box.half < room {
    sides = sides | 4
  }
  if box.half - rise < room {
    sides = sides | 8
  }
  if depth - box.near < room {
    sides = sides | 16
  }
  if box.far - depth < room {
    sides = sides | 32
  }
  sides
}

///|
// six floats a side, taken back through a draw's matrix into a scratch: its
// normal and its offset in the mesh's own frame (the half-space `n · x + d >= 0`
// of the render frame asks `n' · c + d'` of a place there), how far along the
// normal a unit sphere about a place in the mesh's frame reaches once the
// matrix has taken it to the render frame, and the normal's own length there
// (a skin given in the render frame is this much of a skin on this side). A
// sphere of radius r about c is past the side when `n' · c + d'` is below
// `-r · reach`: exact for any matrix, a stretch or a chain of them — the
// sphere becomes an ellipsoid, and this is how far it reaches along the
// side's normal
pub const CLUSTER_PLANE_FLOATS : Int32 = 6

///|
// where the shadow box's sides stand in the scratch, after the camera's six
pub const CLUSTER_CAMERA_PLANES : Int32 = 6

///|
// every side of a class: what a reading asks of a draw whose sides are unknown
pub const CLUSTER_ALL_SIDES : Int32 = 63

///|
// a side taken back through the matrix into its place in the scratch, when it
// is one of `sides` (a side's bit is its place in its class, from `from`)
fn pull_plane(
  values : FixedArray[Float],
  nx : Float,
  ny : Float,
  nz : Float,
  d : Float,
  out : FixedArray[Float],
  from : Int32,
  side : Int32,
  sides : Int32,
) -> Unit {
  if ((sides >> side) & 1) == 0 {
    return
  }
  // the normal through the transpose: a row of it is a column of the matrix
  let px = values[0] * nx + values[1] * ny + values[2] * nz
  let py = values[4] * nx + values[5] * ny + values[6] * nz
  let pz = values[8] * nx + values[9] * ny + values[10] * nz
  let base = (from + side) * CLUSTER_PLANE_FLOATS
  out[base] = px
  out[base + 1] = py
  out[base + 2] = pz
  out[base + 3] = d + nx * values[12] + ny * values[13] + nz * values[14]
  out[base + 4] = (px * px + py * py + pz * pz).sqrt()
  out[base + 5] = (nx * nx + ny * ny + nz * nz).sqrt()
}

///|
// is the sphere wholly past one of the class's sides `sides` names, in the
// scratch from `from`?
fn pulled_past(
  planes : FixedArray[Float],
  from : Int32,
  sides : Int32,
  cx : Float,
  cy : Float,
  cz : Float,
  radius : Float,
  skin : Float,
) -> Bool {
  let mut side = 0
  while side < CLUSTER_CAMERA_PLANES {
    if ((sides >> side) & 1) == 1 {
      let base = (from + side) * CLUSTER_PLANE_FLOATS
      if planes[base] * cx +
        planes[base + 1] * cy +
        planes[base + 2] * cz +
        planes[base + 3] <
        -(radius * planes[base + 4] + skin * planes[base + 5]) {
        return true
      }
    }
    side += 1
  }
  false
}

///|
// the camera's sides through a matrix, the ones `sides` names: the near and
// the far plane, and the four that pass through the eye. A camera with no
// frame has none: nothing is outside it
fn Frustum::pull(
  self : Frustum,
  values : FixedArray[Float],
  out : FixedArray[Float],
  sides : Int32,
) -> Unit {
  if !self.upright {
    return
  }
  let from = 0
  let ex = self.fx * self.ex + self.fy * self.ey + self.fz * self.ez
  let rx = self.rx * self.ex + self.ry * self.ey + self.rz * self.ez
  let ux = self.ux * self.ex + self.uy * self.ey + self.uz * self.ez
  pull_plane(
    values,
    self.fx,
    self.fy,
    self.fz,
    -ex - CAMERA_NEAR,
    out,
    from,
    0,
    sides,
  )
  pull_plane(
    values,
    -self.fx,
    -self.fy,
    -self.fz,
    ex + CAMERA_FAR,
    out,
    from,
    1,
    sides,
  )
  // right: x = slope * z through the eye; left: x = -slope * z
  let sx = self.slope_x
  pull_plane(
    values,
    sx * self.fx - self.rx,
    sx * self.fy - self.ry,
    sx * self.fz - self.rz,
    -(sx * ex - rx),
    out,
    from,
    2,
    sides,
  )
  pull_plane(
    values,
    self.rx + sx * self.fx,
    self.ry + sx * self.fy,
    self.rz + sx * self.fz,
    -(rx + sx * ex),
    out,
    from,
    3,
    sides,
  )
  let sy = self.slope_y
  pull_plane(
    values,
    sy * self.fx - self.ux,
    sy * self.fy - self.uy,
    sy * self.fz - self.uz,
    -(sy * ex - ux),
    out,
    from,
    4,
    sides,
  )
  pull_plane(
    values,
    self.ux + sy * self.fx,
    self.uy + sy * self.fy,
    self.uz + sy * self.fz,
    -(ux + sy * ex),
    out,
    from,
    5,
    sides,
  )
}

///|
// the shadow box's sides through a matrix, the ones `sides` names: across and
// up in the light's frame, about the box's own axis, and how near and how far
// it reaches
fn ShadowBox::pull(
  self : ShadowBox,
  values : FixedArray[Float],
  out : FixedArray[Float],
  sides : Int32,
) -> Unit {
  if !self.aimed {
    return
  }
  let from = CLUSTER_CAMERA_PLANES
  let rx = self.rx * self.ex + self.ry * self.ey + self.rz * self.ez
  let ux = self.ux * self.ex + self.uy * self.ey + self.uz * self.ez
  let zx = self.zx * self.ex + self.zy * self.ey + self.zz * self.ez
  let reach = self.half - self.cx
  pull_plane(
    values,
    self.rx,
    self.ry,
    self.rz,
    -rx + reach,
    out,
    from,
    0,
    sides,
  )
  pull_plane(
    values,
    -self.rx,
    -self.ry,
    -self.rz,
    rx + self.half + self.cx,
    out,
    from,
    1,
    sides,
  )
  let reach = self.half - self.cy
  pull_plane(
    values,
    self.ux,
    self.uy,
    self.uz,
    -ux + reach,
    out,
    from,
    2,
    sides,
  )
  pull_plane(
    values,
    -self.ux,
    -self.uy,
    -self.uz,
    ux + self.half + self.cy,
    out,
    from,
    3,
    sides,
  )
  // a point in front has negative z in the light's frame
  pull_plane(
    values,
    -self.zx,
    -self.zy,
    -self.zz,
    zx - self.near,
    out,
    from,
    4,
    sides,
  )
  pull_plane(
    values,
    self.zx,
    self.zy,
    self.zz,
    -zx + self.far,
    out,
    from,
    5,
    sides,
  )
}

///|
// the sides a class of passes looks through, taken back through a matrix into
// `planes`, those of `sides`
fn View::pull(
  self : View,
  matrix : Mat4,
  class : Int32,
  planes : FixedArray[Float],
  sides : Int32,
) -> Unit {
  if class == CLUSTER_VIEW {
    self.frustum.pull(matrix.values, planes, sides)
  } else {
    self.shadow.pull(matrix.values, planes, sides)
  }
}

///|
// how wide a matrix makes a sphere: the root of the sum of the squares of its
// three columns, which no stretch of it exceeds. Loose by up to the root of
// three, so it is taken for the lamps' cones alone, whose test is not by sides
fn cluster_reach(values : FixedArray[Float]) -> Float {
  let mut reach = 0.0F
  for index in 0..<11 {
    if index != 3 && index != 7 {
      reach += values[index] * values[index]
    }
  }
  reach.sqrt()
}

///|
// Which blocks of a mesh a class of passes draws, the mesh placed by `matrix`:
// 0 for every block, -1 for none, and otherwise how many runs `runs` holds, as
// (first block, block count) pairs in the order of the index buffer, so that a
// draw of them in that order is the draw it always made less the rest. `sides`
// names, a bit a side, the sides the blocks are read by (`cluster_whole` and
// `cluster_casts` answer them; `CLUSTER_ALL_SIDES` reads by every side): a side
// not named has no block past it, whatever the blocks are, so it is neither
// taken back nor asked. `planes` is scratch for the sides taken back through
// the matrix. The view's skin is read at every block's own depth. More runs
// than `runs` holds is every block: a draw call a run costs more than the
// triangles it would spare
pub fn cluster_runs(
  spheres : FixedArray[Float],
  blocks : Int32,
  matrix : Mat4,
  view : View,
  class : Int32,
  sides : Int32,
  skin : ClusterSkin,
  pixels : Float,
  runs : FixedArray[Int32],
  planes : FixedArray[Float],
) -> Int32 {
  let values = matrix.values
  let frustum = view.frustum
  let casting = class == CLUSTER_CAST
  let from = if casting { CLUSTER_CAMERA_PLANES } else { 0 }
  // a camera with no frame and an unaimed box have no sides: nothing is outside them
  let sided = if casting { view.shadow.aimed } else { frustum.upright }
  if sided {
    view.pull(matrix, class, planes, sides)
  }
  // the lamps' cones are read by what casts alone
  let cones = view.cones
  let lamps = casting && cones.length() > 0
  let reach = if lamps { cluster_reach(values) } else { 1.0F }
  let limit = runs.length() / 2
  let mut count = 0
  let mut open = -1
  for block in 0..<blocks {
    let base = block * 4
    let cx = spheres[base]
    let cy = spheres[base + 1]
    let cz = spheres[base + 2]
    let radius = spheres[base + 3]
    let mut held = true
    if sided {
      if casting {
        held = !pulled_past(
          planes,
          from,
          sides,
          cx,
          cy,
          cz,
          radius,
          CLUSTER_SKIN,
        )
        if !held && lamps {
          let x = values[0] * cx + values[4] * cy + values[8] * cz + values[12]
          let y = values[1] * cx + values[5] * cy + values[9] * cz + values[13]
          let z = values[2] * cx + values[6] * cy + values[10] * cz + values[14]
          for cone in cones {
            if cone.holds(x, y, z, radius * reach + CLUSTER_SKIN) {
              held = true
              break
            }
          }
        }
      } else {
        // the block's centre where the draw's matrix takes it, and its depth
        let x = values[0] * cx + values[4] * cy + values[8] * cz + values[12]
        let y = values[1] * cx + values[5] * cy + values[9] * cz + values[13]
        let z = values[2] * cx + values[6] * cy + values[10] * cz + values[14]
        let depth = view_dot(
          x - frustum.ex,
          y - frustum.ey,
          z - frustum.ez,
          frustum.fx,
          frustum.fy,
          frustum.fz,
        )
        held = !pulled_past(
          planes,
          from,
          sides,
          cx,
          cy,
          cz,
          radius,
          skin.at(depth, pixels),
        )
      }
    }
    if held {
      if open < 0 {
        if count == limit {
          return 0
        }
        open = count
        runs[count * 2] = block
        runs[count * 2 + 1] = 0
        count += 1
      }
      runs[open * 2 + 1] += 1
    } else {
      open = -1
    }
  }
  if count == 0 {
    -1
  } else if count == 1 && runs[0] == 0 && runs[1] == blocks {
    0
  } else {
    count
  }
}
