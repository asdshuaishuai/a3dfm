///|
priv struct GaussianBatch {
  count : Int32
  instance : JsFloat32Array
  sortMs : Float
  packMs : Float
  orderHash : String
  instanceBytes : Int32
  view : JsFloat32Array
  projection : JsFloat32Array
}

///|
fn gaussian_bench_config(value : JsValue) -> JsObject {
  if js_is_undefined(value) || js_is_null(value) {
    js_object_new()
  } else {
    from_js(value)
  }
}

///|
fn gaussian_bench_seed_unit(
  seed : Int32,
  index : Int32,
  channel : Int32,
) -> Float {
  let mut hash = @core.hash_u64(seed.to_uint64(), index.to_uint64())
  hash = @core.hash_u64(hash, channel.to_uint64())
  Float::from_int((hash & 0xFFFFFFUL).to_int()) / 16777215.0F
}

///|
fn gaussian_bench_matrix(aspect : Float) -> (JsFloat32Array, JsFloat32Array) {
  let near = 0.1F
  let far = 100.0F
  let focal = 3.0F
  let view = js_f32_array([
    1.0F,
    0.0F,
    0.0F,
    0.0F,
    0.0F,
    1.0F,
    0.0F,
    0.0F,
    0.0F,
    0.0F,
    1.0F,
    0.0F,
    0.0F,
    0.0F,
    -6.0F,
    1.0F,
  ])
  let projection = js_f32_array([
    focal / aspect,
    0.0F,
    0.0F,
    0.0F,
    0.0F,
    focal,
    0.0F,
    0.0F,
    0.0F,
    0.0F,
    (far + near) / (near - far),
    -1.0F,
    0.0F,
    0.0F,
    2.0F * far * near / (near - far),
    0.0F,
  ])
  (view, projection)
}

///|
fn gaussian_bench_batch(
  count : Int32,
  seed : Int32,
  aspect : Float,
) -> GaussianBatch {
  let source = Array::make(count * 11, 0.0F)
  for index in 0..<count {
    let base = index * 11
    source[base] = (gaussian_bench_seed_unit(seed, index, 0) - 0.5F) * 4.0F
    source[base + 1] = (gaussian_bench_seed_unit(seed, index, 1) - 0.5F) * 4.0F
    source[base + 2] = (gaussian_bench_seed_unit(seed, index, 2) - 0.5F) * 4.0F
    let radius = 0.003F + gaussian_bench_seed_unit(seed, index, 3) * 0.017F
    source[base + 3] = radius *
      (0.6F + gaussian_bench_seed_unit(seed, index, 4) * 0.8F)
    source[base + 4] = radius
    let angle = gaussian_bench_seed_unit(seed, index, 5) * 6.2831855F
    source[base + 5] = Float::from_double(@core.dcos(angle.to_double()))
    source[base + 6] = Float::from_double(@core.dsin(angle.to_double()))
    source[base + 7] = 0.25F + gaussian_bench_seed_unit(seed, index, 6) * 0.75F
    source[base + 8] = 0.25F + gaussian_bench_seed_unit(seed, index, 7) * 0.75F
    source[base + 9] = 0.25F + gaussian_bench_seed_unit(seed, index, 8) * 0.75F
    source[base + 10] = 0.20F + gaussian_bench_seed_unit(seed, index, 9) * 0.55F
  }
  let depth = Array::make(count, 0.0F)
  let order = Array::make(count, 0)
  for index in 0..<count {
    depth[index] = source[index * 11 + 2] - 6.0F
    order[index] = index
  }
  let sort_started = performance_now()
  let keys : FixedArray[Int32] = FixedArray::make(count, 0)
  for index in 0..<count {
    let unit = (depth[index] + 8.0F) * 0.25F
    let clamped = if unit < 0.0F {
      0.0F
    } else if unit > 1.0F {
      1.0F
    } else {
      unit
    }
    keys[index] = (clamped * 4095.0F).to_int()
  }
  let counts : FixedArray[Int32] = FixedArray::make(4096, 0)
  for index in 0..<count {
    counts[keys[index]] += 1
  }
  let mut total = 0
  for key in 0..<4096 {
    let held = counts[key]
    counts[key] = total
    total += held
  }
  let sorted_order : FixedArray[Int32] = FixedArray::make(count, 0)
  for index in 0..<count {
    let key = keys[index]
    sorted_order[counts[key]] = index
    counts[key] += 1
  }
  let order = sorted_order
  let sort_ms = performance_now() - sort_started
  let pack_started = performance_now()
  let sorted = Array::make(count * 11, 0.0F)
  for index in 0..<count {
    let from = order[index] * 11
    let to = index * 11
    for word in 0..<11 {
      sorted[to + word] = source[from + word]
    }
  }
  let instance = js_f32_array(sorted)
  let pack_ms = performance_now() - pack_started
  let mut order_hash = 14695981039346656037UL
  for index in 0..<count {
    order_hash = @core.hash_u64(order_hash, order[index].to_uint64())
  }
  let (view, projection) = gaussian_bench_matrix(aspect)
  GaussianBatch::{
    count,
    instance,
    sortMs: sort_ms,
    packMs: pack_ms,
    orderHash: hash_hex(order_hash),
    instanceBytes: count * 11 * 4,
    view,
    projection,
  }
}

///|
const GAUSSIAN_VERTEX_SOURCE : String =
  #|#version 300 es
  #|layout(location = 0) in vec2 aQuad;
  #|layout(location = 1) in vec3 aCentre;
  #|layout(location = 2) in vec2 aScale;
  #|layout(location = 3) in vec2 aRot;
  #|layout(location = 4) in vec4 aColor;
  #|uniform mat4 uView;
  #|uniform mat4 uProjection;
  #|out vec4 vColor;
  #|out vec2 vLocal;
  #|void main() {
  #|  vec3 eye = (uView * vec4(aCentre, 1.0)).xyz;
  #|  vec2 p = vec2(aQuad.x * aScale.x, aQuad.y * aScale.y);
  #|  eye.xy += vec2(p.x * aRot.x - p.y * aRot.y, p.x * aRot.y + p.y * aRot.x);
  #|  gl_Position = uProjection * vec4(eye, 1.0);
  #|  vColor = aColor;
  #|  vLocal = aQuad;
  #|}

///|
const GAUSSIAN_FRAGMENT_SOURCE : String =
  #|#version 300 es
  #|precision highp float;
  #|in vec4 vColor;
  #|in vec2 vLocal;
  #|out vec4 outColor;
  #|void main() {
  #|  float r2 = dot(vLocal, vLocal);
  #|  if (r2 > 1.0) {
  #|    discard;
  #|  }
  #|  float alpha = exp(-4.0 * r2) * vColor.a;
  #|  outColor = vec4(vColor.rgb * alpha, alpha);
  #|}

///|
fn gaussian_quad() -> Array[Float] {
  [-1.0F, -1.0F, 1.0F, -1.0F, -1.0F, 1.0F, 1.0F, -1.0F, 1.0F, 1.0F, -1.0F, 1.0F]
}

///|
fn gaussian_bench_gl(renderer : GlRenderer, value : JsValue) -> JsValue raise {
  let config = gaussian_bench_config(value)
  let count = js_int_or(js_get(to_js(config), "count"), 100000)
  let seed = js_int_or(js_get(to_js(config), "seed"), 1)
  let frames = js_int_or(js_get(to_js(config), "frames"), 3)
  let canvas_width = js_int(to_js(renderer.canvas), "width")
  let canvas_height = js_int(to_js(renderer.canvas), "height")
  let width = js_int_or(js_get(to_js(config), "width"), canvas_width)
  let height = js_int_or(js_get(to_js(config), "height"), canvas_height)
  if count < 1 ||
    count > 1000000 ||
    frames < 1 ||
    frames > 8 ||
    width < 1 ||
    height < 1 {
    let result = js_object_new()
    js_set(result, "code", to_js(-5))
    js_set(result, "backend", to_js("webgl2"))
    return to_js(result)
  }
  let batch = gaussian_bench_batch(
    count,
    seed,
    Float::from_int(width) / Float::from_int(height),
  )
  let gl = renderer.gl
  let setup_started = performance_now()
  let program = create_program(
    gl,
    GAUSSIAN_VERTEX_SOURCE,
    GAUSSIAN_FRAGMENT_SOURCE,
  )
  let vao = gl_create_vao(gl)
  gl_bind_vao(gl, to_js(vao))
  let quad_buffer = gl_create_buffer(gl)
  gl_bind_buffer(gl, gl_const(gl, "ARRAY_BUFFER"), to_js(quad_buffer))
  gl_buffer_data_float(
    gl,
    gl_const(gl, "ARRAY_BUFFER"),
    js_f32_array(gaussian_quad()),
    gl_const(gl, "STATIC_DRAW"),
  )
  gl_enable_vertex_attrib_array(gl, 0)
  gl_vertex_attrib_pointer(gl, 0, 2, gl_const(gl, "FLOAT"), false, 8, 0)
  let instance_buffer = gl_create_buffer(gl)
  gl_bind_buffer(gl, gl_const(gl, "ARRAY_BUFFER"), to_js(instance_buffer))
  gl_enable_vertex_attrib_array(gl, 1)
  gl_vertex_attrib_pointer(gl, 1, 3, gl_const(gl, "FLOAT"), false, 44, 0)
  gl_vertex_attrib_divisor(gl, 1, 1)
  gl_enable_vertex_attrib_array(gl, 2)
  gl_vertex_attrib_pointer(gl, 2, 2, gl_const(gl, "FLOAT"), false, 44, 12)
  gl_vertex_attrib_divisor(gl, 2, 1)
  gl_enable_vertex_attrib_array(gl, 3)
  gl_vertex_attrib_pointer(gl, 3, 2, gl_const(gl, "FLOAT"), false, 44, 20)
  gl_vertex_attrib_divisor(gl, 3, 1)
  gl_enable_vertex_attrib_array(gl, 4)
  gl_vertex_attrib_pointer(gl, 4, 4, gl_const(gl, "FLOAT"), false, 44, 28)
  gl_vertex_attrib_divisor(gl, 4, 1)
  let view_uniform = gl_get_uniform_location(gl, program, "uView")
  let projection_uniform = gl_get_uniform_location(gl, program, "uProjection")
  let setup_ms = performance_now() - setup_started
  let upload_started = performance_now()
  gl_buffer_data_float(
    gl,
    gl_const(gl, "ARRAY_BUFFER"),
    batch.instance,
    gl_const(gl, "DYNAMIC_DRAW"),
  )
  let upload_ms = performance_now() - upload_started
  gl_viewport(gl, 0, 0, width, height)
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  gl_disable(gl, gl_const(gl, "DEPTH_TEST"))
  gl_disable(gl, gl_const(gl, "CULL_FACE"))
  gl_enable(gl, gl_const(gl, "BLEND"))
  gl_blend_func(gl, gl_const(gl, "ONE"), gl_const(gl, "ONE_MINUS_SRC_ALPHA"))
  gl_use_program(gl, program)
  gl_uniform_matrix4fv(gl, view_uniform, false, batch.view)
  gl_uniform_matrix4fv(gl, projection_uniform, false, batch.projection)
  let sync = js_u8_array_new(4)
  gl_clear_color(gl, 0.02F, 0.02F, 0.03F, 1.0F)
  gl_clear(gl, gl_const(gl, "COLOR_BUFFER_BIT"))
  gl_draw_arrays_instanced(gl, gl_const(gl, "TRIANGLES"), 0, 6, batch.count)
  gl_read_pixel(gl, sync)
  let mut frame_total = 0.0F
  for _ in 0..<frames {
    let frame_started = performance_now()
    gl_clear(gl, gl_const(gl, "COLOR_BUFFER_BIT"))
    gl_draw_arrays_instanced(gl, gl_const(gl, "TRIANGLES"), 0, 6, batch.count)
    gl_read_pixel(gl, sync)
    frame_total += performance_now() - frame_started
  }
  let error = gl_get_error(gl)
  gl_bind_vao(gl, js_null())
  gl_delete_vertex_array(gl, vao)
  gl_delete_buffer(gl, quad_buffer)
  gl_delete_buffer(gl, instance_buffer)
  gl_disable(gl, gl_const(gl, "BLEND"))
  let result = js_object_new()
  js_set(result, "code", to_js(0))
  js_set(result, "backend", to_js("webgl2"))
  js_set(result, "count", to_js(batch.count))
  js_set(result, "width", to_js(width))
  js_set(result, "height", to_js(height))
  js_set(result, "sortMs", to_js(batch.sortMs))
  js_set(result, "packMs", to_js(batch.packMs))
  js_set(result, "setupMs", to_js(setup_ms))
  js_set(result, "uploadMs", to_js(upload_ms))
  js_set(result, "frameMs", to_js(frame_total / Float::from_int(frames)))
  js_set(result, "frames", to_js(frames))
  js_set(result, "orderHash", to_js(batch.orderHash))
  js_set(result, "instanceBytes", to_js(batch.instanceBytes))
  js_set(result, "textureBytes", to_js(width * height * 4))
  js_set(
    result,
    "totalBytes",
    to_js(batch.instanceBytes + width * height * 4 + 176),
  )
  js_set(result, "glError", to_js(error))
  to_js(result)
}

///|
const GAUSSIAN_WGSL : String =
  #|struct Uniforms {
  #|  view : mat4x4f,
  #|  projection : mat4x4f,
  #|};
  #|@group(0) @binding(0) var<uniform> uniforms : Uniforms;
  #|struct VertexOut {
  #|  @builtin(position) position : vec4f,
  #|  @location(0) color : vec4f,
  #|  @location(1) local : vec2f,
  #|};
  #|@vertex
  #|fn vs(
  #|  @location(0) quad : vec2f,
  #|  @location(1) centre : vec3f,
  #|  @location(2) scale : vec2f,
  #|  @location(3) rot : vec2f,
  #|  @location(4) color : vec4f,
  #|) -> VertexOut {
  #|  var out : VertexOut;
  #|  var eye = uniforms.view * vec4f(centre, 1.0);
  #|  let p = vec2f(quad.x * scale.x, quad.y * scale.y);
  #|  eye = vec4f(
  #|    eye.x + p.x * rot.x - p.y * rot.y,
  #|    eye.y + p.x * rot.y + p.y * rot.x,
  #|    eye.zw,
  #|  );
  #|  out.position = uniforms.projection * eye;
  #|  out.color = color;
  #|  out.local = quad;
  #|  return out;
  #|}
  #|@fragment
  #|fn fs(in : VertexOut) -> @location(0) vec4f {
  #|  let r2 = dot(in.local, in.local);
  #|  if (r2 > 1.0) {
  #|    discard;
  #|  }
  #|  let alpha = exp(-4.0 * r2) * in.color.a;
  #|  return vec4f(in.color.rgb * alpha, alpha);
  #|}

///|
fn gaussian_bench_gpu(
  renderer : GpuRenderer,
  value : JsValue,
) -> JsPromise[JsValue] {
  let config = gaussian_bench_config(value)
  let count = js_int_or(js_get(to_js(config), "count"), 100000)
  let seed = js_int_or(js_get(to_js(config), "seed"), 1)
  let frames = js_int_or(js_get(to_js(config), "frames"), 3)
  let canvas_width = js_int(to_js(renderer.canvas), "width")
  let canvas_height = js_int(to_js(renderer.canvas), "height")
  let default_width = if renderer.width > 0 {
    renderer.width
  } else if canvas_width > 0 {
    canvas_width
  } else {
    768
  }
  let default_height = if renderer.height > 0 {
    renderer.height
  } else if canvas_height > 0 {
    canvas_height
  } else {
    480
  }
  let width = js_int_or(js_get(to_js(config), "width"), default_width)
  let height = js_int_or(js_get(to_js(config), "height"), default_height)
  if count < 1 ||
    count > 1000000 ||
    frames < 1 ||
    frames > 8 ||
    width < 1 ||
    height < 1 {
    let result = js_object_new()
    js_set(result, "code", to_js(-5))
    js_set(result, "backend", to_js("webgpu"))
    return js_promise_resolve(to_js(result))
  }
  let batch = gaussian_bench_batch(
    count,
    seed,
    Float::from_int(width) / Float::from_int(height),
  )
  let device = renderer.device
  let setup_started = performance_now()
  let shader_module = gpu_create_shader_module(device, GAUSSIAN_WGSL)
  let layout_entries = js_array_from([to_js(gaussian_bench_bind_entry())])
  let layout_descriptor = js_object_new()
  js_set(layout_descriptor, "entries", to_js(layout_entries))
  let bind_layout = gpu_create_bind_group_layout(device, layout_descriptor)
  let pipeline_layout_descriptor = js_object_new()
  js_set(
    pipeline_layout_descriptor,
    "bindGroupLayouts",
    to_js(js_array_from([to_js(bind_layout)])),
  )
  let pipeline_layout = gpu_create_pipeline_layout(
    device, pipeline_layout_descriptor,
  )
  let pipeline_descriptor = js_object_new()
  js_set(pipeline_descriptor, "layout", to_js(pipeline_layout))
  let vertex = js_object_new()
  js_set(vertex, "module", to_js(shader_module))
  js_set(vertex, "entryPoint", to_js("vs"))
  js_set(vertex, "buffers", to_js(gaussian_bench_vertex_buffers()))
  js_set(pipeline_descriptor, "vertex", to_js(vertex))
  let fragment = js_object_new()
  js_set(fragment, "module", to_js(shader_module))
  js_set(fragment, "entryPoint", to_js("fs"))
  js_set(
    fragment,
    "targets",
    to_js(js_array_from([to_js(gaussian_bench_target())])),
  )
  js_set(pipeline_descriptor, "fragment", to_js(fragment))
  let primitive = js_object_new()
  js_set(primitive, "topology", to_js("triangle-list"))
  js_set(primitive, "cullMode", to_js("none"))
  js_set(pipeline_descriptor, "primitive", to_js(primitive))
  let pipeline = gpu_create_render_pipeline(device, pipeline_descriptor)
  let quad_buffer = gpu_create_buffer(device, 48, 0x20 | 0x8)
  gpu_queue_write_buffer_float(
    device,
    quad_buffer,
    0,
    js_f32_array(gaussian_quad()),
  )
  let instance_buffer = gpu_create_buffer(
    device,
    batch.instanceBytes,
    0x20 | 0x8,
  )
  let uniform_buffer = gpu_create_buffer(device, 128, 0x40 | 0x8)
  let uniform_data = js_f32_array_new(32)
  for index in 0..<16 {
    float_set(uniform_data, index, float_get(batch.view, index))
    float_set(uniform_data, index + 16, float_get(batch.projection, index))
  }
  gpu_queue_write_buffer_float(device, uniform_buffer, 0, uniform_data)
  let bind_group_descriptor = js_object_new()
  js_set(bind_group_descriptor, "layout", to_js(bind_layout))
  let bind_entry = js_object_new()
  js_set(bind_entry, "binding", to_js(0))
  let resource = js_object_new()
  js_set(resource, "buffer", to_js(uniform_buffer))
  js_set(bind_entry, "resource", to_js(resource))
  js_set(
    bind_group_descriptor,
    "entries",
    to_js(js_array_from([to_js(bind_entry)])),
  )
  let bind_group = gpu_create_bind_group(device, bind_group_descriptor)
  let texture = gpu_create_texture(device, width, height, "rgba8unorm", 1, 0x10)
  let view = gpu_texture_view(texture)
  let setup_ms = performance_now() - setup_started
  let upload_started = performance_now()
  gpu_queue_write_buffer_float(device, instance_buffer, 0, batch.instance)
  let upload_ms = performance_now() - upload_started
  let frame_started = performance_now()
  for _ in 0..<frames {
    let encoder = gpu_create_command_encoder(device)
    let attachment = js_object_new()
    js_set(attachment, "view", to_js(view))
    let clear = js_object_new()
    js_set(clear, "r", to_js(0.02F))
    js_set(clear, "g", to_js(0.02F))
    js_set(clear, "b", to_js(0.03F))
    js_set(clear, "a", to_js(1.0F))
    js_set(attachment, "clearValue", to_js(clear))
    js_set(attachment, "loadOp", to_js("clear"))
    js_set(attachment, "storeOp", to_js("store"))
    let descriptor = js_object_new()
    js_set(
      descriptor,
      "colorAttachments",
      to_js(js_array_from([to_js(attachment)])),
    )
    let pass = gpu_begin_render_pass(encoder, descriptor)
    gpu_pass_set_pipeline(pass, pipeline)
    gpu_pass_set_bind_group(pass, 0, bind_group)
    gpu_pass_set_vertex_buffer(pass, 0, quad_buffer)
    gpu_pass_set_vertex_buffer(pass, 1, instance_buffer)
    gpu_pass_draw_instanced(pass, 6, batch.count)
    gpu_pass_end(pass)
    let command = gpu_encoder_finish(encoder)
    gpu_queue_submit(device, js_array_from([to_js(command)]))
  }
  let submitted = performance_now() - frame_started
  let done = gpu_queue_done(device)
  js_promise_then(
    to_js(done),
    fn(_value : JsValue) -> JsValue {
      let total_ms = performance_now() - frame_started
      gpu_buffer_destroy(quad_buffer)
      gpu_buffer_destroy(instance_buffer)
      gpu_buffer_destroy(uniform_buffer)
      gpu_texture_destroy(texture)
      let result = js_object_new()
      js_set(result, "code", to_js(0))
      js_set(result, "backend", to_js("webgpu"))
      js_set(result, "count", to_js(batch.count))
      js_set(result, "width", to_js(width))
      js_set(result, "height", to_js(height))
      js_set(result, "sortMs", to_js(batch.sortMs))
      js_set(result, "packMs", to_js(batch.packMs))
      js_set(result, "setupMs", to_js(setup_ms))
      js_set(result, "uploadMs", to_js(upload_ms))
      js_set(result, "submitMs", to_js(submitted))
      js_set(result, "frameMs", to_js(total_ms / Float::from_int(frames)))
      js_set(result, "frames", to_js(frames))
      js_set(result, "orderHash", to_js(batch.orderHash))
      js_set(result, "instanceBytes", to_js(batch.instanceBytes))
      js_set(result, "textureBytes", to_js(width * height * 4))
      js_set(
        result,
        "totalBytes",
        to_js(batch.instanceBytes + width * height * 4 + 176),
      )
      to_js(result)
    },
    fn(error : JsValue) -> JsValue {
      let result = js_object_new()
      js_set(result, "code", to_js(-1))
      js_set(result, "backend", to_js("webgpu"))
      js_set(result, "error", error)
      to_js(result)
    },
  )
}

///|
fn gaussian_bench_bind_entry() -> JsObject {
  let entry = js_object_new()
  js_set(entry, "binding", to_js(0))
  js_set(entry, "visibility", to_js(0x1))
  let buffer = js_object_new()
  js_set(buffer, "type", to_js("uniform"))
  js_set(entry, "buffer", to_js(buffer))
  entry
}

///|
fn gaussian_bench_vertex_attribute(
  location : Int32,
  offset : Int32,
  format : String,
) -> JsObject {
  let attribute = js_object_new()
  js_set(attribute, "shaderLocation", to_js(location))
  js_set(attribute, "offset", to_js(offset))
  js_set(attribute, "format", to_js(format))
  attribute
}

///|
fn gaussian_bench_vertex_buffers() -> JsArray {
  let quad = js_object_new()
  js_set(quad, "arrayStride", to_js(8))
  js_set(
    quad,
    "attributes",
    to_js(
      js_array_from([to_js(gaussian_bench_vertex_attribute(0, 0, "float32x2"))]),
    ),
  )
  let instance = js_object_new()
  js_set(instance, "arrayStride", to_js(44))
  js_set(instance, "stepMode", to_js("instance"))
  js_set(
    instance,
    "attributes",
    to_js(
      js_array_from([
        to_js(gaussian_bench_vertex_attribute(1, 0, "float32x3")),
        to_js(gaussian_bench_vertex_attribute(2, 12, "float32x2")),
        to_js(gaussian_bench_vertex_attribute(3, 20, "float32x2")),
        to_js(gaussian_bench_vertex_attribute(4, 28, "float32x4")),
      ]),
    ),
  )
  js_array_from([to_js(quad), to_js(instance)])
}

///|
fn gaussian_bench_target() -> JsObject {
  let target = js_object_new()
  js_set(target, "format", to_js("rgba8unorm"))
  let color = js_object_new()
  js_set(color, "srcFactor", to_js("one"))
  js_set(color, "dstFactor", to_js("one-minus-src-alpha"))
  js_set(color, "operation", to_js("add"))
  let alpha = js_object_new()
  js_set(alpha, "srcFactor", to_js("one"))
  js_set(alpha, "dstFactor", to_js("one-minus-src-alpha"))
  js_set(alpha, "operation", to_js("add"))
  let blend = js_object_new()
  js_set(blend, "color", to_js(color))
  js_set(blend, "alpha", to_js(alpha))
  js_set(target, "blend", to_js(blend))
  target
}
