///|
#external
priv type Gl

///|
// Central WebGL2 main-pass texture unit assignments (units 0..17).
const GL_UNIT_SHADOW : Int32 = 0

///|
const GL_UNIT_COLOR : Int32 = 1

///|
const GL_UNIT_NORMAL : Int32 = 2

///|
const GL_UNIT_ROUGHNESS : Int32 = 3

///|
const GL_UNIT_EMISSIVE : Int32 = 4

///|
const GL_UNIT_METALLIC : Int32 = 5

///|
const GL_UNIT_SCENE_COLOR : Int32 = 6

///|
const GL_UNIT_SCENE_DEPTH : Int32 = 7

///|
const GL_UNIT_SKY_TABLE : Int32 = 8

///|
const GL_UNIT_LAMP_SHADOW : Int32 = 9

///|
const GL_UNIT_AO : Int32 = 10

///|
const GL_UNIT_AO_MAP : Int32 = 11

///|
const GL_UNIT_HEIGHT_MAP : Int32 = 12

///|
const GL_UNIT_BONES : Int32 = 13

///|
const GL_UNIT_FIELD_SHADOW : Int32 = 14

///|
const GL_UNIT_PROBE : Int32 = 15

///|
const GL_UNIT_BACK_DEPTH : Int32 = 16

///|
const GL_UNIT_SCENE_TABLE : Int32 = 17

///|
const GL_UNIT_LIGHT_RAMP : Int32 = 18

///|
// the fragment texture units every WebGL2 device guarantees (D3D11 and Metal allow
// sixteen a stage): the programs are kept within them whatever this one reports
const PORTABLE_TEXTURE_UNITS : Int32 = 16

///|
#external
priv type GlShader

///|
#external
priv type GlProgram

///|
#external
priv type GlBuffer

///|
#external
priv type GlVao

///|
#external
priv type GlTexture

///|
#external
priv type GlFramebuffer

///|
extern "js" fn webgl2_context(canvas : JsValue) -> JsValue =
  #| (canvas) => canvas.getContext("webgl2", { alpha: false, antialias: true, preserveDrawingBuffer: false, powerPreference: "high-performance" })

///|
extern "js" fn webgl2_finish_async(canvas : JsObject) -> JsPromise[JsValue] =
  #| (canvas) => new Promise((resolve) => requestAnimationFrame(() => resolve(undefined)))

///|
extern "js" fn gl_const(gl : Gl, name : String) -> Int32 =
  #| (gl, name) => gl[name]

///|
extern "js" fn gl_create_shader(gl : Gl, shader_type : Int32) -> GlShader =
  #| (gl, shaderType) => gl.createShader(shaderType)

///|
extern "js" fn gl_shader_source(
  gl : Gl,
  shader : GlShader,
  source : String,
) -> Unit =
  #| (gl, shader, source) => gl.shaderSource(shader, source)

///|
extern "js" fn gl_compile_shader(gl : Gl, shader : GlShader) -> Unit =
  #| (gl, shader) => gl.compileShader(shader)

///|
extern "js" fn gl_get_shader_parameter(
  gl : Gl,
  shader : GlShader,
  parameter : Int32,
) -> Bool =
  #| (gl, shader, parameter) => gl.getShaderParameter(shader, parameter)

///|
extern "js" fn gl_get_shader_info_log(gl : Gl, shader : GlShader) -> String =
  #| (gl, shader) => gl.getShaderInfoLog(shader)

///|
extern "js" fn gl_delete_shader(gl : Gl, shader : GlShader) -> Unit =
  #| (gl, shader) => gl.deleteShader(shader)

///|
extern "js" fn gl_create_program(gl : Gl) -> GlProgram =
  #| (gl) => gl.createProgram()

///|
extern "js" fn gl_attach_shader(
  gl : Gl,
  program : GlProgram,
  shader : GlShader,
) -> Unit =
  #| (gl, program, shader) => gl.attachShader(program, shader)

///|
extern "js" fn gl_link_program(gl : Gl, program : GlProgram) -> Unit =
  #| (gl, program) => gl.linkProgram(program)

///|
extern "js" fn gl_get_program_parameter(
  gl : Gl,
  program : GlProgram,
  parameter : Int32,
) -> Bool =
  #| (gl, program, parameter) => gl.getProgramParameter(program, parameter)

///|
extern "js" fn gl_get_program_info_log(gl : Gl, program : GlProgram) -> String =
  #| (gl, program) => gl.getProgramInfoLog(program)

///|
// the texture units a linked program's fragment stage reads: its active sampler
// uniforms, less the ones the vertex source declares, which are the vertex stage's
extern "js" fn gl_fragment_texture_units(
  gl : Gl,
  program : GlProgram,
  vertex : String,
) -> Int32 =
  #| (gl, program, vertex) => {
  #|   const kinds = new Set([gl.SAMPLER_2D, gl.SAMPLER_3D, gl.SAMPLER_CUBE, gl.SAMPLER_2D_SHADOW, gl.SAMPLER_2D_ARRAY, gl.SAMPLER_2D_ARRAY_SHADOW, gl.SAMPLER_CUBE_SHADOW, gl.INT_SAMPLER_2D, gl.INT_SAMPLER_3D, gl.INT_SAMPLER_CUBE, gl.INT_SAMPLER_2D_ARRAY, gl.UNSIGNED_INT_SAMPLER_2D, gl.UNSIGNED_INT_SAMPLER_3D, gl.UNSIGNED_INT_SAMPLER_CUBE, gl.UNSIGNED_INT_SAMPLER_2D_ARRAY]);
  #|   const vertexNames = new Set((vertex.match(/sampler\w*\s+[A-Za-z_][A-Za-z0-9_]*/g) ?? []).map((entry) => entry.trim().split(/\s+/).pop()));
  #|   let count = 0;
  #|   for (let index = 0; index < gl.getProgramParameter(program, gl.ACTIVE_UNIFORMS); index++) {
  #|     const active = gl.getActiveUniform(program, index);
  #|     if (kinds.has(active.type) && !vertexNames.has(active.name.replace(/\[0\]$/, ""))) count += active.size;
  #|   }
  #|   return count;
  #| }

///|
extern "js" fn gl_get_uniform_location(
  gl : Gl,
  program : GlProgram,
  name : String,
) -> JsValue =
  #| (gl, program, name) => gl.getUniformLocation(program, name)

///|
extern "js" fn gl_create_vao(gl : Gl) -> GlVao =
  #| (gl) => gl.createVertexArray()

///|
extern "js" fn gl_bind_vao(gl : Gl, vao : JsValue) -> Unit =
  #| (gl, vao) => gl.bindVertexArray(vao)

///|
extern "js" fn gl_create_buffer(gl : Gl) -> GlBuffer =
  #| (gl) => gl.createBuffer()

///|
extern "js" fn gl_bind_buffer(
  gl : Gl,
  target : Int32,
  buffer : JsValue,
) -> Unit =
  #| (gl, target, buffer) => gl.bindBuffer(target, buffer)

///|
extern "js" fn gl_buffer_sub_data_float(
  gl : Gl,
  target : Int32,
  offset : Int32,
  data : JsFloat32Array,
) -> Unit =
  #| (gl, target, offset, data) => gl.bufferSubData(target, offset, data)

///|
extern "js" fn gl_buffer_data_float(
  gl : Gl,
  target : Int32,
  data : JsFloat32Array,
  usage : Int32,
) -> Unit =
  #| (gl, target, data, usage) => gl.bufferData(target, data, usage)

///|
extern "js" fn gl_buffer_data_u32(
  gl : Gl,
  target : Int32,
  data : JsUint32Array,
  usage : Int32,
) -> Unit =
  #| (gl, target, data, usage) => gl.bufferData(target, data, usage)

///|
extern "js" fn gl_enable_vertex_attrib_array(gl : Gl, index : Int32) -> Unit =
  #| (gl, index) => gl.enableVertexAttribArray(index)

///|
extern "js" fn gl_vertex_attrib_pointer(
  gl : Gl,
  index : Int32,
  size : Int32,
  value_type : Int32,
  normalized : Bool,
  stride : Int32,
  offset : Int32,
) -> Unit =
  #| (gl, index, size, valueType, normalized, stride, offset) => gl.vertexAttribPointer(index, size, valueType, normalized, stride, offset)

///|
extern "js" fn gl_create_texture(gl : Gl) -> GlTexture =
  #| (gl) => gl.createTexture()

///|
extern "js" fn gl_active_texture(gl : Gl, texture : Int32) -> Unit =
  #| (gl, texture) => gl.activeTexture(texture)

///|
extern "js" fn gl_bind_texture(
  gl : Gl,
  target : Int32,
  texture : JsValue,
) -> Unit =
  #| (gl, target, texture) => gl.bindTexture(target, texture)

///|
extern "js" fn f32_words_view(array : JsFloat32Array) -> JsUint32Array =
  #| (array) => new Uint32Array(array.buffer, array.byteOffset, array.length)

///|
// a word of a packed array as an unsigned 32-bit number
extern "js" fn f32_set_array(target : JsFloat32Array, source : JsValue) -> Unit =
  #| (target, source) => target.set(source)

///|
extern "js" fn js_u32_at(value : JsValue, index : Int32) -> UInt32 =
  #| (value, index) => value[index] >>> 0

///|
extern "js" fn gl_tex_image_2d_depth(
  gl : Gl,
  target : Int32,
  level : Int32,
  internal_format : Int32,
  width : Int32,
  height : Int32,
  border : Int32,
  format : Int32,
  pixel_type : Int32,
) -> Unit =
  #| (gl, target, level, internalFormat, width, height, border, format, pixelType) => gl.texImage2D(target, level, internalFormat, width, height, border, format, pixelType, null)

///|
extern "js" fn gl_tex_image_2d_rgba(
  gl : Gl,
  target : Int32,
  level : Int32,
  internal_format : Int32,
  width : Int32,
  height : Int32,
  border : Int32,
  format : Int32,
  pixel_type : Int32,
  pixels : JsUint8Array,
) -> Unit =
  #| (gl, target, level, internalFormat, width, height, border, format, pixelType, pixels) => gl.texImage2D(target, level, internalFormat, width, height, border, format, pixelType, pixels)

///|
extern "js" fn gl_tex_image_3d(
  gl : Gl,
  target : Int32,
  level : Int32,
  internal_format : Int32,
  width : Int32,
  height : Int32,
  depth : Int32,
  border : Int32,
  format : Int32,
  pixel_type : Int32,
  pixels : JsUint8Array,
) -> Unit =
  #| (gl, target, level, internalFormat, width, height, depth, border, format, pixelType, pixels) => gl.texImage3D(target, level, internalFormat, width, height, depth, border, format, pixelType, pixels)

///|
extern "js" fn gl_tex_sub_image_3d(
  gl : Gl,
  target : Int32,
  level : Int32,
  x : Int32,
  y : Int32,
  z : Int32,
  width : Int32,
  height : Int32,
  depth : Int32,
  format : Int32,
  pixel_type : Int32,
  pixels : JsUint8Array,
) -> Unit =
  #| (gl, target, level, x, y, z, width, height, depth, format, pixelType, pixels) => gl.texSubImage3D(target, level, x, y, z, width, height, depth, format, pixelType, pixels)

///|
extern "js" fn gl_pixel_storei(
  gl : Gl,
  parameter : Int32,
  value : Int32,
) -> Unit =
  #| (gl, parameter, value) => gl.pixelStorei(parameter, value)

///|
extern "js" fn gl_read_pixel_sync(gl : Gl, target : GlFramebuffer) -> Unit =
  #| (gl, target) => {
  #|   gl.bindFramebuffer(gl.READ_FRAMEBUFFER, target);
  #|   gl.readPixels(0, 0, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, new Uint8Array(4));
  #|   gl.bindFramebuffer(gl.READ_FRAMEBUFFER, null);
  #| }

///|
extern "js" fn gl_tex_image_2d_null(
  gl : Gl,
  target : Int32,
  level : Int32,
  internal_format : Int32,
  width : Int32,
  height : Int32,
  border : Int32,
  format : Int32,
  pixel_type : Int32,
) -> Unit =
  #| (gl, target, level, internalFormat, width, height, border, format, pixelType) => gl.texImage2D(target, level, internalFormat, width, height, border, format, pixelType, null)

///|
extern "js" fn gl_colour_buffer_float(gl : Gl) -> Bool =
  #| (gl) => Boolean(gl.getExtension("EXT_color_buffer_float") || gl.getExtension("EXT_color_buffer_half_float"))

///|
// whether the single-channel float targets render too: the half-float extension makes
// RGBA16F alone renderable, the float one every float format
extern "js" fn gl_single_float_targets(gl : Gl) -> Bool =
  #| (gl) => Boolean(gl.getExtension("EXT_color_buffer_float"))

///|
extern "js" fn gl_tex_image_2d_float_null(
  gl : Gl,
  target : Int32,
  level : Int32,
  internal_format : Int32,
  width : Int32,
  height : Int32,
  border : Int32,
  format : Int32,
  pixel_type : Int32,
) -> Unit =
  #| (gl, target, level, internalFormat, width, height, border, format, pixelType) => gl.texImage2D(target, level, internalFormat, width, height, border, format, pixelType, null)

///|
extern "js" fn gl_tex_sub_image_2d_float(
  gl : Gl,
  target : Int32,
  level : Int32,
  x : Int32,
  y : Int32,
  width : Int32,
  height : Int32,
  format : Int32,
  pixel_type : Int32,
  pixels : JsFloat32Array,
) -> Unit =
  #| (gl, target, level, x, y, width, height, format, pixelType, pixels) => gl.texSubImage2D(target, level, x, y, width, height, format, pixelType, pixels)

///|
extern "js" fn gl_tex_parameteri(
  gl : Gl,
  target : Int32,
  parameter : Int32,
  value : Int32,
) -> Unit =
  #| (gl, target, parameter, value) => gl.texParameteri(target, parameter, value)

///|
extern "js" fn gl_blit_framebuffer(
  gl : Gl,
  src_x0 : Int32,
  src_y0 : Int32,
  src_x1 : Int32,
  src_y1 : Int32,
  dst_x0 : Int32,
  dst_y0 : Int32,
  dst_x1 : Int32,
  dst_y1 : Int32,
  mask : Int32,
  filter : Int32,
) -> Unit =
  #| (gl, sx0, sy0, sx1, sy1, dx0, dy0, dx1, dy1, mask, filter) => gl.blitFramebuffer(sx0, sy0, sx1, sy1, dx0, dy0, dx1, dy1, mask, filter)

///|
extern "js" fn gl_create_framebuffer(gl : Gl) -> GlFramebuffer =
  #| (gl) => gl.createFramebuffer()

///|
extern "js" fn gl_bind_framebuffer(
  gl : Gl,
  target : Int32,
  framebuffer : JsValue,
) -> Unit =
  #| (gl, target, framebuffer) => gl.bindFramebuffer(target, framebuffer)

///|
extern "js" fn gl_framebuffer_texture_2d(
  gl : Gl,
  target : Int32,
  attachment : Int32,
  textarget : Int32,
  texture : JsValue,
  level : Int32,
) -> Unit =
  #| (gl, target, attachment, textarget, texture, level) => gl.framebufferTexture2D(target, attachment, textarget, texture, level)

///|
extern "js" fn gl_tex_image_3d_depth(
  gl : Gl,
  target : Int32,
  level : Int32,
  internal_format : Int32,
  width : Int32,
  height : Int32,
  depth : Int32,
  border : Int32,
  format : Int32,
  pixel_type : Int32,
) -> Unit =
  #| (gl, target, level, internalFormat, width, height, depth, border, format, pixelType) => gl.texImage3D(target, level, internalFormat, width, height, depth, border, format, pixelType, null)

///|
extern "js" fn gl_framebuffer_texture_layer(
  gl : Gl,
  target : Int32,
  attachment : Int32,
  texture : JsValue,
  level : Int32,
  layer : Int32,
) -> Unit =
  #| (gl, target, attachment, texture, level, layer) => gl.framebufferTextureLayer(target, attachment, texture, level, layer)

///|
extern "js" fn gl_anisotropy_extension(gl : Gl) -> JsValue =
  #| (gl) => gl.getExtension("EXT_texture_filter_anisotropic")

///|
extern "js" fn gl_max_anisotropy(gl : Gl, extension : JsValue) -> Int32 =
  #| (gl, extension) => gl.getParameter(extension.MAX_TEXTURE_MAX_ANISOTROPY_EXT)

///|
extern "js" fn gl_tex_max_anisotropy(
  gl : Gl,
  target : Int32,
  extension : JsValue,
  level : Int32,
) -> Unit =
  #| (gl, target, extension, level) => gl.texParameterf(target, extension.TEXTURE_MAX_ANISOTROPY_EXT, level)

///|
extern "js" fn gl_draw_buffers(gl : Gl, buffers : JsArray) -> Unit =
  #| (gl, buffers) => gl.drawBuffers(buffers)

///|
extern "js" fn gl_read_buffer(gl : Gl, mode : Int32) -> Unit =
  #| (gl, mode) => gl.readBuffer(mode)

///|
extern "js" fn gl_check_framebuffer_status(gl : Gl, target : Int32) -> Int32 =
  #| (gl, target) => gl.checkFramebufferStatus(target)

///|
extern "js" fn gl_create_renderbuffer(gl : Gl) -> JsValue =
  #| (gl) => gl.createRenderbuffer()

///|
extern "js" fn gl_bind_renderbuffer(
  gl : Gl,
  target : Int32,
  renderbuffer : JsValue,
) -> Unit =
  #| (gl, target, renderbuffer) => gl.bindRenderbuffer(target, renderbuffer)

///|
extern "js" fn gl_renderbuffer_storage_multisample(
  gl : Gl,
  target : Int32,
  samples : Int32,
  internal_format : Int32,
  width : Int32,
  height : Int32,
) -> Unit =
  #| (gl, target, samples, internalFormat, width, height) => gl.renderbufferStorageMultisample(target, samples, internalFormat, width, height)

///|
extern "js" fn gl_framebuffer_renderbuffer(
  gl : Gl,
  target : Int32,
  attachment : Int32,
  renderbuffer_target : Int32,
  renderbuffer : JsValue,
) -> Unit =
  #| (gl, target, attachment, renderbufferTarget, renderbuffer) => gl.framebufferRenderbuffer(target, attachment, renderbufferTarget, renderbuffer)

///|
extern "js" fn gl_draw_arrays(
  gl : Gl,
  mode : Int32,
  first : Int32,
  count : Int32,
) -> Unit =
  #| (gl, mode, first, count) => gl.drawArrays(mode, first, count)

///|
extern "js" fn gl_get_extension(gl : Gl, name : String) -> JsValue =
  #| (gl, name) => gl.getExtension(name)

///|
extern "js" fn gl_get_parameter(gl : Gl, parameter : Int32) -> JsValue =
  #| (gl, parameter) => gl.getParameter(parameter)

///|
extern "js" fn gl_enable(gl : Gl, capability : Int32) -> Unit =
  #| (gl, capability) => gl.enable(capability)

///|
extern "js" fn gl_disable(gl : Gl, capability : Int32) -> Unit =
  #| (gl, capability) => gl.disable(capability)

///|
extern "js" fn gl_cull_face(gl : Gl, mode : Int32) -> Unit =
  #| (gl, mode) => gl.cullFace(mode)

///|
extern "js" fn gl_depth_func(gl : Gl, comparator : Int32) -> Unit =
  #| (gl, comparator) => gl.depthFunc(comparator)

///|
extern "js" fn gl_clear_depth(gl : Gl, depth : Float) -> Unit =
  #| (gl, depth) => gl.clearDepth(depth)

///|
extern "js" fn gl_clear_color(
  gl : Gl,
  red : Float,
  green : Float,
  blue : Float,
  alpha : Float,
) -> Unit =
  #| (gl, red, green, blue, alpha) => gl.clearColor(red, green, blue, alpha)

///|
extern "js" fn gl_viewport(
  gl : Gl,
  x : Int32,
  y : Int32,
  width : Int32,
  height : Int32,
) -> Unit =
  #| (gl, x, y, width, height) => gl.viewport(x, y, width, height)

///|
extern "js" fn gl_scissor(
  gl : Gl,
  x : Int32,
  y : Int32,
  width : Int32,
  height : Int32,
) -> Unit =
  #| (gl, x, y, width, height) => gl.scissor(x, y, width, height)

///|
extern "js" fn gl_clear(gl : Gl, mask : Int32) -> Unit =
  #| (gl, mask) => gl.clear(mask)

///|
extern "js" fn gl_use_program(gl : Gl, program : GlProgram) -> Unit =
  #| (gl, program) => gl.useProgram(program)

///|
extern "js" fn gl_uniform_matrix4fv(
  gl : Gl,
  location : JsValue,
  transpose : Bool,
  value : JsFloat32Array,
) -> Unit =
  #| (gl, location, transpose, value) => gl.uniformMatrix4fv(location, transpose, value)

///|
extern "js" fn gl_uniform3fv(
  gl : Gl,
  location : JsValue,
  value : JsValue,
) -> Unit =
  #| (gl, location, value) => gl.uniform3fv(location, value)

///|
extern "js" fn gl_uniform4f(
  gl : Gl,
  location : JsValue,
  x : Float,
  y : Float,
  z : Float,
  w : Float,
) -> Unit =
  #| (gl, location, x, y, z, w) => gl.uniform4f(location, x, y, z, w)

///|
extern "js" fn gl_uniform2f(
  gl : Gl,
  location : JsValue,
  x : Float,
  y : Float,
) -> Unit =
  #| (gl, location, x, y) => gl.uniform2f(location, x, y)

///|
extern "js" fn gl_uniform1f(gl : Gl, location : JsValue, value : Float) -> Unit =
  #| (gl, location, value) => gl.uniform1f(location, value)

///|
extern "js" fn gl_uniform1i(gl : Gl, location : JsValue, value : Int32) -> Unit =
  #| (gl, location, value) => gl.uniform1i(location, value)

///|
extern "js" fn gl_depth_mask(gl : Gl, flag : Bool) -> Unit =
  #| (gl, flag) => gl.depthMask(flag)

///|
extern "js" fn gl_blend_func(
  gl : Gl,
  source : Int32,
  destination : Int32,
) -> Unit =
  #| (gl, source, destination) => gl.blendFunc(source, destination)

///|
extern "js" fn gl_polygon_offset(
  gl : Gl,
  factor : Float,
  units : Float,
) -> Unit =
  #| (gl, factor, units) => gl.polygonOffset(factor, units)

///|
extern "js" fn gl_vertex_attrib_divisor(
  gl : Gl,
  index : Int32,
  divisor : Int32,
) -> Unit =
  #| (gl, index, divisor) => gl.vertexAttribDivisor(index, divisor)

///|
extern "js" fn gl_draw_elements_instanced(
  gl : Gl,
  mode : Int32,
  count : Int32,
  element_type : Int32,
  offset : Int32,
  instance_count : Int32,
) -> Unit =
  #| (gl, mode, count, elementType, offset, instanceCount) => gl.drawElementsInstanced(mode, count, elementType, offset, instanceCount)

///|
extern "js" fn gl_draw_arrays_instanced(
  gl : Gl,
  mode : Int32,
  first : Int32,
  count : Int32,
  instance_count : Int32,
) -> Unit =
  #| (gl, mode, first, count, instanceCount) => gl.drawArraysInstanced(mode, first, count, instanceCount)

///|
extern "js" fn gl_delete_vertex_array(gl : Gl, vao : GlVao) -> Unit =
  #| (gl, vao) => gl.deleteVertexArray(vao)

///|
extern "js" fn gl_delete_buffer(gl : Gl, buffer : GlBuffer) -> Unit =
  #| (gl, buffer) => gl.deleteBuffer(buffer)

///|
extern "js" fn gl_delete_texture(gl : Gl, texture : GlTexture) -> Unit =
  #| (gl, texture) => gl.deleteTexture(texture)

///|
extern "js" fn gl_delete_framebuffer(
  gl : Gl,
  framebuffer : GlFramebuffer,
) -> Unit =
  #| (gl, framebuffer) => gl.deleteFramebuffer(framebuffer)

///|
extern "js" fn gl_read_pixel(gl : Gl, out : JsUint8Array) -> Unit =
  #| (gl, out) => gl.readPixels(0, 0, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, out)

///|
extern "js" fn gl_get_error(gl : Gl) -> Int32 =
  #| (gl) => gl.getError()

///|
extern "js" fn gl_fence(gl : Gl) -> JsValue =
  #| (gl) => gl.fenceSync(gl.SYNC_GPU_COMMANDS_COMPLETE, 0)

///|
extern "js" fn gl_fence_pending(gl : Gl, fence : JsValue) -> Bool =
  #| (gl, fence) => gl.clientWaitSync(fence, 0, 0) === gl.TIMEOUT_EXPIRED

///|
extern "js" fn gl_delete_fence(gl : Gl, fence : JsValue) -> Unit =
  #| (gl, fence) => gl.deleteSync(fence)

///|
priv struct GpuMesh {
  vao : GlVao
  vertex_buffer : GlBuffer
  index_buffer : GlBuffer
  vertex_count : Int32
  index_count : Int32
  index_source : JsValue
  mut digest : String
  mut coloured : Bool
  is_lines : Bool
  half : (Float, Float, Float)
}

///|
priv struct GlInstance {
  vao : GlVao
  buffer : GlBuffer
  count : Int32
  mut snapshot : String
  // the plan the snapshot was last taken for: the passes of one frame ask the same
  mut plan : JsValue
}

///|
priv struct GlVolumeVariant {
  flags : Int32
  program : GlProgram
  uniforms : JsObject
}

///|
priv struct GlRenderer {
  canvas : JsObject
  gl : Gl
  // the main program of the frame and its uniform locations; every combination of
  // the defines the frames have asked for, the lean one first
  mut program : GlProgram
  main_variants : Map[Int32, MainVariant]
  // the optional maps the frame asks the main program for, fitted to the device
  mut frame_optional : Int32
  mut unit_drop_text : String
  mut line_program : GlProgram?
  mut line_uniforms : JsObject?
  mut outline_program : GlProgram?
  mut outline_uniforms : JsObject?
  mut outline_mask_program : GlProgram?
  mut outline_mask_uniforms : JsObject?
  mut frame_linear : Bool
  mut in_probe : Bool
  shadow_program : GlProgram
  mut uniforms : JsObject
  shadow_uniforms : JsObject
  scene_table_program : GlProgram
  scene_table_uniforms : JsObject
  mut scene_table_texture : GlTexture?
  mut scene_table_framebuffer : GlFramebuffer?
  // the probe the table on hand was made from
  mut scene_table_key : String
  palette_texture : GlTexture
  palette_data : JsFloat32Array
  gpu_meshes : Array[GpuMesh]
  particle_orb_mesh : GpuMesh
  custom_meshes : FixedArray[GpuMesh?]
  custom_textures : FixedArray[GlTexture?]
  custom_texture_digests : FixedArray[String]
  white_texture : GlTexture
  // a texel of nothing, alpha zero: what the scene table's unit holds while no table is made
  blank_texture : GlTexture
  flat_normal_texture : GlTexture
  shadow_texture : GlTexture
  shadow_framebuffer : GlFramebuffer
  shadow_size : Int32
  lamp_shadow_texture : GlTexture
  lamp_shadow_framebuffer : GlFramebuffer
  lamp_matrices : JsFloat32Array
  mut ao_bound : Bool
  mut quality_ssr : Float
  mut quality_ao : Float
  mut quality_bloom : Float
  mut quality_soft : Float
  mut quality_parallax : Float
  mut quality_refraction : Float
  mut quality_indirect : Float
  mut quality_aa : Float
  mut quality_denoise : Float
  mut post_aa_program : GlProgram?
  mut post_aa_uniforms : JsObject?
  mut aa_texture : GlTexture?
  mut aa_framebuffer : GlFramebuffer?
  mut aa_width : Int32
  mut aa_height : Int32
  // the declared history (temporal.mbt has its rules): the frame rebuilt from the
  // shaded one, the frame before it, and the camera that frame was drawn with
  temporal : TemporalState
  mut temporal_program : GlProgram?
  mut temporal_uniforms : JsObject?
  mut temporal_texture : GlTexture?
  mut temporal_framebuffer : GlFramebuffer?
  mut temporal_history : GlTexture?
  mut temporal_history_framebuffer : GlFramebuffer?
  mut temporal_width : Int32
  mut temporal_height : Int32
  temporal_previous : FixedArray[Float]
  // the occlusion without its halo, in place of its own pass, blur and linear
  // upsampling: three programs made when the lever is first on, and the full
  // resolution target the main pass reads from then
  mut quality_ao_bilateral : Float
  mut ao_bilateral : GlAoBilateral?
  mut ao_full_texture : GlTexture?
  mut ao_full_framebuffer : GlFramebuffer?
  mut ao_full_width : Int32
  mut ao_full_height : Int32
  mut volume_resolution : Float
  mut volume_steps : Int32
  volume_upsample_program : GlProgram
  volume_upsample_uniforms : JsObject
  mut volume_half_texture : GlTexture?
  mut volume_half_framebuffer : GlFramebuffer?
  mut volume_half_width : Int32
  mut volume_half_height : Int32
  // the half resolution volume filtered before it is composited: the program,
  // made with the renderer, and a second target its two passes alternate with
  mut quality_volume_denoise : Float
  volume_denoise_program : GlProgram
  volume_denoise_uniforms : JsObject
  mut volume_filter_texture : GlTexture?
  mut volume_filter_framebuffer : GlFramebuffer?
  mut field_shadow_texture : GlTexture?
  mut field_shadow_framebuffer : GlFramebuffer?
  // the scene probe: the opaque scene from the structure's centre in six
  // directions, in one atlas, for the space-time structure to read by direction
  mut probe_texture : GlTexture?
  mut probe_framebuffer : GlFramebuffer?
  mut probe_face : Int32
  mut probe_key : String
  // the round the faces are drawn on
  probe_schedule : ProbeSchedule
  ssr_param_program : GlProgram
  ssr_param_uniforms : JsObject
  ssr_trace_program : GlProgram
  ssr_trace_uniforms : JsObject
  ssr_replace_program : GlProgram
  ssr_replace_uniforms : JsObject
  mut ssr_material_texture : GlTexture?
  mut ssr_frame_texture : GlTexture?
  mut ssr_shading_texture : GlTexture?
  mut ssr_extra_texture : GlTexture?
  mut ssr_opaque_depth_texture : GlTexture?
  mut ssr_param_framebuffer : GlFramebuffer?
  mut ssr_trace_texture : GlTexture?
  mut ssr_trace_meta_texture : GlTexture?
  mut ssr_trace_framebuffer : GlFramebuffer?
  mut ssr_width : Int32
  mut ssr_height : Int32
  // the reflection's spatial filter: its programs, made when the lever is
  // first on, the roughness of every trace texel, and the two half resolution
  // targets its iterations alternate between
  mut ssr_denoise_program : GlProgram?
  mut ssr_denoise_uniforms : JsObject?
  mut ssr_denoise_roughness_program : GlProgram?
  mut ssr_denoise_roughness_uniforms : JsObject?
  mut ssr_denoise_roughness_texture : GlTexture?
  mut ssr_denoise_roughness_framebuffer : GlFramebuffer?
  mut ssr_denoise_texture : GlTexture?
  mut ssr_denoise_temporary : GlTexture?
  mut ssr_denoise_framebuffer : GlFramebuffer?
  mut ssr_denoise_temporary_framebuffer : GlFramebuffer?
  mut ssr_denoise_width : Int32
  mut ssr_denoise_height : Int32
  anisotropy_extension : JsValue
  anisotropy_max : Int32
  mut anisotropy : Int32
  mut jitter_x : Float
  mut jitter_y : Float
  mut lens_x : Float
  mut lens_y : Float
  mut lens_focus : Float
  mut still : Bool
  mut still_weight : Float
  mut present_only : Bool
  accum_program : GlProgram
  accum_uniforms : JsObject
  mut accum_texture : GlTexture?
  mut accum_framebuffer : GlFramebuffer?
  mut accum_width : Int32
  mut accum_height : Int32
  still_probe : JsUint8Array
  features : JsObject
  mut scene_texture : GlTexture?
  mut scene_framebuffer : GlFramebuffer?
  mut scene_width : Int32
  mut scene_height : Int32
  present_program : GlProgram
  present_uniforms : JsObject
  present_lens_program : GlProgram
  present_lens_uniforms : JsObject
  dof_program : GlProgram
  dof_uniforms : JsObject
  lens_depth_program : GlProgram
  lens_depth_uniforms : JsObject
  ao_program : GlProgram
  ao_uniforms : JsObject
  ao_blur_program : GlProgram
  ao_blur_uniforms : JsObject
  bloom_program : GlProgram
  bloom_uniforms : JsObject
  bloom_blur_program : GlProgram
  bloom_blur_uniforms : JsObject
  bloom_downsample_program : GlProgram
  bloom_downsample_uniforms : JsObject
  luma_down_program : GlProgram
  luma_down_uniforms : JsObject
  luma_avg_program : GlProgram
  luma_avg_uniforms : JsObject
  mut luma_down_texture : GlTexture?
  mut luma_down_framebuffer : GlFramebuffer?
  mut luma_avg_texture : GlTexture?
  mut luma_avg_framebuffer : GlFramebuffer?
  present_vao : GlVao
  mut msaa_framebuffer : JsValue
  mut msaa_color_renderbuffer : JsValue
  mut msaa_depth_renderbuffer : JsValue
  mut depth_texture : GlTexture?
  mut depth_framebuffer : GlFramebuffer?
  mut overlay_texture : GlTexture?
  mut overlay_depth_texture : GlTexture?
  mut ssr_depth_texture : GlTexture?
  mut ssr_depth_framebuffer : GlFramebuffer?
  mut back_depth_texture : GlTexture?
  mut back_depth_framebuffer : GlFramebuffer?
  mut outline_mask_texture : GlTexture?
  mut outline_mask_framebuffer : GlFramebuffer?
  mut outline_mask_width : Int32
  mut outline_mask_height : Int32
  mut back_depth_width : Int32
  mut back_depth_height : Int32
  mut overlay_framebuffer : GlFramebuffer?
  mut overlay_width : Int32
  mut overlay_height : Int32
  mut ao_texture : GlTexture?
  mut ao_framebuffer : GlFramebuffer?
  mut ao_blur_texture : GlTexture?
  mut ao_blur_framebuffer : GlFramebuffer?
  mut ao_width : Int32
  mut ao_height : Int32
  mut bloom_texture : GlTexture?
  mut bloom_framebuffer : GlFramebuffer?
  mut bloom_blur_texture : GlTexture?
  mut bloom_blur_framebuffer : GlFramebuffer?
  mut bloom_width : Int32
  mut bloom_height : Int32
  mut lens_texture : GlTexture?
  mut lens_framebuffer : GlFramebuffer?
  mut lens_width : Int32
  mut lens_height : Int32
  mut lens_depth_texture : GlTexture?
  mut lens_depth_framebuffer : GlFramebuffer?
  mut lens_depth_width : Int32
  mut lens_depth_height : Int32
  mut bloom_level1_texture : GlTexture?
  mut bloom_level1_framebuffer : GlFramebuffer?
  mut bloom_level1_blur_texture : GlTexture?
  mut bloom_level1_blur_framebuffer : GlFramebuffer?
  mut bloom_level1_width : Int32
  mut bloom_level1_height : Int32
  mut bloom_level2_texture : GlTexture?
  mut bloom_level2_framebuffer : GlFramebuffer?
  mut bloom_level2_blur_texture : GlTexture?
  mut bloom_level2_blur_framebuffer : GlFramebuffer?
  mut bloom_level2_width : Int32
  mut bloom_level2_height : Int32
  volume_program : GlProgram
  volume_uniforms : JsObject
  volume_variants : Array[GlVolumeVariant]
  sky_bg_program : GlProgram
  sky_bg_uniforms : JsObject
  space_time_program : GlProgram
  space_time_uniforms : JsObject
  frame_keys : Array[String]
  frame_textures : Array[GlTexture]
  frame_shapes : Array[Int32]
  hdr : Bool
  single_float : Bool
  linear_clear : Array[Float]
  profile_target : GlFramebuffer
  mut profile : Bool
  frame_fences : Array[JsValue]
  profile_marks : Array[String]
  profile_times : Array[Float]
  installation_cache : InstallationCache
  instance_entries : JsObject
  instance_order : Array[String]
}

///|
// the volume program's uniforms; a specialised one has those of its switches:
// 1 the normal shading, 2 the geometry shadow a field receives, 4 the map of
// what a field keeps of the key light on its way to the scene
fn volume_uniform_names(flags : Int32) -> Array[String] {
  let names : Array[String] = [
    "uDensity", "uColour", "uSceneDepth", "uCameraPosition", "uCameraTarget", "uViewport",
    "uFocal", "uCentre", "uHalfExtent", "uMaxDensity", "uExtinction", "uEmission",
    "uAmbientColor", "uAmbientIntensity", "uLightColor", "uExposure", "uLinear",
    "uLightPosition", "uAnisotropy", "uLightSteps", "uEdgeFade", "uNoise", "uNoiseA",
    "uNoiseB", "uNoiseC", "uNoiseD", "uHaze", "uVolumeConfig",
  ]
  if (flags & 1) != 0 {
    names.push("uNormal")
  }
  if (flags & 2) != 0 {
    names.push("uLightVP")
    names.push("uShadowMap")
    names.push("uVolumeShadow")
  }
  if (flags & 4) != 0 {
    names.push("uInvLightVP")
    names.push("uCastShadow")
  }
  names
}

///|
// the volume fragment shader, specialised by its switches: the defines go
// after the version line, which has to stay first
fn volume_fragment_source(flags : Int32) -> String {
  if flags == 0 {
    return VOLUME_FRAGMENT_SOURCE
  }
  let version = "#version 300 es\n"
  let mut defines = ""
  if (flags & 1) != 0 {
    defines = defines + "#define VOLUME_NORMALS\n"
  }
  if (flags & 2) != 0 {
    defines = defines + "#define VOLUME_GEOMETRY_SHADOW\n"
  }
  if (flags & 4) != 0 {
    defines = defines + "#define VOLUME_FIELD_SHADOW\n"
  }
  version + defines + VOLUME_FRAGMENT_SOURCE[version.length():].to_owned()
}

///|
// the main program's optional maps, one define each. A frame whose scene has none of a
// feature compiles without the map it reads, so a program holds no more texture units
// than the frame uses: every device guarantees sixteen in the fragment stage, and a
// program over them fails to link where a driver keeps to the guarantee, although one
// with room to spare, like Mesa's thirty-two, links it
const MAIN_HEIGHT : Int32 = 32

///|
const MAIN_AO_MAP : Int32 = 64

///|
const MAIN_SCREEN_OCCLUSION : Int32 = 128

///|
const MAIN_FIELD_SHADOW : Int32 = 256

///|
const MAIN_SKY_TABLE : Int32 = 512

///|
const MAIN_LAMP_SHADOWS : Int32 = 1024

///|
const MAIN_LIGHT_RAMP : Int32 = 2048

///|
const MAIN_SCREEN_SCENE : Int32 = 4096

///|
// the fragment texture units a main program reads: the five maps of a draw and the key
// light's shadow, then one per optional map, the scene's colour and depth for the
// reflection and the refraction, the far depth and the indirect table
fn main_units(key : Int32) -> Int32 {
  let refractive = (key & 1) != 0
  let mut count = 6
  if refractive {
    count = count + 3
  }
  if (key & 2) != 0 {
    count = count + 1
  }
  if (key & MAIN_SCREEN_SCENE) != 0 && !refractive {
    count = count + 2
  }
  for
    bit in [
      MAIN_HEIGHT,
      MAIN_AO_MAP,
      MAIN_SCREEN_OCCLUSION,
      MAIN_FIELD_SHADOW,
      MAIN_SKY_TABLE,
      MAIN_LAMP_SHADOWS,
      MAIN_LIGHT_RAMP,
    ] {
    if (key & bit) != 0 {
      count = count + 1
    }
  }
  count
}

///|
// what a frame gives up when its main program asks for more fragment texture units than
// every device guarantees, the least of the shading first; what a transmissive surface
// and the scene's indirect light are made of is not on the list
fn main_drops() -> Array[(Int32, String)] {
  [
    (MAIN_LIGHT_RAMP, "lightRamp"),
    (MAIN_FIELD_SHADOW, "fieldShadow"),
    (MAIN_AO_MAP, "aoMap"),
    (MAIN_SKY_TABLE, "skyTable"),
    (MAIN_SCREEN_OCCLUSION, "occlusion"),
    (MAIN_HEIGHT, "heightMap"),
    (MAIN_LAMP_SHADOWS, "lampShadows"),
    (MAIN_SCREEN_SCENE, "screenScene"),
  ]
}

///|
// the frame's optional maps fitted to the guaranteed units, for the opaque program and
// the refractive one alike; what was given up is declared with the features
fn fit_main_units(
  renderer : GlRenderer,
  refractive : Bool,
  indirect : Bool,
  optional : Int32,
) -> Int32 {
  let indirect_bit = if indirect { 2 } else { 0 }
  let mut kept = optional
  let dropped : Array[String] = []
  for entry in main_drops() {
    let (bit, name) = entry
    let opaque_units = main_units(indirect_bit | kept)
    let refractive_units = if refractive {
      main_units(1 | indirect_bit | kept)
    } else {
      opaque_units
    }
    if opaque_units <= PORTABLE_TEXTURE_UNITS &&
      refractive_units <= PORTABLE_TEXTURE_UNITS {
      break
    }
    if (kept & bit) != 0 {
      kept = kept - bit
      dropped.push(name)
    }
  }
  let text = dropped.join(",")
  if text != renderer.unit_drop_text {
    renderer.unit_drop_text = text
    let names : Array[JsValue] = []
    for name in dropped {
      names.push(to_js(name))
    }
    js_set(renderer.features, "textureUnitDrops", to_js(js_array_from(names)))
  }
  kept
}

///|
// the main fragment shader by the defines of its key: refraction's two branches, the
// scene's indirect light, grazing-angle shell attenuation, specular antialiasing and
// the cutout's discard, each behind its own, then the frame's optional maps; all go
// after the version line. The search's functions come with refraction's, and the height
// map's with its map. The lean program has none and is what the frame had before the
// levers existed
fn variant_fragment_source(key : Int32) -> String {
  let version = "#version 300 es\n"
  let mut defines = ""
  if (key & 1) != 0 {
    defines = defines + "#define REFRACTION\n"
  }
  if (key & 2) != 0 {
    defines = defines + "#define SCENE_INDIRECT\n"
  }
  if (key & 4) != 0 {
    defines = defines + "#define SHELL\n"
  }
  if (key & 8) != 0 {
    defines = defines + "#define SPECULAR_AA\n"
  }
  if (key & 16) != 0 {
    defines = defines + "#define CUTOUT\n"
  }
  if (key & MAIN_HEIGHT) != 0 {
    defines = defines + "#define HEIGHT_MAP\n"
  }
  if (key & MAIN_AO_MAP) != 0 {
    defines = defines + "#define AO_MAP\n"
  }
  if (key & MAIN_SCREEN_OCCLUSION) != 0 {
    defines = defines + "#define SCREEN_OCCLUSION\n"
  }
  if (key & MAIN_FIELD_SHADOW) != 0 {
    defines = defines + "#define FIELD_SHADOW\n"
  }
  if (key & MAIN_SKY_TABLE) != 0 {
    defines = defines + "#define SKY_TABLE\n"
  }
  if (key & MAIN_LAMP_SHADOWS) != 0 {
    defines = defines + "#define LAMP_SHADOWS\n"
  }
  if (key & MAIN_LIGHT_RAMP) != 0 {
    defines = defines + "#define LIGHT_RAMP\n"
  }
  // the scene on screen feeds the reflection and the refraction alike: a refractive
  // program always reads it
  if (key & 1) != 0 || (key & MAIN_SCREEN_SCENE) != 0 {
    defines = defines + "#define SCREEN_SCENE\n"
  }
  version +
  defines +
  FRAGMENT_HEAD[version.length():].to_owned() +
  (if (key & MAIN_HEIGHT) != 0 { HEIGHT_SEARCH_SOURCE } else { "" }) +
  FRAGMENT_SOURCE +
  (if (key & 1) != 0 { REFRACTION_SOURCE } else { "" }) +
  FRAGMENT_TAIL
}

///|
priv struct MainVariant {
  program : GlProgram
  uniforms : JsObject
}

///|
// the main program of the frame: one for every combination of the defines the frames
// have asked for, made the first time one asks. All are asked for their uniforms by the
// same names, a map the program went without has no location and the upload to it is
// dropped, and the frame's uploads go to whichever is current
fn select_main_program(
  renderer : GlRenderer,
  refractive : Bool,
  indirect : Bool,
  shell : Bool,
  specular_aa~ : Bool = false,
  cutout~ : Bool = false,
) -> Unit raise {
  let key = renderer.frame_optional +
    (if cutout { 16 } else { 0 }) +
    (if specular_aa { 8 } else { 0 }) +
    (if shell { 4 } else { 0 }) +
    (if indirect { 2 } else { 0 }) +
    (if refractive { 1 } else { 0 })
  if renderer.main_variants.get(key) is None {
    let gl = renderer.gl
    let program = create_program(
      gl,
      vertex_source(),
      variant_fragment_source(key),
    )
    let uniforms = uniform_map(gl, program, colour_uniform_names())
    gl_use_program(gl, program)
    gl_uniform1i(gl, js_get(to_js(uniforms), "uBones"), GL_UNIT_BONES)
    gl_uniform1i(gl, js_get(to_js(uniforms), "uLightRamp"), GL_UNIT_LIGHT_RAMP)
    renderer.main_variants[key] = MainVariant::{ program, uniforms, }
  }
  let variant = renderer.main_variants.get(key).unwrap()
  renderer.program = variant.program
  renderer.uniforms = variant.uniforms
}

///|
// the outline shell's program: the main vertex head and skin, then the screen
// space expansion; its fragment writes the flat colour with the same tone
// curve the main pass uses
fn ensure_outline_program(renderer : GlRenderer) -> (GlProgram, JsObject) raise {
  match (renderer.outline_program, renderer.outline_uniforms) {
    (Some(program), Some(uniforms)) => (program, uniforms)
    _ => {
      let gl = renderer.gl
      let program = create_program(
        gl,
        VERTEX_HEAD + SKIN_VERTEX_GLSL + OUTLINE_VERTEX_MAIN,
        OUTLINE_FRAGMENT_SOURCE,
      )
      let uniforms = uniform_map(gl, program, [
        "uBones", "uPattern", "uCameraPosition", "uCameraTarget", "uViewport", "uFocal",
        "uOutline", "uExposure", "uLinear", "uOutlineMask", "uOutlineMaskOn", "uOutlineViewport",
      ])
      gl_use_program(gl, program)
      gl_uniform1i(gl, js_get(to_js(uniforms), "uBones"), GL_UNIT_BONES)
      gl_uniform1i(gl, js_get(to_js(uniforms), "uOutlineMask"), 19)
      renderer.outline_program = Some(program)
      renderer.outline_uniforms = Some(uniforms)
      (program, uniforms)
    }
  }
}

///|
// the mask pass writes the object's own depth with the main vertex shader's
// projection, so the outline fragment's gl_FragCoord.z compares with it exactly
fn ensure_outline_mask_program(
  renderer : GlRenderer,
) -> (GlProgram, JsObject) raise {
  match (renderer.outline_mask_program, renderer.outline_mask_uniforms) {
    (Some(program), Some(uniforms)) => (program, uniforms)
    _ => {
      let gl = renderer.gl
      let program = create_program(
        gl,
        VERTEX_HEAD + SKIN_VERTEX_GLSL + VERTEX_MAIN,
        "#version 300 es\nprecision highp float;\nvoid main() {}\n",
      )
      let uniforms = uniform_map(gl, program, [
        "uBones", "uPattern", "uCameraPosition", "uCameraTarget", "uViewport", "uFocal",
        "uLightVP", "uJitter", "uLens", "uUvTransform",
      ])
      gl_use_program(gl, program)
      gl_uniform1i(gl, js_get(to_js(uniforms), "uBones"), GL_UNIT_BONES)
      renderer.outline_mask_program = Some(program)
      renderer.outline_mask_uniforms = Some(uniforms)
      (program, uniforms)
    }
  }
}

///|
fn ensure_post_aa_program(renderer : GlRenderer) -> (GlProgram, JsObject) raise {
  match (renderer.post_aa_program, renderer.post_aa_uniforms) {
    (Some(program), Some(uniforms)) => (program, uniforms)
    _ => {
      let gl = renderer.gl
      let program = create_program(
        gl,
        PRESENT_VERTEX_SOURCE,
        POST_AA_FRAGMENT_SOURCE,
      )
      let uniforms = uniform_map(gl, program, ["uSource", "uTexel"])
      renderer.post_aa_program = Some(program)
      renderer.post_aa_uniforms = Some(uniforms)
      (program, uniforms)
    }
  }
}

///|
priv struct GlAoBilateral {
  occlusion : GlProgram
  occlusion_uniforms : JsObject
  joint : GlProgram
  joint_uniforms : JsObject
  upsample : GlProgram
  upsample_uniforms : JsObject
}

///|
// one stage of the occlusion's three by its define, which goes after the
// version line, which has to stay first
fn ao_bilateral_fragment_source(stage : String) -> String {
  let version = "#version 300 es\n"
  version +
  "#define AO_STAGE_" +
  stage +
  "\n" +
  AO_BILATERAL_FRAGMENT_SOURCE[version.length():].to_owned()
}

///|
// one stage's program and uniforms: the depth on the unit the occlusion pass
// reads it from, the occlusion beside it
fn ao_bilateral_stage(
  gl : Gl,
  stage : String,
  names : Array[String],
) -> (GlProgram, JsObject) raise {
  let program = create_program(
    gl,
    PRESENT_VERTEX_SOURCE,
    ao_bilateral_fragment_source(stage),
  )
  let uniforms = uniform_map(gl, program, names)
  gl_use_program(gl, program)
  for (name, unit) in [("uDepth", 0), ("uAo", 1)] {
    gl_uniform1i(gl, js_get(to_js(uniforms), name), unit)
  }
  (program, uniforms)
}

///|
// the occlusion's three stages, made the first time the lever is on
fn ensure_ao_bilateral_programs(renderer : GlRenderer) -> GlAoBilateral raise {
  if renderer.ao_bilateral is Some(set) {
    return set
  }
  let gl = renderer.gl
  let (occlusion, occlusion_uniforms) = ao_bilateral_stage(gl, "OCCLUSION", [
    "uDepth", "uSize", "uAspect", "uFocal", "uRadius",
  ])
  let (joint, joint_uniforms) = ao_bilateral_stage(gl, "JOINT", [
    "uAo", "uDepth", "uSize", "uHalf", "uAspect", "uFocal",
  ])
  let (upsample, upsample_uniforms) = ao_bilateral_stage(gl, "UPSAMPLE", [
    "uAo", "uDepth", "uSize", "uHalf",
  ])
  let set = GlAoBilateral::{
    occlusion,
    occlusion_uniforms,
    joint,
    joint_uniforms,
    upsample,
    upsample_uniforms,
  }
  renderer.ao_bilateral = Some(set)
  set
}

///|
// the occlusion at full resolution, one texel of the frame each
fn ensure_ao_full_target(
  renderer : GlRenderer,
  width : Int32,
  height : Int32,
) -> Unit raise {
  if renderer.ao_full_framebuffer is Some(_) &&
    renderer.ao_full_width == width &&
    renderer.ao_full_height == height {
    return
  }
  let gl = renderer.gl
  if renderer.ao_full_texture is Some(texture) {
    gl_delete_texture(gl, texture)
  }
  if renderer.ao_full_framebuffer is Some(framebuffer) {
    gl_delete_framebuffer(gl, framebuffer)
  }
  let (texture, framebuffer) = create_color_target(gl, width, height, false)
  renderer.ao_full_texture = Some(texture)
  renderer.ao_full_framebuffer = Some(framebuffer)
  renderer.ao_full_width = width
  renderer.ao_full_height = height
}

///|
fn ensure_ssr_denoise_program(
  renderer : GlRenderer,
) -> (GlProgram, JsObject) raise {
  match (renderer.ssr_denoise_program, renderer.ssr_denoise_uniforms) {
    (Some(program), Some(uniforms)) => (program, uniforms)
    _ => {
      let gl = renderer.gl
      let program = create_program(
        gl,
        PRESENT_VERTEX_SOURCE,
        SSR_DENOISE_FRAGMENT_SOURCE,
      )
      let uniforms = uniform_map(gl, program, [
        "uTrace", "uMeta", "uRoughness", "uCameraPosition", "uCameraTarget", "uViewport",
        "uFocal", "uStep", "uLobe", "uRange",
      ])
      gl_use_program(gl, program)
      for (name, unit) in [("uTrace", 1), ("uMeta", 2), ("uRoughness", 3)] {
        gl_uniform1i(gl, js_get(to_js(uniforms), name), unit)
      }
      renderer.ssr_denoise_program = Some(program)
      renderer.ssr_denoise_uniforms = Some(uniforms)
      (program, uniforms)
    }
  }
}

///|
fn ensure_ssr_denoise_roughness_program(
  renderer : GlRenderer,
) -> (GlProgram, JsObject) raise {
  match
    (
      renderer.ssr_denoise_roughness_program,
      renderer.ssr_denoise_roughness_uniforms,
    ) {
    (Some(program), Some(uniforms)) => (program, uniforms)
    _ => {
      let gl = renderer.gl
      let program = create_program(
        gl,
        PRESENT_VERTEX_SOURCE,
        SSR_ROUGHNESS_FRAGMENT_SOURCE,
      )
      let uniforms = uniform_map(gl, program, ["uMaterial", "uFrame"])
      gl_use_program(gl, program)
      for (name, unit) in [("uMaterial", 3), ("uFrame", 4)] {
        gl_uniform1i(gl, js_get(to_js(uniforms), name), unit)
      }
      renderer.ssr_denoise_roughness_program = Some(program)
      renderer.ssr_denoise_roughness_uniforms = Some(uniforms)
      (program, uniforms)
    }
  }
}

///|
fn ensure_line_program(renderer : GlRenderer) -> (GlProgram, JsObject) raise {
  match (renderer.line_program, renderer.line_uniforms) {
    (Some(program), Some(uniforms)) => (program, uniforms)
    _ => {
      let gl = renderer.gl
      let program = create_program(gl, LINE_VERTEX_SOURCE, LINE_FRAGMENT_SOURCE)
      let uniforms = uniform_map(gl, program, [
        "uCameraPosition", "uCameraTarget", "uViewport", "uFocal", "uJitter", "uLens",
        "uLineWidth", "uBaseColor", "uEmissive", "uExposure", "uOpacity", "uOpacityMode",
        "uLinear", "uColoured", "uSrgb",
      ])
      renderer.line_program = Some(program)
      renderer.line_uniforms = Some(uniforms)
      (program, uniforms)
    }
  }
}

///|
// the scene's indirect light as a table: every cell one normal, the probe's radiance over
// the cosine lobe round it, by the table program into a texture of seventeen by thirty-two.
// The probe it reads is the one the frame's probe pass drew, from the unit the structure
// pass reads it on; the table goes to the unit the main program reads it from
fn ensure_scene_table(renderer : GlRenderer) -> Unit raise {
  if renderer.scene_table_framebuffer is Some(_) {
    return
  }
  let gl = renderer.gl
  gl_active_texture(gl, gl_const(gl, "TEXTURE15"))
  let texture = gl_create_texture(gl)
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
  gl_tex_image_2d_null(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    0,
    gl_const(gl, "RGBA16F"),
    17,
    32,
    0,
    gl_const(gl, "RGBA"),
    gl_const(gl, "HALF_FLOAT"),
  )
  for name in ["TEXTURE_MIN_FILTER", "TEXTURE_MAG_FILTER"] {
    gl_tex_parameteri(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      gl_const(gl, name),
      gl_const(gl, "LINEAR"),
    )
  }
  for name in ["TEXTURE_WRAP_S", "TEXTURE_WRAP_T"] {
    gl_tex_parameteri(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      gl_const(gl, name),
      gl_const(gl, "CLAMP_TO_EDGE"),
    )
  }
  let framebuffer = gl_create_framebuffer(gl)
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(framebuffer))
  gl_framebuffer_texture_2d(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    gl_const(gl, "COLOR_ATTACHMENT0"),
    gl_const(gl, "TEXTURE_2D"),
    to_js(texture),
    0,
  )
  gl_draw_buffers(gl, js_array_from([gl_const(gl, "COLOR_ATTACHMENT0")]))
  let status = gl_check_framebuffer_status(gl, gl_const(gl, "FRAMEBUFFER"))
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), js_null())
  gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
  if status != gl_const(gl, "FRAMEBUFFER_COMPLETE") {
    raise bridge_error(
      "WebGL2 scene table framebuffer is incomplete: \{status}",
    )
  }
  renderer.scene_table_texture = Some(texture)
  renderer.scene_table_framebuffer = Some(framebuffer)
}

///|
// the table of the frame's probe, indexed by world azimuth and height: the texel keeps
// the probe's samples off the seams of its faces
fn render_gl_scene_table(renderer : GlRenderer, plan : JsValue) -> Unit raise {
  ensure_scene_table(renderer)
  let gl = renderer.gl
  let framebuffer = renderer.scene_table_framebuffer.unwrap()
  let uniforms = to_js(renderer.scene_table_uniforms)
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(framebuffer))
  gl_viewport(gl, 0, 0, 17, 32)
  gl_disable(gl, gl_const(gl, "BLEND"))
  gl_disable(gl, gl_const(gl, "DEPTH_TEST"))
  gl_use_program(gl, renderer.scene_table_program)
  gl_active_texture(gl, gl_const(gl, "TEXTURE15"))
  gl_bind_texture(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    to_js(renderer.probe_texture.unwrap()),
  )
  gl_uniform1i(gl, js_get(uniforms, "uProbe"), GL_UNIT_PROBE)
  gl_uniform1f(
    gl,
    js_get(uniforms, "uProbeTexel"),
    0.5F / Float::from_int(renderer.probe_face),
  )
  gl_uniform1f(
    gl,
    js_get(uniforms, "uExposure"),
    js_float(js_get(plan, "environment"), "exposure"),
  )
  gl_bind_vao(gl, to_js(renderer.present_vao))
  gl_draw_arrays(gl, gl_const(gl, "TRIANGLES"), 0, 3)
  // the table on the unit the main program reads it from, for as long as it is this table
  gl_active_texture(gl, gl_const(gl, "TEXTURE17"))
  gl_bind_texture(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    to_js(renderer.scene_table_texture.unwrap()),
  )
  gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
  gl_enable(gl, gl_const(gl, "DEPTH_TEST"))
}

///|
fn compile_shader(
  gl : Gl,
  shader_type : Int32,
  source : String,
) -> GlShader raise {
  let shader = gl_create_shader(gl, shader_type)
  gl_shader_source(gl, shader, source)
  gl_compile_shader(gl, shader)
  if !gl_get_shader_parameter(gl, shader, gl_const(gl, "COMPILE_STATUS")) {
    let message = gl_get_shader_info_log(gl, shader)
    gl_delete_shader(gl, shader)
    raise bridge_error("WebGL2 shader compilation failed: \{message}")
  }
  shader
}

///|
fn create_program(
  gl : Gl,
  vertex : String,
  fragment : String,
) -> GlProgram raise {
  let vertex_shader = compile_shader(gl, gl_const(gl, "VERTEX_SHADER"), vertex)
  let fragment_shader = compile_shader(
    gl,
    gl_const(gl, "FRAGMENT_SHADER"),
    fragment,
  )
  let program = gl_create_program(gl)
  gl_attach_shader(gl, program, vertex_shader)
  gl_attach_shader(gl, program, fragment_shader)
  gl_link_program(gl, program)
  gl_delete_shader(gl, vertex_shader)
  gl_delete_shader(gl, fragment_shader)
  if !gl_get_program_parameter(gl, program, gl_const(gl, "LINK_STATUS")) {
    let message = gl_get_program_info_log(gl, program)
    raise bridge_error("WebGL2 program link failed: \{message}")
  }
  // a device with room to spare links a program over the guaranteed units; one that
  // keeps to them refuses it, so the count is read back and judged here on every device
  let units = gl_fragment_texture_units(gl, program, vertex)
  if units > PORTABLE_TEXTURE_UNITS {
    raise bridge_error(
      "WebGL2 program reads \{units} fragment texture units, over the \{PORTABLE_TEXTURE_UNITS} every device guarantees",
    )
  }
  program
}

///|
fn uniform_map(gl : Gl, program : GlProgram, names : Array[String]) -> JsObject {
  let uniforms = js_object_new()
  for name in names {
    js_set(uniforms, name, to_js(gl_get_uniform_location(gl, program, name)))
  }
  uniforms
}

///|
// the main program's uniforms, which the reflection's parameter program shares
fn colour_uniform_names() -> Array[String] {
  [
    "uBaseColor", "uMaterial", "uCameraPosition", "uCameraTarget", "uLightPosition",
    "uLightColor", "uAmbientColor", "uAmbientIntensity", "uViewport", "uFocal", "uUvTransform",
    "uJitter", "uLens", "uExposure", "uLightVP", "uShadowMap", "uPattern", "uTexture",
    "uNormalTexture", "uRoughnessTexture", "uEmissiveTexture", "uMetallicTexture",
    "uAoMap", "uAoMapFlag", "uHeightMap", "uHeightScale", "uParallaxOcclusion", "uMetallicFlag",
    "uOpacity", "uTransmission", "uIor", "uAbsorption", "uSpecular", "uOpacityMode",
    "uSceneColor", "uSceneDepth", "uTextureFlags", "uSky", "uShadowSoftness", "uFieldShadow",
    "uFieldShadowOn", "uFillCount", "uFillPosition[0]", "uFillPosition[1]", "uFillPosition[2]",
    "uFillColor[0]", "uFillColor[1]", "uFillColor[2]", "uFillIntensity[0]", "uFillIntensity[1]",
    "uFillIntensity[2]", "uSsr", "uLinear", "uSkyTable", "uSkyModel", "uSkyScale",
    "uLampShadow", "uLampShadows", "uLampVP", "uAoTexture", "uAoStrength", "uHaze",
    "uScatter", "uShading", "uToonSoftness", "uAnisotropy", "uLightRamp", "uLightRampFlag",
    "uShell", "uBones", "uBackDepth", "uSceneTable", "uSrgb", "uBrdf",
  ]
}

///|
// the skin snippet sits after the inputs it reads and before the main it serves
fn vertex_source() -> String {
  VERTEX_HEAD + SKIN_VERTEX_GLSL + VERTEX_MAIN
}

///|
fn shadow_vertex_source() -> String {
  SHADOW_VERTEX_HEAD + SKIN_VERTEX_GLSL + SHADOW_VERTEX_MAIN
}

///|
fn create_palette_texture(gl : Gl) -> GlTexture {
  let texture = gl_create_texture(gl)
  gl_active_texture(gl, gl_const(gl, "TEXTURE13"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
  gl_tex_image_2d_float_null(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    0,
    gl_const(gl, "RGBA32F"),
    PALETTE_TEXELS_PER_ROW,
    @core.MAX_PALETTE_SLOTS / PALETTE_SLOTS_PER_ROW,
    0,
    gl_const(gl, "RGBA"),
    gl_const(gl, "FLOAT"),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_MIN_FILTER"),
    gl_const(gl, "NEAREST"),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_MAG_FILTER"),
    gl_const(gl, "NEAREST"),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_WRAP_S"),
    gl_const(gl, "CLAMP_TO_EDGE"),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_WRAP_T"),
    gl_const(gl, "CLAMP_TO_EDGE"),
  )
  texture
}

///|
// the frame's palettes go up once, before the first pass that skins
fn upload_palette(renderer : GlRenderer, plan : JsValue) -> Unit {
  let gl = renderer.gl
  gl_active_texture(gl, gl_const(gl, "TEXTURE13"))
  gl_bind_texture(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    to_js(renderer.palette_texture),
  )
  let bones = js_get(plan, "bones")
  if !js_is_null(bones) &&
    !js_is_undefined(bones) &&
    js_array_length(bones) > 0 &&
    true {
    let slots = js_array_length(bones) / 16
    let rows = (slots + PALETTE_SLOTS_PER_ROW - 1) / PALETTE_SLOTS_PER_ROW
    f32_set_array(renderer.palette_data, bones)
    gl_tex_sub_image_2d_float(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      0,
      0,
      0,
      PALETTE_TEXELS_PER_ROW,
      rows,
      gl_const(gl, "RGBA"),
      gl_const(gl, "FLOAT"),
      renderer.palette_data,
    )
  }
}

///|
fn enable_mesh_attributes(gl : Gl) -> Unit {
  gl_enable_vertex_attrib_array(gl, 10)
  gl_vertex_attrib_pointer(
    gl,
    10,
    4,
    gl_const(gl, "UNSIGNED_BYTE"),
    true,
    VERTEX_STRIDE,
    32,
  )
  gl_enable_vertex_attrib_array(gl, 11)
  gl_vertex_attrib_pointer(
    gl,
    11,
    4,
    gl_const(gl, "UNSIGNED_BYTE"),
    false,
    VERTEX_STRIDE,
    36,
  )
  gl_enable_vertex_attrib_array(gl, 12)
  gl_vertex_attrib_pointer(
    gl,
    12,
    4,
    gl_const(gl, "UNSIGNED_BYTE"),
    true,
    VERTEX_STRIDE,
    40,
  )
}

///|
fn create_gpu_mesh(gl : Gl, mesh : JsValue, source_stride : Int32) -> GpuMesh {
  let vao = gl_create_vao(gl)
  gl_bind_vao(gl, to_js(vao))
  let is_lines = mesh_is_lines(mesh)
  let (vertices, indices) = if is_lines {
    line_ribbon_geometry(mesh)
  } else {
    (mesh_vertices(mesh, source_stride), mesh_indices(mesh))
  }
  let vertex_buffer = gl_create_buffer(gl)
  gl_bind_buffer(gl, gl_const(gl, "ARRAY_BUFFER"), to_js(vertex_buffer))
  gl_buffer_data_float(
    gl,
    gl_const(gl, "ARRAY_BUFFER"),
    vertices,
    gl_const(gl, "STATIC_DRAW"),
  )
  gl_enable_vertex_attrib_array(gl, 0)
  gl_vertex_attrib_pointer(
    gl,
    0,
    3,
    gl_const(gl, "FLOAT"),
    false,
    VERTEX_STRIDE,
    0,
  )
  gl_enable_vertex_attrib_array(gl, 1)
  gl_vertex_attrib_pointer(
    gl,
    1,
    3,
    gl_const(gl, "FLOAT"),
    false,
    VERTEX_STRIDE,
    12,
  )
  gl_enable_vertex_attrib_array(gl, 2)
  gl_vertex_attrib_pointer(
    gl,
    2,
    2,
    gl_const(gl, "FLOAT"),
    false,
    VERTEX_STRIDE,
    24,
  )
  enable_mesh_attributes(gl)
  let index_buffer = gl_create_buffer(gl)
  gl_bind_buffer(gl, gl_const(gl, "ELEMENT_ARRAY_BUFFER"), to_js(index_buffer))
  gl_buffer_data_u32(
    gl,
    gl_const(gl, "ELEMENT_ARRAY_BUFFER"),
    indices,
    gl_const(gl, "STATIC_DRAW"),
  )
  gl_bind_vao(gl, js_null())
  GpuMesh::{
    vao,
    vertex_buffer,
    index_buffer,
    vertex_count: js_array_length(to_js(vertices)),
    index_count: js_array_length(to_js(indices)),
    index_source: js_get(mesh, "indices"),
    digest: "",
    coloured: mesh_coloured(mesh),
    is_lines,
    half: mesh_half(vertices),
  }
}

///|
// `linear` averages a colour map's mips in linear light, as create_webgpu_texture
// reads it
fn create_gl_texture(gl : Gl, resource : JsValue, linear : Bool) -> GlTexture {
  let texture = gl_create_texture(gl)
  gl_active_texture(gl, gl_const(gl, "TEXTURE1"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
  let width = js_int(resource, "width")
  let height = js_int(resource, "height")
  let pixels = rgba_pixels(js_get(resource, "pixels"))
  gl_tex_image_2d_rgba(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    0,
    gl_const(gl, "RGBA8"),
    width,
    height,
    0,
    gl_const(gl, "RGBA"),
    gl_const(gl, "UNSIGNED_BYTE"),
    pixels,
  )
  let filtered = js_int(resource, "filter") != @core.TEXTURE_FILTER_NEAREST
  let mips = if filtered {
    mip_chain_of(pixels, width, height, linear)
  } else {
    []
  }
  for index in 0..<mips.length() {
    gl_tex_image_2d_rgba(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      index + 1,
      gl_const(gl, "RGBA8"),
      mips[index].width,
      mips[index].height,
      0,
      gl_const(gl, "RGBA"),
      gl_const(gl, "UNSIGNED_BYTE"),
      mips[index].pixels,
    )
  }
  let wrap = if js_int(resource, "wrap") == @core.TEXTURE_WRAP_CLAMP {
    gl_const(gl, "CLAMP_TO_EDGE")
  } else {
    gl_const(gl, "REPEAT")
  }
  let filter = if filtered {
    gl_const(gl, "LINEAR")
  } else {
    gl_const(gl, "NEAREST")
  }
  let min_filter = if mips.length() > 0 {
    gl_const(gl, "LINEAR_MIPMAP_LINEAR")
  } else {
    filter
  }
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_WRAP_S"),
    wrap,
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_WRAP_T"),
    wrap,
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_MIN_FILTER"),
    min_filter,
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_MAG_FILTER"),
    filter,
  )
  texture
}

///|
fn create_white_texture(gl : Gl) -> GlTexture {
  let resource = js_object_new()
  js_set(resource, "width", to_js(1))
  js_set(resource, "height", to_js(1))
  js_set(resource, "wrap", to_js(@core.TEXTURE_WRAP_REPEAT))
  js_set(resource, "filter", to_js(@core.TEXTURE_FILTER_LINEAR))
  js_set(resource, "pixels", to_js(js_array_from([255, 255, 255, 255])))
  create_gl_texture(gl, to_js(resource), false)
}

///|
// a texel of nothing, alpha zero
fn create_blank_texture(gl : Gl) -> GlTexture {
  let resource = js_object_new()
  js_set(resource, "width", to_js(1))
  js_set(resource, "height", to_js(1))
  js_set(resource, "wrap", to_js(@core.TEXTURE_WRAP_REPEAT))
  js_set(resource, "filter", to_js(@core.TEXTURE_FILTER_LINEAR))
  js_set(resource, "pixels", to_js(js_array_from([0, 0, 0, 0])))
  create_gl_texture(gl, to_js(resource), false)
}

///|
fn create_flat_normal_texture(gl : Gl) -> GlTexture {
  let resource = js_object_new()
  js_set(resource, "width", to_js(1))
  js_set(resource, "height", to_js(1))
  js_set(resource, "wrap", to_js(@core.TEXTURE_WRAP_CLAMP))
  js_set(resource, "filter", to_js(@core.TEXTURE_FILTER_LINEAR))
  js_set(resource, "pixels", to_js(js_array_from([128, 128, 255, 255])))
  create_gl_texture(gl, to_js(resource), false)
}

///|
// a GPU record is kept for what the manifest lists and nothing else: a texture
// that was released, or whose last entity went away, gives its memory back
fn sweep_custom_textures(renderer : GlRenderer, resources : JsValue) -> Unit {
  let wanted = FixedArray::make(@core.MAX_TEXTURES + 1, false)
  for index in 0..<js_array_length(resources) {
    let id = js_int(js_array_get(resources, index), "id")
    if id >= 1 && id <= @core.MAX_TEXTURES {
      wanted[id] = true
    }
  }
  for id in 1..<=@core.MAX_TEXTURES {
    if wanted[id] {
      continue
    }
    match renderer.custom_textures[id] {
      Some(texture) => {
        gl_delete_texture(renderer.gl, texture)
        renderer.custom_textures[id] = None
        renderer.custom_texture_digests[id] = ""
      }
      None => ()
    }
  }
}

///|
fn sync_custom_textures(
  renderer : GlRenderer,
  manifest : JsValue,
) -> Unit raise {
  let resources = js_get(manifest, "textures")
  sweep_custom_textures(renderer, resources)
  let entities = js_get(manifest, "entities")
  let colour_maps = colour_textures(manifest)
  let in_light = colour_space_of(js_get(manifest, "environment")) > 0.5F
  for entity_index in 0..<js_array_length(entities) {
    let entity = js_array_get(entities, entity_index)
    for slot in 0..<@core.TEXTURE_SLOT_COUNT {
      let id = js_int(entity, @core.texture_slot_field(slot))
      if id == 0 {
        continue
      }
      if id < 1 || id > @core.MAX_TEXTURES {
        raise bridge_error("Invalid texture identity: \{id}")
      }
      for resource_index in 0..<js_array_length(resources) {
        let resource = js_array_get(resources, resource_index)
        if js_int(resource, "id") == id {
          let linear = in_light && colour_maps[id]
          let hash = texture_key(resource, linear)
          if renderer.custom_textures[id] is Some(_) &&
            renderer.custom_texture_digests[id] == hash {
            break
          }
          let texture = create_gl_texture(renderer.gl, resource, linear)
          set_gl_anisotropy(renderer, texture, renderer.anisotropy)
          match renderer.custom_textures[id] {
            // the id may hold another texture now
            Some(old) => gl_delete_texture(renderer.gl, old)
            None => ()
          }
          renderer.custom_textures[id] = Some(texture)
          renderer.custom_texture_digests[id] = hash
          break
        }
      }
      if renderer.custom_textures[id] is None {
        raise bridge_error("Texture is missing from installation: \{id}")
      }
    }
  }
}

///|
fn renderer_texture(renderer : GlRenderer, draw : JsValue) -> GlTexture raise {
  let id = js_int(draw, "textureId")
  if id == 0 {
    return renderer.white_texture
  }
  if id < 1 || id > @core.MAX_TEXTURES {
    raise bridge_error("Invalid texture identity: \{id}")
  }
  match renderer.custom_textures[id] {
    Some(texture) => texture
    None => raise bridge_error("Texture is not installed: \{id}")
  }
}

///|
fn renderer_normal_texture(
  renderer : GlRenderer,
  draw : JsValue,
) -> GlTexture raise {
  let id = js_int(draw, "normalTextureId")
  if id == 0 {
    return renderer.flat_normal_texture
  }
  if id < 1 || id > @core.MAX_TEXTURES {
    raise bridge_error("Invalid normal texture identity: \{id}")
  }
  match renderer.custom_textures[id] {
    Some(texture) => texture
    None => raise bridge_error("Normal texture is not installed: \{id}")
  }
}

///|
fn create_shadow_resources(gl : Gl) -> (GlTexture, GlFramebuffer, Int32) raise {
  let size = 1024
  let texture = gl_create_texture(gl)
  gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
  gl_tex_image_2d_depth(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    0,
    gl_const(gl, "DEPTH_COMPONENT24"),
    size,
    size,
    0,
    gl_const(gl, "DEPTH_COMPONENT"),
    gl_const(gl, "UNSIGNED_INT"),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_MIN_FILTER"),
    gl_const(gl, "NEAREST"),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_MAG_FILTER"),
    gl_const(gl, "NEAREST"),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_WRAP_S"),
    gl_const(gl, "CLAMP_TO_EDGE"),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_WRAP_T"),
    gl_const(gl, "CLAMP_TO_EDGE"),
  )
  let framebuffer = gl_create_framebuffer(gl)
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(framebuffer))
  gl_framebuffer_texture_2d(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    gl_const(gl, "DEPTH_ATTACHMENT"),
    gl_const(gl, "TEXTURE_2D"),
    to_js(texture),
    0,
  )
  gl_draw_buffers(gl, js_array_from([gl_const(gl, "NONE")]))
  gl_read_buffer(gl, gl_const(gl, "NONE"))
  if gl_check_framebuffer_status(gl, gl_const(gl, "FRAMEBUFFER")) !=
    gl_const(gl, "FRAMEBUFFER_COMPLETE") {
    raise bridge_error("WebGL2 shadow framebuffer is incomplete")
  }
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  (texture, framebuffer, size)
}

///|
// every cached instance VAO points at the buffers of the mesh its group drew:
// once one of those is gone none of them can be told apart, so all go
fn flush_gl_instances(renderer : GlRenderer) -> Unit {
  for key in renderer.instance_order {
    let value = js_get(to_js(renderer.instance_entries), key)
    if !js_is_undefined(value) && !js_is_null(value) {
      retire_gl_instance(renderer, from_js(value))
    }
    js_delete(renderer.instance_entries, key)
  }
  renderer.instance_order.clear()
}

///|
fn retire_gl_mesh(renderer : GlRenderer, mesh : GpuMesh) -> Unit {
  gl_delete_vertex_array(renderer.gl, mesh.vao)
  gl_delete_buffer(renderer.gl, mesh.vertex_buffer)
  gl_delete_buffer(renderer.gl, mesh.index_buffer)
  flush_gl_instances(renderer)
}

///|
// a GPU record is kept for what the manifest lists and nothing else: a mesh
// that was released, or whose last entity went away, gives its buffers back
fn sweep_custom_meshes(renderer : GlRenderer, resources : JsValue) -> Unit {
  let wanted = FixedArray::make(@core.MAX_MESHES + 1, false)
  let mut swept = false
  for index in 0..<js_array_length(resources) {
    let id = js_int(js_array_get(resources, index), "id")
    if id >= 1 && id <= @core.MAX_MESHES {
      wanted[id] = true
    }
  }
  for id in 1..<=@core.MAX_MESHES {
    if wanted[id] {
      continue
    }
    match renderer.custom_meshes[id] {
      Some(mesh) => {
        gl_delete_vertex_array(renderer.gl, mesh.vao)
        gl_delete_buffer(renderer.gl, mesh.vertex_buffer)
        gl_delete_buffer(renderer.gl, mesh.index_buffer)
        renderer.custom_meshes[id] = None
        swept = true
      }
      None => ()
    }
  }
  if swept {
    flush_gl_instances(renderer)
  }
}

///|
fn sync_custom_meshes(renderer : GlRenderer, manifest : JsValue) -> Unit raise {
  let resources = js_get(manifest, "meshes")
  sweep_custom_meshes(renderer, resources)
  let entities = js_get(manifest, "entities")
  for entity_index in 0..<js_array_length(entities) {
    let entity = js_array_get(entities, entity_index)
    if js_int(entity, "shape") != @core.SHAPE_MESH {
      continue
    }
    let id = js_int(entity, "meshId")
    if id < 1 || id > @core.MAX_MESHES {
      raise bridge_error("Invalid custom mesh identity: \{id}")
    }
    for resource_index in 0..<js_array_length(resources) {
      let resource = js_array_get(resources, resource_index)
      if js_int(resource, "id") != id {
        continue
      }
      match renderer.custom_meshes[id] {
        Some(mesh) =>
          if mesh.digest != js_string(resource, "hashHex") {
            let is_lines = mesh_is_lines(resource)
            let (vertices, indices) = if is_lines {
              line_ribbon_geometry(resource)
            } else {
              (mesh_vertices(resource, 8), mesh_indices(resource))
            }
            // updateMesh keeps the index array of a mesh, and that is the one
            // case for writing into the buffers: a record built from another
            // array is another mesh in this id, whatever the counts say
            if mesh.is_lines == is_lines &&
              js_same_object(mesh.index_source, js_get(resource, "indices")) &&
              mesh.vertex_count == js_array_length(to_js(vertices)) &&
              mesh.index_count == js_array_length(to_js(indices)) {
              gl_bind_buffer(
                renderer.gl,
                gl_const(renderer.gl, "ARRAY_BUFFER"),
                to_js(mesh.vertex_buffer),
              )
              gl_buffer_sub_data_float(
                renderer.gl,
                gl_const(renderer.gl, "ARRAY_BUFFER"),
                0,
                vertices,
              )
              mesh.digest = js_string(resource, "hashHex")
            } else {
              retire_gl_mesh(renderer, mesh)
              renderer.custom_meshes[id] = Some(
                create_gpu_mesh(renderer.gl, resource, 8),
              )
            }
          }
        None =>
          renderer.custom_meshes[id] = Some(
            create_gpu_mesh(renderer.gl, resource, 8),
          )
      }
      // an in-place upload keeps the record, so its vertex colour flag follows
      // the content: colours attached after the first frame would else never show
      match renderer.custom_meshes[id] {
        Some(mesh) => {
          mesh.digest = js_string(resource, "hashHex")
          mesh.coloured = mesh_coloured(resource)
        }
        None => ()
      }
      break
    }
    if renderer.custom_meshes[id] is None {
      raise bridge_error("Custom mesh is missing from installation: \{id}")
    }
  }
}

///|
fn renderer_mesh(renderer : GlRenderer, draw : JsValue) -> GpuMesh raise {
  let shape : Int32 = from_js(js_get(draw, "shape"))
  if shape != @core.SHAPE_MESH {
    if shape == @core.SHAPE_ORB && js_int(draw, "particleCount") > 0 {
      return renderer.particle_orb_mesh
    }
    return renderer.gpu_meshes[shape]
  }
  let id = js_int(draw, "meshId")
  if id < 1 || id > @core.MAX_MESHES {
    raise bridge_error("Invalid custom mesh identity: \{id}")
  }
  match renderer.custom_meshes[id] {
    Some(mesh) => mesh
    None => raise bridge_error("Custom mesh is not installed: \{id}")
  }
}

///|
fn renderer_roughness_texture(
  renderer : GlRenderer,
  draw : JsValue,
) -> GlTexture raise {
  let id = js_int(draw, "roughnessTextureId")
  if id == 0 {
    return renderer.white_texture
  }
  if id < 1 || id > @core.MAX_TEXTURES {
    raise bridge_error("Invalid roughness texture identity: \{id}")
  }
  match renderer.custom_textures[id] {
    Some(texture) => texture
    None => raise bridge_error("Roughness texture is not installed: \{id}")
  }
}

///|
fn renderer_emissive_texture(
  renderer : GlRenderer,
  draw : JsValue,
) -> GlTexture raise {
  let id = js_int(draw, "emissiveTextureId")
  if id == 0 {
    return renderer.white_texture
  }
  if id < 1 || id > @core.MAX_TEXTURES {
    raise bridge_error("Invalid emissive texture identity: \{id}")
  }
  match renderer.custom_textures[id] {
    Some(texture) => texture
    None => raise bridge_error("Emissive texture is not installed: \{id}")
  }
}

///|
fn renderer_metallic_texture(
  renderer : GlRenderer,
  draw : JsValue,
) -> GlTexture raise {
  let id = js_int(draw, "metallicTextureId")
  if id == 0 {
    return renderer.white_texture
  }
  if id < 1 || id > @core.MAX_TEXTURES {
    raise bridge_error("Invalid metallic texture identity: \{id}")
  }
  match renderer.custom_textures[id] {
    Some(texture) => texture
    None => raise bridge_error("Metallic texture is not installed: \{id}")
  }
}

///|
fn renderer_ao_texture(
  renderer : GlRenderer,
  draw : JsValue,
) -> GlTexture raise {
  let id = js_int(draw, "aoTextureId")
  if id == 0 {
    return renderer.white_texture
  }
  if id < 1 || id > @core.MAX_TEXTURES {
    raise bridge_error("Invalid occlusion map identity: \{id}")
  }
  match renderer.custom_textures[id] {
    Some(texture) => texture
    None => raise bridge_error("Occlusion map is not installed: \{id}")
  }
}

///|
fn renderer_height_texture(
  renderer : GlRenderer,
  draw : JsValue,
) -> GlTexture raise {
  let id = js_int(draw, "heightTextureId")
  if id == 0 {
    return renderer.white_texture
  }
  if id < 1 || id > @core.MAX_TEXTURES {
    raise bridge_error("Invalid height map identity: \{id}")
  }
  match renderer.custom_textures[id] {
    Some(texture) => texture
    None => raise bridge_error("Height map is not installed: \{id}")
  }
}

///|
fn renderer_light_ramp_texture(
  renderer : GlRenderer,
  draw : JsValue,
) -> GlTexture raise {
  let id = js_int(draw, "lightRampTextureId")
  if id == 0 {
    return renderer.white_texture
  }
  if id < 1 || id > @core.MAX_TEXTURES {
    raise bridge_error("Invalid light ramp identity: \{id}")
  }
  match renderer.custom_textures[id] {
    Some(texture) => texture
    None => raise bridge_error("Light ramp is not installed: \{id}")
  }
}

///|
fn create_gl_instance(
  renderer : GlRenderer,
  plan : JsValue,
  mesh : GpuMesh,
  group : DrawGroup,
  snapshot : String,
) -> GlInstance {
  let gl = renderer.gl
  let values = instance_matrices(group)
  let buffer = gl_create_buffer(gl)
  let vao = gl_create_vao(gl)
  gl_bind_vao(gl, to_js(vao))
  gl_bind_buffer(gl, gl_const(gl, "ARRAY_BUFFER"), to_js(mesh.vertex_buffer))
  gl_enable_vertex_attrib_array(gl, 0)
  gl_vertex_attrib_pointer(
    gl,
    0,
    3,
    gl_const(gl, "FLOAT"),
    false,
    VERTEX_STRIDE,
    0,
  )
  gl_enable_vertex_attrib_array(gl, 1)
  gl_vertex_attrib_pointer(
    gl,
    1,
    3,
    gl_const(gl, "FLOAT"),
    false,
    VERTEX_STRIDE,
    12,
  )
  gl_enable_vertex_attrib_array(gl, 2)
  gl_vertex_attrib_pointer(
    gl,
    2,
    2,
    gl_const(gl, "FLOAT"),
    false,
    VERTEX_STRIDE,
    24,
  )
  enable_mesh_attributes(gl)
  gl_bind_buffer(
    gl,
    gl_const(gl, "ELEMENT_ARRAY_BUFFER"),
    to_js(mesh.index_buffer),
  )
  gl_bind_buffer(gl, gl_const(gl, "ARRAY_BUFFER"), to_js(buffer))
  gl_buffer_data_float(
    gl,
    gl_const(gl, "ARRAY_BUFFER"),
    values,
    gl_const(gl, "STATIC_DRAW"),
  )
  for column in 0..<4 {
    let location = 3 + column
    gl_enable_vertex_attrib_array(gl, location)
    gl_vertex_attrib_pointer(
      gl,
      location,
      4,
      gl_const(gl, "FLOAT"),
      false,
      INSTANCE_FLOATS * 4,
      column * 16,
    )
    gl_vertex_attrib_divisor(gl, location, 1)
  }
  for column in 0..<3 {
    let location = 7 + column
    gl_enable_vertex_attrib_array(gl, location)
    gl_vertex_attrib_pointer(
      gl,
      location,
      3,
      gl_const(gl, "FLOAT"),
      false,
      INSTANCE_FLOATS * 4,
      64 + column * 12,
    )
    gl_vertex_attrib_divisor(gl, location, 1)
  }
  gl_bind_vao(gl, js_null())
  GlInstance::{
    vao,
    buffer,
    count: group_instance_count(group),
    snapshot,
    plan,
  }
}

///|
fn retire_gl_instance(renderer : GlRenderer, instance : GlInstance) -> Unit {
  gl_delete_vertex_array(renderer.gl, instance.vao)
  gl_delete_buffer(renderer.gl, instance.buffer)
}

///|
fn ensure_gl_instance(
  renderer : GlRenderer,
  plan : JsValue,
  group : DrawGroup,
) -> GlInstance raise {
  let gl = renderer.gl
  let key = "\{js_string(plan, "installHashHex")}|\{group.key}"
  let snapshot = group_snapshot_hash(group)
  let cached = js_get(to_js(renderer.instance_entries), key)
  if !js_is_undefined(cached) && !js_is_null(cached) {
    let instance : GlInstance = from_js(cached)
    if js_same_object(instance.plan, plan) {
      return instance
    }
    for index in 0..<renderer.instance_order.length() {
      if renderer.instance_order[index] == key {
        ignore(renderer.instance_order.remove(index))
        break
      }
    }
    renderer.instance_order.push(key)
    if instance.count != group_instance_count(group) {
      retire_gl_instance(renderer, instance)
      js_delete(renderer.instance_entries, key)
      ignore(
        renderer.instance_order.remove(renderer.instance_order.length() - 1),
      )
    } else {
      if instance.snapshot != snapshot {
        gl_bind_buffer(gl, gl_const(gl, "ARRAY_BUFFER"), to_js(instance.buffer))
        gl_buffer_data_float(
          gl,
          gl_const(gl, "ARRAY_BUFFER"),
          instance_matrices(group),
          gl_const(gl, "DYNAMIC_DRAW"),
        )
        instance.snapshot = snapshot
      }
      instance.plan = plan
      return instance
    }
  }
  let instance = create_gl_instance(
    renderer,
    plan,
    renderer_mesh(renderer, group.first),
    group,
    snapshot,
  )
  js_set(renderer.instance_entries, key, to_js(instance))
  renderer.instance_order.push(key)
  if renderer.instance_order.length() > INSTANCE_CACHE_LIMIT {
    let oldest = renderer.instance_order.remove(0)
    let value = js_get(to_js(renderer.instance_entries), oldest)
    if !js_is_undefined(value) && !js_is_null(value) {
      retire_gl_instance(renderer, from_js(value))
    }
    js_delete(renderer.instance_entries, oldest)
  }
  instance
}

///|
fn prepare_installation(
  renderer : GlRenderer,
  manifest : JsValue,
) -> JsPromise[JsValue] {
  match
    (Ok(
      {
        sync_custom_meshes(renderer, manifest)
        sync_custom_textures(renderer, manifest)
      },
    ) catch {
      error => Err(error)
    }) {
    Ok(_) =>
      cache_prepare(
        renderer.installation_cache,
        manifest,
        "webgl2",
        @core.MAX_ENTITIES,
      )
    Err(error) => js_promise_reject(js_error(error.to_string()))
  }
}

///|
fn adapter_info(gl : Gl) -> JsObject {
  let info = js_object_new()
  let debug = gl_get_extension(gl, "WEBGL_debug_renderer_info")
  if js_is_null(debug) || js_is_undefined(debug) {
    info
  } else {
    let vendor : String = from_js(
      gl_get_parameter(gl, from_js(js_get(debug, "UNMASKED_VENDOR_WEBGL"))),
    )
    let renderer : String = from_js(
      gl_get_parameter(gl, from_js(js_get(debug, "UNMASKED_RENDERER_WEBGL"))),
    )
    js_set(info, "vendor", to_js(vendor))
    js_set(info, "architecture", to_js(renderer))
    js_set(info, "description", to_js(renderer))
    info
  }
}
