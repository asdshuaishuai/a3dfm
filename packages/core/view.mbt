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
  let vx = view_dot(dx, dy, dz, self.rx, self.ry, self.rz)
  let vy = view_dot(dx, dy, dz, self.ux, self.uy, self.uz)
  let vz = view_dot(dx, dy, dz, self.fx, self.fy, self.fz)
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
// the key light's shadow box: the light looking at the render origin, as
// `light_view_projection` places it on both backends. A caster outside it is
// clipped by the projection, so it leaves no texel: leaving it out of the
// plan changes no shadow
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
  ShadowBox::{ ex, ey, ez, rx, ry, rz, ux, uy, uz, zx, zy, zz, aimed, }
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
  let vx = view_dot(dx, dy, dz, self.rx, self.ry, self.rz)
  let vy = view_dot(dx, dy, dz, self.ux, self.uy, self.uz)
  let reach = SHADOW_HALF + radius
  if vx > reach || -vx > reach || vy > reach || -vy > reach {
    return false
  }
  // the box looks down its own negative z: a point in front has negative vz
  let depth = -view_dot(dx, dy, dz, self.zx, self.zy, self.zz)
  depth >= SHADOW_NEAR - radius && depth <= SHADOW_FAR + radius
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
// are the frame's, so a lamp sits where its holder stands
pub fn World::frame_view(
  self : World,
  places : FixedArray[Float],
  width : Int32,
  height : Int32,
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
  View::new(
    Frustum::build(
      self.camera_position_framed(),
      self.camera_target_framed(),
      self.camera().focal(),
      width,
      height,
    ),
    ShadowBox::build(self.light_position_framed()),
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
        self.entity_radius(index, meshes),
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
