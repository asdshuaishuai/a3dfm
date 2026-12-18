///|
pub const CMD_RESET : Int32 = 0x01

///|
pub const CMD_SPAWN : Int32 = 0x02

///|
pub const CMD_MOVE : Int32 = 0x03

///|
pub const CMD_SCALE : Int32 = 0x04

///|
pub const CMD_COLOR : Int32 = 0x05

///|
pub const CMD_DELETE : Int32 = 0x06

///|
pub const CMD_CAMERA : Int32 = 0x07

///|
pub const CMD_LIGHT : Int32 = 0x08

///|
pub const CMD_ROTATE : Int32 = 0x09

///|
pub const CMD_MATERIAL : Int32 = 0x0A

///|
pub const CMD_ENVIRONMENT : Int32 = 0x0B

///|
pub const CMD_SPAWN_MESH : Int32 = 0x0D

///|
pub const CMD_TEXTURE : Int32 = 0x0E

///|
pub const CMD_NORMAL_TEXTURE : Int32 = 0x0F

///|
pub const CMD_PARENT : Int32 = 0x10

///|
pub const CMD_ROUGHNESS_TEXTURE : Int32 = 0x11

///|
pub const CMD_EMISSIVE_TEXTURE : Int32 = 0x12

///|
pub const CMD_UV_TRANSFORM : Int32 = 0x13

///|
pub const CMD_METALLIC_TEXTURE : Int32 = 0x14

///|
pub const CMD_OPACITY : Int32 = 0x15

///|
pub const CMD_TRANSMISSION : Int32 = 0x16

///|
pub const CMD_ABSORPTION : Int32 = 0x17

///|
pub const CMD_MESH_BUILD : Int32 = 0x18

///|
pub const CMD_CAMERA_FOCAL : Int32 = 0x19

///|
pub const CMD_TRACK : Int32 = 0x1A

///|
pub const CMD_TRACK_CLEAR : Int32 = 0x1B

///|
// the 33 bytes every track command had, then the switch word (bit 0 is the
// angle flag) and the three wrap periods
pub const TRACK_COMMAND_HEADER_BYTES : Int32 = 49

///|
pub const CMD_EMITTER : Int32 = 0x1C

///|
pub const CMD_EMITTER_CLEAR : Int32 = 0x1D

///|
pub const EMITTER_BYTES : Int32 = 77

///|
pub const CMD_COLLIDER : Int32 = 0x1E

///|
pub const COLLIDER_BYTES : Int32 = 8

///|
// a space-time structure on an entity: target, metric, radius, extent
pub const CMD_SPACE_TIME : Int32 = 0x1F

///|
pub const SPACE_TIME_BYTES : Int32 = 17

///|
pub const CMD_SPACE_TIME_CLEAR : Int32 = 0x20

///|
pub const CMD_LAMP : Int32 = 0x21

///|
pub const LAMP_BYTES : Int32 = 13

///|
pub const CMD_LAMP_CLEAR : Int32 = 0x22

///|
pub const CMD_SCATTER : Int32 = 0x23

///|
pub const SCATTER_BYTES : Int32 = 133

///|
pub const CMD_SCATTER_CLEAR : Int32 = 0x24

///|
pub const CMD_SPECULAR : Int32 = 0x25

///|
pub const CMD_OPACITY_MODE : Int32 = 0x26

///|
pub const CMD_FRAME : Int32 = 0x27

///|
pub const CMD_AO_TEXTURE : Int32 = 0x28

///|
pub const CMD_HEIGHT_TEXTURE : Int32 = 0x29

///|
pub const CMD_HEIGHT_SCALE : Int32 = 0x2A

///|
// celestial matter on the carrier of a structure: target, kind, inner, outer,
// temperature, brightness, timeScale, loop, turbulence
pub const CMD_CELESTIAL : Int32 = 0x2B

///|
pub const CELESTIAL_BYTES : Int32 = 37

///|
pub const CMD_CELESTIAL_CLEAR : Int32 = 0x2C

///|
pub const CMD_ANCHOR : Int32 = 0x2D

///|
pub const ANCHOR_BYTES : Int32 = 25

///|
// the entity budget a world is given: how many entities it has to hold
pub const CMD_WORLD_BUDGET : Int32 = 0x2E

///|
pub const WORLD_BUDGET_BYTES : Int32 = 5

///|
// the asset budget a world is given: the default or the hero tier
pub const CMD_ASSET_BUDGET : Int32 = 0x31

///|
pub const ASSET_BUDGET_BYTES : Int32 = 5

///|
// the screen-pixel outline a draw wears: width and colour
pub const CMD_OUTLINE : Int32 = 0x32

///|
pub const OUTLINE_BYTES : Int32 = 13

///|
// the shadow-threshold map an entity's toon shading reads by its local light direction
pub const CMD_LIGHT_RAMP : Int32 = 0x33

///|
pub const LIGHT_RAMP_BYTES : Int32 = 9

///|
// the index of refraction a transmissive material bends light by
pub const CMD_IOR : Int32 = 0x34

///|
pub const IOR_BYTES : Int32 = 9

///|
pub const CMD_SHELL : Int32 = 0x2F

///|
pub const SHELL_BYTES : Int32 = 13

///|
pub const CMD_LINE_WIDTH : Int32 = 0x30

///|
pub const LINE_WIDTH_BYTES : Int32 = 9

///|
pub const MIN_FRAME : Int32 = 64

///|
pub const MESH_BUILD_BYTES : Int32 = 2 + MESH_BUILD_PARAM_WORDS * 4 + 4

///|
pub const CMD_PING : Int32 = 0x7F

///|
pub enum Command {
  Reset(UInt32)
  Spawn(Int32, Vec3L, Vec3, Vec3, Int32)
  Move(Int32, Vec3L)
  Scale(Int32, Vec3)
  Rotate(Int32, Vec3)
  Material(
    Int32,
    Int32,
    Int32,
    Int32,
    Int32,
    Int32,
    Int32,
    Int32,
    Int32,
    Int32,
    Int32,
    Int32,
  )
  Color(Int32, Int32)
  Delete(Int32)
  Camera(Vec3L, Vec3L)
  CameraFocal(Vec3L, Vec3L, Int32)
  Light(Vec3L, Int32)
  Environment(
    Int32,
    Int32,
    Int32,
    Int32,
    Int32,
    Int32,
    Int32,
    Int32,
    Int32,
    Int32,
    Int32,
    Int32,
    Int32,
    Int32,
    Int32,
    Int32,
    Int32,
    Int32,
    Int32,
    Int32,
    Int32,
    Int32,
    Int32,
    Int32,
    Int32,
    Int32,
    Int32,
    Int32,
  )
  SpawnMesh(Int32, Vec3L, Vec3, Vec3, Int32)
  Texture(Int32, Int32)
  NormalTexture(Int32, Int32)
  Parent(Int32, Int32)
  RoughnessTexture(Int32, Int32)
  EmissiveTexture(Int32, Int32)
  UvTransform(Int32, Int32, Int32, Int32, Int32)
  MetallicTexture(Int32, Int32)
  Opacity(Int32, Int32)
  Transmission(Int32, Int32)
  Ior(Int32, Int32)
  Specular(Int32, Int32)
  OpacityMode(Int32, Int32)
  AoTexture(Int32, Int32)
  HeightTexture(Int32, Int32)
  HeightScale(Int32, Int32)
  Shell(Int32, Int32, Int32)
  LineWidth(Int32, Int32)
  Outline(Int32, Int32, Int32)
  LightRamp(Int32, Int32)
  Frame(Int32, Int32)
  Absorption(Int32, Int32)
  Track(TrackSpec)
  TrackClear(Int32)
  Emitter(EmitterSpec)
  Lamp(Int32, Int32, Int32)
  LampClear(Int32)
  SpaceTime(SpaceTimeSpec)
  SpaceTimeClear(Int32)
  Celestial(CelestialSpec)
  CelestialClear(Int32)
  Anchor(Vec3L)
  WorldBudget(Int32)
  AssetBudget(Int32)
  Scatter(ScatterSpec)
  ScatterClear(Int32)
  EmitterClear(Int32)
  Collider(Int32, Int32, Int32)
  Ping
}

///|
pub struct EmitterSpec {
  id : Int32
  count : Int32
  speed : Int32
  spread : Int32
  tilt : Int32
  gravity : Int32
  life : Int32
  period : Int32
  seed : Int32
  floor : Int32
  trail : Int32
  burst : Int32
  stretch : Int32
  phase : Int32
  collide : Int32
  restitution : Int32
  friction : Int32
  drag : Int32
  settle_speed : Int32
}

///|
pub struct SpaceTimeSpec {
  id : Int32
  metric : Int32
  radius : Int32
  extent : Int32
}

///|
pub struct CelestialSpec {
  id : Int32
  kind : Int32
  inner : Int32
  outer : Int32
  temperature : Int32
  brightness : Int32
  time_scale : Int32
  loop_ticks : Int32
  turbulence : Int32
}

///|
pub struct ScatterSpec {
  id : Int32
  resolution : Int32
  iterations : Int32
  diffusivity : Int32
  centre : Vec3
  half_extent : Vec3
  extinction : Int32
  emission : Int32
  operator : Int32
  anisotropy : Int32
  light_steps : Int32
  edge_fade : Int32
  source : Int32
  noise_octaves : Int32
  noise_frequency : Int32
  noise_seed : Int32
  coverage : Int32
  detail : Int32
  warp : Int32
  base_feather : Int32
  density : Int32
  scatter_octaves : Int32
  powder : Int32
  ambient_gradient : Int32
  normal_shading : Int32
  rim : Int32
  receive_shadow : Int32
  cast_shadow : Int32
  carry : Int32
}

///|
pub struct TrackSpec {
  id : Int32
  target : Int32
  property : Int32
  kind : Int32
  mode : Int32
  interp : Int32
  start : Int32
  length : Int32
  offset : Int32
  relative : Bool
  // every key word in 64 bits: a place is a world place, the rest are 32-bit words
  key_count : Int32
  keys : FixedArray[Int64]
  angles : Bool
  wrap : Vec3
}

///|
priv struct Reader {
  data : FixedArray[Byte]
  mut index : Int32
  mut failed : Bool
}

///|
fn Reader::new(data : FixedArray[Byte]) -> Reader {
  Reader::{ data, index: 0, failed: false, }
}

///|
fn Reader::byte(self : Reader) -> Int32 {
  if self.failed || self.index >= self.data.length() {
    self.failed = true
    0
  } else {
    let value = self.data[self.index].to_int()
    self.index += 1
    value
  }
}

///|
fn Reader::u32(self : Reader) -> UInt32 {
  let b0 = self.byte().reinterpret_as_uint()
  let b1 = self.byte().reinterpret_as_uint()
  let b2 = self.byte().reinterpret_as_uint()
  let b3 = self.byte().reinterpret_as_uint()
  b0 | (b1 << 8) | (b2 << 16) | (b3 << 24)
}

///|
fn Reader::i32(self : Reader) -> Int32 {
  self.u32().reinterpret_as_int()
}

///|
fn Reader::vec3(self : Reader) -> Vec3 {
  Vec3::{ x: self.i32(), y: self.i32(), z: self.i32(), }
}

///|
fn Reader::color(self : Reader) -> Int32 {
  let r = self.byte()
  let g = self.byte()
  let b = self.byte()
  (r << 16) | (g << 8) | b
}

///|

///|
// an axis of the world frame: Q16.16 in an Int64, its low word first
fn Reader::axis(self : Reader) -> Int64 {
  let low = self.u32()
  let high = self.u32()
  (low.to_uint64() | (high.to_uint64() << 32)).reinterpret_as_int64()
}

///|
fn Reader::place(self : Reader) -> Vec3L {
  Vec3L::{ x: self.axis(), y: self.axis(), z: self.axis(), }
}

///|
pub fn decode(data : FixedArray[Byte]) -> Result[Command, Int32] {
  let reader = Reader::new(data)
  let command = match reader.byte() {
    CMD_RESET => Command::Reset(reader.u32())
    CMD_SPAWN =>
      Command::Spawn(
        reader.byte(),
        reader.place(),
        reader.vec3(),
        reader.vec3(),
        reader.color(),
      )
    CMD_MOVE => Command::Move(reader.i32(), reader.place())
    CMD_SCALE => Command::Scale(reader.i32(), reader.vec3())
    CMD_ROTATE => Command::Rotate(reader.i32(), reader.vec3())
    CMD_MATERIAL =>
      Command::Material(
        reader.i32(),
        reader.i32(),
        reader.i32(),
        reader.i32(),
        reader.i32(),
        reader.i32(),
        reader.i32(),
        reader.i32(),
        reader.i32(),
        reader.i32(),
        reader.i32(),
        reader.i32(),
      )
    CMD_COLOR => Command::Color(reader.i32(), reader.color())
    CMD_DELETE => Command::Delete(reader.i32())
    CMD_CAMERA => Command::Camera(reader.place(), reader.place())
    CMD_CAMERA_FOCAL =>
      Command::CameraFocal(reader.place(), reader.place(), reader.i32())
    CMD_LIGHT => Command::Light(reader.place(), reader.color())
    CMD_ENVIRONMENT =>
      Command::Environment(
        reader.i32(),
        reader.color(),
        reader.i32(),
        reader.i32(),
        reader.i32(),
        reader.i32(),
        reader.i32(),
        reader.i32(),
        reader.i32(),
        reader.i32(),
        reader.i32(),
        reader.i32(),
        reader.i32(),
        reader.i32(),
        reader.i32(),
        reader.i32(),
        reader.i32(),
        reader.i32(),
        reader.i32(),
        reader.i32(),
        reader.i32(),
        reader.i32(),
        reader.i32(),
        reader.i32(),
        reader.i32(),
        reader.i32(),
        reader.i32(),
        reader.i32(),
      )
    CMD_SPAWN_MESH =>
      Command::SpawnMesh(
        reader.i32(),
        reader.place(),
        reader.vec3(),
        reader.vec3(),
        reader.color(),
      )
    CMD_TEXTURE => Command::Texture(reader.i32(), reader.i32())
    CMD_NORMAL_TEXTURE => Command::NormalTexture(reader.i32(), reader.i32())
    CMD_PARENT => Command::Parent(reader.i32(), reader.i32())
    CMD_ROUGHNESS_TEXTURE =>
      Command::RoughnessTexture(reader.i32(), reader.i32())
    CMD_EMISSIVE_TEXTURE => Command::EmissiveTexture(reader.i32(), reader.i32())
    CMD_UV_TRANSFORM =>
      Command::UvTransform(
        reader.i32(),
        reader.i32(),
        reader.i32(),
        reader.i32(),
        reader.i32(),
      )
    CMD_METALLIC_TEXTURE => Command::MetallicTexture(reader.i32(), reader.i32())
    CMD_OPACITY => Command::Opacity(reader.i32(), reader.i32())
    CMD_TRANSMISSION => Command::Transmission(reader.i32(), reader.i32())
    CMD_SPECULAR => Command::Specular(reader.i32(), reader.i32())
    CMD_IOR => Command::Ior(reader.i32(), reader.i32())
    CMD_OPACITY_MODE => Command::OpacityMode(reader.i32(), reader.i32())
    CMD_FRAME => Command::Frame(reader.i32(), reader.i32())
    CMD_AO_TEXTURE => Command::AoTexture(reader.i32(), reader.i32())
    CMD_HEIGHT_TEXTURE => Command::HeightTexture(reader.i32(), reader.i32())
    CMD_HEIGHT_SCALE => Command::HeightScale(reader.i32(), reader.i32())
    CMD_SHELL => Command::Shell(reader.i32(), reader.i32(), reader.i32())
    CMD_LINE_WIDTH => Command::LineWidth(reader.i32(), reader.i32())
    CMD_OUTLINE => Command::Outline(reader.i32(), reader.i32(), reader.i32())
    CMD_LIGHT_RAMP => Command::LightRamp(reader.i32(), reader.i32())
    CMD_ABSORPTION => Command::Absorption(reader.i32(), reader.i32())
    CMD_TRACK => {
      let kind = reader.byte()
      let property = reader.byte()
      let mode = reader.byte()
      let interp = reader.byte()
      let id = reader.i32()
      let target = reader.i32()
      let start = reader.i32()
      let length = reader.i32()
      let offset = reader.i32()
      let relative = reader.i32()
      let key_count = reader.i32()
      let switches = reader.i32()
      let wrap_x = reader.i32()
      let wrap_y = reader.i32()
      let wrap_z = reader.i32()
      if relative != 0 && relative != 1 {
        return Err(ERR_MALFORMED)
      }
      if switches != 0 && switches != 1 {
        return Err(ERR_MALFORMED)
      }
      if key_count < 0 || key_count > MAX_TRACK_KEYS {
        return Err(ERR_MALFORMED)
      }
      let keys = FixedArray::make(key_count * 4, 0L)
      for index in 0..<(key_count * 4) {
        keys[index] = reader.axis()
      }
      Command::Track(TrackSpec::{
        id,
        target,
        property,
        kind,
        mode,
        interp,
        start,
        length,
        offset,
        relative: relative == 1,
        key_count,
        keys,
        angles: switches == 1,
        wrap: Vec3::{ x: wrap_x, y: wrap_y, z: wrap_z, },
      })
    }
    CMD_TRACK_CLEAR => Command::TrackClear(reader.i32())
    CMD_EMITTER =>
      Command::Emitter(EmitterSpec::{
        id: reader.i32(),
        count: reader.i32(),
        speed: reader.i32(),
        spread: reader.i32(),
        tilt: reader.i32(),
        gravity: reader.i32(),
        life: reader.i32(),
        period: reader.i32(),
        seed: reader.i32(),
        floor: reader.i32(),
        trail: reader.i32(),
        burst: reader.i32(),
        stretch: reader.i32(),
        phase: reader.i32(),
        collide: reader.i32(),
        restitution: reader.i32(),
        friction: reader.i32(),
        drag: reader.i32(),
        settle_speed: reader.i32(),
      })
    CMD_EMITTER_CLEAR => Command::EmitterClear(reader.i32())
    CMD_SPACE_TIME =>
      Command::SpaceTime(SpaceTimeSpec::{
        id: reader.i32(),
        metric: reader.i32(),
        radius: reader.i32(),
        extent: reader.i32(),
      })
    CMD_SPACE_TIME_CLEAR => Command::SpaceTimeClear(reader.i32())
    CMD_CELESTIAL =>
      Command::Celestial(CelestialSpec::{
        id: reader.i32(),
        kind: reader.i32(),
        inner: reader.i32(),
        outer: reader.i32(),
        temperature: reader.i32(),
        brightness: reader.i32(),
        time_scale: reader.i32(),
        loop_ticks: reader.i32(),
        turbulence: reader.i32(),
      })
    CMD_CELESTIAL_CLEAR => Command::CelestialClear(reader.i32())
    CMD_ANCHOR => Command::Anchor(reader.place())
    CMD_WORLD_BUDGET => Command::WorldBudget(reader.i32())
    CMD_ASSET_BUDGET => Command::AssetBudget(reader.i32())
    CMD_LAMP => {
      let id = reader.i32()
      let color = reader.i32()
      Command::Lamp(id, color, reader.i32())
    }
    CMD_LAMP_CLEAR => Command::LampClear(reader.i32())
    CMD_SCATTER =>
      Command::Scatter(ScatterSpec::{
        id: reader.i32(),
        resolution: reader.i32(),
        iterations: reader.i32(),
        diffusivity: reader.i32(),
        centre: reader.vec3(),
        half_extent: reader.vec3(),
        extinction: reader.i32(),
        emission: reader.i32(),
        operator: reader.i32(),
        anisotropy: reader.i32(),
        light_steps: reader.i32(),
        edge_fade: reader.i32(),
        source: reader.i32(),
        noise_octaves: reader.i32(),
        noise_frequency: reader.i32(),
        noise_seed: reader.i32(),
        coverage: reader.i32(),
        detail: reader.i32(),
        warp: reader.i32(),
        base_feather: reader.i32(),
        density: reader.i32(),
        scatter_octaves: reader.i32(),
        powder: reader.i32(),
        ambient_gradient: reader.i32(),
        normal_shading: reader.i32(),
        rim: reader.i32(),
        receive_shadow: reader.i32(),
        cast_shadow: reader.i32(),
        carry: reader.i32(),
      })
    CMD_SCATTER_CLEAR => Command::ScatterClear(reader.i32())
    CMD_COLLIDER => {
      let kind = reader.byte()
      let flags = reader.byte()
      if reader.byte() != 0 {
        return Err(ERR_MALFORMED)
      }
      Command::Collider(reader.i32(), kind, flags)
    }
    CMD_PING => Command::Ping
    _ => return Err(ERR_UNKNOWN_COMMAND)
  }
  if reader.failed || reader.index != data.length() {
    Err(ERR_MALFORMED)
  } else {
    Ok(command)
  }
}

///|
pub fn apply(world : World, command : Command) -> Int32 {
  match command {
    Command::Reset(seed) => {
      world.reset(seed)
      world.succeed()
      ERR_NONE
    }
    Command::Spawn(shape, position, scale, rotation, color) =>
      world.spawn_at(shape, position, scale, rotation, color)
    Command::Move(id, position) => world.move_entity_at(id, position)
    Command::Scale(id, scale) => world.set_scale(id, scale)
    Command::Rotate(id, rotation) => world.set_rotation(id, rotation)
    Command::Material(
      id,
      metallic,
      roughness,
      emissive,
      pattern,
      pattern_scale,
      clearcoat,
      scatter,
      shading,
      toon_softness,
      anisotropy,
      anisotropy_rotation,
    ) =>
      world.set_material(
        id,
        metallic,
        roughness,
        emissive,
        pattern,
        pattern_scale,
        clearcoat,
        scatter~,
        shading~,
        toon_softness~,
        anisotropy~,
        anisotropy_rotation~,
      )
    Command::Color(id, color) => world.set_color(id, color)
    Command::Delete(id) => world.delete_entity(id)
    Command::Camera(position, target) => world.set_camera_at(position, target)
    Command::CameraFocal(position, target, focal) =>
      world.set_camera_focal_at(position, target, focal)
    Command::Light(position, color) => world.set_light_at(position, color)
    Command::Environment(
      exposure,
      ambient_color,
      ambient_intensity,
      ao_strength,
      ao_radius,
      bloom_strength,
      bloom_threshold,
      grade_saturation,
      grade_contrast,
      grade_vignette,
      grade_lift,
      grade_gamma,
      grade_gain,
      grade_tone,
      sky_strength,
      shadow_softness,
      ssr_strength,
      ambient_model,
      lamp_shadows,
      sky_background,
      haze,
      haze_distance,
      star_field,
      aperture,
      focus,
      auto_exposure,
      colour_space,
      brdf_model,
    ) =>
      world.set_environment(
        exposure,
        ambient_color,
        ambient_intensity,
        ao_strength,
        ao_radius,
        bloom_strength,
        bloom_threshold,
        grade_saturation,
        grade_contrast,
        grade_vignette,
        grade_lift,
        grade_gamma,
        grade_gain,
        grade_tone,
        sky_strength,
        shadow_softness,
        ssr_strength,
        ambient_model,
        lamp_shadows,
        sky_background,
        haze~,
        haze_distance~,
        star_field~,
        aperture~,
        focus~,
        auto_exposure~,
        colour_space~,
        brdf_model~,
      )
    Command::SpawnMesh(mesh_id, position, scale, rotation, color) =>
      world.spawn_mesh_at(mesh_id, position, scale, rotation, color)
    Command::Texture(id, texture_id) => world.set_texture(id, texture_id)
    Command::NormalTexture(id, texture_id) =>
      world.set_normal_texture(id, texture_id)
    Command::Parent(id, parent_id) => world.set_parent(id, parent_id)
    Command::RoughnessTexture(id, texture_id) =>
      world.set_roughness_texture(id, texture_id)
    Command::EmissiveTexture(id, texture_id) =>
      world.set_emissive_texture(id, texture_id)
    Command::UvTransform(id, scale_x, scale_y, offset_x, offset_y) =>
      world.set_uv_transform(id, scale_x, scale_y, offset_x, offset_y)
    Command::MetallicTexture(id, texture_id) =>
      world.set_metallic_texture(id, texture_id)
    Command::Opacity(id, opacity) => world.set_opacity(id, opacity)
    Command::Transmission(id, transmission) =>
      world.set_transmission(id, transmission)
    Command::Specular(id, specular) => world.set_specular(id, specular)
    Command::Ior(id, ior) => world.set_ior(id, ior)
    Command::AoTexture(id, texture_id) => world.set_ao_texture(id, texture_id)
    Command::HeightTexture(id, texture_id) =>
      world.set_height_texture(id, texture_id)
    Command::HeightScale(id, scale) => world.set_height_scale(id, scale)
    Command::Shell(id, edge, rim) => world.set_shell(id, edge, rim)
    Command::LineWidth(id, width) => world.set_line_width(id, width)
    Command::Outline(id, width, color) => world.set_outline(id, width, color)
    Command::LightRamp(id, texture_id) => world.set_light_ramp(id, texture_id)
    Command::OpacityMode(id, mode) => world.set_opacity_mode(id, mode)
    Command::Absorption(id, absorption) => world.set_absorption(id, absorption)
    Command::Track(spec) =>
      world.set_track_periodic_at(
        spec.id,
        spec.target,
        spec.property,
        spec.kind,
        spec.mode,
        spec.interp,
        spec.start,
        spec.length,
        spec.offset,
        spec.relative,
        spec.keys,
        spec.key_count,
        spec.angles,
        spec.wrap,
      )
    Command::TrackClear(id) => world.clear_track(id)
    Command::Emitter(spec) =>
      world.set_emitter(
        spec.id,
        spec.count,
        spec.speed,
        spec.spread,
        spec.tilt,
        spec.gravity,
        spec.life,
        spec.period,
        spec.seed,
        spec.floor,
        spec.trail,
        spec.burst,
        spec.stretch,
        spec.phase,
        collide=spec.collide,
        restitution=spec.restitution,
        friction=spec.friction,
        drag=spec.drag,
        settle_speed=spec.settle_speed,
      )
    Command::EmitterClear(id) => world.clear_emitter(id)
    Command::Lamp(id, color, intensity) => world.set_lamp(id, color, intensity)
    Command::LampClear(id) => world.clear_lamp(id)
    Command::SpaceTime(spec) =>
      world.set_space_time(spec.id, spec.metric, spec.radius, spec.extent)
    Command::SpaceTimeClear(id) => world.clear_space_time(id)
    Command::Celestial(spec) =>
      world.set_celestial(
        spec.id,
        spec.kind,
        spec.inner,
        spec.outer,
        spec.temperature,
        spec.brightness,
        spec.time_scale,
        spec.loop_ticks,
        spec.turbulence,
      )
    Command::CelestialClear(id) => world.clear_celestial(id)
    Command::Anchor(place) => world.set_anchor(place)
    Command::WorldBudget(count) => world.set_capacity(count)
    Command::AssetBudget(tier) => world.set_asset_budget(tier)
    Command::Scatter(spec) =>
      world.set_scatter(
        spec.id,
        spec.resolution,
        spec.iterations,
        spec.diffusivity,
        spec.centre,
        spec.half_extent,
        spec.extinction,
        spec.emission,
        spec.operator,
        spec.anisotropy,
        spec.light_steps,
        edge_fade=spec.edge_fade,
        source=spec.source,
        noise_octaves=spec.noise_octaves,
        noise_frequency=spec.noise_frequency,
        noise_seed=spec.noise_seed,
        coverage=spec.coverage,
        detail=spec.detail,
        warp=spec.warp,
        base_feather=spec.base_feather,
        density=spec.density,
        scatter_octaves=spec.scatter_octaves,
        powder=spec.powder,
        ambient_gradient=spec.ambient_gradient,
        normal_shading=spec.normal_shading,
        rim=spec.rim,
        receive_shadow=spec.receive_shadow,
        cast_shadow=spec.cast_shadow,
        carry=spec.carry,
      )
    Command::ScatterClear(id) => world.clear_scatter(id)
    Command::Collider(id, kind, flags) => world.set_collider(id, kind, flags)
    Command::Ping => {
      world.succeed()
      ERR_NONE
    }
    Command::Frame(_, _) => {
      world.succeed()
      ERR_NONE
    }
  }
}

///|
// does the command change what a plan's records say of an entity? Seven
// commands touch the head of a plan alone: the camera, its focal length, the
// key light, the environment, the frame's size, the asset budget and a ping.
// Every other one is counted as reaching an entity, the anchor and the entity
// budget among them, although neither rewrites one: what a frame keeps from
// the frame before is dropped whenever one is applied, and dropping too much
// costs a frame while dropping too little costs the picture. The match names
// every command and keeps no catch-all: a command that is added is not
// classified until it is listed here
pub fn Command::touches_entities(self : Command) -> Bool {
  match self {
    Command::Camera(_, _)
    | Command::CameraFocal(_, _, _)
    | Command::Light(_, _)
    | Command::Environment(
      _,
      _,
      _,
      _,
      _,
      _,
      _,
      _,
      _,
      _,
      _,
      _,
      _,
      _,
      _,
      _,
      _,
      _,
      _,
      _,
      _,
      _,
      _,
      _,
      _,
      _,
      _,
      _,
    )
    | Command::Frame(_, _)
    | Command::AssetBudget(_)
    | Command::Ping => false
    Command::Reset(_)
    | Command::Spawn(_, _, _, _, _)
    | Command::Move(_, _)
    | Command::Scale(_, _)
    | Command::Rotate(_, _)
    | Command::Material(_, _, _, _, _, _, _, _, _, _, _, _)
    | Command::Color(_, _)
    | Command::Delete(_)
    | Command::SpawnMesh(_, _, _, _, _)
    | Command::Texture(_, _)
    | Command::NormalTexture(_, _)
    | Command::Parent(_, _)
    | Command::RoughnessTexture(_, _)
    | Command::EmissiveTexture(_, _)
    | Command::UvTransform(_, _, _, _, _)
    | Command::MetallicTexture(_, _)
    | Command::Opacity(_, _)
    | Command::Transmission(_, _)
    | Command::Specular(_, _)
    | Command::Ior(_, _)
    | Command::OpacityMode(_, _)
    | Command::AoTexture(_, _)
    | Command::HeightTexture(_, _)
    | Command::HeightScale(_, _)
    | Command::Shell(_, _, _)
    | Command::LineWidth(_, _)
    | Command::Outline(_, _, _)
    | Command::LightRamp(_, _)
    | Command::Absorption(_, _)
    | Command::Track(_)
    | Command::TrackClear(_)
    | Command::Emitter(_)
    | Command::Lamp(_, _, _)
    | Command::LampClear(_)
    | Command::SpaceTime(_)
    | Command::SpaceTimeClear(_)
    | Command::Celestial(_)
    | Command::CelestialClear(_)
    | Command::Anchor(_)
    | Command::WorldBudget(_)
    | Command::Scatter(_)
    | Command::ScatterClear(_)
    | Command::EmitterClear(_)
    | Command::Collider(_, _, _) => true
  }
}

///|
test "decode reset and ping" {
  match
    decode(([b'\x01', b'\x07', b'\x00', b'\x00', b'\x00'] : FixedArray[Byte])) {
    Ok(Command::Reset(seed)) => assert_eq(seed, 7U)
    _ => assert_true(false)
  }
  match decode(([b'\x7f'] : FixedArray[Byte])) {
    Ok(Command::Ping) => ()
    _ => assert_true(false)
  }
}

///|
test "decoder rejects truncation trailing bytes and unknown opcodes" {
  match decode(([b'\x02'] : FixedArray[Byte])) {
    Err(ERR_MALFORMED) => ()
    _ => assert_true(false)
  }
  match decode(([b'\x7f', b'\x00'] : FixedArray[Byte])) {
    Err(ERR_MALFORMED) => ()
    _ => assert_true(false)
  }
  match decode(([b'\xee'] : FixedArray[Byte])) {
    Err(ERR_UNKNOWN_COMMAND) => ()
    _ => assert_true(false)
  }
}

///|
pub fn decode_mesh_build(
  data : FixedArray[Byte],
) -> Result[(Int32, FixedArray[Int32], Int32), Int32] {
  if data.length() != MESH_BUILD_BYTES {
    return Err(ERR_MALFORMED)
  }
  let reader = Reader::new(data)
  let opcode = reader.byte()
  let kind = reader.byte()
  if opcode != CMD_MESH_BUILD {
    return Err(ERR_UNKNOWN_COMMAND)
  }
  let params = FixedArray::makei(MESH_BUILD_PARAM_WORDS, fn(
    _ : Int32,
  ) -> Int32 {
    reader.i32()
  })
  let data_count = reader.i32()
  if data_count < 0 || data_count > MAX_MESH_BUILD_DATA {
    return Err(ERR_MALFORMED)
  }
  Ok((kind, params, data_count))
}

///|
fn mesh_build_bytes(kind : Int32, data_count : Int32) -> FixedArray[Byte] {
  let bytes = FixedArray::make(MESH_BUILD_BYTES, b'\x00')
  bytes[0] = CMD_MESH_BUILD.to_byte()
  bytes[1] = kind.to_byte()
  for index in 0..<MESH_BUILD_PARAM_WORDS {
    let value = 65_536 + index
    let base = 2 + index * 4
    for shift in 0..<4 {
      bytes[base + shift] = ((value >> (shift * 8)) & 0xFF).to_byte()
    }
  }
  for shift in 0..<4 {
    bytes[2 + MESH_BUILD_PARAM_WORDS * 4 + shift] = ((data_count >> (shift * 8)) &
    0xFF).to_byte()
  }
  bytes
}

///|
test "mesh build commands decode kind parameters and data length" {
  match decode_mesh_build(mesh_build_bytes(MESH_SPHERE, 6)) {
    Ok((kind, params, data_count)) => {
      assert_eq(kind, MESH_SPHERE)
      assert_eq(params.length(), MESH_BUILD_PARAM_WORDS)
      assert_eq(params[0], 65_536)
      assert_eq(
        params[MESH_BUILD_PARAM_WORDS - 1],
        65_536 + MESH_BUILD_PARAM_WORDS - 1,
      )
      assert_eq(data_count, 6)
    }
    _ => assert_true(false)
  }
  let truncated = FixedArray::make(MESH_BUILD_BYTES - 1, b'\x00')
  truncated[0] = CMD_MESH_BUILD.to_byte()
  match decode_mesh_build(truncated) {
    Err(ERR_MALFORMED) => ()
    _ => assert_true(false)
  }
  let oversized = mesh_build_bytes(MESH_BOX, MAX_MESH_BUILD_DATA + 1)
  match decode_mesh_build(oversized) {
    Err(ERR_MALFORMED) => ()
    _ => assert_true(false)
  }
  let ping = mesh_build_bytes(MESH_BOX, 0)
  ping[0] = CMD_PING.to_byte()
  match decode_mesh_build(ping) {
    Err(ERR_UNKNOWN_COMMAND) => ()
    _ => assert_true(false)
  }
}

///|
test "decode track commands and apply them to the world" {
  let bytes : FixedArray[Byte] = FixedArray::make(
    TRACK_COMMAND_HEADER_BYTES + 64,
    b'\x00',
  )
  bytes[0] = CMD_TRACK.to_byte()
  bytes[1] = TRACK_KEYS.to_byte()
  bytes[2] = TRACK_POSITION.to_byte()
  bytes[3] = TRACK_LOOP.to_byte()
  bytes[4] = TRACK_LINEAR.to_byte()
  // the header in 32-bit words, then every key word in eight bytes
  let header = [1, 7, 0, 60, 0, 0, 2, 1, 0, 2 * ONE, 0]
  for index in 0..<header.length() {
    let value = header[index]
    let base = 5 + index * 4
    for shift in 0..<4 {
      bytes[base + shift] = ((value >> (shift * 8)) & 0xFF).to_byte()
    }
  }
  let keys = [0, 0, 0, 0, 60, ONE, 0, 0]
  for index in 0..<keys.length() {
    let value = keys[index].to_int64()
    let base = TRACK_COMMAND_HEADER_BYTES + index * 8
    for shift in 0..<8 {
      bytes[base + shift] = ((value >> (shift * 8)) & 0xFFL).to_byte()
    }
  }
  match decode(bytes) {
    Ok(Command::Track(spec)) => {
      assert_eq(spec.id, 1)
      assert_eq(spec.target, 7)
      assert_eq(spec.property, TRACK_POSITION)
      assert_eq(spec.kind, TRACK_KEYS)
      assert_eq(spec.mode, TRACK_LOOP)
      assert_eq(spec.interp, TRACK_LINEAR)
      assert_eq(spec.length, 60)
      assert_false(spec.relative)
      assert_eq(spec.key_count, 2)
      assert_true(spec.angles)
      assert_eq(spec.wrap.y, 2 * ONE)
      assert_eq(spec.keys[4], 60L)
      assert_eq(spec.keys[5], ONE.to_int64())
    }
    _ => assert_true(false)
  }
  bytes[29] = 65
  match decode(bytes) {
    Err(ERR_MALFORMED) => ()
    _ => assert_true(false)
  }
  bytes[29] = 2
  bytes[25] = 1
  match decode(bytes) {
    Ok(Command::Track(spec)) => assert_true(spec.relative)
    _ => assert_true(false)
  }
  bytes[25] = 2
  match decode(bytes) {
    Err(ERR_MALFORMED) => ()
    _ => assert_true(false)
  }
  bytes[25] = 0
  bytes[33] = 2
  match decode(bytes) {
    Err(ERR_MALFORMED) => ()
    _ => assert_true(false)
  }
  bytes[33] = 0
  match decode(bytes) {
    Ok(Command::Track(spec)) => {
      assert_false(spec.angles)
      assert_false(spec.wrap.y == 0)
    }
    _ => assert_true(false)
  }
  let clear : FixedArray[Byte] = [
    CMD_TRACK_CLEAR.to_byte(),
    b'\x01',
    b'\x00',
    b'\x00',
    b'\x00',
  ]
  match decode(clear) {
    Ok(Command::TrackClear(id)) => assert_eq(id, 1)
    _ => assert_true(false)
  }
  let world = World::new()
  world.reset(1U)
  let orb = world.spawn(
    SHAPE_ORB,
    Vec3::zero(),
    Vec3::{ x: ONE, y: ONE, z: ONE, },
    Vec3::zero(),
    0xFFFFFF,
  )
  for shift in 0..<4 {
    bytes[9 + shift] = ((orb >> (shift * 8)) & 0xFF).to_byte()
  }
  match decode(bytes) {
    Ok(command) => {
      assert_eq(apply(world, command), ERR_NONE)
      assert_eq(world.track_count(), 1)
    }
    Err(code) => fail("track decode failed with \{code}")
  }
  assert_eq(apply(world, Command::TrackClear(1)), ERR_NONE)
  assert_eq(world.track_count(), 0)
}

///|
// every field of every entity slot, alive or not: what tells a command that
// changed no entity from one that did
fn entity_table_hash(world : World) -> UInt64 {
  let mut hash = 14_694_088_237_337_031_017UL
  let word = fn(value : Int32) -> UInt64 {
    value.reinterpret_as_uint().to_uint64()
  }
  let vec = fn(value : Vec3) -> UInt64 {
    word(value.x) ^ (word(value.y) * 31UL) ^ (word(value.z) * 131UL)
  }
  for entity in world.entities {
    hash = hash_vec_l(hash, entity.position)
    hash = hash_u64(hash, vec(entity.scale))
    hash = hash_u64(hash, vec(entity.rotation))
    hash = hash_u64(hash, if entity.alive { 1UL } else { 0UL })
    for
      value in [
        entity.id,
        entity.shape,
        entity.color,
        entity.metallic,
        entity.roughness,
        entity.emissive,
        entity.opacity,
        entity.transmission,
        entity.specular,
        entity.opacity_mode,
        entity.ao_texture_id,
        entity.height_texture_id,
        entity.height_scale,
        entity.scatter,
        entity.shell_edge,
        entity.shell_rim,
        entity.line_width,
        entity.absorption,
        entity.pattern,
        entity.pattern_scale,
        entity.clearcoat,
        entity.mesh_id,
        entity.texture_id,
        entity.normal_texture_id,
        entity.roughness_texture_id,
        entity.emissive_texture_id,
        entity.metallic_texture_id,
        entity.parent_id,
        entity.uv_scale_x,
        entity.uv_scale_y,
        entity.uv_offset_x,
        entity.uv_offset_y,
      ] {
      hash = hash_u64(hash, word(value))
    }
  }
  hash
}

///|
test "the commands that touch no entity change none of them, and the others are counted as reaching one" {
  let world = World::new()
  world.reset(3U)
  let unit = Vec3::{ x: ONE, y: ONE, z: ONE, }
  let root = world.spawn(SHAPE_CUBE, Vec3::zero(), unit, Vec3::zero(), 0xFFFFFF)
  let child = world.spawn(
    SHAPE_ORB,
    Vec3::{ x: ONE, y: 0, z: 0, },
    unit,
    Vec3::zero(),
    0x8080FF,
  )
  assert_eq(world.set_parent(child, root), ERR_NONE)
  let away = Vec3L::{ x: 0L, y: 0L, z: 4L * 65536L, }
  let focal = world.camera().focal()
  let heads = [
    Command::Camera(away, Vec3L::zero()),
    Command::CameraFocal(away, Vec3L::zero(), focal),
    Command::Light(Vec3L::{ x: 3L * 65536L, y: 5L * 65536L, z: 0L, }, 0xFFE0B0),
    Command::Environment(
      world.exposure(),
      world.ambient_color(),
      world.ambient_intensity(),
      world.ao_strength(),
      world.ao_radius(),
      world.bloom_strength(),
      world.bloom_threshold(),
      world.grade_saturation(),
      world.grade_contrast(),
      world.grade_vignette(),
      world.grade_lift(),
      world.grade_gamma(),
      world.grade_gain(),
      world.grade_tone(),
      world.sky_strength(),
      world.shadow_softness(),
      world.ssr_strength(),
      world.ambient_model(),
      world.lamp_shadows(),
      world.sky_background(),
      world.haze(),
      world.haze_distance(),
      world.star_field(),
      world.aperture(),
      world.focus(),
      world.auto_exposure(),
      world.colour_space(),
      world.brdf_model(),
    ),
    Command::Frame(64, 64),
    Command::AssetBudget(BUDGET_DEFAULT),
    Command::Ping,
  ]
  for command in heads {
    assert_false(command.touches_entities())
    let copy = world.copy()
    assert_eq(apply(copy, command), ERR_NONE)
    assert_eq(entity_table_hash(copy), entity_table_hash(world))
  }
  let reaching = [
    Command::Reset(1U),
    Command::Spawn(SHAPE_ORB, Vec3L::zero(), unit, Vec3::zero(), 0xFFFFFF),
    Command::Move(root, Vec3L::zero()),
    Command::Scale(root, unit),
    Command::Rotate(root, Vec3::zero()),
    Command::Color(root, 0xFF0000),
    Command::Parent(child, 0),
    Command::Opacity(root, ONE),
    Command::UvTransform(root, ONE, ONE, 0, 0),
    Command::Absorption(root, 0),
    Command::Specular(root, ONE),
    Command::OpacityMode(root, OPACITY_OPAQUE),
    Command::HeightScale(root, 0),
    Command::Shell(root, 0, 0),
    Command::LineWidth(root, ONE),
    Command::Outline(root, ONE, 0xFFFFFF),
    Command::TrackClear(1),
    Command::LampClear(root),
    Command::EmitterClear(root),
    Command::ScatterClear(root),
    Command::Collider(root, COLLIDER_NONE, 0),
    Command::SpaceTimeClear(root),
    Command::CelestialClear(root),
    Command::Anchor(Vec3L::zero()),
    Command::WorldBudget(world.capacity()),
    Command::Delete(child),
  ]
  for command in reaching {
    assert_true(command.touches_entities())
  }
}

///|
test "shell command validates range, hashes only when non-default, and rolls back" {
  let world = World::new()
  let unit = Vec3::{ x: ONE, y: ONE, z: ONE, }
  let id = world.spawn(SHAPE_ORB, Vec3::zero(), unit, Vec3::zero(), 0xFFFFFF)
  let base_hash = world.state_hash()
  let base_entities = world.entities_hash()
  // out of range and unknown id are rejected without changing state or sequence
  assert_eq(apply(world, Command::Shell(id, -1, 0)), ERR_INVALID_VALUE)
  assert_eq(apply(world, Command::Shell(id, 8 * ONE + 1, 0)), ERR_INVALID_VALUE)
  assert_eq(apply(world, Command::Shell(id, 0, 8 * ONE + 1)), ERR_INVALID_VALUE)
  assert_eq(apply(world, Command::Shell(99, ONE, ONE)), ERR_NOT_FOUND)
  assert_eq(world.state_hash(), base_hash)
  // setting (0, 0) keeps the default entity hash and mixes no extra state-hash words
  let twin = world.copy()
  assert_eq(apply(world, Command::Shell(id, 0, 0)), ERR_NONE)
  assert_eq(apply(twin, Command::HeightScale(id, 0)), ERR_NONE)
  assert_eq(world.entities_hash(), base_entities)
  assert_eq(world.state_hash(), twin.state_hash())
  // encode/decode round trip and non-default hash change
  let raw : FixedArray[Byte] = [
    b'\x2F', b'\x01', b'\x00', b'\x00', b'\x00', b'\x00', b'\x00', b'\x02', b'\x00',
    b'\x00', b'\x80', b'\x01', b'\x00',
  ]
  match decode(raw) {
    Ok(Command::Shell(decoded_id, edge, rim)) => {
      assert_eq(decoded_id, 1)
      assert_eq(edge, 2 * ONE)
      assert_eq(rim, ONE + ONE / 2)
      assert_eq(apply(world, Command::Shell(decoded_id, edge, rim)), ERR_NONE)
    }
    _ => assert_true(false)
  }
  assert_not_eq(world.entities_hash(), base_entities)
  assert_eq(apply(world, Command::Shell(id, 0, 0)), ERR_NONE)
  assert_eq(world.entities_hash(), base_entities)
}
