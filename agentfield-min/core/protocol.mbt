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
pub const CMD_PING : Int32 = 0x7F

///|
pub enum Command {
  Reset(UInt32)
  Spawn(Int32, Vec3, Vec3, Vec3, Int32)
  Move(Int32, Vec3)
  Scale(Int32, Vec3)
  Rotate(Int32, Vec3)
  Material(Int32, Int32, Int32, Int32, Int32, Int32, Int32)
  Color(Int32, Int32)
  Delete(Int32)
  Camera(Vec3, Vec3)
  Light(Vec3, Int32)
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
  )
  SpawnMesh(Int32, Vec3, Vec3, Vec3, Int32)
  Texture(Int32, Int32)
  NormalTexture(Int32, Int32)
  Parent(Int32, Int32)
  RoughnessTexture(Int32, Int32)
  EmissiveTexture(Int32, Int32)
  UvTransform(Int32, Int32, Int32, Int32, Int32)
  MetallicTexture(Int32, Int32)
  Opacity(Int32, Int32)
  Transmission(Int32, Int32)
  Absorption(Int32, Int32)
  Ping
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
pub fn decode(data : FixedArray[Byte]) -> Result[Command, Int32] {
  let reader = Reader::new(data)
  let command = match reader.byte() {
    CMD_RESET => Command::Reset(reader.u32())
    CMD_SPAWN =>
      Command::Spawn(
        reader.byte(),
        reader.vec3(),
        reader.vec3(),
        reader.vec3(),
        reader.color(),
      )
    CMD_MOVE => Command::Move(reader.i32(), reader.vec3())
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
      )
    CMD_COLOR => Command::Color(reader.i32(), reader.color())
    CMD_DELETE => Command::Delete(reader.i32())
    CMD_CAMERA => Command::Camera(reader.vec3(), reader.vec3())
    CMD_LIGHT => Command::Light(reader.vec3(), reader.color())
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
      )
    CMD_SPAWN_MESH =>
      Command::SpawnMesh(
        reader.i32(),
        reader.vec3(),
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
    CMD_ABSORPTION => Command::Absorption(reader.i32(), reader.i32())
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
      world.spawn(shape, position, scale, rotation, color)
    Command::Move(id, position) => world.move_entity(id, position)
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
    ) =>
      world.set_material(
        id, metallic, roughness, emissive, pattern, pattern_scale, clearcoat,
      )
    Command::Color(id, color) => world.set_color(id, color)
    Command::Delete(id) => world.delete_entity(id)
    Command::Camera(position, target) => world.set_camera(position, target)
    Command::Light(position, color) => world.set_light(position, color)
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
    ) =>
      world.set_environment(
        exposure, ambient_color, ambient_intensity, ao_strength, ao_radius, bloom_strength,
        bloom_threshold, grade_saturation, grade_contrast, grade_vignette, grade_lift,
        grade_gamma, grade_gain, grade_tone,
      )
    Command::SpawnMesh(mesh_id, position, scale, rotation, color) =>
      world.spawn_mesh(mesh_id, position, scale, rotation, color)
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
    Command::Absorption(id, absorption) => world.set_absorption(id, absorption)
    Command::Ping => {
      world.succeed()
      ERR_NONE
    }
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
