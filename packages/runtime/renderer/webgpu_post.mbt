///|
const POST_PASS_SSAO : Int32 = 0

///|
const POST_PASS_AO_BLUR : Int32 = 1

///|
const POST_PASS_BLOOM_EXTRACT : Int32 = 2

///|
const POST_PASS_BLOOM_HORIZONTAL : Int32 = 3

///|
const POST_PASS_BLOOM_VERTICAL : Int32 = 4

///|
const POST_PASS_LEVEL1_DOWNSAMPLE : Int32 = 5

///|
const POST_PASS_LEVEL1_HORIZONTAL : Int32 = 6

///|
const POST_PASS_LEVEL1_VERTICAL : Int32 = 7

///|
const POST_PASS_LEVEL2_DOWNSAMPLE : Int32 = 8

///|
const POST_PASS_LEVEL2_HORIZONTAL : Int32 = 9

///|
const POST_PASS_LEVEL2_VERTICAL : Int32 = 10

///|
const POST_PASS_PRESENT : Int32 = 11

///|
const POST_PASS_VOLUME : Int32 = 12

///|
const POST_PASS_ACCUMULATE : Int32 = 13

///|
const POST_PASS_SKY_BG : Int32 = 14

///|
const POST_PASS_VOLUME_UPSAMPLE : Int32 = 15

///|
const POST_PASS_SSR_TRACE : Int32 = 16

///|
const POST_PASS_SSR_REPLACE : Int32 = 17

///|
const POST_PASS_DOF : Int32 = 18

///|
const POST_PASS_LENS_DEPTH : Int32 = 19

///|
const POST_PASS_FIELD_SHADOW : Int32 = 20

///|
// the second field of a pass: a write reaches the buffer before the whole
// encoder runs, so two fields drawn from one encoder cannot share a slot
const POST_PASS_VOLUME_SECOND : Int32 = 21

///|
const POST_PASS_FIELD_SHADOW_SECOND : Int32 = 22

///|
const POST_PASS_LUMA_DOWN : Int32 = 23

///|
const POST_PASS_LUMA_AVG : Int32 = 24

///|
const POST_PASS_AA : Int32 = 25

///|
// the reflection's filter: the two iterations draw from one encoder, and each
// reads its own step, so they cannot share a slot
const POST_PASS_SSR_DENOISE : Int32 = 26

///|
const POST_PASS_SSR_DENOISE_SECOND : Int32 = 27

///|
const POST_PASS_VOLUME_DENOISE : Int32 = 28

///|
// the declared history: the frame lifted to the output size and mixed with the one before it
const POST_PASS_TEMPORAL : Int32 = 29

///|
const POST_PASS_COUNT : Int32 = 30

///|
const POST_UNIFORM_FLOATS : Int32 = 96

///|
priv struct GpuTarget {
  texture : JsValue
  view : JsValue
  width : Int32
  height : Int32
}

///|
priv struct GpuPostPass {
  buffer : GpuBuffer
  data : JsFloat32Array
  bind_group : GpuBindGroup
}

///|
priv struct GpuPost {
  texture_layout : GpuBindGroupLayout
  sampler : GpuSampler
  noise_sampler : GpuSampler
  noise_dummy : JsValue
  ssao_pipeline : GpuRenderPipeline
  ao_blur_pipeline : GpuRenderPipeline
  bloom_pipeline : GpuRenderPipeline
  bloom_blur_pipeline : GpuRenderPipeline
  bloom_downsample_pipeline : GpuRenderPipeline
  present_pipeline : GpuRenderPipeline
  present_lens_pipeline : GpuRenderPipeline
  dof_pipeline : GpuRenderPipeline
  lens_depth_pipeline : GpuRenderPipeline
  accumulate_pipeline : GpuRenderPipeline
  depth_pipeline : GpuRenderPipeline
  far_depth_pipeline : GpuRenderPipeline
  depth_data : JsFloat32Array
  volume_texture_layout : GpuBindGroupLayout
  volume_shader : GpuShaderModule
  post_shader : GpuShaderModule
  volume_pipeline_layout : JsValue
  volume_pipeline : GpuRenderPipeline
  volume_half_pipeline : GpuRenderPipeline
  volume_variant_pipelines : Array[GpuRenderPipeline?]
  volume_variant_half_pipelines : Array[GpuRenderPipeline?]
  volume_upsample_pipeline : GpuRenderPipeline
  volume_denoise_pipeline : GpuRenderPipeline
  mut volume_filter : GpuTarget
  sky_bg_pipeline : GpuRenderPipeline
  space_time_pipeline : GpuRenderPipeline
  empty_bind_group : GpuBindGroup
  ssr_trace_pipeline : GpuRenderPipeline
  ssr_replace_pipeline : GpuRenderPipeline
  ssr_replace_single_pipeline : GpuRenderPipeline
  ssr_denoise_pipeline : GpuRenderPipeline
  ssr_denoise_roughness_pipeline : GpuRenderPipeline
  volume_groups : JsObject
  frame_keys : Array[String]
  frame_textures : Array[GpuTexture]
  frame_views : Array[JsValue]
  frame_shapes : Array[Int32]
  passes : Array[GpuPostPass]
  mut ao : GpuTarget
  mut ao_blur : GpuTarget
  // the occlusion at full resolution while the joint filter runs
  mut ao_full : GpuTarget
  mut bloom : GpuTarget
  mut bloom_temporary : GpuTarget
  mut level1 : GpuTarget
  mut level1_temporary : GpuTarget
  mut level2 : GpuTarget
  mut level2_temporary : GpuTarget
  mut final_frame : GpuTarget
  mut accumulate : GpuTarget
  mut volume_half : GpuTarget
  field_shadow : GpuTarget
  mut field_shadow_pipeline : GpuRenderPipeline?
  mut ssr_material : GpuTarget
  mut ssr_frame : GpuTarget
  mut ssr_shading : GpuTarget
  mut ssr_extra : GpuTarget
  mut ssr_trace : GpuTarget
  mut ssr_trace_meta : GpuTarget
  // the reflection's filter alternates between these two
  mut ssr_denoise_roughness : GpuTarget
  mut ssr_denoise : GpuTarget
  mut ssr_denoise_temporary : GpuTarget
  mut lens : GpuTarget
  mut lens_depth : GpuTarget
  // the scene probe the structure pass reads: its atlas and depth, their
  // layout and the group that binds them
  probe_layout : GpuBindGroupLayout
  mut probe_group : GpuBindGroup
  mut probe : GpuTarget
  mut probe_depth : GpuTarget
  // a face of the round on its own: drawn whole, then copied into the atlas
  mut probe_scratch : GpuTarget
  mut probe_scratch_depth : GpuTarget
  // the scene's indirect light as a table: its target, the program that fills it from the
  // probe, the layout and group of the four floats that program reads, and their data
  scene_table : GpuTarget
  scene_table_pipeline : GpuRenderPipeline
  scene_table_layout : GpuBindGroupLayout
  scene_table_group : GpuBindGroup
  scene_table_buffer : GpuBuffer
  scene_table_data : JsFloat32Array
  luma_down_pipeline : GpuRenderPipeline
  luma_avg_pipeline : GpuRenderPipeline
  aa_pipeline : GpuRenderPipeline
  ao_occlusion_pipeline : GpuRenderPipeline
  ao_joint_pipeline : GpuRenderPipeline
  ao_upsample_pipeline : GpuRenderPipeline
  luma_down : GpuTarget
  luma_avg : GpuTarget
  mut aa_frame : GpuTarget
  // the declared history's frame and the frame before it, at the output size
  temporal_pipeline : GpuRenderPipeline
  mut temporal_first : GpuTarget
  mut temporal_second : GpuTarget
  // which of the two the frame before this one wrote
  mut temporal_history_second : Bool
  mut groups : JsObject
  mut version : Int32
  mut width : Int32
  mut height : Int32
}

///|
fn empty_target() -> GpuTarget {
  GpuTarget::{ texture: js_null(), view: js_null(), width: 0, height: 0, }
}

///|
fn uniform_layout_descriptor() -> JsObject {
  let descriptor = js_object_new()
  js_set(
    descriptor,
    "entries",
    to_js(js_array_from([layout_entry(0, "buffer", js_object_new())])),
  )
  descriptor
}

///|
fn post_texture_layout_descriptor() -> JsObject {
  let entries : Array[JsObject] = []
  for binding in [1, 2, 3, 4, 5, 8] {
    entries.push(layout_entry(binding, "texture", sampler_type("float")))
  }
  entries.push(layout_entry(6, "texture", sampler_type("depth")))
  entries.push(layout_entry(7, "sampler", sampler_type("filtering")))
  let descriptor = js_object_new()
  js_set(descriptor, "entries", to_js(js_array_from(entries)))
  descriptor
}

///|
fn create_post_pipeline(
  device : GpuDevice,
  shader : GpuShaderModule,
  entry : String,
  format : String,
  pipeline_layout : JsValue,
) -> GpuRenderPipeline {
  let vertex = js_object_new()
  js_set(vertex, "module", to_js(shader))
  js_set(vertex, "entryPoint", to_js("postVertex"))
  let empty : Array[JsObject] = []
  js_set(vertex, "buffers", to_js(js_array_from(empty)))
  let target = js_object_new()
  js_set(target, "format", to_js(format))
  let fragment = js_object_new()
  js_set(fragment, "module", to_js(shader))
  js_set(fragment, "entryPoint", to_js(entry))
  js_set(fragment, "targets", to_js(js_array_from([target])))
  let descriptor = js_object_new()
  js_set(descriptor, "layout", pipeline_layout)
  js_set(descriptor, "vertex", to_js(vertex))
  js_set(descriptor, "fragment", to_js(fragment))
  js_set(descriptor, "primitive", to_js(primitive_descriptor()))
  gpu_create_render_pipeline(device, descriptor)
}

///|
fn create_blended_post_pipeline(
  device : GpuDevice,
  shader : GpuShaderModule,
  entry : String,
  format : String,
  pipeline_layout : JsValue,
) -> GpuRenderPipeline {
  let vertex = js_object_new()
  js_set(vertex, "module", to_js(shader))
  js_set(vertex, "entryPoint", to_js("postVertex"))
  let empty : Array[JsObject] = []
  js_set(vertex, "buffers", to_js(js_array_from(empty)))
  let component = js_object_new()
  js_set(component, "operation", to_js("add"))
  js_set(component, "srcFactor", to_js("one"))
  js_set(component, "dstFactor", to_js("one"))
  let blend = js_object_new()
  js_set(blend, "color", to_js(component))
  js_set(blend, "alpha", to_js(component))
  let target = js_object_new()
  js_set(target, "format", to_js(format))
  js_set(target, "blend", to_js(blend))
  let fragment = js_object_new()
  js_set(fragment, "module", to_js(shader))
  js_set(fragment, "entryPoint", to_js(entry))
  js_set(fragment, "targets", to_js(js_array_from([target])))
  let descriptor = js_object_new()
  js_set(descriptor, "layout", pipeline_layout)
  js_set(descriptor, "vertex", to_js(vertex))
  js_set(descriptor, "fragment", to_js(fragment))
  js_set(descriptor, "primitive", to_js(primitive_descriptor()))
  gpu_create_render_pipeline(device, descriptor)
}

///|
fn volume_texture_layout_descriptor() -> JsObject {
  let volume = js_object_new()
  js_set(volume, "sampleType", to_js("float"))
  js_set(volume, "viewDimension", to_js("3d"))
  let descriptor = js_object_new()
  js_set(
    descriptor,
    "entries",
    to_js(
      js_array_from([
        layout_entry(1, "texture", volume),
        layout_entry(2, "texture", volume),
        layout_entry(3, "texture", sampler_type("depth")),
        layout_entry(4, "sampler", sampler_type("filtering")),
        layout_entry(5, "texture", volume),
        layout_entry(6, "sampler", sampler_type("filtering")),
        layout_entry(7, "texture", sampler_type("depth")),
        layout_entry(8, "sampler", sampler_type("comparison")),
      ]),
    ),
  )
  descriptor
}

///|
fn create_volume_pipeline(
  device : GpuDevice,
  vertex_shader : GpuShaderModule,
  fragment_shader : GpuShaderModule,
  format : String,
  pipeline_layout : JsValue,
  flags : Int32,
) -> GpuRenderPipeline {
  let vertex = js_object_new()
  js_set(vertex, "module", to_js(vertex_shader))
  js_set(vertex, "entryPoint", to_js("postVertex"))
  let empty : Array[JsObject] = []
  js_set(vertex, "buffers", to_js(js_array_from(empty)))
  let target = js_object_new()
  js_set(target, "format", to_js(format))
  let color_blend = js_object_new()
  js_set(color_blend, "srcFactor", to_js("src-alpha"))
  js_set(color_blend, "dstFactor", to_js("one-minus-src-alpha"))
  js_set(color_blend, "operation", to_js("add"))
  let alpha_blend = js_object_new()
  js_set(alpha_blend, "srcFactor", to_js("one"))
  js_set(alpha_blend, "dstFactor", to_js("one-minus-src-alpha"))
  js_set(alpha_blend, "operation", to_js("add"))
  let blend = js_object_new()
  js_set(blend, "color", to_js(color_blend))
  js_set(blend, "alpha", to_js(alpha_blend))
  js_set(target, "blend", to_js(blend))
  let fragment = js_object_new()
  js_set(fragment, "module", to_js(fragment_shader))
  js_set(fragment, "entryPoint", to_js("volumeMain"))
  if flags != 0 {
    let constants = js_object_new()
    js_set(constants, "volume_normals", to_js((flags & 1) != 0))
    js_set(constants, "volume_geometry_shadow", to_js((flags & 2) != 0))
    js_set(fragment, "constants", to_js(constants))
  }
  js_set(fragment, "targets", to_js(js_array_from([target])))
  let multisample = js_object_new()
  js_set(multisample, "count", to_js(4))
  let descriptor = js_object_new()
  js_set(descriptor, "layout", pipeline_layout)
  js_set(descriptor, "vertex", to_js(vertex))
  js_set(descriptor, "fragment", to_js(fragment))
  js_set(descriptor, "primitive", to_js(primitive_descriptor()))
  js_set(descriptor, "multisample", to_js(multisample))
  gpu_create_render_pipeline(device, descriptor)
}

///|
fn create_volume_half_pipeline(
  device : GpuDevice,
  vertex_shader : GpuShaderModule,
  fragment_shader : GpuShaderModule,
  format : String,
  pipeline_layout : JsValue,
  flags : Int32,
) -> GpuRenderPipeline {
  let vertex = js_object_new()
  js_set(vertex, "module", to_js(vertex_shader))
  js_set(vertex, "entryPoint", to_js("postVertex"))
  let empty : Array[JsObject] = []
  js_set(vertex, "buffers", to_js(js_array_from(empty)))
  let target = js_object_new()
  js_set(target, "format", to_js(format))
  let fragment = js_object_new()
  js_set(fragment, "module", to_js(fragment_shader))
  js_set(fragment, "entryPoint", to_js("volumeMain"))
  if flags != 0 {
    let constants = js_object_new()
    js_set(constants, "volume_normals", to_js((flags & 1) != 0))
    js_set(constants, "volume_geometry_shadow", to_js((flags & 2) != 0))
    js_set(fragment, "constants", to_js(constants))
  }
  js_set(fragment, "targets", to_js(js_array_from([target])))
  let descriptor = js_object_new()
  js_set(descriptor, "layout", pipeline_layout)
  js_set(descriptor, "vertex", to_js(vertex))
  js_set(descriptor, "fragment", to_js(fragment))
  js_set(descriptor, "primitive", to_js(primitive_descriptor()))
  gpu_create_render_pipeline(device, descriptor)
}

///|
fn create_volume_upsample_pipeline(
  device : GpuDevice,
  shader : GpuShaderModule,
  format : String,
  pipeline_layout : JsValue,
) -> GpuRenderPipeline {
  let vertex = js_object_new()
  js_set(vertex, "module", to_js(shader))
  js_set(vertex, "entryPoint", to_js("postVertex"))
  let empty : Array[JsObject] = []
  js_set(vertex, "buffers", to_js(js_array_from(empty)))
  let target = js_object_new()
  js_set(target, "format", to_js(format))
  let color_blend = js_object_new()
  js_set(color_blend, "srcFactor", to_js("one"))
  js_set(color_blend, "dstFactor", to_js("one-minus-src-alpha"))
  js_set(color_blend, "operation", to_js("add"))
  let alpha_blend = js_object_new()
  js_set(alpha_blend, "srcFactor", to_js("one"))
  js_set(alpha_blend, "dstFactor", to_js("one-minus-src-alpha"))
  js_set(alpha_blend, "operation", to_js("add"))
  let blend = js_object_new()
  js_set(blend, "color", to_js(color_blend))
  js_set(blend, "alpha", to_js(alpha_blend))
  js_set(target, "blend", to_js(blend))
  let fragment = js_object_new()
  js_set(fragment, "module", to_js(shader))
  js_set(fragment, "entryPoint", to_js("volumeUpsampleMain"))
  js_set(fragment, "targets", to_js(js_array_from([target])))
  let multisample = js_object_new()
  js_set(multisample, "count", to_js(4))
  let descriptor = js_object_new()
  js_set(descriptor, "layout", pipeline_layout)
  js_set(descriptor, "vertex", to_js(vertex))
  js_set(descriptor, "fragment", to_js(fragment))
  js_set(descriptor, "primitive", to_js(primitive_descriptor()))
  js_set(descriptor, "multisample", to_js(multisample))
  gpu_create_render_pipeline(device, descriptor)
}

///|
// two colour targets: the reflection, radiance and coverage, and the depth and
// normal of the surface that traced it, which the pass after it weighs its taps by
fn create_ssr_trace_pipeline(
  device : GpuDevice,
  shader : GpuShaderModule,
  pipeline_layout : JsValue,
) -> GpuRenderPipeline {
  let vertex = js_object_new()
  js_set(vertex, "module", to_js(shader))
  js_set(vertex, "entryPoint", to_js("postVertex"))
  let empty : Array[JsObject] = []
  js_set(vertex, "buffers", to_js(js_array_from(empty)))
  let radiance = js_object_new()
  js_set(radiance, "format", to_js("rgba16float"))
  let meta = js_object_new()
  js_set(meta, "format", to_js("rgba16float"))
  let fragment = js_object_new()
  js_set(fragment, "module", to_js(shader))
  js_set(fragment, "entryPoint", to_js("ssrTraceMain"))
  js_set(fragment, "targets", to_js(js_array_from([radiance, meta])))
  let descriptor = js_object_new()
  js_set(descriptor, "layout", pipeline_layout)
  js_set(descriptor, "vertex", to_js(vertex))
  js_set(descriptor, "fragment", to_js(fragment))
  js_set(descriptor, "primitive", to_js(primitive_descriptor()))
  gpu_create_render_pipeline(device, descriptor)
}

///|
// the difference from the analytic sky is added to the scene's linear colour, on
// every sample of the multisampled target
fn create_ssr_replace_pipeline(
  device : GpuDevice,
  shader : GpuShaderModule,
  pipeline_layout : JsValue,
  entry : String,
  samples : Int32,
) -> GpuRenderPipeline {
  let vertex = js_object_new()
  js_set(vertex, "module", to_js(shader))
  js_set(vertex, "entryPoint", to_js("postVertex"))
  let empty : Array[JsObject] = []
  js_set(vertex, "buffers", to_js(js_array_from(empty)))
  let component = js_object_new()
  js_set(component, "operation", to_js("add"))
  js_set(component, "srcFactor", to_js("one"))
  js_set(component, "dstFactor", to_js("one"))
  let blend = js_object_new()
  js_set(blend, "color", to_js(component))
  js_set(blend, "alpha", to_js(component))
  let target = js_object_new()
  js_set(target, "format", to_js("rgba16float"))
  js_set(target, "blend", to_js(blend))
  let fragment = js_object_new()
  js_set(fragment, "module", to_js(shader))
  js_set(fragment, "entryPoint", to_js(entry))
  js_set(fragment, "targets", to_js(js_array_from([target])))
  let multisample = js_object_new()
  js_set(multisample, "count", to_js(samples))
  let descriptor = js_object_new()
  js_set(descriptor, "layout", pipeline_layout)
  js_set(descriptor, "vertex", to_js(vertex))
  js_set(descriptor, "fragment", to_js(fragment))
  js_set(descriptor, "primitive", to_js(primitive_descriptor()))
  js_set(descriptor, "multisample", to_js(multisample))
  gpu_create_render_pipeline(device, descriptor)
}

///|
fn create_sky_bg_pipeline(
  device : GpuDevice,
  vertex_shader : GpuShaderModule,
  fragment_shader : GpuShaderModule,
  format : String,
  pipeline_layout : JsValue,
  entry : String,
  depth_compare~ : String = "always",
) -> GpuRenderPipeline {
  let vertex = js_object_new()
  js_set(vertex, "module", to_js(vertex_shader))
  js_set(vertex, "entryPoint", to_js("postVertex"))
  let empty : Array[JsObject] = []
  js_set(vertex, "buffers", to_js(js_array_from(empty)))
  let target = js_object_new()
  js_set(target, "format", to_js(format))
  let fragment = js_object_new()
  js_set(fragment, "module", to_js(fragment_shader))
  js_set(fragment, "entryPoint", to_js(entry))
  js_set(fragment, "targets", to_js(js_array_from([target])))
  let depth = depth_stencil_descriptor()
  js_set(depth, "format", to_js("depth24plus"))
  js_set(depth, "depthWriteEnabled", to_js(false))
  js_set(depth, "depthCompare", to_js(depth_compare))
  let multisample = js_object_new()
  js_set(multisample, "count", to_js(4))
  let descriptor = js_object_new()
  js_set(descriptor, "layout", pipeline_layout)
  js_set(descriptor, "vertex", to_js(vertex))
  js_set(descriptor, "fragment", to_js(fragment))
  js_set(descriptor, "primitive", to_js(primitive_descriptor()))
  js_set(descriptor, "depthStencil", to_js(depth))
  js_set(descriptor, "multisample", to_js(multisample))
  gpu_create_render_pipeline(device, descriptor)
}

///|
// the scene probe as the structure pass reads it: its atlas and a sampler
fn probe_layout_descriptor() -> JsObject {
  let descriptor = js_object_new()
  js_set(
    descriptor,
    "entries",
    to_js(
      js_array_from([
        layout_entry(0, "texture", sampler_type("float")),
        layout_entry(1, "sampler", sampler_type("filtering")),
      ]),
    ),
  )
  descriptor
}

///|
// the probe's atlas, three faces by two of `face` to a side in a float colour
// texture, a depth of the atlas's own size (a pass's attachments share one
// size; every face's pass clears it), and the group the structure pass reads
// them through. Made again when the face's size changes
fn ensure_probe(renderer : GpuRenderer, face : Int32) -> Unit {
  if renderer.post.probe.width == face * 3 {
    return
  }
  destroy_target(renderer.post.probe)
  destroy_target(renderer.post.probe_depth)
  let device = renderer.device
  // the atlas takes a copy of a face of the round, so it is a copy's destination too
  renderer.post.probe = create_target(
    device,
    face * 3,
    face * 2,
    "rgba16float",
    usage=0x10 | 0x04 | 0x02,
  )
  renderer.post.probe_depth = create_target(
    device,
    face * 3,
    face * 2,
    "depth32float",
  )
  let descriptor = js_object_new()
  js_set(descriptor, "layout", to_js(renderer.post.probe_layout))
  js_set(
    descriptor,
    "entries",
    to_js(
      js_array_from([
        bind_group_entry(0, renderer.post.probe.view),
        bind_group_entry(1, to_js(renderer.post.sampler)),
      ]),
    ),
  )
  renderer.post.probe_group = gpu_create_bind_group(device, descriptor)
}

///|
// the depth pre-pass skins like the shadow pass: it shares the shadow layout
// and binds each draw's own shadow bind group

///|
// the face of the round: a frame's size square in a float colour, a depth of its own; made
// again when the face's size changes
fn ensure_probe_scratch(renderer : GpuRenderer, face : Int32) -> Unit {
  if renderer.post.probe_scratch.width == face {
    return
  }
  destroy_target(renderer.post.probe_scratch)
  destroy_target(renderer.post.probe_scratch_depth)
  let device = renderer.device
  renderer.post.probe_scratch = create_target(
    device,
    face,
    face,
    "rgba16float",
    usage=0x10 | 0x01,
  )
  renderer.post.probe_scratch_depth = create_target(
    device, face, face, "depth32float",
  )
}

///|
fn create_depth_pipeline(
  device : GpuDevice,
  shader : GpuShaderModule,
  pipeline_layout : JsValue,
) -> GpuRenderPipeline {
  let vertex = js_object_new()
  js_set(vertex, "module", to_js(shader))
  js_set(vertex, "entryPoint", to_js("shadowMain"))
  js_set(
    vertex,
    "buffers",
    to_js(
      js_array_from([
        vertex_buffer_descriptor(false),
        instance_buffer_descriptor(false),
      ]),
    ),
  )
  let depth = depth_stencil_descriptor()
  js_set(depth, "format", to_js("depth32float"))
  let descriptor = js_object_new()
  js_set(descriptor, "layout", pipeline_layout)
  js_set(descriptor, "vertex", to_js(vertex))
  js_set(descriptor, "primitive", to_js(primitive_descriptor()))
  js_set(descriptor, "depthStencil", to_js(depth))
  gpu_create_render_pipeline(device, descriptor)
}

///|
// the far-surface pass keeps the farthest face: the same draw as the pre-pass with the
// compare the other way round
fn create_far_depth_pipeline(
  device : GpuDevice,
  shader : GpuShaderModule,
  pipeline_layout : JsValue,
) -> GpuRenderPipeline {
  let vertex = js_object_new()
  js_set(vertex, "module", to_js(shader))
  js_set(vertex, "entryPoint", to_js("shadowMain"))
  js_set(
    vertex,
    "buffers",
    to_js(
      js_array_from([
        vertex_buffer_descriptor(false),
        instance_buffer_descriptor(false),
      ]),
    ),
  )
  let depth = depth_stencil_descriptor()
  js_set(depth, "format", to_js("depth32float"))
  js_set(depth, "depthCompare", to_js("greater"))
  let descriptor = js_object_new()
  js_set(descriptor, "layout", pipeline_layout)
  js_set(descriptor, "vertex", to_js(vertex))
  js_set(descriptor, "primitive", to_js(primitive_descriptor()))
  js_set(descriptor, "depthStencil", to_js(depth))
  gpu_create_render_pipeline(device, descriptor)
}

///|
fn create_post_pass(
  device : GpuDevice,
  layout : GpuBindGroupLayout,
) -> GpuPostPass {
  let buffer = gpu_create_buffer(device, POST_UNIFORM_FLOATS * 4, 0x40 | 0x8)
  let descriptor = js_object_new()
  js_set(descriptor, "layout", to_js(layout))
  js_set(
    descriptor,
    "entries",
    to_js(js_array_from([bind_group_entry(0, to_js(buffer_resource(buffer)))])),
  )
  GpuPostPass::{
    buffer,
    data: js_f32_array_new(POST_UNIFORM_FLOATS),
    bind_group: gpu_create_bind_group(device, descriptor),
  }
}

///|
fn create_gpu_post(
  device : GpuDevice,
  format : String,
  shadow_pipeline_layout : JsValue,
) -> GpuPost {
  let uniform_layout = gpu_create_bind_group_layout(
    device,
    uniform_layout_descriptor(),
  )
  let texture_layout = gpu_create_bind_group_layout(
    device,
    post_texture_layout_descriptor(),
  )
  let post_layouts = js_object_new()
  js_set(
    post_layouts,
    "bindGroupLayouts",
    to_js(js_array_from([to_js(uniform_layout), to_js(texture_layout)])),
  )
  let post_pipeline_layout = to_js(
    gpu_create_pipeline_layout(device, post_layouts),
  )
  let volume_texture_layout = gpu_create_bind_group_layout(
    device,
    volume_texture_layout_descriptor(),
  )
  let volume_layouts = js_object_new()
  js_set(
    volume_layouts,
    "bindGroupLayouts",
    to_js(js_array_from([to_js(uniform_layout), to_js(volume_texture_layout)])),
  )
  let volume_pipeline_layout = to_js(
    gpu_create_pipeline_layout(device, volume_layouts),
  )
  let depth_pipeline_layout = to_js(
    gpu_create_pipeline_layout(
      device,
      pipeline_layout_descriptor(uniform_layout),
    ),
  )
  // the structure pass reads the probe on a group of its own, past the volume's
  let probe_layout = gpu_create_bind_group_layout(
    device,
    probe_layout_descriptor(),
  )
  let none : Array[JsObject] = []
  let empty_descriptor = js_object_new()
  js_set(empty_descriptor, "entries", to_js(js_array_from(none)))
  let empty_layout = gpu_create_bind_group_layout(device, empty_descriptor)
  // what a pass is put back to at the groups a pipeline of fewer groups does not name, and
  // what the structure pass sets at the empty group of its own layout: one bind group of the
  // empty layout, made once
  let empty_group_descriptor = js_object_new()
  js_set(empty_group_descriptor, "layout", to_js(empty_layout))
  js_set(empty_group_descriptor, "entries", to_js(js_array_from(none)))
  let empty_bind_group = gpu_create_bind_group(device, empty_group_descriptor)
  let structure_layouts = js_object_new()
  js_set(
    structure_layouts,
    "bindGroupLayouts",
    to_js(
      js_array_from([
        to_js(uniform_layout),
        to_js(empty_layout),
        to_js(probe_layout),
      ]),
    ),
  )
  let structure_pipeline_layout = to_js(
    gpu_create_pipeline_layout(device, structure_layouts),
  )
  let sampler = gpu_create_sampler_filtered(device, 1, 1)
  // the group the structure pass reads before any probe exists: a flat float
  // texture, so the draw is valid while the probe is off
  let probe_dummy = create_target(device, 1, 1, "rgba16float")
  let probe_descriptor = js_object_new()
  js_set(probe_descriptor, "layout", to_js(probe_layout))
  js_set(
    probe_descriptor,
    "entries",
    to_js(
      js_array_from([
        bind_group_entry(0, probe_dummy.view),
        bind_group_entry(1, to_js(sampler)),
      ]),
    ),
  )
  let probe_group = gpu_create_bind_group(device, probe_descriptor)
  // the scene's indirect light as a table: seventeen by thirty-two cells, filled from the
  // probe (the probe's own group, on the volume module's terms) by a program that reads
  // four floats of its own: the light's direction from the camera, the probe's texel and
  // the exposure
  let scene_table_layout = gpu_create_bind_group_layout(
    device,
    uniform_layout_descriptor(),
  )
  let table_layouts = js_object_new()
  js_set(
    table_layouts,
    "bindGroupLayouts",
    to_js(js_array_from([to_js(probe_layout), to_js(scene_table_layout)])),
  )
  let scene_table_pipeline_layout = to_js(
    gpu_create_pipeline_layout(device, table_layouts),
  )
  let scene_table_pipeline = create_post_pipeline(
    device,
    gpu_create_shader_module(device, SCENE_TABLE_SHADER),
    "sceneTableMain",
    "rgba16float",
    scene_table_pipeline_layout,
  )
  let scene_table_buffer = gpu_create_buffer(device, 16, 0x40 | 0x8)
  let scene_table_descriptor = js_object_new()
  js_set(scene_table_descriptor, "layout", to_js(scene_table_layout))
  js_set(
    scene_table_descriptor,
    "entries",
    to_js(
      js_array_from([
        bind_group_entry(0, to_js(buffer_resource(scene_table_buffer))),
      ]),
    ),
  )
  let scene_table_group = gpu_create_bind_group(device, scene_table_descriptor)
  let post_shader = gpu_create_shader_module(device, POST_SHADER)
  let volume_shader = gpu_create_shader_module(device, VOLUME_SHADER)
  let ssr_shader = gpu_create_shader_module(device, ssr_shader)
  let ao_bilateral_shader = gpu_create_shader_module(
    device,
    AO_BILATERAL_SHADER,
  )
  let ssr_denoise_shader = gpu_create_shader_module(device, SSR_DENOISE_SHADER)
  let volume_denoise_shader = gpu_create_shader_module(
    device,
    VOLUME_DENOISE_SHADER,
  )
  let passes : Array[GpuPostPass] = []
  for _ in 0..<POST_PASS_COUNT {
    passes.push(create_post_pass(device, uniform_layout))
  }
  let noise_dummy = gpu_create_texture_3d(
    device,
    1,
    1,
    1,
    "rgba8unorm",
    0x2 | 0x4,
  )
  GpuPost::{
    texture_layout,
    sampler,
    noise_sampler: gpu_create_sampler_filtered(device, 0, 1),
    noise_dummy: to_js(gpu_texture_view(noise_dummy)),
    ssao_pipeline: create_post_pipeline(
      device, post_shader, "ssaoMain", "rgba8unorm", post_pipeline_layout,
    ),
    ao_blur_pipeline: create_post_pipeline(
      device, post_shader, "aoBlurMain", "rgba8unorm", post_pipeline_layout,
    ),
    bloom_pipeline: create_post_pipeline(
      device, post_shader, "bloomExtractMain", "rgba16float", post_pipeline_layout,
    ),
    bloom_blur_pipeline: create_post_pipeline(
      device, post_shader, "bloomBlurMain", "rgba16float", post_pipeline_layout,
    ),
    bloom_downsample_pipeline: create_post_pipeline(
      device, post_shader, "bloomDownsampleMain", "rgba16float", post_pipeline_layout,
    ),
    present_pipeline: create_post_pipeline(
      device, post_shader, "presentMain", format, post_pipeline_layout,
    ),
    present_lens_pipeline: create_post_pipeline(
      device, post_shader, "presentLensMain", format, post_pipeline_layout,
    ),
    dof_pipeline: create_post_pipeline(
      device, post_shader, "dofMain", "rgba16float", post_pipeline_layout,
    ),
    lens_depth_pipeline: create_post_pipeline(
      device, post_shader, "lensDepthMain", "rgba16float", post_pipeline_layout,
    ),
    accumulate_pipeline: create_blended_post_pipeline(
      device, post_shader, "accumulateMain", "rgba16float", post_pipeline_layout,
    ),
    depth_pipeline: create_depth_pipeline(
      device,
      gpu_create_shader_module(device, SHADOW_SHADER),
      shadow_pipeline_layout,
    ),
    far_depth_pipeline: create_far_depth_pipeline(
      device,
      gpu_create_shader_module(device, SHADOW_SHADER),
      shadow_pipeline_layout,
    ),
    depth_data: js_f32_array_new(16),
    volume_texture_layout,
    volume_pipeline: create_volume_pipeline(
      device, post_shader, volume_shader, "rgba16float", volume_pipeline_layout,
      0,
    ),
    volume_half_pipeline: create_volume_half_pipeline(
      device, post_shader, volume_shader, "rgba16float", volume_pipeline_layout,
      0,
    ),
    volume_shader,
    post_shader,
    volume_pipeline_layout,
    volume_variant_pipelines: [None, None, None],
    volume_variant_half_pipelines: [None, None, None],
    volume_upsample_pipeline: create_volume_upsample_pipeline(
      device, post_shader, "rgba16float", post_pipeline_layout,
    ),
    volume_denoise_pipeline: create_post_pipeline(
      device, volume_denoise_shader, "volumeDenoiseMain", "rgba16float", post_pipeline_layout,
    ),
    volume_filter: empty_target(),
    sky_bg_pipeline: create_sky_bg_pipeline(
      device, post_shader, volume_shader, "rgba16float", depth_pipeline_layout, "skyBgMain",
    ),
    // the scene's opaque geometry is already there: the structure stays behind what stands nearer than it does
    space_time_pipeline: create_sky_bg_pipeline(
      device,
      post_shader,
      volume_shader,
      "rgba16float",
      structure_pipeline_layout,
      "spaceTimeMain",
      depth_compare="less-equal",
    ),
    empty_bind_group,
    ssr_trace_pipeline: create_ssr_trace_pipeline(
      device, ssr_shader, post_pipeline_layout,
    ),
    ssr_replace_pipeline: create_ssr_replace_pipeline(
      device, ssr_shader, post_pipeline_layout, "ssrReplaceMain", 4,
    ),
    ssr_replace_single_pipeline: create_ssr_replace_pipeline(
      device, ssr_shader, post_pipeline_layout, "ssrReplaceTransmissiveMain", 1,
    ),
    ssr_denoise_pipeline: create_post_pipeline(
      device, ssr_denoise_shader, "ssrDenoiseMain", "rgba16float", post_pipeline_layout,
    ),
    ssr_denoise_roughness_pipeline: create_post_pipeline(
      device, ssr_denoise_shader, "ssrRoughnessMain", "r16float", post_pipeline_layout,
    ),
    volume_groups: js_object_new(),
    frame_keys: [],
    frame_textures: [],
    frame_views: [],
    frame_shapes: [],
    passes,
    ao: empty_target(),
    ao_blur: empty_target(),
    bloom: empty_target(),
    bloom_temporary: empty_target(),
    level1: empty_target(),
    level1_temporary: empty_target(),
    level2: empty_target(),
    level2_temporary: empty_target(),
    final_frame: empty_target(),
    accumulate: empty_target(),
    volume_half: empty_target(),
    field_shadow: create_target(
      device,
      FIELD_SHADOW_SIZE,
      FIELD_SHADOW_SIZE,
      "rgba16float",
    ),
    field_shadow_pipeline: None,
    ssr_material: empty_target(),
    ssr_frame: empty_target(),
    ssr_shading: empty_target(),
    ssr_extra: empty_target(),
    ssr_trace: empty_target(),
    ssr_trace_meta: empty_target(),
    ssr_denoise_roughness: empty_target(),
    ssr_denoise: empty_target(),
    ssr_denoise_temporary: empty_target(),
    lens: empty_target(),
    lens_depth: empty_target(),
    probe_layout,
    probe_group,
    probe: empty_target(),
    probe_depth: empty_target(),
    probe_scratch: empty_target(),
    probe_scratch_depth: empty_target(),
    scene_table: create_target(device, 17, 32, "rgba16float"),
    scene_table_pipeline,
    scene_table_layout,
    scene_table_group,
    scene_table_buffer,
    scene_table_data: js_f32_array_new(4),
    luma_down_pipeline: create_post_pipeline(
      device, post_shader, "lumaDownMain", "rgba16float", post_pipeline_layout,
    ),
    luma_avg_pipeline: create_post_pipeline(
      device, post_shader, "lumaAvgMain", "rgba16float", post_pipeline_layout,
    ),
    aa_pipeline: create_post_pipeline(
      device, post_shader, "postAAMain", format, post_pipeline_layout,
    ),
    ao_occlusion_pipeline: create_post_pipeline(
      device, ao_bilateral_shader, "aoOcclusionMain", "rgba8unorm", post_pipeline_layout,
    ),
    ao_joint_pipeline: create_post_pipeline(
      device, ao_bilateral_shader, "aoJointMain", "rgba8unorm", post_pipeline_layout,
    ),
    ao_upsample_pipeline: create_post_pipeline(
      device, ao_bilateral_shader, "aoUpsampleMain", "rgba8unorm", post_pipeline_layout,
    ),
    luma_down: create_target(device, 16, 16, "rgba16float"),
    luma_avg: create_target(device, 1, 1, "rgba16float"),
    aa_frame: empty_target(),
    temporal_pipeline: create_post_pipeline(
      device,
      gpu_create_shader_module(device, TEMPORAL_SHADER),
      "temporalFragment",
      "rgba16float",
      post_pipeline_layout,
    ),
    temporal_first: empty_target(),
    temporal_second: empty_target(),
    temporal_history_second: false,
    ao_full: empty_target(),
    groups: js_object_new(),
    version: 0,
    width: 0,
    height: 0,
  }
}

///|
fn frame_texture_view(renderer : GpuRenderer, texture : JsValue) -> JsValue {
  let key : String = from_js(js_get(texture, "key"))
  let width : Int32 = from_js(js_get(texture, "width"))
  let height : Int32 = from_js(js_get(texture, "height"))
  let depth : Int32 = from_js(js_get(texture, "depth"))
  let format : String = from_js(js_get(texture, "format"))
  let pixels : JsUint8Array = from_js(js_get(texture, "pixels"))
  let shape = (width << 20) | (height << 10) | depth
  let (gpu_format, bytes) = if format == "r8" {
    ("r8unorm", 1)
  } else {
    ("rgba8unorm", 4)
  }
  let static_value = js_get(texture, "static")
  let fixed = !(js_is_undefined(static_value) || js_is_null(static_value)) &&
    from_js(static_value)
  let mut uploaded = false
  let mut found = -1
  for index in 0..<renderer.post.frame_keys.length() {
    if renderer.post.frame_keys[index] == key {
      found = index
    }
  }
  let planar = depth == 1
  let usage = 0x2 | 0x4
  let create = fn() -> GpuTexture {
    if planar {
      gpu_create_texture(renderer.device, width, height, gpu_format, 1, usage)
    } else {
      gpu_create_texture_3d(
        renderer.device,
        width,
        height,
        depth,
        gpu_format,
        usage,
      )
    }
  }
  if found < 0 {
    let created = create()
    renderer.post.frame_keys.push(key)
    renderer.post.frame_textures.push(created)
    renderer.post.frame_views.push(to_js(gpu_texture_view(created)))
    renderer.post.frame_shapes.push(shape)
    found = renderer.post.frame_textures.length() - 1
    uploaded = true
  } else if renderer.post.frame_shapes[found] != shape {
    gpu_texture_destroy(renderer.post.frame_textures[found])
    let created = create()
    renderer.post.frame_textures[found] = created
    renderer.post.frame_views[found] = to_js(gpu_texture_view(created))
    renderer.post.frame_shapes[found] = shape
    renderer.post.version = renderer.post.version + 1
    uploaded = true
  }
  if fixed && !uploaded {
    return renderer.post.frame_views[found]
  }
  if planar {
    gpu_queue_write_texture_level(
      renderer.device,
      renderer.post.frame_textures[found],
      0,
      width,
      height,
      pixels,
    )
  } else {
    gpu_queue_write_texture_3d(
      renderer.device,
      renderer.post.frame_textures[found],
      width,
      height,
      depth,
      bytes,
      pixels,
    )
  }
  renderer.post.frame_views[found]
}

///|
fn volume_noise_values(field : JsValue) -> Array[Float] {
  let noise_offset = js_vec2(js_get(field, "offset"))
  let noise_colour = linear_color_values(js_string(field, "color"))
  [
    js_float(field, "octaves"),
    js_float(field, "frequency"),
    js_float(field, "coverage"),
    js_float(field, "densityScale"),
    js_float(field, "detail"),
    js_float(field, "warp"),
    js_float(field, "baseFeather"),
    if js_string(field, "source") == "noise" {
      1.0F
    } else {
      0.0F
    },
    noise_offset.x,
    noise_offset.y,
    noise_colour[0],
    noise_colour[1],
    noise_colour[2],
    js_float(field, "scatterOctaves"),
    js_float(field, "powder"),
    js_float(field, "ambientGradient"),
  ]
}

///|
fn volume_uniforms(
  width : Int32,
  height : Int32,
  environment : JsValue,
  camera : JsValue,
  light : JsValue,
  field : JsValue,
  max_steps : Int32,
  premul : Float,
  light_vp : JsFloat32Array,
  light_inverse : Array[Float],
) -> Array[Float] {
  let eye = js_vec3(js_get(camera, "position"))
  let target = js_vec3(js_get(camera, "target"))
  let centre = js_vec3(js_get(field, "centre"))
  let extent = js_vec3(js_get(field, "halfExtent"))
  let ambient = linear_color(js_string(environment, "ambientColor"))
  let light_color = linear_color(js_string(light, "color"))
  let light_position = js_vec3(js_get(light, "position"))
  let noise_values = volume_noise_values(field)
  let lightVP = Array::make(16, 0.0F)
  for index in 0..<16 {
    lightVP[index] = float_get(light_vp, index)
  }
  let values = [
    eye.x,
    eye.y,
    eye.z,
    0.0F,
    target.x,
    target.y,
    target.z,
    0.0F,
    Float::from_int(width),
    Float::from_int(height),
    js_float(camera, "focal"),
    js_float(environment, "exposure"),
    centre.x,
    centre.y,
    centre.z,
    js_float(environment, "haze"),
    extent.x,
    extent.y,
    extent.z,
    js_float(environment, "hazeDistance"),
    js_float(field, "maxDensity"),
    js_float(field, "extinction"),
    js_float(field, "emission"),
    1.0F,
    from_js(js_array_get(to_js(ambient), 0)),
    from_js(js_array_get(to_js(ambient), 1)),
    from_js(js_array_get(to_js(ambient), 2)),
    js_float(environment, "ambientIntensity"),
    from_js(js_array_get(to_js(light_color), 0)),
    from_js(js_array_get(to_js(light_color), 1)),
    from_js(js_array_get(to_js(light_color), 2)),
    0.0F,
    js_float(field, "anisotropy"),
    Float::from_int(js_int(field, "lightSteps")),
    js_float(field, "edgeFade"),
    Float::from_int(max_steps),
    light_position.x,
    light_position.y,
    light_position.z,
    premul,
    noise_values[0],
    noise_values[1],
    noise_values[2],
    noise_values[3],
    noise_values[4],
    noise_values[5],
    noise_values[6],
    noise_values[7],
    noise_values[8],
    noise_values[9],
    noise_values[10],
    noise_values[11],
    noise_values[12],
    noise_values[13],
    noise_values[14],
    noise_values[15],
    js_float(field, "normalShading"),
    js_float(field, "rim"),
    Float::from_int(js_int(field, "resolution")),
    0.0F,
  ]
  // then the light's matrix and the switches' second vec4
  for index in 0..<16 {
    values.push(lightVP[index])
  }
  values.push(js_float(field, "receiveShadow"))
  values.push(js_float(field, "castShadow"))
  values.push(0.0F)
  values.push(0.0F)
  for word in light_inverse {
    values.push(word)
  }
  values
}

///|
fn render_webgpu_sky_bg(
  renderer : GpuRenderer,
  pass : GpuRenderPassEncoder,
  plan : JsValue,
  sky_bg : Float,
  star_field : Float,
) -> Unit {
  let camera = js_get(plan, "camera")
  let light = js_get(plan, "light")
  let environment = js_get(plan, "environment")
  let eye = js_vec3(js_get(camera, "position"))
  let target = js_vec3(js_get(camera, "target"))
  let ambient = linear_color(js_string(environment, "ambientColor"))
  let light_color = linear_color(js_string(light, "color"))
  let light_position = js_vec3(js_get(light, "position"))
  let values = [
    eye.x,
    eye.y,
    eye.z,
    0.0F,
    target.x,
    target.y,
    target.z,
    0.0F,
    Float::from_int(from_js(js_get(plan, "width"))),
    Float::from_int(from_js(js_get(plan, "height"))),
    js_float(camera, "focal"),
    js_float(environment, "exposure"),
    0.0F,
    0.0F,
    0.0F,
    0.0F,
    0.0F,
    0.0F,
    0.0F,
    0.0F,
    0.0F,
    0.0F,
    0.0F,
    star_field,
    from_js(js_array_get(to_js(ambient), 0)),
    from_js(js_array_get(to_js(ambient), 1)),
    from_js(js_array_get(to_js(ambient), 2)),
    js_float(environment, "ambientIntensity"),
    from_js(js_array_get(to_js(light_color), 0)),
    from_js(js_array_get(to_js(light_color), 1)),
    from_js(js_array_get(to_js(light_color), 2)),
    sky_bg,
    0.0F,
    0.0F,
    0.0F,
    0.0F,
    light_position.x,
    light_position.y,
    light_position.z,
    0.0F,
  ]
  post_write(renderer, POST_PASS_SKY_BG, values)
  gpu_pass_set_pipeline(pass, renderer.post.sky_bg_pipeline)
  gpu_pass_set_bind_group(
    pass,
    0,
    renderer.post.passes[POST_PASS_SKY_BG].bind_group,
  )
  // the groups this pipeline does not name may still hold what the colour pipelines set (the
  // light ramp at 1) or the structure pass (the probe at 2): they go back to an empty bind group
  clear_groups_past(pass, renderer.post.empty_bind_group)
  gpu_pass_draw(pass, 3)
}

///|
// what a pass still has set at the groups a pipeline of one group does not name, put back to a
// bind group of an empty layout before that pipeline draws. The specification does not look
// past a pipeline layout; an older Dawn (Chrome 131) holds every group that is set to the
// pipeline's, reads the missing one as an empty layout, and refuses the frame's whole
// submission. The colour pipelines name two groups and the structure pass three
fn clear_groups_past(pass : GpuRenderPassEncoder, empty : GpuBindGroup) -> Unit {
  for index in 1..<3 {
    gpu_pass_set_bind_group(pass, index, empty)
  }
}

///|
// the structure fills the volume's `centre` (its centre and radius) and the
// far word of `shading` (its extent); the matter fills `halfExtent` (its axis
// and inner edge) and the first three words of `density` and of `shading`. The
// far word of `cameraPosition` says whether the scene probe is read and the
// far word of `cameraTarget` is half a texel of it
fn render_webgpu_space_time(
  renderer : GpuRenderer,
  pass : GpuRenderPassEncoder,
  plan : JsValue,
  sky_bg : Float,
  star_field : Float,
  probe : Bool,
) -> Unit {
  let camera = js_get(plan, "camera")
  let light = js_get(plan, "light")
  let environment = js_get(plan, "environment")
  let structure = js_get(plan, "spaceTime")
  let matter = js_get(plan, "celestial")
  let has_matter = !js_is_null(matter) && !js_is_undefined(matter)
  let eye = js_vec3(js_get(camera, "position"))
  let target = js_vec3(js_get(camera, "target"))
  let centre = js_vec3(js_get(structure, "position"))
  let axis = if has_matter {
    js_vec3(js_get(matter, "axis"))
  } else {
    Vec3F::{ x: 0.0F, y: 1.0F, z: 0.0F, }
  }
  let ambient = linear_color(js_string(environment, "ambientColor"))
  let light_color = linear_color(js_string(light, "color"))
  let light_position = js_vec3(js_get(light, "position"))
  let values = [
    eye.x,
    eye.y,
    eye.z,
    if probe {
      1.0F
    } else {
      0.0F
    },
    target.x,
    target.y,
    target.z,
    if probe {
      0.5F / Float::from_int(renderer.probe_face)
    } else {
      0.0F
    },
    Float::from_int(from_js(js_get(plan, "width"))),
    Float::from_int(from_js(js_get(plan, "height"))),
    js_float(camera, "focal"),
    js_float(environment, "exposure"),
    centre.x,
    centre.y,
    centre.z,
    js_float(structure, "radius"),
    axis.x,
    axis.y,
    axis.z,
    if has_matter {
      js_float(matter, "inner")
    } else {
      1.0F
    },
    if has_matter {
      js_float(matter, "outer")
    } else {
      0.0F
    },
    if has_matter {
      Float::from_int(js_int(matter, "temperature"))
    } else {
      0.0F
    },
    if has_matter {
      js_float(matter, "brightness")
    } else {
      0.0F
    },
    star_field,
    from_js(js_array_get(to_js(ambient), 0)),
    from_js(js_array_get(to_js(ambient), 1)),
    from_js(js_array_get(to_js(ambient), 2)),
    js_float(environment, "ambientIntensity"),
    from_js(js_array_get(to_js(light_color), 0)),
    from_js(js_array_get(to_js(light_color), 1)),
    from_js(js_array_get(to_js(light_color), 2)),
    sky_bg,
    if has_matter {
      js_float(matter, "time")
    } else {
      0.0F
    },
    if has_matter {
      js_float(matter, "loop")
    } else {
      0.0F
    },
    if has_matter {
      js_float(matter, "turbulence")
    } else {
      0.0F
    },
    js_float(structure, "extent"),
    light_position.x,
    light_position.y,
    light_position.z,
    0.0F,
  ]
  post_write(renderer, POST_PASS_SKY_BG, values)
  gpu_pass_set_pipeline(pass, renderer.post.space_time_pipeline)
  gpu_pass_set_bind_group(
    pass,
    0,
    renderer.post.passes[POST_PASS_SKY_BG].bind_group,
  )
  // the empty group of its layout is set too: what the colour pipelines left there is another
  // layout, and an older Dawn holds it to the pipeline's (clear_groups_past)
  gpu_pass_set_bind_group(pass, 1, renderer.post.empty_bind_group)
  gpu_pass_set_bind_group(pass, 2, renderer.post.probe_group)
  gpu_pass_draw(pass, 3)
}

///|
fn scaled_volume_size(size : Int32, scale : Float) -> Int32 {
  let scaled = (Float::from_int(size) * scale).round().to_int()
  if scaled < 1 {
    1
  } else if scaled > size {
    size
  } else {
    scaled
  }
}

///|
fn ensure_volume_half_target(
  renderer : GpuRenderer,
  width : Int32,
  height : Int32,
) -> Unit {
  if renderer.post.volume_half.width == width &&
    renderer.post.volume_half.height == height {
    return
  }
  destroy_target(renderer.post.volume_half)
  renderer.post.volume_half = create_target(
    renderer.device,
    width,
    height,
    "rgba16float",
  )
  renderer.post.version = renderer.post.version + 1
  renderer.post.groups = js_object_new()
}

///|
// the second target of the half resolution volume's filter, made again with
// every size
fn ensure_volume_filter_target(
  renderer : GpuRenderer,
  width : Int32,
  height : Int32,
) -> Unit {
  if renderer.post.volume_filter.width == width &&
    renderer.post.volume_filter.height == height {
    return
  }
  destroy_target(renderer.post.volume_filter)
  renderer.post.volume_filter = create_target(
    renderer.device,
    width,
    height,
    "rgba16float",
  )
  renderer.post.version = renderer.post.version + 1
  renderer.post.groups = js_object_new()
}

///|
// a specialised volume pipeline (1 the normal shading, 2 the geometry shadow
// a field receives), built the first time a field with those switches is drawn
fn ensure_volume_variant_pipeline(
  renderer : GpuRenderer,
  half : Bool,
  flags : Int32,
) -> GpuRenderPipeline {
  let post = renderer.post
  let built = if half {
    post.volume_variant_half_pipelines[flags - 1]
  } else {
    post.volume_variant_pipelines[flags - 1]
  }
  if built is Some(pipeline) {
    return pipeline
  }
  let pipeline = if half {
    create_volume_half_pipeline(
      renderer.device,
      post.post_shader,
      post.volume_shader,
      "rgba16float",
      post.volume_pipeline_layout,
      flags,
    )
  } else {
    create_volume_pipeline(
      renderer.device,
      post.post_shader,
      post.volume_shader,
      "rgba16float",
      post.volume_pipeline_layout,
      flags,
    )
  }
  if half {
    post.volume_variant_half_pipelines[flags - 1] = Some(pipeline)
  } else {
    post.volume_variant_pipelines[flags - 1] = Some(pipeline)
  }
  pipeline
}

///|
// a field's volume bind group: its textures, the scene depth and the key
// light's shadow map, cached by field and post version
fn volume_field_group(renderer : GpuRenderer, field : JsValue) -> GpuBindGroup {
  let noise = js_string(field, "source") == "noise"
  let density = if noise {
    frame_texture_view(renderer, js_get(field, "noise"))
  } else {
    frame_texture_view(renderer, js_get(field, "density"))
  }
  let colour = if noise {
    density
  } else {
    frame_texture_view(renderer, js_get(field, "colour"))
  }
  let noise_view = if noise { density } else { renderer.post.noise_dummy }
  let id : Int32 = from_js(js_get(field, "id"))
  let noise_key = if noise { js_string(field, "noiseKey") } else { "" }
  let cache_key = "\{id}-\{noise_key}-\{renderer.post.version}"
  let cached = js_get(to_js(renderer.post.volume_groups), cache_key)
  let group = if js_is_null(cached) || js_is_undefined(cached) {
    let descriptor = js_object_new()
    js_set(descriptor, "layout", to_js(renderer.post.volume_texture_layout))
    js_set(
      descriptor,
      "entries",
      to_js(
        js_array_from([
          bind_group_entry(1, density),
          bind_group_entry(2, colour),
          bind_group_entry(3, renderer.scene_depth_view),
          bind_group_entry(4, to_js(renderer.post.sampler)),
          bind_group_entry(5, noise_view),
          bind_group_entry(6, to_js(renderer.post.noise_sampler)),
          bind_group_entry(7, to_js(renderer.shadow_view)),
          bind_group_entry(8, to_js(renderer.shadow_sampler)),
        ]),
      ),
    )
    let created = gpu_create_bind_group(renderer.device, descriptor)
    js_set(renderer.post.volume_groups, cache_key, to_js(created))
    created
  } else {
    from_js(cached)
  }
  group
}

///|
// the fields' transmittance for the key light, one map that they multiply into
fn create_field_shadow_pipeline(
  device : GpuDevice,
  vertex_shader : GpuShaderModule,
  fragment_shader : GpuShaderModule,
  pipeline_layout : JsValue,
) -> GpuRenderPipeline {
  let vertex = js_object_new()
  js_set(vertex, "module", to_js(vertex_shader))
  js_set(vertex, "entryPoint", to_js("postVertex"))
  let empty : Array[JsObject] = []
  js_set(vertex, "buffers", to_js(js_array_from(empty)))
  let target = js_object_new()
  js_set(target, "format", to_js("rgba16float"))
  let product = js_object_new()
  js_set(product, "srcFactor", to_js("dst"))
  js_set(product, "dstFactor", to_js("zero"))
  js_set(product, "operation", to_js("add"))
  let kept = js_object_new()
  js_set(kept, "srcFactor", to_js("zero"))
  js_set(kept, "dstFactor", to_js("zero"))
  js_set(kept, "operation", to_js("add"))
  let blend = js_object_new()
  js_set(blend, "color", to_js(product))
  js_set(blend, "alpha", to_js(kept))
  js_set(target, "blend", to_js(blend))
  let fragment = js_object_new()
  js_set(fragment, "module", to_js(fragment_shader))
  js_set(fragment, "entryPoint", to_js("fieldShadowMain"))
  js_set(fragment, "targets", to_js(js_array_from([target])))
  let descriptor = js_object_new()
  js_set(descriptor, "layout", pipeline_layout)
  js_set(descriptor, "vertex", to_js(vertex))
  js_set(descriptor, "fragment", to_js(fragment))
  js_set(descriptor, "primitive", to_js(primitive_descriptor()))
  gpu_create_render_pipeline(device, descriptor)
}

///|
fn ensure_field_shadow_pipeline(renderer : GpuRenderer) -> GpuRenderPipeline {
  if renderer.post.field_shadow_pipeline is Some(pipeline) {
    return pipeline
  }
  let pipeline = create_field_shadow_pipeline(
    renderer.device,
    renderer.post.post_shader,
    renderer.post.volume_shader,
    renderer.post.volume_pipeline_layout,
  )
  renderer.post.field_shadow_pipeline = Some(pipeline)
  pipeline
}

///|
// what the fields that cast keep of the key light on its way to the scene: for
// each of them a texel is a line along the light's axis through a frame with
// the shadow map's sides and the casting fields' own depth, and what the field
// takes out along it is integrated; the fields multiply
// into one map, cleared to one. Its uniforms have a slot of their own, because
// a write reaches the buffer before the whole encoder runs, not before its pass
fn render_webgpu_field_shadow(
  renderer : GpuRenderer,
  encoder : GpuCommandEncoder,
  plan : JsValue,
) -> Unit {
  let pipeline = ensure_field_shadow_pipeline(renderer)
  let scatters = js_get(plan, "scatters")
  let environment = js_get(plan, "environment")
  let camera = js_get(plan, "camera")
  let light = js_get(plan, "light")
  let light_words = field_shadow_view_projection_words(plan)
  let light_inverse = invert4(light_words)
  let mut first = true
  let mut ordinal = 0
  for index in 0..<js_array_length(scatters) {
    let field = js_array_get(scatters, index)
    if js_float(field, "castShadow") <= 0.0001F {
      continue
    }
    let slot = if ordinal == 0 {
      POST_PASS_FIELD_SHADOW
    } else {
      POST_PASS_FIELD_SHADOW_SECOND
    }
    ordinal += 1
    post_write(
      renderer,
      slot,
      volume_uniforms(
        FIELD_SHADOW_SIZE,
        FIELD_SHADOW_SIZE,
        environment,
        camera,
        light,
        field,
        32,
        0.0F,
        js_f32_array(light_words),
        light_inverse,
      ),
    )
    let group = volume_field_group(renderer, field)
    let clear = js_object_new()
    js_set(clear, "r", to_js(1.0F))
    js_set(clear, "g", to_js(1.0F))
    js_set(clear, "b", to_js(1.0F))
    js_set(clear, "a", to_js(1.0F))
    let descriptor = js_object_new()
    js_set(
      descriptor,
      "colorAttachments",
      to_js(
        js_array_from([
          color_attachment(
            renderer.post.field_shadow.view,
            js_null(),
            clear,
            if first {
              "clear"
            } else {
              "load"
            },
            "store",
          ),
        ]),
      ),
    )
    first = false
    let pass = gpu_begin_render_pass(encoder, descriptor)
    gpu_pass_set_pipeline(pass, pipeline)
    gpu_pass_set_bind_group(pass, 0, renderer.post.passes[slot].bind_group)
    gpu_pass_set_bind_group(pass, 1, group)
    gpu_pass_draw(pass, 3)
    gpu_pass_end(pass)
  }
}

///|
fn render_webgpu_volumes(
  renderer : GpuRenderer,
  encoder : GpuCommandEncoder,
  plan : JsValue,
  light_inverse : Array[Float],
) -> Unit {
  let scatters = js_get(plan, "scatters")
  let environment = js_get(plan, "environment")
  let camera = js_get(plan, "camera")
  let light = js_get(plan, "light")
  let light_vp = light_view_projection(plan)
  let full_width : Int32 = from_js(js_get(plan, "width"))
  let full_height : Int32 = from_js(js_get(plan, "height"))
  let mut ordinal = 0
  for index in 0..<js_array_length(scatters) {
    let field = js_array_get(scatters, index)
    let noise = js_string(field, "source") == "noise"
    let slot = if ordinal == 0 {
      POST_PASS_VOLUME
    } else {
      POST_PASS_VOLUME_SECOND
    }
    ordinal += 1
    // 1 the normal shading, 2 the geometry shadow a field receives
    let flags = (if js_float(field, "normalShading") > 0.0F ||
        js_float(field, "rim") > 0.0F {
        1
      } else {
        0
      }) |
      (if js_float(field, "receiveShadow") > 0.0F { 2 } else { 0 })
    let scaled = noise && renderer.volume_resolution < 0.999F
    let draw_width = if scaled {
      scaled_volume_size(full_width, renderer.volume_resolution)
    } else {
      full_width
    }
    let draw_height = if scaled {
      scaled_volume_size(full_height, renderer.volume_resolution)
    } else {
      full_height
    }
    if scaled {
      ensure_volume_half_target(renderer, draw_width, draw_height)
    }
    post_write(
      renderer,
      slot,
      volume_uniforms(
        draw_width,
        draw_height,
        environment,
        camera,
        light,
        field,
        renderer.volume_steps,
        if scaled {
          1.0F
        } else {
          0.0F
        },
        light_vp,
        light_inverse,
      ),
    )
    let group = volume_field_group(renderer, field)
    if scaled {
      let zero = js_object_new()
      js_set(zero, "r", to_js(0.0F))
      js_set(zero, "g", to_js(0.0F))
      js_set(zero, "b", to_js(0.0F))
      js_set(zero, "a", to_js(0.0F))
      let half_desc = js_object_new()
      js_set(
        half_desc,
        "colorAttachments",
        to_js(
          js_array_from([
            color_attachment(
              renderer.post.volume_half.view,
              js_null(),
              zero,
              "clear",
              "store",
            ),
          ]),
        ),
      )
      let half_pass = gpu_begin_render_pass(encoder, half_desc)
      gpu_pass_set_pipeline(
        half_pass,
        if flags != 0 {
          ensure_volume_variant_pipeline(renderer, true, flags)
        } else {
          renderer.post.volume_half_pipeline
        },
      )
      gpu_pass_set_bind_group(
        half_pass,
        0,
        renderer.post.passes[slot].bind_group,
      )
      gpu_pass_set_bind_group(half_pass, 1, group)
      gpu_pass_draw(half_pass, 3)
      gpu_pass_end(half_pass)
      if renderer.quality_volume_denoise > 0.5 {
        // the half resolution volume through the filter twice, into the second
        // target and back into its own, from where the upsampling reads it
        ensure_volume_filter_target(renderer, draw_width, draw_height)
        let white = white_view(renderer)
        post_write(renderer, POST_PASS_VOLUME_DENOISE, [
          Float::from_int(draw_width),
          Float::from_int(draw_height),
          0.0F,
          0.0F,
        ])
        run_post_pass(
          renderer,
          encoder,
          renderer.post.volume_denoise_pipeline,
          POST_PASS_VOLUME_DENOISE,
          post_textures(
            renderer,
            "vol-denoise-\{draw_width}x\{draw_height}",
            renderer.post.volume_half.view,
            white,
            white,
            white,
            white,
            white_view(renderer),
          ),
          renderer.post.volume_filter.view,
          "clear",
          "store",
        )
        run_post_pass(
          renderer,
          encoder,
          renderer.post.volume_denoise_pipeline,
          POST_PASS_VOLUME_DENOISE,
          post_textures(
            renderer,
            "vol-denoise-back-\{draw_width}x\{draw_height}",
            renderer.post.volume_filter.view,
            white,
            white,
            white,
            white,
            white_view(renderer),
          ),
          renderer.post.volume_half.view,
          "clear",
          "store",
        )
      }
      post_write(renderer, POST_PASS_VOLUME_UPSAMPLE, [
        Float::from_int(full_width),
        Float::from_int(full_height),
        Float::from_int(draw_width),
        Float::from_int(draw_height),
      ])
      let up_group = post_textures(
        renderer,
        "vol-up-\{draw_width}x\{draw_height}",
        renderer.post.volume_half.view,
        renderer.post.ao.view,
        renderer.post.ao.view,
        renderer.post.ao.view,
        renderer.post.ao.view,
        white_view(renderer),
      )
      let up_desc = js_object_new()
      js_set(
        up_desc,
        "colorAttachments",
        to_js(
          js_array_from([
            color_attachment(
              renderer.hdr_color_view,
              js_null(),
              zero,
              "load",
              "store",
            ),
          ]),
        ),
      )
      let up_pass = gpu_begin_render_pass(encoder, up_desc)
      gpu_pass_set_pipeline(up_pass, renderer.post.volume_upsample_pipeline)
      gpu_pass_set_bind_group(
        up_pass,
        0,
        renderer.post.passes[POST_PASS_VOLUME_UPSAMPLE].bind_group,
      )
      gpu_pass_set_bind_group(up_pass, 1, up_group)
      gpu_pass_draw(up_pass, 3)
      gpu_pass_end(up_pass)
    } else {
      let clear = js_object_new()
      js_set(clear, "r", to_js(0.0F))
      js_set(clear, "g", to_js(0.0F))
      js_set(clear, "b", to_js(0.0F))
      js_set(clear, "a", to_js(1.0F))
      let descriptor = js_object_new()
      js_set(
        descriptor,
        "colorAttachments",
        to_js(
          js_array_from([
            color_attachment(
              renderer.hdr_color_view,
              js_null(),
              clear,
              "load",
              "store",
            ),
          ]),
        ),
      )
      let pass = gpu_begin_render_pass(encoder, descriptor)
      gpu_pass_set_pipeline(
        pass,
        if flags != 0 {
          ensure_volume_variant_pipeline(renderer, false, flags)
        } else {
          renderer.post.volume_pipeline
        },
      )
      gpu_pass_set_bind_group(pass, 0, renderer.post.passes[slot].bind_group)
      gpu_pass_set_bind_group(pass, 1, group)
      gpu_pass_draw(pass, 3)
      gpu_pass_end(pass)
    }
  }
}

///|
fn half_size(size : Int32) -> Int32 {
  if size / 2 < 1 {
    1
  } else {
    size / 2
  }
}

///|
fn quarter_size(size : Int32) -> Int32 {
  if size / 4 < 1 {
    1
  } else {
    size / 4
  }
}

///|
fn eighth_size(size : Int32) -> Int32 {
  if size / 8 < 1 {
    1
  } else {
    size / 8
  }
}

///|
fn sixteenth_size(size : Int32) -> Int32 {
  if size / 16 < 1 {
    1
  } else {
    size / 16
  }
}

///|
fn create_target(
  device : GpuDevice,
  width : Int32,
  height : Int32,
  format : String,
  usage~ : Int32 = 0x10 | 0x04,
) -> GpuTarget {
  let texture = gpu_create_texture(device, width, height, format, 1, usage)
  GpuTarget::{
    texture: to_js(texture),
    view: to_js(gpu_texture_view(texture)),
    width,
    height,
  }
}

///|
fn destroy_target(target : GpuTarget) -> Unit {
  if !js_is_null(target.texture) {
    gpu_texture_destroy(from_js(target.texture))
  }
}

///|
fn ensure_post_targets(
  renderer : GpuRenderer,
  width : Int32,
  height : Int32,
) -> Unit {
  if renderer.post.width == width && renderer.post.height == height {
    return
  }
  destroy_target(renderer.post.ao)
  destroy_target(renderer.post.ao_blur)
  destroy_target(renderer.post.bloom)
  destroy_target(renderer.post.bloom_temporary)
  destroy_target(renderer.post.level1)
  destroy_target(renderer.post.level1_temporary)
  destroy_target(renderer.post.level2)
  destroy_target(renderer.post.level2_temporary)
  destroy_target(renderer.post.final_frame)
  destroy_target(renderer.post.accumulate)
  destroy_target(renderer.post.volume_half)
  renderer.post.volume_half = empty_target()
  destroy_target(renderer.post.volume_filter)
  renderer.post.volume_filter = empty_target()
  destroy_target(renderer.post.ssr_material)
  destroy_target(renderer.post.ssr_frame)
  destroy_target(renderer.post.ssr_shading)
  destroy_target(renderer.post.ssr_extra)
  destroy_target(renderer.post.ssr_trace)
  destroy_target(renderer.post.ssr_trace_meta)
  destroy_target(renderer.post.ssr_denoise)
  destroy_target(renderer.post.ssr_denoise_temporary)
  destroy_target(renderer.post.ssr_denoise_roughness)
  renderer.post.ssr_denoise = empty_target()
  renderer.post.ssr_denoise_temporary = empty_target()
  renderer.post.ssr_denoise_roughness = empty_target()
  destroy_target(renderer.post.lens)
  destroy_target(renderer.post.lens_depth)
  destroy_target(renderer.post.aa_frame)
  renderer.post.aa_frame = empty_target()
  destroy_target(renderer.post.ao_full)
  renderer.post.ao_full = empty_target()
  let device = renderer.device
  let ao_width = half_size(width)
  let ao_height = half_size(height)
  renderer.post.ao = create_target(device, ao_width, ao_height, "rgba8unorm")
  renderer.post.ao_blur = create_target(
    device, ao_width, ao_height, "rgba8unorm",
  )
  let bloom_width = quarter_size(width)
  let bloom_height = quarter_size(height)
  renderer.post.bloom = create_target(
    device, bloom_width, bloom_height, "rgba16float",
  )
  renderer.post.bloom_temporary = create_target(
    device, bloom_width, bloom_height, "rgba16float",
  )
  let level1_width = eighth_size(width)
  let level1_height = eighth_size(height)
  renderer.post.level1 = create_target(
    device, level1_width, level1_height, "rgba16float",
  )
  renderer.post.level1_temporary = create_target(
    device, level1_width, level1_height, "rgba16float",
  )
  let level2_width = sixteenth_size(width)
  let level2_height = sixteenth_size(height)
  renderer.post.level2 = create_target(
    device, level2_width, level2_height, "rgba16float",
  )
  renderer.post.level2_temporary = create_target(
    device, level2_width, level2_height, "rgba16float",
  )
  renderer.post.final_frame = create_target(
    device, width, height, "rgba16float",
  )
  renderer.post.accumulate = create_target(device, width, height, "rgba16float")
  // the reflection's parameters at full resolution, its trace at half
  renderer.post.ssr_material = create_target(
    device, width, height, "rgba16float",
  )
  renderer.post.ssr_frame = create_target(device, width, height, "rgba16float")
  renderer.post.ssr_shading = create_target(
    device, width, height, "rgba16float",
  )
  // the share of its shading a transmissive surface keeps, zero on an opaque one
  renderer.post.ssr_extra = create_target(device, width, height, "r16float")
  renderer.post.ssr_trace = create_target(
    device,
    half_size(width),
    half_size(height),
    "rgba16float",
  )
  renderer.post.ssr_trace_meta = create_target(
    device,
    half_size(width),
    half_size(height),
    "rgba16float",
  )
  // the reflection's filter: the roughness of every trace texel, and the two targets of
  // the trace's size its iterations alternate between
  renderer.post.ssr_denoise_roughness = create_target(
    device,
    half_size(width),
    half_size(height),
    "r16float",
  )
  renderer.post.ssr_denoise = create_target(
    device,
    half_size(width),
    half_size(height),
    "rgba16float",
  )
  renderer.post.ssr_denoise_temporary = create_target(
    device,
    half_size(width),
    half_size(height),
    "rgba16float",
  )
  // the lens blur is gathered at half resolution and laid over the sharp frame
  renderer.post.lens = create_target(
    device,
    half_size(width),
    half_size(height),
    "rgba16float",
  )
  // the depth the lens reads, per texel of the full frame
  renderer.post.lens_depth = create_target(device, width, height, "rgba16float")
  renderer.post.groups = js_object_new()
  renderer.post.version = renderer.post.version + 1
  renderer.post.width = width
  renderer.post.height = height
}

///|
// the occlusion at full resolution, one texel of the frame each, made when the
// joint filter first needs it and again when the frame changes size
fn ensure_ao_full_resolution(
  renderer : GpuRenderer,
  width : Int32,
  height : Int32,
) -> JsValue {
  if renderer.post.ao_full.width != width ||
    renderer.post.ao_full.height != height {
    destroy_target(renderer.post.ao_full)
    renderer.post.ao_full = create_target(
      renderer.device,
      width,
      height,
      "rgba8unorm",
    )
  }
  renderer.post.ao_full.view
}

///|
fn post_write(
  renderer : GpuRenderer,
  index : Int32,
  values : Array[Float],
) -> Unit {
  let pass = renderer.post.passes[index]
  for position in 0..<POST_UNIFORM_FLOATS {
    float_set(
      pass.data,
      position,
      if position < values.length() {
        values[position]
      } else {
        0.0F
      },
    )
  }
  gpu_queue_write_buffer_float(renderer.device, pass.buffer, 0, pass.data)
}

///|
fn white_view(renderer : GpuRenderer) -> JsValue {
  to_js(renderer.white_texture.view)
}

///|
fn post_textures(
  renderer : GpuRenderer,
  key : String,
  source : JsValue,
  first : JsValue,
  second : JsValue,
  third : JsValue,
  fourth : JsValue,
  lens : JsValue,
) -> GpuBindGroup {
  let cache_key = "\{key}-\{renderer.post.version}"
  let cached = js_get(to_js(renderer.post.groups), cache_key)
  if !js_is_null(cached) && !js_is_undefined(cached) {
    return from_js(cached)
  }
  let descriptor = js_object_new()
  js_set(descriptor, "layout", to_js(renderer.post.texture_layout))
  js_set(
    descriptor,
    "entries",
    to_js(
      js_array_from([
        bind_group_entry(1, source),
        bind_group_entry(2, first),
        bind_group_entry(3, second),
        bind_group_entry(4, third),
        bind_group_entry(5, fourth),
        bind_group_entry(6, renderer.scene_depth_view),
        bind_group_entry(7, to_js(renderer.post.sampler)),
        bind_group_entry(8, lens),
      ]),
    ),
  )
  let group = gpu_create_bind_group(renderer.device, descriptor)
  js_set(renderer.post.groups, cache_key, to_js(group))
  group
}

///|
fn post_descriptor(
  view : JsValue,
  load_op : String,
  store_op : String,
) -> JsObject {
  let clear = js_object_new()
  js_set(clear, "r", to_js(0.0F))
  js_set(clear, "g", to_js(0.0F))
  js_set(clear, "b", to_js(0.0F))
  js_set(clear, "a", to_js(1.0F))
  let descriptor = js_object_new()
  js_set(
    descriptor,
    "colorAttachments",
    to_js(
      js_array_from([
        color_attachment(view, js_null(), clear, load_op, store_op),
      ]),
    ),
  )
  descriptor
}

///|
fn run_post_pass(
  renderer : GpuRenderer,
  encoder : GpuCommandEncoder,
  pipeline : GpuRenderPipeline,
  index : Int32,
  textures : GpuBindGroup,
  view : JsValue,
  load_op : String,
  store_op : String,
) -> Unit {
  let pass = gpu_begin_render_pass(
    encoder,
    post_descriptor(view, load_op, store_op),
  )
  gpu_pass_set_pipeline(pass, pipeline)
  gpu_pass_set_bind_group(pass, 0, renderer.post.passes[index].bind_group)
  gpu_pass_set_bind_group(pass, 1, textures)
  gpu_pass_draw(pass, 3)
  gpu_pass_end(pass)
}

///|
fn ssr_zero() -> JsObject {
  let zero = js_object_new()
  js_set(zero, "r", to_js(0.0F))
  js_set(zero, "g", to_js(0.0F))
  js_set(zero, "b", to_js(0.0F))
  js_set(zero, "a", to_js(0.0F))
  zero
}

///|
// the two reflection passes share one set of values: the camera, the frame, the
// light and the ambient the main shader reads, and the aerial perspective that
// follows them
fn ssr_values(
  renderer : GpuRenderer,
  plan : JsValue,
  light : JsArray,
  ssr : Float,
) -> Array[Float] {
  let camera = js_get(plan, "camera")
  let position = js_vec3(js_get(camera, "position"))
  let target = js_vec3(js_get(camera, "target"))
  let light_position = js_vec3(js_get(js_get(plan, "light"), "position"))
  let environment = js_get(plan, "environment")
  // the scene carries the exposure, so does the analytic sky it is compared with
  let exposure = js_float(environment, "exposure")
  let ambient = linear_color_values(js_string(environment, "ambientColor"))
  let width : Float = from_js(js_get(plan, "width"))
  let height : Float = from_js(js_get(plan, "height"))
  let light_red : Float = from_js(js_array_get(to_js(light), 0))
  let light_green : Float = from_js(js_array_get(to_js(light), 1))
  let light_blue : Float = from_js(js_array_get(to_js(light), 2))
  [
    position.x,
    position.y,
    position.z,
    1.0F,
    target.x,
    target.y,
    target.z,
    1.0F,
    width,
    height,
    js_float(camera, "focal"),
    ssr,
    ambient[0] * exposure,
    ambient[1] * exposure,
    ambient[2] * exposure,
    js_float(environment, "ambientIntensity"),
    light_red * exposure,
    light_green * exposure,
    light_blue * exposure,
    js_float(environment, "skyStrength"),
    renderer.haze,
    renderer.haze_distance,
    0.0F,
    0.0F,
    light_position.x,
    light_position.y,
    light_position.z,
    0.0F,
    width / 2.0F,
    height / 2.0F,
    0.0F,
    0.0F,
  ]
}

///|
// the glossy opaque groups are drawn once more, into the reflection parameters
// only, over the depth of the opaque scene which is read and not written: what
// stands in front of them in a transparent group does not hide their reflection
fn render_webgpu_ssr_params(
  renderer : GpuRenderer,
  encoder : GpuCommandEncoder,
  plan : JsValue,
  light : JsArray,
  light_vp : JsFloat32Array,
  groups : Array[DrawGroup],
  opaque_count : Int32,
  depth_view : JsValue,
) -> Unit raise {
  let zero = ssr_zero()
  let descriptor = js_object_new()
  js_set(
    descriptor,
    "colorAttachments",
    to_js(
      js_array_from([
        color_attachment(
          renderer.post.ssr_material.view,
          js_null(),
          zero,
          "clear",
          "store",
        ),
        color_attachment(
          renderer.post.ssr_frame.view,
          js_null(),
          zero,
          "clear",
          "store",
        ),
        color_attachment(
          renderer.post.ssr_shading.view,
          js_null(),
          zero,
          "clear",
          "store",
        ),
        color_attachment(
          renderer.post.ssr_extra.view,
          js_null(),
          zero,
          "clear",
          "store",
        ),
      ]),
    ),
  )
  // a depth attachment that is only read carries no load or store operation
  let depth = js_object_new()
  js_set(depth, "view", depth_view)
  js_set(depth, "depthReadOnly", to_js(true))
  js_set(descriptor, "depthStencilAttachment", to_js(depth))
  let render_pass = gpu_begin_render_pass(encoder, descriptor)
  for index in 0..<opaque_count {
    if group_glossy(groups[index]) {
      draw_color_range(
        renderer,
        render_pass,
        plan,
        light,
        light_vp,
        groups,
        index,
        index + 1,
        "fallback-\{renderer.scene_version}",
        to_js(renderer.white_texture.view),
        0.0F,
        true,
        true,
      )
    }
  }
  // a transmissive surface at full opacity is written after them: it stands the
  // same test wherever no opaque surface is in front of it, and in front of another
  // such surface wherever it is nearer
  for index in opaque_count..<groups.length() {
    if group_refractive(groups[index]) {
      draw_color_range(
        renderer,
        render_pass,
        plan,
        light,
        light_vp,
        groups,
        index,
        index + 1,
        "fallback-\{renderer.scene_version}",
        to_js(renderer.white_texture.view),
        0.0F,
        true,
        true,
      )
    }
  }
  gpu_pass_end(render_pass)
}

///|
// a reflection is traced for one texel in two along each axis, from the
// parameters of the nearest of the four it covers
fn render_webgpu_ssr_trace(
  renderer : GpuRenderer,
  encoder : GpuCommandEncoder,
  plan : JsValue,
  light : JsArray,
  source_view : JsValue,
  source_key : String,
  ssr : Float,
) -> Unit {
  post_write(
    renderer,
    POST_PASS_SSR_TRACE,
    ssr_values(renderer, plan, light, ssr),
  )
  let zero = ssr_zero()
  let descriptor = js_object_new()
  js_set(
    descriptor,
    "colorAttachments",
    to_js(
      js_array_from([
        color_attachment(
          renderer.post.ssr_trace.view,
          js_null(),
          zero,
          "clear",
          "store",
        ),
        color_attachment(
          renderer.post.ssr_trace_meta.view,
          js_null(),
          zero,
          "clear",
          "store",
        ),
      ]),
    ),
  )
  let pass = gpu_begin_render_pass(encoder, descriptor)
  gpu_pass_set_pipeline(pass, renderer.post.ssr_trace_pipeline)
  gpu_pass_set_bind_group(
    pass,
    0,
    renderer.post.passes[POST_PASS_SSR_TRACE].bind_group,
  )
  let white = white_view(renderer)
  gpu_pass_set_bind_group(
    pass,
    1,
    post_textures(
      renderer,
      "ssr-trace-\{source_key}",
      source_view,
      renderer.post.ssr_material.view,
      renderer.post.ssr_frame.view,
      renderer.post.ssr_extra.view,
      white,
      white_view(renderer),
    ),
  )
  gpu_pass_draw(pass, 3)
  gpu_pass_end(pass)
}

///|
// the reflection's spatial filter: the roughness of every trace texel's surface
// is read once, then two iterations run over the half resolution trace. The
// first reads the trace, the second what the first wrote, and each stops its
// taps at the surfaces that traced them, by the trace's own depth and normal.
// The view that holds the filtered trace is what the replacement reads from
// then on
fn render_webgpu_ssr_denoise(
  renderer : GpuRenderer,
  encoder : GpuCommandEncoder,
  plan : JsValue,
) -> JsValue {
  let camera = js_get(plan, "camera")
  let position = js_vec3(js_get(camera, "position"))
  let target = js_vec3(js_get(camera, "target"))
  let width : Float = from_js(js_get(plan, "width"))
  let height : Float = from_js(js_get(plan, "height"))
  let focal = js_float(camera, "focal")
  let traced = renderer.post.ssr_trace.view
  let first = renderer.post.ssr_denoise.view
  let second = renderer.post.ssr_denoise_temporary.view
  let white = white_view(renderer)
  // the roughness of every trace texel's surface, read once for both iterations
  run_post_pass(
    renderer,
    encoder,
    renderer.post.ssr_denoise_roughness_pipeline,
    POST_PASS_SSR_DENOISE,
    post_textures(
      renderer,
      "ssr-denoise-roughness",
      white,
      white,
      renderer.post.ssr_material.view,
      renderer.post.ssr_frame.view,
      white,
      white,
    ),
    renderer.post.ssr_denoise_roughness.view,
    "clear",
    "store",
  )
  // the filter starts where the reflection's lobe is 3.25 texels wide for
  // every texel of the iteration's reach, and is whole at 7.3
  let write = fn(index : Int32, step : Float) -> Unit {
    post_write(renderer, index, [
      position.x,
      position.y,
      position.z,
      1.0F,
      target.x,
      target.y,
      target.z,
      1.0F,
      width,
      height,
      focal,
      0.0F,
      // the step, an angle in half resolution texels of the frame's height, the range
      step,
      focal * height / 4.0F,
      3.25F,
      7.3F,
    ])
  }
  write(POST_PASS_SSR_DENOISE, 1.0F)
  run_post_pass(
    renderer,
    encoder,
    renderer.post.ssr_denoise_pipeline,
    POST_PASS_SSR_DENOISE,
    post_textures(
      renderer,
      "ssr-denoise-first",
      traced,
      renderer.post.ssr_trace_meta.view,
      white,
      white,
      renderer.post.ssr_denoise_roughness.view,
      white,
    ),
    first,
    "clear",
    "store",
  )
  write(POST_PASS_SSR_DENOISE_SECOND, 2.0F)
  run_post_pass(
    renderer,
    encoder,
    renderer.post.ssr_denoise_pipeline,
    POST_PASS_SSR_DENOISE_SECOND,
    post_textures(
      renderer,
      "ssr-denoise-second",
      first,
      renderer.post.ssr_trace_meta.view,
      white,
      white,
      renderer.post.ssr_denoise_roughness.view,
      white,
    ),
    second,
    "clear",
    "store",
  )
  second
}

///|
// the reflection's radiance takes the analytic sky's place where something was
// hit: the difference, times the specular share, is added to the scene. The
// trace it reads is the filtered one where a view of it is given
fn render_webgpu_ssr_replace(
  renderer : GpuRenderer,
  encoder : GpuCommandEncoder,
  plan : JsValue,
  light : JsArray,
  source_key : String,
  ssr : Float,
  transmissive~ : Bool = false,
  trace_view~ : JsValue? = None,
) -> Unit {
  post_write(
    renderer,
    POST_PASS_SSR_REPLACE,
    ssr_values(renderer, plan, light, ssr),
  )
  // the transmissive surfaces are replaced where the composite pass left them, in
  // the resolved frame; the opaque ones in the multisampled scene, before that pass
  let attachment = color_attachment(
    if transmissive {
      renderer.post.final_frame.view
    } else {
      renderer.hdr_color_view
    },
    js_null(),
    ssr_zero(),
    "load",
    "store",
  )
  let descriptor = js_object_new()
  js_set(descriptor, "colorAttachments", to_js(js_array_from([attachment])))
  let pass = gpu_begin_render_pass(encoder, descriptor)
  gpu_pass_set_pipeline(
    pass,
    if transmissive {
      renderer.post.ssr_replace_single_pipeline
    } else {
      renderer.post.ssr_replace_pipeline
    },
  )
  gpu_pass_set_bind_group(
    pass,
    0,
    renderer.post.passes[POST_PASS_SSR_REPLACE].bind_group,
  )
  gpu_pass_set_bind_group(
    pass,
    1,
    post_textures(
      renderer,
      if trace_view is Some(_) {
        "ssr-replace-filtered-\{source_key}"
      } else {
        "ssr-replace-\{source_key}"
      },
      if trace_view is Some(view) {
        view
      } else {
        renderer.post.ssr_trace.view
      },
      renderer.post.ssr_trace_meta.view,
      renderer.post.ssr_material.view,
      renderer.post.ssr_frame.view,
      renderer.post.ssr_shading.view,
      white_view(renderer),
    ),
  )
  gpu_pass_draw(pass, 3)
  gpu_pass_end(pass)
}

///|
fn render_webgpu_ao(
  renderer : GpuRenderer,
  encoder : GpuCommandEncoder,
  plan : JsValue,
  width : Int32,
  height : Int32,
) -> Unit {
  let environment = js_get(plan, "environment")
  let camera = js_get(plan, "camera")
  let ao_width = half_size(width)
  let ao_height = half_size(height)
  let scene_width = Float::from_int(width)
  let scene_height = Float::from_int(height)
  post_write(renderer, POST_PASS_SSAO, [
    scene_width,
    scene_height,
    Float::from_int(ao_width),
    Float::from_int(ao_height),
    scene_width / scene_height,
    js_float(camera, "focal"),
    js_float(environment, "aoRadius"),
    0.0F,
  ])
  let white = white_view(renderer)
  run_post_pass(
    renderer,
    encoder,
    if renderer.quality_ao_bilateral > 0.5 {
      renderer.post.ao_occlusion_pipeline
    } else {
      renderer.post.ssao_pipeline
    },
    POST_PASS_SSAO,
    post_textures(
      renderer,
      "ssao",
      white,
      white,
      white,
      white,
      white,
      white_view(renderer),
    ),
    renderer.post.ao.view,
    "clear",
    "store",
  )
  if renderer.quality_ao_bilateral > 0.5 {
    // the raw occlusion through the joint filter into the blur's target, then up
    // to full resolution by depth, where the main pass reads it from then on;
    // the three stages share the occlusion pass's uniforms
    run_post_pass(
      renderer,
      encoder,
      renderer.post.ao_joint_pipeline,
      POST_PASS_SSAO,
      post_textures(
        renderer,
        "aoJoint",
        renderer.post.ao.view,
        white,
        white,
        white,
        white,
        white_view(renderer),
      ),
      renderer.post.ao_blur.view,
      "clear",
      "store",
    )
    run_post_pass(
      renderer,
      encoder,
      renderer.post.ao_upsample_pipeline,
      POST_PASS_SSAO,
      post_textures(
        renderer,
        "aoUpsample",
        renderer.post.ao_blur.view,
        white,
        white,
        white,
        white,
        white_view(renderer),
      ),
      ensure_ao_full_resolution(renderer, width, height),
      "clear",
      "store",
    )
    return
  }
  post_write(renderer, POST_PASS_AO_BLUR, [
    Float::from_int(ao_width),
    Float::from_int(ao_height),
    1.0F / Float::from_int(ao_width),
    1.0F / Float::from_int(ao_height),
  ])
  run_post_pass(
    renderer,
    encoder,
    renderer.post.ao_blur_pipeline,
    POST_PASS_AO_BLUR,
    post_textures(
      renderer,
      "aoBlur",
      white,
      renderer.post.ao.view,
      white,
      white,
      white,
      white_view(renderer),
    ),
    renderer.post.ao_blur.view,
    "clear",
    "store",
  )
}

///|
fn render_webgpu_blur(
  renderer : GpuRenderer,
  encoder : GpuCommandEncoder,
  key : String,
  horizontal : Int32,
  vertical : Int32,
  target : GpuTarget,
  temporary : GpuTarget,
) -> Unit {
  let white = white_view(renderer)
  let width = Float::from_int(target.width)
  let height = Float::from_int(target.height)
  post_write(renderer, horizontal, [width, height, 1.0F / width, 0.0F])
  run_post_pass(
    renderer,
    encoder,
    renderer.post.bloom_blur_pipeline,
    horizontal,
    post_textures(
      renderer,
      "\{key}Horizontal",
      target.view,
      white,
      white,
      white,
      white,
      white_view(renderer),
    ),
    temporary.view,
    "clear",
    "store",
  )
  post_write(renderer, vertical, [width, height, 0.0F, 1.0F / height])
  run_post_pass(
    renderer,
    encoder,
    renderer.post.bloom_blur_pipeline,
    vertical,
    post_textures(
      renderer,
      "\{key}Vertical",
      temporary.view,
      white,
      white,
      white,
      white,
      white_view(renderer),
    ),
    target.view,
    "clear",
    "store",
  )
}

///|
fn render_webgpu_downsample(
  renderer : GpuRenderer,
  encoder : GpuCommandEncoder,
  index : Int32,
  key : String,
  source : GpuTarget,
  target : GpuTarget,
) -> Unit {
  let white = white_view(renderer)
  let width = Float::from_int(source.width)
  let height = Float::from_int(source.height)
  post_write(renderer, index, [width, height, 1.0F / width, 1.0F / height])
  run_post_pass(
    renderer,
    encoder,
    renderer.post.bloom_downsample_pipeline,
    index,
    post_textures(
      renderer,
      key,
      source.view,
      white,
      white,
      white,
      white,
      white_view(renderer),
    ),
    target.view,
    "clear",
    "store",
  )
}

///|
fn render_webgpu_bloom(
  renderer : GpuRenderer,
  encoder : GpuCommandEncoder,
  source : JsValue,
  source_key : String,
  threshold : Float,
) -> Unit {
  let white = white_view(renderer)
  let bloom = renderer.post.bloom
  let level1 = renderer.post.level1
  let level2 = renderer.post.level2
  post_write(renderer, POST_PASS_BLOOM_EXTRACT, [
    Float::from_int(bloom.width),
    Float::from_int(bloom.height),
    0.0F,
    0.0F,
    0.0F,
    0.0F,
    0.0F,
    threshold,
  ])
  run_post_pass(
    renderer,
    encoder,
    renderer.post.bloom_pipeline,
    POST_PASS_BLOOM_EXTRACT,
    post_textures(
      renderer,
      "extract-\{source_key}",
      source,
      white,
      white,
      white,
      white,
      white_view(renderer),
    ),
    bloom.view,
    "clear",
    "store",
  )
  render_webgpu_blur(
    renderer,
    encoder,
    "bloom",
    POST_PASS_BLOOM_HORIZONTAL,
    POST_PASS_BLOOM_VERTICAL,
    bloom,
    renderer.post.bloom_temporary,
  )
  render_webgpu_downsample(
    renderer,
    encoder,
    POST_PASS_LEVEL1_DOWNSAMPLE,
    "level1Down",
    bloom,
    level1,
  )
  render_webgpu_blur(
    renderer,
    encoder,
    "level1",
    POST_PASS_LEVEL1_HORIZONTAL,
    POST_PASS_LEVEL1_VERTICAL,
    level1,
    renderer.post.level1_temporary,
  )
  render_webgpu_downsample(
    renderer,
    encoder,
    POST_PASS_LEVEL2_DOWNSAMPLE,
    "level2Down",
    level1,
    level2,
  )
  render_webgpu_blur(
    renderer,
    encoder,
    "level2",
    POST_PASS_LEVEL2_HORIZONTAL,
    POST_PASS_LEVEL2_VERTICAL,
    level2,
    renderer.post.level2_temporary,
  )
}

///|
// the depth the lens reads: one pass over the depth pre-pass, before anything gathers
fn render_webgpu_lens_depth(
  renderer : GpuRenderer,
  encoder : GpuCommandEncoder,
) -> Unit {
  let white = white_view(renderer)
  post_write(renderer, POST_PASS_LENS_DEPTH, [
    Float::from_int(renderer.post.width),
    Float::from_int(renderer.post.height),
  ])
  run_post_pass(
    renderer,
    encoder,
    renderer.post.lens_depth_pipeline,
    POST_PASS_LENS_DEPTH,
    post_textures(
      renderer, "lens-depth", white, white, white, white, white, white,
    ),
    renderer.post.lens_depth.view,
    "clear",
    "store",
  )
}

///|
// the lens blur of one frame, gathered at half resolution from the resolved frame
// and the depth the lens reads
fn render_webgpu_dof(
  renderer : GpuRenderer,
  encoder : GpuCommandEncoder,
  plan : JsValue,
  source : JsValue,
  source_key : String,
) -> Unit {
  let environment = js_get(plan, "environment")
  let white = white_view(renderer)
  post_write(renderer, POST_PASS_DOF, [
    Float::from_int(renderer.post.width),
    Float::from_int(renderer.post.height),
    Float::from_int(renderer.post.lens.width),
    Float::from_int(renderer.post.lens.height),
    0.0F,
    0.0F,
    0.0F,
    0.0F,
    0.0F,
    0.0F,
    0.0F,
    0.0F,
    0.0F,
    0.0F,
    0.0F,
    0.0F,
    0.0F,
    0.0F,
    0.0F,
    0.0F,
    js_float(environment, "aperture"),
    js_float(environment, "focus"),
    0.0F,
    0.0F,
    js_float(js_get(plan, "camera"), "focal"),
    0.0F,
    0.0F,
    0.0F,
  ])
  run_post_pass(
    renderer,
    encoder,
    renderer.post.dof_pipeline,
    POST_PASS_DOF,
    post_textures(
      renderer,
      "dof-\{source_key}",
      source,
      renderer.post.lens_depth.view,
      white,
      white,
      white,
      white,
    ),
    renderer.post.lens.view,
    "clear",
    "store",
  )
}

///|
fn render_webgpu_present(
  renderer : GpuRenderer,
  encoder : GpuCommandEncoder,
  plan : JsValue,
  source : JsValue,
  view : JsValue,
  load_op : String,
  store_op : String,
  ao_strength : Float,
  bloom_strength : Float,
  source_key : String,
  lens~ : Bool = false,
  filtered~ : Bool = true,
) -> Unit {
  let environment = js_get(plan, "environment")
  let white = white_view(renderer)
  let lit_ao = ao_strength > 0.0001
  let lit_bloom = bloom_strength > 0.0001
  let auto_exposure : Float = from_js(js_get(environment, "autoExposure"))
  let has_auto_exposure = auto_exposure > 0.0001
  if has_auto_exposure {
    post_write(renderer, POST_PASS_LUMA_DOWN, [])
    run_post_pass(
      renderer,
      encoder,
      renderer.post.luma_down_pipeline,
      POST_PASS_LUMA_DOWN,
      post_textures(
        renderer,
        "lumaDown-\{source_key}",
        source,
        white,
        white,
        white,
        white,
        white,
      ),
      renderer.post.luma_down.view,
      "clear",
      "store",
    )
    post_write(renderer, POST_PASS_LUMA_AVG, [
      js_float(environment, "exposure"),
      auto_exposure,
    ])
    run_post_pass(
      renderer,
      encoder,
      renderer.post.luma_avg_pipeline,
      POST_PASS_LUMA_AVG,
      post_textures(
        renderer,
        "lumaAvg",
        renderer.post.luma_down.view,
        white,
        white,
        white,
        white,
        white,
      ),
      renderer.post.luma_avg.view,
      "clear",
      "store",
    )
  }
  // with the lens open the frame's size, the aperture, the focus and the focal join
  let frame_width = if lens {
    Float::from_int(renderer.post.width)
  } else {
    0.0F
  }
  let frame_height = if lens {
    Float::from_int(renderer.post.height)
  } else {
    0.0F
  }
  post_write(renderer, POST_PASS_PRESENT, [
    frame_width,
    frame_height,
    if has_auto_exposure {
      1.0F
    } else {
      0.0F
    },
    0.0F,
    0.0F,
    0.0F,
    0.0F,
    0.0F,
    0.0F,
    0.0F,
    ao_strength,
    bloom_strength,
    js_float(environment, "gradeSaturation"),
    js_float(environment, "gradeContrast"),
    js_float(environment, "gradeVignette"),
    js_float(environment, "gradeLift"),
    js_float(environment, "gradeGamma"),
    js_float(environment, "gradeGain"),
    js_float(environment, "gradeTone"),
    1.0F,
    js_float(environment, "aperture"),
    js_float(environment, "focus"),
    0.0F,
    0.0F,
    js_float(js_get(plan, "camera"), "focal"),
    0.0F,
    0.0F,
    0.0F,
  ])
  let ae_tag = if has_auto_exposure { "-ae" } else { "" }
  // a still is accumulated from jittered samples and needs no edge filter: presenting
  // it through one would only blur the coverage the samples already got right
  let run_aa = renderer.quality_aa > 0.5 && filtered
  let present_view = if run_aa {
    if renderer.post.aa_frame.width != renderer.post.width ||
      renderer.post.aa_frame.height != renderer.post.height {
      destroy_target(renderer.post.aa_frame)
      renderer.post.aa_frame = create_target(
        renderer.device,
        renderer.post.width,
        renderer.post.height,
        renderer.format,
      )
      renderer.post.groups = js_object_new()
      renderer.post.version = renderer.post.version + 1
    }
    renderer.post.aa_frame.view
  } else {
    view
  }
  run_post_pass(
    renderer,
    encoder,
    if lens {
      renderer.post.present_lens_pipeline
    } else {
      renderer.post.present_pipeline
    },
    POST_PASS_PRESENT,
    post_textures(
      renderer,
      if lens {
        "presentLens-\{source_key}\{ae_tag}"
      } else {
        "present-\{source_key}\{ae_tag}"
      },
      source,
      if has_auto_exposure {
        renderer.post.luma_avg.view
      } else if lit_ao {
        // what the main pass read: the blur's target, or the joint filter's
        renderer.ao_view
      } else {
        white
      },
      if lit_bloom {
        renderer.post.bloom.view
      } else {
        white
      },
      if lit_bloom {
        renderer.post.level1.view
      } else {
        white
      },
      if lit_bloom {
        renderer.post.level2.view
      } else {
        white
      },
      if lens {
        renderer.post.lens.view
      } else {
        white
      },
    ),
    present_view,
    if run_aa {
      "clear"
    } else {
      load_op
    },
    if run_aa {
      "store"
    } else {
      store_op
    },
  )
  if run_aa {
    post_write(renderer, POST_PASS_AA, [
      1.0F / Float::from_int(renderer.post.width),
      1.0F / Float::from_int(renderer.post.height),
    ])
    run_post_pass(
      renderer,
      encoder,
      renderer.post.aa_pipeline,
      POST_PASS_AA,
      post_textures(
        renderer,
        "postAA",
        renderer.post.aa_frame.view,
        white,
        white,
        white,
        white,
        white,
      ),
      view,
      load_op,
      store_op,
    )
  }
}

///|
// the table of the frame's probe, indexed by world azimuth and height: the texel keeps
// the probe's samples off the seams of its faces. The probe was drawn by encoders of its
// own, so it is complete before this one runs; the table holds radiance without the
// exposure the probe carries
fn render_webgpu_scene_table(
  renderer : GpuRenderer,
  encoder : GpuCommandEncoder,
  plan : JsValue,
) -> Unit {
  let data = renderer.post.scene_table_data
  float_set(data, 0, 0.5F / Float::from_int(renderer.probe_face))
  float_set(data, 1, js_float(js_get(plan, "environment"), "exposure"))
  float_set(data, 2, 0.0F)
  float_set(data, 3, 0.0F)
  gpu_queue_write_buffer_float(
    renderer.device,
    renderer.post.scene_table_buffer,
    0,
    data,
  )
  let blank = js_object_new()
  js_set(blank, "r", to_js(0.0F))
  js_set(blank, "g", to_js(0.0F))
  js_set(blank, "b", to_js(0.0F))
  js_set(blank, "a", to_js(0.0F))
  let attachment = color_attachment(
    renderer.post.scene_table.view,
    js_null(),
    blank,
    "clear",
    "store",
  )
  let descriptor = js_object_new()
  js_set(descriptor, "colorAttachments", to_js(js_array_from([attachment])))
  let pass = gpu_begin_render_pass(encoder, descriptor)
  gpu_pass_set_pipeline(pass, renderer.post.scene_table_pipeline)
  gpu_pass_set_bind_group(pass, 0, renderer.post.probe_group)
  gpu_pass_set_bind_group(pass, 1, renderer.post.scene_table_group)
  gpu_pass_draw(pass, 3)
  gpu_pass_end(pass)
}

///|
// the far surface of what the transmissive draws enclose: the depth pre-pass's own
// draw, with the greater compare over a buffer cleared to zero, so a pixel keeps the
// farthest face whatever the winding of the mesh
fn render_webgpu_back_depth(
  renderer : GpuRenderer,
  encoder : GpuCommandEncoder,
  plan : JsValue,
  groups : Array[DrawGroup],
  from : Int32,
) -> Unit raise {
  let camera_vp = camera_view_projection(plan)
  for index in 0..<16 {
    float_set(renderer.post.depth_data, index, float_get(camera_vp, index))
  }
  let descriptor = depth_only_descriptor(
    depth_attachment(renderer.back_depth_view, "store", clear=0.0F),
  )
  let pass = gpu_begin_render_pass(encoder, descriptor)
  gpu_pass_set_pipeline(pass, renderer.post.far_depth_pipeline)
  for index in from..<groups.length() {
    let group = groups[index]
    if js_float(group.first, "transmission") > 0.0001 {
      let slot = draw_slot(renderer, index)
      let instance = ensure_gpu_instance(renderer, plan, group)
      write_shadow_uniform(
        renderer,
        slot,
        renderer.post.depth_data,
        draw_bone_base(group.first),
        SHADOW_SLOT_COUNT - 1,
      )
      gpu_pass_set_bind_group_at(
        pass,
        0,
        slot.shadow_bind_group,
        (SHADOW_SLOT_COUNT - 1) * SHADOW_SLOT_BYTES,
      )
      let mesh = gpu_renderer_mesh(renderer, group.first)
      if mesh.is_lines {
        continue
      }
      gpu_pass_set_vertex_buffer(pass, 0, mesh.vertex_buffer)
      gpu_pass_set_vertex_buffer(pass, 1, instance.buffer)
      gpu_pass_set_index_buffer(pass, mesh.index_buffer, "uint32")
      gpu_draw_blocks(pass, group, @core.CLUSTER_VIEW, mesh, instance.count)
    }
  }
  gpu_pass_end(pass)
}

///|
fn render_webgpu_depth(
  renderer : GpuRenderer,
  encoder : GpuCommandEncoder,
  plan : JsValue,
  groups : Array[DrawGroup],
  count : Int32,
  target~ : JsValue,
) -> Unit raise {
  let camera_vp = camera_view_projection(plan)
  for index in 0..<16 {
    float_set(renderer.post.depth_data, index, float_get(camera_vp, index))
  }
  let descriptor = depth_only_descriptor(depth_attachment(target, "store"))
  let pass = gpu_begin_render_pass(encoder, descriptor)
  gpu_pass_set_pipeline(pass, renderer.post.depth_pipeline)
  for index in 0..<count {
    let group = groups[index]
    let slot = draw_slot(renderer, index)
    let instance = ensure_gpu_instance(renderer, plan, group)
    write_shadow_uniform(
      renderer,
      slot,
      renderer.post.depth_data,
      draw_bone_base(group.first),
      SHADOW_SLOT_COUNT - 1,
    )
    gpu_pass_set_bind_group_at(
      pass,
      0,
      slot.shadow_bind_group,
      (SHADOW_SLOT_COUNT - 1) * SHADOW_SLOT_BYTES,
    )
    let mesh = gpu_renderer_mesh(renderer, group.first)
    gpu_pass_set_vertex_buffer(pass, 0, mesh.vertex_buffer)
    gpu_pass_set_vertex_buffer(pass, 1, instance.buffer)
    gpu_pass_set_index_buffer(pass, mesh.index_buffer, "uint32")
    gpu_draw_blocks(pass, group, @core.CLUSTER_VIEW, mesh, instance.count)
  }
  gpu_pass_end(pass)
}
