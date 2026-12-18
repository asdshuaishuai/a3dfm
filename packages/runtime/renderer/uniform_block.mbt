///|
// One field of the block every pass of a draw binds: its name in WGSL, its type
// and, for an array of vec4f, how many of them
pub(all) struct UniformField {
  name : String
  kind : String
  count : Int32
}

///|
fn uniform_field(name : String, kind : String) -> UniformField {
  { name, kind, count: 0, }
}

///|
fn uniform_array(name : String, count : Int32) -> UniformField {
  { name, kind: "vec4f", count, }
}

///|
// the block in the order it is laid out: the one place a field is added. A new
// field goes at the end, or moves every field after it on both sides at once
pub fn uniform_fields() -> Array[UniformField] {
  [
    uniform_field("position", "vec4f"),
    uniform_field("scale", "vec4f"),
    uniform_field("rotation", "vec4f"),
    uniform_field("color", "vec4f"),
    uniform_field("cameraPosition", "vec4f"),
    uniform_field("cameraTarget", "vec4f"),
    uniform_field("lightPosition", "vec4f"),
    uniform_field("lightColor", "vec4f"),
    uniform_field("viewport", "vec4f"),
    uniform_field("material", "vec4f"),
    uniform_field("pattern", "vec4f"),
    uniform_field("ambient", "vec4f"),
    uniform_field("lightVP", "mat4x4f"),
    uniform_field("textureFlags", "vec4f"),
    uniform_field("uvTransform", "vec4f"),
    uniform_field("metallicFlag", "f32"),
    uniform_field("opacity", "f32"),
    uniform_field("transmission", "f32"),
    uniform_field("ior", "f32"),
    uniform_field("model", "mat4x4f"),
    uniform_field("normalMatrix", "mat3x3f"),
    uniform_field("sky", "f32"),
    uniform_field("absorption", "f32"),
    uniform_field("shadowSoftness", "f32"),
    uniform_array("fill", 3),
    uniform_array("fillColor", 3),
    uniform_field("fillCount", "f32"),
    uniform_field("ssr", "f32"),
    uniform_field("linear", "f32"),
    uniform_field("skyModel", "f32"),
    uniform_field("skyScale", "f32"),
    uniform_field("lampShadows", "f32"),
    uniform_field("aoStrength", "f32"),
    uniform_array("lampVP", 12),
    uniform_field("specular", "f32"),
    uniform_field("opacityMode", "f32"),
    uniform_field("heightScale", "f32"),
    uniform_field("aoMapFlag", "f32"),
    uniform_field("jitter", "vec4f"),
    uniform_field("lens", "vec4f"),
    uniform_field("fog", "vec4f"),
    uniform_field("scatter", "f32"),
    uniform_field("fieldShadowOn", "f32"),
    uniform_field("parallaxOcclusion", "f32"),
    uniform_field("shell", "vec4f"),
    uniform_field("toon", "vec4f"),
    // read by the outline's module alone
    uniform_field("outline", "vec4f"),
    uniform_field("pixels", "vec4f"),
    // read by the colour passes alone: whether the colour maps and the hex
    // colours of the frame are sRGB (1) or a pure gamma of 2.2 (0)
    uniform_field("srgb", "f32"),
    uniform_field("brdf", "f32"),
  ]
}

///|
// how many floats one of a kind takes: a column-major matrix is its columns, each
// a vector of its height in a slot four floats wide
fn uniform_size(kind : String) -> Int32 {
  match kind {
    "f32" => 1
    "vec2f" => 2
    "vec3f" => 3
    "mat4x4f" => 16
    "mat3x3f" => 12
    _ => 4
  }
}

///|
// what a kind is aligned to, in floats, by the layout rules of WGSL
fn uniform_align(kind : String) -> Int32 {
  match kind {
    "f32" => 1
    "vec2f" => 2
    _ => 4
  }
}

///|
fn uniform_length(field : UniformField) -> Int32 {
  let one = uniform_size(field.kind)
  if field.count > 0 {
    one * field.count
  } else {
    one
  }
}

///|
// Where each field of the block starts, in floats: the layout rules of WGSL
// applied to the table
pub fn uniform_offsets() -> Array[Int32] {
  let offsets : Array[Int32] = []
  let mut cursor = 0
  for field in uniform_fields() {
    let align = uniform_align(field.kind)
    let start = (cursor + align - 1) / align * align
    offsets.push(start)
    cursor = start + uniform_length(field)
  }
  offsets
}

///|
// the block's size in floats, padding at its end included: a uniform buffer
// holds whole vec4s, whatever the last field of the block is (the outline's
// module declares the last one before the colour passes' own)
pub fn uniform_floats() -> Int32 {
  let fields = uniform_fields()
  let offsets = uniform_offsets()
  let last = fields.length() - 1
  let size = offsets[last] + uniform_length(fields[last])
  (size + 3) / 4 * 4
}

///|
// every field of the table up to one named, in order: what a module declares
// when it reads no field past it
fn uniform_prefix(last : String) -> Array[String] {
  let names : Array[String] = []
  for field in uniform_fields() {
    names.push(field.name)
    if field.name == last {
      return names
    }
  }
  abort("no field of the uniform block is named \{last}")
}

///|
fn uniform_declare(field : UniformField) -> String {
  if field.count > 0 {
    "array<vec4f, \{field.count}>"
  } else {
    field.kind
  }
}

///|
fn uniform_pad_name(index : Int32) -> String {
  // a letter as long as there are letters, then the count
  let letters = [
    "_a", "_b", "_c", "_d", "_e", "_f", "_g", "_h", "_i", "_j", "_k", "_l", "_m",
    "_n", "_o", "_p", "_q", "_r", "_s", "_t", "_u", "_v", "_w", "_x", "_y", "_z",
  ]
  if index < 26 {
    letters[index]
  } else {
    "_\{index}"
  }
}

///|
// The struct one module declares on the block: each field it names where the
// table lays it, and padding where the fields it leaves out stood. A module
// names a field to read it; its struct ends at the last field it names
pub fn uniform_struct(name : String, named : Array[String]) -> String {
  let fields = uniform_fields()
  let offsets = uniform_offsets()
  let text = StringBuilder()
  text.write_string("struct \{name} {")
  let mut cursor = 0
  let mut pad = 0
  for index in 0..<fields.length() {
    let field = fields[index]
    if !named.contains(field.name) {
      continue
    }
    // a field the table places past where the one before it ends, by its alignment
    // alone, needs no padding: WGSL moves it there itself. What is left of the gap
    // is the room of the fields this module leaves out, filled in the widest padding
    // the start allows: whole vec4s at once where four of them fit, then the rest
    let natural = (cursor + uniform_align(field.kind) - 1) /
      uniform_align(field.kind) *
      uniform_align(field.kind)
    let mut gap = if natural == offsets[index] {
      0
    } else {
      offsets[index] - cursor
    }
    while cursor % 4 == 0 && gap >= 4 {
      // one vec4 is a vec4; more are an array of them
      let many = gap / 4
      let kind = if many == 1 { "vec4f" } else { "array<vec4f, \{many}>" }
      text.write_string("\n  \{uniform_pad_name(pad)}: \{kind},")
      pad += 1
      cursor += many * 4
      gap -= many * 4
    }
    while gap > 0 {
      let take = if cursor % 4 == 0 && gap >= 3 {
        3
      } else if cursor % 2 == 0 && gap >= 2 {
        2
      } else {
        1
      }
      let kind = match take {
        1 => "f32"
        2 => "vec2f"
        3 => "vec3f"
        _ => "vec4f"
      }
      text.write_string("\n  \{uniform_pad_name(pad)}: \{kind},")
      pad += 1
      cursor += take
      gap -= take
    }
    text.write_string("\n  \{field.name}: \{uniform_declare(field)},")
    cursor = offsets[index] + uniform_length(field)
  }
  text.write_string("\n};")
  text.to_string()
}

///|
// a module's whole struct: every field of the block up to the last one it reads
pub fn uniform_struct_to(name : String, last : String) -> String {
  uniform_struct(name, uniform_prefix(last))
}
