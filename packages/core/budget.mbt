///|
// The author's asset budget. It is a declaration, not a word of any hash:
// two scenes built from the same command sequence with the same budget
// hash alike whatever the tier's physical limits are.
pub const BUDGET_DEFAULT : Int32 = 0

///|
pub const BUDGET_HERO : Int32 = 1

///|
pub const BUDGET_TIERS : Int32 = 2

///|
pub fn budget_name(tier : Int32) -> String {
  if tier == BUDGET_HERO {
    "hero"
  } else {
    "default"
  }
}

///|
pub fn budget_mesh_vertices(tier : Int32) -> Int32 {
  if tier == BUDGET_HERO {
    60_000
  } else {
    8_192
  }
}

///|
pub fn budget_mesh_indices(tier : Int32) -> Int32 {
  if tier == BUDGET_HERO {
    360_000
  } else {
    49_152
  }
}

///|
pub fn budget_texture_dimension(tier : Int32) -> Int32 {
  if tier == BUDGET_HERO {
    4_096
  } else {
    1_024
  }
}

///|
pub fn budget_texture_bytes(tier : Int32) -> Int32 {
  if tier == BUDGET_HERO {
    67_108_864
  } else {
    2_097_152
  }
}

///|
pub fn budget_texture_total_bytes(tier : Int32) -> Int32 {
  if tier == BUDGET_HERO {
    100_663_296
  } else {
    8_388_608
  }
}

///|
pub fn budget_skin_bones(tier : Int32) -> Int32 {
  if tier == BUDGET_HERO {
    150
  } else {
    64
  }
}

///|
pub fn budget_tracks(tier : Int32) -> Int32 {
  if tier == BUDGET_HERO {
    500
  } else {
    128
  }
}

///|
pub fn budget_palette_slots(tier : Int32) -> Int32 {
  MAX_PALETTES * budget_skin_bones(tier)
}

///|
pub fn World::asset_budget(self : World) -> Int32 {
  self.asset_budget
}

///|
pub fn World::set_asset_budget(self : World, tier : Int32) -> Int32 {
  if tier < 0 || tier >= BUDGET_TIERS {
    return self.fail(ERR_INVALID_VALUE)
  }
  self.asset_budget = tier
  self.succeed()
  ERR_NONE
}

///|
pub fn World::mesh_vertex_limit(self : World) -> Int32 {
  budget_mesh_vertices(self.asset_budget)
}

///|
pub fn World::mesh_index_limit(self : World) -> Int32 {
  budget_mesh_indices(self.asset_budget)
}

///|
pub fn World::texture_dimension_limit(self : World) -> Int32 {
  budget_texture_dimension(self.asset_budget)
}

///|
pub fn World::texture_bytes_limit(self : World) -> Int32 {
  budget_texture_bytes(self.asset_budget)
}

///|
pub fn World::texture_total_bytes_limit(self : World) -> Int32 {
  budget_texture_total_bytes(self.asset_budget)
}

///|
pub fn World::skin_bone_limit(self : World) -> Int32 {
  budget_skin_bones(self.asset_budget)
}

///|
pub fn World::track_limit(self : World) -> Int32 {
  budget_tracks(self.asset_budget)
}

///|
pub fn World::palette_slot_limit(self : World) -> Int32 {
  budget_palette_slots(self.asset_budget)
}

///|
test "the asset budget names its two tiers and their limits" {
  let world = World::new()
  assert_eq(world.asset_budget(), BUDGET_DEFAULT)
  assert_eq(world.mesh_vertex_limit(), 8_192)
  assert_eq(world.mesh_index_limit(), 49_152)
  assert_eq(world.texture_dimension_limit(), 1_024)
  assert_eq(world.texture_bytes_limit(), 2_097_152)
  assert_eq(world.texture_total_bytes_limit(), 8_388_608)
  assert_eq(world.skin_bone_limit(), 64)
  assert_eq(world.track_limit(), 128)
  assert_eq(world.set_asset_budget(BUDGET_HERO), ERR_NONE)
  assert_eq(world.asset_budget(), BUDGET_HERO)
  assert_eq(world.mesh_vertex_limit(), 60_000)
  assert_eq(world.mesh_index_limit(), 360_000)
  assert_eq(world.texture_dimension_limit(), 4_096)
  assert_eq(world.texture_bytes_limit(), 67_108_864)
  assert_eq(world.texture_total_bytes_limit(), 100_663_296)
  assert_eq(world.skin_bone_limit(), 150)
  assert_eq(world.track_limit(), 500)
  // the tier is not a word of the state hash: two worlds that differ only by
  // it (and by the sequence its command advanced) hash alike
  let plain = World::new()
  let hero = World::new()
  assert_eq(hero.set_asset_budget(BUDGET_HERO), ERR_NONE)
  plain.sequence = 0
  hero.sequence = 0
  assert_eq(plain.state_hash(), hero.state_hash())
  assert_eq(world.set_asset_budget(BUDGET_TIERS), ERR_INVALID_VALUE)
}
