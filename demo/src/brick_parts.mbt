///|
// The parts a figure is assembled of, on the still skeleton it is written for (`brick_world` at
// the tick its mesh is built): every one a solid piece of one colour, sitting where a figure's
// part sits on its frame, and bound whole to one bone — but the torso, which bends between the
// hips and the chest the way a figure's does when it leans, and a coat, which follows the legs
// it opens over.

///|
const BRICK_HEAD_R : Float = 0.21F

///|
const BRICK_HEAD_H : Float = 0.42F

///|
// the colours of a figure's parts
priv struct BrickColours {
  skin : Int32
  hair : Int32
  torso : Int32
  hips : Int32
  legs : Int32
  boots : Int32
  arms : Int32
  hands : Int32
  coat : Int32
  trim : Int32
}

///|
// the same colours in the order of the atlas's regions
fn BrickColours::atlas(self : BrickColours) -> Array[Int32] {
  [
    self.skin,
    self.skin,
    self.hair,
    self.torso,
    self.hips,
    self.legs,
    self.boots,
    self.arms,
    self.hands,
    self.coat,
    self.trim,
  ]
}

///|
// the frame whose y runs from one joint to the next
fn brick_up_rot(from : Vec3F, to : Vec3F) -> MeshRot {
  rig_carry(s_v(0.0F, 1.0F, 0.0F), vector_sub(to, from))
}

///|
// the figure under its hair and whatever it wears over it: the hips with the legs hung under
// them, the torso bending up from the hips, the arms out of its shoulders with a clip on each,
// and the head on its neck. `scale` is the figure's size, the bones those of its still placement
fn brick_body(
  sink : MeshSink,
  skin : RigSkin,
  rest : Array[RigBone],
  plan : SkinPlan,
  scale : Float,
  detail~ : Float = 1.0F,
) -> Unit {
  let s = scale
  // how many sides a round part is cut with: a figure seen from afar takes half
  let cut = fn(n : Int32) -> Int32 {
    let m = (Float::from_int(n) * detail + 0.5F).to_int()
    if m < 6 {
      6
    } else {
      m
    }
  }
  let pelvis = rest[BRICK_B_PELVIS].position
  let neck = rest[BRICK_B_HEAD].position
  let upright = s_rot_identity()
  // the vertices written since `from` are one bone's, whole
  let take = fn(from : Int32, slot : Int32) -> Unit {
    skin.run(sink.cursor / 8 - from, fn(_at : Int32) { skin.one(slot) })
  }
  let across = rig_carry(s_v(0.0F, 1.0F, 0.0F), s_v(1.0F, 0.0F, 0.0F))
  // the hips: a block as wide as the torso's foot, the legs hung under it
  let from = sink.cursor / 8
  brick_solid(
    sink,
    s_v(pelvis.x, pelvis.y - 0.065F * s, pelvis.z),
    upright,
    0.13F * s,
    (0.25F * s, 0.15F * s),
    (0.25F * s, 0.15F * s),
    fillet=0.012F * s,
    sides=cut(28),
    uv=brick_uv(plan, BRICK_SK_HIPS),
  )
  take(from, BRICK_B_PELVIS)
  // the torso: a wedge widening to the shoulders, bending from the hips to the chest
  let from = sink.cursor / 8
  brick_solid(
    sink,
    s_v(pelvis.x, pelvis.y + 0.062F * s, pelvis.z),
    upright,
    neck.y - pelvis.y - 0.08F * s,
    (0.25F * s, 0.15F * s),
    (0.31F * s, 0.185F * s),
    fillet=0.022F * s,
    sides=cut(32),
    rows=4,
    uv=brick_uv(plan, BRICK_SK_TORSO),
  )
  let bend_from = pelvis.y + 0.02F * s
  let bend_to = rest[BRICK_B_CHEST].position.y
  skin.run(sink.cursor / 8 - from, fn(at : Int32) {
    let chest = s_sstep(bend_from, bend_to, float_get(sink.data, at * 8 + 1))
    skin.share(BRICK_B_PELVIS, 1.0F - chest, BRICK_B_CHEST)
  })
  for
    (thigh, shin, foot) in [
      (BRICK_B_THIGH_L, BRICK_B_SHIN_L, BRICK_B_FOOT_L),
      (BRICK_B_THIGH_R, BRICK_B_SHIN_R, BRICK_B_FOOT_R),
    ] {
    let hip = rest[thigh].position
    let knee = rest[shin].position
    let ankle = rest[foot].position
    let turn = brick_up_rot(knee, hip)
    // the upper leg: a brick as wide as half the hips, from up inside them down to the knee
    let from = sink.cursor / 8
    brick_solid(
      sink,
      knee,
      turn,
      hip.y - knee.y + 0.06F * s,
      (0.115F * s, 0.13F * s),
      (0.115F * s, 0.13F * s),
      fillet=0.014F * s,
      sides=cut(24),
      uv=brick_uv(plan, BRICK_SK_LEGS),
    )
    take(from, thigh)
    // the knee: a barrel across the leg that the lower part turns on
    let from = sink.cursor / 8
    brick_solid(
      sink,
      s_v(knee.x - 0.112F * s, knee.y, knee.z),
      across,
      0.224F * s,
      (0.122F * s, 0.122F * s),
      (0.122F * s, 0.122F * s),
      fillet=0.0F,
      sides=cut(16),
      power=2,
      cap_low=false,
      cap_high=false,
      uv=brick_uv(plan, BRICK_SK_LEGS),
    )
    take(from, shin)
    // the leg from the knee to the boot's top, then the boot: its shaft, the barrel the foot
    // turns on at the ankle, and the foot itself standing forward of the ankle
    let boot_top = ankle.y + 0.17F * s
    let from = sink.cursor / 8
    brick_solid(
      sink,
      s_v(ankle.x, boot_top, ankle.z),
      turn,
      knee.y - boot_top + 0.01F * s,
      (0.115F * s, 0.13F * s),
      (0.115F * s, 0.13F * s),
      fillet=0.012F * s,
      sides=cut(24),
      uv=brick_uv(plan, BRICK_SK_LEGS),
    )
    take(from, shin)
    let from = sink.cursor / 8
    brick_solid(
      sink,
      ankle,
      turn,
      boot_top - ankle.y + 0.012F * s,
      (0.12F * s, 0.136F * s),
      (0.12F * s, 0.136F * s),
      fillet=0.012F * s,
      sides=cut(24),
      uv=brick_uv(plan, BRICK_SK_BOOTS),
    )
    take(from, shin)
    let from = sink.cursor / 8
    brick_solid(
      sink,
      s_v(ankle.x - 0.117F * s, ankle.y, ankle.z),
      across,
      0.234F * s,
      (0.126F * s, 0.126F * s),
      (0.126F * s, 0.126F * s),
      fillet=0.0F,
      sides=cut(16),
      power=2,
      cap_low=false,
      cap_high=false,
      uv=brick_uv(plan, BRICK_SK_BOOTS),
    )
    take(from, foot)
    let from = sink.cursor / 8
    brick_solid(
      sink,
      s_v(ankle.x, ankle.y - BRICK_ANKLE * s, ankle.z - 0.05F * s),
      upright,
      BRICK_ANKLE * s,
      (0.118F * s, 0.175F * s),
      (0.118F * s, 0.175F * s),
      fillet=0.022F * s,
      sides=cut(28),
      uv=brick_uv(plan, BRICK_SK_BOOTS),
    )
    take(from, foot)
  }
  for
    (arm, fore, hand) in [
      (BRICK_B_ARM_L, BRICK_B_FORE_L, BRICK_B_HAND_L),
      (BRICK_B_ARM_R, BRICK_B_FORE_R, BRICK_B_HAND_R),
    ] {
    let shoulder = rest[arm].position
    let elbow = rest[fore].position
    let wrist = rest[hand].position
    let turn = rest[hand].rotation
    let along = s_rot_apply(turn, s_v(0.0F, -1.0F, 0.0F))
    let facing = s_rot_apply(turn, s_v(0.0F, 0.0F, -1.0F))
    let from = sink.cursor / 8
    brick_round(
      sink,
      shoulder,
      elbow,
      0.088F * s,
      0.078F * s,
      sides=cut(16),
      uv=brick_uv(plan, BRICK_SK_ARMS),
    )
    take(from, arm)
    let from = sink.cursor / 8
    brick_round(
      sink,
      elbow,
      wrist,
      0.076F * s,
      0.068F * s,
      sides=cut(16),
      uv=brick_uv(plan, BRICK_SK_ARMS),
    )
    take(from, fore)
    // the cuff the hand's stud goes into
    let from = sink.cursor / 8
    brick_round(
      sink,
      vector_add(wrist, vector_scale(along, -0.055F * s)),
      vector_add(wrist, vector_scale(along, -0.010F * s)),
      0.080F * s,
      0.080F * s,
      sides=cut(16),
      uv=brick_uv(plan, BRICK_SK_TRIM),
    )
    take(from, fore)
    let from = sink.cursor / 8
    let _ = brick_hand(
      sink,
      wrist,
      along,
      facing,
      uv=brick_uv(plan, BRICK_SK_HANDS),
      stud=0.034F * s,
      clip=0.060F * s,
      bar=0.034F * s,
      sides=cut(12),
    )
    take(from, hand)
  }
  brick_head(sink, skin, rest, plan, scale, detail~)
}

///|
// the head: a cylinder on a stud over the neck, the front of it over the print of the face and
// the rest plain, with a stud of its own on top; all the head bone's. The front of the head is
// -z, which the hair, a hood and a beard are cut round
fn brick_head(
  sink : MeshSink,
  skin : RigSkin,
  rest : Array[RigBone],
  plan : SkinPlan,
  scale : Float,
  detail~ : Float = 1.0F,
) -> Unit {
  let from = sink.cursor / 8
  let s = scale
  let cut = fn(n : Int32) -> Int32 {
    let m = (Float::from_int(n) * detail + 0.5F).to_int()
    if m < 6 {
      6
    } else {
      m
    }
  }
  let around = cut(36)
  let neck = rest[BRICK_B_HEAD].position
  let rot = rest[BRICK_B_HEAD].rotation
  let plain = brick_uv(plan, BRICK_SK_HEAD)
  brick_solid(
    sink,
    s_v(neck.x, neck.y - 0.035F * s, neck.z),
    rot,
    0.075F * s,
    (0.075F * s, 0.075F * s),
    (0.075F * s, 0.075F * s),
    fillet=0.006F * s,
    sides=cut(16),
    power=2,
    cap_low=false,
    uv=plain,
  )
  let up = s_rot_apply(rot, s_v(0.0F, 1.0F, 0.0F))
  let right = s_rot_apply(rot, s_v(1.0F, 0.0F, 0.0F))
  let front = s_rot_apply(rot, s_v(0.0F, 0.0F, -1.0F))
  let height = (BRICK_HEAD_H + 0.01F) * s
  let radius = BRICK_HEAD_R * s
  let levels = brick_levels(height, 0.03F * s, true, true, 3)
  let rings : Array[Array[Vec3F]] = []
  let backs : Array[Vec3F] = []
  let shares : Array[Float] = []
  // the front of the head, within this of the middle of the face, is over the print
  let print_reach = 1.3090F
  for (share, shrink) in levels {
    let centre = vector_add(neck, vector_scale(up, 0.01F * s + share * height))
    let ring : Array[Vec3F] = []
    for j in 0..<around {
      let theta = -3.1415927F +
        6.2831853F * Float::from_int(j) / Float::from_int(around)
      let out = vector_add(
        vector_scale(right, s_sin(theta)),
        vector_scale(front, s_cos(theta)),
      )
      ring.push(vector_add(centre, vector_scale(out, radius - shrink)))
    }
    rings.push(ring)
    backs.push(centre)
    shares.push(share)
  }
  s_loft(sink, rings, backs, true, fn(i : Int32, j : Int32) -> (Float, Float) {
    let theta = -3.1415927F +
      6.2831853F * Float::from_int(j) / Float::from_int(around)
    if s_abs(theta) <= print_reach {
      skin_uv(
        plan,
        BRICK_SK_FACE,
        0.5F + theta / (2.0F * print_reach),
        shares[i],
      )
    } else {
      plain(0.5F, 0.5F)
    }
  })
  brick_solid(
    sink,
    s_v(neck.x, neck.y + (BRICK_HEAD_H + 0.01F) * s, neck.z),
    rot,
    0.035F * s,
    (0.125F * s, 0.125F * s),
    (0.125F * s, 0.125F * s),
    fillet=0.006F * s,
    sides=cut(20),
    power=2,
    cap_low=false,
    uv=plain,
  )
  skin.run(sink.cursor / 8 - from, fn(_at : Int32) { skin.one(BRICK_B_HEAD) })
}

///|
// how a part worn over the head is cut: where its edge stands at the front, the sides and the
// back, in metres up from the neck at the figure's full size (the head is 0.42 tall); how far
// its top rises over the head and how far it is carried back; how thick it is and how far it
// stands off the head; and its waves — the teeth of its edge at the front and the grooves round
// it
priv struct BrickWear {
  front : Float
  side : Float
  back : Float
  top : Float
  lean : Float
  off : Float
  teeth : Int32
  tooth : Float
  grooves : Int32
  groove : Float
}

///|
// a part worn over the head — a crop of hair, a hood — cut by `wear`: a dome from its edge up
// over the head with a thickness at the edge, the head's own
fn brick_wear(
  sink : MeshSink,
  skin : RigSkin,
  rest : Array[RigBone],
  plan : SkinPlan,
  scale : Float,
  wear : BrickWear,
  region : Int32,
  detail~ : Float = 1.0F,
) -> Unit {
  let from = sink.cursor / 8
  let s = scale
  let neck = rest[BRICK_B_HEAD].position
  let rot = rest[BRICK_B_HEAD].rotation
  let up = s_rot_apply(rot, s_v(0.0F, 1.0F, 0.0F))
  let right = s_rot_apply(rot, s_v(1.0F, 0.0F, 0.0F))
  let front = s_rot_apply(rot, s_v(0.0F, 0.0F, -1.0F))
  let turned = (48.0F * detail + 0.5F).to_int()
  let sides = if turned < 12 { 12 } else { turned }
  let rows = 7
  let crown = BRICK_HEAD_H + 0.01F + wear.top
  // where the edge stands at an angle round the head, 0 in front
  let edge = fn(theta : Float) -> Float {
    let turn = s_abs(theta)
    let plain = if turn <= 1.5707963F {
      wear.front + (wear.side - wear.front) * turn / 1.5707963F
    } else {
      wear.side + (wear.back - wear.side) * (turn - 1.5707963F) / 1.5707963F
    }
    if wear.teeth > 0 {
      let u = (theta + 1.2F) / 2.4F * Float::from_int(wear.teeth)
      let t = u - u.floor()
      plain -
      wear.tooth *
      (1.0F - s_abs(2.0F * t - 1.0F)) *
      (1.0F - s_sstep(0.9F, 1.2F, turn))
    } else {
      plain
    }
  }
  let rings : Array[Array[Vec3F]] = []
  let backs : Array[Vec3F] = []
  for row in -1..<=rows {
    let v = Float::from_int(row) / Float::from_int(rows)
    let ring : Array[Vec3F] = []
    for j in 0..<=sides {
      let theta = -3.1415927F +
        6.2831853F * Float::from_int(j) / Float::from_int(sides)
      let out = vector_add(
        vector_scale(right, s_sin(theta)),
        vector_scale(front, s_cos(theta)),
      )
      let e = edge(theta)
      let point = if row < 0 {
        // the edge's inner lip, tucked under
        vector_add(
          vector_add(neck, vector_scale(out, (BRICK_HEAD_R - 0.006F) * s)),
          vector_scale(up, (e - 0.012F) * s),
        )
      } else {
        // the dome comes in over the head's own crown, by height: the columns whose edge stands
        // low would otherwise be drawn in under it, and the head would stand through them
        let y = e + (crown - 0.025F - e) * v
        let shoulder = 1.0F - 0.45F * s_sstep(0.41F, crown, y)
        let grooved = if wear.grooves > 0 {
          wear.groove *
          (
            0.5F +
            0.5F * s_cos(Float::from_int(wear.grooves) * theta + 1.3F * v)
          ) *
          (1.0F - 0.6F * v)
        } else {
          0.0F
        }
        let r = (BRICK_HEAD_R + wear.off + grooved) * shoulder
        vector_add(
          vector_add(
            vector_add(neck, vector_scale(out, r * s)),
            vector_scale(up, y * s),
          ),
          vector_scale(front, -wear.lean * v * v * s),
        )
      }
      ring.push(point)
    }
    rings.push(ring)
    backs.push(vector_add(neck, vector_scale(up, 0.2F * s)))
  }
  // the top closes on a point
  // the point the dome closes on stands a little over its last ring, so the top is round
  let top = vector_add(
    vector_add(neck, vector_scale(up, (crown + 0.015F) * s)),
    vector_scale(front, -wear.lean * s),
  )
  let crown_ring : Array[Vec3F] = []
  for _j in 0..<=sides {
    crown_ring.push(top)
  }
  rings.push(crown_ring)
  backs.push(top)
  s_loft(
    sink,
    rings,
    backs,
    true,
    fn(i : Int32, j : Int32) -> (Float, Float) {
      skin_uv(
        plan,
        region,
        Float::from_int(j) / Float::from_int(sides),
        Float::from_int(i) / Float::from_int(rows + 2),
      )
    },
    wrap_uv=true,
  )
  skin.run(sink.cursor / 8 - from, fn(_at : Int32) { skin.one(BRICK_B_HEAD) })
}

///|
// a beard: a thick shell over the lower front of the head that hangs down in front of the chest
// to a point, with a moustache over the lip; the head's own. `length` is how far below the chin
// it reaches, at the figure's full size
fn brick_beard(
  sink : MeshSink,
  skin : RigSkin,
  rest : Array[RigBone],
  plan : SkinPlan,
  scale : Float,
  length : Float,
  region : Int32,
) -> Unit {
  let from = sink.cursor / 8
  let s = scale
  let neck = rest[BRICK_B_HEAD].position
  let rot = rest[BRICK_B_HEAD].rotation
  let up = s_rot_apply(rot, s_v(0.0F, 1.0F, 0.0F))
  let right = s_rot_apply(rot, s_v(1.0F, 0.0F, 0.0F))
  let front = s_rot_apply(rot, s_v(0.0F, 0.0F, -1.0F))
  // the levels of the shell: its height above the neck, the reach of its arc, how far forward
  // its middle is carried, and how far round the arc runs
  // the shell from the cheekbones down: it stands below the eyes, which it leaves clear
  let levels : Array[(Float, Float, Float, Float)] = [
    (0.172F, 0.224F, 0.0F, 1.6F),
    (0.1F, 0.254F, 0.0F, 1.65F),
    (0.01F, 0.24F, 0.02F, 1.5F),
    (0.01F - length * 0.35F, 0.2F, 0.07F, 1.2F),
    (0.01F - length * 0.7F, 0.13F, 0.1F, 0.8F),
  ]
  let thick = 0.04F
  let steps = 22
  let rings : Array[Array[Vec3F]] = []
  let backs : Array[Vec3F] = []
  for (height, reach, carried, span) in levels {
    let ring : Array[Vec3F] = []
    for j in 0..<=steps {
      let theta = -span +
        2.0F * span * Float::from_int(j) / Float::from_int(steps)
      let out = vector_add(
        vector_scale(right, s_sin(theta)),
        vector_scale(front, s_cos(theta)),
      )
      ring.push(
        vector_add(
          vector_add(
            vector_add(neck, vector_scale(out, reach * s)),
            vector_scale(up, height * s),
          ),
          vector_scale(front, carried * s),
        ),
      )
    }
    for j in 0..<=steps {
      let theta = span -
        2.0F * span * Float::from_int(j) / Float::from_int(steps)
      let out = vector_add(
        vector_scale(right, s_sin(theta)),
        vector_scale(front, s_cos(theta)),
      )
      ring.push(
        vector_add(
          vector_add(
            vector_add(neck, vector_scale(out, (reach - thick) * s)),
            vector_scale(up, height * s),
          ),
          vector_scale(front, carried * s),
        ),
      )
    }
    rings.push(ring)
    backs.push(vector_add(neck, vector_scale(up, (height + 0.02F) * s)))
  }
  // the beard closes on its point
  let tip = vector_add(
    vector_add(neck, vector_scale(up, (0.01F - length) * s)),
    vector_scale(front, 0.13F * s),
  )
  let tip_ring : Array[Vec3F] = []
  for _j in 0..<=(steps * 2 + 1) {
    tip_ring.push(tip)
  }
  rings.push(tip_ring)
  backs.push(tip)
  s_loft(sink, rings, backs, true, fn(i : Int32, j : Int32) -> (Float, Float) {
    skin_uv(
      plan,
      region,
      Float::from_int(j) / Float::from_int(steps * 2 + 2),
      Float::from_int(i) / Float::from_int(levels.length() + 1),
    )
  })
  // the moustache over the lip
  brick_solid(
    sink,
    vector_add(
      vector_add(neck, vector_scale(up, 0.192F * s)),
      vector_scale(front, 0.242F * s),
    ),
    rot,
    0.05F * s,
    (0.08F * s, 0.032F * s),
    (0.07F * s, 0.026F * s),
    fillet=0.012F * s,
    sides=20,
    uv=brick_uv(plan, region),
  )
  skin.run(sink.cursor / 8 - from, fn(_at : Int32) { skin.one(BRICK_B_HEAD) })
}

///|
// a helmet: a dome over the crown with a band round its edge and a guard down the nose, with or
// without a fan of feathers standing up from each side of it; the head's own
fn brick_helmet(
  sink : MeshSink,
  skin : RigSkin,
  rest : Array[RigBone],
  plan : SkinPlan,
  scale : Float,
  shell : Int32,
  plume : Int32,
  wings~ : Bool = true,
) -> Unit {
  let from = sink.cursor / 8
  let s = scale
  let neck = rest[BRICK_B_HEAD].position
  let rot = rest[BRICK_B_HEAD].rotation
  let up = s_rot_apply(rot, s_v(0.0F, 1.0F, 0.0F))
  let right = s_rot_apply(rot, s_v(1.0F, 0.0F, 0.0F))
  let front = s_rot_apply(rot, s_v(0.0F, 0.0F, -1.0F))
  let at = fn(height : Float, forward : Float, across : Float) -> Vec3F {
    vector_add(
      vector_add(
        vector_add(neck, vector_scale(up, height * s)),
        vector_scale(front, forward * s),
      ),
      vector_scale(right, across * s),
    )
  }
  brick_solid(
    sink,
    at(0.295F, 0.0F, 0.0F),
    rot,
    0.27F,
    (0.258F * s, 0.258F * s),
    (0.258F * s, 0.258F * s),
    fillet=0.07F * s,
    sides=36,
    power=2,
    cap_low=false,
    uv=brick_uv(plan, shell),
  )
  brick_solid(
    sink,
    at(0.29F, 0.0F, 0.0F),
    rot,
    0.055F,
    (0.27F * s, 0.27F * s),
    (0.27F * s, 0.27F * s),
    fillet=0.012F * s,
    sides=36,
    power=2,
    cap_low=false,
    uv=brick_uv(plan, plume),
  )
  // the guard down the nose
  brick_solid(
    sink,
    at(0.2F, 0.248F, 0.0F),
    rot,
    0.12F,
    (0.032F * s, 0.024F * s),
    (0.036F * s, 0.024F * s),
    fillet=0.008F * s,
    sides=16,
    uv=brick_uv(plan, shell),
  )
  if wings {
    // a fan of five feathers from each side, the lower ones swept further back
    for side in [1.0F, -1.0F] {
      for k in 0..<5 {
        let share = Float::from_int(k) / 4.0F
        let along = vector_normalize(
          vector_add(
            vector_add(
              vector_scale(up, 1.0F),
              vector_scale(right, side * (0.42F + 0.3F * share)),
            ),
            vector_scale(front, -(0.14F + 0.5F * (1.0F - share))),
          ),
        )
        let flat = vector_normalize(
          vector_sub(right, vector_scale(along, s_dot(right, along))),
        )
        let width = vector_normalize(vector_cross(along, flat))
        let root = at(
          0.36F + 0.03F * share,
          -0.02F - 0.05F * (1.0F - share),
          side * 0.238F,
        )
        brick_solid(
          sink,
          root,
          rig_rot_frame(width, along, flat),
          (0.46F - 0.07F * share) * s,
          (0.078F * s, 0.02F * s),
          (0.03F * s, 0.012F * s),
          fillet=0.008F * s,
          sides=20,
          uv=brick_uv(plan, plume),
        )
      }
    }
  }
  skin.run(sink.cursor / 8 - from, fn(_at : Int32) { skin.one(BRICK_B_HEAD) })
}

///|
// a band round the neck of the figure — a collar: a rounded section `radial` thick and `height`
// tall, swept round a circle of `radius` whose middle is `centre`; the chest's own
fn brick_band(
  sink : MeshSink,
  centre : Vec3F,
  radius : Float,
  radial : Float,
  height : Float,
  sides~ : Int32 = 40,
  uv~ : (Float, Float) -> (Float, Float),
) -> Unit {
  let right = s_v(1.0F, 0.0F, 0.0F)
  let front = s_v(0.0F, 0.0F, -1.0F)
  let up = s_v(0.0F, 1.0F, 0.0F)
  let rings : Array[Array[Vec3F]] = []
  let backs : Array[Vec3F] = []
  for k in 0..<=sides {
    let phi = 6.2831853F * Float::from_int(k) / Float::from_int(sides)
    let out = vector_add(
      vector_scale(right, s_sin(phi)),
      vector_scale(front, s_cos(phi)),
    )
    let middle = vector_add(centre, vector_scale(out, radius))
    rings.push(
      brick_ring(middle, out, up, radial * 0.5F, height * 0.5F, 0.0F, 10, 4),
    )
    backs.push(centre)
  }
  s_loft(sink, rings, backs, true, fn(i : Int32, j : Int32) -> (Float, Float) {
    uv(Float::from_int(j) / 10.0F, Float::from_int(i) / Float::from_int(sides))
  })
}

///|
// a coat: a skirt from the hips down to `length` below them, open down the front by `open` of a
// turn either side, flaring `flare` wider at the hem; the hips' own, but its front follows the
// leg under it by seven parts in ten at the hem, so it opens over a stride
fn brick_coat(
  sink : MeshSink,
  skin : RigSkin,
  rest : Array[RigBone],
  plan : SkinPlan,
  scale : Float,
  length : Float,
  flare : Float,
  open : Float,
) -> Unit {
  let from = sink.cursor / 8
  let s = scale
  let pelvis = rest[BRICK_B_PELVIS].position
  let upright = s_rot_identity()
  let right = s_rot_apply(upright, s_v(1.0F, 0.0F, 0.0F))
  let deep = s_rot_apply(upright, s_v(0.0F, 0.0F, 1.0F))
  let rows = 6
  let sides = 40
  let thick = 0.03F
  let top = pelvis.y + 0.09F * s
  let hem = pelvis.y + (0.09F - length) * s
  let rings : Array[Array[Vec3F]] = []
  let backs : Array[Vec3F] = []
  for row in -1..<=rows {
    // the row above the top is the skirt's lip drawn in to half its thickness, which closes it
    let v = s_clamp01(Float::from_int(row) / Float::from_int(rows))
    let centre = s_v(
      pelvis.x,
      top + (hem - top) * v - (if row < 0 { -0.012F * s } else { 0.0F }),
      pelvis.z,
    )
    let wide = (0.262F + flare * v) * s
    let depth = (0.162F + flare * 0.8F * v) * s
    let outer_in = if row < 0 { thick * 0.5F * s } else { 0.0F }
    let inner_in = thick * s - outer_in
    let ring : Array[Vec3F] = []
    for j in 0..<=sides {
      let theta = open +
        (6.2831853F - 2.0F * open) * Float::from_int(j) / Float::from_int(sides)
      let out = vector_add(
        vector_scale(right, s_sin(theta) * wide),
        vector_scale(deep, -s_cos(theta) * depth),
      )
      ring.push(
        vector_add(
          centre,
          vector_sub(out, vector_scale(vector_normalize(out), outer_in)),
        ),
      )
    }
    for j in 0..<=sides {
      let theta = 6.2831853F -
        open -
        (6.2831853F - 2.0F * open) * Float::from_int(j) / Float::from_int(sides)
      let out = vector_add(
        vector_scale(right, s_sin(theta) * wide),
        vector_scale(deep, -s_cos(theta) * depth),
      )
      ring.push(
        vector_add(
          centre,
          vector_sub(out, vector_scale(vector_normalize(out), inner_in)),
        ),
      )
    }
    rings.push(ring)
    backs.push(centre)
  }
  s_loft(sink, rings, backs, true, fn(i : Int32, j : Int32) -> (Float, Float) {
    skin_uv(
      plan,
      BRICK_SK_COAT,
      Float::from_int(j) / Float::from_int(sides * 2 + 2),
      1.0F - Float::from_int(i) / Float::from_int(rows + 1),
    )
  })
  skin.run(sink.cursor / 8 - from, fn(at : Int32) {
    let x = float_get(sink.data, at * 8)
    let y = float_get(sink.data, at * 8 + 1)
    let z = float_get(sink.data, at * 8 + 2)
    let down = s_sstep(top - 0.04F * s, hem + 0.05F * s, y)
    let forward = 1.0F - s_sstep(-0.02F * s, 0.12F * s, z)
    let leg = down * forward * 0.7F
    if x < pelvis.x {
      skin.share(BRICK_B_PELVIS, 1.0F - leg, BRICK_B_THIGH_L)
    } else {
      skin.share(BRICK_B_PELVIS, 1.0F - leg, BRICK_B_THIGH_R)
    }
  })
}

///|
// a cape from the shoulders down the back to `length` below them, wrapping a little round the
// sides and standing off the back, closed at its top and its hem; the chest's own
fn brick_cape(
  sink : MeshSink,
  skin : RigSkin,
  rest : Array[RigBone],
  plan : SkinPlan,
  scale : Float,
  length : Float,
  region : Int32,
) -> Unit {
  let from = sink.cursor / 8
  let s = scale
  let chest = rest[BRICK_B_CHEST].position
  let turn = rest[BRICK_B_CHEST].rotation
  let up = s_rot_apply(turn, s_v(0.0F, 1.0F, 0.0F))
  let right = s_rot_apply(turn, s_v(1.0F, 0.0F, 0.0F))
  let back = s_rot_apply(turn, s_v(0.0F, 0.0F, 1.0F))
  let rows = 7
  let sides = 20
  let thick = 0.028F
  let rings : Array[Array[Vec3F]] = []
  let backs : Array[Vec3F] = []
  for row in -1..<=(rows + 1) {
    // the rows past either end are the sheet's edge drawn in to half its thickness, which closes it
    let v = s_clamp01(Float::from_int(row) / Float::from_int(rows))
    let wide = (0.325F + 0.125F * v) * s
    let stand = (0.215F + 0.02F * v + 0.075F * v * v) * s
    let edge = if row < 0 || row > rows { thick * 0.5F * s } else { 0.0F }
    let ring : Array[Vec3F] = []
    for j in 0..<=sides {
      let u = -1.0F + 2.0F * Float::from_int(j) / Float::from_int(sides)
      let wrap = 0.07F * u * u * s
      ring.push(
        vector_add(
          vector_add(
            vector_add(chest, vector_scale(up, (0.22F - length * v) * s)),
            vector_scale(right, u * wide),
          ),
          vector_scale(back, stand - wrap + edge),
        ),
      )
    }
    for j in 0..<=sides {
      let u = 1.0F - 2.0F * Float::from_int(j) / Float::from_int(sides)
      let wrap = 0.07F * u * u * s
      ring.push(
        vector_add(
          vector_add(
            vector_add(chest, vector_scale(up, (0.22F - length * v) * s)),
            vector_scale(right, u * wide),
          ),
          vector_scale(back, stand - wrap - thick * s + edge),
        ),
      )
    }
    rings.push(ring)
    backs.push(vector_add(chest, vector_scale(back, 0.1F * s)))
  }
  s_loft(sink, rings, backs, true, fn(i : Int32, j : Int32) -> (Float, Float) {
    skin_uv(
      plan,
      region,
      Float::from_int(j) / Float::from_int(sides * 2 + 2),
      1.0F - Float::from_int(i) / Float::from_int(rows + 2),
    )
  })
  skin.run(sink.cursor / 8 - from, fn(_at : Int32) { skin.one(BRICK_B_CHEST) })
}

///|
// a shoulder piece: a round cap on an upper arm, standing a little over the shoulder joint so
// the arm turns under it
fn brick_pauldron(
  sink : MeshSink,
  skin : RigSkin,
  rest : Array[RigBone],
  plan : SkinPlan,
  scale : Float,
  arm : Int32,
  fore : Int32,
  region : Int32,
) -> Unit {
  let from = sink.cursor / 8
  let s = scale
  let shoulder = rest[arm].position
  let elbow = rest[fore].position
  let along = vector_normalize(vector_sub(elbow, shoulder))
  brick_round(
    sink,
    vector_add(shoulder, vector_scale(along, -0.012F * s)),
    vector_add(shoulder, vector_scale(along, 0.11F * s)),
    0.12F * s,
    0.112F * s,
    sides=20,
    uv=brick_uv(plan, region),
  )
  skin.run(sink.cursor / 8 - from, fn(_at : Int32) { skin.one(arm) })
}
