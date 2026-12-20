///|
pub const PROTOCOL_VERSION : Int32 = @core.PROTOCOL_VERSION

///|
pub const PLAN_VERSION : Int32 = @core.PLAN_VERSION

///|
pub const FRAME_WIDTH : Int32 = @core.FRAME_WIDTH

///|
pub const FRAME_HEIGHT : Int32 = @core.FRAME_HEIGHT

///|
pub const MAX_FRAME_WIDTH : Int32 = @core.MAX_FRAME_WIDTH

///|
pub const MAX_FRAME_HEIGHT : Int32 = @core.MAX_FRAME_HEIGHT

///|
pub const MAX_COMMAND_BYTES : Int32 = @core.MAX_COMMAND_BYTES

///|
const INPUT_ADDRESS : Int32 = @core.INPUT_ADDRESS

///|
const PLAN_ADDRESS : Int32 = @core.PLAN_ADDRESS

///|
const INSTALL_ADDRESS : Int32 = @core.INSTALL_ADDRESS

///|
const INSTALL_STRUCTURE : Int32 = @core.INSTALL_STRUCTURE

///|
const REQUEST_STRUCTURE : Int32 = @core.REQUEST_STRUCTURE

///|
const OBSERVE_ADDRESS : Int32 = @core.OBSERVE_ADDRESS

///|
const REQUEST_HEADER_WORDS : Int32 = @core.REQUEST_HEADER_WORDS

///|
const INSTALL_HEADER_WORDS : Int32 = @core.INSTALL_HEADER_WORDS

///|
const ENTITY_WORDS : Int32 = @core.ENTITY_WORDS

///|
const PLAN_RECORD_WORDS : Int32 = @core.PLAN_RECORD_WORDS

///|
const PLAN_MAGIC : Int32 = @core.PLAN_MAGIC

///|
const INSTALL_MAGIC : Int32 = @core.INSTALL_MAGIC

///|
const ML_INPUT_ADDRESS : Int32 = @core.ML_INPUT_ADDRESS

///|
const ML_OUTPUT_ADDRESS : Int32 = @core.ML_OUTPUT_ADDRESS

///|
const ML_REFERENCE_ADDRESS : Int32 = @core.ML_REFERENCE_ADDRESS

///|
const ML_CHECKPOINT_ADDRESS : Int32 = @core.ML_CHECKPOINT_ADDRESS

///|
const MESH_INPUT_ADDRESS : Int32 = @core.MESH_INPUT_ADDRESS

///|
const TEXTURE_INPUT_ADDRESS : Int32 = @core.TEXTURE_INPUT_ADDRESS

///|
const MODEL_INPUT_ADDRESS : Int32 = @core.MODEL_INPUT_ADDRESS

///|
const BONE_ADDRESS : Int32 = @core.BONE_ADDRESS

///|
const MESH_HEADER_BYTES : Int32 = @core.MESH_HEADER_BYTES

///|
const MAX_DIFFUSION_VALUES : Int32 = @core.MAX_DIFFUSION_VALUES

///|
extern "wasm" fn memory_load_u8(address : Int32) -> Int32 =
  #|(func (param i32) (result i32) local.get 0 i32.load8_u)

///|
extern "wasm" fn memory_store_u8(address : Int32, value : Int32) -> Unit =
  #|(func (param i32 i32) local.get 0 local.get 1 i32.store8)

///|
extern "wasm" fn memory_store_i32(address : Int32, value : Int32) -> Unit =
  #|(func (param i32 i32) local.get 0 local.get 1 i32.store)

///|
extern "wasm" fn memory_load_f32(address : Int32) -> Float =
  #|(func (param i32) (result f32) local.get 0 f32.load)

///|
extern "wasm" fn memory_load_u32(address : Int32) -> UInt32 =
  #|(func (param i32) (result i32) local.get 0 i32.load)

///|
extern "wasm" fn memory_store_f32(address : Int32, value : Float) -> Unit =
  #|(func (param i32 f32) local.get 0 local.get 1 f32.store)

///|
fn host_metric(field : Int32, value : Int32) -> Unit = "agentfield" "metric"

///|
// one word of a record, at the byte the record begins. A plain function over
// an address worked out once per record, not a closure over where the record
// sits: the frame path writes sixty-seven words per entity, and a closure was
// made per call
fn put_at(at : Int32, offset : Int32, value : Int32) -> Unit {
  memory_store_i32(at + offset * 4, value)
}

///|
// what the frame before wrote of the entities that stand still (V2 work
// package 3.3, follow-up): where each one's record lies in the plan, the two
// words it added to the plan hash, and the hash of the mesh it draws. A frame
// keeps a record while no change reached an entity, no texture was put up or
// taken down, the frame is laid out from the same origin, no track can move
// the entity and the mesh it draws is the same; anything else is written
// whole, as every record was before. Nothing here is made per entity per
// frame
priv struct FrameCache {
  // the entity epoch and the texture counter the kept records were written
  // under, the render origin of those frames, and whether the plan holds any
  mut epoch : Int32
  mut textures : Int32
  mut origin : @core.Vec3L
  mut valid : Bool
  // the track epoch the animated set was read under, and the slots it covers
  mut tracks : Int32
  mut used : Int32
  // per slot: where the record stands in the plan (-1 none), the two words it
  // added to the plan hash and the hash of the mesh it draws (0 for a shape)
  at : FixedArray[Int32]
  lo : FixedArray[Int32]
  hi : FixedArray[Int32]
  mesh_lo : FixedArray[Int32]
  mesh_hi : FixedArray[Int32]
  // the slots a tick can change the record of
  mut animated : FixedArray[Bool]
  // what each slot added to the snapshot hash the last time it was hashed,
  // and the entity epoch that was under (Plan 62)
  snap : FixedArray[UInt64]
  mut snap_epoch : Int32
}

///|
priv struct Runtime {
  mut world : @core.World
  mut candidate : @core.World?
  mut plan_length : Int32
  mut plan_hash : UInt64
  mut install_length : Int32
  mut install_hash : UInt64
  mut install_revision : Int32
  // the install is a function of authored state alone, so it is kept from one
  // frame to the next while nothing that feeds it changed. What says whether
  // it did: the command counter (every command, and every change of which
  // world is active), the active world's own sequence and staged flag, and
  // the two stores' own counters
  mut install_valid : Bool
  mut install_epoch : Int32
  mut install_sequence : Int32
  mut install_staged : Int32
  mut install_meshes : Int32
  mut install_textures : Int32
  mut authored_changes : Int32
  // the epochs a frame's cache is keyed on: entity_changes counts every change
  // that may reach an entity (a command that touches one, a mesh built, a
  // revision begun, published or dropped), track_changes the ones that may
  // change which entities a tick moves
  mut entity_changes : Int32
  mut track_changes : Int32
  frame_cache : FrameCache
  mut cache_on : Bool
  mut fit_on : Bool
  mut frame_kept : Int32
  // the world the frame evaluates on, kept from the frame before
  // (frame_world): the entity epoch it was last put back whole under, and how
  // the last frame put it back, 2 a new copy, 1 whole, 0 where a tick can write
  mut frame_world : @core.World?
  mut world_on : Bool
  mut world_epoch : Int32
  mut world_restored : Int32
  // where the frame lays out the record of every entity it draws, per slot
  plan_offsets : FixedArray[Int32]
  mut diffusion_network : @core.DiffusionNetwork
  mut diffusion_loss : Float
  mut diffusion_initial_loss : Float
  mut diffusion_best_loss : Float
  mut diffusion_final_loss : Float
  mut last_built : Int32
  mut tick : Int32
  mut frame_width : Int32
  mut frame_height : Int32
  mut particle_length : Int32
  mut scatter_length : Int32
  mut palette_length : Int32
  // the blocks of what the frame draws (emit_clusters): the scratch a draw's
  // runs are read into, how many words the last frame wrote and how many
  // triangles it left out of each class; switched off, every draw is whole
  mut cluster_on : Bool
  cluster_scratch : FixedArray[Int32]
  cluster_planes : FixedArray[Float]
  mut cluster_length : Int32
  mut cluster_left_view : Int32
  mut cluster_left_cast : Int32
  mut cluster_reads : Int32
  staged_meshes : Array[@core.Mesh]
  staged_released_meshes : Array[@core.Mesh]
  staged_released_textures : Array[@core.Texture]
  mut staged_mesh_live : Int32
  mut staged_texture_live : Int32
  // the slots that hold nothing of the world a revision began on: free when it
  // began, or freed by it since. What a revision puts into one is its own
  // making, and a rollback puts nothing of it back
  staged_mesh_holes : FixedArray[Bool]
  staged_texture_holes : FixedArray[Bool]
  // the frame's matrices and normal matrices: one per entity slot, each with
  // floats of its own, written afresh every frame and never made per entity
  mut plan_matrices : FixedArray[@core.Mat4]
  mut plan_normals : FixedArray[FixedArray[Float]]
  mut shadow_fit : @core.ShadowFit
  mut evaluated_snapshot : UInt64
  mut evaluated_length : Int32
  noise_seeds : FixedArray[Int32]
  noise_textures : FixedArray[FixedArray[Byte]]
  mut noise_next : Int32
  mut sky_table_length : Int32
  mut sky_table_key : UInt64
  // counts the times the sky's table was written: the bridge composes its
  // atlas again when this moves
  mut sky_table_serial : Int32
  sky : @core.SkyTable
  // a bundle's scene is swapped in by reference, the one before kept until its
  // digests are judged
  mut meshes : @core.MeshStore
  mut textures : @core.TextureStore
  mut staged_mesh_count : Int32
  mut staged_texture_count : Int32
  sim_cache : @core.SimCache
  staged_sim_cache : @core.SimCache
}

///|
let runtime : Runtime = Runtime::{
  world: @core.World::new(),
  candidate: None,
  plan_length: 0,
  plan_hash: 0UL,
  install_length: 0,
  install_hash: 0UL,
  install_revision: 0,
  install_valid: false,
  install_epoch: 0,
  install_sequence: -1,
  install_staged: -1,
  install_meshes: -1,
  install_textures: -1,
  authored_changes: 0,
  entity_changes: 0,
  track_changes: 0,
  frame_cache: FrameCache::{
    epoch: 0,
    textures: 0,
    origin: @core.Vec3L::zero(),
    valid: false,
    tracks: 0,
    used: 0,
    at: FixedArray::make(@core.MAX_ENTITIES, -1),
    lo: FixedArray::make(@core.MAX_ENTITIES, 0),
    hi: FixedArray::make(@core.MAX_ENTITIES, 0),
    mesh_lo: FixedArray::make(@core.MAX_ENTITIES, 0),
    mesh_hi: FixedArray::make(@core.MAX_ENTITIES, 0),
    animated: FixedArray::make(@core.MAX_ENTITIES, false),
    snap: FixedArray::make(@core.MAX_ENTITIES, 0UL),
    snap_epoch: -1,
  },
  cache_on: true,
  fit_on: true,
  frame_kept: 0,
  frame_world: None,
  world_on: true,
  world_epoch: -1,
  world_restored: 2,
  plan_offsets: FixedArray::make(@core.MAX_ENTITIES, 0),
  diffusion_network: @core.DiffusionNetwork::new(1U),
  diffusion_loss: 0.0F,
  diffusion_initial_loss: 0.0F,
  diffusion_best_loss: 0.0F,
  diffusion_final_loss: 0.0F,
  last_built: 0,
  tick: 0,
  frame_width: FRAME_WIDTH,
  frame_height: FRAME_HEIGHT,
  particle_length: 0,
  scatter_length: 0,
  palette_length: 0,
  cluster_on: true,
  cluster_scratch: FixedArray::make(@core.CLUSTER_MAX_RUNS * 2, 0),
  cluster_planes: FixedArray::make(
    2 * @core.CLUSTER_CAMERA_PLANES * @core.CLUSTER_PLANE_FLOATS,
    0.0F,
  ),
  cluster_length: 0,
  cluster_left_view: 0,
  cluster_left_cast: 0,
  cluster_reads: 0,
  staged_meshes: [],
  staged_released_meshes: [],
  staged_released_textures: [],
  staged_mesh_live: 0,
  staged_texture_live: 0,
  staged_mesh_holes: FixedArray::make(@core.MAX_MESHES, false),
  staged_texture_holes: FixedArray::make(@core.MAX_TEXTURES, false),
  plan_matrices: FixedArray::make(0, @core.Mat4::identity()),
  plan_normals: FixedArray::make(0, FixedArray::make(9, 0.0F)),
  shadow_fit: @core.ShadowFit::new(0),
  evaluated_snapshot: 0UL,
  evaluated_length: 0,
  noise_seeds: FixedArray::make(@core.NOISE_SLOTS, -1),
  noise_textures: FixedArray::make(
    @core.NOISE_SLOTS,
    FixedArray::make(0, (0).to_byte()),
  ),
  noise_next: 0,
  sky_table_length: 0,
  sky_table_key: 0,
  sky_table_serial: 0,
  sky: @core.SkyTable::new(),
  meshes: @core.MeshStore::new(),
  textures: @core.TextureStore::new(),
  staged_mesh_count: 0,
  staged_texture_count: 0,
  sim_cache: @core.SimCache::new(),
  staged_sim_cache: @core.SimCache::new(),
}

///|
// a change that may reach the entity in any slot: every kept record of the
// frame before is dropped. A texture is counted by its store, and a mesh is
// not counted at all: a kept record remembers the hash of the mesh it draws
// and is compared where it is drawn (record_stands)
fn touch_entities() -> Unit {
  runtime.entity_changes += 1
  runtime.track_changes += 1
}

///|
fn active_sim_cache() -> @core.SimCache {
  if staged() {
    runtime.staged_sim_cache
  } else {
    runtime.sim_cache
  }
}

///|
fn lamp_slots(world : @core.World) -> FixedArray[Int32] {
  let count = world.lamp_count()
  let slots = FixedArray::make(count, 0)
  let mut found = 0
  for slot in 0..<world.used() {
    if found < count && world.lamp(slot).alive() {
      slots[found] = slot
      found += 1
    }
  }
  slots
}

///|
fn staged() -> Bool {
  match runtime.candidate {
    Some(_) => true
    None => false
  }
}

///|
// the slots that hold nothing when a revision starts: a rolled-back revision
// leaves them empty again, whatever it put into them
fn remember_holes() -> Unit {
  for index in 0..<@core.MAX_MESHES {
    runtime.staged_mesh_holes[index] = runtime.meshes.get(index + 1) is None
  }
  for index in 0..<@core.MAX_TEXTURES {
    runtime.staged_texture_holes[index] = runtime.textures.get(index + 1)
      is None
  }
}

///|
// whether what stands in a slot, if anything, is the revision's own making: the
// slot was beyond the store or held nothing when the revision began, or the
// revision released what it held. An id outside the store is nobody's
fn mesh_of_revision(id : Int32) -> Bool {
  id >= 1 &&
  id <= @core.MAX_MESHES &&
  (id > runtime.staged_mesh_count || runtime.staged_mesh_holes[id - 1])
}

///|
fn texture_of_revision(id : Int32) -> Bool {
  id >= 1 &&
  id <= @core.MAX_TEXTURES &&
  (id > runtime.staged_texture_count || runtime.staged_texture_holes[id - 1])
}

///|
// a mesh as it is before the revision releases it, once per revision
fn stage_release_mesh(id : Int32) -> Unit {
  if staged() && !mesh_of_revision(id) {
    match runtime.meshes.get(id) {
      Some(mesh) => {
        let mut known = false
        for saved in runtime.staged_released_meshes {
          if saved.id == id {
            known = true
          }
        }
        if !known {
          runtime.staged_released_meshes.push(mesh)
        }
      }
      None => ()
    }
  }
}

///|
fn stage_release_texture(id : Int32) -> Unit {
  if staged() && !texture_of_revision(id) {
    match runtime.textures.get(id) {
      Some(texture) => {
        let mut known = false
        for saved in runtime.staged_released_textures {
          if saved.id == id {
            known = true
          }
        }
        if !known {
          runtime.staged_released_textures.push(texture)
        }
      }
      None => ()
    }
  }
}

///|
// remember a mesh as it is before the revision changes it, once per revision
fn stage_mesh(id : Int32) -> Unit {
  if staged() && !mesh_of_revision(id) {
    match runtime.meshes.get(id) {
      Some(mesh) => {
        let mut known = false
        for saved in runtime.staged_meshes {
          if saved.id == id {
            known = true
          }
        }
        if !known {
          runtime.staged_meshes.push(mesh)
        }
      }
      None => ()
    }
  }
}

///|
// the frame's per-slot buffers follow the entity budget, and only upwards: a
// smaller budget keeps the slots it had
fn frame_slots(capacity : Int32) -> Unit {
  if runtime.plan_matrices.length() < capacity {
    runtime.plan_matrices = FixedArray::makei(capacity, fn(_ : Int32) {
      @core.Mat4::{ values: FixedArray::make(16, 0.0F), }
    })
    runtime.plan_normals = FixedArray::makei(capacity, fn(_ : Int32) {
      FixedArray::make(9, 0.0F)
    })
  }
  if runtime.shadow_fit.radii.length() < capacity {
    runtime.shadow_fit = @core.ShadowFit::new(capacity)
  }
}

///|
fn active_world() -> @core.World {
  match runtime.candidate {
    Some(world) => world
    None => runtime.world
  }
}

///|
fn active_copy() -> @core.World {
  match runtime.candidate {
    Some(world) => world.copy()
    None => runtime.world.copy()
  }
}

///|
fn record_failure(code : Int32) -> Int32 {
  match runtime.candidate {
    Some(world) => {
      let _ = world.fail(code)
      runtime.candidate = Some(world)
      code
    }
    None => runtime.world.fail(code)
  }
}

///|
#export_name("protocol_version")
pub fn protocol_version() -> Int32 {
  PROTOCOL_VERSION
}

///|
#export_name("plan_version")
pub fn plan_version() -> Int32 {
  PLAN_VERSION
}

///|
fn frame_size_valid(width : Int32, height : Int32) -> Bool {
  width >= @core.MIN_FRAME &&
  width <= MAX_FRAME_WIDTH &&
  height >= @core.MIN_FRAME &&
  height <= MAX_FRAME_HEIGHT &&
  width % 4 == 0 &&
  height % 4 == 0
}

///|
#export_name("frame_width")
pub fn frame_width() -> Int32 {
  runtime.frame_width
}

///|
#export_name("frame_height")
pub fn frame_height() -> Int32 {
  runtime.frame_height
}

///|
#export_name("plan_address")
pub fn plan_address() -> Int32 {
  PLAN_ADDRESS
}

///|
#export_name("plan_length")
pub fn plan_length() -> Int32 {
  runtime.plan_length
}

///|
#export_name("install_address")
pub fn install_address() -> Int32 {
  INSTALL_ADDRESS
}

///|
#export_name("install_length")
pub fn install_length() -> Int32 {
  runtime.install_length
}

///|
#export_name("begin_revision")
pub fn begin_revision() -> Int32 {
  match runtime.candidate {
    Some(_) => @core.ERR_BUSY
    None => {
      runtime.authored_changes += 1
      touch_entities()
      runtime.candidate = Some(runtime.world.copy())
      runtime.staged_mesh_count = runtime.meshes.count()
      runtime.staged_texture_count = runtime.textures.count()
      runtime.staged_meshes.clear()
      runtime.staged_released_meshes.clear()
      runtime.staged_released_textures.clear()
      runtime.staged_mesh_live = runtime.meshes.live()
      runtime.staged_texture_live = runtime.textures.live()
      remember_holes()
      runtime.staged_sim_cache.clear()
      @core.ERR_NONE
    }
  }
}

///|
#export_name("commit_revision")
pub fn commit_revision() -> Int32 {
  match runtime.candidate {
    Some(world) => {
      let next_author = world.sim_author_hash()
      runtime.world = world
      runtime.candidate = None
      if runtime.sim_cache.author() != next_author {
        if runtime.staged_sim_cache.ready() &&
          runtime.staged_sim_cache.author() == next_author {
          runtime.sim_cache.adopt(runtime.staged_sim_cache)
        } else {
          runtime.sim_cache.clear()
        }
      }
      runtime.staged_sim_cache.clear()
      runtime.staged_meshes.clear()
      runtime.staged_released_meshes.clear()
      runtime.staged_released_textures.clear()
      runtime.plan_length = 0
      runtime.plan_hash = 0UL
      runtime.install_length = 0
      runtime.install_hash = 0UL
      runtime.install_revision = 0
      runtime.authored_changes += 1
      // the world is another one now, whatever the sequence says
      touch_entities()
      runtime.install_valid = false
      @core.ERR_NONE
    }
    None => @core.ERR_NOT_FOUND
  }
}

///|
#export_name("rollback_revision")
pub fn rollback_revision() -> Int32 {
  match runtime.candidate {
    Some(_) => {
      runtime.candidate = None
      runtime.authored_changes += 1
      // the frame before may have been the revision's: its records say of a
      // world that is gone
      touch_entities()
      runtime.install_valid = false
      let had_resources = runtime.meshes.live() != runtime.staged_mesh_live ||
        runtime.textures.live() != runtime.staged_texture_live ||
        runtime.staged_meshes.length() > 0
      // what the revision put into a slot that was free goes, then what it added on top
      for index in 0..<@core.MAX_MESHES {
        if runtime.staged_mesh_holes[index] {
          runtime.meshes.forget(index + 1)
        }
      }
      for index in 0..<@core.MAX_TEXTURES {
        if runtime.staged_texture_holes[index] {
          runtime.textures.forget(index + 1)
        }
      }
      runtime.meshes.truncate(runtime.staged_mesh_count)
      runtime.textures.truncate(runtime.staged_texture_count)
      // one the revision released is back in its slot, as it was right before
      for mesh in runtime.staged_released_meshes {
        runtime.meshes.restore(mesh)
      }
      for texture in runtime.staged_released_textures {
        runtime.textures.restore(texture)
      }
      // then a mesh the revision baked, coloured or skinned goes back to what it
      // was at the start, which wins when the revision did both
      for mesh in runtime.staged_meshes {
        runtime.meshes.restore(mesh)
      }
      runtime.staged_meshes.clear()
      runtime.staged_released_meshes.clear()
      runtime.staged_released_textures.clear()
      runtime.staged_sim_cache.clear()
      if had_resources {
        runtime.install_revision = 0
      }
      @core.ERR_NONE
    }
    None => @core.ERR_NOT_FOUND
  }
}

///|
#export_name("apply")
pub fn apply(length : Int32) -> Int32 {
  // counted before anything is read: a refused command costs a re-emission
  // and never a stale one
  runtime.authored_changes += 1
  if length < 1 || length > MAX_COMMAND_BYTES {
    return record_failure(@core.ERR_MALFORMED)
  }
  let input : FixedArray[Byte] = FixedArray::make(length, b'\x00')
  for i in 0..<length {
    input[i] = memory_load_u8(INPUT_ADDRESS + i).to_byte()
  }
  if input[0].to_int() == @core.CMD_MESH_BUILD {
    return apply_mesh_build(input)
  }
  let candidate = active_copy()
  match @core.decode(input) {
    Err(code) => record_failure(code)
    Ok(command) => {
      if command.touches_entities() {
        runtime.entity_changes += 1
        match command {
          @core.Command::Track(_)
          | @core.Command::TrackClear(_)
          | @core.Command::Reset(_) => runtime.track_changes += 1
          _ => ()
        }
      }
      let code = match command {
        @core.Command::SpawnMesh(mesh_id, _, _, _, _) =>
          match runtime.meshes.get(mesh_id) {
            None => @core.ERR_NOT_FOUND
            Some(mesh) =>
              // a skin names entities: they have to exist when its mesh is drawn
              if @core.missing_bone(candidate, mesh.bones()) != 0 {
                @core.ERR_NOT_FOUND
              } else {
                @core.apply(candidate, command)
              }
          }
        @core.Command::Delete(id) =>
          if @core.bone_in_use(candidate, runtime.meshes, id) ||
            @core.bone_in_use(runtime.world, runtime.meshes, id) {
            @core.ERR_BUSY
          } else {
            @core.apply(candidate, command)
          }
        @core.Command::Texture(_, texture_id) =>
          if texture_id > 0 && runtime.textures.get(texture_id) is None {
            @core.ERR_NOT_FOUND
          } else {
            @core.apply(candidate, command)
          }
        @core.Command::NormalTexture(_, texture_id) =>
          if texture_id > 0 && runtime.textures.get(texture_id) is None {
            @core.ERR_NOT_FOUND
          } else {
            @core.apply(candidate, command)
          }
        @core.Command::RoughnessTexture(_, texture_id) =>
          if texture_id > 0 && runtime.textures.get(texture_id) is None {
            @core.ERR_NOT_FOUND
          } else {
            @core.apply(candidate, command)
          }
        @core.Command::EmissiveTexture(_, texture_id) =>
          if texture_id > 0 && runtime.textures.get(texture_id) is None {
            @core.ERR_NOT_FOUND
          } else {
            @core.apply(candidate, command)
          }
        @core.Command::MetallicTexture(_, texture_id) =>
          if texture_id > 0 && runtime.textures.get(texture_id) is None {
            @core.ERR_NOT_FOUND
          } else {
            @core.apply(candidate, command)
          }
        @core.Command::AoTexture(_, texture_id) =>
          if texture_id > 0 && runtime.textures.get(texture_id) is None {
            @core.ERR_NOT_FOUND
          } else {
            @core.apply(candidate, command)
          }
        @core.Command::HeightTexture(_, texture_id) =>
          if texture_id > 0 && runtime.textures.get(texture_id) is None {
            @core.ERR_NOT_FOUND
          } else {
            @core.apply(candidate, command)
          }
        @core.Command::Reset(_) => {
          runtime.tick = 0
          active_sim_cache().clear()
          let code = @core.apply(candidate, command)
          // the world a reset leaves has none of the entities a skin names:
          // every skin goes with the world it was bound to. Remembered first,
          // so a revision that is dropped brings them back
          if code == @core.ERR_NONE {
            for id in 1..<=runtime.meshes.count() {
              match runtime.meshes.get(id) {
                Some(mesh) => if mesh.is_skinned() { stage_mesh(id) }
                None => ()
              }
            }
            ignore(runtime.meshes.clear_skins())
          }
          code
        }
        @core.Command::Anchor(_) => {
          // the cached particle states are written in the anchor's own frame
          active_sim_cache().clear()
          @core.apply(candidate, command)
        }
        @core.Command::Frame(width, height) =>
          if frame_size_valid(width, height) {
            runtime.frame_width = width
            runtime.frame_height = height
            @core.apply(candidate, command)
          } else {
            @core.ERR_INVALID_VALUE
          }
        _ => @core.apply(candidate, command)
      }
      if code < 0 {
        record_failure(code)
      } else {
        match runtime.candidate {
          Some(_) => runtime.candidate = Some(candidate)
          None => runtime.world = candidate
        }
        code
      }
    }
  }
}

///|
fn evaluated_copy(tick : Int32) -> @core.World {
  let world = active_copy()
  world.evaluate(tick)
  world
}

///|
// the world the frame evaluates on. It is kept from the frame before and put
// back from the active world where that changed: whole when an entity may have
// changed, which is the count the frame cache is keyed on (every command but
// the camera, its focal length, the key light, the environment, the frame's
// size and a ping; a reset and a revision included), and otherwise only what a
// tick can write (World::restore_into). Switched off (`world_cache`), it is a
// fresh copy every frame, as it was
fn frame_world() -> (@core.World, Bool) {
  let active = active_world()
  if !runtime.world_on {
    runtime.world_restored = 2
    return (active.copy(), true)
  }
  match runtime.frame_world {
    Some(kept) =>
      if runtime.world_epoch == runtime.entity_changes {
        let whole = active.restore_into(kept, false)
        runtime.world_restored = if whole { 1 } else { 0 }
        return (kept, whole)
      }
    None => ()
  }
  let fresh = active.copy()
  runtime.frame_world = Some(fresh)
  runtime.world_epoch = runtime.entity_changes
  runtime.world_restored = 1
  (fresh, true)
}

///|
// a copy of the authored world for a readout (the evaluated readout, a field
// sampled on demand), made afresh: the simulation is stepped on it before the
// tracks are evaluated on it, since evaluation is not idempotent and the
// simulation must read the authored poses. A frame takes the kept one instead
fn read_evaluated(tick : Int32) -> Result[@core.World, Int32] {
  let world = active_copy()
  let mut stepped : @core.ParticleSimState? = None
  if world.sim_needed() {
    match
      active_sim_cache().evaluate(world, tick, @core.MAX_SIM_STEPS_PER_CALL) {
      Ok(sim) => stepped = Some(sim)
      Err(code) => return Err(code)
    }
  }
  world.evaluate(tick)
  world.attach_sim(stepped)
  Ok(world)
}

///|
fn frame_evaluated(tick : Int32) -> Result[@core.World, Int32] {
  // the world of this frame is the kept one, put back from the authored world
  // where a tick can write: the simulation is stepped on it before the tracks
  // are evaluated on it, since evaluation is not idempotent and the simulation
  // must read the authored poses
  let (world, fresh) = frame_world()
  let mut stepped : @core.ParticleSimState? = None
  if world.sim_needed() {
    match
      active_sim_cache().evaluate(world, tick, @core.MAX_SIM_STEPS_PER_CALL) {
      Ok(sim) => stepped = Some(sim)
      Err(code) => return Err(code)
    }
  }
  world.evaluate_kept(tick, fresh)
  world.attach_sim(stepped)
  Ok(world)
}

///|
#export_name("warm_simulation")
pub fn warm_simulation(target_tick : Int32, budget : Int32) -> Int32 {
  if target_tick < 0 || target_tick > @core.MAX_TICK {
    return @core.ERR_INVALID_VALUE
  }
  let authored = active_world()
  if !authored.sim_needed() {
    return target_tick
  }
  let (reached, _, _) = active_sim_cache().warm(authored, target_tick, budget)
  reached
}

///|
#export_name("sim_active")
pub fn sim_active() -> Int32 {
  if active_world().sim_needed() {
    1
  } else {
    0
  }
}

///|
#export_name("sim_checkpoints")
pub fn sim_checkpoints() -> Int32 {
  active_sim_cache().checkpoint_count()
}

///|
#export_name("sim_last_steps")
pub fn sim_last_steps() -> Int32 {
  active_sim_cache().last_steps()
}

///|
#export_name("sim_digest_lo")
pub fn sim_digest_lo() -> Int32 {
  hash_lo(active_sim_cache().current_digest())
}

///|
#export_name("sim_digest_hi")
pub fn sim_digest_hi() -> Int32 {
  hash_hi(active_sim_cache().current_digest())
}

///|
#export_name("tick")
pub fn tick() -> Int32 {
  runtime.tick
}

///|
#export_name("revision")
pub fn revision() -> Int32 {
  match runtime.candidate {
    Some(world) => 2 * world.sequence() + 1
    None => 2 * runtime.world.sequence()
  }
}

///|
#export_name("tick_rate")
pub fn tick_rate() -> Int32 {
  @core.TICK_RATE
}

///|
#export_name("mesh_address")
pub fn mesh_address() -> Int32 {
  MESH_INPUT_ADDRESS
}

///|
#export_name("mesh_upload")
pub fn mesh_upload(vertex_count : Int32, index_count : Int32) -> Int32 {
  if vertex_count < 3 ||
    vertex_count > @core.MAX_MESH_VERTICES ||
    index_count < 3 ||
    index_count > @core.MAX_MESH_INDICES ||
    index_count % 3 != 0 {
    return @core.ERR_INVALID_VALUE
  }
  let float_count = vertex_count * @core.MESH_VERTEX_FLOATS
  let vertices = FixedArray::make(float_count, 0.0F)
  for index in 0..<float_count {
    vertices[index] = memory_load_f32(MESH_INPUT_ADDRESS + index * 4)
  }
  let indices = FixedArray::make(index_count, 0U)
  let index_address = MESH_INPUT_ADDRESS + float_count * 4
  for index in 0..<index_count {
    indices[index] = memory_load_u32(index_address + index * 4)
  }
  runtime.meshes.upload(vertices, indices)
}

///|
#export_name("mesh_update")
pub fn mesh_update(id : Int32) -> Int32 {
  let count = match runtime.meshes.get(id) {
    Some(mesh) => mesh.vertex_count()
    None => return @core.ERR_NOT_FOUND
  }
  let float_count = count * @core.MESH_VERTEX_FLOATS
  let vertices = FixedArray::make(float_count, 0.0F)
  for index in 0..<float_count {
    vertices[index] = memory_load_f32(MESH_INPUT_ADDRESS + index * 4)
  }
  runtime.meshes.update(id, vertices)
}

///|
// the meshes the store holds: a released slot is not one
#export_name("mesh_count")
pub fn mesh_count() -> Int32 {
  runtime.meshes.live()
}

///|
// the first entity that draws the mesh, 0 when none does
#export_name("mesh_referrer")
pub fn mesh_referrer(id : Int32) -> Int32 {
  let world = active_world()
  let mut found = 0
  for index in 0..<world.used() {
    let entity = world.entity(index)
    if entity.alive() && entity.mesh_id() == id {
      found = entity.id()
      break
    }
  }
  found
}

///|
#export_name("mesh_release")
pub fn mesh_release(id : Int32) -> Int32 {
  if runtime.meshes.get(id) is None {
    return @core.ERR_NOT_FOUND
  }
  if mesh_referrer(id) != 0 {
    return @core.ERR_BUSY
  }
  stage_release_mesh(id)
  let code = runtime.meshes.release(id)
  // the slot holds nothing of the world the revision began on from now on
  if code == @core.ERR_NONE && staged() && id >= 1 && id <= @core.MAX_MESHES {
    runtime.staged_mesh_holes[id - 1] = true
  }
  code
}

///|
#export_name("mesh_data_address")
pub fn mesh_data_address() -> Int32 {
  MODEL_INPUT_ADDRESS
}

///|
fn apply_mesh_build(input : FixedArray[Byte]) -> Int32 {
  let (kind, params, data_count) = match @core.decode_mesh_build(input) {
    Ok(command) => command
    Err(code) => return record_failure(code)
  }
  let data = FixedArray::makei(data_count, fn(index : Int32) -> Float {
    memory_load_f32(MODEL_INPUT_ADDRESS + index * 4)
  })
  let candidate = active_copy()
  let id = @core.apply_build(candidate, runtime.meshes, kind, params, data)
  if id < 0 {
    return record_failure(id)
  }
  // the world is replaced by the one the change was made on
  runtime.authored_changes += 1
  runtime.entity_changes += 1
  match runtime.candidate {
    Some(_) => runtime.candidate = Some(candidate)
    None => runtime.world = candidate
  }
  runtime.last_built = id
  id
}

///|
#export_name("mesh_read")
pub fn mesh_read(id : Int32) -> Int32 {
  match runtime.meshes.get(id) {
    Some(mesh) => {
      let vertex_count = mesh.vertex_count()
      let index_count = mesh.index_count()
      let bounds = mesh.bounds()
      memory_store_i32(MESH_INPUT_ADDRESS, vertex_count)
      memory_store_i32(MESH_INPUT_ADDRESS + 4, index_count)
      memory_store_f32(MESH_INPUT_ADDRESS + 8, bounds.min_x)
      memory_store_f32(MESH_INPUT_ADDRESS + 12, bounds.min_y)
      memory_store_f32(MESH_INPUT_ADDRESS + 16, bounds.min_z)
      memory_store_f32(MESH_INPUT_ADDRESS + 20, bounds.max_x)
      memory_store_f32(MESH_INPUT_ADDRESS + 24, bounds.max_y)
      memory_store_f32(MESH_INPUT_ADDRESS + 28, bounds.max_z)
      let float_count = vertex_count * @core.MESH_VERTEX_FLOATS
      for index in 0..<float_count {
        memory_store_f32(
          MESH_INPUT_ADDRESS + MESH_HEADER_BYTES + index * 4,
          mesh.vertices[index],
        )
      }
      for index in 0..<index_count {
        memory_store_i32(
          MESH_INPUT_ADDRESS + MESH_HEADER_BYTES + float_count * 4 + index * 4,
          mesh.indices[index].reinterpret_as_int(),
        )
      }
      let plain = MESH_HEADER_BYTES + (float_count + index_count) * 4
      match mesh.bake() {
        None => plain
        Some(baked) => {
          // the baked fields follow the indices: a four-word header, then one
          // array per channel, each a value per vertex
          let base = MESH_INPUT_ADDRESS + plain
          memory_store_i32(base, baked.channels)
          memory_store_i32(base + 4, baked.rays)
          memory_store_i32(base + 8, baked.seed)
          memory_store_f32(base + 12, baked.max_thickness)
          let count = vertex_count
          for index in 0..<count {
            memory_store_f32(base + 16 + index * 4, baked.ao[index])
            memory_store_f32(
              base + 16 + (count + index) * 4,
              baked.curvature[index],
            )
            memory_store_f32(
              base + 16 + (2 * count + index) * 4,
              baked.thickness[index],
            )
          }
          plain + (4 + 3 * count) * 4
        }
      }
    }
    None => 0
  }
}

///|
#export_name("mesh_subdivide")
pub fn mesh_subdivide(id : Int32, levels : Int32) -> Int32 {
  let result = runtime.meshes.subdivide(id, levels)
  if result > 0 {
    runtime.last_built = result
  }
  result
}

///|
// twenty words at MODEL_INPUT: vertices, triangles, quads, edges, boundary
// edges, non-manifold edges, the largest valence, the valence sum, watertight
// and manifold; then winding conflicts, non-manifold vertices, degenerate and
// sliver triangles, the worst quality, components, closed components, genus,
// the signed volume and the welding tolerance (the three floats as their
// bits). The runtime turns them into the meshTopology report.
#export_name("mesh_topology_report")
pub fn mesh_topology_report(id : Int32) -> Int32 {
  match runtime.meshes.topology(id) {
    None => @core.ERR_NOT_FOUND
    Some(report) => {
      let base = MODEL_INPUT_ADDRESS
      memory_store_i32(base, report.vertices)
      memory_store_i32(base + 4, report.triangles)
      memory_store_i32(base + 8, report.quads)
      memory_store_i32(base + 12, report.edges)
      memory_store_i32(base + 16, report.boundary_edges)
      memory_store_i32(base + 20, report.nonmanifold_edges)
      memory_store_i32(base + 24, report.valence_max)
      memory_store_i32(base + 28, report.valence_sum)
      memory_store_i32(base + 32, if report.watertight { 1 } else { 0 })
      memory_store_i32(base + 36, if report.manifold { 1 } else { 0 })
      memory_store_i32(base + 40, report.winding_conflicts)
      memory_store_i32(base + 44, report.nonmanifold_vertices)
      memory_store_i32(base + 48, report.degenerate_triangles)
      memory_store_i32(base + 52, report.sliver_triangles)
      memory_store_i32(base + 56, report.worst_quality.reinterpret_as_int())
      memory_store_i32(base + 60, report.components)
      memory_store_i32(base + 64, report.closed_components)
      memory_store_i32(base + 68, report.genus)
      memory_store_i32(base + 72, report.signed_volume.reinterpret_as_int())
      memory_store_i32(base + 76, report.tolerance.reinterpret_as_int())
      20
    }
  }
}

///|
#export_name("mesh_paint")
pub fn mesh_paint(spec_words : Int32) -> Int32 {
  if spec_words < 8 {
    return @core.ERR_MALFORMED
  }
  let word = fn(offset : Int32) -> Int32 {
    memory_load_u32(MODEL_INPUT_ADDRESS + offset * 4).reinterpret_as_int()
  }
  let mesh_id = word(0)
  let seed_count = word(6)
  if spec_words != 8 + seed_count * 5 ||
    seed_count < 0 ||
    seed_count > @core.MAX_PAINT_SEEDS {
    return @core.ERR_MALFORMED
  }
  let unit = fn(offset : Int32) -> Float {
    Float::from_int(word(offset)) / 65536.0F
  }
  let seeds = FixedArray::makei(seed_count, fn(
    index : Int32,
  ) -> @core.PaintSeed {
    let base = 8 + index * 5
    @core.PaintSeed::{
      u: unit(base),
      v: unit(base + 1),
      color: word(base + 2),
      roughness: unit(base + 3),
      height: unit(base + 4),
    }
  })
  match runtime.meshes.get(mesh_id) {
    None => @core.ERR_NOT_FOUND
    Some(mesh) =>
      if mesh.is_lines() {
        @core.ERR_INVALID_VALUE
      } else {
        match
          @core.paint_surface(mesh, mesh.bake(), @core.PaintSpec::{
            resolution: word(1),
            iterations: word(2),
            diffusivity: unit(3),
            edge: unit(4),
            channel: word(5),
            seam_angle: unit(7),
            seeds,
            colour_space: colour_space(),
          }) {
          Err(code) => code
          Ok(pixels) =>
            if pixels.length() > @core.MAX_TEXTURE_BYTES {
              @core.ERR_CAPACITY
            } else {
              // one pixel is one little-endian word: red in the lowest byte
              for index in 0..<(pixels.length() / 4) {
                memory_store_i32(
                  TEXTURE_INPUT_ADDRESS + index * 4,
                  pixels[index * 4].to_int() |
                  (pixels[index * 4 + 1].to_int() << 8) |
                  (pixels[index * 4 + 2].to_int() << 16) |
                  (pixels[index * 4 + 3].to_int() << 24),
                )
              }
              pixels.length()
            }
        }
      }
  }
}

///|

///|
#export_name("field_bake")
pub fn field_bake(spec_words : Int32) -> Int32 {
  // the width, the height, then the program's words
  if spec_words < 3 || spec_words > @core.FIELD_MAX_WORDS + 2 {
    return @core.ERR_MALFORMED
  }
  let word = fn(offset : Int32) -> Int32 {
    memory_load_u32(MODEL_INPUT_ADDRESS + offset * 4).reinterpret_as_int()
  }
  let words = FixedArray::makei(spec_words - 2, fn(index : Int32) -> Int32 {
    word(index + 2)
  })
  match @core.field_bake(word(0), word(1), words) {
    Err(code) => code
    Ok(pixels) => {
      // one pixel is one little-endian word: red in the lowest byte
      for index in 0..<(pixels.length() / 4) {
        memory_store_i32(
          TEXTURE_INPUT_ADDRESS + index * 4,
          pixels[index * 4].to_int() |
          (pixels[index * 4 + 1].to_int() << 8) |
          (pixels[index * 4 + 2].to_int() << 16) |
          (pixels[index * 4 + 3].to_int() << 24),
        )
      }
      pixels.length()
    }
  }
}

///|
#export_name("mesh_bake")
pub fn mesh_bake(
  id : Int32,
  channels : Int32,
  rays : Int32,
  seed : Int32,
  max_thickness : Int32,
) -> Int32 {
  stage_mesh(id)
  runtime.meshes.bake(
    id,
    channels,
    rays,
    seed,
    Float::from_int(max_thickness) / 65536.0F,
  )
}

///|
// the map of a split mesh's vertices to its source's, in MESH_INPUT
#export_name("mesh_bake_copy")
pub fn mesh_bake_copy(
  source_id : Int32,
  target_id : Int32,
  vertex_count : Int32,
) -> Int32 {
  if vertex_count < 0 || vertex_count > @core.MAX_MESH_VERTICES {
    return @core.ERR_INVALID_VALUE
  }
  stage_mesh(target_id)
  let map = FixedArray::make(vertex_count, 0)
  for index in 0..<vertex_count {
    map[index] = memory_load_u32(MESH_INPUT_ADDRESS + index * 4).reinterpret_as_int()
  }
  runtime.meshes.copy_bake(source_id, target_id, map)
}

///|
#export_name("mesh_hash_low")
pub fn mesh_hash_low(id : Int32) -> Int32 {
  match runtime.meshes.get(id) {
    Some(mesh) => hash_lo(mesh.parameter_hash())
    None => 0
  }
}

///|
#export_name("mesh_hash_high")
pub fn mesh_hash_high(id : Int32) -> Int32 {
  match runtime.meshes.get(id) {
    Some(mesh) => hash_hi(mesh.parameter_hash())
    None => 0
  }
}

///|
#export_name("mesh_topology")
pub fn mesh_topology(id : Int32) -> Int32 {
  match runtime.meshes.get(id) {
    Some(mesh) => mesh.topology()
    None => 0
  }
}

///|
#export_name("mesh_colours")
pub fn mesh_colours(id : Int32, count : Int32) -> Int32 {
  if count < 0 || count > @core.MAX_MESH_VERTICES {
    return @core.ERR_INVALID_VALUE
  }
  let colours = FixedArray::makei(count, fn(index : Int32) -> Int32 {
    memory_load_u32(MODEL_INPUT_ADDRESS + index * 4).reinterpret_as_int()
  })
  stage_mesh(id)
  let candidate = active_copy()
  let code = @core.apply_set_colours(candidate, runtime.meshes, id, colours)
  if code < 0 {
    return record_failure(code)
  }
  // the world is replaced by the one the change was made on
  runtime.authored_changes += 1
  match runtime.candidate {
    Some(_) => runtime.candidate = Some(candidate)
    None => runtime.world = candidate
  }
  code
}

///|
#export_name("mesh_colours_length")
pub fn mesh_colours_length(id : Int32) -> Int32 {
  match runtime.meshes.get(id) {
    Some(mesh) => mesh.colours().length()
    None => 0
  }
}

///|
// the packed colour words of a mesh, written to the mesh input region
#export_name("mesh_colours_read")
pub fn mesh_colours_read(id : Int32) -> Int32 {
  match runtime.meshes.get(id) {
    Some(mesh) => {
      let colours = mesh.colours()
      for index in 0..<colours.length() {
        memory_store_i32(MESH_INPUT_ADDRESS + index * 4, colours[index])
      }
      colours.length()
    }
    None => 0
  }
}

///|
// copies the packed colours of a source mesh onto a split target; the vertex
// map sits in MESH_INPUT, one source index per target vertex
#export_name("mesh_colours_copy")
pub fn mesh_colours_copy(
  source_id : Int32,
  target_id : Int32,
  vertex_count : Int32,
) -> Int32 {
  if vertex_count < 0 || vertex_count > @core.MAX_MESH_VERTICES {
    return @core.ERR_INVALID_VALUE
  }
  let map = FixedArray::makei(vertex_count, fn(index : Int32) -> Int32 {
    memory_load_u32(MESH_INPUT_ADDRESS + index * 4).reinterpret_as_int()
  })
  stage_mesh(target_id)
  runtime.meshes.copy_colours(source_id, target_id, map)
}

///|
// four words per uv chart: first face, face count, first vertex, vertex count
#export_name("mesh_charts_set")
pub fn mesh_charts_set(id : Int32, word_count : Int32) -> Int32 {
  if word_count < 0 || word_count > 4096 || word_count % 4 != 0 {
    return @core.ERR_INVALID_VALUE
  }
  let charts = FixedArray::makei(word_count, fn(index : Int32) -> Int32 {
    memory_load_u32(MESH_INPUT_ADDRESS + index * 4).reinterpret_as_int()
  })
  stage_mesh(id)
  runtime.meshes.set_charts(id, charts)
}

///|
#export_name("mesh_charts_length")
pub fn mesh_charts_length(id : Int32) -> Int32 {
  runtime.meshes.charts(id).length()
}

///|
#export_name("mesh_charts_read")
pub fn mesh_charts_read(id : Int32) -> Int32 {
  let charts = runtime.meshes.charts(id)
  for index in 0..<charts.length() {
    memory_store_i32(MESH_INPUT_ADDRESS + index * 4, charts[index])
  }
  charts.length()
}

///|
// `bones` entity ids, then two words per vertex: four bone indices and four
// weights; both empty makes the mesh rigid again
#export_name("mesh_skin")
pub fn mesh_skin(id : Int32, bone_count : Int32, vertex_count : Int32) -> Int32 {
  if bone_count < 0 ||
    bone_count > @core.MAX_SKIN_BONES ||
    vertex_count < 0 ||
    vertex_count > @core.MAX_MESH_VERTICES ||
    (bone_count == 0) != (vertex_count == 0) {
    return @core.ERR_INVALID_VALUE
  }
  let words = FixedArray::makei(bone_count + 2 * vertex_count, fn(
    index : Int32,
  ) -> Int32 {
    memory_load_u32(MODEL_INPUT_ADDRESS + index * 4).reinterpret_as_int()
  })
  let bones = FixedArray::makei(bone_count, fn(index : Int32) -> Int32 {
    words[index]
  })
  let skin = FixedArray::makei(2 * vertex_count, fn(index : Int32) -> Int32 {
    words[bone_count + index]
  })
  stage_mesh(id)
  let candidate = active_copy()
  let code = @core.apply_set_skin(candidate, runtime.meshes, id, bones, skin)
  if code < 0 {
    return record_failure(code)
  }
  // the world is replaced by the one the change was made on
  runtime.authored_changes += 1
  match runtime.candidate {
    Some(_) => runtime.candidate = Some(candidate)
    None => runtime.world = candidate
  }
  code
}

///|
// a mesh's skin as it was set: the bone count, the vertex count, then the
// bones and the per-vertex words, written to the mesh input region
#export_name("mesh_skin_read")
pub fn mesh_skin_read(id : Int32) -> Int32 {
  match runtime.meshes.get(id) {
    Some(mesh) => {
      let bones = mesh.bones()
      let skin = mesh.skin()
      memory_store_i32(MESH_INPUT_ADDRESS, bones.length())
      memory_store_i32(MESH_INPUT_ADDRESS + 4, skin.length() / 2)
      for index in 0..<bones.length() {
        memory_store_i32(MESH_INPUT_ADDRESS + (2 + index) * 4, bones[index])
      }
      for index in 0..<skin.length() {
        memory_store_i32(
          MESH_INPUT_ADDRESS + (2 + bones.length() + index) * 4,
          skin[index],
        )
      }
      if bones.length() == 0 {
        0
      } else {
        2 + bones.length() + skin.length()
      }
    }
    None => 0
  }
}

///|
#export_name("bones_address")
pub fn bones_address() -> Int32 {
  BONE_ADDRESS
}

///|
// the bytes of the last plan's palettes: sixteen floats per bone slot
#export_name("bones_length")
pub fn bones_length() -> Int32 {
  runtime.palette_length
}

///|
#export_name("texture_address")
pub fn texture_address() -> Int32 {
  TEXTURE_INPUT_ADDRESS
}

///|
#export_name("texture_upload")
pub fn texture_upload(
  width : Int32,
  height : Int32,
  wrap : Int32,
  filter : Int32,
  byte_count : Int32,
) -> Int32 {
  if width < 1 ||
    width > @core.MAX_TEXTURE_DIMENSION ||
    height < 1 ||
    height > @core.MAX_TEXTURE_DIMENSION ||
    byte_count != width * height * 4 ||
    byte_count > @core.MAX_TEXTURE_BYTES {
    return @core.ERR_INVALID_VALUE
  }
  let pixels = FixedArray::make(byte_count, b'\x00')
  for index in 0..<byte_count {
    pixels[index] = memory_load_u8(TEXTURE_INPUT_ADDRESS + index).to_byte()
  }
  runtime.textures.upload(width, height, wrap, filter, pixels)
}

///|
// the textures the store holds: a released slot is not one
#export_name("texture_count")
pub fn texture_count() -> Int32 {
  runtime.textures.live()
}

///|
// the first entity that uses the texture in any slot, 0 when none does
#export_name("texture_referrer")
pub fn texture_referrer(id : Int32) -> Int32 {
  let world = active_world()
  let mut found = 0
  for index in 0..<world.used() {
    let entity = world.entity(index)
    if entity.alive() {
      for slot in 0..<@core.TEXTURE_SLOT_COUNT {
        if entity.texture_slot(slot) == id {
          found = entity.id()
          break
        }
      }
      if found != 0 {
        break
      }
    }
  }
  found
}

///|
#export_name("texture_release")
pub fn texture_release(id : Int32) -> Int32 {
  if runtime.textures.get(id) is None {
    return @core.ERR_NOT_FOUND
  }
  if texture_referrer(id) != 0 {
    return @core.ERR_BUSY
  }
  stage_release_texture(id)
  let code = runtime.textures.release(id)
  // the slot holds nothing of the world the revision began on from now on
  if code == @core.ERR_NONE && staged() && id >= 1 && id <= @core.MAX_TEXTURES {
    runtime.staged_texture_holes[id - 1] = true
  }
  code
}

///|
#export_name("texture_total_bytes")
pub fn texture_total_bytes() -> Int32 {
  runtime.textures.total_bytes()
}

///|
#export_name("texture_hash_low")
pub fn texture_hash_low(id : Int32) -> Int32 {
  match runtime.textures.get(id) {
    Some(texture) => hash_lo(texture.parameter_hash())
    None => 0
  }
}

///|
#export_name("texture_hash_high")
pub fn texture_hash_high(id : Int32) -> Int32 {
  match runtime.textures.get(id) {
    Some(texture) => hash_hi(texture.parameter_hash())
    None => 0
  }
}

///|
fn read_ml_field(length : Int32) -> FixedArray[Float] {
  let field = FixedArray::make(length, 0.0F)
  for i in 0..<length {
    field[i] = memory_load_f32(ML_INPUT_ADDRESS + i * 4)
  }
  field
}

///|
fn read_ml_reference(length : Int32) -> FixedArray[Float] {
  let field = FixedArray::make(length, 0.0F)
  for i in 0..<length {
    field[i] = memory_load_f32(ML_REFERENCE_ADDRESS + i * 4)
  }
  field
}

///|
fn write_ml_field(field : FixedArray[Float]) -> Unit {
  for i in 0..<field.length() {
    memory_store_f32(ML_OUTPUT_ADDRESS + i * 4, field[i])
  }
}

///|
#export_name("diffusion_reset")
pub fn diffusion_reset(seed : Int32) -> Int32 {
  runtime.diffusion_network = @core.DiffusionNetwork::new(
    seed.reinterpret_as_uint(),
  )
  runtime.diffusion_loss = 0.0F
  runtime.diffusion_initial_loss = 0.0F
  runtime.diffusion_best_loss = 0.0F
  runtime.diffusion_final_loss = 0.0F
  0
}

///|
#export_name("diffusion_loss")
pub fn diffusion_loss() -> Float {
  runtime.diffusion_loss
}

///|
#export_name("diffusion_initial_loss")
pub fn diffusion_initial_loss() -> Float {
  runtime.diffusion_initial_loss
}

///|
#export_name("diffusion_best_loss")
pub fn diffusion_best_loss() -> Float {
  runtime.diffusion_best_loss
}

///|
#export_name("diffusion_final_loss")
pub fn diffusion_final_loss() -> Float {
  runtime.diffusion_final_loss
}

///|
#export_name("diffusion_evaluate")
pub fn diffusion_evaluate(length : Int32) -> Float {
  if length < 1 || length > MAX_DIFFUSION_VALUES {
    return 1.0F
  }
  @core.diffusion_mse(read_ml_field(length), read_ml_reference(length))
}

///|
#export_name("diffusion_hash")
pub fn diffusion_hash() -> UInt64 {
  runtime.diffusion_network.parameter_hash()
}

///|
#export_name("diffusion_hash_low")
pub fn diffusion_hash_low() -> Int32 {
  hash_lo(runtime.diffusion_network.parameter_hash())
}

///|
#export_name("diffusion_hash_high")
pub fn diffusion_hash_high() -> Int32 {
  hash_hi(runtime.diffusion_network.parameter_hash())
}

///|
#export_name("diffusion_checkpoint")
pub fn diffusion_checkpoint() -> Int32 {
  let parameters = runtime.diffusion_network.export_parameters()
  for index in 0..<parameters.length() {
    memory_store_f32(ML_CHECKPOINT_ADDRESS + index * 4, parameters[index])
  }
  parameters.length()
}

///|
#export_name("diffusion_checkpoint_version")
pub fn diffusion_checkpoint_version() -> Int32 {
  @core.DIFFUSION_CHECKPOINT_VERSION
}

///|
#export_name("diffusion_parameter_count")
pub fn diffusion_parameter_count() -> Int32 {
  @core.DIFFUSION_PARAMETERS
}

///|
#export_name("diffusion_restore")
pub fn diffusion_restore(length : Int32) -> Int32 {
  if length != @core.DIFFUSION_PARAMETERS {
    return @core.ERR_INVALID_VALUE
  }
  let parameters = read_ml_field(length)
  if !runtime.diffusion_network.restore_parameters(parameters) {
    return @core.ERR_INVALID_VALUE
  }
  runtime.diffusion_loss = 0.0F
  runtime.diffusion_initial_loss = 0.0F
  runtime.diffusion_best_loss = 0.0F
  runtime.diffusion_final_loss = 0.0F
  0
}

///|
#export_name("diffusion_learn")
pub fn diffusion_learn(
  length : Int32,
  width : Int32,
  height : Int32,
  epochs : Int32,
  seed : Int32,
) -> Int32 {
  if length < 1 ||
    length > MAX_DIFFUSION_VALUES ||
    width <= 0 ||
    height <= 0 ||
    width * height != length ||
    epochs < 1 ||
    epochs > 4_096 {
    return @core.ERR_INVALID_VALUE
  }
  let clean = read_ml_field(length)
  let checker = @core.diffusion_field_checker(clean, width, height, 4)
  let stripes = @core.diffusion_field_stripes(clean, width, height, 3)
  let targets : FixedArray[FixedArray[Float]] = [
    clean, clean, clean, clean, clean, clean, checker, stripes,
  ]
  let noise_levels = (
    [0.0F, 0.12F, 0.24F, 0.35F, 0.18F, 0.35F, 0.25F, 0.2F] : FixedArray[Float])
  let mut total = 0.0F
  let mut initial_loss = 0.0F
  let mut best_loss = -1.0F
  let mut final_loss = 0.0F
  for epoch in 0..<epochs {
    let mut epoch_total = 0.0F
    for sample in 0..<8 {
      let sample_seed = seed.reinterpret_as_uint() +
        (epoch * 8 + sample).reinterpret_as_uint() * 2_654_435_761U
      let target = targets[sample]
      let noisy = if sample == 4 || sample == 5 || sample == 6 {
        @core.diffusion_noise_correlated(
          target,
          width,
          height,
          sample_seed,
          noise_levels[sample],
        )
      } else {
        @core.diffusion_noise(target, sample_seed, noise_levels[sample])
      }
      epoch_total += runtime.diffusion_network.train_field(
        noisy, target, width, height, 0.002F,
      )
    }
    final_loss = epoch_total / 8.0F
    if epoch == 0 {
      initial_loss = final_loss
    }
    if best_loss < 0.0F || final_loss < best_loss {
      best_loss = final_loss
    }
    total += final_loss
  }
  runtime.diffusion_loss = total / Float::from_int(epochs)
  runtime.diffusion_initial_loss = initial_loss
  runtime.diffusion_best_loss = best_loss
  runtime.diffusion_final_loss = final_loss
  0
}

///|
#export_name("diffusion_denoise")
pub fn diffusion_denoise(
  length : Int32,
  width : Int32,
  height : Int32,
  passes : Int32,
  strength : Int32,
) -> Int32 {
  if length < 1 ||
    length > MAX_DIFFUSION_VALUES ||
    width <= 0 ||
    height <= 0 ||
    width * height != length ||
    passes < 1 ||
    passes > 32 ||
    strength < 0 ||
    strength > 65_536 {
    return @core.ERR_INVALID_VALUE
  }
  let field = read_ml_field(length)
  let strengthFloat = Float::from_int(strength) / 65_536.0F
  let output = @core.diffusion_denoise(
    field,
    width,
    height,
    runtime.diffusion_network,
    passes,
    strengthFloat,
  )
  write_ml_field(output)
  0
}
