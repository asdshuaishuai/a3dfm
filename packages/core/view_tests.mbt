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

///|
// the frame's view of a world as the wasm host takes it: the places first,
// then the view with its fitted shadow box
fn view_fitted(world : World) -> (View, FixedArray[Float]) {
  let origin = world.render_origin()
  let kept = FixedArray::makei(world.used, fn(_ : Int32) {
    Mat4::{ values: FixedArray::make(16, 0.0F), }
  })
  let (places, _written) = world.frame_places(origin, kept)
  let view = world.frame_view(
    places,
    FRAME_WIDTH,
    FRAME_HEIGHT,
    None,
    ShadowFit::new(world.used),
  )
  (view, places)
}

///|
test "view: the box's centre slides onto what stands near the camera, and sits on that alone when the near side is wider than the box" {
  let texel = 2.0F * SHADOW_HALF / Float::from_int(SHADOW_SIZE)
  // the whole view's centre is far to the right of a near side that fits:
  // the last texel of the grid the box may stand on, with the near side inside
  assert_eq(fit_centre(20.0F, -10.0F, -6.0F, 12.0F, texel), 85.0F * texel)
  assert_eq(fit_centre(-30.0F, -10.0F, -6.0F, 12.0F, texel), -18.0F)
  // the near side inside the box's reach already: the view's own centre
  assert_eq(fit_centre(0.0F, -10.0F, -6.0F, 12.0F, texel), 0.0F)
  // a near side wider than the box: its centre, on the grid
  assert_true(
    view_near(fit_centre(0.0F, 10.0F, 40.0F, 12.0F, texel), 25.0F, texel),
  )
  // a centre off the grid lands on it, and the near side never falls out
  let slid = fit_centre(30.0F, -10.02F, -6.0F, 12.0F, texel)
  assert_eq(slid / texel, (slid / texel).floor())
  assert_true(slid - 12.0F <= -10.02F)
}

///|
test "view: the shadow box is fitted to what the frame shows: a small thing gets a small box, on the light's axis where it stands" {
  let world = World::new()
  world.reset(3U)
  let small = world.spawn_at(
    SHAPE_CUBE,
    spot(0, 0, 0),
    Vec3::{ x: ONE / 2, y: ONE / 2, z: ONE / 2, },
    Vec3::zero(),
    0x808080,
  )
  assert_eq(world.set_camera_at(spot(0, 0, 6 * ONE), spot(0, 0, 0)), ERR_NONE)
  assert_eq(
    world.set_light_at(spot(4 * ONE, 8 * ONE, 4 * ONE), 0xFFF1D6),
    ERR_NONE,
  )
  let (view, places) = view_fitted(world)
  let box = view.shadow
  assert_true(box.fitted)
  // the cube is a box of half 0.5: across the light's diagonal it spans
  // sqrt(3) / 2, two texels more, and up to the next sixty-fourth
  assert_eq(box.half, 56.0F / 64.0F)
  assert_eq(box.half * 64.0F, (box.half * 64.0F).floor())
  // on the axis through the render origin, where the cube stands
  assert_true(view_near(box.cx, 0.0F, 0.001F))
  assert_true(view_near(box.cy, 0.0F, 0.001F))
  assert_eq(box.half * 2.0F / Float::from_int(SHADOW_SIZE) < 0.0234F, true)
  assert_true(
    box.holds(places[0], places[1], places[2], world.entity_radius(0, None)),
  )
  assert_true(box.near >= SHADOW_NEAR)
  assert_true(box.far > box.near)
  // the same frame fitted again is the same box, bit for bit
  let (again, _places) = view_fitted(world)
  assert_eq(again.shadow.cx.reinterpret_as_int(), box.cx.reinterpret_as_int())
  assert_eq(
    again.shadow.half.reinterpret_as_int(),
    box.half.reinterpret_as_int(),
  )
  assert_eq(
    again.shadow.near.reinterpret_as_int(),
    box.near.reinterpret_as_int(),
  )
  assert_eq(again.shadow.far.reinterpret_as_int(), box.far.reinterpret_as_int())
  ignore(small)
}

///|
test "view: a floor counts for the piece of it the frame shows, not for its whole extent" {
  let world = World::new()
  world.reset(3U)
  // a floor twenty-four units across, a slab floating above it, seen from above
  let floor = world.spawn_at(
    SHAPE_CUBE,
    spot(0, -1, 0),
    Vec3::{ x: 12 * ONE, y: ONE, z: 12 * ONE, },
    Vec3::zero(),
    0x808080,
  )
  let slab = world.spawn_at(
    SHAPE_CUBE,
    spot(0, 0, 0),
    Vec3::{ x: ONE / 4, y: ONE / 20, z: 2 * ONE, },
    Vec3::zero(),
    0x808080,
  )
  assert_eq(
    world.set_camera_at(
      spot(-2 * ONE, 42 * ONE / 10, 3 * ONE / 10),
      spot(-2 * ONE, 0, 0),
    ),
    ERR_NONE,
  )
  assert_eq(world.set_light_at(spot(11 * ONE, 11 * ONE, 0), 0xFFF1D6), ERR_NONE)
  let (view, _places) = view_fitted(world)
  let box = view.shadow
  assert_true(box.fitted)
  // the floor's own sphere is seventeen wide; the frame sees about seven of it
  // across from four up, and the box says so
  assert_true(world.entity_radius(world.index_of(floor), None) > 16.0F)
  assert_true(box.half > 3.0F && box.half < 6.0F)
  // the slab above the floor is inside, and so is every point of the floor
  // the camera looks at
  let slab_at = world.entity_framed(world.index_of(slab))
  assert_true(
    box.holds(
      Float::from_int(slab_at.x) / 65536.0F,
      Float::from_int(slab_at.y) / 65536.0F,
      Float::from_int(slab_at.z) / 65536.0F,
      0.0F,
    ),
  )
  assert_true(box.holds(-2.0F, 0.0F, 0.0F, 0.0F))
  assert_true(box.holds(-4.0F, 0.0F, 1.0F, 0.0F))
}

///|
test "view: a view with more in it than the box keeps the width and the texel, and slides onto what stands near the camera" {
  let world = World::new()
  world.reset(4U)
  // four cubes walking away from the camera and to the right: together wider
  // than the box, the first two within twelve of the camera
  for step in 0..<4 {
    ignore(
      world.spawn_at(
        SHAPE_CUBE,
        spot(step * 3 * ONE, 0, -step * 5 * ONE),
        Vec3::{ x: 4 * ONE, y: 4 * ONE, z: 4 * ONE, },
        Vec3::zero(),
        0x808080,
      ),
    )
  }
  assert_eq(
    world.set_camera_at(
      spot(2 * ONE, 4 * ONE, 10 * ONE),
      spot(4 * ONE, 0, -6 * ONE),
    ),
    ERR_NONE,
  )
  assert_eq(
    world.set_light_at(spot(4 * ONE, 8 * ONE, 4 * ONE), 0xFFF1D6),
    ERR_NONE,
  )
  let origin = world.render_origin()
  let kept = FixedArray::makei(world.used, fn(_ : Int32) {
    Mat4::{ values: FixedArray::make(16, 0.0F), }
  })
  let (places, _written) = world.frame_places(origin, kept)
  let fit = ShadowFit::new(world.used)
  let view = world.frame_view(places, FRAME_WIDTH, FRAME_HEIGHT, None, fit)
  let box = view.shadow
  assert_true(box.fitted)
  assert_eq(box.half, SHADOW_HALF)
  // every cube is in the frame, and together they are wider than the box
  for index in 0..<world.used {
    assert_true(
      view.frustum.holds(
        places[index * 3],
        places[index * 3 + 1],
        places[index * 3 + 2],
        world.entity_radius(index, None),
      ),
    )
  }
  assert_true(fit.extents[1] - fit.extents[0] > 2.0F * SHADOW_HALF)
  // what stands near the camera is inside the box, across and up the light
  assert_true(box.cx - box.half <= fit.extents[6] + 0.001F)
  assert_true(box.cx + box.half >= fit.extents[7] - 0.001F)
  assert_true(box.cy - box.half <= fit.extents[8] + 0.001F)
  assert_true(box.cy + box.half >= fit.extents[9] - 0.001F)
  // and the box is not where the centre of the whole view would put it
  let centre = (fit.extents[0] + fit.extents[1]) * 0.5F
  assert_true(centre - box.cx > 1.0F)
}

///|
test "view: what stands far from the light's axis gets shadows where it is, and what stands far from the frame does not matter" {
  let world = World::new()
  world.reset(5U)
  // the light at (0, 8, 4) looks along -z toward the origin: its axis runs
  // down the middle of the floor, and x is across it
  let far = world.spawn_at(
    SHAPE_CUBE,
    spot(14 * ONE, 0, 0),
    Vec3::{ x: ONE, y: ONE, z: ONE, },
    Vec3::zero(),
    0x808080,
  )
  // out of the frame, on the light's way to the cube: a caster
  let caster = world.spawn_at(
    SHAPE_CUBE,
    spot(14 * ONE, 5 * ONE, 2 * ONE + ONE / 2),
    Vec3::{ x: ONE / 2, y: ONE / 2, z: ONE / 2, },
    Vec3::zero(),
    0x808080,
  )
  // behind the camera and beside the box: nothing to the picture
  let beside = world.spawn_at(
    SHAPE_CUBE,
    spot(14 * ONE, 0, 8 * ONE),
    Vec3::{ x: ONE, y: ONE, z: ONE, },
    Vec3::zero(),
    0x808080,
  )
  assert_eq(
    world.set_camera_at(spot(14 * ONE, ONE, 4 * ONE), spot(14 * ONE, 0, 0)),
    ERR_NONE,
  )
  assert_eq(world.set_light_at(spot(0, 8 * ONE, 4 * ONE), 0xFFF1D6), ERR_NONE)
  let (view, places) = view_fitted(world)
  let box = view.shadow
  let fixed = ShadowBox::build(world.light_position_framed())
  assert_true(box.fitted)
  // one cube two units across, a unit and three quarters from its middle to
  // its corner: its sphere is the box, a seventh as wide as the fixed one
  assert_eq(box.half, 112.0F / 64.0F)
  assert_true(view_near(box.cx, 14.0F, 0.01F))
  let far_index = world.index_of(far)
  let caster_index = world.index_of(caster)
  let beside_index = world.index_of(beside)
  let radius = world.entity_radius(far_index, None)
  // fourteen across the axis: outside the box that never fitted anything
  assert_false(fixed.holds(places[far_index * 3], 0.0F, 0.0F, radius))
  assert_true(box.holds(places[far_index * 3], 0.0F, 0.0F, radius))
  assert_true(
    world.entity_matters(
      far_index,
      view,
      places[far_index * 3],
      0.0F,
      0.0F,
      radius,
    ),
  )
  assert_true(
    world.entity_matters(
      caster_index,
      view,
      places[caster_index * 3],
      places[caster_index * 3 + 1],
      places[caster_index * 3 + 2],
      world.entity_radius(caster_index, None),
    ),
  )
  assert_false(
    world.entity_matters(
      beside_index,
      view,
      places[beside_index * 3],
      places[beside_index * 3 + 1],
      places[beside_index * 3 + 2],
      world.entity_radius(beside_index, None),
    ),
  )
}

///|
test "view: a frame with nothing to fit falls back on the render origin's own box, and so does a light standing on it" {
  let world = World::new()
  world.reset(3U)
  ignore(
    world.spawn_at(
      SHAPE_CUBE,
      spot(0, 0, 14 * ONE),
      Vec3::{ x: ONE, y: ONE, z: ONE, },
      Vec3::zero(),
      0x808080,
    ),
  )
  // the camera stands at the origin looking away from the cube, which is
  // behind it and behind the light too: nothing is in the frame
  assert_eq(world.set_camera_at(spot(0, 0, 0), spot(0, 0, -ONE)), ERR_NONE)
  assert_eq(
    world.set_light_at(spot(4 * ONE, 8 * ONE, 4 * ONE), 0xFFF1D6),
    ERR_NONE,
  )
  let (view, _places) = view_fitted(world)
  assert_false(view.shadow.fitted)
  assert_eq(view.shadow.half, SHADOW_HALF)
  assert_eq(view.shadow.near, SHADOW_NEAR)
  assert_eq(view.shadow.far, SHADOW_FAR)
  assert_eq(world.set_light_at(spot(0, 0, 0), 0xFFF1D6), ERR_NONE)
  let (unaimed, _places) = view_fitted(world)
  assert_false(unaimed.shadow.aimed)
  assert_false(unaimed.shadow.fitted)
  assert_true(unaimed.shadow.holds(50.0F, 0.0F, 0.0F, 0.0F))
}

///|
test "view: a camera standing inside a box gets the whole of what it can see" {
  let world = World::new()
  world.reset(2U)
  // a room the camera stands in: a box thirty wide, hollow or not is nothing
  // the fit can know, so the frame's whole reach counts
  assert_eq(
    world.spawn_at(
      SHAPE_CUBE,
      spot(0, 4 * ONE, 0),
      Vec3::{ x: 15 * ONE, y: 10 * ONE, z: 15 * ONE, },
      Vec3::zero(),
      0x808080,
    ),
    1,
  )
  assert_eq(
    world.set_camera_at(spot(0, 2 * ONE, 0), spot(0, 2 * ONE, -ONE)),
    ERR_NONE,
  )
  assert_eq(
    world.set_light_at(spot(4 * ONE, 8 * ONE, 4 * ONE), 0xFFF1D6),
    ERR_NONE,
  )
  let (view, _places) = view_fitted(world)
  let box = view.shadow
  assert_true(box.fitted)
  assert_eq(box.half, SHADOW_HALF)
}

///|
// a fitted shadow box as the five words that tell one from another
fn view_box_words(box : ShadowBox) -> Array[Int32] {
  [
    box.cx.reinterpret_as_int(),
    box.cy.reinterpret_as_int(),
    box.half.reinterpret_as_int(),
    box.near.reinterpret_as_int(),
    box.far.reinterpret_as_int(),
  ]
}

///|
// a triangle in the unit square, its third vertex lifted: the mesh a kept fit
// is asked about when updateMesh moves a mesh's bounds
fn view_triangle(lift : Float) -> FixedArray[Float] {
  FixedArray::makei(3 * MESH_VERTEX_FLOATS, fn(index : Int32) {
    let component = index % MESH_VERTEX_FLOATS
    let vertex = index / MESH_VERTEX_FLOATS
    if component == 0 {
      if vertex == 1 {
        1.0F
      } else {
        0.0F
      }
    } else if component == 1 {
      if vertex == 2 {
        lift
      } else {
        0.0F
      }
    } else if component == 5 {
      1.0F
    } else {
      0.0F
    }
  })
}

///|
test "view: a frame in which nothing moved takes the shadow box the frame before made, and any change fits it again" {
  let world = World::new()
  world.reset(5U)
  assert_eq(world.set_capacity(256), ERR_NONE)
  // a floor the frame clips, orbs, cubes turned every way, a parent and its child
  ignore(
    world.spawn_at(
      SHAPE_CUBE,
      spot(0, -ONE, 0),
      Vec3::{ x: 10 * ONE, y: ONE, z: 10 * ONE, },
      Vec3::zero(),
      0x808080,
    ),
  )
  let orbs : Array[Int32] = []
  for index in 0..<6 {
    ignore(
      world.spawn_at(
        SHAPE_ORB,
        spot((index - 3) * ONE, 2 * ONE, index % 3 * ONE - ONE),
        Vec3::{ x: ONE / 2, y: ONE / 2, z: ONE / 2, },
        Vec3::zero(),
        0xFF8040,
      ),
    )
    orbs.push(world.last_spawned())
  }
  let cubes : Array[Int32] = []
  for index in 0..<6 {
    ignore(
      world.spawn_at(
        SHAPE_CUBE,
        spot((index - 2) * 2 * ONE, ONE / 2, -2 * ONE),
        Vec3::{ x: ONE / 2, y: ONE / 4, z: ONE / 2, },
        Vec3::{ x: index * ONE / 7, y: (5 - index) * ONE / 9, z: ONE / 5, },
        0x80A0FF,
      ),
    )
    cubes.push(world.last_spawned())
  }
  ignore(
    world.spawn_at(
      SHAPE_ORB,
      spot(3 * ONE, 3 * ONE, 2 * ONE),
      Vec3::{ x: ONE / 8, y: ONE / 8, z: ONE / 8, },
      Vec3::zero(),
      0xFFFFFF,
    ),
  )
  let parent = world.last_spawned()
  ignore(
    world.spawn_at(
      SHAPE_CUBE,
      spot(3 * ONE, 4 * ONE, 2 * ONE),
      Vec3::{ x: ONE / 4, y: ONE / 4, z: ONE / 4, },
      Vec3::zero(),
      0x80FF80,
    ),
  )
  let child = world.last_spawned()
  assert_eq(world.set_parent(child, parent), ERR_NONE)
  assert_eq(
    world.set_camera(view_place(6.0, 4.0, 8.0), view_place(0.0, 0.5, 0.0)),
    ERR_NONE,
  )
  assert_eq(world.set_light(view_place(-4.0, 8.0, 5.0), 0xFFF1D6), ERR_NONE)
  let capacity = world.capacity()
  let mut fit = ShadowFit::new(capacity)
  // what the host knows: which slots a tick may move, and its count of the
  // changes that may have reached an entity
  let animated = FixedArray::make(capacity, false)
  let mut epoch = 0
  // the box a kept fit gives against the box a fit that starts again gives,
  // word for word, and how many entities it left as they stood
  let check = fn(kept : Int32) -> Unit raise {
    let origin = world.render_origin()
    let matrices = FixedArray::makei(capacity, fn(_ : Int32) {
      Mat4::{ values: FixedArray::make(16, 0.0F), }
    })
    let (places, _written) = world.frame_places(origin, matrices)
    let fresh = ShadowFit::new(capacity)
    let again = world.frame_view(places, FRAME_WIDTH, FRAME_HEIGHT, None, fresh).shadow
    let reused = world.frame_view_kept(
        places,
        FRAME_WIDTH,
        FRAME_HEIGHT,
        None,
        fit,
        animated,
        epoch,
        true,
      ).shadow
    assert_eq(view_box_words(reused), view_box_words(again))
    assert_eq(reused.fitted, again.fitted)
    assert_eq(reused.aimed, again.aimed)
    assert_eq(fit.reused(), if kept < 0 { world.used() } else { kept })
    // what the fit took of every entity is what the frame reads after it,
    // taken again or not: as wide as each is, held by the frustum or not
    for index in 0..<world.used {
      assert_eq(
        fit.radii[index].reinterpret_as_int(),
        fresh.radii[index].reinterpret_as_int(),
      )
      assert_eq(fit.held[index], fresh.held[index])
      assert_eq(fit.live[index], fresh.live[index])
    }
  }
  // the first frame fits; the next has nothing left to fit
  check(0)
  check(-1)
  check(-1)
  // a camera is not a change to an entity: the frame is another one all the same
  assert_eq(
    world.set_camera(view_place(5.0, 3.0, 9.0), view_place(0.0, 1.0, 0.0)),
    ERR_NONE,
  )
  check(0)
  check(-1)
  // a cube turned where it stands, as wide as it was: only the count of changes says so
  assert_eq(
    world.set_rotation(cubes[2], Vec3::{ x: ONE / 3, y: ONE / 2, z: 0, }),
    ERR_NONE,
  )
  epoch += 1
  check(0)
  check(-1)
  // a track comes to name an orb, and the orb has not moved yet: the frame is
  // fitted again all the same, since the next tick may move it
  let moving = world.find_index(orbs[1])
  animated[moving] = true
  check(0)
  check(0)
  animated[moving] = false
  check(-1)
  // an entity moved behind the count's back, as nothing can move one without
  // a track or a command: where it stands says so
  world.entities[moving] = {
    ..world.entities[moving],
    position: spot(ONE, 2 * ONE, 3 * ONE),
  }
  check(0)
  check(-1)
  // the light's frame is part of the frame
  assert_eq(world.set_light(view_place(-2.0, 9.0, 3.0), 0xFFF1D6), ERR_NONE)
  check(0)
  check(-1)
  // an entity gone and another in its slot, behind the same count
  ignore(world.delete_entity(cubes[5]))
  ignore(
    world.spawn_at(
      SHAPE_ORB,
      spot(5 * ONE, ONE, 5 * ONE),
      Vec3::{ x: ONE, y: ONE, z: ONE, },
      Vec3::zero(),
      0xFF4040,
    ),
  )
  epoch += 1
  check(0)
  check(-1)
  // the light on the render origin: there is no box to fit, and there still is none
  assert_eq(world.set_light(view_place(0.0, 0.0, 0.0), 0xFFF1D6), ERR_NONE)
  check(0)
  check(-1)
  let origin = world.render_origin()
  let matrices = FixedArray::makei(capacity, fn(_ : Int32) {
    Mat4::{ values: FixedArray::make(16, 0.0F), }
  })
  let (places, _written) = world.frame_places(origin, matrices)
  assert_false(
    world.frame_view_kept(
      places,
      FRAME_WIDTH,
      FRAME_HEIGHT,
      None,
      fit,
      animated,
      epoch,
      true,
    ).shadow.fitted,
  )
  // back where it was: fitted again, then taken again
  assert_eq(world.set_light(view_place(-2.0, 9.0, 3.0), 0xFFF1D6), ERR_NONE)
  check(0)
  check(-1)
  // a budget is a new fit: nothing is kept into it
  fit = ShadowFit::new(capacity)
  check(0)
  check(-1)
  // and switched off, the box is fitted again and is the same
  let off = world.frame_view_kept(
      places,
      FRAME_WIDTH,
      FRAME_HEIGHT,
      None,
      fit,
      animated,
      epoch,
      false,
    ).shadow
  let again = world.frame_view(
      places,
      FRAME_WIDTH,
      FRAME_HEIGHT,
      None,
      ShadowFit::new(capacity),
    ).shadow
  assert_eq(view_box_words(off), view_box_words(again))
  assert_eq(fit.reused(), 0)
}

///|
test "view: a mesh whose bounds updateMesh moves is fitted again, as widely as it now is" {
  let world = World::new()
  world.reset(6U)
  let store = MeshStore::new()
  let small = view_triangle(0.25F)
  let big = view_triangle(0.75F)
  let indices = FixedArray::makei(3, fn(index : Int32) -> UInt32 {
    index.reinterpret_as_uint()
  })
  let mesh = store.upload(small, indices)
  let drawn = world.spawn_mesh(
    mesh,
    view_place(2.0, 1.0, 0.0),
    Vec3::{ x: 2 * ONE, y: 2 * ONE, z: 2 * ONE, },
    Vec3::zero(),
    0xFFFFFF,
  )
  ignore(
    world.spawn(
      SHAPE_CUBE,
      view_place(-2.0, 1.0, 0.0),
      Vec3::{ x: ONE / 2, y: ONE / 2, z: ONE / 2, },
      Vec3::zero(),
      0x808080,
    ),
  )
  assert_eq(
    world.set_camera(view_place(6.0, 4.0, 8.0), view_place(0.0, 0.5, 0.0)),
    ERR_NONE,
  )
  assert_eq(world.set_light(view_place(-4.0, 8.0, 5.0), 0xFFF1D6), ERR_NONE)
  let capacity = world.capacity()
  let fit = ShadowFit::new(capacity)
  let animated = FixedArray::make(capacity, false)
  let view = fn(cached : Bool) -> View {
    let origin = world.render_origin()
    let matrices = FixedArray::makei(capacity, fn(_ : Int32) {
      Mat4::{ values: FixedArray::make(16, 0.0F), }
    })
    let (places, _written) = world.frame_places(origin, matrices)
    if cached {
      world.frame_view_kept(
        places,
        FRAME_WIDTH,
        FRAME_HEIGHT,
        Some(store),
        fit,
        animated,
        7,
        true,
      )
    } else {
      world.frame_view(
        places,
        FRAME_WIDTH,
        FRAME_HEIGHT,
        Some(store),
        ShadowFit::new(capacity),
      )
    }
  }
  // fitted, then taken again: the box is the plain fit's, word for word
  ignore(view(true))
  let small_box = view(true).shadow
  assert_eq(fit.reused(), world.used())
  assert_eq(view_box_words(small_box), view_box_words(view(false).shadow))
  let drawn_slot = world.index_of(drawn)
  let small_radius = fit.radii[drawn_slot]
  // the mesh grows, and no change to an entity is counted for it: the entity
  // is fitted again, as wide as its mesh now is, and the box follows
  assert_eq(store.update(mesh, big), ERR_NONE)
  let grown = view(true)
  assert_eq(fit.reused(), 0)
  assert_true(fit.radii[drawn_slot] > small_radius)
  assert_eq(view_box_words(grown.shadow), view_box_words(view(false).shadow))
  assert_not_eq(view_box_words(grown.shadow), view_box_words(small_box))
  ignore(view(true))
  assert_eq(fit.reused(), world.used())
}
