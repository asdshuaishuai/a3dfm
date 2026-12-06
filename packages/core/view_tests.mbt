///|
fn view_place(x : Float, y : Float, z : Float) -> Vec3 {
  Vec3::{
    x: (x * 65536.0F).to_int(),
    y: (y * 65536.0F).to_int(),
    z: (z * 65536.0F).to_int(),
  }
}

///|
fn view_near(actual : Float, expected : Float, tolerance : Float) -> Bool {
  (actual - expected).abs() < tolerance
}

///|
fn view_frustum(eye : Vec3, target : Vec3) -> Frustum {
  Frustum::build(eye, target, CAMERA_FOCAL, FRAME_WIDTH, FRAME_HEIGHT)
}

///|
test "view: the frustum holds what the camera projects, and nothing behind it or past its far plane" {
  let frustum = view_frustum(
    view_place(0.0F, 0.0F, 6.0F),
    view_place(0.0F, 0.0F, 0.0F),
  )
  assert_true(frustum.upright)
  // the origin is six in front of the camera
  assert_true(frustum.holds(0.0F, 0.0F, 0.0F, 0.5F))
  assert_false(frustum.holds(0.0F, 0.0F, 8.0F, 0.5F))
  // the far plane is 200 out: a sphere reaching back inside it stays
  assert_false(frustum.holds(0.0F, 0.0F, -195.0F, 0.5F))
  assert_true(frustum.holds(0.0F, 0.0F, -195.0F, 6.0F))
  // at the origin's depth the frame is 4.44 high and 7.11 wide: a focal of
  // 1.35 on a frame of 768 by 480
  assert_true(frustum.holds(7.0F, 0.0F, 0.0F, 0.0F))
  assert_false(frustum.holds(7.3F, 0.0F, 0.0F, 0.0F))
  assert_true(frustum.holds(7.3F, 0.0F, 0.0F, 0.5F))
  assert_true(frustum.holds(0.0F, 4.3F, 0.0F, 0.0F))
  assert_false(frustum.holds(0.0F, 4.6F, 0.0F, 0.0F))
  assert_true(frustum.holds(-3.0F, -2.0F, 0.0F, 0.25F))
  // a sphere the camera stands in is never out, a point on the eye is
  assert_true(frustum.holds(0.25F, 0.0F, 6.0F, 2.0F))
  assert_false(frustum.holds(0.0F, 0.0F, 6.0F, 0.01F))
  assert_true(frustum.holds(0.0F, 0.0F, 5.9F, 0.2F))
}

///|
test "view: a camera looking straight down has no frame, and nothing is outside it" {
  let frustum = view_frustum(
    view_place(0.0F, 6.0F, 0.0F),
    view_place(0.0F, 0.0F, 0.0F),
  )
  assert_false(frustum.upright)
  assert_true(frustum.holds(50.0F, 0.0F, 0.0F, 0.0F))
}

///|
test "view: the shadow box is the light's own view of the render origin, as deep and as wide as its map" {
  let box = ShadowBox::build(view_place(0.0F, 8.0F, 4.0F))
  assert_true(box.aimed)
  // the render origin, and the axis the light looks along, twenty down it
  assert_true(box.holds(0.0F, 0.0F, 0.0F, 0.0F))
  assert_true(box.holds(0.0F, -9.89F, -4.94F, 0.0F))
  // forty down it at the most: a sphere reaching back to forty stays
  assert_false(box.holds(0.0F, -28.67F, -14.34F, 0.0F))
  assert_true(box.holds(0.0F, -28.67F, -14.34F, 2.0F))
  // behind the light
  assert_false(box.holds(0.0F, 8.45F, 4.22F, 0.0F))
  // twelve either side of the axis
  assert_true(box.holds(11.5F, 0.0F, 0.0F, 0.0F))
  assert_false(box.holds(12.5F, 0.0F, 0.0F, 0.0F))
  assert_true(box.holds(12.5F, 0.0F, 0.0F, 1.0F))
  // a light standing on the render origin looks at nothing: nothing is outside
  let none = ShadowBox::build(view_place(0.0F, 0.0F, 0.0F))
  assert_false(none.aimed)
  assert_true(none.holds(50.0F, 0.0F, 0.0F, 0.0F))
}

///|
test "view: a lamp's shadow cone is its map seen from the lamp, straight down" {
  let cone = LampCone::{ x: 0.0F, y: 4.0F, z: 0.0F, }
  // four down, the map is 14.9 wide either side of the lamp
  assert_true(cone.holds(0.0F, 0.0F, 0.0F, 0.0F))
  assert_true(cone.holds(14.0F, 0.0F, 0.0F, 0.0F))
  assert_false(cone.holds(16.0F, 0.0F, 0.0F, 0.0F))
  assert_true(cone.holds(16.0F, 0.0F, 0.0F, 2.0F))
  // above the lamp, and past the map's far plane
  assert_false(cone.holds(0.0F, 5.0F, 0.0F, 0.5F))
  assert_true(cone.holds(0.0F, 3.5F, 0.0F, 0.25F))
  assert_false(cone.holds(0.0F, -29.0F, 0.0F, 0.5F))
  assert_true(cone.holds(0.0F, -27.0F, 0.0F, 0.5F))
}

///|
test "view: an entity's radius is the sphere of the box its shape fits in, at its largest scale" {
  let world = World::new()
  world.reset(3U)
  let unit = Vec3::{ x: ONE, y: ONE, z: ONE, }
  let cube = world.spawn_at(
    SHAPE_CUBE,
    spot(0, 0, 0),
    unit,
    Vec3::zero(),
    0x808080,
  )
  let tall = world.spawn_at(
    SHAPE_CUBE,
    spot(4 * ONE, 0, 0),
    Vec3::{ x: ONE, y: 2 * ONE, z: 3 * ONE, },
    Vec3::zero(),
    0x808080,
  )
  let orb = world.spawn_at(
    SHAPE_ORB,
    spot(8 * ONE, 0, 0),
    Vec3::{ x: 2 * ONE, y: ONE, z: ONE, },
    Vec3::zero(),
    0x808080,
  )
  let torus = world.spawn_at(
    SHAPE_TORUS,
    spot(-4 * ONE, 0, 0),
    unit,
    Vec3::zero(),
    0x808080,
  )
  let cylinder = world.spawn_at(
    SHAPE_CYLINDER,
    spot(-8 * ONE, 0, 0),
    unit,
    Vec3::zero(),
    0x808080,
  )
  // spawn_at answers with an id; the stores are indexed by slot
  let cube = world.index_of(cube)
  let tall = world.index_of(tall)
  let orb = world.index_of(orb)
  let torus = world.index_of(torus)
  let cylinder = world.index_of(cylinder)
  let three = 1.7320508F
  assert_true(view_near(world.entity_radius(cube, None), three, 0.0001F))
  assert_true(view_near(world.entity_radius(tall, None), 3.0F * three, 0.0003F))
  assert_true(view_near(world.entity_radius(orb, None), 2.0F, 0.0001F))
  assert_true(view_near(world.entity_radius(torus, None), 1.4361407F, 0.0001F))
  assert_true(view_near(world.entity_radius(cylinder, None), three, 0.0001F))
}

///|
test "view: what acts beyond its surface is kept whatever the view, and the rest is kept by its sphere" {
  let world = World::new()
  world.reset(5U)
  let unit = Vec3::{ x: ONE, y: ONE, z: ONE, }
  // beside the shadow box and behind the camera: out of the frame, out of the box
  let side = world.spawn_at(
    SHAPE_CUBE,
    spot(12 * ONE, 0, 19 * ONE / 2),
    unit,
    Vec3::zero(),
    0x808080,
  )
  let near = world.spawn_at(
    SHAPE_CUBE,
    spot(0, 0, 0),
    unit,
    Vec3::zero(),
    0x808080,
  )
  // out of the frame, in the shadow box
  let behind = world.spawn_at(
    SHAPE_ORB,
    spot(4 * ONE, 0, 4 * ONE),
    unit,
    Vec3::zero(),
    0x808080,
  )
  let nozzle = world.spawn_at(
    SHAPE_ORB,
    spot(12 * ONE, 0, 19 * ONE / 2),
    unit,
    Vec3::zero(),
    0x808080,
  )
  assert_eq(nozzle, side + 3)
  let side = world.index_of(side)
  let near = world.index_of(near)
  let behind = world.index_of(behind)
  let nozzle_id = nozzle
  let nozzle = world.index_of(nozzle)
  assert_eq(world.set_camera_at(spot(0, 0, 6 * ONE), spot(0, 0, 0)), ERR_NONE)
  assert_eq(
    world.set_light_at(spot(-4 * ONE, 8 * ONE, 5 * ONE), 0xFFF1D6),
    ERR_NONE,
  )
  let view = View::new(
    Frustum::build(
      world.camera_position_framed(),
      world.camera_target_framed(),
      world.camera().focal(),
      FRAME_WIDTH,
      FRAME_HEIGHT,
    ),
    ShadowBox::build(world.light_position_framed()),
    FixedArray::make(0, LampCone::{ x: 0.0F, y: 0.0F, z: 0.0F, }),
  )
  let matters = fn(index : Int32) -> Bool {
    let at = world.entity_framed(index)
    let radius = world.entity_radius(index, None)
    world.entity_matters(
      index,
      view,
      Float::from_int(at.x) / 65536.0F,
      Float::from_int(at.y) / 65536.0F,
      Float::from_int(at.z) / 65536.0F,
      radius,
    )
  }
  assert_false(matters(side))
  assert_true(matters(near))
  assert_true(matters(behind))
  // the same place, with an emitter: kept
  assert_eq(jet(world, nozzle_id), ERR_NONE)
  assert_true(matters(nozzle))
  // a lamp with shadows on keeps what is under it: a cone over that cube
  let cones = FixedArray::make(1, LampCone::{ x: 12.0F, y: 8.0F, z: 9.5F, })
  let lit = View::new(view.frustum, view.shadow, cones)
  let at = world.entity_framed(side)
  assert_true(
    world.entity_matters(
      side,
      lit,
      Float::from_int(at.x) / 65536.0F,
      Float::from_int(at.y) / 65536.0F,
      Float::from_int(at.z) / 65536.0F,
      world.entity_radius(side, None),
    ),
  )
}

///|
test "view: places come first: every entity stands where its matrix puts it, bit for bit, and a chain is sorted the same either way" {
  let world = World::new()
  world.reset(11U)
  let unit = Vec3::{ x: ONE, y: ONE, z: ONE, }
  // roots at several poses, one of them beside the shadow box and behind the camera
  let centre = world.spawn_at(
    SHAPE_CUBE,
    spot(0, 0, 0),
    Vec3::{ x: ONE, y: 2 * ONE, z: ONE, },
    Vec3::{ x: ONE / 5, y: PI / 6, z: -PI / 7, },
    0x808080,
  )
  let far = world.spawn_at(
    SHAPE_ORB,
    spot(12 * ONE, 0, 19 * ONE / 2),
    unit,
    Vec3::zero(),
    0x808080,
  )
  // a chain: the parent turned and flattened, the child off its centre, a grandchild further out
  let parent = world.spawn_at(
    SHAPE_CUBE,
    spot(2 * ONE, ONE, 0),
    Vec3::{ x: 2 * ONE, y: ONE / 2, z: ONE, },
    Vec3::{ x: 0, y: PI / 2, z: 0, },
    0x808080,
  )
  let child = world.spawn_at(
    SHAPE_ORB,
    spot(ONE, 0, 0),
    unit,
    Vec3::{ x: PI / 4, y: 0, z: 0, },
    0x808080,
  )
  let grandchild = world.spawn_at(
    SHAPE_ORB,
    spot(0, 2 * ONE, 0),
    unit,
    Vec3::zero(),
    0x808080,
  )
  assert_eq(world.set_parent(child, parent), ERR_NONE)
  assert_eq(world.set_parent(grandchild, child), ERR_NONE)
  assert_eq(world.set_camera_at(spot(0, 0, 6 * ONE), spot(0, 0, 0)), ERR_NONE)
  assert_eq(
    world.set_light_at(spot(-4 * ONE, 8 * ONE, 5 * ONE), 0xFFF1D6),
    ERR_NONE,
  )
  let origin = world.render_origin()
  let made = world.world_matrices_from(origin)
  let kept = FixedArray::makei(world.used, fn(_ : Int32) {
    Mat4::{ values: FixedArray::make(16, 0.0F), }
  })
  let (places, written) = world.frame_places(origin, kept)
  assert_eq(places.length(), world.used * 3)
  for index in 0..<world.used {
    if world.entities[index].alive {
      for axis in 0..<3 {
        assert_eq(
          places[index * 3 + axis].reinterpret_as_int(),
          made[index].values[12 + axis].reinterpret_as_int(),
        )
      }
    }
  }
  let view = View::new(
    Frustum::build(
      world.camera_position_framed(),
      world.camera_target_framed(),
      world.camera().focal(),
      FRAME_WIDTH,
      FRAME_HEIGHT,
    ),
    ShadowBox::build(world.light_position_framed()),
    FixedArray::make(0, LampCone::{ x: 0.0F, y: 0.0F, z: 0.0F, }),
  )
  let by_matrices = world.frame_matters(made, view, None)
  let by_places = world.frame_matters_at(places, view, None)
  assert_eq(by_places.length(), by_matrices.length())
  for index in 0..<world.used {
    assert_eq(by_places[index], by_matrices[index])
  }
  // the scene has some of each, so the agreement above says something
  assert_true(by_places[world.index_of(centre)])
  assert_false(by_places[world.index_of(far)])
  // a root nothing hung from had no matrix yet: asked for, it is the matrix made anew
  for id in [centre, far] {
    let index = world.index_of(id)
    assert_false(written[index])
    world.frame_matrix(index, origin, kept, written)
    assert_true(written[index])
    for offset in 0..<16 {
      assert_eq(
        kept[index].values[offset].reinterpret_as_int(),
        made[index].values[offset].reinterpret_as_int(),
      )
    }
  }
  // and one asked for twice is not rewritten into anything else
  world.frame_matrix(world.index_of(grandchild), origin, kept, written)
  assert_eq(
    kept[world.index_of(grandchild)].values[12].reinterpret_as_int(),
    made[world.index_of(grandchild)].values[12].reinterpret_as_int(),
  )
}
