///|
#external
priv type GpuDevice

///|
#external
priv type GpuContext

///|
#external
priv type GpuTexture

///|
#external
priv type GpuTextureView

///|
#external
priv type GpuSampler

///|
#external
priv type GpuShaderModule

///|
#external
priv type GpuRenderPipeline

///|
#external
priv type GpuBindGroupLayout

///|
#external
priv type GpuPipelineLayout

///|
#external
priv type GpuBuffer

///|
#external
priv type GpuBindGroup

///|
#external
priv type GpuCommandEncoder

///|
#external
priv type GpuCommandBuffer

///|
#external
priv type GpuRenderPassEncoder

///|
priv struct WebGpuMesh {
  vertex_buffer : GpuBuffer
  index_buffer : GpuBuffer
  vertex_count : Int32
  index_count : Int32
  index_source : JsValue
  mut digest : String
  mut coloured : Bool
  is_lines : Bool
  half : (Float, Float, Float)
}

///|
priv struct WebGpuTexture {
  id : Int32
  texture : GpuTexture
  view : GpuTextureView
  sampler : GpuSampler
  wrap : Int32
  filter : Int32
  anisotropy : Int32
  digest : String
  mut ramp_buffer : GpuBuffer?
  mut ramp_width : Int32
  mut ramp_height : Int32
}

///|
priv struct WebGpuInstance {
  buffer : GpuBuffer
  count : Int32
  mut snapshot : String
  // the plan the snapshot was last taken for: the passes of one frame ask the same
  mut plan : JsValue
}

///|
priv struct GpuSlot {
  buffer : GpuBuffer
  shadow_buffer : GpuBuffer
  shadow_bind_group : GpuBindGroup
  data : JsFloat32Array
  shadow_data : JsFloat32Array
  mut texture_id : Int32
  mut normal_texture_id : Int32
  mut roughness_texture_id : Int32
  mut emissive_texture_id : Int32
  mut metallic_texture_id : Int32
  mut ao_texture_id : Int32
  mut height_texture_id : Int32
  mut light_ramp_texture_id : Int32
  mut light_ramp_bind_group : JsValue
  mut outline_mask_width : Int32
  mut outline_mask_height : Int32
  mut outline_bind_group : JsValue
  mut texture_bind_group : JsValue
  mut scene_key : String
  mut sky_key : String
  mut ao_key : String
  mut sampler_version : Int32
}

///|
priv struct GpuRenderer {
  canvas : JsObject
  device : GpuDevice
  context : GpuContext
  format : String
  gpu_meshes : Array[WebGpuMesh]
  particle_orb_mesh : WebGpuMesh
  custom_meshes : FixedArray[WebGpuMesh?]
  custom_textures : FixedArray[WebGpuTexture?]
  mut white_texture : WebGpuTexture
  mut flat_normal_texture : WebGpuTexture
  shadow_texture : GpuTexture
  shadow_view : GpuTextureView
  shadow_sampler : GpuSampler
  shadow_pipeline : GpuRenderPipeline
  // the main shader's module, the layout and the format of its pipelines, and its sixteen
  // sets of colour pipelines by the four constants; the lean one is made with the renderer,
  // the others when their lever turns on
  shader_module : GpuShaderModule
  pipeline_layout : JsValue
  light_ramp_layout : GpuBindGroupLayout
  outline_layout : GpuBindGroupLayout
  outline_pipeline_layout : JsValue
  light_ramp_fallback : GpuBuffer
  color_variants : FixedArray[ColorPipelines?]
  mut line_pipelines : ColorPipelines?
  // the outlined shell: one module and one pipeline per colour target it draws into
  mut outline_module : GpuShaderModule?
  mut outline_pipeline : GpuRenderPipeline?
  mut outline_hdr_pipeline : GpuRenderPipeline?
  mut outline_single_pipeline : GpuRenderPipeline?
  mut quality_indirect : Float
  // whether the frame's draws read the probe's table: set by the colour pass before any
  // path returns, since the draws of either path choose their pipelines by it
  mut frame_indirect : Bool
  // the probe the table on hand was made from
  mut scene_table_key : String
  param_pipeline : GpuRenderPipeline
  scene_sampler : GpuSampler
  slots : Array[GpuSlot]
  // what a slot is made from, for the draws past the sixty-four made at start
  shadow_layout : GpuBindGroupLayout
  mut width : Int32
  mut height : Int32
  mut depth_texture : JsValue
  mut color_texture : JsValue
  mut scene_texture : JsValue
  mut depth_view : JsValue
  mut color_view : JsValue
  mut hdr_color_texture : JsValue
  mut hdr_color_view : JsValue
  mut sky_view : JsValue
  mut sky_key : String
  mut sky_model : Float
  mut sky_scale : Float
  mut ao_view : JsValue
  mut ao_key : String
  mut ao_strength : Float
  mut quality_ssr : Float
  mut quality_ao : Float
  mut quality_bloom : Float
  mut quality_soft : Float
  mut quality_parallax : Float
  mut quality_refraction : Float
  mut quality_aa : Float
  mut quality_denoise : Float
  mut quality_volume_denoise : Float
  mut quality_ao_bilateral : Float
  mut volume_resolution : Float
  mut volume_steps : Int32
  mut profile_stop : Int32
  mut profile_step : Int32
  mut encoder_flushed : Bool
  mut frames_in_flight : Int32
  profile_names : Array[String]
  mut anisotropy : Int32
  mut sampler_version : Int32
  mut haze : Float
  mut haze_distance : Float
  mut jitter_x : Float
  mut jitter_y : Float
  // the declared history (temporal.mbt has its rules), and where the frame before
  // this one drew the world from
  temporal : TemporalState
  temporal_previous : FixedArray[Float]
  mut lens_x : Float
  mut lens_y : Float
  mut lens_focus : Float
  mut still : Bool
  mut still_first : Bool
  mut still_weight : Float
  mut still_shadows : Bool
  // the scene probe: what the structure pass reads by direction, and what it
  // was drawn for
  mut probe_key : String
  mut probe_face : Int32
  // the round the faces are drawn on
  probe_schedule : ProbeSchedule
  // where the probe on hand stands: the structure's centre, or the scene's own
  mut probe_centre : Vec3F
  lamp_shadow_view : JsValue
  lamp_layer_views : FixedArray[JsValue]
  lamp_shadow_data : JsFloat32Array
  palette : GpuBuffer
  mut lamp_shadows : Float
  lamp_matrices : JsFloat32Array
  features : JsObject
  mut scene_view : JsValue
  mut scene_version : Int32
  mut scene_depth_texture : JsValue
  mut scene_depth_view : JsValue
  mut back_depth_texture : JsValue
  mut back_depth_view : JsValue
  mut outline_mask_texture : JsValue
  mut outline_mask_view : JsValue
  mut outline_mask_ready : Bool
  mut overlay_depth_texture : JsValue
  mut overlay_depth_view : JsValue
  mut overlay_frame : JsValue
  mut overlay_frame_view : JsValue
  post : GpuPost
  installation_cache : InstallationCache
  instance_entries : JsObject
  instance_order : Array[String]
  retired_buffers : Array[GpuBuffer]
}

///|
fn vertex_attribute(
  location : Int32,
  offset : Int32,
  components : Int32,
) -> JsObject {
  raw_vertex_attribute(
    location,
    offset,
    if components == 4 {
      "float32x4"
    } else if components == 2 {
      "float32x2"
    } else {
      "float32x3"
    },
  )
}

///|
fn raw_vertex_attribute(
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
fn vertex_buffer_descriptor(normals : Bool) -> JsObject {
  let buffer = js_object_new()
  let geometry = if normals {
    [
      vertex_attribute(0, 0, 3),
      vertex_attribute(1, 12, 3),
      vertex_attribute(2, 24, 2),
    ]
  } else {
    [vertex_attribute(0, 0, 3)]
  }
  // the packed colour, the bone indices and the weights follow the uv
  let attributes = js_array_from(
    geometry +
    [
      raw_vertex_attribute(10, 32, "unorm8x4"),
      raw_vertex_attribute(11, 36, "uint8x4"),
      raw_vertex_attribute(12, 40, "unorm8x4"),
    ],
  )
  js_set(buffer, "arrayStride", to_js(VERTEX_STRIDE))
  js_set(buffer, "attributes", to_js(attributes))
  buffer
}

///|
fn instance_buffer_descriptor(normals : Bool) -> JsObject {
  let buffer = js_object_new()
  let model = [
    vertex_attribute(3, 0, 4),
    vertex_attribute(4, 16, 4),
    vertex_attribute(5, 32, 4),
    vertex_attribute(6, 48, 4),
  ]
  let attributes = if normals {
    js_array_from(
      model +
      [
        vertex_attribute(7, 64, 3),
        vertex_attribute(8, 76, 3),
        vertex_attribute(9, 88, 3),
      ],
    )
  } else {
    js_array_from(model)
  }
  js_set(buffer, "arrayStride", to_js(INSTANCE_FLOATS * 4))
  js_set(buffer, "stepMode", to_js("instance"))
  js_set(buffer, "attributes", to_js(attributes))
  buffer
}

///|
const UNIFORM_BYTES : Int32 = 912

///|
// a view-projection matrix, then the draw's first palette slot
const SHADOW_UNIFORM_BYTES : Int32 = 80

///|
// dynamic offsets are multiples of 256 bytes
const SHADOW_SLOT_BYTES : Int32 = 256

///|
// the key light's shadow, one per lamp, then the depth pre-pass
const SHADOW_SLOT_COUNT : Int32 = 2 + @core.MAX_LAMPS

///|
// every palette of every frame: four words per bone slot
const PALETTE_BYTES : Int32 = @core.MAX_PALETTE_SLOTS * 16 * 4

///|
fn primitive_descriptor() -> JsObject {
  let primitive = js_object_new()
  js_set(primitive, "topology", to_js("triangle-list"))
  js_set(primitive, "cullMode", to_js("none"))
  primitive
}

///|
fn depth_stencil_descriptor() -> JsObject {
  let depth = js_object_new()
  js_set(depth, "format", to_js("depth24plus"))
  js_set(depth, "depthWriteEnabled", to_js(true))
  js_set(depth, "depthCompare", to_js("less"))
  depth
}

///|
fn shadow_depth_stencil_descriptor() -> JsObject {
  let depth = depth_stencil_descriptor()
  js_set(depth, "depthBias", to_js(4))
  js_set(depth, "depthBiasSlopeScale", to_js(2.0F))
  depth
}

///|
fn create_shadow_pipeline(
  device : GpuDevice,
  shader_module : GpuShaderModule,
  layout : JsValue,
) -> GpuRenderPipeline {
  let vertex = js_object_new()
  js_set(vertex, "module", to_js(shader_module))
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
  let descriptor = js_object_new()
  js_set(descriptor, "layout", layout)
  js_set(descriptor, "vertex", to_js(vertex))
  js_set(descriptor, "primitive", to_js(primitive_descriptor()))
  js_set(descriptor, "depthStencil", to_js(shadow_depth_stencil_descriptor()))
  gpu_create_render_pipeline(device, descriptor)
}

///|
fn layout_entry(binding : Int32, kind : String, detail : JsObject) -> JsObject {
  let entry = js_object_new()
  js_set(entry, "binding", to_js(binding))
  js_set(entry, "visibility", to_js(0x3))
  js_set(entry, kind, to_js(detail))
  entry
}

///|
// a sampled texture or sampler the fragment stage alone reads: the vertex
// stage's sampled-texture budget is 16, and every entry visible to both counts
fn layout_entry_fragment(
  binding : Int32,
  kind : String,
  detail : JsObject,
) -> JsObject {
  let entry = js_object_new()
  js_set(entry, "binding", to_js(binding))
  js_set(entry, "visibility", to_js(0x2))
  js_set(entry, kind, to_js(detail))
  entry
}

///|
fn bind_group_layout_descriptor() -> JsObject {
  let entries : Array[JsObject] = []
  entries.push(layout_entry(WGPU_BIND_UNIFORM, "buffer", js_object_new()))
  entries.push(
    layout_entry_fragment(
      WGPU_BIND_SHADOW_MAP,
      "texture",
      sampler_type("depth"),
    ),
  )
  entries.push(
    layout_entry_fragment(
      WGPU_BIND_SHADOW_SAMPLER,
      "sampler",
      sampler_type("comparison"),
    ),
  )
  for
    binding in [
      WGPU_BIND_BASE_TEX,
      WGPU_BIND_NORMAL_TEX,
      WGPU_BIND_ROUGHNESS_TEX,
      WGPU_BIND_EMISSIVE_TEX,
      WGPU_BIND_METALLIC_TEX,
      WGPU_BIND_SCENE_TEX,
      WGPU_BIND_AO_MAP,
      WGPU_BIND_HEIGHT_MAP,
    ] {
    entries.push(
      layout_entry_fragment(binding, "texture", sampler_type("float")),
    )
    entries.push(
      layout_entry_fragment(binding + 1, "sampler", sampler_type("filtering")),
    )
  }
  entries.push(
    layout_entry_fragment(
      WGPU_BIND_SCENE_DEPTH,
      "texture",
      sampler_type("depth"),
    ),
  )
  entries.push(
    layout_entry_fragment(WGPU_BIND_SKY_TABLE, "texture", sampler_type("float")),
  )
  let lamp_shadow_type = sampler_type("depth")
  js_set(lamp_shadow_type, "viewDimension", to_js("2d-array"))
  entries.push(
    layout_entry_fragment(WGPU_BIND_LAMP_SHADOW, "texture", lamp_shadow_type),
  )
  entries.push(
    layout_entry_fragment(WGPU_BIND_AO_TEX, "texture", sampler_type("float")),
  )
  entries.push(
    layout_entry(WGPU_BIND_PALETTE, "buffer", storage_type("read-only-storage")),
  )
  entries.push(
    layout_entry_fragment(
      WGPU_BIND_FIELD_SHADOW,
      "texture",
      sampler_type("float"),
    ),
  )
  entries.push(
    layout_entry_fragment(
      WGPU_BIND_BACK_DEPTH,
      "texture",
      sampler_type("depth"),
    ),
  )
  entries.push(
    layout_entry_fragment(
      WGPU_BIND_SCENE_TABLE,
      "texture",
      sampler_type("float"),
    ),
  )
  let descriptor = js_object_new()
  js_set(descriptor, "entries", to_js(js_array_from(entries)))
  descriptor
}

///|
// the outline shell reads only the uniform, the palette and its depth mask, so
// it takes a small layout of its own rather than the main group's sixteen maps
fn outline_layout_descriptor() -> JsObject {
  let entries : Array[JsObject] = []
  entries.push(layout_entry(0, "buffer", js_object_new()))
  entries.push(
    layout_entry(WGPU_BIND_PALETTE, "buffer", storage_type("read-only-storage")),
  )
  entries.push(layout_entry_fragment(24, "texture", sampler_type("depth")))
  let descriptor = js_object_new()
  js_set(descriptor, "entries", to_js(js_array_from(entries)))
  descriptor
}

///|
// the light ramp is the one sampled texture that does not fit the main group's
// sixteen: it lives in its own group so the main layout stays within the limit
fn light_ramp_layout_descriptor() -> JsObject {
  let entries : Array[JsObject] = []
  entries.push(
    layout_entry_fragment(0, "buffer", storage_type("read-only-storage")),
  )
  let descriptor = js_object_new()
  js_set(descriptor, "entries", to_js(js_array_from(entries)))
  descriptor
}

///|
// the palette is read by the vertex stage of every pass that skins: the shadow
// pass, the lamp shadows and the depth pre-pass share this layout
fn storage_type(kind : String) -> JsObject {
  let buffer = js_object_new()
  js_set(buffer, "type", to_js(kind))
  buffer
}

///|
fn shadow_layout_descriptor() -> JsObject {
  let entries : Array[JsObject] = []
  // every pass that skins keeps its own view-projection in the same buffer
  // and binds it at a dynamic offset
  let uniform = js_object_new()
  js_set(uniform, "type", to_js("uniform"))
  js_set(uniform, "hasDynamicOffset", to_js(true))
  entries.push(layout_entry(0, "buffer", uniform))
  entries.push(layout_entry(1, "buffer", storage_type("read-only-storage")))
  let descriptor = js_object_new()
  js_set(descriptor, "entries", to_js(js_array_from(entries)))
  descriptor
}

///|
fn pipeline_layout_descriptor(layout : GpuBindGroupLayout) -> JsObject {
  let descriptor = js_object_new()
  js_set(descriptor, "bindGroupLayouts", to_js(js_array_from([to_js(layout)])))
  descriptor
}

///|
fn pipeline_layout_pair_descriptor(
  first : GpuBindGroupLayout,
  second : GpuBindGroupLayout,
) -> JsObject {
  let descriptor = js_object_new()
  js_set(
    descriptor,
    "bindGroupLayouts",
    to_js(js_array_from([to_js(first), to_js(second)])),
  )
  descriptor
}

///|
fn sampler_type(kind : String) -> JsObject {
  let detail = js_object_new()
  js_set(
    detail,
    if kind == "comparison" || kind == "filtering" {
      "type"
    } else {
      "sampleType"
    },
    to_js(kind),
  )
  detail
}

///|
fn create_color_pipeline(
  device : GpuDevice,
  shader_module : GpuShaderModule,
  format : String,
  blended : Bool,
  sample_count : Int32,
  layout : JsValue,
  compare : String,
  blend_depth_write : Bool,
  depth_format~ : String = "depth24plus",
  additive~ : Bool = false,
  refractive~ : Bool = false,
  indirect~ : Bool = false,
  parallax~ : Bool = false,
  specular_aa~ : Bool = false,
  cutout~ : Bool = false,
  shell~ : Bool = false,
) -> GpuRenderPipeline {
  let vertex = js_object_new()
  js_set(vertex, "module", to_js(shader_module))
  js_set(vertex, "entryPoint", to_js("vertexMain"))
  js_set(
    vertex,
    "buffers",
    to_js(
      js_array_from([
        vertex_buffer_descriptor(true),
        instance_buffer_descriptor(true),
      ]),
    ),
  )
  let target = js_object_new()
  js_set(target, "format", to_js(format))
  let depth = depth_stencil_descriptor()
  js_set(depth, "format", to_js(depth_format))
  js_set(depth, "depthCompare", to_js(compare))
  if blended {
    let color_blend = js_object_new()
    js_set(
      color_blend,
      "srcFactor",
      to_js(if additive { "one" } else { "src-alpha" }),
    )
    js_set(
      color_blend,
      "dstFactor",
      to_js(if additive { "one" } else { "one-minus-src-alpha" }),
    )
    js_set(color_blend, "operation", to_js("add"))
    let alpha_blend = js_object_new()
    js_set(alpha_blend, "srcFactor", to_js("one"))
    js_set(
      alpha_blend,
      "dstFactor",
      to_js(if additive { "one" } else { "one-minus-src-alpha" }),
    )
    js_set(alpha_blend, "operation", to_js("add"))
    let blend = js_object_new()
    js_set(blend, "color", to_js(color_blend))
    js_set(blend, "alpha", to_js(alpha_blend))
    js_set(target, "blend", to_js(blend))
    js_set(depth, "depthWriteEnabled", to_js(blend_depth_write))
  }
  let fragment = js_object_new()
  js_set(fragment, "module", to_js(shader_module))
  js_set(fragment, "entryPoint", to_js("fragmentMain"))
  js_set(fragment, "targets", to_js(js_array_from([target])))
  if refractive || indirect || parallax || specular_aa || cutout || shell {
    // the pipeline's constants: refraction, scene indirect light, parallax occlusion search, specular AA, and the two that hold a discard
    let constants = js_object_new()
    if refractive {
      js_set(constants, "refractive", to_js(true))
    }
    if indirect {
      js_set(constants, "sceneIndirect", to_js(true))
    }
    if parallax {
      js_set(constants, "parallaxSearch", to_js(true))
    }
    if specular_aa {
      js_set(constants, "specularAA", to_js(true))
    }
    if cutout {
      js_set(constants, "cutoutPass", to_js(true))
    }
    if shell {
      js_set(constants, "shellPass", to_js(true))
    }
    js_set(fragment, "constants", to_js(constants))
  }
  let multisample = js_object_new()
  js_set(multisample, "count", to_js(sample_count))
  let descriptor = js_object_new()
  js_set(descriptor, "layout", layout)
  js_set(descriptor, "vertex", to_js(vertex))
  js_set(descriptor, "fragment", to_js(fragment))
  js_set(descriptor, "primitive", to_js(primitive_descriptor()))
  js_set(descriptor, "depthStencil", to_js(depth))
  js_set(descriptor, "multisample", to_js(multisample))
  gpu_create_render_pipeline(device, descriptor)
}

///|
// the outline draws the back of a shell expanded in screen space: front faces
// go, depth is written before the object draws, and the colour is flat
fn create_outline_pipeline(
  device : GpuDevice,
  shader_module : GpuShaderModule,
  format : String,
  sample_count : Int32,
  layout : JsValue,
  linear : Bool,
) -> GpuRenderPipeline {
  let vertex = js_object_new()
  js_set(vertex, "module", to_js(shader_module))
  js_set(vertex, "entryPoint", to_js("outlineVertex"))
  js_set(
    vertex,
    "buffers",
    to_js(
      js_array_from([
        vertex_buffer_descriptor(true),
        instance_buffer_descriptor(true),
      ]),
    ),
  )
  let target = js_object_new()
  js_set(target, "format", to_js(format))
  let fragment = js_object_new()
  js_set(fragment, "module", to_js(shader_module))
  js_set(fragment, "entryPoint", to_js("outlineFragment"))
  js_set(fragment, "targets", to_js(js_array_from([target])))
  let constants = js_object_new()
  js_set(constants, "linearPass", to_js(linear))
  js_set(fragment, "constants", to_js(constants))
  let primitive = primitive_descriptor()
  js_set(primitive, "cullMode", to_js("front"))
  let depth = js_object_new()
  js_set(depth, "format", to_js("depth24plus"))
  js_set(depth, "depthWriteEnabled", to_js(true))
  js_set(depth, "depthCompare", to_js("less"))
  let multisample = js_object_new()
  js_set(multisample, "count", to_js(sample_count))
  let descriptor = js_object_new()
  js_set(descriptor, "layout", layout)
  js_set(descriptor, "vertex", to_js(vertex))
  js_set(descriptor, "fragment", to_js(fragment))
  js_set(descriptor, "primitive", to_js(primitive))
  js_set(descriptor, "depthStencil", to_js(depth))
  js_set(descriptor, "multisample", to_js(multisample))
  gpu_create_render_pipeline(device, descriptor)
}

///|
// the outline pipeline for this target: the swapchain's, the float scene's,
// or the single-sample float scene's; made the first time a frame asks
fn ensure_outline_pipeline(
  renderer : GpuRenderer,
  hdr : Bool,
  single_sample : Bool,
) -> GpuRenderPipeline {
  let cached = if hdr {
    if single_sample {
      renderer.outline_single_pipeline
    } else {
      renderer.outline_hdr_pipeline
    }
  } else {
    renderer.outline_pipeline
  }
  match cached {
    Some(pipeline) => pipeline
    None => {
      let shader = match renderer.outline_module {
        Some(shader) => shader
        None => {
          let shader = gpu_create_shader_module(
            renderer.device,
            outline_shader(),
          )
          renderer.outline_module = Some(shader)
          shader
        }
      }
      let pipeline = create_outline_pipeline(
        renderer.device,
        shader,
        if hdr {
          "rgba16float"
        } else {
          renderer.format
        },
        if single_sample {
          1
        } else {
          4
        },
        renderer.outline_pipeline_layout,
        hdr,
      )
      if hdr {
        if single_sample {
          renderer.outline_single_pipeline = Some(pipeline)
        } else {
          renderer.outline_hdr_pipeline = Some(pipeline)
        }
      } else {
        renderer.outline_pipeline = Some(pipeline)
      }
      pipeline
    }
  }
}

///|
// the main shader's colour pipelines: opaque, blended below full opacity in the automatic
// mode, and additive; for the swapchain's format, the float scene's, and the single-sample
// float scene's
priv struct ColorPipelines {
  plain : GpuRenderPipeline
  blended : GpuRenderPipeline
  additive : GpuRenderPipeline
  hdr : GpuRenderPipeline
  hdr_blended : GpuRenderPipeline
  hdr_additive : GpuRenderPipeline
  single : GpuRenderPipeline
  single_blended : GpuRenderPipeline
  single_additive : GpuRenderPipeline
}

///|
// the nine from one shader module; with `refractive` on they carry the two-interface
// search, with `indirect` the scene's indirect light
fn create_color_pipelines(
  device : GpuDevice,
  shader_module : GpuShaderModule,
  format : String,
  layout : JsValue,
  refractive : Bool,
  indirect : Bool,
  parallax~ : Bool = false,
  specular_aa~ : Bool = false,
  cutout~ : Bool = false,
  shell~ : Bool = false,
) -> ColorPipelines {
  ColorPipelines::{
    plain: create_color_pipeline(
      device,
      shader_module,
      format,
      false,
      4,
      layout,
      "less",
      false,
      refractive~,
      indirect~,
      parallax~,
      specular_aa~,
      cutout~,
      shell~,
    ),
    blended: create_color_pipeline(
      device,
      shader_module,
      format,
      true,
      4,
      layout,
      "less",
      false,
      refractive~,
      indirect~,
      parallax~,
      specular_aa~,
      cutout~,
      shell~,
    ),
    additive: create_color_pipeline(
      device,
      shader_module,
      format,
      true,
      4,
      layout,
      "less",
      false,
      additive=true,
      refractive~,
      indirect~,
      parallax~,
      specular_aa~,
      cutout~,
      shell~,
    ),
    hdr: create_color_pipeline(
      device,
      shader_module,
      "rgba16float",
      false,
      4,
      layout,
      "less",
      false,
      refractive~,
      indirect~,
      parallax~,
      specular_aa~,
      cutout~,
      shell~,
    ),
    hdr_blended: create_color_pipeline(
      device,
      shader_module,
      "rgba16float",
      true,
      4,
      layout,
      "less",
      false,
      refractive~,
      indirect~,
      parallax~,
      specular_aa~,
      cutout~,
      shell~,
    ),
    hdr_additive: create_color_pipeline(
      device,
      shader_module,
      "rgba16float",
      true,
      4,
      layout,
      "less",
      false,
      additive=true,
      refractive~,
      indirect~,
      parallax~,
      specular_aa~,
      cutout~,
      shell~,
    ),
    single: create_color_pipeline(
      device,
      shader_module,
      "rgba16float",
      false,
      1,
      layout,
      "less",
      false,
      depth_format="depth32float",
      refractive~,
      indirect~,
      parallax~,
      specular_aa~,
      cutout~,
      shell~,
    ),
    single_blended: create_color_pipeline(
      device,
      shader_module,
      "rgba16float",
      true,
      1,
      layout,
      "less",
      false,
      depth_format="depth32float",
      refractive~,
      indirect~,
      parallax~,
      specular_aa~,
      cutout~,
      shell~,
    ),
    single_additive: create_color_pipeline(
      device,
      shader_module,
      "rgba16float",
      true,
      1,
      layout,
      "less",
      false,
      depth_format="depth32float",
      additive=true,
      refractive~,
      indirect~,
      parallax~,
      specular_aa~,
      cutout~,
      shell~,
    ),
  }
}

///|
// the colour pipelines a draw shades by, out of forty-eight sets that differ by the module's
// six constants (refraction, scene indirect light, parallax occlusion search, specular
// antialiasing, and whether the pipeline holds a cutout's or a shell's discard); each is
// made lazily
fn color_pipelines_of(
  renderer : GpuRenderer,
  refractive : Bool,
  indirect : Bool,
  parallax~ : Bool = false,
  specular_aa~ : Bool = false,
  cutout~ : Bool = false,
  shell~ : Bool = false,
) -> ColorPipelines {
  let index = (if specular_aa { 8 } else { 0 }) +
    (if parallax { 4 } else { 0 }) +
    (if indirect { 2 } else { 0 }) +
    (if refractive { 1 } else { 0 }) +
    (if cutout { 16 } else { 0 }) +
    (if shell { 32 } else { 0 })
  match renderer.color_variants[index] {
    Some(set) => set
    None => {
      let set = create_color_pipelines(
        renderer.device,
        renderer.shader_module,
        renderer.format,
        renderer.pipeline_layout,
        refractive,
        indirect,
        parallax~,
        specular_aa~,
        cutout~,
        shell~,
      )
      renderer.color_variants[index] = Some(set)
      set
    }
  }
}

///|
fn line_pipelines_of(renderer : GpuRenderer) -> ColorPipelines {
  match renderer.line_pipelines {
    Some(set) => set
    None => {
      let line_module = gpu_create_shader_module(renderer.device, line_shader())
      let set = create_color_pipelines(
        renderer.device,
        line_module,
        renderer.format,
        renderer.pipeline_layout,
        false,
        false,
      )
      renderer.line_pipelines = Some(set)
      set
    }
  }
}

///|
// one of a set's nine: additive (2), blended below full opacity in the automatic mode
// (1), or opaque; for the swapchain's format, the float scene's, or the single-sample
// float scene's
fn color_pipeline(
  set : ColorPipelines,
  blended : Int32,
  hdr : Bool,
  single_sample : Bool,
) -> GpuRenderPipeline {
  match (blended, single_sample, hdr) {
    (2, true, _) => set.single_additive
    (2, false, true) => set.hdr_additive
    (2, _, _) => set.additive
    (1, true, _) => set.single_blended
    (1, false, true) => set.hdr_blended
    (1, _, _) => set.blended
    (_, true, _) => set.single
    (_, false, true) => set.hdr
    _ => set.plain
  }
}

///|
// three colour targets over the depth of the pre-pass, which is only read: a
// fragment that passes is one the scene drew there, so the reflection lands on the
// surface and not on what stands in front of it
fn create_param_pipeline(
  device : GpuDevice,
  shader_module : GpuShaderModule,
  layout : JsValue,
) -> GpuRenderPipeline {
  let vertex = js_object_new()
  js_set(vertex, "module", to_js(shader_module))
  js_set(vertex, "entryPoint", to_js("paramVertex"))
  js_set(
    vertex,
    "buffers",
    to_js(
      js_array_from([
        vertex_buffer_descriptor(true),
        instance_buffer_descriptor(true),
      ]),
    ),
  )
  let material = js_object_new()
  js_set(material, "format", to_js("rgba16float"))
  let frame = js_object_new()
  js_set(frame, "format", to_js("rgba16float"))
  let shading = js_object_new()
  js_set(shading, "format", to_js("rgba16float"))
  let kept = js_object_new()
  js_set(kept, "format", to_js("r16float"))
  let fragment = js_object_new()
  js_set(fragment, "module", to_js(shader_module))
  js_set(fragment, "entryPoint", to_js("paramMain"))
  js_set(
    fragment,
    "targets",
    to_js(js_array_from([material, frame, shading, kept])),
  )
  let depth = depth_stencil_descriptor()
  js_set(depth, "format", to_js("depth32float"))
  js_set(depth, "depthWriteEnabled", to_js(false))
  js_set(depth, "depthCompare", to_js("less-equal"))
  let descriptor = js_object_new()
  js_set(descriptor, "layout", layout)
  js_set(descriptor, "vertex", to_js(vertex))
  js_set(descriptor, "fragment", to_js(fragment))
  js_set(descriptor, "primitive", to_js(primitive_descriptor()))
  js_set(descriptor, "depthStencil", to_js(depth))
  gpu_create_render_pipeline(device, descriptor)
}

///|
fn buffer_resource(buffer : GpuBuffer) -> JsObject {
  let resource = js_object_new()
  js_set(resource, "buffer", to_js(buffer))
  resource
}

///|
fn bind_group_entry(binding : Int32, resource : JsValue) -> JsObject {
  let entry = js_object_new()
  js_set(entry, "binding", to_js(binding))
  js_set(entry, "resource", to_js(resource))
  entry
}

///|
// the slot a draw takes its per-draw uniforms from: the first sixty-four
// exist from the start, and one more is made whenever a plan reaches past
// them, up to the most entities a world holds
fn draw_slot(renderer : GpuRenderer, index : Int32) -> GpuSlot {
  while renderer.slots.length() <= index {
    renderer.slots.push(
      create_slot(renderer.device, renderer.shadow_layout, renderer.palette),
    )
  }
  renderer.slots[index]
}

///|
fn create_slot(
  device : GpuDevice,
  shadow_layout : GpuBindGroupLayout,
  palette : GpuBuffer,
) -> GpuSlot {
  let buffer = gpu_create_buffer(device, UNIFORM_BYTES, 0x40 | 0x8)
  let shadow_buffer = gpu_create_buffer(
    device,
    SHADOW_SLOT_BYTES * SHADOW_SLOT_COUNT,
    0x40 | 0x8,
  )
  let shadow_resource = buffer_resource(shadow_buffer)
  js_set(shadow_resource, "size", to_js(SHADOW_UNIFORM_BYTES))
  let shadow_descriptor = js_object_new()
  js_set(shadow_descriptor, "layout", to_js(shadow_layout))
  js_set(
    shadow_descriptor,
    "entries",
    to_js(
      js_array_from([
        bind_group_entry(0, to_js(shadow_resource)),
        bind_group_entry(1, to_js(buffer_resource(palette))),
      ]),
    ),
  )
  let shadow_bind_group = gpu_create_bind_group(device, shadow_descriptor)
  GpuSlot::{
    buffer,
    shadow_buffer,
    shadow_bind_group,
    data: js_f32_array_new(UNIFORM_BYTES / 4),
    shadow_data: js_f32_array_new(SHADOW_UNIFORM_BYTES / 4),
    texture_id: -1,
    normal_texture_id: -1,
    roughness_texture_id: -1,
    emissive_texture_id: -1,
    metallic_texture_id: -1,
    ao_texture_id: -1,
    height_texture_id: -1,
    light_ramp_texture_id: -1,
    light_ramp_bind_group: js_null(),
    outline_mask_width: 0,
    outline_mask_height: 0,
    outline_bind_group: js_null(),
    texture_bind_group: js_null(),
    scene_key: "",
    sky_key: "",
    ao_key: "",
    sampler_version: 0,
  }
}

///|
fn create_webgpu_mesh(
  device : GpuDevice,
  mesh : JsValue,
  source_stride : Int32,
) -> WebGpuMesh {
  let is_lines = mesh_is_lines(mesh)
  let (vertices, indices) = if is_lines {
    line_ribbon_geometry(mesh)
  } else {
    (mesh_vertices(mesh, source_stride), mesh_indices(mesh))
  }
  let vlen = js_array_length(to_js(vertices))
  let ilen = js_array_length(to_js(indices))
  let vertex_buffer = gpu_create_buffer(
    device,
    if vlen > 0 {
      vlen * 4
    } else {
      4
    },
    0x20 | 0x8,
  )
  let index_buffer = gpu_create_buffer(
    device,
    if ilen > 0 {
      ilen * 4
    } else {
      4
    },
    0x10 | 0x8,
  )
  if vlen > 0 {
    gpu_queue_write_buffer_float(device, vertex_buffer, 0, vertices)
  }
  if ilen > 0 {
    gpu_queue_write_buffer_u32(device, index_buffer, 0, indices)
  }
  WebGpuMesh::{
    vertex_buffer,
    index_buffer,
    vertex_count: vlen,
    index_count: ilen,
    index_source: js_get(mesh, "indices"),
    digest: "",
    coloured: mesh_coloured(mesh),
    is_lines,
    half: mesh_half(vertices),
  }
}

///|
// `linear` averages a colour map's mips in linear light: the frame reads its
// colours as sRGB and the texture is bound in a base colour slot. The record's
// digest says so, so that the installation is made again when either changes
fn create_webgpu_texture(
  device : GpuDevice,
  resource : JsValue,
  id : Int32,
  linear : Bool,
) -> WebGpuTexture {
  let width = js_int(resource, "width")
  let height = js_int(resource, "height")
  let pixels = rgba_pixels(js_get(resource, "pixels"))
  let filtered = js_int(resource, "filter") != @core.TEXTURE_FILTER_NEAREST
  let mips = if filtered {
    mip_chain_of(pixels, width, height, linear)
  } else {
    []
  }
  let texture = gpu_create_texture_mipmapped(
    device,
    width,
    height,
    0x04 | 0x02,
    mips.length() + 1,
  )
  gpu_queue_write_texture_level(device, texture, 0, width, height, pixels)
  for index in 0..<mips.length() {
    gpu_queue_write_texture_level(
      device,
      texture,
      index + 1,
      mips[index].width,
      mips[index].height,
      mips[index].pixels,
    )
  }
  let wrap = js_int(resource, "wrap")
  let filter = js_int(resource, "filter")
  let digest = (if js_is_undefined(js_get(resource, "hashHex")) {
      ""
    } else {
      js_string(resource, "hashHex")
    }) +
    (if linear && filtered { ":linear" } else { "" })
  WebGpuTexture::{
    id,
    texture,
    view: gpu_texture_view(texture),
    sampler: gpu_create_sampler_anisotropic(device, wrap, filter, 1),
    wrap,
    filter,
    anisotropy: 1,
    digest,
    ramp_buffer: None,
    ramp_width: width,
    ramp_height: height,
  }
}

///|
fn with_gpu_anisotropy(
  renderer : GpuRenderer,
  texture : WebGpuTexture,
  level : Int32,
) -> WebGpuTexture {
  if texture.anisotropy == level {
    return texture
  }
  WebGpuTexture::{
    ..texture,
    anisotropy: level,
    sampler: gpu_create_sampler_anisotropic(
      renderer.device,
      texture.wrap,
      texture.filter,
      level,
    ),
  }
}

///|
fn apply_gpu_anisotropy(renderer : GpuRenderer, level : Int32) -> Unit {
  renderer.anisotropy = level
  renderer.white_texture = with_gpu_anisotropy(
    renderer,
    renderer.white_texture,
    level,
  )
  renderer.flat_normal_texture = with_gpu_anisotropy(
    renderer,
    renderer.flat_normal_texture,
    level,
  )
  for index in 0..<renderer.custom_textures.length() {
    if renderer.custom_textures[index] is Some(texture) {
      renderer.custom_textures[index] = Some(
        with_gpu_anisotropy(renderer, texture, level),
      )
    }
  }
  // the cached bind groups hold the old samplers
  renderer.sampler_version += 1
}

///|
fn create_gpu_white_texture(device : GpuDevice) -> WebGpuTexture {
  let resource = js_object_new()
  js_set(resource, "width", to_js(1))
  js_set(resource, "height", to_js(1))
  js_set(resource, "wrap", to_js(@core.TEXTURE_WRAP_REPEAT))
  js_set(resource, "filter", to_js(@core.TEXTURE_FILTER_LINEAR))
  js_set(resource, "pixels", to_js(js_array_from([255, 255, 255, 255])))
  create_webgpu_texture(device, to_js(resource), 0, false)
}

///|
fn create_gpu_flat_normal_texture(device : GpuDevice) -> WebGpuTexture {
  let resource = js_object_new()
  js_set(resource, "width", to_js(1))
  js_set(resource, "height", to_js(1))
  js_set(resource, "wrap", to_js(@core.TEXTURE_WRAP_CLAMP))
  js_set(resource, "filter", to_js(@core.TEXTURE_FILTER_LINEAR))
  js_set(resource, "pixels", to_js(js_array_from([128, 128, 255, 255])))
  create_webgpu_texture(device, to_js(resource), 0, false)
}

///|
fn create_gpu_instance(
  renderer : GpuRenderer,
  plan : JsValue,
  group : DrawGroup,
  snapshot : String,
) -> WebGpuInstance {
  let values = instance_matrices(group)
  let buffer = gpu_create_buffer(
    renderer.device,
    js_array_length(to_js(values)) * 4,
    0x20 | 0x8,
  )
  gpu_queue_write_buffer_float(renderer.device, buffer, 0, values)
  WebGpuInstance::{
    buffer,
    count: group_instance_count(group),
    snapshot,
    plan,
  }
}

///|
fn retire_gpu_buffer(renderer : GpuRenderer, buffer : GpuBuffer) -> Unit {
  renderer.retired_buffers.push(buffer)
}

///|
fn release_retired_buffers(renderer : GpuRenderer) -> Unit {
  for index in 0..<renderer.retired_buffers.length() {
    gpu_buffer_destroy(renderer.retired_buffers[index])
  }
  renderer.retired_buffers.clear()
}

///|
fn ensure_gpu_instance(
  renderer : GpuRenderer,
  plan : JsValue,
  group : DrawGroup,
) -> WebGpuInstance {
  let key = "\{js_string(plan, "installHashHex")}|\{group.key}"
  let snapshot = group_snapshot_hash(group)
  let cached = js_get(to_js(renderer.instance_entries), key)
  if !js_is_undefined(cached) && !js_is_null(cached) {
    let instance : WebGpuInstance = from_js(cached)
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
      retire_gpu_buffer(renderer, instance.buffer)
      js_delete(renderer.instance_entries, key)
      ignore(
        renderer.instance_order.remove(renderer.instance_order.length() - 1),
      )
    } else {
      if instance.snapshot != snapshot {
        gpu_queue_write_buffer_float(
          renderer.device,
          instance.buffer,
          0,
          instance_matrices(group),
        )
        instance.snapshot = snapshot
      }
      instance.plan = plan
      return instance
    }
  }
  let instance = create_gpu_instance(renderer, plan, group, snapshot)
  js_set(renderer.instance_entries, key, to_js(instance))
  renderer.instance_order.push(key)
  if renderer.instance_order.length() > INSTANCE_CACHE_LIMIT {
    let oldest = renderer.instance_order.remove(0)
    let value = js_get(to_js(renderer.instance_entries), oldest)
    if !js_is_undefined(value) && !js_is_null(value) {
      retire_gpu_buffer(renderer, (from_js(value) : WebGpuInstance).buffer)
    }
    js_delete(renderer.instance_entries, oldest)
  }
  instance
}

///|
// a GPU record is kept for what the manifest lists and nothing else: a mesh
// that was released, or whose last entity went away, gives its buffers back
fn sweep_gpu_meshes(renderer : GpuRenderer, resources : JsValue) -> Unit {
  let wanted = FixedArray::make(@core.MAX_MESHES + 1, false)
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
        gpu_buffer_destroy(mesh.vertex_buffer)
        gpu_buffer_destroy(mesh.index_buffer)
        renderer.custom_meshes[id] = None
      }
      None => ()
    }
  }
}

///|
fn sync_gpu_custom_meshes(
  renderer : GpuRenderer,
  manifest : JsValue,
) -> Unit raise {
  let resources = js_get(manifest, "meshes")
  sweep_gpu_meshes(renderer, resources)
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
              if mesh.vertex_count > 0 {
                gpu_queue_write_buffer_float(
                  renderer.device,
                  mesh.vertex_buffer,
                  0,
                  vertices,
                )
              }
            } else {
              gpu_buffer_destroy(mesh.vertex_buffer)
              gpu_buffer_destroy(mesh.index_buffer)
              renderer.custom_meshes[id] = Some(
                create_webgpu_mesh(renderer.device, resource, 8),
              )
            }
          }
        None =>
          renderer.custom_meshes[id] = Some(
            create_webgpu_mesh(renderer.device, resource, 8),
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
fn gpu_renderer_mesh(
  renderer : GpuRenderer,
  draw : JsValue,
) -> WebGpuMesh raise {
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
// a GPU record is kept for what the manifest lists and nothing else: a texture
// that was released, or whose last entity went away, gives its memory back;
// the cached bind groups hold the old views, so they are all rebuilt
fn sweep_gpu_textures(renderer : GpuRenderer, resources : JsValue) -> Unit {
  let wanted = FixedArray::make(@core.MAX_TEXTURES + 1, false)
  let mut swept = false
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
        gpu_texture_destroy(texture.texture)
        match texture.ramp_buffer {
          Some(buffer) => gpu_buffer_destroy(buffer)
          None => ()
        }
        renderer.custom_textures[id] = None
        swept = true
      }
      None => ()
    }
  }
  if swept {
    renderer.sampler_version += 1
  }
}

///|
// the WebGPU side reads a light ramp as a storage buffer rather than a sampled
// texture: the main group already holds sixteen, the device's per-stage limit.
// The buffer starts with the width and height, then one packed RGBA word a texel
fn ensure_gpu_ramp_buffer(
  renderer : GpuRenderer,
  id : Int32,
  resources : JsValue,
) -> Unit raise {
  match renderer.custom_textures[id] {
    Some(texture) =>
      match texture.ramp_buffer {
        Some(_) => ()
        None => {
          let mut found = false
          for index in 0..<js_array_length(resources) {
            let resource = js_array_get(resources, index)
            if js_int(resource, "id") == id {
              let width = js_int(resource, "width")
              let height = js_int(resource, "height")
              let pixels = rgba_pixels(js_get(resource, "pixels"))
              let words = js_u32_array_new(2 + width * height)
              u32_set(words, 0, width.reinterpret_as_uint())
              u32_set(words, 1, height.reinterpret_as_uint())
              for texel in 0..<(width * height) {
                let at = texel * 4
                let packed = u8_get(pixels, at) |
                  (u8_get(pixels, at + 1) << 8) |
                  (u8_get(pixels, at + 2) << 16) |
                  (u8_get(pixels, at + 3) << 24)
                u32_set(words, 2 + texel, packed.reinterpret_as_uint())
              }
              let buffer = gpu_create_buffer(
                renderer.device,
                (2 + width * height) * 4,
                0x80 | 0x8,
              )
              gpu_queue_write_buffer_u32(renderer.device, buffer, 0, words)
              texture.ramp_buffer = Some(buffer)
              texture.ramp_width = width
              texture.ramp_height = height
              renderer.custom_textures[id] = Some(texture)
              found = true
              break
            }
          }
          if !found {
            raise bridge_error("Light ramp is missing from installation: \{id}")
          }
        }
      }
    None => raise bridge_error("Light ramp is not installed: \{id}")
  }
}

///|
// the textures the frame reads as colour maps: bound in the base colour slot
// of at least one entity. A texture bound there and as data elsewhere is a
// colour map: that is where its mips are seen
fn colour_textures(manifest : JsValue) -> FixedArray[Bool] {
  let bound = FixedArray::make(@core.MAX_TEXTURES + 1, false)
  let entities = js_get(manifest, "entities")
  for entity_index in 0..<js_array_length(entities) {
    let entity = js_array_get(entities, entity_index)
    // a colour map and an emissive map carry light the same way
    for slot in [@core.TEX_SLOT_COLOR, @core.TEX_SLOT_EMISSIVE] {
      let id = js_int(entity, @core.texture_slot_field(slot))
      if id >= 0 && id <= @core.MAX_TEXTURES {
        bound[id] = true
      }
    }
  }
  bound
}

///|
// a texture's record is made again when its content changes or when a colour
// map comes to be read as sRGB or stops being read so
fn texture_key(resource : JsValue, linear : Bool) -> String {
  js_string(resource, "hashHex") + (if linear { ":linear" } else { "" })
}

///|
fn sync_gpu_custom_textures(
  renderer : GpuRenderer,
  manifest : JsValue,
) -> Unit raise {
  let resources = js_get(manifest, "textures")
  sweep_gpu_textures(renderer, resources)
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
          let replaced = match renderer.custom_textures[id] {
            Some(existing) => if existing.digest == hash { false } else { true }
            None => true
          }
          if replaced {
            let had_old = renderer.custom_textures[id] is Some(_)
            // the id may hold another texture now
            match renderer.custom_textures[id] {
              Some(old) => gpu_texture_destroy(old.texture)
              None => ()
            }
            renderer.custom_textures[id] = Some(
              with_gpu_anisotropy(
                renderer,
                create_webgpu_texture(renderer.device, resource, id, linear),
                renderer.anisotropy,
              ),
            )
            if had_old {
              renderer.sampler_version += 1
            }
          }
          break
        }
      }
      if renderer.custom_textures[id] is None {
        raise bridge_error("Texture is missing from installation: \{id}")
      }
      if slot == @core.TEX_SLOT_LIGHT_RAMP {
        ensure_gpu_ramp_buffer(renderer, id, resources)
      }
    }
  }
}

///|
fn gpu_renderer_texture(
  renderer : GpuRenderer,
  draw : JsValue,
) -> WebGpuTexture raise {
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
fn gpu_renderer_normal_texture(
  renderer : GpuRenderer,
  draw : JsValue,
) -> WebGpuTexture raise {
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
fn gpu_renderer_roughness_texture(
  renderer : GpuRenderer,
  draw : JsValue,
) -> WebGpuTexture raise {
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
fn gpu_renderer_emissive_texture(
  renderer : GpuRenderer,
  draw : JsValue,
) -> WebGpuTexture raise {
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
fn gpu_renderer_metallic_texture(
  renderer : GpuRenderer,
  draw : JsValue,
) -> WebGpuTexture raise {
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
fn gpu_renderer_ao_texture(
  renderer : GpuRenderer,
  draw : JsValue,
) -> WebGpuTexture raise {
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
fn gpu_renderer_height_texture(
  renderer : GpuRenderer,
  draw : JsValue,
) -> WebGpuTexture raise {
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
fn gpu_renderer_light_ramp_texture(
  renderer : GpuRenderer,
  draw : JsValue,
) -> WebGpuTexture raise {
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
fn slot_texture_bind_group(
  renderer : GpuRenderer,
  slot : GpuSlot,
  texture : WebGpuTexture,
  normal : WebGpuTexture,
  roughness : WebGpuTexture,
  emissive : WebGpuTexture,
  metallic : WebGpuTexture,
  ao_map : WebGpuTexture,
  height_map : WebGpuTexture,
  scene_key : String,
  scene_view : JsValue,
  scene_sampler : GpuSampler,
) -> GpuBindGroup {
  if slot.texture_id == texture.id &&
    slot.normal_texture_id == normal.id &&
    slot.roughness_texture_id == roughness.id &&
    slot.emissive_texture_id == emissive.id &&
    slot.metallic_texture_id == metallic.id &&
    slot.ao_texture_id == ao_map.id &&
    slot.height_texture_id == height_map.id &&
    slot.scene_key == scene_key &&
    slot.sky_key == renderer.sky_key &&
    slot.ao_key == renderer.ao_key &&
    slot.sampler_version == renderer.sampler_version &&
    !js_is_null(slot.texture_bind_group) {
    return from_js(slot.texture_bind_group)
  }
  let descriptor = js_object_new()
  js_set(
    descriptor,
    "layout",
    to_js(
      gpu_pipeline_bind_group_layout(
        renderer.color_variants[0].unwrap().plain,
        0,
      ),
    ),
  )
  js_set(
    descriptor,
    "entries",
    to_js(
      js_array_from([
        bind_group_entry(WGPU_BIND_UNIFORM, to_js(buffer_resource(slot.buffer))),
        bind_group_entry(WGPU_BIND_SHADOW_MAP, to_js(renderer.shadow_view)),
        bind_group_entry(
          WGPU_BIND_SHADOW_SAMPLER,
          to_js(renderer.shadow_sampler),
        ),
        bind_group_entry(WGPU_BIND_BASE_TEX, to_js(texture.view)),
        bind_group_entry(WGPU_BIND_BASE_TEX + 1, to_js(texture.sampler)),
        bind_group_entry(WGPU_BIND_NORMAL_TEX, to_js(normal.view)),
        bind_group_entry(WGPU_BIND_NORMAL_TEX + 1, to_js(normal.sampler)),
        bind_group_entry(WGPU_BIND_ROUGHNESS_TEX, to_js(roughness.view)),
        bind_group_entry(WGPU_BIND_ROUGHNESS_TEX + 1, to_js(roughness.sampler)),
        bind_group_entry(WGPU_BIND_EMISSIVE_TEX, to_js(emissive.view)),
        bind_group_entry(WGPU_BIND_EMISSIVE_TEX + 1, to_js(emissive.sampler)),
        bind_group_entry(WGPU_BIND_METALLIC_TEX, to_js(metallic.view)),
        bind_group_entry(WGPU_BIND_METALLIC_TEX + 1, to_js(metallic.sampler)),
        bind_group_entry(WGPU_BIND_SCENE_TEX, to_js(scene_view)),
        bind_group_entry(WGPU_BIND_SCENE_TEX + 1, to_js(scene_sampler)),
        bind_group_entry(WGPU_BIND_SCENE_DEPTH, renderer.scene_depth_view),
        bind_group_entry(WGPU_BIND_SKY_TABLE, renderer.sky_view),
        bind_group_entry(WGPU_BIND_LAMP_SHADOW, renderer.lamp_shadow_view),
        bind_group_entry(WGPU_BIND_AO_TEX, renderer.ao_view),
        bind_group_entry(WGPU_BIND_AO_MAP, to_js(ao_map.view)),
        bind_group_entry(WGPU_BIND_AO_MAP + 1, to_js(ao_map.sampler)),
        bind_group_entry(WGPU_BIND_HEIGHT_MAP, to_js(height_map.view)),
        bind_group_entry(WGPU_BIND_HEIGHT_MAP + 1, to_js(height_map.sampler)),
        bind_group_entry(
          WGPU_BIND_PALETTE,
          to_js(buffer_resource(renderer.palette)),
        ),
        bind_group_entry(
          WGPU_BIND_FIELD_SHADOW,
          renderer.post.field_shadow.view,
        ),
        bind_group_entry(WGPU_BIND_BACK_DEPTH, renderer.back_depth_view),
        bind_group_entry(WGPU_BIND_SCENE_TABLE, renderer.post.scene_table.view),
      ]),
    ),
  )
  let bind_group = gpu_create_bind_group(renderer.device, descriptor)
  slot.sky_key = renderer.sky_key
  slot.ao_key = renderer.ao_key
  slot.sampler_version = renderer.sampler_version
  slot.texture_id = texture.id
  slot.normal_texture_id = normal.id
  slot.roughness_texture_id = roughness.id
  slot.emissive_texture_id = emissive.id
  slot.metallic_texture_id = metallic.id
  slot.ao_texture_id = ao_map.id
  slot.height_texture_id = height_map.id
  slot.scene_key = scene_key
  slot.texture_bind_group = to_js(bind_group)
  bind_group
}

///|
fn slot_light_ramp_bind_group(
  renderer : GpuRenderer,
  slot : GpuSlot,
  light_ramp : WebGpuTexture,
) -> GpuBindGroup {
  if slot.light_ramp_texture_id == light_ramp.id &&
    !js_is_null(slot.light_ramp_bind_group) {
    return from_js(slot.light_ramp_bind_group)
  }
  let buffer = match light_ramp.ramp_buffer {
    Some(buffer) => buffer
    None => renderer.light_ramp_fallback
  }
  let descriptor = js_object_new()
  js_set(descriptor, "layout", to_js(renderer.light_ramp_layout))
  js_set(
    descriptor,
    "entries",
    to_js(js_array_from([bind_group_entry(0, to_js(buffer_resource(buffer)))])),
  )
  let bind_group = gpu_create_bind_group(renderer.device, descriptor)
  slot.light_ramp_texture_id = light_ramp.id
  slot.light_ramp_bind_group = to_js(bind_group)
  bind_group
}

///|
fn slot_outline_bind_group(
  renderer : GpuRenderer,
  slot : GpuSlot,
  mask_view : JsValue,
) -> GpuBindGroup {
  if slot.outline_mask_width == renderer.width &&
    slot.outline_mask_height == renderer.height &&
    !js_is_null(slot.outline_bind_group) {
    return from_js(slot.outline_bind_group)
  }
  let descriptor = js_object_new()
  js_set(descriptor, "layout", to_js(renderer.outline_layout))
  js_set(
    descriptor,
    "entries",
    to_js(
      js_array_from([
        bind_group_entry(0, to_js(buffer_resource(slot.buffer))),
        bind_group_entry(
          WGPU_BIND_PALETTE,
          to_js(buffer_resource(renderer.palette)),
        ),
        bind_group_entry(24, mask_view),
      ]),
    ),
  )
  let bind_group = gpu_create_bind_group(renderer.device, descriptor)
  slot.outline_mask_width = renderer.width
  slot.outline_mask_height = renderer.height
  slot.outline_bind_group = to_js(bind_group)
  bind_group
}

///|
fn prepare_gpu_installation(
  renderer : GpuRenderer,
  manifest : JsValue,
) -> JsPromise[JsValue] {
  match
    (Ok(
      {
        sync_gpu_custom_meshes(renderer, manifest)
        sync_gpu_custom_textures(renderer, manifest)
      },
    ) catch {
      error => Err(error)
    }) {
    Ok(_) =>
      cache_prepare(
        renderer.installation_cache,
        manifest,
        "webgpu",
        @core.MAX_ENTITIES,
      )
    Err(error) => js_promise_reject(js_error(error.to_string()))
  }
}

///|
fn webgpu_adapter_info(adapter : JsValue) -> JsObject {
  let info = js_object_new()
  let adapter_info_value = js_get(adapter, "info")
  if js_is_undefined(adapter_info_value) || js_is_null(adapter_info_value) {
    info
  } else {
    js_set(info, "vendor", to_js(js_get(adapter_info_value, "vendor")))
    js_set(
      info,
      "architecture",
      to_js(js_get(adapter_info_value, "architecture")),
    )
    js_set(
      info,
      "description",
      to_js(js_get(adapter_info_value, "description")),
    )
    info
  }
}
