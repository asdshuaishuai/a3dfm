///|
pub const PROTOCOL_VERSION : Int32 = 74

///|
pub const PLAN_VERSION : Int32 = 75

///|
pub const FRAME_WIDTH : Int32 = 768

///|
pub const FRAME_HEIGHT : Int32 = 480

///|
pub const MAX_FRAME_WIDTH : Int32 = 1920

///|
pub const MAX_FRAME_HEIGHT : Int32 = 1080

///|
// the camera's frustum as both backends project it, and the key light's
// shadow box. The light looks at the render origin; the box is fitted to
// what the frame shows (ShadowBox::fit): no further from the camera than
// SHADOW_FAR, never wider than SHADOW_HALF or narrower than SHADOW_FIT_MIN,
// and placed so that what stands within SHADOW_FOCUS of the camera is inside.
// The renderer builds its matrix from the box a plan carries, and core
// decides what a frame needs by the same one
pub const CAMERA_NEAR : Float = 0.05F

///|
pub const CAMERA_FAR : Float = 200.0F

///|
pub const SHADOW_HALF : Float = 12.0F

///|
pub const SHADOW_NEAR : Float = 0.1F

///|
pub const SHADOW_FAR : Float = 40.0F

///|
pub const SHADOW_FIT_MIN : Float = 0.5F

///|
pub const SHADOW_FOCUS : Float = 12.0F

///|
pub const SHADOW_SIZE : Int32 = 1024

///|
// a lamp's shadow map: straight down from the lamp, a square map whose
// half-width is the depth divided by LAMP_SHADOW_FOCAL
pub const LAMP_SHADOW_FOCAL : Float = 0.2679492F

///|
pub const LAMP_SHADOW_NEAR : Float = 0.25F

///|
pub const LAMP_SHADOW_FAR : Float = 32.0F

///|
// a track at the key cap is the largest command: 49 bytes and 32 a key, so
// 32 817 of them
pub const MAX_COMMAND_BYTES : Int32 = 32_900

///|
pub const MESH_HEADER_BYTES : Int32 = 32

///|
pub const MAX_DIFFUSION_VALUES : Int32 = 4_096

///|
pub const INPUT_ADDRESS : Int32 = 524_288

///|
pub const PLAN_ADDRESS : Int32 = 1_048_576

///|
pub const PARTICLE_ADDRESS : Int32 = 2_392_576

///|
pub const ML_INPUT_ADDRESS : Int32 = 2_883_584

///|
pub const ML_OUTPUT_ADDRESS : Int32 = 2_949_120

///|
pub const ML_REFERENCE_ADDRESS : Int32 = 2_965_696

///|
pub const ML_CHECKPOINT_ADDRESS : Int32 = 2_982_080

///|
pub const INSTALL_ADDRESS : Int32 = 3_047_424

///|
pub const OBSERVE_ADDRESS : Int32 = 4_358_144

///|
// the bone palettes of a frame: one run of matrices per skinned draw
pub const BONE_ADDRESS : Int32 = 5_668_864

///|
pub const MESH_INPUT_ADDRESS : Int32 = 8_290_304

///|
pub const TEXTURE_INPUT_ADDRESS : Int32 = 12_746_752

///|
pub const MODEL_INPUT_ADDRESS : Int32 = 80_773_120

///|
pub const TIME_ADDRESS : Int32 = 81_297_408

///|
pub const SCATTER_ADDRESS : Int32 = 81_924_096

///|
pub const SKY_TABLE_ADDRESS : Int32 = 82_337_792

///|
pub const PHYSICS_ADDRESS : Int32 = 82_345_984

///|
// the canonical digests of a receipt: eight words, then three SHA-256 of 32 bytes
pub const CANONICAL_ADDRESS : Int32 = 82_353_664

///|
pub const CANONICAL_WORDS : Int32 = 32

///|
// the frozen split-sum table of the energy-conserving BRDF: 32 × 32 nodes of
// four bytes, which the engine writes here on request
pub const BRDF_TABLE_ADDRESS : Int32 = 82_353_920

///|
pub const BRDF_TABLE_BYTES : Int32 = 32 * 32 * 4

///|
// The blocks of what a frame draws (GM-15's cluster culling): a header, then four
// words for each record of the plan's first span in its order — where the runs of
// the entity's blocks stand in the pool after them and how many there are, for
// the passes that look through the camera and for those that look through the
// key light's shadow box or a lamp's cone (0: every block, -1: none) — then the
// pool, a run being its first block and its block count. The words are derived
// from the plan and its install and join no hash
pub const CLUSTER_ADDRESS : Int32 = 82_359_232

///|
pub const CLUSTER_MAGIC : Int32 = 0x434C5354

///|
// magic, version, the block size, the records, the pool's words, the plan's hash
// as two words, and the blocks the frame leaves out of each of the two classes
pub const CLUSTER_HEADER_WORDS : Int32 = 9

///|
pub const CLUSTER_WORDS : Int32 = 4

///|
// a draw whose runs are more than these for a class is drawn whole in it
pub const CLUSTER_MAX_RUNS : Int32 = 64

///|
pub const CLUSTER_POOL_WORDS : Int32 = 245_760

///|
pub const CLUSTER_REGION_WORDS : Int32 = CLUSTER_HEADER_WORDS +
  MAX_ENTITIES * CLUSTER_WORDS +
  CLUSTER_POOL_WORDS

///|
pub const CLUSTER_VIEW : Int32 = 0

///|
pub const CLUSTER_CAST : Int32 = 1

///|
// the frame texture the tables ride in: the sky's table in its first columns,
// the BRDF's in the last thirty-two, a row each
pub const TABLE_ATLAS_WIDTH : Int32 = 64

///|
pub const TABLE_BRDF_COLUMN : Int32 = 32

///|
pub const NOISE_ADDRESS : Int32 = 79_855_616

///|
pub const NOISE_SIDE : Int32 = 48

///|
pub const NOISE_SLOTS : Int32 = 2

///|
pub const NOISE_MAGIC : Int32 = 0x4E4F4953

///|
pub const NOISE_SLOT_BYTES : Int32 = 48 * 48 * 48 * 4

///|
pub const NOISE_SLOT_STRIDE : Int32 = 16 + NOISE_SLOT_BYTES

///|
pub const PLAN_MAGIC : Int32 = 0x31524641

///|
pub const INSTALL_MAGIC : Int32 = 0x31494641

///|
pub const TIME_MAGIC : Int32 = 0x54494D45

///|
pub const PARTICLE_MAGIC : Int32 = 0x50525443

///|
pub const PHYSICS_MAGIC : Int32 = 0x50485953

///|
pub const SCATTER_MAGIC : Int32 = 0x53435446

///|
pub const SKY_TABLE_MAGIC : Int32 = 0x534B5954

///|
// the space-time structure: id, centre xyz, radius, extent, metric, spare
pub const SPACE_TIME_WORDS : Int32 = 8

///|
// the celestial matter in it: id, axis xyz, inner, outer, temperature,
// brightness, timeScale, loopTicks, turbulence, kind
pub const CELESTIAL_WORDS : Int32 = 12

///|
pub const STRUCTURE_WORDS : Int32 = SPACE_TIME_WORDS + CELESTIAL_WORDS

///|
pub const INSTALL_STRUCTURE : Int32 = 39

///|
// the key light in the world frame: three Int64, each as its low and high word
pub const INSTALL_LIGHT : Int32 = 39 + STRUCTURE_WORDS

///|
pub const INSTALL_HEADER_WORDS : Int32 = INSTALL_LIGHT + 6

///|
pub const REQUEST_STAR_FIELD : Int32 = 69

///|
pub const REQUEST_APERTURE : Int32 = 70

///|
pub const REQUEST_FOCUS : Int32 = 71

///|
// how many entities the frame leaves out. Each is named after the records it
// draws, by CULLED_WORDS: what a plan carries of them (V2 work package 3.3
// step 5)
pub const REQUEST_CULLED : Int32 = 72

///|
pub const REQUEST_STRUCTURE : Int32 = 73

///|
// the origin of the render frame, a world position as three low and high word
// pairs, and the key light beside it in the world frame: a plan carries every
// position relative to that origin
pub const REQUEST_VIEW : Int32 = 73 + STRUCTURE_WORDS

///|
// what a plan carries of an entity the frame leaves out: its id and where it
// stands in the render frame, three floats. The frame does its full work — a
// matrix, the hash of every field, a record of PLAN_RECORD_WORDS — only for
// what it draws
pub const CULLED_WORDS : Int32 = 4

///|
pub const REQUEST_LIGHT : Int32 = REQUEST_VIEW + 6

///|
// the key light's shadow box in the light's own frame, five floats: the
// centre's x and y, the half-width (a square box, SHADOW_SIZE texels wide),
// and how near and how far the box reaches in front of the light. The frame
// fitted it to what it draws; the renderer builds its matrix from these
// words and from none of its own
pub const REQUEST_SHADOW : Int32 = REQUEST_LIGHT + 6

///|
pub const REQUEST_AUTO_EXPOSURE : Int32 = REQUEST_SHADOW + 5

///|

///|
// the colour space texture bytes and hex colours are read in: 0 the gamma of
// 2.2, 1 sRGB. The renderer decodes by it, averages a colour map's mips in
// linear light under it, and every hex colour it turns into radiance follows
pub const REQUEST_COLOUR_SPACE : Int32 = REQUEST_AUTO_EXPOSURE + 1

///|
// the BRDF a frame shades with: 0 the one the engine always had, 1 the
// energy-conserving model
pub const REQUEST_BRDF_MODEL : Int32 = REQUEST_COLOUR_SPACE + 1

///|
pub const REQUEST_HEADER_WORDS : Int32 = REQUEST_BRDF_MODEL + 1

///|
pub const ENT_SHELL_EDGE : Int32 = 66

///|
pub const ENT_SHELL_RIM : Int32 = 67

///|
pub const ENT_LINE_WIDTH : Int32 = 68

///|
pub const ENT_SHADING : Int32 = 69

///|
pub const ENT_TOON_SOFTNESS : Int32 = 70

///|
pub const ENT_OUTLINE_WIDTH : Int32 = 71

///|
pub const ENT_OUTLINE_COLOR : Int32 = 72

///|
pub const ENT_ANISOTROPY : Int32 = 73

///|
pub const ENT_ANISOTROPY_ROTATION : Int32 = 74

///|
pub const ENT_TEX_LIGHT_RAMP : Int32 = 75

///|
pub const ENT_IOR : Int32 = 76

///|
pub const ENT_BONE_BASE : Int32 = 77

///|
pub const ENTITY_WORDS : Int32 = ENT_BONE_BASE + 1

///|
// what a plan's record of a drawn entity carries beyond an entity's own words:
// the key of its instanced group and the hash of its matrices, two words each,
// mixed where the record is written and kept with it from frame to frame while
// the entity stands still. An observation and an installation carry the
// entity's words alone
pub const ENT_KEY_LO : Int32 = ENTITY_WORDS

///|
pub const ENT_KEY_HI : Int32 = ENT_KEY_LO + 1

///|
pub const ENT_MATRIX_LO : Int32 = ENT_KEY_HI + 1

///|
pub const ENT_MATRIX_HI : Int32 = ENT_MATRIX_LO + 1

///|
pub const PLAN_RECORD_WORDS : Int32 = ENT_MATRIX_HI + 1

///|
pub const METRIC_STAR_FIELD : Int32 = 59

///|
pub const METRIC_SPACE_TIME : Int32 = 60

///|
pub const METRIC_CELESTIAL : Int32 = 60 + SPACE_TIME_WORDS

///|
pub const METRIC_APERTURE : Int32 = METRIC_CELESTIAL + CELESTIAL_WORDS

///|
pub const METRIC_FOCUS : Int32 = METRIC_APERTURE + 1

///|
// the high words of the camera position and target, each an Int64
pub const METRIC_CAMERA_X_HI : Int32 = METRIC_FOCUS + 1

///|
pub const METRIC_CAMERA_Y_HI : Int32 = METRIC_CAMERA_X_HI + 1

///|
pub const METRIC_CAMERA_Z_HI : Int32 = METRIC_CAMERA_X_HI + 2

///|
pub const METRIC_TARGET_X_HI : Int32 = METRIC_CAMERA_X_HI + 3

///|
pub const METRIC_TARGET_Y_HI : Int32 = METRIC_CAMERA_X_HI + 4

///|
pub const METRIC_TARGET_Z_HI : Int32 = METRIC_CAMERA_X_HI + 5

///|
// the anchor of the 32-bit frame, a world place as three low and high word pairs
pub const METRIC_ANCHOR_X_LO : Int32 = METRIC_TARGET_Z_HI + 1

///|
pub const METRIC_ANCHOR_X_HI : Int32 = METRIC_ANCHOR_X_LO + 1

///|
pub const METRIC_ANCHOR_Y_LO : Int32 = METRIC_ANCHOR_X_LO + 2

///|
pub const METRIC_ANCHOR_Y_HI : Int32 = METRIC_ANCHOR_X_LO + 3

///|
pub const METRIC_ANCHOR_Z_LO : Int32 = METRIC_ANCHOR_X_LO + 4

///|
pub const METRIC_ANCHOR_Z_HI : Int32 = METRIC_ANCHOR_X_LO + 5

///|
// the entity budget of the world the observation reads, one of the four tiers
pub const METRIC_ENTITY_CAPACITY : Int32 = METRIC_ANCHOR_Z_HI + 1

///|
pub const METRIC_AUTO_EXPOSURE : Int32 = METRIC_ENTITY_CAPACITY + 1

///|
pub const METRIC_COLOUR_SPACE : Int32 = METRIC_AUTO_EXPOSURE + 1

///|
pub const METRIC_BRDF_MODEL : Int32 = METRIC_COLOUR_SPACE + 1

///|
pub const METRIC_SLOTS : Int32 = METRIC_BRDF_MODEL + 1

///|
pub const PARTICLE_FLOATS : Int32 = 25

///|
pub const ENT_ID : Int32 = 0

///|
pub const ENT_SHAPE : Int32 = 1

///|
// a position is three pairs of words. In a plan the first of each pair is the
// f32 of the render-frame Q16.16 and the second is zero; in an observation and
// an installation they are the low and the high word of the world-frame Int64
pub const ENT_POS_X : Int32 = 2

///|
pub const ENT_POS_X_HI : Int32 = 3

///|
pub const ENT_POS_Y : Int32 = 4

///|
pub const ENT_POS_Y_HI : Int32 = 5

///|
pub const ENT_POS_Z : Int32 = 6

///|
pub const ENT_POS_Z_HI : Int32 = 7

///|
pub const ENT_SCALE_X : Int32 = 8

///|
pub const ENT_SCALE_Y : Int32 = 9

///|
pub const ENT_SCALE_Z : Int32 = 10

///|
pub const ENT_ROT_X : Int32 = 11

///|
pub const ENT_ROT_Y : Int32 = 12

///|
pub const ENT_ROT_Z : Int32 = 13

///|
pub const ENT_COLOR : Int32 = 14

///|
pub const ENT_METALLIC : Int32 = 15

///|
pub const ENT_ROUGHNESS : Int32 = 16

///|
pub const ENT_EMISSIVE : Int32 = 17

///|
pub const ENT_PATTERN : Int32 = 18

///|
pub const ENT_PATTERN_SCALE : Int32 = 19

///|
pub const ENT_CLEARCOAT : Int32 = 20

///|
pub const ENT_MESH_ID : Int32 = 21

///|
pub const ENT_TEX_COLOR : Int32 = 22

///|
pub const ENT_TEX_NORMAL : Int32 = 23

///|
pub const ENT_TEX_ROUGHNESS : Int32 = 24

///|
pub const ENT_TEX_EMISSIVE : Int32 = 25

///|
pub const ENT_PARENT_ID : Int32 = 26

///|
pub const ENT_MODEL : Int32 = 27

///|
pub const ENT_NORMAL_MATRIX : Int32 = 43

///|
pub const ENT_UV_SCALE_X : Int32 = 52

///|
pub const ENT_UV_SCALE_Y : Int32 = 53

///|
pub const ENT_UV_OFFSET_X : Int32 = 54

///|
pub const ENT_UV_OFFSET_Y : Int32 = 55

///|
pub const ENT_TEX_METALLIC : Int32 = 56

///|
pub const ENT_OPACITY : Int32 = 57

///|
pub const ENT_TRANSMISSION : Int32 = 58

///|
pub const ENT_ABSORPTION : Int32 = 59

///|
pub const ENT_SPECULAR : Int32 = 60

///|
pub const ENT_OPACITY_MODE : Int32 = 61

///|
pub const ENT_TEX_AO : Int32 = 62

///|
pub const ENT_TEX_HEIGHT : Int32 = 63

///|
pub const ENT_HEIGHT_SCALE : Int32 = 64

///|
pub const ENT_SCATTER : Int32 = 65

///|
pub const METRIC_PROTOCOL : Int32 = 1

///|
pub const METRIC_SEQUENCE : Int32 = 2

///|
pub const METRIC_SEED : Int32 = 3

///|
pub const METRIC_STATE_HASH_LO : Int32 = 4

///|
pub const METRIC_STATE_HASH_HI : Int32 = 5

///|
pub const METRIC_ENTITY_COUNT : Int32 = 6

///|
pub const METRIC_LAST_SPAWNED : Int32 = 7

///|
pub const METRIC_LAST_ERROR : Int32 = 8

///|
pub const METRIC_PLAN_HASH_LO : Int32 = 9

///|
pub const METRIC_PLAN_HASH_HI : Int32 = 10

///|
pub const METRIC_PLAN_LENGTH : Int32 = 11

///|
pub const METRIC_QUERY_ID : Int32 = 12

///|
pub const METRIC_CAMERA_X : Int32 = 13

///|
pub const METRIC_CAMERA_Y : Int32 = 14

///|
pub const METRIC_CAMERA_Z : Int32 = 15

///|
pub const METRIC_TARGET_X : Int32 = 16

///|
pub const METRIC_TARGET_Y : Int32 = 17

///|
pub const METRIC_TARGET_Z : Int32 = 18

///|
pub const METRIC_FRAME_WIDTH : Int32 = 19

///|
pub const METRIC_FRAME_HEIGHT : Int32 = 20

///|
pub const METRIC_STAGED : Int32 = 21

///|
pub const METRIC_INSTALL_HASH_LO : Int32 = 22

///|
pub const METRIC_INSTALL_HASH_HI : Int32 = 23

///|
pub const METRIC_INSTALL_REVISION : Int32 = 24

///|
pub const METRIC_EXPOSURE : Int32 = 25

///|
pub const METRIC_AMBIENT_COLOR : Int32 = 26

///|
pub const METRIC_AMBIENT_INTENSITY : Int32 = 27

///|
pub const METRIC_AO_STRENGTH : Int32 = 28

///|
pub const METRIC_AO_RADIUS : Int32 = 29

///|
pub const METRIC_BLOOM_STRENGTH : Int32 = 30

///|
pub const METRIC_BLOOM_THRESHOLD : Int32 = 31

///|
pub const METRIC_GRADE_SATURATION : Int32 = 32

///|
pub const METRIC_GRADE_CONTRAST : Int32 = 33

///|
pub const METRIC_GRADE_VIGNETTE : Int32 = 34

///|
pub const METRIC_GRADE_LIFT : Int32 = 35

///|
pub const METRIC_GRADE_GAMMA : Int32 = 36

///|
pub const METRIC_GRADE_GAIN : Int32 = 37

///|
pub const METRIC_GRADE_TONE : Int32 = 38

///|
pub const METRIC_LAST_BUILT_MESH : Int32 = 39

///|
pub const METRIC_CAMERA_FOCAL : Int32 = 40

///|
pub const METRIC_TICK : Int32 = 41

///|
pub const METRIC_TRACK_COUNT : Int32 = 42

///|
pub const METRIC_SKY_STRENGTH : Int32 = 43

///|
pub const METRIC_SHADOW_SOFTNESS : Int32 = 44

///|
pub const METRIC_LAMP_COUNT : Int32 = 45

///|
pub const METRIC_SSR_STRENGTH : Int32 = 46

///|
pub const METRIC_SCATTER_COUNT : Int32 = 47

///|
pub const METRIC_AMBIENT_MODEL : Int32 = 48

///|
pub const METRIC_LAMP_SHADOWS : Int32 = 49

///|
pub const METRIC_SIM_ACTIVE : Int32 = 50

///|
pub const METRIC_SIM_TICK : Int32 = 51

///|
pub const METRIC_SIM_CHECKPOINTS : Int32 = 52

///|
pub const METRIC_SIM_STEPS_LAST : Int32 = 53

///|
pub const METRIC_SIM_DIGEST_LO : Int32 = 54

///|
pub const METRIC_SIM_DIGEST_HI : Int32 = 55

///|
pub const METRIC_SKY_BACKGROUND : Int32 = 56

///|
pub const METRIC_HAZE : Int32 = 57

///|
pub const METRIC_HAZE_DISTANCE : Int32 = 58

///|
pub const TEX_SLOT_COLOR : Int32 = 0

///|
pub const TEX_SLOT_NORMAL : Int32 = 1

///|
pub const TEX_SLOT_ROUGHNESS : Int32 = 2

///|
pub const TEX_SLOT_EMISSIVE : Int32 = 3

///|
pub const TEX_SLOT_METALLIC : Int32 = 4

///|
pub const TEX_SLOT_AO : Int32 = 5

///|
pub const TEX_SLOT_HEIGHT : Int32 = 6

///|
pub const TEX_SLOT_LIGHT_RAMP : Int32 = 7

///|
pub const TEXTURE_SLOT_COUNT : Int32 = 8

///|
pub fn Entity::texture_slot(self : Entity, slot : Int32) -> Int32 {
  if slot == TEX_SLOT_COLOR {
    self.texture_id
  } else if slot == TEX_SLOT_NORMAL {
    self.normal_texture_id
  } else if slot == TEX_SLOT_ROUGHNESS {
    self.roughness_texture_id
  } else if slot == TEX_SLOT_EMISSIVE {
    self.emissive_texture_id
  } else if slot == TEX_SLOT_METALLIC {
    self.metallic_texture_id
  } else if slot == TEX_SLOT_AO {
    self.ao_texture_id
  } else if slot == TEX_SLOT_HEIGHT {
    self.height_texture_id
  } else if slot == TEX_SLOT_LIGHT_RAMP {
    self.light_ramp_texture_id
  } else {
    0
  }
}

///|
pub fn texture_slot_field(slot : Int32) -> String {
  if slot == TEX_SLOT_COLOR {
    "textureId"
  } else if slot == TEX_SLOT_NORMAL {
    "normalTextureId"
  } else if slot == TEX_SLOT_ROUGHNESS {
    "roughnessTextureId"
  } else if slot == TEX_SLOT_EMISSIVE {
    "emissiveTextureId"
  } else if slot == TEX_SLOT_METALLIC {
    "metallicTextureId"
  } else if slot == TEX_SLOT_AO {
    "aoTextureId"
  } else if slot == TEX_SLOT_HEIGHT {
    "heightTextureId"
  } else if slot == TEX_SLOT_LIGHT_RAMP {
    "lightRampTextureId"
  } else {
    ""
  }
}

///|
test "abi layout constants and texture slots stay consistent" {
  assert_eq(NOISE_SLOT_BYTES, NOISE_SIDE * NOISE_SIDE * NOISE_SIDE * 4)
  assert_eq(NOISE_SLOT_STRIDE, 442_384)
  assert_true(
    TEXTURE_INPUT_ADDRESS + 67_108_864 <= NOISE_ADDRESS &&
    NOISE_ADDRESS + NOISE_SLOTS * NOISE_SLOT_STRIDE <= MODEL_INPUT_ADDRESS,
  )
  assert_eq(ENT_BONE_BASE + 1, ENTITY_WORDS)
  assert_eq(ENT_BONE_BASE + 5, PLAN_RECORD_WORDS)
  assert_eq(METRIC_ANCHOR_Z_HI + 1, METRIC_ENTITY_CAPACITY)
  assert_eq(METRIC_ENTITY_CAPACITY + 1, METRIC_AUTO_EXPOSURE)
  assert_eq(METRIC_AUTO_EXPOSURE + 1, METRIC_COLOUR_SPACE)
  assert_eq(METRIC_COLOUR_SPACE + 1, METRIC_BRDF_MODEL)
  assert_eq(METRIC_BRDF_MODEL + 1, METRIC_SLOTS)
  assert_eq(REQUEST_FOCUS + 1, REQUEST_CULLED)
  assert_eq(REQUEST_CULLED + 1, REQUEST_STRUCTURE)
  assert_eq(REQUEST_STRUCTURE + STRUCTURE_WORDS, REQUEST_VIEW)
  assert_eq(REQUEST_VIEW + 6, REQUEST_LIGHT)
  assert_eq(REQUEST_LIGHT + 6, REQUEST_SHADOW)
  assert_eq(REQUEST_SHADOW + 5, REQUEST_AUTO_EXPOSURE)
  assert_eq(REQUEST_AUTO_EXPOSURE + 1, REQUEST_COLOUR_SPACE)
  assert_eq(REQUEST_COLOUR_SPACE + 1, REQUEST_BRDF_MODEL)
  assert_eq(REQUEST_BRDF_MODEL + 1, REQUEST_HEADER_WORDS)
  assert_eq(INSTALL_STRUCTURE + STRUCTURE_WORDS, INSTALL_LIGHT)
  assert_eq(INSTALL_LIGHT + 6, INSTALL_HEADER_WORDS)
  assert_eq(ENT_POS_Z_HI + 1, ENT_SCALE_X)
  assert_true(
    INSTALL_ADDRESS + (INSTALL_HEADER_WORDS + MAX_ENTITIES * ENTITY_WORDS) * 4 <=
    OBSERVE_ADDRESS,
  )
  assert_true(OBSERVE_ADDRESS + MAX_ENTITIES * ENTITY_WORDS * 4 <= BONE_ADDRESS)
  // the palettes are budgeted by draw and not by entity
  assert_true(BONE_ADDRESS + MAX_PALETTE_SLOTS * 16 * 4 <= MESH_INPUT_ADDRESS)
  assert_true(
    PLAN_ADDRESS + (REQUEST_HEADER_WORDS + MAX_ENTITIES * PLAN_RECORD_WORDS) * 4 <=
    PARTICLE_ADDRESS,
  )
  // every region that is sized by entities is laid out for the most any world
  // holds, so a world at any tier writes inside it
  assert_eq(MAX_ENTITIES, 4096)
  assert_true(
    PARTICLE_ADDRESS +
    (5 + 2 * MAX_ENTITIES + 4 * MAX_PARTICLE_TOTAL * PARTICLE_FLOATS) * 4 <=
    ML_INPUT_ADDRESS,
  )
  assert_true(CANONICAL_ADDRESS + CANONICAL_WORDS * 4 <= BRDF_TABLE_ADDRESS)
  assert_true(BRDF_TABLE_ADDRESS + BRDF_TABLE_BYTES <= CLUSTER_ADDRESS)
  assert_true(CLUSTER_ADDRESS + CLUSTER_REGION_WORDS * 4 < 83_886_080)
  assert_eq(TABLE_BRDF_COLUMN + 32, TABLE_ATLAS_WIDTH)
  assert_true(SKY_COLUMNS + 1 <= TABLE_BRDF_COLUMN)
  assert_true(
    TIME_ADDRESS + (4 + MAX_TRACKS * TRACK_SAMPLE_WORDS) * 4 <= SCATTER_ADDRESS,
  )
  assert_true(49 + 32 * MAX_TRACK_KEYS <= MAX_COMMAND_BYTES)
  let entity = Entity::{
    ..Entity::empty(),
    texture_id: 1,
    normal_texture_id: 2,
    roughness_texture_id: 3,
    emissive_texture_id: 4,
    metallic_texture_id: 5,
    ao_texture_id: 6,
    height_texture_id: 7,
    light_ramp_texture_id: 8,
  }
  for slot in 0..<TEXTURE_SLOT_COUNT {
    assert_eq(entity.texture_slot(slot), slot + 1)
    let name = texture_slot_field(slot)
    assert_true(name.length() > 0)
    for other in 0..<slot {
      assert_not_eq(name, texture_slot_field(other))
    }
  }
  assert_eq(entity.texture_slot(TEXTURE_SLOT_COUNT), 0)
  assert_eq(texture_slot_field(TEXTURE_SLOT_COUNT), "")
}
